@ dsp_meter_xl.s - HX Stomp XL: HXtra's DSP Usage Display (src/m4/dsp_meter.s, wisemandenny, GPL-3.0) with the XL
@ addresses (port/DSP_METER_XL_MAP.md) and fixed settings (both numbers on, the Small total); every name dm_-prefixed.
@ Included by tap_combo.s; build_tap.py points the Edit top half and browser paint literals at dm_edit_paint /
@ dm_browser_paint (stock paint, then ours) and moves the browser names to x 60.
.equ DM_EDIT_PAINT, 0x28dc5939
.equ DM_BROWSER_PAINT, 0x28dc7f11

.thumb_func
.global dm_edit_paint
dm_edit_paint:                      @ (framebuffer, view): the stock paint, then the meter
    push {r4, r5, r6, lr}
    mov r4, r0
    mov r5, r1
    ldr r3, =DM_EDIT_PAINT
    blx r3
    mov r6, r0
    mov r0, r4
    mov r1, r5
    bl dm_dsp_paint
    mov r0, r6
    pop {r4, r5, r6, pc}

.thumb_func
.global dm_browser_paint
dm_browser_paint:
    push {r4, r5, r6, lr}
    mov r4, r0
    mov r5, r1
    ldr r3, =DM_BROWSER_PAINT
    blx r3
    mov r6, r0
    mov r0, r4
    mov r1, r5
    bl dm_dsp_browser
    mov r0, r6
    pop {r4, r5, r6, pc}
.ltorg

