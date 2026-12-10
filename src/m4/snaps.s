@ snaps.s - eight snapshots on the HX Stomp XL: HXtra's more_snapshots.s bank mechanism with banks of four. The snapshot
@ manager holds four 0x278-byte records (bank A, snapshots 1..4); bank B (5..8) waits in snaps_shadow, and a move to
@ the other bank swaps the two and recalls the snapshot through the stock select, from the record the sound came from.
@ Reached by the Command Center Snapshot command, whose Press / Release values go up to 10 (7..10 = snapshots 5..8).
@ Stage 1: bank B lives in RAM, made anew after each preset load; a save flips to bank A around the serializers so a
@ preset is never written with bank B's records. Included by tap_combo.s; build_tap.py places the hooks.

.equ SN_MANAGER,  0x2812d46c
.equ SN_SELECT,   0x28de8dcd        @ (manager, index 0..3): stock select; rejects > 3 after side effects, never give it 4..
.equ SN_REC_INIT, 0x28de718d        @ (manager, record, name): a record's defaults; takes the manager's lock itself
.equ SN_LOCK,     0x28e2ae81        @ (manager + 4)
.equ SN_UNLOCK,   0x28e2aef9
.equ SN_MEMCPY,   0x28e2af79
.equ SN_MEMSET,   0x28e2afb9
.equ SN_REDRAW,   0x28dbb631
.equ SN_REC,      0x278
.equ SN_RECS,     0xc
.equ SN_N,        4                 @ records a bank
.equ SN_CUR,      0xa03
.equ SN_PREV,     0xa04
.equ SN_BUSY,     0xc81
.equ SN_CTRLS,    0xa01             @ controller entries: 7 bytes from a record's +0x28, at most 64
.equ SN_SWITCHES, 0xa02             @ footswitch entries: 9 bytes from +0x1e8, at most 14
.equ SN_PAINTER,  0x28dcba41        @ (view, box, snapshot 0..3): the main view's snapshot box
.equ SN_PARSE_BODY, 0x28dea145      @ the preset snapshot parser past its push.w
.equ SN_LED_BODY, 0x28dd89d1        @ the footswitch LED refresh past its push.w
.equ SN_SER1_BODY, 0x28df0909       @ the serializers past their push.w
.equ SN_SER2_BODY, 0x28df0d39

