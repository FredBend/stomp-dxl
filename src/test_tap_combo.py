"""Run port/m4/tap_combo.s in unicorn with the stock functions stubbed: press runs, hold, the beat's state and colour.
usage: test_tap_combo.py   (exits non-zero on a failure)"""
import os, struct, sys
from unicorn import Uc, UC_ARCH_ARM, UC_MODE_THUMB, UC_MODE_MCLASS, UC_HOOK_CODE
from unicorn.arm_const import *

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import e0  # noqa: E402,F401  (HXtra's tools on sys.path, clang found)
import m4asm  # noqa: E402

AT = 0x28e46244
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_tap import assemble  # noqa: E402
code, sym = assemble([(0x1e4, 0x241), (0x1c1, 0x242)])
STATE, FAKE_OBJ, ASSIGN, NODE7, STACK, RET = 0x20000000, 0x20001000, 0x20002000, 0x20003000, 0x20010000, 0x30000000
STUBS = {0x28d98c0c: 'GETTER', 0x28dddb6c: 'SETTER', 0x28d98c14: 'ASSIGN', 0x28ddfb70: 'NODE', 0x28dbb308: 'LED_COLOUR',
         0x28dd8ee0: 'TOGGLE', 0x28d9eed4: 'TAP_CORE', 0x28da93ac: 'CLOCK', 0x28d9919c: 'TUNER', 0x28d98ce4: 'VIEW_IS',
         0x28dd7cac: 'BEAT_START', 0x28d98c24: 'HOLD_ASSIGN', 0x28dda2ce: 'HOLD_BACK', 0x28dd9d18: 'HOLD_DONE',
         0x28e25c70: 'GET_VALUE'}   # (stubbed from the start: unicorn keeps code it already ran, a later write is not seen)


class Run:
    def __init__(self):
        u = self.u = Uc(UC_ARCH_ARM, UC_MODE_THUMB | UC_MODE_MCLASS)
        u.mem_map(0x28d00000, 0x200000)
        u.mem_map(0x20000000, 0x20000)
        u.mem_map(RET, 0x1000)
        u.mem_write(AT, code)
        for a in STUBS:
            u.mem_write(a, b'\x70\x47')          # bx lr
        u.mem_write(RET, b'\x00\xbf\x00\xbf')
        self.now, self.calls, self.slot7, self.view4, self.node = 10_000_000, [], 2, 0, NODE7
        u.hook_add(UC_HOOK_CODE, self.hook, begin=0x28d00000, end=0x28e3ffff)

    def hook(self, u, addr, size, _):
        name = STUBS.get(addr)
        if not name:
            return
        r0, r1, r2 = (u.reg_read(r) for r in (UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_R2))
        self.calls.append((name, r0, r1, r2))
        ret = {'GETTER': STATE, 'ASSIGN': ASSIGN, 'NODE': self.node, 'CLOCK': self.now, 'VIEW_IS': self.view4,
               'HOLD_ASSIGN': 0x20005000, 'CC_GET': 0x20005000,
               **getattr(self, 'extra', {})}.get(name)
        if name in ('HOLD_BACK', 'HOLD_DONE'):
            u.emu_stop()
            return
        if ret is not None:
            u.reg_write(UC_ARM_REG_R0, ret)

    def call(self, fn, *args, regs=None):
        u = self.u
        st = bytearray(32); st[4 + 2 * 7] = self.slot7
        u.mem_write(STATE, bytes(st))
        u.mem_write(NODE7 + 0x20, bytes([1, 0x11, 0x22, 0x33]))
        for r, v in zip((UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_R2, UC_ARM_REG_R3), args):
            u.reg_write(r, v)
        for r, v in (regs or {}).items():
            u.reg_write(r, v)
        u.reg_write(UC_ARM_REG_SP, STACK)
        u.reg_write(UC_ARM_REG_LR, RET | 1)
        self.calls = []
        u.emu_start((AT + sym[fn]) | 1, RET, count=50000)
        return u.reg_read(UC_ARM_REG_R0)

    def press(self, dt_ms, pressed=1, slot=7):
        self.now += dt_ms * 1000
        self.u.mem_write(FAKE_OBJ + 0x78 + slot, bytes([pressed]))
        self.call('tc_press', FAKE_OBJ, slot)
        return [c[0] for c in self.calls if c[0] in ('TOGGLE', 'TAP_CORE')]


fails = 0


def check(what, got, want):
    global fails
    ok = got == want
    fails += not ok
    print(('ok  ' if ok else 'FAIL') + f' {what}: {got}' + ('' if ok else f' (want {want})'))


