# Global Settings menu engine: Stomp 3.80.0 -> HX Stomp XL 3.80.0 map

Scope: upstream/hxtra `tools/patch_menu.py` and what it uses for settings pages: `tools/setting_ids.py`, `src/m4/virtual_settings.s`,
`src/m4/strip.s`, `src/m4/preset_keys.s` (via `add_preset_keys`) and the `hxtra.inc` macros (`hxtra_setting_get/set`). Research
notes: upstream `docs/research/m4/settings.md`. Done offline on 2026-11-29, read-only, on the stock files (Stomp
`HX_Stomp_v3.80.0_0x103966115.hxf`, XL `HX_Stomp_XL_v3.80.0_0x103966115.hxf`), cross-checked with `map_all.json` (xlmap.py).

Method: capstone side-by-side disassembly with branch targets and pc-relative literals normalised (scratchpad `mm.py`, `vfy.py`,
`menu1..6.py`), unicorn emulation of the label, limits and store-write functions for every ID 0..0x17f on both images
(`emu.py`, `menu3.py`), literal-pool scans for every table pointer, and a byte diff of the XL build base against stock XL.
"verified" = same instructions (or same data) at both addresses, checked here; "probable" = same role, a detail not proven.

## Summary

- **The XL's Global Settings is the Stomp's code, shifted.** The menu view code (Stomp 0x28dce630..0x28dcf7a0) sits at **+0x5ab0**
  in the XL with the same size; 2154 of 2232 halfwords are equal at the same offset and every other one is a relocated `bl` or
  pointer. The settings functions (limits, store, getters, setters) sit at **+0x642c**, the menu tables at +0x669c/+0x66a4.
- **Same 6 categories, same order, same names, same icons, same strip images and x positions.** Only Footswitches differs:
  **3 full pages on the XL** (`{17, 19, 18, 67, 20, 117, 129, 130, 131}`, no empty slot) against 2 on the Stomp (`{17, 97, 98, 99}`).
  Page counts: Stomp `{3, 4, 2, 1, 4, 1}`, XL `{3, 4, 3, 1, 4, 1}`.
- **Labels (long and short tables, 137 x 27 bytes each) are byte-identical.** Limits are identical for every ID except 19 (Stomp
  Mode: Stomp bool default 0, XL int 0..1 default 1), 21 (default 0 -> 1) and 67 (Snapshot Mode: max 1 -> 2).
- **Virtual settings carry over unchanged**: 0xcc..0xf9 are unknown to every stock settings function on the XL too (label and
  limits emulation return -3), the store write refuses 105..116 (-21, nothing stored, no dirty flag) exactly as on the Stomp, and
  no XL stock code reads or writes 105..116.
- **No menu-engine site is patched by the XL build base (NAM + click) or by build_tap.py**, except the three preset-file calls
  (already owned by port/m4/preset_keys.s) and indirectly the setImage veneer literal (see Conflicts).

## 1. Entry 0 and the settings functions

