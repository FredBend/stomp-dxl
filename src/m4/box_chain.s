@ box_chain.s - the signal chain on the main view (Stomp mode): the Edit view's eight block pictures, copied into a row of
@ our own image widgets between the preset name and the boxes. To make room the boxes are 58 px high in grid mode
@ (build_tap.py crops their pictures) and both rows move down: the top row 28 px, the bottom row 14. Included by
@ box_grid.s.

.equ EDIT_B,      0x281285f0        @ the Edit view's top half (list B): its block pictures, 8 image widgets 0x24 apart
.equ EDIT_SLOTS,  EDIT_B + 0x4a4    @ [+0] image, [+0xc] x (centre), [+0x1d] visible
.equ C_SZ, 0x24 + 0x28              @ a chain icon: image widget, then its node
.equ EDIT_LAYOUT, 0x28dc4731        @ (view): the Edit view's block row placed (Stomp 0x28dc1634)
.equ EDIT_PICS,   0x28dc49ed        @ (view): and its pictures set from the block model (Stomp 0x28dc18f0)

.equ PR_LINE1_RET, 0x28dcb8da + 5   @ the Preset command box's setPos calls (box code 0x28dcb74e..), their return addresses:
.equ PR_LINE2_RET, 0x28dcb8ee + 5   @ name line 1 (+0x31), line 2 (+0x1b)

