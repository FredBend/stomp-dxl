"""List the boot-time view registrations (list A / list B) with their paint, handler and view, Stomp and XL."""
import sys
from explore import S, X, md


def regs(img, lo, hi, targets):
    last_ctor, lit = None, {}
    for i in md.disasm(img.read(lo, hi - lo), lo):
        if i.mnemonic in ('ldr', 'ldr.w') and '[pc, #' in i.op_str:
            r = i.op_str.split(',')[0]
            off = int(i.op_str.split('#')[1].rstrip(']'), 16)
            lit[r] = hex(img.u32(((i.address + 4) & ~3) + off))
        elif i.mnemonic.startswith('mov') and i.op_str.count(',') == 1:
            d, s = [t.strip() for t in i.op_str.split(',')]
            lit[d] = '=' + s
        if i.mnemonic == 'bl':
            t = int(i.op_str[1:], 16)
            if t in targets:
                print(f'  {i.address:#x} {targets[t]} paint={lit.get("r0")} handler={lit.get("r1")} '
                      f'view={lit.get("r2")} after ctor {last_ctor}')
            else:
                last_ctor = hex(t)


print('== S')
regs(S, 0x28d96b40, 0x28d96f00, {0x28db86bc: 'A', 0x28db8594: 'B'})
print('== X')
regs(X, 0x28d99800, 0x28d99bd0, {0x28dbb7e4: 'A', 0x28dbb6bc: 'B'})
