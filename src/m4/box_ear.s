@ box_ear.s - footswitches whose Command Center Snapshot command calls two snapshots (Press and Release both a snapshot,
@ not the same one; user, 2026-12-02). Included by box_grid.s.
@ - Their LED and box show the current snapshot when it is one of the two (stock: always the Press one): tc_snap_press
@   in place of the Press reads of the LED refresh (0x28dd81c6) and the box label (0x28dcc324); FS7 / FS8 (box_extra.s
@   tc_snap_cmd_val) the same.
@ - Grid mode: a folded corner at their box's top right (camera.py ear(), 10 x 10, opaque), an image widget per box
@   (boxes 0..5 = FS1..FS6, 6 and 7 = the extra boxes FS7 / FS8). Shown or hidden on each label update (tc_extras);
@   painted after the boxes, and again whenever its box is.

.equ CC_VALUE,  0x28dec71d          @ (cc, slot, parameter) -> its value
.equ EAR_ID,    CAMI_BASE + CAM_COLOURS + 1 @ camera.py ear(): after the 11 cameras
.equ EAR_SET,   0xf5                @ Extra Features > Corners Size (menu_xl.py): 0 Large, 1 Medium, 2 Small (ear_widths,
                                    @ camera.py EAR_SIZES; user, 2026-12-03: seen from afar, the names guessed, the box
                                    @ colours confirming; 10 px until test 157, 14..20 in 158..161)
