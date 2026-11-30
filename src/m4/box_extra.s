@ box_extra.s - the FS7 and FS8 boxes in column 3 of the 4-column grid (Stomp mode), included by box_grid.s.
@ Each extra box has its own widgets (image + 3 texts, with their nodes and buffers). To fill one exactly as a stock box,
@ box 5's widgets are swapped with the extra box's for the stock box fill (0x28dcbe54: name split on two lines, colour
@ image, text colours), then swapped back; all under the widget lock, so no paint sees the swap.

.equ IMG_INIT,    0x28e2af59        @ (image widget, node)
.equ IMG_ANCHOR,  0x28e2ae19        @ (image widget, anchor)
.equ IMG_VIS,     0x28e2afa9        @ (image widget, visible)
.equ IMG_ERASE,   0x28e2ad71        @ (ctx, ctx, widget)
.equ IMG_DRAW,    0x28e2b001
.equ TEXT_INIT,   0x28e2b009        @ (text widget, node)
.equ TEXT_BUF,    0x28e2b041        @ (text widget, buffer, length)
.equ TEXT_ALIGN,  0x28e2ae41        @ (text widget, alignment)
.equ TEXT_COLOUR, 0x28e2ae79        @ (text widget, 0xRRGGBB)
.equ TEXT_FONT,   0x28e2ade9        @ (text widget, font)
.equ TEXT_VIS,    0x28e2ae89        @ (text widget, visible)
.equ TEXT_ERASE,  0x28e2aef1
.equ TEXT_DRAW,   0x28e2adb1        @ the box texts' draw
.equ LOCK,        0x28e2ad41        @ the widget lock (recursive: the stock box fill takes it inside the label update)
.equ UNLOCK,      0x28e2adf1
.equ REDRAW,      0x28dbb631        @ (list B, list A): repaint request; the main view is on list B
.equ FILL,        0x28dcbe55        @ (view, box 0..5, name, node): the stock Stomp box fill
.equ HAS_LABEL,   0x28de01a9        @ (assignments, footswitch) -> the footswitch has its own label
.equ LABEL,       0x28de015d        @ (assignments, footswitch) -> that label
.equ STRCPY,      0x28dadced        @ (to, from)
.equ MODELS,      0x28ddd951        @ () -> the model list
.equ FIND_MODEL,  0x28ddd651        @ (models, model ID, 0) -> index, -1 when none
.equ MODEL_NAME,  0x28ddcee1        @ (models, index, buffer, size)
.equ LINES,       0x281f9d04        @ the box fill's per-box scratch byte (its line split), box 5's saved around the fill
.equ BOX5_IMG,    VIEW + 0x60 + 0x24 * 5
.equ BOX5_T1,     VIEW + 0x228 + 0x30 * 5
.equ BOX5_T2,     VIEW + 0x4a0 + 0x30 * 5
.equ BOX5_T3,     VIEW + 0x718 + 0x30 * 5
.equ EXTRA_X,     LEFT + 3 * PITCH
.equ E_IMG, 0                       @ an extra box: widgets, nodes, buffers
.equ E_T1, 0x24
.equ E_T2, 0x54
.equ E_T3, 0x84
.equ E_NIMG, 0xb4
.equ E_NT1, 0xdc
.equ E_NT2, 0x104
.equ E_NT3, 0x12c
.equ E_B1, 0x154
.equ E_B2, 0x168
.equ E_B3, 0x17c
.equ ESZ, 0x180

.equ PLAY_NONE,   0x1c1             @ the stock empty box: black, grey outline
.equ FS_HAS_CMD,  0x28de0529        @ (assignments, footswitch): the box fill's two footswitch-indexed reads
.equ FS_COLOUR,   0x28de04e5

.thumb_func
.global tc_fs_cmd
tc_fs_cmd:                          @ the box fill's calls that take box 5's footswitch: the extra box's while it fills
    ldr r12, =FS_HAS_CMD
    b 1f
.thumb_func
.global tc_fs_colour
tc_fs_colour:
    ldr r12, =FS_COLOUR
1:  adr.w r2, tc_override
    ldrb r2, [r2]
    cmp r2, #0xff
    it ne
    movne r1, r2
    bx r12

