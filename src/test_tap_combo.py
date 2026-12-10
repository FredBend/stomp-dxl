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
from build_tap import assemble, MCODES, name_hash, SCAM  # noqa: E402
SCAM[:] = [[(0x241, 0x300), (0x242, 0x301)], [0xffffff, 0x181818], 0x300, [0x1ffffff, 0x181818]]   # (test 209: two box pictures' cameras)
MCODES[:] = sorted((name_hash(n), c) for n, c in (('Chorus', 'CH'), ('Triangle Fuzz', 'FUZZ'), ('A Very Long Model Name', 'LR WID')))   # (test 204: the user's codes, by the name's hash)
code, sym = assemble([(0x1e4, 0x241), (0x1c1, 0x242)])
STATE, FAKE_OBJ, ASSIGN, NODE7, STACK, RET = 0x20000000, 0x20001000, 0x20002000, 0x20003000, 0x20010000, 0x30000000
STUBS = {0x28d98c0c: 'GETTER', 0x28dddb6c: 'SETTER', 0x28d98c14: 'ASSIGN', 0x28ddfb70: 'NODE', 0x28dbb308: 'LED_COLOUR',
         0x28dd8ee0: 'TOGGLE', 0x28d9eed4: 'TAP_CORE', 0x28da93ac: 'CLOCK', 0x28d9919c: 'TUNER', 0x28d98ce4: 'VIEW_IS',
         0x28dd7cac: 'BEAT_START', 0x28d98c24: 'HOLD_ASSIGN', 0x28dda2ce: 'HOLD_BACK', 0x28dd9d18: 'HOLD_DONE',
         0x28e25c70: 'GET_VALUE', 0x28e0a824: 'BYPASS_OF',
         0x28e2ae80: 'MLOCK', 0x28e2aef8: 'MUNLOCK', 0x28df00dc: 'USB_GLOBALS', 0x28e26754: 'RESET_ALL'}   # (stubbed from the start: unicorn keeps code it already ran, a later write is not seen)


class Run:
    def __init__(self):
        u = self.u = Uc(UC_ARCH_ARM, UC_MODE_THUMB | UC_MODE_MCLASS)
        u.mem_map(0x28d00000, 0x200000)
        u.mem_map(0x20000000, 0x20000)
        u.mem_map(RET, 0x1000)
        u.mem_map(0x28460000, 0x4000)           # the settings store (vs_guard.s)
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
        for k, v in getattr(self, 'fns', {}).items():   # other slots' functions
            st[4 + 2 * k] = v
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
r.slot7 = 2
# Extra Features > TAP in Stomp Off (user, 2026-12-03, test 157): FS8 a plain Stomp switch, the tempo in Preset mode
r.view4 = 0
TAPSET = {}
def tap_get_value(uc, addr, size, _):           # (GET_VALUE here: only this setting)
    if uc.reg_read(UC_ARM_REG_R0) == 0xf8 and 0xf8 in TAPSET:
        uc.mem_write(uc.reg_read(UC_ARM_REG_R1) + 4, struct.pack('<I', TAPSET[0xf8]))
        uc.reg_write(UC_ARM_REG_R0, 0)
    else:
        uc.reg_write(UC_ARM_REG_R0, 0xfffffffd)
tap_hook = r.u.hook_add(UC_HOOK_CODE, tap_get_value, begin=0x28e25c70, end=0x28e25c70)
TAPSET[0xf8] = 1
check('TAP in Stomp Off: a press only toggles', r.press(5000), ['TOGGLE'])
check('  quick presses too: each toggles, none taps', (r.press(300), r.press(300), r.press(300)), (['TOGGLE'],) * 3)
r.press(3000)
r.call('tc_hold', regs={UC_ARM_REG_R6: 7, UC_ARM_REG_R8: FAKE_OBJ})
check('  hold: its press undone, the tuner', [c[0] for c in r.calls if c[0] != 'HOLD_ASSIGN'], ['TOGGLE', 'VIEW_IS', 'TUNER', 'HOLD_DONE'])
r.press(300)
r.call('tc_hold', regs={UC_ARM_REG_R6: 7, UC_ARM_REG_R8: FAKE_OBJ})
check('  hold after a quick 2nd press: undone too (no run)', [c[0] for c in r.calls if c[0] != 'HOLD_ASSIGN'], ['TOGGLE', 'VIEW_IS', 'TUNER', 'HOLD_DONE'])
check('  the beat: the real state (no TAP switch, its LED left alone)', r.call('tc_state'), STATE)
TAPSET[0xf8] = 5                          # (bits an old test 79 setting may have left)
check('  any other value: On', r.press(3000), ['TOGGLE', 'TAP_CORE'])
TAPSET[0xf8] = 0
check('On again: toggle and tap', r.press(3000), ['TOGGLE', 'TAP_CORE'])
got = r.call('tc_state')
check('  the beat: fake, slot 7 reads TAP', (got != STATE, r.u.mem_read(got + 0x12, 1)[0]), (True, 1))
TAPSET.pop(0xf8)
r.u.hook_del(tap_hook)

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
              0x28d98c34: 'SNAP_MANAGER', 0x28de958c: 'SNAP_CURRENT', 0x28d98c24: 'CC_GET', 0x28d98c1c: 'CONTROLLERS'})
CTRLS = 0x2000c000                          # the parameter controllers (long_press.s): none in use
r.extra = {'CC_GET': 0x20009000, 'CONTROLLERS': CTRLS}
for a in (0x28e2ade0, 0x28e2ae50, 0x28e2af00, 0x28e2adf0, 0x28dcbe54, 0x28de01a8, 0x28dadcec, 0x28e2ad40, 0x28dbb630,
          0x28e2af58, 0x28e2ae18, 0x28e2afa8, 0x28e2b008, 0x28e2b040, 0x28e2ae40, 0x28e2ae78, 0x28e2ade8, 0x28e2ae88,
          0x28dc4730, 0x28dc49ec, 0x28e2aea0, 0x28e2aeb8, 0x28e2aed0, 0x28e2ad90, 0x28e2afc0, 0x28e2afd0, 0x28d98c34,
          0x28de958c, 0x28d98c24, 0x28de8dbc, 0x28de0218, 0x28d98c1c, 0x28e2ae80, 0x28e2aef8):
    u.mem_write(a, b'\x70\x47')