| patch_menu / asm constant | Stomp | XL | Evidence (XL stock bytes) | Status |
|---|---|---|---|---|
| `STOCK_BASE` (code segment) | 0x28d8fa80 | **0x28d92230** | `segs[6]` dst; = build_fs `XL_BASE` | verified |
| `GET_VALUE` (hook `get`, `b0f5bf7f`) | 0x28e1f844 | **0x28e25c70** | `b0f5bf7f` `cmp.w r0,#0x17e`, 14/14 instructions | verified |
| `SETTER` (ctx, ID, record, how) | 0x28e1f8f4 | **0x28e25d20** | `2de9f043`, 12/12; called by the bulk loop at 0x28defec8 | verified |
| `SETTER_CONTEXT` | 0x28e007ec | **0x28e0690c** | `014b 1868 7047` (`ldr r3,=..; ldr r0,[r3]; bx lr`) | verified |
| setter A (setting_ids `SETTERS[0]`) | 0x28e1f458 | **0x28e25884** | `2de9f043`, 13/13 | verified |
| reset-to-default setter (`SETTERS[2]`) | 0x28e1fb7c | **0x28e25fa8** | 12/12; the click calls it at 0x28dd4956 | verified |
| settings store write | 0x28e1f0d8 | **0x28e25504** | `2de9f041`, 12/12; emulated: same results for 19 IDs (see 5) | verified |
| store get (`cmp r4,#0x88`) | 0x28e1ef64 (cmp at 0x28e1efd8 `882c`) | **0x28e25390** (cmp at **0x28e25404** `882c`) | identical 0x90 bytes: bounds 0xbd/0xcb, 0x95/0xa4, 0x88 | verified |
| limits getter (hook `limits`, `cb2808b5`) | 0x28e20280 | **0x28e266ac** | `cb2808b5`, 11/11 | verified |
| class function (hook `class`, `cb2805d9`) | 0x28e20250 | **0x28e2667c** | `cb2805d9`, 22/22 | verified |
| `CLASS_ABOVE` / `CLASS_BELOW` (Thumb) | 0x28e20255 / 0x28e20261 | **0x28e26681 / 0x28e2668d** | same offsets in the identical function | verified |
| long label (hook `label`, `f0b5bd28`) | 0x28d97634 | **0x28d9a324** | `f0b5bd28`, emulated for all IDs: same output | verified |
| `TEXT_FN` (`30b5 85b0`) | 0x28d9775c | **0x28d9a44c** | `30b585b0`, 247/247 instructions over 0x200 bytes | verified |
| `TEXT_FN_CONT` | 0x28d97760 | **0x28d9a450** | TEXT_FN + 4 | verified |
| `STRCPY` veneer / `MEMCPY` (Thumb +1) | 0x28e24c78 | **0x28e2af78** | `ldr.w pc,[pc]` -> ROM 0x10001255 in both | verified |
| `MUTEX_LOCK` (Thumb) | 0x28e24c01 | **0x28e2ae81** | veneer -> ROM 0x100034bd / XL 0x10003575 (+0xb8 rule) | verified |
| `MUTEX_UNLOCK` (Thumb) | 0x28e24bb1 | **0x28e2aef9** | veneer -> ROM 0x100034d1 / XL 0x10003589 | verified |
| `STEP_MATH` (Thumb) | 0x28dfe6a9 | **0x28e047c9** | `2de9f047 2ded048b 86b0 ...` identical prologue; 8/8 callers vote | verified |
| `CHANGED` (view, ID) (Thumb) | 0x28dceb31 | **0x28dd45e1** | `70b5 1029 ...`, 8/8 | verified |
| save worker | 0x28e1ee68 | **0x28e25294** | 14/14; same RAM literals (shifted, below) | verified |
| bulk save/restore loop | 0x28de9e5c | **0x28defe9c** | 26/26; skip test and `cmp r5,#0x88` identical (0x28defed2) | verified |
| Globals loader "137 records" | 0x28de9ae6 `892a` | **0x28defb26** `892a` | `cmp r2,#0x89` | verified |
| HX Edit main-store message call | 0x28e1cbda `bl 0x28de967c` | **0x28e2302a** `bl 0x28def6bc` | only caller; callee prologue identical | verified |
| its record count | 0x28de972e `892d` | **0x28def76e** `892d` | `cmp r5,#0x89` | verified |

RAM (bss), from the literal pools of the store get / write / save worker:

| What | Stomp | XL | Evidence | Status |
|---|---|---|---|---|
| `RECORDS` main-store records (40 bytes) | 0x2845ee9c | **0x28461654** | store get, write and save literals; map_all 11 votes | verified |
| `STORE_LOCK` mutex | 0x2845ee88 | **0x28461640** | store write literal; 14 votes | verified |
| flags / `DIRTY` (= +5) | 0x2845ee90 / 0x2845ee95 | **0x28461648 / 0x2846164d** | store write and save worker literal; emulated: the write sets +5 | verified |
| I/O store (0x96..0xa4, 0x2c records) | 0x2845e98c | **0x28461144** | store get literal | verified |
| 0xbe..0xcb store | 0x2845ec20 | **0x284613d8** | store get literal | verified |

