import os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.chdir(os.path.dirname(os.path.abspath(__file__)))
from unicorn import Uc, UC_ARCH_ARM, UC_MODE_THUMB, UC_MODE_MCLASS, UC_HOOK_CODE
from unicorn.arm_const import *
from build_tap import assemble
AT = 0x28e46244
code, sym = assemble([(0x1c1, 0x242)])
u = Uc(UC_ARCH_ARM, UC_MODE_THUMB | UC_MODE_MCLASS)
u.mem_map(0x28d00000, 0x200000); u.mem_map(0x20000000, 0x20000); u.mem_map(0x30000000, 0x1000)
u.mem_write(AT, code)
GET, EXT, STORE, REP = 0x28e25c70, 0x28d994cc, 0x28e25504, 0x28dbb630
for a in (GET, EXT, STORE, REP): u.mem_write(a, b'\x70\x47')
st = {'sel': 1, 'g': 0.0, 'p': 120.0, 'ext': 0, 'calls': []}
def hook(uc, a, s, _):
    r0, r1 = uc.reg_read(UC_ARM_REG_R0), uc.reg_read(UC_ARM_REG_R1)
    if a == GET:
        v = {14: struct.pack('<I', st['sel']), 15: struct.pack('<f', st['g']), 16: struct.pack('<f', st['p'])}[r0]
        uc.mem_write(r1 + 4, v); uc.reg_write(UC_ARM_REG_R0, 0)
    elif a == EXT: uc.reg_write(UC_ARM_REG_R0, st['ext'])
    elif a in (STORE, REP): st['calls'].append((hex(a), r0, r1))
u.hook_add(UC_HOOK_CODE, hook, begin=0x28d00000, end=0x28efffff)
def call(fn, *args):
    for r, v in zip((UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_R2), args): u.reg_write(r, v)
    u.reg_write(UC_ARM_REG_SP, 0x2001f000); u.reg_write(UC_ARM_REG_LR, 0x30000001)
    u.emu_start((AT + sym[fn]) | 1, 0x30000000, count=100000)
    return u.reg_read(UC_ARM_REG_R0)
def text():
    n = call('bpm_format'); return bytes(u.mem_read(AT + sym['bpm_text'], 8))[:n].decode()
fails = 0
def check(w, g, e):
    global fails; ok = g == e; fails += not ok; print(('ok  ' if ok else 'FAIL'), w, g, '' if ok else f'(want {e})')
check('Preset BPM 120', text(), '120')
st['p'] = 99.5; check('99.5 rounds to 100', text(), '100')
st['p'] = 60.4; check('60.4 -> 60', text(), '60')
st['p'] = 7.0; check('7', text(), '7')
st['sel'] = 2; st['g'] = 141.6; check('Global: 142', text(), '142')
st['ext'] = 1; check('Extrnl: 142 X', text(), '142 X')
st['ext'] = 0; st['g'] = 0.0; check('no tempo: --', text(), '--')
u.mem_write(AT + sym['bpm_ready'], b'\x01')
st['calls'].clear(); call('tc_bpm_written', 16, 5, 0)
check('store 16: write then repaint(1,0), list B', st['calls'], [(hex(STORE), 16, 5), (hex(REP), 1, 0)])
st['calls'].clear(); call('tc_bpm_written', 20, 5, 0)
check('store 20: write only', st['calls'], [(hex(STORE), 20, 5)])
sys.exit(fails)
