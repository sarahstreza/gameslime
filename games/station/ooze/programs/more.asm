; more [FILES]: shows text a page at a time. Space goes on, Enter shows one more row, and Q ends it.
        .console 3
        .title "more"
        .id    "more"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"
        .include "../../shared/lines.asm"

PAGE = TERMINAL_ROWS - 1

        .var key, 8

start:  call take_arguments
        mov  r8, #PAGE                  ; rows until it waits
@next:  call next_line
        jne  finish
        movp p5, p0
        movp p6, p1
        mov  r9, #1                     ; the rows that it takes
@rows:  cmpp p6, #TERMINAL_COLUMNS
        jleu @fits
        subp p6, #TERMINAL_COLUMNS
        add  r9, #1
        jmp  @rows
@fits:  cmp  r9, r8
        jgts @wait
@show:  sub  r8, r9
        movp p0, p5
        call print
        call new_line
        jmp  @next
@wait:  movp p0, #@prompt
        call print
        call flush
        mov  r0, #TERMINAL_KEYS
        call ooze_terminal
@key:   mov  r0, #ERRORS                ; its input can be a pipe
        movp p1, #key
        movp p2, #8
        call ooze_read
        cmpp p0, #0
        jles succeed
        ldb  r14, [key]
        mov  r8, #PAGE
        cmp  r14, #' '
        jeq  @go
        mov  r8, r9
        cmp  r14, #10
        jeq  @go
        cmp  r14, #3
        jeq  @quit
        or   r14, #$20
        cmp  r14, #'q'
        jne  @key
@quit:  movp p0, #@erase
        call print
        jmp  succeed
@go:    movp p0, #@erase
        call print
        mov  r0, #TERMINAL_LINES
        call ooze_terminal
        jmp  @show
@prompt:
        .byte 27, "[7m Space: more   Enter: one row   Q: end ", 27, "[m", 0
@erase: .byte 13, 27, "[K", 0
