@ bpm_xl.s - HX Stomp XL: the tempo as white text at the top left of the main view (Stomp mode grid and the other modes
@ alike), from HXtra's src/m4/bpm.s (wisemandenny, GPL-3.0) without its dot and settings (user choices 2026-11-28: top
@ left, white, no dot; font L = 5 as HXtra's default). Addresses: port/BPM_XL_MAP.md. Included by box_grid.s.
@ Each main view paint sets the text (and shows it, marking it dirty) before the erase pass, then draws it after;
@ a write of Tempo Select / Global BPM / Preset BPM (settings store 0x28e25504, its three callers) asks for a repaint.

.equ BPM_GET,     0x28e25c71        @ GET_VALUE(id, out): the value at out + 4
.equ BPM_EXTRNL,  0x28d994cd        @ () -> the tempo screen's Extrnl flag
.equ BPM_STORE,   0x28e25505        @ the settings store's write (ID, value, how)
.equ BPM_REPAINT, 0x28dbb631        @ (list B, list A): the redraw request; the main view is on list B
.equ BPM_DRAW,    0x28e2ae39        @ text draw (ctx, ctx, widget)
.equ BPM_FONT,    3                 @ 28 Lite, under the preset number's 35 Bold (user, 2026-11-28; HXtra's default L is 5)
.equ BPM_X,       14                @ after the quarter note (user, 2026-12-02: the note before the tempo in every view)
.equ NOTE_TOP_N,  232               @ the note by the top left tempo (28 Lite): centred on its digits
.equ BPM_Y,       238               @ y counts up from the bottom; anchor 6: x at the left, y at the top
.equ PLAY_BPM_FONT, 1               @ Play View (user, 2026-12-02): the tempo in 21 Regular left of the chain row, after a
.equ PLAY_BPM_X,  286               @ (test 116 on: at the top right, on the top line, the badge gone: user, 2026-12-02)               @ quarter note (camera.py note(), the picture after the badges'), so that the preset's
.equ PLAY_BPM_Y,  238              @ number and name take the top left
.equ NOTE_ID,     CAM_BASE + 11 * 8 @ (11 badge colours x 8 digits)
.equ NOTE_X,      2
.equ NOTE_X_PLAY, 275               @ Play View: at the top right, before the tempo (user, 2026-12-02)
.equ NOTE_TOP,    234               @ Play View: 15 px, beside the tempo's digits on the top line

tc_bpm_init:
    push {r4, lr}
    adr.w r4, bpm_widget
    mov r0, r4
    add.w r1, r4, #0x30             @ its node
    ldr r3, =TEXT_INIT
    blx r3
    mov r0, r4
    adr.w r1, bpm_buf
    movs r2, #16
    ldr r3, =TEXT_BUF
    blx r3
    mov r0, r4
    movs r1, #BPM_FONT
    ldr r3, =TEXT_ALIGN             @ [+0x18]: the font
    blx r3
    mov r0, r4
    mvn r1, #0xff000000             @ white
    ldr r3, =TEXT_COLOUR
    blx r3
    mov r0, r4
    movs r1, #6
    ldr r3, =TEXT_FONT              @ [+0x20]: the anchor
    blx r3
    mov r0, r4
    movs r1, #BPM_X
    movs r2, #BPM_Y
    ldr r3, =TEXT_POS
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =TEXT_VIS
    blx r3
    adr.w r4, bpm_note              @ Play View's quarter note
    mov r0, r4
    add.w r1, r4, #0x24
    ldr r3, =IMG_INIT
    blx r3
    mov r0, r4
    movs r1, #6
    ldr r3, =IMG_ANCHOR
    blx r3
    mov r0, r4
    movs r1, #NOTE_X
    movs r2, #NOTE_TOP_N
    ldr r3, =IMG_POS
    blx r3
    mov r0, r4
    movw r1, #NOTE_ID
    ldr r3, =SET_IMAGE
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =IMG_VIS
    blx r3
    adr.w r0, bpm_ready
    movs r1, #1
    strb r1, [r0]
    pop {r4, pc}

@ Stomp (grid) mode without Play View (user, 2026-12-02, test 119): the tempo right of the chain row, in Play View's
@ 21 Regular, its right edge fixed (the note just before it), so that it sits on the right in both views; the top left
@ stays the other modes' (no chain row there)
.equ CH_BPM_RIGHT, 311              @ the tempo's right edge (316 in test 122: "200" ran slightly off the screen; the width
                                    @ the firmware gives seems to fall a few pixels short)
