"""The current-snapshot badge as a camera: the stock Icon_Snapshot1 (52 x 35, grey outlines on black, its digit in the
lens) with its body and lens filled in a snapshot colour, the outlines kept, the digit taken out (box_badge.s writes
it in white over the lens). One picture per colour: the screen palette's ten (lit) and the fallback palette's eight.
Built from the user's own stock file at build time."""
import struct

# The screen palette 0x28de02f8 (colour index 1..10, lit), 0xRRGGBB: read by emulating it on the stock 3.80.0
SCREEN_LIT = (0xb1b1b1, 0xff0000, 0xff5a18, 0xf5911e, 0xead82f, 0x43ff40, 0x3cceb5, 0x0097e4, 0xb049db, 0xf12f91)
# then a snapshot with no colour: the stock camera, unfilled (grey outlines on black)
COLOURS = SCREEN_LIT + (None,)
MAX_LUMA = 140                              # as tc_darken: the white digit stays readable
LENS = (28.5, 17.5)                         # the lens centre (x, y from the top) in Icon_Snapshot1
DIGIT_R = 12.0                              # the baked digit lies within this of it, the lens's inner ring beyond
SEEDS = ((8, 20), (29, 18))                 # inside the body, inside the lens


def darken(c):
    r, g, b = c >> 16, (c >> 8) & 0xff, c & 0xff
    luma = (77 * r + 150 * g + 29 * b) >> 8
    if luma > MAX_LUMA:
        r, g, b = (v * MAX_LUMA // luma for v in (r, g, b))
    return r << 16 | g << 8 | b


def unpack(p):                              # RGB565 with blue in the high bits -> (r, g, b) 0..255
    return ((p & 31) * 255 // 31, ((p >> 5) & 63) * 255 // 63, (p >> 11) * 255 // 31)


def pack(r, g, b):
    return (b * 31 // 255) << 11 | (g * 63 // 255) << 5 | (r * 31 // 255)


def cameras(pixels, w, h, colours=COLOURS):
    """One RGB565 picture (the stock layout: columns, bottom-up) per colour."""
    px = list(struct.unpack(f'<{w * h}H', pixels))
    at = lambda x, y: x * h + (h - 1 - y)
    grey = [[max(unpack(px[at(x, y)])) / 255 for x in range(w)] for y in range(h)]   # the outline's weight
    for y in range(h):                      # the baked digit out
        for x in range(w):
            if (x - LENS[0]) ** 2 + (y - LENS[1]) ** 2 <= DIGIT_R ** 2:
                grey[y][x] = 0.0
    inside = [[False] * w for _ in range(h)]
    todo = list(SEEDS)
    while todo:                             # the dark pixels reached from the seeds, 4-connected
        x, y = todo.pop()
        if not (0 <= x < w and 0 <= y < h) or inside[y][x] or grey[y][x] >= 0.15:
            continue
        inside[y][x] = True
        todo += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    fill = [[inside[y][x] or any(0 <= x + dx < w and 0 <= y + dy < h and inside[y + dy][x + dx]
                                 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
             for x in range(w)] for y in range(h)]           # and the outline's soft inner edge
    out = []
    for c in colours:
        if c is not None:
            c = darken(c)
            col = (c >> 16, (c >> 8) & 0xff, c & 0xff)
        q = [0] * (w * h)
        for y in range(h):
            for x in range(w):
                a = grey[y][x]
                o = unpack(px[at(x, y)]) if a else (0, 0, 0)
                if fill[y][x] and c is not None:
                    o = tuple(min(255, round(cv * (1 - a) + ov)) for cv, ov in zip(col, o))
                q[at(x, y)] = pack(*o)
        out.append(struct.pack(f'<{w * h}H', *q))
    return out


CAM_SIZE = (46, 31)                       # the badge's size (user, 2026-11-28: smaller than the preset number); box_badge.s


def shrink(pic, w, h, size=CAM_SIZE):
    """An RGB565 picture (columns, bottom-up) resampled to size."""
    from PIL import Image as P
    v = struct.unpack(f'<{w * h}H', pic)
    im = P.new('RGB', (w, h))
    im.putdata([unpack(v[x * h + (h - 1 - y)]) for y in range(h) for x in range(w)])
    im = im.resize(size, P.LANCZOS)
    W, H = size
    q = [0] * (W * H)
    for y in range(H):
        for x in range(W):
            q[x * H + (H - 1 - y)] = pack(*im.getpixel((x, y)))
    return struct.pack(f'<{W * H}H', *q)


DIGIT_H = 20                              # the badge digit's height: bold, under the preset number's (28 Bold)
UNFILLED = 0x9a9a9a                         # a snapshot with no colour: grey outline and digit on black


def badges(size=CAM_SIZE, colours=COLOURS):
    """The badge as a rounded tag (user, 2026-11-28, instead of the camera): filled in the snapshot's colour (darkened as
    tc_darken, for the white digit), its number 1..8 baked in white bold. One picture per colour and digit, colour-major;
    no colour: outlined. RGB565, columns bottom-up. Our own drawing, from the font: the web page takes it from its cache."""
    from webcache import pinned_bytes
    n = len(colours) * 8
    flat = pinned_bytes('pictures', f'badges {size[0]}x{size[1]} {colours}',
                        lambda: b''.join(_badges(size, colours)))
    k = len(flat) // n
    return [flat[i * k:(i + 1) * k] for i in range(n)]


def _badges(size, colours):
    from PIL import Image as P, ImageDraw
    W, H = size
    S = 4                                   # drawn 4x, then reduced: smooth edges
    size_px = DIGIT_H * S
    for size_px in range(DIGIT_H * S, 4 * DIGIT_H * S):
        l, t, r, b = _font(size_px).getbbox('8')
        if b - t >= DIGIT_H * S:
            break
    f = _font(size_px)
    out = []
    for c in colours:
        for d in range(8):
            im = P.new('RGB', (W * S, H * S), (0, 0, 0))
            dr = ImageDraw.Draw(im)
            box = (0, 0, W * S - 1, H * S - 1)
            if c is None:
                g = (UNFILLED >> 16, (UNFILLED >> 8) & 0xff, UNFILLED & 0xff)
                dr.rounded_rectangle(box, radius=5 * S, outline=g, width=2 * S)
                ink = g
            else:
                k = darken(c)
                dr.rounded_rectangle(box, radius=5 * S, fill=(k >> 16, (k >> 8) & 0xff, k & 0xff))
                ink = (255, 255, 255)
            l, t, r, b = f.getbbox(str(d + 1))
            dr.text(((W * S - (r - l)) / 2 - l, (H * S - (b - t)) / 2 - t), str(d + 1), font=f, fill=ink)
            im = im.resize((W, H), P.LANCZOS)
            q = [0] * (W * H)
            for y in range(H):
                for x in range(W):
                    q[x * H + (H - 1 - y)] = pack(*im.getpixel((x, y)))
            out.append(struct.pack(f'<{W * H}H', *q))
    return out


def bar_colours(colours=COLOURS):
    """The snapshot bar's 0xRRGGBB per colour index 0..9: the badge's own fill."""
    return [darken(c) for c in colours if c is not None]


def camera_images(e7, e8):
    """Entries 7, 8 with the badge pictures appended (CAM_SIZE, badges()), and the first one's ID."""
    import image_store as ist
    nm = [n.decode() for n in ist.names(e7)]
    i = nm.index('Icon_Snapshot1')
    count = struct.unpack_from('<I', e7, 0x18)[0]
    n8 = struct.unpack_from('<I', e8, 8)[0]
    items = badges()
    recs = []
    for k in range(len(items)):
        rec = bytearray(e7[ist.record_at(e7, i):ist.record_at(e7, i) + ist.RECORD])
        for word, value in ((2, n8 + k), (3, n8 + k), (5, CAM_SIZE[1]), (6, CAM_SIZE[0]), (9, n8 + k)):
            struct.pack_into('<I', rec, 4 * word, value)
        recs.append(bytes(rec))
    return ist.append_records(e7, recs), ist.append_items(e8, items), count


if __name__ == '__main__':                  # preview: camera.py STOCK.hxf OUT.png
    import sys
    from PIL import Image as P
    from e0 import Image
    import patch_amp as kp, image_store as ist
    img = Image(sys.argv[1])
    e7, e8 = kp.get_entry_swapped(img.l6ia, 7), kp.get_entry_swapped(img.l6ia, 8)
    im = ist.image_at(e7, e8, [n.decode() for n in ist.names(e7)].index('Icon_Snapshot1'))
    w, h = im.width, im.height
    pics = cameras(bytes(e8[im.offset:im.offset + im.length]), w, h)
    sheet = P.new('RGB', (6 * (w + 4), 3 * (h + 4)), (0, 0, 0))
    for n, p in enumerate(pics):
        v = struct.unpack(f'<{w * h}H', p)
        for x in range(w):
            for y in range(h):
                sheet.putpixel((n % 6 * (w + 4) + x, n // 6 * (h + 4) + y), unpack(v[x * h + (h - 1 - y)]))
    sheet.resize((sheet.width * 4, sheet.height * 4), P.NEAREST).save(sys.argv[2])


# ---- the Snapshot boxes for 5..8: the stock box pictures of 1..4 (narrowed for the grid) with the digit redrawn ----
FONTS = (r'C:\Windows\Fonts\arialbd.ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'DejaVuSans-Bold.ttf')


def _font(size):
    from PIL import ImageFont
    for f in FONTS:
        try:
            return ImageFont.truetype(f, size)
        except OSError:
            pass
    return ImageFont.load_default(size)


def digit_mask(digit, hd, cx, top, w, h):
    """The w x h coverage (one byte a pixel, rows top-down) of digit drawn hd pixels tall, centred on cx, its top at top.
    Only the font: the web page takes it from its cache."""
    from webcache import pinned_bytes

    def draw():
        from PIL import Image as P, ImageDraw
        size = hd
        for size in range(hd, 3 * hd):
            l, t, r, b = _font(size).getbbox(digit)
            if b - t >= hd:
                break
        f = _font(size)
        l, t, r, b = f.getbbox(digit)
        mask = P.new('L', (w, h), 0)
        ImageDraw.Draw(mask).text((round(cx - (r - l) / 2 - l), top - t), digit, font=f, fill=255)
        return mask.tobytes()
    return pinned_bytes('pictures', f'digit {digit} {hd} {cx} {top} {w}x{h}', draw)


def redigit(variants, w, h):
    """variants: the four RGB565 pictures (columns, bottom-up) showing 1..4 -> the four showing 5..8."""
    from PIL import Image as P, ImageDraw
    pics = [list(struct.unpack(f'<{w * h}H', v)) for v in variants]
    at = lambda x, y: x * h + (h - 1 - y)
    diff = [(x, y) for x in range(w) for y in range(h) if len({p[at(x, y)] for p in pics}) > 1]
    x0, x1 = min(x for x, _ in diff), max(x for x, _ in diff)
    y0, y1 = min(y for _, y in diff), max(y for _, y in diff)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    reach = max(((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 for x, y in diff) + 0.8
    box = [pics[0][at(x, y)] for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)]   # the 1: the thinnest digit
    bg = max(set(box), key=box.count)                       # the lens's inside
    fg = max(set(box), key=lambda c: sum(abs(a - b) for a, b in zip(unpack(c), unpack(bg))))   # the digit
    out = []
    for d, p in enumerate(pics):
        q = list(p)
        for x in range(w):
            for y in range(h):
                if (x - cx) ** 2 + (y - cy) ** 2 <= reach ** 2:
                    q[at(x, y)] = bg
        mask = digit_mask(str(d + 5), y1 - y0 + 1, cx, y0, w, h)
        B, F = unpack(bg), unpack(fg)
        for x in range(w):
            for y in range(h):
                a = mask[y * w + x] / 255
                if a:
                    q[at(x, y)] = pack(*(round(bc * (1 - a) + fc * a) for bc, fc in zip(B, F)))
        out.append(struct.pack(f'<{w * h}H', *q))
    return out


def snap58_images(e7, e8, narrowed):
    """Entries 7, 8 with the 5..8 box pictures appended, and the (stock 1..4 picture ID, 5..8 copy ID) pairs.
    narrowed(pixels, w, h) gives a picture as the grid shows it; the copies take its size."""
    import image_store as ist
    from build_tap import BOX_W, BOX_H
    nm = [n.decode() for n in ist.names(e7)]
    count = struct.unpack_from('<I', e7, 0x18)[0]
    n8 = struct.unpack_from('<I', e8, 8)[0]
    items, recs, pairs = [], [], []
    for kind in ('', 'Sel', 'Medium', 'SelMedium'):
        ids = [nm.index(f'Play_Snapshot{d}{kind}') for d in '1234']
        ims = [ist.image_at(e7, e8, i) for i in ids]
        if narrowed:
            w, h = BOX_W, BOX_H
            px = [narrowed(bytes(e8[im.offset:im.offset + im.length]), im.width, im.height) for im in ims]
        else:                               # full size, for the other footswitch modes
            w, h = ims[0].width, ims[0].height
            px = [bytes(e8[im.offset:im.offset + im.length]) for im in ims]
        for i, pic in zip(ids, redigit(px, w, h)):
            items.append(pic)
            rec = bytearray(e7[ist.record_at(e7, i):ist.record_at(e7, i) + ist.RECORD])
            item = n8 + len(items) - 1
            for word, value in ((2, item), (3, item), (5, h), (6, w), (9, item)):
                struct.pack_into('<I', rec, 4 * word, value)
            recs.append(bytes(rec))
            pairs.append((i, count + len(recs) - 1))
    return ist.append_records(e7, recs), ist.append_items(e8, items), pairs


def icon58_images(e7, e8):
    """Entries 7, 8 with Icon_Snapshot5..8 (plain, Red, Sel) made from 1..4, and the (stock ID, 5..8 copy ID) pairs:
    the snapshot icons the stock views pick by the live bank's 0..3 (the preset list's Snapshot key, the main view)."""
    import image_store as ist
    nm = [n.decode() for n in ist.names(e7)]
    count = struct.unpack_from('<I', e7, 0x18)[0]
    n8 = struct.unpack_from('<I', e8, 8)[0]
    items, recs, pairs = [], [], []
    for kind in ('', 'Red', 'Sel'):
        ids = [nm.index(f'Icon_Snapshot{d}{kind}') for d in '1234']
        ims = [ist.image_at(e7, e8, i) for i in ids]
        w, h = ims[0].width, ims[0].height
        px = [bytes(e8[im.offset:im.offset + im.length]) for im in ims]
        for i, pic in zip(ids, redigit(px, w, h)):
            items.append(pic)
            rec = bytearray(e7[ist.record_at(e7, i):ist.record_at(e7, i) + ist.RECORD])
            item = n8 + len(items) - 1
            for word in (2, 3, 9):
                struct.pack_into('<I', rec, 4 * word, item)
            recs.append(bytes(rec))
            pairs.append((i, count + len(recs) - 1))
    return ist.append_records(e7, recs), ist.append_items(e8, items), pairs
