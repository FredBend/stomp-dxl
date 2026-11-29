# More snapshots: Stomp 3.80.0 -> HX Stomp XL 3.80.0 map

Disassembled offline with capstone on Entry 0 of both stock files (2026-11-28). "verified" = the XL code was read and matches the Stomp code
instruction for instruction (apart from the offsets/bounds noted). "likely" = matched by structure but a detail is still open. Byte searches
used the first 8..26 bytes of the Stomp function; each matched exactly once on the XL.

## Command Center (item 12, the priority)

### 12a. Object, slots, snapshot action

| What | Stomp | XL | Evidence | Conf. |
|---|---|---|---|---|
| CC getter | 0x28d96094 -> 0x281252b8 | **0x28d98c24 -> 0x28125340** | `ldr r0,[pc,#0]; bx lr; .word` | verified |
| Slots | 13: Instant 0..5, FS1..5 = 6..10, EXP 11..12 | **16: Instant 0..5, FS1..8 = 6..13, EXP 14..15** | XL defaults 0x28deb0c8: `sub.w sb,r6,#6; cmp.w sb,#7` (Stomp `#4`); parser clears types `strd [fp,#0x74],[fp,#0x7c]` (16 B) and params `memset(cc+0x84, 0, 0x70)` | verified |
| Slot type byte | cc+0x74+s | cc+0x74+s | getter XL 0x28dec634 | verified |
| Slot params (7 B) | cc+0x81+7s | **cc+0x84+7s** | getter XL 0x28dec71c `ldrb.w r0,[r0,#0x84]`; setter XL 0x28dec72c (raw store, no clamp) | verified |
| Snapshot type | 15 (params: 1 Behavior, 2 Press, 3 Release) | 15, same | kinds row XL 0x28e4383c+7*15 = `00 1d 18 19 16 16 00` (same as Stomp) | verified |
| Snapshot action fn (cc, slot, which) | 0x28de59a8 | **0x28deb83c** | byte at cc + 7*slot + 0x84 + (which ? 2 : 3): which!=0 -> Press (p2), 0 -> Release (p3) | verified |
| Action byte meaning | 0 none, 1 next, 2 prev, 3..5 snap 1..3 | **0 none, 1 next, 2 prev, 3..6 snap 1..4** | knob max 6 (below); `subs r1,r4,#3` -> select | verified |
| Range check in action fn | none | **none**: 3..255 -> select(byte-3) | XL 0x28deb85e..0x28deb86c | verified |
| select call, snapshot k (byte >= 3) | 0x28de59d8 b.w | **0x28deb86c b.w 0x28de8dcc** | `bl mgr; subs r1,r4,#3; uxtb; pop; b.w select` | verified |
| select call, next/prev | 0x28de59fc (next), 0x28de5a1e (prev) | **0x28deb890 (shared by next and prev)** | next: cur+1, `cmp r0,#3` le else 0; prev: cur-1, 0 -> 3 (`movs r1,#3`), both `b 0x28deb882` | verified |
| current reads in action fn | 0x28de59e0, 0x28de5a08 | 0x28deb874 (next), 0x28deb89c (prev) | `bl 0x28de958c` | verified |
| Callers of action fn | 0x28de5e34 (fire 0x28de5cd4), 0x28dd1f2c | **0x28debcbc** (fire 0x28debb5c, type 15 when Behavior [cc+0x85+7s] is 0 or 1, which = state), **0x28dda492** (which=0, release side when Behavior==1) | callers list | verified |

Consequence: a Press/Release byte of 7..10 reaches select(4..7). XL select rejects > 3 (`cmp.w fp,#3; bhi` -> unlock, return -46), but
before the bound check it already ran `0x28df668c(index)` and `0x28e084c0(preset,0,1,0)` and took/released the lock (same as Stomp).
So the hook must be on 0x28deb86c (or in the action fn) and handle 4..7 itself without passing them to stock select.

### 12b. On-device editor (the Press/Release value knob)

