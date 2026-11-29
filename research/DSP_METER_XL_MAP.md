# DSP Usage Display (dsp_meter): Stomp 3.80.0 -> HX Stomp XL 3.80.0 map

Disassembled offline with capstone on Entry 0 of both stock files (2026-11-28), same method as SNAPSHOTS_XL_MAP.md.
"verified" = the XL code was read and matches the Stomp code instruction for instruction after normalising branch
targets and pc-relative literals (count given as n/n); "likely" = strong indirect evidence, not provable from Entry 0.
Scratch scripts: scratchpad dm.py, q1..q11.py (not part of the port).

Bottom line: everything the feature touches is the same code on the XL. The Edit view top half (constructor,
layout, picture setter, paint), the model browser (constructor, fill, paint), the DSP model and the cost function
are identical apart from addresses. No object field offset moves. Only code addresses, two RAM pointers and the
widget veneers change.

## 1. Hook sites (tools/features/dsp_meter.py)

| What | Stomp | XL | Evidence | Conf. |
|---|---|---|---|---|
| Edit view top half paint | 0x28dc27f8 | **0x28dc5938** | 70/70 + 130/130 (whole function, incl. the 8-slot loop `addw r5,r6,#0x4a4` .. `#0x5c4`, ends `b.w` widget unlock) | verified |
| its registration literal (EDIT_PAINT_LIT), stock value | 0x28d96da0 = 0x28dc27f9 | **0x28d99a38 = 0x28dc5939** | list B registration `bl 0x28dbb6bc` at 0x28d9982a: paint lit 0x28d99a38, handler 0x28dc5b4d @0x28d99a34, view 0x281285f0 @0x28d99a30; the only literal word 0x28dc5939 in the XL code | verified |
| Model browser paint | 0x28dc4dd0 | **0x28dc7f10** | 30/30 (`addw r7,r1,#0x57c`, `#0x5a0`, `#0x5c4`, `#0x4d4` ...) | verified |
| its literal (BROWSER_PAINT_LIT), stock value | 0x28d96df0 = 0x28dc4dd1 | **0x28d99ab4 = 0x28dc7f11** | registration 0x28d998cc: handler 0x28dc8015 @0x28d99ab0 (= Stomp 0x28dc4ed5), view 0x2812a38c @0x28d99aac; only literal word 0x28dc7f11 | verified |
| Browser name list x (NAMES_X), `movs r3,#0x2c` | 0x28d90f72 (`2c 23`) | **0x28d93722 (`2c 23`)** | inside the browser ctor, 80/80 | verified |

Note: port/map_all.json is wrong on two of these: 0x28d96da0 -> 0x28d99a94 (low score) is not the Edit paint literal,
and 0x281299d0 -> 0x2812cc40 is another view. Use the values above.

## 2. View objects and fields

