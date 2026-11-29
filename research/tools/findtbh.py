"""Find the footswitch function dispatch (tbh after cmp r3,#13) and writers of the function-byte array."""
import sys, struct, capstone
from explore import S, X, fn_start

md = capstone.Cs(capstone.CS_ARCH_ARM, capstone.CS_MODE_THUMB | capstone.CS_MODE_MCLASS)


def linear(img):
    d0, d1, _ = img.code
    b = img.seg_bytes(img.code)
    off = 0
    while off < len(b) - 4:
        got = False
        for i in md.disasm(b[off:off + 0x4000], d0 + off):
            got = True
            yield i
            off = i.address + i.size - d0
        if not got:
            off += 2


for name, img in (('STOMP', S), ('XL', X)):
    prev = []
    hits = []
    for i in linear(img):
        if i.mnemonic == 'tbh' and prev:
            ctx = ' | '.join(f'{p.mnemonic} {p.op_str}' for p in prev[-6:])
            if '#0xd' in ctx and 'cmp' in ctx:
                hits.append((i.address, ctx))
        prev = (prev + [i])[-8:]
    print('==', name)
    for a, ctx in hits:
        print(f'  tbh {a:#010x} fn {fn_start(img, a) or 0:#010x}: {ctx}')
