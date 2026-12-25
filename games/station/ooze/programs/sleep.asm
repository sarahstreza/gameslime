; sleep SECONDS: does nothing for so long.
        .console 3
        .title "sleep"
        .id    "sleep"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"

start:  call take_arguments
        call next_argument
        jeq  @usage
        call parse_number
        jne  @usage
        cmpp p0, #10000000
        jgtu @usage
        mov  r4, #100                   ; hundredths of a second
        mul  p1, r1, r4
        mul  p0, r0, r4
        add  r1, r2
        call ooze_sleep
        jmp  succeed
@usage: movp p0, #@text
        jmp  usage
@text:  .byte "Type sleep and a number of seconds.\n", 0