| What | Stomp | XL | Evidence | Conf. |
|---|---|---|---|---|
| Param kinds table (7 B/type) | 0x28e3d10c | **0x28e4383c** | literal of XL 0x28dec6f0 (kind getter (cc,type,param)) | verified |
| Kind range table (4 B/kind: min, max, resettable, default) | 0x28e3c6f0 | **0x28e42e20** | literal of XL 0x28dec700 / 0x28dec70c (min/max getters) | verified |
| Press range (kind 0x18) | 0x28e3c750: `00 05 01 01` | **0x28e42e80: `00 06 01 01`** (max 6, default 1 = Next) | | verified |
| Release range (kind 0x19) | 0x28e3c754: `00 05 01 00` | **0x28e42e84: `00 06 01 00`** (max 6, default 0 = None) | | verified |
| Other users of kinds 0x18/0x19 | type 15 only | type 15 only | scanned all type rows | verified |
| Knob step fn (cc, slot, type, param, delta@sp) | 0x28de5574 | **0x28deb408** | new = cur+delta, clamped to [min,max] from range table, stored at cc+0x84+7s+p | verified |
| Step callers | 0x28dbd71a (UI knob), 0x28e1b93c (HX Edit 0x44) | **0x28dc07ce** (UI), **0x28e21da4** (HX Edit 0x44) | | verified |
| Reset-to-default fn | 0x28de56ec | ~0x28deb580 region (range ref 0x28deb648) | uses range byte 2/3 | likely |
| Value text fn (view, row) | 0x28dbcf28 | **0x28dbffcc** | tbb on kind-1 at XL 0x28dc0060; kinds 0x18/0x19 -> **0x28dc00d6** | verified |
| Press/Release text | 1 "Next", 2 "Prev", 0 "None", else `"SNAP 1" + 7*(v-3)` | same code at **0x28dc00d6..0x28dc00f2**: `ldr r1,=0x28e40b78; subs r6,#3; rsb r6,r6,r6,lsl#3; add r1,r6` | | verified |
| "SNAP n" strings (7 B each) | 0x28e3a5b0: SNAP 1..3 | **0x28e40b78: "SNAP 1".."SNAP 4"**, then unrelated data | no room for 5..8; v 7..10 would print garbage -> hook 0x28dc00e2 (or the strcpy 0x28dc00ee) | verified |
| "Next"/"Prev" | 0x28e3a290 / 0x28e3a298 | 0x28e4084c / 0x28e40854 | literal pool 0x28dc0244 / 0x28dc0238 | verified |

To offer 1..8 on the knob: patch byte 1 of XL 0x28e42e80 and 0x28e42e84 from 0x06 to 0x0a (values 7..10 = snapshots 5..8), plus a text
hook for v >= 7. Note the Home/main-view footswitch label for an FS slot of type 15 also uses this value (12e below).

### 12c. Preset file

| What | Stomp | XL | Evidence | Conf. |
|---|---|---|---|---|
| CC section | preset section 5, read at 0x28deb71c | (same flow in XL load 0x28df1528) | `movs r1,#5; bl SECTION_READ` | likely (XL site not listed) |
| CC parser (cc, buf, len, legacy) | 0x28de6f48 (callers 0x28deb2cc, 0x28deb8e6) | **0x28decf80** (callers 0x28df130c, 0x28df191c) | byte match; msgpack map key 0 = types, key 1 = params | verified |
| Parser on values | stores each param byte as read: `bl 0x28dae404` (msgpack int) then `strb` (or memcpy of a bin/str blob); **no range table reference, no clamp**. Only the legacy flag (4th arg) remaps types/param indices (0x28de722c/0x28de723c) | same code | range table xrefs are only defaults/step/reset/set-type fns | verified (Stomp), XL by byte match |
| CC writer (cc, stream, raw) | 0x28de6dfc, called from serializer 0x28deadf2 | **0x28dece08** | map(2): key 0 types (str 16 B on XL, 13 on Stomp, or array of uint8), key 1 params (str16 0x70 B on XL, 0x5b on Stomp, or arrays of 7 `cc` uint8) - raw bytes, no clamp | verified |

So a Press value 7..10 survives save/load on the device unchanged. Stock HX Edit: not testable offline; it sends params with 0x31/0x43
(raw, unclamped) or 0x44 (clamped to max 6) - see 12d. A value written by HX Edit's own UI would be limited by HX Edit's model, unknown.

### 12d. HX Edit commands touching CC params

