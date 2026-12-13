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
         0x28dddb6c: 'SETTER', 0x28dd9504: 'DISPATCH', 0x28e25c70: 'GET_VALUE', 0x28e0aa8c: 'PARAM_GET',
         0x28d98c24: 'CC_GET', 0x28da93ac: 'CLOCK'}                # (test 305 cy_hold: no Command Center, no cycle)
SETTINGS = {}                               # the menu's virtual settings (menu_xl.py): 0xf9 the MODE footswitch

u = Uc(UC_ARCH_ARM, UC_MODE_THUMB | UC_MODE_MCLASS)
u.mem_map(0x28d00000, 0x200000)
u.mem_map(0x20000000, 0x20000)
u.mem_map(RET, 0x1000)
u.mem_map(0x28100000, 0x100000)
u.mem_write(AT, code)
for a in STUBS:
    u.mem_write(a, b'\x70\x47')
calls, st = [], {'momentary': 0, 'bypassed': 1, 'looper': 0, 'param': None, 'now': 1000000, 'gap': 300000}   # param: (type, value bytes) or None: fails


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
           'BLOCK_INFO': 0xffffffff, 'IS_LOOPER': st['looper'], 'IS_SHUF': 0, 'CC_GET': 0, 'CLOCK': st['now']}.get(name)
    if name == 'BYPASS_OF':
        uc.mem_write(r[2], bytes([st['bypassed']]))
    if name == 'PARAM_GET':
        if st['param'] is None:
            ret = 0xffffffff
        else:
            uc.mem_write(r[3], bytes([st['param'][0]]) + st['param'][1])
            ret = 0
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
    if typ != 5:
        return [c for c in calls if c[0] in ('STOCK', 'CC_SET')]
    n = len(calls)                          # (test 311: a hold's action on its release, within HOLD_CANCEL_US)
    st['now'] += st['gap']
    u.mem_write(EV, bytes([1, code_, 0, 0]) + struct.pack('<I', 2))
    u.reg_write(UC_ARM_REG_R0, EV)
    u.reg_write(UC_ARM_REG_R1, OBJ)
    u.reg_write(UC_ARM_REG_R2, STOCK | 1)
    u.reg_write(UC_ARM_REG_SP, STACK)
    u.reg_write(UC_ARM_REG_LR, RET | 1)
    u.emu_start((AT + sym['lp_event']) | 1, RET, count=100000)
    calls[n:] = [c for c in calls[n:] if c[:3] != ('STOCK', code_, 2)]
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
flashes = []                                # tc_flash_start's arguments (slot, on, block, 1: parameters only)
u.hook_add(UC_HOOK_CODE, lambda uc, a, s, _: flashes.append(tuple(uc.reg_read(x) for x in (UC_ARM_REG_R0, UC_ARM_REG_R1,
           UC_ARM_REG_R2, UC_ARM_REG_R3))), begin=AT + sym['tc_flash_start'], end=AT + sym['tc_flash_start'])
pnode = CTRL + 0xdc + 0x48 * 7              # a block's parameter (kind 0) on MIDI CC 20 (FS9), block 7
u.mem_write(pnode + 0x44, b'\x01')
u.mem_write(pnode + 0x28, b'\x00')
u.mem_write(pnode + 0x10, b'\x0b')
u.mem_write(pnode + 0x14, struct.pack('<I', 20))
u.mem_write(pnode + 0x2c, struct.pack('<I', 7))
event(FS1, 1)
got = event(FS1, 5)
check('FS1 hold, only a parameter on CC 20: the last value flipped (max), flash MAX in block 7\'s colour',
      ([(c[3], hex(c[4])) for c in got], flashes[-1:], [c for c in calls if c[0] == 'BYPASS_OF']),
      ([(20, '0x3f800000')], [(0, 1, 7, 1)], []))
event(FS1, 1)
event(FS1, 5)
check('  and again: MIN', flashes[-1:], [(0, 0, 7, 1)])
# the parameter's live value read (user, 2026-12-03): the long press goes the other way from where it is
def param_hold(vtype, lo, hi, value):
    u.mem_write(pnode + 0x18, bytes([vtype]))
    u.mem_write(pnode + 0x1c, lo)
    u.mem_write(pnode + 0x24, hi)
    st['param'] = (vtype, value)
    event(FS1, 1)
    got = event(FS1, 5)
    return [(c[3], hex(c[4])) for c in got], flashes[-1][1]
