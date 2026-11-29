@ long_press.s - HX Stomp XL, Stomp mode: long press on FS1..FS7 (slots 0..6; TAP keeps its tuner hold) as HXtra's
@ long_press.s on the Stomp: a latching stomp switch with no looper has its press held back; a click (a release before
@ the 1 s hold) replays press and release, so its blocks toggle on release; a hold toggles virtual footswitch FS9..FS15:
@ the blocks whose Bypass Assign > MIDI In is CC 20..26, to the opposite of the first one's state. Included by
@ tap_combo.s; build_tap.py puts a b.w to lp_entry at the event handler 0x28dd9c08.

.equ LP_PRESS, 1
.equ LP_RELEASE, 2
.equ LP_CLICK, 3
.equ LP_HOLD, 5
.equ LP_FS1_CODE, 0x11              @ slots 0..9 are key codes 0x11..0x1a
.equ LP_TOUCH_CODE, 9               @ codes 9..0x10: touches on slots 0..7
.equ LP_SLOTS, 7                    @ FS1..FS6 and MODE (FS7); TAP (slot 7) is the combined switch
.equ LP_PRESSED, 0x78               @ the handler's object: slot k pressed at +0x78 + k
.equ LP_TOUCHED, 0x82               @ and touched at +0x82 + k
.equ LP_CC, 20                      @ FS9's MIDI CC: FS9..FS14 are CC 20..25
.equ LP_MODE_SLOT, 6                @ FS7: its hold is the stock MODE switch (function 9, FS Mode>), not a virtual FS
.equ LP_VIRTUAL, 6                  @ virtual footswitches: the holds of FS1..FS6
.equ LP_FS_MODE, 9                  @ the MODE switch's function: the next footswitch mode, on the release
.equ LP_SETTER, 0x28dddb6d          @ (state, slot, function)
.equ LP_DISPATCH, 0x28dd9505        @ (obj, slot): a footswitch's function
.equ LP_SNAPSHOT_K, 0xd             @ functions 0xd / 0xe: select snapshot k (dispatch cases 13, 14)
.ifndef LP_PROBE
.equ LP_PROBE, 0                    @ build_tap.py --probe sets 1 (box_map_n.inc)
.endif
.equ HANDLER_BODY, 0x28dd9c0d       @ the stock handler past its push.w, which lp_stock runs first
.equ CONTROLLERS, 0x28d98c1d        @ () -> the parameter controllers: +4 their lock, 64 nodes of 0x48 bytes from +0xdc
.equ CTRL_LOCK, 0x28e2ae81
.equ CTRL_UNLOCK, 0x28e2aef9
.equ CTRL_NODES, 0xdc
.equ MIDI_CC_KIND, 0xb              @ the XL's MIDI CC controller (the Stomp's is 8)
.equ CC_SET, 0x28de40d1             @ (controllers, kind, number, value 0.0..1.0): as a received MIDI CC
.equ TONE, 0x28d95249               @ () -> the tone
.equ BYPASS_OF, 0x28e0a825          @ (tone, block, &bypassed): 0xff left for no block
.equ MOMENTARY, 0x28de05ad          @ (assignments, footswitch) -> 1 when its blocks are momentary
.equ WLOCK, 0x28e2ad41              @ the widget lock, as the stock press walks a footswitch's list under it
.equ MEMSET, 0x28e2afb9
.equ BLOCK_INFO, 0x28e162bd         @ (tone, block, info) -> < 0 when none; the preset model ID at info + 1
.equ IS_LOOPER, 0x28ded7c1
.equ IS_SHUFFLING_LOOPER, 0x28ded7d1
.equ LP_INFO, 0x34

.thumb_func
.global lp_entry
lp_entry:                           @ the footswitch event handler (event, obj), in place of its push.w
    adr.w r2, lp_stock
    adds r2, #1                     @ Thumb
    b lp_event

lp_stock:                           @ the stock handler: its push.w, then the rest of it
    push.w {r4, r5, r6, r7, r8, r9, lr}
    ldr r12, =HANDLER_BODY
    bx r12

lp_event:                           @ r0 event {1, code, -, -, type}, r1 the handler's object, r2 the stock handler
    push {r4, r5, r6, r7, r8, lr}
    mov r4, r0
    mov r5, r1
    mov r6, r2
.if LP_PROBE
    bl lp_probe
