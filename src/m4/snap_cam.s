@ Play View's snapshot boxes (user, 2026-12-04, test 209): a box calling a snapshot shows Line 6's camera with the
@ snapshot's number in its lens, on the box's own fill (the snapshot's colour), in place of its name; the normal view
@ keeps the name. The stock's own Snapshot mode does the same (a camera and a number), and Play View's tile already
@ shows the current snapshot's name big.
@ - Per box 0..7 (6, 7 the extra boxes), all ours, drawn after the boxes (tc_paint): an image widget (the camera:
@   camera.py box_cameras, one per box fill, opaque, bolder strokes and a shadow for reading from afar: test 210), the
@   digit (28 Bold, in the camera's ink) over its shadow (black, 2 px down and right, on a white ink only). The normal
@   view (tests 212, 216: an index of the snapshots, two presses on VIEW away) has the small camera (36 x 24, the digit
@   in 21 Bold) and the snapshot's name under it (21 Regular) on one or two lines cut at a word, all centred together;
@   Play View has the name big on its tile.
@ - The snapshot a box shows: noted by the painter's colour read (snaps.s tc_pr_colour -> tc_scam_note), with its bank;
@   its name by the painter's name read (snaps.s tc_pr_name -> tc_scam_name).
@ - The camera's picture: the one made for the box picture the box has (scam_map.inc: box picture ID -> camera ID).
@ - The name lines hidden while the camera shows, again after each paint of the box by the painter (it shows them).

.equ SC_IMG,   0                    @ per box: image widget and node; the digit's shadow, the digit, the name's two lines
.equ SC_INODE, 0x24                 @ (text widgets 0x30 and their nodes 0x28, 0x58 apart); the digit's text (both
.equ SC_STXT,  0x4c                 @ digits'), the name lines' texts
.equ SC_TXT,   0xa4
.equ SC_NTXT,  0xfc
.equ SC_N2TXT, 0x154
.equ SC_TEND,  0x1ac
.equ SC_BUF,   0x1ac
.equ SC_NBUF,  0x1b0
.equ SC_N2BUF, 0x1c4
.equ SC_SZ,    0x1d8
.equ SC_NLEN,  17                   @ a snapshot's name: 16 characters at most
.equ SCAM_W,   52                   @ Play View: Icon_Snapshot1's size (camera.py box_cameras)
.equ SCAM_H,   35
.equ SCAM_DX,  (78 - SCAM_W) / 2    @ centred in the 78 px box
.equ SCAM_LX,  29                   @ the digit's centre (anchor 4) from the camera's top left: the lens's ring centre
.equ SCAM_LY,  20                   @ (29.5, 18.5, measured: test 213; test 220: 2 px lower, the digit's ink sits over
                                    @ its text's centre, a "7" touching the ring: user's photo; the tile's is centred)
.equ SCAM_FONT, 2                   @ 28 Bold, as the tile's camera (box_badge.s CORNER_FONT)
.equ SCAM_SHD, 2                    @ the digit's shadow: this much down and right (as the camera's, camera.py)
.equ SCAM_SW,  36                   @ the normal view (test 216): the small camera (camera.py BOX_CAM_SMALL, 0.69), its
.equ SCAM_SH,  24                   @ lens (20.4, 12.7), the digit in 21 Bold, its shadow 1 px
.equ SCAM_SDX, (78 - SCAM_SW) / 2
.equ SCAM_SLX, 20
.equ SCAM_SLY, 14                   @ (test 218: 1 px lower, user: still a little high in 217)
.equ SCAM_SFONT, 0
.equ SCAM_SSHD, 1
.equ SCAM_NFONT, 1                  @ its name under it: 21 Regular, centred, one or two lines (cut at a word) fitted to
.equ SCAM_NW,  74                   @ SCAM_NW, 16 px apart; the camera and the lines centred together in the box
.equ SCAM_NP,  16
.equ SCAM_DIM, 0x979797             @ (test 222) a box not lit: the stock texts' grey (camera.py BOX_CAM_DIM)
.equ SCAM_NTOP, 2                   @ (test 225) the camera this far under the box's top at least
.equ SCAM_NBOT, 10                 @ (test 221) a line's centre this far over the box's foot at least (test 216's 52 of 62)
.equ SCAM_NG,  4                    @ (test 217: 5; 221: 4) a line's letters sit 2 px over its centre, 16 px tall: 2 px clear of the
.equ SCAM_N1Y, SCAM_SH + SCAM_NG + SCAM_NP / 2   @ camera; the group centred by its ink: SH + NG - 2 + 16 per line
tc_scam_base:                       @ r0 k -> r0 box k's camera widgets; r1, r2 used
    movw r1, #SC_SZ
    adr.w r2, scam_w
    mla r0, r0, r1, r2
    bx lr

scam_tinit:                         @ (text widget, buffer, length | font << 8 | anchor << 16, colour): set up, hidden
    push {r4, r5, r6, lr}
    mov r4, r0
    mov r5, r2
    mov r6, r3
    push {r1}
    add.w r1, r4, #0x30
    ldr r3, =TEXT_INIT
    blx r3
    pop {r1}
    mov r0, r4
    uxtb r2, r5
    ldr r3, =TEXT_BUF
    blx r3
    mov r0, r4
    ubfx r1, r5, #8, #8
    ldr r3, =TEXT_ALIGN             @ [+0x18]: the font
    blx r3
    mov r0, r4
    mov r1, r6
    ldr r3, =TEXT_COLOUR
    blx r3
    mov r0, r4
    ubfx r1, r5, #16, #8
    ldr r3, =TEXT_FONT              @ [+0x20]: the anchor
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =TEXT_VIS
    blx r3
    pop {r4, r5, r6, pc}

tc_scam_init:
    push {r4, r5, lr}
    movs r5, #0
1:  mov r0, r5
    bl tc_scam_base
    mov r4, r0
    add.w r1, r4, #SC_INODE
    ldr r3, =IMG_INIT
    blx r3
    mov r0, r4
    movs r1, #6                     @ (x, y) its top left, as the boxes
    ldr r3, =IMG_ANCHOR
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =IMG_VIS
    blx r3
    add.w r0, r4, #SC_STXT
    add.w r1, r4, #SC_BUF
    ldr r2, =2 | SCAM_FONT << 8 | 4 << 16
    movs r3, #0
    bl scam_tinit
    add.w r0, r4, #SC_TXT
    add.w r1, r4, #SC_BUF
    ldr r2, =2 | SCAM_FONT << 8 | 4 << 16
    mvn r3, #0xff000000
    bl scam_tinit
    add.w r0, r4, #SC_NTXT
    add.w r1, r4, #SC_NBUF
    ldr r2, =SC_NLEN | SCAM_NFONT << 8 | 4 << 16
    mvn r3, #0xff000000
    bl scam_tinit
    add.w r0, r4, #SC_N2TXT
    add.w r1, r4, #SC_N2BUF
    ldr r2, =SC_NLEN | SCAM_NFONT << 8 | 4 << 16
    mvn r3, #0xff000000
    bl scam_tinit
    adds r5, #1
    cmp r5, #8
    blo 1b
    pop {r4, r5, pc}

tc_scam_note:                       @ (box 0..5 as the painter has it, snapshot 0..7): from the painter's colour read
    push {r4, lr}
    mov r4, r1
    bl tc_box_real                  @ (box_ear.s) box 5 holding an extra box's widgets: that box
    cmp r0, #8
    bhs 9f
    adr.w r1, scam_snap
    strb r4, [r1, r0]
    adr.w r1, scam_paint            @ (its name lines shown again by the painter)
    movs r2, #1
    strb r2, [r1, r0]
9:  pop {r4, pc}

tc_scam_name:                       @ (box 0..5 as the painter has it, its snapshot's name): from the painter's name read;
    push {r4, lr}                   @ kept (16 characters at most) for tc_scam_update
    mov r4, r1
    bl tc_box_real
    cmp r0, #8
    bhs 9f
    cbz r4, 9f
    movs r1, #20
    adr.w r2, scam_names
    mla r0, r0, r1, r2
    movs r1, #0
1:  ldrb r2, [r4, r1]
    strb r2, [r0, r1]
    cbz r2, 9f
    adds r1, #1
    cmp r1, #SC_NLEN - 1
    blo 1b
    movs r2, #0
    strb r2, [r0, r1]
9:  pop {r4, pc}

scam_lines:                         @ (k, visible): box k's name lines (1, 2) shown or hidden
    push {r4, r5, r6, lr}
    mov r5, r1
    cmp r0, #6
    bhs 1f
    ldr r1, =BOX_TEXT1
    movs r2, #0x30
    mla r4, r0, r2, r1
    movw r6, #BOX_TEXT2 - BOX_TEXT1
    b 2f
1:  subs r0, #6
    bl tc_ebase                     @ (box_extra.s)
    add.w r4, r0, #E_T1
    movs r6, #E_T2 - E_T1
2:  mov r0, r4
    mov r1, r5
    ldr r3, =TEXT_VIS
    blx r3
    add.w r0, r4, r6
    mov r1, r5
    ldr r3, =TEXT_VIS
    blx r3
    pop {r4, r5, r6, pc}

scam_want:                          @ (k) -> r0 the camera picture box k shows now, 0 for none: in the grid's Play View, a box
    push {r4, lr}                   @ calling a snapshot (an extra box only while it shows the snapshot box), the painter's
    mov r4, r0                      @ snapshot noted, its box picture one with a camera made (test 212: the normal view too,
    bl tc_grid                      @ with the name under it: box_grid.s)
    cbz r0, 8f
    mov r0, r4
    bl tc_ear_snap                  @ (box_ear.s)
    cbz r0, 8f
    cmp r4, #6
    blo 1f
    subs r0, r4, #6
    bl tc_esnap                     @ (box_extra.s)
    cbz r0, 8f
1:  adr.w r1, scam_snap
    ldrb r0, [r1, r4]
    cmp r0, #0xff
    beq 8f
    mov r0, r4
    bl tc_ear_box                   @ (box_ear.s) its box's image widget: [+0] its picture's ID
    ldr r0, [r0]
    adr.w r1, scam_map
    ldr r2, =SCAM_MAP_N
2:  ldrh r3, [r1], #4
    cmp r3, r0
    beq 3f
    subs r2, #1
    bne 2b
8:  movs r0, #0
    pop {r4, pc}
3:  ldrh r0, [r1, #-2]
    pop {r4, pc}

scam_dimq:                          @ (k) -> r0 1 when box k's snapshot (the painter's) is not the current one: its box not
    push {r4, lr}                   @ lit, its camera, digit and name dim as the stock's texts (test 222)
    adr.w r1, scam_snap
    ldrb r4, [r1, r0]
    ldr r3, =SNAP_MANAGER
    blx r3
    bl snaps_cur_abs                @ (snaps.s) 0..7
    subs r0, r0, r4
    it ne
    movne r0, #1
    pop {r4, pc}

scam_vis:                           @ (k's widgets r8, visible r1): the camera, the digit, its shadow (on a white ink), the name
    push {r4, r5, lr}
    mov r5, r1
    mov r0, r8
    ldr r3, =IMG_VIS
    blx r3
    add.w r0, r8, #SC_TXT
    mov r1, r5
    ldr r3, =TEXT_VIS
    blx r3
    adr.w r0, scam_nm               @ the name: in the normal view only, its 2nd line when it has one
    ldrb r1, [r0]
    ands r1, r5
    add.w r0, r8, #SC_NTXT
    ldr r3, =TEXT_VIS
    blx r3
    adr.w r0, scam_nm
    ldrb r1, [r0]
    ands r1, r5
    adr.w r0, scam_nl               @ (k in r4: the caller's)
    ldrb r0, [r0, r4]
    cmp r0, #2
    it ne
    movne r1, #0
    add.w r0, r8, #SC_N2TXT
    ldr r3, =TEXT_VIS
    blx r3
    cbz r5, 1f
    adr.w r0, scam_white            @ (k in r4: the caller's)
    ldrb r5, [r0, r4]
1:  add.w r0, r8, #SC_STXT
    mov r1, r5
    ldr r3, =TEXT_VIS
    blx r3
    pop {r4, r5, pc}

tc_scam_update:                     @ (): each box's camera shown, placed, set or hidden, under the widget lock (tc_extras),
    push {r4, r5, r6, r7, r8, lr}   @ after the fills and the corners (the bars' lifts known). Each set only when it changes
    bl tc_play                      @ (a set marks it). The normal view: the name under the camera (scam_nm)
    eor r0, r0, #1
    adr.w r1, scam_nm
    strb r0, [r1]
    movs r4, #0
1:  mov r0, r4
    bl scam_want
    mov r5, r0                      @ r5 its camera, 0 none
    adr.w r6, scam_on
    ldrb r7, [r6, r4]               @ r7 shown until now
    mov r0, r4
    bl tc_scam_base
    mov r8, r0
    cbnz r5, 2f
    cmp r7, #0                      @ none: hidden, the name lines shown again, the box painted over the erase
    beq 7f
    movs r1, #0
    strb r1, [r6, r4]
    bl scam_vis
    mov r0, r4
    movs r1, #1
    bl scam_lines
    mov r0, r4
    bl fl_mark_box                  @ (flash.s)
    b 7f
2:  adr.w r0, scam_nm               @ the normal view: its name first (its lines: 1 or 2), and the small camera's picture
    ldrb r0, [r0]
    cbz r0, 21f
    mov r0, r4
    bl scam_name_set
    adr.w r1, scam_nl
    strb r0, [r1, r4]
    add.w r5, r5, #SCAM_NCAM
21: mov r0, r4                      @ its snapshot not the current one: the dim pictures (test 222)
    bl scam_dimq
    cbz r0, 25f
    add.w r5, r5, #SCAM_NCAM * 2
25: mov r0, r4                      @ its place: centred in the box (with its name), up by the bar's lift (as the name
    bl tc_ear_box                   @ lines)
    ldr r1, [r0, #0xc]
    ldr r2, [r0, #0x10]
    bl tc_box_h                     @ (box_grid.s; r1-r3 kept)
    adr.w r3, scam_nm
    ldrb r3, [r3]
    cbz r3, 22f
    adds r1, #SCAM_SDX
    adr.w r3, scam_nl
    ldrb r3, [r3, r4]
    sub.w r12, r0, #SCAM_NBOT + SCAM_N1Y - SCAM_NP
    sub.w r12, r12, r3, lsl #4      @ r12 the lowest top: the last line's centre SCAM_NBOT over the box's foot
    sub.w r0, r0, #SCAM_SH + SCAM_NG - 2
    sub.w r0, r0, r3, lsl #4        @ (SCAM_NP per line)
    asrs r0, r0, #1
    cmp r0, r12                     @ (test 221: two lines with the chain row On, the 62 px box: its 2nd line's text
    it gt                           @ spilled under the box, drawn in pieces)
    movgt r0, r12
    movs r3, #0                     @ (test 225) never under SCAM_NTOP: the digit's text spilled over the box's top (a
    cmp r0, #SCAM_NTOP              @ dark mark there), the lines packed then (1 px, then 2 px up)
    bge 26f
    movs r0, #SCAM_NTOP
    movs r3, #1
26: adr.w r12, scam_cmp
    strb r3, [r12, r4]
    subs r2, r2, r0
    b 24f
22: adds r1, #SCAM_DX
    subs r0, #SCAM_H
23: sub.w r2, r2, r0, asr #1
24: push {r1, r2}
    mov r0, r4
    bl tc_lift_of                   @ (box_ear.s)
    pop {r1, r2}
    add r2, r0
    orr.w r0, r1, r2, lsl #16
    adr.w r3, scam_nm               @ (the view and the lines in it too: the name shown or hidden with the move)
    ldrb r3, [r3]
    orr.w r0, r0, r3, lsl #15
    adr.w r3, scam_nl
    ldrb r3, [r3, r4]
    orr.w r0, r0, r3, lsl #13
    adr.w r3, scam_xy
    ldr r12, [r3, r4, lsl #2]
    cmp r12, r0
    beq 3f
    str r0, [r3, r4, lsl #2]
    bl scam_place
    cbz r7, 3f
    movs r1, #1
    bl scam_vis
    mov r0, r4                      @ (test 226) moved while shown: its box painted again over the old place (its erase
    bl fl_mark_box                  @ black there: a camera's outline left in black at a bank change, video 2026-12-04)
3:  adr.w r3, scam_pic              @ its picture, and the digit's (and name's) ink with it
    ldrh.w r0, [r3, r4, lsl #1]
    cmp r0, r5
    beq 4f
    strh.w r5, [r3, r4, lsl #1]
    mov r0, r8
    mov r1, r5
    ldr r3, =SET_IMAGE
    blx r3
    ldr r0, =SCAM_BASE
    sub.w r0, r5, r0
    movs r6, #0                     @ r6 1: a dim one (its snapshot not the current one: the stock's dim grey, no shadow)
    cmp r0, #SCAM_NCAM * 2
    blo 31f
    subs r0, #SCAM_NCAM * 2
    movs r6, #1
31: cmp r0, #SCAM_NCAM              @ (a small one: its big one's ink)
    it hs
    subhs r0, #SCAM_NCAM
    adr.w r1, scam_inks             @ the name in the camera's ink, both its lines (test 217: the 2nd was left white)
    ldr.w r1, [r1, r0, lsl #2]
    adr.w r2, scam_digs             @ the digit: its colour, bit 24 its shadow shown (camera.py box_cameras)
    ldr.w r2, [r2, r0, lsl #2]
    cbz r6, 32f
    ldr r1, =SCAM_DIM
    mov r2, r1
32: push {r1, r2}
    add.w r0, r8, #SC_NTXT
    ldr r3, =TEXT_COLOUR
    blx r3
    ldr r1, [sp]
    add.w r0, r8, #SC_N2TXT
    ldr r3, =TEXT_COLOUR
    blx r3
    pop {r1, r6}
    ubfx r0, r6, #24, #1
    adr.w r1, scam_white
    strb r0, [r1, r4]
    add.w r0, r8, #SC_TXT
    bic r1, r6, #0xff000000
    ldr r3, =TEXT_COLOUR
    blx r3
    cbz r7, 4f                      @ shown already: its digit's shadow as the new ink has it
    movs r1, #1
    bl scam_vis
4:  adr.w r3, scam_snap             @ its digit
    ldrb r0, [r3, r4]
    adds r0, #'1'
    ldrb.w r1, [r8, #SC_BUF]
    cmp r1, r0
    beq 5f
    adr.w r1, scam_dch
    strb r0, [r1]
    add.w r0, r8, #SC_STXT
    movs r2, #1
    ldr r3, =SET_TEXT
    blx r3
    add.w r0, r8, #SC_TXT
    adr.w r1, scam_dch
    movs r2, #1
    ldr r3, =SET_TEXT
    blx r3
5:  adr.w r6, scam_on
    cbnz r7, 6f                     @ shown now: the camera, the digit, the name lines hidden
    movs r1, #1
    strb r1, [r6, r4]
    bl scam_vis
    b 61f
6:  adr.w r3, scam_paint            @ shown already: the name lines hidden again after a paint of the box by the painter
    ldrb r0, [r3, r4]
    cbz r0, 7f
61: adr.w r3, scam_paint
    movs r0, #0
    strb r0, [r3, r4]
    mov r0, r4
    movs r1, #0
    bl scam_lines
    mov r0, r4
    bl fl_mark_box
7:  adds r4, #1
    cmp r4, #8
    blo 1b
    pop {r4, r5, r6, r7, r8, pc}

scam_place:                         @ (k r4, its widgets r8; r1 x, r2 y the camera's top left): the camera, the digit and its
    push {r4, r5, r6, r7, lr}       @ shadow (their font with the view), the name's lines
    sub sp, #4
    mov r5, r1
    mov r6, r2
    mov r0, r8
    ldr r3, =IMG_POS
    blx r3
    adr.w r0, scam_nm
    ldrb r7, [r0]
    cbz r7, 1f
    ldr r0, =SCAM_SLX | SCAM_SLY << 8 | SCAM_SSHD << 16 | SCAM_SFONT << 24
    b 2f
1:  ldr r0, =SCAM_LX | SCAM_LY << 8 | SCAM_SHD << 16 | SCAM_FONT << 24
2:  str r0, [sp]
    add.w r0, r8, #SC_TXT
    ldrb r1, [sp]
    add r1, r5
    ldrb r2, [sp, #1]
    sub.w r2, r6, r2
    ldr r3, =TEXT_POS
    blx r3
    add.w r0, r8, #SC_STXT
    ldrb r1, [sp]
    ldrb r2, [sp, #2]
    add r1, r2
    add r1, r5
    ldrb r3, [sp, #1]
    add r2, r3
    sub.w r2, r6, r2
    ldr r3, =TEXT_POS
    blx r3
    add.w r0, r8, #SC_TXT
    ldrb r1, [sp, #3]
    ldr r3, =TEXT_ALIGN             @ (the font)
    blx r3
    add.w r0, r8, #SC_STXT
    ldrb r1, [sp, #3]
    ldr r3, =TEXT_ALIGN
    blx r3
    movs r0, #0                     @ the digit set again after its font (test 217: a "2" left in 28 Bold in the small
    strb.w r0, [r8, #SC_BUF]        @ camera, the text laid out in the font it was set in)
    cbz r7, 9f
    add.w r0, r8, #SC_NTXT          @ the name's lines, centred under the small camera (packed: 1, 2 px up)
    add.w r1, r5, #SCAM_SW / 2
    adr.w r3, scam_cmp
    ldrb r3, [r3, r4]
    sub.w r2, r6, #SCAM_N1Y
    add r2, r3
    ldr r3, =TEXT_POS
    blx r3
    add.w r0, r8, #SC_N2TXT
    add.w r1, r5, #SCAM_SW / 2
    adr.w r3, scam_cmp
    ldrb r3, [r3, r4]
    sub.w r2, r6, #SCAM_N1Y + SCAM_NP
    add.w r2, r2, r3, lsl #1
    ldr r3, =TEXT_POS
    blx r3
9:  add sp, #4
    pop {r4, r5, r6, r7, pc}

scam_name_set:                      @ (k; its widgets r8) -> r0 its name's lines (1, 2): the snapshot's name fitted to the
    push {r4, r5, r6, r7, lr}       @ box, else cut at its last space that fits (or where it fits), the rest on a 2nd line
    sub sp, #12                     @ fitted; each line set when it changes
    movs r1, #20
    adr.w r2, scam_names
    mla r4, r0, r1, r2              @ r4 the name kept
    adr.w r5, scam_fit
    mov r0, r4
    mov r1, r5
    bl scam_fitn
    movs r6, #0                     @ r6 the fitted part's length as the name's own (an ellipsis or the like not counted)
1:  ldrb r0, [r5, r6]
    cbz r0, 2f
    ldrb r1, [r4, r6]
    cmp r0, r1
    bne 2f
    adds r6, #1
    b 1b
2:  ldrb r0, [r4, r6]
    movs r7, #1
    cbz r0, 6f                      @ all of it: one line
    movs r7, #2
    mov r1, r6                      @ its last space in the part that fits, past the first character
3:  subs r1, #1
    cmp r1, #1
    blt 4f
    ldrb r0, [r4, r1]
    cmp r0, #' '
    bne 3b
    mov r6, r1
4:  movs r0, #0                     @ line 1: the name up to there
    strb r0, [r5, r6]
    ldrb r0, [r4, r6]
    cmp r0, #' '
    it eq
    addeq r6, #1
    add.w r0, r4, r6                @ line 2: the rest, fitted
    adr.w r1, scam_fit2
    bl scam_fitn
    add.w r0, r8, #SC_N2TXT
    add.w r1, r8, #SC_N2BUF
    adr.w r2, scam_fit2
    bl scam_tset
6:  add.w r0, r8, #SC_NTXT
    add.w r1, r8, #SC_NBUF
    mov r2, r5
    bl scam_tset
    mov r0, r7
    add sp, #12
    pop {r4, r5, r6, r7, pc}

scam_fitn:                          @ (name, out): the name fitted to the box's width in the name's font (NAME_FIT)
    push {r4, lr}
    sub sp, #8
    movs r2, #SC_NLEN
    str r2, [sp]
    movs r2, #SCAM_NFONT
    movs r3, #SCAM_NW
    ldr r12, =NAME_FIT              @ (box_chain.s: name, out, font, width, [sp] length)
    blx r12
    add sp, #8
    pop {r4, pc}

scam_tset:                          @ (text widget, its buffer, text): set when it differs
    push {r4, r5, r6, lr}
    mov r4, r0
    mov r6, r2
    movs r3, #0
1:  ldrb r0, [r6, r3]
    ldrb r2, [r1, r3]
    cmp r0, r2
    bne 2f
    cbz r0, 9f
    adds r3, #1
    cmp r3, #SC_NLEN
    blo 1b
    b 9f
2:  mov r0, r6
    ldr r3, =STRLEN
    blx r3
    mov r2, r0
    mov r0, r4
    mov r1, r6
    ldr r3, =SET_TEXT
    blx r3
9:  pop {r4, r5, r6, pc}

scam_nodes:                         @ (k's widgets r0) -> r0 scam_nbuf: their five nodes (camera, shadow, digit, two lines)
    adr.w r1, scam_nbuf
    ldr r2, [r0, #SC_IMG + 0x20]
    str r2, [r1]
    ldr r2, [r0, #SC_STXT + 0x2c]
    str r2, [r1, #4]
    ldr r2, [r0, #SC_TXT + 0x2c]
    str r2, [r1, #8]
    ldr r2, [r0, #SC_NTXT + 0x2c]
    str r2, [r1, #12]
    ldr r2, [r0, #SC_N2TXT + 0x2c]
    str r2, [r1, #16]
    mov r0, r1
    bx lr

scam_dirty:                         @ (nodes r0, how many r1) -> r0 any of them marked; r1-r3 used
    movs r2, #0
    mov r3, r1
1:  ldr r1, [r0], #4
    cbz r1, 2f
    ldrb r1, [r1, #0x24]
    orrs r2, r1
2:  subs r3, #1
    bne 1b
    mov r0, r2
    bx lr
scam_visbits:                       @ (k's widgets r1) -> r0 bits 0..4 the camera, shadow, digit, two lines visible; r2, r3 used
    movs r0, #0
    ldrb r3, [r1, #SC_IMG + 0x1d]
    cmp r3, #0
    it ne
    orrne r0, r0, #1
    movs r2, #2
    ldrb r3, [r1, #SC_STXT + 0x2a]
    cmp r3, #0
    it ne
    orrne r0, r0, r2
    movs r2, #4
    ldrb r3, [r1, #SC_TXT + 0x2a]
    cmp r3, #0
    it ne
    orrne r0, r0, r2
    movs r2, #8
    ldrb r3, [r1, #SC_NTXT + 0x2a]
    cmp r3, #0
    it ne
    orrne r0, r0, r2
    movs r2, #16
    ldrb r3, [r1, #SC_N2TXT + 0x2a]
    cmp r3, #0
    it ne
    orrne r0, r0, r2
    bx lr

tc_scam_pre:                        @ (paint context), before the stock paint erases: a camera on a box to be painted is
    push {r4, r5, r6, r7, r8, r9, r10, lr}  @ marked too, then the marked ones erased (as the corners, box_ear.s tc_ear_pre)
    mov r6, r0
    movs r4, #0
1:  mov r0, r4
    bl tc_scam_base
    mov r5, r0
    ldrb r0, [r5, #0x1d]            @ visible
    cbz r0, 3f
    mov r0, r4
    bl tc_ear_nodes                 @ (box_ear.s) its box's nodes: picture, three texts
    movs r1, #4
    bl scam_dirty
    cbz r0, 3f
    ldr r0, [r5, #SC_IMG + 0x20]
    bl bdg_mark                     @ (box_badge.s)
3:  mov r1, r5                      @ r8 its widgets on the screen: visible now, or drawn so at their last paint
    bl scam_visbits
    adr.w r1, scam_shown
    ldrb r1, [r1, r4]
    orr.w r8, r0, r1
    mov r0, r5
    bl scam_nodes
    mov r7, r0
    movs r2, #0                     @ (video 2026-12-04, test 226) one neither: its mark dropped, never erased. Its erase
    movs r3, #0                     @ blacked its last place, the screen's bottom left (FS4's corner) for a name line never
4:  ldr r0, [r7, r3, lsl #2]        @ placed, under the camera for one placed in the normal view (a colour or digit set while
    cbz r0, 6f                      @ hidden, at a preset or bank change)
    ldrb r1, [r0, #0x24]
    cbz r1, 6f
    lsr.w r1, r8, r3
    tst r1, #1
    bne 5f
    movs r1, #0
    strb r1, [r0, #0x24]            @ (the ROM's own unmark: +0x24 and +0x20 cleared)
    str r1, [r0, #0x20]
    b 6f
5:  movs r2, #1
6:  adds r3, #1
    cmp r3, #5
    blo 4b
    cmp r2, #0                      @ any of those on the screen marked: all those erased, noted for the draw
    beq 8f
    adr.w r0, scam_drawn
    ldrb r1, [r0]
    movs r2, #1
    lsls r2, r4
    orrs r1, r2
    strb r1, [r0]
    movs r9, #0
7:  lsr.w r1, r8, r9
    tst r1, #1
    beq 71f
    ldr r0, [r7, r9, lsl #2]
    bl bdg_mark                     @ (0: none)
71: add.w r9, r9, #1
    cmp r9, #5
    blo 7b
    tst r8, #1
    beq 72f
    mov r0, r6
    mov r1, r6
    mov r2, r5
    ldr r3, =IMG_ERASE
    blx r3
72: movs r9, #1
    mov r10, #SC_STXT
73: lsr.w r1, r8, r9
    tst r1, #1
    beq 74f
    mov r0, r6
    mov r1, r6
    add.w r2, r5, r10
    ldr r3, =TEXT_ERASE
    blx r3
74: add.w r9, r9, #1
    add.w r10, r10, #SC_TXT - SC_STXT
    cmp r9, #5
    blo 73b
8:  adds r4, #1
    cmp r4, #8
    blo 1b
    pop {r4, r5, r6, r7, r8, r9, r10, pc}

tc_scam_draw:                       @ (paint context), after the boxes: the cameras noted at the erase drawn, the digit's
    push {r4, r5, r6, r7, r8, lr}   @ shadow, the digit and the name over them
    mov r6, r0
    adr.w r0, scam_drawn
    ldrb r5, [r0]
    movs r1, #0
    strb r1, [r0]
    movs r4, #0
1:  lsr.w r0, r5, r4
    tst r0, #1
    beq 2f
    mov r0, r4
    bl tc_scam_base
    mov r8, r0
    mov r2, r0
    mov r0, r6
    mov r1, r6
    ldr r3, =IMG_DRAW
    blx r3
    mov r7, #SC_STXT
3:  mov r0, r6
    mov r1, r6
    add.w r2, r8, r7
    ldr r3, =TEXT_DRAW
    blx r3
    adds r7, #SC_TXT - SC_STXT
    cmp r7, #SC_TEND
    blo 3b
    mov r1, r8                      @ (test 226) on the screen now: those visible
    bl scam_visbits
    adr.w r1, scam_shown
    strb r0, [r1, r4]
2:  adds r4, #1
    cmp r4, #8
    blo 1b
    pop {r4, r5, r6, r7, r8, pc}

.ltorg
.balign 4
scam_snap:                          @ per box: the snapshot 0..7 the painter last painted in it, 0xff none
    .byte 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff
scam_paint:                         @ per box: painted by the painter since its name lines were hidden
    .space 8
scam_on:                            @ per box: its camera shown
    .space 8
scam_white:                         @ per box: its camera's ink white (its digit's shadow shown)
    .space 8
scam_drawn:                         @ the cameras erased by this paint, to draw (bits 0..7)
    .space 4
scam_shown:                         @ (test 226) per box: its widgets drawn visible at their last paint (scam_visbits)
    .space 8
scam_dch:                           @ a digit's text
    .space 4
scam_nbuf:                          @ scam_nodes's answer
    .space 20
scam_nl:                            @ per box: its name's lines in the normal view (1, 2)
    .space 8
scam_cmp:                           @ per box: 1 its lines packed (SCAM_NTOP: the 62 px box, two lines; test 225)
    .space 8
scam_fit2:                          @ a name's 2nd line fitted
    .space 20
scam_pic:                           @ per box: its camera's picture set (halfwords)
    .space 16
scam_xy:                            @ per box: its camera's x | y << 16 set
    .space 32
scam_names:                         @ per box: its snapshot's name as the painter read it (20 bytes apart)
    .space 8 * 20
scam_fit:                           @ a name fitted (scam_name_set)
    .space 20
scam_inks:                          @ per camera picture: its digit's ink (camera.py box_cameras)
.include "scam_ink.inc"
scam_digs:                          @ per camera picture: its digit's colour, bit 24 its shadow shown
.include "scam_dig.inc"
scam_nm:                            @ 1: the normal view (the name under the camera), 0: Play View
    .space 4
scam_map:                           @ (box picture ID, its camera's picture ID)
.include "scam_map.inc"
.balign 4
scam_w:
    .space 8 * SC_SZ
