@ flash.s - a confirmation when a hold toggles a virtual footswitch (long_press.s lp_toggle_cc: FS1..FS6's holds, the
@ blocks on MIDI CC 20..25 = FS9..FS14; user, 2026-12-02): the physical switch's LED blinks 5 times in the effect's
@ LED colour (bright: on; dim: off), then gets its own state back; the box's bar (box_ear.s) shows the new state at once.
@ (Tests 133..157: 3 quick LED blinks, a still tile; 158: the tile only; 159 / 160: both, together; 172, user
@ 2026-12-03: the bar says it all on the screen, the tile gone, the LED kept.)
@ The clock: the LED task's 1 ms sleep (build_tap.py LED_TICK -> tc_tick), which sets the LED at each blink step, and
@ at the end gives the LED back (the state noted before, unless the stock code set it since: then its own). A snapshot
@ change ends it at once (tc_flash_check, from tc_ear_update). Nothing of the flash takes a lock of the UI from the
@ tick (test 139: a preset change froze the unit). Included by box_grid.s.

.equ FL_CLOCK,   0x28da93ad         @ () -> µs
.equ FL_SLEEP,   0x28e2aee1         @ (µs): the LED task's sleep, which tc_tick takes the place of
.equ LED_MODE,   0x28dbb36d         @ (led, mode): 0 off, 1 on, 2 blink
.equ LED_CAT,    0x28dbaf15         @ (block category, lit) -> its LED colour, 3 bytes (0x00BBGGRR as LED_COLOUR takes it)
.equ LED_RGB,    0x281f55f8         @ the LEDs' colours, 3 bytes each (LED_COLOUR's store), and their modes (LED_MODE's)
.equ LED_MODES,  0x281f561c
.equ FL_LED_NONE, 0x17              @ a category with no LED colour of its own (as 0x28dd8484 asks)
.equ FL_PERIOD_US, 400000           @ a blink: 250 ms lit, 150 ms dark
.equ FL_LIT_US,  250000
.equ FL_BLINKS_US, 2000000          @ 5 blinks
.equ FL_NONE_RGB, 0xb4b4b4
@ fl_data: +0 running, +1 the LED's phase (0xff: none set yet), +2 cancelled (a snapshot change), +3 the slot (LED),
@ +7 the snapshot at the start, +8 the start (µs), +12 the LED colour, +16 the LED's own colour, +20 the colour the
@ blink set last, +24 the LED's own mode
.equ FL_SZ,     28

.thumb_func
.global tc_tick
tc_tick:                            @ the LED task's sleep (r0 1000 µs): first the blink's clock
    push {r0, r4, r5, lr}
    bl hb_tick                      @ the hold's indicator: a repaint now and then while a hold is under way (box_ear.s)
    bl vg_tick                      @ the Stomp DXL settings kept (vs_guard.s, test 300)
    adr.w r4, fl_data
    ldrb r0, [r4]
    cbz r0, 9f
    ldrb r0, [r4, #2]
    cbnz r0, 4f                     @ cancelled
    ldr r3, =FL_CLOCK
    blx r3
    ldr r1, [r4, #8]
    subs r5, r0, r1                 @ r5 the time since the start (µs)
    ldr r1, =FL_BLINKS_US
    cmp r5, r1
    bhs 4f                          @ the time over
    ldr r1, =FL_PERIOD_US           @ the blink: lit the first FL_LIT_US of each period, dark the rest
    udiv r0, r5, r1
    mls r0, r0, r1, r5
    ldr r1, =FL_LIT_US
    cmp r0, r1
    ite lo
    movlo r5, #0
    movhs r5, #1
    ldrb r1, [r4, #1]
    cmp r5, r1
    beq 9f
    bl fl_led_seen                  @ the LED: its own state noted (first, or the stock code set it since the last step)
    strb r5, [r4, #1]
    ldr r1, [r4, #12]               @ (lit: the category's colour, its lowest bit flipped; dark: almost black, 1: never a
    eor r1, r1, #1                  @ colour the stock code sets, so that a stock change is always seen: audit, test 143)
    cmp r5, #0
    it ne
    movne r1, #1
    str r1, [r4, #20]
    ldrb r0, [r4, #3]
    ldr r3, =LED_COLOUR
    blx r3
    ldrb r0, [r4, #3]
    movs r1, #1
    ldr r3, =LED_MODE
    blx r3
    b 9f
4:  bl fl_led_back                  @ over or cancelled: the LED back
    movs r0, #0
    strb r0, [r4]
    strb r0, [r4, #2]
9:  pop {r0, r4, r5, lr}
    ldr r12, =FL_SLEEP
    bx r12

fl_led_now:                         @ (r4 fl_data) -> r1 the LED's colour now, r2 its mode; r0 the LED
    ldrb r0, [r4, #3]
    ldr r2, =LED_RGB
    add.w r3, r0, r0, lsl #1
    add r2, r3
    ldrh r1, [r2]
    ldrb r2, [r2, #2]
    orr r1, r1, r2, lsl #16
    ldr r3, =LED_MODES
    ldrb r2, [r3, r0]
    bx lr

fl_led_seen:                        @ (r4): before a blink step, the LED's own state noted when it is not the blink's (the
    push {lr}                       @ first step, or the stock code set it since)
    bl fl_led_now
    ldrb r3, [r4, #1]
    cmp r3, #0xff
    beq 1f
    ldr r3, [r4, #20]
    cmp r1, r3
    bne 1f
    cmp r2, #1
    beq 9f
    b 2f                            @ the blink's colour, another mode: only the mode is the stock's (the colour noted
1:  str r1, [r4, #16]               @ before kept: audit 2026-12-05)
2:  strb r2, [r4, #24]
9:  pop {pc}

fl_led_back:                        @ (r4): the LED's own state set again, unless the stock code set it since the blink's
    push {lr}                       @ last step (a snapshot or preset change: its state then is the right one)
    ldrb r3, [r4, #1]
    cmp r3, #0xff
    beq 9f
    bl fl_led_now
    ldr r3, [r4, #20]
    cmp r1, r3
    bne 9f
    cmp r2, #1
    bne 9f
    ldr r1, [r4, #16]
    ldr r3, =LED_COLOUR
    blx r3
    ldrb r0, [r4, #3]
    ldrb r1, [r4, #24]
    ldr r3, =LED_MODE
    blx r3
9:  pop {pc}

tc_flash_start:                     @ (slot 0..6, on, block or -1, 1: parameters only): lp_toggle_cc just set the virtual
    push {r4, r5, r6, r7, r8, lr}   @ footswitch's blocks (or only parameters: Max / Min)
    sub sp, #8
    cmp r0, #8                      @ FS1..FS8 (FS7 / FS8 with their Hold set to FS15 / FS16: test 176)
    bhs 9f
    adds r3, r2, #1
    beq 9f
    mov r5, r0
    mov r6, r1
    mov r7, r2
    bl tc_grid
    cmp r0, #0
    beq 9f
    adr.w r4, fl_data
    ldrb r0, [r4]                   @ a flash still running (a hold during another's): its LED back first, before the widget
    cbz r0, 6f                      @ lock (the LED lock under the widget lock: the order of the test 139 freeze)
    movs r0, #0
    strb r0, [r4]
    bl fl_led_back
6:  ldr r3, =LOCK
    blx r3
    mov r0, r5                      @ its bar to the new state at once (box_ear.s, test 167)
    mov r1, r6
    bl tc_ear_set_state
    mov r0, r5                      @ and its word, ON / OFF or MAX / MIN (box_ear.s, build D, test 298)
    mov r1, r6
    bl hb_word_set
    mov r0, r5                      @ its category: the bar's (its picture EAR_ID + 2 + category; grey, none: out of range).
    bl tc_ear_hold_c                @ (test 174, user: a Pitch's bar violet, its blinks blue: the block lp_toggle_cc passed
    movw r1, #EAR_ID + 2            @ was another of the twin's, a Modulation's LED colour)
    sub.w r8, r0, r1
    mov r0, r8                      @ the LED colour: the category's, lit when it went on
    cmp r0, #EAR_CATS
    it hs
    movhs r0, #FL_LED_NONE
    mov r1, r6
    ldr r3, =LED_CAT
    blx r3
    ldrh r1, [r0]
    ldrb r2, [r0, #2]
    orr r1, r1, r2, lsl #16
    str r1, [r4, #12]
    ldr r3, =SNAP_MANAGER           @ the snapshot it started in (a change ends it)
    blx r3
    bl snaps_cur_abs
    strb r0, [r4, #7]
    strb r5, [r4, #3]               @ the LED: its slot, no step set yet
    movs r0, #0xff
    strb r0, [r4, #1]
    movs r0, #0
    strb r0, [r4, #2]
    ldr r3, =FL_CLOCK
    blx r3
    str r0, [r4, #8]
    movs r0, #1                     @ running: tc_tick blinks from now
    strb r0, [r4]
    bl fl_mark_all                  @ every box painted again with the repaint below (test 175, user: FS6's hold blacked the
    ldr r3, =UNLOCK                 @ foot of FS4's box; the tile's paints used to mark them all)
    blx r3
    movs r0, #1                     @ a repaint shows the bar's new state (test 173: a parameter's changes nothing else on
    movs r1, #0                     @ the screen, so its bar waited for the next repaint; the main view, list B)
    ldr r3, =REDRAW
    blx r3
9:  add sp, #8
    pop {r4, r5, r6, r7, r8, pc}

tc_flash_check:                     @ (): a snapshot change ends the flash at once (the label update, tc_ear_update)
    push {r4, lr}
    adr.w r4, fl_data
    ldrb r0, [r4]
    cbz r0, 9f
    ldr r3, =SNAP_MANAGER
    blx r3
    bl snaps_cur_abs
    ldrb r1, [r4, #7]
    cmp r0, r1
    beq 9f
    movs r0, #1                     @ the tick gives the LED back
    strb r0, [r4, #2]
9:  pop {r4, pc}

fl_mark_box:                        @ r0 a box (0..5; the extra boxes 6, 7): its picture and texts marked to be painted
    push {r4, lr}
    bl tc_ear_nodes                 @ (box_ear.s)
    mov r4, r0
    ldr r0, [r4]
    bl bdg_mark
    ldr r0, [r4, #4]
    bl bdg_mark
    ldr r0, [r4, #8]
    bl bdg_mark
    ldr r0, [r4, #12]
    bl bdg_mark
    pop {r4, pc}

fl_mark_all:                        @ (): every box marked to be painted (the 6 and the 2 extra ones), its picture and texts:
    push {r4, lr}                   @ painted together, as the stock does, no text's erase is left on a box not painted
    movs r4, #0
1:  mov r0, r4
    bl fl_mark_box
    adds r4, #1
    cmp r4, #8
    blo 1b
    pop {r4, pc}

tc_cat_colour:                      @ r0 block category -> r0 its box colour, grey (FL_NONE_RGB) out of the table; r1 used
    sub.w r1, r0, #EAR_SNAP_CAT     @ (test 308) a cycle's bar, 32 + a snapshot: its colour (the tile's, box_badge.s
    cmp r1, #8                      @ tc_bar_rgb), grey for none; r0-r3, r12 used then
    bhs 2f
    push {r4, lr}
    mov r4, r1
    ldr r3, =SNAP_MANAGER
    blx r3
    mov r1, r4
    bl snaps_colour_abs
    pop {r4, lr}
    subs r0, #1
    cmp r0, #CAM_COLOURS
    bhs 1f
    b tc_bar_rgb_of
2:  cmp r0, #EAR_CATS               @ (box_ear.s's bars: tc_cat_rgb is out of an adr.w's reach from there)
    bhs 1f
    adr.w r1, tc_cat_rgb
    ldr.w r0, [r1, r0, lsl #2]
    bx lr
1:  ldr r0, =FL_NONE_RGB
    bx lr

.ltorg
.balign 4
tc_cat_rgb:                         @ block category 0..23 -> its box colour 0xRRGGBB (build_tap.py, camera.cat_colours)
.include "cat_rgb.inc"
fl_data:
    .space FL_SZ
