@ metronome_xl.s - HX Stomp XL: HXtra's src/m4/metronome.s (wisemandenny, GPL-3.0) with the XL addresses
@ (port/DSP_FEATURES_FEASIBILITY.md section 3). The Metronome block (HXtra's tools/patch_click.py, run on the NAM base:
@ Looper > Metronome, preset ID 181) shows Volume/Pan's teal pictures in the signal flow, and the firmware's looper tests
@ (its browser category is Looper's) treat it as a plain effect. Included by tap_combo.s; build_tap.py places the sites.
.equ MT_PRESET_ID, 181              @ tools/patch_click.py PRESET_ID
.equ MT_TEAL, 0x10                  @ Volume/Pan's browser category
.equ MT_NOT_LOOPER, 5               @ Modulation, the Tremolo it is copied from
.equ MT_BLOCK_CATEGORY, 0x28e1548d  @ (model, preset ID, &category) -> < 0 on error; 0x19 for a model without one
.equ MT_VOLUME, 0x0e                @ Volume's block category, teal like the Metronome's
.equ MT_METRONOME, 0x19             @ the Metronome's block category (the Unknown record, renamed by build_tap.py)
.equ MT_LED_BACK, 0x28dbaf19        @ the LED colour lookup past its first two instructions

.balign 4                           @ after dsp_meter_xl.s's last byte of data
.thumb_func
.global metronome_slot
metronome_slot:                     @ at 0x28ddba8a, for ldrb.w r2, [sp, #0x10]: the block info at sp+4, its preset ID at +1
    ldrb.w r2, [sp, #0x10]
    ldrb.w r12, [sp, #6]
    cmp r12, #0
    bne 1f
    ldrb.w r12, [sp, #5]
    cmp r12, #MT_PRESET_ID
    it eq
    moveq r2, #MT_TEAL
1:  bx lr

.thumb_func
.global metronome_slot_rebuild
metronome_slot_rebuild:             @ at 0x28ddb646, for ldrb.w r3, [sp, #0x40]: the signal flow's other build (the whole
    ldrb.w r3, [sp, #0x40]          @ flow, block info at sp+0x34) wrote the browser category too: Looper's, so the Metronome
    ldrb.w r12, [sp, #0x36]         @ took the looper's own picture path, dim whether on or off (user, 2026-11-29)
    cmp.w r12, #0
    bne 1f
    ldrb.w r12, [sp, #0x35]
    cmp.w r12, #MT_PRESET_ID
    it eq
    moveq r3, #MT_TEAL
1:  bx lr

@ In place of a site's ldrb.w reg, [sp, #off] of the block info's category (+0xc); the preset ID is at info+1: sp+off-0xb.
.macro mt_category_load name, reg, off
.thumb_func
.global \name
\name:
    ldr.w \reg, [sp, #(\off - 0xb)]
    cmp \reg, #MT_PRESET_ID         @ every site's next instruction sets the flags or leaves them unread
    ldrb.w \reg, [sp, #\off]
    it eq
    moveq \reg, #MT_NOT_LOOPER
    bx lr
.endm

mt_category_load metronome_cat_r3_20, r3, 0x20
mt_category_load metronome_cat_r3_28, r3, 0x28
mt_category_load metronome_cat_r3_38, r3, 0x38
mt_category_load metronome_cat_r3_48, r3, 0x48
mt_category_load metronome_cat_r2_34, r2, 0x34

.thumb_func
.global metronome_assign_cat
metronome_assign_cat:               @ in place of the footswitch assign's call of BLOCK_CATEGORY (0x28de06c0): Volume's, not
    push {r1, r2, r4, lr}           @ Unknown (which the assign clears instead of assigning)
    ldr r4, =MT_BLOCK_CATEGORY
    blx r4
    pop {r1, r2}
    cmp r1, #MT_PRESET_ID
    itt eq
    moveq r1, #MT_VOLUME
    strbeq r1, [r2]
    pop {r4, pc}

.thumb_func
.global metronome_led_colour
metronome_led_colour:               @ the LED colour lookup's entry (0x28dbaf14, block category r0, on r1): no colour for
    cmp r0, #MT_METRONOME           @ 0x19, so Volume's; then its own first two instructions
    it eq
    moveq r0, #MT_VOLUME
    subs r0, #4
    cmp r0, #0x12
    ldr r12, =MT_LED_BACK
    bx r12
.ltorg

.equ MT_BOX_CATEGORY, 0x28e15515    @ (tone, block, kind, &category): the box fill's block category read (0x28dcc14a)

.thumb_func
.global metronome_box_cat
metronome_box_cat:                  @ in place of that call: the box picture and text colour tables (by category) have
    push {r3, lr}                   @ no Unknown (0x19) entry, so the Metronome's box takes Volume's (0x0e), teal
    ldr r12, =MT_BOX_CATEGORY
    blx r12
    pop {r3}
    ldrb r2, [r3]
    cmp r2, #MT_METRONOME
    itt eq
    moveq r2, #MT_VOLUME
    strbeq r2, [r3]
    pop {pc}
.ltorg