| Cmd | Stomp handler | XL handler | What | Conf. |
|---|---|---|---|---|
| 0x31 | 0x28e1b858 (reg. 0x28e1dad0) | **0x28e21cc0** (reg. lit 0x28e23f24) | set slot [0x10] type [0x11] (0x28de6a18), then count [0x12] params from [0x13..] with the raw setter (XL call 0x28e21cfa) - **no clamp** | verified |
| 0x43 | 0x28e1c800 | **0x28e22c50** | same shape, raw setter (XL 0x28e22c8a) | verified |
| 0x44 | 0x28e1b8fc | **0x28e21d64** | one param: slot [0x10], type [0x11] must match, value [0x13], param [0x18]; goes through the step fn with delta = value - cur -> **clamped to the range max** | verified |

### 12e. Display of a type-15 FS command (Home/main view label)

| What | Stomp | XL | Evidence | Conf. |
|---|---|---|---|---|
| Label fn (view, k) | 0x28dc7288 | **0x28dcc2b0** | type 15: Press (p2), or Release (p3) if Press is 0; 1 -> 0x28dca998(view,k,7), 2 -> (..,8), else **tail 0x28dcc342 b.w 0x28dcba40(view, k, v-3)** | verified |
| Snapshot box painter (view, k, snap) | (Stomp did it inline) | **0x28dcba40** | reads record `snap` via 0x28de8dbc/0x28de96d0/0x28de96e0 (no bound) and images `[0x28e41454 + 4*snap]` (current) / `[0x28e41434 + 4*snap]` | verified |

With snap 4..7 the painter reads past the 4 records and past the 4-entry image tables: must be hooked (b.w at 0x28dcc342, or the
painter itself).

## 1. Snapshot manager

| Field | Stomp | XL | Evidence | Conf. |
|---|---|---|---|---|
| Manager object | 0x2812c630 (getter 0x28d960a4) | **0x2812d46c** (getter 0x28d98c34) | getter literal | verified |
| Lock | +4 | +4 | RECORD_INIT `adds r7,r0,#4` -> lock 0x28e2ae80 | verified |
| Records | 3 x 0x260 at +0xc | **4 x 0x278 at +0xc** (end +0x9ec) | select `mov.w r3,#0x278; mla r3,r3,fp,r4`; parser `add.w r5,r7,#0xc` | verified |
| 5 words of 0x01010101 after records | +0x72c..0x73f | +0x9ec..0x9ff | parser XL 0x28dea15e | verified |
| Controller count | +0x741 | **+0xa01** | copy XL 0x28de6fc6 | verified |
| Footswitch-entry count | +0x742 | **+0xa02** | copy XL 0x28de7016 | verified |
| Current | +0x743 | **+0xa03** | getter XL 0x28de958c | verified |
| Previous | +0x744 | **+0xa04** | select XL 0x28de8e2e | verified |
| Busy (select returns 0) | +0x9a9 | **+0xc81** | select XL 0x28de8dd4 | verified |
| Other select flags | +0x9a8, +0x9aa | +0xc80, +0xc82 | select | verified |
| Rec: block states | +0 .. (0x14 bytes copied as 5 words) | same | copy | verified |
| Rec: controllers | 64 x 7 B at +0x28 (init key 0x40) | **same** (64 x 7 at +0x28) | init loop to +0x1c0+0x28 | verified |
| Rec: footswitch entries | 11 x 9 B at +0x1e8 (init key 0x0d) | **14 x 9 B at +0x1e8 (init key 0x10)** | init XL 0x28de71fa..0x28de7230 | verified |
| Rec: valid | +0x24b | **+0x266** | copy sets `strb #1,[r4,#0x266]`; select tests mgr+0x272+0x278*i | verified |
| Rec: +0x24c (renamed) | +0x24c | **+0x267** | init `strh` zeroes 0x266/0x267; 0x28de96e0 reads it | verified |
| Rec: word | +0x250 | **+0x268** | | verified |
| Rec: byte (colour?) | +0x254 | **+0x26c** | 0x28de8dbc reads mgr+0x278+0x278*i | verified |
| Rec: name (11 B) | +0x255 | **+0x26d** (to 0x278) | init strncpy(rec+0x26d, name, 11) | verified |

HXtra constant changes: REC 0x278, CUR 0xa03, PREV 0xa04, BUSY 0xc81, CONTROLLERS 0xa01, SWITCHES 0xa02, switch-entry cap 14 (snaps_match
uses 11), record count 4 (snaps loops, `3 * REC`, FILE_LEN = 8 + 4*0x278 if the bank keeps 4 records).

## 2. Select