## 2. Limits (only used for real IDs; every feature setting is virtual)

| Constant | Stomp | XL | Evidence | Status |
|---|---|---|---|---|
| limits function (`ldr r3,[r0,#4]; cmp r3,#0x9b`) | 0x28e1ead4 | **0x28e24f00** | 10/10; same bounds 0x9b / 0x3e / `sub #0x3f; cmp #0x5c` | verified |
| `LIMITS_TAB_HIGH` (tbh base, IDs 0x3f..0x9a) | 0x28e1eaf0 | **0x28e24f1c** | `dfe812f0` tbh at 0x28e24f18 | verified |
| `LIMITS_TAB_LOW` (tbh base, IDs 1..0x37) | 0x28e1ebbc | **0x28e24fe8** | `372b 3ddc 002b 6fdb 013b 362b 49d8 dfe813f0` | verified |
| `MAIN_STORE_IDS` ranges | 1..0x37, 0x3f..0x95 | **same** | identical compare constants | verified |
| `ENUM01_TARGET` (0..1, default 0) | 0x28e1ec66 | **0x28e25092** | `0223 0021 0122 0372`; ID 18's entry points here in both (patch_menu's own check) | verified |
| `LIMITS_TAIL` (`0372`) | 0x28e1ed36 | **0x28e25136** (note: +0x6400, not +0x642c) | `0372 80f82030 0376 0374 ...` 10/10; the 0..100/50 snippet `b`s to it in both | verified |

The snippets between 0x28e1ed04 and 0x28e1ed5e are reordered on the XL (IDs 19, 21 and 67 have new limits), which is why the tail
moved by -0x2c relative to the function; both tbh tables still give 19 / 23 distinct targets. `set_limits` writes its snippet into
the label tail of `NAMES_LONG`, which is still within tbh reach (0x28e2ba60 - 0x28e24fe8 = 0x6a78 < 0x1fffe).

## 3. Labels, value text

| Constant | Stomp | XL | Evidence | Status |
|---|---|---|---|---|
| `NAMES_LONG` | 0x28e25624 | **0x28e2ba60** | `Main LCD` at +22*27; 3699 bytes identical to the Stomp's | verified |
| `NAMES_SHORT` | 0x28e26498 | **0x28e2c8d4** | same; identical; followed by the same `\0Auto` | verified |
| `NAME_LEN`, `VALUE_LEN`, `VIRTUAL_LABEL_LEN`, `EMPTY_SLOT` | 27, 20, 36 (menu asks 0x21), 0x17e | same | slot paint 0x28dd4190 identical (21/21), `mov.w r0,#0x17e` in the lookup | verified |

## 4. Menu view: categories, navigation, dispatch sites, strip