for k in range(6):                         # text y
    for base, y in ((0x228, 136), (0x4a0, 100), (0x718, 146)):
        u.mem_write(VIEW + base + 0x30 * k + 0xc, struct.pack('<I', y - 76 * (k // 3)))
u.mem_write(AT + sym['tc_obj'], struct.pack('<I', OBJ))
print('ok' if u.mem_read(AT + sym['tc_chain_last'], 1)[0] == 0 else 'FAIL',
      'chain row before any read: Off (the default since RC8)')
SETTINGS = {0xf7: 1}                                # GET_VALUE answers from the start (tc_chain_on keeps the last read);
                                                    # the chain row On for the tests written with it (Off from test 136)
def early_get_value(uc, addr, size, _):
    sid, out = uc.reg_read(UC_ARM_REG_R0), uc.reg_read(UC_ARM_REG_R1)
    if sid in SETTINGS:
        uc.mem_write(out + 4, struct.pack('<I', SETTINGS[sid]))
        uc.reg_write(UC_ARM_REG_R0, 0)
    else:
        uc.reg_write(UC_ARM_REG_R0, 0xfffffffd)
u.hook_add(UC_HOOK_CODE, early_get_value, begin=0x28e25c70, end=0x28e25c70)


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
NOT_EXTRA = lambda w: w in (VIEW + 0xb90, AT + sym['bpm_note']) or AT + sym['tc_badge'] <= w < AT + sym['tc_badge_digit'] \
    or AT + sym['tc_chain'] <= w < AT + sym['tc_chain'] + 13 * 0x4c     # (the badge's widgets: Play View's camera too)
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
SETTINGS = {0xf7: 1}                                # GET_VALUE (ID, out): the menu's virtual settings (menu_xl.py): the
                                                    # chain row On (1, RC8) for the tests before the Chain Row ones
def get_value_hook(uc, addr, size, _):
    sid, out = uc.reg_read(UC_ARM_REG_R0), uc.reg_read(UC_ARM_REG_R1)
    if sid in SETTINGS:
        uc.mem_write(out + 4, struct.pack('<I', SETTINGS[sid]))
        uc.reg_write(UC_ARM_REG_R0, 0)
    else:
        uc.reg_write(UC_ARM_REG_R0, 0xfffffffd)        # -3: an ID no settings function knows
# (the GET_VALUE hook is early_get_value, installed above)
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
        r3 = uc.reg_read(UC_ARM_REG_R3)            # (a snapshot box's name line, 74 px: 7 characters here)
        uc.mem_write(r1, (s[:14] if r2 == 5 else s[:7] if r3 == 74 else s) + b'\0')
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
u.mem_write(AT + sym['tc_play_on'], b'\x01')   # Play View on (the VIEW button's flag): the preset name small, top line
u.mem_write(FIT_SRC, b'ABCDEFGHIJKLMNOP\0')
r.call('tc_fit', FIT_SRC, FIT_DST, 5, 320)
check('Play View: name fitted in 21 Regular to its room, set in that font, on the top line between tempo and number',
      ([c[3] for c in r.calls if c[0] == 'NAME_FIT'], [c[2] for c in r.calls if c[0] == 'FONT' and c[1] == VIEW + 0xacc],
       [(c[2], c[3]) for c in r.calls if c[0] == 'TEXT_POS' and c[1] == VIEW + 0xacc]), ([1], [1], [(154, 238)]))
u.mem_write(AT + sym['tc_play_on'], b'\x00')
r.call('tc_fit', FIT_SRC, FIT_DST, 5, 320)
check('Play View Off again: 28 Lite, centred', ([c[2] for c in r.calls if c[0] == 'FONT' and c[1] == VIEW + 0xacc],
      [(c[2], c[3]) for c in r.calls if c[0] == 'TEXT_POS' and c[1] == VIEW + 0xacc]), ([3], [(160, 197)]))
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
check('badge, normal view (test 123, the stock look): no tag picture, no digit text',
      ([c for c in r.calls if c[0] == 'SET_IMAGE' and c[1] == badge], [c for c in r.calls if c[0] == 'SET_TEXT']), ([], []))
check('  stock icon shown, badge and bar hidden', ([(c[0], c[1] == VIEW + 0x14, c[2]) for c in r.calls if c[0] in ('IMG_VIS', 'TEXT_VIS')],
      [c[2] for c in r.calls if c[0] == 'RECT_VIS']), ([('IMG_VIS', True, 1), ('TEXT_VIS', False, 0), ('IMG_VIS', False, 0), ('TEXT_VIS', False, 0), ('TEXT_VIS', False, 0), ('TEXT_VIS', False, 0)], [0, 0]))  # (+ the digit's and the name's shadows)
r.call('tc_badge_update', 0)                                                                 # (the last two: Play View's name, Off)
check('outside grid: stock icon back, badge and bar hidden', ([(c[0], c[1] == VIEW + 0x14, c[2]) for c in r.calls if c[0] in ('IMG_VIS', 'TEXT_VIS')],
      [c[2] for c in r.calls if c[0] == 'RECT_VIS']), ([('IMG_VIS', True, 1), ('TEXT_VIS', False, 0), ('IMG_VIS', False, 0), ('TEXT_VIS', False, 0), ('TEXT_VIS', False, 0), ('TEXT_VIS', False, 0)], [0, 0]))  # (+ the digit's and the name's shadows)
# (the second and third RECT_VIS: Play View's tile and L upright, hidden)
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
r3.extra = {'CC_GET': 0x20005000, 'SNAP_MANAGER': 0x20008000}   # (a manager with no footswitch entries)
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
r4.extra = {'SNAP_MANAGER': 0x20008000}
r4.u.mem_write(0x20005000 + 0x74 + 13, bytes([15]))
r4.u.mem_write(0x20005000 + 0x84 + 7 * 13 + 2, bytes([5, 0]))
check('snapshot FS8: press selects', r4.press(5000), ['TOGGLE', 'TAP_CORE'])
check('  2nd quick press only taps', r4.press(500), ['TAP_CORE'])
r4.press(5000)
r4.call('tc_hold', regs={UC_ARM_REG_R6: 7, UC_ARM_REG_R8: FAKE_OBJ})
check('  hold after a press: no select again, the tuner', [c[0] for c in r4.calls if c[0] != 'SNAP_MANAGER'], ['CC_GET', 'VIEW_IS', 'TUNER', 'HOLD_DONE'])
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
# the tempo's place (test 119): right of the chain row in grid mode, right-aligned on 311 from its width; Play View's top
# right; the top left in the other modes. Erased before it is set and placed; placed again only when it moves
STUBS.update({0x28e2adf8: 'TEXT_WIDTH', 0x28d994cc: 'EXTRNL', 0x28e2afa8: 'IMG_VIS', 0x28e2aef0: 'TEXT_ERASE'})
for a in (0x28e2adf8, 0x28d994cc, 0x28e2aef0):
    u.mem_write(a, b'\x70\x47')
BPM_W = AT + sym['bpm_widget']
bpm_width = [30]
def width_hook(uc, addr, size, _):
    if addr == 0x28e2adf8:
        uc.mem_write(uc.reg_read(UC_ARM_REG_R0), struct.pack('<I', bpm_width[0]))
    elif addr == 0x28d994cc:
        uc.reg_write(UC_ARM_REG_R0, 0)
u.hook_add(UC_HOOK_CODE, width_hook, begin=0x28d994cc, end=0x28e2adf8)
def text_pos_hook(uc, addr, size, _):      # the stub keeps the place, as the widget does (x at +8, y at +0xc)
    if addr == 0x28e2af00:
        w = uc.reg_read(UC_ARM_REG_R0)
        if w == BPM_W:
            uc.mem_write(w + 8, struct.pack('<II', uc.reg_read(UC_ARM_REG_R1), uc.reg_read(UC_ARM_REG_R2)))
u.hook_add(UC_HOOK_CODE, text_pos_hook, begin=0x28e2af00, end=0x28e2af00)
def bpm_places():
    r.call('tc_bpm_pre', 0x2000a700)
    names = [c[0] for c in r.calls if c[0] in ('TEXT_ERASE', 'SET_TEXT', 'TEXT_POS')]
    return ([(c[2], c[3]) for c in r.calls if c[0] == 'TEXT_POS' and c[1] == BPM_W],
            [(c[2], c[3]) for c in r.calls if c[0] == 'IMG_POS' and c[1] == AT + sym['bpm_note']],
            [c[2] for c in r.calls if c[0] == 'FONT' and c[1] == BPM_W],
            'TEXT_POS' in names and names.index('SET_TEXT') < names.index('TEXT_ERASE') < len(names) - 1 - names[::-1].index('TEXT_POS'))
mode(0)
bpm_places()
mode(1)
bpm_places()
mode(0)
check('tempo, grid mode: the top left in every view (test 142), 28 Lite, the note before it', bpm_places()[:3],
      ([], [], []))
u.mem_write(AT + sym['tc_play_on'], b'\x01')
check('  Play View: the top left too, 21 Regular, the note by its digits', bpm_places()[:3], ([(14, 238)], [(2, 234)], [1]))
bpm_width[0] = 30
check('  three digits: not moved (its left edge fixed)', bpm_places()[:2], ([], []))
bpm_width[0] = 20
u.mem_write(AT + sym['tc_play_on'], b'\x00')
check('  back to the normal view: 28 Lite, same place', bpm_places()[:3], ([(14, 238)], [(2, 232)], [3]))
mode(1)
check('  Preset mode: the same', bpm_places()[:3], ([], [], []))
mode(0)# the badge group at every paint (test 122): only the members shown marked to be drawn again; a hidden one's erase blacked
# where it was (test 121: Play View's hidden tile over the normal view's name)
B = AT + sym['tc_badge']
MEMBERS = {'img': (0, 0x20, 0x24), 'text': (0x4c, 0x2c, 0x7c), 'bar': (0xa8, 0x18, 0xc4), 'sn': (0xec, 0x2c, 0x11c),
           'tile': (0x15c, 0x18, 0x178), 'corner': (0x1a0, 0x18, 0x1bc), 'cam': (0x1e4, 0x20, 0x208),
           'snsh': (0x230, 0x2c, 0x260), 'dsh': (0x2a0, 0x2c, 0x2d0)}   # (+ the shadows: user, 2026-12-03)
for w, p, n in MEMBERS.values():
    u.mem_write(B + w + p, struct.pack('<I', B + n))
    u.mem_write(B + w + {0x20: 0xc, 0x2c: 8, 0x18: 4}[p], struct.pack('<I', 5))   # placed (test 228: one at (0, 0) not erased)
for a in (VIEW + 0x14 + 0x20, VIEW + 0xb90 + 0x20):
    u.mem_write(a, b'\0' * 4)
def marked(play, tile_shown, bar_shown):
    u.mem_write(AT + sym['tc_play_on'], bytes([play]))
    u.mem_write(B + 0x15c + 0x15, bytes([tile_shown]))
    u.mem_write(B + 0xa8 + 0x15, bytes([bar_shown]))
    for w, p, n in MEMBERS.values():
        u.mem_write(B + n + 0x24, b'\0')
    r.call('tc_badge_paint', 0x2000a700, 1)
    return sorted(k for k, (w, p, n) in MEMBERS.items() if u.mem_read(B + n + 0x24, 1)[0])
mode(0)
check('badge group at every paint, normal view (the stock icon now): none of ours', marked(0, 0, 1), [])
check('  Play View: camera, digit, name, tile', marked(1, 1, 0), ['cam', 'dsh', 'sn', 'snsh', 'text', 'tile'])
check('  Play View, no colour: no tile', marked(1, 0, 0), ['cam', 'dsh', 'sn', 'snsh', 'text'])
mode(1)
check('  outside the grid: nothing', marked(0, 0, 0), [])
mode(0)
# the stock snapshot icon drawn again after the name, in the normal view (test 124: the name, 6 px higher, covered its foot)
STUBS[0x28e2b000] = 'IMG_DRAW'
ICON_NODE = 0x2000a800
u.mem_write(VIEW + 0x14 + 0x20, struct.pack('<I', ICON_NODE))
def icon_redrawn(play, name_dirty):
    u.mem_write(AT + sym['tc_play_on'], bytes([play]))
    u.mem_write(ICON_NODE + 0x24, b'\0')
    u.mem_write(VIEW + 0xacc + 0x2c, struct.pack('<I', PNODE))
    u.mem_write(PNODE + 0x24, bytes([name_dirty]))
    r.call('tc_badge_paint', 0x2000a700, 1)
    r.call('tc_badge_paint', 0x2000a700, 0)
    return [c[0] for c in r.calls if c[0] == 'IMG_DRAW' and c[3] == VIEW + 0x14]
check('icon, normal view, name drawn: drawn again after it', icon_redrawn(0, 1), ['IMG_DRAW'])
check('  name not drawn: not', icon_redrawn(0, 0), [])
check('  Play View (icon hidden): not', icon_redrawn(1, 1), [])
u.mem_write(VIEW + 0x14 + 0x20, b'\0' * 4)
u.mem_write(PNODE + 0x24, b'\0')
u.mem_write(AT + sym['tc_play_on'], b'\0')
# a footswitch calling several snapshots (HX Edit: its Snapshot command's value saved in each snapshot; user's FS cycling
# 1 -> 2 -> 3, test 127): its LED and box show the current snapshot when the switch calls it from some snapshot, else the
# one it calls next (stock); a folded corner on its box in grid mode
CC, MGR = 0x20005000, 0x2812d46c
u.mem_write(CC, bytes(0x200))
u.mem_write(0x28dec71c, b'\x70\x47')
u.mem_write(AT + sym['snaps_data'], b'\0\0')
STUBS[0x28dec71c] = 'CC_VALUE'
def cc_value_hook(uc, addr, size, _):
    s, p = uc.reg_read(UC_ARM_REG_R1), uc.reg_read(UC_ARM_REG_R2)
    uc.reg_write(UC_ARM_REG_R0, uc.mem_read(CC + 0x84 + 7 * s + p, 1)[0])
u.hook_add(UC_HOOK_CODE, cc_value_hook, begin=0x28dec71c, end=0x28dec71c)
ENTRY = {7: 0, 13: 1}                       # footswitch entries: FS2 (CC slot 7), FS8 (13)
u.mem_write(MGR + 0xa02, bytes([2]))
def fs_snaps(slot, values):
    """The switch's Snapshot command, its Press value in snapshots 1..4 (3..10 = snapshot 1..8; 1 next; 0 none)."""
    u.mem_write(CC + 0x74 + slot, bytes([15 if any(values) else 0]))
    for i, v in enumerate(values):
        e = MGR + 0xc + 0x278 * i + 0x1e8 + 9 * ENTRY[slot]
        u.mem_write(e, bytes([slot, 0, 0, v, 0]))
def current(i):
    u.mem_write(MGR + 0xa03, bytes([i]))
    for slot in ENTRY:                      # the live values: the current snapshot's (select applies them)
        e = MGR + 0xc + 0x278 * i + 0x1e8 + 9 * ENTRY[slot]
        u.mem_write(CC + 0x84 + 7 * slot + 2, bytes(u.mem_read(e + 3, 2)))
fs_snaps(7, [4, 5, 3, 0])                   # 1 -> 2, 2 -> 3, 3 -> 1
fs_snaps(13, [0, 0, 0, 0])
current(1)
check('FS calling 1, 2, 3 by snapshot, current 2: LED / box take snapshot 2 (stock: 3, the next)',
      r.call('tc_snap_press', CC, 7, 2), 4)
current(0)
check('  current 1: snapshot 1', r.call('tc_snap_press', CC, 7, 2), 3)
current(3)
fs_snaps(7, [4, 5, 3, 5])                   # snapshot 4 (called from another switch): this one calls 2 from there
current(3)
check('  current 4, which it never calls: the one it calls next, as stock (dim)', r.call('tc_snap_press', CC, 7, 2), 5)
fs_snaps(7, [1, 1, 1, 1])
current(1)
check('  Next: stock', r.call('tc_snap_press', CC, 7, 2), 1)
fs_snaps(13, [6, 4, 5, 6])
current(2)
check('  FS8 (extra box, its LED colour): snapshot 3 while current', r.call('tc_snap_cmd_idx', regs={UC_ARM_REG_R5: 1}), 2)
current(0)
check('  FS8: snapshot 1, not called: the next, 4', r.call('tc_snap_cmd_idx', regs={UC_ARM_REG_R5: 1}), 3)
fs_snaps(13, [0, 0, 0, 0])
# test 305 (long_press.s cy_target): the hold of a switch that cycles calls the previous snapshot of its cycle; from one
# out of it, the one before T (the click's target); no cycle: none (-1)
def prev_of(values, cur):
    fs_snaps(7, values)
    current(cur)
    return r.call('cy_target', 1) - (1 << 32 if r.call('cy_target', 1) >= 1 << 31 else 0)
check('test 305: hold = previous: 1-2-3 from 2 -> 1, from 1 -> 3; from 4 (out, T 3) -> 2; cycle 1-2 from 1 -> 2; '
      'one snapshot only: none (test 309: cycle 1-2 from 1, the same as the click: none, the twin\'s hold)',
      [prev_of([4, 5, 3, 0], 1), prev_of([4, 5, 3, 0], 0), prev_of([4, 5, 3, 5], 3),
       prev_of([4, 3, 0, 0], 0), prev_of([4, 0, 0, 0], 0)], [0, 2, 1, -1, -1])
fs_snaps(7, [0, 0, 0, 0])
fs_snaps(7, [0, 0, 0, 0])
# test 308 (user): a cycle's hold on the virtual bar: "category" 32 + snapshot -> its number, its colour (the tile's),
# grey none; its kind (3) dimmed
u.mem_write(MGR + 0xc + 0x278 * 2 + 0x26c, bytes([4]))
rgb3 = struct.unpack('<I', u.mem_read(AT + sym['tc_bar_rgb'] + 4 * 3, 4))[0]
num = r.call('bar_abbr', 32 + 2)
KB = AT + sym['tc_hold_kb']
kb_was = bytes(u.mem_read(KB, 2))
u.mem_write(KB, b'\x03\x00')
check('test 308: snapshot 3\'s bar: "3", its colour (4: tc_bar_rgb[3]), snapshot 2 (none): grey; kind 3 dimmed',
      (cstr(num), r.call('tc_cat_colour', 32 + 2) == rgb3, hex(r.call('tc_cat_colour', 32 + 1)), r.call('tc_ear_state', 0)),
      (b'3', True, '0xb4b4b4', 2))
u.mem_write(KB, kb_was)
u.mem_write(MGR + 0xc + 0x278 * 2 + 0x26c, bytes([0]))
# test 309 (user): FS2's kept answer EAR_SNAP_ANY: live, the snapshot its hold calls (kind 3); a cycle of two from
# inside it: its twin's bar (picture, kind and block) back
HOK, TWIN = AT + sym['tc_hold_ok'], AT + sym['tc_hold_twin']
hok_was, kb1_was = bytes(u.mem_read(HOK, 28)), bytes(u.mem_read(KB + 2, 2))
EAR_SNAP = 100 + 2 + 32                     # (EAR_ID 100 here: CAM_BASE 0 in the tests)
u.mem_write(TWIN + 4, struct.pack('<HH', 0x0501, 1234))
def hold_c(values, cur):
    fs_snaps(7, values)
    current(cur)
    u.mem_write(HOK + 8 + 2, struct.pack('<H', EAR_SNAP + 8))
    u.mem_write(HOK + 24, struct.pack('<I', r.call('lp_cc_sign')))
    u.mem_write(HOK, b'\x01')
    return r.call('tc_ear_hold_c', 1), bytes(u.mem_read(KB + 2, 2)).hex()
check('test 309: FS2 cycling 1-2-3 from 2: snapshot 1\'s bar (kind 3); cycle 1-2 from 1: its twin\'s (picture, kind, block)',
      [hold_c([4, 5, 3, 0], 1), hold_c([4, 3, 0, 0], 0)], [(EAR_SNAP + 0, '0300'), (1234, '0105')])
u.mem_write(HOK, hok_was)
u.mem_write(KB + 2, kb1_was)
fs_snaps(7, [0, 0, 0, 0])
for k in (0, 3, 4, 5):                      # (every box gets marked when a corner or a flash's tile goes: no node left over from above)
    u.mem_write(VIEW + 0x60 + 0x24 * k + 0x20, b'\0' * 4)
    for t in range(3):
        u.mem_write(VIEW + 0x228 + 0x278 * t + 0x30 * k + 0x2c, b'\0' * 4)
for j in range(2):
    for off in (0x20, 0x24 + 0x2c, 0x54 + 0x2c, 0x84 + 0x2c):
        u.mem_write(AT + sym['tc_extra'] + 0x180 * j + off, b'\0' * 4)
# the folded corners
EARS = AT + sym['tc_ears']
def ear_pos_hook(uc, addr, size, _):
    w = uc.reg_read(UC_ARM_REG_R0)
    if EARS <= w < EARS + 16 * 0x4c:
        uc.mem_write(w + 0xc, struct.pack('<II', uc.reg_read(UC_ARM_REG_R1), uc.reg_read(UC_ARM_REG_R2)))
u.hook_add(UC_HOOK_CODE, ear_pos_hook, begin=0x28e2ae50, end=0x28e2ae50)
BOXN = 0x2000b000                           # box 1's nodes: picture, three texts
u.mem_write(VIEW + 0x60 + 0x24 + 0xc, struct.pack('<II', 81, 127))
u.mem_write(VIEW + 0x60 + 0x24 + 0x20, struct.pack('<I', BOXN))
for t in range(3):
    u.mem_write(VIEW + 0x228 + 0x278 * t + 0x30 + 0x2c, struct.pack('<I', BOXN + 0x40 * (t + 1)))
def ear_calls(grid):
    r.call('tc_ear_stale')                 # (as a footswitch apply does: the long-press corners worked out anew)
    r.call('tc_ear_update', grid)
    return [(c[0], (c[1] - EARS) // 0x4c, c[2], c[3]) if c[0] == 'IMG_POS' else (c[0], (c[1] - EARS) // 0x4c, c[2])
            for c in r.calls if c[0] in ('IMG_POS', 'IMG_VIS')]
def box_marks():
    return [u.mem_read(BOXN + 0x40 * i + 0x24, 1)[0] for i in range(4)]
for i in range(4):
    u.mem_write(BOXN + 0x40 * i + 0x24, b'\0')
fs_snaps(7, [4, 5, 3, 0])                   # FS2 = box 1
check('corner: FS2 with two snapshots, grid: at its box\'s top right, shown', ear_calls(1),
      [('IMG_POS', 1, 139, 127), ('IMG_VIS', 1, 1), ('IMG_POS', 9, 81, 127), ('IMG_VIS', 9, 1)])   # (20 px corners: test 161;
      # tests 306, 310: ear 9, its top LEFT corner, the hold's previous snapshot)
check('  again: nothing set (no repaint)', ear_calls(1), [])
u.mem_write(VIEW + 0x60 + 0x24 + 0x10, struct.pack('<I', 120))
check('  its box moved: moved with it', ear_calls(1), [('IMG_POS', 1, 139, 120), ('IMG_POS', 9, 81, 120)])
check('  its box not marked', box_marks(), [0, 0, 0, 0])
def ear_size(v):                            # Extra Features > Corners Size (box_ear.s, user 2026-12-03): None no menu value
    if v is None:
        SETTINGS.pop(0xf5, None)
    else:
        SETTINGS[0xf5] = v
    r.call('tc_ear_size_read')
    got = ear_calls(1)
    return got, [c[2] for c in r.calls if c[0] == 'SET_IMAGE']
small = ear_size(2)
check('  Corners Size Small: 14 px, 6 further right, its picture set (2 sizes further)', small[0], [('IMG_POS', 1, 145, 120)])
large = ear_size(None)
check('  no value: Large again, 20 px, the picture 22 before (11 per size since test 219: per colour, then grey)',
      (large[0], large[1][0] - small[1][0]), ([('IMG_POS', 1, 139, 120)], -22))
check('  Medium: 17 px, 26 after Large', (ear_size(1)[0], ear_size(1)[1]), ([('IMG_POS', 1, 142, 120)], []))
check('  out of range (7): Large', ear_size(7)[0], [('IMG_POS', 1, 139, 120)])
u.mem_write(CC + 0x84 + 7 * 7 + 2, bytes([4, 0]))             # the next press: snapshot 2, colour 6 (test 219)
u.mem_write(MGR + 0xc + 0x278 * 1 + 0x26c, bytes([6]))
coloured = ear_size(None)[1]
cur0 = u.mem_read(MGR + 0xa03, 1)
u.mem_write(MGR + 0xa03, b'\x03')                              # snapshot 4 current, not in FS2's cycle: its box shows
u.mem_write(MGR + 0xc + 0x278 * 2 + 0x26c, bytes([8]))         # snapshot 2 (dim), the corner the one after: 3 (colour 8)
ahead = ear_size(None)[1]
u.mem_write(MGR + 0xc + 0x278 * 2 + 0x26c, bytes([0]))
u.mem_write(MGR + 0xa03, bytes(cur0))
check('  the box showing the next press\'s snapshot (dim): the corner one step further in the cycle (test 223)',
      ahead[0] - large[1][0], -3)
u.mem_write(MGR + 0xc + 0x278 * 1 + 0x26c, bytes([0]))
grey = ear_size(None)[1]
u.mem_write(CC + 0x84 + 7 * 7 + 2, bytes([0, 0]))
check('  the fold in the colour of the snapshot the next press calls (colour 6: picture 5 of its size), grey (10) for '
      'none (test 219)', (coloured[0] - large[1][0], grey), (-5, large[1][:1]))
fs_snaps(7, [4, 4, 4, 4])
fs_snaps(7, [4, 3, 4, 0])                   # (test 307, user) a cycle of two, the current one (1) in it: the right corner
cur1 = bytes(u.mem_read(MGR + 0xa03, 1))     # hidden, the left one kept; from snapshot 3, out of it: both
current(0)
two_in = ear_calls(1)
current(2)
two_out = ear_calls(1)
u.mem_write(MGR + 0xa03, cur1)
fs_snaps(7, [4, 5, 3, 0])
ear_calls(1)
check('test 310: cycle of two, from inside it: the right corner alone (no hold); from out of it: the left alone',
      ([c for c in two_in if c[0] == 'IMG_VIS'], [c for c in two_out if c[0] == 'IMG_VIS']),
      ([('IMG_VIS', 9, 0)], [('IMG_VIS', 1, 0), ('IMG_VIS', 9, 1)]))
fs_snaps(7, [4, 4, 4, 4])
check('  one snapshot now: hidden', ear_calls(1), [('IMG_VIS', 1, 0), ('IMG_VIS', 9, 0)])
check('  its box painted again (picture, texts)', box_marks(), [1, 1, 1, 1])
fs_snaps(7, [4, 5, 3, 0])
ear_calls(1)
check('  outside the grid: hidden', ear_calls(0), [('IMG_VIS', 1, 0), ('IMG_VIS', 9, 0)])
fs_snaps(13, [4, 5, 0, 0])
u.mem_write(AT + sym['tc_override'] + 1, b'\0\0')
check('  grid again: FS2\'s shown (same place), FS8 not showing its snapshot box: none', ear_calls(1), [('IMG_VIS', 1, 1), ('IMG_VIS', 9, 1)])
# the paint: an ear over a box being painted is marked too
EAR1 = EARS + 0x4c
u.mem_write(EAR1 + 0x1d, b'\x01')
u.mem_write(EAR1 + 0x20, struct.pack('<I', EAR1 + 0x24))
def ear_pre(box_dirty):
    u.mem_write(EAR1 + 0x24 + 0x24, b'\0')
    u.mem_write(BOXN + 0x24, bytes([box_dirty]))
    for i in range(1, 4):
        u.mem_write(BOXN + 0x40 * i + 0x24, b'\0')
    r.call('tc_ear_pre', 0x2000a700)
    return u.mem_read(EAR1 + 0x24 + 0x24, 1)[0], len([c for c in r.calls if c[0] == 'IMG_ERASE'])
STUBS[0x28e2ad70] = 'IMG_ERASE'
check('  paint, its box marked: the corner marked and erased, alone (only marked ones: test 145)', ear_pre(1), (1, 1))
check('  its box not marked: nor the corner, no erase', ear_pre(0), (0, 0))
# Play View's cycle dots (user, 2026-12-02): the current snapshot in a footswitch's cycle -> a dot per snapshot of it
DOTS = AT + sym['tc_dots']
u.mem_write(0x28de02f8, b'\x70\x47')
STUBS[0x28de02f8] = 'SCREEN_PAL'
r.extra = dict(r.extra, SCREEN_PAL=0x123456, SNAP_MANAGER=MGR)
u.mem_write(AT + sym['tc_override'] + 1, b'\0\0')
fs_snaps(7, [4, 5, 3, 0])                   # FS2: 1 -> 2 -> 3 -> 1
for i, c in enumerate([0, 7, 5, 2]):        # colours: snapshot 1 none
    u.mem_write(MGR + 0xc + 0x278 * i + 0x26c, bytes([c]))
pal = []
def dots(grid=1):
    r.call('tc_dots_update', grid)
    out = {}
    for c in r.calls:
        if c[0] in ('RECT_SIZE', 'RECT_POS', 'RECT_COLOUR', 'RECT_VIS') and DOTS <= c[1] < DOTS + 72 * 0x44:
            out.setdefault((c[1] - DOTS) // 0x44, []).append((c[0], c[2]) if c[0] in ('RECT_COLOUR', 'RECT_VIS')
                                                           else (c[0], c[2], c[3]))
    pal[:] = [c[2:] for c in r.calls if c[0] == 'SCREEN_PAL']
    return out, r.call('tc_dots_room')
def dot(k, cx, w, rgb):                     # a round dot (user, 2026-12-03): rects k, k + 8, k + 16 (wide, tall, square)
    cut = 3 if w >= 14 else 2 if w >= 8 else 1   # (test 160: 10 / 16, outlines 12 / 18, 18 apart; the others rings)
    return {j: [('RECT_SIZE', rw, rh), ('RECT_POS', cx - rw // 2, 192 + rh // 2), ('RECT_COLOUR', rgb), ('RECT_VIS', 1)]
            for j, rw, rh in ((k, w, w - 2 * cut), (k + 8, w - 2 * cut, w), (k + 16, w - 2, w - 2))}
u.mem_write(AT + sym['tc_play_on'], b'\x01')
mode(0)
current(1)
check('dots, Play View, snapshot 2 in FS2\'s cycle 1-2-3: three round dots by the camera, each outlined in black (test 129: a light blue dot on a green tile; no strip since test 156), 2 big and white, 1 grey (none), 3 '
      'in its colour; the name\'s room 64 px less', dots(),
      ({**dot(0, 204, 18, 0), **dot(1, 224, 18, 0), **dot(2, 244, 18, 0),          # (test 164: all 16, 20 apart)           # their black outlines (no strip: test 156)
        **dot(24, 204, 16, 0x808080), **dot(25, 224, 16, 0xffffff), **dot(26, 244, 16, 0x123456),   # (the current
                                    # one white, whatever its tile: test 302's tile ink dropped, user, test 304)
        **dot(48, 204, 12, 0), **dot(50, 244, 12, 0)}, 64))   # (rings: black inside, 2 px less all round; the current one filled)
check('  palette asked for snapshot 3\'s colour, lit', pal, [(5, 1)])
for j in (48, 56, 64):                      # (dot 0's black inside shown)
    u.mem_write(DOTS + j * 0x44 + 0x15, b'\x01')
current(0)
got = dots()[0]
check('  snapshot 1 now: its ring filled (black inside hidden), snapshot 2\'s a ring', ([got.get(j) for j in (48, 56, 64)],
      [got[j][0] for j in (49, 57, 65)], got[24][2], got[25][2]), ([[('RECT_VIS', 0)]] * 3, [('RECT_SIZE', 12, 8),
      ('RECT_SIZE', 8, 12), ('RECT_SIZE', 10, 10)], ('RECT_COLOUR', 0xffffff), ('RECT_COLOUR', 0x123456)))
for j in (48, 56, 64, 49, 57, 65):
    u.mem_write(DOTS + j * 0x44 + 0x15, b'\x00')
current(1)
dots()
SETTINGS[0xf3] = 1                          # Extra Features > Cycle Dots Small (user, 2026-12-03)
r.call('tc_dots_read')
got = dots()
check('  Cycle Dots Small: the waiting ones 10 px, 18 apart; the name\'s room 58 px less', ({j: got[0][j] for j in
      (0, 1, 2, 24, 25, 26)}, got[1]), ({j: v for j, v in {**dot(0, 209, 12, 0), **dot(1, 227, 18, 0), **dot(2, 245, 12, 0),
      **dot(24, 209, 10, 0x808080), **dot(25, 227, 16, 0xffffff), **dot(26, 245, 10, 0x123456)}.items()
      if j in (0, 1, 2, 24, 25, 26)}, 58))
SETTINGS.pop(0xf3)
r.call('tc_dots_read')
dots()
u.mem_write(DOTS + 0x44 + 0x15, b'\x01')    # (dot 1 and the strip shown)
u.mem_write(DOTS + 25 * 0x44 + 0x15, b'\x01')
current(3)
check('  snapshot 4, in no cycle: hidden, the strip too, the room back', dots(), ({1: [('RECT_VIS', 0)], 25: [('RECT_VIS', 0)]}, 0))
current(1)
u.mem_write(AT + sym['tc_play_on'], b'\x00')
check('  normal view: none', dots()[1], 0)
fs_snaps(7, [0, 0, 0, 0])
# the bottom right corner: FS1..FS6 whose hold toggles its virtual twin's blocks (user, 2026-12-02: FS3 / FS11)
u.mem_write(AT + sym['tc_play_on'], b'\x00')
mode(0)
BOX2 = VIEW + 0x60 + 0x24 * 2
u.mem_write(BOX2 + 0xc, struct.pack('<II', 161, 127))
u.mem_write(ASSIGN + 0x20 + 2 * 32, struct.pack('<I', ASSIGN + 0x20 + 2 * 32))   # FS3: no block of its own (an empty list)
NODE0 = CTRLS + 0xdc
def virtual(cc, block=5, kind=2):
    u.mem_write(NODE0, bytes(0x48))
    if cc:
        u.mem_write(NODE0 + 0x10, bytes([0xb]))
        u.mem_write(NODE0 + 0x14, struct.pack('<I', cc))
        u.mem_write(NODE0 + 0x28, bytes([kind]))
        u.mem_write(NODE0 + 0x2c, struct.pack('<I', block))
for a in (0x28d95248, 0x28e15514):
    u.mem_write(a, b'\x70\x47')
STUBS.update({0x28d95248: 'TONE', 0x28e15514: 'BLOCK_CAT'})
block_cat = [0x55]
def block_cat_hook(uc, addr, size, _):
    uc.mem_write(uc.reg_read(UC_ARM_REG_R3), bytes([block_cat[0]]))
u.hook_add(UC_HOOK_CODE, block_cat_hook, begin=0x28e15514, end=0x28e15514)
EAR_ID = sym.get('EAR_ID')
r.fns = {1: 2, 2: 2}                        # FS2, FS3: Stomp switches
virtual(0)
u.mem_write(ASSIGN + 0x20 + 1 * 32, struct.pack('<I', ASSIGN + 0x20 + 1 * 32))   # FS2: no block of its own either
ear_calls(1)                                # (the top corners' leftovers)
# the virtual footswitch's bar at the box's foot (test 169, user 2026-12-03: the bottom corner, even hollow, too little
# seen): filled in the virtual block's colour when on (or its parameter at Max), hollow when off; a black outline
bypassed = [0]                              # BYPASS_OF (tone, block, &bypassed): the virtual block's state (test 167)
u.hook_add(UC_HOOK_CODE, lambda uc, a, s, _: uc.mem_write(uc.reg_read(UC_ARM_REG_R2), bytes([bypassed[0]])),
           begin=0x28e0a824, end=0x28e0a824)
TBARS = AT + sym['tc_bars']
def bar_calls():
    out = {}
    for c in r.calls:
        if c[0] in ('RECT_SIZE', 'RECT_POS', 'RECT_COLOUR', 'RECT_VIS') and TBARS <= c[1] < TBARS + 56 * 0x44:
            out.setdefault((c[1] - TBARS) // 0x44, []).append((c[0], c[2]) if c[0] in ('RECT_COLOUR', 'RECT_VIS')
                                                             else (c[0], c[2], c[3]))
    return out
def bars():
    r.call('tc_ear_stale')
    r.call('tc_ear_update', 1)
    return bar_calls()
def cat_rgb(c):
    return struct.unpack('<I', u.mem_read(AT + sym['tc_cat_rgb'] + 4 * c, 4))[0]
def ring_on(rgb):                           # the On ring: black on a light colour (luma >= 140, test 180), white else
    return 0 if (77 * (rgb >> 16) + 150 * (rgb >> 8 & 255) + 29 * (rgb & 255)) >= 140 << 8 else 0xffffff
def half(rgb):
    return rgb >> 1 & 0x7f7f7f
def bar(k, x, top, rgb, on, h=10):          # rects 7k (outline), + 1 (ring), + 2 (inside), + 3 (gloss), + 4 (shade), + 5 (gauge); + 6 the snapshot band
    x += 4                                  # (x: the box's left + 4; the bar 8 px in since test 180, 62 px wide)
    hi = h - 4
    out = {7 * k: [('RECT_SIZE', 66, h + 4), ('RECT_POS', x - 2, top + 2), ('RECT_COLOUR', 0), ('RECT_VIS', 1)],
           7 * k + 1: [('RECT_SIZE', 62, h), ('RECT_POS', x, top), ('RECT_COLOUR', ring_on(rgb) if on else rgb), ('RECT_VIS', 1)],
           7 * k + 2: [('RECT_SIZE', 58, hi), ('RECT_POS', x + 2, top - 2), ('RECT_COLOUR', rgb if on else 0), ('RECT_VIS', 1)]}
    if on:
        out[7 * k + 3] = [('RECT_SIZE', 58, hi // 3), ('RECT_POS', x + 2, top - 2), ('RECT_COLOUR', half(rgb) + 0x808080),
                          ('RECT_VIS', 1)]
        out[7 * k + 4] = [('RECT_SIZE', 58, hi // 4), ('RECT_POS', x + 2, (top - h + 2 + hi // 4) & 0xffffffff),
                          ('RECT_COLOUR', half(rgb) + (half(rgb) >> 2 & 0x1f1f1f)), ('RECT_VIS', 1)]
    else:
        out[7 * k + 3] = out[7 * k + 4] = [('RECT_VIS', 0)]
    out[7 * k + 5] = [('RECT_VIS', 0)]
    return out
def bar_vis():                              # FS3's bar (its ring): shown / hidden
    return [c[2] for c in r.calls if c[0] == 'RECT_VIS' and c[1] == TBARS + 15 * 0x44]
def hidden(k):
    return {7 * k + j: [('RECT_VIS', 0)] for j in range(6)}
block_cat[0] = 4                            # a distortion (light orange)
virtual(22)                                 # a block's bypass on MIDI CC 22: FS11
T1, T2 = VIEW + 0x228 + 0x30 * 2, VIEW + 0x4a0 + 0x30 * 2      # FS3's name lines
for a, y in ((T1, 40), (T2, 22)):
    u.mem_write(a + 8, struct.pack('<II', 130, y))
def lifts():
    return [(c[1], c[2], c[3]) for c in r.calls if c[0] == 'TEXT_POS']
got = bars()
check('virtual footswitch bar: FS3, its twin FS11 on: at its box\'s foot (4 px in, 3 up, a 2 px outline), white in category 4\'s colour, '
      'a black outline; no bottom corner; its name lines up 7 px (test 170)',
      (got, [c for c in r.calls if c[0] == 'IMG_VIS' and c[2] == 1], lifts()),
      (bar(2, 165, 78, cat_rgb(4), True), [], [(T1, 130, 47), (T2, 130, 29)]))
check('  unchanged: nothing set', (bars(), lifts()), ({}, []))
r.call('tc_textpos', T1, 130, 50)
lifted = [c[3] for c in r.calls if c[0] == 'TEXT_POS']
r.call('tc_textpos', T1 - 0x30 * 2, 130, 50)    # FS1's line 1, same row, no bar
check('  the fill placing line 1 again: with the lift, 7 px over FS1\'s', lifted,
      [c[3] + 7 for c in r.calls if c[0] == 'TEXT_POS'])
LIFT5 = AT + sym['tc_bar_lift'] + 5
u.mem_write(LIFT5, b'\x07')                 # FS6 with a bar: its lines lifted, but not an extra box's filled on its widgets
r.call('tc_textpos', VIEW + 0x228 + 0x30 * 5, 130, 50)
own = [c[3] for c in r.calls if c[0] == 'TEXT_POS']
r.call('tc_bar_swap5')
r.call('tc_textpos', VIEW + 0x228 + 0x30 * 5, 130, 50)
swapped = [c[3] for c in r.calls if c[0] == 'TEXT_POS']
r.call('tc_bar_swap5')
r.call('tc_textpos', VIEW + 0x228 + 0x30 * 5, 130, 50)
check('  FS6\'s lift not given to FS7 / FS8 filled on its widgets (tc_swap5; test 175), back after',
      (own[0] - swapped[0], [c[3] for c in r.calls if c[0] == 'TEXT_POS'] == own), (7, True))
u.mem_write(LIFT5, b'\x00')
u.mem_write(LIFT5 + 1, b'\x07')             # FS7 (extra box 0) with its own bar (test 176): its lift while filled on box 5's
r.call('tc_bar_swap5', AT + sym['tc_extra'])
r.call('tc_textpos', VIEW + 0x228 + 0x30 * 5, 130, 50)
fs7 = [c[3] for c in r.calls if c[0] == 'TEXT_POS']
r.call('tc_bar_swap5', AT + sym['tc_extra'])
r.call('tc_bar_swap5', AT + sym['tc_extra'] + 0x180)
r.call('tc_textpos', VIEW + 0x228 + 0x30 * 5, 130, 50)
fs8 = [c[3] for c in r.calls if c[0] == 'TEXT_POS']
r.call('tc_bar_swap5', AT + sym['tc_extra'] + 0x180)
check('  FS7\'s lift for its lines filled on box 5\'s widgets, not FS8\'s (none)', (fs7[0] - (own[0] - 7), fs8[0] - (own[0] - 7),
      u.mem_read(AT + sym['tc_bar_swapj'], 1)[0]), (7, 0, 0))
u.mem_write(LIFT5 + 1, b'\x00')
bypassed[0] = 1
check('  FS11\'s block bypassed (off): hollow (black inside a 1 px edge), read with no controllers\' lock',
      (bars(), [c[0] for c in r.calls if c[0] in ('TONE', 'BYPASS_OF', 'CTRL_LOCK')]),
      (bar(2, 165, 78, cat_rgb(4), False), ['TONE', 'TONE', 'BYPASS_OF']))   # (the hold worked out anew: tc_ear_stale)
bypassed[0] = 0
check('  on again: filled', bars(), bar(2, 165, 78, cat_rgb(4), True))
r.call('tc_ear_set_state', 2, 0)
check('  a hold just set it off (tc_flash_start): hollow at once', bar_calls(), bar(2, 165, 78, cat_rgb(4), False))
r.call('tc_ear_set_state', 2, 0)
check('  again: nothing set', bar_calls(), {})
r.call('tc_ear_set_state', 3, 1)
check('  FS4 (no bar): nothing', bar_calls(), {})
block_cat[0] = 0x19                         # the Metronome: Volume's (0x0e)
check('  another block category: its colour', bars()[16], bar(2, 165, 78, cat_rgb(0x0e), True)[16])
block_cat[0] = 0x30                         # out of the table: grey
check('  no box colour: grey', bars()[16], bar(2, 165, 78, 0xb4b4b4, True)[16])
virtual(21)
check('  the block moved to FS10: FS3\'s hidden, FS2\'s shown', bars(), {**bar(1, 85, 71, 0xb4b4b4, True), **hidden(2)})
virtual(22, kind=0)                         # only a block's parameter on CC 22 (user, 2026-12-03): FS3's bar too
got = bars()
check('  a parameter only on FS11: FS3\'s shown, FS2\'s hidden', ({j: got.get(j) for j in range(7, 13)}, sorted(got)),
      (hidden(1), list(range(7, 13)) + list(range(14, 20))))
blk = []
for b in (1, 0):
    bypassed[0] = b
    blk.append(r.call('ear_blk_off', 2))
bypassed[0] = 1
blk.append(r.call('ear_blk_off', 1))        # FS2: no parameter kept
bypassed[0] = 0
check('  ear_blk_off: FS3 a parameter only, its block bypassed 1, on 0; FS2 (none) 0 (test 184)', blk, [1, 0, 0])
pic = r.call('tc_ear_hold_c', 2)
r.call('tc_bar_set', 2, pic, 2)
c58 = (cat_rgb(4) >> 1 & 0x7f7f7f) + (cat_rgb(4) >> 3 & 0x1f1f1f)
check('  dimmed (its parameter at Max, its block bypassed): its colour ring at 5/8 as at Min (test 276), half of it '
      'inside, no gloss; in the thin bar at Max its inside whole, no sign (test 188: a gauge there)',
      bar_calls(), {**bar(2, 165, 78, cat_rgb(4), False),
                    15: [('RECT_SIZE', 62, 10), ('RECT_POS', 169, 78), ('RECT_COLOUR', c58), ('RECT_VIS', 1)], 16: [('RECT_SIZE', 58, 6), ('RECT_POS', 171, 76),
                                                          ('RECT_COLOUR', cat_rgb(4) >> 1 & 0x7f7f7f), ('RECT_VIS', 1)]})
mins = []
for st in (1 | 4, 2 | 4):
    r.call('tc_bar_set', 2, pic, st)
    got = bar_calls()
    mins.append({j: got.get(j)[-1:] if j in (17, 18) else got.get(j) for j in (16, 17, 18, 19)})   # (17, 18: as left)
col = cat_rgb(4)
check('  thin bar, at Min: the inside black, empty (no quarter since test 299, user), no gloss (test 188)',
      mins, [{16: [('RECT_SIZE', 58, 6), ('RECT_POS', 171, 76), ('RECT_COLOUR', c1), ('RECT_VIS', 1), ('RECT_COLOUR', 0)],
              17: [('RECT_VIS', 0)], 18: [('RECT_VIS', 0)],
              19: [('RECT_VIS', 0)]}
             for c1 in (col, col >> 1 & 0x7f7f7f)])
r.call('tc_bar_set', 2, pic, 1)
virtual(22)
r.fns = {2: 0x10}
check('  FS3 not a Stomp switch (no hold): hidden', bars(), hidden(2))
# FS7 / FS8 Hold set to FS15 / FS16 (user, 2026-12-03, test 176): their bars on the extra boxes, their names lifted
VFS = AT + sym['lp_vfs']
EX = AT + sym['tc_extra']
for j, (x, y) in enumerate(((243, 127), (243, 51))):
    u.mem_write(EX + 0x180 * j + 0xc, struct.pack('<II', x, y))
    u.mem_write(EX + 0x180 * j + 0x24 + 8, struct.pack('<II', x + 39, 100 + j))
    u.mem_write(EX + 0x180 * j + 0x54 + 8, struct.pack('<II', x + 39, 80 + j))
r.fns = {6: 2, 7: 2}
virtual(26)
check('  FS7 Hold Mode: no bar for CC 26', bars(), {})
u.mem_write(VFS, b'\x03')
r.call('tc_box_h')
BH = r.u.reg_read(UC_ARM_REG_R0)
for k in (6, 7):                            # FS7's and FS8's block lists: empty
    u.mem_write(ASSIGN + 0x20 + k * 32, struct.pack('<I', ASSIGN + 0x20 + k * 32))
got = bars()
check('FS7 Hold FS15, a block on CC 26: a bar on FS7\'s box (3 px in, at its foot), on', {k: v for k, v in got.items()
      if 42 <= k < 48}, bar(6, 247, 127 - BH + 13, got[44][2][1], True))
check('  its name lines up 7 px', [(c[1] - EX, c[3]) for c in r.calls if c[0] == 'TEXT_POS'], [(0x24, 107), (0x54, 87)])
virtual(27)
got = bars()
check('FS8 Hold FS16, the block on CC 27: FS8\'s bar shown, FS7\'s hidden, their names moved (7 down, 7 up)',
      ({k: v for k, v in got.items() if k >= 42}, [(c[1] - EX, c[3]) for c in r.calls if c[0] == 'TEXT_POS']),
      ({**hidden(6), **bar(7, 247, 51 - BH + 13, got[51][2][1], True)}, [(0x24, 93), (0x54, 73), (0x180 + 0x24, 108),
                                                                         (0x180 + 0x54, 88)]))
u.mem_write(VFS, b'\x00')
check('  FS8 Hold Tuner again: hidden, its name down', (bars(), [(c[1] - EX, c[3]) for c in r.calls if c[0] == 'TEXT_POS']),
      (hidden(7), [(0x180 + 0x24, 94), (0x180 + 0x54, 74)]))   # (the stub leaves y as written: 7 down)
virtual(0)
r.fns = {}
virtual(0)
bars()
# the hold's flash (flash.s, user 2026-12-02): FS3's hold toggled FS11's effect on -> LED blinks, a tile on its box
for a in (0x28dbb36c, 0x28e2aee0, 0x28dd89cc, 0x28dbaf14):
    u.mem_write(a, b'\x70\x47')
STUBS.update({0x28dbb36c: 'LED_MODE', 0x28e2aee0: 'SLEEP', 0x28dd89cc: 'LED_REFRESH', 0x28dbaf14: 'LED_CAT'})
LEDRGB = 0x2000d000
u.mem_write(LEDRGB, bytes([0x11, 0x22, 0x33]))
r.extra = dict(r.extra, LED_CAT=LEDRGB, REDRAW=0)
FL = AT + sym['fl_data']
mode(0)
current(0)
block_cat[0] = 4
r.now = 50_000_000
LED_ARR, LED_MODES = 0x281f55f8, 0x281f561c
def led_hook(uc, addr, size, _):
    led, v = uc.reg_read(UC_ARM_REG_R0), uc.reg_read(UC_ARM_REG_R1)
    if addr == 0x28dbb308:
        uc.mem_write(LED_ARR + 3 * led, bytes([v & 0xff, v >> 8 & 0xff, v >> 16 & 0xff]))
    else:
        uc.mem_write(LED_MODES + led, bytes([v]))
u.hook_add(UC_HOOK_CODE, led_hook, begin=0x28dbb308, end=0x28dbb308)
u.hook_add(UC_HOOK_CODE, led_hook, begin=0x28dbb36c, end=0x28dbb36c)
def led_state(led, rgb, m):
    u.mem_write(LED_ARR + 3 * led, bytes([rgb & 0xff, rgb >> 8 & 0xff, rgb >> 16 & 0xff]))
    u.mem_write(LED_MODES + led, bytes([m]))
r.call('tc_flash_start', 2, 1, 5, 0)
check('flash: FS3 hold, FS11 on: LED colour of its category lit asked; no tile (test 172: the bar shows it), a repaint '
      'for the bar (test 173)', ([(c[0], c[2]) for c in r.calls if c[0] in ('LED_CAT', 'RECT_VIS', 'TEXT_VIS', 'SET_TEXT', 'REDRAW')]),
      [('LED_CAT', 1), ('REDRAW', 0)])
check('  running, LED 2, colour 0x332211', (u.mem_read(FL, 1)[0], u.mem_read(FL + 3, 1)[0],
      struct.unpack('<I', u.mem_read(FL + 12, 4))[0]), (1, 2, 0x332211))
def tick(ms):
    r.now = 50_000_000 + ms * 1000
    r.call('tc_tick', 1000)
    return [(c[0], c[1]) if c[0] == 'SLEEP' else (c[0], c[1], c[2]) for c in r.calls
            if c[0] in ('LED_COLOUR', 'LED_MODE', 'REDRAW', 'SLEEP')]
LIT, DARK = [('LED_COLOUR', 2, 0x332210), ('LED_MODE', 2, 1)], [('LED_COLOUR', 2, 1), ('LED_MODE', 2, 1)]
led_state(2, 0x445566, 1)                   # FS3's LED before: its own colour, lit
check('  tick at 1 ms: the LED lit in the colour, then the sleep', tick(1), LIT + [('SLEEP', 1000)])
check('  260 ms: the blink\'s dark part: LED almost black (1: never a stock colour), no repaint', tick(260),
      DARK + [('SLEEP', 1000)])
check('  300 ms: nothing new', tick(300), [('SLEEP', 1000)])
check('  410 ms: lit again', tick(410), LIT + [('SLEEP', 1000)])
steps = [ms for ms in range(420, 2000, 10) if tick(ms) != [('SLEEP', 1000)]]
check('  then 7 more changes: dark 650 / 1050 / 1450 / 1850, lit 800 / 1200 / 1600 (5 blinks)',
      steps, [650, 800, 1050, 1200, 1450, 1600, 1850])
check('  2000 ms: over, its own colour and mode back from the tick (no stock refresh: test 139)', (tick(2000),
      u.mem_read(FL, 1)[0]), ([('LED_COLOUR', 2, 0x445566), ('LED_MODE', 2, 1), ('SLEEP', 1000)], 0))
check('  idle: the tick only sleeps', tick(2100), [('SLEEP', 1000)])
r.now = 50_000_000 + 3000 * 1000
led_state(0, 0x010203, 1)
r.call('tc_flash_start', 0, 0, 5, 0)
check('  FS1 hold, FS9 off: the dim LED colour asked', [c[2] for c in r.calls if c[0] == 'LED_CAT'], [0])
tick(3001)
tick(3260)
led_state(0, 0x0a0b0c, 1)                   # the stock code sets the LED meanwhile (a block toggled, say)
tick(3410)
check('  the stock code set the LED during the blinks: that state given back', tick(5000),
      [('LED_COLOUR', 0, 0x0a0b0c), ('LED_MODE', 0, 1), ('SLEEP', 1000)])
r.now = 50_000_000 + 5000 * 1000
led_state(1, 0x112233, 1)
r.call('tc_flash_start', 1, 1, 5, 0)
tick(5001)
led_state(1, 0x778899, 0)                   # a snapshot change: the stock refresh sets FS2's LED
current(1)
r.call('tc_flash_check')
check('  a snapshot change: the tick ends it, the LED left as the stock code set it', (tick(5050), u.mem_read(FL, 1)[0]),
      ([('SLEEP', 1000)], 0))
current(0)
r.now = 50_000_000 + 7000 * 1000
led_state(2, 0x445566, 1)
led_state(3, 0x010101, 1)
r.call('tc_flash_start', 2, 1, 5, 0)
tick(7001)
tick(7300)                                  # (in a dark part)
r.now = 50_000_000 + 7350 * 1000
r.call('tc_flash_start', 3, 1, 5, 0)
check('  a hold during another\'s flash: the first LED given back at once, the new one blinks from its own start',
      ([(c[0], c[1], c[2]) for c in r.calls if c[0] in ('LED_COLOUR', 'LED_MODE')], tick(7400), tick(7610)),
      ([('LED_COLOUR', 2, 0x445566), ('LED_MODE', 2, 1)],
       [('LED_COLOUR', 3, 0x332210), ('LED_MODE', 3, 1), ('SLEEP', 1000)],
       [('LED_COLOUR', 3, 1), ('LED_MODE', 3, 1), ('SLEEP', 1000)]))
tick(9500)
r.call('tc_flash_start', 8, 1, 5, 0)
check('  slot 8 (no such switch): no flash', [c[0] for c in r.calls if c[0] in ('LOCK', 'LED_CAT')], [])
block_cat[0] = 0x0a                         # a Pitch on FS11 (test 174: its bar violet, its blinks blue)
r.fns = {2: 2}
virtual(22)
bars()
r.now = 50_000_000 + 12000 * 1000
r.call('tc_flash_start', 2, 1, 7, 0)
check('  the LED colour asked for the bar\'s category (Pitch), not the passed block\'s', [(c[1], c[2]) for c in r.calls
      if c[0] == 'LED_CAT'], [(0x0a, 1)])
tick(14500)
r.fns = {}
virtual(0)
bars()
block_cat[0] = 4
current(0)
# Extra Features > Chain Row Off (user, 2026-12-03): no chain row, the boxes at the stock height (70 px copies, ID +
# BOX_MAP_N) and places, the tempo at the top left
settings = SETTINGS                         # (the harness's GET_VALUE values; tc_chain_on reads at most every 200 ms)
def chain(v):
    r.now += 1_000_000
    if v is None:
        SETTINGS.pop(0xf7, None)
    else:
        SETTINGS[0xf7] = v
settings.clear()
mode(0)
u.mem_write(AT + sym['tc_play_on'], b'\x00')
chain(1)
check('chain row On: grid row shift 23 / 12, box 62 px', (r.call('tc_row_shift', 0), r.call('tc_row_shift', 3), r.call('tc_box_h')),
      (23, 12, 62))
r.call('tc_setimage', VIEW + 0x60 + 0x24 * 2, 0x1e4)
check('  box picture: the narrow copy', [c[2] for c in r.calls if c[0] == 'SET_IMAGE'], [0x241])
chain(0)
check('chain row Off: rows up 10 / 6, box 76 px (under the name: test 137), rows 80 apart', (r.call('tc_row_shift', 0) - (1 << 32), r.call('tc_row_shift', 3) - (1 << 32),
      r.call('tc_box_h'), r.call('tc_row_pitch')), (-10, -6, 76, 80))
r.call('tc_setimage', VIEW + 0x60 + 0x24 * 2, 0x1e4)
check('  box picture: the tall copy (narrow + BOX_MAP_N)', [c[2] for c in r.calls if c[0] == 'SET_IMAGE'], [0x241 + 2])
check('  extra box picture: tall too', r.call('tc_narrow_id', 0x1c1), 0x242 + 2)
r.call('tc_chain_on')
check('  tc_chain_on: 0', r.u.reg_read(UC_ARM_REG_R0), 0)
check('  the tempo: the top left, as with the chain row', bpm_places()[:3], ([], [], []))
mode(1)
check('  outside the grid: not tall', r.call('tc_tall'), 0)
mode(0)
chain(1)
r.call('tc_chain_on')
chain(None)
check('no menu value: On', r.call('tc_chain_on'), 1)
# Extra Features > Stomp View (user, 2026-12-03): Both (the VIEW button's flag), Play, Classic
def stomp_view(v, flag):
    if v is None:
        SETTINGS.pop(0xf4, None)
    else:
        SETTINGS[0xf4] = v
    r.call('tc_view_read')
    u.mem_write(AT + sym['tc_play_on'], bytes([flag]))
    return r.call('tc_play')
mode(0)
check('Stomp View: no value (Both): the flag, off then on', (stomp_view(None, 0), stomp_view(None, 1)), (0, 1))
check('  Play: always, flag off', stomp_view(1, 0), 1)
check('  Classic: never, flag on', stomp_view(2, 1), 0)
check('  out of range (5): Both', stomp_view(5, 1), 1)
mode(1)
check('  outside the grid (Preset mode), Play: none', stomp_view(1, 1), 0)
mode(0)
stomp_view(None, 0)
# a failed read keeps the last value (test 141: boxes set during a hold took the 62 px pictures with the chain row Off)
mode(0)
chain(0)
r.call('tc_chain_on')
chain(None)
check('chain row Off read, then a read that fails: still Off, the tall pictures', (r.call('tc_chain_on'), r.call('tc_tall')), (0, 1))
# the bar in the taller boxes (chain row Off): 14 px, its inside (black when off) 10 px, the name 9 px up (test 178)
r.fns = {2: 2}
virtual(22)
block_cat[0] = 4
bypassed[0] = 1
u.mem_write(T1 + 8, struct.pack('<II', 130, 40))
u.mem_write(T2 + 8, struct.pack('<II', 130, 22))
u.mem_write(AT + sym['tc_bar_lift'] + 2, b'\0')
STUBS[0x28e2ae78] = 'TEXT_COLOUR'
got = bars()
check('  chain row Off: FS3\'s bar 26 px high, its inside 22 px (black: off), its name up 15 px',
      ([c for c in got[14] if c[0] == 'RECT_SIZE'], [c for c in got[16] if c[0] in ('RECT_SIZE', 'RECT_COLOUR')],
       [c[3] for c in r.calls if c[0] == 'TEXT_POS' and c[1] in (T1, T2)]),
      ([('RECT_SIZE', 66, 30)], [('RECT_SIZE', 58, 22), ('RECT_COLOUR', 0)], [55, 37]))
LBL_SZ = 0x64
LBL2 = AT + sym['tc_bar_lbls'] + 2 * LBL_SZ
left, top = [c[1:] for c in got[15] if c[0] == 'RECT_POS'][0]
LBL10 = LBL2 + 8 * LBL_SZ                  # its shadow, 1 px right: bold from 21 Regular (test 185)
def lbl_calls(l=LBL2):
    return [(c[0], bytes(u.mem_read(c[2], c[3]))) if c[0] == 'SET_TEXT' else c[0:1] + c[2:4 if c[0] == 'TEXT_POS' else 3]
            for c in r.calls if len(c) > 1 and c[1] == l]
def lbl_want(colour, text, vis=1):
    return [[('TEXT_COLOUR', colour), ('SET_TEXT', text), ('TEXT_POS', left + 31 + d, top - 15), ('TEXT_VIS', vis)]
            for d in (0, 1)]
check('  off: its label "DST" (category 4) in the block\'s colour, 1 px under the bar\'s middle, and its shadow 1 px right',
      ([lbl_calls(), lbl_calls(LBL10)], u.mem_read(LBL2 + 0x60, 1)[0]), (lbl_want(cat_rgb(4), b'DST'), 1))
bypassed[0] = 0
got = bars()
check('  on: "DST" in the ring\'s colour; the bar with its gloss and shade (22 px)',
      ([lbl_calls(), lbl_calls(LBL10)], {j: got[j] for j in range(14, 20)}),
      (lbl_want(ring_on(cat_rgb(4)), b'DST'), {j: v for j, v in bar(2, left - 4, top, cat_rgb(4), True, 26).items() if j < 20}))
KB2 = AT + sym['tc_hold_kb'] + 4
kb = u.mem_read(KB2, 1)
u.mem_write(KB2, b'\x02')                  # FS3's virtual footswitch: a parameter only
pic = r.call('tc_ear_hold_c', 2)
mm, want = [], []
for st in (1 | 4, 1, 2 | 4, 2):            # (ear_look: 1 its block on, 2 bypassed, | 4 at Min)
    r.call('tc_bar_set', 2, pic, st)
    got = bar_calls()
    mm.append(({j: got.get(j)[-1:] if j in (17, 18) else got.get(j) for j in (16, 17, 18, 19)}, lbl_calls()))
    c = cat_rgb(4) if st & 3 == 1 else cat_rgb(4) >> 1 & 0x7f7f7f
    inside = [('RECT_SIZE', 58, 22), ('RECT_POS', left + 2, top - 2), ('RECT_COLOUR', c), ('RECT_VIS', 1)]
    if st & 4:
        want.append(({16: inside + [('RECT_COLOUR', 0)], 17: [('RECT_VIS', 0)], 18: [('RECT_VIS', 0)],
                      19: [('RECT_VIS', 0)]},                 # (no quarter at Min since test 299)
                     [('TEXT_VIS', 0)]))
    else:
        b2 = bar(2, left - 4, top, cat_rgb(4), True, 26)
        want.append(({16: inside, 17: b2[17][-1:] if st & 3 == 1 else [('RECT_VIS', 0)],
                      18: b2[18][-1:] if st & 3 == 1 else [('RECT_VIS', 0)], 19: [('RECT_VIS', 0)]}, [('TEXT_VIS', 0)]))
u.mem_write(KB2, bytes(kb))
r.call('tc_bar_set', 2, pic, 1)
check('  a parameter only, the taller bar: its inside whole at Max, at Min black and empty (test 299); no label '
      '(test 190)', mm, want)
blk = []
for b in (0, 1):
    bypassed[0] = b
    u.mem_write(KB2, b'\x02')
    blk += [r.call('ear_look', 2, 1), r.call('ear_look', 2, 0)]
    u.mem_write(KB2, bytes(kb))
blk += [r.call('ear_look', 2, 1), r.call('ear_look', 2, 0)]
bypassed[0] = 0
check('  ear_look: a parameter as its block (on 1, bypassed 2), | 4 at Min; a bypass as given', blk, [1, 5, 2, 6, 1, 0])
virtual(0)
bars()
check('  no bar: its label and shadow hidden', ([lbl_calls(), lbl_calls(LBL10)], u.mem_read(LBL2 + 0x60, 1)[0]),
      ([[('TEXT_VIS', 0)]] * 2, 0))
bypassed[0] = 0
r.fns = {}
chain(1)
r.call('tc_chain_on')
chain(None)
check('  On read, then a failed read: On', r.call('tc_chain_on'), 1)
# an extra box's line raised to the top row only while still at the bottom row's height (audit, test 143: a hidden line
# of FS7, left in place by the Next / Prev path, crept up at every update)
EL = 0x2000c800
u.mem_write(EL + 0xc, struct.pack('<I', 40))
r.call('fl_extra_line', EL, regs={UC_ARM_REG_R8: 65})
check('extra line at y 40 (bottom row): raised by the pitch', [(c[2], c[3]) for c in r.calls if c[0] == 'TEXT_POS'], [(280, 105)])
u.mem_write(EL + 0xc, struct.pack('<I', 105))
r.call('fl_extra_line', EL, regs={UC_ARM_REG_R8: 65})
check('  already at 105 (raised before): left there', [(c[2], c[3]) for c in r.calls if c[0] == 'TEXT_POS'], [(280, 105)])
# the long-press corners worked out once per footswitch apply (test 146: 11 ms an update with six twins)
r.fns = {2: 2}
virtual(22)
block_cat[0] = 4
bars()
virtual(0)
r.call('tc_ear_update', 1)
check('an assignment changed (the twin gone, no load): seen at once, hidden (RC6: only at the next load)',
      bar_vis(), [0])
r.call('tc_ear_stale')
r.call('tc_ear_update', 1)
check('  a preset load after: nothing more to change', bar_vis(), [])
r.fns = {}
# FS7 / FS8 with a block: its model's name looked up only when the model changes (test 149: 9 ms an update)
for a in (0x28ddd950, 0x28ddd650, 0x28ddcee0):
    u.mem_write(a, b'\x70\x47')
STUBS.update({0x28ddd950: 'MODELS', 0x28ddd650: 'FIND_MODEL', 0x28ddcee0: 'MODEL_NAME'})
r.extra = dict(r.extra, HAS_LABEL=0, FIND_MODEL=3, MODELS=0x2000e000)
u.mem_write(NODE7 + 9, b'\x01')
u.mem_write(NODE7 + 0xc, struct.pack('<I', 0x1234))
SETTINGS.clear()
def lookups():
    r.call('tc_fill_extra', 0)
    return len([c for c in r.calls if c[0] == 'FIND_MODEL'])
check('FS7 block box: the model list searched once, then the name kept', (lookups(), lookups(), lookups()), (1, 0, 0))
u.mem_write(NODE7 + 0xc, struct.pack('<I', 0x5678))
check('  another model: searched again, once', (lookups(), lookups()), (1, 0))
u.mem_write(NODE7 + 9, b'\x00')
# the corners worked out again at the footswitch applies just after a preset load (RC5: kept from the old preset)
r.fns = {2: 2}
r.now = 80_000_000
virtual(0)
r.call('tc_ear_stale')                      # the load's parse: the new preset's assignments not applied yet
r.call('tc_ear_update', 1)
virtual(22)                                 # then applied
r.now += 300_000
r.call('tc_ear_applied')                    # (tc_apply's call)
r.call('tc_ear_update', 1)
check('a preset load: the corners worked out again at its apply (0.3 s after the parse)',
      bar_vis(), [1])
virtual(0)
r.now += 5_000_000
r.call('tc_ear_applied')                    # a snapshot change's apply, long after: kept
r.call('tc_ear_update', 1)
check('  an assignment change 5 s later: seen too', bar_vis(), [0])
r.call('tc_ear_stale')
r.call('tc_ear_update', 1)
r.fns = {}
# an apply long after a load, assignments unchanged (a snapshot change): not worked out again
r.fns = {2: 2}
virtual(22)
r.call('tc_ear_stale')
r.call('tc_ear_update', 1)
r.now += 5_000_000
r.call('tc_ear_applied')
r.call('tc_ear_update', 1)
check('a snapshot change long after the load, same assignments: nothing worked out (no BLOCK_CAT, no MOMENTARY walk); '
      'only its state read (test 167)', [c[0] for c in r.calls if c[0] in ('BLOCK_CAT', 'TONE', 'BYPASS_OF')],
      ['TONE', 'BYPASS_OF'])
virtual(0)
r.call('tc_ear_stale')
r.call('tc_ear_update', 1)
r.fns = {}
# test 202: Play View, a block's box with no own label: the user's code for its model, else its name; a code is looked up
mc = []
for n in (b'Chorus', b'Triangle Fuzz', b'A Very Long Mod', b'Simple Delay'):   # (a long name as the 16-byte buffer cuts it)
    u.mem_write(0x20018000, n + b'\0')
    mc.append(r.call('tc_model_code', 0x20018000))
check('the user\'s codes by the model\'s name: CH, FUZZ, "LR WID" (a long name cut at 15); another none (test 204)',
      [bytes(u.mem_read(a, 8)).split(b'\0')[0] if a else None for a in mc], [b'CH', b'FUZZ', b'LR WID', None])
ONE, LEN = AT + sym['tc_box_one'], AT + sym['tc_box_len']
short = []
for one, n in ((1, 4), (1, 5), (1, 6), (0, 3)):
    u.mem_write(ONE + 2, bytes([one]))
    u.mem_write(LEN + 2, bytes([n]))
    short.append(r.call('tc_box_short', 2))
u.mem_write(ONE + 2, b'\0')
u.mem_write(LEN + 2, b'\0')
check('  Play View\'s 28 Bold for a name on one line of 5 characters at most', short, [1, 1, 0, 0])
# test 200: a block's box shows its model's name in the grid's normal view, its own label in Play View
PLAY_ON = AT + sym['tc_play_on']
lb = []
for setting in (2, 1):                      # Stomp View: Classic, then Play
    u.mem_write(PLAY_ON + 2, bytes([setting]))
    v = r.call('tc_label_blk', 0x1234, 3)
    lb.append((v if setting == 2 else None, [c[0] for c in r.calls if c[0] == 'HAS_LABEL']))
u.mem_write(PLAY_ON + 2, bytes([0]))
check('"own label?" for a block: normal view no (its model\'s name), not asked; Play View asked (test 200)', lb,
      [(0, []), (None, ['HAS_LABEL'])])
# test 204: the label update's model name (its buffer in r2): the stock name, then in Play View its code over it
mn = []
for setting, name in ((2, b'Chorus'), (1, b'Chorus'), (1, b'Simple Delay')):
    u.mem_write(PLAY_ON + 2, bytes([setting]))
    u.mem_write(0x20018100, name + b'\0')   # (as MODEL_NAME, a stub, would have written it)
    r.call('tc_model_name', 0x2000e000, 3, 0x20018100, 16)
    mn.append([(c[0], c[1], c[2] if c[0] == 'MODEL_NAME' else bytes(u.mem_read(c[2], 3)))
               for c in r.calls if c[0] in ('MODEL_NAME', 'STRCPY')])
nn = []
for setting, kind in ((1, 1), (1, 2), (2, 1)):  # test 206: the node's own name (its model not found): a block, a command
    u.mem_write(PLAY_ON + 2, bytes([setting]))
    u.mem_write(0x20018200 + 9, bytes([kind]))
    u.mem_write(0x20018200 + 0x24, b'Chorus\0')   # the node's name
    u.mem_write(0x20018100, b'Chorus\0')     # (as STRCPY, a stub, would have copied it)
    r.call('tc_node_name', 0x20018100, 0x20018200 + 0x24, regs={UC_ARM_REG_R10: 0x20018200})
    nn.append([(c[0], c[1], bytes(u.mem_read(c[2], 3))) for c in r.calls if c[0] == 'STRCPY'])
check('  the node\'s own name: copied; a block in Play View then its code; a command, the normal view: not (test 206)',
      nn, [[('STRCPY', 0x20018100, b'Cho'), ('STRCPY', 0x20018100, b'CH\0')], [('STRCPY', 0x20018100, b'Cho')],
           [('STRCPY', 0x20018100, b'Cho')]])
u.mem_write(PLAY_ON + 2, bytes([1]))
u.mem_write(0x20018100, b'Chorus\0')
r.call('tc_model_name', 0x2000e000, 3, 0x20018100, 16)
check('  the buffer cleared before the code (STRCPY a stub: all 0), no "rus" left after "CH" (test 207: "CH.", small font)',
      bytes(u.mem_read(0x20018100, 16)), bytes(16))
u.mem_write(PLAY_ON + 2, bytes([0]))
check('  its model name: stock in normal view; Play View the code into its buffer; no code, the name (test 204)', mn,
      [[('MODEL_NAME', 0x2000e000, 3)], [('MODEL_NAME', 0x2000e000, 3), ('STRCPY', 0x20018100, b'CH\0')],
       [('MODEL_NAME', 0x2000e000, 3)]])
# test 199: chain row On, a box whose name is on one line: its bar 18 px, with its label, the name up 11 px
ONE = AT + sym['tc_box_one']
virtual(22)
r.fns = {2: 2}
r.call('tc_line_note', VIEW + 0x228 + 0x30 * 2, AT + sym['bar_abbrs'] + 4 * 8, 3)   # "DLY": its first line is all of it
u.mem_write(0x20018300, b'EQ\0SIM\0')        # test 207: a label renamed shorter in HX Edit, the old one's end left
r.call('tc_line_note', VIEW + 0x228 + 0x30 * 2, 0x20018300, 3)
check('a name with bytes after its 0 ("EQ\\0SIM", line length 3): one line, 2 characters (Play View\'s bold: test 207)',
      (u.mem_read(ONE + 2, 1)[0], u.mem_read(AT + sym['tc_box_len'] + 2, 1)[0]), (1, 2))
r.call('tc_line_note', VIEW + 0x228 + 0x30 * 2, AT + sym['bar_abbrs'] + 4 * 8, 3)
noted = u.mem_read(ONE + 2, 1)[0]
got = bars()
lbl = [c[:3] for c in r.calls if c[0] == 'TEXT_VIS' and c[1] == AT + sym['tc_bar_lbls'] + 2 * 0x64]
lift = u.mem_read(AT + sym['tc_bar_lift'] + 2, 1)[0]
check('a one-line name noted (tc_line_note); chain row On: FS3\'s bar 22 px (outline 26; 18 until test 224), its label shown, lift 13 (test 199)',
      (noted, [c for c in got.get(14, []) if c[0] == 'RECT_SIZE'], lbl[-1:], lift),
      (1, [('RECT_SIZE', 66, 26)], [('TEXT_VIS', AT + sym['tc_bar_lbls'] + 2 * 0x64, 1)], 13))
r.call('tc_line_note', VIEW + 0x228 + 0x30 * 2, AT + sym['bar_abbrs'] + 4 * 8, 2)   # its first line cut: two lines
got = bars()
check('  two lines again: the 10 px bar, no label', ([c for c in got.get(14, []) if c[0] == 'RECT_SIZE'],
      u.mem_read(ONE + 2, 1)[0]), ([('RECT_SIZE', 66, 14)], 0))
virtual(0)
bars()
r.fns = {}
# test 196: a white band along the top of a box that calls a snapshot (stopping before the folded corner on a cycle)
r.fns = {2: 0xd}
snap = r.call('tc_ear_snap', 2)
r.fns = {2: 2}
check('FS3 a snapshot HX Edit assigned (function 0xd): a snapshot box; a Stomp one: not', (snap, r.call('tc_ear_snap', 2)),
      (1, 0))
r.fns = {}
BAND = 7 * 2 + 6
def band_calls():
    return bar_calls().get(BAND)
r.call('tc_band_set', 2, 1)
one = band_calls()
r.call('tc_band_set', 2, 1)
again = band_calls()
r.call('tc_band_set', 2, 2)
cyc = band_calls()
r.call('tc_band_set', 2, 0)
check('FS3\'s band: white, 70 x 4 at its box\'s top (4 px in, 1 down); unchanged, nothing set; a cycle: 2 px short of its '
      'corner (Large, 20 px); none: hidden (test 196)', (one, again, cyc, band_calls()),
      ([('RECT_SIZE', 70, 4), ('RECT_POS', 165, 126), ('RECT_COLOUR', 0xffffff), ('RECT_VIS', 1)], None,
       [('RECT_SIZE', 52, 4), ('RECT_POS', 165, 126), ('RECT_COLOUR', 0xffffff), ('RECT_VIS', 1)], [('RECT_VIS', 0)]))
# test 196: the boxes' name lines in 28 Bold in Play View, 21 Regular else, set when that changes
PLAY_ON = AT + sym['tc_play_on']
fonts = []
u.mem_write(AT + sym['tc_box_fonts'], bytes(8))   # (none set yet)
u.mem_write(AT + sym['tc_box_one'], bytes([1] * 8))    # (names on one line of 4 characters: test 202)
u.mem_write(AT + sym['tc_box_len'], bytes([4] * 8))
snaps = [r.call('tc_ear_snap', k) for k in range(8)]
r.fns = {}
for setting in (1, 1, 2):                   # Stomp View: Play, Play again, Classic
    u.mem_write(PLAY_ON + 2, bytes([setting]))
    r.call('tc_box_font')
    fc = [c[2] for c in r.calls if c[0] == 'FONT']
    fonts.append((fc.count(1), fc.count(2)))
n = snaps.count(0)
check('the boxes\' name lines (6 boxes x 2, the 2 extra boxes x 2): Play View 28 Bold but a snapshot box\'s (21 Regular: '
      'test 197); unchanged nothing; Classic 21 Regular, set where it changes', fonts,
      [(2 * (8 - n), 2 * n), (0, 0), (2 * n, 0)])
u.mem_write(AT + sym['tc_box_fonts'], bytes(8))
r.fns = {0: 0xd}                            # FS1 calls a snapshot: its lines stay 21 Regular in Play View
u.mem_write(PLAY_ON + 2, bytes([1]))
r.call('tc_box_font')
r.fns = {}
check('  FS1 calling a snapshot: its two lines 21 Regular in Play View', [c[2] for c in r.calls if c[0] == 'FONT'
      and c[1] in (VIEW + 0x228, VIEW + 0x4a0)], [1, 1])
u.mem_write(PLAY_ON + 2, bytes([0]))
# test 209: Play View's snapshot boxes: the camera with the snapshot's number, on the box's fill, in place of the name
SCW = AT + sym['scam_w']
L1, L2 = VIEW + 0x228, VIEW + 0x4a0
u.mem_write(VIEW + 0x60, struct.pack('<I', 0x241))            # FS1's box picture (one with a camera)
u.mem_write(VIEW + 0x60 + 0xc, struct.pack('<II', 4, 230))     # its top left
r.fns = {0: 0xd}                                               # FS1 calls a snapshot
u.mem_write(AT + sym['scam_snap'], bytes([0xff] * 8))
u.mem_write(AT + sym['tc_bar_lift'], bytes(8))
u.mem_write(MGR + 0xa03, bytes([2]))                         # (snapshot 3 the current one: its box lit; test 222)
def scam_calls():
    keep = ('IMG_POS', 'TEXT_POS', 'SET_IMAGE', 'TEXT_COLOUR', 'SET_TEXT', 'IMG_VIS', 'TEXT_VIS')
    return [(c[0], c[2], c[3]) if c[0].endswith('POS') else (c[0], c[2]) for c in r.calls if c[0] in keep
            and (SCW <= c[1] < SCW + 8 * 0x1d8 or c[1] in (L1, L2))]
u.mem_write(PLAY_ON + 2, bytes([1]))
r.call('tc_scam_update')
none = scam_calls()
r.call('tc_scam_note', 0, 2)                                  # the painter painted snapshot 3 in it
r.call('tc_scam_update')
shown = scam_calls()
dch = bytes(u.mem_read(AT + sym['scam_dch'], 1))
u.mem_write(SCW + 0x1ac, dch)                                  # (as SET_TEXT, a stub, would have copied it)
r.call('tc_scam_update')
again = scam_calls()
r.call('tc_scam_note', 0, 2)                                  # painted again: its name lines shown by the painter
r.call('tc_scam_update')
repaint = scam_calls()
H = r.call('tc_box_h')
check('Play View, FS1 a snapshot box: none before the painter noted its snapshot; then the camera (its box picture\'s), '
      'centred, the digit "3" in its lens in the camera\'s ink over its shadow (2 px down and right: test 210), the name lines hidden (test 209)', (none, shown, dch),
      ([], [('IMG_POS', 4 + 13, 230 - (H - 35) // 2), ('TEXT_POS', 4 + 13 + 29, 230 - (H - 35) // 2 - 20),
            ('TEXT_POS', 4 + 13 + 31, 230 - (H - 35) // 2 - 22),
            ('SET_IMAGE', 0x300), ('TEXT_COLOUR', 0xffffff), ('TEXT_COLOUR', 0xffffff), ('TEXT_COLOUR', 0xffffff),
            ('SET_TEXT', AT + sym['scam_dch']), ('SET_TEXT', AT + sym['scam_dch']), ('IMG_VIS', 1), ('TEXT_VIS', 1),
            ('TEXT_VIS', 0), ('TEXT_VIS', 0), ('TEXT_VIS', 1), ('TEXT_VIS', 0), ('TEXT_VIS', 0)], b'3'))
check('  unchanged: nothing set; painted again: only its name lines hidden again', (again, repaint),
      ([], [('TEXT_VIS', 0), ('TEXT_VIS', 0)]))
u.mem_write(PLAY_ON + 2, bytes([2]))                          # the normal view (test 216): the small camera, its name under it
u.mem_write(0x20018400, b'Clean M+D\0')                       # (7 characters fit a line here: fit_hook)
r.call('tc_scam_name', 0, 0x20018400)
r.call('tc_scam_update')
nv = scam_calls()
t2 = min((H - 58) // 2, H - 62)  # (test 221: the last line's centre 10 over the foot at least)
cp2 = 1 if t2 < 2 else 0  # (test 225: never under 2, the lines packed then)
y2 = 230 - max(2, t2)                                      # (test 217: 3 px under the camera, by the ink)
fits = (cstr(AT + sym['scam_fit']), cstr(AT + sym['scam_fit2']))
check('  the normal view (test 216): the small camera (its picture after the big ones), "Clean M+D" cut at its space on '
      'two lines, all centred together, shown, the digit set again in its new font (test 217)', ([c for c in nv if c[0].endswith('POS')], fits,
      [c for c in nv if c[0] == 'SET_IMAGE'], nv[-5:]),
      ([('IMG_POS', 25, y2), ('TEXT_POS', 45, y2 - 14), ('TEXT_POS', 46, y2 - 15), ('TEXT_POS', 43, y2 - 36 + cp2),
        ('TEXT_POS', 43, y2 - 52 + 2 * cp2)], (b'Clean', b'M+D'), [('SET_IMAGE', 0x302)],
       [('TEXT_VIS', 1), ('TEXT_VIS', 1), ('TEXT_VIS', 1), ('SET_TEXT', AT + sym['scam_dch']), ('SET_TEXT', AT + sym['scam_dch'])]))
u.mem_write(0x20018400, b'Crunch\0')
r.call('tc_scam_name', 0, 0x20018400)
r.call('tc_scam_update')
nv = scam_calls()
y1 = 230 - max(0, min((H - 42) // 2, H - 46))
check('  "Crunch": one line, the group lower, the 2nd line hidden', ([c for c in nv if c[0] == 'IMG_POS'],
      cstr(AT + sym['scam_fit']), [c for c in nv if c[0] == 'TEXT_VIS'][-4:]),
      ([('IMG_POS', 25, y1)], b'Crunch', [('TEXT_VIS', 1), ('TEXT_VIS', 1), ('TEXT_VIS', 0), ('TEXT_VIS', 1)]))
u.mem_write(MGR + 0xa03, bytes([0]))                         # another snapshot the current one: the box not lit
r.call('tc_scam_update')
dim = scam_calls()
check('  its snapshot not the current one (test 222): the dim picture (after the small ones), the name and the digit in the stock\'s grey, its shadow hidden', ([c for c in dim if c[0] in ('SET_IMAGE', 'TEXT_COLOUR')], [c for c in dim if c[0].endswith('VIS')]),
      ([('SET_IMAGE', 0x302 + 4), ('TEXT_COLOUR', 0x979797), ('TEXT_COLOUR', 0x979797), ('TEXT_COLOUR', 0x979797)], [('IMG_VIS', 1), ('TEXT_VIS', 1), ('TEXT_VIS', 1), ('TEXT_VIS', 0), ('TEXT_VIS', 0)]))
u.mem_write(MGR + 0xa03, bytes([2]))
r.fns = {}
r.call('tc_scam_update')
check('  no longer a snapshot box: hidden, its name lines shown again', scam_calls(),
      [('IMG_VIS', 0), ('TEXT_VIS', 0), ('TEXT_VIS', 0), ('TEXT_VIS', 0), ('TEXT_VIS', 0), ('TEXT_VIS', 1), ('TEXT_VIS', 1)])
r.fns = {0: 0xd}
u.mem_write(PLAY_ON + 2, bytes([1]))
r.call('tc_band_set', 0, 1)                                   # (a band shown before)
r.call('tc_band_update', 0, 0, 1)
check('  its white band: hidden (the line on top gone, user 2026-12-04; test 212: the normal view too)',
      [(c[0], c[2]) for c in r.calls if c[0].startswith('RECT')], [('RECT_VIS', 0)])
r.fns = {}
u.mem_write(PLAY_ON + 2, bytes([0]))
# test 226 (video 2026-12-04): a hidden widget never drawn is never erased (its erase blacked its last place: FS4's
# corner, the screen's bottom left, for a name line never placed); one drawn visible is, once, when hidden
NODE = 0x20018600
offs = (0, 0x4c, 0xa4, 0xfc, 0x154)                           # camera, shadow, digit, two name lines
for i, o in enumerate(offs):
    u.mem_write(SCW + o + (0x20 if i == 0 else 0x2c), struct.pack('<I', NODE + 0x40 * i))
    u.mem_write(NODE + 0x40 * i, bytes(0x40))
def scam_set_vis(bits):
    for i, o in enumerate(offs):
        u.mem_write(SCW + o + (0x1d if i == 0 else 0x2a), bytes([bits >> i & 1]))
def dirt():
    return [u.mem_read(NODE + 0x40 * i + 0x24, 1)[0] for i in range(5)]
u.mem_write(AT + sym['scam_shown'], bytes(8))
u.mem_write(AT + sym['scam_drawn'], bytes(4))
scam_set_vis(0b00101)                                         # the camera and the digit shown (a dark ink: no shadow)
for i in (2, 3):                                              # the digit and a hidden name line marked (a colour set)
    u.mem_write(NODE + 0x40 * i + 0x24, b'\x01')
def erases():
    return [(c[0], c[3] - SCW) for c in r.calls if c[0] in ('IMG_ERASE', 'TEXT_ERASE') and SCW <= c[3] < SCW + 0x1d8]
r.call('tc_scam_pre', 0x20018700)
pre1, d1 = erases(), dirt()
r.call('tc_scam_draw', 0x20018700)
shown1 = u.mem_read(AT + sym['scam_shown'], 1)[0]
scam_set_vis(0b00001)                                         # the digit hidden (marked by its hide)
u.mem_write(NODE + 0x40 * 2 + 0x24, b'\x01')
r.call('tc_scam_pre', 0x20018700)
pre2 = erases()
r.call('tc_scam_draw', 0x20018700)
shown2 = u.mem_read(AT + sym['scam_shown'], 1)[0]
check('test 226: a hidden name line never drawn, marked: its mark dropped, not erased; the camera and the digit erased '
      '(then drawn); the digit hidden later: erased once, as it was drawn', (pre1, d1, shown1, pre2, shown2),
      ([('IMG_ERASE', 0), ('TEXT_ERASE', 0xa4)], [1, 0, 1, 0, 0], 0b101, [('IMG_ERASE', 0), ('TEXT_ERASE', 0xa4)], 0b001))
# test 227 (the same video): FS4's small text (a Preset box's number, hidden) marked by a preset change: its whole box
# marked, so the stock paint draws the box over the small text's erase (the black at FS4's left edge)
T3N, PICN = 0x20018800, 0x20018840
u.mem_write(T3N, bytes(0x40)); u.mem_write(PICN, bytes(0x40))
u.mem_write(VIEW + 0x718 + 0x30 * 3 + 0x2c, struct.pack('<I', T3N))
u.mem_write(VIEW + 0x60 + 0x24 * 3 + 0x20, struct.pack('<I', PICN))
u.mem_write(T3N + 0x24, b'\x01')
r.call('tc_paint_pre')
pic_marked = u.mem_read(PICN + 0x24, 1)[0]
u.mem_write(T3N + 0x24, b'\x00'); u.mem_write(PICN + 0x24, b'\x00')
r.call('tc_paint_pre')
check('test 227: FS4\'s small text marked: its box\'s picture marked too; not marked: left alone',
      (pic_marked, u.mem_read(PICN + 0x24, 1)[0]), (1, 0))
# test 228: a hidden widget never placed (at (0, 0), FS4's corner) is unmarked, not erased; placed or shown: erased
GW, GN = 0x20018900, 0x20018980
rect_erase_was = (STUBS.get(0x28e2ad98), bytes(u.mem_read(0x28e2ad98, 2)))
STUBS[0x28e2ad98] = 'CH_RECT_ERASE'
u.mem_write(0x28e2ad98, b'\x70\x47')
def gerase(fn, vis_off, xy_off, node_off, vis, xy):
    u.mem_write(GW, bytes(0x40)); u.mem_write(GN, bytes(0x40))
    u.mem_write(GW + node_off, struct.pack('<I', GN))
    u.mem_write(GW + vis_off, bytes([vis]))
    u.mem_write(GW + xy_off, struct.pack('<II', *xy))
    u.mem_write(GN + 0x24, b'\x01')
    r.calls.clear()
    r.call(fn, 0x2000a700, 0x2000a700, GW)
    return (len([c for c in r.calls if c[0].endswith('ERASE')]), u.mem_read(GN + 0x24, 1)[0])
check('test 228: hidden at (0, 0): unmarked, not erased; hidden placed, or shown: erased',
      [gerase(f, *o, v, xy) for f, o in (('tc_gerase_img', (0x1d, 0xc, 0x20)), ('tc_gerase_text', (0x2a, 8, 0x2c)),
                                         ('tc_gerase_rect', (0x15, 4, 0x18)))
       for v, xy in ((0, (0, 0)), (0, (0, 7)), (1, (0, 0)))],
      [(0, 0), (1, 1), (1, 1)] * 3)
u.mem_write(0x28e2ad98, rect_erase_was[1])
# test 229: the preset number marked (a preset change's first paint): box 3 (FS4, bottom left) marked whole
PNN, PIC3 = 0x20018a00, 0x20018a40
u.mem_write(PNN, bytes(0x40)); u.mem_write(PIC3, bytes(0x40))
PNUM_W = VIEW + 0xa70
pnum_node_was = bytes(u.mem_read(PNUM_W + 0x2c, 4))
def p229(num_marked):
    u.mem_write(PNUM_W + 0x2c, struct.pack('<I', PNN))
    u.mem_write(VIEW + 0x60 + 0x24 * 3 + 0x20, struct.pack('<I', PIC3))
    u.mem_write(PNN + 0x24, bytes([num_marked])); u.mem_write(PIC3 + 0x24, b'\x00')
    r.call('tc_paint_pre')
    return u.mem_read(PIC3 + 0x24, 1)[0]
p229_off = p229(0)
check('test 229: preset number marked: FS4\'s box marked; not marked: left alone', (p229(1), p229_off), (1, 0))
u.mem_write(PNUM_W + 0x2c, pnum_node_was)
# test 231: the tempo marked (a tap): boxes 3 and 4 (FS4, FS5) marked whole
PIC4, BN = 0x20018a80, 0x20018ac0
u.mem_write(PIC4, bytes(0x40)); u.mem_write(BN, bytes(0x40))
bpm_node_was = bytes(u.mem_read(BPM_W + 0x2c, 4))
u.mem_write(BPM_W + 0x2c, struct.pack('<I', BN))
u.mem_write(VIEW + 0x60 + 0x24 * 4 + 0x20, struct.pack('<I', PIC4))
def p231(marked):
    u.mem_write(BN + 0x24, bytes([marked])); u.mem_write(PIC3 + 0x24, b'\0'); u.mem_write(PIC4 + 0x24, b'\0')
    r.call('tc_paint_pre')
    return u.mem_read(PIC3 + 0x24, 1)[0], u.mem_read(PIC4 + 0x24, 1)[0]
check('test 231: the tempo marked: FS4 and FS5\'s boxes marked', p231(1), (1, 1))
u.mem_write(BPM_W + 0x2c, bpm_node_was)
# test 300 (vs_guard.s): the Stomp DXL settings (records 107, 115, 116) kept when the stock code overwrites them
REC, DIRTY = 0x28461654, 0x2846164d
def rec(i, typ=None, val=None):
    a = REC + i * 40
    if typ is not None:
        u.mem_write(a + 8, bytes([typ])); u.mem_write(a + 12, struct.pack('<I', val))
    return u.mem_read(a + 8, 1)[0], struct.unpack('<I', u.mem_read(a + 12, 4))[0]
def ours():
    return [rec(i) for i in (107, 115, 116)]
def dirty(v=None):
    if v is not None:
        u.mem_write(DIRTY, bytes([v]))
    return u.mem_read(DIRTY, 1)[0]
for i in (107, 115, 116):
    rec(i, 1, 0)
r.call('vg_tick')
check('test 300: never set (floats): nothing noted, nothing set', (ours(), dirty(), [c[0] for c in r.calls]),
      ([(1, 0)] * 3, 0, []))
rec(107, 2, 0x10); rec(115, 2, 0x1234); rec(116, 2, 0x50102)
r.call('vg_tick')
check('  set (ints): noted, nothing written', (dirty(), [c[0] for c in r.calls]), (0, []))
for i in (107, 115, 116):
    rec(i, 1, 0)                            # the reset to defaults (0x28e26754: floats)
r.call('vg_tick')
check('  all reset to floats: each set back, the store unsaved', (ours(), dirty()),
      ([(2, 0x10), (2, 0x1234), (2, 0x50102)], 1))
dirty(0)
rec(115, 2, 0x2234)                         # a change of the user's (an int)
r.call('vg_tick'); rec(115, 1, 0); r.call('vg_tick')
check('  a change noted: the newer value set back', rec(115), (2, 0x2234))
dirty(0)
def usb_writes(uc, addr, size, _):          # the Global Settings received: ours overwritten by ints 0 and a float
    rec(107, 2, 0); rec(115, 2, 0); rec(116, 1, 0)
hk = u.hook_add(UC_HOOK_CODE, usb_writes, begin=0x28df00dc, end=0x28df00dc)
r.extra = {'USB_GLOBALS': 7}
got = r.call('vg_usb', 0x1111, 0x22, 5)
r.extra = {}
u.hook_del(hk)
check('  received from the computer (ints too): set back, its result and arguments passed on, the store unsaved',
      (ours(), got, [c[:4] for c in r.calls if c[0] == 'USB_GLOBALS'], dirty()),
      ([(2, 0x10), (2, 0x2234), (2, 0x50102)], 7, [('USB_GLOBALS', 0x1111, 0x22, 5)], 1))
dirty(0)
def reset_writes(uc, addr, size, _):
    for i in (107, 115, 116):
        rec(i, 1, 0)
hk = u.hook_add(UC_HOOK_CODE, reset_writes, begin=0x28e26754, end=0x28e26754)
r.call('vg_menu_reset')
u.hook_del(hk)
r.call('vg_tick')
check('  the menu\'s reset: left reset (floats), nothing set back', (ours(), dirty()), ([(1, 0)] * 3, 0))
# test 301 (snaps.s tc_cc69_out): MIDI out's CC 69 value, + 4 in bank B
EV, CH = 0x20019000, 0x20019010
SD = AT + sym['snaps_data']
bank_was = bytes(u.mem_read(SD, 1))
def cc69_out(bank, idx):
    u.mem_write(SD, bytes([bank])); u.mem_write(EV + 4, bytes([idx])); u.mem_write(CH, bytes([5]))
    r.call('tc_cc69_out', regs={UC_ARM_REG_R5: EV, UC_ARM_REG_R3: CH})
    return u.reg_read(UC_ARM_REG_R2), u.reg_read(UC_ARM_REG_R3)
check('test 301: CC 69 out: bank A 0..3 as they are, bank B 4..7, the channel read as stock; above 3 left alone',
      [cc69_out(b, i) for b, i in ((0, 0), (0, 3), (1, 0), (1, 3), (1, 9))], [(0, 5), (3, 5), (4, 5), (7, 5), (9, 5)])
u.mem_write(SD, bank_was)
# test 303 (box_ear.s hb_word_cancel): a hold's word ended by its switch pressed again, or by a preset change (any)
HBD = AT + sym['hb_data']
def word_cancel(start, k, slot):
    u.mem_write(HBD + 52, struct.pack('<I', start)); u.mem_write(HBD + 56, bytes([k]))
    r.call('hb_word_cancel', slot & 0xffffffff)
    return struct.unpack('<I', u.mem_read(HBD + 52, 4))[0]
check('test 303: the word: its switch pressed -> ended (start 1); another switch: left; any (-1): ended; none: none',
      [word_cancel(5001, 3, 3), word_cancel(5001, 3, 2), word_cancel(5001, 3, -1), word_cancel(0, 3, -1)],
      [1, 5001, 1, 0])
u.mem_write(HBD + 52, bytes(4))
# test 305 (box_badge.s cy_band): FS2 that cycles held in Play View: the band's fill (the L's rect) from the tile's left,
# its width at the hold's pace, in the colour of the snapshot it will call; none held: hidden
def band(held, tgt, play=1):
    u.mem_write(AT + sym['lp_pending'] + 1, b'\x01')
    u.mem_write(AT + sym['cy_tgt'] + 1, bytes([tgt]))
    u.mem_write(HBD + 4, struct.pack('<I', held))
    u.mem_write(AT + sym['tc_play_on'], bytes([play]))
    r.extra = dict(r.extra or {}, SNAP_MANAGER=0x2812d46c)
    r.call('cy_band')
    return [c[0:1] + tuple(c[2:4]) for c in r.calls if c[0] in ('RECT_SIZE', 'RECT_POS', 'RECT_VIS')
            and c[1] == AT + sym['tc_badge'] + 0xa8 + 0x1c + 0x28 + 0x30 + 0x28 + 24 + 0x1c + 0x28]
hold_us = r.call('lp_hold_get')
half = band(120000 + (hold_us - 120000) // 2, 2)
full = band(hold_us + 5, 2)
u.mem_write(AT + sym['tc_badge'] + 0xa8 + 0x1c + 0x28 + 0x30 + 0x28 + 24 + 0x1c + 0x28 + 0x15, b'\x01')  # (shown: the stub keeps no state)
check('test 305: the band at half the hold: 156 of 312 from x 4, shown; past it: 312; none held: hidden',
      (half[:2], full[1], [c[:2] for c in band(0, 2)]), ([('RECT_POS', 4, 215), ('RECT_SIZE', 156, 46)],
                                                         ('RECT_SIZE', 311, 46), [('RECT_VIS', 0)]))   # (311: test 311's zone begun)
gz = band(hold_us + 1250000, 2)
check('test 312: past the hold time, half the cancel zone gone: 156 wide, eaten from the left (x 160), in the '
      'snapshot\'s colour still (not 311\'s grey)',
      ([c[:3] for c in gz if c[0] in ('RECT_SIZE', 'RECT_POS')], [c[2] != 0x606060 for c in r.calls if c[0] == 'RECT_COLOUR']),
      ([('RECT_POS', 4, 215), ('RECT_SIZE', 156, 46)], [True]))   # (test 313: back to the left)
band(0, 0, 0)
u.mem_write(AT + sym['lp_pending'] + 1, b'\x00')
sys.exit(1 if fails else 0)