| What | Stomp | XL | Evidence | Conf. |
|---|---|---|---|---|
| Edit view top half (list B) | 0x281282f8, ctor 0x28dc2b48, handler 0x28dc2a0c | **0x281285f0**, ctor **0x28dc5c88**, handler **0x28dc5b4c** | registration above; ctor 260/260 | verified |
| Edit view (list A, holds the top half) | 0x28128270 (handler 0x28dc133d) | 0x28128568 (handler 0x28dc4441) | list A registrations | verified |
| Block slot image widgets | view+0x4a4+0x24k, k 0..7 (8 slots), end +0x5c4 | **same** (8 slots) | paint loop and layout `addw r4,r6,#0x4a4` both | verified |
| Slot x / y | x = 0x29 + 0x22k (41 + 34k), y 0xa5 (path A), 0xb5 / 0x95 (split rows) | **same** | layout 0x28dc1634 vs **0x28dc4730**, 260 lines, every immediate equal (`movs r7,#0x29`, `add.w r7,r7,#0x22`, `#0xb5`, `#0x95`, `#0xa5`) | verified |
| Slot picture setter | 0x28dc18f0 | **0x28dc49ec** | 200/200; image IDs in code equal (0x69, 0x148, 0x109, 0x15a, 0x1d6, 0x1e9), table 0x28e3a8c0 = XL 0x28e40ef8 byte-identical | verified |
| Second-row choice (meter uses index k+8) | 0x28dc1a86 | **0x28dc4b82** | 20/20, `bl 0x28ddb484` then `ldrb [fp,#0x37]` | verified |
| Empty-slot image | 0x67 Block_None | **0x67 Block_None** | `movs r3,#0x67` at Stomp 0x28dc2a84 / XL 0x28dc5bc4; Entry 7 names equal by index (577/577) | verified |
| Image widget fields used: [+0] image, +0xc x, +0x10 y, +0x14 w, +0x18 h, +0x1c anchor, +0x1d visible | ROM image code | **same** | image ROM functions sit below 0x10002100 (unshifted, e.g. setImage 0x10001d15 on both); paint/layout/ctor use the same offsets; box_chain.s on the XL already reads +0, +0xc, +0x1d | verified (+0x14/+0x18 likely) |
| Browser view | 0x281299d0, ctor 0x28d90f34 | **0x2812a38c**, ctor **0x28d936e4** | registration; ctor 80/80 | verified |
| Browser level byte | view+0x40 (2 = models) | **same** | dispatch 0x28dc4d58 / **0x28dc7e98** `ldrb.w r3,[r6,#0x40]`, 40/40 | verified |
| Browser first item / cat / subcat | +0x569 / +0x56e+level / +0x570+level | **same** | models fill 0x28dc3424 / **0x28dc6564**, 160/160 | verified |
| Browser row icon widgets | +0x22c+0x24*row, y 194-40r, anchor 7 | **same** | ctor `add.w r3,r4,#0x22c`; ctor identical | verified |
| Slot model (UI) | 0x2812c590 (getter 0x28d960ac), second-row category +0x3f+k | **0x2812d3cc** (getter **0x28d98c3c**), +0x3f | getter literal; 0x28dd2a74 / **0x28ddb484** `ldrb.w r0,[r2,#0x3f]`, 10/10 | verified |

## 3. DSP model and costs (`cost_of`, `sum_blocks`, `blocks_total`)

| What | Stomp | XL | Evidence | Conf. |
|---|---|---|---|---|
| DSP model pointer | [0x28449e78] | **[0x2844c5e8]** | literal in lock/unlock/getter (0x28e0db8a, 0x28e0dba2, 0x28e0c07a); 5 literal votes | verified |
| DSP model lock (r0 = 0) | 0x28e07844 | **0x28e0db88** (call 0x28e0db89) | 11/12 (the 12th is past the function); 16/16 callers | verified |
| DSP model unlock | 0x28e0785c | **0x28e0dba0** (0x28e0dba1) | 9/12 (rest is literal pool); 14/14 callers | verified |
| Model getter (reference) | 0x28e05d34 | 0x28e0c078 | 19/20 | verified |
| Records 0x54 B at dsp+0x14, handle word 0; node table [dsp+0x43fc+4] (= [dsp+0x4400]), entry +0x24+4h, kind byte +5 = 1, cost at block +0x44 | as left | **same** | 0x28e0904c / **0x28e0f38c** 40/40 (`mov.w ip,#0x54`, `add.w r0,r0,#0x4380`); 0x28dfa794 / **0x28e008b8** 24/24; 0x28dfa864 / **0x28e00988** 24/24; preset total 0x28dfa31c / **0x28e00440** 50/50 | verified |
| Block ID -> index (16 records, ids 1..8, 11..18) | 0x28e07328 | 0x28e0d66c | 30/30 | verified |
| Stock block lookup (comment only) | 0x28e0fe94 | 0x28e162bc | 50/50 | verified |
| Fixed cost 1500, limit 9000 (BUDGET 75 stays) | 0x28dfa330 `#0x5dc`, 0x28e01e88 `#0x2328` | 0x28e00454, **0x28e07fa8** | same immediates | verified |

## 4. Model browser calls (`dsp_browser`)

