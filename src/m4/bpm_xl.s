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
.equ BPM_X,       2
.equ BPM_Y,       238               @ y counts up from the bottom; anchor 6: x at the left, y at the top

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
    adr.w r0, bpm_ready
    movs r1, #1
    strb r1, [r0]
    pop {r4, pc}

tc_bpm_pre:                         @ (ctx): the text set and shown, then erased (under the widget lock, in the paint)
    push {r4, r5, r6, lr}
    mov r5, r0
    adr.w r4, bpm_widget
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
    ldr r3, =TEXT_ERASE
    blx r3
    pop {r4, r5, r6, pc}

tc_bpm_post:                        @ (ctx): drawn
    adr.w r2, bpm_widget
    mov r1, r0
    ldr r3, =BPM_DRAW
    bx r3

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
