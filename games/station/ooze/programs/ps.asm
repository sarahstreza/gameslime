; ps: lists the processes.
        .console 3
        .title "ps"
        .id    "ps"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"

        .var process, PROCESS_SIZE

start:  movp p0, #@head
        call print
        mov  r12, #0                    ; which one
        movp p4, #process
@next:  mov  r0, r12
        movp p1, #process
        call ooze_processes
        cmpp p0, #0
        jles succeed
        ldw  r0, [p4 + PROCESS_NUMBER]
        call @number
        ldw  r0, [p4 + PROCESS_PARENT]
        call @number
        ldp  p0, [p4 + PROCESS_TIME]
        mov  r2, #100
        mod  r10, p0, r2
        div  p0, p0, r2
        mov  r2, #7
        call print_number_wide
        mov  r0, #'.'
        call put_char
        mov  r2, #10
        ext  p0, r10
        div  p0, p0, r2
        add  r0, #'0'
        call put_char
        ext  p0, r10
        mov  r2, #10
        mod  r0, p0, r2
        add  r0, #'0'
        call put_char
        ldp  p0, [p4 + PROCESS_MEMORY]
        addp p0, #1023
        shrp p0, #10
        mov  r2, #7
        call print_number_wide
        ldw  r0, [p4 + PROCESS_STATE]
        shl  r0, #2
        ext  p0, r0
        addp p0, #@states - 4
        ldp  p0, [p0]
        call print
        movp p0, p4
        addp p0, #PROCESS_NAME
        call print
        call new_line
        add  r12, #1
        jmp  @next

@number:
        ext  p0, r0
        mov  r2, #6
        jmp  print_number_wide

@states:
        .long @ready, @waiting, @ended
@head:  .byte 27, "[1mNUMBER PARENT CPU time KBytes  State    Program", 27, "[m\n", 0
@ready:   .byte "  running  ", 0
@waiting: .byte "  waiting  ", 0
@ended:   .byte "  ended    ", 0
