@ vs_guard.s - the Stomp DXL settings kept when the stock code overwrites them (test 300, user 2026-12-10: a preset
@ imported with HX Edit resets them all, saved: the rapporteur's bug, reproduced). They live in the main-store records
@ of the dead float IDs 107, 115 and 116 (menu/virtual_settings_xl.s: an int's bit fields; not an int: every field at
@ its default). Two stock paths write every record: the Global Settings received from the computer (0x28df00dc, from
@ the USB state machine at 0x28e2238a: its records copied with no ID filter, then, if one fails, 0x28e26754 sets all
@ 137 to their defaults: floats) and the menu's reset of the Global Settings (0x28e26754 from 0x28dd4db6, wanted).
@ - vg_usb (at 0x28e2238a): our 3 records noted before the write, set back after it (an int only), the store unsaved.
@ - vg_tick (the LED task's tick, flash.s tc_tick): each record's last int value noted; a record no longer an int set
@   back to it (any other path).
@ - vg_menu_reset (at 0x28dd4db6): the menu's reset left alone, its defaults kept (nothing noted until set again).
@ Included by box_grid.s.

.equ VG_RECORDS, 0x28461654         @ main-store records of 40 bytes: type +8, value +0xc
.equ VG_LOCK,    0x28461640         @ the settings store's mutex
.equ VG_DIRTY,   0x2846164d         @ the main store's unsaved flag: the save worker writes the Globals file
.equ VG_MLOCK,   0x28e2ae81
.equ VG_MUNLOCK, 0x28e2aef9
.equ VG_INT,     2
.equ VG_USB_STOCK, 0x28df00dd       @ (data, length, how): the Global Settings received (Thumb: + 1 for blx)
.equ VG_RESET_STOCK, 0x28e26755     @ (): every record to its default
@ vg_data: +0 the noted bits (1 << i), +1 paused (the menu's reset under way), +4 / +8 / +12 the values noted

vg_rec:                             @ r0 i 0..2 -> r0 its record; r1 used
    adr.w r1, vg_ids
    ldrb r0, [r1, r0]
    movs r1, #40
    mul r0, r0, r1
    ldr r1, =VG_RECORDS
    add r0, r1
    bx lr

.thumb_func
vg_tick:                            @ (): r0-r3 used
    push {r4, r5, r6, lr}
    adr.w r4, vg_data
    ldrb r0, [r4, #1]
    cbnz r0, 9f
    movs r5, #0
1:  mov r0, r5
    bl vg_rec
    mov r6, r0
    ldrb r1, [r6, #8]
    cmp r1, #VG_INT
    bne 3f
    ldr r1, [r6, #12]               @ an int: noted
    add.w r2, r4, #4
    str.w r1, [r2, r5, lsl #2]
    ldrb r1, [r4]
    movs r2, #1
    lsls r2, r5
    orrs r1, r2
    strb r1, [r4]
    b 5f
3:  ldrb r1, [r4]                   @ no longer an int, one noted: set back
    lsr.w r1, r1, r5
    tst r1, #1
    beq 5f
    ldr r0, =VG_LOCK
    ldr r3, =VG_MLOCK
    blx r3
    ldrb r1, [r4, #1]
    cbnz r1, 4f
    ldrb r1, [r6, #8]
    cmp r1, #VG_INT
    beq 4f
    add.w r2, r4, #4
    ldr.w r1, [r2, r5, lsl #2]
    str r1, [r6, #12]
    movs r1, #VG_INT
    strb r1, [r6, #8]
    ldr r0, =VG_DIRTY
    movs r1, #1
    strb r1, [r0]
4:  ldr r0, =VG_LOCK
    ldr r3, =VG_MUNLOCK
    blx r3
5:  adds r5, #1
    cmp r5, #3
    blo 1b
9:  pop {r4, r5, r6, pc}

.thumb_func
vg_usb:                             @ (r0-r3 as the stock's): the Global Settings received, ours kept
    push {r4, r5, r6, r7, lr}
    sub sp, #28                     @ +0 / +8 / +16 type, value per record; +24 the result
    mov r4, r0
    mov r5, r1
    mov r6, r2
    mov r7, r3
    movs r0, #0
1:  push {r0}
    bl vg_rec
    pop {r1}
    add.w r2, sp, r1, lsl #3
    ldrb r3, [r0, #8]
    str r3, [r2]
    ldr r3, [r0, #12]
    str r3, [r2, #4]
    adds r0, r1, #1
    cmp r0, #3
    blo 1b
    mov r0, r4
    mov r1, r5
    mov r2, r6
    mov r3, r7
    ldr r12, =VG_USB_STOCK
    blx r12
    str r0, [sp, #24]
    ldr r0, =VG_LOCK
    ldr r3, =VG_MLOCK
    blx r3
    movs r4, #0                     @ r4 i, r5 changed
    movs r5, #0
2:  mov r0, r4
    bl vg_rec
    add.w r2, sp, r4, lsl #3
    ldr r1, [r2]
    cmp r1, #VG_INT                 @ (not an int before: nothing of ours to keep)
    bne 3f
    ldr r1, [r2, #4]
    ldrb r3, [r0, #8]
    cmp r3, #VG_INT
    bne 4f
    ldr r3, [r0, #12]
    cmp r3, r1
    beq 3f
4:  str r1, [r0, #12]
    movs r1, #VG_INT
    strb r1, [r0, #8]
    movs r5, #1
3:  adds r4, #1
    cmp r4, #3
    blo 2b
    cbz r5, 5f
    ldr r0, =VG_DIRTY
    movs r1, #1
    strb r1, [r0]
5:  ldr r0, =VG_LOCK
    ldr r3, =VG_MUNLOCK
    blx r3
    ldr r0, [sp, #24]
    add sp, #28
    pop {r4, r5, r6, r7, pc}

.thumb_func
vg_menu_reset:                      @ (): the menu's reset of the Global Settings, ours too, not set back
    push {r4, lr}
    adr.w r4, vg_data
    movs r0, #1
    strb r0, [r4, #1]
    ldr r3, =VG_RESET_STOCK
    blx r3
    movs r1, #0
    strb r1, [r4]
    strb r1, [r4, #1]
    pop {r4, pc}

.ltorg
vg_ids:
    .byte 107, 115, 116, 0
.balign 4
vg_data:
    .space 16
