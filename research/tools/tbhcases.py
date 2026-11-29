"""Decode a tbh jump table and print each case's first instructions in both images.

usage: tbhcases.py STOMP.hxf XL.hxf  (decodes the footswitch dispatch in both)
"""
import sys, struct, json, os
import capstone
from e0 import Image

S, X = Image(sys.argv[1]), Image(sys.argv[2])
md = capstone.Cs(capstone.CS_ARCH_ARM, capstone.CS_MODE_THUMB | capstone.CS_MODE_MCLASS)
M = json.load(open(os.path.join(os.path.dirname(__file__), 'map_all.json')))
REV = {int(v['xl'], 16): k for k, v in M.items() if v.get('xl')}


def find_tbh(img, start, limit=0x80):
    for i in md.disasm(img.read(start, limit), start):
        if i.mnemonic == 'tbh':
            return i.address
    raise SystemExit(f'no tbh near {start:#x}')


def cases(img, tbh, n):
    table = tbh + 4
    return [table + 2 * struct.unpack('<H', img.read(table + 2 * k, 2))[0] for k in range(n)]


def body(img, a, n=14, other=None):
    out = []
    for i in md.disasm(img.read(a, n * 4), a):
        s = f'{i.mnemonic} {i.op_str}'
        if i.mnemonic in ('bl', 'b.w', 'b') and i.op_str.startswith('#'):
            t = int(i.op_str[1:], 16)
            if other == 'x' and t in REV:
                s += f'   (=Stomp {REV[t]})'
        out.append(f'      {i.address:#010x}: {s}')
        if len(out) >= n or i.mnemonic in ('pop', 'b', 'b.w') or (i.mnemonic == 'bx' and 'lr' in i.op_str):
            break
    return '\n'.join(out)


for name, img, fn, n in (('STOMP', S, 0x28dd14a0, 14), ('XL', X, 0x28dd9504, 20)):
    tbh = find_tbh(img, fn)
    print(f'== {name} dispatch {fn:#x}, tbh at {tbh:#x}')
    for k, a in enumerate(cases(img, tbh, n)):
        print(f'  case func={k + 1} -> {a:#010x}')
        print(body(img, a, other='x' if name == 'XL' else None))
