"""HX Stomp XL 3.80.0 footswitch build, Stomp mode (test 3 on):
  - MODE (slot 6) -> Stomp, the blocks HX Edit assigns to FS7
  - TAP  (slot 7) -> combined switch (port/m4/tap_combo.s): press toggles FS8's blocks, quick presses tap the tempo
    (the 2nd undoes the 1st toggle), hold opens the tuner; its LED blinks the tempo in the blocks' colour
  - FS1..FS6 stock
Preset, Snapshot and Looper modes are unchanged. Addresses and reasons: NOTES_XL_FOOTSWITCHES.md.

usage: build_tap.py STOCK_XL.hxf OUT.hxf
"""
import os, sys, struct, hashlib
from e0 import Image, HX  # noqa: F401  (puts upstream/hxtra/tools on sys.path)
from webcache import pinned, USE as WEB
import l6ia, hxf
import patch_amp as kp
from build_fs import branch, h, XL_BASE, GETTER, TABLES, TABLE_STOCK

import m4asm  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
MODULE = os.path.join(HERE, 'm4', 'tap_combo.s')

APPLY_EXIT = 0x28dd8740                     # add sp,#0x2c ; pop {r4,r5,pc}
APPLY_EXIT_STOCK = bytes.fromhex('0bb030bd')
TOGGLE = 0x28dd8ee0
PRESS_SITE = 0x28dd9612                     # the dispatch's Stomp case: b.w TOGGLE (tail call)
HOLD_SITE = 0x28dda2c8                      # the Stomp hold path: ldr r5,[pc,#0x230] ; bl 0x28d98c24
HOLD_STOCK_LEN = 6
TEMPO_WALK = 0x28ddafa6                     # a tempo setting's change: bl GETTER in its "first TAP switch" loop
BEAT = (0x28d9ed30, 0x28d9f110)             # the beat, period setter, enable, off and tap: they test slot 7 and drive LED 7
LED_COLOUR = 0x28dbb308
N_STATE, N_COLOUR = 8, 6

if WEB:
    md = None                               # the web page's build: the sites capstone finds come from its cache
else:
    import capstone
    md = capstone.Cs(capstone.CS_ARCH_ARM, capstone.CS_MODE_THUMB | capstone.CS_MODE_MCLASS)


def beat_sites(img):
    state, colour = pinned('sites', 'beat', lambda: _beat_sites(img))
    return list(state), list(colour)


def _beat_sites(img):
    ins = list(md.disasm(img.read(BEAT[0], BEAT[1] - BEAT[0]), BEAT[0]))
    state, colour = [], []
    for n, i in enumerate(ins):
        if i.mnemonic == 'ldrb' and i.op_str == 'r3, [r0, #0x12]' and ins[n - 1].op_str == f'#{GETTER:#x}':
            state.append(ins[n - 1].address)
        if i.mnemonic == 'bl' and i.op_str == f'#{LED_COLOUR:#x}':
            led = next((p.op_str for p in reversed(ins[max(0, n - 3):n]) if p.op_str.startswith('r0, ')), '')
            if led == 'r0, #7':
                colour.append(i.address)
    if (len(state), len(colour)) != (N_STATE, N_COLOUR):
        raise SystemExit(f'beat: {len(state)} state reads / {len(colour)} colour calls, expected {N_STATE} / {N_COLOUR}')
    return state, colour


BOX_W = 78                                  # a box image on the 4-column grid
BOX_H = 62                                 # and its height: lower, for bigger titles (user, 2026-11-28; stock 70)
BOX_H_TALL = 76                             # with the chain row off (Extra Features > Chain Row, box_grid.s tc_tall): up to
#                                             just under the name (80 in test 137: the name ran over the top row), a second
#                                             set (ID + BOX_UNIQUE)
TEXT_POS = 0x28e2af00
LABEL_TAIL = 0x28dcc570                     # the label update's last call: bl 0x28e2adf0
LABEL_TAIL_STOCK = 0x28e2adf0              # the widget unlock
PAINT_POP = 0x28dcca98                      # the main view paint's last pop.w, then b.w unlock
PAINT_LOCK = 0x28dcc994                     # its first call: bl lock (r4 the paint context)
SNAP_RANGE_MAX = (0x28e42e81, 0x28e42e85)   # the Press / Release kinds' max (6 = SNAP 4)
SNAP_TEXT_LIT = 0x28dc0230                  # the value text's literal of the "SNAP n" strings (0x28e40b78, four)
SNAP_ACTION_SELECT = 0x28deb86c             # the Command Center snapshot action's b.w select (manager, value - 3)
SNAP_LED_CUR = 0x28dd8398                   # the command LED's read of the current snapshot (bl 0x28de958c)
SNAP_LED_COLOUR = (0x28dd83ac, 0x28dd8530)  # and of a snapshot's colour (bl 0x28de8dbc), dim and lit
SNAP_PAINTER_READS = ((0x28dcba56, 0x28de8dbc, 'tc_pr_colour'), (0x28dcbaba, 0x28de96e0, 'tc_pr_edited'),
                      (0x28dcbb1a, 0x28de96d0, 'tc_pr_name'), (0x28dcbad6, 0x28de958c, 'tc_pr_current'),
                      (0x28dcbc1e, 0x28de958c, 'tc_pr_current'), (0x28dcbdce, 0x28de958c, 'tc_pr_current'),
                      (0x28dcbdf0, 0x28de958c, 'tc_pr_current'))   # the snapshot box painter's record reads
EAR_BOX_TABLE = 0x28e411f4                 # the box fill's picture per block category (8 bytes each: on, off)
EAR_CATS = 24                               # categories 0..23 (box_ear.s EAR_CATS)
MODEL_CODES_CSV = os.path.join(HERE, '..', 'work', 'model_codes.csv')   # the user's own short codes per model (test 202):
MODEL_CODES_TXT = os.path.join(HERE, 'model_codes.txt')   # (name hash, code) pairs from it, published (no names)
MCODES = []                                 # Play View's box names; kept outside the release, (model ID, code) pairs built here
CAT_RGB = [0xb4b4b4] * EAR_CATS              # their box colours (camera.cat_colours), set by main; flash.s's tile
LED_TICK = 0x28dbb0a6                       # the LED task's 1 ms sleep after its per-LED loop (bl 0x28e2aee0): flash.s tc_tick
NODE_NAME_BLK = 0x28dcc682                 # the label update's copy of the node's own name (bl STRCPY): test 206
MODEL_NAME_BLK = (0x28dcc6b6, '10f013fc')   # its model's name for a block's box with no own label (bl 0x28ddcee0) ->
                                            # bl tc_model_name: the user's code in Play View (test 202)
LABEL_BLK = (0x28dcc68e, '13f08bfd')        # the label update's "own label?" for a block's box (bl 0x28de01a8) -> bl
                                            # tc_label_blk: the model's name in the grid's normal view, the label in Play View (test 200)
HOLD_CMP = (0x28dbbd8e, '38444045')         # the key task's hold timer (0x28dbbd28): add r0, r7; cmp r0, r8 (r8 0xf423f,
                                            # 1 s) -> bl lp_hold_cmp: FS1..FS8 at Hold Time (long_press.s; test 177)
SNAP_PRESS_READS =(0x28dd81c6, 0x28dcc324)  # the Snapshot command's Press reads (cc, slot, 2) of its LED and its box label
SNAP_LABEL_TAIL = 0x28dcc342               # the main view label's b.w to the snapshot box painter (view, k, value - 3)
SNAP_ENTRIES = ((0x28dea140, bytes.fromhex('2de9f04f'), 'tc_parse_entry'),     # push.w {r4-r11, lr}
                (0x28df0904, bytes.fromhex('2de9f041'), 'tc_ser1_entry'),      # push.w {r4-r8, lr}
                (0x28df0d34, bytes.fromhex('2de9f04f'), 'tc_ser2_entry'),
                (0x28dd89cc, bytes.fromhex('2de9f04f'), 'tc_led_entry'))       # the LED refresh: held during a save's flip
