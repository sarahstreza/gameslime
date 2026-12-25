; The smallest useful cartridge for Slime Station 1: it says hello, and what it started from. The disk
; stays as it is.
        .console 3
        .title "Hello, computer"
        .id    "hello3"
        .reset start
        .vblank on_vblank

        .include "shared/keys.asm"
        .include "shared/frames.asm"

start:  mov  r8, r0                     ; the port that the BIOS started, from 1
        movp p0, #on_keys
        stp  [HANDLER_KEYS], p0
        call open_screen
        mov  r0, #1
        movp p1, #title
        call bar_print
        mov  r0, #INT_VBLANK + INT_KEYS
        stw  [INT_ENABLE], r0
        ei
        mov  r0, #GREEN_INK
        stw  [ink], r0
        movp p0, #hello
        call print
        ext  p0, r8
        call print_number
        movp p0, #typing
        call print
@next:  call read_key
        test r1, r1
        jeq  @next
        mov  r0, r1
        call put_char
        jmp  @next

on_vblank:
        pushp p0
        pushp p1
        pushp p2
        pushp p3
        call update_cursor
        ldp  p0, [CLOCK]
        call bar_time
        popp p3
        popp p2
        popp p1
        popp p0
        reti

title:  .byte "Hello, computer", 0
hello:  .byte "\nHello! This program came from port ", 0
typing: .byte ".\nType something. Without its cartridge, the computer starts from its disk.\n\n", 0
