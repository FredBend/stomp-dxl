"""Run port/m4/dsp_meter_xl.s (in the tap_combo module) in unicorn: block costs and their sum from a fake DSP model,
the Edit view paint chain (stock paint first, then the numbers and the Small total drawn with FILL), the browser
chain, and the digits.  Exits non-zero on a failure."""
import os, struct, sys
from unicorn import Uc, UC_ARCH_ARM, UC_MODE_THUMB, UC_MODE_MCLASS, UC_HOOK_CODE
from unicorn.arm_const import *

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_tap import assemble  # noqa: E402

AT = 0x28e46244
code, sym = assemble([(0x1c1, 0x242)])
STACK, RET = 0x2001f000, 0x30000000
DSP_PTR, DSP, TABLE, OBJS = 0x2844c5e8, 0x20010000, 0x20016000, 0x20017000
SLOTS, VIEW, FB = 0x2812d3cc, 0x20018000, 0x20019000
STUBS = {0x28dc5938: 'EDIT_STOCK', 0x28dc7f10: 'BROWSER_STOCK', 0x28e0db88: 'DSP_LOCK', 0x28e0dba0: 'DSP_UNLOCK',
         0x28e2ad40: 'WLOCK', 0x28e2adf0: 'WUNLOCK', 0x100017e8: 'FILL', 0x28e2b008: 'T_INIT', 0x28e2af00: 'T_POS',
         0x28e2ade8: 'T_ANCHOR', 0x28e2ae40: 'T_FONT', 0x28e2ae78: 'T_COLOUR', 0x28e2adc8: 'T_SETTEXT',
         0x28e2ae88: 'T_VIS', 0x28e2aef0: 'T_ERASE', 0x28e2ae38: 'T_DRAW', 0x28df62bc: 'LEVEL', 0x28e151f4: 'LIST_LEN',
         0x28e07324: 'ITEM', 0x28e07e70: 'COST', 0x28e25c70: 'GET_VALUE', 0x28d99534: 'NAME_FIT'}
SETTINGS = {}                       # the menu's virtual settings (menu_xl.py): 0xe3 blocks, 0xe4 total, 0xe5 browser
u = Uc(UC_ARCH_ARM, UC_MODE_THUMB | UC_MODE_MCLASS)
for base, size in ((0x28d00000, 0x200000), (0x28100000, 0x100000), (0x28400000, 0x100000), (0x20000000, 0x20000),
                   (0x10000000, 0x10000), (RET, 0x1000)):
    u.mem_map(base, size)
u.mem_write(AT, code)
for a in STUBS:
    u.mem_write(a, b'\x70\x47')
u.mem_write(RET, b'\x00\xbf')
calls = []


def hook(uc, addr, size, _):
    name = STUBS.get(addr)
    if name:
        calls.append((name, *[uc.reg_read(r) for r in (UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_R2, UC_ARM_REG_R3)]))
        if name in ('EDIT_STOCK', 'BROWSER_STOCK'):
            uc.reg_write(UC_ARM_REG_R0, 0x77)
        if name == 'GET_VALUE':
            sid, out = uc.reg_read(UC_ARM_REG_R0), uc.reg_read(UC_ARM_REG_R1)
            if sid in SETTINGS:
                uc.mem_write(out + 4, struct.pack('<I', SETTINGS[sid]))
            uc.reg_write(UC_ARM_REG_R0, 0 if sid in SETTINGS else 0xfffffffd)


u.hook_add(UC_HOOK_CODE, hook, begin=0x10000000, end=0x28efffff)


def call(fn, *args):
    for r, v in zip((UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_R2, UC_ARM_REG_R3), args):
        u.reg_write(r, v)
    u.reg_write(UC_ARM_REG_SP, STACK)
    u.reg_write(UC_ARM_REG_LR, RET | 1)
    calls.clear()
    u.emu_start((AT + sym[fn]) | 1, RET, count=2000000)
    return u.reg_read(UC_ARM_REG_R0)


fails = 0


def check(what, got, want):
    global fails
    ok = got == want
    fails += not ok
    print(('ok  ' if ok else 'FAIL') + f' {what}: {got}' + ('' if ok else f' (want {want})'))


# Global Settings > HXtra XL > DSP Total / Edit Blocks / Model Browser: r0 which numbers are off, r1 the total's style
def settings(values):
    SETTINGS.clear()
    SETTINGS.update(values)
    call('dm_read_settings')
    SETTINGS.clear()
    return u.reg_read(UC_ARM_REG_R0), u.reg_read(UC_ARM_REG_R1)
