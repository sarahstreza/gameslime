; Reading lines from the files that are a program's arguments, one after another, or from its input if
; there are none. Include it after tool.asm, and call `take_arguments` first.
;
;       @next:  call next_line
;               jne  @end               ; there are no more
;               call print              ; p0 is the line, without its end
;               call new_line
;               jmp  @next

LINE_LONGEST = 4096                     ; longer ones come in parts
READ_AT_ONCE = 16384

        .var line_text, LINE_LONGEST + 1
        .var line_file, 4               ; the file's name, or 0 for the input
        .var line_stream, 2             ; its number
        .var lines_state, 2             ; 0 before the first file, 1 in one, 2 after the last
        .var whole_lines, 2             ; 1 if a file's last line gets an end when it has none
        .var last_byte, 2
        .var lines_failed, 2            ; 1 if a file could not be read
        .var read_at, 4                 ; what is next in `read_bytes`
        .var read_end, 4
        .var read_bytes, READ_AT_ONCE

; Out: Z is set, p0 = the line, which ends in 0, and p1 = its length. Otherwise there are no more, and
; r0 = 1 if a file could not be read.
next_line:
        pushp p4
        movp p4, #line_text
        mov  r0, #1
        stw  [whole_lines], r0
@next:  call next_byte
        jne  @end
        cmp  r0, #10
        jeq  @have
        stb  [p4], r0
        addp p4, #1
        cmpp p4, #line_text + LINE_LONGEST
        jne  @next
@have:  mov  r0, #0
        stb  [p4], r0
        movp p1, p4
        movp p0, #line_text
        subp p1, p0
        popp p4
        cmp  r0, r0
        ret
@end:   popp p4
        mov  r1, #1
        test r1, r1
        ret

; Out: Z is set and r0 = the next byte. Otherwise there are no more, and r0 = 1 if a file could not be read.
next_byte:
        ldp  p1, [read_at]
        ldp  p2, [read_end]
        cmpp p1, p2
        jeq  @more
@take:  ldb  r0, [p1]
        addp p1, #1
        stp  [read_at], p1
        stw  [last_byte], r0
@give:  cmp  r0, r0
        ret
@more:  ldw  r0, [lines_state]
        cmp  r0, #1
        jeq  @read
        jgtu @end
        ldw  r0, [arguments_left]
        test r0, r0
        jne  @file
        mov  r0, #INPUT
        stw  [line_stream], r0
        jmp  @opened
@file:  call next_argument
        jeq  @last
        stp  [line_file], p0
        mov  r2, #OPEN_READ
        call ooze_open
        cmpp p0, #0
        jlts @wrong
        stw  [line_stream], r0
@opened:
        mov  r0, #1
        stw  [lines_state], r0
        mov  r0, #10
        stw  [last_byte], r0
@read:  ldw  r0, [line_stream]
        movp p1, #read_bytes
        movp p2, #READ_AT_ONCE
        call ooze_read
        cmpp p0, #0
        jeq  @file_ends
        jlts @wrong
        movp p1, #read_bytes
        addp p0, p1
        stp  [read_end], p0
        jmp  @take
@file_ends:
        ldw  r1, [whole_lines]
        ldw  r2, [last_byte]
        mov  r0, #10
        stw  [last_byte], r0
        test r1, r1
        jeq  @close
        cmp  r2, r0
        jne  @give
@close:
        ldp  p0, [line_file]
        cmpp p0, #0
        jeq  @last
        ldw  r0, [line_stream]
        call ooze_close
        jmp  @file
@wrong: movp p1, p0
        ldp  p0, [line_file]
        cmpp p0, #0
        jne  @say
        movp p0, #@input
@say:   call complain
        mov  r0, #1
        stw  [lines_failed], r0
        ldp  p0, [line_file]
        cmpp p0, #0
        jne  @file
@last:  mov  r0, #2
        stw  [lines_state], r0
@end:   ldw  r0, [lines_failed]
        mov  r1, #1
        test r1, r1
        ret
@input: .byte "The input", 0
