"""Run port/m4/preset_keys.s with snaps.s's bank B key in unicorn: a save writes the map then key 0x64 and counts it in the
TOC; a load finds the key in section 10 (after the names array) and the parser's entry makes it bank B; files without the
key, or with another magic, load with no bank B.  Exits non-zero on a failure."""
import os, struct, sys
from unicorn import Uc, UC_ARCH_ARM, UC_MODE_THUMB, UC_MODE_MCLASS, UC_HOOK_CODE
from unicorn.arm_const import *

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_tap import assemble  # noqa: E402

AT = 0x28e46244
code, sym = assemble([(0x1c1, 0x242)])
MGR, REC, RECS = 0x2812d46c, 0x278, 0xc
STACK, RET = 0x20010000, 0x30000000
STREAM, SINK, WRITE_FN, BUF = 0x20012000, 0x20012100, 0x28d00100, 0x20014000
SERIALIZE, TOC_WRITE, SECTION_READ, PRESET, PRESET_FLAG = 0x28df0d34, 0x28df0c1c, 0x28df59e0, 0x28d95248, 0x28e08810
MEMCPY, PARSE_BODY = 0x28e2af78, 0x28dea144
u = Uc(UC_ARCH_ARM, UC_MODE_THUMB | UC_MODE_MCLASS)
u.mem_map(0x28d00000, 0x200000)
u.mem_map(0x28100000, 0x100000)
u.mem_map(0x20000000, 0x20000)
u.mem_map(RET, 0x1000)
u.mem_write(AT, code)
for a in (SERIALIZE, TOC_WRITE, SECTION_READ, PRESET, PRESET_FLAG, MEMCPY, WRITE_FN):
    u.mem_write(a, b'\x70\x47')
u.mem_write(0x28da93ac, b'\x70\x47')                # the µs clock (box_ear.s tc_ear_stale, from tc_parse_entry since RC5)
u.mem_write(PARSE_BODY, b'\xbd\xe8\xf0\x8f')        # pop.w {r4-r11, pc}: its push.w ran in our entry
u.mem_write(STREAM, struct.pack('<II', SINK, WRITE_FN | 1))
written, section, flag, saving = [], [b''], [0], []


def hook(uc, addr, size, _):
    r = [uc.reg_read(x) for x in (UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_R2, UC_ARM_REG_R3)]
    if addr == WRITE_FN:
        assert r[0] == SINK
        written.append(bytes(uc.mem_read(r[1], r[2])))
    elif addr == SERIALIZE:
        written.append(b'<map>')
        saving.append(uc.mem_read(AT + sym['snaps_data'] + 6, 1)[0])
        uc.reg_write(UC_ARM_REG_R0, 7)
    elif addr == TOC_WRITE:
        uc.reg_write(UC_ARM_REG_R0, 3)
    elif addr == PRESET_FLAG:
        uc.reg_write(UC_ARM_REG_R0, flag[0])
    elif addr == MEMCPY:
        uc.mem_write(r[0], bytes(uc.mem_read(r[1], r[2])))
    elif addr == SECTION_READ:
        sp = uc.reg_read(UC_ARM_REG_SP)
        assert (r[1], r[3], struct.unpack('<I', uc.mem_read(sp, 4))[0]) == (10, BUF, 0x5000), (r, hex(sp))
        uc.mem_write(BUF, section[0])
        uc.reg_write(UC_ARM_REG_R0, len(section[0]) or (-0x2a & 0xffffffff))


u.hook_add(UC_HOOK_CODE, hook, begin=0x28d00000, end=0x28efffff)


def call(fn, *args, stack=()):
    for reg, v in zip((UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_R2, UC_ARM_REG_R3), args):
        u.reg_write(reg, v)
    u.mem_write(STACK, b''.join(struct.pack('<I', v) for v in stack) or b'\0' * 4)
    u.reg_write(UC_ARM_REG_SP, STACK)
    u.reg_write(UC_ARM_REG_LR, RET | 1)
    u.emu_start((AT + sym[fn]) | 1, RET, count=2000000)
    return u.reg_read(UC_ARM_REG_R0)


fails = 0


def check(what, got, want):
    global fails
    ok = got == want
    fails += not ok
    print(('ok  ' if ok else 'FAIL') + f' {what}: {got if len(repr(got)) < 120 else repr(got)[:120]}' + ('' if ok else f' (want {want})'))


data, shadow = AT + sym['snaps_data'], AT + sym['snaps_shadow']
staged = shadow + 4 * REC
recs = b''.join(bytes([0x50 + i]) * REC for i in range(4))      # bank B's records: 'P', 'Q', 'R', 'S'
LEN = 8 + 4 * REC
HEAD = bytes([0x64, 0xc5, LEN >> 8, LEN & 0xff]) + b'HX8B\x01\0\0\0'