BPM_STORE_CALLS = (0x28e258be, 0x28e25d62, 0x28e25ffa)   # the settings store write's callers (bl 0x28e25504)
STEP_NEXT_CUR = 0x28dd992a                  # Snapshot mode arrows: next's bl current (0x28de958c)
STEP_PREV_CUR = 0x28dd975a                  # previous's
STEP_SELECT = 0x28dd9776                    # their b.w select
PL_KNOB_CUR = 0x28dd5926                    # the preset list's snapshot knob (0x28dd5918): bl current snapshot
PL_KNOB_MAX = 0x28dd592e                    # cmp r0, #2 (no step up past the 4th)
PL_KNOB_SELECT = 0x28dd5940                 # bl select (manager, index)
SNAP_MODE_PAINT = 0x28dcc614                # the Snapshot mode box painter call (bl 0x28dcba40)
DM_EDIT_PAINT_LIT = (0x28d99a38, 0x28dc5939)   # DSP Usage Display: the Edit view top half's paint pointer
DM_BROWSER_PAINT_LIT = (0x28d99ab4, 0x28dc7f11)  # and the model browser's
DM_NAMES_X = 0x28d93722                     # the browser names' x: movs r3, #0x2c -> #0x3c (60), room for the costs
# Metronome (HXtra's patch_click.py on the base; m4/metronome_xl.s): sites from DSP_FEATURES_FEASIBILITY.md
MT_SLOT = (0x28ddba8a, '9df81020')          # the signal flow's slot category load: Volume/Pan's teal pictures
MT_SLOT_REBUILD = (0x28ddb646, '9df84030')  # and its whole-flow build's (block info at sp+0x34): the same
MT_LOOPER_TESTS = ((0x28dbe3de, '9df84830', 'metronome_cat_r3_48'),   # Bypass Assign redraw: footswitch knob scale
                   (0x28dbe6d0, '9df84830', 'metronome_cat_r3_48'),   # Bypass Assign redraw: MIDI In shown
                   (0x28dbed08, '9df82030', 'metronome_cat_r3_20'),   # knob refresh: MIDI In shown
                   (0x28dbf22a, '9df82030', 'metronome_cat_r3_20'),   # Bypass Assign turn: down
                   (0x28dbf2a4, '9df82030', 'metronome_cat_r3_20'),   # up
                   (0x28dbf2f4, '9df82030', 'metronome_cat_r3_20'),   # past the last footswitch
                   (0x28dd8ff6, '9df82830', 'metronome_cat_r3_28'),   # a footswitch press: its blocks' toggle
                   (0x28de5114, '9df83830', 'metronome_cat_r3_38'),   # controller assign: a MIDI CC allowed
                   (0x28de5fd4, '9df83420', 'metronome_cat_r2_34'),   # a block change: looper assignments dropped
                   (0x28dcd076, '9df82830', 'metronome_cat_r3_28'))   # XL only: the main view's looper test
MT_ASSIGN_CALL = (0x28de06c0, 0x28e1548c)   # the footswitch assign's bl BLOCK_CATEGORY
MT_BOX_CALLS = (0x28dcc14a, 0x28dcc1e8)     # the box fill's two block category reads (bl 0x28e15514): the picture and
                                            # text colour tables by block category, with no Unknown (0x19) entry
MT_LED = (0x28dbaf14, '04381228')           # the LED colour lookup's entry: subs r0, #4; cmp r0, #0x12
MT_CATEGORIES, MT_RECORD = 0x28e2e5a8, 0x19  # block categories (0x2c-byte records); Unknown 0x19 becomes Metronome
MT_UNKNOWN_MD5 = 'f8b311cebbc15715aa94d12677406ba0'   # the stock Unknown record (44 bytes), checked by its MD5, not copied
NAME_SETPOS = (0x28dca078, 0x28dca0be)      # the name update for an edited preset: its setPos of the name (y 197)
DIRTY_SETPOS = 0x28dca09c                   # and of the edited marker after it
LAYOUT_IMG_POS = (0x28dca40c, 0x28dca48e)   # the stock layout 0x28dca3c8's box setPos (x from its tables, y kept)
LAYOUT_TEXT_POS = (0x28dca428, 0x28dca43a, 0x28dca4aa, 0x28dca4bc)   # and its box texts' (lines 1, 2)
NAME_FIT_CALLS = (0x28dcac5e, 0x28dca03c)   # both name updates: the name cut to fit (font 5, 320 px) -> tc_fit
# (test 100 narrowed the Preset command box's lines, 0x28dcb738 / 0x28dcb914: its name then took 2 lines below the number
# and the 2nd fell off the 62 px box; undone, those boxes need their own layout)
LINE1_TEXT_CALLS = (0x28dcbf68, 0x28dcbb8c,    # (2 lines) box fill / snapshot painter: setText of a box's first line
                    0x28dcc0e0, 0x28dcbd8c) # (1 line: "Autofilter") the same two's single-line case -> tc_line1_text # box fill / snapshot painter: setText of a box's first line -> tc_line1_text
EDIT_NAME_FIT = 0x28dc50d6                 # the Edit view's preset name fit (font 3, 250 px less the marker) -> dm_name_fit
PR_LINE2_FIT = 0x28dcb89c                  # a Preset command box's second name line fit (stock width) -> tc_pr_line2_fit
VIEW_KEY = 0x28d98ac6                      # the VIEW release's bl 0x28e2ae00, before its view request -> tc_view_key (box_chain.s)
VIEW_UI = 0x28d97136                       # the UI task's VIEW request, current view read (ldr r3, =0x28128558; ldrb r7, [r3]) -> tc_view_ui
CC69_RANGE =0x28d9e390                     # cmp r1, #3 (values 0..3): -> #7
CC69_VALUE = 0x28d9e4e6                     # the value path's bl 0x28d98c34 (the manager)
CC69_SELECT = 0x28d9e3d0                    # b.w select
CC69_TEXT = 0x28dd55f4                      # the preset list's CC69:00n set_text
PRESET_KEY_SITES = ((0x28df820a, 0x28df0d34, 'pk_serialize'),   # the preset file: its map, then bank B's key
                    (0x28df8222, 0x28df0c1c, 'pk_toc'),         # the TOC's 2nd write, then the map's count with it
                    (0x28df157c, 0x28df59e0, 'pk_section'))     # the load's section 10 read, then the key found
EVENT_HANDLER = 0x28dd9c08                  # the footswitch event handler: push.w {r4-r9, lr}
EVENT_HANDLER_STOCK = bytes.fromhex('2de9f043')
FS_TEXT_ITOA = (0x28dbe73e, 0x28dbed7a, 0x28d926fc)   # Bypass Assign MIDI In (redraw, refresh), Controller Assign CC#: bl itoa
FS_TEXT_LABEL = ((0x28dbe74e, 'lp_label_redraw'), (0x28dbed8a, 'lp_label_refresh'))   # MIDI In knob label: bl 0x28dc9510
MIDI_IN_FIRST = 0x28dbf358                  # Bypass Assign MIDI In, first step up from Off: movs r2, #4
# Controller Assign, a controller chosen (0x28d92f78): its first CC, 4 for MIDI CC (kind 0xb), as Bypass Assign's: 20
# (FS9) instead (user, 2026-12-03). The assignment's (lsl.w r2, lr, #2 before bl 0x28de4a2c: a bl to lp_ctrl_first, the
# kind in r1; lr free, the next bl sets it) and the knob's (+0x44: sub.w r2, r3, #0xb; clz; ...; lsls r2, #2, rewritten)
CTRL_FIRST_CALL = 0x28d92f88
CTRL_FIRST_KNOB = 0x28d92f9a
CTRL_FIRST_KNOB_STOCK = bytes.fromhex('b2fa82f2033e52099200')   # clz r2, r2; subs r6, #3; lsrs r2, #5; lsls r2, #2
CTRL_FIRST_KNOB_NEW = struct.pack('<5H', 0x3e03, 0x2a00, 0xbf0c, 0x2214, 0x2200)  # subs r6, #3; cmp r2, #0; ite eq;
                                                                                 # moveq r2, #20; movne r2, #0
