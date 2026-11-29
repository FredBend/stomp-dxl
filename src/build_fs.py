"""First HX Stomp XL 3.80.0 footswitch test build (Stomp mode only):
  - MODE switch (slot 6) -> Stomp, the blocks HX Edit assigns to FS7
  - TAP switch  (slot 7) -> Stomp, the blocks HX Edit assigns to FS8
  - FS3         (slot 2) -> TAP (press) / Tuner (hold)
Preset, Snapshot and Looper modes are unchanged.

How: the two slot -> preset-footswitch tables (RAM .data, init values in Entry 0) get slot 6 -> 6 and slot 7 -> 7
(stock 0xff, "no footswitch"), and the end of the footswitch apply routine (XL 0x28dd8638, single exit at 0x28dd8740)
branches to a cave that, in Stomp mode, rewrites the three slot function bytes through the stock setter.
See NOTES_XL_FOOTSWITCHES.md.

usage: build_fs.py STOCK_XL.hxf OUT.hxf
"""
import os, sys, struct, hashlib
from e0 import Image, HX  # noqa: F401  (puts upstream/hxtra/tools on sys.path)
import l6ia, hxf
import patch_amp as kp

XL_BASE = 0x28d92230
GETTER, SETTER = 0x28d98c0c, 0x28dddb6c     # function-byte array; set(arr, slot, func)
HOOK = 0x28dd8740                           # add sp,#0x2c ; pop {r4,r5,pc}  (r4 = footswitch object)
HOOK_STOCK = bytes.fromhex('0bb030bd')
TABLES = (0x2800228c, 0x280022a0)           # slot -> preset footswitch index; stock 00 01 02 03 04 05 ff ff 06 07
TABLE_STOCK = bytes.fromhex('000102030405ffff0607')
STOMP, TAP = 2, 1
WANT = ((6, STOMP), (7, STOMP), (2, TAP))   # (slot, function)
TAP_SLOT = 2                                # the switch the tempo blinks on (slot k has LED k)

# The tempo beat (task 0x28d9ed30), its period setter 0x28d9ee2c, enable 0x28d9ee60, off 0x28d9eeb8 and the tap
# 0x28d9eed4 test "is slot 7 TAP" (ldrb r3,[r0,#0x12] after bl GETTER) and drive LED 7 (movs r0,#7 before an LED call).
BEAT = (0x28d9ed30, 0x28d9f110)
LED_FNS = (0x28dbb308, 0x28dbb36c, 0x28dbb244)   # colour, mode, period
N_SLOT_READS, N_LED_ARGS = 8, 13
# The LED refresh 0x28dd89cc leaves its loop after the TAP slot's case (b 0x28dd8a60): with TAP on slot 2, the slots
# after it would not be refreshed; continue the loop instead (b 0x28dd8a58). No caller uses its return value.
REFRESH_EXIT = 0x28dd8bd4


def b_narrow(src, dst):
    off = dst - (src + 4)
    assert -2048 <= off < 2048 and off % 2 == 0
    return h(0xE000 | ((off >> 1) & 0x7FF))


def tap_led_sites(img):
    import capstone                         # (here, not on import: build_tap.py takes only constants from this file)
    md = capstone.Cs(capstone.CS_ARCH_ARM, capstone.CS_MODE_THUMB | capstone.CS_MODE_MCLASS)
    ins = list(md.disasm(img.read(BEAT[0], BEAT[1] - BEAT[0]), BEAT[0]))
    reads, args = [], []
    for n, i in enumerate(ins):
        if i.mnemonic == 'ldrb' and i.op_str == 'r3, [r0, #0x12]' and ins[n - 1].op_str == f'#{GETTER:#x}':
            reads.append(i.address)
        if i.mnemonic == 'movs' and i.op_str == 'r0, #7':
            nxt = [j for j in ins[n + 1:n + 4] if j.mnemonic in ('bl', 'b.w')]
            if nxt and int(nxt[0].op_str[1:], 16) in LED_FNS:
                args.append(i.address)
    if (len(reads), len(args)) != (N_SLOT_READS, N_LED_ARGS):
        raise SystemExit(f'tempo LED: found {len(reads)} slot reads / {len(args)} LED args, expected '
                         f'{N_SLOT_READS} / {N_LED_ARGS}')
    return reads, args


def h(x):
    return struct.pack('<H', x)


def branch(src, dst, link):
    off = dst - (src + 4)
    assert -(1 << 24) <= off < (1 << 24) and off % 2 == 0, 'branch out of range'
    s = (off >> 24) & 1
    i1, i2 = (off >> 23) & 1, (off >> 22) & 1
    j1, j2 = (~i1 ^ s) & 1, (~i2 ^ s) & 1
    hi = 0xF000 | (s << 10) | ((off >> 12) & 0x3FF)
    lo = (0xD000 if link else 0x9000) | (j1 << 13) | (j2 << 11) | ((off >> 1) & 0x7FF)
    return h(hi) + h(lo)