I = lambda v: struct.pack('<i', v)
F = lambda v: struct.pack('<f', v)
for last in (0, 1):                         # whatever was sent last
    u.mem_write(AT + sym['lp_latched'], bytes([last]))
    check(f'integer 0..100 at 100 (last sent {last}): MIN', param_hold(2, I(0), I(100), I(100)), ([(20, '0x0')], 0))
check('  at 0: MAX', param_hold(2, I(0), I(100), I(0)), ([(20, '0x3f800000')], 1))
check('  at 30: nearer Min, MAX', param_hold(2, I(0), I(100), I(30)), ([(20, '0x3f800000')], 1))
check('  at 70: nearer Max, MIN', param_hold(2, I(0), I(100), I(70)), ([(20, '0x0')], 0))
check('  Min above Max (100..0), at 100: at its Min, MAX', param_hold(2, I(100), I(0), I(100)), ([(20, '0x3f800000')], 1))
check('  negative, -12..-3 at -3: MIN', param_hold(8, I(-12), I(-3), I(-3)), ([(20, '0x0')], 0))
check('float 0.0..1.0 at 1.0: MIN', param_hold(3, F(0.0), F(1.0), F(1.0)), ([(20, '0x0')], 0))
check('  at 0.25: MAX', param_hold(3, F(0.0), F(1.0), F(0.25)), ([(20, '0x3f800000')], 1))
check('  -60.0..0.0 dB at -6.0: MIN', param_hold(3, F(-60.0), F(0.0), F(-6.0)), ([(20, '0x0')], 0))
check('switch 0..1 at 1: MIN', param_hold(1, b'\0\0\0\0', b'\x01\0\0\0', b'\x01\0\0\0'), ([(20, '0x0')], 0))
check('  at 0: MAX', param_hold(1, b'\0\0\0\0', b'\x01\0\0\0', b'\0\0\0\0'), ([(20, '0x3f800000')], 1))
u.mem_write(AT + sym['lp_latched'], b'\0')
st['param'] = None
event(FS1, 1)
check('read failed: the last value sent, flipped (MAX)', [(c[3], hex(c[4])) for c in event(FS1, 5)], [(20, '0x3f800000')])
u.mem_write(pnode + 0x18, bytes([5]))
st['param'] = (5, I(0))
event(FS1, 1)
check('  a value type the CC apply does not take (5): the same (MIN)', [(c[3], hex(c[4])) for c in event(FS1, 5)], [(20, '0x0')])
st['param'] = None
u.mem_write(pnode + 0x44, b'\x40')          # (the node freed)
st['bypassed'] = 1
event(FS3, 1)
event(FS3, 5)
check('FS3 hold, a bypass on CC 22: flash ON/OFF (not parameters), its block', flashes[-1:], [(2, 1, 5, 0)])
u.mem_write(node + 0x28, b'\x00')           # a parameter AND a bypass on the same CC: the bypass wins
u.mem_write(pnode + 0x44, b'\x01')
u.mem_write(pnode + 0x14, struct.pack('<I', 22))
u.mem_write(pnode + 0x28, b'\x02')
u.mem_write(pnode + 0x2c, struct.pack('<I', 9))
event(FS3, 1)
event(FS3, 5)
check('  a parameter and a bypass on one CC: ON/OFF, the bypassed block', flashes[-1:], [(2, 1, 9, 0)])
u.mem_write(node + 0x28, b'\x02')           # (back as before)
u.mem_write(pnode + 0x44, b'\x40')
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
# FS7 / FS8 Hold set to FS15 / FS16 (user, 2026-12-03, test 176): their holds toggle CC 26 / 27
u.mem_write(AT + sym['lp_vfs'], b'\x03')
event(MODE, 1)
got = event(MODE, 5)
check('FS7 Hold FS15: FS7 hold -> CC 26, not MODE; its flash on slot 6',
      ([c[3] for c in got], [c[0] for c in calls if c[0] in ('SETTER', 'DISPATCH')], flashes[-1][0]), ([26], [], 6))
