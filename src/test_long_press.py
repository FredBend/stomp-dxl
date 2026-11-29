"""Run port/m4/long_press.s (in the tap_combo module) in unicorn with stubs: held-back press, click replay, hold ->
virtual footswitch CC toggle, TAP and other modes left to stock, touch holds dropped.  Exits non-zero on a failure."""
import os, struct, sys
from unicorn import Uc, UC_ARCH_ARM, UC_MODE_THUMB, UC_MODE_MCLASS, UC_HOOK_CODE
from unicorn.arm_const import *

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_tap import assemble  # noqa: E402

AT = 0x28e46244
code, sym = assemble([(0x1c1, 0x242)])
STATE, ASSIGNS, CTRL, OBJ, EV, STACK, RET, STOCK = (0x20000000, 0x20001000, 0x20002000, 0x20004000, 0x20005000,
                                                    0x20010000, 0x30000000, 0x30000100)
STUBS = {0x28d98c0c: 'GETTER', 0x28d98c14: 'ASSIGN', 0x28de05ac: 'MOMENTARY', 0x28e2ad40: 'WLOCK', 0x28e2adf0: 'UNLOCK',
         0x28e2afb8: 'MEMSET', 0x28d95248: 'TONE', 0x28e162bc: 'BLOCK_INFO', 0x28ded7c0: 'IS_LOOPER',
         0x28ded7d0: 'IS_SHUF', 0x28d98c1c: 'CONTROLLERS', 0x28e2ae80: 'CTRL_LOCK', 0x28e2aef8: 'CTRL_UNLOCK',
         0x28e0a824: 'BYPASS_OF', 0x28de40d0: 'CC_SET', STOCK: 'STOCK',
         0x28dadcec: 'STRCPY', 0x28e2b040: 'TEXT_BUF', 0x28dbb630: 'REDRAW',
         0x28dddb6c: 'SETTER', 0x28dd9504: 'DISPATCH', 0x28e25c70: 'GET_VALUE'}
SETTINGS = {}                               # the menu's virtual settings (menu_xl.py): 0xf9 the MODE footswitch

u = Uc(UC_ARCH_ARM, UC_MODE_THUMB | UC_MODE_MCLASS)
u.mem_map(0x28d00000, 0x200000)
u.mem_map(0x20000000, 0x20000)
u.mem_map(RET, 0x1000)
u.mem_map(0x28100000, 0x100000)
u.mem_write(AT, code)
for a in STUBS:
    u.mem_write(a, b'\x70\x47')
calls, st = [], {'momentary': 0, 'bypassed': 1, 'looper': 0}


def hook(uc, addr, size, _):
    name = STUBS.get(addr)
    if not name:
        return
    r = [uc.reg_read(x) for x in (UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_R2, UC_ARM_REG_R3)]
    if name == 'STOCK':
        ev = bytes(uc.mem_read(r[0], 8))
        calls.append(('STOCK', ev[1], struct.unpack_from('<I', ev, 4)[0]))
    else:
        calls.append((name, *r))
    ret = {'GETTER': STATE, 'ASSIGN': ASSIGNS, 'MOMENTARY': st['momentary'], 'CONTROLLERS': CTRL,
           'BLOCK_INFO': 0xffffffff, 'IS_LOOPER': st['looper'], 'IS_SHUF': 0}.get(name)
    if name == 'BYPASS_OF':
        uc.mem_write(r[2], bytes([st['bypassed']]))
    if name == 'GET_VALUE':
        if r[0] in SETTINGS:
            uc.mem_write(r[1] + 4, struct.pack('<I', SETTINGS[r[0]]))
        ret = 0 if r[0] in SETTINGS else 0xfffffffd
    if ret is not None:
        uc.reg_write(UC_ARM_REG_R0, ret)


u.hook_add(UC_HOOK_CODE, hook, begin=0x28d00000, end=0x28e3ffff)
u.hook_add(UC_HOOK_CODE, hook, begin=STOCK, end=STOCK)
u.mem_write(STOCK, b'\x70\x47')
st_bytes = bytearray(32)
for k in range(8):
    st_bytes[4 + 2 * k] = 2                 # every slot Stomp
u.mem_write(STATE, bytes(st_bytes))
for k in range(8):                          # empty footswitch lists: each head points to itself
    head = ASSIGNS + 0x20 + 32 * k
    u.mem_write(head, struct.pack('<I', head))