.thumb_func
tc_extras:                          @ (local: a bl to a .global symbol would need a relocation)                          @ (): the two extra boxes made, filled, or hidden, as the mode says; then a repaint
    push {r4, r5, r6, lr}
    ldr r3, =LOCK
    blx r3
    bl tc_grid
    mov r5, r0
    adr.w r4, tc_inited
    ldr r3, [r4]
    cbnz r3, 1f
    cbz r5, 9f                      @ nothing made yet, nothing to hide
    bl tc_extra_init
    bl tc_chain_init
    bl tc_badge_init
    bl tc_bpm_init
    movs r3, #1
    str r3, [r4]
1:  cbz r5, 2f
    movs r0, #0
    bl tc_fill_extra
    movs r0, #1
    bl tc_fill_extra
    b 8f
2:  movs r0, #0
    bl tc_hide_extra
    movs r0, #1
    bl tc_hide_extra
8:  mov r0, r5                      @ the chain row (box_chain.s), shown in grid mode
    bl tc_chain_update
    mov r0, r5                      @ the snapshot badge (box_badge.s)
    bl tc_badge_update
    ldr r3, =UNLOCK
    blx r3
    movs r0, #1
    movs r1, #0
    ldr r3, =REDRAW
    blx r3
    pop {r4, r5, r6, pc}
9:  ldr r3, =UNLOCK
    blx r3
    pop {r4, r5, r6, pc}

tc_extras_if_made:                  @ (): tc_extras, only once the extra boxes exist (snaps.s after a preset parse)
    adr.w r0, tc_inited
    ldr r0, [r0]
    cmp r0, #0
    bne tc_extras
    bx lr

tc_narrow_id:                       @ r0 a stock image ID -> its narrow copy's (box_map.inc), or itself
    adr.w r2, tc_box_map
    movw r3, #BOX_MAP_N
1:  ldrh r1, [r2], #4
    cmp r1, r0
    beq 2f
    subs r3, #1
    bne 1b
    bx lr