event(MODE, 1)
check('  FS7 click replays press + release', event(MODE, 3), [('STOCK', MODE, 1), ('STOCK', MODE, 2)])
check('FS8 Hold FS16: TAP press held back', event(TAP, 1), [])
check('  TAP hold -> CC 27, no tuner (stock hold not reached); its flash on slot 7',
      ([c for c in event(TAP, 5)], flashes[-1][0]), ([('CC_SET', CTRL, 0xb, 27, 0x3f800000)], 7))
event(TAP, 1)
check('  TAP click replays press + release (tap and toggle there)', event(TAP, 3), [('STOCK', TAP, 1), ('STOCK', TAP, 2)])
event(TAP, 1)
check('  a touch hold of TAP held back: dropped', event(9 + 7, 5), [])
event(TAP, 3)
u.mem_write(AT + sym['lp_vfs'], b'\x01')
check('FS7 only: TAP press passes again', event(TAP, 1), [('STOCK', TAP, 1)])
event(TAP, 2)
u.mem_write(AT + sym['lp_vfs'], b'\x00')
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
VFS = AT + sym['lp_vfs']
U.mem_write(VFS, b'\x01')
check('  FS7 Hold FS15: CC 26 reads FS15, CC 27 still CC27', [shown(c) for c in (26, 27, 28)], ['FS15', 'CC27', 'CC28'])
U.mem_write(VFS, b'\x03')
check('  both: FS15, FS16', [shown(c) for c in (25, 26, 27, 28)], ['FS14', 'FS15', 'FS16', 'CC28'])
U.mem_write(VFS, b'\x00')
LBL = 0x2000f100                            # Bypass Assign's MIDI In knob: "FootswIn" for a virtual footswitch's CC
def label(cc):
    U.mem_write(LBL + 0x14, struct.pack('<I', cc))
    U.reg_write(UC_ARM_REG_R0, 0x1234); U.reg_write(UC_ARM_REG_R1, 0x5678); U.reg_write(UC_ARM_REG_R2, LBL)
    U.reg_write(UC_ARM_REG_SP, 0x2000e000); U.reg_write(UC_ARM_REG_LR, 0x30000001)
    U.emu_start((AT + sym['lp_label']) | 1, 0x30000000, count=10000)
    r1 = U.reg_read(UC_ARM_REG_R1)
    return 'FootswIn' if r1 == AT + sym['lp_footsw_in'] else hex(r1)
check('MIDI In label: CC 22 FootswIn, CC 26 "MIDI In" (0x5678) while FS7 Hold is Mode', [label(22), label(26)],
      ['FootswIn', '0x5678'])
U.mem_write(VFS, b'\x01')
check('  FS15: CC 26 FootswIn', label(26), 'FootswIn')
U.mem_write(VFS, b'\x00')
# Hold Time (test 177): the key task's hold compare, FS1..FS8 at the setting, other keys at the stock 1 s
def past(key, counter, delta=1000):         # -> (hold due: the stock bls not taken, the counter, r1, r12 kept)
    U.reg_write(UC_ARM_REG_R0, counter); U.reg_write(UC_ARM_REG_R7, delta); U.reg_write(UC_ARM_REG_R4, key)
    U.reg_write(UC_ARM_REG_R8, 0xf423f); U.reg_write(UC_ARM_REG_R1, 0x1111); U.reg_write(UC_ARM_REG_R12, 0)
    U.reg_write(UC_ARM_REG_SP, 0x2000e000); U.reg_write(UC_ARM_REG_LR, 0x30000001)
    U.emu_start((AT + sym['lp_hold_cmp']) | 1, 0x30000000, count=100)
    psr = U.reg_read(UC_ARM_REG_CPSR)
    c, z = psr >> 29 & 1, psr >> 30 & 1
    return (bool(c and not z), U.reg_read(UC_ARM_REG_R0), U.reg_read(UC_ARM_REG_R1), U.reg_read(UC_ARM_REG_R12))