@ dsp_meter.s - the per-block DSP usage meter: each block in the Edit view's signal-flow row shows its share of the DSP in per cent, in black,
@ and the top right corner shows their sum against what blocks may use (90% less the firmware's fixed 15%), as used/75,
@ as Global Settings > DSP Usage Display > Total asks: Small (3x5 digits at 2x), Large (a text widget of our own on the block title's baseline) or Off.
@ DSP Usage Display > Model Browser and Edit Blocks turn the numbers on or off in the model browser and in the Edit view's blocks.
@ The Edit view's top half (0x281282f8) has eight block slots, image widgets at view+0x4a4+0x24k, hidden when empty.
@ DSP costs are the firmware's own, in hundredths of a per cent (the preset total adds 1500 and must stay within 9000).
@ The model browser (0x281299d0) lists five models a page, each with its category's icon: dsp_browser centres each model's cost in white between its icon and name,
@ and shows the total where the Edit view does.
@ tools/features/dsp_meter.py chains dsp_paint after the Edit view top half's stock paint and dsp_browser after the browser's; patch_menu.py assembles this at build time.
.equ dm_METER_NO_BLOCKS, 1             @ read_settings' r0: Edit Blocks Off
.equ dm_METER_NO_BROWSER, 2            @ Model Browser Off
.equ dm_TOTAL_SMALL, 0                 @ DSP > Total
.equ dm_TOTAL_LARGE, 1
.equ dm_TOTAL_OFF, 2
.equ dm_SMALL_SCALE, 2
.equ dm_SMALL_TOP, 232                 @ the 3x5 digits' top, where the glyph total sat before the text widget
.equ dm_SMALL_GLYPHS, 6                @ the most a total takes: 999/75
.equ dm_SMALL_WIDTH, dm_SMALL_GLYPHS * 4 * dm_SMALL_SCALE - dm_SMALL_SCALE
.equ dm_BUDGET, 75                     @ per cent of the DSP blocks may use: the preset limit 9000 less its fixed 1500, in hundredths
.equ dm_TOTAL_RIGHT, 316
.equ dm_TOTAL_TOP, 228                 @ the title's baseline (its top 0xea less ink row 22) plus this font's ink row 16
.equ dm_TOTAL_FONT, 1                  @ hx21_regularFont
.thumb_func
dm_dsp_paint:                          @ r0 the framebuffer, r1 the Edit view's top half, after its stock paint
    push {r4-r7, lr}
    sub sp, #44                     @ 0 the eight slots' DSP costs (-1 for none), 32 the blocks' sum in per cent (-1 for none),
                                    @ 36 which numbers are off, 40 DSP > Total
    mov r4, r0
    mov r5, r1
    movs r6, #0
    mvn r0, #0
dm_none:
    str.w r0, [sp, r6, lsl #2]
    adds r6, #1
    cmp r6, #9
    bne dm_none
    ldr r7, =0x2844c5e8             @ the DSP model: block records of 0x54 bytes
    ldr r7, [r7]
    cmp r7, #0
    beq dm_costed
    movs r0, #0
    ldr r3, =0x28e0db89             @ its lock, as the stock block lookup 0x28e0fe94 takes it; never held with the widget lock
    blx r3
    movs r6, #0
dm_cost:
    ldr r1, =0x2812d3cc             @ the slot model: the second row's categories at +0x3f
    adds r1, r1, r6
    ldrb r1, [r1, #0x3f]
    mov r0, r6
    cbz r1, dm_first_row
    adds r0, #8                     @ the slot shows the second row's block, as the layout 0x28dc1a86 picks its image
dm_first_row:
    bl dm_cost_of
    str.w r0, [sp, r6, lsl #2]
    adds r6, #1
    cmp r6, #8
    bne dm_cost
    bl dm_sum_blocks
    str r0, [sp, #32]
    movs r0, #0
    ldr r3, =0x28e0dba1
    blx r3
dm_costed:
    bl dm_read_settings                @ outside both locks
    str r0, [sp, #36]
    str r1, [sp, #40]
    ldr r3, =0x28e2ad41             @ the widget lock
    blx r3
    ldr r0, [sp, #36]
    tst r0, #dm_METER_NO_BLOCKS
    bne dm_slots_done
    addw r5, r5, #0x4a4
    movs r6, #0
dm_slot:                               @ all this is in the framebuffer only, so whatever the stock paint redrew or hid has lost it
    ldrb r0, [r5, #0x1d]
    cbz r0, dm_next
    ldr r0, [r5]
    cmp r0, #0x67
    beq dm_next                        @ image 0x67 is every state of an empty slot, i.e. the cursor for placing a block
    ldr.w r1, [sp, r6, lsl #2]
    cmp r1, #0
    blt dm_next
    adds r1, #50
    movs r2, #100
    udiv r1, r1, r2
    mov r0, r5
    bl dm_number
dm_next:
    adds r5, #0x24
    adds r6, #1
    cmp r6, #8
    bne dm_slot
dm_slots_done:
    ldr r0, [sp, #32]
    ldr r1, [sp, #40]
    bl dm_total
    ldr r3, =0x28e2adf1
    blx r3
    movs r0, #0
    add sp, #44
    pop {r4-r7, pc}

.equ dm_MODELS, 2                      @ the browser's list level that shows models (0x28dc3424 fills it)
.equ dm_ROWS, 5
.equ dm_PITCH, 40
.equ dm_NAMES_X, 60                    @ where dsp_meter.py moves the names (stock 44) to make room for the labels
.equ dm_LABEL_TOP, 187                 @ the first row's digits, centred on its icon (y 194 down)
.equ dm_LABEL_SCALE, 2
.thumb_func
dm_dsp_browser:                        @ r0 the framebuffer, r1 the model browser, after its stock paint
    push {r4-r8, lr}
    sub sp, #24                     @ 0 the browser level, 4 a model's browser item, then its cost, 8 the blocks' sum,
                                    @ 12 DSP > Total, 16 which numbers are off
    mov r4, r0
    mov r5, r1
    bl dm_blocks_total
    str r0, [sp, #8]
    bl dm_read_settings                @ outside both locks, as blocks_total leaves them
    str r1, [sp, #12]
    str r0, [sp, #16]
    ldrb r2, [r5, #0x40]
    cmp r2, #dm_MODELS
    bne dm_not_models
    tst r0, #dm_METER_NO_BROWSER
    beq dm_models
dm_not_models:
    ldr r3, =0x28e2ad41
    blx r3
    adr.w r3, dm_drawn                 @ no widget covers the labels, so leaving the model list must wipe them
    ldr r2, [r3]
    cmp r2, #0
    beq dm_browser_total
    movs r2, #0
    str r2, [r3]
    movs r8, #0
dm_wipe_all:
    mov r0, r8
    bl dm_edge
    mov r1, r0
    mov r0, r8
    bl dm_wipe
    add r8, r8, #1
    cmp r8, #dm_ROWS
    bne dm_wipe_all
    b dm_browser_total
dm_models:
    adr.w r3, dm_drawn
    movs r2, #1
    str r2, [r3]
    mov r0, sp
    ldr r3, =0x28df62bd             @ the level that picks the list, as the stock fill reads it; takes and releases the DSP model lock
    blx r3
    ldrb r0, [sp]
    add r6, r5, r0
    ldrb.w r0, [r6, #0x56e]         @ the category
    ldrb.w r1, [r6, #0x570]         @ the subcategory
    ldr r3, =0x28e151f5             @ how many models the list has, negative for none
    blx r3
    mov r7, r0
    ldr r3, =0x28e2ad41
    blx r3
    movs r8, #0
dm_item:
    mov r0, r8
    bl dm_edge
    mov r1, r0
    mov r0, r8
    bl dm_wipe
    movs r0, #0x24
    mla r0, r8, r0, r5
    addw r0, r0, #0x22c             @ the row's icon, an image widget
    ldrb r1, [r0, #0x1d]
    cbz r1, dm_next_item
    ldrb.w r2, [r5, #0x569]         @ the first row's item
    add r2, r8
    cmp r2, r7
    bge dm_next_item
    ldrb.w r0, [r6, #0x56e]
    ldrb.w r1, [r6, #0x570]
    add r3, sp, #4
    ldr r12, =0x28e07325            @ the item, a block-load descriptor: kind, model, second model
    blx r12
    cmp r0, #0
    blt dm_next_item
    ldr r0, [sp, #4]
    add r1, sp, #4
    ldr r3, =0x28e07e71             @ the cost the firmware checks against the preset limit, the second model's included
    blx r3
    cmp r0, #0
    blt dm_next_item
    mov r0, r8
    bl dm_edge
    mov r2, r0
    ldr r1, [sp, #4]
    adds r1, #50
    movs r3, #100
    udiv r1, r1, r3
    mov r0, r8
    bl dm_label
dm_next_item:
    add r8, r8, #1
    cmp r8, #dm_ROWS
    bne dm_item
dm_browser_total:                      @ in the Edit view's corner, which the browser leaves free
    ldr r0, [sp, #8]
    ldr r1, [sp, #12]
    bl dm_total
    ldr r3, =0x28e2adf1
    blx r3
    movs r0, #0
    add sp, #24
    pop {r4-r8, pc}

dm_edge:                               @ r0 a browser row, r5 the browser -> r0 the x just right of its icon, within 0..NAMES_X - 1
    movs r1, #0x24
    mla r0, r0, r1, r5
    addw r0, r0, #0x22c
    ldrb r1, [r0, #0x1c]            @ the anchor: its column picks no, half or whole width left of x
    movs r2, #3
    udiv r3, r1, r2
    mls r1, r3, r2, r1
    ldr r2, [r0, #0x14]
    ldr r0, [r0, #0xc]
    add r0, r2
    mul r1, r1, r2
    sub.w r0, r0, r1, asr #1
    cmp r0, #(dm_NAMES_X - 1)
    it gt
    movgt r0, #(dm_NAMES_X - 1)
    cmp r0, #0
    it lt
    movlt r0, #0
    bx lr

dm_wipe:                               @ r0 a browser row, r1 its icon's right edge, r4 the framebuffer: black from there to the names
    push {lr}
    sub sp, #12                     @ 0 height, 4 colour, 8 anchor
    movs r2, #dm_PITCH
    mul r2, r2, r0
    rsb r2, r2, #(dm_LABEL_TOP - 5 * dm_LABEL_SCALE - 2)
    rsb r3, r1, #dm_NAMES_X
    movs r0, #(5 * dm_LABEL_SCALE + 4)
    str r0, [sp]
    movs r0, #0
    str r0, [sp, #4]
    str r0, [sp, #8]
    mov r0, r4
    ldr.w r12, =0x100017e9
    blx r12
    add sp, #12
    pop {pc}

dm_label:                              @ r0 a browser row, r1 a number 0..999, r2 its icon's right edge, r4 the framebuffer: in white, centred between icon and name
    push {r5, r6, lr}
    sub sp, #12
    mov r5, r0
    add r6, r2, #dm_NAMES_X            @ twice the gap's centre
    mov r0, r1
    mov r1, sp
    bl dm_digits
    mov r1, sp
    subs r1, r0, r1
    adr.w r12, dm_style
    movs r2, #dm_LABEL_SCALE
    str r2, [r12]
    mvn r2, #0xff000000            @ white
    str r2, [r12, #4]
    lsls r2, r1, #3                 @ 8 a digit at scale 2
    subs r2, #dm_LABEL_SCALE
    subs r2, r6, r2
    asrs r2, r2, #1                 @ the left edge
    movs r3, #dm_PITCH
    mul r3, r3, r5
    rsb r3, r3, #dm_LABEL_TOP
    mov r0, sp
    bl dm_put
    add sp, #12
    pop {r5, r6, pc}

@ Global Settings > HXtra XL (port/menu_xl.py): DSP Total, DSP Edit Blocks, DSP Model Browser, on HXtra's own virtual IDs
@ 0xe4 / 0xe3 / 0xe5 (container 107); a build without the menu reads every one as its default, HXtra's defaults.
.equ dm_SET_GET, 0x28e25c71            @ GET_VALUE (ID, out): r0 < 0 for an ID with no value, else the value at out + 4
.equ dm_SET_BLOCKS, 0xe3               @ 0 On, 1 Off
.equ dm_SET_TOTAL, 0xe4                @ 0 On (Small), 1 Off (HXtra's 1 Large is not offered)
.equ dm_SET_BROWSER, 0xe5              @ 0 On, 1 Off
dm_read_settings:                      @ -> r0 which numbers are off (dm_METER_NO_*), r1 DSP > Total (as HXtra's read_settings)
    push {r3-r5, lr}
    movs r0, #dm_SET_TOTAL          @ 0 On (Small), 1 Off: Large left out of the menu (user, 2026-11-29: it ran over a long
    movs r1, #1                     @ preset name; Small is the blocks' own digits)
    movs r2, #0
    bl dm_setting_get
    cmp r0, #0
    ite eq
    moveq r4, #dm_TOTAL_SMALL
    movne r4, #dm_TOTAL_OFF
    movs r0, #dm_SET_BLOCKS
    movs r1, #1
    movs r2, #0
    bl dm_setting_get
    mov r5, r0
    movs r0, #dm_SET_BROWSER
    movs r1, #1
    movs r2, #0
    bl dm_setting_get
    orr r0, r5, r0, lsl #1          @ On 0, Off 1
    mov r1, r4
    pop {r3-r5, pc}

@ The Edit view's preset name (+0x8c, x 69) is fitted by 0x28dc50d6 to 250 px less the edited marker, so a long one ran
@ under the total (user, 2026-11-28). With the total On, the fit gets the total's room less: the name ends 4 px before it.
.equ dm_NAME_FIT, 0x28d99535           @ (name, out, font, width, [sp] length)
.equ dm_NAME_ROOM, (69 + 250) - (dm_TOTAL_RIGHT - dm_SMALL_WIDTH - 4)
.thumb_func
.global dm_name_fit
dm_name_fit:                           @ in place of that bl: its width less dm_NAME_ROOM while DSP Total is On
    push {r0-r4, lr}
    movs r0, #dm_SET_TOTAL
    movs r1, #1
    movs r2, #0
    bl dm_setting_get
    mov r12, r0
    pop {r0-r4, lr}
    cmp.w r12, #0
    bne 1f
    subs r3, #dm_NAME_ROOM
1:  ldr r12, =dm_NAME_FIT
    bx r12

dm_setting_get:                        @ r0 ID, r1 max, r2 default -> r0 the value, the default when unset or above max
    push {r1, r2, r4, lr}           @ (HXtra's hxtra_setting_get)
    sub sp, #16                     @ (GET_VALUE's out: 12 bytes, the stock's; 8 kept max: audit 2026-12-05)
    mov r1, sp
    ldr r3, =dm_SET_GET
    blx r3
    ldr r1, [sp, #4]
    add sp, #16
    pop {r2, r3}                    @ max, default
    cmp r0, #0
    blt 1f
    cmp r1, r2
    it ls
    movls r3, r1
1:  mov r0, r3
    pop {r4, pc}

dm_total:                              @ r0 the blocks' sum in per cent (-1 for none), r1 DSP > Total, r4 the framebuffer
    push {r3-r7, lr}                @ under the widget lock
    mov r6, r0
    mov r5, r1
    adr.w r7, dm_total_widget
    adr.w r0, dm_total_made
    ldrb r1, [r0]
    cbnz r1, dm_made
    movs r1, #1
    strb r1, [r0]
    mov r0, r7
    adr.w r1, dm_total_node
    ldr r3, =0x28e2b009             @ init(widget, node)
    blx r3
    mov r0, r7
    movw r1, #dm_TOTAL_RIGHT
    movs r2, #dm_TOTAL_TOP
    ldr r3, =0x28e2af01             @ setPos: placed before it has text, so its first erase covers nothing
    blx r3
    mov r0, r7
    movs r1, #8                     @ 3 * row + column: x at the right, y at the top
    ldr r3, =0x28e2ade9             @ setAnchor
    blx r3
    mov r0, r7
    movs r1, #dm_TOTAL_FONT
    ldr r3, =0x28e2ae41             @ setFont
    blx r3
    mov r0, r7
    mvn r1, #0xff000000
    ldr r3, =0x28e2ae79             @ setColor: white, as the title
    blx r3
dm_made:
    adr.w r0, dm_small_drawn           @ Small's digits are framebuffer only: wipe them before they change or go
    ldr r1, [r0]
    cbz r1, dm_small_clean
    movs r1, #0
    str r1, [r0]
    cmp r5, #dm_TOTAL_OFF           @ Off: forgotten, not wiped. The view was repainted whole since (the setting changes in
    beq dm_small_clean              @ Global Settings), so the wipe would black the preset name drawn there (test 85)
    bl dm_small_wipe
dm_small_clean:
    adr.w r0, dm_large_shown
    cmp r5, #dm_TOTAL_LARGE
    beq dm_large
    ldr r1, [r0]                    @ Off or Small: the widget is left alone, but once hidden and erased if it showed
    cbz r1, dm_small
    movs r1, #0
    str r1, [r0]
    bl dm_widget_show
    b dm_small
dm_large:
    movs r1, #1
    str r1, [r0]
    movs r1, #0
    cmp r6, #0
    blt dm_large_show                  @ no DSP model: hidden
    adr.w r1, dm_total_text
    bl dm_used_of_budget
    movs r2, #0
    strb r2, [r0]
    mov r0, r7
    adr.w r1, dm_total_text
    movs r2, #8
    ldr r3, =0x28e2adc9             @ setText
    blx r3
    movs r1, #1                     @ showing marks it dirty every paint, so it is redrawn whatever the stock paint drew
dm_large_show:
    bl dm_widget_show
    b dm_total_out
dm_small:
    cmp r5, #dm_TOTAL_SMALL
    bne dm_total_out
    cmp r6, #0
    blt dm_total_out
    adr.w r1, dm_total_text            @ Small: the 3x5 digits in white, right-aligned where the widget's text ends
    bl dm_used_of_budget
    adr.w r1, dm_total_text
    subs r5, r0, r1                 @ how many glyphs
    adr.w r12, dm_style
    movs r2, #dm_SMALL_SCALE
    str r2, [r12]
    mvn r2, #0xff000000            @ white
    str r2, [r12, #4]
    lsls r2, r5, #3                 @ 8 a glyph at 2x, less the last one's gap
    subs r2, #dm_SMALL_SCALE
    rsb r2, r2, #dm_TOTAL_RIGHT
    movs r3, #dm_SMALL_TOP
    mov r0, r1
    mov r1, r5
    bl dm_put
    adr.w r0, dm_small_drawn
    movs r1, #1
    str r1, [r0]
dm_total_out:
    pop {r3-r7, pc}

dm_widget_show:                        @ r1 visible, r7 the total's widget, r4 the framebuffer
    push {lr}
    mov r0, r7
    ldr r3, =0x28e2ae89             @ setVisible
    blx r3
    mov r0, r4
    mov r1, r4
    mov r2, r7
    ldr r3, =0x28e2aef1             @ erase(fb, fb, widget): black over the last text and the new
    blx r3
    mov r0, r4
    mov r1, r4
    mov r2, r7
    ldr r3, =0x28e2ae39             @ draw(fb, fb, widget)
    blx r3
    pop {pc}

dm_used_of_budget:                     @ r6 the blocks' sum, r1 where the text goes -> r0 past "sum/75"
    push {lr}
    mov r0, r6
    bl dm_digits
    movs r2, #'/'
    strb r2, [r0], #1
    mov r1, r0
    movs r0, #dm_BUDGET
    bl dm_digits
    pop {pc}

dm_small_wipe:                         @ r4 the framebuffer: black over the room Small's widest total takes
    push {lr}
    sub sp, #12                     @ 0 height, 4 colour, 8 anchor
    movs r0, #(5 * dm_SMALL_SCALE)
    str r0, [sp]
    movs r0, #0
    str r0, [sp, #4]
    str r0, [sp, #8]
    mov r0, r4
    movw r1, #(dm_TOTAL_RIGHT - dm_SMALL_WIDTH)
    movs r2, #(dm_SMALL_TOP - 5 * dm_SMALL_SCALE)
    movs r3, #dm_SMALL_WIDTH
    ldr.w r12, =0x100017e9
    blx r12
    add sp, #12
    pop {pc}

dm_blocks_total:                       @ -> r0 the blocks' sum in per cent, or -1 with no DSP model; takes and releases the DSP model lock
    push {r3, r4, r7, lr}
    ldr r7, =0x2844c5e8
    ldr r7, [r7]
    mvn r4, #0
    cbz r7, dm_blocks_none
    movs r0, #0
    ldr r3, =0x28e0db89
    blx r3
    bl dm_sum_blocks
    mov r4, r0
    movs r0, #0
    ldr r3, =0x28e0dba1
    blx r3
dm_blocks_none:
    mov r0, r4
    pop {r3, r4, r7, pc}

dm_sum_blocks:                         @ r7 the DSP model, under its lock -> r0 the blocks' sum in per cent
    push {r4-r6, lr}
    movs r4, #0
    movs r6, #0
dm_sum:                                @ each block rounded as shown, so the shown numbers add up to the sum
    mov r0, r6
    bl dm_cost_of
    cmp r0, #0
    blt dm_summed
    adds r0, #50
    movs r2, #100
    udiv r0, r0, r2
    add r4, r0
dm_summed:
    adds r6, #1
    cmp r6, #16
    bne dm_sum
    mov r0, r4
    pop {r4-r6, pc}

dm_cost_of:                            @ r0 a block record's index, r7 the DSP model -> r0 the block's cost (hundredths of a per cent), or -1
    movs r2, #0x54
    mla r0, r0, r2, r7
    ldr r0, [r0, #0x14]             @ the block's handle among the preset's nodes
    cmp r0, #0x4b
    bhi dm_no_cost
    add.w r1, r7, #0x4400           @ the node table, as 0x28e0904c and 0x28dfa864 find it
    ldr r1, [r1]
    add.w r1, r1, r0, lsl #2
    ldr r1, [r1, #0x24]
    cbz r1, dm_no_cost
    ldrb r2, [r1, #5]
    cmp r2, #1
    bne dm_no_cost                     @ kind 1: a block object
    ldr r0, [r1, #0x44]             @ its cost, set at block load and summed into the preset total
    bx lr
dm_no_cost:
    mvn r0, #0
    bx lr

dm_number:                             @ r0 an image widget, r1 a number 0..999, r4 the framebuffer: in black at the block's centre
    push {r5-r11, lr}
    sub sp, #16                     @ 0 digits, 8 block side
    mov r5, r0
    mov r0, r1
    mov r1, sp
    bl dm_digits
    mov r1, sp
    subs r7, r0, r1
    ldr r9, [r5, #0x14]
    ldr r10, [r5, #0x18]
    cmp r10, r9
    ite hi
    movhi r0, r9
    movls r0, r10
    str r0, [sp, #8]                @ the block is the square at the top of its image: move mode lifts it in a 28x40 one
    movs r11, #2
dm_fit:                                @ the icon redraw erases only its own rectangle, so the digits must stay a pixel inside it
    lsls r0, r7, #2
    mul r0, r0, r11
    sub r0, r0, r11                 @ width: 3 columns and a 1-column gap per digit, at the scale
    adds r1, r0, #2
    cmp r1, r9
    bgt dm_smaller
    add r1, r11, r11, lsl #2
    adds r1, #2
    ldr r2, [sp, #8]
    cmp r1, r2
    ble dm_fits
dm_smaller:
    subs r11, #1
    bne dm_fit
    b dm_number_out
dm_fits:
    adr.w r12, dm_style
    str r11, [r12]
    movs r1, #0
    str r1, [r12, #4]               @ black
    mov r6, r0
    ldrb r3, [r5, #0x1c]            @ the widget's anchor 0..8: column picks no, half or whole width left of x, row the same for height below y
    movs r2, #3
    udiv r1, r3, r2
    mls r0, r1, r2, r3
    mul r0, r0, r9
    mul r1, r1, r10
    ldr r2, [r5, #0xc]
    sub.w r2, r2, r0, asr #1
    add.w r2, r2, r9, asr #1        @ centre x
    sub.w r9, r2, r6, asr #1        @ the number's left edge
    ldr r2, [r5, #0x10]
    sub.w r2, r2, r1, asr #1
    add r2, r2, r10                 @ top edge
    ldr r3, [sp, #8]
    sub.w r2, r2, r3, asr #1        @ centre y of the block
    add r3, r11, r11, lsl #2
    adds r3, #1
    add.w r3, r2, r3, lsr #1        @ the number's top edge
    mov r2, r9
    mov r1, r7
    mov r0, sp
    bl dm_put
dm_number_out:
    add sp, #16
    pop {r5-r11, pc}

dm_digits:                             @ r0 a number (999 at most), r1 where its ASCII digits go, most significant first -> r0 past them
    push {r4, lr}
    movw r2, #999
    cmp r0, r2
    it hi
    movhi r0, r2
    movs r3, #1
    cmp r0, #10
    it hs
    movhs r3, #2
    cmp r0, #100
    it hs
    movhs r3, #3
    adds r1, r1, r3
    mov r4, r1
    movs r2, #10
dm_digit:
    udiv r12, r0, r2
    mls r3, r12, r2, r0
    adds r3, #'0'
    strb r3, [r1, #-1]!
    movs r0, r12
    bne dm_digit
    mov r0, r4
    pop {r4, pc}

dm_put:                                @ r0 ASCII digits and /, r1 how many, r2 left edge, r3 top edge, r4 the framebuffer; scale and colour from style
    push {r5-r11, lr}
    sub sp, #16                     @ 0 fill height (the scale), 4 colour, 8 anchor, 12 top edge
    adr.w r12, dm_style
    ldr r5, [r12]
    str r5, [sp]
    ldr r5, [r12, #4]
    str r5, [sp, #4]
    movs r5, #0
    str r5, [sp, #8]                @ anchor 0: x, y the bottom left corner
    str r3, [sp, #12]
    mov r8, r0
    mov r7, r1
    mov r5, r2
    cmp r7, #0
    beq dm_put_out
dm_glyph:
    ldrb r0, [r8], #1
    cmp r0, #'/'
    it eq
    moveq r0, #('0' + 10)           @ the font's eleventh glyph
    subs r0, #'0'
    adr.w r1, dm_font
    ldrh.w r9, [r1, r0, lsl #1]
    ldr r6, [sp, #12]
    ldr r3, [sp]
    subs r6, r6, r3                 @ the top row's bottom edge
    movs r10, #5
dm_row:
    movs r11, #0
dm_col:
    tst r9, #0x4000
    beq dm_off
    ldr r3, [sp]
    mla r1, r11, r3, r5
    mov r2, r6
    mov r0, r4
    ldr.w r12, =0x100017e9
    blx r12
dm_off:
    lsl.w r9, r9, #1
    adds r11, #1
    cmp r11, #3
    bne dm_col
    ldr r3, [sp]
    subs r6, r6, r3
    subs r10, #1
    bne dm_row
    ldr r3, [sp]
    add.w r5, r5, r3, lsl #2
    subs r7, #1
    bne dm_glyph
dm_put_out:
    add sp, #16
    pop {r5-r11, pc}


.ltorg
.balign 4
dm_style:                              @ the scale and colour put draws with
    .word 2, 0
dm_drawn:                              @ nonzero while the browser shows labels
    .word 0
dm_small_drawn:                        @ nonzero while Small's digits are in the framebuffer
    .word 0
dm_large_shown:                        @ nonzero while Large may have the widget showing
    .word 0
dm_font:                               @ 3x5 glyphs, bit 14 the top left pixel, rows of 3 bits: 0..9, then /
    .hword 0b111101101101111, 0b010110010010111, 0b111001111100111, 0b111001111001111, 0b101101111001001
    .hword 0b111100111001111, 0b111100111101111, 0b111001001001001, 0b111101111101111, 0b111101111001111
    .hword 0b001001010100100                    @ /
.balign 4
dm_total_widget:                       @ the total's text widget
    .space 0x30
dm_total_node:
    .space 0x28
dm_total_text:                         @ 999/75 at most
    .space 8
dm_total_made:
    .byte 0