2:  ldrh r0, [r2, #-2]
    bx lr

tc_snap_cmd_val:                    @ (r5 j) -> r0 the Snapshot command's value on footswitch 7 + j (CC slot 12 + j): Press,
    push {r4, lr}                   @ else Release (0 none, 1 next, 2 prev, 3..10 = 1..8); 0 when no Snapshot command
    ldr r3, =CC_GET
    blx r3
    add.w r1, r0, r5
    ldrb.w r1, [r1, #0x74 + 12]
    cmp r1, #15                     @ the Snapshot command (CC_SNAPSHOT, box_badge.s)
    bne 8f
    movs r1, #7
    adds r2, r5, #12
    mla r1, r1, r2, r0
    adds r1, #0x84
    ldrb r0, [r1, #2]               @ Press
    cbnz r0, 9f
    ldrb r0, [r1, #3]               @ Release
    b 9f
8:  movs r0, #0
9:  pop {r4, pc}

tc_snap_cmd_idx:                    @ (r5 j) -> r0 the snapshot 0..7 when footswitch 7 + j holds a Snapshot command for
    push {r4, lr}                   @ one snapshot; else -1
    bl tc_snap_cmd_val
    subs r0, #3
    cmp r0, #8
    blo 9f                          @ (unsigned: below 3 wraps high)
    mov r0, #-1
9:  pop {r4, pc}

tc_snap_cmd_arrow:                  @ (r5 j) -> r0 the stock Snapshot Up / Down box picture for a Next / Prev command; else 0
    push {r4, lr}                   @ (the user's FS8 by default: Next, 2026-11-28)
    bl tc_snap_cmd_val
    cmp r0, #1
    itt eq
    movweq r0, #SNAP_NEXT_ID
    beq 9f
    cmp r0, #2
    ite eq
    movweq r0, #SNAP_PREV_ID
    movne r0, #0
9:  pop {r4, pc}
tc_ebase:                           @ r0 j -> r0 extra box j
    movw r1, #ESZ
    adr.w r2, tc_extra
    mla r0, r0, r1, r2
    bx lr

tc_extra_init:
    push {r4, r5, lr}
    movs r5, #0
1:  mov r0, r5
    bl tc_ebase
    mov r4, r0
    add.w r1, r4, #E_NIMG
    ldr r3, =IMG_INIT
    blx r3
    mov r0, r4
    movs r1, #6
    ldr r3, =IMG_ANCHOR
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =IMG_VIS
    blx r3
    add.w r0, r4, #E_T1
    add.w r1, r4, #E_NT1
    add.w r2, r4, #E_B1
    movw r3, #0x111                 @ length 0x11, alignment 1
    bl tc_tsetup
    add.w r0, r4, #E_T2
    add.w r1, r4, #E_NT2
    add.w r2, r4, #E_B2
    movw r3, #0x111
    bl tc_tsetup
    add.w r0, r4, #E_T3
    add.w r1, r4, #E_NT3
    add.w r2, r4, #E_B3
    movs r3, #0x004                 @ length 4, alignment 0
    bl tc_tsetup
    adds r5, #1
    cmp r5, #2
    blo 1b
    pop {r4, r5, pc}

tc_tsetup:                          @ (text, node, buffer, length | alignment << 8): as the view's constructor sets a box text
    push {r4, r5, r6, lr}
    mov r4, r0
    mov r5, r2
    mov r6, r3
    ldr r3, =TEXT_INIT
    blx r3
    mov r0, r4
    mov r1, r5
    uxtb r2, r6
    ldr r3, =TEXT_BUF
    blx r3
    mov r0, r4
    lsrs r1, r6, #8
    ldr r3, =TEXT_ALIGN
    blx r3
    mov r0, r4
    mvn r1, #0xff000000
    ldr r3, =TEXT_COLOUR
    blx r3
    mov r0, r4
    movs r1, #7
    ldr r3, =TEXT_FONT
    blx r3
    pop {r4, r5, r6, pc}

tc_hide_extra:                      @ (j)
    push {r4, lr}
    bl tc_ebase
    mov r4, r0
    movs r1, #0
    ldr r3, =IMG_VIS
    blx r3
    add.w r0, r4, #E_T1
    movs r1, #0
    ldr r3, =TEXT_VIS
    blx r3
    add.w r0, r4, #E_T2
    movs r1, #0
    ldr r3, =TEXT_VIS
    blx r3
    add.w r0, r4, #E_T3
    movs r1, #0
    ldr r3, =TEXT_VIS
    blx r3
    pop {r4, pc}

tc_swap5:                           @ (extra box r0): its widgets and box 5's change places
    push {r4, lr}
    mov r4, r0
    ldr r1, =BOX5_IMG
    movs r2, #0x24
    bl 1f
    add.w r0, r4, #E_T1
    ldr r1, =BOX5_T1
    movs r2, #0x30
    bl 1f
    add.w r0, r4, #E_T2
    ldr r1, =BOX5_T2
    movs r2, #0x30
    bl 1f
    add.w r0, r4, #E_T3
    ldr r1, =BOX5_T3
    movs r2, #0x30
    bl 1f
    pop {r4, pc}
1:  ldr r3, [r0]                    @ (a, b, length): swap words
    ldr r12, [r1]
    str r12, [r0], #4
    str r3, [r1], #4
    subs r2, #4
    bne 1b
    bx lr

tc_fill_extra:                      @ (j): extra box j filled from footswitch 6 + j, placed in column 3
    push {r4, r5, r6, r7, r8, lr}
    mov r5, r0
    bl tc_ebase
    mov r4, r0
    ldr r3, =ASSIGN
    blx r3
    adds r1, r5, #6
    ldr r3, =NODE
    blx r3
    movs r6, r0
    beq 0f
    cbnz r5, 1f
    bl tc_mode_stock                @ FS7 when the MODE switch is the stock MODE again (tap_combo.s): empty
    cmp r0, #0
    beq 1f
0:  mov r0, r5                      @ nothing assigned: the stock empty box (Play_None, its grey outline), no text
    bl tc_hide_extra
    movw r0, #PLAY_NONE
    bl tc_narrow_id
    mov r1, r0
    mov r0, r4
    ldr r3, =SET_IMAGE
    blx r3
    mov r0, r4
    movs r1, #1
    ldr r3, =IMG_VIS
    blx r3
    movs r0, #3
    mla r6, r5, r0, r0
    subs r6, #1
    mov r0, r4
    ldr r1, =EXTRA_X
    ldr r2, =STOCK_IMG_Y
    ldr.w r2, [r2, r6, lsl #2]
    push {r0, r1, r2}
    mov r0, r6
    bl tc_row_shift
    mov r3, r0
    pop {r0, r1, r2}
    subs r2, r2, r3                 @ its row, lower in grid mode (box_chain.s)
    ldr r3, =IMG_POS
    blx r3
    b 9f
1:  bl tc_snap_cmd_idx              @ a Command Center Snapshot command: the stock snapshot box (camera, name, colour)
    cmp r0, #0
    bge .Lsnapbox
    bl tc_snap_cmd_arrow            @ Next / Prev: the stock arrow box (SNAP and its arrow), no text
    cbz r0, 7f
    mov r6, r0
    mov r0, r5
    bl tc_hide_extra
    mov r0, r6
    bl tc_narrow_id
    mov r1, r0
    mov r0, r4
    ldr r3, =SET_IMAGE
    blx r3
    mov r0, r4
    movs r1, #1
    ldr r3, =IMG_VIS
    blx r3
    b .Lplace
7:  adr.w r0, tc_name               @ the name, as the label update's Stomp case finds it
    movs r1, #0
    movs r2, #20
2:  subs r2, #1
    strb r1, [r0, r2]
    bne 2b
    ldr r3, =ASSIGN
    blx r3
    adds r1, r5, #6
    ldr r3, =HAS_LABEL
    blx r3
    cbz r0, 3f
    ldr r3, =ASSIGN
    blx r3
    adds r1, r5, #6
    ldr r3, =LABEL
    blx r3
    mov r1, r0
    b 5f
3:  ldrb r3, [r6, #9]
    cmp r3, #1
    bne 4f
    ldr r3, =MODELS
    blx r3
    ldr r1, [r6, #0xc]
    movs r2, #0
    ldr r3, =FIND_MODEL
    blx r3
    adds r3, r0, #1
    beq 4f
    mov r7, r0
    ldr r3, =MODELS
    blx r3
    mov r1, r7
    adr.w r2, tc_name
    movs r3, #16
    ldr r12, =MODEL_NAME
    blx r12
    b 6f
4:  add.w r1, r6, #0x24
5:  adr.w r0, tc_name
    ldr r3, =STRCPY
    blx r3
6:  ldr r3, =LINES
    ldrb r7, [r3, #5]
    adr.w r3, tc_override           @ the fill's footswitch reads take 6 + j
    adds r2, r5, #6
    strb r2, [r3]
    mov r0, r4
    bl tc_swap5
    ldr r0, =VIEW
    movs r1, #5
    adr.w r2, tc_name
    mov r3, r6
    ldr r12, =FILL
    blx r12
    mov r0, r4
    bl tc_swap5
    adr.w r3, tc_override
    movs r2, #0xff
    strb r2, [r3]
    ldr r3, =LINES
    strb r7, [r3, #5]
    b .Lplace
.Lsnapbox:                          @ (r0 the snapshot 0..7) painted by the stock snapshot box painter on box 5's widgets,
    mov r6, r0                      @ through tc_snap_paint (snaps.s: the snapshot's own bank, 5..8 pictures)
    add.w r0, r4, #E_T3             @ no third line on a snapshot box
    movs r1, #0
    ldr r3, =TEXT_VIS
    blx r3
    ldr r3, =LINES
    ldrb r7, [r3, #5]
    mov r0, r4
    bl tc_swap5
    ldr r0, =VIEW
    movs r1, #5
    mov r2, r6
    bl snaps_paint
    mov r0, r4
    bl tc_swap5
    ldr r3, =LINES
    strb r7, [r3, #5]
.Lplace:
    movs r0, #3                     @ r6 = the stock box in its row's column 2: 2 or 5
    mla r6, r5, r0, r0
    subs r6, #1
    mov r0, r4
    ldr r1, =EXTRA_X
    ldr r2, =STOCK_IMG_Y
    ldr.w r2, [r2, r6, lsl #2]
    push {r0, r1, r2}
    mov r0, r6
    bl tc_row_shift
    mov r3, r0
    pop {r0, r1, r2}
    subs r2, r2, r3                 @ its row, lower in grid mode (box_chain.s)
    ldr r3, =IMG_POS
    blx r3
    movs r7, #0x30
    mul r7, r7, r6                  @ r7 = that box's texts' offset
    rsb r8, r5, #1                  @ the fill placed the lines for box 5's row (the bottom one): the top row is higher
    movs r0, #ROW_PITCH
    mul r8, r8, r0
    add.w r0, r4, #E_T1
    ldr r1, =EXTRA_X + HALF_W
    ldr r2, [r0, #0xc]
    add r2, r8
    ldr r3, =TEXT_POS
    blx r3
    add.w r0, r4, #E_T2
    ldr r1, =EXTRA_X + HALF_W
    ldr r2, [r0, #0xc]
    add r2, r8
    ldr r3, =TEXT_POS
    blx r3
    ldr r2, =BOX_TEXT3
    add r2, r7
    ldr r1, [r2, #8]
    adds r1, #PITCH
    ldr r2, [r2, #0xc]
    add.w r0, r4, #E_T3
    ldr r3, =TEXT_POS
    blx r3
9:  pop {r4, r5, r6, r7, r8, pc}

.thumb_func
.global tc_paint_pre
tc_paint_pre:                       @ the main view's paint, its first call (the widget lock; r4 the paint context): the lock,
    push {r4, r5, r6, r7, r8, lr}   @ then the extra boxes erased before the stock paint draws anything, as it erases its own
    ldr r3, =LOCK
    blx r3
    adr.w r3, tc_inited
    ldr r3, [r3]
    cbz r3, 9f
    ldr r3, =VIEW
    ldrb r3, [r3, #3]               @ the stock paint leaves the boxes alone while this is set
    cbnz r3, 9f
    bl tc_name_twice                @ (box_chain.s) a new preset name drawn twice: before the chain's erase pass, which reads
    mov r8, r4                      @ the name's dirty mark
    movs r5, #0
1:  mov r0, r5
    bl tc_ebase
    mov r6, r0
    mov r2, r6
    mov r0, r8
    mov r1, r8
    ldr r3, =IMG_ERASE
    blx r3
    movs r7, #E_T1
2:  add.w r2, r6, r7
    mov r0, r8
    mov r1, r8
    ldr r3, =TEXT_ERASE
    blx r3
    adds r7, #0x30
    cmp r7, #E_T3 + 0x30
    blo 2b
    adds r5, #1
    cmp r5, #2
    blo 1b
    mov r0, r8                      @ and the chain row's icons, the snapshot badge
    movs r1, #1
    bl tc_chain_paint
    mov r0, r8
    movs r1, #1
    bl tc_badge_paint
    mov r0, r8                      @ and the tempo (bpm_xl.s)
    bl tc_bpm_pre
9:  pop {r4, r5, r6, r7, r8, pc}

.thumb_func
.global tc_paint
tc_paint:                           @ the main view's paint, before its last pop (r4 the paint context): the extra boxes drawn
    push {r4, r5, r6, r7, r8, lr}
    adr.w r3, tc_inited
    ldr r3, [r3]
    cbz r3, 9f
    ldr r3, =VIEW
    ldrb r3, [r3, #3]
    cbnz r3, 9f
    mov r8, r4
    movs r5, #0
3:  mov r0, r5
    bl tc_ebase
    mov r6, r0
    mov r2, r6
    mov r0, r8
    mov r1, r8
    ldr r3, =IMG_DRAW
    blx r3
    movs r7, #E_T1
4:  add.w r2, r6, r7
    mov r0, r8
    mov r1, r8
    ldr r3, =TEXT_DRAW
    blx r3
    adds r7, #0x30
    cmp r7, #E_T3 + 0x30
    blo 4b
    adds r5, #1
    cmp r5, #2
    blo 3b
    mov r0, r8
    movs r1, #0
    bl tc_chain_paint
    mov r0, r8
    movs r1, #0
    bl tc_badge_paint
    mov r0, r8
    bl tc_bpm_post
9:  pop {r4, r5, r6, r7, r8, pc}

.thumb_func
.global tc_paint_exit
tc_paint_exit:                      @ the paint's own last pop and unlock, which the hook took the place of
    pop.w {r3, r4, r5, r6, r7, r8, r9, r10, r11, lr}
    ldr r12, =UNLOCK
    bx r12

.ltorg
.balign 4
tc_inited:
    .word 0
tc_override:                        @ the footswitch the fill's reads take, 0xff: theirs
    .byte 0xff, 0, 0, 0
tc_name:
    .space 20
tc_extra:
    .space 2 * ESZ