.thumb_func
.global tc_pr_line2_fit
tc_pr_line2_fit:                    @ in place of a Preset command box's second name line fit (0x28dcb89c: name, out, font,
    push {r0, r1, r2, r3, lr}       @ width, [sp] length): the stock box's width, so "STOMP DXL" ran over the narrow box
    bl tc_grid                      @ (test 104). In grid mode the narrow box's, less a margin
    cbz r0, 1f
    movs r0, #BOX_W - 6
    str r0, [sp, #12]
1:  pop {r0, r1, r2, r3, lr}
    ldr r12, =NAME_FIT
    bx r12

tc_row_shift:                       @ r0 box 0..5 -> r0 how far down its row moves in grid mode: 0 with the chain row Off
    push {r0, lr}                   @ (the boxes at the stock height and places, tc_tall); r1-r3 kept
    bl tc_tall
    cmp r0, #0
    pop {r0, lr}
    bne 1f
    cmp r0, #3
    ite lo
    movlo r0, #TOP_SHIFT
    movhs r0, #BOTTOM_SHIFT
    bx lr
1:  cmp r0, #3                      @ (up: the taller boxes, under the name)
    ite lo
    mvnlo r0, #-TALL_TOP_SHIFT - 1
    mvnhs r0, #-TALL_BOTTOM_SHIFT - 1
    bx lr

.thumb_func
.global tc_textpos
tc_textpos:                         @ setPos in the box code (text widget, x, y): a box text in grid mode goes down with its row
    push {r0, r1, r2, lr}
    bl tc_grid
    cmp r0, #0
    beq 9f
    ldr r0, [sp]
    ldr r1, =PNAME                  @ the preset name (the name update 0x28dcac00 puts it at 197): the smaller name's place
    cmp r0, r1
    bne 2f
    bl tc_name_y                    @ centred: the "edited" marker goes beside the number (tc_dirty_pos), not after it
    bl tc_name_x                    @ (after the number in Play View)
    strd r0, r1, [sp, #4]
    b 9f
2:  ldr r1, =BOX_TEXT1
    subs r1, r0, r1
    movs r3, #1
    cmp r1, #0x30 * 6
    blo 1f
    ldr r1, =BOX_TEXT2
    subs r1, r0, r1
    movs r3, #2
    cmp r1, #0x30 * 6
    blo 1f
    ldr r1, =BOX_TEXT3
    subs r1, r0, r1
    movs r3, #3
    cmp r1, #0x30 * 6
    bhs 9f
1:  movs r0, #0x30                  @ (test 100 also centred lines 1-2 here: wrong for the Preset command box's number,
    udiv r0, r1, r0                 @ undone) the box
    mov r3, r0                      @ r3: the box (tc_row_shift keeps r1..r3)
    bl tc_row_shift
    push {r0}                       @ the tall boxes (chain row Off): with their row, centred in the 80 px box
    bl tc_tall
    mov r1, r0
    pop {r0}
    cbz r1, 5f
    adds r0, #(BOX_HT_TALL - 70) / 2
    b 6f
5:  subs r0, #TEXT_ADJ              @ lower with the box, less half the height it lost: centred in it
    ldr r2, [sp, #12]               @ the caller: a Preset command box stacks its number and two name lines for a 70 px box
    ldr r1, =PR_LINE1_RET           @ (0x46, 0x31, 0x1b): in our 62 px box the second line fell off its foot (user,
    cmp r2, r1                      @ 2026-11-30, "015 / Keep- / Clean"): the lines closer, 18 px apart under the number
    it eq
    subeq r0, r0, #1                @ (test 104: line 2 touched line 1, with room under it: line 1 up 1, line 2 up 4)
    ldr r1, =PR_LINE2_RET
    cmp r2, r1
    it eq
    subeq r0, r0, #4
6:  push {r0}                       @ a name line over a virtual footswitch's bar: up by its lift (box_ear.s, test 170)
    ldr r0, [sp, #4]
    bl tc_text_lift
    pop {r1}
    subs r0, r1, r0
    ldr r1, [sp, #8]
    subs r1, r1, r0
    str r1, [sp, #8]
9:  pop {r0, r1, r2, lr}                @ (its number, the small text, is placed by tc_layout, box_grid.s)
    ldr r12, =TEXT_POS
    bx r12
.ltorg                              @ (tc_textpos's constants, within its loads' reach)

@ The chain row, as the HX Stomp's own Home screen draws its signal flow (user, 2026-11-28): 13 px block thumbs
@ (Block_*Thumb, thumb_map.inc), a round input and output (Block_InputOutputThumb), a grey line along each path under
@ the blocks, and on a split a second row 14 px lower with the split and merge brackets (Path_SplitThumb,
@ Path_MixerThumb) between the rows. Everything follows the Edit view's top half, laid out and pictured as its own
@ handler does (layout 0x28dc4730): its slots' x (squeezed to 5/8 about the middle), their row (y 0xa5 no split,
@ 0xb5 path A, 0x95 path B), its split (+0x290) and merge (+0x2b4) brackets.
.equ CH_ROW_ONE,  149               @ the row with no split (17 px thumbs; the boxes from 127 down, the name above 168)
.equ CH_ROW_A,    158               @ a split's paths, 18 px apart
.equ CH_ROW_B,    140
.equ CH_BAND_TOP,    CH_ROW_A + 9       @ the band ch_wipe blacks: over a split's top thumbs (17 px), y counting up
.equ CH_BAND_BOTTOM, 127 + 1            @ down to just over the boxes' top row (127)
.equ CH_MID,      149             @ the brackets' centre, between the rows
.equ CH_IN_EX,    10                @ the Edit view's input and output x
.equ CH_OUT_EX,   310
.equ EDIT_Y_ONE,  0xa5              @ the Edit view's slot y: no split, path A, path B
.equ EDIT_Y_B,    0x95
.equ EDIT_SPLIT,  EDIT_B + 0x290    @ its split bracket, shown on a split at x 0x18 + 0x22 * the split's column (layout)
.equ EDIT_MERGE,  EDIT_B + 0x2b4    @ its merge bracket, shown when the paths merge
.equ EDIT_OUTB,   EDIT_B + 0x370    @ path B's own output, shown when they do not
.equ TEXT_WIDTH,  0x28e2adf9       @ (&out, text widget): [out] its text's width (the name update's own call)
.equ PNUM_Y,      238               @ the number's y in grid mode (tc_titles)
.equ CH_RECT_INIT,   0x28e2aea1     @ (rect widget, node)
.equ CH_RECT_POS,    0x28e2aeb9     @ (rect, x, y)
.equ CH_RECT_SIZE,   0x28e2aed1     @ (rect, w, h)
.equ CH_RECT_COLOUR, 0x28e2ad91     @ (rect, 0xRRGGBB)
.equ CH_RECT_VIS,    0x28e2afc1     @ (rect, visible)
.equ CH_RECT_ANCHOR, 0x28e2afd1     @ (rect, anchor)
.equ CH_RECT_ERASE,  0x28e2ad99     @ (ctx, ctx, rect)
.equ CH_RECT_DRAW,   0x28e2ae11
.equ CH_IMGS, 13                    @ image widgets: 8 thumbs, then in, out, out B, split, merge
.equ CH_IN, 8
.equ CH_OUT, 9
.equ CH_OUTB, 10
.equ CH_SPL, 11
.equ CH_MRG, 12
.equ R_SZ, 0x1c + 0x28              @ a line: rect widget, then its node

.thumb_func
.global tc_dirty_pos
tc_dirty_pos:                       @ in place of the name update's setPos of the "edited" marker (0x28dca09c, image
ch_dirty_pos:                       @ (local alias, for tc_fit's call)
    push {r0, r1, r2, lr}           @ widget VIEW + 0xb90, after the name, at its y 197). In grid mode a long name would
    bl tc_grid                      @ put it under the snapshot badge: beside the preset number instead, 6 px after it
    cbz r0, 9f
    sub sp, #8
    mov r0, sp
    ldr r1, =PNUM
    ldr r3, =TEXT_WIDTH
    blx r3
    ldr r0, [sp]
    add sp, #8
    add.w r0, r0, r0, lsr #31
    asrs r0, r0, #1
    push {r0, r1}
    bl tc_play                      @ (the number at the top right in Play View: the marker 3 px before it)
    pop {r1, r2}
    cmp r0, #0
    ite ne
    rsbne r0, r1, #PLAY_NUM_X - 3 - PLAY_MARK_W
    addeq r0, r1, #160 + 6
    movs r1, #PNUM_Y
    strd r0, r1, [sp, #4]
9:  pop {r0, r1, r2, lr}
    ldr r12, =IMG_POS
    bx r12

.equ MARKER,      VIEW + 0xb90      @ the "edited" marker, an image widget (node at +0x20)
.equ NAME_FIT,    0x28d99535        @ (name, out, font, width, [sp] length): the name cut to fit width in font
.equ NAME_FONT,   5                 @ the name's font in grid mode (tc_titles): 41 Lite (35 Bold broke the name: test 69)
.equ NAME_SMALL,  3                 @ 28 Lite, for a name 41 Lite cannot show whole
.equ STRLEN,      0x28dadc75        @ (string) -> its length (the snapshot painter's call after the fit)
.equ NAME_WIDTH,  316               @ centred, the "edited" marker beside the number: nearly the whole screen
.thumb_func
.global tc_fit
tc_fit:                             @ in place of the two name updates' calls of NAME_FIT (0x28dcac5e, 0x28dca03c): the stock
    push {r4, r5, r6, r7, r8, lr}   @ fits the name in font 5 (41 Lite) to 320 px less the marker. Now, in every mode, 41 Lite
    sub sp, #8                      @ when all of it fits, else 28 Lite (NAME_SMALL), whole (user, 2026-11-28: the longest
    mov r4, r0                      @ names lost 2 characters); in grid mode to nearly the whole screen (NAME_WIDTH). A long
    mov r5, r1                      @ name fitted in 28 Lite in Stomp mode ran off both edges in Preset mode in 41 Lite (2026-11-29)
    ldr r6, [sp, #32]               @ the caller's length argument
    mov r8, r3                      @ the stock width
    bl tc_play                      @ Play View: the preset's name small (21 Regular) on the top line, after the number
    cbz r0, 7f
    str r6, [sp]
    mov r0, r4
    mov r1, r5
    movs r2, #PLAY_FONT
    movs r3, #PLAY_NAME_W
    ldr r12, =NAME_FIT
    blx r12
    mov r7, r0
    movs r1, #PLAY_FONT
    b 4f
7:  bl tc_grid
    cmp r0, #0
    it ne
    movwne r8, #NAME_WIDTH
    str r6, [sp]
    mov r0, r4
    mov r1, r5
    movs r2, #NAME_FONT
    mov r3, r8
    ldr r12, =NAME_FIT
    blx r12
    mov r7, r0
    mov r0, r5
    ldr r3, =STRLEN
    blx r3
    str r0, [sp, #4]
    mov r0, r4
    ldr r3, =STRLEN
    blx r3
    ldr r2, [sp, #4]
    movs r1, #NAME_FONT
    cmp r2, r0
    bhs 2f                          @ all of it fits
    str r6, [sp]
    mov r0, r4
    mov r1, r5
    movs r2, #NAME_SMALL
    mov r3, r8
    ldr r12, =NAME_FIT
    blx r12
    mov r7, r0
    movs r1, #NAME_SMALL
2:  adr.w r0, tc_name_font_now      @ the 41 / 28 Lite choice, for the views without Play View
    strb r1, [r0]
4:  bl ch_name_font                 @ Only what changes is set (outside the widget lock: test 105, 106)
    bl tc_grid                      @ in grid mode its place with it: the update's own setPos came later, and between the two
    cbz r0, 3f                      @ a paint showed the new font at the old height (user, 2026-11-29: long <-> short names)
    bl tc_name_y
    mov r2, r1
    bl tc_name_x
    mov r1, r0
    ldr r0, =PNAME
    ldr r3, [r0, #0xc]              @ (its x, y at +8, +0xc)
    cmp r3, r2
    bne 5f
    ldr r3, [r0, #8]
    cmp r3, r1
    beq 6f
5:  ldr r3, =TEXT_POS
    blx r3
6:  ldr r0, =MARKER                 @ and the "edited" marker beside the number now: the preset load's name update
    ldr r1, [r0, #0x10]             @ (0x28dcac00) shows or hides it without placing it, so it kept the stock place after a
    cmp r1, #PNUM_Y                 @ short name (once: then it stays beside the number, at y PNUM_Y)
    beq 3f
    movs r1, #0
    movs r2, #0
    bl ch_dirty_pos
3:  mov r0, r7
    add sp, #8
    pop {r4, r5, r6, r7, r8, pc}

tc_name_twice:                      @ (paint's start, under the lock) a name drawn by the last paint is drawn once more: on the
    push {r4, lr}                   @ installed firmware, never in RAM, a preset change drew the new name clipped to the old
    bl tc_grid                      @ one's place, its end missing ("NAM NGL+MSA PH" after "FURIES JCM", "DEMO STOMP D" with
    cbz r0, 9f                      @ half its "XL") until a footswitch drew it again (user, 2026-11-30, tests 105, 106)
    ldr r0, =PNAME
    ldr r0, [r0, #0x2c]             @ its node: +0x24 dirty
    cbz r0, 9f
    adr.w r1, tc_name_font_now + 1  @ (the byte after the font: "draw it again")
    ldrb r2, [r1]
    cbz r2, 1f
    movs r2, #0
    strb r2, [r1]
    movs r2, #1
    strb r2, [r0, #0x24]
    ldr r0, =PNUM                   @ the number with it (Play View: they share the top line; test 115's number lost
    ldr r0, [r0, #0x2c]             @ its foot at a RAM run's start)
    cbz r0, 9f
    strb r2, [r0, #0x24]
    b 9f
1:  ldrb r2, [r0, #0x24]            @ drawn in this paint: once more in the next
    strb r2, [r1]
9:  pop {r4, pc}

tc_play:                            @ -> r0 1 in grid mode with Play View on (r0..r3, r12 used): Extra Features > Stomp
    push {lr}                       @ View (tc_view_read): Play, always; Classic, never; Both, as the VIEW button turns it
    bl tc_grid                      @ on and off from the Home view (user, 2026-12-02), a RAM flag (user, 2026-12-03: the
    cbz r0, 9f                      @ choice, Both the default)
    adr.w r0, tc_play_on
    ldrb r1, [r0, #2]               @ (the setting kept)
    cmp r1, #1
    beq 8f
    cmp r1, #2
    beq 7f
    ldrb r0, [r0]
    b 9f
8:  movs r0, #1
    b 9f
7:  movs r0, #0
9:  pop {pc}

.equ SET_VIEW, 0xf4                 @ Extra Features > Stomp View (menu_xl.py): 0 Both, 1 Play, 2 Classic
tc_view_read:                       @ (): the Stomp View setting kept (tc_play_on + 2), from tc_extras before the widget lock;
    push {lr}                       @ r0-r3 used. No menu, or out of range: Both
    sub sp, #12
    movs r0, #SET_VIEW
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
    adr.w r0, tc_play_on
    strb r1, [r0, #2]
    pop {pc}

.equ BOX_FONT,      1                @ the boxes' name lines: 21 Regular (the stock's)
.equ BOX_FONT_PLAY, 2                @ in Play View 28 Bold (test 196, user 2026-12-04: read from where you stand, short
                                     @ labels of 5-6 letters; the line breaker still measures in 21 Regular)
tc_box_font:                        @ (): under the widget lock (tc_extras), each box's name lines (FS1-FS6's lines 1-2, the
    push {r4, r5, r6, r7, lr}       @ extra boxes') set to Play View's font, or the stock one, when that changes; a box that
    bl tc_play                      @ calls a snapshot keeps the stock one (test 197, user 2026-12-04: a snapshot's name
    mov r7, r0                      @ tells a whole sound, it may be longer)
    movs r4, #0
1:  movs r5, #BOX_FONT
    cbz r7, 2f
    mov r0, r4
    bl tc_ear_snap                  @ (box_ear.s)
    cbnz r0, 2f
    mov r0, r4                      @ and a name that fits it: one line, 5 characters at most (test 202)
    bl tc_box_short
    cmp r0, #0
    it ne
    movne r5, #BOX_FONT_PLAY
2:  adr.w r0, tc_box_fonts          @ (the font box k has, 0 before the first set)
    ldrb r1, [r0, r4]
    cmp r1, r5
    beq 5f
    strb r5, [r0, r4]
    cmp r4, #6
    bhs 3f
    ldr r0, =BOX_TEXT1
    movs r1, #0x30
    mla r6, r1, r4, r0
    movw r0, #BOX_TEXT2 - BOX_TEXT1
    b 4f
3:  subs r0, r4, #6
    bl tc_ebase                     @ (box_extra.s)
    add.w r6, r0, #E_T1
    movs r0, #E_T2 - E_T1
4:  push {r0}
    mov r0, r6
    mov r1, r5
    ldr r3, =TEXT_ALIGN             @ [+0x18]: the font
    blx r3
    pop {r0}
    add r0, r6
    mov r1, r5
    ldr r3, =TEXT_ALIGN
    blx r3
5:  adds r4, #1
    cmp r4, #8
    blo 1b
    pop {r4, r5, r6, r7, pc}

.thumb_func
.global tc_label_blk
tc_label_blk:                       @ in place of the label update's "own label?" for a block's box (bl 0x28de01a8 at
label_blk:                          @ 0x28dcc68e; box_extra.s's FS7 / FS8 fill too): in the grid's normal view no own label,
.if LBL_PROBE
    push {r0, r1, r4, lr}           @ (diagnostic: what it sees, lbl_probe: grid, Play View, own label, calls)
    ldr r3, =HAS_LABEL
    blx r3
    adr.w r4, lbl_probe
    strb r0, [r4, #2]
    bl tc_grid
    strb r0, [r4]
    bl tc_play
    strb r0, [r4, #1]
    ldrb r0, [r4, #3]
    adds r0, #1
    strb r0, [r4, #3]
    pop {r0, r1, r4, lr}
.endif
    push {r0, r1, lr}               @ so the box shows its model's name; Play View its label (test 200, user 2026-12-04:
    bl tc_grid                      @ normal view the full names, Play View the short ones); else stock
    cbz r0, 8f
    bl tc_play
    cbnz r0, 8f
    pop {r0, r1}
    movs r0, #0
    pop {pc}
8:  pop {r0, r1, lr}
    ldr r12, =HAS_LABEL
    bx r12

.thumb_func
.global tc_model_name
tc_model_name:                      @ in place of the label update's model name for a block's box with no own label (bl
    push {r2, r3, r4, lr}           @ 0x28ddcee0 at 0x28dcc6b6: (models, index, buffer, 16)): the model's name, as stock;
    ldr r12, =MODEL_NAME            @ then in the grid's Play View the user's code for that name (mn_code)
    blx r12
    ldr r0, [sp]
    bl mn_code
    pop {r2, r3, r4, pc}

.thumb_func
.global tc_node_name
tc_node_name:                       @ in place of the label update's copy of the node's own name (bl STRCPY at 0x28dcc682:
    push {r0, r1, r4, lr}           @ (buffer, node + 0x24)): a block whose model the list does not find, the case on the
    ldr r3, =STRCPY                 @ device (test 206: tc_model_name never called), or a command with no label. Copied as
    blx r3                          @ stock; for a block (node, sl, type 1) then the user's code in Play View
    ldrb r0, [sl, #9]
    cmp r0, #1
    bne 9f
    ldr r0, [sp]
    bl mn_code
9:  pop {r0, r1, r4, pc}

mn_code:                            @ (a box's name buffer, 16 bytes) in the grid's Play View: the user's code for that name
    push {r4, r5, r6, lr}           @ over it (model_codes.inc: a code or, left empty, the category's: test 206), if any
    mov r5, r0
    bl tc_play
.if LBL_PROBE
    mov r4, r0                      @ (diagnostic, test 206: lbl_probe + 20 calls, + 21 Play View, + 22 found, + 24 the
    adr.w r1, lbl_probe             @ name's first 7 characters)
    strb r4, [r1, #21]
    ldrb r2, [r1, #20]
    adds r2, #1
    strb r2, [r1, #20]
    mov r0, r5
    bl tc_model_code
    adr.w r1, lbl_probe
    cmp r0, #0
    it ne
    movne r0, #1
    strb r0, [r1, #22]
    movs r2, #0
5:  ldrb r3, [r5, r2]
    adds r2, #24
    strb r3, [r1, r2]
    subs r2, #24
    cbz r3, 6f
    adds r2, #1
    cmp r2, #7
    blo 5b
    movs r3, #0
    adds r2, #24
    strb r3, [r1, r2]
6:  mov r0, r4
.endif
    cbz r0, 9f
    mov r0, r5
    bl tc_model_code
    cbz r0, 9f
    movs r1, #0                     @ the buffer cleared first (16 bytes): the name's end left after the code's 0 ("CH\0rus")
    movs r2, #16                    @ made the line breaker see a cut word ("CH.") and two lines (the small font: test 207)
1:  subs r2, #1
    strb r1, [r5, r2]
    bne 1b
    mov r1, r0
    mov r0, r5
    ldr r3, =STRCPY
    blx r3
9:  pop {r4, r5, r6, pc}

tc_model_code:                      @ (a model's name) -> r0 the user's code for it (tc_mcodes: the name's FNV-1a 32 hash,
    ldr r2, =0x811c9dc5             @ 8 characters), 0 for none; r1-r3, r12 used. The hash: 15 characters at most, as
    ldr r3, =0x01000193             @ the label update's 16-byte buffer holds (build_tap.py name_hash)
    add.w r1, r0, #15
2:  cmp r0, r1
    beq 3f
    ldrb.w r12, [r0], #1
    cmp.w r12, #0
    beq 3f
    eor.w r2, r2, r12
    mul r2, r2, r3
    b 2b
3:  ldr r1, =tc_mcodes - 7f - 4     @ (the table ends the module, tap_combo.s: out of adr's reach, so pc-relative by a
7:  add r1, pc                      @ literal; pc here = 7f + 4)
    ldr r3, =MCODES_N               @ (defined by the table, after: a literal)
    cbz r3, 9f
1:  ldr r0, [r1], #12
    cmp r0, r2
    beq 8f
    subs r3, #1
    bne 1b
9:  movs r0, #0
    bx lr
8:  sub.w r0, r1, #8
    bx lr

tc_name_font:                       @ -> r1 the name's font in grid mode (41 Lite, or 28 Lite for a long name; 21 Regular in
    push {r0, r2, r3, lr}           @ Play View); r0, r2, r3 kept
    bl tc_play
    cbnz r0, 1f
    adr.w r1, tc_name_font_now
    ldrb r1, [r1]
    pop {r0, r2, r3, pc}
1:  movs r1, #PLAY_FONT
    pop {r0, r2, r3, pc}

tc_name_y:                          @ -> r1 the name's top in grid mode: a 28 Lite name centred where a 41 Lite one sits; the
    push {lr}                       @ top line in Play View
    bl tc_name_font
    cmp r1, #PLAY_FONT
    beq 1f
    cmp r1, #NAME_SMALL
    ite eq
    moveq r1, #NAME_Y - (41 - 28) / 2
    movne r1, #NAME_Y
    pop {pc}
1:  movs r1, #PNUM_Y
    pop {pc}

tc_name_x:                          @ -> r0 the name's centre: 160, or after the number in Play View; r1..r3 kept
    push {r1, r2, r3, lr}
    bl tc_play
    cmp r0, #0
    ite ne
    movne r0, #PLAY_NAME_X
    moveq r0, #160
    pop {r1, r2, r3, pc}

ch_name_font:                       @ (r1 the font) the name set to it, only if it is not already
    push {r4, lr}
    adr.w r2, tc_name_font_now + 2
    ldrb r3, [r2]
    cmp r3, r1
    beq 9f
    strb r1, [r2]
    ldr r0, =PNAME
    ldr r3, =TEXT_ALIGN             @ [+0x18]: the font
    blx r3
9:  pop {r4, pc}

tc_cbase:                           @ r0 k -> r0 chain image widget k
    movs r1, #C_SZ
    adr.w r2, tc_chain
    mla r0, r0, r1, r2
    bx lr

tc_rbase:                           @ r0 0 (path A) / 1 (path B) -> r0 its line
    movs r1, #R_SZ
    adr.w r2, tc_lines
    mla r0, r0, r1, r2
    bx lr

tc_chain_init:
    push {r4, r5, lr}
    movs r5, #0
1:  mov r0, r5
    bl tc_cbase
    mov r4, r0
    add.w r1, r4, #0x24
    ldr r3, =IMG_INIT
    blx r3
    mov r0, r4
    movs r1, #4                     @ centred
    ldr r3, =IMG_ANCHOR
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =IMG_VIS
    blx r3
    adds r5, #1
    cmp r5, #CH_IMGS
    blo 1b
    movs r0, #CH_IN                 @ the fixed pictures
    movw r1, #CH_IO_ID
    bl ch_setimage
    movs r0, #CH_OUT
    movw r1, #CH_IO_ID
    bl ch_setimage
    movs r0, #CH_OUTB
    movw r1, #CH_IO_ID
    bl ch_setimage
    movs r0, #CH_SPL
    movw r1, #CH_SPLIT_ID
    bl ch_setimage
    movs r0, #CH_MRG
    movw r1, #CH_MERGE_ID
    bl ch_setimage
    movs r5, #0
2:  mov r0, r5
    bl tc_rbase
    mov r4, r0
    add.w r1, r4, #0x1c
    ldr r3, =CH_RECT_INIT
    blx r3
    mov r0, r4
    movs r1, #3                     @ x at its left end, y its middle
    ldr r3, =CH_RECT_ANCHOR
    blx r3
    mov r0, r4
    ldr r1, =CH_LINE_RGB
    ldr r3, =CH_RECT_COLOUR
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =CH_RECT_VIS
    blx r3
    adds r5, #1
    cmp r5, #2
    blo 2b
    adr.w r4, ch_wipe               @ the chain band's black rect: (0, CH_BAND_TOP) its top left, the whole width, down to
    mov r0, r4                      @ just over the boxes
    add.w r1, r4, #0x1c
    ldr r3, =CH_RECT_INIT
    blx r3
    mov r0, r4
    movs r1, #6
    ldr r3, =CH_RECT_ANCHOR
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =CH_RECT_COLOUR
    blx r3
    mov r0, r4
    movs r1, #0
    movs r2, #CH_BAND_TOP
    ldr r3, =CH_RECT_POS
    blx r3
    mov r0, r4
    mov.w r1, #320
    movs r2, #CH_BAND_TOP - CH_BAND_BOTTOM
    ldr r3, =CH_RECT_SIZE
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =CH_RECT_VIS
    blx r3
    pop {r4, r5, pc}

ch_setimage:                        @ (k, image ID): the stock setter, ours are not box widgets
    push {r4, lr}
    mov r4, r1
    bl tc_cbase
    mov r1, r4
    ldr r3, =SET_IMAGE
    blx r3
    pop {r4, pc}

ch_x:                               @ r0 an Edit view x -> r0 the row's: 160 + (x - 160) * 5 / 8
    subs r0, #160
    add.w r0, r0, r0, lsl #2
    asrs r0, r0, #3
    adds r0, #160
    bx lr

ch_place:                           @ (k, x, y, shown): image widget k there, shown or hidden
    push {r4, r5, r6, r7, lr}
    mov r5, r1
    mov r6, r2
    mov r7, r3
    bl tc_cbase
    mov r4, r0
    cbz r7, 1f
    mov r1, r5
    mov r2, r6
    ldr r3, =IMG_POS
    blx r3
1:  mov r0, r4
    mov r1, r7
    ldr r3, =IMG_VIS
    blx r3
    pop {r4, r5, r6, r7, pc}

ch_line:                            @ (path, x0, x1, y): its line from x0 to x1 at y, or hidden when x1 <= x0
    push {r4, r5, r6, r7, lr}
    mov r5, r1
    mov r6, r2
    mov r7, r3
    bl tc_rbase
    mov r4, r0
    cmp r6, r5
    ble 1f
    mov r1, r5
    mov r2, r7
    ldr r3, =CH_RECT_POS
    blx r3
    mov r0, r4
    subs r1, r6, r5
    movs r2, #2
    ldr r3, =CH_RECT_SIZE
    blx r3
    movs r1, #1
    b 2f
1:  movs r1, #0
2:  mov r0, r4
    ldr r3, =CH_RECT_VIS
    blx r3
    pop {r4, r5, r6, r7, pc}

tc_chain_update:                    @ (grid in r0): the row follows the Edit view, or hides
    push {r4, r5, r6, r7, r8, r9, r10, r11, lr}
    mov r7, r0
    cbz r7, 4f                      @ the Edit view updates its pictures only while shown: have it do so now, as its
    ldr r0, =EDIT_B                 @ own handler does, layout then pictures (0x28dc5380, 0x28dc5b50)
    ldr r3, =EDIT_LAYOUT
    blx r3
    ldr r0, =EDIT_B
    ldr r3, =EDIT_PICS
    blx r3
4:  movs r9, #0                     @ r9: a split (a slot off the single row, or the split picture shown)
    cbz r7, 6f
    ldr r0, =EDIT_SPLIT
    ldrb r9, [r0, #0x1d]
    movs r5, #0
5:  movs r6, #0x24
    ldr r0, =EDIT_SLOTS
    mla r6, r6, r5, r0
    ldrb r0, [r6, #0x1d]
    cbz r0, 7f
    ldr r0, [r6, #0x10]
    cmp r0, #EDIT_Y_ONE
    it ne
    movne r9, #1
7:  adds r5, #1
    cmp r5, #8
    blo 5b
6:  movs r5, #0                     @ the eight thumbs
1:  movs r6, #0x24
    ldr r0, =EDIT_SLOTS
    mla r6, r6, r5, r0              @ r6 the Edit view's slot k
    movs r3, #0
    cbz r7, 2f
    ldrb r0, [r6, #0x1d]
    cbz r0, 2f
    ldr r0, [r6]
    cmp r0, #BLOCK_NONE             @ its selected empty slot (a square): nothing here
    beq 2f
    bl tc_thumb
    adds r1, r0, #1                 @ -1: no thumb (0 is one: Block_DelayThumb)
    beq 2f
    mov r1, r0
    mov r0, r5
    bl ch_setimage
    ldr r0, [r6, #0xc]
    bl ch_x
    mov r1, r0
    movs r2, #CH_ROW_ONE
    cmp.w r9, #0
    beq 3f
    ldr r0, [r6, #0x10]
    movs r2, #CH_ROW_A
    cmp r0, #EDIT_Y_B
    it eq
    moveq r2, #CH_ROW_B
3:  mov r0, r5
    movs r3, #1
    bl ch_place
    b 8f
2:  mov r0, r5
    movs r3, #0
    bl ch_place
8:  adds r5, #1
    cmp r5, #8
    blo 1b
    movs r0, #CH_IN_EX              @ r10 in x, r11 out x, r8 path A's y
    bl ch_x
    mov r10, r0
    movw r0, #CH_OUT_EX
    bl ch_x
    mov r11, r0
    movs r8, #CH_ROW_ONE
    cmp.w r9, #0
    it ne
    movne r8, #CH_ROW_A
    movs r0, #CH_IN
    mov r1, r10
    mov r2, r8
    mov r3, r7
    bl ch_place
    movs r0, #CH_OUT
    mov r1, r11
    mov r2, r8
    mov r3, r7
    bl ch_place
    movs r0, #0                     @ path A's line, under the blocks
    mov r1, r10
    mov r2, r11
    cmp r7, #0
    it eq
    moveq r2, r1                    @ hidden outside the grid
    mov r3, r8
    bl ch_line
    cmp r7, #0                      @ a split: path B's line from the split (or the input) to the merge (or its own
    it ne                           @ output), the brackets, B's output with no merge
    cmpne r9, #0
    beq 9f
    ldr r4, =EDIT_SPLIT
    ldrb r0, [r4, #0x1d]
    mov r6, r10
    cbz r0, 1f
    ldr r0, [r4, #0xc]
    bl ch_x
    mov r6, r0
1:  ldrb r3, [r4, #0x1d]
    movs r0, #CH_SPL
    mov r1, r6
    movs r2, #CH_MID
    bl ch_place
    ldr r4, =EDIT_MERGE
    ldrb r0, [r4, #0x1d]
    mov r5, r11
    cbz r0, 2f
    ldr r0, [r4, #0xc]
    bl ch_x
    mov r5, r0
2:  ldrb r3, [r4, #0x1d]
    movs r0, #CH_MRG
    mov r1, r5
    movs r2, #CH_MID
    bl ch_place
    ldr r3, =EDIT_OUTB              @ no merge: path B has its own output, as the Edit view shows it
    ldrb r3, [r3, #0x1d]
    movs r0, #CH_OUTB
    mov r1, r11
    movs r2, #CH_ROW_B
    bl ch_place
    movs r0, #1
    mov r1, r6
    mov r2, r5
    movs r3, #CH_ROW_B
    bl ch_line
    b 10f
9:  movs r0, #CH_SPL                @ no split: B's pieces hidden
    movs r1, #0
    movs r2, #0
    movs r3, #0
    bl ch_place
    movs r0, #CH_MRG
    movs r3, #0
    bl ch_place
    movs r0, #CH_OUTB
    movs r3, #0
    bl ch_place
    movs r0, #1
    movs r1, #0
    movs r2, #0
    movs r3, #0
    bl ch_line
10: pop {r4, r5, r6, r7, r8, r9, r10, r11, pc}

tc_thumb:                           @ r0 an Edit view block picture -> r0 its 13 px thumb (thumb_map.inc), or -1
    adr.w r2, tc_thumb_map
    movs r3, #THUMB_MAP_N
1:  ldrh r1, [r2], #4
    cmp r1, r0
    beq 2f
    subs r3, #1
    bne 1b
    mov.w r0, #-1
    bx lr
2:  ldrh r0, [r2, #-2]
    bx lr

tc_chain_paint:                     @ (ctx r0, erase 1 / draw 0 in r1): the lines, then the pictures over them
    push {r4, r5, r6, r7, lr}
    mov r4, r0
    mov r6, r1
    cbnz r6, 10f
    movs r5, #0                     @ draw pass: what is on screen after it, each widget's visible byte (ch_shown)
11: mov r0, r5
    bl tc_rbase
    ldrb r1, [r0, #0x15]
    adr.w r2, ch_shown
    strb r1, [r2, r5]
    adds r5, #1
    cmp r5, #2
    blo 11b
    movs r5, #0
12: mov r0, r5
    bl tc_cbase
    ldrb r1, [r0, #0x1d]
    adr.w r2, ch_shown + 2
    strb r1, [r2, r5]
    adds r5, #1
    cmp r5, #CH_IMGS
    blo 12b
    b 5f
10: bl tc_grid                      @ erase pass, in grid mode only: elsewhere no chain, and the band blacked the Preset
    cmp r0, #0                      @ mode's boxes under the name on a preset change (user, 2026-11-29)
    beq 5f
    movs r7, #0                     @ r7: the visible ones drawn again too
    ldr r0, =PNAME                  @ the name (41 Lite, its line down into the chain) erased and drawn again blacks the
    ldr r0, [r0, #0x2c]             @ chain's top (user, 2026-11-28: on a preset change its top stayed hidden)
    cbz r0, 13f
    ldrb r7, [r0, #0x24]
13: movs r5, #0                     @ one shown at the last draw and hidden since: erased now, whatever paints came between
14: mov r0, r5                      @ (a split's line B stayed on the next preset, its hiding's erase lost: user, 2026-11-29)
    bl tc_rbase
    ldrb r1, [r0, #0x15]
    adr.w r2, ch_shown
    ldrb r2, [r2, r5]
    bl ch_hidden_since
    adds r5, #1
    cmp r5, #2
    blo 14b
    movs r5, #0
15: mov r0, r5
    bl tc_cbase
    ldrb r1, [r0, #0x1d]
    adr.w r2, ch_shown + 2
    ldrb r2, [r2, r5]
    bl ch_hidden_since
    adds r5, #1
    cmp r5, #CH_IMGS
    blo 15b
    cmp r7, #0
    beq 5f
    bl tc_chain_on                  @ (box_grid.s) the chain row Off: the boxes reach up there (test 136: a hold's "edited"
    cmp r0, #0                      @ marker blacked the top row's tops)
    beq 5f
    adr.w r0, ch_wipe               @ the name changed (a preset change) or a piece went: the whole chain band black first,
    movs r1, #1                     @ then the visible pieces and the name drawn again. Marking or re-hiding a hidden piece
    ldr r3, =CH_RECT_VIS            @ did not erase it (tests 93, 94: path B's last thumb stayed on an empty preset)
    blx r3
    mov r0, r4
    mov r1, r4
    adr.w r2, ch_wipe
    ldr r3, =CH_RECT_DRAW
    blx r3
    adr.w r0, ch_wipe
    movs r1, #0
    strb r1, [r0, #0x15]            @ hidden by its byte alone: no erase of its place to come
    ldr r0, =PNAME                  @ the band may reach the name's foot: drawn again by the stock paint, which comes next
    ldr r0, [r0, #0x2c]
    cbz r0, 16f
    movs r1, #1
    strb r1, [r0, #0x24]
16:
    movs r5, #0
3:  mov r0, r5
    bl tc_rbase
    ldrb r1, [r0, #0x15]            @ visible ones only: a hidden one never placed sits at (0, 0), and its erase left a
    cbz r1, 4f                      @ black dot at the screen's bottom left, by FS4's box (user, 2026-11-29)
    ldr r0, [r0, #0x18]             @ a rect's node (its last word, as an image's +0x20, a text's +0x2c)
    cbz r0, 4f
    movs r1, #1
    strb r1, [r0, #0x24]
4:  adds r5, #1
    cmp r5, #2
    blo 3b
    movs r5, #0
6:  mov r0, r5
    bl tc_cbase
    ldrb r1, [r0, #0x1d]            @ an image's visible byte (as the Edit view's slots, EDIT_SLOTS)
    cbz r1, 7f
    ldr r0, [r0, #0x20]
    cbz r0, 7f
    movs r1, #1
    strb r1, [r0, #0x24]
7:  adds r5, #1
    cmp r5, #CH_IMGS
    blo 6b
5:  movs r5, #0
1:  mov r0, r5
    bl tc_rbase
    mov r2, r0
    mov r0, r4
    mov r1, r4
    cmp r6, #0
    beq 11f
    bl tc_gerase_rect               @ (the guard: a hidden one at (0, 0) not erased; audit 2026-12-05)
    b 12f
11: ldr r3, =CH_RECT_DRAW
    blx r3
12:
    adds r5, #1
    cmp r5, #2
    blo 1b
    movs r5, #0
2:  mov r0, r5
    bl tc_cbase
    mov r2, r0
    mov r0, r4
    mov r1, r4
    cmp r6, #0
    beq 11f
    bl tc_gerase_img
    b 12f
11: ldr r3, =IMG_DRAW
    blx r3
12:
    adds r5, #1
    cmp r5, #CH_IMGS
    blo 2b
    pop {r4, r5, r6, r7, pc}

ch_hidden_since:                    @ (r1 visible now, r2 shown at the last draw): hidden since -> r7 1 (the band wiped, the
    cbnz r1, 9f                     @ visible pieces drawn again)
    cbz r2, 9f
    movs r7, #1
9:  bx lr

.ltorg
.balign 4
tc_thumb_map:
.include "thumb_map.inc"
.balign 4
tc_chain:
    .space CH_IMGS * C_SZ
tc_lines:
    .space 2 * R_SZ

@ Play View by the VIEW button (user, 2026-12-02: not a menu setting). The cycle on the Home view: normal -> Play View
@ -> Edit -> normal. The front-panel listener's VIEW release (0x28d98724, its release path 0x28d98ac6) only asks the UI
@ task for a view change (request bit 0x800000); the UI task (0x28d969e4) takes Home's request at 0x28d97136. A press is
@ noted at the release (tc_view_key); the UI task, on Home with a press noted (requests made by code are left stock),
@ turns Play View on and shows Home again in place of the switch to Edit (tc_view_ui), or turns it off and lets the
@ switch to Edit go on.
.equ CUR_VIEW,    0x28128558        @ the current view: 8 Home (Performance), 0 Edit
.equ CUR_PANEL,   0x28128550        @ its panel: 0 on Home
.equ FS_STATE,    0x28128e90        @ +0x41, +0x4d: footswitch states that send VIEW elsewhere (stock checks, 0x28d97554)
.equ VIEW_LOCK,   0x28e2ae01        @ what the release calls first (the lock before the request)
.equ HOME_SHOW,   0x28dcc965        @ (view): Home shown again (layout, labels, name, then a redraw), as after Edit
.equ UI_NO_SWITCH, 0x28d96be5       @ the UI task past its VIEW request: no view change
.thumb_func
.global tc_view_key
tc_view_key:                        @ in place of the VIEW release's bl VIEW_LOCK: a press on Home noted (tc_play_on + 1)
    push {r0, r1, r2, lr}
    movs r2, #0
    ldr r0, =CUR_VIEW
    ldrb r0, [r0]
    cmp r0, #8
    bne 1f
    ldr r0, =CUR_PANEL
    ldrb r0, [r0]
    cmp r0, #0
    it eq
    moveq r2, #1
1:  adr.w r0, tc_play_on
    strb r2, [r0, #1]
    pop {r0, r1, r2, lr}
    ldr r12, =VIEW_LOCK
    bx r12

.thumb_func
.global tc_view_ui
tc_view_ui:                         @ in place of the UI task's "ldr r3, =CUR_VIEW; ldrb r7, [r3]" (0x28d97136), the same
    ldr r3, =CUR_VIEW               @ two, then on Home with a press noted: Play View on (Home again, no switch), or off
    ldrb r7, [r3]                   @ (on to Edit, as stock)
    cmp r7, #8
    it ne
    bxne lr
    push {r0, r1, r2, r3, r12, lr}
    adr.w r0, tc_play_on
    ldrb r1, [r0, #1]
    movs r2, #0
    strb r2, [r0, #1]
    cbz r1, 8f                      @ a request made by code: stock
    ldrb r1, [r0, #2]               @ Stomp View Play or Classic: one view only, VIEW to Edit as stock
    cbnz r1, 8f
    ldrb r1, [r0]
    cbnz r1, 7f                     @ Play View on: off, and on to Edit
    bl tc_grid
    cbz r0, 8f                      @ not the Stomp (grid) mode: no Play View, VIEW as stock
    ldr r0, =FS_STATE
    ldrb.w r1, [r0, #0x41]
    cbnz r1, 8f
    ldrb.w r1, [r0, #0x4d]
    cmp r1, #2
    beq 8f
    cmp r1, #3
    beq 8f
    adr.w r0, tc_play_on
    movs r1, #1
    strb r1, [r0]
    ldr r0, =VIEW
    ldr r3, =HOME_SHOW
    blx r3
    pop {r0, r1, r2, r3, r12, lr}
    ldr lr, =UI_NO_SWITCH
    bx lr
7:  movs r1, #0
    strb r1, [r0]
8:  pop {r0, r1, r2, r3, r12, pc}
.ltorg
.balign 4
.if LBL_PROBE
tc_lbl_probe:                       @ (diagnostic) "G P H S F N" in the preset name's place: lbl_probe's grid, Play View, own
    push {r4, r5, lr}               @ label; test 206: "M P K name" tc_model_name's calls (mod 10), Play View, code found,
    adr.w r4, lbl_probe             @ the name's start
    add.w r5, r4, #32
    movs r0, #'G'
    ldrb r1, [r4]
    bl 1f
    movs r0, #'H'
    ldrb r1, [r4, #2]
    bl 1f
    movs r0, #'M'
    ldrb r1, [r4, #20]
    movs r2, #10
    udiv r3, r1, r2
    mls r1, r3, r2, r1
    bl 1f
    movs r0, #'P'
    ldrb r1, [r4, #21]
    bl 1f
    movs r0, #'K'
    ldrb r1, [r4, #22]
    bl 1f
    movs r0, #' '
    strb r0, [r5], #1
    add.w r1, r4, #24
2:  ldrb r0, [r1], #1
    cbz r0, 3f
    strb r0, [r5], #1
    b 2b
3:  movs r0, #0
    strb r0, [r5]
    add.w r1, r4, #32
    sub.w r2, r5, r1
    ldr r0, =VIEW + 0xacc
    ldr r3, =SET_TEXT
    blx r3
    pop {r4, r5, pc}
1:  strb r0, [r5], #1               @ (letter, value 0..9)
    cmp r1, #9
    it hi
    movhi r1, #9
    adds r1, #'0'
    strb r1, [r5], #1
    bx lr
.ltorg
.balign 4
lbl_probe:                          @ grid, Play View, own label, calls; + 20 tc_model_name's (test 206); + 32 the text
    .space 32 + 24
.endif
tc_play_on:                        @ Play View: 0 off (the power-on view), 1 on (tc_view_key); +1 a VIEW press noted; +2
    .byte 0, 0, 0, 0                @ Stomp View kept (tc_view_read): 0 Both, 1 Play, 2 Classic
tc_box_fonts:                       @ per box 0..7: the font its name lines have (tc_box_font; 0 before the first set)
    .space 8
tc_name_font_now:                   @ the name's font in grid mode, as tc_fit last chose; "draw it again" (tc_name_twice); the
    .byte NAME_FONT, 0, NAME_FONT, 0  @ font the name widget has (ch_name_font: its constructor's, 41 Lite)
ch_shown:                           @ each chain widget's visible byte at the last draw: the 2 lines, then the 13 images
    .space 2 + CH_IMGS
.balign 4
ch_wipe:                            @ a black rect over the chain band (rect widget, then its node)
    .space R_SZ