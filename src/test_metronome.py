"""Run port/m4/metronome_xl.s (in the tap_combo module) in unicorn: the looper-test stand-ins, the slot category, the
footswitch assign's category and the LED colour entry.  Exits non-zero on a failure."""
import os, struct, sys
from unicorn import Uc, UC_ARCH_ARM, UC_MODE_THUMB, UC_MODE_MCLASS, UC_HOOK_CODE
from unicorn.arm_const import *

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_tap import assemble  # noqa: E402

AT = 0x28e46244
code, sym = assemble([(0x1c1, 0x242)])
STACK, RET = 0x2001f000, 0x30000000
LED_BACK, CATEGORY, BOX_CAT = 0x28dbaf18, 0x28e1548c, 0x28e15514
u = Uc(UC_ARCH_ARM, UC_MODE_THUMB | UC_MODE_MCLASS)
for base, size in ((0x28d00000, 0x200000), (0x20000000, 0x20000), (RET, 0x1000)):
    u.mem_map(base, size)
u.mem_write(AT, code)
u.mem_write(RET, b'\x00\xbf')
u.mem_write(LED_BACK, b'\x00\xbf')
u.mem_write(CATEGORY, b'\x70\x47')
u.mem_write(BOX_CAT, b'\x70\x47')
seen = {}


def hook(uc, addr, size, _):
    if addr == LED_BACK:
        seen['led'] = (uc.reg_read(UC_ARM_REG_R0), uc.reg_read(UC_ARM_REG_CPSR) >> 28)
        uc.emu_stop()
    elif addr == BOX_CAT:
        uc.mem_write(uc.reg_read(UC_ARM_REG_R3), bytes([seen.get('box', 0x19)]))
        uc.reg_write(UC_ARM_REG_R0, 0x55)
    elif addr == CATEGORY:
        uc.mem_write(uc.reg_read(UC_ARM_REG_R2), b'\x19')         # the stock: Unknown for a model with no category
        uc.reg_write(UC_ARM_REG_R0, 0)


u.hook_add(UC_HOOK_CODE, hook, begin=LED_BACK, end=LED_BACK)
u.hook_add(UC_HOOK_CODE, hook, begin=CATEGORY, end=CATEGORY)
u.hook_add(UC_HOOK_CODE, hook, begin=BOX_CAT, end=BOX_CAT)


def call(fn, regs=(), stack=b''):
    for r, v in regs:
        u.reg_write(r, v)
    u.mem_write(STACK, stack.ljust(0x60, b'\0'))
    u.reg_write(UC_ARM_REG_SP, STACK)
    u.reg_write(UC_ARM_REG_LR, RET | 1)
    u.emu_start((AT + sym[fn]) | 1, RET, count=10000)


fails = 0


def check(what, got, want):
    global fails
    ok = got == want
    fails += not ok
    print(('ok  ' if ok else 'FAIL') + f' {what}: {got}' + ('' if ok else f' (want {want})'))


def info_at(off, preset_id, category):        # a block info whose category byte is at sp+off: preset ID at sp+off-0xb
    s = bytearray(0x60)
    struct.pack_into('<I', s, off - 0xb, preset_id)
    s[off] = category
    return bytes(s)


for fn, reg, off in (('metronome_cat_r3_28', UC_ARM_REG_R3, 0x28), ('metronome_cat_r3_48', UC_ARM_REG_R3, 0x48),
                     ('metronome_cat_r2_34', UC_ARM_REG_R2, 0x34), ('metronome_cat_r3_20', UC_ARM_REG_R3, 0x20)):
    call(fn, stack=info_at(off, 181, 0x12))
    a = u.reg_read(reg)
    call(fn, stack=info_at(off, 180, 0x12))
    b = u.reg_read(reg)
    check(f'{fn}: the Metronome not a looper, a real looper still one', (a, b), (5, 0x12))
s = bytearray(0x60)
s[0x10], s[5], s[6] = 0x12, 181, 0
call('metronome_slot', stack=bytes(s))
check('slot category: Metronome -> Volume/Pan teal', u.reg_read(UC_ARM_REG_R2), 0x10)
s[5] = 100
call('metronome_slot', stack=bytes(s))
check('slot category: another looper kept', u.reg_read(UC_ARM_REG_R2), 0x12)
s = bytearray(0x60)                         # the whole-flow build: block info at sp+0x34, its category at sp+0x40
s[0x40], s[0x35], s[0x36] = 0x12, 181, 0
call('metronome_slot_rebuild', stack=bytes(s))
check('whole-flow build: Metronome -> Volume/Pan teal (not the looper picture path)', u.reg_read(UC_ARM_REG_R3), 0x10)
s[0x35] = 100
call('metronome_slot_rebuild', stack=bytes(s))
check('  another looper kept', u.reg_read(UC_ARM_REG_R3), 0x12)
OUT = 0x20010000
call('metronome_assign_cat', regs=((UC_ARM_REG_R0, 7), (UC_ARM_REG_R1, 181), (UC_ARM_REG_R2, OUT)))
check('assign: the Metronome gets Volume (0xe), not Unknown', u.mem_read(OUT, 1)[0], 0x0e)
call('metronome_assign_cat', regs=((UC_ARM_REG_R0, 7), (UC_ARM_REG_R1, 50), (UC_ARM_REG_R2, OUT)))
check('assign: another model kept as the stock said', u.mem_read(OUT, 1)[0], 0x19)
call('metronome_led_colour', regs=((UC_ARM_REG_R0, 0x19), (UC_ARM_REG_R1, 1)))
check('LED colour: 0x19 as Volume, then subs #4 / cmp #0x12 (r0 10, carry clear: not higher, the table path)',
      (seen['led'][0], bool(seen['led'][1] & 2)), (10, False))
call('metronome_led_colour', regs=((UC_ARM_REG_R0, 5), (UC_ARM_REG_R1, 1)))
check('LED colour: another category as stock', seen['led'][0], 1)
BOXOUT = 0x20011000
call('metronome_box_cat', regs=((UC_ARM_REG_R3, BOXOUT),))
check('box category: Unknown (the Metronome) -> Volume, result kept', (u.mem_read(BOXOUT, 1)[0], u.reg_read(UC_ARM_REG_R0)), (0x0e, 0x55))
seen['box'] = 0x10
call('metronome_box_cat', regs=((UC_ARM_REG_R3, BOXOUT),))
check('box category: another kept', u.mem_read(BOXOUT, 1)[0], 0x10)
sys.exit(1 if fails else 0)