| What | Stomp | XL (call with bit 0) | Evidence | Conf. |
|---|---|---|---|---|
| List level (&level; takes the DSP lock) | 0x28df0281 | **0x28df62bd** | 40/40; 26/26 callers | verified |
| List length (cat, sub) | 0x28e0edcd | **0x28e151f5** | 30/30 | verified |
| Item (cat, sub, i, &item) | 0x28e01205 | **0x28e07325** | 22/24 (2 lines past the end); item table lit 0x28e3e00c -> 0x28e44774 | verified |
| Cost (desc, &cost) | 0x28e01d51 | **0x28e07e71** | 60/60; model table lit 0x28017994 -> 0x28017a20, mask 0x30005 equal | verified |
| Icon fits flag (reference) | 0x28e0f220 | 0x28e15648 | 40/40 | verified |

## 5. Widgets, drawing, settings

Veneers (`ldr.w pc,[pc]`) mapped by ROM target: targets below 0x10002100 are equal on both (58/58), targets from
0x10002125 up are +0xb8 on the XL (52/52). The XL adds one veneer, 0x28e2adb0 -> 0x10002125 (a second text draw,
used by box texts). Each pairing below is also confirmed at a matching call site in identical code.

| What (dsp_meter.s literal) | Stomp veneer -> ROM | XL veneer (+1 to call) -> ROM | Call-site evidence | Conf. |
|---|---|---|---|---|
| widget lock (0x28e24971) | 0x28e24970 -> 0x10003479 | **0x28e2ad40** -> 0x10003531 | first call in both paints | verified |
| widget unlock (0x28e24ae9) | 0x28e24ae8 -> 0x10003485 | **0x28e2adf0** -> 0x1000353d | paint tail `b.w` | verified |
| text init (0x28e249d1) | 0x28e249d0 -> 0x100023e9 | **0x28e2b008** -> 0x100024a1 | ctor 0x28dc2b7a / 0x28dc5cba | verified |
| text setPos (0x28e24a69) | 0x28e24a68 -> 0x100021e9 | **0x28e2af00** -> 0x100022a1 | ctor 0x28dc2b84 / 0x28dc5cc4 | verified |
| text setFont (0x28e249e9) | 0x28e249e8 -> 0x10002295 | **0x28e2ae40** -> 0x1000234d | ctor 0x28dc2b8c / 0x28dc5ccc | verified |
| text setColor (0x28e24a29) | 0x28e24a28 -> 0x10002265 | **0x28e2ae78** -> 0x1000231d | ctor 0x28dc2b96 / 0x28dc5cd6 | verified |
| text setAnchor (0x28e24ac9) | 0x28e24ac8 -> 0x10002325 | **0x28e2ade8** -> 0x100023dd | ctor (next call, `movs r1,#6`) | verified |
| text setText (0x28e24bc1) | 0x28e24bc0 -> 0x10002125 | **0x28e2adc8** -> 0x100021dd | title set 0x28dc1fb4 / 0x28dc50b0 | verified |
| text setVisible (0x28e24bc9) | 0x28e24bc8 -> 0x10002395 | **0x28e2ae88** -> 0x1000244d | 0x28dc2000 / 0x28dc50fc | verified |
| text erase (fb, fb, w) (0x28e24c91) | 0x28e24c90 -> 0x10002039 | **0x28e2aef0** -> 0x10002039 | Edit paint 0x28dc282c / 0x28dc596c | verified |
| text draw (fb, fb, w) (0x28e24c31) | 0x28e24c30 -> 0x1000206d | **0x28e2ae38** -> 0x1000206d | Edit paint 0x28dc293a / 0x28dc5a7a | verified |
| FILL (fb, x, y, w, [h, colour, anchor]) | ROM 0x100017e9 (no veneer) | **0x100017e9** | not referenced in either Entry 0; the veneer targets around it (0x10001665, 0x10001999, 0x100019b5, 0x100019f1) are all equal, so the region is unshifted | likely |
| GET_VALUE (hxtra_setting_get) | 0x28e1f844 | **0x28e25c70** | 30/30 | verified |
| Font 1 = hx21_regularFont (TOTAL_FONT) | index 1 | same | font list order (SNAPSHOTS_XL_MAP 10); Entry 7 index 571 on both | verified |
| Text widget 0x30 B + node 0x28 B (total_widget / total_node sizes) | | same | Edit ctor: texts +0x5c/+0x8c, nodes +0xbc/+0xe4; XL box texts pitch 0x30, nodes 0x28 | verified |