r = Run()
check('single press', r.press(5000), ['TOGGLE', 'TAP_CORE'])
check('2nd press 600 ms later', r.press(600), ['TOGGLE', 'TAP_CORE'])
check('3rd press', r.press(600), ['TAP_CORE'])
check('4th press', r.press(600), ['TAP_CORE'])
check('press 3 s later (new run)', r.press(3000), ['TOGGLE', 'TAP_CORE'])
check('press 1.6 s later (new run)', r.press(1600), ['TOGGLE', 'TAP_CORE'])
check('release (momentary)', r.press(100, pressed=0), ['TOGGLE'])
check('other slot', r.press(100, slot=3), ['TOGGLE'])
r.slot7 = 1
check('slot 7 not combined', r.press(3000), ['TOGGLE'])
r.slot7 = 2
# hold right after a fresh press: toggle back, tuner
r.press(3000)
r.call('tc_hold', regs={UC_ARM_REG_R6: 7, UC_ARM_REG_R8: FAKE_OBJ})
check('hold after a press', [c[0] for c in r.calls if c[0] != 'HOLD_ASSIGN'], ['TOGGLE', 'VIEW_IS', 'TUNER', 'HOLD_DONE'])
check('next press after hold starts a run', r.press(500), ['TOGGLE', 'TAP_CORE'])
r.press(500)                               # 2nd press of a run: it undid the 1st
r.call('tc_hold', regs={UC_ARM_REG_R6: 7, UC_ARM_REG_R8: FAKE_OBJ})
check('hold after an undo press', [c[0] for c in r.calls], ['VIEW_IS', 'TUNER', 'HOLD_DONE'])
r.view4 = 1
r.press(3000)
r.call('tc_hold', regs={UC_ARM_REG_R6: 7, UC_ARM_REG_R8: FAKE_OBJ})
check('hold while view 4 is up', [c[0] for c in r.calls if c[0] != 'HOLD_ASSIGN'], ['TOGGLE', 'VIEW_IS', 'HOLD_DONE'])
r.call('tc_hold', regs={UC_ARM_REG_R6: 3, UC_ARM_REG_R8: FAKE_OBJ})
check('hold on another slot: stock path', [c[0] for c in r.calls], ['HOLD_ASSIGN', 'HOLD_BACK'])
check('  r5 = stock table', r.u.reg_read(UC_ARM_REG_R5), 0x2800228c)
# the beat
got = r.call('tc_state')
check('state while combined: fake, slot 7 reads TAP', (got != STATE, r.u.mem_read(got + 0x12, 1)[0]), (True, 1))
r.slot7 = 1
check('state while TAP: real', r.call('tc_state'), STATE)
r.slot7 = 2
r.call('tc_colour', 7, 0x0300ff)
check('colour while combined', [(c[0], c[1], hex(c[2])) for c in r.calls if c[0] == 'LED_COLOUR'], [('LED_COLOUR', 7, '0x332211')])
r.slot7 = 1
r.call('tc_colour', 7, 0x0300ff)
check('colour while TAP', [(c[0], hex(c[2])) for c in r.calls if c[0] == 'LED_COLOUR'], [('LED_COLOUR', '0x300ff')])

# box grid: tc_setimage and tc_layout
VIEW, OBJ = 0x2812b5e8, 0x20004000
u = r.u
u.mem_map(0x28100000, 0x100000)
for base, vals in ((0x28e411a0, [3, 109, 215, 3, 109, 215]), (0x28e411b8, [54, 160, 266, 54, 160, 266]),
                   (0x28e41188, [0, 132, 257, 0, 132, 257]), (0x28e411d0, [150, 150, 150, 74, 74, 74])):
    u.mem_write(base, struct.pack('<6I', *vals))
STUBS.update({0x28e2ade0: 'SET_IMAGE', 0x28e2ae50: 'IMG_POS', 0x28e2af00: 'TEXT_POS', 0x28e2adf0: 'LU_TAIL',
              0x28dcbe54: 'FILL', 0x28de01a8: 'HAS_LABEL', 0x28dadcec: 'STRCPY', 0x28e2ad40: 'LOCK', 0x28dbb630: 'REDRAW',
              0x28dc4730: 'EDIT_LAYOUT', 0x28dc49ec: 'EDIT_PICS', 0x28e2aea0: 'RECT_INIT', 0x28e2aeb8: 'RECT_POS',
              0x28e2aed0: 'RECT_SIZE', 0x28e2ad90: 'RECT_COLOUR', 0x28e2afc0: 'RECT_VIS', 0x28e2afd0: 'RECT_ANCHOR',
              0x28d98c34: 'SNAP_MANAGER', 0x28de958c: 'SNAP_CURRENT', 0x28d98c24: 'CC_GET'})
r.extra = {'CC_GET': 0x20009000}
for a in (0x28e2ade0, 0x28e2ae50, 0x28e2af00, 0x28e2adf0, 0x28dcbe54, 0x28de01a8, 0x28dadcec, 0x28e2ad40, 0x28dbb630,
          0x28e2af58, 0x28e2ae18, 0x28e2afa8, 0x28e2b008, 0x28e2b040, 0x28e2ae40, 0x28e2ae78, 0x28e2ade8, 0x28e2ae88,
          0x28dc4730, 0x28dc49ec, 0x28e2aea0, 0x28e2aeb8, 0x28e2aed0, 0x28e2ad90, 0x28e2afc0, 0x28e2afd0, 0x28d98c34,
          0x28de958c, 0x28d98c24, 0x28de8dbc, 0x28de0218):
    u.mem_write(a, b'\x70\x47')
