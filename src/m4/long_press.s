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
.equ LP_WUNLOCK, 0x28e2adf1
.equ LP_CLOCK, 0x28da93ad           @ () -> µs (box_ear.s HB_CLOCK)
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
    bl lp_nslots                    @ (TAP, slot 7, too with FS8 Hold FS16: test 176)
    cmp r7, r0
    bhs lp_touch
    adr.w r8, lp_pending
    ldr r0, [r4, #4]
    cmp r0, #LP_PRESS
    beq lp_press
    cmp r0, #LP_CLICK
    beq lp_click
    cmp r0, #LP_RELEASE
    beq lp_release
    cmp r0, #LP_HOLD
    bne lp_pass
    ldrb.w r0, [r8, r7]
    cmp r0, #0
    beq lp_pass
    movs r0, #0
    strb.w r0, [r8, r7]
    add.w r1, r5, r7                @ its touch hold, after this one, would ask "Assign block to FS?" in the Edit view
    strb.w r0, [r1, #LP_TOUCHED]
    adr.w r0, lp_cancel_off         @ (test 321, user) Cancel Time Off: the action at the hold, as before test 311
    ldrb r0, [r0]
    cbz r0, 2f
    mov r0, r7
    bl hb_clear
    b lp_act
2:  ldr r3, =LP_CLOCK               @ (test 311, user: a cancel zone, every hold) its action waits for the release: armed
    blx r3                          @ now; its indicator (box_ear.s hb_live) goes on, emptying in grey
    orr r0, r0, #1
    adr.w r1, lp_armed
    str.w r0, [r1, r7, lsl #2]
    b lp_out
lp_release:                         @ (test 311) a release: a hold armed on it, its action now, unless HOLD_CANCEL_US have
    adr.w r1, lp_armed              @ gone since (the cancel zone: nothing); the release passes on, as after a hold before
    ldr.w r0, [r1, r7, lsl #2]
    cmp r0, #0
    beq lp_pass
    push {r0, r1}
    ldr r3, =LP_CLOCK
    blx r3
    pop {r1, r2}
    subs r0, r0, r1                 @ r0 its age
    movs r1, #0
    str.w r1, [r2, r7, lsl #2]
    push {r0, r1}
    mov r0, r7                      @ the hold's indicator ends (box_ear.s hb_*)
    bl hb_clear
    pop {r0, r1}
    bl lp_cancel_r1
    cmp r0, r1
    bhs lp_pass
lp_act:
    mov r0, r7                      @ (test 305) a switch that cycles: the previous snapshot
    bl cy_hold
    cmp r0, #0
    bne lp_done
    cmp r7, #LP_MODE_SLOT
    bne 1f
    adr.w r0, lp_vfs                @ FS7 Hold Mode: the MODE switch; FS15: its virtual footswitch, as FS1..FS6's
    ldrb r0, [r0]
    tst r0, #1
    beq lp_mode
1:  mov r0, r7
    bl lp_toggle_cc
    b lp_done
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
    bne lp_done                     @ another mode: its apply set the switches (test 311: on the release, which passes on)
    ldr r3, =GETTER
    blx r3
    mov r1, r7
    mov r2, r8
    ldr r3, =LP_SETTER
    blx r3
lp_done:                            @ the action over: a release passes on; a hold (Cancel Time Off, test 321) is taken
    ldr r0, [r4, #4]
    cmp r0, #LP_HOLD
    beq lp_out
    b lp_pass
lp_press:
    adr.w r0, lp_armed              @ (test 311) a hold left armed (a release missed): dropped
    movs r1, #0
    str.w r1, [r0, r7, lsl #2]
    mov r0, r7                      @ its hold's word (ON / OFF, MAX / MIN) ended (test 303, user)
    bl hb_word_cancel
    mov r0, r7                      @ (test 305) a switch that cycles: the snapshot its hold would call, + 1 (0 none), for
    bl cy_target                    @ Play View's band (box_badge.s cy_band) and box_ear.s hb_note
    adds r0, #1
    adr.w r1, cy_tgt
    strb r0, [r1, r7]
    mov r0, r7                      @ (a time left by a race with the key task cleared)
    bl hb_clear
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
    mov r0, r7                      @ released before the hold: its indicator ends
    bl hb_clear
    add.w r0, r7, #LP_FS1_CODE
    bl lp_replay
    b lp_out
lp_touch:                           @ a touch hold of a slot whose press is held back: dropped
    adds r7, #LP_FS1_CODE - LP_TOUCH_CODE
    bl lp_nslots
    cmp r7, r0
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

@ Hold = previous snapshot (test 305; user's design 2026-12-07, choices 2026-12-10): on FS1..FS6 whose Snapshot command
@ cycles (box_ear.s tc_ear_multi: two snapshots or more over the preset's snapshots), a click calls the next one as
@ stock (the right corner), a hold the previous one: in the cycle, the snapshot whose entry calls the current one;
@ from a snapshot out of the cycle, the one whose entry calls T, the click's target (the left corner). The virtual
@ twin is ignored there (no bar: tc_ear_hold). Several: the lowest number.
cy_target:                          @ (k 0..5) -> r0 the hold's snapshot 0..7, or -1
    push {r4, r5, r6, r7, r8, lr}
    mov r4, r0
    cmp r4, #LP_VIRTUAL
    bhs 8f
    bl tc_ear_multi
    cbz r0, 8f
    mov r0, r4                      @ (test 309, user) a cycle of two, the current one in it: the hold would call what the
    bl ear_two_in                   @ click does; none, the hold its twin's again (box_ear.s)
    cbnz r0, 8f
    ldr r3, =SNAP_MANAGER
    blx r3
    mov r5, r0                      @ r5 the manager
    adds r1, r4, #6
    bl snaps_fs_set
    mov r6, r0                      @ r6 the cycle
    mov r0, r5
    bl snaps_cur_abs
    mov r7, r0                      @ r7 the base: the current one, in the cycle
    lsr.w r0, r6, r7
    tst r0, #1
    bne 1f
    mov r0, r5                      @ out of it: T, the click's target
    adds r1, r4, #6
    mov r2, r7
    bl snaps_fs_val
    subs r7, r0, #3
    cmp r7, #8
    bhs 8f
1:  mov.w r8, #0
2:  lsr.w r0, r6, r8
    tst r0, #1
    beq 3f
    cmp r8, r7
    beq 3f
    mov r0, r5
    adds r1, r4, #6
    mov r2, r8
    bl snaps_fs_val
    subs r0, #3
    cmp r0, r7
    beq 4f
3:  add.w r8, r8, #1
    cmp.w r8, #8
    blo 2b
8:  mov.w r0, #-1
    pop {r4, r5, r6, r7, r8, pc}
4:  mov r0, r8
    pop {r4, r5, r6, r7, r8, pc}

cy_hold:                            @ (slot) -> r0 1 when the hold called a snapshot (a switch that cycles), else 0
    push {r4, r5, r6, lr}           @ (test 310, user: every hold of a switch that cycles is its: a cycle of two from inside
    mov r5, r0                      @ it, nothing; the twin never)
    cmp r5, #LP_VIRTUAL
    bhs 8f
    bl tc_ear_multi
    cbz r0, 8f
    mov r0, r5
    bl cy_target
    adds r1, r0, #1
    beq 7f
    mov r4, r0
    ldr r3, =SNAP_MANAGER
    blx r3
    mov r1, r4
    bl snaps_goto                   @ (snaps.s) across the banks
7:  movs r0, #1
    pop {r4, r5, r6, pc}
8:  movs r0, #0
    pop {r4, r5, r6, pc}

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
    bne 0f                          @ then toggles on the click); with MODE (stock) set, slot 6 is MODE again, not Stomp.
    adr.w r0, lp_vfs                @ FS7 Hold FS15: as FS1..FS6
    ldrb r0, [r0]
    tst r0, #1
    beq 2f
0:  mov r0, r4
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

lp_cc_block:                        @ r0 a MIDI CC number -> r0 the first block whose bypass is on it, -1 for none (also
    movs r1, #2                     @ box_ear.s: a virtual footswitch in use)
lp_cc_node:                         @ (CC, kind) -> r0 the first block with an assignment of that kind on the CC, -1 for none.
    push {r4, r5, r6, r7, lr}       @ A node's kind at +0x28, as the CC apply 0x28de40d0 reads it: 0 a block's parameter,
    mov r7, r1                      @ 1 a global one, 2 a bypass; the block at +0x2c for 0 and 2
    mov r4, r0
    ldr r3, =CONTROLLERS
    blx r3
    mov r5, r0
    adds r0, r5, #4
    ldr r3, =CTRL_LOCK
    blx r3
    mvn r6, #0
    add.w r3, r5, #CTRL_NODES
    movs r2, #64
1:  ldrb r1, [r3, #0x44]
    cmp r1, #0x40                   @ a free node
    beq 2f
    ldrb r1, [r3, #0x28]
    cmp r1, r7                      @ an assignment of that kind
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
    mov r0, r6
    pop {r4, r5, r6, r7, pc}

lp_cc_sign:                         @ () -> r0 a signature of the virtual footswitches' assignments (each block whose bypass is
    push {r4, r5, lr}               @ on MIDI CC 20..26, with its CC), read without the controllers' lock: a few us (box_ear.s:
    ldr r3, =CONTROLLERS            @ an assignment changed, the long-press corners worked out again; the lock, busy at
    blx r3                          @ snapshot changes, cost 33 ms: test 148)
    add.w r3, r0, #CTRL_NODES
    adr.w r0, lp_vfs                @ (the FS7 / FS8 Hold settings in it: a change works the holds out again, test 176)
    ldrb r0, [r0]
    movs r2, #64
1:  ldrb r1, [r3, #0x44]
    cmp r1, #0x40                   @ a free node
    beq 2f
    ldrb r1, [r3, #0x28]
    cmp r1, #2                      @ a bypass assignment, or a block's parameter (their corner too: user, 2026-12-03)
    beq 3f
    cmp r1, #0
    bne 2f
3:  mov r12, r1
    ldrb r1, [r3, #0x10]
    cmp r1, #MIDI_CC_KIND
    bne 2f
    ldr r4, [r3, #0x14]
    subs r1, r4, #LP_CC
    cmp r1, #LP_VIRTUAL + 2
    bhs 2f
    ldr r5, [r3, #0x2c]
    eor r4, r4, r5, lsl #8
    eor r4, r4, r12, lsl #16
    movs r1, #31
    mla r0, r0, r1, r4
2:  adds r3, #0x48
    subs r2, #1
    bne 1b
    pop {r4, r5, pc}

.equ PARAM_GET, 0x28e0aa8d          @ (tone, block, parameter ref (node + 0x30, 9 bytes), out): a block parameter's live
                                    @ value, out +0 its type, +1 the value (as the CC apply's set 0x28e0ab74; read so at
                                    @ 0x28dcd7aa, with a controller node's own block and ref at 0x28de99a8); < 0 failed
lp_param_at_max:                    @ (CC) -> r0 1: the first block parameter on it is at (or nearer) its controller's Max,
    push {r4, r5, r6, lr}           @ 0: nearer its Min, -1: unknown (user, 2026-12-03: a long press goes the other way
    sub sp, #40                     @ from where the parameter is, not from the last value sent). The node read under the
    mov r4, r0                      @ controllers' lock into sp: +0 its ref (9 bytes), +12 the block, +16 the value type
    ldr r3, =CONTROLLERS            @ (node + 0x18, as the CC apply 0x28de413e: 1 a switch, its Min / Max bytes; 2, 8, 9
    blx r3                          @ integers; 3 floats), +20 Min, +24 Max (node + 0x1c, + 0x24); +28 the value read
    mov r5, r0
    adds r0, r5, #4
    ldr r3, =CTRL_LOCK
    blx r3
    movs r6, #0
    add.w r3, r5, #CTRL_NODES
    movs r2, #64
1:  ldrb r1, [r3, #0x44]
    cmp r1, #0x40                   @ a free node
    beq 2f
    ldrb r1, [r3, #0x28]
    cmp r1, #0                      @ a block's parameter
    bne 2f
    ldrb r1, [r3, #0x10]
    cmp r1, #MIDI_CC_KIND
    bne 2f
    ldr r1, [r3, #0x14]
    cmp r1, r4
    bne 2f
    ldr r1, [r3, #0x30]
    str r1, [sp]
    ldr r1, [r3, #0x34]
    str r1, [sp, #4]
    ldrb r1, [r3, #0x38]
    str r1, [sp, #8]
    ldr r1, [r3, #0x2c]
    str r1, [sp, #12]
    ldrb r1, [r3, #0x18]
    str r1, [sp, #16]
    ldr r1, [r3, #0x1c]
    str r1, [sp, #20]
    ldr r1, [r3, #0x24]
    str r1, [sp, #24]
    movs r6, #1
    b 3f
2:  adds r3, #0x48
    subs r2, #1
    bne 1b
3:  adds r0, r5, #4
    ldr r3, =CTRL_UNLOCK
    blx r3
    mvn r4, #0                      @ r4 the answer, unknown so far
    cmp r6, #0
    beq 9f
    movs r0, #0
    str r0, [sp, #28]
    str r0, [sp, #32]
    ldr r3, =TONE
    blx r3
    ldr r1, [sp, #12]
    mov r2, sp
    add r3, sp, #28
    ldr r12, =PARAM_GET
    blx r12
    cmp r0, #0
    blt 9f
    ldr r0, [sp, #16]
    cmp r0, #1
    beq 4f
    cmp r0, #3
    beq 5f
    cmp r0, #2
    beq 6f
    cmp r0, #8
    beq 6f
    cmp r0, #9
    bne 9f
6:  ldr.w r0, [sp, #29]             @ integers: the nearer of the two (the value unaligned, as 0x28dcd7ae reads it)
    ldr r1, [sp, #24]
    subs r1, r0, r1
    it mi
    rsbmi r1, r1, #0                @ |value - Max|
    ldr r2, [sp, #20]
    subs r2, r0, r2
    it mi
    rsbmi r2, r2, #0                @ |value - Min|
    movs r4, #0
    cmp r1, r2
    it ls
    movls r4, #1
    b 9f
4:  ldrb.w r0, [sp, #29]            @ a switch: on its Max or not
    ldrb.w r1, [sp, #24]
    movs r4, #0
    cmp r0, r1
    it eq
    moveq r4, #1
    b 9f
5:  ldr.w r0, [sp, #29]             @ floats: the nearer of the two
    vmov s0, r0
    vldr s1, [sp, #20]
    vldr s2, [sp, #24]
    vsub.f32 s3, s0, s2
    vabs.f32 s3, s3
    vsub.f32 s4, s0, s1
    vabs.f32 s4, s4
    movs r4, #0
    vcmp.f32 s3, s4
    vmrs APSR_nzcv, fpscr
    it ls
    movls r4, #1
9:  mov r0, r4
    add sp, #40
    pop {r4, r5, r6, pc}

lp_toggle_cc:                       @ r0 slot 0..6: the blocks on MIDI CC 20 + r0 to the opposite of the first one's state
    push {r4, r5, r6, r7, r8, lr}
    sub sp, #16                     @ +0 the bypass byte, +8 the flash's block, +12 1: only parameters on the CC
    mov r8, r0
    add.w r4, r0, #LP_CC
    mov r0, r4
    bl lp_cc_block
    mov r6, r0                      @ the first block on the CC, -1 for none
    str r6, [sp, #8]
    movs r1, #0
    str r1, [sp, #12]
    adds r0, r6, #1
    bne 6f
    mov r0, r4                      @ no bypass on it: a block's parameter? (the flash reads MAX / MIN in its block's
    movs r1, #0                     @ colour, user 2026-12-03; the state stays the last one sent)
    bl lp_cc_node
    adds r1, r0, #1
    beq 6f
    str r0, [sp, #8]
    movs r1, #1
    str r1, [sp, #12]
6:  ldr r3, =CONTROLLERS
    blx r3
    mov r5, r0
    movs r7, #0xff
    strb r7, [sp]
    adds r0, r6, #1
    beq 3f
    ldr r3, =TONE
    blx r3
    mov r1, r6
    mov r2, sp
    ldr r3, =BYPASS_OF
    blx r3
    ldrb r7, [sp]
    b 4f
3:  ldr r0, [sp, #12]               @ only parameters: the other way from where the first one is (r7 1: to its Max)
    cbz r0, 4f
    mov r0, r4
    bl lp_param_at_max
    adds r1, r0, #1
    beq 4f                          @ (unknown: the last value sent, flipped)
    eor r7, r0, #1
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
    mov r0, r8                      @ a confirmation: the LED blinks, a tile on the box (flash.s)
    mov r1, r7
    ldr r2, [sp, #8]
    ldr r3, [sp, #12]
    bl tc_flash_start
    add sp, #16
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
    push {r0, r1}
    bl lp_named
    mov r2, r0
    pop {r0, r1}
    cbz r2, 9f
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
.global lp_ctrl_first
lp_ctrl_first:                      @ Controller Assign, a controller chosen (build_tap.py CTRL_FIRST_CALL): the kind in r1 ->
    movs r2, #0                     @ r2 its first CC, 20 (FS9) for MIDI CC (stock: 4, as Bypass Assign's MIDI In)
    cmp r1, #MIDI_CC_KIND
    it eq
    moveq r2, #LP_CC
    bx lr

.thumb_func
.global lp_label_redraw
lp_label_redraw:                    @ Bypass Assign's redraw: the MIDI In node in r5
    mov r2, r5
    b lp_label
.thumb_func
.global lp_label_refresh
lp_label_refresh:                   @ its knob refresh: the node in r4
    mov r2, r4
lp_label:                           @ (knob, "MIDI In", node or 0): FS9..FS14 read "FootswIn" (FS15, FS16 with their setting)
    cbz r2, 9f
    push {r0, r1, r4, lr}
    ldr r0, [r2, #0x14]
    subs r0, #LP_CC
    bl lp_named
    mov r2, r0
    pop {r0, r1, r4, lr}
    cbz r2, 9f
    adr.w r1, lp_footsw_in
9:  ldr r3, =LP_KNOB_LABEL
    bx r3

lp_named:                           @ r0 CC - 20 -> r0 1 when that CC is a virtual footswitch: FS9..FS14, and FS15 / FS16
    cmp r0, #LP_VIRTUAL             @ (CC 26 / 27) with FS7 / FS8 Hold set to them (lp_vfs); r1-r3 kept
    blo 1f
    cmp r0, #LP_VIRTUAL + 2
    bhs 8f
    subs r0, #LP_VIRTUAL
    adr.w r12, lp_vfs
    ldrb.w r12, [r12]
    lsr.w r0, r12, r0
    and r0, r0, #1
    bx lr
1:  movs r0, #1
    bx lr
8:  movs r0, #0
    bx lr

lp_nslots:                          @ () -> r0 the slots with a long press: FS1..FS7, and TAP (FS8) with FS8 Hold FS16;
    adr.w r0, lp_vfs                @ r1-r3 kept
    ldrb r0, [r0]
    ubfx r0, r0, #1, #1
    adds r0, #LP_SLOTS
    bx lr

@ Hold Time (user, 2026-12-03, test 177): the key task (0x28dbbd28) adds the time since its last pass to each held key's
@ counter and posts the hold (type 5) past 0xf423f µs (1 s), for every key. Its add + cmp (build_tap.py HOLD_CMP) call
@ lp_hold_cmp: the footswitches FS1..FS8 (keys 0x11..0x18) against the Hold Time setting, the other keys (touches,
@ buttons) at 1 s still. In the key task: no lock, only a word read.
.equ LP_SET_CANCEL, 0xef           @ Stomp DXL > Cancel Time (menu_xl.py, test 315): 0 Off (test 321), 1 1.0 s .. 9 5.0 s
.equ LP_CANCEL_DEF, 4               @ (no menu: 2.5 s, tests 311..314)
.equ LP_SET_HOLD, 0xf0              @ Stomp DXL > Hold Time (menu_xl.py): 0 0.4 s, 1 0.5 s, 2 0.6 s, 3 0.8 s, 4 1.0 s (test 316)
.thumb_func
lp_hold_cmp:                        @ (r0 key k's counter, r7 the time since the last pass, r4 k, r8 the stock 1 s):
    add r0, r7                      @ r0 + r7, compared (cmp) with k's hold time; flags out, r1-r3 and r12 kept (the
    push {r0, r1, r2, r3, r12, lr}  @ task stores ip, 0 here, in the hold event after). First, a footswitch whose press
    sub.w r1, r4, #LP_FS1_CODE      @ is held back for a hold: its time so far noted (box_ear.s hb_note)
    cmp r1, #8
    bhs 3f
    adr.w r2, lp_pending
    ldrb r2, [r2, r1]
    cbz r2, 3f
    bl hb_note
3:  pop {r0, r1, r2, r3, r12, lr}
    push {r1}
    sub.w r1, r4, #LP_FS1_CODE
    cmp r1, #8
    bhs 1f
    adr.w r1, lp_hold_us
    ldr r1, [r1]
    b 2f
1:  mov r1, r8
2:  cmp r0, r1
    pop {r1}
    bx lr

lp_arm_age:                         @ (slot) -> r0 µs since its hold was armed (at least 1), 0 none (box_ear.s hb_live,
    cmp r0, #8                      @ hb_any); r1-r3 used
    bhs 8f
    adr.w r1, lp_armed
    ldr.w r2, [r1, r0, lsl #2]
    cbz r2, 8f
    push {r2, lr}
    ldr r3, =LP_CLOCK
    blx r3
    pop {r2, lr}
    subs r0, r0, r2
    it eq
    moveq r0, #1
    bx lr
8:  movs r0, #0
    bx lr

cy_tgt_of:                          @ (slot 0..7) -> r0 cy_tgt[slot] (box_ear.s hb_note, box_badge.s cy_band); r1 used
    adr.w r1, cy_tgt
    ldrb r0, [r1, r0]
    bx lr

lp_hold_get:                        @ () -> r0 the footswitches' hold time (µs, box_ear.s hb_fill); r1 used
    adr.w r1, lp_hold_us
    ldr r0, [r1]
    adds r0, #1
    bx lr

lp_pend:                            @ (slot) -> r0 1 while its press is held back for a hold (box_ear.s hb_*); r1 used
    cmp r0, #8
    bhs 1f
    adr.w r1, lp_pending
    ldrb r0, [r1, r0]
    bx lr
1:  movs r0, #0
    bx lr

lp_hold_read:                       @ (): Hold Time kept in lp_hold_us (tc_extras, before the widget lock); r0-r3 used
    push {lr}
    sub sp, #12
    movs r0, #LP_SET_HOLD
    mov r1, sp
    ldr r3, =TC_SET_GET
    blx r3
    ldr r1, [sp, #4]
    add sp, #12
    cmp r0, #0
    it lt
    movlt r1, #4
    cmp r1, #5
    it hs
    movhs r1, #4
    adr.w r0, lp_hold_times
    ldr.w r1, [r0, r1, lsl #2]
    adr.w r0, lp_hold_us
    str r1, [r0]
    movs r0, #LP_SET_CANCEL         @ (test 315, user) Cancel Time 1..9: 1.0 .. 5.0 s by 0.5 s; 0 Off (test 321)
    sub sp, #12
    mov r1, sp
    ldr r3, =TC_SET_GET
    blx r3
    ldr r1, [sp, #4]
    add sp, #12
    cmp r0, #0
    it lt
    movlt r1, #LP_CANCEL_DEF
    cmp r1, #10
    it hs
    movhs r1, #LP_CANCEL_DEF
    adr.w r0, lp_cancel_off
    cmp r1, #0
    ite eq
    moveq r2, #1
    movne r2, #0
    strb r2, [r0]
    it eq
    moveq r1, #LP_CANCEL_DEF        @ (Off: the zone's width kept, never used)
    ldr r0, =500000
    adds r1, #1
    muls r1, r0, r1
    adr.w r0, lp_cancel_us
    str r1, [r0]
    pop {pc}

lp_cancel_r1:                       @ () -> r1 the cancel zone (µs, box_ear.s / box_badge.s HOLD_CANCEL_US once); only r1
    adr.w r1, lp_cancel_us
    ldr r1, [r1]
    bx lr

.equ LP_SET_FS7, 0xf2               @ Stomp DXL > FS7 Hold (menu_xl.py): 0 Mode, 1 FS15
.equ LP_SET_FS8, 0xf1               @ FS8 Hold: 0 Tuner, 1 FS16
lp_vfs_read:                        @ (): the FS7 / FS8 Hold settings kept in lp_vfs, bit 0 FS15, bit 1 FS16 (tc_extras, before
    push {r4, lr}                   @ the widget lock, as tc_tap_read); r0-r3 used. No menu, a value out of range: off
    sub sp, #16
    movs r4, #0
    movs r0, #LP_SET_FS7
    mov r1, sp
    ldr r3, =TC_SET_GET
    blx r3
    cmp r0, #0
    blt 1f
    ldr r1, [sp, #4]
    cmp r1, #1
    it eq
    orreq r4, r4, #1
1:  movs r0, #LP_SET_FS8
    mov r1, sp
    ldr r3, =TC_SET_GET
    blx r3
    cmp r0, #0
    blt 2f
    ldr r1, [sp, #4]
    cmp r1, #1
    it eq
    orreq r4, r4, #2
2:  adr.w r0, lp_vfs
    strb r4, [r0]
    add sp, #16
    pop {r4, pc}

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
cy_tgt:                             @ per slot 0..7, at its press: the snapshot its hold calls + 1, 0 none (cy_target)
    .space 8
lp_armed:                           @ per slot 0..7 (test 311): its hold reached, its action waiting for the release: the
    .space 32                       @ time (µs | 1), 0 none
lp_latched:                         @ per virtual footswitch: 1 when the last value sent turned its blocks on
    .space 8
lp_cancel_off:                      @ lp_hold_read: 1 Cancel Time Off (test 321): a hold acts at once, nothing armed
    .space 4
lp_vfs:                             @ lp_vfs_read: bit 0 FS7's hold is FS15, bit 1 FS8's is FS16
    .space 4
lp_hold_us:                         @ lp_hold_read: the footswitches' hold time (µs - 1), stock 1 s until the first read
    .word 999999
lp_cancel_us:                       @ lp_hold_read: the cancel zone (µs), 2.5 s until the first read
    .word 2500000
lp_hold_times:                      @ Hold Time 0..4: 0.4, 0.5, 0.6, 0.8, 1.0 s (the stock compare: counter > this; test 316)
    .word 399999, 499999, 599999, 799999, 999999