node = CTRL + 0xdc + 0x48 * 3               # a bypass node on MIDI CC 22 (FS11), block 5
u.mem_write(CTRL + 0xdc, bytes([0x40]) * 0)
for n in range(64):
    u.mem_write(CTRL + 0xdc + 0x48 * n + 0x44, b'\x40')
u.mem_write(node + 0x44, b'\x01')
u.mem_write(node + 0x28, b'\x02')
u.mem_write(node + 0x10, b'\x0b')
u.mem_write(node + 0x14, struct.pack('<I', 22))
u.mem_write(node + 0x2c, struct.pack('<I', 5))


def event(code_, typ, mode=0):
    u.mem_write(OBJ + 0x4d, bytes([mode]))
    u.mem_write(EV, bytes([1, code_, 0, 0]) + struct.pack('<I', typ))
    u.reg_write(UC_ARM_REG_R0, EV)
    u.reg_write(UC_ARM_REG_R1, OBJ)
    u.reg_write(UC_ARM_REG_R2, STOCK | 1)
    u.reg_write(UC_ARM_REG_SP, STACK)
    u.reg_write(UC_ARM_REG_LR, RET | 1)
    calls.clear()
    u.emu_start((AT + sym['lp_event']) | 1, RET, count=100000)
    return [c for c in calls if c[0] in ('STOCK', 'CC_SET')]


fails = 0


def check(what, got, want):
    global fails
    ok = got == want
    fails += not ok
    print(('ok  ' if ok else 'FAIL') + f' {what}: {got}' + ('' if ok else f' (want {want})'))


FS3 = 0x13
check('FS3 press held back', event(FS3, 1), [])
check('FS3 release passes', event(FS3, 2), [('STOCK', FS3, 2)])
check('FS3 click replays press + release', event(FS3, 3), [('STOCK', FS3, 1), ('STOCK', FS3, 2)])
check('next click passes (nothing pending)', event(FS3, 3), [('STOCK', FS3, 3)])
event(FS3, 1)
got = event(FS3, 5)
check('FS3 hold -> CC 22 on (its block was bypassed)', [(c[0], c[2], c[3], hex(c[4])) for c in got],
      [('CC_SET', 0xb, 22, '0x3f800000')])
check('  touch flag cleared', u.mem_read(OBJ + 0x82 + 2, 1)[0], 0)
check('release after hold passes', event(FS3, 2), [('STOCK', FS3, 2)])
check('click after hold passes (stock ignores it)', event(FS3, 3), [('STOCK', FS3, 3)])
st['bypassed'] = 0
event(FS3, 1)
check('hold with the block on -> CC 22 off', [(c[2], c[3], c[4]) for c in event(FS3, 5)], [(0xb, 22, 0)])
FS1 = 0x11
event(FS1, 1)
got = event(FS1, 5)
check('FS1 hold, no block on CC 20 -> flips the last value sent (on)', [(c[3], hex(c[4])) for c in got], [(20, '0x3f800000')])
event(FS1, 1)
check('  and again (off)', [(c[3], c[4]) for c in event(FS1, 5)], [(20, 0)])
MODE = 0x17
event(MODE, 1)
event(MODE, 1)
event(MODE, 5)
check('MODE (FS7) hold -> the MODE function (9) for slot 6, dispatched, back to Stomp in Stomp mode',
      [(c[0], c[2], c[3]) if c[0] != 'DISPATCH' else (c[0], c[1] == OBJ, c[2]) for c in calls if c[0] in ('SETTER', 'DISPATCH', 'CC_SET')],
      [('SETTER', 6, 9), ('DISPATCH', True, 6), ('SETTER', 6, 2)])
st['looper'] = 1
check('MODE press held back even with a looper on FS7', event(MODE, 1), [])
st['looper'] = 0
event(MODE, 5)
check('MODE click replays press + release', (event(MODE, 1), event(MODE, 3)), ([], [('STOCK', MODE, 1), ('STOCK', MODE, 2)]))
u.mem_write(STATE + 4 + 2 * 6, b'\x0d')     # FS7 holds a snapshot HX Edit gave it (function 0xd)
event(MODE, 1)
event(MODE, 5)
check('MODE hold with a snapshot on FS7: its own function (0xd) put back after',
      [(c[0], c[2], c[3]) for c in calls if c[0] == 'SETTER'], [('SETTER', 6, 9), ('SETTER', 6, 0xd)])