| Constant | Stomp | XL | Evidence (XL bytes) | Status |
|---|---|---|---|---|
| `NAV_CMP` (`052b`) | 0x28dcf162 | **0x28dd4c12** | `052b 1edd`, 14/14 | verified |
| `NAV_WRAP` (`0521`) | 0x28dcf1a8 | **0x28dd4c58** | `0521 dce7`, 14/14 | verified |
| `ARRAYS['pages']` + literals | 0x28e3b588; 0x28dce99c, 0x28dcf408 | **0x28e41c2c; 0x28dd444c, 0x28dd4eb8** | only two literals hold it in either image | verified |
| `ARRAYS['vals']` (section icons) + literals | 0x28e3b5b8; 0x28dce9a8, 0x28dcea8c | **0x28e41c5c; 0x28dd4458, 0x28dd453c** | same 6 image indices 0x1f8, 0x12b, 0x149, 0x14a, 0x14d, 0x48 | verified |
| `ARRAYS['names']` + literals | 0x28e3b5d0; 0x28dce9a4, 0x28dcea84 | **0x28e41c74; 0x28dd4454, 0x28dd4534** | Ins/Outs, Preferences, Footswitches, EXP Pedals, MIDI/Tempo, Displays | verified |
| `STRIP_DIM` | 0x28e3b5f8 | **0x28e41c9c** | same 6 indices (Global_*); literals 0x28dd4fe4, 0x28dd504c, 0x28dd5150 | verified |
| `STRIP_LIT` | 0x28e3b628 | **0x28e41ccc** | same 6 indices (Global_*Sel); literals 0x28dd4fe8, 0x28dd5050, 0x28dd5154 | verified |
| `STRIP_X` | 0x28e3b610 | **0x28e41cb4** | `{9, 57, 111, 161, 214, 263}`; literal 0x28dd5210 | verified |
| view ctor (widgets +0x110, stride 0x24, y 0xa6) | 0x28dcf6a8 | **0x28dd5158** | 62/64; `add.w r4,#0x110; mov.w r8,#0xa6` at 0x28dd51ca | verified |
| `STOCK_CATEGORIES['Ins/Outs']` (cat 0) | 0x28e3b55c | **0x28e41c00** | literals 0x28dd417c, 0x28dd4894, 0x28dd49ec, 0x28dd4bdc (each Stomp one +0x5ab0) | verified |
| `STOCK_CATEGORIES['Footswitches']` (cat 2) | 0x28e3b550 | **0x28e41bec** | literals 0x28dd4184, 0x28dd489c, 0x28dd49f4, 0x28dd4be4 | verified |
| `STOCK_CATEGORIES['Displays']` (cat 5) | 0x28e3b540 | **0x28e41bdc** | literals 0x28dd4178, 0x28dd49e8, 0x28dd4bd8 | verified |
| (Preferences, cat 1) | 0x28e3b5a0 | 0x28e41c44 | 4 literals, +0x5ab0 | verified |
| (EXP Pedals, cat 3) | 0x28e3b548 | 0x28e41be4 | 3 literals | verified |
| (MIDI/Tempo, cat 4) | 0x28e3b570 | 0x28e41c14 | 4 literals | verified |

`SITES` (hook, cat reg, page reg, table reg, tbb, exit, stub): registers unchanged, every address +0x5ab0, stock bytes `05 2b`/`05 2c`
at each hook:

| Site | Stomp (hook, tbb, exit, stub) | XL (hook, tbb, exit, stub) | Evidence | Status |
|---|---|---|---|---|
| lookup (3, 3, 2) | 0x28dce652, 0x28dce656, 0x28dce6c0, 0x28dce664 | **0x28dd4102, 0x28dd4106, 0x28dd4170, 0x28dd4114** | `052b 34d8 dfe803f0`, same tbb table `0b 13 1b 23 2b 03` | verified |
| touch (4, 3, 2) | 0x28dceb44, 0x28dceb48, 0x28dceb74, 0x28dcebd0 | **0x28dd45f4, 0x28dd45f8, 0x28dd4624, 0x28dd4680** | `052c 15d8`, 13/13; exit `02b0 70bd` | verified |
| touch0 (4, 2, 3) | 0x28dcec2a, 0x28dcec2e, 0x28dcece0, 0x28dcec44 | **0x28dd46da, 0x28dd46de, 0x28dd4790, 0x28dd46f4** | `052c 58d8`, 15/15 | verified |
| click (3, 3, 2) | 0x28dcee68, 0x28dcee6c, 0x28dceebc, 0x28dcee7a | **0x28dd4918, 0x28dd491c, 0x28dd496c, 0x28dd492a** | `052b 27d8`, 16/16 | verified |
| turn (4, 3, 2) | 0x28dcef58, 0x28dcef5c, 0x28dcef8e, 0x28dcef96 | **0x28dd4a08, 0x28dd4a0c, 0x28dd4a3e, 0x28dd4a46** | `052c 18d8`, 18/18 | verified |

virtual_settings.s entry points into those (Thumb): `TURN_STUB` **0x28dd4a47**, `TURN_EXIT` **0x28dd4a3f**, `CLICK_STUB`
**0x28dd492b**, `CLICK_DONE` **0x28dd495b** (Stomp 0x28dceeab; `ldrb.w r3,[r4,#0x44]` right after `bl 0x28e25fa8`), all verified.