Stomp 0x28de2f90 -> **XL 0x28de8dcc** [verified]. Busy check `ldrb r5,[r0,#0xc81]; cbz` (busy -> return 0). Bound `cmp.w fp,#3; bhi.w 0x28de950c`
(Stomp `#2`), the out-of-range path sets +0xc80=0, unlocks, returns -46; it runs after the pre-calls and lock noted in 12a.
Same index as current -> 0x28de9234: GET_VALUE 0x4c; if [sp+0x5c]==2 one path, else GET_VALUE 0x67 and if set swaps cur/prev
(`ldrb r3,[r4,#0xa03]; ldrb fp,[r4,#0xa04]; strb fp,[..#0xa03]; strb r3,[..#0xa04]`) - identical to Stomp.

## 3. Record init / copy

| | Stomp | XL | Conf. |
|---|---|---|---|
| RECORD_INIT (mgr, rec, name) | 0x28de14b4 | **0x28de718c** (map_all 0x28de718d agrees) | verified |
| record copy (mgr, to, from, with_name) | 0x28de12d4 | **0x28de6fac** | verified |
| Copy Snaps (mgr, to, from) | 0x28de17c0 (bound `cmp #2` each) | **0x28de7520** (`orrs r2,r1; cmp r2,#3`) | verified |
| Swap Snaps | 0x28de1888 | **0x28de75e4** (caller 0x28dd201a) | verified |

## 4. memcpy / memset

MEMCPY stub Stomp 0x28e24c78 -> **XL 0x28e2af78** (both `ldr.w pc` to ROM 0x10001255). MEMSET Stomp 0x28e24b78 -> **XL 0x28e2afb8**
(ROM 0x10001329). Used by XL copy at 0x28de7002/0x28de704c. [verified]

## 5./6. Footswitch select tail calls and current reads (XL dispatch 0x28dd9504)

| Stomp | XL | Notes | Conf. |
|---|---|---|---|
| 0x28dd1640 b.w select (func 14, 7, 8) | **0x28dd9776 b.w select** - func 7 next (via `b 0x28dd9770`) and func 8 prev | | verified |
| (func 14 also via 0x28dd1640, index = switch) | **func 14 = 0x28dd985c: 0x28dddf4c(fsfuncs, k, &idx) reads the snapshot index from the function array byte +5+2k, then `bl` select at 0x28dd987c** (not a tail call; afterwards GET_VALUE 0x43 and 0x28dd9334) | snaps_select's `bx r12` works for a bl too | verified |
| func 13 | XL func 13 = 0x28dd980e is something else (not a select) | the brief's "13/14" is only 14 | verified |
| NEXT_CUR 0x28dd1628 | **0x28dd992a** (`bl 0x28de958c`, then `adds r0,#1; cmp r0,#3; it le; uxtble r5,r0`) | | verified |
| PREV_CUR 0x28dd16dc | **0x28dd975a** (`subs r1,r0,#1; cmp r0,#0; beq 0x28dd9a86` -> `movs r1,#3`) | | verified |
| Action fn sites 0x28de59d8 | 0x28deb86c (+ 0x28deb890 for next/prev) | see 12a | verified |

## 7. MIDI CC 69 (handler Stomp 0x28d9b120 -> XL 0x28d9df8c, same prologue)

| Stomp | XL | Conf. |
|---|---|---|
| CC_RANGE 0x28d9b5a2 `cmp r1,#2` (02 29), `bls` | **0x28d9e390 `cmp r1,#3` (03 29), `bls.w 0x28d9e4e6`** | verified |
| CC_SELECT 0x28d9b5de b.w select | **0x28d9e3d0** | verified |
| CC_VALUE_CALL 0x28d9b63a (mgr getter) | **0x28d9e4e6** | verified |
| CC_WRAP next (cur>1 -> 0) 0x28d9b676 | **0x28d9e5b2** (XL tests `cmp r3,#2; bhi` -> wrap to 0) | verified |
| CC_WRAP prev (cur==0 -> 2) 0x28d9b6d8 | **0x28d9e5c2** (`movs r1,#3`) | verified |

Values 8 = next, 9 = previous on both; so CC values 0..7 for snapshots 1..8 still fit below 8 (`cmp r1,#7`).

## 8. Preset snapshot parse / write

