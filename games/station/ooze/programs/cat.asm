; cat [FILES]: writes files, one after another, or its input.
        .console 3
        .title "cat"
        .id    "cat"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"

BUFFER = 16384

        .var buffer, BUFFER

start:  call take_arguments
        mov  r8, #0                     ; the result
        call next_argument
        jne  @file
        mov  r0, #INPUT
        movp p7, #@input
        call @copy
        jmp  @end
@file:  movp p7, p0
        mov  r2, #OPEN_READ
        call ooze_open
        cmpp p0, #0
        jlts @wrong
        push r0
        call @copy
        pop  r0
        call ooze_close
@next:  call next_argument
        jne  @file
@end:   mov  r0, r8
        jmp  ooze_exit
@wrong: movp p1, p0
        movp p0, p7
        call complain
        mov  r8, #1
        jmp  @next

@copy:  push r9
        mov  r9, r0
@read:  mov  r0, r9
        movp p1, #buffer
        movp p2, #BUFFER
        call ooze_read
        cmpp p0, #0
        jeq  @done
        jlts @cannot
        movp p2, p0
        movp p1, #buffer
        mov  r0, #OUTPUT
        call ooze_write
        cmpp p0, #0
        jges @read
        movp p7, #@output
@cannot:
        movp p1, p0
        movp p0, p7
        call complain
        mov  r8, #1
@done:  pop  r9
        ret
@input: .byte "The input", 0
@output:
        .byte "The output", 0
