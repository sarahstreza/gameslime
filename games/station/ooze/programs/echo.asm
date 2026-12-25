; echo WORDS: writes its arguments.
        .console 3
        .title "echo"
        .id    "echo"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"

start:  call take_arguments
        call next_argument
        jeq  @end
@next:  call print
        call next_argument
        jeq  @end
        pushp p0
        mov  r0, #' '
        call put_char
        popp p0
        jmp  @next
@end:   call new_line
        jmp  succeed
