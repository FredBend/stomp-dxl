@ Measure (build_tap.py --hb-meas, test 294, user: 293's fill not smooth): during a hold and its tail, the main view's
@ paints timed (hm_start at tc_paint_pre's start, hm_end at tc_paint's end); at the first paint after, in the preset
@ name's place: "I<a> M<b> D<c> X<d> N<n>", tenths of a ms: a / b the average / longest time between two paints' starts,
@ c / d the average / longest paint (ours and the stock's), n the paints counted.
.ifdef HB_MEAS
.equ HM_CLOCK, 0x28da93ad
hm_start:
    push {r4, r5, lr}
    adr.w r4, hm_data
    bl hb_any
    cbz r0, 5f
    ldr r3, =HM_CLOCK
    blx r3
    ldr r1, [r4]                    @ +0 the last paint's start
    str r0, [r4]
    str r0, [r4, #4]                @ +4 this paint's start
    movs r2, #1
    str r2, [r4, #32]               @ +32 on
    cbz r1, 9f
    subs r1, r0, r1
    ldr r2, [r4, #8]                @ +8 intervals' sum, +12 their longest, +16 their count
    add r2, r1
    str r2, [r4, #8]
    ldr r2, [r4, #12]
    cmp r1, r2
    it hi
    strhi r1, [r4, #12]
    ldr r2, [r4, #16]
    adds r2, #1
    str r2, [r4, #16]
    b 9f
5:  ldr r0, [r4, #32]
    cbz r0, 9f
    bl hm_show
    movs r0, #0
    movs r1, #0
6:  str r0, [r4, r1]
    adds r1, #4
    cmp r1, #36
    blo 6b
9:  pop {r4, r5, pc}

hm_end:
    push {r4, lr}
    adr.w r4, hm_data
    ldr r1, [r4, #4]
    cbz r1, 9f
    ldr r3, =HM_CLOCK
    blx r3
    ldr r1, [r4, #4]
    subs r1, r0, r1
    movs r0, #0
    str r0, [r4, #4]
    ldr r2, [r4, #20]               @ +20 paints' sum, +24 their longest, +28 their count
    add r2, r1
    str r2, [r4, #20]
    ldr r2, [r4, #24]
    cmp r1, r2
    it hi
    strhi r1, [r4, #24]
    ldr r2, [r4, #28]
    adds r2, #1
    str r2, [r4, #28]
9:  pop {r4, pc}

hm_show:                            @ (r4 hm_data)
    push {r4, r5, lr}
    adr.w r5, hm_text
    ldr r0, [r4, #8]
    ldr r1, [r4, #16]
    cmp r1, #0
    it ne
    udivne r0, r0, r1
    movs r1, #'I'
    bl hm_put
    ldr r0, [r4, #12]
    movs r1, #'M'
    bl hm_put
    ldr r0, [r4, #20]
    ldr r1, [r4, #28]
    cmp r1, #0
    it ne
    udivne r0, r0, r1
    movs r1, #'D'
    bl hm_put
    ldr r0, [r4, #24]
    movs r1, #'X'
    bl hm_put
    ldr r0, [r4, #28]
    movs r1, #100
    mul r0, r0, r1
    movs r1, #'N'
    bl hm_put
    adr.w r1, hm_text
    subs r2, r5, r1
    subs r2, #1                     @ (no last space)
    ldr r0, =PNAME
    ldr r3, =SET_TEXT
    blx r3
    pop {r4, r5, pc}

hm_put:                             @ (µs r0, letter r1; r5 the text): the letter, 3 digits in tenths of a ms, a space
    strb r1, [r5], #1
    movs r1, #100
    udiv r0, r0, r1
    movw r1, #999
    cmp r0, r1
    it hi
    movhi r0, r1
    movs r2, #100
    udiv r3, r0, r2
    mls r0, r3, r2, r0
    adds r3, #'0'
    strb r3, [r5], #1
    movs r2, #10
    udiv r3, r0, r2
    mls r0, r3, r2, r0
    adds r3, #'0'
    strb r3, [r5], #1
    adds r0, #'0'
    strb r0, [r5], #1
    movs r0, #' '
    strb r0, [r5], #1
    bx lr

.ltorg
.balign 4
hm_data:
    .space 36
hm_text:
    .space 28
.endif

@ Diagnostic (build_tap.py --hb-diag, test 267, from test 242's): at the end of tc_paint_pre (box_extra.s), while a hold
@ is under way, the widgets marked to be painted whose left is at FS4's edge (x < 40, any height: the notch follows the
@ held bar's height, user 2026-12-10), shown or hidden, but not a shown bar rect (the held bar's own): the first 3 found
@ in a hold, "Gnnv" (group letter, index, v shown / h hidden), shown as the tempo's text ("-": none), kept after the
@ hold until the next one. Nothing assembled without the flag.
.ifdef HB_DIAG
@ Test 284 (user, 282: a piece of the preset number gone 1-2 s after any footswitch action, tap or hold, back at the
@ next action): at every paint now, the marked widgets whose left is at x >= DG_X and whose y >= DG_Y (the top
@ right: the preset number, the band's right end), the preset number itself left out;
@ the entries cleared at each footswitch press, release or hold (hb_clear -> dg_reset).
.equ DG_X, 200
.equ DG_Y, 160
dg_reset:                           @ (): the entries cleared (the key task: a word written); r0, r1 used
    adr.w r0, dg_ent
    movs r1, #0
    str r1, [r0, #16]
    bx lr

dg_all:
    push {r4, r5, lr}
    bl hb_any                       @ (our own repaints, a hold and its tail: not recorded)
    cmp r0, #0
    bne 8f
    adr.w r4, dg_tab
    mov r5, r4
4:  ldrh r1, [r4, #4]
    cbz r1, 8f
    ldr r0, [r4]
    ldrb r3, [r4, #8]
    tst r3, #0x80                   @ (an absolute base: the stock view's widgets; else from dg_tab)
    it eq
    addeq r0, r5
    and r3, r3, #0x7f
    ldrh r2, [r4, #6]
    ldrb r12, [r4, #9]
    orr r3, r3, r12, lsl #8
    bl dg_scan
    adds r4, #12
    b 4b
8:  bl dg_show
    pop {r4, r5, pc}

dg_scan:                            @ (base, count, stride, layout | letter << 8)
    push {r4, r5, r6, r7, r8, r9, r10, lr}
    mov r4, r0
    mov r5, r1
    mov r6, r2
    mov r7, r3
    movs r8, #0
    adr.w r10, dg_lay
    and r3, r7, #0xff
    add r10, r10, r3, lsl #2
1:  ldrb r3, [r10, #2]
    ldr r0, [r4, r3]
    cbz r0, 8f
    ldrb r0, [r0, #0x24]
    cbz r0, 8f
    ldrb r3, [r10]
    ldr r0, [r4, r3]
    cmp r0, #DG_X
    blt 8f
    ldrb r3, [r10, #1]
    ldr r0, [r4, r3]
    cmp r0, #DG_Y
    blt 8f
    lsrs r0, r7, #8                 @ (the victim itself left out)
    cmp r0, #'P'
    beq 8f
    cmp r0, #'p'                    @ (test 286: the name, the codes shown in it)
    beq 8f
    cmp r0, #'D'                    @ (test 287: the cycle dots, marked at every paint in Play View)
    beq 8f
    ldrb r3, [r10, #3]
    ldrb r2, [r4, r3]
    lsrs r0, r7, #8
    cmp r0, #'R'
    bne 2f
    cmp r2, #0
    bne 8f
2:  mov r1, r8
    bl dg_hit
8:  add r4, r6
    add r8, r8, #1
    cmp r8, r5
    blo 1b
    pop {r4, r5, r6, r7, r8, r9, r10, pc}

dg_hit:                             @ (letter, index, shown)
    push {r4, r5, r6, lr}
    movs r3, #100
    udiv r4, r1, r3
    mls r1, r4, r3, r1
    movs r3, #10
    udiv r4, r1, r3
    mls r5, r4, r3, r1
    adds r4, #'0'
    adds r5, #'0'
    orr r0, r0, r4, lsl #8
    orr r0, r0, r5, lsl #16
    cmp r2, #0
    ite ne
    movne r2, #'v'
    moveq r2, #'h'
    orr r0, r0, r2, lsl #24         @ r0 the entry
    adr.w r4, dg_ent
    ldr r5, [r4, #16]               @ the count
    movs r6, #0
1:  cmp r6, r5
    bhs 2f
    ldr r1, [r4, r6, lsl #2]
    eors r1, r0
    lsls r1, #8
    bne 3f
    str r0, [r4, r6, lsl #2]
    b 9f
3:  adds r6, #1
    b 1b
2:  cmp r5, #4
    bhs 9f
    str r0, [r4, r5, lsl #2]
    adds r5, #1
    str r5, [r4, #16]
9:  pop {r4, r5, r6, pc}

dg_show:                            @ the entries as the tempo's text ("-" none found)
    push {r4, r5, r6, lr}
    adr.w r4, dg_ent
    ldr r5, [r4, #16]
    adr.w r6, dg_txt
    cbnz r5, 0f
    movs r0, #'-'
    strb r0, [r6]
    movs r2, #1
    b 3f
0:  movs r2, #0
1:  ldr r0, [r4, r2, lsl #2]
    strb r0, [r6], #1
    lsrs r0, #8
    strb r0, [r6], #1
    lsrs r0, #8
    strb r0, [r6], #1
    lsrs r0, #8
    strb r0, [r6], #1
    movs r0, #' '
    strb r0, [r6], #1
    adds r2, #1
    cmp r2, r5
    blo 1b
    movs r0, #5
    mul r2, r5, r0
    subs r2, #1
3:  ldr r0, =PNAME                  @ (test 286: in the preset name's place, the tempo too narrow, user)
    adr.w r1, dg_txt
    ldr r3, =SET_TEXT
    blx r3
    ldr r0, =PNAME
    movs r1, #1
    ldr r3, =TEXT_VIS
    blx r3
    pop {r4, r5, r6, pc}

.ltorg
.balign 4
dg_lay:                             @ x, y, node, shown offsets: rect, text, image
    .byte 4, 8, 0x18, 0x15
    .byte 8, 0xc, 0x2c, 0x2a
    .byte 0xc, 0x10, 0x20, 0x1d
dg_tab:                             @ base (from dg_tab; layout bit 7: absolute), count (0: the end), stride, layout, letter
    .word tc_bars - dg_tab
    .hword BARS_N, BAR_SZ
    .byte 0, 'R', 0, 0
    .word tc_bar_lbls - dg_tab
    .hword LBL_N, LBL_SZ
    .byte 1, 'L', 0, 0
    .word BOX_TEXT1
    .hword 6, 0x30
    .byte 0x80 | 1, 'S', 0, 0
    .word BOX_TEXT2
    .hword 6, 0x30
    .byte 0x80 | 1, 'U', 0, 0
    .word BOX_TEXT3
    .hword 6, 0x30
    .byte 0x80 | 1, 'V', 0, 0
    .word BOX_IMG
    .hword 6, 0x24
    .byte 0x80 | 2, 'I', 0, 0
    .word tc_extra - dg_tab
    .hword 2, ESZ
    .byte 2, 'E', 0, 0
    .word tc_extra + E_NIMG - dg_tab
    .hword 2, ESZ
    .byte 2, 'N', 0, 0
    .word tc_extra + E_T1 - dg_tab
    .hword 2, ESZ
    .byte 1, 'X', 0, 0
    .word tc_extra + E_T2 - dg_tab
    .hword 2, ESZ
    .byte 1, 'Y', 0, 0
    .word tc_extra + E_T3 - dg_tab
    .hword 2, ESZ
    .byte 1, 'Z', 0, 0
    .word tc_extra + E_NT1 - dg_tab
    .hword 2, ESZ
    .byte 1, 'x', 0, 0
    .word tc_extra + E_NT2 - dg_tab
    .hword 2, ESZ
    .byte 1, 'y', 0, 0
    .word tc_extra + E_NT3 - dg_tab
    .hword 2, ESZ
    .byte 1, 'z', 0, 0
    .word scam_w + SC_IMG - dg_tab
    .hword 8, SC_SZ
    .byte 2, 'C', 0, 0
    .word scam_w + SC_STXT - dg_tab
    .hword 8, SC_SZ
    .byte 1, 'a', 0, 0
    .word scam_w + SC_TXT - dg_tab
    .hword 8, SC_SZ
    .byte 1, 'b', 0, 0
    .word scam_w + SC_NTXT - dg_tab
    .hword 8, SC_SZ
    .byte 1, 'n', 0, 0
    .word scam_w + SC_N2TXT - dg_tab
    .hword 8, SC_SZ
    .byte 1, 'm', 0, 0
    .word tc_ears - dg_tab
    .hword EARS_N, EAR_SZ
    .byte 2, 'K', 0, 0
    .word tc_chain - dg_tab
    .hword CH_IMGS, C_SZ
    .byte 2, 'H', 0, 0
    .word tc_lines - dg_tab
    .hword 2, R_SZ
    .byte 0, 'h', 0, 0
    .word tc_dots - dg_tab
    .hword DOT_N, DOT_W
    .byte 0, 'D', 0, 0
    .word ICON_W
    .hword 1, 0
    .byte 0x80 | 2, 'i', 0, 0
    .word PNUM
    .hword 1, 0
    .byte 0x80 | 1, 'P', 0, 0
    .word PNAME
    .hword 1, 0
    .byte 0x80 | 1, 'p', 0, 0
    .word VIEW + 0xb90              @ (test 284) the image right of the name
    .hword 1, 0
    .byte 0x80 | 2, 'g', 0, 0
    .word 0
    .hword 0, 0
    .byte 0, 0, 0, 0
dg_bpm:
    .word bpm_widget - dg_tab
dg_ent:                             @ 4 entries, their count (test 287)
    .word 0, 0, 0, 0, 0, 0
dg_txt:
    .space 24
.endif