.endif
    ldrb r0, [r4]
    cmp r0, #1
    bne lp_pass
    ldrb r7, [r4, #1]
    subs r7, #LP_FS1_CODE
    cmp r7, #LP_SLOTS
    bhs lp_touch
    adr.w r8, lp_pending
    ldr r0, [r4, #4]
    cmp r0, #LP_PRESS
    beq lp_press
    cmp r0, #LP_CLICK
    beq lp_click
    cmp r0, #LP_HOLD
    bne lp_pass
    ldrb.w r0, [r8, r7]
    cmp r0, #0
    beq lp_pass
    movs r0, #0
    strb.w r0, [r8, r7]
    add.w r1, r5, r7                @ its touch hold, after this one, would ask "Assign block to FS?" in the Edit view
    strb.w r0, [r1, #LP_TOUCHED]
    cmp r7, #LP_MODE_SLOT
    beq lp_mode
    mov r0, r7
    bl lp_toggle_cc
    b lp_out
lp_mode:                            @ the MODE footswitch held (r7): the stock MODE switch's function, as its release would
    ldr r3, =GETTER                 @ run it, then its own function again if the mode did not change
    blx r3
    add.w r0, r0, r7, lsl #1
    ldrb.w r8, [r0, #4]             @ its function (Stomp, or a snapshot HX Edit gave it), put back after
    ldr r3, =GETTER
    blx r3
    mov r1, r7
    movs r2, #LP_FS_MODE
    ldr r3, =LP_SETTER
    blx r3
    mov r0, r5
    mov r1, r7
    ldr r3, =LP_DISPATCH
    blx r3
    ldrb.w r0, [r5, #0x4d]
    cmp r0, #0
    bne lp_out                      @ another mode: its apply set the switches
    ldr r3, =GETTER
    blx r3
    mov r1, r7
    mov r2, r8
    ldr r3, =LP_SETTER
    blx r3
    b lp_out
lp_press:
    mov r0, r7
    bl lp_eligible
    strb.w r0, [r8, r7]
    cmp r0, #0
    beq lp_pass
    b lp_out
lp_click:
    ldrb.w r0, [r8, r7]
    cmp r0, #0
    beq lp_pass
    movs r0, #0
    strb.w r0, [r8, r7]
    add.w r0, r7, #LP_FS1_CODE
    bl lp_replay
    b lp_out
lp_touch:                           @ a touch hold of a slot whose press is held back: dropped
    adds r7, #LP_FS1_CODE - LP_TOUCH_CODE
    cmp r7, #LP_SLOTS
    bhs lp_pass
    ldr r0, [r4, #4]
    cmp r0, #LP_HOLD
    bne lp_pass
    adr.w r8, lp_pending
    ldrb.w r0, [r8, r7]
    cmp r0, #0
    bne lp_out
lp_pass:
    mov r0, r4
    mov r1, r5
    blx r6
lp_out:
    pop {r4, r5, r6, r7, r8, pc}

lp_replay:                          @ r0 a key code: its press, then its release, through the stock handler (r5 its object, r6 it)
    push {r4, lr}
    sub sp, #8
    movs r1, #1
    strb r1, [sp]
    strb r0, [sp, #1]
    movs r1, #0
    strh r1, [sp, #2]
    movs r1, #LP_PRESS
    str r1, [sp, #4]
    mov r0, sp
    mov r1, r5
    blx r6
    movs r1, #LP_RELEASE
    str r1, [sp, #4]
    mov r0, sp
    mov r1, r5
    blx r6
    add sp, #8
    pop {r4, pc}

lp_eligible:                        @ r0 slot (r5 the handler's object) -> r0 1 when its press is held back for a hold
    push {r4, lr}
    mov r4, r0
    ldrb.w r0, [r5, #0x4d]          @ Stomp mode only
    cbnz r0, 8f
    ldr r3, =GETTER
    blx r3
    add.w r0, r0, r4, lsl #1
    ldrb r0, [r0, #4]
    cmp r0, #STOMP
    beq 1f
    cmp r0, #LP_SNAPSHOT_K          @ a footswitch HX Edit assigned a snapshot to (the setter turns Stomp into 0xd)
    beq 1f
    cmp r0, #LP_SNAPSHOT_K + 1
    bne 8f
1:  cmp r4, #LP_MODE_SLOT           @ FS7: always held back, so its hold reaches MODE (a looper or momentary block on it
    beq 2f                          @ then toggles on the click); with MODE (stock) set, slot 6 is MODE again, not Stomp
    mov r0, r4
    bl lp_hosts_looper              @ bit 0 a looper, bit 1 any block
    tst r0, #1
    bne 8f
    tst r0, #2                      @ only commands (a Command Center snapshot, say): its momentary flag is set (probe:
    beq 2f                          @ "F02 M1") but a replayed press + release does as a tap would; blocks stay out
    ldr r3, =ASSIGN
    blx r3
    mov r1, r4                      @ slot k is footswitch k for k = 0..6 (slot table, tap_combo / build)
    ldr r3, =MOMENTARY
    blx r3
    cbnz r0, 8f                     @ momentary blocks toggle on the release too: a held-back press would break them
2:  movs r0, #1
    pop {r4, pc}
8:  movs r0, #0
    pop {r4, pc}

lp_hosts_looper:                    @ r0 footswitch -> r0 1 when a looper is among its blocks (it latches on the press)
    push {r4, r5, r6, r7, lr}
    sub sp, #LP_INFO
    mov r4, r0
    movs r7, #0
    ldr r3, =WLOCK
    blx r3
    ldr r3, =ASSIGN
    blx r3
    add.w r6, r0, r4, lsl #5
    adds r6, #0x20                  @ footswitch k's list head, as 0x28ddfb70 finds it
    mov r5, r6
1:  ldr r5, [r5]
    cmp r5, r6
    beq 3f
    ldrb r0, [r5, #9]
    cmp r0, #1                      @ a block's node
    bne 1b
    orr r7, r7, #2
    mov r0, sp
    movs r1, #0
    movs r2, #LP_INFO
    ldr r3, =MEMSET
    blx r3
    ldr r3, =TONE
    blx r3
    ldr r1, [r5, #0xc]
    mov r2, sp
    ldr r3, =BLOCK_INFO
    blx r3
    cmp r0, #0
    blt 1b
    ldrh.w r0, [sp, #1]
    ldr r3, =IS_LOOPER
    blx r3
    cbnz r0, 2f
    ldrh.w r0, [sp, #1]
    ldr r3, =IS_SHUFFLING_LOOPER
    blx r3
    cmp r0, #0
    beq 1b
2:  orr r7, r7, #1
3:  ldr r3, =UNLOCK
    blx r3
    mov r0, r7
    add sp, #LP_INFO
    pop {r4, r5, r6, r7, pc}

lp_toggle_cc:                       @ r0 slot 0..6: the blocks on MIDI CC 20 + r0 to the opposite of the first one's state
    push {r4, r5, r6, r7, r8, lr}
    sub sp, #8
    mov r8, r0
    add.w r4, r0, #LP_CC
    ldr r3, =CONTROLLERS
    blx r3
    mov r5, r0
    adds r0, r5, #4
    ldr r3, =CTRL_LOCK
    blx r3
    mvn r6, #0                      @ the first block on the CC, -1 for none
    add.w r3, r5, #CTRL_NODES
    movs r2, #64
1:  ldrb r1, [r3, #0x44]
    cmp r1, #0x40                   @ a free node
    beq 2f
    ldrb r1, [r3, #0x28]
    cmp r1, #2                      @ a bypass assignment
    bne 2f
    ldrb r1, [r3, #0x10]
    cmp r1, #MIDI_CC_KIND
    bne 2f
    ldr r1, [r3, #0x14]
    cmp r1, r4
    bne 2f
    ldr r6, [r3, #0x2c]
    b 3f
2:  adds r3, #0x48
    subs r2, #1
    bne 1b
3:  adds r0, r5, #4
    ldr r3, =CTRL_UNLOCK
    blx r3
    movs r7, #0xff
    strb r7, [sp]
    adds r0, r6, #1
    beq 4f
    ldr r3, =TONE
    blx r3
    mov r1, r6
    mov r2, sp
    ldr r3, =BYPASS_OF
    blx r3
    ldrb r7, [sp]
4:  adr.w r3, lp_latched
    cmp r7, #0xff
    bne 5f
    ldrb.w r7, [r3, r8]             @ no block to read: the last state sent, flipped
    eor r7, r7, #1
5:  strb.w r7, [r3, r8]             @ r7 1: they are bypassed, so turn them on
    mov r0, r5
    movs r1, #MIDI_CC_KIND
    mov r2, r4
    movs r3, #0
    cmp r7, #0
    it ne
    movtne r3, #0x3f80              @ 1.0f
    ldr.w r12, =CC_SET
    blx r12
    add sp, #8
    pop {r4, r5, r6, r7, r8, pc}

.if LP_PROBE
@ Diagnostic: every key event of a footswitch shows in the preset name's place: "C<code> T<type> F<function>
@ M<momentary> L<looper> S<Stomp mode>", e.g. "C13T1F02M0L0S1" (hex code and function).
.equ NAME_TEXT, VIEW + 0xacc        @ the preset name: text widget, its 0x11-byte buffer at +0x30
lp_probe:                           @ (r4 event, r5 object)
    push {r4, r5, r6, r7, r8, lr}
    ldrb r0, [r4]
    cmp r0, #1
    bne 9f
    ldrb r6, [r4, #1]               @ code
    cmp r6, #LP_TOUCH_CODE
    blo 9f
    adr.w r7, lp_probe_text
    movs r0, #'C'
    strb r0, [r7]
    mov r0, r6
    adds r1, r7, #1
    bl lp_hex2
    movs r0, #'T'
    strb r0, [r7, #3]
    ldr r0, [r4, #4]
    adds r0, #'0'
    strb r0, [r7, #4]
    movs r0, #0
    strb r0, [r7, #5]
    subs r6, #LP_FS1_CODE
    cmp r6, #8
    bhs 8f
    movs r0, #'F'
    strb r0, [r7, #5]
    ldr r3, =GETTER
    blx r3
    add.w r0, r0, r6, lsl #1
    ldrb r0, [r0, #4]
    adds r1, r7, #6
    bl lp_hex2
    movs r0, #'M'
    strb r0, [r7, #8]
    ldr r3, =ASSIGN
    blx r3
    mov r1, r6
    ldr r3, =MOMENTARY
    blx r3
    adds r0, #'0'
    strb r0, [r7, #9]
    movs r0, #'L'
    strb r0, [r7, #10]
    mov r0, r6
    bl lp_hosts_looper
    adds r0, #'0'
    strb r0, [r7, #11]
    movs r0, #'S'
    strb r0, [r7, #12]
    ldrb.w r0, [r5, #0x4d]
    adds r0, #'0'
    strb r0, [r7, #13]
    movs r0, #0
    strb r0, [r7, #14]
8:  ldr r8, =NAME_TEXT              @ into the name's own buffer, then the setter marks it to repaint
    add.w r0, r8, #0x30
    mov r1, r7
    ldr r3, =STRCPY
    blx r3
    mov r0, r8
    add.w r1, r8, #0x30
    movs r2, #0x11
    ldr r3, =TEXT_BUF
    blx r3
    movs r0, #1
    movs r1, #0
    ldr r3, =REDRAW
    blx r3
9:  pop {r4, r5, r6, r7, r8, pc}

lp_hex2:                            @ (byte r0, to r1): two hex digits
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
.endif

@ The virtual footswitches by name, from HXtra's long_press.s (lp_cc_text, lp_label): where a CC's number is shown
@ ("CC" then itoa's digits) in Bypass Assign's MIDI In knob (redraw 0x28dbe73e, knob refresh 0x28dbed7a) and Controller
@ Assign's CC# (0x28d926fc), CC 20..26 read FS9..FS15; and Bypass Assign's MIDI In knob is then labelled "FootswIn"
@ (its label calls 0x28dbe74e, 0x28dbed8a; node in r5 / r4, its CC at +0x14).
.equ LP_ITOA, 0x28dadf09            @ (number, buffer)
.equ LP_KNOB_LABEL, 0x28dc9511      @ (knob, text)

.thumb_func
.global lp_itoa_fs
lp_itoa_fs:                         @ in place of those bl itoa (CC, buffer + 2): the digits, then FSn over "CC..."
    push {r0, r1, r4, lr}
    ldr r3, =LP_ITOA
    blx r3
    pop {r0, r1}
    subs r0, #LP_CC
    cmp r0, #LP_VIRTUAL - 1
    bhi 9f
    subs r1, #2
    movs r2, #'F'
    strb r2, [r1]
    movs r2, #'S'
    strb r2, [r1, #1]
    adds r0, #9                     @ FS9..FS14
    movs r3, #0
    cmp r0, #10
    bhs 1f
    adds r0, #'0'
    strb r0, [r1, #2]
    strb r3, [r1, #3]
    pop {r4, pc}
1:  movs r2, #'1'
    strb r2, [r1, #2]
    adds r0, #'0' - 10
    strb r0, [r1, #3]
    strb r3, [r1, #4]
9:  pop {r4, pc}

.thumb_func
.global lp_label_redraw
lp_label_redraw:                    @ Bypass Assign's redraw: the MIDI In node in r5
    mov r2, r5
    b lp_label
.thumb_func
.global lp_label_refresh
lp_label_refresh:                   @ its knob refresh: the node in r4
    mov r2, r4
lp_label:                           @ (knob, "MIDI In", node or 0): FS9..FS14 read "FootswIn"
    cbz r2, 9f
    ldr r3, [r2, #0x14]
    subs r3, #LP_CC
    cmp r3, #LP_VIRTUAL - 1
    bhi 9f
    adr.w r1, lp_footsw_in
9:  ldr r3, =LP_KNOB_LABEL
    bx r3

.ltorg
.balign 4
lp_footsw_in:
    .asciz "FootswIn"
.balign 4
.if LP_PROBE
lp_probe_text:
    .space 20
.endif
lp_pending:                         @ per slot 0..6: its press was held back
    .space 8
lp_latched:                         @ per virtual footswitch: 1 when the last value sent turned its blocks on
    .space 8
