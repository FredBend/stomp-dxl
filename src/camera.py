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


# Play View's tile per colour index 0..9: the lit snapshot box's own fill (its picture in the grid: camera.box_cameras
# lists them), not the darkened palette (user, 2026-12-04: the tile duller than the box, its white text on yellow)
TILE_COLOURS = (0xffffff, 0xff0000,                          # (white: 0xb4b6b4 until test 301, grey; build_tap whiten)
 0xee5920, 0xffae39, 0xffff00, 0x00ff00, 0x10ffff, 0x2995de, 0xac48de, 0xee3094)


def bar_colours(colours=COLOURS):
    """The tile's 0xRRGGBB per colour index 0..9 (box_badge.s tc_bar_rgb): the lit snapshot box's fill."""
    return list(TILE_COLOURS)


def luma(c):
    return (77 * (c >> 16) + 150 * ((c >> 8) & 0xff) + 29 * (c & 0xff)) >> 8


def tile_inks():
    """The tile's ink per colour index 0..9, then for none (black): dark on a light colour, as the boxes' cameras."""
    return [BOX_CAM_DARK if luma(c) >= BOX_CAM_INK_LUMA else 0xffffff for c in TILE_COLOURS] + [0xffffff]


NOTE_SIZE = (9, 15)                       # Play View: a quarter note before the tempo, by the chain row (bpm_xl.s NOTE_ID)


