"""Run port/m4/snaps.s (in the tap_combo module) in unicorn: moves within and across the two banks of four snapshots,
records kept, a save in bank B done from bank A and back, a preset load resetting the banks.  Exits non-zero on a failure."""
import os, struct, sys
from unicorn import Uc, UC_ARCH_ARM, UC_MODE_THUMB, UC_MODE_MCLASS, UC_HOOK_CODE
from unicorn.arm_const import *

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_tap import assemble  # noqa: E402

AT = 0x28e46244
code, sym = assemble([(0x1c1, 0x242)])
MGR, REC, RECS, CUR, PREV, BUSY = 0x2812d46c, 0x278, 0xc, 0xa03, 0xa04, 0xc81
STACK, RET = 0x20010000, 0x30000000
STUBS = {0x28de8dcc: 'SELECT', 0x28de718c: 'REC_INIT', 0x28e2ae80: 'LOCK', 0x28e2aef8: 'UNLOCK', 0x28e2af78: 'MEMCPY',
         0x28e2afb8: 'MEMSET', 0x28dbb630: 'REDRAW', 0x28dea144: 'PARSE', 0x28df0908: 'SER1', 0x28df0d38: 'SER2', 0x28dcba40: 'PAINTER',
         0x28dd89d0: 'LED'}
u = Uc(UC_ARCH_ARM, UC_MODE_THUMB | UC_MODE_MCLASS)
u.mem_map(0x28d00000, 0x200000)
u.mem_map(0x28100000, 0x100000)
u.mem_map(0x20000000, 0x20000)
u.mem_map(RET, 0x1000)
u.mem_write(AT, code)
for a in STUBS:
    u.mem_write(a, b'\x70\x47')
u.mem_write(0x28df0908, b'\xbd\xe8\xf0\x81')        # SER1 body: pop.w {r4-r8, pc} (its push.w ran in our trampoline)
u.mem_write(0x28df0d38, b'\xbd\xe8\xf0\x8f')        # SER2 body: pop.w {r4-r11, pc}
u.mem_write(0x28dea144, b'\xbd\xe8\xf0\x8f')        # PARSE body: the same
u.mem_write(0x28dd89d0, b'\xbd\xe8\xf0\x8f')        # LED refresh body: the same
calls = []


def hook(uc, addr, size, _):
    name = STUBS.get(addr)
    if not name:
        return
    r0, r1, r2 = (uc.reg_read(r) for r in (UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_R2))
    calls.append((name, r0, r1, r2, uc.mem_read(MGR + CUR, 1)[0]))
    if name == 'MEMCPY':
        uc.mem_write(r0, bytes(uc.mem_read(r1, r2)))
    elif name == 'MEMSET':
        uc.mem_write(r0, bytes([r1 & 0xff]) * r2)
    elif name == 'REC_INIT':
        uc.mem_write(r1, b'B' + bytes(uc.mem_read(r2, 10)))    # a default record: 'B' then its name
    elif name == 'SELECT':
        uc.mem_write(MGR + CUR, bytes([r1]))
        uc.reg_write(UC_ARM_REG_R0, 7)
        boxes_held.append(uc.mem_read(0x2812b5e8 + 3, 1)[0])


boxes_held = []


u.hook_add(UC_HOOK_CODE, hook, begin=0x28d00000, end=0x28efffff)


def call(fn, *args):
    for r, v in zip((UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_R2, UC_ARM_REG_R3), args):
        u.reg_write(r, v)
    u.reg_write(UC_ARM_REG_SP, STACK)
    u.reg_write(UC_ARM_REG_LR, RET | 1)
    calls.clear()
    u.emu_start((AT + sym[fn]) | 1, RET, count=2000000)
    return u.reg_read(UC_ARM_REG_R0)


def rec(i):
    return bytes(u.mem_read(MGR + RECS + REC * i, 4))


def shadow(i):
    return bytes(u.mem_read(AT + sym['snaps_shadow'] + REC * i, 4))


def live():
    return u.mem_read(AT + sym['snaps_data'], 1)[0]


fails = 0