.equ CH_BPM_TOP,  160               @ its top: the digits centred on the chain row (CH_ROW_ONE 149)
.equ CH_NOTE_TOP, 156               @ the note's top, 4 px under the digits' as in Play View
.equ NOTE_GAP,    11                @ the note's x, this far left of the tempo's (Play View: 275 / 286)
tc_bpm_pre:                         @ (ctx): the text set and shown, then erased (under the widget lock, in the paint), as
    push {r4, r5, r6, r7, lr}       @ HXtra's; in the grid's place, moved after the erase when its width changed. (Test 119
    sub sp, #12                     @ erased before setting the text: repeated taps blacked the screen's top half, in every
    mov r5, r0                      @ view; user, 2026-12-02.) Erased with the new text at the old place, a right-aligned
    adr.w r4, bpm_widget            @ tempo's old digits are covered (2 <-> 3 digits)
    movs r6, #0                     @ the top left in every view (user, test 142: it moved about between the views): 1 Play
    bl tc_play                      @ View (21 Regular, on its top line), 0 the others (28 Lite)
    cmp r0, #0
    it ne
    movne r6, #1
    movs r7, #0                    @ r7 1: the place changed
    adr.w r0, bpm_play
    ldrb r1, [r0]
    cmp r1, r6
    beq 1f
    strb r6, [r0]
    movs r7, #1
    mov r0, r4
    movs r1, #BPM_FONT
    cmp r6, #0
    it ne
    movne r1, #PLAY_BPM_FONT
    ldr r3, =TEXT_ALIGN
    blx r3
    mov r0, r4
    movs r1, #BPM_X
    movs r2, #BPM_Y
    ldr r3, =TEXT_POS
    blx r3
    adr.w r0, bpm_note              @ the note with it
    movs r1, #NOTE_X
    movs r2, #NOTE_TOP_N
    cmp r6, #0
    it ne
    movne r2, #NOTE_TOP             @ (by the 21 Regular digits in Play View)
    ldr r3, =IMG_POS
    blx r3
