; kill NUMBERS: ends processes. ps shows their numbers.
        .console 3
        .title "kill"
        .id    "kill"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"

start:  call take_arguments
        call next_argument
        jeq  @usage
@next:  movp p4, p0
        call parse_number
        jne  @usage
        test r1, r1
        jne  @usage
        call ooze_kill
        cmpp p0, #0
        jges @killed
        movp p1, p0
        movp p0, p4
        call complain
        jmp  fail
@killed:
        call next_argument
        jne  @next
        jmp  succeed
@usage: movp p0, #@text
        jmp  usage
@text:  .byte "Type kill and the numbers of processes. ps shows them.\n", 0
