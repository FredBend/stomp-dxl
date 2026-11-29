# Metronome and GR meter on the HX Stomp XL: feasibility (2026-11-28)

Research only. Base: `build/HX_Stomp_XL_NAM_base.hxf` (nam-lite on stock XL 3.80.0), then `port/build_tap.py` (Entry 0, 7, 8 only).
Tags: **verified** (checked offline on the files, or on the unit where said), **likely**, **unknown**.
Scratch scripts (dry runs in memory, nothing written): scratchpad `cmp_entries.py`, `e2_blocks.py`, `dryrun.py`, `verify_sites.py`, `find_xl.py`, `fspress.py`.

## 1. DSP entries: Stomp vs XL

| Entry | Stomp 3.80.0 | XL 3.80.0 | XL NAM base | |
|---|---|---|---|---|
| 0 M4 app | 0xda890, e341727a | 0xde98c, 7fc2bdd0 | 0xe9ee0 | differs (other build of the same code) |
| 1 bootloader | 9e68cee9 | 62dbf202 | = XL | differs (image data only, NOTES) |
| **2 SHARC boot stream** | 0x77c98, 37fcca12 | **identical** | 0x7ddb0 | **verified** |
| **3 model DB** | 0xcadb4, 56980dc2 | **identical** | 0xf0d00 | **verified** |
| **4 model blobs / Blob 0** | 0xbfe3f8, 3cb59268 | **identical** | 0xde257c | **verified** |
| 5..9, 14 | | identical | | verified |
| 10..13 | | differ (XL data) | | not used by these features |

- So the SHARC code, registry (0x200000..), primitive table, model blobs and Entry 3 tables are byte-identical: nothing is shifted on the DSP side. **verified**
- The nam-lite and HXtra NAM kernels are the same: `nam_multi_kernel.asm` and `sasm.py` identical (MD5); `nam_multi.py` differs only by HXtra's `--slots 1` support. Both builds use `--mid-sweep`. **verified**
- HXtra's `kit_patch_amp.py` already carries the XL's Entry 0 table addresses (`E0_DEVICES[0x28d92230]`), and `patch_comp.py` says "HX Stomp or XL". **verified**
- **Dry runs on the XL NAM base (in memory)** with HXtra's own tools, unchanged:
  - `patch_click.add_click`: Entry 4 blob 865, Entry 3 model 865, Entry 0 preset ID 181 under Looper > Metronome, kernel 142 instructions at PM `0xe5386`, primitive `0x0128` @ `0x200050`. No error. **verified offline**
  - then `patch_comp.patch_comp` + `patch_dsp` (`HX_NAM_SLOTS=2`): the 12 compressor models get Mtr Pos/Dir/Size; wrappers for `0x271a` / `0x2719` / `0x2710` placed (stock process `0x8d9c9` / `0x8d342` found where expected). No error. **verified offline**
- What differs, so cannot be pointed at the XL as is: only HXtra's **M4 feature modules** (`tools/features/metronome.py`, `gr.py`, `src/m4/*.s`) and their framework (`tools/patch_menu.py`: Stomp caves and hooks). The port uses its own framework (`build_tap.py`), so those parts are re-done there with XL addresses (section 3).

## 2. SHARC memory on the XL NAM build

Injected LDR blocks of the XL NAM base vs stock (**verified**, `e2_blocks.py`):

| Block | Where | What |
|---|---|---|
| PM `0xc4ef8`, 0x448 instr. | Block 2 tail | NAM hot code (primitive `0x9c75` @ `0x200590` → `0xc4ef8`) |
| DM `0xc7ce0`, 0x31c words | Block 2 | staging buffers etc. Block 2 ends `0xc8000`: ~13 words left (HXtra resource-limits) |
| DM `0xe4850`..`0xe4a93`+ | Block 3 | globals, report, tables; 3 slots × 3824 words up to `b3_to = 0xe7c1e` |
| PM `0xe5414`, 0x136 instr. | Block 3 top | NAM cold code, normal word `0xe7e1e`.. |
| DDR2 `0x324500`, 0x7e6 words | external | tone-stack tables |