def check(what, got, want):
    global fails
    ok = got == want
    fails += not ok
    print(('ok  ' if ok else 'FAIL') + f' {what}: {got}' + ('' if ok else f' (want {want})'))


for i in range(4):                                  # bank A: records 'A0'..'A3'
    u.mem_write(MGR + RECS + REC * i, b'A%d--' % i)
u.mem_write(MGR + CUR, b'\x02')
call('tc_snap_goto', MGR, 1)
check('snapshot 2 from 3, bank A: stock select(1)', [(c[0], c[2]) for c in calls if c[0] == 'SELECT'], [('SELECT', 1)])
u.mem_write(MGR + CUR, b'\x02')
boxes_held.clear()
got = call('tc_snap_goto', MGR, 5)                  # snapshot 6 from snapshot 3
check('  across banks: the boxes held (view +3) during select, released after (one paint, no flicker)',
      (boxes_held, u.mem_read(0x2812b5e8 + 3, 1)[0]), ([1], 0))
sel = [c for c in calls if c[0] == 'SELECT']
check('snapshot 6 from 3: one select(1), from record 0 standing for snapshot 3', [(c[2], c[4]) for c in sel], [(1, 0)])
check('  bank B made: four default records', [c[0] for c in calls].count('REC_INIT'), 4)
check('  bank B live, its records in the manager', (live(), [rec(i)[:1] for i in range(4)]), (1, [b'B'] * 4))
check('  bank A waits in the shadow, unchanged', [shadow(i) for i in range(4)], [b'A0--', b'A1--', b'A2--', b'A3--'])
check('  select result passed on', got, 7)
check('number shown: 6', call('tc_snap_number') + 1, 6)
call('tc_snap_goto', MGR, 7)
check('snapshot 8 in bank B: stock select(3)', [(c[0], c[2]) for c in calls if c[0] == 'SELECT'], [('SELECT', 3)])
call('tc_snap_goto', MGR, 0)
check('snapshot 1 from 8: back to bank A', (live(), [rec(i) for i in range(4)]), (0, [b'A0--', b'A1--', b'A2--', b'A3--']))
check('  bank B kept in the shadow', [shadow(i)[:1] for i in range(4)], [b'B'] * 4)
check('  no new defaults', [c[0] for c in calls].count('REC_INIT'), 0)
call('tc_snap_goto', MGR, 4)                        # into bank B again, then save there
check('number shown: 5', call('tc_snap_number') + 1, 5)
call('tc_ser2_entry', 0x1111, 0x2222)
check('HX Edit reading the preset in bank B: no flip, the serializer only', [c[0] for c in calls if c[0] in ('SELECT', 'SER2')], ['SER2'])
u.mem_write(AT + sym['snaps_data'] + 6, b'\x01')         # the preset file's save (pk_serialize)
call('tc_ser2_entry', 0x1111, 0x2222)
u.mem_write(AT + sym['snaps_data'] + 6, b'\x00')
names = [c[0] for c in calls if c[0] in ('SELECT', 'SER2')]
check('save in bank B: no flip any more (test 96), the serializer only, with its own arguments, on bank B',
      (names, [(c[1], c[2]) for c in calls if c[0] == 'SER2'], live(), rec(0)[:1]), (['SER2'], [(0x1111, 0x2222)], 1, b'B'))
call('tc_ser1_entry', 0x3333, 0)
check('the other serializer: the same', [c[0] for c in calls if c[0] in ('SELECT', 'SER1')], ['SER1'])
# the LED refresh: held while snaps_data + 2 is set (only the old save flip set it), stock otherwise
held = AT + sym['snaps_led_held']
call('tc_led_entry', 0x5555, 9)
check('LED refresh: the stock refresh', [(c[0], c[1], c[2]) for c in calls if c[0] == 'LED'], [('LED', 0x5555, 9)])
check('  a save no longer sets the flip mark', u.mem_read(AT + sym['snaps_data'] + 2, 1)[0], 0)
u.mem_write(MGR + CUR, b'\x01')
check('  the command LEDs\' current snapshot: the live bank\'s (6)', call('tc_cur_abs', MGR) + 1, 6)
u.mem_write(MGR + CUR, b'\x00')
call('tc_snap_goto', MGR, 0)
call('tc_ser1_entry', 0x3333, 0)
check('save in bank A: no flip', [c[0] for c in calls if c[0] in ('SELECT', 'SER1')], ['SER1'])
call('tc_snap_goto', MGR, 6)
call('tc_parse_entry', 0x4444, 0)
check('preset load: bank A, no bank B, parser reached', (live(), u.mem_read(AT + sym['snaps_data'] + 1, 1)[0],
      [c[0] for c in calls if c[0] == 'PARSE']), (0, 0, ['PARSE']))
