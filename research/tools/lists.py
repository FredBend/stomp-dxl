"""Dump the footswitch Function value lists (fixed 0x14-byte strings) and who points at them."""
import sys, struct
from explore import S, X, xrefs, dis, fn_start

img = {'s': S, 'x': X}[sys.argv[3]]
start, end = int(sys.argv[4], 16), int(sys.argv[5], 16)
a = start
while a < end:
    b = img.read(a, 0x14)
    t = b.split(b'\0')[0].decode('latin1')
    refs = xrefs(img, a)
    print(f'{a:#010x} {t!r:14} {"refs " + ",".join(hex(r) for r in refs[:4]) if refs else ""}')
    a += 0x14