for k in range(6):                         # text y
    for base, y in ((0x228, 136), (0x4a0, 100), (0x718, 146)):
        u.mem_write(VIEW + base + 0x30 * k + 0xc, struct.pack('<I', y - 76 * (k // 3)))
u.mem_write(AT + sym['tc_obj'], struct.pack('<I', OBJ))


def mode(m):
    u.mem_write(OBJ + 0x4d, bytes([m]))


mode(0)
r.call('tc_setimage', VIEW + 0x60 + 0x24 * 2, 0x1e4)
check('setImage box, Stomp mode', [(c[0], c[2]) for c in r.calls if c[0] == 'SET_IMAGE'], [('SET_IMAGE', 0x241)])
r.call('tc_setimage', VIEW + 0x60 + 0x24 * 2, 0x99)
check('setImage unmapped ID', [(c[0], c[2]) for c in r.calls if c[0] == 'SET_IMAGE'], [('SET_IMAGE', 0x99)])
r.call('tc_setimage', VIEW + 0x14, 0x1e4)
check('setImage other widget', [(c[0], c[2]) for c in r.calls if c[0] == 'SET_IMAGE'], [('SET_IMAGE', 0x1e4)])
mode(1)
r.call('tc_setimage', VIEW + 0x60, 0x1c1)
check('setImage box, Preset mode', [(c[0], c[2]) for c in r.calls if c[0] == 'SET_IMAGE'], [('SET_IMAGE', 0x1c1)])
mode(0)
r.call('tc_layout')
img = [(c[2], c[3]) for c in r.calls if c[0] == 'IMG_POS']
txt = [(c[1], c[2], c[3]) for c in r.calls if c[0] == 'TEXT_POS']
check('grid image x, y', img[:6], [(1, 127), (81, 127), (161, 127), (1, 62), (81, 62), (161, 62)])
check('grid line 1 centres', [x for w, x, y in txt if VIEW + 0x228 <= w < VIEW + 0x348], [40, 120, 200, 40, 120, 200])
t3 = [(x, y) for w, x, y in txt if VIEW + 0x718 <= w < VIEW + 0x838]
check('grid small text x', [x for x, y in t3[0::2]], [0, 98, 193, 0, 98, 193])
check('grid small text y (its row, lower; 5 px up, clear of line 1: test 103)', [y for x, y in t3[1::2]],
      [128, 128, 128, 63, 63, 63])
check('grid small text, finally: centred in its box (a Preset command box\'s number, off its box in tests 102, 103)',
      [x for x, y in t3[1::2]], [40, 120, 200, 40, 120, 200])
check('texts keep y', [y for w, x, y in txt if VIEW + 0x4a0 <= w < VIEW + 0x5c0], [100, 100, 100, 24, 24, 24])
check('tail call', r.calls[-1][0], 'LU_TAIL')
NOT_EXTRA = lambda w: w == AT + sym['tc_badge'] or AT + sym['tc_chain'] <= w < AT + sym['tc_chain'] + 13 * 0x4c
check('extras placed by the layout', [(c[2], c[3]) for c in r.calls if c[0] == 'IMG_POS' and not NOT_EXTRA(c[1])][6:], [(241, 127), (241, 62)])
mode(2)
for k, x in enumerate((20, 90, 220, 20, 90, 220)):       # as the stock layout 0x28dca3c8 placed them for this mode
    r.u.mem_write(VIEW + 0x60 + 0x24 * k + 0xc, struct.pack('<I', x))
r.call('tc_layout')
check('Snapshot mode: each box keeps its x, the stock y back', [(c[2], c[3]) for c in r.calls if c[0] == 'IMG_POS'][:6],
      [(20, 0x96), (90, 0x96), (220, 0x96), (20, 0x4a), (90, 0x4a), (220, 0x4a)])
check('  the small texts and the preset number / name back to their stock y', [(c[1] - (VIEW + 0x718)) // 0x30 * 1000 + c[3] for c in r.calls if c[0] == 'TEXT_POS'],
      [0 + 146, 1146, 2146, 3070, 4070, 5070, 17237, 19197])

# extra boxes: tc_fill_extra swaps box 5 with the extra box around the stock fill
BOX5 = {'img': VIEW + 0x60 + 0x24 * 5, 't1': VIEW + 0x228 + 0x30 * 5, 't2': VIEW + 0x4a0 + 0x30 * 5, 't3': VIEW + 0x718 + 0x30 * 5}
extra = AT + sym['tc_extra']
EOFF = {'img': 0, 't1': 0x24, 't2': 0x54, 't3': 0x84}
for k, a in BOX5.items():
    u.mem_write(a, bytes([0xB5]) * (0x24 if k == 'img' else 0x30))
for j in range(2):
    for k, o in EOFF.items():
        u.mem_write(extra + 0x180 * j + o, bytes([0xE0 + j]) * (0x24 if k == 'img' else 0x30))
u.mem_write(0x281f9d04 + 5, b'\x07')
FILL_SEEN = []


def fill_hook(uc, addr, size, _):
    # the stock fill writes box 5's widgets: record what it found there, then mark them
    FILL_SEEN.append(bytes(uc.mem_read(BOX5['img'], 1)) + bytes(uc.mem_read(BOX5['t3'], 1)))
    uc.mem_write(BOX5['img'], b'\x41\x02')
    uc.mem_write(0x281f9d04 + 5, b'\x02')


STUBS.update({0x28dcbe54: 'FILL', 0x28de01a8: 'HAS_LABEL', 0x28dadcec: 'STRCPY', 0x28e2ad40: 'LOCK', 0x28dbb630: 'REDRAW'})
for a in (0x28dcbe54, 0x28de01a8, 0x28dadcec, 0x28e2ad40, 0x28dbb630, 0x28e2af58, 0x28e2ae18, 0x28e2afa8, 0x28e2b008,
          0x28e2b040, 0x28e2ae40, 0x28e2ae78, 0x28e2ade8):
    u.mem_write(a, b'\x70\x47')
u.hook_add(UC_HOOK_CODE, fill_hook, begin=0x28dcbe54, end=0x28dcbe54)
SETTINGS = {}                                       # GET_VALUE (ID, out): the menu's virtual settings (menu_xl.py), none here
def get_value_hook(uc, addr, size, _):
    sid, out = uc.reg_read(UC_ARM_REG_R0), uc.reg_read(UC_ARM_REG_R1)
    if sid in SETTINGS:
        uc.mem_write(out + 4, struct.pack('<I', SETTINGS[sid]))
        uc.reg_write(UC_ARM_REG_R0, 0)
    else:
        uc.reg_write(UC_ARM_REG_R0, 0xfffffffd)        # -3: an ID no settings function knows
u.hook_add(UC_HOOK_CODE, get_value_hook, begin=0x28e25c70, end=0x28e25c70)
u.mem_write(AT + sym['tc_inited'], struct.pack('<I', 1))
mode(0)
r.call('tc_extras')
names = [c[0] for c in r.calls]
check('extras: lock, two fills, unlock, redraw', [n for n in names if n in ('LOCK', 'FILL', 'LU_TAIL', 'REDRAW')],
      ['LOCK', 'FILL', 'FILL', 'LU_TAIL', 'REDRAW'])
check('the fill saw each extra box in box 5', FILL_SEEN, [b'\xe0\xe0', b'\xe1\xe1'])
check('box 5 back as it was', bytes(u.mem_read(BOX5['img'], 2)) + bytes(u.mem_read(BOX5['t2'], 1)), b'\xb5\xb5\xb5')
check('extra boxes keep what the fill wrote', [bytes(u.mem_read(extra + 0x180 * j, 2)) for j in range(2)], [b'\x41\x02'] * 2)
check('box 5 scratch byte restored', u.mem_read(0x281f9d04 + 5, 1)[0], 7)
pos = [(c[1] - extra, c[2], c[3]) for c in r.calls if c[0] == 'IMG_POS' and extra <= c[1] < extra + 0x300]
check('extra images at column 3, rows', pos, [(0, 241, 127), (0x180, 241, 62)])
check('override cleared after the fills', u.mem_read(AT + sym['tc_override'], 1)[0], 0xff)
# the fill's footswitch reads during an extra box's fill, and outside it
STUBS.update({0x28de04e4: 'FS_COLOUR', 0x28de0528: 'FS_HAS_CMD'})
for a in (0x28de04e4, 0x28de0528):
    u.mem_write(a, b'\x70\x47')
r.call('tc_fs_colour', 0x1234, 5)
check('colour read, no fill going on', [(c[0], c[2]) for c in r.calls if c[0] == 'FS_COLOUR'], [('FS_COLOUR', 5)])
u.mem_write(AT + sym['tc_override'], b'\x07')
r.call('tc_fs_colour', 0x1234, 5)
check('colour read during FS8 fill', [(c[0], c[1], c[2]) for c in r.calls if c[0] == 'FS_COLOUR'], [('FS_COLOUR', 0x1234, 7)])
r.call('tc_fs_cmd', 0x1234, 5)
check('command read during FS8 fill', [(c[0], c[2]) for c in r.calls if c[0] == 'FS_HAS_CMD'], [('FS_HAS_CMD', 7)])
u.mem_write(AT + sym['tc_override'], b'\xff')
# nothing assigned to FS7 / FS8: the empty box picture, narrow, shown
r.node = 0
r.call('tc_extras')
check('empty extra boxes: narrow Play_None shown', [(c[0], c[2]) for c in r.calls if c[0] == 'SET_IMAGE' and extra <= c[1] < extra + 0x300], [('SET_IMAGE', 0x242)] * 2)
check('  and placed', [(c[2], c[3]) for c in r.calls if c[0] == 'IMG_POS' and extra <= c[1] < extra + 0x300], [(241, 127), (241, 62)])
r.node = NODE7
# box texts follow their row down in grid mode (tc_textpos)
mode(0)
r.call('tc_textpos', VIEW + 0x228 + 0x30 * 1, 120, 136)
check('top-row line 1: y - 23 + 4 (centred)', [(c[2], c[3]) for c in r.calls if c[0] == 'TEXT_POS'], [(120, 117)])
r.call('tc_textpos', VIEW + 0x4a0 + 0x30 * 4, 120, 36)
check('bottom-row line 2: y - 12 + 4', [c[3] for c in r.calls if c[0] == 'TEXT_POS'], [28])
r.call('tc_textpos', VIEW + 0xa70, 160, 237)
check('preset number untouched', [c[3] for c in r.calls if c[0] == 'TEXT_POS'], [237])
mode(1)
r.call('tc_textpos', VIEW + 0x228, 54, 136)
check('Preset mode untouched', [c[3] for c in r.calls if c[0] == 'TEXT_POS'], [136])
mode(0)
# the chain row: the Edit view's slots as 13 px thumbs (the test map: 0xffff -> 0xffff), squeezed x, one row or two
EDIT = 0x281285f0 + 0x4a4
CH = AT + sym['tc_chain']
CSZ = 0x24 + 0x28
def edit_slots(rows):                       # rows: per slot None (empty) or its Edit y
    for k in range(8):
        r.u.mem_write(EDIT + 0x24 * k, struct.pack('<I', 0xffff))
        r.u.mem_write(EDIT + 0x24 * k + 0xc, struct.pack('<II', 41 + 34 * k, rows[k] or 0))
        r.u.mem_write(EDIT + 0x24 * k + 0x1d, bytes([rows[k] is not None]))
for a in (0x28dc4730, 0x28dc49ec):
    r.u.mem_write(a, b'\x70\x47')
STUBS.update({0x28dc4730: 'EDIT_LAYOUT', 0x28dc49ec: 'EDIT_PICS', 0x28e2afa8: 'IMG_VIS', 0x28e2aeb8: 'RECT_POS',
              0x28e2aed0: 'RECT_SIZE', 0x28e2afc0: 'RECT_VIS'})
for a in (0x28e2aeb8, 0x28e2aed0, 0x28e2afc0):
    r.u.mem_write(a, b'\x70\x47')
r.u.mem_write(0x281285f0 + 0x290 + 0x1d, b'\0')                     # no split bracket
edit_slots([0xa5] * 5 + [None] * 3)
r.call('tc_chain_update', 1)
check('chain: the Edit view laid out and pictured first', [c[0] for c in r.calls][:2], ['EDIT_LAYOUT', 'EDIT_PICS'])
pos = {(c[1] - CH) // CSZ: (c[2], c[3]) for c in r.calls if c[0] == 'IMG_POS' and CH <= c[1] < CH + 13 * CSZ}
check('  5 thumbs squeezed about x 160, one row at 149', [pos[k] for k in range(5)],
      [(160 + (41 + 34 * k - 160) * 5 // 8, 149) for k in range(5)])
check('  input and output dots at x 66 and 253', (pos[8], pos[9]), ((66, 149), (253, 149)))
vis = {}
for c in r.calls:
    if c[0] == 'IMG_VIS' and CH <= c[1] < CH + 13 * CSZ:
        vis[(c[1] - CH) // CSZ] = c[2]
check('  shown: 5 thumbs, in, out; hidden: 3 slots, B out, brackets', [vis[k] for k in range(13)], [1] * 5 + [0] * 3 + [1, 1, 0, 0, 0])
check('  line A from 66 to 253 at 148, line B hidden', ([(c[2], c[3]) for c in r.calls if c[0] in ('RECT_POS', 'RECT_SIZE')][:2],
      [c[2] for c in r.calls if c[0] == 'RECT_VIS']), ([(66, 149), (187, 2)], [1, 0]))
# a split: slots 1, 2 on path B, the split and merge brackets at Edit x 58 and 160
edit_slots([0xb5, 0x95, 0x95, 0xb5, None, None, None, None])
for w, x in ((0x290, 58), (0x2b4, 160)):
    r.u.mem_write(0x281285f0 + w + 0xc, struct.pack('<I', x))
    r.u.mem_write(0x281285f0 + w + 0x1d, b'\x01')
r.call('tc_chain_update', 1)
pos = {(c[1] - CH) // CSZ: (c[2], c[3]) for c in r.calls if c[0] == 'IMG_POS' and CH <= c[1] < CH + 13 * CSZ}
check('split: path A at 158, path B at 140', [pos[k][1] for k in range(4)], [158, 140, 140, 158])
check('  brackets between the rows at the split and the merge', (pos[11], pos[12]), ((96, 149), (160, 149)))
check('  line B from the split to the merge at 141', [(c[2], c[3]) for c in r.calls if c[0] in ('RECT_POS', 'RECT_SIZE')][2:],
      [(96, 140), (64, 2)])
# a block whose thumb is image 0 (Block_DelayThumb) is shown: tc_thumb's "none" is -1
check('tc_thumb: unmapped -> -1', r.call('tc_thumb', 0x1234) & 0xffffffff, 0xffffffff)
# no merge: path B's line to the output, B's own output dot as the Edit view shows it
r.u.mem_write(0x281285f0 + 0x2b4 + 0x1d, b'\0')
r.u.mem_write(0x281285f0 + 0x370 + 0x1d, b'\x01')
r.call('tc_chain_update', 1)
pos = {(c[1] - CH) // CSZ: (c[2], c[3]) for c in r.calls if c[0] == 'IMG_POS' and CH <= c[1] < CH + 13 * CSZ}
vis = {(c[1] - CH) // CSZ: c[2] for c in r.calls if c[0] == 'IMG_VIS' and CH <= c[1] < CH + 13 * CSZ}
check('no merge: B output dot at 253, 141; merge bracket hidden', (pos[10], vis[10], vis[12]), ((253, 140), 1, 0))
check('  line B from the split to the output', [(c[2], c[3]) for c in r.calls if c[0] in ('RECT_POS', 'RECT_SIZE')][2:], [(96, 140), (157, 2)])
r.u.mem_write(0x281285f0 + 0x370 + 0x1d, b'\0')
r.call('tc_chain_update', 0)
vis = [c[2] for c in r.calls if c[0] == 'IMG_VIS' and CH <= c[1] < CH + 13 * CSZ]
check('  all hidden outside grid mode', (vis, [c[2] for c in r.calls if c[0] == 'RECT_VIS']), ([0] * 13, [0, 0]))
# the name update's setPos of the preset name: the smaller name's place in grid mode, stock else
mode(0)
r.call('tc_textpos', VIEW + 0xacc, 160, 197)
check('name setPos in grid mode: y 203', [(c[2], c[3]) for c in r.calls if c[0] == 'TEXT_POS'], [(160, 203)])
mode(1)
r.call('tc_textpos', VIEW + 0xacc, 160, 197)
check('  in another mode: stock 197', [(c[2], c[3]) for c in r.calls if c[0] == 'TEXT_POS'], [(160, 197)])
mode(0)
# Global Settings > HXtra XL > MODE Switch (0xf9): FS7 / Hold=MODE (0, the default) or MODE (stock) (1)
got = []
for value in (None, 0, 1, 7):
    SETTINGS.clear()
    if value is not None:
        SETTINGS[0xf9] = value
    got.append(r.call('tc_mode_stock'))
check('MODE stock: no menu, FS7, stock, other value', got, [0, 0, 1, 0])
def apply_setters():                        # tc_apply ends the stock apply's frame: add sp,#0x2c; pop {r4, r5, pc}
    u.mem_write(STACK + 0x2c, struct.pack('<3I', OBJ, 0, RET | 1))
    r.call('tc_apply', regs={UC_ARM_REG_R4: OBJ})
    return [(c[2], c[3]) for c in r.calls if c[0] == 'SETTER']
mode(0)
SETTINGS.clear()
check('apply in Stomp mode: slot 6 (MODE) and slot 7 (TAP) made Stomp', apply_setters(), [(6, 2), (7, 2)])
SETTINGS[0xf9] = 1
check('  MODE (stock): slot 6 left the stock MODE, TAP still combined', apply_setters(), [(7, 2)])
r.call('tc_fill_extra', 0)
check('  and the FS7 box empty (narrow Play_None)', [c[2] for c in r.calls if c[0] == 'SET_IMAGE'], [578])
SETTINGS.clear()
# the name fitted in grid mode: 41 Lite when all of it fits, else 28 Lite (whole), the font set and the place following
FIT_SRC, FIT_DST = 0x2000a000, 0x2000a100
STUBS.update({0x28d99534: 'NAME_FIT', 0x28dadc74: 'STRLEN', 0x28e2ae40: 'FONT'})
for a in (0x28d99534, 0x28dadc74, 0x28e2ae40, 0x28e2ad70, 0x28e2ad98, 0x28e2b000, 0x28e2ae10):
    u.mem_write(a, b'\x70\x47')
def cstr(a):
    return bytes(u.mem_read(a, 32)).split(b'\0')[0]
def fit_hook(uc, addr, size, _):
    name = STUBS.get(addr)
    if name == 'NAME_FIT':                         # 41 Lite (5) holds 14 characters here, 28 Lite all 16
        r0, r1, r2 = (uc.reg_read(x) for x in (UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_R2))
        s = cstr(r0)
        uc.mem_write(r1, (s[:14] if r2 == 5 else s) + b'\0')
    elif name == 'STRLEN':
        uc.reg_write(UC_ARM_REG_R0, len(cstr(uc.reg_read(UC_ARM_REG_R0))))
u.hook_add(UC_HOOK_CODE, fit_hook, begin=0x28d99534, end=0x28e2ae40)
for text, font, y in ((b'Clean Tone', None, 203), (b'ABCDEFGHIJKLMNOP', 3, 203 - 6)):   # None: 41 Lite already, not set
    # again (only what changes is set: outside the lock, a repeat while a paint ran blacked a long name's end, 2026-11-30)
    u.mem_write(FIT_SRC, text + b'\0')
    r.call('tc_fit', FIT_SRC, FIT_DST, 5, 320)
    fonts = [c[2] for c in r.calls if c[0] == 'FONT' and c[1] == VIEW + 0xacc]
    check(f'  {text.decode()!r}: placed with its font, at once', [(c[2], c[3]) for c in r.calls if c[0] == 'TEXT_POS' and c[1] == VIEW + 0xacc], [(160, y)])
    check(f'  {text.decode()!r}: the "edited" marker moved beside the number (y 238), off the name',
          [c[3] for c in r.calls if c[0] == 'IMG_POS' and c[1] == VIEW + 0xb90], [238])
    r.call('tc_textpos', VIEW + 0xacc, 160, 197)
    check(f'name {text.decode()!r}: whole, font {font}, at y {y}',
          (cstr(FIT_DST), fonts, [c[3] for c in r.calls if c[0] == 'TEXT_POS']), (text, [font] if font else [], [y]))
mode(1)                                     # Preset mode: the same choice (it ran off both edges there), the stock width,
for text, font in ((b'Clean Tone', 5), (b'ABCDEFGHIJKLMNOP', 3)):   # the place left to the stock update
    u.mem_write(FIT_SRC, text + b'\0')
    r.call('tc_fit', FIT_SRC, FIT_DST, 5, 300)
    check(f'Preset mode, name {text.decode()!r}: whole, font {font}, stock width, no place of ours',
          (cstr(FIT_DST), [c[2] for c in r.calls if c[0] == 'FONT' and c[1] == VIEW + 0xacc],
           [c[0] for c in r.calls if c[0] == 'TEXT_POS']), (text, [font], []))
mode(0)
u.mem_write(FIT_SRC, b'Clean Tone\0')
r.call('tc_fit', FIT_SRC, FIT_DST, 5, 320)
# the name drawn again (its erase blacks the chain's top): the chain's nodes marked to be drawn again too
PNODE = 0x2000a200
u.mem_write(VIEW + 0xacc + 0x2c, struct.pack('<I', PNODE))
seq = []                                    # a new name drawn twice: the next paint draws it once more, then no more
for dirty in (1, 0, 0):
    u.mem_write(PNODE + 0x24, bytes([dirty]))
    r.call('tc_name_twice')
    seq.append(u.mem_read(PNODE + 0x24, 1)[0])
check('a preset change: the name drawn by a paint, drawn again by the next only', seq, [1, 1, 0])


def chain_nodes(dirty=None):
    nodes = [AT + sym['tc_chain'] + k * CSZ + 0x24 for k in range(13)] + \
            [AT + sym['tc_lines'] + k * (0x1c + 0x28) + 0x1c for k in range(2)]
    if dirty is not None:
        for k in range(13):
            u.mem_write(AT + sym['tc_chain'] + k * CSZ + 0x20, struct.pack('<I', nodes[k]))
        for k in range(2):
            u.mem_write(AT + sym['tc_lines'] + k * (0x1c + 0x28) + 0x18, struct.pack('<I', nodes[13 + k]))
        for n in nodes:
            u.mem_write(n + 0x24, bytes([dirty]))
    return [u.mem_read(n + 0x24, 1)[0] for n in nodes]
def chain_visible(shown):                   # images 0..12 (visible byte +0x1d), then the two lines (+0x15)
    for k in range(13):
        u.mem_write(AT + sym['tc_chain'] + k * CSZ + 0x1d, bytes([shown[k]]))
    for k in range(2):
        u.mem_write(AT + sym['tc_lines'] + k * (0x1c + 0x28) + 0x15, bytes([shown[13 + k]]))
shown = [1] * 5 + [0] * 3 + [1, 1, 0, 0, 0] + [1, 0]   # 5 blocks, in and out; no out B, brackets, line B (no split)
chain_visible(shown)
r.call('tc_chain_paint', 0x2000a300, 0)                 # a draw: what is on screen now
for name_dirty, want in ((0, [0] * 15), (1, shown)):
    chain_nodes(0)
    chain_visible(shown)
    u.mem_write(PNODE + 0x24, bytes([name_dirty]))
    r.call('tc_chain_paint', 0x2000a300, 1)
    check(f'name node {"dirty" if name_dirty else "clean"}: visible chain nodes {"marked" if name_dirty else "left"}, '
          'hidden ones never (at (0, 0) their erase left a dot by FS4)', chain_nodes(), want)
STUBS[0x28e2ae10] = 'RECT_DRAW'
split = [1] * 5 + [0] * 3 + [1, 1, 0, 1, 1] + [1, 1]   # a split preset drawn: line B, brackets shown
chain_visible(split)
u.mem_write(PNODE + 0x24, b'\0')
r.call('tc_chain_paint', 0x2000a300, 0)
chain_nodes(0)
chain_visible(shown)                                    # the next preset has no split: line B and brackets hidden
u.mem_write(PNODE + 0x24, b'\0')                        # (its name not changed, or that paint skipped)
r.call('tc_chain_paint', 0x2000a300, 1)
WIPE = AT + sym['ch_wipe']
def wiped():                                # the chain band blacked: its rect shown, drawn, hidden again by its byte
    return ([(c[0], c[2]) for c in r.calls if c[0] in ('RECT_VIS', 'RECT_DRAW') and WIPE in (c[1], c[3])],
            u.mem_read(WIPE + 0x15, 1)[0], u.mem_read(PNODE + 0x24, 1)[0])
check('split -> no split (name unchanged): the band blacked first, its rect hidden after, the name to be drawn again',
      wiped(), ([('RECT_VIS', 1), ('RECT_DRAW', 0x2000a300)], 0, 1))
check('  and the visible pieces marked to be drawn again', chain_nodes(), shown)
r.call('tc_chain_paint', 0x2000a300, 0)
chain_nodes(0)
u.mem_write(PNODE + 0x24, b'\0')
r.call('tc_chain_paint', 0x2000a300, 1)
check('  after a draw, nothing changed: no band, nothing marked', (wiped()[0], chain_nodes()), ([], [0] * 15))
u.mem_write(PNODE + 0x24, b'\1')
r.call('tc_chain_paint', 0x2000a300, 1)
check('  a preset change (the name drawn again): the band blacked too', wiped()[0], [('RECT_VIS', 1), ('RECT_DRAW', 0x2000a300)])
mode(1)
u.mem_write(PNODE + 0x24, b'\1')
r.call('tc_chain_paint', 0x2000a300, 1)
check('  in Preset mode (no chain): no band over its boxes, even on a preset change', wiped()[0], [])
mode(0)
u.mem_write(VIEW + 0xacc + 0x2c, b'\0' * 4)
# the stock layout's setPos (x from its 3-column tables): in grid mode each box and text keeps its place
W = 0x2000a400
u.mem_write(W + 8, struct.pack('<3I', 41, 58, 127))          # a text's x, y at +8 / +0xc; an image's at +0xc / +0x10
r.call('tc_keep_img_pos', W, 109, 150)
check('stock layout, grid: a box keeps its place', [(c[2], c[3]) for c in r.calls if c[0] == 'IMG_POS'], [(58, 127)])
r.call('tc_keep_text_pos', W, 160, 100)
check('  and a box text', [(c[2], c[3]) for c in r.calls if c[0] == 'TEXT_POS'], [(41, 58)])
mode(1)
r.call('tc_keep_img_pos', W, 109, 150)
r.call('tc_keep_text_pos', W, 160, 100)
check('  another mode: the stock place', [(c[2], c[3]) for c in r.calls if c[0] == 'TEXT_POS'], [(160, 100)])
mode(0)
# the snapshot badge
r.snap = 2
orig_hook = r.hook
def hook2(uc, addr, size, _):
    orig_hook(uc, addr, size, _)
    if STUBS.get(addr) == 'SNAP_CURRENT':
        uc.reg_write(UC_ARM_REG_R0, r.snap)
u.hook_add(UC_HOOK_CODE, hook2, begin=0x28de958c, end=0x28de958c)
STUBS[0x28e2b040] = 'TEXT_BUF'
STUBS[0x28e2ae88] = 'TEXT_VIS'
r.call('tc_badge_update', 1)
badge = AT + sym['tc_badge']
u.mem_write(0x2812d46c + 0xa03, b'\x02')           # the manager's current snapshot (tc_snap_number reads it)
STUBS[0x28e2adc8] = 'SET_TEXT'
u.mem_write(0x28e2adc8, b'\x70\x47')
r.call('tc_badge_update', 1)
pics = [c[2] for c in r.calls if c[0] == 'SET_IMAGE' and c[1] == badge]
check('badge: one tag picture, snapshot 3 (colour-major, 8 digits; CAM_BASE 0 here)', (len(pics), pics[0] % 8), (1, 2))
check('  no digit text any more', [c for c in r.calls if c[0] == 'SET_TEXT'], [])
check('  stock icon hidden, badge shown, text hidden', [(c[0], c[1] == VIEW + 0x14, c[2]) for c in r.calls if c[0] in ('IMG_VIS', 'TEXT_VIS')],
      [('IMG_VIS', True, 0), ('IMG_VIS', False, 1), ('TEXT_VIS', False, 0)])
r.call('tc_badge_update', 0)
check('outside grid: stock icon back, badge and bar hidden', ([(c[0], c[1] == VIEW + 0x14, c[2]) for c in r.calls if c[0] in ('IMG_VIS', 'TEXT_VIS')],
      [c[2] for c in r.calls if c[0] == 'RECT_VIS']), ([('IMG_VIS', True, 1), ('IMG_VIS', False, 0), ('TEXT_VIS', False, 0)], [0]))
# the camera picture: the snapshot's own colour 1..10 -> 0..9, none -> 10 + the snapshot number
STUBS.update({0x28de8dbc: 'SNAP_COLOUR_OF', 0x28d98c34: 'SNAP_MANAGER'})
r2 = Run()
r2.u.mem_map(0x28100000, 0x100000)
r2.u.mem_write(0x2812d46c + 0xa03, b'\x02')
for a in (0x28de8dbc, 0x28d98c34, 0x28d98c14):
    r2.u.mem_write(a, b'\x70\x47')
r2.extra = {'SNAP_MANAGER': 0x20003000, 'SNAP_COLOUR_OF': 5}
got = r2.call('tc_snap_cam', 1)
check('snapshot colour 5: camera 4', (got, [(c[1], c[2]) for c in r2.calls if c[0] == 'SNAP_COLOUR_OF']), (4, [(0x20003000, 1)]))
for col, want in ((1, 0), (10, 9)):
    r2.extra['SNAP_COLOUR_OF'] = col
    check(f'snapshot colour {col}: camera {want}', r2.call('tc_snap_cam', 1), want)
for none in (0, 0xb, 0xff):
    r2.extra['SNAP_COLOUR_OF'] = none
    check(f'snapshot colour {none:#x} (none): the unfilled camera 10', r2.call('tc_snap_cam', 1), 10)
# FS7 / FS8 holding a Command Center Snapshot command: the snapshot 0..7 for the stock snapshot box painter
STUBS[0x28d98c24] = 'CC_GET'
r3 = Run()
r3.u.mem_write(0x28d98c24, b'\x70\x47')
r3.extra = {'CC_GET': 0x20005000}
CC = 0x20005000
def cmd_idx(j, kind, press, release):
    r3.u.mem_write(CC + 0x74 + 12 + j, bytes([kind]))
    r3.u.mem_write(CC + 0x84 + 7 * (12 + j) + 2, bytes([press, release]))
    r3.u.reg_write(UC_ARM_REG_R5, j)
    v = r3.call('tc_snap_cmd_idx')
    return v - (1 << 32) if v >> 31 else v
check('FS8, Snapshot press SNAP 7: 6', cmd_idx(1, 15, 9, 0), 6)
check('FS7, Snapshot release only SNAP 2: 1', cmd_idx(0, 15, 0, 4), 1)
check('FS7, not a Snapshot command: -1', cmd_idx(0, 3, 9, 0), -1)
check('FS7, Snapshot value 2 (not a snapshot): -1', cmd_idx(0, 15, 2, 0), -1)
check('FS7, Snapshot value 11: -1', cmd_idx(0, 15, 11, 0), -1)
from build_tap import THUMBS
def cmd_arrow(j, kind, press, release):
    cmd_idx(j, kind, press, release)
    r3.u.reg_write(UC_ARM_REG_R5, j)
    return r3.call('tc_snap_cmd_arrow')
check('FS8, Snapshot Next: the Snapshot Up picture', cmd_arrow(1, 15, 1, 0), THUMBS[1]['SNAP_NEXT_ID'])
check('FS8, Snapshot release Prev only: the Snapshot Down picture', cmd_arrow(1, 15, 0, 2), THUMBS[1]['SNAP_PREV_ID'])
check('FS8, Snapshot SNAP 3: no arrow', cmd_arrow(1, 15, 5, 0), 0)
check('FS8, not a Snapshot command, value 1: no arrow', cmd_arrow(1, 3, 1, 0), 0)
# the combined switch's beat colour when FS8 holds a Snapshot command: that snapshot's colour, lit (LED palette)
STUBS.update({0x28de0218: 'LED_PAL', 0x28d98c34: 'SNAP_MANAGER'})
for a in (0x28d98c24, 0x28de0218, 0x28d98c34):
    r.u.mem_write(a, b'\x70\x47')
r.extra = dict(getattr(r, 'extra', {}) or {}, CC_GET=0x20005000, LED_PAL=0xabcdef, SNAP_MANAGER=0x2812d46c)
r.u.mem_write(0x20005000 + 0x74 + 13, bytes([15]))
r.u.mem_write(0x20005000 + 0x84 + 7 * 13 + 2, bytes([5, 0]))        # Press SNAP 3
r.u.mem_write(0x2812d46c + 0xc + 2 * 0x278 + 0x26c, bytes([4]))
r.slot7 = 2
r.call('tc_colour', 7, 0x0300ff)
check('colour, FS8 on SNAP 3 (colour 4): its LED colour, lit', ([(c[2], c[3]) for c in r.calls if c[0] == 'LED_PAL'],
      [(c[1], hex(c[2])) for c in r.calls if c[0] == 'LED_COLOUR']), ([(4, 1)], [(7, '0xabcdef')]))
r.u.mem_write(0x2812d46c + 0xc + 2 * 0x278 + 0x26c, bytes([0]))
r.call('tc_colour', 7, 0x0300ff)
check('  no snapshot colour: the blocks\' colour as before', [(c[1], hex(c[2])) for c in r.calls if c[0] == 'LED_COLOUR'], [(7, '0x332211')])
# FS8 holding a Snapshot command: the press selects it; neither a quick 2nd press nor a hold selects it again
r4 = Run()
r4.u.mem_write(0x20005000 + 0x74 + 13, bytes([15]))
r4.u.mem_write(0x20005000 + 0x84 + 7 * 13 + 2, bytes([5, 0]))
check('snapshot FS8: press selects', r4.press(5000), ['TOGGLE', 'TAP_CORE'])
check('  2nd quick press only taps', r4.press(500), ['TAP_CORE'])
r4.press(5000)
r4.call('tc_hold', regs={UC_ARM_REG_R6: 7, UC_ARM_REG_R8: FAKE_OBJ})
check('  hold after a press: no select again, the tuner', [c[0] for c in r4.calls], ['CC_GET', 'VIEW_IS', 'TUNER', 'HOLD_DONE'])
# a box's first line: a word the splitter cut ends with a dot, on a copy (grid mode only); the name itself untouched
SRC_NAME = 0x2000a500
def line1(text, n, grid=True):
    mode(0 if grid else 1)
    u.mem_write(SRC_NAME, text + b'\0')
    r.call('tc_line1_text', 0x2000a600, SRC_NAME, n)
    c = [c for c in r.calls if c[0] == 'SET_TEXT'][0]
    return bytes(u.mem_read(c[2], c[3])), cstr(SRC_NAME) == text
check('first line "Autofilter" cut at 8: "Autofil.", the name kept', line1(b'Autofilter', 8), (b'Autofil.', True))
check('  "Dynamic Room" cut at 6: "Dynam."', line1(b'Dynamic Room', 6)[0], b'Dynam.')
check('  "Dhyana Drive" broken at the space: as it is', line1(b'Dhyana Drive', 6)[0], b'Dhyana')
check('  "Crunch" whole: as it is', line1(b'Crunch', 6)[0], b'Crunch')
check('  outside grid mode: as stock', line1(b'Autofilter', 8, grid=False)[0], b'Autofilt')
mode(0)
sys.exit(1 if fails else 0)
