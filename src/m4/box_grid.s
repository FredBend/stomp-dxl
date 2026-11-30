@ box_grid.s - HX Stomp XL main view (0x2812b5e8), Stomp footswitch mode: the 6 footswitch boxes on a 4-column grid
@ (80 px pitch, 78 px wide box images), leaving column 3 for FS7 / FS8. Included by tap_combo.s (one module).
@ box_map.inc (written by port/build_tap.py): pairs of halfwords (stock image ID, narrow copy ID); box_map_n.inc: BOX_MAP_N.
.include "box_map_n.inc"
.ifndef LP_PROBE
.equ LP_PROBE, 0                    @ diagnostics off unless build_tap.py --probe
.endif

.equ VIEW,        0x2812b5e8
.equ BOX_IMG,     VIEW + 0x60       @ 6 image widgets, 0x24 apart: [+0xc] x, [+0x10] y
.equ BOX_IMG_END, VIEW + 0x138
.equ BOX_TEXT1,   VIEW + 0x228      @ text widgets, 0x30 apart: [+8] x, [+0xc] y
.equ BOX_TEXT2,   VIEW + 0x4a0
.equ BOX_TEXT3,   VIEW + 0x718
.equ SET_IMAGE,   0x28e2ade1        @ (image widget, image ID)
.equ IMG_POS,     0x28e2ae51        @ (image widget, x, y)
.equ TEXT_POS,    0x28e2af01        @ (text widget, x, y)
.equ LU_TAIL,     0x28e2adf1        @ what the label update calls last, which tc_layout is called in place of
.equ STOCK_IMG_X, 0x28e411a0        @ stock x tables, 6 words: box images, line 1 and 2 centres, the small text
.equ STOCK_TXT_X, 0x28e411b8
.equ STOCK_TX3_X, 0x28e41188
.equ STOCK_IMG_Y, 0x28e411d0
.equ PITCH, 80
.equ LEFT, 1                        @ column 0's box x
.equ BOX_W, 78                      @ a narrow box (build_tap.py BOX_W)
.equ STOCK_W, 102                   @ a stock Medium box
.equ HALF_W, BOX_W / 2
.equ BOX_HT,      62                @ a box picture's height in grid mode (build_tap.py BOX_H; stock 70)
.equ TEXT_ADJ,    (70 - BOX_HT) / 2 @ the stock fill places the lines for a 70 px box: this much higher to stay centred
.equ TOP_SHIFT,   23                @ grid mode: the top row's box 150 -> 127 (62 px high, 3 px gap), its texts with it
.equ BOTTOM_SHIFT, 12               @ the bottom row's 74 -> 62
.equ ROW_PITCH,   76 - TOP_SHIFT + BOTTOM_SHIFT
.equ PR_NUM_UP,   5                 @ grid: the small text (a Preset command box's number) this much higher (test 103)

tc_grid:                            @ -> r0 1 while the boxes take the grid: Stomp footswitch mode
    adr.w r0, tc_obj
    ldr r0, [r0]
    cbz r0, 1f
    ldrb.w r0, [r0, #0x4d]
    cmp r0, #0
    ite eq
    moveq r0, #1
    movne r0, #0
    bx lr
1:  bx lr

.thumb_func
.global tc_setimage
tc_setimage:                        @ setImage in the box code (widget, ID): a box widget in grid mode takes the narrow copy
    push {r0, r1, r2, lr}
    ldr r2, =BOX_IMG
    cmp r0, r2
    blo 9f
    ldr r2, =BOX_IMG_END
    cmp r0, r2
    bhs 9f
    ldr r1, [sp, #4]
    bl tc_snap58                    @ (snaps.s) a box of snapshot 5..8: its own picture, in every mode
    cbnz r0, 2f
    bl tc_grid
    cbz r0, 9f
    ldr r1, [sp, #4]
    adr.w r2, tc_box_map
    movs r3, #BOX_MAP_N
1:  ldrh r0, [r2], #4
    cmp r0, r1
    beq 2f
    subs r3, #1
    bne 1b
    b 9f
2:  ldrh r1, [r2, #-2]
    str r1, [sp, #4]
9:  pop {r0, r1, r2, lr}
    ldr r12, =SET_IMAGE
    bx r12

@ The stock layout 0x28dca3c8 (called on snapshot changes, among others) sets each box's and box text's x from the
@ 3-column tables, keeping its y; in grid mode that showed the 3-column x until tc_layout put the grid back, a visible
@ jump across banks (test 75). Its setPos calls come here: in grid mode, each keeps its place.
.thumb_func
.global tc_keep_img_pos
tc_keep_img_pos:                    @ (image widget, x, y)
    push {r0, r1, r2, lr}
    bl tc_grid
    cbz r0, 9f
    ldr r0, [sp]
    ldr r1, [r0, #0xc]
    ldr r2, [r0, #0x10]
    strd r1, r2, [sp, #4]
9:  pop {r0, r1, r2, lr}
    ldr r12, =IMG_POS
    bx r12

.thumb_func
.global tc_keep_text_pos
tc_keep_text_pos:                   @ (text widget, x, y)
    push {r0, r1, r2, lr}
    bl tc_grid
    cbz r0, 9f
    ldr r0, [sp]
    ldr r1, [r0, #8]
    ldr r2, [r0, #0xc]
    strd r1, r2, [sp, #4]
9:  pop {r0, r1, r2, lr}
    ldr r12, =TEXT_POS
    bx r12

.thumb_func
.global tc_wrap
tc_wrap:                            @ the box fill's and snapshot painter's line width (r3 their Long / Medium flag, as
    push {r1, r2, r3, lr}           @ stock: != 1 -> 0x75, 1 -> 0x62): 72 px for the grid's narrow boxes, stock else
    movs r0, #0x75
    cmp r3, #1
    it eq
    moveq r0, #0x62
    push {r0}
    bl tc_grid
    mov r1, r0
    pop {r0}
    cmp r1, #0
    it ne
    movne r0, #BOX_W                @ the whole box (72 cut "Crunch" to "Crunc": the breaker measures in font 1 and cuts
    pop {r1, r2, r3, pc}            @ a word with no break point where it no longer fits)

@ A box's first line, as the box fill (0x28dcbf68) and the snapshot painter (0x28dcbb8c) set it after the line splitter
@ 0x28dca4f0: a word wider than the narrow box was cut mid-word ("Dynami" Room, "Autofilt"). In grid mode its last letter
@ shown becomes a dot ("Dynam.", "Autofil."), on a copy: the name itself is the preset's (user's choice, 2026-11-29).
.equ LINE_SET_TEXT, 0x28e2adc9      @ (text widget, string, length)
.thumb_func
.global tc_line1_text
tc_line1_text:                      @ in place of those setText calls (widget, the name, the length of its first line)
    push {r0, r1, r2, r3, lr}
    bl tc_grid
    cbz r0, 8f
    ldr r1, [sp, #4]
    ldr r2, [sp, #8]
    cmp r2, #2
    blo 8f
    cmp r2, #18
    bhi 8f
    ldrb r3, [r1, r2]               @ the first line ends inside a word: it was cut
    cbz r3, 8f
    cmp r3, #0x20
    beq 8f
    subs r3, r2, #1
    ldrb r0, [r1, r3]
    cmp r0, #0x20
    beq 8f
    adr.w r0, tc_line1_buf
    movs r3, #0
1:  ldrb.w r12, [r1, r3]
    strb.w r12, [r0, r3]
    adds r3, #1
    cmp r3, r2
    blo 1b
    movs r12, #0
    strb.w r12, [r0, r2]
    subs r3, r2, #1
    movs r12, #'.'
    strb.w r12, [r0, r3]
    str r0, [sp, #4]
8:  pop {r0, r1, r2, r3, lr}
    ldr r12, =LINE_SET_TEXT
    bx r12

@ Grid mode: the preset number and name smaller (user, 2026-11-28), for a taller chain row and stock-height boxes:
@ number 28 Bold at the top, name 28 Lite under it; the other modes get the stock fonts and places back.
.equ NAME_Y, 203                    @ the name's top in grid mode (stock 197): under the number (206 touched it, test 71)
.equ PNUM_FONT, 4                   @ grid mode: number 35 Bold, name 41 Lite (user, 2026-11-28)
.equ PNUM, VIEW + 0xa70             @ the preset number (text widget): stock font 4 (35 Bold) at (160, 237)
.equ PNAME, VIEW + 0xacc            @ the preset name: stock font 5 (41 Lite) at (160, 197)
tc_titles:                          @ (grid in r0)
    push {r4, lr}
    mov r4, r0
    ldr r0, =PNUM
    cmp r4, #0
    ite ne
    movne r1, #PNUM_FONT
    moveq r1, #4
    ldr r3, =TEXT_ALIGN             @ [+0x18]: the font
    blx r3
    ldr r0, =PNUM
    movs r1, #160
    movs r2, #237
    cmp r4, #0
    it ne
    movne r2, #238
    ldr r3, =TEXT_POS
    blx r3
    bl tc_name_font                 @ (box_chain.s: 41 Lite, or 28 Lite for a long name, in every mode)
    ldr r0, =PNAME
    ldr r3, =TEXT_ALIGN
    blx r3
    movs r1, #197
    cmp r4, #0
    it ne
    blne tc_name_y
    mov r2, r1
    ldr r0, =PNAME
    movs r1, #160
    ldr r3, =TEXT_POS
    blx r3
    pop {r4, pc}

.thumb_func
.global tc_layout
tc_layout:                          @ the label update's last call: the boxes to the grid, or back to stock
    push {r4, r5, r6, r7, r8, r9, r10, lr}
    bl tc_grid
    mov r8, r0
    movs r4, #0
    cmp.w r8, #0
    bne 1f
7:  ldr r0, =BOX_IMG                @ not the grid (Preset, Snapshot, Looper modes): the stock layout 0x28dca3c8 places
    movs r2, #0x24                  @ the boxes and texts by mode, keeping each box's y: only the stock y back here (the
    mla r0, r2, r4, r0              @ grid had moved the rows), each box's x as it is
    ldr r1, [r0, #0xc]
    ldr r2, =STOCK_IMG_Y
    ldr.w r2, [r2, r4, lsl #2]
    ldr r3, =IMG_POS
    blx r3
    ldr r0, =BOX_TEXT3              @ and the small text's stock y (the Preset boxes' number keeps it): 0x46, + 76 on top
    movs r2, #0x30
    mla r0, r2, r4, r0
    ldr r1, [r0, #8]
    movs r2, #0x46
    cmp r4, #3
    it lo
    addlo r2, #76
    ldr r3, =TEXT_POS
    blx r3
    adds r4, #1
    cmp r4, #6
    blo 7b
    b 8f
1:  movs r0, #3                     @ r5 column, r6 row
    udiv r6, r4, r0
    mls r5, r6, r0, r4
    ldr r7, =STOCK_IMG_X
    ldr.w r7, [r7, r4, lsl #2]      @ r7 stock box x
    mov r1, r7
    cmp.w r8, #0
    beq 2f
    movs r1, #PITCH
    mul r1, r1, r5
    adds r1, #LEFT
2:  mov r9, r1                      @ r9 this box's x: the grid's, or stock
    ldr r0, =BOX_IMG
    movs r2, #0x24
    mla r0, r2, r4, r0
    ldr r2, =STOCK_IMG_Y
    ldr.w r2, [r2, r4, lsl #2]
    cmp.w r8, #0                    @ grid mode: the row lower, for the chain row (box_chain.s)
    beq 5f
    push {r0, r2}
    mov r0, r4
    bl tc_row_shift
    mov r1, r0
    pop {r0, r2}
    subs r2, r2, r1
5:  mov r1, r9
    ldr r3, =IMG_POS
    blx r3
    ldr r0, =BOX_TEXT1              @ the three texts move with the box
    ldr r1, =STOCK_TXT_X
    bl 3f
    ldr r0, =BOX_TEXT2
    ldr r1, =STOCK_TXT_X
    bl 3f
    ldr r0, =BOX_TEXT3
    ldr r1, =STOCK_TX3_X
    bl 3f
    ldr r0, =BOX_TEXT3              @ the small text: only the constructor places it, so its y here: 0x46 + 76 on the top
    movs r2, #0x30                  @ row, as stock, less the row's shift in grid mode
    mla r0, r2, r4, r0
    ldr r1, [r0, #8]
    movs r2, #0x46
    cmp r6, #0
    it eq
    addeq r2, #76
    cmp.w r8, #0
    beq 6f
    push {r0, r1, r2}
    mov r0, r4
    bl tc_row_shift
    mov r3, r0
    pop {r0, r1, r2}
    subs r2, r2, r3
    add.w r1, r9, #HALF_W           @ grid: centred in its box (the stock table's x, scaled, left the Preset command box's
    adds r2, #PR_NUM_UP             @ number off the box: tests 102, 103), and higher, clear of the name's first line
6:  ldr r3, =TEXT_POS
    blx r3
    adds r4, #1
    cmp r4, #6
    blo 1b
8:  mov r0, r8                      @ the preset number and name (tc_titles)
    bl tc_titles
    bl tc_extras                    @ FS7 / FS8 in column 3 (box_extra.s)
    pop {r4, r5, r6, r7, r8, r9, r10, lr}
    ldr r12, =LU_TAIL
    bx r12
3:  movs r2, #0x30                  @ (texts r0, stock x table r1): text r4 at its y, and at x its stock place, or in grid
    mla r0, r2, r4, r0              @ mode its offset in the box scaled to the narrow box
    ldr.w r1, [r1, r4, lsl #2]
    cmp.w r8, #0
    beq 4f
    subs r1, r1, r7
    movs r2, #BOX_W
    mul r1, r1, r2
    movs r2, #STOCK_W
    sdiv r1, r1, r2
    adds r1, r9
    it lt
    movlt r1, #0                    @ never left of the screen
4:  ldr r2, [r0, #0xc]
    ldr r3, =TEXT_POS
    bx r3

.ltorg
.balign 4
tc_obj:                             @ the footswitch object, as tc_apply last saw it
    .word 0
tc_line1_buf:                       @ a box's first line, its cut word ending with a dot (tc_line1_text)
    .space 20
tc_box_map:
.include "box_map.inc"
.balign 4

.include "box_extra.s"
.include "box_chain.s"
.include "box_badge.s"
.include "bpm_xl.s"
