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
.equ B_SN, B_BNODE + 0x28          @ Play View: the current snapshot's name, a text widget, its node, its text
.equ B_SNNODE, B_SN + 0x30
.equ B_SNBUF, B_SNNODE + 0x28
.equ SN_LEN, 24
.equ B_TILE, B_SNBUF + SN_LEN      @ and its tile: a rect widget in the snapshot's colour (darkened, as the bar), its node
.equ B_TNODE2, B_TILE + 0x1c
.equ B_CORNER, B_TNODE2 + 0x28      @ and the L's upright: a rect from the tile up to the top right, the snapshot's number
.equ B_CNODE, B_CORNER + 0x1c       @ in it in place of the badge (user, 2026-12-02: "une forme en L")
.equ B_CAMI, B_CNODE + 0x28        @ and a small camera at the tile's left (user, 2026-12-02): an image widget, its node
.equ B_CINODE, B_CAMI + 0x24
.equ B_SNSH, B_CINODE + 0x28        @ shadows, 1 px down and right, in the tile's colour at half: the name's (a text
.equ B_SNSHNODE, B_SNSH + 0x30      @ widget, its node, its text) and the lens digit's (the camera's own is in its
.equ B_SNSHBUF, B_SNSHNODE + 0x28   @ pictures: camera.py camera_icons_stock)
.equ B_DSH, B_SNSHBUF + SN_LEN
.equ B_DSHNODE, B_DSH + 0x30
.equ B_DSHBUF, B_DSHNODE + 0x28
.equ B_SZ, B_DSHBUF + 4             @ (a relief, light and dark lines along the tile's top and foot, was tried in test 154
                                    @ and dropped: user, 2026-12-03, at odds with the rest of the design)
.equ CAMI_BASE, CAM_BASE + 11 * 8 + 1   @ camera.py camera_icons(): after the badges and the note, one per tile colour
.equ CAMI_NONE, 10                  @ (the last: on black, for a snapshot with no colour)
.equ CAMI_X, 316 - 52 - 5           @ Line 6's own icon, 52 x 35 (camera.py camera_icons_stock()), at the tile's right as
                                    @ (5 px in from its right edge, as from its top and bottom: test 113 touched it)
.equ PV_GROW, 2                     @ Play View's band 2 px taller, downwards (user, test 138: closer to the taller boxes),
.equ PV_DROP, PV_GROW / 2           @ its content recentred: half that lower
.equ CAMI_TOP, 210 - PV_DROP                  @ the stock Home has it (user, 2026-12-02), its lens level with the name's letters,
                                    @ both centred in the tile (test 115: both 3 px high, the name at 214)
