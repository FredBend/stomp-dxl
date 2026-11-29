"""Find, in the XL image, the TAP-slot reads (bl GETTER; ... ldrb rX,[r0,#0x12]) and LED-7 calls (movs r0,#7 then bl to an
LED driver function) — the places that tie the tempo blink to the physical TAP switch."""
import sys
from explore import X, fn_start
from findtbh import linear

GETTER = 0x28d98c0c
LED_FNS = {0x28dbb308: 'colour', 0x28dbb36c: 'mode', 0x28dbb244: 'period'}
win = []
for i in linear(X):
    win = (win + [i])[-6:]
    if i.mnemonic.startswith('ldrb') and i.op_str.endswith('#0x12]'):
        if any(p.mnemonic == 'bl' and p.op_str == f'#{GETTER:#x}' for p in win[:-1]):
            print(f'slot7 read {i.address:#x} fn {fn_start(X, i.address, 0x1000) or 0:#x}: {i.mnemonic} {i.op_str}')
    if i.mnemonic in ('bl', 'b.w') and i.op_str.startswith('#'):
        t = int(i.op_str[1:], 16)
        if t in LED_FNS:
            led = next((p.op_str for p in reversed(win[:-1]) if p.mnemonic.startswith('mov') and p.op_str.startswith('r0,')), '?')
            if led.endswith('#7'):
                print(f'LED7 {LED_FNS[t]:6} {i.address:#x} fn {fn_start(X, i.address, 0x1000) or 0:#x}')