`STRIP_LOOPS` (the view in r6; same instructions, only the `bl` to the setImage veneer 0x28e2ade0 re-encoded). XL stock bytes for
`p.expect`:

| Stomp loop -> after | XL loop -> after | XL stock bytes | Status |
|---|---|---|---|
| 0x28dcf4ee -> 0x28dcf50c | **0x28dd4f9e -> 0x28dd4fbc** | `7379a3420cbf58f8241057f824102846013455f016ff062c05f12405f0d1` | verified |
| 0x28dcf554 -> 0x28dcf574 | **0x28dd5004 -> 0x28dd5024** | `00e07179a1420cbf58f8241057f824102846013455f0e2fe062c05f12405f0d1` | verified |
| 0x28dcf628 -> 0x28dcf646 | **0x28dd50d8 -> 0x28dd50f6** | `7379a3420cbf58f8241057f824102846013455f079fe062c05f12405f0d1` | verified |
| 0x28dcf67e -> 0x28dcf646 | **0x28dd512e -> 0x28dd50f6** | `7379a3420cbf58f8241057f824102846013455f04efe062c05f12405f0d1` | verified |

strip.s: `SET_IMAGE` 0x28e24c19 -> **0x28e2ade1** (veneer -> ROM 0x10001d15 in both), `SET_POS` 0x28e24c69 -> **0x28e2ae51**
(-> ROM 0x10001d71 in both); `WIDGETS` 0x110, `WIDGET` 0x24, `Y` 0xa6, `CURRENT` 5 unchanged (ctor and loops identical): verified.