HOLD_US = AT + sym['lp_hold_us']
check('Hold Time: stock 1 s before any read: FS3 at 0.999 s no, 1.000 s yes', (past(0x13, 998000)[0], past(0x13, 999000)),
      (False, (True, 1000000, 0x1111, 0)))
SETTINGS[0xf0] = 1                                  # (0.5 s: index 1 since test 316, lowest first)
U.reg_write(UC_ARM_REG_SP, 0x2000e000); U.reg_write(UC_ARM_REG_LR, 0x30000001)
U.emu_start((AT + sym['lp_hold_read']) | 1, 0x30000000, count=1000)
check('  0.5 s set: FS1 and FS8 at 0.5 s, a touch (9) and a button (0x1a) still at 1 s',
      [past(k, 499000)[0] for k in (0x11, 0x18, 9, 0x1a)] + [past(k, 498000)[0] for k in (0x11,)] +
      [past(k, 999000)[0] for k in (9, 0x1a)], [True, True, False, False, False, True, True])
SETTINGS[0xf0] = 9
U.emu_start((AT + sym['lp_hold_read']) | 1, 0x30000000, count=1000)
check('  out of range: 1 s', struct.unpack('<I', U.mem_read(HOLD_US, 4))[0], 999999)
SETTINGS.pop(0xf0)
def cancel_us(v):                               # test 315 (user): Cancel Time 1.0 .. 5.0 s by 0.5 s
    if v is None:
        SETTINGS.pop(0xef, None)
    else:
        SETTINGS[0xef] = v
    U.reg_write(UC_ARM_REG_SP, 0x2000e000); U.reg_write(UC_ARM_REG_LR, 0x30000001)
    U.emu_start((AT + sym['lp_hold_read']) | 1, 0x30000000, count=1000)
    return struct.unpack('<I', U.mem_read(AT + sym['lp_cancel_us'], 4))[0]
check('test 321: Cancel Time 1 1.0 s, 4 2.5 s, 9 5.0 s, 10 (out of range) and none 2.5 s',
      [cancel_us(v) for v in (1, 4, 9, 10, None)], [1000000, 2500000, 5000000, 2500000, 2500000])
def cancel_off():
    return U.mem_read(AT + sym['lp_cancel_off'], 1)[0]
cancel_us(0)
off0 = cancel_off()
cancel_us(None)
check('test 321: Cancel Time 0 Off, none on', [off0, cancel_off()], [1, 0])
# test 311 (user): a cancel zone for every hold: its action on the release, nothing once HOLD_CANCEL_US (2.5 s) past
st['bypassed'] = 1
event(FS3, 1)
st['gap'] = 0
got_hold = [c for c in calls if c[0] == 'CC_SET']    # (the hold alone: gap 0, but the release run too; see below)
def hold_release(gap):
    event(FS3, 1)
    calls.clear()
    u.mem_write(EV, bytes([1, FS3, 0, 0]) + struct.pack('<I', 5))
    for reg, v in ((UC_ARM_REG_R0, EV), (UC_ARM_REG_R1, OBJ), (UC_ARM_REG_R2, STOCK | 1), (UC_ARM_REG_SP, STACK),
                   (UC_ARM_REG_LR, RET | 1)):
        u.reg_write(reg, v)
    u.emu_start((AT + sym['lp_event']) | 1, RET, count=100000)
    at_hold = [c[0] for c in calls if c[0] in ('STOCK', 'CC_SET')]
    st['now'] += gap
    rel = event(FS3, 2)
    return at_hold, [c[0] for c in rel]
check('test 311: FS3 hold: nothing at the hold; released 2.4 s after: its toggle, the release on; 2.6 s: nothing, '
      'the release on', [hold_release(2400000), hold_release(2600000)],
      [([], ['CC_SET', 'STOCK']), ([], ['STOCK'])])
cancel_us(0)                                     # test 321 (user): Cancel Time Off, the action at the hold, as before 311
check('test 321: Cancel Time Off: FS3 hold: its toggle at the hold (taken), the release on', hold_release(2600000),
      (['CC_SET'], ['STOCK']))
cancel_us(None)
st['gap'] = 300000
sys.exit(1 if fails else 0)