u.mem_write(MGR + BUSY, b'\x01')
call('tc_snap_goto', MGR, 6)
check('busy: stock select of the index within the bank', [(c[0], c[2]) for c in calls if c[0] == 'SELECT'], [('SELECT', 2)])
u.mem_write(MGR + BUSY, b'\x00')
# a preset saved on 6 loaded while the manager is busy (a preset change, not the power-on load): across to bank B all the
# same, busy kept as it was (user, 2026-11-29: it came back on 2)
u.mem_write(AT + sym['snaps_data'] + 5, b'\x01')         # bank B staged by the key read
u.mem_write(AT + sym['snaps_load_cur'], b'\x06')
u.mem_write(MGR + BUSY, b'\x01')
u.mem_write(MGR + CUR, b'\x00')
call('tc_parse_entry', 0x4444, 0)
check('preset saved on 6: no move at the parse (the load has no blocks yet), still pending',
      ([c[0] for c in calls if c[0] == 'SELECT'], live(), u.mem_read(AT + sym['snaps_load_cur'], 1)[0]), ([], 0, 6))
call('snaps_load_move')
check('  at the footswitch apply after the load (busy): bank B live, select(1), busy restored, used up',
      ([c[0] for c in calls if c[0] == 'SELECT'], live(), u.mem_read(MGR + BUSY, 1)[0],
       u.mem_read(AT + sym['snaps_load_cur'], 1)[0]), (['SELECT'], 1, 1, 0))
call('snaps_load_move')
check('  the next apply, nothing pending: no select', [c[0] for c in calls if c[0] == 'SELECT'], [])
u.mem_write(MGR + BUSY, b'\x00')
call('tc_snap_goto', MGR, 0)
u.mem_write(0x20018000 + 0x60 + 0x24 * 2, struct.pack('<I', 317))
call('tc_snap_paint', 0x20018000, 2, 6)
check('the box picture ID forgotten, so the painter sets it', struct.unpack('<I', u.mem_read(0x20018000 + 0x60 + 0x24 * 2, 4))[0], 0)
check('a snapshot 7 box: the painter gets 2, never past its four', [(c[0], c[3]) for c in calls], [('PAINTER', 2)])
# Command Center snapshot LEDs: current as 0..7, colours from the bank they live in
for i in range(4):
    u.mem_write(MGR + RECS + REC * i + 0x26c, bytes([10 + i]))          # live bank A colours 10..13
u.mem_write(MGR + CUR, b'\x01')
check('current 0..7 in bank A', call('tc_cur_abs', MGR), 1)
check('colour of snapshot 3 (bank A, live)', call('tc_colour_abs', MGR, 2), 12)
call('tc_parse_entry', 0, 0)                        # no bank B yet
check('colour of snapshot 7 with no bank B: none', call('tc_colour_abs', MGR, 6), 0)
call('tc_snap_goto', MGR, 6)                        # bank B made, live; bank A to the shadow
for i in range(4):
    u.mem_write(MGR + RECS + REC * i + 0x26c, bytes([20 + i]))          # live bank B colours 20..23
check('current 0..7 in bank B', call('tc_cur_abs', MGR), 6)
check('colour of snapshot 7 (bank B, live)', call('tc_colour_abs', MGR, 6), 22)
check('colour of snapshot 2 (bank A, in the shadow)', call('tc_colour_abs', MGR, 1), 11)
# the snapshot box painter, for a box of the bank not live: its record reads go to the shadow, current matches no box
STUBS.update({0x28de96d0: 'NAME', 0x28de96e0: 'EDITED'})
for a in (0x28de96d0, 0x28de96e0):
    u.mem_write(a, b'\x70\x47')