1:  movs r0, #0                     @ (test 290: never; user: the tempo late to update, frozen up to 2.3 s after a hold or a
                                    @ firm tap; the whole screen is painted again meanwhile since test 282, so its erase
                                    @ is covered) (test 269) a hold under way (box_ear.s): the tempo left as it is, neither erased nor
    adr.w r1, bpm_skip              @ drawn (tc_bpm_post): its erase at each of the hold's repaints, clipped to the
    strb r0, [r1]                   @ repainted area, left FS4's notch at the held bar's height (tests 265..268)
    cbz r0, 4f
    adr.w r0, bpm_widget            @ (its marks dropped, as the stock unmark)
    ldr r3, [r0, #0x2c]
    bl tc_gunmark
    adr.w r0, bpm_note
    ldr r3, [r0, #0x20]
    bl tc_gunmark
    b 3f
4:  adr.w r0, bpm_note              @ the note: shown before the tempo, erased with it
    movs r1, #1
    ldr r3, =IMG_VIS
    blx r3
    mov r0, r5
    mov r1, r5
    adr.w r2, bpm_note
    bl tc_gerase_img
    bl bpm_format                   @ r0 its length
    mov r2, r0
    mov r0, r4
    adr.w r1, bpm_text
    ldr r3, =SET_TEXT
    blx r3
    mov r0, r4
    movs r1, #1                     @ showing marks it dirty every paint: redrawn whatever else repainted
    ldr r3, =TEXT_VIS
    blx r3
    mov r0, r5
    mov r1, r5
    mov r2, r4
    bl tc_gerase_text
    b 3f                            @ (no right-aligned place any more: tests 122..142 had it right of the chain row and at
    mov r0, sp                      @ Play View's top right) the grid's place and Play View's: right-aligned, from the text's width (Play View's
                                    @ fixed x 286 ran "200" off the screen: user, 2026-12-02, test 122)
    mov r1, r4
    ldr r3, =TEXT_WIDTH
    blx r3
    ldr r1, [sp]
    movw r0, #CH_BPM_RIGHT
    subs r1, r0, r1
    ldr r0, [r4, #8]                @ (its x at +8)
    cmp r0, r1
    it eq
    cmpeq r7, #0
    beq 3f
    str r1, [sp, #4]
    mov r0, r4
    movs r2, #CH_BPM_TOP
    cmp r6, #1
    it eq
    moveq r2, #PLAY_BPM_Y
    ldr r3, =TEXT_POS
    blx r3
    ldr r1, [sp, #4]
    subs r1, #NOTE_GAP
    adr.w r0, bpm_note
    movs r2, #CH_NOTE_TOP
    cmp r6, #1
    it eq
    moveq r2, #NOTE_TOP
    ldr r3, =IMG_POS
    blx r3
3:  add sp, #12
    pop {r4, r5, r6, r7, pc}

tc_bpm_post:                        @ (ctx): drawn, and Play View's note
    push {r4, lr}
    mov r4, r0
    adr.w r2, bpm_skip              @ (test 269) not during a hold
    ldrb r2, [r2]
    cbnz r2, 9f
    adr.w r2, bpm_widget
    mov r1, r0
    ldr r3, =BPM_DRAW
    blx r3
    mov r0, r4
    mov r1, r4
    adr.w r2, bpm_note
    ldr r3, =IMG_DRAW
    blx r3
9:  pop {r4, pc}

.thumb_func
.global tc_bpm_written
tc_bpm_written:                     @ in place of the settings store's write calls (ID, value, how): then a repaint for 14..16
    push {r4, lr}
    mov r4, r0
    ldr r3, =BPM_STORE
    blx r3
    push {r0, r1}
    subs r4, #14
    cmp r4, #2
    bhi 9f
    bl tc_bpm_repaint
9:  pop {r0, r1}
    pop {r4, pc}

tc_bpm_repaint:                     @ (): the main view repainted, once made: it is on list B, so (1, 0) as tc_extras asks
    adr.w r0, bpm_ready
    ldrb r0, [r0]
    cbz r0, 9f
    movs r0, #1
    movs r1, #0
    ldr r3, =BPM_REPAINT
    bx r3
9:  bx lr

bpm_get:                            @ r0 a setting ID -> r0 its value as stored (a float for a BPM), -1 if it has none
    push {r4, lr}
    sub sp, #8
    mov r1, sp
    ldr r3, =BPM_GET
    blx r3
    cmp r0, #0
    ldr r0, [sp, #4]
    it lt
    movlt r0, #-1
    add sp, #8
    pop {r4, pc}

bpm_format:                         @ () -> bpm_text the whole BPM (" X" while Extrnl), "--" with none; r0 its length
    push {r4-r7, lr}
    movs r0, #14                    @ Tempo Select: Global BPM when Global, else Preset BPM, as the stock code picks
    bl bpm_get
    cmp r0, #2
    ite eq
    moveq r0, #15
    movne r0, #16
    bl bpm_get
    adr.w r4, bpm_text
    mov r7, r4
    ubfx r2, r0, #23, #8
    subs r2, #127
    cmp r2, #9
    bhi 8f                          @ not 1..1023: no tempo
    ubfx r1, r0, #0, #23
    orr r1, r1, #0x800000
    movs r3, #10
    mul r1, r1, r3
    rsb.w r2, r2, #23
    subs r3, r2, #1
    movs r0, #1
    lsls r0, r3
    add r1, r0
    lsrs r1, r2                     @ the tempo in tenths, rounded
    adds r1, #5
    movs r3, #10
    udiv r1, r1, r3                 @ the whole BPM, below 1000
    movs r5, #100
    udiv r2, r1, r5
    mls r1, r2, r5, r1
    movs r5, #10
    udiv r3, r1, r5
    mls r1, r3, r5, r1
    cbz r2, 1f
    adds r2, #'0'
    strb r2, [r4], #1
    b 2f
1:  cbz r3, 3f
2:  adds r3, #'0'
    strb r3, [r4], #1
3:  adds r1, #'0'
    strb r1, [r4], #1
    ldr r3, =BPM_EXTRNL
    blx r3
    cbz r0, 9f
    movs r0, #' '
    strb r0, [r4], #1
    movs r0, #'X'
    strb r0, [r4], #1
    b 9f
8:  movs r0, #'-'
    strb r0, [r4], #1
    strb r0, [r4], #1
9:  movs r0, #0
    strb r0, [r4]
    subs r0, r4, r7
    pop {r4-r7, pc}

tc_bpm_dirty:                       @ () -> r0 1 if the tempo or its note is marked to be painted (box_extra.s, test 231)
    push {lr}
    adr.w r0, bpm_widget
    ldr r0, [r0, #0x2c]
    bl tc_node_dirty
    cbnz r0, 9f
    adr.w r0, bpm_note
    ldr r0, [r0, #0x20]
    bl tc_node_dirty
9:  pop {pc}

.ltorg
.balign 4
bpm_ready:
    .word 0
bpm_text:
    .space 16
bpm_buf:
    .space 16
bpm_widget:                         @ text widget 0x30, then its node 0x28
    .space 0x30 + 0x28
bpm_note:                           @ Play View's quarter note: image widget 0x24, then its node 0x28
    .space 0x24 + 0x28
bpm_play:                           @ the tempo's place as last set: 0 the top left, 1 Play View's
    .byte 0, 0, 0, 0
bpm_skip:                           @ (test 269) 1: this paint, a hold under way, the tempo left alone
    .byte 0, 0, 0, 0
