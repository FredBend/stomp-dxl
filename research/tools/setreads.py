"""Find where setting IDs are read (movs r0,#id ... bl GET_VALUE / getters) in both apps."""
import sys, json
from explore import S, X, fn_start
from findtbh import linear

m = json.load(open('map_all.json'))
GV = {'s': 0x28e1f844, 'x': int(m['0x28e1f844']['xl'], 16)}
IDS = [int(v, 0) for v in sys.argv[3].split(',')]
for name, img in (('s', S), ('x', X)):
    print('==', name, 'GET_VALUE', hex(GV[name]))
    win = []
    for i in linear(img):
        win = (win + [i])[-6:]
        if i.mnemonic == 'bl':
            try:
                t = int(i.op_str.lstrip('#'), 16)
            except ValueError:
                continue
            for p in win[:-1]:
                if p.mnemonic in ('movs', 'mov.w', 'mov') and p.op_str.startswith('r0, #'):
                    try:
                        v = int(p.op_str.split('#')[1], 0)
                    except ValueError:
                        continue
                    if v in IDS:
                        print(f'  id {v:3} at {p.address:#010x} -> bl {t:#010x}{" GET_VALUE" if t == GV[name] else ""}  fn {fn_start(img, i.address, 0x800) or 0:#010x}')