u.mem_write(0x28de8dbc, bytes.fromhex('4ff41e7301fb0301 91f87802 7047'.replace(' ', '')))   # the stock colour read

u.mem_write(MGR + CUR, b'\x01')                     # bank B live (from above), current snapshot 6
data = AT + sym['snaps_data']
u.mem_write(data + 4, bytes([0]))                   # painting a bank A box
check('painting bank A from B: colour from the shadow', call('tc_pr_colour', MGR, 2), 12)
call('tc_pr_name', MGR, 2)
nm = [c for c in calls if c[0] == 'NAME']
check('  name read on the shadow', (nm[0][1], nm[0][2]), (AT + sym['snaps_shadow'] - 0xc, 2))
check('  current matches no box', call('tc_pr_current', MGR), 0xff)
u.mem_write(data + 4, bytes([1]))                   # a bank B box: stock
check('painting bank B from B: the manager', call('tc_pr_colour', MGR, 2), 22)
check('  current as is', call('tc_pr_current', MGR), 1)
u.mem_write(data + 4, bytes([0xff]))                # not painting: stock
check('not painting: current as is', call('tc_pr_current', MGR), 1)
call('tc_snap_paint', 0x20018000, 2, 5)
check('box of snapshot 6: painter gets 1, the bank marked then cleared', ([(c[0], c[3]) for c in calls if c[0] == 'PAINTER'],
      u.mem_read(data + 4, 1)[0]), ([('PAINTER', 1)], 0xff))
call('tc_parse_entry', 0, 0)                        # bank A only, no bank B
u.mem_write(data + 4, bytes([1]))
check('no bank B yet: colour none', call('tc_pr_colour', MGR, 2), 0)
check('  name its default', bytes(u.mem_read(call('tc_pr_name', MGR, 2), 11)), b'SNAPSHOT 7\x00')
check('  current matches no box', call('tc_pr_current', MGR), 0xff)
u.mem_write(data + 4, bytes([0xff]))
u.mem_write(data + 4, bytes([1]))
u.mem_write(data + 4, bytes([0xff]))
# the 5..8 box pictures (the test build's map: 0xffff -> 0xffff)
u.mem_write(data + 4, bytes([1]))
check('painting a 5..8 box: a mapped picture taken', (call('tc_snap58', 0, 0xffff), u.reg_read(UC_ARM_REG_R1)), (1, 0xffff))
check('  an unmapped one left', call('tc_snap58', 0, 0x123), 0)
u.mem_write(data + 4, bytes([0]))
check('painting a 1..4 box: stock pictures', call('tc_snap58', 0, 0xffff), 0)
u.mem_write(data + 4, bytes([0xff]))
# every setImage while bank B is live: Icon_Snapshot1..4 -> 5..8 (the test build's map: 0xffff -> 0xffff)
u.mem_map(0x10000000, 0x1000)
u.mem_write(0x10000000, b'\x70\x47')
seen = []
u.hook_add(UC_HOOK_CODE, lambda uc, a, s, _: seen.append((uc.reg_read(UC_ARM_REG_R1), uc.reg_read(UC_ARM_REG_R2))),
           begin=0x10000000, end=0x10000000)
u.mem_write(data, bytes([1]))
call('tc_setimage_any', 0x111, 0xffff, 0x77)
call('tc_setimage_any', 0x111, 0x123, 0x77)
u.mem_write(data, bytes([0]))
call('tc_setimage_any', 0x111, 0xffff, 0x77)
check('setImage: in bank B mapped, other pictures and bank A as is, r2 kept', seen, [(0xffff, 0x77), (0x123, 0x77), (0xffff, 0x77)])
# MIDI CC 69: a value 0..7 (marked by the value path's manager read) goes to tc_snap_goto, else the stock select
STUBS[0x28d98c34] = 'GETTER'
u.mem_write(0x28d98c34, b'\x70\x47')
u.mem_write(data, bytes([0, 0]))
u.mem_write(MGR + CUR, b'\x01')
call('tc_cc69_value')
check('CC 69 value: marked', u.mem_read(data + 7, 1)[0], 1)
call('tc_cc69_select', MGR, 6)
check('  value 6 -> snapshot 7: bank B made, select(2), mark cleared',
      ([c[2] for c in calls if c[0] == 'SELECT'], u.mem_read(data, 1)[0], u.mem_read(data + 7, 1)[0]), ([2], 1, 0))