FILL_FS_READS = ((0x28dcbed6, 0x28de0528, 'tc_fs_cmd'), (0x28dcbfea, 0x28de0528, 'tc_fs_cmd'),
                 (0x28dcc08a, 0x28de04e4, 'tc_fs_colour'))    # the box fill's reads of box k's footswitch
WRAP_FILL = 0x28dcbf1e                      # the box fill's line width choice (12 bytes)
WRAP_PAINTER = 0x28dcbb3a                   # the snapshot box painter's (18 bytes)         # movne.w / moveq.w fp, #width (Long / Medium boxes)
WRAP = BOX_W                                # the whole 78 px box (tc_wrap; 72 cut "Crunch")


def _bands(n, new, margin):
    cut = n - new
    a, b = (cut + 1) // 2, cut // 2
    return [i for i in range(n) if not (margin <= i < margin + a or n - margin - b <= i < n - margin)]


def narrow(pixels, w, h, nw=BOX_W, nh=BOX_H, margin=10, vmargin=6):
    """A box image nw x nh: bands of columns and of rows cut out near its edges, so its corners and its centre stay."""
    cols = _bands(w, nw, margin)
    rows = _bands(h, nh, vmargin)               # a column is stored bottom-up: row index from the bottom
    out = bytearray()
    for x in cols:
        col = pixels[x * 2 * h:(x + 1) * 2 * h]
        out += b''.join(col[2 * r:2 * r + 2] for r in rows)
    return bytes(out)


WHITE_BOX = b'Play_Gray'                   # the white snapshot's box (stock fill 0xb4b6b4, grey: user 2026-12-05, test 301)
WHITE_FROM = 0xb4                          # its fill's level, made 0xff: every pixel scaled (its edges' blend kept)


