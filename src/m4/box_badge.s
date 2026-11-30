@ box_badge.s - the current snapshot as a badge, in Stomp (grid) mode: in place of the stock snapshot icon (top right,
@ view+0x14, hidden meanwhile), the same camera filled in the snapshot's colour (camera.py's pictures, from CAM_BASE)
@ with its number in white in the lens, in the preset number's big font.
@ Included by box_grid.s; updated from tc_extras, painted from tc_paint_pre / tc_paint.

.equ NUM_DRAW,    0x28e2adb1        @ the box texts' draw, which leaves the picture under the glyphs
.equ SET_TEXT,    0x28e2adc9        @ (text widget, string, length): copies it into the widget's buffer (ROM 0x100021dd)
.equ SNAP_MANAGER, 0x28d98c35       @ () -> the snapshot manager
.equ SNAP_CURRENT, 0x28de958d       @ (manager) -> the current snapshot 0..3
.equ SNAP_COLOUR_OF, 0x28de8dbd     @ (manager, snapshot) -> its colour index, 0 for none (record +0x26c)
.equ CC_GET,      0x28d98c25        @ () -> the Command Center: slot s's type at +0x74 + s, parameters at +0x84 + 7s
.equ CC_SNAPSHOT,  15                @ the Snapshot command: parameter 2 press, 3 release, value 3..6 = snapshot 1..4
.equ ICON_W,      VIEW + 0x14       @ the stock snapshot icon (image widget)
.equ BADGE_X,     314 - 46              @ the stock icon is (262, 237) bottom left, 52 x 35; the camera, 37 x 25 (camera.py
.equ BADGE_BOTTOM, 237              @ CAM_SIZE, smaller than the preset number), keeps its right and top edges
.equ LENS_X,      BADGE_X + 20      @ the lens centre (28.5, 17.5 in the stock 52 x 35), where the digit goes
.equ LENS_Y,      BADGE_BOTTOM - 12
.equ CAM_COLOURS, 10                @ camera pictures (camera.py): the screen palette's 10 colours, then one unfilled
.equ BIG_FONT,    1                 @ the digit's font ([text+0x18]): 21 Regular, as the BPM
.equ B_IMG, 0                       @ the badge: image widget, its node, the text widget, its node, the text
.equ B_INODE, 0x24
.equ B_TEXT, 0x4c
.equ B_TNODE, 0x7c
.equ B_BUF, 0xa4
.equ B_BAR, 0xa8                    @ then the snapshot bar: rect widget, its node
.equ B_BNODE, B_BAR + 0x1c
.equ B_SZ, B_BNODE + 0x28
.equ BAR_TOP, 240                  @ the screen's top edge (the badge's top is 237)
.equ BAR_H, 3

tc_badge_init:
    push {r4, lr}
    adr.w r4, tc_badge
    mov r0, r4
    add.w r1, r4, #B_INODE
    ldr r3, =IMG_INIT
    blx r3
    mov r0, r4
    movs r1, #6                     @ bottom left at (x, y), as the stock icon
    ldr r3, =IMG_ANCHOR
    blx r3
    mov r0, r4
    movw r1, #BADGE_X
    movs r2, #BADGE_BOTTOM
    ldr r3, =IMG_POS
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =IMG_VIS
    blx r3
    add.w r0, r4, #B_TEXT
    add.w r1, r4, #B_TNODE
    ldr r3, =TEXT_INIT
    blx r3
    add.w r0, r4, #B_TEXT
    add.w r1, r4, #B_BUF
    movs r2, #2
    ldr r3, =TEXT_BUF
    blx r3
    add.w r0, r4, #B_TEXT
    movs r1, #BIG_FONT
    ldr r3, =TEXT_ALIGN             @ [+0x18]: the font
    blx r3
    add.w r0, r4, #B_TEXT
    mvn r1, #0xff000000             @ white
    ldr r3, =TEXT_COLOUR
    blx r3
    add.w r0, r4, #B_TEXT
    movs r1, #4                     @ [+0x20]: the anchor, centred
    ldr r3, =TEXT_FONT
    blx r3
    add.w r0, r4, #B_TEXT
    movw r1, #LENS_X
    movs r2, #LENS_Y
    ldr r3, =TEXT_POS
    blx r3
    add.w r0, r4, #B_TEXT
    movs r1, #0
    ldr r3, =TEXT_VIS
    blx r3
    add.w r0, r4, #B_BAR            @ the snapshot bar along the top edge of the screen
    add.w r1, r4, #B_BNODE
    ldr r3, =CH_RECT_INIT
    blx r3
    add.w r0, r4, #B_BAR
    movs r1, #6                     @ as the badge: (x, y) its top left, the rectangle below
    ldr r3, =CH_RECT_ANCHOR
    blx r3
    add.w r0, r4, #B_BAR
    movs r1, #0
    movs r2, #BAR_TOP
    ldr r3, =CH_RECT_POS
    blx r3
    add.w r0, r4, #B_BAR
    mov.w r1, #320
    movs r2, #BAR_H
    ldr r3, =CH_RECT_SIZE
    blx r3
    add.w r0, r4, #B_BAR
    movs r1, #0
    ldr r3, =CH_RECT_VIS
    blx r3
    pop {r4, pc}

