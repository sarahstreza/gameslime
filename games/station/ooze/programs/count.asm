; count [NUMBER]: counts to it, a number each second, or for ever.
        .console 3
        .title "count"
        .id    "count"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"

start:  call take_arguments
        movp p4, #0                     ; the last one, or 0
        movp p5, #0
        call next_argument
        jeq  @next
        call parse_number
        jne  @usage
        movp p4, p0
@next:  addp p5, #1
        movp p0, p5
        call print_number
        call new_line
        call flush
        cmpp p5, p4
        jeq  succeed
        movp p0, #100
        call ooze_sleep
        jmp  @next
@usage: movp p0, #@text
        jmp  usage
@text:  .byte "Type count and perhaps a number.\n", 0
