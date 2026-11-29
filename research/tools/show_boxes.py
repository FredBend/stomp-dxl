"""Render some stock box images and their narrow copies side by side into a PNG.
usage: show_boxes.py STOCK_XL.hxf OUT.png"""
import sys, struct, zlib
from e0 import Image
import image_store as ist
from build_tap import box_images

stock = Image(sys.argv[1])
e7, e8, pairs = box_images(stock)
pair = dict(pairs)
nm = ist.names(e7)
want = [b'Play_Red', b'Play_RedOff', b'Play_Blue', b'Play_BlueOff', b'Play_None', b'Play_BankUpMedium', b'Play_Gray']
print(len(pairs), 'narrow images; missing:', [w for w in want if nm.index(w) not in pair])


def rgb(im):
    px = struct.unpack(f'<{im.length // 2}H', e8[im.offset:im.offset + im.length])
    return [[ist.pixel_rgb(px[x * im.height + (im.height - 1 - y)]) for x in range(im.width)] for y in range(im.height)]


tiles = []
for w in want:
    s = nm.index(w)
    tiles += [rgb(ist.image_at(e7, e8, s)), rgb(ist.image_at(e7, e8, pair[s]))]
W, H = sum(len(t[0]) + 6 for t in tiles), max(len(t) for t in tiles)
canvas = [[(40, 40, 40)] * W for _ in range(H)]
x0 = 0
for t in tiles:
    for y in range(len(t)):
        canvas[y][x0:x0 + len(t[0])] = t[y]
    x0 += len(t[0]) + 6
raw = b''.join(b'\0' + bytes(c for p in row for c in p) for row in canvas)


def chunk(t, d):
    return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))


open(sys.argv[2], 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>2I5B', W, H, 8, 2, 0, 0, 0))
                              + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))
print('wrote', sys.argv[2], W, 'x', H)