u.mem_write(STATE + 4 + 2 * 6, b'\x09')     # MODE (stock) set: tap_combo leaves slot 6 the stock MODE function (9)
check('MODE (stock): its press goes to stock (MODE on the release)', event(MODE, 1), [('STOCK', MODE, 1)])
event(MODE, 2)
u.mem_write(STATE + 4 + 2 * 6, b'\x02')
TAP = 0x18
check('TAP press passes (combined switch)', event(TAP, 1), [('STOCK', TAP, 1)])
check('TAP hold passes (tuner)', event(TAP, 5), [('STOCK', TAP, 5)])
check('press in Snapshot mode passes', event(FS3, 1, mode=2), [('STOCK', FS3, 1)])
event(FS3, 2)
event(FS3, 3)
st['momentary'] = 1
check('momentary, commands only (Command Center snapshot): held back', event(FS3, 1), [])
check('  its click replays press + release', event(FS3, 3), [('STOCK', FS3, 1), ('STOCK', FS3, 2)])
BLOCK_NODE = 0x20006000                     # a block node in FS3's list: head -> node -> head
head = ASSIGNS + 0x20 + 32 * 2
u.mem_write(BLOCK_NODE, struct.pack('<I', head) + bytes(5) + b'\x01' + bytes(2) + struct.pack('<I', 7))
u.mem_write(head, struct.pack('<I', BLOCK_NODE))
check('momentary with a block passes', event(FS3, 1), [('STOCK', FS3, 1)])
u.mem_write(head, struct.pack('<I', head))
st['momentary'] = 0
event(FS3, 2)
event(FS3, 3)
event(FS3, 1)
check('touch hold of a held-back switch dropped', event(9 + 2, 5), [])
check('touch hold of another passes', event(9 + 4, 5), [('STOCK', 13, 5)])
event(FS3, 3)
check('other events (touch press) pass', event(9, 1), [('STOCK', 9, 1)])
FS2 = 0x12
for fn, name in ((0xd, 'snapshot'), (0xe, 'snapshot k'), (0x5, 'preset up')):
    st_bytes[4 + 2 * 1] = fn
    u.mem_write(STATE, bytes(st_bytes))
    got = event(FS2, 1)
    want = [] if fn != 5 else [('STOCK', FS2, 1)]
    check(f'FS2 {name} (function {fn:#x}) press', got, want)
    if fn != 5:
        check(f'  hold -> CC 21', [c[3] for c in event(FS2, 5)], [21])
    else:
        event(FS2, 2)
        event(FS2, 3)
st_bytes[4 + 2 * 1] = 0xd
u.mem_write(STATE, bytes(st_bytes))
event(FS2, 1)
check('snapshot switch click replays press + release', event(FS2, 3), [('STOCK', FS2, 1), ('STOCK', FS2, 2)])
st_bytes[4 + 2 * 1] = 2
u.mem_write(STATE, bytes(st_bytes))
# the virtual footswitches by name: CC 20..26 shown as FS9..FS15, the MIDI In knob labelled FootswIn
ITOA_AT, LABEL_AT = 0x28dadf08, 0x28dc9510
def itoa_hook(uc, addr, size, _):
    n, buf = uc.reg_read(UC_ARM_REG_R0), uc.reg_read(UC_ARM_REG_R1)
    uc.mem_write(buf, str(n).encode() + b'\0')
try:
    U = u
except NameError:
    U = r.u
U.mem_write(ITOA_AT, b'\x70\x47')
U.mem_write(LABEL_AT, b'\x70\x47')
U.hook_add(UC_HOOK_CODE, itoa_hook, begin=ITOA_AT, end=ITOA_AT)
BUFT = 0x2000f000
def shown(cc):
    U.mem_write(BUFT, b'CC' + b'\0' * 8)
    U.reg_write(UC_ARM_REG_R0, cc); U.reg_write(UC_ARM_REG_R1, BUFT + 2)
    U.reg_write(UC_ARM_REG_SP, 0x2000e000); U.reg_write(UC_ARM_REG_LR, 0x30000001)
    U.emu_start((AT + sym['lp_itoa_fs']) | 1, 0x30000000, count=10000)
    return bytes(U.mem_read(BUFT, 8)).split(b'\0')[0].decode()
check('CC text', [shown(c) for c in (1, 19, 20, 21, 27, 28, 26, 64)] + [shown(25)], ['CC1', 'CC19', 'FS9', 'FS10', 'CC27', 'CC28', 'CC26', 'CC64', 'FS14'])
sys.exit(1 if fails else 0)

