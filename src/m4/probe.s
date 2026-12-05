@ probe.s - a timing diagnostic (build_tap.py --timeprobe, TIME_PROBE): in the preset name's place, after each label update,
@ "L<a> O<b> W<c>" in tenths of a millisecond: a = our label update work (tc_extras), b = our part of the slowest main
@ view paint since the last label update (tc_paint_pre + tc_paint), c = that paint's whole time (stock included, from
@ our first hook to our last). User, 2026-12-03: v1.2 RC1 / RC2 installed slower on snapshot changes than v1.1.
.if TIME_PROBE
.equ PR_CLOCK, 0x28da93ad           @ () -> µs

pr_now:                             @ () -> r0 µs; r1-r3 kept
    push {r1, r2, r3, lr}
    ldr r3, =PR_CLOCK
    blx r3
    pop {r1, r2, r3, pc}

pr_pre_start:                       @ (a paint's start): after label updates, the slowest of each part of ours shown
    push {r4, r5, r6, lr}           @ ("F<extra boxes> C<chain> B<badge, band, dots> E<corners>", tenths of a ms; test 147:
    bl pr_now                       @ L stayed at 16 ms an update on preset 000, 1.4 ms on 121)
    adr.w r4, pr_data
    str r0, [r4]                    @ +0 the paint's start
    ldr r0, [r4, #28]
    cbz r0, 9f
    adr.w r5, pr_text
    movs r6, #0
1:  add.w r0, r4, #36
    ldr.w r0, [r0, r6, lsl #2]
    adr.w r1, pr_letters
    ldrb r1, [r1, r6]
    bl pr_put
    adds r6, #1
    cmp r6, #4
    blo 1b
    movs r0, #0
    strb r0, [r5]
    str r0, [r4, #28]
    str r0, [r4, #36]
    str r0, [r4, #40]
    str r0, [r4, #44]
    str r0, [r4, #48]
    adr.w r1, pr_text
    subs r2, r5, r1
    ldr r0, =VIEW + 0xacc           @ the preset name
    ldr r3, =SET_TEXT
    blx r3
9:  pop {r4, r5, r6, pc}

pr_mark:                            @ (part 0..3): the time since the last mark (or the label update's start) is that part's;
    push {r4, r5, lr}               @ its slowest kept
    mov r5, r0
    bl pr_now
    adr.w r4, pr_data
    ldr r1, [r4, #32]
    str r0, [r4, #32]
    subs r0, r0, r1
    add.w r2, r4, #36
    ldr.w r1, [r2, r5, lsl #2]
    cmp r0, r1
    it hi
    strhi.w r0, [r2, r5, lsl #2]
    pop {r4, r5, pc}
pr_pre_end:
    push {r4, lr}
    bl pr_now
    adr.w r4, pr_data
    ldr r1, [r4]
    subs r0, r0, r1
    str r0, [r4, #4]                @ +4 our part before the stock paint
    pop {r4, pc}

pr_post_start:
    push {r4, lr}
    bl pr_now
    adr.w r4, pr_data
    str r0, [r4, #8]                @ +8 our part after it: its start
    pop {r4, pc}

pr_post_end:                        @ the paint over: our part and the whole, the slowest paint's kept
    push {r4, r5, lr}
    bl pr_now
    adr.w r4, pr_data
    ldr r1, [r4, #8]
    subs r2, r0, r1
    ldr r1, [r4, #4]
    add r2, r1                      @ r2 ours
    ldr r1, [r4]
    subs r3, r0, r1                 @ r3 the whole
    ldr r1, [r4, #16]
    cmp r3, r1
    bls 1f
    str r3, [r4, #16]               @ +16 the slowest whole, +12 its part of ours
    str r2, [r4, #12]
1:  pop {r4, r5, pc}

pr_lu_start:
    push {r4, lr}
    bl pr_now
    adr.w r4, pr_data
    str r0, [r4, #20]               @ +20 the label update's start
    str r0, [r4, #32]               @ +32 the last part's end
    pop {r4, pc}

pr_lu_end:                          @ a label update over: its time added up, counted (shown at the next paint)
    push {r4, lr}
    bl pr_now
    adr.w r4, pr_data
    ldr r1, [r4, #20]
    subs r0, r0, r1
    ldr r1, [r4, #24]
    add r1, r0
    str r1, [r4, #24]               @ +24 the label updates' time together
    ldr r1, [r4, #28]
    adds r1, #1
    str r1, [r4, #28]               @ +28 how many
    pop {r4, pc}
pr_put:                             @ (µs r0, letter r1; r5 the text): the letter, then the time in tenths of a ms, 3 digits
    strb r1, [r5], #1               @ at most (999)
    movs r1, #100
    udiv r0, r0, r1
    movw r1, #999
    cmp r0, r1
    it hi
    movhi r0, r1
    movs r2, #100
    udiv r3, r0, r2                 @ hundreds
    mls r0, r3, r2, r0
    adds r3, #'0'
    strb r3, [r5], #1
    movs r2, #10
    udiv r3, r0, r2                 @ tens
    mls r0, r3, r2, r0
    adds r3, #'0'
    strb r3, [r5], #1
    adds r0, #'0'
    strb r0, [r5], #1
    bx lr

.ltorg
.balign 4
pr_data:
    .space 52
pr_letters:
    .ascii "FCBE"
pr_text:
    .space 20
.endif