.equ EAR_SET_N, CAM_COLOURS + 1     @ pictures per size: the top one, per colour then grey (test 219: ear_next_col; the
                                    @ bottom ones, 1 + 24 then dimmed in tests 158..168, gave way to the bars in test 169;
                                    @ tc_ear_hold's picture numbers still tell the colour, EAR_ID + 1 + ..., never shown)
.equ EAR_NODE,  0x24                @ an ear: image widget, its node
.equ EAR_SZ,    0x4c
.equ EARS_N,    16                  @ 0..7 top right (several snapshots), 8..15 bottom right of FS1..FS8 (the hold
                                    @ toggles its virtual twin FS9..FS14's blocks: user, 2026-12-02)

.thumb_func
.global tc_snap_press
tc_snap_press:                      @ (cc, slot, 2) -> the Press value, or the current snapshot's when the switch calls it
    push {r4, lr}                   @ from some snapshot
    mov r4, r1
    ldr r3, =CC_VALUE
    blx r3
    mov r1, r4
    bl tc_snap_shown
    pop {r4, pc}

tc_snap_shown:                      @ (value, CC slot) -> the value shown: a snapshot (3..10) value stays the one the switch
    cmp r0, #3                      @ calls next (stock: dim, its colour), unless the current snapshot is one this switch
    blo 9f                          @ calls from some snapshot (HX Edit: a value per snapshot): then the current one (lit)
    push {r0, r4, r5, lr}
    mov r5, r1
    ldr r3, =SNAP_MANAGER
    blx r3
    mov r4, r0
    mov r1, r5
    bl snaps_fs_set                 @ (snaps.s)
    mov r5, r0
    mov r0, r4
    bl snaps_cur_abs                @ 0..7
    lsr.w r1, r5, r0
    tst r1, #1
    it ne
    addne r1, r0, #3
    pop {r0, r4, r5, lr}
    it ne
    movne r0, r1
9:  bx lr

tc_ear_multi:                       @ (k 0..7) -> r0 1 when footswitch k + 1 (CC slot 6 + k) calls two snapshots or more
    push {r4, lr}                   @ (from its snapshots: HX Edit's value per snapshot)
    mov r4, r0
    ldr r3, =CC_GET
    blx r3
    cbz r0, 8f                      @ (no Command Center yet)
    adds r1, r0, r4
    ldrb.w r1, [r1, #0x74 + 6]
    cmp r1, #CC_SNAPSHOT
    bne 8f
    ldr r3, =SNAP_MANAGER
    blx r3
    adds r1, r4, #6
    bl snaps_fs_set
    subs r1, r0, #1                 @ two bits or more: x & (x - 1) != 0
    ands r0, r1
    it ne
    movne r0, #1
    pop {r4, pc}
8:  movs r0, #0
    pop {r4, pc}

.equ EAR_L_ID, EAR_ID + 3 * EAR_SET_N   @ camera.py camera_images: the top left corners, per size, per colour then grey
ear_left_pic:                       @ (k 0..7) -> r0 its top left corner's picture (Large; tc_ear_update adds the size's
    push {r4, lr}                   @ offset), 0 none: FS k + 1 cycles, its hold calling a snapshot (test 306; back in
    cmp r0, #6                      @ test 310, user: corners, the virtual bar too much on the screen)
    bhs 8f
    bl cy_target                    @ (long_press.s)
    adds r1, r0, #1
    beq 8f
    mov r4, r0
    ldr r3, =SNAP_MANAGER
    blx r3
    mov r1, r4
    bl snaps_colour_abs
    subs r0, #1
    cmp r0, #CAM_COLOURS
    it hs
    movhs r0, #CAM_COLOURS
    movw r1, #EAR_L_ID
    add r0, r1
    pop {r4, pc}
8:  movs r0, #0
    pop {r4, pc}

ear_two_out:                        @ (k 0..5) -> r0 1 when FS k + 1's cycle has two snapshots, the current one not one of
    push {lr}                       @ them (test 310)
    movs r1, #0
    bl ear_two
    pop {pc}

ear_two_in:                         @ (k 0..5) -> r0 1 when FS k + 1's cycle has two snapshots and the current one is one
    movs r1, #1                     @ of them (test 307)
ear_two:                            @ (k, 1 in / 0 out)
    push {r4, r5, r6, lr}
    mov r6, r1
    mov r4, r0
    ldr r3, =SNAP_MANAGER
    blx r3
    mov r5, r0
    adds r1, r4, #6
    bl snaps_fs_set
    mov r4, r0
    subs r1, r0, #1                 @ x & (x - 1): one bit left
    ands r1, r0
    subs r2, r1, #1
    ands r1, r2
    cbnz r1, 8f
    mov r0, r5
    bl snaps_cur_abs
    lsr.w r0, r4, r0
    and r0, r0, #1
    eors r0, r6                     @ (in: 1 when in it; out: 1 when not)
    eor r0, r0, #1
    pop {r4, r5, r6, pc}
8:  movs r0, #0
    pop {r4, r5, r6, pc}

ear_next_col:                       @ (k 0..7) -> r0 the colour 0..9 (the screen palette, tc_snap_cam's) of the snapshot
    push {r4, r5, lr}               @ that follows, in footswitch k + 1's cycle, the one its box shows: the current one
    adds r4, r0, #6                 @ (lit), else the one its next press calls (dim); that snapshot's own entry tells
    ldr r3, =CC_GET                 @ (test 223, user: the corner one step ahead of the box). 10: none, or no colour
    blx r3
    cbz r0, 8f
    movs r1, #7
    mla r1, r1, r4, r0
    ldrb.w r0, [r1, #0x84 + 2]      @ the live Press, else Release (3..10 = snapshot 1..8)
    cbnz r0, 1f
    ldrb.w r0, [r1, #0x84 + 3]
1:  mov r1, r4
    bl tc_snap_shown                @ the box's: the current one while the switch calls it
    subs r5, r0, #3
    cmp r5, #8
    bhs 8f                          @ (unsigned: none, next, previous wrap high)
    ldr r3, =SNAP_MANAGER
    blx r3
    mov r1, r4
    mov r2, r5
    bl snaps_fs_val                 @ (snaps.s) what a press calls from there
    subs r4, r0, #3
    cmp r4, #8
    bhs 8f
    ldr r3, =SNAP_MANAGER
    blx r3
    mov r1, r4
    bl snaps_colour_abs             @ (snaps.s) its bank's record
    subs r0, #1
    cmp r0, #CAM_COLOURS
    it lo
    poplo {r4, r5, pc}
8:  movs r0, #CAM_COLOURS
    pop {r4, r5, pc}

.equ EAR_TONE,  0x28d95249          @ () -> the tone
.equ EAR_BLOCK_CAT, 0x28e15515      @ (tone, block, 1, &category): the box fill's block category read (0x28dcc14a)
.equ EAR_CATS,  24                  @ categories with a box colour (camera.py ear_bottoms(), from table 0x28e411f4)
.equ EAR_UNKNOWN, 0x19              @ the Metronome's category: Volume's (0x0e) colour, as metronome_xl.s does
.equ EAR_VOLUME, 0x0e
.equ EAR_SNAP_CAT, 32               @ (test 308) a cycle's bar: "category" 32 + the snapshot its hold calls (0..7):
.equ EAR_SNAP, EAR_ID + 2 + EAR_SNAP_CAT    @ flash.s tc_cat_colour gives its colour, bar_abbr its number
.equ EAR_SNAP_ANY, EAR_SNAP + 8     @ tc_ear_hold's kept answer: worked out live (the snapshot changes)

tc_ear_hold:                        @ (k 0..7) -> r0 its bar's picture (below), or for FS1..FS6 that cycle (test 305, user
    push {r4, r5, r6, lr}           @ 2026-12-07 / 12-10: their hold calls the previous snapshot, long_press.s cy_hold; test
    mov r4, r0                      @ 308: on the virtual bar, kind 3) EAR_SNAP_ANY: tc_ear_hold_c then gives the live
    bl ear_hold_twin                @ snapshot (EAR_SNAP + it), or (test 309, user: a cycle of two, the current one in it,
    mov r6, r0                      @ the hold the same as the click) the twin's bar, kept here (tc_hold_twin)
    cmp r4, #LP_VIRTUAL
    bhs 7f
    mov r0, r4
    bl tc_ear_multi
    cbz r0, 7f
    adr.w r1, tc_hold_kb            @ (test 310, user: the virtual bar too much on the screen, back to the corners: no bar
    movs r0, #0                     @ for a switch that cycles, its twin ignored; the kind 3 bar, tc_hold_twin and
    strh.w r0, [r1, r4, lsl #1]     @ EAR_SNAP_ANY left unused)
    movs r6, #0
7:  mov r0, r6
    pop {r4, r5, r6, pc}

ear_hold_twin:                      @ (k 0..7) -> r0 its bottom corner's picture, 0 for none: FS k + 1's hold toggles
    push {r4, r5, r6, lr}           @ blocks (its virtual twin FS k + 9, MIDI CC 20 + k, has one, and its press is held back
    sub sp, #8                      @ for a hold, long_press.s); the fold in the first block's box colour (user, test 131)
    mov r4, r0
6:  mov r0, r4
    bl lp_named                    @ (long_press.s) FS7 / FS8: only with their Hold set to FS15 / FS16 (test 176)
    cmp r0, #0
    beq 8f
    mov r0, r4
    movs r1, #1                     @ [sp + 4] its kind for tc_ear_state: 1 a bypass, 2 only a parameter
    str r1, [sp, #4]
    adds r0, #20                    @ (long_press.s LP_CC, defined after this file)
    bl lp_cc_block
    adds r1, r0, #1
    bne 7f
    adds r0, r4, #20                @ no bypass on it: a block's parameter, its block's colour (user, 2026-12-03)
    movs r1, #0
    bl lp_cc_node
    adds r1, r0, #1
    beq 8f
    movs r1, #2
    str r1, [sp, #4]
7:
    mov r6, r0                      @ r6 the block
    adr.w r1, tc_hold_kb            @ (kept with the picture: tc_ear_state reads the state without the controllers' lock
    add.w r1, r1, r4, lsl #1        @ for a bypass)
    ldr r2, [sp, #4]
    strb r2, [r1]
    strb r6, [r1, #1]
    bl tc_obj_get                   @ (box_grid.s) the footswitch object, as lp_eligible wants it in r5
    cbz r0, 8f
    mov r5, r0
    mov r0, r4
    bl lp_eligible
    cbz r0, 8f
    movs r0, #0xff                  @ (no category read: grey)
    strb r0, [sp]
    ldr r3, =EAR_TONE
    blx r3
    mov r1, r6
    movs r2, #1
    mov r3, sp
    ldr r12, =EAR_BLOCK_CAT
    blx r12
    ldrb r0, [sp]
    cmp r0, #EAR_UNKNOWN
    it eq
    moveq r0, #EAR_VOLUME
    cmp r0, #EAR_CATS
    ite lo
    addlo r0, #2                    @ EAR_ID + 2 + category
    movhs r0, #1                    @ EAR_ID + 1: grey
    movw r1, #EAR_ID
    add r0, r1
    b 9f
8:  movs r0, #0
9:  add sp, #8
    pop {r4, r5, r6, pc}

.equ HOLD_LOAD_US, 1500000          @ a preset load's footswitch applies: within this long
tc_ear_hold_c:                      @ (k 0..5) -> tc_ear_hold's answer, worked out for the six at once and kept until the
    push {r4, r5, lr}               @ next preset load (snaps.s tc_parse_entry -> tc_ear_stale). Test 148: 33 ms an update
    mov r4, r0                      @ on a preset with six twins (the controllers' lock, busy at a snapshot change, and each
    adr.w r5, tc_hold_ok            @ switch's blocks through the tone); the footswitch apply runs at snapshot changes too
    bl lp_cc_sign                   @ (long_press.s) the virtual footswitches' assignments, read without a lock: changed (in
    ldr r1, [r5, #4 + 20]           @ HX Edit, on the unit), worked out again (RC5/RC6: shown only at the next preset load)
    str r0, [r5, #4 + 20]
    cmp r0, r1
    it ne
    movne r1, #0
    it ne
    strbne r1, [r5]
    ldrb r0, [r5]
    cbnz r0, 3f
    push {r4}
    movs r4, #0
2:  mov r0, r4
    bl tc_ear_hold
    add.w r1, r5, #8
    strh.w r0, [r1, r4, lsl #1]
    adds r4, #1
    cmp r4, #8                      @ (FS7 / FS8 too: test 176)
    blo 2b
    pop {r4}
    movs r0, #1
    strb r0, [r5]
3:  add.w r1, r5, #8
    ldrh.w r0, [r1, r4, lsl #1]
    movw r1, #EAR_SNAP_ANY          @ (test 308) a cycle: the snapshot its hold calls now, its bar kind 3
    cmp r0, r1
    bne 9f
    mov r0, r4
    bl cy_target
    adr.w r1, tc_hold_kb
    adds r2, r0, #1
    beq 8f
    movs r2, #3
    strh.w r2, [r1, r4, lsl #1]
    movw r1, #EAR_SNAP
    add r0, r1
    pop {r4, r5, pc}
8:  adr.w r2, tc_hold_twin          @ (test 309) none (a cycle of two, in it): the twin's bar, its kind and block back
    add.w r2, r2, r4, lsl #2
    ldrh r0, [r2]
    strh.w r0, [r1, r4, lsl #1]
    ldrh r0, [r2, #2]
9:  pop {r4, r5, pc}

tc_ear_stale:                       @ (): a preset loading (snaps.s tc_parse_entry): the holds to work out anew, and again at
    push {r4, lr}                   @ every footswitch apply for HOLD_LOAD_US (tc_ear_applied): the load's parse comes before
    adr.w r4, tc_hold_ok            @ the preset's assignments are applied (RC5: corners kept from the old preset)
    movs r1, #0
    strb r1, [r4]
    ldr r3, =CHAIN_CLOCK
    blx r3
    str r0, [r4, #4]                @ +4 the load's time (us)
    pop {r4, pc}

tc_ear_applied:                      @ (): the footswitches applied (tap_combo.s tc_apply): within HOLD_LOAD_US of a preset load,
    push {r4, lr}                   @ the holds worked out anew (not at the applies of a snapshot change, later: test 148)
    adr.w r4, tc_hold_ok
    ldr r3, =CHAIN_CLOCK
    blx r3
    ldr r1, [r4, #4]
    subs r0, r0, r1
    ldr r1, =HOLD_LOAD_US
    cmp r0, r1
    bhs 9f
    movs r0, #0
    strb r0, [r4]
9:  pop {r4, pc}

tc_ear_size_read:                   @ (): the Corners Size setting kept for tc_ear_dim (tc_extras, before the widget lock,
    push {lr}                       @ as tc_tap_read); r0-r3 used. No menu, or a value out of range: Large
    sub sp, #12
    movs r0, #EAR_SET
    mov r1, sp
    ldr r3, =TC_SET_GET
    blx r3
    ldr r1, [sp, #4]
    add sp, #12
    cmp r0, #0
    it lt
    movlt r1, #0
    cmp r1, #3
    it hs
    movhs r1, #0
    adr.w r0, tc_ear_size_k
    strb r1, [r0]
    pop {pc}

tc_ear_dim:                         @ () -> r0 a corner's width, r1 its size's first picture offset; r2 used
    adr.w r2, tc_ear_size_k
    ldrb r2, [r2]
    adr.w r0, ear_widths
    ldrb r0, [r0, r2]
    movs r1, #EAR_SET_N
    muls r1, r2, r1
    bx lr

tc_ear_state:                       @ (k 0..5) -> r0 its virtual footswitch's state, as its hold reads it (long_press.s
    push {r4, lr}                   @ lp_toggle_cc): 1 its first block on, or its parameter at (or nearer) Max; 0 off / Min;
    sub sp, #8                      @ -1 not known. The kind and block tc_ear_hold kept (valid while its picture is)
    mov r4, r0
    adr.w r1, tc_hold_kb
    add.w r1, r1, r4, lsl #1
    ldrb r0, [r1]
    cmp r0, #1
    beq 1f
    cmp r0, #3                      @ (test 308) a cycle's bar: dimmed (its colour at half, the number in it)
    bne 0f
    movs r0, #2
    add sp, #8
    pop {r4, pc}
0:  cmp r0, #2
    bne 8f
    adds r0, r4, #20                @ only a parameter: where it is (one pass under the controllers' lock)
    bl lp_param_at_max
    cmp r0, #0                      @ (not known: at Max)
    ite ne
    movne r1, #1
    moveq r1, #0
    mov r0, r4
    bl ear_look
    b 9f
1:  ldrb r4, [r1, #1]               @ a bypass: on when not bypassed
    movs r0, #0xff
    strb r0, [sp]
    ldr r3, =EAR_TONE
    blx r3
    mov r1, r4
    mov r2, sp
    ldr r3, =BYPASS_OF
    blx r3
    ldrb r0, [sp]
    cmp r0, #0xff
    beq 8f
    cmp r0, #0
    ite eq
    moveq r0, #1
    movne r0, #0
    b 9f
8:  mov r0, #-1
9:  add sp, #8
    pop {r4, pc}

ear_look:                           @ (k 0..7, on 0 / 1) -> r0 its bar's state (tc_bar_set): a bypass, on; only a parameter
    push {r4, r5, lr}               @ (test 186, user 2026-12-04: the bar as its block, + / - for the parameter) 1 its
    mov r4, r0                      @ block on, 2 bypassed (dimmed), | 4 the parameter at Min
    mov r5, r1
    adr.w r1, tc_hold_kb
    ldrb r0, [r1, r4, lsl #1]
    cmp r0, #2
    beq 1f
    mov r0, r5
    pop {r4, r5, pc}
1:  mov r0, r4
    bl ear_blk_off
    adds r0, #1
    cmp r5, #0
    it eq
    orreq r0, #4
    pop {r4, r5, pc}

ear_blk_off:                        @ (k 0..7) -> r0 1: only a parameter on its virtual footswitch, its block bypassed;
    push {r4, lr}                   @ 0 else (or not known); r1-r3 used
    sub sp, #8
    adr.w r1, tc_hold_kb
    add.w r1, r1, r0, lsl #1
    ldrb r0, [r1]
    cmp r0, #2
    bne 8f
    ldrb r4, [r1, #1]
    movs r0, #0xff
    strb r0, [sp]
    ldr r3, =EAR_TONE
    blx r3
    mov r1, r4
    mov r2, sp
    ldr r3, =BYPASS_OF
    blx r3
    ldrb r0, [sp]
    cmp r0, #0
    beq 8f
    cmp r0, #0xff
    beq 8f
    movs r0, #1
    b 9f
8:  movs r0, #0
9:  add sp, #8
    pop {r4, pc}

tc_ear_set_state:                   @ (k 0..5, on) under the widget lock (flash.s tc_flash_start): FS k + 1's bottom corner
    push {r4, r5, r6, lr}           @ (its bar, test 169) at once to the state its hold just set, when it shows
    mov r4, r0
    mov r5, r1
    adr.w r1, tc_bar_key
    ldr r1, [r1, r4, lsl #2]
    cbz r1, 9f
    bl tc_ear_hold_c                @ (r0 k) its picture: the colour; first, as it works the holds' kinds out anew after a
    cbz r0, 9f                      @ preset load or a change of assignments, which ear_look reads (audit 2026-12-05)
    mov r6, r0
    mov r0, r4
    mov r1, r5
    bl ear_look                     @ (only a parameter: its block's look, and + / -: test 186)
    mov r2, r0
    mov r1, r6
    mov r0, r4
    bl tc_bar_set
9:  pop {r4, r5, r6, pc}

@ The virtual footswitch's bar (test 169, user 2026-12-03): at the foot of FS k + 1's box (k 0..5) when its hold
@ toggles its virtual twin, in the twin's first block's box colour: filled when on (or its parameter at Max), hollow
@ when off (or at Min): black inside a 1 px edge of its colour, as the cycle's rings; a black outline around. Three
@ rects per bar: the outline, the colour, the inside.
@ Test 170 (user 2026-12-03): taller (10 px), 3 px in; its inside white when on (the colour alone vanished on a lit
@ box of the same colour), black when off, in a 2 px edge of its colour; and the box's name lines up by half the bar
@ (BAR_LIFT, tc_bar_lift_set / tc_text_lift) while it shows.
.equ BAR_IN,   8                    @ from the box's sides (3 in tests 170..178, 4 in 179)
.equ BAR_OUT,  2                    @ its black outline (1 px until test 178; user 2026-12-03: on a lit lemon or lime box
                                    @ the bar, its colour, white ring and 1 px outline, hardly showed)
.equ BAR_FOOT, 3                    @ from its foot
.equ BAR_H,    10
.equ BAR_EDGE, 2
.equ BAR_LIFT, (BAR_FOOT + BAR_H + 1) / 2
.equ BAR_H_TALL, 26                 @ in the taller boxes (chain row Off: 76 px; test 178, user 2026-12-03; 14 until 179,
                                    @ 18 in 180, 22 in 181..197; 198: one-line labels leave the room)
.equ BAR_LIFT_TALL, (BAR_FOOT + BAR_H_TALL + 1) / 2
.equ BAR_H_ONE, 22                  @ chain row On, a name on one line (test 199, user 2026-12-04: the line saved goes to the
                                    @ bar): taller, with its label (shown from this height). 18 until test 223: 14 px
                                    @ inside, the label's 21 Regular cut to its middle ("DST" unreadable: user's photo)
.equ BAR_W,    BOX_W - 2 * BAR_IN
.equ BAR_SZ,   0x44                 @ a rect widget, its node at + 0x1c
.equ BAR_RECTS, 7                   @ per bar: outline, ring, inside, gloss, shade (test 183), a gauge (188), the box's
.equ BAR_LAYERS, 6                  @ snapshot band (BAND_L, test 196: its own, tc_band_set); a ghost was
                                    @ tried in tests 191..194 (beside the type, on the gauge, as the menu's icon) and dropped:
                                    @ user 2026-12-04, too small to read, it crowded the type and the gauge
.equ BARS_N,   8 * BAR_RECTS        @ FS1..FS8 (FS7 / FS8 with their Hold set to FS15 / FS16: test 176)
.equ BAR_LIGHT, 140                 @ a colour this light (luma 0..255) gets a black On ring (test 180)

@ Test 183 (user 2026-12-04, after 182's "1 > 9" in thin letters): "ON" / "OFF" in bold in the taller bar (chain
@ row Off), "ON" in the ring's colour, "OFF" in the block's; a text widget per bar, drawn after its bar's rects.
.equ LBL_NODE, 0x30                 @ a label: text widget, its node, its text, shown (1)
.equ LBL_BUF,  0x58
.equ LBL_LEN,  8
.equ LBL_ON,   LBL_BUF + LBL_LEN
.equ LBL_SZ,   LBL_ON + 4
.equ LBL_FONT, 1                    @ 21 Regular, drawn twice 1 px apart: bold (test 185; 182: 21 Regular once too thin,
                                    @ 183: 28 Bold too big, 184: 21 Bold has only A-D and digits, "DLY" showed "D")
.equ LBL_N,    16                  @ per bar k its label k and its shadow k + 8, 1 px right
.equ LBL_DOWN, 2                    @ below the bar's middle (184's photo: a little high; 193: still, 1 more)

bar_label:                          @ r0 k 0..7 -> r0 its label; r1, r2 used
    push {r0, lr}                   @ (tc_bars from bar_rect: tc_bars and tc_bar_lbls past adr.w's reach from here)
    movs r0, #0
    movs r1, #0
    bl bar_rect
    pop {r1}
    movs r2, #LBL_SZ
    mla r0, r1, r2, r0
    ldr r1, =tc_bar_lbls - tc_bars
    add r0, r1
    pop {pc}

bar_label_init:                     @ the labels' widgets (their text set with the state: tc_bar_set)
    push {r4, r5, lr}
    movs r5, #0
1:  mov r0, r5
    bl bar_label
    mov r4, r0
    add.w r1, r4, #LBL_NODE
    ldr r3, =TEXT_INIT
    blx r3
    mov r0, r4
    add.w r1, r4, #LBL_BUF
    movs r2, #LBL_LEN
    ldr r3, =TEXT_BUF
    blx r3
    mov r0, r4
    movs r1, #LBL_FONT
    ldr r3, =TEXT_ALIGN             @ [+0x18]: the font
    blx r3
    mov r0, r4
    movs r1, #4                     @ [+0x20]: the anchor, centred
    ldr r3, =TEXT_FONT
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =TEXT_VIS
    blx r3
    movs r0, #0
    strb r0, [r4, #LBL_ON]
    adds r5, #1
    cmp r5, #LBL_N
    blo 1b
    pop {r4, r5, pc}

bar_label_vis:                      @ (k 0..7, shown): its label and shadow noted, and set (showing marks them dirty)
    push {r4, r5, r6, lr}
    mov r6, r0
    mov r5, r1
1:  mov r0, r6
    bl bar_label
    mov r4, r0
    strb r5, [r4, #LBL_ON]
    mov r1, r5
    ldr r3, =TEXT_VIS
    blx r3
    cmp r6, #8
    add.w r6, r6, #8
    blo 1b
    pop {r4, r5, r6, pc}

bar_ring_on:                        @ r0 0xRRGGBB -> r0 the On bar's ring (and its label): black on a light colour (luma
    ubfx r1, r0, #16, #8            @ 77 R + 150 G + 29 B at least BAR_LIGHT << 8), white else; r1-r3 used (test 180)
    movs r3, #77
    mul r2, r1, r3
    ubfx r1, r0, #8, #8
    movs r3, #150
    mla r2, r1, r3, r2
    uxtb r1, r0
    movs r3, #29
    mla r2, r1, r3, r2
    cmp r2, #BAR_LIGHT << 8
    ite hs
    movhs r0, #0
    mvnlo r0, #0xff000000
    bx lr

bar_half:                           @ r0 0xRRGGBB -> r0 each channel halved; r1 used
    lsrs r0, r0, #1
    ldr r1, =0x7f7f7f
    ands r0, r1
    bx lr

bar_58:                             @ r0 0xRRGGBB -> r0 each channel at 5/8 (a half + an eighth); r1, r2 used
    lsrs r1, r0, #1
    ldr r2, =0x7f7f7f
    ands r1, r2
    lsrs r0, r0, #3
    ldr r2, =0x1f1f1f
    ands r0, r2
    add r0, r1
    bx lr

bar_abbr:                           @ r0 block category -> r0 its 2-3 letters (bar_abbrs; "FX" out of the table); r1 used
    sub.w r1, r0, #EAR_SNAP_CAT     @ (test 308: a cycle's bar, the snapshot's number)
    cmp r1, #8
    bhs 2f
    adr.w r0, bar_snap_nums
    add.w r0, r0, r1, lsl #2
    bx lr
2:  cmp r0, #EAR_CATS
    bhs 1f
    adr.w r1, bar_abbrs
    add.w r0, r1, r0, lsl #2
    bx lr
1:  adr.w r0, bar_abbr_fx
    bx lr

.balign 4
bar_abbrs:                          @ per block category 0..23 (records 0x28e2e5a8: Input .. Looper)
    .ascii "IN\0\0", "OUT\0", "SPL\0", "JN\0\0", "DST\0", "DYN\0", "EQ\0\0", "MOD\0"
    .ascii "DLY\0", "RVB\0", "PIT\0", "SYN\0", "FLT\0", "WAH\0", "VOL\0", "PAN\0"
    .ascii "AMP\0", "PRE\0", "CAB\0", "IR\0\0", "SND\0", "RTN\0", "LP\0\0", "LPR\0"
bar_abbr_fx:
    .ascii "FX\0\0"
bar_snap_nums:                      @ (test 308) a cycle's bar: the snapshot its hold calls
    .ascii "1\0\0\0", "2\0\0\0", "3\0\0\0", "4\0\0\0", "5\0\0\0", "6\0\0\0", "7\0\0\0", "8\0\0\0"
bar_rect:                           @ (k, layer 0..6) -> r0 its rect widget; r1, r2 used
    rsb r0, r0, r0, lsl #3          @ (k * BAR_RECTS, 7)
    add r0, r1
    movs r1, #BAR_SZ
    adr.w r2, tc_bars
    mla r0, r0, r1, r2
    bx lr

tc_bar_init:
    push {r4, r5, lr}
    movs r5, #0
    adr.w r4, tc_bars
1:  mov r0, r4
    add.w r1, r4, #0x1c
    ldr r3, =CH_RECT_INIT
    blx r3
    mov r0, r4
    movs r1, #6                     @ (x, y) its top left, as the boxes
    ldr r3, =CH_RECT_ANCHOR
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =CH_RECT_COLOUR
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =CH_RECT_VIS
    blx r3
    adds r4, #BAR_SZ
    adds r5, #1
    cmp r5, #BARS_N
    blo 1b
    bl bar_label_init
    pop {r4, r5, pc}

bar_put:                            @ (rect, x, y, w | h << 16; r9 its colour): set and shown
    push {r4, r5, r6, lr}
    mov r4, r0
    mov r5, r1
    mov r6, r2
    uxth r1, r3
    lsrs r2, r3, #16
    ldr r3, =CH_RECT_SIZE
    blx r3
    mov r0, r4
    mov r1, r5
    mov r2, r6
    ldr r3, =CH_RECT_POS
    blx r3
    mov r0, r4
    mov r1, r9
    ldr r3, =CH_RECT_COLOUR
    blx r3
    mov r0, r4
    movs r1, #1
    ldr r3, =CH_RECT_VIS
    blx r3
    pop {r4, r5, r6, pc}

bar_hide:                           @ (k, layer): hidden
    push {lr}
    bl bar_rect
    movs r1, #0
    ldr r3, =CH_RECT_VIS
    blx r3
    pop {pc}

tc_bar_set:                         @ (k 0..7, picture (tc_ear_hold's) or 0, on), under the widget lock: the bar set when
    push {r4, r5, r6, r7, r8, r9, lr}   @ it changes (picture, state or place), hidden for 0
    sub sp, #12                     @ [sp] its colour, [sp + 4] its height, [sp + 8] its state as given
    mov r4, r0
    mov r5, r1
    str r2, [sp, #8]
    and r6, r2, #3                  @ r6: 0 off, 1 on, 2 dimmed (only a parameter, its block bypassed: tests 184, 186);
    cbnz r5, 1f                     @ bit 2 a parameter at Min ("-")
    adr.w r0, tc_bar_key            @ none: hidden, if shown; the boxes painted again over it
    ldr r1, [r0, r4, lsl #2]
    cmp r1, #0
    beq 9f
    movs r1, #0
    str r1, [r0, r4, lsl #2]
    movs r7, #0
0:  mov r0, r4
    mov r1, r7
    bl bar_hide
    adds r7, #1
    cmp r7, #BAR_LAYERS             @ (not the snapshot band: tc_band_set's)
    blo 0b
    mov r0, r4
    movs r1, #0
    bl bar_label_vis
    bl fl_mark_all
    b 9f
1:  add.w r0, r4, #8                @ its place: inside its box's foot (the rows move with Play View)
    bl tc_ear_box
    ldr r7, [r0, #0xc]
    ldr r8, [r0, #0x10]
    bl tc_box_h
    sub.w r8, r8, r0
    mov r0, r4                      @ its height (bar_height)
    bl bar_height
    str r0, [sp, #4]
    add r8, r0
    add.w r8, r8, #BAR_FOOT         @ r8 its top (y up)
    adds r7, #BAR_IN                @ r7 its left
    ldr r0, [sp, #8]                @ unchanged: nothing set (a set marks it, a repaint)
    orr r0, r5, r0, lsl #16
    orr r1, r7, r8, lsl #16
    adr.w r2, tc_bar_key
    ldr r3, [r2, r4, lsl #2]
    cmp r3, r0
    bne 2f
    adr.w r3, tc_bar_xy
    ldr r3, [r3, r4, lsl #2]
    cmp r3, r1
    beq 9f
2:  str r0, [r2, r4, lsl #2]
    adr.w r2, tc_bar_xy
    str r1, [r2, r4, lsl #2]
    mov r0, #0                      @ the outline, black
    mov r9, r0
    mov r0, r4
    movs r1, #0
    bl bar_rect
    sub.w r1, r7, #BAR_OUT
    add.w r2, r8, #BAR_OUT
    ldr r3, [sp, #4]
    adds r3, #2 * BAR_OUT
    lsls r3, r3, #16
    orr r3, r3, #BAR_W + 2 * BAR_OUT
    bl bar_put
    movw r0, #EAR_ID + 2            @ the colour: the category's (tc_ear_hold's picture EAR_ID + 2 + category; + 1 grey)
    subs r0, r5, r0
    bl tc_cat_colour                @ (flash.s: the table out of an adr.w's reach from here)
    str r0, [sp]
    mov r9, r0                      @ the ring: its colour when off (or dimmed); when on white, black on a light colour
    cmp r6, #1                      @ (test 180, back in 183: user 2026-12-04, test 181's white inside left aside)
    bne 30f
    bl bar_ring_on
    mov r9, r0
30: adr.w r0, tc_hold_kb            @ a parameter: its ring at 5/8, at Min and at Max alike (user 2026-12-10: builds A / A2
    ldrb r0, [r0, r4, lsl #1]       @ dimmed it at Min only; test 275's photos, user: the same ring both ways, the Min one;
    cmp r0, #2                      @ its block on, the ring is the On one, white: grey then)
    bne 3f
    mov r0, r9
    bl bar_58
    mov r9, r0
3:  mov r0, r4
    movs r1, #1
    bl bar_rect
    mov r1, r7
    mov r2, r8
    ldr r3, [sp, #4]
    lsls r3, r3, #16
    orr r3, r3, #BAR_W
    bl bar_put
    ldr r9, [sp]                    @ the inside: its colour when on, black when off, half of it dimmed
    cmp r6, #1
    beq 10f
    movs r9, #0
    cmp r6, #2
    bne 10f
    ldr r0, [sp]                    @ (dimmed: half its colour; a quarter until test 188, user: a gauge at Min unseen)
    bl bar_half
    mov r9, r0
10: mov r0, r4
    movs r1, #2
    bl bar_rect
    add.w r1, r7, #BAR_EDGE
    sub.w r2, r8, #BAR_EDGE
    ldr r3, [sp, #4]
    subs r3, #2 * BAR_EDGE
    lsls r3, r3, #16
    orr r3, r3, #BAR_W - 2 * BAR_EDGE
    bl bar_put
    cmp r6, #1                      @ volume, when on (test 183, user 2026-12-04): a gloss over the inside's top third,
    beq 5f                          @ its colour halfway to white, and a shade under its foot quarter, at 5/8; none off
    mov r0, r4
    movs r1, #3
    bl bar_hide
    mov r0, r4
    movs r1, #4
    bl bar_hide
    b 6f
5:  ldr r0, [sp]
    bl bar_half
    ldr r1, =0x808080
    add.w r9, r0, r1
    ldr r3, [sp, #4]
    subs r3, #2 * BAR_EDGE
    movs r2, #3
    udiv r3, r3, r2
    lsls r3, r3, #16
    orr r3, r3, #BAR_W - 2 * BAR_EDGE
    mov r0, r4
    movs r1, #3
    bl bar_rect
    add.w r1, r7, #BAR_EDGE
    sub.w r2, r8, #BAR_EDGE
    bl bar_put
    ldr r0, [sp]
    bl bar_half
    mov r9, r0
    lsrs r0, r0, #2                 @ (c >> 1 >> 2: c >> 3, its channels' top bits cleared by the half)
    ldr r1, =0x1f1f1f
    ands r0, r1
    add r9, r0
    ldr r3, [sp, #4]
    subs r3, #2 * BAR_EDGE
    lsrs r3, r3, #2
    mov r0, r4
    movs r1, #4
    bl bar_rect
    ldr r1, [sp, #4]                @ its top: the inside's foot (top - h + BAR_EDGE) + its height
    sub.w r2, r8, r1
    adds r2, #BAR_EDGE
    add r2, r3
    lsls r3, r3, #16
    orr r3, r3, #BAR_W - 2 * BAR_EDGE
    add.w r1, r7, #BAR_EDGE
    bl bar_put
6:  adr.w r1, tc_hold_kb            @ only a parameter: a gauge, in both bars (tests 188, 190; user 2026-12-04: better than
    ldrb r0, [r1, r4, lsl #1]       @ 187's "+" / "-" drawn, microscopic in the thin bar; 185 "MAX" / "MIN", 186 "+" /
    cmp r0, #2                      @ "-" in 28 Bold): its inside whole at Max, at Min black with its left quarter in its
    bne 11f                         @ colour (dimmed: half of it), no gloss; no label
    ldr r0, [sp, #8]
    tst r0, #4
    bne 20f
    mov r0, r4
    movs r1, #5
    bl bar_hide
    b 18f
20: mov r0, r4                      @ at Min: empty, no quarter any more (test 299, user: Min always seen empty, not a
    movs r1, #5                     @ little filled)
    bl bar_hide
    mov r0, r4
    movs r1, #2
    bl bar_rect
    movs r1, #0
    ldr r3, =CH_RECT_COLOUR
    blx r3
    mov r0, r4
    movs r1, #3
    bl bar_hide
    mov r0, r4
    movs r1, #4
    bl bar_hide
18: mov r0, r4
    movs r1, #0
    bl bar_label_vis
    b 9f
11: mov r0, r4                      @ else no gauge; the label, in the taller bar only: its block's type in 2-3 letters
    movs r1, #5                     @ (test 184: "RVB, DLY, CHO"), in the ring's colour when on, the block's else, bold
    bl bar_hide                     @ (21 Regular twice), centred in it
    movw r0, #EAR_ID + 2
    subs r0, r5, r0
    bl bar_abbr
    mov r9, r0
    ldr r0, [sp, #4]                @ (kept, user 2026-12-04: it tells a block's bypass from a parameter)
    cmp r0, #BAR_H_ONE              @ (a label from BAR_H_ONE up: the taller bar, or a one-line name's)
    bhs 4f
    mov r0, r4
    movs r1, #0
    bl bar_label_vis
    b 9f
4:  ldr r0, [sp]
    cmp r6, #0                      @ (on, or dimmed: test 308's cycle bar, its number on its colour at half)
    beq 7f
    cmp r6, #2
    bne 15f
    bl bar_half
15: bl bar_ring_on
7:  str r0, [sp]                    @ [sp] the label's colour from here
    mov r5, r4                      @ r5 its label k, then its shadow k + 8 one px right
13: mov r0, r5
    bl bar_label
    mov r6, r0
    ldr r1, [sp]
    ldr r3, =TEXT_COLOUR
    blx r3
    mov r0, r6
    mov r1, r9
    movs r2, #1                     @ (test 308: a snapshot's number, one character)
    ldrb r3, [r9, #1]
    cbz r3, 14f
    movs r2, #2
    ldrb r3, [r9, #2]
    cbz r3, 14f
    movs r2, #3
14: ldr r3, =SET_TEXT
    blx r3
    mov r0, r6
    add.w r1, r7, #BAR_W / 2
    cmp r5, #8
    it hs
    addhs r1, #1
    ldr r2, [sp, #4]
    sub.w r2, r8, r2, lsr #1
    subs r2, #LBL_DOWN
    ldr r3, =TEXT_POS
    blx r3
    cmp r5, #8
    add.w r5, r5, #8
    blo 13b
    mov r0, r4
    movs r1, #1
    bl bar_label_vis
9:  add sp, #12
    pop {r4, r5, r6, r7, r8, r9, pc}

@ A box that calls a snapshot (test 196, user 2026-12-04: told from afar): a white band along its top; one that cycles
@ through several, the band stopping before its folded corner. A rect of its bar's (BAND_L), shown in grid mode.
.equ BAND_L,    6
.equ BAND_IN,   4                   @ from the box's sides (clear of its rounded corners)
.equ BAND_DOWN, 1                   @ from its top
.equ BAND_H,    4

tc_ear_snap:                        @ (k 0..7) -> r0 1 when footswitch k + 1 calls a snapshot: a Command Center Snapshot
    push {r4, lr}                   @ command (CC slot 6 + k), or a snapshot HX Edit assigned (function 0xd / 0xe)
    mov r4, r0
    ldr r3, =CC_GET
    blx r3
    cbz r0, 1f
    adds r1, r0, r4
    ldrb.w r1, [r1, #0x74 + 6]
    cmp r1, #CC_SNAPSHOT
    beq 7f
1:  ldr r3, =GETTER
    blx r3
    add.w r0, r0, r4, lsl #1
    ldrb r0, [r0, #4]
    cmp r0, #LP_SNAPSHOT_K
    beq 7f
    cmp r0, #LP_SNAPSHOT_K + 1
    beq 7f
    movs r0, #0
    pop {r4, pc}
7:  movs r0, #1
    pop {r4, pc}

tc_band_update:                     @ (k 0..7, cycles (tc_ear_multi's), grid) under the widget lock: box k's band as it calls
    push {r4, r5, lr}               @ one snapshot, several, or none (none outside grid mode; an extra box only while it shows
    mov r4, r0                      @ the snapshot box)
    movs r5, #0
    b 8f                            @ none now: the snapshot boxes show a camera in both views (snap_cam.s, tests 209, 212:
    cbz r2, 8f                      @ "the band says nothing", user 2026-12-04); kept for a way back
    movs r5, #2
    cbnz r1, 8f
    movs r5, #0
    mov r0, r4
    bl tc_ear_snap
    cbz r0, 8f
    movs r5, #1
    cmp r4, #6
    blo 8f
    subs r0, r4, #6
    bl tc_esnap
    cmp r0, #0
    it eq
    moveq r5, #0
8:  mov r0, r4
    mov r1, r5
    bl tc_band_set
    pop {r4, r5, pc}

tc_band_set:                        @ (k 0..7, kind: 0 none, 1 a snapshot, 2 a cycle) under the widget lock: set when it
    push {r4, r5, r6, r7, r9, lr}   @ changes (kind, width or place), hidden for none
    mov r4, r0
    mov r5, r1
    cbnz r5, 1f
    adr.w r0, tc_band_key
    ldr r1, [r0, r4, lsl #2]
    cbz r1, 9f
    movs r1, #0
    str r1, [r0, r4, lsl #2]
    mov r0, r4
    movs r1, #BAND_L
    bl bar_hide
    bl fl_mark_all                  @ (the boxes painted again over it)
    b 9f
1:  mov r0, r4                      @ its place: along its box's top (the rows move with Play View)
    bl tc_ear_box
    ldr r6, [r0, #0xc]
    ldr r7, [r0, #0x10]
    adds r6, #BAND_IN
    subs r7, #BAND_DOWN
    movs r2, #BOX_W - 2 * BAND_IN   @ its width: the box's, or up to 2 px before the folded corner (Corners Size)
    cmp r5, #2
    bne 2f
    bl tc_ear_dim
    rsb r2, r0, #BOX_W - BAND_IN - 2
2:  orr r0, r5, r2, lsl #8
    orr r1, r6, r7, lsl #16
    adr.w r3, tc_band_key
    ldr ip, [r3, r4, lsl #2]
    cmp ip, r0
    bne 3f
    adr.w r3, tc_band_xy
    ldr ip, [r3, r4, lsl #2]
    cmp ip, r1
    beq 9f
3:  adr.w r3, tc_band_key
    str r0, [r3, r4, lsl #2]
    adr.w r3, tc_band_xy
    str r1, [r3, r4, lsl #2]
    mov r5, r2
    mvn r9, #0xff000000             @ white
    mov r0, r4
    movs r1, #BAND_L
    bl bar_rect
    mov r1, r6
    mov r2, r7
    movs r3, #BAND_H
    lsls r3, r3, #16
    orr r3, r3, r5
    bl bar_put
9:  pop {r4, r5, r6, r7, r9, pc}

tc_bar_lift_set:                    @ (k 0..5, picture or 0, grid), under the widget lock: box k's name lines (texts 1-2)
    push {r4, r5, r6, lr}           @ up by BAR_LIFT while its bar shows, down again after. Outside the grid only noted 0
    mov r4, r0                      @ (the stock places them); tc_textpos adds the lift to every place set meanwhile
    movs r5, #0
    cbz r1, 0f
    push {r2}
    mov r0, r4                      @ the lift: half the bar's footprint (its height: bar_height)
    bl bar_height
    pop {r2}
    adds r0, #BAR_FOOT + 1
    lsrs r5, r0, #1
0:  adr.w r3, tc_bar_lift
    ldrb r6, [r3, r4]
    strb r5, [r3, r4]
    cbz r2, 9f
    subs r5, r5, r6
    beq 9f
    cmp r4, #6
    bhs 5f
    ldr r0, =BOX_TEXT1
    bl 1f
    ldr r0, =BOX_TEXT2
    bl 1f
    b 9f
5:  subs r0, r4, #6                 @ FS7 / FS8: their extra box's lines (box_extra.s; test 176)
    bl tc_ebase
    mov r6, r0
    add.w r0, r6, #E_T1
    bl 2f
    add.w r0, r6, #E_T2
    bl 2f
9:  pop {r4, r5, r6, pc}
1:  movs r1, #0x30
    mla r0, r1, r4, r0
2:  ldr r1, [r0, #8]
    ldr r2, [r0, #0xc]
    add r2, r5                      @ (y up)
    ldr r3, =TEXT_POS
    bx r3

bar_height:                         @ (k 0..7) -> r0 its bar's height: BAR_H_TALL in the taller boxes (chain row Off);
    push {r4, lr}                   @ else BAR_H_ONE for a name on one line (tc_box_one), BAR_H
    mov r4, r0
    bl tc_box_h
    cmp r0, #BOX_HT_TALL
    beq 1f
    adr.w r0, tc_box_one
    ldrb r0, [r0, r4]
    cmp r0, #0
    ite ne
    movne r0, #BAR_H_ONE
    moveq r0, #BAR_H
    pop {r4, pc}
1:  movs r0, #BAR_H_TALL
    pop {r4, pc}

tc_line_note:                       @ (line 1's widget, the name, its first line's length), from tc_line1_text: box k's name
    push {r4, r5, r6, r7, lr}       @ on one line or not noted (tc_box_one), its first line's length (tc_box_len, test
    mov r5, r0                      @ 202); box 5's widgets holding an extra box's (tc_swap5): that box's
    mov r7, r2
    movs r4, #0                     @ one line: the name ends within its first line's length + 1 (its 0 found there; the
    movs r3, #0                     @ bytes after it are no part of it: a label renamed shorter in HX Edit, "EQ\0SIM",
3:  ldrb.w r12, [r1, r3]            @ test 207), its length then the name's own
    cmp.w r12, #0
    beq 7f
    adds r3, #1
    cmp r3, r7
    bls 3b
    b 8f
7:  movs r4, #1
    mov r7, r3
8:  ldr r1, =BOX_TEXT1
    subs r1, r5, r1
    cmp r1, #0x30 * 6
    bhs 2f
    movs r0, #0x30
    udiv r0, r1, r0
    cmp r0, #5
    bne 4f
    adr.w r2, tc_bar_swapj
    ldrb r2, [r2]
    cbz r2, 4f
    adds r0, r2, #5
    b 4f
2:  movs r6, #0                     @ an extra box's own widgets
5:  mov r0, r6
    bl tc_ebase
    adds r0, #E_T1
    cmp r0, r5
    beq 6f
    adds r6, #1
    cmp r6, #2
    blo 5b
    pop {r4, r5, r6, r7, pc}
6:  adds r0, r6, #6
4:  adr.w r1, tc_box_one
    strb r4, [r1, r0]
    adr.w r1, tc_box_len
    cmp r7, #255
    it hi
    movhi r7, #255
    strb r7, [r1, r0]
    pop {r4, r5, r6, r7, pc}

tc_box_real:                        @ (box 0..5 as a painter has it) -> r0 the box: box 5's widgets holding an extra box's
    cmp r0, #5                      @ (tc_swap5) -> 6 + j (snap_cam.s); r1 used
    it ne
    bxne lr
    adr.w r1, tc_bar_swapj
    ldrb r1, [r1]
    add r0, r1
    bx lr

tc_lift_of:                         @ (k 0..7) -> r0 box k's name lines' lift over its bar (tc_bar_lift; snap_cam.s); r1 used
    adr.w r1, tc_bar_lift
    ldrb r0, [r1, r0]
    bx lr

tc_box_short:                       @ (k 0..7) -> r0 1 when box k's name is on one line, 5 characters at most (Play View's 28
    adr.w r1, tc_box_one            @ Bold fits it: test 202); r1 used
    ldrb r1, [r1, r0]
    cbz r1, 1f
    adr.w r1, tc_box_len
    ldrb r0, [r1, r0]
    cmp r0, #5
    ite ls
    movls r0, #1
    movhi r0, #0
    bx lr
1:  movs r0, #0
    bx lr

tc_text_lift:                       @ (text widget) -> r0 its lift over a bar: a box's name lines (texts 1-2), else 0
    ldr r1, =BOX_TEXT1
    subs r1, r0, r1
    cmp r1, #0x30 * 6
    blo 1f
    ldr r1, =BOX_TEXT2
    subs r1, r0, r1
    cmp r1, #0x30 * 6
    bhs 2f
1:  movs r0, #0x30
    udiv r0, r1, r0
    adr.w r1, tc_bar_lift
    cmp r0, #5                      @ box 5's widgets holding an extra box's (tc_swap5): that box's lift, not box 5's (test
    bne 3f                          @ 175, user: FS6's bar lifted FS7's and FS8's names; 176: theirs)
    adr.w r2, tc_bar_swapj
    ldrb r2, [r2]
    cbz r2, 3f
    adds r0, r2, #5                 @ 6 + j
3:  ldrb r0, [r1, r0]
    bx lr
2:  movs r0, #0
    bx lr

tc_bar_swap5:                       @ (r0 extra box j's widgets): tc_swap5's swaps noted, tc_bar_swapj 1 + j while swapped,
    push {r0, lr}                   @ 0 after; r0 kept
    adr.w r2, tc_bar_swapj
    ldrb r3, [r2]
    movs r1, #0
    cbnz r3, 1f
    movs r0, #0
    bl tc_ebase
    ldr r1, [sp]
    cmp r1, r0
    ite eq
    moveq r1, #1
    movne r1, #2
1:  adr.w r2, tc_bar_swapj
    strb r1, [r2]
    pop {r0, pc}

tc_bar_pre:                         @ (paint context), before the stock paint erases, as tc_ear_pre: a bar on a box to be
    push {r4, r5, r6, r7, lr}       @ painted marked too, then the marked rects erased, their bar noted for tc_bar_draw
    mov r6, r0                      @ (bits 0..7), and its label erased with them (marked: redrawn over them)
    movs r4, #0
1:  movs r1, #BAR_SZ
    adr.w r5, tc_bars
    mla r5, r4, r1, r5
    ldrb r0, [r5, #0x15]            @ visible
    cbz r0, 3f
    movs r1, #BAR_RECTS             @ its box
    udiv r0, r4, r1
    adds r0, #8
    bl tc_ear_nodes
    movs r2, #0
    movs r3, #4
2:  ldr r1, [r0], #4
    cbz r1, 5f
    ldrb r1, [r1, #0x24]
    orrs r2, r1
5:  subs r3, #1
    bne 2b
    cbz r2, 3f
    ldr r0, [r5, #0x18]
    bl bdg_mark
3:  ldr r0, [r5, #0x18]
    cbz r0, 6f
    ldrb r0, [r0, #0x24]
    cbz r0, 6f
    movs r1, #BAR_RECTS
    udiv r7, r4, r1
    adr.w r0, tc_bar_drawn
    ldr r1, [r0]
    movs r2, #1
    lsls r2, r7
    orrs r1, r2
    str r1, [r0]
    mov r0, r6
    mov r1, r6
    mov r2, r5
    bl tc_gerase_rect
6:  adds r4, #1
    cmp r4, #BARS_N
    blo 1b
    adr.w r0, tc_bar_drawn
    ldr r7, [r0]
    movs r4, #0
7:  and r0, r4, #7                  @ (labels 0..15: bar i & 7's label, then its shadow)
    lsr.w r0, r7, r0
    tst r0, #1
    beq 8f
    mov r0, r4
    bl bar_label
    mov r5, r0
    ldrb r0, [r5, #LBL_ON]
    cbz r0, 8f
    mov r0, r5
    movs r1, #1
    ldr r3, =TEXT_VIS
    blx r3
    mov r0, r6
    mov r1, r6
    mov r2, r5
    bl tc_gerase_text
8:  adds r4, #1
    cmp r4, #LBL_N
    blo 7b
    pop {r4, r5, r6, r7, pc}

tc_bar_draw:                        @ (paint context), after the boxes: the bars noted by tc_bar_pre drawn, their rects in
    push {r4, r5, r6, r7, lr}       @ order (outline, ring, inside, gloss, shade), then the label
    mov r6, r0
    adr.w r0, tc_bar_drawn
    ldr r5, [r0]
    movs r1, #0
    str r1, [r0]
    movs r4, #0
1:  lsr.w r0, r5, r4
    tst r0, #1
    beq 3f
    movs r7, #0
2:  mov r0, r4
    mov r1, r7
    bl bar_rect
    mov r2, r0
    mov r0, r6
    mov r1, r6
    ldr r3, =CH_RECT_DRAW
    blx r3
    adds r7, #1
    cmp r7, #BAR_RECTS
    blo 2b
    mov r7, r4                      @ its label, then its shadow
4:  mov r0, r7
    bl bar_label
    mov r2, r0
    ldrb r0, [r2, #LBL_ON]
    cbz r0, 5f
    mov r0, r6
    mov r1, r6
    ldr r3, =TEXT_DRAW
    blx r3
5:  cmp r7, #8
    add.w r7, r7, #8
    blo 4b
    mov r0, r4                      @ a hold's fill: its rect over the label too, which it covers as it goes (test 299,
    bl hb_filled                    @ user: the fill wiping the label out)
    cbz r0, 3f
    mov r0, r4
    movs r1, #5
    bl bar_rect
    mov r2, r0
    mov r0, r6
    mov r1, r6
    ldr r3, =CH_RECT_DRAW
    blx r3
3:  adds r4, #1
    cmp r4, #8
    blo 1b
    pop {r4, r5, r6, r7, pc}

tc_ear_base:                        @ r0 k -> r0 ear k
    movs r1, #EAR_SZ
    adr.w r2, tc_ears
    mla r0, r0, r1, r2
    bx lr

tc_ear_box:                         @ r0 ear -> r0 its box's image widget: stock box k, or extra box k - 6
    cmp r0, #8                      @ (ears 8..13: boxes 0..5)
    it hs
    subhs r0, #8
    cmp r0, #6
    bhs 1f
    movs r1, #0x24
    ldr r2, =BOX_IMG
    mla r0, r0, r1, r2
    bx lr
1:  subs r0, #6
    b tc_ebase

tc_ear_nodes:                       @ (ear) -> r0 tc_ear_nbuf: its box's four nodes (picture, three texts)
    push {r4, r5, lr}
    cmp r0, #8
    it hs
    subhs r0, #8
    mov r4, r0
    bl tc_ear_box
    adr.w r5, tc_ear_nbuf
    ldr r1, [r0, #0x20]
    str r1, [r5]
    cmp r4, #6
    bhs 1f
    ldr r0, =BOX_TEXT1
    movs r1, #0x30
    mla r0, r1, r4, r0
    movw r2, #BOX_TEXT2 - BOX_TEXT1
    b 2f
1:  subs r0, r4, #6
    bl tc_ebase
    adds r0, #E_T1
    movs r2, #E_T2 - E_T1
2:  ldr r1, [r0, #0x2c]
    str r1, [r5, #4]
    add r0, r2
    ldr r1, [r0, #0x2c]
    str r1, [r5, #8]
    add r0, r2
    ldr r1, [r0, #0x2c]
    str r1, [r5, #12]
    mov r0, r5
    pop {r4, r5, pc}

tc_ear_init:
    push {r4, r5, lr}
    movs r5, #0
1:  mov r0, r5
    bl tc_ear_base
    mov r4, r0
    add.w r1, r4, #EAR_NODE
    ldr r3, =IMG_INIT
    blx r3
    mov r0, r4
    movs r1, #6                     @ (x, y) its top left, as the boxes
    ldr r3, =IMG_ANCHOR
    blx r3
    mov r0, r4
    movw r1, #EAR_ID                @ (the bottom ones never shown since test 169: the bars)
    adr.w r2, tc_ear_pic            @ (noted: tc_ear_update sets it again only when it changes)
    strh.w r1, [r2, r5, lsl #1]
    ldr r3, =SET_IMAGE
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =IMG_VIS
    blx r3
    adds r5, #1
    cmp r5, #EARS_N
    blo 1b
    bl tc_bar_init                  @ and the virtual footswitches' bars
    pop {r4, r5, pc}

tc_ear_update:                      @ (grid): each ear shown or hidden, under the widget lock (tc_extras), after the fills
    push {r4, r5, r6, r7, r8, lr}
    mov r6, r0
    bl tc_flash_check               @ (flash.s) a snapshot change ends the hold's flash
    movs r4, #0
1:  movs r5, #0                     @ r5 shown
    cbz r6, 2f
    cmp r4, #8
    bhs 0f
    mov r0, r4
    bl tc_ear_multi
    mov r5, r0
    cmp r4, #6
    bhs 11f                         @ (test 310, user) a cycle of two from a snapshot out of it: the box shows the click's
    cbz r5, 2f                      @ snapshot, the left corner the hold's, the other one; no right corner (it would say
    mov r0, r4                      @ that other one too). From inside it: the right one alone (cy_target: no hold)
    bl ear_two_out
    cmp r0, #0
    it ne
    movne r5, #0
    b 2f
11:
    subs r0, r4, #6                 @ an extra box: only while it shows the snapshot box (not the stock MODE's empty one)
    bl tc_esnap                     @ (box_extra.s)
    and r5, r5, r0
    b 2f
0:  subs r0, r4, #8                 @ a bottom one: the hold toggles the virtual twin's blocks
    bl tc_ear_hold_c
    mov r5, r0
    movs r7, #1
    cbz r0, 2f
    subs r0, r4, #8                 @ its state: off, or its parameter at Min (test 167, user 2026-12-03: the virtual
    bl tc_ear_state                 @ footswitches' states always seen, no chain row needed)
    cmp r0, #0                      @ (tc_ear_state's as it is: 0 off, 1 on, 2 dimmed, | 4 a parameter at Min; not
    ite lt                          @ known: on)
    movlt r7, #1
    movge r7, r0
2:  cmp r4, #8                      @ a top one: its box's snapshot band too (test 196)
    bhs 12f
    mov r0, r4
    mov r1, r5
    mov r2, r6
    bl tc_band_update
    b 8f
12: subs r0, r4, #8                 @ a bottom one: shown as a bar at the box's foot (tc_bar_set; test 169, user
                                    @ 2026-12-03: a corner, even hollow, too little seen), the corner itself no more
    mov r1, r5
    mov r2, r7
    bl tc_bar_set
    subs r0, r4, #8                 @ its box's name lines up while it shows (test 170)
    mov r1, r5
    mov r2, r6
    bl tc_bar_lift_set
    movs r5, #0                     @ (test 306, user) ears 8..13, unused since the bars: the top LEFT corner of FS1..FS6
    cbz r6, 8f                      @ that cycle, in the colour of the snapshot their hold calls (long_press.s cy_target);
    subs r0, r4, #8                 @ test 308's bar gave way to it again in test 310 (user)
    bl ear_left_pic
    mov r5, r0
8:  mov r8, r5                      @ r8 a bottom one's picture
    cmp r5, #0
    it ne
    movne r5, #1
    adr.w r7, tc_ear_on
    ldrb r0, [r7, r4]
    strb r5, [r7, r4]
    cmp r5, #0
    beq 6f
    push {r0}                       @ shown: at its box's top right (the rows move with Play View); each set only when it
    mov r0, r4                      @ changes (a set marks it, a repaint)
    bl tc_ear_box
    ldr r1, [r0, #0xc]
    ldr r2, [r0, #0x10]
    push {r1, r2}
    bl tc_ear_dim                   @ r0 its width (Corners Size)
    pop {r1, r2}
    cmp r4, #8                      @ (8..13: the top left one, test 306: at the box's own top left)
    bhs 0f
    adds r1, #BOX_W
    subs r1, r1, r0
0:
    push {r1, r2}
    mov r0, r4
    bl tc_ear_base
    mov r7, r0
    pop {r1, r2}
    ldr r3, [r7, #0xc]
    cmp r3, r1
    bne 5f
    ldr r3, [r7, #0x10]
    cmp r3, r2
    beq 4f
5:  mov r0, r7
    ldr r3, =IMG_POS
    blx r3
4:  bl tc_ear_dim                   @ its picture, when it changes: its size's (Corners Size); a bottom one in the virtual
    cmp r4, #8                      @ block's colour (r8: tc_ear_hold's, Large); a top one in the colour of the snapshot
    bhs 41f                         @ the next press calls (test 219, user 2026-12-04; grey for none)
    push {r1}
    mov r0, r4
    bl ear_next_col
    pop {r1}
    add r1, r0
    movw r0, #EAR_ID
    b 42f
41: mov r0, r8
42: add r1, r0
    adr.w r0, tc_ear_pic
    ldrh.w r2, [r0, r4, lsl #1]
    cmp r2, r1
    beq 3f
    strh.w r1, [r0, r4, lsl #1]
    mov r0, r7
    ldr r3, =SET_IMAGE
    blx r3
3:  pop {r0}
    cbnz r0, 7f
    mov r0, r7
    movs r1, #1
    ldr r3, =IMG_VIS
    blx r3
    b 7f
6:  cbz r0, 7f                      @ hidden, and was
    bl fl_mark_all                  @ hidden: the boxes painted again over the corner (the ear's erase blacks it), all of
    mov r0, r4                      @ them: a box's text erase spills on its neighbours (flash.s; audit, test 143)
    bl tc_ear_base
    movs r1, #0
    ldr r3, =IMG_VIS
    blx r3
7:  adds r4, #1
    cmp r4, #EARS_N
    blo 1b
.if CC_PROBE
    bl tc_cc_probe                  @ (box_badge.s) the Command Center commands in the preset name's place
.endif
    pop {r4, r5, r6, r7, r8, pc}

tc_ear_pre:                         @ (paint context), before the stock paint erases: an ear on a box to be painted is
    push {r4, r5, r6, lr}           @ marked too, then the marked ones erased
    mov r6, r0
    movs r4, #0
1:  mov r0, r4
    bl tc_ear_base
    mov r5, r0
    ldrb r0, [r5, #0x1d]            @ visible
    cbz r0, 3f
    mov r0, r4
    bl tc_ear_nodes
    movs r2, #0
    movs r3, #4
2:  ldr r1, [r0], #4
    cbz r1, 5f
    ldrb r1, [r1, #0x24]
    orrs r2, r1
5:  subs r3, #1
    bne 2b
    cbz r2, 3f
    ldr r0, [r5, #0x20]
    bl bdg_mark
3:  ldr r0, [r5, #0x20]               @ marked ones only, noted for the draw (the ROM's erase and draw for 14 corners at
    cbz r0, 6f                      @ every paint: v1.2 RC1 felt slower on snapshot changes, user 2026-12-03)
    ldrb r0, [r0, #0x24]
    cbz r0, 6f
    adr.w r0, tc_ear_drawn
    ldrh r1, [r0]
    movs r2, #1
    lsls r2, r4
    orrs r1, r2
    strh r1, [r0]
    mov r0, r6
    mov r1, r6
    mov r2, r5
    bl tc_gerase_img
6:  adds r4, #1
    cmp r4, #EARS_N
    blo 1b
    pop {r4, r5, r6, pc}

tc_ear_draw:                        @ (paint context), after the boxes: the ears marked at the erase drawn
    push {r4, r5, r6, lr}
    mov r6, r0
    adr.w r0, tc_ear_drawn
    ldrh r5, [r0]
    movs r1, #0
    strh r1, [r0]
    movs r4, #0
1:  lsr.w r0, r5, r4
    tst r0, #1
    beq 2f
    mov r0, r4
    bl tc_ear_base
    mov r2, r0
    mov r0, r6
    mov r1, r6
    ldr r3, =IMG_DRAW
    blx r3
2:  adds r4, #1
    cmp r4, #EARS_N
    blo 1b
    pop {r4, r5, r6, pc}

.ltorg
.balign 4
tc_ear_nbuf:
    .space 16
tc_hold_ok:                         @ +0 the holds below worked out, +4 the load's time (us), +8 eight halfwords: tc_ear_hold's
    .space 28                       @ answers, +24 the virtual footswitches' assignments' signature (lp_cc_sign)
tc_ear_drawn:                       @ the ears erased by this paint, to draw (bits 0..15)
    .space 4
tc_ear_on:                          @ per ear: shown
    .space 16
tc_hold_kb:                         @ per slot 0..7 (tc_ear_hold): its kind (1 a bypass, 2 only a parameter), its block
    .space 16
tc_hold_twin:                       @ per slot 0..5 that cycles (test 309): its twin's kind and block, its picture
    .space 24
tc_bar_key:                         @ per bar 0..7: its picture | on << 16 set (0: hidden)
    .space 32
tc_bar_xy:                          @ per bar: its left | top << 16 set
    .space 32
tc_bar_drawn:                       @ the bars with rects erased by this paint, to draw (bits 0..7)
    .space 4
tc_band_key:                        @ per box 0..7: its band's kind | width << 8 set (0: hidden)
    .space 32
tc_band_xy:                         @ per box: its band's left | top << 16 set
    .space 32
tc_box_one:                         @ per box 0..7: 1 its name on one line (tc_line_note)
    .space 8
tc_box_len:                         @ per box 0..7: its first line's length (tc_line_note)
    .space 8
tc_bar_lift:                        @ per box 0..7 (6, 7 the extra boxes): its name lines' lift over its bar applied
    .space 8                        @ (tc_bar_lift_set)
tc_bar_swapj:                       @ tc_swap5: 0, or 1 + the extra box whose widgets box 5's hold meanwhile
    .space 4
tc_ear_pic:                         @ per ear: its picture set (halfwords)
    .space 2 * EARS_N
.balign 4
tc_ear_size_k:                      @ Corners Size kept (tc_ear_size_read): 0 Large, 1 Medium, 2 Small
    .space 4
ear_widths:                         @ per size: a corner's width = height (camera.py EAR_SIZES)
    .byte 20, 17, 14, 0
tc_ears:
    .space EARS_N * EAR_SZ
tc_bars:                            @ (after the small tables above: they stay in adr.w's reach)
    .space BARS_N * BAR_SZ
tc_bar_lbls:                        @ the bars' labels (bar_label; last: the tables above stay in adr.w's reach)
    .space LBL_N * LBL_SZ

@ The hold's indicator, rewritten from V2.0 one step at a time (user 2026-12-10). Build A: no new widget, nothing new
@ shown; while FS1..FS6 is held down for a hold (its press held back, its bar shown), the LED task's tick asks a repaint
@ every HB_PERIOD_US (hb_tick; REDRAW takes only its own mutex), and the main view's paint marks that bar's outline
@ (hb_pre), so that tc_bar_pre / tc_bar_draw paint the bar again, as an animation would. Tells whether those repaints
@ alone bring FS4's black notch back. The key task notes the time held (long_press.s lp_hold_cmp -> hb_note), a
@ release or the hold clears it (hb_clear). Last in the file: the bars' tables are reached from tc_bars (bar_rect).
.equ HB_SLOTS, 8                    @ FS1..FS8 (test 276: FS7 / FS8 too, their bar shown with Hold FS15 / FS16; no bar
                                    @ with Hold Mode / Tuner: hb_note keeps nothing)
.equ HB_PERIOD_US, 20000            @ (test 292, user: 291 a little less responsive; 279's 50 frames/s, its flickers
                                    @ since fixed: the whole screen repainted, tests 282..289)
.equ HB_CLOCK, 0x28da93ad           @ () -> µs
.equ HB_LAST, 32                    @ hb_data: +0 per slot the time held (µs, 0 none), +32 the last repaint asked (µs)

.balign 4
hb_data:                            @ (+36: a hold's end, µs | 1, 0 none: its tail, test 273; +40 per slot: its bar
    .space 60                       @ filled, build B; +48 FS7's wide repaint, test 277; +52 build D's word)
.equ HB_FILLED, 40
.equ HB_WIDE, 48
.equ HB_PREV, 49                    @ hb_edge: hb_any's at the last paint
.equ HB_FLIP, 50                    @ bits per slot: its label and ring set to their colour to come (test 293)
.equ HB_WT, 52                      @ build D (test 298): the word's start (µs | 1, 0 none), its bar, its state, put
.equ HB_WK, 56
.equ HB_WON, 57
.equ HB_WAPP, 58
.equ HB_WORD_US, 2000000            @ the word shown this long (1.5 s still in test 298; test 299: blinking with the
.equ HB_BLINK_US, 400000            @ switch's LED, flash.s FL_BLINKS_US / FL_PERIOD_US / FL_LIT_US, user 2026-12-10)
.equ HB_LIT_US, 250000
.equ HB_TAIL_WIDE_US, 2300000       @ FS7: the flash (flash.s FL_BLINKS_US, 2 s) and a margin
.equ HB_FW, BAR_W - 2 * BAR_EDGE    @ the bar's inside, full width
.equ HB_Q, HB_FW / 4                @ a parameter's gauge at Min (tc_bar_set's rect 5)
.equ HB_SHOW_US, 120000             @ the fill shown from this long into a press (a tap: none)
.equ HB_TAIL, 36
.equ HB_TAIL_US, 500000             @ (test 273, user: the top line's flaw came at the hold's end, the parameter changed:
                                    @ the repaints just after get the hold's ones' treatment)

hb_key:                             @ (k 0..7) -> r0 tc_bar_key[k] (0: no bar); r1-r3 used
    push {r4, lr}
    mov r4, r0
    movs r0, #0
    movs r1, #0
    bl bar_rect                     @ tc_bars
    ldr r1, =tc_bar_key - tc_bars
    add r0, r1
    ldr.w r0, [r0, r4, lsl #2]
    pop {r4, pc}

hb_note:                            @ (µs, slot), the key task: the time the slot's press has been held, noted when it is
    push {r4, r5, lr}               @ FS1..FS6 with a bar (no lock: a word written); r0-r3 used
    mov r4, r0
    mov r5, r1
    cmp r5, #HB_SLOTS
    bhs 9f
    mov r0, r5
    bl hb_key
    cbnz r0, 1f
    mov r0, r5                      @ (test 305: or a switch that cycles, its hold calling a snapshot: the band fills)
    bl cy_tgt_of
    cbz r0, 9f
1:  cmp r4, #0
    it eq
    moveq r4, #1
    adr.w r0, hb_data
    str.w r4, [r0, r5, lsl #2]
9:  pop {r4, r5, pc}

hb_clear:                           @ (slot): its time cleared (its press over), its end noted when it had one (the tail);
    cmp r0, #8                      @ r0-r3 used
    bhs 9f
    push {r4, lr}
.ifdef HB_DIAG
    push {r0}
    bl dg_reset                     @ (diagnostic, test 284: the entries since the last footswitch event)
    pop {r0}
.endif
    adr.w r4, hb_data
    ldr.w r1, [r4, r0, lsl #2]
    movs r2, #0
    str.w r2, [r4, r0, lsl #2]
    ldr r2, =HB_SHOW_US             @ a tap (its fill never shown): no tail (tests 281, 282: no repaints of ours with a
    cmp r1, r2                      @ snapshot change)
    blo 8f
    ldr r3, =HB_CLOCK
    blx r3
    orr r0, r0, #1
    str r0, [r4, #HB_TAIL]
8:  pop {r4, lr}
9:  bx lr

hb_live:                            @ (slot) -> r0 its time held, 0 when none or its press is over; r1-r3 used
    push {r4, lr}
    mov r4, r0
    adr.w r1, hb_data
    ldr.w r0, [r1, r4, lsl #2]
    cbz r0, 5f
    mov r0, r4
    bl lp_pend
    cbz r0, 5f
    adr.w r1, hb_data
    ldr.w r0, [r1, r4, lsl #2]
    pop {r4, pc}
5:  mov r0, r4                      @ (test 311) its hold reached, its action waiting for the release: the hold time + the
    bl lp_arm_age                   @ time since, within HOLD_CANCEL_US; past it (cancelled), 0
    cbz r0, 9f
    bl lp_cancel_r1
    cmp r0, r1
    bhs 8f
    mov r4, r0
    bl lp_hold_get
    add r0, r4
    pop {r4, pc}
8:  movs r0, #0
9:  pop {r4, pc}

hb_tick:                            @ (): the LED task's tick, no lock taken: a repaint every HB_PERIOD_US while a hold
    push {r4, r5, r6, lr}           @ is under way; r0-r3 used
    adr.w r4, hb_data
    bl hb_any                       @ (and its tail, test 273)
    cbz r0, 9f
    ldr r3, =HB_CLOCK
    blx r3
    ldr r1, [r4, #HB_LAST]
    subs r1, r0, r1
    ldr r2, =HB_PERIOD_US
    cmp r1, r2
    blo 9f
    str r0, [r4, #HB_LAST]
    movs r0, #1
    movs r1, #0
    ldr r3, =REDRAW
    blx r3
9:  pop {r4, r5, r6, pc}

hb_any:                             @ () -> r0 non-zero while a hold is under way (FS1..FS6), and HB_TAIL_US after its end
    push {r4, lr}                   @ (test 273); r1-r3 used
    movs r4, #0                     @ (build D's word: within the hold's tail, HB_TAIL_US > HB_WORD_US, its repaints)
1:  mov r0, r4
    bl hb_live
    ldr r1, =HB_SHOW_US             @ only once its fill shows (tests 281, 282: a tap, no repaints)
    cmp r0, r1
    bhs 9f
    mov r0, r4                      @ (test 311: a hold waiting for its release, cancelled too: its bar put back drawn)
    bl lp_arm_age
    cmp r0, #0
    bne 9f
    adds r4, #1
    cmp r4, #HB_SLOTS
    blo 1b
    adr.w r4, hb_data
    ldr r0, [r4, #HB_TAIL]
    cbz r0, 9f
    ldr r3, =HB_CLOCK
    blx r3
    ldr r1, [r4, #HB_TAIL]
    subs r0, r0, r1
    ldr r2, =HB_TAIL_US
    ldrb r3, [r4, #HB_WIDE]         @ after FS7's hold: its tail over the whole flash (test 278, user: 277's two small
    cbz r3, 7f                      @ black areas, FS4's notch and the preset number, left after the hold, the flash's
    ldr r2, =HB_TAIL_WIDE_US        @ repaints past the 500 ms tail)
7:  cmp r0, r2
    bhs 8f
    movs r0, #1
    b 9f
8:  movs r0, #0                     @ (over: cleared)
    str r0, [r4, #HB_TAIL]
9:  pop {r4, pc}

@ Build B (user 2026-12-10): the bar fills as its hold goes, in the look it will have, with no new widget: the
@ gauge's rect (tc_bar_set's 5, a parameter's Min quarter, hidden else) set over the inside, under the label. A
@ bypass on -> off: black from the left; off -> on: its colour from the right. A parameter Min -> Max: its gauge
@ grown from its quarter to the right; Max -> Min: black from the right down to the quarter. Its press over with no
@ change (released before the hold) or its hold done: the bar set again as its key says (tc_bar_set, the key cleared
@ to force it). Under the widget lock (hb_pre).
hb_fill:
    push {r4, r5, r6, r7, r8, r9, r10, r11, lr}
    sub sp, #8
    movs r4, #0
1:  mov r0, r4
    bl hb_live
    mov r5, r0
    adr.w r6, hb_data
    add r6, #HB_FILLED
    ldrb r0, [r6, r4]
    cbnz r5, 3f
    cmp r0, #0                      @ not held, not filled: nothing
    beq 8f
    movs r0, #0                     @ its fill over: the bar set again as it is now
    strb r0, [r6, r4]
    ldrb r1, [r6, #HB_FLIP - HB_FILLED]
    movs r2, #1
    lsls r2, r4
    bic r1, r1, r2
    strb r1, [r6, #HB_FLIP - HB_FILLED]
    bl hb_tabs
    ldr r1, =tc_bar_key - tc_bars
    add r0, r1
    ldr.w r2, [r0, r4, lsl #2]
    cmp r2, #0
    beq 8f
    movs r1, #0
    str.w r1, [r0, r4, lsl #2]
    uxth r1, r2
    lsrs r2, r2, #16
    mov r0, r4
    bl tc_bar_set
    adr.w r0, hb_data               @ (build D: its word, if shown, put again over the label tc_bar_set just set)
    ldrb r1, [r0, #HB_WK]
    cmp r1, r4
    bne 8f
    movs r1, #0
    strb r1, [r0, #HB_WAPP]
    b 8f
3:  bl hb_tabs                      @ held: its key
    mov r11, r0
    ldr r1, =tc_bar_key - tc_bars
    add r0, r1
    ldr.w r7, [r0, r4, lsl #2]      @ r7 its key: picture | state << 16
    cmp r7, #0
    beq 8f
    ldr r0, =HB_SHOW_US
    cmp r5, r0
    blo 8f
    movs r0, #1
    strb r0, [r6, r4]
    bl lp_hold_get                  @ r8 its share done, 0..HB_FW: HB_FW * (held - HB_SHOW_US) / (the hold time -
    ldr r2, =HB_SHOW_US             @ HB_SHOW_US): from nothing when it shows (test 295, user: at 0.6 s the fill not
    subs r1, r0, r2                 @ smooth; it showed at once a fifth done, HB_SHOW_US of 0.6 s, then ran on in big
    it ls                           @ steps)
    movls r1, #1
    subs r0, r5, r2
    movs r2, #HB_FW
    mul r0, r0, r2
    udiv r8, r0, r1
    cmp r8, #HB_FW
    it hi
    movhi r8, #HB_FW
    ldr r1, =tc_bar_xy - tc_bars    @ [sp] its inside's left, [sp + 4] its top
    add r1, r11
    ldr.w r1, [r1, r4, lsl #2]
    uxth r0, r1
    adds r0, #BAR_EDGE
    str r0, [sp]
    lsrs r1, r1, #16
    subs r1, #BAR_EDGE
    str r1, [sp, #4]
    uxth r0, r7                     @ r10 its colour
    movw r1, #EAR_ID + 2
    subs r0, r0, r1
    bl tc_cat_colour
    mov r10, r0
    ubfx r9, r7, #16, #3            @ r9 its state
    ldr r1, =tc_hold_kb - tc_bars
    add r1, r11
    ldrb.w r1, [r1, r4, lsl #1]
    mov r11, r1                     @ (test 311, user: a cancel zone) past the hold time, its action waits for the release:
    bl lp_hold_get                  @ r11 its fill's width left + 1 (0: not past), the fill in its colour, eaten from the
    mov r1, r11                     @ side it began (test 312, user: 311's grey, emptying from the right, the wrong way)
    movs r11, #0                    @ over HOLD_CANCEL_US; released once eaten: nothing (hb_live 0 then: the bar back)
    cmp r5, r0
    blo 31f
    push {r1}
    bl lp_cancel_r1
    add r2, r0, r1
    subs r0, r2, r5
    movs r2, #HB_FW
    mul r0, r0, r2
    udiv r11, r0, r1
    cmp r11, #HB_FW
    it hi
    movhi r11, #HB_FW
    add r11, #1
    pop {r1}
31: cmp r1, #2
    bne 20f
    tst r9, #4                      @ a parameter
    beq 12f
    and r0, r9, #3                  @ at Min -> Max: its gauge from the quarter, in its colour (dimmed: half)
    cmp r0, #2
    bne 11f
    mov r0, r10
    bl bar_half
    mov r10, r0
11: mov r6, r8                      @ r6 its width: from nothing (test 299: Min empty, no quarter)
    ldr r5, [sp]                    @ r5 its left
    mov r9, r10
    b 30f
12: mov r6, r8                      @ at Max -> Min: black from the right, the whole way down (test 298, user: the bar down
    movs r9, #0                     @ to Min for Min; its quarter back with the Min state when it is done)
    b 25f
20: b 29f                          @ (test 299, user: build C left aside, the label and ring as they are, the fill drawn
                                    @ over the label: tc_bar_draw) a bypass. Build C (test 290, user 2026-12-10): from
    cmp r8, #HB_FW / 2              @ halfway, its label (and its
    blo 29f                         @ shadow) in the colour it will have: on -> off its block's colour, off -> on the On
    and r0, r9, #3                  @ ring's (white, black on a light colour); tc_bar_set puts it back when it ends
    ldrb r1, [r6, #HB_FLIP - HB_FILLED] @ (test 293, user: 292's fill slowed on bypasses: set once, not at each frame)
    lsrs r1, r4
    tst r1, #1
    bne 29f
    ldrb r1, [r6, #HB_FLIP - HB_FILLED]
    movs r2, #1
    lsls r2, r4
    orrs r1, r2
    strb r1, [r6, #HB_FLIP - HB_FILLED]
    mov r5, r10
    cmp r0, #1
    beq 26f
    mov r0, r10
    bl bar_ring_on
    mov r5, r0
26: mov r0, r4                      @ its ring too (test 291, user: the outline with the label)
    movs r1, #1
    bl bar_rect
    mov r1, r5
    ldr r3, =CH_RECT_COLOUR
    blx r3
    mov r0, r4
    bl bar_label
    ldrb r1, [r0, #LBL_ON]
    cbz r1, 29f
    mov r1, r5
    ldr r3, =TEXT_COLOUR
    blx r3
    add.w r0, r4, #8
    bl bar_label
    mov r1, r5
    ldr r3, =TEXT_COLOUR
    blx r3
29: and r0, r9, #3
    mov r6, r8
    cmp r0, #1
    bne 21f
    movs r9, #0                     @ on -> off: black from the right (test 275, user: 274's ways the wrong ones)
    b 25f
21: mov r9, r10                     @ off -> on: its colour from the left
    ldr r5, [sp]
    b 30f
25: ldr r5, [sp]
    add.w r5, r5, #HB_FW
    subs r5, r5, r6
    cmp.w r11, #0                   @ (test 313, user: the cancel zone grey, going back the way the fill came: a fill
    beq 32f                         @ from the right (Max / On -> Min / Off) back to the right; 312 ate it from its
    mov r0, r4                      @ start side, in its colour); test 314 (user: 313 greyed the black, not the bar; A):
    movs r1, #2                     @ the inside black, its gloss and shade hidden (the bar set again as its key says once
    bl bar_rect                     @ its fill is over: tc_bar_set above), a grey bar coming back from the left
    movs r1, #0
    ldr r3, =CH_RECT_COLOUR
    blx r3
    mov r0, r4
    movs r1, #3
    bl bar_hide
    mov r0, r4
    movs r1, #4
    bl bar_hide
    sub.w r6, r11, #1
    rsb r6, r6, #HB_FW
    ldr r5, [sp]
    ldr r9, =HOLD_GREY
    b 32f
30: cmp.w r11, #0                   @ (test 313: a fill from the left (Min / Off -> Max / On) back to the left, grey)
    beq 32f
    sub.w r6, r11, #1
    ldr r5, [sp]
    ldr r9, =HOLD_GREY
32: cmp r6, #0
    beq 8f
    mov r0, r4
    bl bar_height
    subs r0, #2 * BAR_EDGE
    orr r3, r6, r0, lsl #16
    mov r10, r3
    mov r0, r4
    movs r1, #5
    bl bar_rect
    mov r1, r5
    ldr r2, [sp, #4]
    mov r3, r10
    bl bar_put                      @ (r9 its colour)
8:  adds r4, #1
    cmp r4, #HB_SLOTS
    blo 1b
    add sp, #8
    pop {r4, r5, r6, r7, r8, r9, r10, r11, pc}

hb_top:                             @ (): the top line marked, the preset number, its name, the snapshot icon and the
    push {r4, lr}                   @ image right of the name (tests 272, 285); r0-r3 used
    ldr r0, =PNUM
    ldr r0, [r0, #0x2c]
    bl bdg_mark
    ldr r0, =PNAME
    ldr r0, [r0, #0x2c]
    bl bdg_mark
    ldr r0, =ICON_W
    ldr r0, [r0, #0x20]
    bl bdg_mark
    ldr r0, =VIEW + 0xb90
    ldr r0, [r0, #0x20]
    bl bdg_mark
    pop {r4, pc}

hb_edge:                            @ () -> r0 hb_any's, r1 1 at the first paint after a hold and its tail (test 288:
    push {r4, lr}                   @ the tempo, left alone meanwhile (tc_bpm_pre), erased and drawn again then, after
    bl hb_any                       @ tc_paint_pre's rule: test 287's diagnostic, user: nothing marked at the top right,
    adr.w r2, hb_data               @ a piece of the preset number and FS4's notch gone after each hold); r2, r3 used
    ldrb r1, [r2, #HB_PREV]
    cmp r0, #0
    ite ne
    movne r3, #1
    moveq r3, #0
    strb r3, [r2, #HB_PREV]
    it ne
    movne r1, #0
    pop {r4, pc}

@ Build D (test 298, user 2026-12-10): a hold done, its bar says ON / OFF (a bypass) or MAX / MIN (a parameter) in
@ its label's place, still (no blink), bright (white, black on a light inside), HB_WORD_US, then its label again
@ (tc_bar_set, the key cleared to force it). Only a bar tall enough for a label (BAR_H_ONE).
hb_word_set:                        @ (slot, on): flash.s tc_flash_start, under the widget lock; r0-r3 used
    push {r4, r5, r6, lr}
    mov r5, r0
    mov r6, r1
    bl hb_word_end                  @ (test 303, user: three holds at once left a bar on "ON": one word at a time, the
    mov r0, r5                      @ one before ended, its label back)
    mov r1, r6
    adr.w r4, hb_data
    strb r0, [r4, #HB_WK]
    strb r1, [r4, #HB_WON]
    movs r0, #0
    strb r0, [r4, #HB_WAPP]
    ldr r3, =HB_CLOCK
    blx r3
    orr r0, r0, #1
    str r0, [r4, #HB_WT]
    pop {r4, r5, r6, pc}

hb_word_cancel:                     @ (slot, or -1 any): the word ended at the next paint (test 303, user: its switch
    adr.w r1, hb_data               @ pressed again, or a preset change); no lock (a store: its start set to 1, long past)
    ldr r2, [r1, #HB_WT]
    cbz r2, 9f
    adds r3, r0, #1
    beq 1f
    ldrb r2, [r1, #HB_WK]
    cmp r2, r0
    bne 9f
1:  movs r2, #1
    str r2, [r1, #HB_WT]
9:  bx lr

hb_word_end:                        @ (): the word, if any, over: its label back (tc_bar_set, the key cleared to force
    push {r4, r5, lr}               @ it); under the widget lock
    adr.w r4, hb_data
    ldr r0, [r4, #HB_WT]
    cbz r0, 9f
    movs r0, #0
    str r0, [r4, #HB_WT]
    ldrb r5, [r4, #HB_WK]
    bl hb_tabs
    ldr r1, =tc_bar_key - tc_bars
    add r0, r1
    ldr.w r2, [r0, r5, lsl #2]
    cbz r2, 9f
    movs r1, #0
    str.w r1, [r0, r5, lsl #2]
    uxth r1, r2
    lsrs r2, r2, #16
    mov r0, r5
    bl tc_bar_set
9:  pop {r4, r5, pc}

hb_word_tick:                       @ (): hb_pre, after hb_fill: the word put, or over (its label back)
    push {r4, r5, lr}
    adr.w r4, hb_data
    ldr r0, [r4, #HB_WT]
    cmp r0, #0
    beq 9f
    ldr r3, =HB_CLOCK
    blx r3
    ldr r1, [r4, #HB_WT]
    subs r0, r0, r1
    ldr r2, =HB_WORD_US
    cmp r0, r2
    blo 5f
    bl hb_word_end                  @ over
    b 9f
5:  ldr r1, =HB_BLINK_US            @ (test 299, user: blinking with the switch's LED, flash.s: lit FL_LIT_US of each
    udiv r2, r0, r1                 @ FL_PERIOD_US) r5 1 lit, 2 dark
    mls r0, r2, r1, r0
    ldr r1, =HB_LIT_US
    cmp r0, r1
    ite lo
    movlo r5, #1
    movhs r5, #2
    ldrb r0, [r4, #HB_WAPP]         @ (0 not put yet, 1 shown, 2 hidden)
    cbnz r0, 6f
    ldrb r0, [r4, #HB_WK]
    ldrb r1, [r4, #HB_WON]
    bl hb_word_put
    cbnz r0, 7f
    str r0, [r4, #HB_WT]            @ (not put: no word, its label left alone)
    b 9f
7:  movs r0, #1
    strb r0, [r4, #HB_WAPP]
6:  ldrb r0, [r4, #HB_WAPP]
    cmp r0, r5
    beq 9f
    strb r5, [r4, #HB_WAPP]
    ldrb r0, [r4, #HB_WK]
    cmp r5, #1
    ite eq
    moveq r1, #1
    movne r1, #0
    bl bar_label_vis
9:  pop {r4, r5, pc}

hb_filled:                          @ (k) -> r0 non-zero while its bar fills (tc_bar_draw); r1 used
    adr.w r1, hb_data
    add r1, #HB_FILLED
    ldrb r0, [r1, r0]
    bx lr

hb_word_put:                        @ (k, on): its labels say the word
    push {r4, r5, r6, r7, r8, r9, r10, lr}
    mov r4, r0
    mov r10, r1
    bl hb_key
    mov r5, r0                      @ r5 its key
    cmp r5, #0
    beq 9f
    mov r0, r4
    bl bar_height
    mov r8, r0                      @ r8 its height
    cmp r8, #BAR_H_ONE
    blo 9f
    bl hb_tabs
    mov r9, r0
    ldr r1, =tc_bar_xy - tc_bars
    add r1, r9
    ldr.w r1, [r1, r4, lsl #2]
    uxth r6, r1                     @ r6 its left
    lsrs r7, r1, #16                @ r7 its top
    ldr r1, =tc_hold_kb - tc_bars   @ the word
    add r1, r9
    ldrb.w r1, [r1, r4, lsl #1]
    adr.w r9, hb_words
    cmp r1, #3                      @ (test 308) a cycle's bar: the number of the snapshot the hold called (on: it + 1)
    bne 1f
    sub.w r0, r10, #1
    add.w r0, r0, #EAR_SNAP_CAT
    bl bar_abbr
    mov r9, r0
    b 5f
1:  cmp r1, #2
    it eq
    addeq r9, r9, #8
    cmp r10, #0
    it ne
    addne r9, r9, #4                @ r9 the word (its length: 3, or 2 for "ON")
5:
    uxth r0, r5                     @ its inside's colour as it is now: black off or at Min; its colour on (half dimmed)
    movw r1, #EAR_ID + 2
    subs r0, r0, r1
    bl tc_cat_colour
    ubfx r1, r5, #16, #3
    and r2, r1, #3
    cmp r2, #0
    beq 2f
    tst r1, #4
    bne 2f
    cmp r2, #2
    bne 3f
    bl bar_half
    b 3f
2:  movs r0, #0
3:  bl bar_ring_on                  @ the word: white on a dark inside, black on a light one
    mov r10, r0                     @ r10 its colour
    mov r5, r4                      @ its label, then its shadow 1 px right
4:  mov r0, r5
    bl bar_label
    mov r1, r10
    ldr r3, =TEXT_COLOUR
    blx r3
    mov r0, r5
    bl bar_label
    mov r1, r9
    movs r2, #3
    ldrb r3, [r9, #2]
    cmp r3, #0
    it eq
    moveq r2, #2
    ldrb r3, [r9, #1]
    cmp r3, #0
    it eq
    moveq r2, #1
    ldr r3, =SET_TEXT
    blx r3
    mov r0, r5
    bl bar_label
    add.w r1, r6, #BAR_W / 2
    cmp r5, #8
    it hs
    addhs r1, #1
    sub.w r2, r7, r8, lsr #1
    subs r2, #LBL_DOWN
    ldr r3, =TEXT_POS
    blx r3
    cmp r5, #8
    add.w r5, r5, #8
    blo 4b
    mov r0, r4
    movs r1, #1
    bl bar_label_vis
    movs r0, #1                     @ -> r0 1 put, 0 not (no bar, or too thin for a label)
    pop {r4, r5, r6, r7, r8, r9, r10, pc}
9:  movs r0, #0
    pop {r4, r5, r6, r7, r8, r9, r10, pc}

.balign 4
hb_words:                           @ 4 bytes each: a bypass off / on, a parameter Min / Max
    .ascii "OFF\0ON\0\0MIN\0MAX\0"

hb_tabs:                            @ () -> r0 tc_bars (the tables after it: tc_bar_key - tc_bars ...); r1, r2 used
    movs r0, #0
    movs r1, #0
    b bar_rect

hb_pre:                             @ (): the main view's paint (tc_paint_pre, under the widget lock, before the passes
    push {r4, r5, r6, lr}           @ that read the marks): a held slot's bar marked, all its shown rects (build A: its
    bl hb_fill                      @ (build B: the held bars' fill set first, then marked below)
    bl hb_word_tick                 @ (build D: a hold's word, then its label back)
    bl cy_band                      @ (test 305: a cycle's hold, Play View's band filling, box_badge.s)
    bl hb_any                       @ outline alone left the bar black, the other rects not drawn), painted again.
    cbnz r0, 10f
    adr.w r1, hb_data               @ (none: FS7's wide repaint over)
    strb r0, [r1, #HB_WIDE]
    b 0f
10: adr.w r1, hb_data               @ test 277: FS7 held (or its tail), every box painted again, as test 237 did for the
    movs r2, #1                     @ big black rectangle (test 276: back from the hold's start on FS7; the extra box's
    strb r2, [r1, #HB_WIDE]         @ repaint area spans the grid, its unmarked boxes left black). Test 282: any FS
    bl fl_mark_all                  @ (user, 278's photo: a one-frame flicker on the band's right end, a hold on FS3 / FS4
                                    @ / FS6; FS7's whole repaint never showed it), its tail over the flash too
12: movs r0, #3                     @ (test 270, experiment) a hold under way: FS4's whole box painted again too (the
                                    @ notch: none of the view's widgets is marked at FS4's edge, tests 267 / 268d; the
    bl fl_mark_box                  @ repainted area's own edge, from the screen's origin?) Test 270: notch gone (user)
    bl hb_top                       @ (test 271) and the preset number (top right, test 270's micro area left there);
                                    @ test 272 (271: still there): the whole top line, the name, the snapshot icon and
                                    @ the image right of the name (VIEW + 0xb90, the stock view's 8th group)
0:  movs r5, #0
1:  mov r0, r5
    bl hb_live
    cbz r0, 2f
    mov r0, r5
    bl hb_key
    cbz r0, 2f
    movs r6, #0
3:  mov r0, r5
    mov r1, r6
    bl bar_rect
    ldrb r1, [r0, #0x15]            @ shown
    cbz r1, 4f
    ldr r0, [r0, #0x18]
    bl bdg_mark
4:  adds r6, #1
    cmp r6, #BAR_RECTS
    blo 3b
2:  adds r5, #1
    cmp r5, #HB_SLOTS
    blo 1b
    movs r5, #0                     @ then the bars' hidden labels unmarked (build A2, 1st try on FS4's notch: test 242's
5:  mov r0, r5                      @ diagnostic found them marked, hidden, near FS4's corner, erased there at each paint)
    bl bar_label
    ldrb r1, [r0, #0x2a]            @ shown
    cbnz r1, 6f
    ldr r3, [r0, #0x2c]
    bl tc_gunmark
6:  adds r5, #1
    cmp r5, #LBL_N
    blo 5b
    pop {r4, r5, r6, pc}

.ltorg