def note():
    """The quarter note (a black note, ♩) in white on black: an oval head, its stem up on the right. RGB565, columns
    bottom-up. Our own drawing: the web page takes it from its cache."""
    from webcache import pinned_bytes

    def draw():
        from PIL import Image as P, ImageDraw
        W, H = NOTE_SIZE
        S = 4
        im = P.new('RGB', (W * S, H * S), (0, 0, 0))
        dr = ImageDraw.Draw(im)
        dr.ellipse((0, 9 * S, 7 * S + S // 2, 15 * S - 1), fill=(255, 255, 255))   # the head, round (user, 2026-12-02)
        dr.rectangle((6 * S, 0, 7 * S + S // 2, 12 * S), fill=(255, 255, 255))   # the stem
        im = im.resize((W, H), P.LANCZOS)
        q = [0] * (W * H)
        for y in range(H):
            for x in range(W):
                q[x * H + (H - 1 - y)] = pack(*im.getpixel((x, y)))
        return struct.pack(f'<{W * H}H', *q)
    return pinned_bytes('pictures', f'note {NOTE_SIZE[0]}x{NOTE_SIZE[1]}', draw)


CAMICON_SIZE = (56, 40)                 # Play View: a camera at the left of the snapshot name's tile (box_badge.s B_CAMI),
#                                           drawn as Line 6's snapshot icon: an outline, its hump, a flash, a big lens, the
#                                           snapshot's number in it (a text widget over it: user, 2026-12-02)


STOCK_LENS = (28.5, 17.5, 12.0)           # Icon_Snapshot1's lens: centre, and the radius inside its ring (its digit there)
LENS_C = (29.5, 18.5)                     # its ring's centre, measured (a circle fit: 29.3, 18.5, r 15; test 213)
LENS_DISC_R = 11.5                        # lens_fill: the disc, a thin rim of the fill between it and the ring


def camera_icons_stock(e7, e8, colours=COLOURS, lens_fill=False):
    """Play View's camera: Line 6's own snapshot icon (Icon_Snapshot1, 52 x 35, from the stock file), exactly, its digit
    taken out of the lens, its lines white, on each tile colour (bar_colours()) then on black (no colour): the pictures
    are opaque, so one per background (user, 2026-12-02: "exactement les dimensions de l'original"). Made at build time
    from the user's own file, in plain Python (no resampling): nothing of it is cached or published."""
    import image_store as ist
    nm = [n.decode() for n in ist.names(e7)]
    im = ist.image_at(e7, e8, nm.index('Icon_Snapshot1'))
    w, h = im.width, im.height
    px = struct.unpack(f'<{w * h}H', bytes(e8[im.offset:im.offset + im.length]))
    cx, cy, r = STOCK_LENS
    lum = []
    for x in range(w):
        for y in range(h):                          # (stored columns, bottom-up: y here counts from the top)
            v = px[x * h + (h - 1 - y)]
            inside = (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 < r * r
            lum.append(0 if inside else max(unpack(v)))
    top = max(lum) or 1
    bold = _bold(lum, top, w, h)                    # (test 217: drawn as Play View's box cameras, user 2026-12-04: the
    d = BOX_CAM_SHADOW_D                            # strokes bolder, a white camera's shadow 2 px down right)
    def bat(x, y):
        return bold[x][y] if 0 <= x < w and 0 <= y < h else 0.0
    out = []
    for back, ink in zip(bar_colours() + [0], tile_inks()):
        bg = (back >> 16, (back >> 8) & 0xff, back & 0xff)
        ik = (ink >> 16, (ink >> 8) & 0xff, ink & 0xff)   # (dark on a light tile: test 214; no shadow under it)
        q = [0] * (w * h)
        for x in range(w):
            for y in range(h):
                s = max(bat(x - k, y - k) for k in range(1, d + 1)) if ink == 0xffffff else 0.0
                under = [c * (1 - BOX_CAM_SHADOW * s) for c in bg]
                a = bold[x][y]
                if lens_fill and (x + 0.5 - LENS_C[0]) ** 2 + (y + 0.5 - LENS_C[1]) ** 2 < LENS_DISC_R ** 2:
                    a = 1.0                         # (test 213: the lens a white disc, the digit in the tile's colour)
                q[x * h + (h - 1 - y)] = pack(*(round(u * (1 - a) + i * a) for u, i in zip(under, ik)))
        out.append(struct.pack(f'<{w * h}H', *q))
    return out, (w, h)


def _bold(lum, top, w, h):
    """The icon's strokes (lum: [x * h + y], y from the top) made solid (BOX_CAM_GAIN) and 1 px bolder (BOX_CAM_BOLD):
    [x][y], 0..1. Play View's box cameras and the tile's (test 217: the same drawing)."""
    al = [[min(1.0, lum[x * h + y] / top * BOX_CAM_GAIN) for y in range(h)] for x in range(w)]
    def at(x, y):
        return al[x][y] if 0 <= x < w and 0 <= y < h else 0.0
    return [[max(al[x][y], BOX_CAM_BOLD * max(at(x - 1, y), at(x + 1, y), at(x, y - 1), at(x, y + 1)))
             for y in range(h)] for x in range(w)]


def camera_icons(colours=COLOURS):
    """The small camera in white, on each tile colour (bar_colours(), the tile's own) then on black (no colour): the
    pictures are opaque, so one per background. RGB565, columns bottom-up. Our own drawing: cached for the web page.
    (Test 112 and before; Play View now takes Line 6's own icon, camera_icons_stock().)"""
    from webcache import pinned_bytes
    backs = [darken(c) for c in colours if c is not None] + [0]

    def draw():
        from PIL import Image as P, ImageDraw
        W, H = CAMICON_SIZE
        S = 4
        out = []
        for back in backs:
            bg = (back >> 16, (back >> 8) & 0xff, back & 0xff)
            im = P.new('RGB', (W * S, H * S), bg)
            dr = ImageDraw.Draw(im)
            white = (255, 255, 255)
            line = 2 * S                                                               # 2 px lines, as Line 6's
            hump = [(16 * S, 9 * S), (20 * S, S), (36 * S, S), (40 * S, 9 * S)]
            dr.line(hump, fill=white, width=line)                                      # the hump
            dr.rounded_rectangle((S, 9 * S, W * S - 1 - S, H * S - 1 - S), radius=5 * S,
                                 outline=white, width=line)                            # the body
            dr.line([(18 * S, 9 * S), (38 * S, 9 * S)], fill=bg, width=line)           # open under the hump
            dr.rectangle((6 * S, 4 * S, 12 * S, 7 * S), fill=white)                    # the flash
            cx, cy, r = W * S // 2, 24 * S, 13 * S                                     # (22 px inside: room for a
            #                                                                            28 Bold digit, clear of it)
            dr.ellipse((cx - r, cy - r, cx + r, cy + r), outline=white, width=line)    # the lens, the number in it
            im = im.resize((W, H), P.LANCZOS)
            q = [0] * (W * H)
            for y in range(H):
                for x in range(W):
                    q[x * H + (H - 1 - y)] = pack(*im.getpixel((x, y)))
            out.append(struct.pack(f'<{W * H}H', *q))
        return b''.join(out)
    flat = pinned_bytes('pictures', f'camera icons {CAMICON_SIZE[0]}x{CAMICON_SIZE[1]} {backs}', draw)
    k = len(flat) // len(backs)
    return [flat[i * k:(i + 1) * k] for i in range(len(backs))]


EAR_SIZES = (20, 17, 14)                  # a box's folded corner, square: a footswitch calling two snapshots (top), or its
                                          # hold toggling its virtual twin (bottom), per Extra Features > Corners Size: Large
                                          # (the default, 0), Medium, Small (box_ear.s ear_widths, the same; 10 until test 157,
                                          # 14..20 in 158..161; user, 2026-12-03: seen from afar, then a choice)
EAR_SIZE = (EAR_SIZES[0], EAR_SIZES[0])   # (the default's, for a preview)
EAR_FOLD = (200, 200, 200)
EAR_EDGE = (240, 240, 240)                # the bottom corner's edge along the box sides (black until test 159; user,
                                          # 2026-12-03: light, seen on a box of the fold's own colour or a dark one)


EAR_CREASE = (0, 0, 0)                    # (test 219) a coloured fold's diagonal: a dark crease, the fold seen on a box of
                                          # its own colour (vivid colours, light ones too)


def ear(bottom=False, size=EAR_SIZES[0], fold_rgb=None, left=False):
    """The folded corner at a box's top right, size x size: the corner cut off (black, the screen), the fold under the
    diagonal in light grey; bottom=True: the bottom right one (a footswitch whose hold toggles its virtual twin), the fold
    over the other diagonal. fold_rgb (test 219, user 2026-12-04): the fold in the colour of the snapshot the next press
    calls, a dark crease along its diagonal. Opaque, RGB565, columns bottom-up. Our own drawing: the web page takes it
    from its cache."""
    from webcache import pinned_bytes
    colour = fold_rgb or EAR_FOLD

    def draw():
        from PIL import Image as P, ImageDraw
        W, H = size, size
        S = 4
        im = P.new('RGB', (W * S, H * S), (0, 0, 0))
        fold = [(0, 0), (W * S, 0), (0, H * S)] if bottom else [(0, 0), (0, H * S), (W * S, H * S)]
        if left:                                    # (test 306) the top LEFT one: the hold's previous snapshot, mirrored
            fold = [(W * S, 0), (W * S, H * S), (0, H * S)]
        dr = ImageDraw.Draw(im)
        dr.polygon(fold, fill=colour)
        if fold_rgb and not bottom:
            dr.line([(W * S, 0), (0, H * S)] if left else [(0, 0), (W * S, H * S)], fill=EAR_CREASE, width=S)
        if bottom:                                  # an edge along the box sides of the fold: it shows on a box of its
            dr.rectangle((0, 0, W * S - 1, S - 1), fill=EAR_EDGE)      # own colour (user, test 131: two light orange
            dr.rectangle((0, 0, S - 1, H * S - 1), fill=EAR_EDGE)      # drives, FS3 and FS11); ear_bottoms keeps it
        im = im.resize((W, H), P.LANCZOS)
        q = [0] * (W * H)
        for y in range(H):
            for x in range(W):
                q[x * H + (H - 1 - y)] = pack(*im.getpixel((x, y)))
        return struct.pack(f'<{W * H}H', *q)
    return pinned_bytes('pictures', f'ear {size}x{size} {colour}' + (f' bottom edged {EAR_EDGE}' if bottom else '')
                        + (f' crease {EAR_CREASE}' if fold_rgb and not bottom else '') + (' left' if left else ''), draw)


CAT_NONE_RGB = 0xb4b4b4                    # a category whose box has no colour (black): grey, as the folds


def cat_colours(e7, e8, box_ids):
    """0xRRGGBB per block category: its stock box picture's fill (box_ids: table 0x28e411f4's 'on' IDs), sampled at
    (8, middle), inside the fill, clear of the outline and the text; a black box -> CAT_NONE_RGB. At build time from
    the user's own file: nothing cached or published."""
    import image_store as ist
    out = []
    for i in box_ids:
        im = ist.image_at(e7, e8, i)
        w, h = im.width, im.height
        px = struct.unpack(f'<{w * h}H', bytes(e8[im.offset:im.offset + im.length]))
        r, g, b = unpack(px[8 * h + (h - 1 - h // 2)])
        out.append(CAT_NONE_RGB if max(r, g, b) < 40 else r << 16 | g << 8 | b)
    return out


def camera_images(e7, e8, ear_box_ids=(), lens_fill=False):
    """Entries 7, 8 with the badge pictures appended (CAM_SIZE, badges()), then the quarter note (note()), and the first
    one's ID: the note is CAM_BASE + len(badges())."""
    import image_store as ist
    nm = [n.decode() for n in ist.names(e7)]
    i = nm.index('Icon_Snapshot1')
    count = struct.unpack_from('<I', e7, 0x18)[0]
    n8 = struct.unpack_from('<I', e8, 8)[0]
    items = badges()
    sizes = [CAM_SIZE] * len(items)
    items.append(note())
    sizes.append(NOTE_SIZE)
    icons, size = camera_icons_stock(e7, e8, lens_fill=lens_fill)    # then the 11 cameras: CAM_BASE + len(badges()) + 1 + colour (10: none)
    items += icons
    sizes += [size] * len(icons)
    for s in EAR_SIZES:                         # then the folded corner, per size (box_ear.s EAR_ID + size k * EAR_SET_N
        for c in bar_colours() + [None]:        # + colour): the top one only (the bottom ones, per category then dimmed,
            rgb = (c >> 16, (c >> 8) & 0xff, c & 0xff) if c is not None else None  # gave way to the bars in test 169),
            items.append(ear(size=s, fold_rgb=rgb))   # in the next snapshot's colour (the vivid palette), then grey
            sizes.append((s, s))                #   for none (test 219)
    for s in EAR_SIZES:                         # then the top LEFT ones (tests 306, 310; box_ear.s EAR_L_ID): the
        for c in bar_colours() + [None]:        # snapshot a hold calls (long_press.s cy_target), the same order
            rgb = (c >> 16, (c >> 8) & 0xff, c & 0xff) if c is not None else None
            items.append(ear(size=s, fold_rgb=rgb, left=True))
            sizes.append((s, s))
    recs = []
    for k, (w, h) in enumerate(sizes):
        rec = bytearray(e7[ist.record_at(e7, i):ist.record_at(e7, i) + ist.RECORD])
        for word, value in ((2, n8 + k), (3, n8 + k), (5, h), (6, w), (9, n8 + k)):
            struct.pack_into('<I', rec, 4 * word, value)
        recs.append(bytes(rec))
    return ist.append_records(e7, recs), ist.append_items(e8, items), count


BOX_CAM_INK_LUMA = 140                   # a box fill this light or more: the camera and its digit dark (as the stock texts)
BOX_CAM_DARK = 0x181818
BOX_CAM_GAIN = 1.7                       # the stroke's strength: the stock icon's grey lens ring made solid
BOX_CAM_BOLD = 0.8                       # the strokes' 1 px growth (its strength next to a stroke)
BOX_CAM_SHADOW = 0.65                    # the shadow: the fill darkened this much under it
BOX_CAM_SHADOW_D = 2                     # its offset down and right (px)
BOX_CAM_SMALL = (36, 24)                 # the normal view's camera (test 216): 0.69 of the icon, its lens centre (20.4, 12.8)
BOX_CAM_SMALL_GAIN = 1.4                 # its strokes kept solid once averaged
BOX_CAM_SMALL_SHD = 1                    # its shadow's offset
BOX_CAM_DIM = 0x979797                   # a box not lit (its snapshot not the current one): the stock text's grey (the box
                                         # texts' colour chooser 0x28dca0d4, its pool 0x28dca380; snap_cam.s SCAM_DIM)


def box_cameras(e7, e8, box_w=78, lens_fill=False):
    """Play View's snapshot boxes (snap_cam.s, user 2026-12-04): Line 6's own snapshot icon (Icon_Snapshot1, 52 x 35, its
    digit taken out of the lens) on each fill the grid's box pictures have (every picture box_w wide: the narrow and
    tall copies), white lines on a dark fill, dark ones on a light fill; the pictures are opaque, so one per fill.
    Returns e7, e8, the first camera's ID, the (box picture ID, camera ID) pairs and each camera's ink (0xRRGGBB, the
    digit's). The fill: the most common colour of the picture's middle, where the camera goes. At build time from the
    user's own file: nothing cached or published."""
    import collections
    import image_store as ist
    nm = [n.decode() for n in ist.names(e7)]
    ic = nm.index('Icon_Snapshot1')
    im = ist.image_at(e7, e8, ic)
    w, h = im.width, im.height
    px = struct.unpack(f'<{w * h}H', bytes(e8[im.offset:im.offset + im.length]))
    cx, cy, r = STOCK_LENS
    lum = [0 if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 < r * r else max(unpack(px[x * h + (h - 1 - y)]))
           for x in range(w) for y in range(h)]
    top = max(lum) or 1
    count = struct.unpack_from('<I', e7, 0x18)[0]
    fills, pairs = [], []
    for i in range(count):
        b = ist.image_at(e7, e8, i)
        if b.width != box_w or b.height < h + 4:
            continue
        bw, bh = b.width, b.height
        bp = struct.unpack(f'<{bw * bh}H', bytes(e8[b.offset:b.offset + b.length]))
        x0, y0 = (bw - w) // 2, (bh - h) // 2
        c = collections.Counter(bp[x * bh + (bh - 1 - y)] for x in range(x0, x0 + w, 3) for y in range(y0, y0 + h, 3))
        v, n = c.most_common(1)[0]
        if n * 2 < sum(c.values()):         # no plain fill there (a picture of its own): left alone
            continue
        if v not in fills:
            fills.append(v)
        pairs.append((i, fills.index(v)))
    # relief, to read from afar (user, 2026-12-04, test 210): the strokes 1 px bolder, and a light camera on a dark
    # fill casts a shadow down and right (BOX_CAM_SHADOW_D px, the fill darkened by BOX_CAM_SHADOW)
    bold = _bold(lum, top, w, h)
    def bat(x, y):
        return bold[x][y] if 0 <= x < w and 0 <= y < h else 0.0
    d = BOX_CAM_SHADOW_D
    lens = [[(x + 0.5 - LENS_C[0]) ** 2 + (y + 0.5 - LENS_C[1]) ** 2 < LENS_DISC_R ** 2 for y in range(h)] for x in range(w)]
    # the normal view's camera, smaller (test 216: its name on up to two lines under it): the bold strokes area-averaged
    sw, sh = BOX_CAM_SMALL
    fx, fy = w / sw, h / sh
    small = [[min(1.0, BOX_CAM_SMALL_GAIN * sum(bat(int((X + (i + 0.5) / 4) * fx), int((Y + (j + 0.5) / 4) * fy))
                                                for i in range(4) for j in range(4)) / 16)
              for Y in range(sh)] for X in range(sw)]
    def sat(x, y):
        return small[x][y] if 0 <= x < sw and 0 <= y < sh else 0.0

    def picture(bg, ik, white, mask, mat, pw, ph, dd, fill_lens):
        q = [0] * (pw * ph)
        for x in range(pw):
            for y in range(ph):
                s = max(mat(x - k, y - k) for k in range(1, dd + 1)) if white else 0.0
                base = [c * (1 - BOX_CAM_SHADOW * s) for c in bg]
                a = 1.0 if fill_lens and lens[x][y] else mask[x][y]
                q[x * ph + (ph - 1 - y)] = pack(*(round(bc * (1 - a) + ic_ * a) for bc, ic_ in zip(base, ik)))
        return struct.pack(f'<{pw * ph}H', *q)

    items, sizes, inks, digs = [], [], [], []
    for v in fills:
        bg = unpack(v)
        luma = (77 * bg[0] + 150 * bg[1] + 29 * bg[2]) >> 8
        ink = BOX_CAM_DARK if luma >= BOX_CAM_INK_LUMA else 0xffffff
        inks.append(ink)
        # the digit: in the camera's ink over its shadow (bit 24: the shadow shown, on a white ink); with lens_fill (test
        # 213) the lens a disc of the ink, the digit cut out of it in the box's fill, no shadow
        digs.append((bg[0] << 16 | bg[1] << 8 | bg[2]) if lens_fill else ink | (1 << 24 if ink == 0xffffff else 0))
        ik = (ink >> 16, (ink >> 8) & 0xff, ink & 0xff)
        items.append(picture(bg, ik, ink == 0xffffff, bold, bat, w, h, d, lens_fill))
        sizes.append((w, h))
    for v, ink in zip(fills, inks):         # then the small ones (IDs + len(fills): snap_cam.s SCAM_NCAM)
        ik = (ink >> 16, (ink >> 8) & 0xff, ink & 0xff)
        items.append(picture(unpack(v), ik, ink == 0xffffff, small, sat, sw, sh, BOX_CAM_SMALL_SHD, False))
        sizes.append((sw, sh))
    # then both again for a box whose snapshot is not the current one (IDs + 2 len(fills)): in the stock text's dim grey,
    # no shadow (test 222, user 2026-12-04: "comme le texte d'un bloc lambda est terne")
    dk = (BOX_CAM_DIM >> 16, (BOX_CAM_DIM >> 8) & 0xff, BOX_CAM_DIM & 0xff)
    for v in fills:
        items.append(picture(unpack(v), dk, False, bold, bat, w, h, d, False))
        sizes.append((w, h))
    for v in fills:
        items.append(picture(unpack(v), dk, False, small, sat, sw, sh, BOX_CAM_SMALL_SHD, False))
        sizes.append((sw, sh))
    n8 = struct.unpack_from('<I', e8, 8)[0]
    recs = []
    for k, (pw, ph) in enumerate(sizes):
        rec = bytearray(e7[ist.record_at(e7, ic):ist.record_at(e7, ic) + ist.RECORD])
        for word, value in ((2, n8 + k), (3, n8 + k), (5, ph), (6, pw), (9, n8 + k)):
            struct.pack_into('<I', rec, 4 * word, value)
        recs.append(bytes(rec))
    return (ist.append_records(e7, recs), ist.append_items(e8, items), count,
            [(i, count + f) for i, f in pairs], inks, digs)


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


def snap58_images(e7, e8, narrowed, nh=None):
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
            w, h = BOX_W, nh or BOX_H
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