# saves
u.mem_write(data, bytes([0, 0]))
written.clear()
check('save, no bank B: the serializer result', call('pk_serialize', STREAM, 0), 7)
check('  the file: the map only', written, [b'<map>'])
written.clear()
call('pk_toc', STREAM, 0)
check('  the TOC: no count rewritten', written, [])
u.mem_write(data, bytes([0, 1]))
u.mem_write(shadow, recs)
written.clear()
call('pk_serialize', STREAM, 0)
def head(cur, main_b=0):                # the live snapshot 1..8, then 1 when the map holds bank B (test 96), in the spare bytes
    return HEAD[:9] + bytes([cur, main_b]) + HEAD[11:]


check('save, bank B in the shadow: map, head (live 1), its records', written, [b'<map>', head(1), recs])
written.clear()
flag[0] = 1
call('pk_toc', STREAM, 0)
check('  the TOC: the count 1 + 9 + key 12 flag, our key', written, [bytes([0x80 | (1 + 9 + 1)])])
u.mem_write(data, bytes([1, 1]))
u.mem_write(MGR + RECS, recs[::-1])
written.clear()
call('pk_serialize', STREAM, 0)
check('save, bank B live: the map holds bank B (no flip), head (live 5, map bank B), bank A from the shadow',
      written, [b'<map>', head(5, 1), recs])
u.mem_write(MGR + 0xa03, b'\x03')
written.clear()
call('pk_serialize', STREAM, 0)
check('  on snapshot 8: head (live 8, map bank B)', written[1], head(8, 1))
u.mem_write(MGR + 0xa03, b'\x00')

check('the serializer ran marked as the file save, unmarked after', (set(saving), u.mem_read(data + 6, 1)[0]), ({1}, 0))

# loads
names = bytes([0x0c, 0x92, 0xa1]) + b'a' + bytes([0xd9, 3]) + b'xyz'
other = bytes([0x20, 0xc4, 2, 9, 9])                               # another feature's key: skipped
u.mem_write(shadow, b'\0' * 8 * REC)
section[0] = names + other + HEAD + recs
check('load with the key: section length passed on', call('pk_section', 0x111, 10, 0, BUF, stack=(0x5000,)), len(section[0]))
check('  staged', (u.mem_read(data + 5, 1)[0], bytes(u.mem_read(staged, 4 * REC)) == recs), (1, True))
u.mem_write(data, bytes([1, 0]))
call('tc_parse_entry', 0, 0)
check('  the parser\'s entry: bank A live, bank B the file\'s, staged used up',
      (bytes(u.mem_read(data, 2)), bytes(u.mem_read(shadow, 4 * REC)) == recs, u.mem_read(data + 5, 1)[0]), (b'\0\x01', True, 0))
load_cur = AT + sym['snaps_load_cur']
section[0] = names + head(3) + recs
call('pk_section', 0x111, 10, 0, BUF, stack=(0x5000,))
check('load: the saved snapshot kept for the parse', u.mem_read(load_cur, 1)[0], 3)
call('tc_parse_entry', 0, 0)
check('  kept for the footswitch apply after the load', u.mem_read(load_cur, 1)[0], 3)
call('snaps_load_move')
check('  used up there (1..4: no move across)', u.mem_read(load_cur, 1)[0], 0)
section[0] = names + head(6, 1) + recs                            # saved on 6 since test 96: the map is bank B, the key A
call('pk_section', 0x111, 10, 0, BUF, stack=(0x5000,))
u.mem_write(data, bytes([0, 0]))
call('tc_parse_entry', 0, 0)
check('load of a preset saved on 6 (map bank B): bank B playing at once, bank A in the shadow, no move pending',
      (bytes(u.mem_read(data, 2)), bytes(u.mem_read(shadow, 4 * REC)) == recs, u.mem_read(load_cur, 2)), (b'\x01\x01', True, b'\0\0'))
u.mem_write(shadow, b'\0' * 4 * REC)
section[0] = names + other
call('pk_section', 0x111, 10, 0, BUF, stack=(0x5000,))
check('a file without the key: no saved snapshot', u.mem_read(load_cur, 1)[0], 0)
call('tc_parse_entry', 0, 0)
check('load without the key: no bank B', (bytes(u.mem_read(data, 2)), u.mem_read(data + 5, 1)[0]), (b'\0\0', 0))
section[0] = HEAD[:4] + b'HX6B\x01\0\0\0' + recs                  # no names array, HXtra's Stomp magic
call('pk_section', 0x111, 10, 0, BUF, stack=(0x5000,))
check('another magic: not staged', u.mem_read(data + 5, 1)[0], 0)
section[0] = names + HEAD[:2] + bytes([0, 8]) + HEAD[4:]           # a short key 0x64
call('pk_section', 0x111, 10, 0, BUF, stack=(0x5000,))
check('a wrong length: not staged', u.mem_read(data + 5, 1)[0], 0)
section[0] = b''
check('a failed read: its result passed on', call('pk_section', 0x111, 10, 0, BUF, stack=(0x5000,)), -0x2a & 0xffffffff)
check('  nothing staged', u.mem_read(data + 5, 1)[0], 0)
sys.exit(1 if fails else 0)
