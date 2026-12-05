@ tap_combo.s - HX Stomp XL 3.80.0, Stomp footswitch mode: the TAP switch (slot 7) is also a Stomp switch (FS8's blocks).
@   press        toggles its blocks at once; a 2nd press within WINDOW toggles them back (undo) and the presses tap the tempo;
@                3rd and later presses of the run only tap
@   hold         toggles back if the press had toggled, then opens the tuner (as the stock TAP hold)
@   LED          the stock tempo beat keeps blinking it, in the colour the blocks' LED shows, instead of the TAP red
@ The MODE switch (slot 6) is a Stomp switch too (FS7's blocks). Placed and hooked by port/build_fs.py; addresses: NOTES.
.syntax unified
.thumb

.equ GETTER,      0x28d98c0d        @ () -> footswitch state: slot k's function byte at +4+2k (1 TAP, 2 Stomp)
.equ SETTER,      0x28dddb6d        @ (state, slot, function)
.equ ASSIGN,      0x28d98c15        @ () -> the preset's footswitch assignments
.equ NODE,        0x28ddfb71        @ (assignments, index 0..7) -> the footswitch's node: +0x20 on, +0x21..0x23 R, G, B
.equ LED_COLOUR,  0x28dbb309        @ (led, 0xBBGGRR)
.equ TOGGLE,      0x28dd8ee1        @ (obj, slot): the stock Stomp toggle
.equ TAP_CORE,    0x28d9eed5        @ (): a tap of the tempo
.equ CLOCK,       0x28da93ad        @ () -> microseconds
.equ TUNER,       0x28d9919d        @ (): the tuner opens
.equ VIEW_IS,     0x28d98ce5        @ (view) -> 1 when it is the current view
.equ BEAT_START,  0x28dd7cad        @ (obj, slot): the stock TAP case's beat setup (Tap Tempo LED, period, enable)
.equ HOLD_TABLE,  0x2800228c        @ what the stock hold path's ldr r5 loads
.equ HOLD_ASSIGN, 0x28d98c25        @ the stock hold path's call
.equ HOLD_BACK,   0x28dda2cf        @ past the stock hold path's ldr r5 and bl, which the b.w here replaces
.equ HOLD_DONE,   0x28dd9d19        @ where the stock TAP hold goes after the tuner
.equ SLOT, 7
.equ SLOT_FN, 4 + 2 * SLOT
.equ STOMP, 2
.equ WINDOW, 1500000                @ us: a press closer than this to the last one is a tap

.thumb_func
.global tc_apply
tc_apply:                           @ end of the footswitch apply routine (r4 obj; its frame: add sp,#0x2c; pop {r4,r5,pc})
    adr.w r3, tc_obj                @ kept for box_grid.s, which reads the mode from it
    str r4, [r3]
    bl tc_ear_applied               @ (box_ear.s) a preset load's apply: the long-press corners worked out again
    bl snaps_load_move              @ a preset just loaded, saved on 5..8: its snapshot now (snaps.s)
    ldrb.w r3, [r4, #0x4d]          @ footswitch mode, 0 = Stomp
    cbnz r3, 9f
    bl tc_mode_stock                @ MODE (stock) set: slot 6 keeps the stock MODE function the apply gave it
    cbnz r0, 1f
    ldr r3, =GETTER
    blx r3
    movs r2, #STOMP
    movs r1, #6
    ldr r3, =SETTER
    blx r3
1:  ldr r3, =GETTER
    blx r3
    movs r2, #STOMP
    movs r1, #SLOT
    ldr r3, =SETTER
    blx r3
    bl tc_tap_read                  @ TAP Switch STOMP: FS8 a plain Stomp switch, no beat on its LED
    cbnz r0, 9f
    mov r0, r4                      @ the beat set going as for a TAP switch
    movs r1, #SLOT
    ldr r3, =BEAT_START
    blx r3
9:  bl tc_extras                   @ FS7 / FS8 boxes follow every footswitch change (box_extra.s)
    add sp, #0x2c
    pop {r4, r5, pc}

.equ TC_SET_GET, 0x28e25c71         @ GET_VALUE (ID, out): r0 < 0 for an ID with no value, else the value at out + 4
.equ TC_SET_MODE, 0xf9              @ Global Settings > HXtra XL > MODE Switch (menu_xl.py): 0 FS7 / Hold=MODE, 1 MODE (stock)
tc_mode_stock:                      @ -> r0 1 when the MODE switch is the stock MODE again (no FS7); r0-r3 used
    push {lr}
    sub sp, #12
    movs r0, #TC_SET_MODE
    mov r1, sp
    ldr r3, =TC_SET_GET
    blx r3
    ldr r1, [sp, #4]
    add sp, #12
    pop {lr}
    cmp r0, #0
    blt 1f                          @ a build without the menu: FS7
    cmp r1, #1
    bne 1f
    movs r0, #1
    bx lr
1:  movs r0, #0
    bx lr

.equ TC_SET_TAP, 0xf8               @ Global Settings > Extra Features > TAP in Stomp (menu_xl.py): 0 On, 1 Off
tc_tap_read:                        @ -> r0 1 when FS8 is a plain Stomp switch (TAP in Stomp Off), kept for tc_tap_stomp;
    push {lr}                       @ r0-r3 used. Read on the interface's side only (the apply, a press, a label update):
    sub sp, #12                     @ the beat task reads the kept value (user, 2026-12-03: tap reserved for Preset mode)
    movs r0, #TC_SET_TAP
    mov r1, sp
    ldr r3, =TC_SET_GET
    blx r3
    ldr r1, [sp, #4]
    add sp, #12
    movs r2, #0
    cmp r0, #0
    blt 1f                          @ a build without the menu: COMBO
    cmp r1, #1                      @ (any other value, COMBO: bits left by an old test 79 setting)
    it eq
    moveq r2, #1
1:  adr.w r0, tc_last
    strb r2, [r0, #5]
    mov r0, r2
    pop {pc}

tc_tap_stomp:                       @ -> r0 the kept TAP Switch (1 STOMP); r1-r3 kept
    adr.w r0, tc_last
    ldrb r0, [r0, #5]
    bx lr

.thumb_func
.global tc_state
tc_state:                           @ the beat's "is slot 7 TAP" () -> state: one that says so while slot 7 is the combined switch
    push {r4, lr}
    ldr r3, =GETTER
    blx r3
    ldrb r3, [r0, #SLOT_FN]
    cmp r3, #STOMP
    bne 1f
    mov r4, r0
    bl tc_tap_stomp                 @ (STOMP: the real state, no TAP switch, the beat leaves the LED alone)
    cmp r0, #0
    mov r0, r4
    bne 1f
    adr.w r0, tc_fake
1:  pop {r4, pc}

.equ TC_SNAP_MGR, 0x28d98c35         @ () -> the snapshot manager
.equ TC_LED_PAL, 0x28de0219          @ (assignments, colour index, lit) -> 0x00BBGGRR, the LEDs' palette
.thumb_func
.global tc_colour
tc_colour:                          @ the beat's LED colour (led, colour): the combined switch's blocks' colour instead
    push {r4, r5, r6, lr}
    mov r4, r0
    mov r5, r1
    cmp r0, #SLOT
    bne 9f
    ldr r3, =GETTER
    blx r3
    ldrb r3, [r0, #SLOT_FN]
    cmp r3, #STOMP
    bne 9f
    mov r6, r5                      @ a Command Center Snapshot command on it: that snapshot's colour, lit
    movs r5, #1                     @ (j 1: FS8, box_extra.s)
    bl tc_snap_cmd_idx
    mov r5, r6
    cmp r0, #0
    blt 2f
    mov r6, r0
    ldr r3, =TC_SNAP_MGR
    blx r3
    mov r1, r6
    bl snaps_colour_abs
    cbz r0, 2f
    cmp r0, #0xb
    beq 2f
    mov r6, r0
    ldr r3, =ASSIGN
    blx r3
    mov r1, r6
    movs r2, #1
    ldr r3, =TC_LED_PAL
    blx r3
    mov r5, r0                      @ 0x00BBGGRR, as a block's colour bytes
    b 9f
2:  ldr r3, =ASSIGN
    blx r3
    movs r1, #SLOT
    ldr r3, =NODE
    blx r3
    cbz r0, 9f
    ldrb r5, [r0, #0x21]
    ldrb r1, [r0, #0x22]
    orr.w r5, r5, r1, lsl #8
    ldrb r1, [r0, #0x23]
    orr.w r5, r5, r1, lsl #16
9:  mov r0, r4
    mov r1, r5
    ldr r3, =LED_COLOUR
    pop {r4, r5, r6, lr}
    bx r3

.thumb_func
.global tc_press
tc_press:                           @ the dispatch's Stomp case, tail call (obj, slot)
    push {r4, r5, r6, lr}
    mov r4, r0
    mov r5, r1
    cmp r1, #SLOT
    bne 8f
    adds r3, r0, r1
    ldrb.w r3, [r3, #0x78]          @ pressed (a release toggles only a momentary block: as stock)
    cbz r3, 8f
    ldr r3, =GETTER
    blx r3
    ldrb r3, [r0, #SLOT_FN]
    cmp r3, #STOMP
    bne 8f
    bl tc_tap_read                  @ STOMP: a plain toggle, no tap
    cbnz r0, 8f
    ldr r3, =CLOCK
    blx r3
    adr.w r2, tc_last
    ldr r1, [r2]
    str r0, [r2]
    subs r1, r0, r1
    ldrb r3, [r2, #4]
    ldr r0, =WINDOW
    cmp r1, r0
    bhs 1f
    cmp r3, #2
    it lo
    addlo r3, #1
    b 2f
1:  movs r3, #0
2:  strb r3, [r2, #4]
    cmp r3, #2
    bhs 3f                          @ 0: toggle, 1: toggle back, 2: tap only
    cbz r3, 4f
    bl tc_fs8_snap                  @ a Snapshot command: selecting it again undoes nothing, it only repaints
    cbnz r0, 3f
4:  mov r0, r4
    mov r1, r5
    ldr r3, =TOGGLE
    blx r3
3:  ldr r3, =TAP_CORE
    blx r3
    bl tc_bpm_repaint               @ the tempo shown follows each tap (bpm_xl.s)
    pop {r4, r5, r6, pc}
8:  mov r0, r4
    mov r1, r5
    ldr r3, =TOGGLE
    pop {r4, r5, r6, lr}
    bx r3

.thumb_func
.global tc_hold
tc_hold:                            @ the event handler's Stomp hold path (r6 slot, r8 obj), in place of its ldr r5 and bl
    cmp r6, #SLOT
    bne 8f
    adr.w r2, tc_last
    ldrb r3, [r2, #4]
    ldrb r1, [r2, #5]               @ STOMP: its press always toggled them
    cbz r1, 0f
    movs r3, #0
0:  movs r1, #0
    str r1, [r2]                    @ the next press starts a new run
    movs r1, #2
    strb r1, [r2, #4]
    cbnz r3, 1f                     @ this press toggled the blocks: back as they were
    bl tc_fs8_snap                  @ but not a Snapshot command: its select again would repaint the main view over the tuner
    cbnz r0, 1f
    mov r0, r8
    mov r1, r6
    ldr r3, =TOGGLE
    blx r3
1:  movs r0, #4
    ldr r3, =VIEW_IS
    blx r3
    cbnz r0, 2f
    ldr r3, =TUNER
    blx r3
2:  ldr r3, =HOLD_DONE
    bx r3
8:  ldr r5, =HOLD_TABLE
    ldr r3, =HOLD_ASSIGN
    blx r3
    ldr r3, =HOLD_BACK
    bx r3

tc_fs8_snap:                        @ () -> r0 1 when FS8 (CC slot 13) holds a Snapshot command; r1-r3 and r12 used
    push {r5, lr}
    movs r5, #1
    bl tc_snap_cmd_idx
    mvns r0, r0                     @ -1 -> 0
    it ne
    movne r0, #1
    pop {r5, pc}

.ltorg
.balign 4
tc_last:                            @ the last press (us), then the run's count, then the TAP Switch kept (tc_tap_read)
    .word 0
    .word 0
tc_fake:                            @ a footswitch state whose slot 7 reads TAP
    .space SLOT_FN
    .byte 1
    .space 32 - SLOT_FN - 1

.include "box_grid.s"
.include "long_press.s"
.include "snaps.s"
.include "preset_keys.s"
.include "dsp_meter_xl.s"
.include "metronome_xl.s"
.include "snap_cam.s"

.balign 4
tc_mcodes:                          @ (build_tap.py model_codes: the user's codes, by model ID; box_chain.s tc_model_code)
.include "model_codes.inc"          @ last, read by a literal: in the middle of the data its 2 KB pushed tc_play_on and
                                    @ its neighbours past adr.w's 4 KB, which the assembler wraps silently (test 202)