def cave_code(at):
    c = bytearray()
    c += h(0xF894) + h(0x304D)              # ldrb.w r3, [r4, #0x4d]   footswitch mode (0 = Stomp)
    cbnz = len(c); c += h(0)                # cbnz r3, done
    for slot, func in WANT:
        c += branch(at + len(c), GETTER, True)
        c += h(0x2200 | func) + h(0x2100 | slot)   # movs r2,#func ; movs r1,#slot
        c += branch(at + len(c), SETTER, True)
    done = len(c)
    off = done - (cbnz + 4)
    assert 0 <= off <= 126 and off % 2 == 0
    c[cbnz:cbnz + 2] = h(0xB900 | ((off >> 6) & 1) << 9 | ((off >> 1) & 0x1F) << 3 | 3)
    c += HOOK_STOCK                         # add sp,#0x2c ; pop {r4,r5,pc}
    return bytes(c)


def main(stock, out):
    img = Image(stock)
    if img.base != XL_BASE:
        raise SystemExit(f'{stock}: Entry 0 code at {img.base:#x}, not the HX Stomp XL 3.80.0 ({XL_BASE:#x})')
    e0 = bytearray(img.e0)

    def put(va, data, stock_bytes):
        o = img.foff(va, len(data))
        if bytes(e0[o:o + len(stock_bytes)]) != stock_bytes:
            raise SystemExit(f'{va:#x}: not the stock bytes')
        e0[o:o + len(data)] = data

    for t in TABLES:
        put(t, TABLE_STOCK[:6] + bytes([6, 7]) + TABLE_STOCK[8:], TABLE_STOCK)

    reads, args = tap_led_sites(img)
    for a in reads:                         # ldrb r3,[r0,#0x12] -> ldrb r3,[r0,#4+2*TAP_SLOT]
        put(a, h(0x7800 | ((4 + 2 * TAP_SLOT) << 6) | 3), h(0x7C83))
    for a in args:                          # movs r0,#7 -> movs r0,#TAP_SLOT
        put(a, h(0x2000 | TAP_SLOT), h(0x2007))
    put(REFRESH_EXIT, b_narrow(REFRESH_EXIT, 0x28dd8a58), b_narrow(REFRESH_EXIT, 0x28dd8a60))
    print(f'tempo LED -> slot/LED {TAP_SLOT}: {len(reads)} slot reads, {len(args)} LED args; refresh loop continues')

    hdr, poff, slen, dst, nxt = img.segs[6]
    if len(e0) - nxt > 3 or any(e0[nxt:]):      # only the stock word-alignment padding may follow
        raise SystemExit('Entry 0: the code segment is not the last one; the cave cannot go after it')
    at = dst + slen
    at_pad = (-at) & 3
    cave = cave_code(at + at_pad)
    put(HOOK, branch(HOOK, at + at_pad, False), HOOK_STOCK)

    grown = bytes(at_pad) + cave
    new = bytearray(e0[:nxt]) + grown
    new += b'\x00' * ((-len(new)) & 3)
    struct.pack_into('<3I', new, hdr, slen + len(grown), dst, poff + slen + len(grown))
    struct.pack_into('<I', new, 4, len(new))
    if len(new) > kp.E0_MAX:
        raise SystemExit('Entry 0 too big')
    new = l6ia.fix_internal_crcs(bytes(new))

    import capstone                         # (here, not on import: build_tap.py takes only constants from this file)
    md = capstone.Cs(capstone.CS_ARCH_ARM, capstone.CS_MODE_THUMB | capstone.CS_MODE_MCLASS)
    print(f'hook {HOOK:#x}: b.w {at + at_pad:#x}; cave {len(cave)} bytes:')
    for i in md.disasm(cave, at + at_pad):
        print(f'  {i.address:#010x}: {i.mnemonic:8} {i.op_str}')

    data, _, _ = l6ia.rebuild_archive(img.l6ia, {0: new})
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    tmp = out + '.l6ia.tmp'
    open(tmp, 'wb').write(data)
    try:
        hxf.pack(tmp, out, stock)
    finally:
        os.remove(tmp)

    # read back: the built file parses, carries the patch, and nothing else in Entry 0 changed
    b = Image(out)
    assert b.base == XL_BASE and b.read(HOOK, 4) == branch(HOOK, at + at_pad, False)
    assert all(b.read(t, 10) == TABLE_STOCK[:6] + bytes([6, 7]) + TABLE_STOCK[8:] for t in TABLES)
    assert b.read(at + at_pad, len(cave)) == cave
    diff = sum(1 for x, y in zip(img.e0[0x34:nxt], b.e0[0x34:nxt]) if x != y)
    print(f'Entry 0 bytes changed in the stock part: {diff}; out MD5 {hashlib.md5(open(out, "rb").read()).hexdigest()}')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
