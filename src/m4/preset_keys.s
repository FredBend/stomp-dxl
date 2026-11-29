@ preset_keys.s - HX Stomp XL 3.80.0: a key of our own after the stock map in the preset file, ported from HXtra's
@ src/m4/preset_keys.s (wisemandenny, GPL-3.0) with the XL addresses (port/SNAPSHOTS_XL_MAP.md section 9). One writer and
@ one finder: bank B (snaps.s, snaps_key_write / snaps_key_found). Included by tap_combo.s; build_tap.py places the sites:
@   0x28df820a  bl SERIALIZE  -> pk_serialize      the preset file's map, then our key
@   0x28df8222  bl TOC_WRITE  -> pk_toc            the TOC's second write, then the map's count with our key
@   0x28df157c  bl SECTION_READ -> pk_section      the load's read of section 10, then our key found in it

.equ PK_SERIALIZE, 0x28df0d35       @ (stream, toc): the preset into its file, a msgpack map after the TOC
.equ PK_TOC_WRITE, 0x28df0c1d       @ (stream, toc): the TOC; the second call leaves the file at the map's count byte
.equ PK_SECTION_READ, 0x28df59e1    @ (file, section, 0, buffer, max): a section of a preset file, by its TOC
.equ PK_PRESET, 0x28d95249          @ () -> the current preset
.equ PK_PRESET_FLAG, 0x28e08811     @ (preset, 1) -> whether the map has key 12; the map has 9 keys more (0x28df0d4e)
.equ PK_NAMES, 12                   @ the last stock key, an array of strings: section 10 starts with it when there
.equ PK_START, -1

.thumb_func
.global pk_serialize
pk_serialize:                       @ in place of the preset file's serializer call (stream, toc): then our key
    push {r3-r7, lr}
    mov r4, r0
    mov r5, r1
    movs r0, #1                     @ the file's save: the serializer's entry flips to bank A for it (snaps.s)
    bl snaps_file_save
    mov r0, r4
    mov r1, r5
    ldr r3, =PK_SERIALIZE
    blx r3
    mov r6, r0
    movs r0, #0
    bl snaps_file_save
    mov r0, r4
    bl snaps_key_write
    adr.w r1, pk_count
    strb r0, [r1]
    mov r0, r6
    pop {r3-r7, pc}

.thumb_func
.global pk_toc
pk_toc:                             @ in place of the TOC's second write (stream, toc): then the map's count, counting our key
    push {r3-r7, lr}
    mov r4, r0
    ldr r3, =PK_TOC_WRITE
    blx r3
    mov r6, r0
    adr.w r5, pk_count
    ldrb r7, [r5]
    cbz r7, 9f
    movs r0, #0
    strb r0, [r5]
    ldr r3, =PK_PRESET
    blx r3
    movs r1, #1
    ldr r3, =PK_PRESET_FLAG
    blx r3
    adds r0, #9                     @ as the serializer counts its keys (0x28df0d4e)
    orr r0, r0, #0x80
    add r0, r7
    strb r0, [r5, #1]
    adds r1, r5, #1
    movs r2, #1
    ldr r0, [r4]
    ldr r3, [r4, #4]
    blx r3
9:  mov r0, r6
    pop {r3-r7, pc}

.thumb_func
.global pk_section
pk_section:                         @ in place of the load's read of section 10 (file, 10, 0, buffer, max on the stack)
    push {r3-r7, lr}
    sub sp, #8
    ldr r12, [sp, #32]
    str.w r12, [sp]
    mov r4, r3
    ldr r12, =PK_SECTION_READ
    blx r12
    mov r5, r0
    mov.w r0, #PK_START
    bl snaps_key_found
    cmp r5, #0
    ble pk_section_done
    mov r6, r4
    add.w r7, r4, r5
    ldrb r2, [r6]
    cmp r2, #PK_NAMES
    bne pk_section_keys
    ldrb r2, [r6, #1]               @ key 12: an array of strings
    cmp r2, #0xdc
    bne pk_section_fixarray
    ldrb r3, [r6, #2]
    ldrb r2, [r6, #3]
    orr.w r3, r2, r3, lsl #8
    adds r6, #4
    b pk_section_names
pk_section_fixarray:
    and r3, r2, #0xf0
    cmp r3, #0x90
    bne pk_section_done
    and r3, r2, #0x0f
    adds r6, #2
pk_section_names:
    cbz r3, pk_section_keys
    cmp r6, r7
    bhs pk_section_done
    ldrb r2, [r6]
    and r1, r2, #0xe0
    cmp r1, #0xa0
    bne pk_section_str8
    and r2, r2, #0x1f
    adds r6, #1
    add r6, r2
    b pk_section_name_done
pk_section_str8:
    cmp r2, #0xd9
    bne pk_section_str16
    ldrb r2, [r6, #1]
    adds r6, #2
    add r6, r2
    b pk_section_name_done
pk_section_str16:
    cmp r2, #0xda
    bne pk_section_nil
    ldrb r2, [r6, #1]
    ldrb r1, [r6, #2]
    orr.w r2, r1, r2, lsl #8
    adds r6, #3
    add r6, r2
    b pk_section_name_done
pk_section_nil:
    cmp r2, #0xc0
    bne pk_section_done
    adds r6, #1
pk_section_name_done:
    subs r3, #1
    b pk_section_names
pk_section_keys:                    @ each key a positive fixint with a bin8 or bin16, to the end or the first that is not
    adds r1, r6, #3
    cmp r1, r7
    bhi pk_section_done
    ldrb r0, [r6]
    cmp r0, #0x80
    bhs pk_section_done
    ldrb r2, [r6, #1]
    cmp r2, #0xc4
    bne pk_section_bin16
    ldrb r2, [r6, #2]
    b pk_section_key
pk_section_bin16:
    cmp r2, #0xc5
    bne pk_section_done
    adds r1, r6, #4
    cmp r1, r7
    bhi pk_section_done
    ldrb r2, [r6, #2]
    ldrb r3, [r6, #3]
    orr.w r2, r3, r2, lsl #8
pk_section_key:                     @ r0 the key, r1 its data, r2 its length
    adds r6, r1, r2
    cmp r6, r7
    bhi pk_section_done
    bl snaps_key_found
    b pk_section_keys
pk_section_done:
    mov r0, r5
    add sp, #8
    pop {r3-r7, pc}

.ltorg
.balign 4
pk_count:                           @ 0 the keys the last serialize wrote, until the TOC counts them; 1 the map's new count
    .word 0