tc_badge_update:                    @ (grid in r0): the tag for the current snapshot (its colour, its number baked in,
    push {r4, r5, r6, r7, r8, lr}   @ camera.py badges()) and the bar along the top in its colour, the stock icon hidden;
    mov r5, r0                      @ or stock
    adr.w r4, tc_badge
    movs r7, #0                     @ the bar: shown for a coloured snapshot only
    cbz r5, 8f
    ldr r3, =SNAP_MANAGER
    blx r3
    ldr r3, =SNAP_CURRENT
    blx r3
    mov r6, r0                      @ 0..3 in the live bank: its record gives the colour
    bl tc_snap_number               @ 0..7 (snaps.s): the number shown
    mov r8, r0
    mov r0, r6
    bl tc_snap_cam                  @ 0..9 its colour, 10 none
    mov r6, r0
    add.w r1, r8, r6, lsl #3        @ the pictures: colour-major, 8 digits each
    movw r2, #CAM_BASE
    add r1, r2
    mov r0, r4
    ldr r3, =SET_IMAGE
    blx r3
.if LP_PROBE
    bl tc_cc_probe
.endif
    cmp r6, #CAM_COLOURS
    bhs 7f
    adr.w r1, tc_bar_rgb
    ldr.w r1, [r1, r6, lsl #2]
    add.w r0, r4, #B_BAR
    ldr r3, =CH_RECT_COLOUR
    blx r3
    movs r7, #1
7:  movs r6, #1
    movs r1, #0                     @ the stock icon off
    b 9f
8:  movs r6, #0
    movs r1, #1
9:  ldr r0, =ICON_W
    ldr r3, =IMG_VIS
    blx r3
    mov r0, r4
    mov r1, r6
    ldr r3, =IMG_VIS
    blx r3
    add.w r0, r4, #B_TEXT           @ the digit is in the picture now: the text widget stays hidden
    movs r1, #0
    ldr r3, =TEXT_VIS
    blx r3
    add.w r0, r4, #B_BAR
    mov r1, r7
    ldr r3, =CH_RECT_VIS
    blx r3
    pop {r4, r5, r6, r7, r8, pc}

tc_snap_cam:                        @ r0 snapshot 0..3 -> r0 its camera picture 0..17 (camera.py's order): the snapshot's
    push {r4, lr}                   @ own colour (HX Edit's, its LED's), index 1..10 -> 0..9, as the screen palette
    mov r4, r0                      @ 0x28de02f8 shows it lit; none (0, or 0xb and up) -> 10, unfilled
    ldr r3, =SNAP_MANAGER
    blx r3
    mov r1, r4
    ldr r3, =SNAP_COLOUR_OF
    blx r3
    subs r0, #1
    cmp r0, #CAM_COLOURS
    it hs
    movhs r0, #CAM_COLOURS          @ no colour: the unfilled camera, as the stock icon (a default colour setting was
    pop {r4, pc}                    @ tried in test 79 and dropped, user 2026-11-29)
.if LP_PROBE
@ Diagnostic: for the first two Snapshot commands among FS1..FS8, "k:b1b2b3" in the preset name's place.
tc_cc_probe:                        @ for the first two Snapshot commands among FS1..FS8: "k:b1b2b3" (k 1..8, parameter
    push {r4, r5, r6, r7, r8, lr}   @ bytes 1..3 in hex), e.g. "4:000304 5:000506"
    ldr r3, =CC_GET
    blx r3
    mov r4, r0
    adr.w r5, tc_probe_text
    mov r7, r5
    movs r6, #0
1:  add.w r0, r4, r6
    ldrb.w r0, [r0, #0x74 + 6]
    cmp r0, #CC_SNAPSHOT
    bne 3f
    adds r0, r6, #'1'
    strb r0, [r7], #1
    movs r0, #7
    mla r8, r0, r6, r4
    add.w r8, r8, #0x84 + 7 * 6
    ldrb.w r0, [r8, #1]
    mov r1, r7
    bl lp_hex2
    ldrb.w r0, [r8, #2]
    adds r1, r7, #2
    bl lp_hex2
    ldrb.w r0, [r8, #3]
    adds r1, r7, #4
    bl lp_hex2
    adds r7, #6
    subs r0, r7, r5
    cmp r0, #16
    bhs 4f
    movs r0, #' '
    strb r0, [r7], #1
3:  adds r6, #1
    cmp r6, #8
    blo 1b
4:  movs r0, #0
    strb r0, [r7]
    subs r2, r7, r5
    ldr r0, =VIEW + 0xacc
    mov r1, r5
    ldr r3, =SET_TEXT
    blx r3
    pop {r4, r5, r6, r7, r8, pc}
.ltorg
.balign 4
tc_probe_text:
    .space 20
.endif

tc_badge_paint:                     @ (ctx r0, erase 1 / draw 0 in r1)
    push {r4, r5, r6, lr}
    mov r4, r0
    mov r6, r1
    adr.w r5, tc_badge
    cbz r6, 1f
    ldr r0, =MARKER                 @ the "edited" marker dirty: its erase may black where it was, at a long name's end
    ldr r0, [r0, #0x20]             @ (user, 2026-11-30), so the name is drawn again too
    cbz r0, 5f
    ldrb r0, [r0, #0x24]
    cbz r0, 5f
    ldr r0, =PNAME
    ldr r0, [r0, #0x2c]
    cbz r0, 5f
    movs r1, #1
    strb r1, [r0, #0x24]
5:  ldr r0, [r5, #B_IMG + 0x20]     @ either dirty: both. Erasing the digit alone blacks its rectangle, which only the
    ldr r1, [r5, #B_TEXT + 0x2c]    @ camera, drawn again, fills back in
    ldrb r2, [r0, #0x24]
    ldrb r3, [r1, #0x24]
    orrs r2, r3
    ldr r3, =ICON_W                 @ and the hidden stock icon under the badge: a snapshot change still sets its picture,
    ldr r3, [r3, #0x20]             @ and its erase blacks its rectangle, visible or not
    cbz r3, 4f
    ldrb r3, [r3, #0x24]
    cbz r3, 4f
    orrs r2, r3
    ldr r3, =PNAME                  @ that rectangle reaches the end of a long name now drawn up to the right edge: the
    ldr r3, [r3, #0x2c]             @ name drawn again too
    strb r2, [r3, #0x24]
4:  cmp r2, #0
    beq 3f
    movs r2, #1
    strb r2, [r0, #0x24]
    strb r2, [r1, #0x24]
3:  mov r0, r4
    mov r1, r4
    mov r2, r5
    ldr r3, =IMG_ERASE
    blx r3
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_TEXT
    ldr r3, =TEXT_ERASE
    blx r3
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_BAR
    ldr r3, =CH_RECT_ERASE
    blx r3
    pop {r4, r5, r6, pc}
1:  ldr r0, [r5, #B_IMG + 0x20]     @ the camera's node: when it is drawn again, so is the digit over it
    ldrb r1, [r0, #0x24]
    cbz r1, 2f
    ldr r0, [r5, #B_TEXT + 0x2c]    @ the text's node
    strb r1, [r0, #0x24]
2:  mov r0, r4
    mov r1, r4
    mov r2, r5
    ldr r3, =IMG_DRAW
    blx r3
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_TEXT
    ldr r3, =NUM_DRAW
    blx r3
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_BAR
    ldr r3, =CH_RECT_DRAW
    blx r3
    pop {r4, r5, r6, pc}

.ltorg
.balign 4
tc_bar_rgb:                         @ colour index 0..9 -> the bar's 0xRRGGBB (camera.py bar_colours, the tag's fill)
.include "bar_rgb.inc"
tc_badge:
    .space B_SZ
tc_badge_digit:
    .space 4
