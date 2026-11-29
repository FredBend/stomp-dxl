"""The image IDs the XL main view's box code sets (setImage 0x28e2ade0, immediate r1, or a table), with names and sizes.
usage: boximages.py STOMP XL"""
import sys, struct
from explore import X, md
from e0 import kp
import image_store as ist

SET_IMAGE = 0x28e2ade0
LO, HI = 0x28dca900, 0x28dccf40
e7, e8 = kp.get_entry_swapped(X.l6ia, 7), kp.get_entry_swapped(X.l6ia, 8)
names = ist.names(e7)
ids, last = {}, {}
for i in md.disasm(X.read(LO, HI - LO), LO):
    if i.op_str.startswith('r1, #') and i.mnemonic.startswith('mov'):
        last['r1'] = int(i.op_str.split('#')[1], 0)
    if i.mnemonic in ('bl', 'b.w') and i.op_str == f'#{SET_IMAGE:#x}':
        ids.setdefault(last.get('r1'), []).append(hex(i.address))
        last = {}
for idx, sites in sorted(ids.items(), key=lambda kv: (kv[0] is None, kv[0] or 0)):
    if idx is None:
        print('register-set image at', sites)
        continue
    im = ist.image_at(e7, e8, idx)
    print(f'{idx:#x} {names[idx].decode() if idx < len(names) else "?":28} {im.width}x{im.height}  {len(sites)} sites')
