@ snap_dots.s - Play View: when the current snapshot is in the cycle of a footswitch calling several snapshots (HX Edit:
@ its Snapshot command's value saved in each snapshot; box_ear.s), a dot per snapshot of that cycle on the snapshot
@ tile, between the name and the camera: the current one bigger, in white, the others in their own colours (screen
@ palette, lit; grey for none), in snapshot order (user, 2026-12-02: dots, not "1/3", digits enough around).
@ Included by box_grid.s; updated from tc_badge_update (before the name, which leaves them room), painted after the tile.

.equ SCREEN_PAL, 0x28de02f9         @ (assignments, colour 1..10, lit) -> 0xRRGGBB, as the snapshot boxes
.equ DOT_W,     0x44                @ a dot: rect widget, its node
.equ DOT_PITCH, 20                 @ (12, 10 and 6 until test 157, 15, 12, 8 in 158; user, 2026-12-03: seen from afar)
.equ DOT_RIGHT, 254                 @ the name's room ends here (box_badge.s SN_X + SN_WIDTH / 2), the camera from 259
.equ DOT_CY,    193 - PV_DROP                 @ the tile's middle (box_badge.s TILE_TOP 215, TILE_H 44)
.equ DOT_BIG,   16                  @ the current one, white, filled (16 since test 160)
.equ DOT_SMALL, 16                  @ the others: rings of their colour, 2 px, black inside (test 160, user 2026-12-03:
                                    @ 10 px; test 164: the current one's size, told by its fill alone)
.equ DOT_RING,  2                   @ more contrast, the current one told from afar)
.equ DOT_RINGS, 1                   @ 1: the waiting ones as rings (tests 160..164, kept: user, 2026-12-03); 0: filled in their
                                    @ colour, black outline (test 165, dropped: the current one told by its shape no more)
.equ DOT_ROUND, 8                   @ from this size, the corners cut by 2 px (1 below)
.equ DOT_ROUNDER, 14                @ and from this one by 3
.equ DOT_GAP,   4                   @ between the name's room and the first dot
.equ DOT_NONE_RGB, 0x808080
.equ DOT_LAYER, 8                   @ a dot k is round (user, 2026-12-03: squares before): three rects, k, k + 8, k + 16: wide
                                    @ and flat, narrow and tall, a square 2 px less (dot_shape): rows 6 8 10 x 6 8 6 for the
                                    @ small, 10 14 14 16 x 10 14 14 10 for the big. Under it, the same shape 2 px larger in
.equ DOT_FILL,  3 * DOT_LAYER       @ black, its outline (rects k .. k + 16; the colour's from k + 24): a light blue dot on
.equ DOT_INNER, 6 * DOT_LAYER       @ a green tile stays seen (test 129), without the black strip under all of them that
                                    @ tests 129..155 had (user, 2026-12-03: an outline per dot, more elegant). Over the
.equ DOT_N,     9 * DOT_LAYER       @ others' colour (k + 48 ...), black, DOT_RING px less all round: rings

tc_dots_base:                       @ r0 j -> r0 dot j
    movs r1, #DOT_W
    adr.w r2, tc_dots
    mla r0, r0, r1, r2
    bx lr

tc_dots_init:
    push {r4, r5, lr}
    movs r5, #0
1:  mov r0, r5
    bl tc_dots_base
    mov r4, r0
    add.w r1, r4, #0x1c
    ldr r3, =CH_RECT_INIT
    blx r3
    mov r0, r4
    movs r1, #6                     @ (x, y) its top left
    ldr r3, =CH_RECT_ANCHOR
    blx r3
    mov r0, r4
    movs r1, #0                     @ black (the outlines'; a dot's colour is set when shown)
    ldr r3, =CH_RECT_COLOUR
    blx r3
    mov r0, r4
    movs r1, #0
    ldr r3, =CH_RECT_VIS
    blx r3
    adds r5, #1
    cmp r5, #DOT_N
    blo 1b
    pop {r4, r5, pc}

tc_dots_cycle:                      @ () -> r0 the snapshots (bits 0..7) of the first footswitch calling two or more,
    push {r4, r5, r6, r7, lr}       @ the current one among them; 0 when none
    ldr r3, =SNAP_MANAGER
    blx r3
    mov r6, r0
    bl snaps_cur_abs
    mov r7, r0
    ldr r3, =CC_GET
    blx r3
    mov r5, r0
    movs r4, #0
    cbz r0, 2f                      @ (no Command Center yet: none, as when no switch has a cycle)
    b 1f
2:  movs r0, #0
    pop {r4, r5, r6, r7, pc}
1:  adds r0, r5, r4
    ldrb.w r0, [r0, #0x74 + 6]
    cmp r0, #CC_SNAPSHOT
    bne 2f
    mov r0, r6
    adds r1, r4, #6
    bl snaps_fs_set
    lsr.w r1, r0, r7
    tst r1, #1
    beq 2f
    subs r1, r0, #1
    tst r0, r1
    bne 9f                          @ two or more, the current one in: this cycle
2:  adds r4, #1
    cmp r4, #8
    blo 1b
    movs r0, #0
9:  pop {r4, r5, r6, r7, pc}

tc_dots_room:                       @ () -> r0 the width the dots take from the name's room (0 when none)
    adr.w r0, tc_dots_n
    ldrb r0, [r0]
    cbz r0, 9f
    push {r0, lr}
    bl dot_dims                     @ r1 the pitch
    pop.w {r0, lr}
    muls r0, r1
    adds r0, #DOT_GAP
9:  bx lr

.equ SET_DOTS, 0xf3                 @ Extra Features > Cycle Dots (menu_xl.py): 0 Large (the waiting ones the current one's
.equ DOT_SMALL_S, 10                @ size), 1 Small (10 px, 18 apart: test 160)
.equ DOT_PITCH_S, 18
tc_dots_read:                       @ (): Cycle Dots kept for dot_dims (tc_extras, before the widget lock); r0-r3 used. No
    push {lr}                       @ menu, or out of range: Large
    sub sp, #12
    movs r0, #SET_DOTS
    mov r1, sp
    ldr r3, =TC_SET_GET
    blx r3
    ldr r1, [sp, #4]
    add sp, #12
    cmp r0, #0
    it lt
    movlt r1, #0
    cmp r1, #2
    it hs
    movhs r1, #0
    adr.w r0, tc_dots_k
    strb r1, [r0]
    pop {pc}

dot_dims:                           @ () -> r0 a waiting dot's size, r1 the pitch (Cycle Dots); r2 used, r3 kept
    adr.w r2, tc_dots_k
    ldrb r2, [r2]
    cmp r2, #0
    ite eq
    moveq r0, #DOT_SMALL
    movne r0, #DOT_SMALL_S
    ite eq
    moveq r1, #DOT_PITCH
    movne r1, #DOT_PITCH_S
    bx lr

tc_dots_update:                     @ (grid): the dots set, shown or hidden (under the widget lock, tc_extras)
    push {r4, r5, r6, r7, r8, r9, r10, lr}
    movs r6, #0                     @ r6 the cycle
    cbz r0, 2f
    bl tc_play
    cbz r0, 2f
    bl tc_dots_cycle
    mov r6, r0
2:  movs r4, #0                     @ r4 the dot
    cbnz r6, 0f
    adr.w r0, tc_dots_n             @ none: all hidden
    strb r4, [r0]
    b 7f
0:  ldr r3, =SNAP_MANAGER
    blx r3
    mov r9, r0
    bl snaps_cur_abs
    mov r8, r0                      @ r8 the current snapshot
    movs r7, #0                     @ r7 the count
    mov r0, r6
1:  cbz r0, 3f
    subs r1, r0, #1
    ands r0, r1
    adds r7, #1
    b 1b
3:  adr.w r0, tc_dots_n
    strb r7, [r0]
    bl dot_dims
    mul r10, r7, r1
    rsb r10, r10, #DOT_RIGHT        @ r10 the first cell's left
    movs r5, #0                   @ r5 the snapshot
4:  cmp r5, #8
    bhs 7f
    lsr.w r0, r6, r5
    tst r0, #1
    beq 6f
    mvn r1, #0xff000000             @ this snapshot's dot: the current one white; the others in their colours
    cmp r5, r8                      @ (test 302 drew it in the tile's ink; user, test 304: always white, as before)
    beq 5f
    mov r0, r9
    mov r1, r5
    bl snaps_colour_abs
    ldr r1, =DOT_NONE_RGB
    cbz r0, 5f
    cmp r0, #0xb
    bhs 5f
    mov r7, r0                      @ (r7, the count, done with)
    ldr r3, =ASSIGN
    blx r3
    mov r1, r7
    movs r2, #1
    ldr r3, =SCREEN_PAL
    blx r3
    mov r1, r0
5:  mov r3, r1                      @ its colour
    bl dot_dims                     @ its size (Cycle Dots; the current one DOT_BIG), r1 the pitch
    cmp r5, r8
    it eq
    moveq r0, #DOT_BIG
    mla r2, r1, r4, r10             @ its centre: in its cell, on the tile's middle
    add.w r2, r2, r1, lsr #1
    mov r1, r0
    push {r1, r2, r3, r4}
    mov r0, r4                      @ its black outline: the shape 2 px larger, under it
    adds r1, #2
    movs r3, #0
    bl dot_shape
    ldm sp, {r1, r2, r3}
    add.w r0, r4, #DOT_FILL         @ then the dot
    bl dot_shape
    ldm sp, {r1, r2}
    add.w r0, r4, #DOT_INNER
.if DOT_RINGS
    cmp r5, r8
    beq 1f
.else
    b 1f                            @ (no rings: every dot filled)
.endif
    subs r1, #2 * DOT_RING          @ not the current one: black inside, a ring
    movs r3, #0
    bl dot_shape
    b 2f
1:  bl dot_hide                     @ the current one: filled
2:  add sp, #16
    adds r4, #1
6:  adds r5, #1
    b 4b
7:  mov r7, r4                      @ the dots left over hidden (each of their rects)
    movs r4, #0
0:  cmp r4, #DOT_N
    bhs 9f
    and r0, r4, #DOT_LAYER - 1      @ (its dot)
    cmp r0, r7
    blo 8f
    mov r0, r4
    bl tc_dots_base
    ldrb r1, [r0, #0x15]
    cbz r1, 8f
    movs r1, #0
    ldr r3, =CH_RECT_VIS
    blx r3
8:  adds r4, #1
    b 0b
9:  pop {r4, r5, r6, r7, r8, r9, r10, pc}

dot_shape:                          @ (dot k, size, centre x, colour): its three rects set and shown, the corners cut by
    push {r4, r5, r6, r7, r8, lr}   @ 1 px (under DOT_ROUND), 2 or 3 (DOT_ROUNDER) on the first two
    mov r4, r0
    mov r5, r1
    mov r6, r2
    mov r7, r3
    movs r8, #1
    cmp r5, #DOT_ROUND
    it hs
    movhs r8, #2
    cmp r5, #DOT_ROUNDER
    it hs
    movhs r8, #3
    mov r0, r4                      @ wide and flat
    mov r1, r5
    sub.w r2, r5, r8, lsl #1
    bl dot_rect
    add.w r0, r4, #DOT_LAYER        @ narrow and tall
    sub.w r1, r5, r8, lsl #1
    mov r2, r5
    bl dot_rect
    add.w r0, r4, #2 * DOT_LAYER    @ the square, 2 px less
    subs r1, r5, #2
    mov r2, r1
    bl dot_rect
    pop {r4, r5, r6, r7, r8, pc}

dot_hide:                           @ (dot k): its three rects hidden (those shown)
    push {r4, r5, lr}
    mov r4, r0
    movs r5, #0
1:  add.w r0, r4, r5
    bl tc_dots_base
    ldrb r1, [r0, #0x15]
    cbz r1, 2f
    movs r1, #0
    ldr r3, =CH_RECT_VIS
    blx r3
2:  adds r5, #DOT_LAYER
    cmp r5, #3 * DOT_LAYER
    blo 1b
    pop {r4, r5, pc}

dot_rect:                           @ (rect j, width, height; dot_shape's r6 the centre x, r7 the colour): set and shown
    push {r4, r5, r8, lr}
    mov r4, r1
    mov r5, r2
    bl tc_dots_base
    mov r8, r0
    mov r1, r4
    mov r2, r5
    ldr r3, =CH_RECT_SIZE
    blx r3
    mov r0, r8                      @ its top left (y up): centred on (r6, DOT_CY)
    sub.w r1, r6, r4, lsr #1
    movs r2, #DOT_CY
    add.w r2, r2, r5, lsr #1
    ldr r3, =CH_RECT_POS
    blx r3
    mov r0, r8
    mov r1, r7
    ldr r3, =CH_RECT_COLOUR
    blx r3
    mov r0, r8
    movs r1, #1
    ldr r3, =CH_RECT_VIS
    blx r3
    pop {r4, r5, r8, pc}

tc_dots_paint:                      @ (ctx, erase 1 / draw 0): Play View draws the dots shown at every paint, after the
    push {r4, r5, r6, lr}           @ tile (which it draws every time too: box_badge.s); a hidden one's erase blacks
    mov r6, r0                      @ where it was, on the tile drawn again after it
    mov r5, r1
    movs r4, #0                     @ the outlines first (rects 0..23), then the dots over them
1:  mov r0, r4
    bl tc_dots_base
    mov r2, r0
    cbz r5, 3f
    ldrb r1, [r2, #0x15]
    cbz r1, 2f
    push {r2}
    bl tc_play
    pop {r2}
    cbz r0, 2f
    ldr r0, [r2, #0x18]
    push {r2}
    bl bdg_mark
    pop {r2}
2:  ldr r0, [r2, #0x18]               @ marked ones only, noted for the draw
    cbz r0, 4f
    ldrb r0, [r0, #0x24]
    cbz r0, 4f
    adr.w r0, tc_dots_drawn
    movs r1, #1
    strb r1, [r0, r4]
    mov r0, r6
    mov r1, r6
    bl tc_gerase_rect
    b 4f
3:  adr.w r0, tc_dots_drawn
    ldrb r1, [r0, r4]
    cbz r1, 4f
    movs r1, #0                     @ (drawn: its note cleared)
    strb r1, [r0, r4]
    mov r0, r6
    mov r1, r6
    ldr r3, =CH_RECT_DRAW
    blx r3
4:  adds r4, #1
    cmp r4, #DOT_N
    blo 1b
    pop {r4, r5, r6, pc}

.ltorg
.balign 4
tc_dots_n:                          @ the dots shown
    .space 4
tc_dots_k:                          @ Cycle Dots kept (tc_dots_read): 0 Large, 1 Small
    .space 4
tc_dots_drawn:                      @ per rect, 1: erased by this paint, to draw
    .space DOT_N
tc_dots:                            @ 8 dots: their outlines (k, k + 8, k + 16), then their fills (k + 24 ...)
    .space DOT_N * DOT_W
