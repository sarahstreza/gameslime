; format PORT NAME: makes the disk in a port empty, and gives it a name. It asks first.
        .console 3
        .title "format"
        .id    "format"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"

        .var port, 2
        .var name, 4
        .var record, DISK_SIZE
        .var answer, 80

start:  call take_arguments
        ldw  r0, [arguments_left]
        cmp  r0, #2
        jne  @usage
        call next_argument
        call parse_number
        jne  @usage
        stw  [port], r0
        call next_argument
        stp  [name], p0
        movp p0, #@empties              ; say what would be lost
        call print
        ldw  r0, [port]
        ext  p0, r0
        call print_number
        ldw  r0, [port]
        movp p1, #record
        call ooze_disk
        cmpp p0, #0
        jne  @ask
        movp p0, #@called
        call print
        movp p0, #record + DISK_NAME
        call print
@ask:   movp p0, #@sure
        call print
        call flush
        mov  r0, #INPUT
        movp p1, #answer
        movp p2, #80
        call ooze_read
        cmpp p0, #4                     ; `yes` and Enter
        jne  @no
        ldp  p0, [answer]
        movp p1, #'y' | 'e' << 8 | 's' << 16 | 10 << 24
        cmpp p0, p1
        jne  @no
        ldw  r0, [port]
        ldp  p1, [name]
        call ooze_format
        cmpp p0, #0
        jeq  succeed
        movp p1, p0
        movp p0, #@name
        call complain
        jmp  fail
@no:    movp p0, #@nothing
        call print
        jmp  fail
@usage: movp p0, #@text
        jmp  usage
@name:    .byte "format", 0
@empties: .byte "This removes everything on the disk in port ", 0
@called:  .byte ", which is called ", 0
@sure:    .byte ".\nType yes to do it: ", 0
@nothing: .byte "The disk stays as it is.\n", 0
@text:    .byte "Type format, the number of a port, and a name for the disk.\n", 0
