; wc [FILES]: counts the lines, words and bytes of files together, or of its input.
        .console 3
        .title "wc"
        .id    "wc"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"
        .include "../../shared/lines.asm"

start:  call take_arguments
        movp p4, #0                     ; lines
        movp p5, #0                     ; words
        movp p6, #0                     ; bytes
        mov  r14, #0                    ; 1 inside a word
@next:  call next_byte
        jne  @end
        addp p6, #1
        cmp  r0, #' '
        jleu @space
        test r14, r14
        jne  @next
        mov  r14, #1
        addp p5, #1
        jmp  @next
@space: mov  r14, #0
        cmp  r0, #10
        jne  @next
        addp p4, #1
        jmp  @next
@end:   mov  r14, r0
        movp p0, p4
        mov  r2, #8
        call print_number_wide
        movp p0, p5
        mov  r2, #9
        call print_number_wide
        movp p0, p6
        mov  r2, #9
        call print_number_wide
        call new_line
        mov  r0, r14
        jmp  finish
