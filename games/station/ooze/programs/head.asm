; head [-NUMBER] [FILES]: shows the first lines, 10 if there is no number.
        .console 3
        .title "head"
        .id    "head"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"
        .include "../../shared/lines.asm"

start:  call take_arguments
        movp p4, #10
        ldw  r0, [arguments_left]
        test r0, r0
        jeq  @next
        ldp  p0, [p1]
        ldb  r2, [p0]
        cmp  r2, #'-'
        jne  @next
        call next_argument
        addp p0, #1
        call parse_number
        jne  @usage
        movp p4, p0
@next:  cmpp p4, #0
        jeq  succeed
        subp p4, #1
        call next_line
        jne  finish
        call print
        call new_line
        jmp  @next
@usage: movp p0, #@text
        jmp  usage
@text:  .byte "Type head, perhaps - and a number, and perhaps names of files.\n", 0
