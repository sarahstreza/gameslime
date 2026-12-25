; grep [-i] TEXT [FILES]: shows the lines that have a text in them. With -i, capitals do not matter.
        .console 3
        .title "grep"
        .id    "grep"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"
        .include "../../shared/lines.asm"

        .var wanted, 4
        .var any_case, 2                ; 1 after -i

start:  call take_arguments
        call next_argument
        jeq  @usage
        ldb  r2, [p0]
        cmp  r2, #'-'
        jne  @text
        ldb  r2, [p0 + 1]
        cmp  r2, #'i'
        jne  @text
        ldb  r2, [p0 + 2]
        test r2, r2
        jne  @text
        mov  r2, #1
        stw  [any_case], r2
        call next_argument
        jeq  @usage
@text:  stp  [wanted], p0
        mov  r8, #1                     ; the result, 0 once a line has it
@next:  call next_line
        jne  @end
        movp p5, p0
        movp p1, p0
@start: ldp  p2, [wanted]
        movp p3, p1
@letter:
        ldb  r0, [p2]
        test r0, r0
        jeq  @found
        call to_small
        mov  r1, r0
        ldb  r0, [p3]
        call to_small
        cmp  r0, r1
        jne  @further
        addp p2, #1
        addp p3, #1
        jmp  @letter
@further:
        ldb  r0, [p1]
        addp p1, #1
        test r0, r0
        jne  @start
        jmp  @next
@found: movp p0, p5
        call print
        call new_line
        mov  r8, #0
        jmp  @next
@end:   or   r0, r8
        jmp  finish
@usage: movp p0, #@help
        jmp  usage
@help:  .byte "Type grep, a text, and perhaps names of files. grep -i takes capitals as small letters.\n", 0

; In: r0 = character. Out: r0 = the same, or its small letter after -i.
to_small:
        ldw  r12, [any_case]
        test r12, r12
        jeq  @done
        cmp  r0, #'A'
        jltu @done
        cmp  r0, #'Z'
        jgtu @done
        add  r0, #32
@done:  ret