.thumb_func
.global tc_snap_goto
snaps_goto:                         @ (the same, for a local branch)
tc_snap_goto:                       @ the snapshot action's select (manager, 0..7): the live bank's, or across to the other
    ldrb.w r2, [r0, #SN_BUSY]
    cbnz r2, 8f
    adr.w r2, snaps_data
    ldrb r2, [r2]                   @ the live bank
    lsrs r3, r1, #2
    and r1, r1, #3
    cmp r2, r3
    beq 8f
    ldrb.w r2, [r0, #SN_CUR]        @ the index being left
    b snaps_cross
8:  and r1, r1, #3
    ldr r12, =SN_SELECT
    bx r12

snaps_cross:                        @ (manager, index, index being left): the other bank, then select(index)
    push {r3-r11, lr}
    mov r4, r0
    mov r5, r1
    mov r11, r2
    adr.w r6, snaps_data
    ldrb r0, [r6, #1]
    cbnz r0, 2f
    adr.w r0, snaps_shadow          @ bank B since the preset loaded: four default records, select fills them
    movs r1, #0
    movw r2, #SN_N * SN_REC
    ldr r3, =SN_MEMSET
    blx r3
    movs r7, #0
1:  adr.w r1, snaps_shadow
    mov.w r2, #SN_REC
    mla r1, r2, r7, r1
    adr.w r2, snaps_names
    add.w r2, r2, r7, lsl #4
    mov r0, r4
    ldr r3, =SN_REC_INIT
    blx r3
    adds r7, #1
    cmp r7, #SN_N
    bne 1b
    movs r0, #1
    strb r0, [r6, #1]
2:  add.w r0, r4, #4
    ldr r3, =SN_LOCK
    blx r3
    bl snaps_swap
    bl snaps_match
    cmp r5, #0                      @ j, another index: its record stands in for the one being left while select runs
    ite eq
    moveq r7, #1
    movne r7, #0
    mov r0, r7
    bl snaps_record
    mov r9, r0
    adr.w r0, snaps_temp
    mov r1, r9
    bl snaps_copy
    adr.w r1, snaps_shadow          @ the record just swapped out holds the sound being left, with its edits
    mov.w r2, #SN_REC
    mla r1, r2, r11, r1
    mov r0, r9
    bl snaps_copy
    ldrb.w r8, [r4, #SN_PREV]
    strb.w r7, [r4, #SN_CUR]
    ldrb r0, [r6]                   @ the other bank live from here: its records are in place, and the boxes select
    eor r0, r0, #1                  @ repaints (the snapshot left, the one reached) take their bank from this byte
    strb r0, [r6]
    add.w r0, r4, #4
    ldr r3, =SN_UNLOCK
    blx r3
    ldr r0, =VIEW                   @ the boxes left alone while select runs (the flag the stock paint honours): a paint
    ldrb r7, [r0, #3]               @ meanwhile showed the stand-in record and the blocks' states half done, a flicker
    movs r1, #1                     @ and a late on/off across banks (user, 2026-11-30); the redraw below paints them once
    strb r1, [r0, #3]
    mov r0, r4
    mov r1, r5
    ldr r3, =SN_SELECT
    blx r3
    mov r10, r0
    add.w r0, r4, #4
    ldr r3, =SN_LOCK
    blx r3
    mov r0, r9
    adr.w r1, snaps_temp
    bl snaps_copy
    strb.w r8, [r4, #SN_PREV]
    add.w r0, r4, #4
    ldr r3, =SN_UNLOCK
    blx r3
    ldr r0, =VIEW                   @ the boxes painted again, as they were before
    strb r7, [r0, #3]
    movs r0, #1
    movs r1, #0
    ldr r3, =SN_REDRAW
    blx r3
    mov r0, r10
    pop {r3-r11, pc}

snaps_match:                        @ (r4 the manager) after a swap: the incoming bank's controller and footswitch entries as the
    push {r4-r8, lr}                @ outgoing bank's wherever their keys differ (an assignment made meanwhile)
    add.w r4, r4, #SN_RECS
    ldrb.w r7, [r4, #SN_CTRLS - SN_RECS]
    cmp r7, #64
    it hi
    movhi r7, #64
    ldrb.w r8, [r4, #SN_SWITCHES - SN_RECS]
    cmp.w r8, #14
    it hi
    movhi.w r8, #14
    adr.w r5, snaps_shadow
    movs r6, #SN_N
1:  add.w r0, r4, #0x28
    add.w r1, r5, #0x28
    mov r2, r7
    movs r3, #7
    bl snaps_match_entries
    add.w r0, r4, #0x1e8
    add.w r1, r5, #0x1e8
    mov r2, r8
    movs r3, #9
    bl snaps_match_entries
    add.w r4, r4, #SN_REC
    add.w r5, r5, #SN_REC
    subs r6, #1
    bne 1b
    pop {r4-r8, pc}

snaps_match_entries:                @ (to, from, count, size): entry i from from where its first byte differs
    cbz r2, 4f
    push {r4, r5}
1:  ldrb r4, [r0]
    ldrb r5, [r1]
    cmp r4, r5
    beq 3f
    movs r4, #0
2:  ldrb r5, [r1, r4]
    strb r5, [r0, r4]
    adds r4, #1
    cmp r4, r3
    bne 2b
3:  add r0, r3
    add r1, r3
    subs r2, #1
    bne 1b
    pop {r4, r5}
4:  bx lr

snaps_swap:                         @ the manager's four records and snaps_shadow trade places (r4 the manager)
    push {r4-r6, lr}
    add.w r4, r4, #SN_RECS
    adr.w r5, snaps_shadow
    movs r6, #SN_N
1:  adr.w r0, snaps_temp
    mov r1, r4
    bl snaps_copy
    mov r0, r4
    mov r1, r5
    bl snaps_copy
    mov r0, r5
    adr.w r1, snaps_temp
    bl snaps_copy
    add.w r4, r4, #SN_REC
    add.w r5, r5, #SN_REC
    subs r6, #1
    bne 1b
    pop {r4-r6, pc}

snaps_record:                       @ (index) -> its record in the manager (r4)
    mov.w r1, #SN_REC
    mla r0, r0, r1, r4
    adds r0, #SN_RECS
    bx lr

snaps_copy:                         @ (to, from): a record
    mov.w r2, #SN_REC
    ldr r3, =SN_MEMCPY
    bx r3

.thumb_func
.global tc_cur_abs
snaps_cur_abs:                      @ (the same, for a local bl)
tc_cur_abs:                        @ in place of a current-snapshot read (manager) in the Command Center LED code: 0..7;
    adr.w r1, snaps_data            @ during a save's flip, the snapshot played (test 74: FS1's snapshot 5 LED changed)
    ldrb r2, [r1, #2]
    cbnz r2, 1f
    ldrb.w r0, [r0, #SN_CUR]
    ldrb r1, [r1]
    add.w r0, r0, r1, lsl #2
    bx lr
1:  adr.w r0, snaps_save_cur
    ldrb r0, [r0]
    bx lr

.thumb_func
.global tc_colour_abs
snaps_colour_abs:                   @ (the same, for a local bl)
tc_colour_abs:                      @ in place of the snapshot colour read (manager, 0..7) there: from the bank it lives in
    adr.w r2, snaps_data
    ldrb r3, [r2]
    lsrs r12, r1, #2
    and r1, r1, #3
    cmp r3, r12
    beq 1f                          @ the live bank: the manager's record
    ldrb r3, [r2, #1]
    cbz r3, 2f                      @ no other bank yet: no colour
    adr.w r0, snaps_shadow - SN_RECS
1:  mov.w r3, #SN_REC
    mla r0, r3, r1, r0
    ldrb.w r0, [r0, #SN_RECS + 0x26c]
    bx lr
2:  movs r0, #0
    bx lr

@ The snapshots a footswitch's Snapshot command calls, over every snapshot of the preset: HX Edit saves the command's
@ values in each snapshot (a footswitch entry, 9 bytes from a record's +0x1e8: CC slot, then the parameters 0..7), and
@ select applies the one reached (0x28de9080). User's FS cycling 1 -> 2 -> 3 (test 127, 2026-12-02).
snaps_fs_set:                       @ (manager, CC slot) -> r0 bit i set when some snapshot's entry calls snapshot i + 1
    push {r4, r5, r6, r7, r8, lr}   @ (Press, else Release, 3..10); 0 without an entry
    mov r4, r0
    mov r7, r1
    ldrb.w r5, [r4, #SN_SWITCHES]
    cmp r5, #14
    it hi
    movhi r5, #14
    movs r6, #0
1:  cmp r6, r5
    bhs 8f
    movs r0, #9
    mla r8, r0, r6, r4
    ldrb.w r0, [r8, #SN_RECS + 0x1e8]
    cmp r0, r7
    beq 2f
    adds r6, #1
    b 1b
2:  movs r0, #9                     @ r8 the entry's offset in a record
    mul r8, r0, r6
    add.w r8, r8, #0x1e8
    movs r6, #0                     @ r6 the set
    movs r5, #0                     @ r5 snapshot 0..7
3:  adr.w r2, snaps_data
    ldrb r3, [r2]
    lsrs r12, r5, #2
    and r1, r5, #3
    mov r0, r4
    cmp r3, r12
    beq 4f                          @ the live bank: the manager's record
    ldrb r3, [r2, #1]
    cbz r3, 6f                      @ no other bank yet
    adr.w r0, snaps_shadow - SN_RECS
4:  mov.w r3, #SN_REC
    mla r0, r3, r1, r0
    add r0, r8
    ldrb.w r1, [r0, #SN_RECS]       @ (this record's entry there: this switch's, else skipped: audit, test 143)
    cmp r1, r7
    bne 6f
    ldrb.w r1, [r0, #SN_RECS + 3]   @ Press (parameter 2)
    cbnz r1, 5f
    ldrb.w r1, [r0, #SN_RECS + 4]   @ Release
5:  subs r1, #3
    cmp r1, #8
    bhs 6f
    movs r0, #1
    lsls r0, r1
    orrs r6, r0
6:  adds r5, #1
    cmp r5, #8
    blo 3b
    mov r0, r6
    pop {r4, r5, r6, r7, r8, pc}
8:  movs r0, #0
    pop {r4, r5, r6, r7, r8, pc}

snaps_fs_val:                       @ (manager, CC slot, snapshot 0..7) -> r0 that snapshot's entry value for the switch
    push {r4, r5, r6, r7, r8, lr}   @ (Press, else Release: the snapshot a press there calls); 0 without one (test 223)
    mov r4, r0
    mov r7, r1
    mov r8, r2
    ldrb.w r5, [r4, #SN_SWITCHES]
    cmp r5, #14
    it hi
    movhi r5, #14
    movs r6, #0
1:  cmp r6, r5
    bhs 8f
    movs r0, #9
    mla r0, r0, r6, r4
    ldrb.w r0, [r0, #SN_RECS + 0x1e8]
    cmp r0, r7
    beq 2f
    adds r6, #1
    b 1b
2:  movs r0, #9                     @ r6 the entry's offset in a record
    mul r6, r0, r6
    add.w r6, r6, #0x1e8
    adr.w r2, snaps_data
    ldrb r3, [r2]
    lsr.w r12, r8, #2
    and r1, r8, #3
    mov r0, r4
    cmp r3, r12
    beq 4f                          @ the live bank: the manager's record
    ldrb r3, [r2, #1]
    cmp r3, #0
    beq 8f                          @ no other bank yet
    adr.w r0, snaps_shadow - SN_RECS
4:  mov.w r3, #SN_REC
    mla r0, r3, r1, r0
    add r0, r6
    ldrb.w r1, [r0, #SN_RECS]       @ (this record's entry there: this switch's)
    cmp r1, r7
    bne 8f
    ldrb.w r1, [r0, #SN_RECS + 3]   @ Press
    cbnz r1, 5f
    ldrb.w r1, [r0, #SN_RECS + 4]   @ Release
5:  mov r0, r1
    pop {r4, r5, r6, r7, r8, pc}
8:  movs r0, #0
    pop {r4, r5, r6, r7, r8, pc}

.thumb_func
.global tc_snap_paint
snaps_paint:                       @ (the same, for a local bl)
tc_snap_paint:                      @ the main view's snapshot box (view, box, 0..7): the painter knows four records and pictures;
    push {r4, lr}                   @ its record reads (tc_pr_*) take the bank of the snapshot painted, kept meanwhile in
    adr.w r12, snaps_data           @ snaps_data + 4 (0xff: none, the stock reads)
    lsrs r3, r2, #2
    strb r3, [r12, #4]
    and r2, r2, #3
    movs r3, #0x24                  @ the box picture's ID forgotten: the painter sets a picture only when it differs from
    mla r3, r3, r1, r0              @ the one shown, and the 1..4 picture it wants is the very one a bank A box shows, so
    mov.w r12, #0                   @ a move to bank B kept it (Snapshot mode, full-size pictures)
    str.w r12, [r3, #0x60]
    ldr r3, =SN_PAINTER
    blx r3
    adr.w r12, snaps_data
    movs r1, #0xff
    strb r1, [r12, #4]
    pop {r4, pc}

@ The painter's reads of a record (manager, 0..3), each from the bank of the box painted: the live one -> the manager,
@ the other -> snaps_shadow (records at the same offsets); no other bank yet -> a default (no colour, not edited, its
@ default name)
.thumb_func
.global tc_pr_colour
tc_pr_colour:                       @ (the painter's colour read: r4 the box, r1 the snapshot 0..3) also noted for its camera
    push {r0, r1, r2, r3, r12, lr}  @ with its bank (snap_cam.s tc_scam_note)
    adr.w r12, snaps_data
    ldrb r2, [r12, #4]
    cmp r2, #0xff
    it eq
    ldrbeq r2, [r12]
    and r1, r1, #3
    add.w r1, r1, r2, lsl #2
    mov r0, r4
    bl tc_scam_note
    pop {r0, r1, r2, r3, r12, lr}
    ldr r12, =0x28de8dbd
    b snaps_pr
.thumb_func
.global tc_pr_edited
tc_pr_edited:
    ldr r12, =0x28de96e1
    b snaps_pr

.thumb_func
.global tc_setimage_any
tc_setimage_any:                    @ every setImage (the veneer 0x28e2ade0 sends it here): while bank B is live, a stock
    adr.w r12, snaps_data           @ Icon_Snapshot1..4 picture (the live 0..3) -> its 5..8 copy (icon58_map.inc)
    ldrb.w r12, [r12]
    cmp.w r12, #1
    bne 9f
    push {r2, r3}
    adr.w r2, tc_icon58_map
    movs r3, #ICON58_N
1:  ldrh.w r12, [r2], #4
    cmp r12, r1
    beq 2f
    subs r3, #1
    bne 1b
    b 3f
2:  ldrh r1, [r2, #-2]
3:  pop {r2, r3}
9:  ldr r12, =SET_IMAGE_ROM
    bx r12
.ltorg
.balign 4
tc_icon58_map:
.include "icon58_map.inc"

tc_snap58:                                    @ (r1 a picture ID) for tc_setimage: painting a box of snapshot 5..8, a stock picture
    adr.w r2, snaps_data            @ of 1..4 -> its 5..8 copy (camera.py): narrow in the grid (snap58_map.inc), full size
    ldrb r2, [r2, #4]               @ in the other modes (snap58f_map.inc); r0 1, r1 the copy, r2 past its entry; else 0
    cmp r2, #1
    bne 8f
    push {r1, lr}
    bl tc_grid
    pop {r1, lr}
    cbz r0, 3f
    push {r1, lr}                   @ (the chain row Off: the tall narrow copies)
    bl tc_tall
    pop {r1, lr}
    cbz r0, 4f
    adr.w r2, tc_snap58t_map
    movs r3, #SNAP58T_N
    b 1f
4:  adr.w r2, tc_snap58_map
    movs r3, #SNAP58_N
    b 1f
3:  adr.w r2, tc_snap58f_map
    movs r3, #SNAP58F_N
1:  ldrh r0, [r2], #4
    cmp r0, r1
    beq 2f
    subs r3, #1
    bne 1b
8:  movs r0, #0
    bx lr
2:  ldrh r1, [r2, #-2]
    movs r0, #1
    bx lr
.balign 4
tc_snap58f_map:
.include "snap58f_map.inc"
.balign 4
tc_snap58_map:
.include "snap58_map.inc"
.balign 4
tc_snap58t_map:
.include "snap58t_map.inc"
.thumb_func
.global tc_pr_name
tc_pr_name:                         @ (the painter's name read: r4 the box) the name also kept for its camera (snap_cam.s)
.if SCAM_NAME
    push {r4, lr}
    ldr r12, =0x28de96d1
    bl snaps_pr
    push {r0, r1}
    mov r1, r0
    mov r0, r4
    bl tc_scam_name
    pop {r0, r1}
    pop {r4, pc}
.endif
    ldr r12, =0x28de96d1
snaps_pr:
    push {r4, r5}
    adr.w r4, snaps_data
    ldrb r5, [r4, #4]
    cmp r5, #0xff
    beq 1f                          @ not painting a box: stock
    ldrb r3, [r4]
    cmp r3, r5
    beq 1f                          @ the live bank: stock
    ldrb r3, [r4, #1]
    cbz r3, 2f
    adr.w r0, snaps_shadow - SN_RECS
1:  pop {r4, r5}
    bx r12
2:  ldr r3, =0x28de96d1
    cmp r12, r3
    beq 3f
    movs r0, #0
    pop {r4, r5}
    bx lr
3:  adr.w r0, snaps_names           @ "SNAPSHOT 5".. as bank B's records will be named
    add.w r0, r0, r1, lsl #4
    pop {r4, r5}
    bx lr

.thumb_func
.global tc_pr_current
tc_pr_current:                      @ the painter's current-snapshot read (manager): 0xff, matching no box, for a box of the
    ldrb.w r0, [r0, #SN_CUR]        @ bank not live
    adr.w r12, snaps_data
    ldrb r1, [r12, #4]
    cmp r1, #0xff
    beq 9f
    ldrb r2, [r12]
    cmp r1, r2
    it ne
    movne r0, #0xff
9:  bx lr

tc_snap_number:                     @ -> r0 the current snapshot 0..7 (the live bank's 0..3, + 4 in bank B)
    ldr r0, =SN_MANAGER
    ldrb.w r0, [r0, #SN_CUR]
    adr.w r1, snaps_data
    ldrb r1, [r1]
    add.w r0, r0, r1, lsl #2
    bx lr

.thumb_func
.global tc_parse_entry
tc_parse_entry:                     @ the preset snapshot parser, before it fills the records: bank A; bank B the file's
    push {r0-r4, lr}                @ (read with its section 10, preset_keys.s), or none until a move to 5..8 makes it
    bl tc_ear_stale                 @ (box_ear.s) a preset loading: the long-press corners worked out anew
    adr.w r4, snaps_data
    movs r0, #0
    str r0, [r4]
    ldrb r0, [r4, #5]
    cbnz r0, 2f
    adr.w r0, snaps_load_cur        @ no key read for this parse: no saved snapshot either
    movs r1, #0
    strb r1, [r0]
    b 1f
2:  movs r0, #0
    strb r0, [r4, #5]
    movs r0, #1
    strb r0, [r4, #1]
    adr.w r0, snaps_shadow
    addw r1, r0, #SN_N * SN_REC     @ snaps_staged
    movw r2, #SN_N * SN_REC
    ldr r3, =SN_MEMCPY
    blx r3
    adr.w r0, snaps_load_cur        @ a file saved on 5..8 since test 96: its map is bank B, parsed now into the manager with
    ldrb r1, [r0, #1]               @ the blocks' live values, its key bank A: bank B playing from the start, no move after
    cbz r1, 1f                      @ the load (which showed bank A's snapshot a moment, installed, 2026-11-29)
    movs r1, #0
    strb r1, [r0]
    strb r1, [r0, #1]
    movs r1, #1
    strb r1, [r4]
1:  pop {r0-r3}                     @ (installed: the parser takes r0..r3 only, no stack argument)
    bl snaps_parse_body
    push {r0, r1}
    cmp r0, #0
    bge 3f
    adr.w r1, snaps_load_cur        @ a failed parse: no move across at the load's end
    movs r2, #0
    strb r2, [r1]
3:  bl tc_extras_if_made            @ then the FS7 / FS8 boxes and the badge again (box_extra.s), once they exist: at power-on
    pop {r0, r1}                    @ they were drawn before the parse put bank B in and showed its default names ("Snapsh")
                                    @ until a footswitch repainted them (installed build, 2026-11-28)
    pop {r4, pc}

snaps_load_move:                    @ (): the footswitch apply's end (tap_combo.s tc_apply) after a preset load: saved on 5..8,
    push {r4, lr}                   @ that snapshot across to bank B, as a footswitch would. Done at the parse (test 89) the
    push {r0, r1}                   @ move drew the boxes before they had their blocks (FS3 / FS6 empty for a moment); the
    adr.w r1, snaps_load_cur        @ load's last call (test 90) is not reached on a preset change. The apply reads the
                                    @ assignments, so they are in by then (user, 2026-11-29)
    ldrb r0, [r1]
    movs r2, #0
    strb r2, [r1]
    cmp r0, #5
    blo 9f
    cmp r0, #8
    bhi 9f
    subs r1, r0, #1
    ldr r0, =SN_MANAGER             @ select allowed for it, as snaps_flip_now does: with the manager busy (a preset change)
    ldrb.w r4, [r0, #SN_BUSY]       @ snaps_goto took the stock select within bank A (test 89)
    movs r2, #0
    strb.w r2, [r0, #SN_BUSY]
    bl snaps_goto
    ldr r1, =SN_MANAGER
    strb.w r4, [r1, #SN_BUSY]
9:  pop {r0, r1}                    @ (the apply's own tc_extras then draws the boxes)
    pop {r4, pc}

snaps_parse_body:                   @ the stock parser, called: its own push.w, then its body
    push.w {r4-r11, lr}
    ldr r12, =SN_PARSE_BODY
    bx r12

.thumb_func
.global tc_ser1_entry
tc_ser1_entry:                      @ a serializer (stream, header): bank A live for it, bank B back afterwards
    adr.w r12, tc_ser1_stock
    b snaps_around
.thumb_func
.global tc_ser2_entry
tc_ser2_entry:                      @ only for the preset file (pk_serialize marks it): HX Edit's reads of the preset
    adr.w r12, snaps_data           @ (0x28e22a02) take the live bank as it is, no flip and its two selects each time
    ldrb.w r12, [r12, #6]
    cmp.w r12, #0
    beq tc_ser2_stock
    adr.w r12, tc_ser2_stock
snaps_around:
    push {r0-r4, lr}
    mov r4, r12
    bl snaps_saving
    pop {r0-r3}
    orr r4, r4, #1
    blx r4
    push {r0, r1}
    bl snaps_saved
    pop {r0, r1}
    pop {r4, pc}

tc_ser1_stock:
    push.w {r4-r8, lr}
    ldr r12, =SN_SER1_BODY
    bx r12
tc_ser2_stock:
    push.w {r4-r11, lr}
    ldr r12, =SN_SER2_BODY
    bx r12

snaps_saving:                       @ no flip to bank A for a save any more (test 96): the file's map holds the bank playing, with
    bx lr                           @ the blocks' live values, and key 0x64 the other one, marked (snaps_key_write). The flip
    adr.w r1, snaps_data            @ below (and its LED holds) stays for reference, unreached
    ldrb r2, [r1]
    cbz r2, 9f
    ldr r2, =SN_MANAGER             @ the snapshot played, 4..7, for the LED reads while flipped (tc_cur_abs)
    ldrb.w r2, [r2, #SN_CUR]
    adds r2, #4
    adr.w r3, snaps_save_cur
    strb r2, [r3]
    movs r2, #1
    strb r2, [r1, #2]
    b snaps_flip_now
9:  bx lr

snaps_saved:
    adr.w r1, snaps_data
    ldrb r2, [r1, #2]
    cmp r2, #0                      @ (cbz only branches forward)
    beq 9b
    push {r4, lr}
    bl snaps_flip_now               @ back to bank B, still marked: its select's LED reads held too
    adr.w r1, snaps_data
    movs r2, #0
    strb r2, [r1, #2]
    adr.w r4, snaps_led_held       @ then the LED refresh the flip held, if any, now on the snapshot played again
    ldrd r0, r1, [r4]
    movs r2, #0
    str r2, [r4]
    cbz r0, 1f
    bl snaps_led_refresh
1:  pop {r4, pc}

.thumb_func
.global tc_led_entry
snaps_led_refresh:                  @ (the same, for a local bl)
tc_led_entry:                      @ the LED refresh's entry (footswitch object, r1): while a save has flipped to bank A
    adr.w r12, snaps_data           @ (snaps_data + 2) the switches keep the snapshot played, not the flip's two selects
    ldrb.w r12, [r12, #2]           @ (installed build, 2026-11-28: LEDs lit and changed colour during a save on 5..8)
    cmp.w r12, #0
    bne 1f
    push.w {r4-r11, lr}
    ldr r12, =SN_LED_BODY
    bx r12
1:  adr.w r12, snaps_led_held
    strd r0, r1, [r12]
    movs r0, #0                     @ as the refresh returns
    bx lr

snaps_flip_now:                    @ a move to the other bank on the current snapshot; select allowed for it, as the load allows its own
    push {r4-r6, lr}
    ldr r4, =SN_MANAGER
    ldrb.w r6, [r4, #SN_BUSY]
    movs r1, #0
    strb.w r1, [r4, #SN_BUSY]
    ldrb.w r1, [r4, #SN_CUR]
    mov r2, r1
    mov r0, r4
    bl snaps_cross
    strb.w r6, [r4, #SN_BUSY]
    pop {r4-r6, pc}

@ Bank B in the preset file (preset_keys.s): key 0x64 after the stock map, a bin16 of "HX8B", version 1, 3 spare bytes,
@ then the four records. A file without it loads with no bank B, as before; the stock firmware skips the key.
.equ SN_FILE_KEY, 0x64
.equ SN_FILE_LEN, 8 + SN_N * SN_REC

.ifndef KEY_PROBE
.equ KEY_PROBE, 0
.endif
snaps_key_write:                    @ (stream) -> the keys written: bank B, live (the manager's records) or in the shadow
    push {r4, r5, r6, lr}
    mov r4, r0
.if KEY_PROBE                       @ diagnostic (build_tap.py --keyprobe): every save, a tiny key 0x64 only (bin8 of 8)
    adr.w r1, snaps_probe_key
    movs r2, #11
    bl snaps_file_put
    movs r0, #1
    pop {r4, r5, r6, pc}
.endif
    adr.w r6, snaps_data
    ldrb r0, [r6, #1]
    cbz r0, 9f                      @ no second bank for this preset: a stock file
    adr.w r5, snaps_shadow          @ the bank not playing, in the shadow either way: A while B plays, B while A plays
    adr.w r1, snaps_file_head
    ldrb r0, [r6]                   @ the second spare byte: 1 when the map holds bank B (saved on 5..8, no flip: test 96),
    strb r0, [r1, #10]              @ so a load plays it at once; 0 in older files (the map bank A, the move after the load)
    ldr r2, =SN_MANAGER
    ldrb.w r2, [r2, #SN_CUR]        @ the first spare byte: the live snapshot as 1..8 (0 in older files)
    add.w r2, r2, r0, lsl #2
    adds r2, #1
    strb r2, [r1, #9]
    movs r2, #12
    bl snaps_file_put
    mov r1, r5
    movw r2, #SN_N * SN_REC
    bl snaps_file_put
    movs r0, #1
9:  pop {r4, r5, r6, pc}

@ MIDI CC 69 (handler 0x28d9df8c): values 0..7 select snapshots 1..8 (its range check 0x28d9e390 cmp r1, #3 -> #7);
@ the value path's manager read (0x28d9e4e6) marks the select that follows (0x28d9e3d0 b.w select) as an absolute 0..7
@ for tc_snap_goto; next / previous (8, 9) stay stock, within the live bank. The preset list's "CC69:00n" (SET_TEXT at
@ 0x28dd55f4, from a table of four by the live 0..3) reads 4..7 in bank B.
.equ SN_GETTER, 0x28d98c35          @ () -> the snapshot manager
.equ SN_SET_TEXT, 0x28e2adc9        @ (text widget, string, length)

.thumb_func
.global tc_cc69_value
tc_cc69_value:
    adr.w r0, snaps_data
    movs r1, #1
    strb r1, [r0, #7]
    ldr r0, =SN_GETTER
    bx r0

.thumb_func
.global tc_cc69_select
tc_cc69_select:                     @ (manager, index): the value's 0..7, or stock
    adr.w r2, snaps_data
    ldrb r3, [r2, #7]
    cbz r3, 1f
    movs r3, #0
    strb r3, [r2, #7]
    b snaps_goto
1:  ldr r12, =SN_SELECT
    bx r12

.thumb_func
.global tc_cc69_text
tc_cc69_text:                       @ (widget, "CC69:00n", 8): in bank B, n + 4
    adr.w r3, snaps_data
    ldrb r3, [r3]
    cbz r3, 9f
    adr.w r3, snaps_cc69_text
    ldrb r12, [r1, #7]
    add.w r12, r12, #4
    strb.w r12, [r3, #7]
    mov r1, r3
9:  ldr r3, =SN_SET_TEXT
    bx r3

snaps_bank:                         @ () -> r0 the live bank (0: 1..4, 1: 5..8): box_extra.s pl_window
    adr.w r0, snaps_data
    ldrb r0, [r0]
    bx lr

.thumb_func
.global tc_cc69_out
tc_cc69_out:                        @ MIDI out (0x28d98470, the snapshot change's CC 69, user's GitHub issue; test 301):
    ldrb r2, [r5, #4]               @ in place of `ldrb r2, [r5, #4]; ldrb r3, [r3]`: its value, the snapshot's index
    cmp r2, #3                      @ in the live bank (0..3), + 4 in bank B (snapshots 5..8 send 4..7, as CC 69 in takes)
    bhi 1f
    adr.w r12, snaps_data
    ldrb.w r12, [r12]
    cmp.w r12, #0
    it ne
    addne r2, #4
1:  ldrb r3, [r3]
    bx lr
.ltorg
.balign 4
snaps_cc69_text:
    .ascii "CC69:00"
    .byte 0, 0
.balign 4
@ Snapshot footswitch mode: the up / down arrows (dispatch functions 7 / 8) step through 1..8, across the banks; the
@ four snapshot boxes (painter call 0x28dcc614, live 0..3) show the live bank: 5..8 while bank B is live.
.thumb_func
.global tc_step_next_cur
tc_step_next_cur:                   @ in place of next's current read (manager): past 4 or 8, marks the step across
    ldrb.w r0, [r0, #SN_CUR]
    cmp r0, #3
    bne 9f
    adr.w r1, snaps_data
    movs r2, #1
    strb r2, [r1, #3]
9:  bx lr

.thumb_func
.global tc_step_prev_cur
tc_step_prev_cur:                   @ previous's: before 1 or 5, marks the step across
    ldrb.w r0, [r0, #SN_CUR]
    cbnz r0, 9f
    adr.w r1, snaps_data
    movs r2, #2
    strb r2, [r1, #3]
9:  bx lr

.thumb_func
.global tc_step_select
tc_step_select:                     @ in place of their b.w select (manager, index): a marked step goes to the other bank's
    adr.w r2, snaps_data            @ first (next) or last (previous)
    ldrb r3, [r2, #3]
    cbz r3, 9f
    mov.w r12, #0
    strb.w r12, [r2, #3]
    ldrb r1, [r2]
    eor r1, r1, #1
    lsls r1, r1, #2                 @ the other bank's 0
    cmp r3, #2
    it eq
    addeq r1, #3                    @ or its 3
    b snaps_goto
9:  ldr r12, =SN_SELECT
    bx r12

.thumb_func
.global tc_snap_paint_live
tc_snap_paint_live:                 @ the Snapshot mode box painter call (view, box, live 0..3): as 0..7
    adr.w r3, snaps_data
    ldrb r3, [r3]
    add.w r2, r2, r3, lsl #2
    b snaps_paint
snaps_file_save:                    @ (r0 1 / 0): pk_serialize's preset file save starts / ends (snaps_data + 6)
    adr.w r1, snaps_data
    strb r0, [r1, #6]
    bx lr
snaps_file_put:                     @ (r4 the stream, r1 bytes, r2 length): the stream's write(context, bytes, length)
    ldr r0, [r4]
    ldr r3, [r4, #4]
    bx r3

snaps_key_found:                    @ (key, data, length) from preset_keys.s: START (-1) before a file, then each key read
    adr.w r3, snaps_data
    cmp r0, #SN_FILE_KEY
    beq 1f
    cmn r0, #1
    it ne
    bxne lr
    movs r0, #0
    strb r0, [r3, #5]
    adr.w r3, snaps_load_cur
    strb r0, [r3]
    strb r0, [r3, #1]               @ snaps_load_main_b
    bx lr
1:  movw r0, #SN_FILE_LEN
    cmp r2, r0
    it ne
    bxne lr
    push {r4, r5, r6, lr}
    mov r6, r3
    adr.w r4, snaps_file_head + 4
    movs r3, #0
2:  ldrb r2, [r1, r3]               @ "HX8B" and version 1
    ldrb r5, [r4, r3]
    cmp r2, r5
    bne 9f
    adds r3, #1
    cmp r3, #5
    bne 2b
    ldrb r2, [r1, #5]               @ the snapshot it was saved on, 1..8 (0: an older file)
    adr.w r0, snaps_load_cur
    strb r2, [r0]
    ldrb r2, [r1, #6]               @ 1: the map holds bank B, this key bank A (test 96)
    cmp r2, #1
    it hi
    movhi r2, #0
    strb r2, [r0, #1]
    adds r1, #8
    adr.w r0, snaps_shadow
    addw r0, r0, #SN_N * SN_REC     @ snaps_staged
    movw r2, #SN_N * SN_REC
    ldr r3, =SN_MEMCPY
    blx r3
    movs r1, #1
    strb r1, [r6, #5]
9:  pop {r4, r5, r6, pc}

.ltorg
.balign 4
snaps_probe_key:
    .byte SN_FILE_KEY, 0xc4, 8, 'H', 'X', '8', 'P', 0, 0, 0, 0, 0
snaps_file_head:                    @ key 0x64, bin16 of SN_FILE_LEN (big-endian), "HX8B", version 1, the live snapshot 1..8
    .byte SN_FILE_KEY, 0xc5, SN_FILE_LEN >> 8, SN_FILE_LEN & 0xff, 'H', 'X', '8', 'B', 1, 0, 0, 0   @ (written), 2 spare
snaps_load_cur:                     @ the snapshot the file read was saved on, 1..8, until the parse that follows uses it
    .byte 0
snaps_load_main_b:                  @ (snaps_load_cur + 1) 1: that file's map holds bank B, its key bank A
    .byte 0
.balign 4
snaps_led_held:                     @ the LED refresh's (object, r1) held during a save's flip; object 0: none held
    .word 0, 0
snaps_save_cur:                     @ the snapshot played (0..7) while a save is flipped
    .byte 0, 0, 0, 0
.ltorg
.balign 4
tc_snap_names:                      @ the Command Center's Press / Release texts, 7 bytes apart (value 3..10)
    .asciz "SNAP 1"
    .asciz "SNAP 2"
    .asciz "SNAP 3"
    .asciz "SNAP 4"
    .asciz "SNAP 5"
    .asciz "SNAP 6"
    .asciz "SNAP 7"
    .asciz "SNAP 8"
.balign 4
snaps_names:                        @ bank B's default names, 16 bytes apart
    .ascii "SNAPSHOT 5"
    .space 6
    .ascii "SNAPSHOT 6"
    .space 6
    .ascii "SNAPSHOT 7"
    .space 6
    .ascii "SNAPSHOT 8"
    .space 6
snaps_data:                         @ 0 bank B live, 1 snaps_shadow holds bank B, 2 flipped to bank A for a save,
    .byte 0, 0, 0, 0, 0xff, 0, 0, 0 @ 4 the bank of the snapshot box being painted (0xff none), 5 bank B read from a file, 6 a preset file save running, 7 CC 69's value select on its way, 3 an arrow's step across (1 next, 2 previous)
snaps_temp:
    .space SN_REC
snaps_shadow:                       @ the bank not live: four records as the manager's
    .space SN_N * SN_REC
snaps_staged:                       @ (right after the shadow) bank B as the file's key held it, until the parser runs
    .space SN_N * SN_REC
