"""Decode a Thumb jump table (tbb / tbh / ldr pc,[rX, rY, lsl #2]) at an address in the XL or Stomp image.

usage: jt.py IMAGE.hxf ADDR_OF_DISPATCH_INSN COUNT [BIAS]
Prints index+BIAS -> target, grouped by target.
"""
import sys, struct, collections
import capstone
from e0 import Image

img = Image(sys.argv[1]); a = int(sys.argv[2], 16); n = int(sys.argv[3]); bias = int(sys.argv[4], 0) if len(sys.argv) > 4 else 0
md = capstone.Cs(capstone.CS_ARCH_ARM, capstone.CS_MODE_THUMB | capstone.CS_MODE_MCLASS)
i = next(md.disasm(img.read(a, 4), a))
if i.mnemonic == 'tbh':
    t = [a + 4 + 2 * struct.unpack('<H', img.read(a + 4 + 2 * k, 2))[0] for k in range(n)]
elif i.mnemonic == 'tbb':
    t = [a + 4 + 2 * img.read(a + 4 + k, 1)[0] for k in range(n)]
else:  # adr r2,#4 ; ldr.w pc,[r2,r3,lsl #2]  -> table right after the ldr
    base = (a + 4 + 3) & ~3
    t = [img.u32(base + 4 * k) & ~1 for k in range(n)]
g = collections.defaultdict(list)
for k, x in enumerate(t):
    g[x].append(k + bias)
for x, ks in sorted(g.items()):
    print(f'{x:#010x}: {[hex(k) for k in ks]}')