def whiten(pixels):
    """RGB565 (blue high) pixels scaled so the grey fill comes out white."""
    import camera
    v = struct.unpack(f'<{len(pixels) // 2}H', pixels)
    out = [camera.pack(*(min(255, c * 255 // WHITE_FROM) for c in camera.unpack(p))) for p in v]
    return struct.pack(f'<{len(out)}H', *out)


def widen(pixels, w, h, nw=BOX_W, edge=4):
    """A box picture made wider: its column `edge` (straight, past the rounded corner) repeated on both sides."""
    left, right = (nw - w) // 2, nw - w - (nw - w) // 2
    col = lambda x: pixels[x * 2 * h:(x + 1) * 2 * h]
    return (pixels[:edge * 2 * h] + col(edge) * left + pixels[edge * 2 * h:(w - edge) * 2 * h] +
            col(w - edge - 1) * right + pixels[(w - edge) * 2 * h:])


# Wide box pictures with their label drawn in (SNAPSHOT, PRESET, BANK, the looper's DUB OUT/IN...): cutting columns out
# mangles the letters (user, 2026-11-28), so these take their short version (64 px, e.g. SNAP) widened instead.
TEXT_BOXES = (b'Play_SnapshotUp', b'Play_SnapshotDown', b'Play_PresetUp', b'Play_PresetDown', b'Play_BankUp',
              b'Play_BankDown')               # (the looper's short pictures are cut-off parts: those stay narrowed)


def grow(pixels, w, h, nh, edge=10):
    """A box picture made taller: a row near its foot and one near its top (straight, past the rounded corners and
    clear of the content) repeated."""
    extra = nh - h
    lo, hi = (extra + 1) // 2, extra // 2
    out = bytearray()
    for x in range(w):
        col = pixels[x * 2 * h:(x + 1) * 2 * h]
        rows = [col[2 * r:2 * r + 2] for r in range(h)]          # bottom-up
        out += b''.join(rows[:edge] + [rows[edge]] * lo + rows[edge:h - edge] + [rows[h - edge - 1]] * hi +
                        rows[h - edge:])
    return bytes(out)


E8_LIMIT = 0x800000 - 0x40000              # Entry 8 must stay under 8 MiB (test 136); menu_xl.py appends its icons after
BOX_UNIQUE = [0]                           # the narrow copies made (set by box_images): a copy's tall one is its ID + this


MC_CATS = {'Distortion': 2, 'Dynamics': 3, 'EQ': 4, 'Modulation': 5, 'Delay': 6, 'Reverb': 7, 'Pitch / Synth': 8,
           'Filter': 9, 'Wah': 10, 'Amp': 11, 'Preamp': 13, 'Volume / Pan': 16, 'Send / Return': 17, 'Looper': 18}
MC_BLIST_PTR, MC_BLIST_CNT = 0x28e44774, 0x28e448a4    # the model browser's 19 x 4 lists of 48-byte items (patch_amp.py)


def name_hash(name):
    """FNV-1a 32 of a model's name as the label update writes it (MODEL_NAME, 16-byte buffer: 15 characters at most);
    box_chain.s tc_model_code computes the same on the device."""
    h = 0x811c9dc5
    for b in name.encode('latin1')[:15]:
        h = ((h ^ b) * 0x01000193) & 0xffffffff
    return h


def model_codes(img):
    """(hash of the model's name, code) for each model the user gave a code in MODEL_CODES_CSV (category, folders,
    model, current code, new code): only numbers and the user's codes reach the firmware. Test 204: the block's
    [node + 0xc] is not the browser's preset_id (no code shown), so the name the box gets is matched, by its hash. A
    name twice with two codes: the first kept, said. No CSV (the release): MODEL_CODES_TXT, the pairs it gave, as
    numbers and codes only (written here from the CSV, published with the sources)."""
    import csv
    if not os.path.exists(MODEL_CODES_CSV):
        if not os.path.exists(MODEL_CODES_TXT):
            return []
        return [(int(h, 16), c) for h, c in (l.split(' ', 1) for l in open(MODEL_CODES_TXT).read().splitlines() if l)]
    out = model_codes_csv()
    with open(MODEL_CODES_TXT, 'w', newline='\n') as f:
        f.write(''.join(f'{h:08x} {c}\n' for h, c in out))
    return out


def model_codes_csv():
    import csv
    raw = open(MODEL_CODES_CSV, 'rb').read().decode('utf-8-sig')
    rows = list(csv.reader(raw.splitlines(), delimiter=';' if raw.count(';') > raw.count(',') else ','))
    out = {}
    for r in rows[1:]:
        if len(r) > 4 and r[0] in MC_CATS:
            code = r[4].strip() or r[3].split('/')[0].strip()   # an empty new code: the current one (the user, test 205:
            if not code:                                        # "vide = garder"; Play View always a short name)
                continue
            if len(code) > 7 or not code.isascii() or '"' in code:
                raise SystemExit(f'model_codes: {r[2]!r}: code {code!r} (7 ASCII characters at most)')
            h = name_hash(r[2])
            if h in out:                    # (an amp's name again in Preamp: its AMP kept, said only for a user's code)
                if out[h] != code and r[4].strip():
                    print(f'model codes: {r[2]!r} twice, {out[h]!r} kept ({code!r} dropped)')
                continue
            out[h] = code
    return sorted(out.items())


def model_codes_by_id(img):
    """(test 202, not used: the IDs did not match on the device) by the browser's preset_id."""
    import csv
    if not os.path.exists(MODEL_CODES_CSV):
        return []
    raw = open(MODEL_CODES_CSV, 'rb').read().decode('utf-8-sig')
    rows = list(csv.reader(raw.splitlines(), delimiter=';' if raw.count(';') > raw.count(',') else ','))
    want = {}
    for r in rows[1:]:
        if len(r) > 4 and r[4].strip() and r[0] in MC_CATS:
            code = r[4].strip()
            if len(code) > 7 or not code.isascii() or '"' in code:
                raise SystemExit(f'model_codes: {r[2]!r}: code {code!r} (7 ASCII characters at most)')
            want[(MC_CATS[r[0]], r[2])] = code
    out, found = [], set()
    for (cat, name), code in want.items():
        for sub in range(4):
            idx = 4 * cat + sub
            lp, lc = (struct.unpack('<I', img.read(a + 4 * idx, 4))[0] for a in (MC_BLIST_PTR, MC_BLIST_CNT))
            if not lp or not lc:
                continue
            raw = img.read(lp, 48 * lc)
            for k in range(lc):
                item = raw[48 * k: 48 * (k + 1)]
                _, _, c_idx, pid = struct.unpack_from('<IIiH', item, 0)
                if c_idx == -1 and item[14:40].split(b'\0')[0].decode('latin1') == name and pid not in found:
                    found.add(pid)
                    out.append((pid, code))
    return sorted(out)


def box_images(img):
    """Entries 7 and 8 with a narrow copy of the wide box images, and the (stock ID, copy ID) pairs; then the same
    copies at BOX_H_TALL, in the same order (a copy's tall one: its ID + BOX_UNIQUE). A Long (121 px) picture and its
    Medium / plain (102 px) form narrow to the same 78 px box: one copy for both, from the narrower (test 136: two full
    sets took Entry 8 past 8 MiB, the pictures past it showed noise and the menus lagged)."""
    import image_store as ist
    e7, e8 = kp.get_entry_swapped(img.l6ia, 7), kp.get_entry_swapped(img.l6ia, 8)
    count = struct.unpack_from('<I', e7, 0x18)[0]
    n8 = struct.unpack_from('<I', e8, 8)[0]
    names = ist.names(e7)
    index = {n: i for i, n in enumerate(names)}
    wide = []
    for idx in range(min(count, len(names))):    # every Play_ box picture: the box code picks among them
        if not names[idx].startswith(b'Play_'):
            continue
        im = ist.image_at(e7, e8, idx)
        if im.height != 70 or im.width <= BOX_W or im.bpp != 16:
            continue
        wide.append(idx)
    key = lambda i: names[i].replace(b'Long', b'').replace(b'Medium', b'')
    rep = {}
    for idx in wide:                            # each group's narrowest picture
        k = key(idx)
        if k not in rep or ist.image_at(e7, e8, idx).width < ist.image_at(e7, e8, rep[k]).width:
            rep[k] = idx

    def source(idx):                            # (pixels, w, h) to narrow: a labelled box's short form widened
        im = ist.image_at(e7, e8, idx)
        if names[idx].startswith(TEXT_BOXES):
            for suffix in (b'Medium', b'Long'):
                if names[idx].endswith(suffix) and names[idx][:-len(suffix)] in index:
                    s = ist.image_at(e7, e8, index[names[idx][:-len(suffix)]])
                    if s.height == 70 and s.width <= BOX_W and s.bpp == 16:
                        return widen(bytes(e8[s.offset:s.offset + s.length]), s.width, s.height), BOX_W, s.height
        return bytes(e8[im.offset:im.offset + im.length]), im.width, im.height

    reps = sorted(set(rep.values()))
    copy = {r: count + n for n, r in enumerate(reps)}
    items, tall, recs, tall_recs = [], [], [], []
    for n, r in enumerate(reps):
        px, w, h = source(r)
        if names[r].startswith(WHITE_BOX):
            px = whiten(px)
        items.append(narrow(px, w, h))
        tall.append(grow(narrow(px, w, h, nh=h), BOX_W, h, BOX_H_TALL))
        rec = bytes(e7[ist.record_at(e7, r):ist.record_at(e7, r) + ist.RECORD])
        for out, item, hh in ((recs, n8 + n, BOX_H), (tall_recs, n8 + len(reps) + n, BOX_H_TALL)):
            b = bytearray(rec)
            for word, value in ((2, item), (3, item), (5, hh), (6, BOX_W), (9, item)):
                struct.pack_into('<I', b, 4 * word, value)
            out.append(bytes(b))
    BOX_UNIQUE[0] = len(reps)
    pairs = [(idx, copy[rep[key(idx)]]) for idx in wide]
    return ist.append_records(e7, recs + tall_recs), ist.append_items(e8, items + tall), pairs

PROBE = '--probe' in sys.argv              # the long-press diagnostic in the preset name's place
TIME_PROBE = '--timeprobe' in sys.argv      # timings in the preset name's place (probe.s, test 145)
LENS_FILL = '--lensfill' in sys.argv        # the snapshot cameras' lens a disc, the digit cut out in the fill (test 213)
LBL_PROBE = '--lblprobe' in sys.argv        # the Play View label diagnostic in the preset name's place (test 201)
CC_PROBE = '--ccprobe' in sys.argv          # the Command Center commands in the preset name's place (test 127)
HB_MEAS = '--hb-meas' in sys.argv           # (measure, test 294: frame period and paint time in a hold, in the name)
HB_DIAG = '--hb-diag' in sys.argv          # (diagnostic, test 267: the marked widgets at FS4's left edge, as the tempo)
KEY_PROBE = '--keyprobe' in sys.argv      # every preset save writes a tiny key 0x64 only (the file's tolerance)


def sel_pairs(e7):
    """(Block_XSel, Block_X) and (Block_XSelOff, Block_XOff) image IDs: the Edit view's selected block pictures."""
    import image_store as ist
    nm = [n.decode() for n in ist.names(e7)]
    idx = {n: i for i, n in enumerate(nm)}
    out = []
    for i, n in enumerate(nm):
        if n.startswith('Block_'):
            plain = n[:-6] + 'Off' if n.endswith('SelOff') else n[:-3] if n.endswith('Sel') else None
            if plain in idx:
                out.append((i, idx[plain]))
    return out


SEL_PAIRS = []                              # set by main from the stock Entry 7, before assembling
CAM_BASE = [0]                              # the first camera picture's ID (camera.py), set by main
SNAP58 = []                                 # (stock Play_Snapshot1..4 ID, its 5..8 copy ID), set by main
SNAP58F = []                                # the same, full-size copies for the other footswitch modes
SNAP58T = []                                # the same, narrow at the full height (the grid with the chain row off)
ICON58 = []                                 # (stock Icon_Snapshot1..4 ID, its 5..8 copy ID), set by main
SCAM = [[], [], 0, []]                      # the snapshot cameras (snap_cam.s): (box picture, camera) pairs, inks, first ID, digits
SETIMG_VENEER_LIT = 0x28e2ade4              # setImage's veneer (ldr.w pc, [pc]): its ROM target literal
SETIMG_ROM = [0x10000001]                   # that target, read by main
BLOCK_NONE = [103]                          # the Block_None picture's ID, read by main
MT_ON = [False]                             # the base has HXtra's Metronome model (preset ID 181)
MT_ICONS = [0, 0]                           # Icon_Tempo and its dimmed copy


def unlined(pixels, w, h):
    """A bypassed block picture without its bypass line: in the middle rows, a pixel that differs from the one 4 rows
    above (the fill, or the border there too) takes that one's colour."""
    px = list(struct.unpack(f'<{w * h}H', pixels))
    at = lambda x, y: x * h + (h - 1 - y)      # y from the top
    if h >= 16:
        for y in range(h // 2 - 2, h // 2 + 2):
            for x in range(w):
                above = px[at(x, y - 5)]
                if px[at(x, y)] != above:
                    px[at(x, y)] = above
    return struct.pack(f'<{w * h}H', *px)


def thumb_pairs(e7, e8):
    """(Edit view block picture ID, its 13 px thumb ID): Block_X / XSel / XMove -> Block_XThumb, their Off forms ->
    Block_XThumbOff (or the plain thumb); and the chain row's fixed pictures and line colour."""
    import image_store as ist
    nm = [n.decode() for n in ist.names(e7)]
    idx = {n: i for i, n in enumerate(nm)}
    pairs = []
    for i, n in enumerate(nm):
        if not n.startswith('Block_') or 'Thumb' in n:
            continue
        base, off = n[6:], False
        for suf in ('SelOff', 'MoveOff', 'Sel', 'Move', 'Off'):
            if base.endswith(suf):
                base, off = base[:-len(suf)], suf.endswith('Off')
                break
        t = idx.get(f'Block_{base}ThumbOff' if off else f'Block_{base}Thumb', idx.get(f'Block_{base}Thumb'))
        if t is not None:
            pairs.append((i, t))
    im = ist.image_at(e7, e8, idx['Path_SplitThumb'])
    px = struct.unpack(f'<{im.width * im.height}H', bytes(e8[im.offset:im.offset + im.length]))
    p = max(px, key=lambda v: (v & 31) + ((v >> 5) & 63) // 2 + (v >> 11))
    rgb = ((p & 31) * 255 // 31) << 16 | (((p >> 5) & 63) * 255 // 63) << 8 | (p >> 11) * 255 // 31
    # bigger than the Stomp's: thumbs and dots x 17/13, brackets 4 x 18 (the rows' pitch)
    big = {}
    for t in sorted({t for _, t in pairs} | {idx['Block_InputOutputThumb']}):
        w, h = ist.image_at(e7, e8, t).width, ist.image_at(e7, e8, t).height
        big[t] = ((w * 17 + 6) // 13, (h * 17 + 6) // 13)
    for t in (idx['Path_SplitThumb'], idx['Path_MixerThumb']):
        big[t] = (4, 18)
    count = struct.unpack_from('<I', e7, 0x18)[0]
    n8 = struct.unpack_from('<I', e8, 8)[0]
    items, recs, new = [], [], {}
    for t, (nw, nh) in big.items():
        im = ist.image_at(e7, e8, t)
        items.append(ist.resized(bytes(e8[im.offset:im.offset + im.length]), im.width, im.height, nw, nh))
        rec = bytearray(e7[ist.record_at(e7, t):ist.record_at(e7, t) + ist.RECORD])
        item = n8 + len(items) - 1
        for word, value in ((2, item), (3, item), (5, nh), (6, nw), (9, item)):
            struct.pack_into('<I', rec, 4 * word, value)
        recs.append(bytes(rec))
        new[t] = count + len(recs) - 1
    e7, e8 = ist.append_records(e7, recs), ist.append_items(e8, items)
    return e7, e8, [(a, new[t]) for a, t in pairs], {'CH_IO_ID': new[idx['Block_InputOutputThumb']],
            'CH_SPLIT_ID': new[idx['Path_SplitThumb']], 'CH_MERGE_ID': new[idx['Path_MixerThumb']], 'CH_LINE_RGB': rgb}


THUMBS = [[], {'CH_IO_ID': 551, 'CH_SPLIT_ID': 494, 'CH_MERGE_ID': 168, 'CH_LINE_RGB': 0x9c9c9c,
               'SNAP_NEXT_ID': 335, 'SNAP_PREV_ID': 291}]   # set by main
ARROWS = (('SNAP_NEXT_ID', 'Play_SnapshotUpMedium'), ('SNAP_PREV_ID', 'Play_SnapshotDownMedium'))  # FS7/FS8 Next/Prev

CHAIN_ICON = 18                             # the chain row's block pictures (the Edit view's are 24)


def chain_images(e7, e8):
    """Entries 7, 8 with a small copy (CHAIN_ICON px) of every 24 px block picture, the bypassed ones without their
    line, and the chain row's map: Block_X and Block_XSel -> small Block_X, Block_XOff and Block_XSelOff -> small
    line-free Block_XOff."""
    import image_store as ist
    nm = [n.decode() for n in ist.names(e7)]
    idx = {n: i for i, n in enumerate(nm)}
    count = struct.unpack_from('<I', e7, 0x18)[0]
    n8 = struct.unpack_from('<I', e8, 8)[0]
    items, recs, small = [], [], {}
    for i, n in enumerate(nm):
        if not n.startswith('Block_') or 'Sel' in n:
            continue
        im = ist.image_at(e7, e8, i)
        if im.bpp != 16 or (im.width, im.height) != (24, 24):
            continue
        px = bytes(e8[im.offset:im.offset + im.length])
        if n.endswith('Off'):
            px = unlined(px, im.width, im.height)
        items.append(ist.resized(px, im.width, im.height, CHAIN_ICON, CHAIN_ICON))
        rec = bytearray(e7[ist.record_at(e7, i):ist.record_at(e7, i) + ist.RECORD])
        item = n8 + len(items) - 1
        for word, value in ((2, item), (3, item), (5, CHAIN_ICON), (6, CHAIN_ICON), (9, item)):
            struct.pack_into('<I', rec, 4 * word, value)
        recs.append(bytes(rec))
        small[i] = count + len(recs) - 1
    pairs = []
    for i, n in enumerate(nm):
        if not n.startswith('Block_'):
            continue
        plain = n[:-6] + 'Off' if n.endswith('SelOff') else n[:-3] if n.endswith('Sel') else n
        if idx.get(plain) in small:
            pairs.append((i, small[idx[plain]]))
    return ist.append_records(e7, recs), ist.append_items(e8, items), pairs


def assemble(pairs):
    import tempfile
    sel = SEL_PAIRS or [(0xffff, 0xffff)]
    th = THUMBS[0] or [(0xffff, 0xffff)]
    s58 = SNAP58 or [(0xffff, 0xffff)]
    s58f = SNAP58F or [(0xffff, 0xffff)]
    s58t = SNAP58T or [(0xffff, 0xffff)]
    i58 = ICON58 or [(0xffff, 0xffff)]
    with tempfile.TemporaryDirectory() as d:
        with open(os.path.join(d, 'sel_map.inc'), 'w') as f:
            f.write(''.join(f'    .hword {a:#x}, {b:#x}\n' for a, b in sel))
        with open(os.path.join(d, 'box_map_n.inc'), 'w') as f:
            f.write(f'.equ BOX_MAP_N, {len(pairs)}\n.equ SEL_MAP_N, {len(sel)}\n.equ CAM_BASE, {CAM_BASE[0]}\n.equ SNAP58_N, {len(s58)}\n.equ BOX_TALL_OFF, {BOX_UNIQUE[0] or len(set(b for _, b in pairs))}\n.equ SNAP58F_N, {len(s58f)}\n.equ SNAP58T_N, {len(s58t)}\n.equ ICON58_N, {len(i58)}\n.equ BLOCK_NONE, {BLOCK_NONE[0]:#x}\n.equ THUMB_MAP_N, {len(th)}\n' + ''.join(f'.equ {k}, {v:#x}\n' for k, v in THUMBS[1].items()) + f'.equ SET_IMAGE_ROM, {SETIMG_ROM[0]:#x}\n' + ('.equ LP_PROBE, 1\n' if PROBE else '') + ('.equ CC_PROBE, 1\n' if CC_PROBE else '') + ('.equ LBL_PROBE, 1\n' if LBL_PROBE else '') + ('.equ LENS_FILL, 1\n' if LENS_FILL else '') + ('.equ TIME_PROBE, 1\n' if TIME_PROBE else '') +('.equ KEY_PROBE, 1\n' if KEY_PROBE else '') + ('.equ HB_DIAG, 1\n' if HB_DIAG else '') + ('.equ HB_MEAS, 1\n' if HB_MEAS else ''))
        with open(os.path.join(d, 'bar_rgb.inc'), 'w') as f:
            from camera import bar_colours
            f.write(''.join(f'    .word {c:#08x}\n' for c in bar_colours()))
        with open(os.path.join(d, 'tile_ink.inc'), 'w') as f:
            from camera import tile_inks
            f.write(''.join(f'    .word {c:#08x}\n' for c in tile_inks()))
        with open(os.path.join(d, 'model_codes.inc'), 'w') as f:
            f.write(f'.equ MCODES_N, {len(MCODES)}\n' + ''.join(
                f'    .word {i:#x}\n    .ascii "{c}"\n    .space {8 - len(c)}\n' for i, c in MCODES))
        with open(os.path.join(d, 'cat_rgb.inc'), 'w') as f:
            f.write(''.join(f'    .word {c:#08x}\n' for c in CAT_RGB))
        with open(os.path.join(d, 'thumb_map.inc'), 'w') as f:
            f.write(''.join(f'    .hword {a:#x}, {b:#x}\n' for a, b in th))
        with open(os.path.join(d, 'icon58_map.inc'), 'w') as f:
            f.write(''.join(f'    .hword {a:#x}, {b:#x}\n' for a, b in i58))
        sc = SCAM[0] or [(0xffff, 0xffff)]
        with open(os.path.join(d, 'scam_map.inc'), 'w') as f:
            f.write(f'.equ SCAM_MAP_N, {len(sc)}\n.equ SCAM_BASE, {SCAM[2]}\n.equ SCAM_NCAM, {len(SCAM[1]) or 1}\n'
                    + ''.join(f'    .hword {a:#x}, {b:#x}\n' for a, b in sc))
        with open(os.path.join(d, 'scam_ink.inc'), 'w') as f:
            f.write(''.join(f'    .word {c:#08x}\n' for c in SCAM[1] or [0xffffff]))
        with open(os.path.join(d, 'scam_dig.inc'), 'w') as f:
            f.write(''.join(f'    .word {c:#08x}\n' for c in SCAM[3] or [0x1ffffff]))
        with open(os.path.join(d, 'snap58f_map.inc'), 'w') as f:
            f.write(''.join(f'    .hword {a:#x}, {b:#x}\n' for a, b in s58f))
        with open(os.path.join(d, 'snap58t_map.inc'), 'w') as f:
            f.write(''.join(f'    .hword {a:#x}, {b:#x}\n' for a, b in s58t))
        with open(os.path.join(d, 'snap58_map.inc'), 'w') as f:
            f.write(''.join(f'    .hword {a:#x}, {b:#x}\n' for a, b in s58))
        with open(os.path.join(d, 'box_map.inc'), 'w') as f:
            f.write(''.join(f'    .hword {a:#x}, {b:#x}\n' for a, b in pairs))
        return m4asm.assemble_module(MODULE, include=(d,))


def main(stock, out):
    img = Image(stock)
    if img.base != XL_BASE:
        raise SystemExit(f'{stock}: not the HX Stomp XL 3.80.0')
    e0 = bytearray(img.e0)
    from boxids import set_image_sites
    e7, e8, pairs = box_images(img)
    e7, e8, th_pairs, th_consts = thumb_pairs(e7, e8)   # the chain row: the Stomp Home's thumbs, at 17 px
    import image_store as ist
    names = [n.decode() for n in ist.names(e7)]
    THUMBS[:] = [th_pairs, dict(th_consts, **{k: names.index(n) for k, n in ARROWS})]
    print(f'chain row: {len(THUMBS[0])} block pictures to 17 px thumbs, line {THUMBS[1]["CH_LINE_RGB"]:#08x}')
    from camera import camera_images, COLOURS
    ear_ids = [struct.unpack('<I', img.read(EAR_BOX_TABLE + 8 * c, 4))[0] for c in range(EAR_CATS)]
    e7, e8, CAM_BASE[0] = camera_images(e7, e8, ear_ids, lens_fill=LENS_FILL)
    from camera import cat_colours
    CAT_RGB[:] = cat_colours(e7, e8, ear_ids)
    print('category colours (luma):', ' '.join(f'{i}:{c:06x}({(77 * (c >> 16) + 150 * (c >> 8 & 255) + 29 * (c & 255)) >> 8})' for i, c in enumerate(CAT_RGB)))
    print(f'snapshot badge: {len(COLOURS)} colours x 8 digits, tag pictures from ID {CAM_BASE[0]}')
    MCODES[:] = model_codes(img)
    print(f'model codes: {len(MCODES)} model IDs with a code ({(MODEL_CODES_CSV if os.path.exists(MODEL_CODES_CSV) else MODEL_CODES_TXT) if MCODES else "no table"})')
    from camera import snap58_images
    e7, e8, s58 = snap58_images(e7, e8, narrow)
    SNAP58[:] = s58
    e7, e8, SNAP58F[:] = snap58_images(e7, e8, None)
    e7, e8, SNAP58T[:] = snap58_images(e7, e8, lambda p, w, h: grow(narrow(p, w, h, nh=h), BOX_W, h, BOX_H_TALL), BOX_H_TALL)
    import image_store as ist
    BLOCK_NONE[0] = [n.decode() for n in ist.names(e7)].index('Block_None')
    MT_ON[0] = b'HD2_ClickMetronomeMono' in kp.get_entry_swapped(img.l6ia, 3)
    if MT_ON[0]:                            # Icon_Tempo, and a dimmed copy for the off state (HXtra: 0.39)
        nm = [n.decode() for n in ist.names(e7)]
        it = nm.index('Icon_Tempo')
        im = ist.image_at(e7, e8, it)
        n8 = struct.unpack_from('<I', e8, 8)[0]
        cnt = struct.unpack_from('<I', e7, 0x18)[0]
        rec = bytearray(e7[ist.record_at(e7, it):ist.record_at(e7, it) + ist.RECORD])
        for word in (2, 3, 9):
            struct.pack_into('<I', rec, 4 * word, n8)
        e8 = ist.append_items(e8, [ist.scaled(bytes(e8[im.offset:im.offset + im.length]), 0.39)])
        e7 = ist.append_records(e7, [bytes(rec)])
        MT_ICONS[:] = [it, cnt]
    from camera import icon58_images
    e7, e8, ICON58[:] = icon58_images(e7, e8)
    from camera import box_cameras            # after every box picture is made (the 5..8 copies too)
    e7, e8, SCAM[2], SCAM[0], SCAM[1], SCAM[3] = box_cameras(e7, e8, lens_fill=LENS_FILL)
    if SCAM[0] and max(max(p) for p in SCAM[0]) > 0xffff:
        raise SystemExit('snapshot cameras: a picture ID past a halfword')
    print(f'snapshot cameras: {len(SCAM[1])} pictures for {len(SCAM[0])} box pictures, from ID {SCAM[2]}')
    SETIMG_ROM[0] = struct.unpack('<I', img.read(SETIMG_VENEER_LIT, 4))[0]
    if img.read(SETIMG_VENEER_LIT - 4, 4) != bytes.fromhex('5ff800f0'):
        raise SystemExit('setImage veneer: not ldr.w pc, [pc]')
    print(f'snapshot icons 5..8: {len(ICON58)} pictures, setImage ROM {SETIMG_ROM[0]:#x}')
    print(f'snapshot boxes 5..8: {len(s58)} pictures')

    def put(va, data, stock_bytes):
        o = img.foff(va, len(stock_bytes))
        if bytes(e0[o:o + len(stock_bytes)]) != stock_bytes:
            raise SystemExit(f'{va:#x}: not the stock bytes')
        e0[o:o + len(data)] = data

    hdr, poff, slen, dst, nxt = img.segs[6]
    if len(e0) - nxt > 3 or any(e0[nxt:]):
        raise SystemExit('Entry 0: the code segment is not the last one')
    at = (dst + slen + 3) & ~3
    code, sym = assemble(pairs)
    addr = {k: at + v for k, v in sym.items()}
    for a, kind in set_image_sites(img):
        put(a, branch(a, addr['tc_setimage'], kind == 'bl'), branch(a, 0x28e2ade0, kind == 'bl'))
    pos_sites = set_image_sites(img, TEXT_POS)
    for a, kind in pos_sites:
        put(a, branch(a, addr['tc_textpos'], kind == 'bl'), branch(a, TEXT_POS, kind == 'bl'))
    print(f'chain row: {len(pos_sites)} box text setPos sites')
    put(LABEL_TAIL, branch(LABEL_TAIL, addr['tc_layout'], True), branch(LABEL_TAIL, LABEL_TAIL_STOCK, True))
    for a, target, handler in FILL_FS_READS:
        put(a, branch(a, addr[handler], True), branch(a, target, True))
    # the line width (px) of the box fill and the snapshot painter: 72 for the grid's 78 px boxes, stock in other modes
    # (tc_wrap): cmp r3,#1; ite ne; movne.w fp,#0x75; moveq.w fp,#0x62 -> bl tc_wrap; mov fp,r0; nop; nop.w
    a = WRAP_FILL
    put(a, branch(a, addr['tc_wrap'], True) + bytes.fromhex('8346 00bf afF30080'.replace(' ', '')),
        bytes.fromhex('012b14bf4ff0750b4ff0620b'))
    # cmp r3,#1; mov.w r2,#8; add r0,sp,#0x28; ite ne; movne.w sb,#0x75; moveq.w sb,#0x62 ->
    # bl tc_wrap; mov sb,r0; mov.w r2,#8; add r0,sp,#0x28; nop; nop.w
    a = WRAP_PAINTER
    put(a, branch(a, addr['tc_wrap'], True) + bytes.fromhex('8146 4ff00802 0aa8 00bf aff30080'.replace(' ', '')),
        bytes.fromhex('012b4ff008020aa814bf4ff075094ff06209'))
    # eight snapshots (m4/snaps.s): the Command Center Snapshot command's Press / Release up to 10 (SNAP 5..8)
    for a in SNAP_RANGE_MAX:
        put(a, bytes([10]), bytes([6]))
    put(SNAP_TEXT_LIT, struct.pack('<I', addr['tc_snap_names']), struct.pack('<I', 0x28e40b78))
    put(SNAP_ACTION_SELECT, branch(SNAP_ACTION_SELECT, addr['tc_snap_goto'], False), branch(SNAP_ACTION_SELECT, 0x28de8dcc, False))
    put(SNAP_LABEL_TAIL, branch(SNAP_LABEL_TAIL, addr['tc_snap_paint'], False), branch(SNAP_LABEL_TAIL, 0x28dcba40, False))
    put(SETIMG_VENEER_LIT, struct.pack('<I', addr['tc_setimage_any'] | 1), struct.pack('<I', SETIMG_ROM[0]))
    for a, target, handler in SNAP_PAINTER_READS:     # a box of the bank not live shows its own record
        put(a, branch(a, addr[handler], True), branch(a, target, True))
    for site, prologue, handler in SNAP_ENTRIES:
        put(site, branch(site, addr[handler], False), prologue)
    # the Command Center snapshot LED (0x28dd8194): current as 0..7, colours from the bank they live in
    put(SNAP_LED_CUR, branch(SNAP_LED_CUR, addr['tc_cur_abs'], True), branch(SNAP_LED_CUR, 0x28de958c, True))
    for a in SNAP_LED_COLOUR:
        put(a, branch(a, addr['tc_colour_abs'], True), branch(a, 0x28de8dbc, True))
    # a Snapshot command calling two snapshots (Press and Release): its LED and box show the current one when it is the
    # Release one (box_ear.s tc_snap_press, user 2026-12-02)
    put(LED_TICK, branch(LED_TICK, addr['tc_tick'], True), branch(LED_TICK, 0x28e2aee0, True))   # flash.s
    # the Stomp DXL settings kept (m4/vs_guard.s, test 300): the Global Settings received from the computer (an HX Edit
    # preset import reset them all), and the menu's reset of the Global Settings left to reset them
    # MIDI out, the snapshot change's CC 69 (0x28d982f0's case, value from [r5,#4]): snapshots 5..8 send 4..7 (snaps.s
    # tc_cc69_out, test 301): `ldrb r2,[r5,#4]; ldrb r3,[r3]` -> bl
    put(0x28d98470, branch(0x28d98470, addr['tc_cc69_out'], True), bytes.fromhex('2a791b78'))
    for site, stock_fn, handler in ((0x28e2238a, 0x28df00dc, 'vg_usb'), (0x28dd4db6, 0x28e26754, 'vg_menu_reset')):
        put(site, branch(site, addr[handler], True), branch(site, stock_fn, True))   # (not `stock`: main's base file)
    put(HOLD_CMP[0], branch(HOLD_CMP[0], addr['lp_hold_cmp'], True), bytes.fromhex(HOLD_CMP[1]))
    put(LABEL_BLK[0], branch(LABEL_BLK[0], addr['tc_label_blk'], True), bytes.fromhex(LABEL_BLK[1]))
    if '--no-mname' not in sys.argv:        # (diagnostic, test 203: without the Play View model-name patch)
        put(MODEL_NAME_BLK[0], branch(MODEL_NAME_BLK[0], addr['tc_model_name'], True), bytes.fromhex(MODEL_NAME_BLK[1]))
    put(NODE_NAME_BLK, branch(NODE_NAME_BLK, addr['tc_node_name'], True), branch(NODE_NAME_BLK, 0x28dadcec, True))
    for a in SNAP_PRESS_READS:
        put(a, branch(a, addr['tc_snap_press'], True), branch(a, 0x28dec71c, True))
    for a in BPM_STORE_CALLS:               # BPM display: a tempo setting written -> a repaint
        put(a, branch(a, addr['tc_bpm_written'], True), branch(a, 0x28e25504, True))
    put(STEP_NEXT_CUR, branch(STEP_NEXT_CUR, addr['tc_step_next_cur'], True), branch(STEP_NEXT_CUR, 0x28de958c, True))
    put(STEP_PREV_CUR, branch(STEP_PREV_CUR, addr['tc_step_prev_cur'], True), branch(STEP_PREV_CUR, 0x28de958c, True))
    put(STEP_SELECT, branch(STEP_SELECT, addr['tc_step_select'], False), branch(STEP_SELECT, 0x28de8dcc, False))
    # the preset list's snapshot knob: current 0..7, stops at 8 (cmp r0,#2 -> #6 before +1), select across banks
    put(PL_KNOB_CUR, branch(PL_KNOB_CUR, addr['tc_cur_abs'], True), branch(PL_KNOB_CUR, 0x28de958c, True))
    put(PL_KNOB_MAX, bytes([6, 0x28]), bytes([2, 0x28]))
    put(PL_KNOB_SELECT, branch(PL_KNOB_SELECT, addr['tc_snap_goto'], True), branch(PL_KNOB_SELECT, 0x28de8dcc, True))
    put(SNAP_MODE_PAINT, branch(SNAP_MODE_PAINT, addr['tc_snap_paint_live'], True), branch(SNAP_MODE_PAINT, 0x28dcba40, True))
    for (lit, stock_fn), handler in ((DM_EDIT_PAINT_LIT, 'dm_edit_paint'), (DM_BROWSER_PAINT_LIT, 'dm_browser_paint')):
        put(lit, struct.pack('<I', addr[handler] | 1), struct.pack('<I', stock_fn))
    put(DM_NAMES_X, bytes([0x3c, 0x23]), bytes([0x2c, 0x23]))
    print('DSP usage display: Edit view blocks and total, model browser costs')
    if MT_ON[0]:                            # the Metronome block is in the base (patch_click.py)
        put(MT_SLOT[0], branch(MT_SLOT[0], addr['metronome_slot'], True), bytes.fromhex(MT_SLOT[1]))
        put(MT_SLOT_REBUILD[0], branch(MT_SLOT_REBUILD[0], addr['metronome_slot_rebuild'], True),
            bytes.fromhex(MT_SLOT_REBUILD[1]))
        for a, stock_b, handler in MT_LOOPER_TESTS:
            put(a, branch(a, addr[handler], True), bytes.fromhex(stock_b))
        put(MT_ASSIGN_CALL[0], branch(MT_ASSIGN_CALL[0], addr['metronome_assign_cat'], True), branch(*MT_ASSIGN_CALL, True))
        put(MT_LED[0], branch(MT_LED[0], addr['metronome_led_colour'], False), bytes.fromhex(MT_LED[1]))
        for a in MT_BOX_CALLS:
            put(a, branch(a, addr['metronome_box_cat'], True), branch(a, 0x28e15514, True))
        rec = MT_CATEGORIES + 0x2c * MT_RECORD
        stock_rec = img.read(rec, 0x2c)
        if hashlib.md5(stock_rec).hexdigest() != MT_UNKNOWN_MD5:
            raise SystemExit(f'{rec:#x}: not the stock Unknown block category')
        put(rec, b'Metronome'.ljust(0x11, b'\0') + b'Metronome'.ljust(0xb, b'\0') +
            struct.pack('<4I', 0x3cceb5, 0x21665d, MT_ICONS[0], MT_ICONS[1]), stock_rec)
        print(f'metronome: teal block, plain effect at {len(MT_LOOPER_TESTS)} looper tests, category Metronome')
    for a in NAME_SETPOS:                   # the smaller name keeps its place (grid mode)
        put(a, branch(a, addr['tc_textpos'], True), branch(a, TEXT_POS, True))
    put(DIRTY_SETPOS, branch(DIRTY_SETPOS, addr['tc_dirty_pos'], True), branch(DIRTY_SETPOS, 0x28e2ae50, True))
    for a in LAYOUT_IMG_POS:                # the stock layout leaves the grid's boxes where they are
        put(a, branch(a, addr['tc_keep_img_pos'], True), branch(a, 0x28e2ae50, True))
    for a in LAYOUT_TEXT_POS:
        put(a, branch(a, addr['tc_keep_text_pos'], True), branch(a, TEXT_POS, True))
    put(EDIT_NAME_FIT, branch(EDIT_NAME_FIT, addr['dm_name_fit'], True), branch(EDIT_NAME_FIT, 0x28d99534, True))
    put(PR_LINE2_FIT, branch(PR_LINE2_FIT, addr['tc_pr_line2_fit'], True), branch(PR_LINE2_FIT, 0x28d99534, True))
    put(VIEW_KEY, branch(VIEW_KEY, addr['tc_view_key'], True), branch(VIEW_KEY, 0x28e2ae00, True))
    put(VIEW_UI, branch(VIEW_UI, addr['tc_view_ui'], True), bytes.fromhex('114b1f78'))
    for a in LINE1_TEXT_CALLS:              # a word cut in a box's first line ends with a dot (grid mode)
        put(a, branch(a, addr['tc_line1_text'], True), branch(a, 0x28e2adc8, True))
    for a in NAME_FIT_CALLS:                # the name fitted in its smaller font (grid mode)
        put(a, branch(a, addr['tc_fit'], True), branch(a, 0x28d99534, True))
    put(CC69_RANGE, bytes([7, 0x29]), bytes([3, 0x29]))      # MIDI CC 69: values 0..7 = snapshots 1..8
    put(CC69_VALUE, branch(CC69_VALUE, addr['tc_cc69_value'], True), branch(CC69_VALUE, 0x28d98c34, True))
    put(CC69_SELECT, branch(CC69_SELECT, addr['tc_cc69_select'], False), branch(CC69_SELECT, 0x28de8dcc, False))
    put(CC69_TEXT, branch(CC69_TEXT, addr['tc_cc69_text'], True), branch(CC69_TEXT, 0x28e2adc8, True))
    for a, target, handler in PRESET_KEY_SITES:
        put(a, branch(a, addr[handler], True), branch(a, target, True))
    print('snapshots: Command Center values 1..8, bank B saved in the preset (key 0x64), LEDs for 5..8')
    pop = pinned('sites', 'paint_pop', lambda: (lambda i: [i.mnemonic, i.op_str])(next(md.disasm(img.read(PAINT_POP, 4),
                                                                                                    PAINT_POP))))
    if tuple(pop) != ('pop.w', '{r3, r4, r5, r6, r7, r8, sb, sl, fp, lr}'):
        raise SystemExit(f'paint: {pop[0]} {pop[1]} at {PAINT_POP:#x}')
    put(PAINT_POP, branch(PAINT_POP, addr['tc_paint'], True), img.read(PAINT_POP, 4))
    put(PAINT_LOCK, branch(PAINT_LOCK, addr['tc_paint_pre'], True), branch(PAINT_LOCK, 0x28e2ad40, True))
    # long press: the footswitch event handler's entry, and Bypass Assign's MIDI In first step CC 20 (FS9)
    put(EVENT_HANDLER, branch(EVENT_HANDLER, addr['lp_entry'], False), EVENT_HANDLER_STOCK)
    put(MIDI_IN_FIRST, struct.pack('<H', 0x2200 | 20), struct.pack('<H', 0x2204))
    put(CTRL_FIRST_CALL, branch(CTRL_FIRST_CALL, addr['lp_ctrl_first'], True), bytes.fromhex('4fea8e02'))
    put(CTRL_FIRST_KNOB, CTRL_FIRST_KNOB_NEW, CTRL_FIRST_KNOB_STOCK)
    for a in FS_TEXT_ITOA:                  # CC 20..26 shown as FS9..FS15
        put(a, branch(a, addr['lp_itoa_fs'], True), branch(a, 0x28dadf08, True))
    for a, handler in FS_TEXT_LABEL:
        put(a, branch(a, addr[handler], True), branch(a, 0x28dc9510, True))
    print('long press: FS1..FS6 holds -> FS9..FS14 (MIDI CC 20..25, shown as FS9..FS14); FS7 hold = MODE')
    put(PAINT_POP + 4, branch(PAINT_POP + 4, addr['tc_paint_exit'], False), branch(PAINT_POP + 4, LABEL_TAIL_STOCK, False))
    print(f'box grid: {len(pairs)} narrow images, {len(set_image_sites(img))} setImage sites')

    for t in TABLES:
        put(t, TABLE_STOCK[:6] + bytes([6, 7]) + TABLE_STOCK[8:], TABLE_STOCK)
    put(APPLY_EXIT, branch(APPLY_EXIT, addr['tc_apply'], False), APPLY_EXIT_STOCK)
    put(PRESS_SITE, branch(PRESS_SITE, addr['tc_press'], False), branch(PRESS_SITE, TOGGLE, False))
    hold_stock = img.read(HOLD_SITE, HOLD_STOCK_LEN)
    if hold_stock != bytes.fromhex('8c4d') + branch(HOLD_SITE + 2, 0x28d98c24, True):
        raise SystemExit('hold site: not the stock ldr r5 / bl')
    put(HOLD_SITE, branch(HOLD_SITE, addr['tc_hold'], False) + b'\x00\xbf', hold_stock)   # b.w ; nop
    put(TEMPO_WALK, branch(TEMPO_WALK, addr['tc_state'], True), branch(TEMPO_WALK, GETTER, True))
    state, colour = beat_sites(img)
    for a in state:
        put(a, branch(a, addr['tc_state'], True), branch(a, GETTER, True))
    for a in colour:
        put(a, branch(a, addr['tc_colour'], True), branch(a, LED_COLOUR, True))

    grown = bytes(at - (dst + slen)) + code
    new = bytearray(e0[:nxt]) + grown
    new += b'\x00' * ((-len(new)) & 3)
    struct.pack_into('<3I', new, hdr, slen + len(grown), dst, poff + slen + len(grown))
    struct.pack_into('<I', new, 4, len(new))
    if len(new) > kp.E0_MAX:
        raise SystemExit('Entry 0 too big')
    new = l6ia.fix_internal_crcs(bytes(new))

    print(f'module {len(code)} bytes at {at:#x}: ' + ', '.join(f'{k} {v:#x}' for k, v in sorted(addr.items(), key=lambda kv: kv[1])))
    print(f'hooks: apply exit, press, hold, tempo walk, {len(state)} beat state reads, {len(colour)} beat colour calls')

    if len(e8) > E8_LIMIT:                  # test 136: past 8 MiB, the pictures there showed noise and the menus lagged
        raise SystemExit(f'Entry 8 is {len(e8):#x} bytes: over {E8_LIMIT:#x} (8 MiB less the menu\'s room)')
    print(f'Entry 8: {len(e8):#x} bytes ({(0x800000 - len(e8)) // 1024} KiB under 8 MiB)')
    data, _, _ = l6ia.rebuild_archive(img.l6ia, {0: new, 7: e7, 8: e8})
    tmp = out + '.l6ia.tmp'
    open(tmp, 'wb').write(data)
    try:
        hxf.pack(tmp, out, stock)
    finally:
        os.remove(tmp)

    b = Image(out)
    assert b.read(at, len(code)) == code
    assert b.read(PRESS_SITE, 4) == branch(PRESS_SITE, addr['tc_press'], False)
    print(f'out MD5 {hashlib.md5(open(out, "rb").read()).hexdigest()}')


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    main(args[0], args[1])
