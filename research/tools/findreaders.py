"""Find code that reads a footswitch function byte: add rA, rB, rC, lsl #1 ; ... ldrb rD, [rA, #4|#5]."""
import sys
from explore import S, X, fn_start
from findtbh import linear
from xlmap import calls

for name, img, getter in (('STOMP', S, 0x28d9607c), ('XL', X, 0x28d98c0c)):
    getter_callers = {fn_start(img, c, 0x2000) for c in calls(img).get(getter, [])}
    win, hits = [], []
    for i in linear(img):
        win = (win + [i])[-4:]
        if i.mnemonic.startswith('ldrb') and (i.op_str.endswith('#4]') or i.op_str.endswith('#5]')):
            base = i.op_str.split('[')[1].split(',')[0]
            for p in win[:-1]:
                if p.mnemonic.startswith('add') and 'lsl #1' in p.op_str and p.op_str.startswith(base + ','):
                    f = fn_start(img, i.address, 0x2000)
                    hits.append((i.address, f, f in getter_callers, p.op_str, i.op_str))
    print('==', name, len(hits))
    for a, f, g, p, l in hits:
        print(f'  {a:#010x} fn {f or 0:#010x} {"G" if g else " "}  add {p} ; ldrb {l}')
