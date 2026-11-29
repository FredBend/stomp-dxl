# BPM Display: Stomp 3.80.0 -> HX Stomp XL 3.80.0 map

Sources: upstream/hxtra `src/m4/bpm.s`, `tools/features/bpm.py`, `tools/features/tap_color.py` (bpm only takes `TAP_NOW` from it),
`docs/research/features/bpm.md`, `tools/patch_menu.py` (hooks, `hxtra_setting_get`). Disassembled offline with capstone on Entry 0
of both stock files (2026-11-28). "verified" = both disassemblies read and match instruction for instruction (branch targets and
pc-relative literals normalised); "likely" = same role and usage, a detail not provable offline.

## Hook sites (bpm.py)

| What | Stomp | XL | Evidence | Conf. |
|---|---|---|---|---|
| Home ctor call (`chain_bl`, after: `bpm_construct`) | 0x28d96c44 `bl 0x28dc91d0` | **0x28d99834 `bl 0x28dccb98`** (main view 0x2812b5e8) | XL boot: `ldr r0,=0x2812b5e8; bl ctor; ldr r2,=view; ldr r1,=handler; ldr r0,=paint; bl register` = Stomp's shape; only caller of the ctor | verified (role: see Structure) |
| Home paint literal (`chain_ptr`, before/after) | 0x28d96e28 = 0x28dc8d39 | **0x28d99a44 = 0x28dcc98d** (handler lit 0x28d99a40 = 0x28dccaa1) | only literal holding the paint; paint(r0 ctx, r1 view) on both | verified |
| Settings store write | 0x28e1f0d8 | **0x28e25504** | prologue, `cmp r0,#0x88`, tbh identical | verified |
| its callers (`chain_bl` x3) | 0x28e1f492, 0x28e1f936, 0x28e1fbce | **0x28e258be, 0x28e25d62, 0x28e25ffa** | only 3 callers each; same `mov r2,r6; mov r1,r7; mov r0,r5/r4; bl` | verified |
| LED task 1 ms sleep (`chain_bl`, after: `bpm_tick`) | 0x28db7f44 `bl 0x28e24c58` | **0x28dbb0a6 `bl 0x28e2aee0`** | `mov.w r0,#0x3e8; bl sleep; b loop` after the per-LED loop; XL loop runs k 0..7 (`cmp.w sl,#8`), Stomp 0..2 (`cmp fp,#3`); XL loop calls the LED send at 0x28dbb094 | verified |
| Tap Tempo LED read 1 (`chain_bl` GET_VALUE, after: `bpm_tapled`) | 0x28d9c116 (in tap core) | **0x28d9f044** | `add r1,sp,#0x10; movs r0,#0x1a; bl GET_VALUE; cmp r0,#0; blt; ldrb [sp,#0x10]; cmp #1; ...; ldr rX,[sp,#0x14]; cmp; beq` (XL then adds a flag store and a slot-7-is-TAP check) | verified |
| Tap Tempo LED read 2 | 0x28dd0ae2 | **0x28dd7cca** (in 0x28dd7cac, the LED refresh's TAP case) | `add r1,sp,#8; movs r0,#0x1a; bl GET_VALUE; ldrb [sp,#8]; cmp #1; bne; ldr r1,[sp,#0xc]`, then the 60000.0f period code (Stomp 0x28dd0af6 -> XL 0x28dd7cf6) | verified |
| Only two `movs r0,#26; bl GET_VALUE` in each image | - | - | exhaustive caller scan | verified |
| Tap core (`chain_entry` `10b5 86b0`, before: `bpm_tap`) | 0x28d9bfa8 | **0x28d9eed4** | `push {r4,lr}; sub sp,#0x18; bl Extrnl; cmp; bne.w; mov r4,r0; bl clock` | verified |
| LED send (`own_entry` `00b5 234b`) | 0x28d98f74 | **0x28d9bc64** | 14 instructions identical | verified |
| its literal (`LED_SEND_LIT`) | 0x28d99004 = 0x281c90a4 | **0x28d9bcf4 = 0x281ca1cc** | `ldr r3,[pc,#0x8c]` in both | verified |
| send continuation (`bpm_sent` jump, Thumb) | 0x28d98f79 | **0x28d9bc69** | `sub sp,#0x14` after the two moved instructions | verified |

## Functions and data bpm.s calls / reads

| What | Stomp | XL | Evidence | Conf. |
|---|---|---|---|---|
| Repaint request (0, 1) | 0x28db8509 | **0x28dbb631** | body identical (flags 0x281f3728/371c -> 0x281f5778/576c) | verified |
| µs clock | 0x28da6459 | **0x28da93ad** | `movs r0,#1; b.w` ; called in the beat and tap core at the same place | verified |
| Extrnl flag (`0x28d9685c()`) | 0x28d9685d (byte 0x2812bd90) | **0x28d994cd** (byte 0x2812cbcc) | `ldr r3,=byte; ldrb r0,[r3]; bx lr`; first call of the tap core in both | verified |
| GET_VALUE (id, out): value at out+4 | 0x28e1f845 | **0x28e25c71** | `cmp.w r0,#0x17e; push {r3-r5,lr}; bhs` | verified |
| Stock beat's last turn (µs) | 0x281cd074 | **0x281ce1b4** | beat task 0x28d9bdfc / XL 0x28d9ed30: `ldr r6,=..070/..1b0; ldr r5,=..074/..1b4`, `ldr r7,[r5]` after the clock, `str r3,[r5]` at the turn | verified |
| (beat neighbours) | now 0x281cd070, period ms 0x281ccc44, run 0x281ccc48/49, tap 0x281cd078 | 0x281ce1b0, 0x281cdd84, 0x281cdd88/89, 0x281ce1b8 | same prologue loads | verified |
| FS function bytes (`FS_FUNCTIONS`, slot k at +2k, 1 = TAP) | 0x28128a74 (getter 0x28d9607c -> 0x28128a70, +4) | **0x28128d6c** (getter 0x28d98c0c -> 0x28128d68, +4) | getters `ldr r0,[pc]; bx lr` | verified |
| TAP slot / LED | slot 2 (`ldrb r3,[r0,#8]`), LED 2 | **slot 7 (`ldrb r3,[r0,#0x12]`), LED 7** | beat turn code 0x28d9be92 / 0x28d9edc6 | verified |
| Tempo setting IDs | 14 Tempo Select, 15 Global BPM, 16 Preset BPM, 26 Tap Tempo LED | same | GET_VALUE call counts by ID identical (14: 17, 15: 1, 16: 3) | verified |
| 60000.0f period code (comment only) | 0x28dd0af6 | 0x28dd7cf6 | `vldr s14; vdiv; vcvt.u32` | verified |
| TAP LED colours (tap_color, not used by bpm) | 0x28e280b0 / 0x28e280ac | 0x28e2e4f8 / 0x28e2e4f4 | same values 0xc00300ff / 0xff3200 | verified |

Widget veneers (`ldr.w pc,[pc]; .word ROM`): checked by the ROM target, equal below 0x10002100 and +0xb8 above (all 20 verified).

| bpm.s use | Stomp | XL | ROM S -> XL |
|---|---|---|---|
| widget lock | 0x28e24971 | **0x28e2ad41** | 0x10003479 -> 0x10003531 |
| widget unlock | 0x28e24ae9 | **0x28e2adf1** | 0x10003485 -> 0x1000353d |
| text init (w, node) | 0x28e249d1 | **0x28e2b009** | 0x100023e9 -> 0x100024a1 |
| text setPos (w, x, y) | 0x28e24a69 | **0x28e2af01** | 0x100021e9 -> 0x100022a1 |
| text setAnchor | 0x28e24ac9 | **0x28e2ade9** | 0x10002325 -> 0x100023dd |
| text setFont | 0x28e249e9 | **0x28e2ae41** | 0x10002295 -> 0x1000234d |
| text setColor | 0x28e24a29 | **0x28e2ae79** | 0x10002265 -> 0x1000231d |
| text setText (w, s, len) | 0x28e24bc1 | **0x28e2adc9** | 0x10002125 -> 0x100021dd |
| text setVisible | 0x28e24bc9 | **0x28e2ae89** | 0x10002395 -> 0x1000244d |
| text erase (ctx, ctx, w) | 0x28e24c91 | **0x28e2aef1** | 0x10002039 (same) |
| text draw (ctx, ctx, w) | 0x28e24c31 | **0x28e2ae39** | 0x1000206d (same) |
| rect init (w, node) | 0x28e24989 | **0x28e2aea1** | 0x10001bed (same) |
| rect anchor | 0x28e24a19 | **0x28e2afd1** | 0x10001b55 (same) |
| rect setPos | 0x28e24af1 | **0x28e2aeb9** | 0x10001a6d (same) |
| rect setSize | 0x28e24b29 | **0x28e2aed1** | 0x10001ae1 (same) |
| rect setColor (0xRRGGBB) | 0x28e24b99 | **0x28e2ad91** | 0x10001a3d (same) |
| rect setVisible | 0x28e24b01 | **0x28e2afc1** | 0x10001ba5 (same) |
| rect erase | 0x28e24b41 | **0x28e2ad99** | 0x100019b5 (same) |
| rect draw | 0x28e24b59 | **0x28e2ae11** | 0x100019f1 (same) |
| sleep (LED task's) | 0x28e24c58 | **0x28e2aee0** | 0x10000831 (same) |

Struct sizes: text widget 0x30 and node 0x28 (XL main view texts at stride 0x30, nodes 0x28), rect widget 0x1c (rect ROM code
unchanged) -> `bpm_widget`/`bpm_node`/`bpm_dot` sizes carry over (likely; the rect/text ROM code is the same or shifted only).

Fonts (`bpm_fonts` 4, 5, 2, 1): the XL main view uses font 4 for the preset number and 5 for the name, as the Stomp's (35 Bold,
41 Lite); box lines 1, small 0. Same numbers, ROM font code shifted like its neighbours -> **likely** the same faces (2 = 28 Bold
not seen on screen offline).

## hxtra_setting_get and virtual settings

`HXTRA_SETTING_GET` needs only GET_VALUE (**0x28e25c70**). The three BPM settings are virtual IDs (0xcc..0xf9), so the build also
needs the virtual settings engine's four entry hooks (`patch_menu.VIRTUAL_HOOKS`), all verified by identical prologues:
get 0x28e1f844 -> **0x28e25c70** (`b0f5bf7f`), limits 0x28e20280 -> **0x28e266ac** (`cb2808b5`), class 0x28e20250 ->
**0x28e2667c** (`cb2805d9`), label 0x28d97634 -> **0x28d9a324** (`f0b5bd28`; the second hit 0x28d9a3b8 = Stomp's 0x28d976c8, same
+0x94 order). Same bounds on both (`cmp.w r0,#0x17e`, `cmp r0,#0xcb`, `cmp r0,#0xbd`/`#0xca`), so the virtual ID range is free on
the XL too. The Global Settings menu side (category arrays, NAV_CMP etc.) is not mapped here: without it, fixed defaults
(Font L, Color White, Dot Right) can stand in for `hxtra_setting_get`.

## Structural differences

1. **3 -> 8 footswitch LEDs/slots, TAP on slot 7.** `bpm_ledsend` `cmp r0,#2; bhi` -> `cmp r0,#7`; `bpm_rings` 4 -> 8 bytes;
   `bpm_findtap` `cmp r2,#3` -> `#8` (slots 8/9 = jack FS7/FS8 have no LED in the task loop). Stride 2 of the function bytes unchanged.
2. **This port's tap_combo makes slot 7 function 2 (Stomp)** in Stomp mode and fakes TAP only through `tc_state` at the beat's
   getter calls. So `bpm_findtap` (raw function bytes) finds no TAP and the dot falls back to its own beat from 0x281ce1b4, and
   `bpm_ledsend`'s "Tap Tempo LED Off -> TAP ring black" never fires (its function==1 test fails). For the XL either read the
   function through tc_state or treat LED 7 as the TAP ring whenever the beat runs; and decide whether bpm's TAP-ring darkening
   should apply to LED 7, which tc_colour now lights in the block colour.
3. **Home view = Stomp's two views merged.** Stomp: Home view (ctor 0x28dc91d0, paint 0x28dc8d39, registered with 0x28db86bc) plus a
   separate preset panel 0x2812aae0 (ctor 0x28dca5e8 at 0x28d96b7a, paint 0x28dca359, registered with 0x28db8594) holding the preset
   number, name and snapshot icon. XL (register functions: Stomp 0x28db8594 -> XL 0x28dbb6bc, 0x28db86bc -> 0x28dbb7e4, both +0x3128,
   identical bytes): the main view 0x2812b5e8 is registered with 0x28dbb6bc (the panel's list) and holds the panel's widgets
   (preset number +0xa70, name +0xacc, snapshot icon +0x14, image +0xb90) and the footswitch boxes. No Stomp-style Home view exists.
   bpm's two hooks go on the main view (ctor call 0x28d99834, paint literal 0x28d99a44); its after-draw then follows the
   preset number's draw in the same paint (on the Stomp the panel painted after the Home view; bpm.md's boot black-bar hypothesis).
4. **Paint already hooked inside** by this port (0x28dcc994 lock -> tc_paint_pre, 0x28dcca98 -> tc_paint). bpm wraps the pointer
   (0x28d99a44), outside both: no shared site. None of bpm's XL sites is patched by build_tap.py (checked: LED send, LED task sleep,
   store-write callers, the two Tap Tempo LED reads, tap core entry, ctor call; the beat's patched `bl GETTER` sites are
   distinct from 0x28d9f044). tc_press calls the tap core 0x28d9eed4 directly, so an entry chain there also sees combo taps.