call('tc_cc69_select', MGR, 3)
check('  unmarked (next / previous): the stock select of its index', [c[2] for c in calls if c[0] == 'SELECT'], [3])
TXT = 0x2000f800
u.mem_write(TXT, b'CC69:002\0')
STUBS[0x28e2adc8] = 'SET_TEXT'
u.mem_write(0x28e2adc8, b'\x70\x47')
call('tc_cc69_text', 0x555, TXT, 8)
st = [c for c in calls if c[0] == 'SET_TEXT'][0]
check('  preset list in bank B: CC69:006', bytes(u.mem_read(st[2], 8)), b'CC69:006')
u.mem_write(data, bytes([0]))
call('tc_cc69_text', 0x555, TXT, 8)
st = [c for c in calls if c[0] == 'SET_TEXT'][0]
check('  in bank A: as is', (st[2], st[3]), (TXT, 8))
# Snapshot mode arrows: next past 4 goes to 5, previous before 5 goes to 4, inside a bank the stock select
u.mem_write(data, bytes([0]))
u.mem_write(data + 3, b'\0')
u.mem_write(MGR + CUR, b'\x03')
check('next on 4: current read as is, marked', (call('tc_step_next_cur', MGR), u.mem_read(data + 3, 1)[0]), (3, 1))
call('tc_step_select', MGR, 0)
check('  -> snapshot 5: bank B live, select(0)', ([c[2] for c in calls if c[0] == 'SELECT'], u.mem_read(data, 1)[0], u.mem_read(data + 3, 1)[0]), ([0], 1, 0))
u.mem_write(MGR + CUR, b'\x01')
call('tc_step_next_cur', MGR)
call('tc_step_select', MGR, 2)
check('next on 6: the stock select of 7 (index 2), no mark', ([c[2] for c in calls if c[0] == 'SELECT'], u.mem_read(data, 1)[0]), ([2], 1))
u.mem_write(MGR + CUR, b'\x00')
check('previous on 5: marked', (call('tc_step_prev_cur', MGR), u.mem_read(data + 3, 1)[0]), (0, 2))
call('tc_step_select', MGR, 3)
check('  -> snapshot 4: bank A live, select(3)', ([c[2] for c in calls if c[0] == 'SELECT'], u.mem_read(data, 1)[0]), ([3], 0))
u.mem_write(MGR + CUR, b'\x03')
call('tc_step_prev_cur', MGR)
check('previous on 4: no mark', u.mem_read(data + 3, 1)[0], 0)
u.mem_write(data, bytes([1]))
call('tc_snap_paint_live', 0x20018000, 2, 1)
check('Snapshot mode box 1 in bank B: painted as snapshot 6 (painter index 1)', [(c[0], c[3]) for c in calls if c[0] == 'PAINTER'], [('PAINTER', 1)])
u.mem_write(data, bytes([0]))
# a move across: the bank byte already flipped while select runs (its box repaints take the new bank)
seen_bank = []
u.hook_add(UC_HOOK_CODE, lambda uc, a, s, _: seen_bank.append(uc.mem_read(data, 1)[0]), begin=0x28de8dcc, end=0x28de8dcc)
u.mem_write(data, bytes([1]))
u.mem_write(MGR + CUR, b'\x03')
seen_bank.clear()
call('tc_snap_goto', MGR, 0)                        # from 8 to 1
check('8 -> 1: bank A already live during the select, and after', (seen_bank, u.mem_read(data, 1)[0]), ([0], 0))
u.mem_write(MGR + CUR, b'\x03')
seen_bank.clear()
call('tc_snap_goto', MGR, 4)                        # from 4 to 5
check('4 -> 5: bank B already live during the select, and after', (seen_bank, u.mem_read(data, 1)[0]), ([1], 1))
sys.exit(1 if fails else 0)