.equ SN_X, 131                      @ the name's centre and room: from the tile's left to the camera
.equ SN_WIDTH, 246
.equ CORNER_FONT, 2                 @ the snapshot's number in the camera's lens (user, 2026-12-02, in place of the L):
.equ LENS_DIGIT_X, CAMI_X + 29      @ 28 Bold, the largest clear of the lens's ring (24 px inside), centred (anchor 4)
.equ LENS_DIGIT_Y, CAMI_TOP - 18    @ on the lens (its ring's centre 29.5, 18.5 in the icon: measured, test 213)
.equ CORNER_X, 262
.equ CORNER_W, 54
.equ CORNER_TOP, 238
.equ CORNER_H, 238 - 215
.equ CORNER_DIGIT_X, CORNER_X + CORNER_W / 2
.equ CORNER_DIGIT_Y, 222            @ its centre (anchor 4): the upright and the tile's top right, as one
.equ TILE_X, 4                      @ the tile: the screen's width less 4 px a side, under the top line, over the chain row
.equ TILE_TOP, 215
.equ TILE_W, 312
.equ TILE_H, 44 + PV_GROW
.equ SN_NAME_OF, 0x28de96d1         @ (manager, snapshot 0..3) -> its name (record + 0x26d)
.equ SN_TOP, 211 - PV_DROP                    @ its top: under the top line, over the chain row (41 Lite; 28 Lite 6 px lower),
                                    @ its letters centred in the tile (test 115 photo: 4 px above, 10 under)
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
    add.w r0, r4, #B_SN             @ Play View's snapshot name: white, centred at the top (anchor 7), hidden until wanted
    add.w r1, r4, #B_SNNODE
    ldr r3, =TEXT_INIT
    blx r3
    add.w r0, r4, #B_SN
    add.w r1, r4, #B_SNBUF
    movs r2, #SN_LEN
    ldr r3, =TEXT_BUF
    blx r3
    add.w r0, r4, #B_SN
    movs r1, #NAME_FONT
    ldr r3, =TEXT_ALIGN             @ [+0x18]: the font
    blx r3
    add.w r0, r4, #B_SN
    mvn r1, #0xff000000
    ldr r3, =TEXT_COLOUR
    blx r3
    add.w r0, r4, #B_SN
    movs r1, #7                     @ [+0x20]: the anchor, top centre
    ldr r3, =TEXT_FONT
    blx r3
    add.w r0, r4, #B_SN
    movs r1, #160
    movs r2, #SN_TOP
    ldr r3, =TEXT_POS
    blx r3
    add.w r0, r4, #B_SN
    movs r1, #0
    ldr r3, =TEXT_VIS
    blx r3
    add.w r0, r4, #B_TILE           @ its tile
    add.w r1, r4, #B_TNODE2
    ldr r3, =CH_RECT_INIT
    blx r3
    add.w r0, r4, #B_TILE
    movs r1, #6                     @ (x, y) its top left
    ldr r3, =CH_RECT_ANCHOR
    blx r3
    add.w r0, r4, #B_TILE
    movs r1, #TILE_X
    movs r2, #TILE_TOP
    ldr r3, =CH_RECT_POS
    blx r3
    add.w r0, r4, #B_TILE
    movw r1, #TILE_W
    movs r2, #TILE_H
    ldr r3, =CH_RECT_SIZE
    blx r3
    add.w r0, r4, #B_TILE
    movs r1, #0
    ldr r3, =CH_RECT_VIS
    blx r3
    add.w r0, r4, #B_CORNER         @ the L's upright
    add.w r1, r4, #B_CNODE
    ldr r3, =CH_RECT_INIT
    blx r3
    add.w r0, r4, #B_CORNER
    movs r1, #6
    ldr r3, =CH_RECT_ANCHOR
    blx r3
    add.w r0, r4, #B_CORNER
    movw r1, #CORNER_X
    movs r2, #CORNER_TOP
    ldr r3, =CH_RECT_POS
    blx r3
    add.w r0, r4, #B_CORNER
    movs r1, #CORNER_W
    movs r2, #CORNER_H
    ldr r3, =CH_RECT_SIZE
    blx r3
    add.w r0, r4, #B_CORNER
    movs r1, #0
    ldr r3, =CH_RECT_VIS
    blx r3
    add.w r0, r4, #B_CAMI           @ the camera
    add.w r1, r4, #B_CINODE
    ldr r3, =IMG_INIT
    blx r3
    add.w r0, r4, #B_CAMI
    movs r1, #6
    ldr r3, =IMG_ANCHOR
    blx r3
    add.w r0, r4, #B_CAMI
    movw r1, #CAMI_X
    movs r2, #CAMI_TOP
    ldr r3, =IMG_POS
    blx r3
    add.w r0, r4, #B_CAMI
    movs r1, #0
    ldr r3, =IMG_VIS
    blx r3
    add.w r0, r4, #B_SNSH          @ the shadows: as the name and the digit, their colour set with the tile's
    add.w r1, r4, #B_SNSHNODE
    add.w r2, r4, #B_SNSHBUF
    movs r3, #SN_LEN
    bl bdg_shadow_init
    add.w r0, r4, #B_DSH
    add.w r1, r4, #B_DSHNODE
    add.w r2, r4, #B_DSHBUF
    movs r3, #2
    bl bdg_shadow_init
    add.w r0, r4, #B_DSH
    movs r1, #4                     @ centred, as the digit
    ldr r3, =TEXT_FONT
    blx r3
    add.w r0, r4, #B_DSH
    movw r1, #LENS_DIGIT_X + 2      @ (test 217: 2 px down and right, black, as the boxes' digits: snap_cam.s SCAM_SHD)
    movs r2, #LENS_DIGIT_Y - 2
    ldr r3, =TEXT_POS
    blx r3
    add.w r0, r4, #B_DSH
    movs r1, #CORNER_FONT
    ldr r3, =TEXT_ALIGN
    blx r3
    add.w r0, r4, #B_SNSH
    movs r1, #7                     @ top centre, as the name (its place follows the name's: tc_sn_update)
    ldr r3, =TEXT_FONT
    blx r3
    pop {r4, pc}

bdg_shadow_init:                    @ (text, node, buffer, length): a shadow text, black until a tile colour, hidden
    push {r4, r5, r6, lr}
    mov r4, r0
    mov r5, r2
    mov r6, r3
    ldr r3, =TEXT_INIT
    blx r3
    mov r0, r4
    mov r1, r5
    mov r2, r6
    ldr r3, =TEXT_BUF
    blx r3
    mov r0, r4
    movs r1, #NAME_FONT
    ldr r3, =TEXT_ALIGN
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =TEXT_COLOUR
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =TEXT_VIS
    blx r3
    pop {r4, r5, r6, pc}

tc_sn_update:                      @ Play View: the current snapshot's name in B_SN, 41 Lite whole or else 28 Lite; hidden
    push {r4, r5, r6, r7, lr}       @ otherwise. Set only when it changes
    sub sp, #12
    adr.w r4, tc_badge
    bl tc_play
    cmp r0, #0
    beq 8f
    ldr r3, =SNAP_MANAGER
    blx r3
    mov r5, r0
    ldr r3, =SNAP_CURRENT
    blx r3
    mov r1, r0
    mov r0, r5
    ldr r3, =SN_NAME_OF
    blx r3
    cmp r0, #0
    beq 8f
    mov r5, r0                      @ r5 the name
    bl tc_dots_room                 @ (snap_dots.s) its room: less the cycle's dots, when shown
    rsb r0, r0, #SN_WIDTH
    str r0, [sp, #8]
    movs r6, #NAME_FONT
    movs r7, #SN_TOP
    movs r0, #SN_LEN - 1
    str r0, [sp]
    mov r0, r5
    adr.w r1, tc_sn_fit
    movs r2, #NAME_FONT
    ldr r3, [sp, #8]
    ldr r12, =NAME_FIT
    blx r12
    adr.w r0, tc_sn_fit
    ldr r3, =STRLEN
    blx r3
    str r0, [sp, #4]
    mov r0, r5
    ldr r3, =STRLEN
    blx r3
    ldr r1, [sp, #4]
    cmp r1, r0
    bhs 2f                          @ whole in 41 Lite
    movs r0, #SN_LEN - 1
    str r0, [sp]
    mov r0, r5
    adr.w r1, tc_sn_fit
    movs r2, #NAME_SMALL
    ldr r3, [sp, #8]
    ldr r12, =NAME_FIT
    blx r12
    movs r6, #NAME_SMALL
    movs r7, #SN_TOP - (41 - 28) / 2
2:  ldr r1, [sp, #8]                @ its centre: in its room, from the tile's left
    lsrs r1, r1, #1
    adds r1, #SN_X - SN_WIDTH / 2
    str r1, [sp, #4]
    adr.w r0, tc_sn_font            @ font and place, if they change ([+3]: the centre)
    ldrb r2, [r0, #3]
    strb r1, [r0, #3]
    ldrb r3, [r0]
    strb r6, [r0]
    cmp r3, r6
    it eq
    cmpeq r2, r1
    beq 3f
    add.w r0, r4, #B_SN
    mov r1, r6
    ldr r3, =TEXT_ALIGN
    blx r3
    add.w r0, r4, #B_SN
    ldr r1, [sp, #4]
    mov r2, r7
    ldr r3, =TEXT_POS
    blx r3
    add.w r0, r4, #B_SNSH           @ its shadow: the same font, 1 px down and right
    mov r1, r6
    ldr r3, =TEXT_ALIGN
    blx r3
    add.w r0, r4, #B_SNSH
    ldr r1, [sp, #4]
    adds r1, #1
    subs r2, r7, #1
    ldr r3, =TEXT_POS
    blx r3
3:  adr.w r0, tc_sn_fit             @ the text, if it changes
    add.w r1, r4, #B_SNBUF
4:  ldrb r2, [r0], #1
    ldrb r3, [r1], #1
    cmp r2, r3
    bne 5f
    cmp r2, #0
    bne 4b
    b 6f
5:  adr.w r0, tc_sn_fit
    ldr r3, =STRLEN
    blx r3
    str r0, [sp, #4]
    mov r2, r0
    add.w r0, r4, #B_SN
    adr.w r1, tc_sn_fit
    ldr r3, =SET_TEXT
    blx r3
    add.w r0, r4, #B_SNSH
    adr.w r1, tc_sn_fit
    ldr r2, [sp, #4]
    ldr r3, =SET_TEXT
    blx r3
6:  ldr r3, =SNAP_MANAGER          @ the tile in the snapshot's colour; none for a snapshot with none
    blx r3
    ldr r3, =SNAP_CURRENT
    blx r3
    bl tc_snap_cam                  @ 0..9, 10 none
    mov r7, r0
.if LENS_FILL                       @ (test 213) the digit cut out of the lens's white disc: in the tile's colour, black
    movs r2, #0                     @ on no colour; set when it changes
    cmp r7, #CAM_COLOURS
    bhs 81f
    adr.w r1, tc_bar_rgb
    ldr.w r2, [r1, r7, lsl #2]
81: adr.w r1, bdg_dig_rgb
    ldr r3, [r1]
    cmp r3, r2
    beq 82f
    str r2, [r1]
    add.w r0, r4, #B_TEXT
    mov r1, r2
    ldr r3, =TEXT_COLOUR
    blx r3
82: mov r0, r7
.endif
    adr.w r1, tc_tile_ink           @ the tile's ink: dark on a light colour, as the boxes' cameras; white else and on none
    cmp r7, #CAM_COLOURS            @ (test 214: the name, and the digit unless it is cut out of the lens's disc)
    ite lo
    movlo r2, r7
    movhs r2, #CAM_COLOURS
    ldr.w r2, [r1, r2, lsl #2]
    adr.w r1, bdg_ink
    ldr r3, [r1]
    cmp r3, r2
    beq 83f
    str r2, [r1]
    push {r2, r3}
    add.w r0, r4, #B_SN
    mov r1, r2
    ldr r3, =TEXT_COLOUR
    blx r3
.if LENS_FILL == 0
    ldr r1, [sp]
    add.w r0, r4, #B_TEXT
    ldr r3, =TEXT_COLOUR
    blx r3
.endif
    pop {r2, r3}
    adr.w r1, tc_sn_font + 1        @ (the shadows set again with it)
    movs r0, #0
    strb r0, [r1]
83: mov r0, r7
    movs r5, #0
    cmp r0, #CAM_COLOURS
    blo 85f
    adr.w r1, tc_sn_font + 1        @ no colour (audit 2026-12-05): the shadows black, as at init, not the last tile's
    ldrb r3, [r1]                   @ colour (a yellow fringe under the white name after a yellow snapshot)
    cmp r3, #CAM_COLOURS + 1
    beq 7f
    movs r3, #CAM_COLOURS + 1
    strb r3, [r1]
    add.w r0, r4, #B_SNSH
    movs r1, #0
    ldr r3, =TEXT_COLOUR
    blx r3
    add.w r0, r4, #B_DSH
    movs r1, #0
    ldr r3, =TEXT_COLOUR
    blx r3
    b 7f
85: adr.w r1, tc_sn_font + 1        @ (the colour set last, + 1)
    adds r2, r0, #1
    ldrb r3, [r1]
    cmp r3, r2
    beq 1f
    strb r2, [r1]
    adr.w r1, tc_bar_rgb
    ldr.w r6, [r1, r0, lsl #2]
    add.w r0, r4, #B_TILE
    mov r1, r6
    ldr r3, =CH_RECT_COLOUR
    blx r3
    add.w r0, r4, #B_CORNER
    mov r1, r6
    ldr r3, =CH_RECT_COLOUR
    blx r3
    adr.w r1, bdg_ink               @ the shadows: the colour at half; under a dark ink the tile's own (unseen)
    ldr r1, [r1]
    mvn r2, #0xff000000
    cmp r1, r2
    bne 84f
    lsrs r6, r6, #1
    ldr r1, =0x7f7f7f
    ands r6, r1
84:
    add.w r0, r4, #B_SNSH
    mov r1, r6
    ldr r3, =TEXT_COLOUR
    blx r3
    adr.w r1, bdg_ink               @ the digit's: black under a white ink (as the boxes' digits), else the tile's (unseen)
    ldr r1, [r1]
    mvn r2, #0xff000000
    cmp r1, r2
    ite eq
    moveq r1, #0
    movne r1, r6
    add.w r0, r4, #B_DSH
    ldr r3, =TEXT_COLOUR
    blx r3
1:  movs r5, #1
7:  add.w r0, r4, #B_TILE           @ the tile and the L's upright
    mov r1, r5
    ldr r3, =CH_RECT_VIS
    blx r3
    add.w r0, r4, #B_CORNER         @ (the L's upright: no more, the number is in the camera: user, 2026-12-02)
    movs r1, #0
    ldr r3, =CH_RECT_VIS
    blx r3
    cmp r7, #CAMI_NONE              @ the camera, on the tile's colour (or on black), set when it changes
    it hi
    movhi r7, #CAMI_NONE
    adr.w r0, tc_sn_font + 2
    adds r1, r7, #1
    ldrb r2, [r0]
    cmp r2, r1
    beq 5f
    strb r1, [r0]
    add.w r0, r4, #B_CAMI
    movw r1, #CAMI_BASE
    add r1, r7
    ldr r3, =SET_IMAGE
    blx r3
5:  add.w r0, r4, #B_CAMI
    movs r1, #1
    ldr r3, =IMG_VIS
    blx r3
    mov r0, r4                      @ the badge gives way to the number in the camera's lens, in white
    movs r1, #0
    bl bdg_img_vis
    bl tc_snap_number               @ 0..7
    adds r0, #'1'
    strb r0, [sp, #8]
    movs r0, #0
    strb r0, [sp, #9]
    add.w r0, r4, #B_TEXT
    movs r1, #CORNER_FONT
    ldr r3, =TEXT_ALIGN
    blx r3
    add.w r0, r4, #B_TEXT
    add r1, sp, #8
    movs r2, #1
    ldr r3, =SET_TEXT
    blx r3
    add.w r0, r4, #B_DSH            @ and its shadow
    add r1, sp, #8
    movs r2, #1
    ldr r3, =SET_TEXT
    blx r3
    add.w r0, r4, #B_DSH
    movs r1, #1 - LENS_FILL         @ (none on the disc: test 213)
    ldr r3, =TEXT_VIS
    blx r3
    add.w r0, r4, #B_TEXT
    movw r1, #LENS_DIGIT_X
    movs r2, #LENS_DIGIT_Y
    ldr r3, =TEXT_POS
    blx r3
    add.w r0, r4, #B_BAR            @ and no coloured line along the top: the tile says the colour (user, 2026-12-02)
    movs r1, #0
    bl bdg_rect_vis
    add.w r0, r4, #B_TEXT
    movs r1, #1
    ldr r3, =TEXT_VIS
    blx r3
6:  movs r1, #1
    b 9f
8:  add.w r0, r4, #B_TILE
    movs r1, #0
    ldr r3, =CH_RECT_VIS
    blx r3
    add.w r0, r4, #B_CORNER
    movs r1, #0
    ldr r3, =CH_RECT_VIS
    blx r3
    add.w r0, r4, #B_CAMI
    movs r1, #0
    ldr r3, =IMG_VIS
    blx r3
    add.w r0, r4, #B_DSH
    movs r1, #0
    ldr r3, =TEXT_VIS
    blx r3
    movs r1, #0
9:  str r1, [sp, #4]
    add.w r0, r4, #B_SN
    ldr r3, =TEXT_VIS
    blx r3
    add.w r0, r4, #B_SNSH           @ the name's shadow with it
    ldr r1, [sp, #4]
    ldr r3, =TEXT_VIS
    blx r3
    add sp, #12
    pop {r4, r5, r6, r7, pc}

tc_badge_update:                    @ (grid in r0): the tag for the current snapshot (its colour, its number baked in,
    push {r4, r5, r6, r7, r8, lr}   @ camera.py badges()) and the bar along the top in its colour, the stock icon hidden;
    mov r5, r0                      @ or stock
    adr.w r4, tc_badge
    movs r7, #0                     @ the bar: shown for a coloured snapshot only
    cbz r5, 8f
    bl tc_play                      @ the normal view (Stomp mode, no Play View): the stock icon, no badge, no bar (user,
    cbz r0, 8f                      @ 2026-12-02, test 123: the stock look, with the 8 boxes, the chain and the tempo)
    movs r6, #0                     @ Play View: the stock icon, the badge and the bar hidden, the tile tells the snapshot
    movs r1, #0                     @ (tests 112..143 set the badge and showed it here, tc_sn_update hid it again: hidden
    b 9f                            @ and marked at every update, its erase blacked the preset number at the top right)
8:  movs r6, #0
    movs r1, #1
9:  ldr r0, =ICON_W                 @ (each set only when it changes: a set marks the widget)
    bl bdg_img_vis
    mov r0, r4
    mov r1, r6
    bl bdg_img_vis
    add.w r0, r4, #B_TEXT           @ the digit is in the picture now: the text widget stays hidden
    movs r1, #0
    ldr r3, =TEXT_VIS
    blx r3
    add.w r0, r4, #B_BAR
    mov r1, r7
    bl bdg_rect_vis
    mov r0, r5                      @ Play View's dots for the current snapshot's cycle (snap_dots.s), then its name
    bl tc_dots_update
    bl tc_sn_update                 @ and Play View's snapshot name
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
.if CC_PROBE
@ Diagnostic: for the first two Snapshot commands among FS1..FS8, "k:b1b2b3" in the preset name's place.
tc_cc_probe:                        @ for the first two Snapshot commands among FS1..FS8: "k:b1b2b3" (k 1..8, parameter
    push {r4, r5, r6, r7, r8, lr}   @ bytes 1..3 in hex), e.g. "4:000304 5:000506"
    ldr r3, =CC_GET
    blx r3
    mov r4, r0
    cmp r0, #0
    beq 9f
    adr.w r5, tc_probe_text
    mov r7, r5
    movs r6, #0
1:  add.w r0, r4, r6
    ldrb.w r0, [r0, #0x74 + 6]
    cmp r0, #0                      @ test 126: every command, "kTTPPRR" (type, Press, Release)
    beq 3f
    adds r1, r6, #'1'
    strb r1, [r7], #1
    mov r1, r7
    bl cc_hex2
    movs r0, #7
    mla r8, r0, r6, r4
    add.w r8, r8, #0x84 + 7 * 6
    ldrb.w r0, [r8, #2]
    adds r1, r7, #2
    bl cc_hex2
    ldrb.w r0, [r8, #3]
    adds r1, r7, #4
    bl cc_hex2
    adds r7, #6
    subs r0, r7, r5
    cmp r0, #9                      @ two at most (the buffer: 20)
    bhs 4f
    movs r0, #' '
    strb r0, [r7], #1
3:  adds r6, #1
    cmp r6, #8
    blo 1b
4:  cmp r7, r5                      @ none: "-"
    itt eq
    moveq r0, #'-'
    strbeq r0, [r7], #1
    movs r0, #0
    strb r0, [r7]
    subs r2, r7, r5
    ldr r0, =VIEW + 0xacc
    mov r1, r5
    ldr r3, =SET_TEXT
    blx r3
9:  pop {r4, r5, r6, r7, r8, pc}
cc_hex2:                            @ (byte r0, to r1): two hex digits
    lsrs r2, r0, #4
    and r2, r2, #0xf
    cmp r2, #10
    ite lo
    addlo r2, #'0'
    addhs r2, #'A' - 10
    strb r2, [r1]
    and r2, r0, #0xf
    cmp r2, #10
    ite lo
    addlo r2, #'0'
    addhs r2, #'A' - 10
    strb r2, [r1, #1]
    bx lr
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
    cmp r6, #0
    beq 1f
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
    ldr r0, =PNUM                   @ and the number, which it sits beside: at a RAM run's start its erase blacked the
    ldr r0, [r0, #0x2c]             @ foot of Play View's small number (user, 2026-12-02, test 115)
    cbz r0, 5f
    strb r1, [r0, #0x24]
5:  ldr r3, =ICON_W                 @ the stock snapshot icon dirty (a snapshot change sets its picture, shown or hidden):
    ldr r3, [r3, #0x20]             @ its erase blacks its rectangle, which reaches the end of a long name drawn up to the
    cbz r3, 3f                      @ right edge: the name drawn again too
    ldrb r3, [r3, #0x24]
    cbz r3, 3f
    ldr r2, =PNAME
    ldr r2, [r2, #0x2c]
    cbz r2, 3f
    strb r3, [r2, #0x24]
3:  bl tc_play                      @ Play View: the members shown (camera, its digit, the name, the tile when coloured)
    cbz r0, 8f                      @ drawn again at every paint, as the tempo is: repeated taps sometimes left the whole
    ldr r0, [r5, #B_CAMI + 0x20]    @ band black until a snapshot change, the tempo alone standing (user, 2026-12-02, tests
    bl bdg_mark                     @ 118..120: random; something blacks the area without marking our widgets). Only those
    ldr r0, [r5, #B_TEXT + 0x2c]    @ shown: a hidden one's erase blacks where it was (test 121 marked them all: the hidden
    bl bdg_mark                     @ tile blacked the normal view's name and the number's foot). The normal view (test 123,
    ldr r0, [r5, #B_SN + 0x2c]      @ user 2026-12-02: back to the stock look) shows none of them: a member hidden there
    bl bdg_mark                     @ is erased once, its own hide marking it
    ldr r0, [r5, #B_SNSH + 0x2c]    @ (the shadows: as the name and the digit)
    bl bdg_mark
    ldr r0, [r5, #B_DSH + 0x2c]
    bl bdg_mark
    ldrb r1, [r5, #B_CORNER + 0x15] @ (test 305: the hold's fill over the tile, cy_band, drawn with it)
    cbz r1, 7f
    ldr r0, [r5, #B_CORNER + 0x18]
    bl bdg_mark
7:  ldrb r1, [r5, #B_TILE + 0x15]   @ (a rect: +0x15 visible, its node at +0x18)
    cbz r1, 8f
    ldr r0, [r5, #B_TILE + 0x18]
    bl bdg_mark
8:  ldr r0, =PNAME                  @ the name drawn in this paint? (the stock icon drawn again after it, below)
    ldr r0, [r0, #0x2c]
    cbz r0, 9f
    ldrb r0, [r0, #0x24]
9:  adr.w r1, bdg_name_drawn
    strb r0, [r1]
    mov r0, r4
    mov r1, r4
    mov r2, r5
    bl tc_gerase_img
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_TEXT
    bl tc_gerase_text
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_BAR
    bl tc_gerase_rect
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_TILE
    bl tc_gerase_rect
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_CORNER
    bl tc_gerase_rect
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_CAMI
    bl tc_gerase_img
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_SN
    bl tc_gerase_text
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_SNSH
    bl tc_gerase_text
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_DSH
    bl tc_gerase_text
    pop {r4, r5, r6, pc}
1:  ldr r0, [r5, #B_IMG + 0x20]     @ the camera's node: when it is drawn again, so is the digit over it
    ldrb r1, [r0, #0x24]
    cbz r1, 2f
    ldr r0, [r5, #B_TEXT + 0x2c]    @ the text's node
    strb r1, [r0, #0x24]
2:  mov r0, r4                      @ Play View's tile and L upright first: the texts go over them, glyphs only
    mov r1, r4
    add.w r2, r5, #B_TILE
    ldr r3, =CH_RECT_DRAW
    blx r3
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_CORNER
    ldr r3, =CH_RECT_DRAW
    blx r3
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_CAMI
    ldr r3, =IMG_DRAW
    blx r3
    mov r0, r4
    mov r1, r4
    mov r2, r5
    ldr r3, =IMG_DRAW
    blx r3
    mov r0, r4                      @ each shadow under its text
    mov r1, r4
    add.w r2, r5, #B_DSH
    ldr r3, =NUM_DRAW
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
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_SNSH
    ldr r3, =NUM_DRAW
    blx r3
    mov r0, r4
    mov r1, r4
    add.w r2, r5, #B_SN
    ldr r3, =NUM_DRAW
    blx r3
    adr.w r0, bdg_name_drawn        @ the normal view: the name, 6 px higher than stock (room for the chain), drawn over
    ldrb r1, [r0]                   @ the stock snapshot icon's foot (user, 2026-12-02, test 123): the icon drawn again
    movs r2, #0                     @ after it, whenever the name was
    strb r2, [r0]
    cbz r1, 9f
    bl tc_grid
    cbz r0, 9f
    bl tc_play
    cbnz r0, 9f
    ldr r2, =ICON_W
    ldr r0, [r2, #0x20]
    cbz r0, 9f
    movs r1, #1
    strb r1, [r0, #0x24]
    mov r0, r4
    mov r1, r4
    ldr r3, =IMG_DRAW
    blx r3
9:  pop {r4, r5, r6, pc}

bdg_img_vis:                        @ (image widget, visible): set only when it changes (a set marks it: hidden and marked,
    ldrb r2, [r0, #0x1d]            @ its erase blacks where it was)
    cmp r2, r1
    it eq
    bxeq lr
    ldr r3, =IMG_VIS
    bx r3

bdg_rect_vis:                       @ (rect widget, visible): the same
    ldrb r2, [r0, #0x15]
    cmp r2, r1
    it eq
    bxeq lr
    ldr r3, =CH_RECT_VIS
    bx r3

tc_bar_rgb_of:                      @ r0 colour index 0..9 -> r0 tc_bar_rgb's (flash.s tc_cat_colour); r1 used
    adr.w r1, tc_bar_rgb
    ldr.w r0, [r1, r0, lsl #2]
    bx lr

bdg_mark:                          @ (a widget's node or 0): marked to be erased and drawn
    cbz r0, 1f
    movs r1, #1
    strb r1, [r0, #0x24]
1:  bx lr

@ Hold = previous snapshot (test 305, user 2026-12-10): while FS1..FS6 that cycle is held, Play View's band fills from
@ its left in the colour of the snapshot the hold will call (long_press.s cy_tgt), at the pace of the hold time; the
@ name and the camera stay over it (the snapshot played). The rect: the L's upright (B_CORNER), unused since
@ 2026-12-02, drawn after the tile. hb_pre, under the widget lock.
.equ CY_SHOW_US, 120000             @ as box_ear.s HB_SHOW_US: a tap shows nothing
.equ HOLD_CANCEL_US, 2500000        @ (test 311, user: "au moins 2 s") a hold's action on its release, this long after
.equ HOLD_GREY, 0xa0a0a0            @ (test 314, user: 313's 0x606060 hard to see on black)
                                    @ the hold time at most; the fill (bar, band) grey, emptying meanwhile
.equ CY_NONE_RGB, 0x505050          @ a snapshot with no colour: grey
cy_band:
    push {r4, r5, r6, r7, r8, lr}
    adr.w r4, tc_badge
    add.w r4, r4, #B_CORNER
    movs r5, #0
1:  mov r0, r5
    bl hb_live
    ldr r1, =CY_SHOW_US
    cmp r0, r1
    blo 2f
    mov r6, r0
    mov r0, r5
    bl cy_tgt_of
    mov r2, r0
    mov r0, r6
    cbnz r2, 3f
2:  adds r5, #1
    cmp r5, #6
    blo 1b
    b 8f
3:  mov r6, r0                      @ r6 the time held, r7 the snapshot + 1
    mov r7, r2
    bl tc_play
    cmp r0, #0
    beq 8f
    bl lp_hold_get                  @ its width: TILE_W * (held - shown) / (hold - shown)
    cmp r6, r0                      @ (test 311) past the hold time: emptying over HOLD_CANCEL_US; test 312 (user: 311's
    blo 41f                         @ grey disturbing): in the snapshot's colour still, eaten from the left by the tile
    bl lp_cancel_r1                 @ (the snapshot played)
    add r2, r0, r1
    subs r0, r2, r6
    movw r2, #TILE_W
    mul r0, r0, r2
    udiv r5, r0, r1
    cmp r5, r2
    it hi
    movhi r5, r2
    cmp r5, #1
    it lo
    movlo r5, #1
    mov.w r8, #TILE_X               @ r8 its left (test 313, user: back to the left the way it came, in its colour;
                                    @ 312 ate it from the left)
    b 42f
41: mov.w r8, #TILE_X
    ldr r2, =CY_SHOW_US
    subs r1, r0, r2
    it ls
    movls r1, #1
    subs r0, r6, r2
    movw r2, #TILE_W
    mul r0, r0, r2
    udiv r5, r0, r1
    cmp r5, r2
    it hi
    movhi r5, r2
    cmp r5, #1
    it lo
    movlo r5, #1
42: ldr r3, =SNAP_MANAGER
    blx r3
    subs r1, r7, #1
    bl snaps_colour_abs
    subs r0, #1
    ldr r1, =CY_NONE_RGB
    cmp r0, #CAM_COLOURS
    bhs 4f
    adr.w r1, tc_bar_rgb
    ldr.w r1, [r1, r0, lsl #2]
4:  mov r0, r4
    ldr r3, =CH_RECT_COLOUR
    blx r3
    mov r0, r4
    mov r1, r8
    movs r2, #TILE_TOP
    ldr r3, =CH_RECT_POS
    blx r3
    mov r0, r4
    mov r1, r5
    movs r2, #TILE_H
    ldr r3, =CH_RECT_SIZE
    blx r3
    mov r0, r4
    movs r1, #1
    bl bdg_rect_vis
    pop {r4, r5, r6, r7, r8, pc}
8:  mov r0, r4                      @ none held: hidden (its erase blacks it, the tile drawn again over: tc_badge_paint)
    movs r1, #0
    bl bdg_rect_vis
    pop {r4, r5, r6, r7, r8, pc}

.ltorg
.balign 4
tc_bar_rgb:                        @ colour index 0..9 -> the bar's 0xRRGGBB (camera.py bar_colours, the tag's fill)
.include "bar_rgb.inc"
tc_tile_ink:                        @ colour index 0..9, 10 none -> the tile's ink (camera.py tile_inks)
.include "tile_ink.inc"
tc_badge:
    .space B_SZ
tc_badge_digit:
    .space 4
tc_sn_fit:                          @ Play View: the snapshot name fitted, before it goes to the widget
    .space SN_LEN
tc_sn_font:                         @ and the font its widget has (0: none set yet)
    .byte 0, 0, 0, 0
bdg_ink:                            @ the tile's ink set (tc_tile_ink; none yet: -1)
    .word 0xffffffff
bdg_dig_rgb:                        @ LENS_FILL: the lens digit's colour set (none yet: -1)
    .word 0xffffffff
bdg_name_drawn:                     @ 1: the preset name dirty at this paint's erase pass (tc_badge_paint)
    .byte 0, 0, 0, 0