check('DSP settings: no menu -> both on, Small', settings({}), (0, 0))
check('  Total Off, Edit Blocks Off', settings({0xe4: 1, 0xe3: 1}), (1, 2))
check('  Total On (Small), Model Browser Off', settings({0xe4: 0, 0xe5: 1}), (2, 0))
check('  values above their max (another build\'s): defaults, browser Off kept', settings({0xe4: 7, 0xe3: 3, 0xe5: 1}), (2, 0))
# DSP Total Off after Small digits were drawn: forgotten without a wipe (the view was repainted whole since, and the wipe
# blacked the preset name: test 85); Small still wipes its old digits before drawing new ones
def total(style, drawn=1):
    u.mem_write(AT + sym['dm_small_drawn'], struct.pack('<I', drawn))
    u.reg_write(UC_ARM_REG_R4, FB)
    call('dm_total', 0xffffffff, style)
    return [c[0] for c in calls if c[0] == 'FILL'], struct.unpack('<I', u.mem_read(AT + sym['dm_small_drawn'], 4))[0]
check('Total Off after Small digits: no wipe, forgotten', total(2), ([], 0))
check('  Small after Small digits: the old ones wiped first', total(0), (['FILL'], 0))
# the Edit view's preset name fit (0x28dc50d6): with DSP Total On its width leaves the total's room (ends at x 266)
def name_fit(values):
    SETTINGS.clear()
    SETTINGS.update(values)
    call('dm_name_fit', 0x1111, 0x2222, 3, 250 - 12)
    SETTINGS.clear()
    return [c[1:5] for c in calls if c[0] == 'NAME_FIT']
check('Edit name fit, Total On: 53 px less, other arguments kept', name_fit({}), [(0x1111, 0x2222, 3, 250 - 12 - 53)])
check('  Total Off: as stock', name_fit({0xe4: 1}), [(0x1111, 0x2222, 3, 250 - 12)])
# a DSP model: records 0, 1, 2 hold blocks costing 12.34 %, 7.50 %, 20.49 %; the rest none
u.mem_write(DSP_PTR, struct.pack('<I', DSP))
u.mem_write(DSP + 0x4400, struct.pack('<I', TABLE))
for i in range(16):
    u.mem_write(DSP + 0x54 * i + 0x14, struct.pack('<I', 0xff))       # no handle
for i, (h, cost) in enumerate(((3, 1234), (5, 750), (9, 2049))):
    obj = OBJS + 0x100 * i
    u.mem_write(DSP + 0x54 * i + 0x14, struct.pack('<I', h))
    u.mem_write(TABLE + 4 * h + 0x24, struct.pack('<I', obj))
    u.mem_write(obj + 5, b'\x01')
    u.mem_write(obj + 0x44, struct.pack('<I', cost))
check('blocks total: 12 + 8 + 20 per cent, under the DSP lock', (call('dm_blocks_total'),
      [c[0] for c in calls]), (40, ['DSP_LOCK', 'DSP_UNLOCK']))
u.mem_write(DSP_PTR, b'\0' * 4)
check('no DSP model: -1, no lock', (call('dm_blocks_total') & 0xffffffff, [c[0] for c in calls]), (0xffffffff, []))
u.mem_write(DSP_PTR, struct.pack('<I', DSP))

# the Edit view: slot 0 shows block record 0 (image 0x100, 24x24 at x 41, y 0xa5 bottom-left anchor 0), slot 1 empty
for k in range(8):
    w = VIEW + 0x4a4 + 0x24 * k
    u.mem_write(w, struct.pack('<I', 0x67) + b'\0' * 0x20)
u.mem_write(VIEW + 0x4a4, struct.pack('<I', 0x100))
u.mem_write(VIEW + 0x4a4 + 0xc, struct.pack('<5I', 41, 0xa5, 24, 24, 0))
u.mem_write(VIEW + 0x4a4 + 0x1d, b'\x01')
got = call('dm_edit_paint', FB, VIEW)
names = [c[0] for c in calls]
check('Edit paint: the stock paint first, with its arguments', calls[0][:3], ('EDIT_STOCK', FB, VIEW))
check('  its result passed on', got, 0x77)
check('  the costs read under the DSP lock, then drawn under the widget lock',
      [n for n in names if n in ('DSP_LOCK', 'DSP_UNLOCK', 'WLOCK', 'WUNLOCK')], ['DSP_LOCK', 'DSP_UNLOCK', 'WLOCK', 'WUNLOCK'])
fills = [c for c in calls if c[0] == 'FILL']
check('  digits drawn (black on the block, white for the total)', len(fills) > 10, True)
check('  every FILL into the framebuffer', {c[1] for c in fills}, {FB})
# the browser at another level: its stock paint, then only the total
u.mem_write(VIEW + 0x40, b'\x01')
got = call('dm_browser_paint', FB, VIEW)
check('browser paint: stock first, result passed on', (calls[0][:3], got), (('BROWSER_STOCK', FB, VIEW), 0x77))
check('  not the model level: no costs asked', [c[0] for c in calls if c[0] in ('LEVEL', 'ITEM', 'COST')], [])
# digits
buf = 0x2001e000
end = call('dm_digits', 75, buf)
check('digits 75', bytes(u.mem_read(buf, end - buf)), b'75')
end = call('dm_digits', 1234, buf)
check('digits capped at 999', bytes(u.mem_read(buf, end - buf)), b'999')
sys.exit(1 if fails else 0)
