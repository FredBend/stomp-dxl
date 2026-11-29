"""Veneer stubs (ldr.w pc,[pc,#-0]; .word target) in both images, aligned by order: Stomp stub -> XL stub.
usage: stubs.py STOMP XL [stomp_stub ...]"""
import sys, struct
from e0 import Image

PAT = bytes.fromhex('5ff800f0')


def stubs(img):
    d0 = img.code[0]
    b = img.seg_bytes(img.code)
    out, o = [], b.find(PAT)
    while o >= 0:
        if o % 2 == 0:
            out.append((d0 + o, struct.unpack_from('<I', b, o + 4)[0]))
        o = b.find(PAT, o + 1)
    return out


if __name__ == '__main__':
    S, X = Image(sys.argv[1]), Image(sys.argv[2])
    ss, xs = stubs(S), stubs(X)
    print(len(ss), len(xs), 'stubs; targets equal in order:', [t for _, t in ss] == [t for _, t in xs])
    m = {a: xa for (a, _), (xa, _) in zip(ss, xs)}
    for q in sys.argv[3:]:
        q = int(q, 16)
        print(f'{q:#x} -> {m.get(q, 0):#x}')