`ICONS` (Entry 7 image indices): Entry 7 of the two stock files has the same 577 records and names; 0x48 `Icon_Displays`, 0x181
`Icon_Tempo`, 0x100 `Icon_DualIR` (and the strip's Global_* / Global_*Sel) are the same indices: verified.

Historical (PR #38, not used by the current engine): title call 0x28dce8e2 `bl 0x28dc5f20` -> 0x28dd4392 `bl 0x28dc9060`; icon call
0x28dce8fa `bl 0x28dc5a6c` -> 0x28dd43aa `bl 0x28dc8bac`; section paint 0x28dce854 -> 0x28dd4304; slot paint 0x28dce6e0 -> 0x28dd4190;
turn 0x28dcef50 -> 0x28dd4a00 (all verified).

## 5. Preset file calls (`PRESET_FILE_CALLS`, src/m4/preset_keys.s)

| Constant | Stomp | XL | Evidence | Status |
|---|---|---|---|---|
| site -> pk_serialize (`bl SERIALIZE`) | 0x28df20f2 -> 0x28deacf4 | **0x28df820a -> 0x28df0d34** | already patched by build_tap.py `PRESET_KEY_SITES` | verified (in use) |
| site -> pk_toc | 0x28df210a -> 0x28deabdc | **0x28df8222 -> 0x28df0c1c** | same | verified (in use) |
| site -> pk_section | 0x28deb53c -> 0x28def9a8 | **0x28df157c -> 0x28df59e0** | same | verified (in use) |
| `PRESET` () -> current preset | 0x28d92a99 | **0x28d95249** | port/m4/preset_keys.s `PK_PRESET`; 33/33 callers | verified |
| `PRESET_FLAG` | 0x28e026f1 | **0x28e08811** | identical 0x30 bytes | verified |
| serializer key count (comment) | 0x28dead0e | 0x28df0d4e | `00f10903` `add.w r3,r0,#9` | verified |

## 6. Store behaviour on the XL (emulated) and stock uses of IDs

Store write (ID, {type 2, value 7}, 8), both images, same result for every ID tried: 6, 23, 63, 74, 101, 104, 117, 120, 129..132, 136
store and set the dirty byte; **32, 56, 105, 110, 116 return -21 and store nothing**; 137 returns -3. Label and limits emulation
for 0..0x17f: 0x89..0x95 and **0xcc..0xf9 return -3** on both.

Stock reads/writes by ID (`setting_ids.stock_uses` with the XL GET_VALUE/setters) that differ from the Stomp:
20 (Up/Down Switches: XL r3 w2), 19 (r34), 67 (r9), 129 (r2), 130 (r3), 131 (r3), 97 (w1 only), 98/99 (none on the XL),
**132 (XL: written at 0x28d9757c and 0x28d97602 with how = 6, read at boot 0x28d99ce4; unused on the Stomp)**, plus small count
changes on 9, 18, 21, 25, 30, 117. No XL stock read or write of 105..116 or 0xcc..0xf9 (the only hit, an ID-range loop that covers
0xcc, is the same 6 loops on the Stomp, so as on the HXtra-verified Stomp).

## 7. XL differences that change the engine's logic

1. **Base address / guard**: `Patch.__init__` refuses any code segment other than 0x28d8fa80; every constant above has to be
   switchable (a Stomp/XL table). The XL build base's code segment already ends with the NAM cave (len 0xcaa5c instead of 0xb4014):
   the engine's `Cave` simply starts after it; the segment is still the last one.
2. **Footswitches is full** (9 IDs, 3 pages, no trailing empty slot, next table 2 bytes later). A `MENU = 'Footswitches'` feature's
   settings start on page 4 (the code handles it: it copies the table and grows the page count). A `REPLACES` would have to name
   17/19/18/67/20/117/129/130/131 (97..99 are not on the XL page; 98/99 have no XL reader).
3. Page count array: Footswitches 3 on the XL; the engine reads the stock counts, so nothing to hard-code.
4. The 6 categories, their order, the strip (6 slots, same images, same x) and the navigation constants (`cmp r3,#5`, `movs r1,#5`)
   are the Stomp's, so `STRIP_COUNT = 6 + features` and the carousel work unchanged.
5. ID 132 is a live XL setting (setting_ids lists it as spare on the Stomp); 19/21/67 have other limits. None matters to virtual
   settings.
6. Partition limits `patch_amp.E0_MAX/E7_MAX/E8_MAX` are the Stomp's; build_tap already relies on `E0_MAX` for the XL, E7/E8 limits
   were not checked against the XL partition table (the strip adds 2 records/items per feature category: small).

## 8. Conflicts with what port/ already patches

| Site / resource | Menu engine use | Already used by | Risk |
|---|---|---|---|
| 0x28df820a, 0x28df8222, 0x28df157c (preset file calls) | `add_preset_keys` owns them when a feature registers a preset key | build_tap.py `PRESET_KEY_SITES` + port/m4/preset_keys.s (bank B) | **conflict** if any ported feature calls `p.preset_key`; keep the port's preset_keys.s and register into it instead |
| 0x28e258be, 0x28e25d62, 0x28e25ffa (callers of the store write 0x28e25504) | not touched by patch_menu (HXtra's bpm.py chains them) | build_tap.py `BPM_STORE_CALLS` -> `tc_bpm_written` | no byte conflict; note that virtual-setting changes write the container directly and never pass the store write, so `tc_bpm_written` does not see them (a BPM on/off setting must trigger its own repaint, or rely on Home's repaint on return) |
| setImage veneer literal 0x28e2ade4 | strip.s calls `SET_IMAGE` 0x28e2ade1 | build_tap.py `SETIMG_VENEER_LIT` -> `tc_setimage_any` (port/m4/snaps.s) | no conflict: tc_setimage_any only remaps Icon_Snapshot1..4 while bank B is live, then jumps to the ROM; strip images pass through |
| box setImage/setPos call sites (build_tap `set_image_sites`) | none (range 0x28dca900..0x28dccf40) | build_tap | none; the strip loops 0x28dd4f9e.. are outside |
| code cave after the code segment | `Cave`/`entry0()` append and rewrite segs[6] | build_fs/build_tap append too | one pipeline (or run patch_menu on build_tap's output: patch_menu's `expect` sees untouched stock bytes at all its sites) |
| Entry 7 records / Entry 8 items | `add_image` (strip icons per feature) | build_tap box/chain/thumb images (`append_records/items`) | sequence them: patch_menu's `Entry.add_record` numbers new records from the current count, so it must start from build_tap's E7/E8 |
| GET_VALUE / limits / class / label entries (virtual hooks) | owned by the engine | not patched by build_tap (checked); bpm_xl.s and dsp_meter_xl.s *call* GET_VALUE 0x28e25c71 | none; they start reading virtual values once hooked |

The XL build base (NAM + click) changes 22 small ranges in the stock code segment (0x28dc1cd8.., 0x28dc281e.., 0x28deef72..,
0x28def014.., 0x28e07d28..0x28e07fa3, 0x28e4483c..0x28e451ad) and the data segment 0x28001be4..; none is a menu-engine site;
Entries 7 and 8 are stock.

## 9. Answers

**(1) Feasibility and risks.** High. Every constant patch_menu.py and its asm need has an XL address verified by identical code or
data, the menu code is the same code at a fixed offset, labels/limits/images are the same, and the virtual-settings mechanism
(dead float containers 105..116, refused by the store write, saved in Globals file 1, unknown IDs 0xcc..0xf9) holds on the XL.
The work is mostly a constants table plus build integration. Main risks: (a) integration with build_tap.py (one cave, one E7/E8
append chain, preset-file sites owned once); (b) HXtra features' own `apply()` hooks are Stomp addresses and are out of this map,
so only the engine (pages, labels, value text, virtual settings, strip) ports as is, and our settings must be read by our XL modules
through `hxtra_setting_get`; (c) not yet seen on a unit: the repaint after a turn (`CHANGED` 0x28dd45e1), the strip carousel with
6 + N categories, persistence of the containers on the XL (Globals file write and the 137-record reload are the same code, but
untested), and HX Edit backup/restore of 105..116 (unverified upstream too); (d) the Footswitches page is full, so a MODE setting
placed there lands on a 4th page (or use a category of its own).

**(2) Free IDs for our settings.** Virtual IDs **0xe6..0xf9** (20 IDs) are unused by HXtra's `VIRTUAL` table, and containers
**114, 115, 116** are entirely free (HXtra uses 105..113, bits 0..23). Stock XL code never touches 105..116 or 0xcc..0xf9. To stay
clear of future upstream additions, take ours from the top, for example:

| Setting | ID | Container, bits |
|---|---|---|
| MODE footswitch choice (long press, FS1..FS8 / Off) | 0xf9 | 116, 0..3 |
| default snapshot colour (None + palette) | 0xf8 | 116, 4..7 |
| chain row On/Off | 0xf7 | 116, 8..9 |
| BPM On/Off | 0xf6 | 116, 10..11 (or reuse HXtra's `bpm.font` 0xce, whose last value is Off) |
| DSP display options | reuse HXtra's 0xe3 blocks / 0xe4 total / 0xe5 browser (container 107), which dsp_meter_xl.s already mirrors as fixed defaults | |

A container that is not an int (1.0f on a unit that never ran HXtra) reads as every field's default, so a first boot is safe.
Real IDs are not needed; on the XL, ID 132 is not spare (stock reads/writes), and 63, 74, 78, 101, 102, 104, 120 remain empty-label.

**(3) patch_menu.py constants still unmapped.** None of the engine's constants. Not covered by this map: the `apply()` sites of
individual HXtra features in tools/features (each needs its own map, as BPM_XL_MAP.md / DSP_METER_XL_MAP.md did), and the XL
partition sizes behind `patch_amp.E7_MAX` / `E8_MAX` (unchecked). `PRESET_FILE_CALLS` is mapped but already owned by build_tap.py.

## Offset cheat sheet

| Region | Stomp -> XL |
|---|---|
| Global Settings view code (0x28dce630..0x28dcf7a0) | +0x5ab0 |
| settings functions (0x28e1ead4..0x28e20300, setters, GET_VALUE) | +0x642c (LIMITS_TAIL +0x6400) |
| bulk loop / Globals loader / HX Edit globals (0x28de96..0x28de9e) | +0x6040 |
| label function / TEXT_FN | +0x2cf0 |
| label tables | +0x643c |
| category tables | +0x669c; arrays and strip lists +0x66a4 |
| RAM settings store | +0x27b8 |