5. LED task: XL `LED k = slot k`, the send gets `r0 = k` (0..7), colour in r1 as on the Stomp.

## Home screen geometry (y counts up from the bottom; anchor = 3*row + column, 6 top-left, 7 top-centre)

| Item | Stomp | XL main view | Evidence |
|---|---|---|---|
| BPM text (bpm) | (2, 238) anchor 6 | free on the XL (nothing set up there) | ctor scan |
| Preset number | panel+0x30, (160, 237) a7, font 4, white, 4-byte buffer, setup 0x28dca62c | **view+0xa70, (160, 237) a7, font 4, white (`mvn #0xff000000`), buffer +0xac8 len 4**, setup 0x28dccbb4..0x28dccc28 | identical code |
| Preset number text | 3 chars: "000".."125" / "01A".. | 3 chars: "000".."127" / "01A".."32D" (tables 0x28e42748 / 0x28e42948, by setting 0x1b; Stomp 0x28e3c064 / 0x28e3c25c) | 0x28dd5f04 = Stomp 0x28dd0454 |
| Preset name | panel+0x8c, (160, 197) a7, font 5, white, len 0x11 | **view+0xacc, (160, 197) a7, font 5, white, buffer +0xafc len 0x11**, setup 0x28dccc2c..0x28dccc74 | identical code |
| Snapshot icon (image) | (262, 237) a6, 52 x 35 | **view+0x14, (262, 237) a6** (image 0x1a0); this port's badge/camera takes the same place | 0x28dccc78..0x28dcccb6 |
| Image +0xb90 | panel+0x894 at (320, 197) a6 (off the right edge), image 0x120 | same, (320, 197), anchor 6 | 0x28dcce50 |
| Right dot | x 221..250, top y 237 | same room: between the number (centred at 160, same font and 3 chars) and the icon/badge at x >= 262 | - |
| Left dot | x 69..98 (mirror about 160) | same; overlaps nothing above the name (name top y 197) | - |

So bpm's placements (text at (2, 238) a6, dots at top y 237, x 69..98 / 221..250) carry over unchanged; with font XL/L the text
reaches about y 197 at the left edge, left of the centred name. This port's grid mode (chain row at y 146, boxes from y 134 down)
stays below.