- Free room for DSP features (`tools/block3.py`, which computes it from the same `nam_multi.Layout`): **512 words at 3 slots** (`0xe7c1e..0xe7e1e`), 2,528 at 2 slots, 7,290 at 1. The XL base's cold code sits exactly at the `0xe7e1e` that Layout gives. **verified**
- Costs: Metronome 213 words (142 instructions, state in its own instance DM); GR meter 780 words (419 instructions + 150 DM). **verified** (block3.py)
- **Metronome fits beside the 3 NAM slots**, packed at the top of the room (PM `0xe5386`), NAM unchanged. **verified offline** (this is also HXtra's own Stomp config for `HX_CLICK=1`, verified on a Stomp).
- **GR meter does not fit beside 3 slots** (780 > 512; block3.py refuses). It needs NAM at **2 slots** (HXtra does the same for `HX_GR=1`). Metronome + GR = 993 words: fits at 2 slots. **verified offline**
  - Way out for 2 slots: rebuild the base with the kernel option `--slots 2` (nam-lite's `nam_multi.py` accepts it; its `build.py` hard-codes 3). The model's Entry 0/3/4 steps do not depend on the slot count. Cost: only 2 NAM blocks can play at once. **verified offline** (HXtra builds this way; 2-slot NAM verified on a Stomp)
  - Other ideas (GR control code in DDR2, the unused primitives' code) are HXtra hypotheses, untested. **unknown**
- Entry 2 partition (512 KiB): after Metronome + GR, 4,600 bytes left. **verified offline**
- Entry 3: XL base 0xf0d00 (= the Stomp default build). **Metronome alone takes it to 0xf10e4**, 12 bytes under 0xf10f0, the largest size the Stomp is known to load amps from (0xf3888 drops every amp and preamp). The XL's limit was never measured. **unknown**. With `patch_comp` after it, Entry 3 drops to 0xd976c (it moves the string section back to the stock place). **verified offline**

## 3. M4 side: XL addresses

Checked by bytes and disassembly on the stock XL Entry 0 (`verify_sites.py`, `find_xl.py`, `fspress.py`). None of these XL addresses is used by `build_tap.py` or `port/m4/*` (grep), so no hook conflict. **verified**

### Metronome (`metronome.s` + `features/metronome.py`): 15 addresses + 1 table, **14 verified, 1 likely, 1 new**

| What | Stomp | XL | |
|---|---|---|---|
| slot category load `ldrb.w r2,[sp,#0x10]` | 0x28dd3042 | 0x28ddba8a | verified (same bytes and next insns) |
| Bypass Assign redraw, scale | 0x28dbb352 | 0x28dbe3de | verified |
| Bypass Assign redraw, MIDI In | 0x28dbb644 | 0x28dbe6d0 | verified |
| knob refresh | 0x28dbbc64 | 0x28dbed08 | verified |
| turn down / up / past | 0x28dbc186 / c200 / c250 | 0x28dbf22a / f2a4 / f2f4 | verified |
| footswitch press looper test | 0x28dd11aa | **0x28dd8ff6** (map_all's 0x28dd9bba is wrong) | verified by context (same getter call, same `ldr r1,[r4,#0xc]`) |
| controller assign | 0x28ddf44c | 0x28de5114 | verified |
| block change | 0x28de02fc | 0x28de5fd4 | verified |
| assign's block-category call | 0x28dd84d8 → 0x28e0f064 | 0x28de06c0 → 0x28e1548c | verified |
| `BLOCK_CATEGORY` in metronome.s | 0x28e0f065 | 0x28e1548d | verified |
| LED colour lookup entry `subs r0,#4; cmp r0,#0x12` | 0x28db7e1c | 0x28dbaf14 | verified |
| block categories table (0x2c/record), Unknown 0x19 | 0x28e2815c | 0x28e2e5a8 (record 0x19 = Unknown, 0x0e = Volume) | verified |
| **XL-only** looper test `ldrb.w r3,[sp,#0x28]; cmp #0x12` | none | 0x28dcd076 (main-view code area) | new: check if it needs the stub too (likely the box drawing of a looper block) |
| Icon_Tempo, image add | Entry 7/8 | identical stock entries; build_tap already appends images | likely fine |

Also to check on the XL: how the port's 8-box main view draws a block of category 0x19 (box colour, icon). **unknown**

### GR meter (`gr_meter.s` + `features/gr.py`): 33 addresses, **~20 found, 6 corrected, 3 with no XL equivalent**

- Found (map_all high, several confirmed by NOTES): widget lock/unlock (unlock 0x28e2adf0 = build_tap's), init 0x28e2aea0, setPos 0x28e2aeb8, setSize 0x28e2aed0, setColor 0x28e2ad90, setVisible 0x28e2afc0, layer 0x28e2afd0, rect erase/draw stubs (0x28e2ad99 / 0x28e2ae11: **likely**, check ROM targets with stubs.py), repaint request 0x28dbb630 (**verified**, NOTES), GET_VALUE 0x28e25c70 (**verified**, NOTES), list heads A/B 0x281f55d0 / 0x281f5d7c, selected block 0x28df62bd, DSP model records 0x2844c5e8, second row 0x28e0d66c, its lock 0x28e0db89 / 0x28e0dba1 (**likely**: literal votes / callers).
- DSP frame receive callback literal: Stomp 0x28da6134 → **XL 0x28da90b4, same ROM callback 0x10001095**. **verified**. Frame layout comes from the SHARC side, identical. **likely**
- Corrected (map_all wrong or not applicable), from the XL view registrations (`views.py`, **verified**):
  - list A generic paint literal: **0x28d99af0** (holds 0x28d96565) — Stomp 0x28d96e38.
  - Edit view top half (list B 0x281285f0) paint literal: **0x28d99a38** (holds 0x28dc5939) — Stomp 0x28d96da0.
  - Edit view (list A): **0x28128568** (map said 0x28129e88) — Stomp 0x28128270.
  - The Stomp's Home view (list A, own paint 0x28dc8d39, ctor 0x28dc91d0) **does not exist on the XL**: the main view is list B **0x2812b5e8**, ctor call `bl 0x28dccb98` at **0x28d99834**, paint literal **0x28d99a44** (0x28dcc98d). **verified**
- No XL equivalent: the Home divider's four segments (0x2812a594, unresolved), the Home layout 0x28dc87cc (closest: label update 0x28dcc4b4, already hooked by the port), and the geometry itself (Middle/Top/Bottom positions were made for the Stomp's 6-box Home). The port's main view is already custom (8 boxes, chain row ~y 137..146, camera badge at (262, 237)), so the Home part of gr_meter.s must be **redesigned**, not re-addressed. **verified** (that it differs); new layout **unknown**
- Framebuffer: gr_meter.s writes column-major, 240 px tall; the XL box tables (y 74/150, badge y 237) fit 320×240. **likely** same.

## 4. Effort, risk, order

| | Metronome | GR meter |
|---|---|---|
| DSP + model side | **none to write**: run HXtra's `patch_click.py` on the NAM base, before `build_tap.py` | `patch_comp.py` as is, **but NAM rebuilt at 2 slots** (base pipeline change) |
| M4 side | ~12 hooks + 1 table record + 1 image, all XL addresses known (one new site to judge): **0.5–1 day** | Edit-view part: re-address (~1 day). Main-view part: new layout on the port's custom screen, ~800 lines of module touched: **2–4 days**, several RAM runs |
| Risk | **low**. Audio kernel unchanged from the Stomp (worked first time there). Entry 3 at 0xf10e4 vs the XL's unknown limit is the main unknown (test: amps still listed). Without the M4 part the block plays but shows as a grey "Unknown/Looper" block and cannot take a footswitch | **medium–high**: loses the 3rd NAM slot; HXtra issue #84 (freeze of a near-limit preset) applies the same; wrappers enter every compressor core; widget/framebuffer drawing on a heavily hooked view |

**RAM-run test**: `hxf_ram.py plan` overlays every entry that differs from stock (sector by sector), so Entries 2/3/4 (DSP code, models) **are** served in a RAM run. **verified on unit**: the NAM base + build_tap (test 8 onward) plays NAM from RAM. Caveat (NOTES): on the XL the loader's own eMMC init fails, so the stock-sector check is skipped: the unit must have stock XL 3.80.0 installed. Saves made in a RAM run do not survive a power cycle (NOTES test 38).

**Safest order**
1. Metronome audio only: NAM base → `patch_click.py` → `build_tap.py`, RAM run. Check: amps and NAM still in the browser (Entry 3 size), Looper > Metronome clicks at the tempo, NAM ×3 still plays.
2. Metronome M4 (teal block, Metronome category, assign/LED stubs incl. XL 0x28dd8ff6, check 0x28dcd076).
3. 2-slot NAM base alone (kernel `--slots 2`), RAM run: NAM ×2 plays, a 3rd is refused as designed.
4. GR DSP + knobs (`patch_comp.py`, after patch_click, before build_tap), meter M4 off: knobs show, comps sound stock, a heavy preset with 3-Band Comps loads.
5. GR Edit-view lights, then a main-view position agreed with the user.