hxtra_setting_get needs only GET_VALUE. The three settings are virtual IDs, so the build also needs the HXtra virtual
settings engine and the Global Settings menu pages (patch_menu.py). Neither is mapped here.

## 6. Structural differences

- **None in the Edit view.** Both firmwares build the top half with eight block-slot widgets at +0x4a4+0x24k, x 41+34k
  (centres 41..279), the same rows and the same image IDs. dsp_meter.s already loops 8 slots on the Stomp. The
  "6 vs 8" difference is the main (Home) view's footswitch boxes, not the Edit view.
- No object or field offset moves (Edit view, browser, DSP model, block object, slot model, widget structs).
  Only code addresses, the RAM pointers 0x28449e78 -> 0x2844c5e8 and 0x2812c590 -> 0x2812d3cc, and the veneers change.
- XL port interactions: box_chain.s (test 15+) calls the Edit layout 0x28dc4730 and the picture setter 0x28dc49ec
  outside the Edit view's paint. dsp_paint draws only from the Edit paint chain, into the framebuffer, so the two
  don't conflict. The widget lock is recursive and both take it the same way. The XL port's setImage veneer
  redirect (0x28e2ade0, test 34) does not touch anything dsp_meter calls.

## 7. What the total's place overlaps on the XL Edit view

The top-half constructor, title code and paint are identical, so the overlap is the same as on the Stomp
(y is up: 0 at the bottom, the top strip is y ~222..240):
- `+0x5c` text: block / category title, x 7, y 0xea (234), anchor 6 (left/top), font 2 hx28_boldFont, white.
- `+0x8c` text: model name, x 69, y 234, anchor 6, font 3 hx28_lightFont, up to 17 characters
  (`movhs r5,#0x11`, 0x28dc50c2). A long name runs to the right edge and under the total.
- `+0x704` image Icon_Dirty (0x43): placed at x = (the model name's right edge + 6), y 234 when the preset is edited
  (0x28dc5122..0x28dc5154; hidden otherwise). With a long enough name it lands in x 270..316.
- `+0x130` text (x 44, font 3) and `+0x10c` image (x 21, Icon_Turn 0x1f3) are at the left, clear of the corner.
Small (46x10 at x 270, y 222..232) and Large (right-anchored at x 316, top y 228, hx21) both cover the tail of the
model name and the Icon_Dirty when the name is long, as on the Stomp. The block slots (y <= ~0xb5 + half height)
are well below. No XL-only widget was found in this view. Other list B views composed on the same screen were not
examined.

## 8. Port summary (constants for an XL dsp_meter.s / dsp_meter.py)

EDIT_PAINT_LIT 0x28d99a38 (stock 0x28dc5939); BROWSER_PAINT_LIT 0x28d99ab4 (stock 0x28dc7f11); NAMES_X 0x28d93722
(`2c 23`). In dsp_meter.s: 0x28449e78 -> 0x2844c5e8; 0x28e07845 -> 0x28e0db89; 0x28e0785d -> 0x28e0dba1;
0x2812c590 -> 0x2812d3cc; 0x28e24971 -> 0x28e2ad41; 0x28e24ae9 -> 0x28e2adf1; 0x28df0281 -> 0x28df62bd;
0x28e0edcd -> 0x28e151f5; 0x28e01205 -> 0x28e07325; 0x28e01d51 -> 0x28e07e71; 0x28e249d1 -> 0x28e2b009;
0x28e24a69 -> 0x28e2af01; 0x28e24ac9 -> 0x28e2ade9; 0x28e249e9 -> 0x28e2ae41; 0x28e24a29 -> 0x28e2ae79;
0x28e24bc1 -> 0x28e2adc9; 0x28e24bc9 -> 0x28e2ae89; 0x28e24c91 -> 0x28e2aef1; 0x28e24c31 -> 0x28e2ae39;
0x100017e9 unchanged (likely); GET_VALUE 0x28e25c70. Offsets, image 0x67, coordinates and the 75 budget are unchanged.