| | Stomp | XL | Conf. |
|---|---|---|---|
| PARSE (push.w {r4-r11,lr} = 2de9f04f) | 0x28de42c4 (callers 0x28deb34a, 0x28deb862) | **0x28dea140** (callers 0x28df138a, 0x28df189a); clears 0x9ec..0x9ff, `strh [r7,#0xa01]`, `strb [r7,#0xa03]` | verified |
| snapshot writer | 0x28de3c9c | **0x28de9b08** | verified |
| writer callers | 0x28dea9fa, 0x28deaf36 | **0x28df0a3a, 0x28df0f76** | verified |
| serializer 1 (2de9f041) | 0x28dea8c4 | **0x28df0904** | verified |
| serializer 2 (2de9f04f) | 0x28deacf4 | **0x28df0d34** | verified |
| HX Edit save caller of serializer 2 | 0x28e1c5b2 | **0x28e22a02** | verified (callers list) |

## 9. preset_keys.s

| | Stomp | XL | Conf. |
|---|---|---|---|
| SERIALIZE | 0x28deacf5 | **0x28df0d35** | verified |
| TOC_WRITE | 0x28deabdd | **0x28df0c1d** | verified |
| SECTION_READ | 0x28def9a9 | **0x28df59e1** | verified |
| PRESET getter | 0x28d92a99 (`b.w 0x28e0eb84`) | **0x28d95249** (`b.w 0x28e14fac`) | verified |
| PRESET_FLAG | 0x28e026f1 | **0x28e08811** (identical body) | verified |
| Site: serializer call (pk_serialize) | 0x28df20f2 | **0x28df820a** | verified |
| Site: TOC 2nd write (pk_toc) | 0x28df210a | **0x28df8222** (1st is 0x28df8202) | verified |
| Site: section 10 read (pk_section) | 0x28deb53c | **0x28df157c** (`movs r1,#0xa`, max 0x5000) | verified |
| Serializer key count | 0x28dead0e `add.w r3,r0,#9` | **0x28df0d4e** same | verified |

## 10. UI

| | Stomp | XL | Conf. |
|---|---|---|---|
| TEXT renderer | 0x28db7aa4 (82b0 2de9f04f) | **0x28dbab9c** same bytes | verified |
| Font list | literals 0x28db75c4.. : hx21_regularFont, hx28_boldFont, hx28_lightFont, hx35_boldFont, hx41_lightFont | **0x28dba6bc..** same order (hx28_boldFont lit 0x28dba6c0) | verified (same index 2 that more_snapshots.s passes) |
| FILL (ROM) | 0x100017e9 | **not verifiable from Entry 0**: no stub, literal or word 0x100017e9 in either image. Below 0x10002100, where ROM stub targets are equal on both; memcpy/memset ROM targets equal | likely, unverified |
| Snapshot-mode footswitch box images | (Stomp: LABELS widgets 0x2812a4bc) | **0x28dcba40(view, k, snap)**: image IDs from `[0x28e41454 + 4*snap]` if snap is current, else `[0x28e41434 + 4*snap]`; also tables 0x28e41444 (Medium), 0x28e41464 (SelMedium) | verified |
| Image tables | | 0x28e41434: Play_Snapshot1..4 (317,357,80,423); 0x28e41444: ..Medium (5,313,381,87); 0x28e41454: ..Sel (49,65,134,164); 0x28e41464: ..SelMedium (177,460,210,432). No Play_SnapshotN "Long" images exist (only SnapshotUp/Down Long) | verified |
| Top snapshot icon | ICON 0x2812ade8 | main view 0x2812b5e8 + 0x14, images by 0x28dca8f0 (given) | given |

## 11. HX Edit snapshot command

| | Stomp | XL | Conf. |
|---|---|---|---|
| 0x58 select snapshot (`select(mgr, [r1+0x10])`) | 0x28e1bfc4, registered 0x28e1e2c0 | **0x28e2242c**, registered at lit 0x28e246ec (`movs r0,#0x58`) | verified |
| 0x5a / 0x5b | 0x28e1c0a4 (regs 0x28e1e350/0x28e1e374) | **0x28e2250c** (lits 0x28e2477c / 0x28e247a0) | verified |

## Not found / open

- FILL ROM address on the XL: not provable from Entry 0 (see 10).
- XL addresses of the top view / Home paint literals (TOP_PAINT_LIT, HOME_PAINT_LIT) and LABELS were not part of this pass.
- Stock HX Edit's own handling of Press/Release values 7..10 (its editor UI) cannot be checked offline; the device keeps them.
