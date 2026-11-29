"""Ad-hoc exploration helpers: strings, xrefs and disassembly in both Entry 0 images."""
import sys, re, struct, collections
import capstone
from e0 import Image
from xlmap import calls

STOMP = sys.argv[1]; XLF = sys.argv[2]
S, X = Image(STOMP), Image(XLF)
md = capstone.Cs(capstone.CS_ARCH_ARM, capstone.CS_MODE_THUMB | capstone.CS_MODE_MCLASS)
md.detail = False


def strings(img, pat, minlen=3):
    out = []
    for d, e, p in img.map:
        b = bytes(img.e0[p:p + e - d])
        for m in re.finditer(rb'[\x20-\x7e]{%d,}' % minlen, b):
            if re.search(pat, m.group().decode()):
                out.append((d + m.start(), m.group().decode()))
    return out


def xrefs(img, value):
    """Code addresses of 4-byte-aligned literal words equal to value."""
    d0, _, _ = img.code
    b = img.seg_bytes(img.code)
    nd = struct.pack('<I', value)
    res, o = [], b.find(nd)
    while o >= 0:
        if o % 4 == 0:
            res.append(d0 + o)
        o = b.find(nd, o + 1)
    return res


def dis(img, a, n=40):
    a &= ~1
    b = img.read(a, n * 4)
    out = []
    for i in md.disasm(b, a):
        out.append(f'  {i.address:#010x}: {i.mnemonic:8} {i.op_str}')
        if len(out) >= n:
            break
    return '\n'.join(out)


def fn_start(img, a, back=0x400):
    """Nearest push {.., lr} at or before a."""
    a &= ~1
    for x in range(a, a - back, -2):
        h = struct.unpack('<H', img.read(x, 2))[0]
        if (h & 0xFF00) == 0xB500:           # push {..., lr}
            return x
        w = img.read(x, 4)
        if w and struct.unpack('<HH', w)[0] == 0xE92D and (struct.unpack('<HH', w)[1] & 0x4000):
            return x
    return None


if __name__ == '__main__':
    cmd = sys.argv[3]
    img = {'s': S, 'x': X}[sys.argv[4]]
    if cmd == 'str':
        for a, s in strings(img, sys.argv[5]):
            refs = xrefs(img, a)
            print(f'{a:#010x} {s!r} refs={[hex(r) for r in refs[:6]]}')
    elif cmd == 'dis':
        print(dis(img, int(sys.argv[5], 16), int(sys.argv[6]) if len(sys.argv) > 6 else 40))
    elif cmd == 'callers':
        c = calls(img)
        t = int(sys.argv[5], 16) & ~1
        for site in c.get(t, []):
            print(f'{site:#010x} in fn {fn_start(img, site) or 0:#010x}')
    elif cmd == 'xref':
        for r in xrefs(img, int(sys.argv[5], 16)):
            print(f'{r:#010x} in fn {fn_start(img, r, 0x1000) or 0:#010x}')
