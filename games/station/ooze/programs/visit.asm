; visit [COMPUTER]: reads the bulletin board that `board` has opened on another computer, or on this one.
; Pages have numbers from 100 to 999, and docs/station/OOZE.md says what their colors are written like.
        .console 3
        .title "visit"
        .id    "visit"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"
        .include "../../shared/clock.asm"
        .include "../../shared/board.asm"

FIRST_ROW  = 3                          ; of the page on the screen, from 1
LAST_ROW   = TERMINAL_ROWS
TRIES      = 5
PATIENCE   = 60                         ; hundredths of a second without an answer, for each try
MOST_NAME  = 20                         ; letters
MOST_ROW   = 220                        ; bytes of a line that a person types

        .var channel, 2                 ; the stream
        .var host, 2                    ; the computer with the board, or TO_ALL until one answers
        .var number, 2                  ; of the last question
        .var question, 256
        .var question_bytes, 4
        .var answer, 256
        .var got, 4                     ; a bit for each piece that has come
        .var coming, MOST_PIECES * PIECE_SIZE   ; a page of which pieces are missing
        .var coming_end, 4
        .var text, MOST_PIECES * PIECE_SIZE     ; the one on the screen
        .var text_end, 4
        .var page, 2                    ; what is on the screen
        .var part, 2
        .var parts, 2
        .var guests, 2
        .var typed, 2                   ; digits of a page's number
        .var typed_page, 2
        .var message, 4                 ; what to say in the last row, or 0
        .var key, 8
        .var name, MOST_NAME + 1
        .var row, MOST_ROW + 1

start:  call take_arguments
        mov  r0, #TO_ALL
        stw  [host], r0
        call next_argument
        jeq  @any
        call parse_number
        jne  @usage
        cmpp p0, #4
        jgeu @usage
        stw  [host], r0
@any:   mov  r0, #0
        call ooze_channel
        stw  [channel], r0
        movp p1, p0
        movp p0, #own_name
        cmpp p1, #0
        jlts @wrong
        mov  r0, #99                    ; the first page there is
        mov  r1, #0
        mov  r2, #WAY_NEXT
        call ask_page
        cmpp p0, #0
        jlts @alone
        cmp  r0, #ALL_WELL
        jne  @empty
        mov  r0, #TERMINAL_KEYS
        call ooze_terminal
@next:  call show_page
        call read_key
        movp p0, #0
        stp  [message], p0
        call do_key
        jmp  @next
@usage: movp p0, #@how
        jmp  usage
@wrong: call complain
        jmp  fail
@empty: movp p0, #no_pages
        jmp  @say
@alone: movp p0, #nobody
@say:   call print
        jmp  fail
@how:   .byte "Type visit, or visit and the number of a computer from 0 to 3.\n", 0
own_name:
        .byte "visit", 0
nobody: .byte "No board answers. Type board on the computer that should have one.\n", 0
no_pages:
        .byte "The board has no pages.\n", 0

; ---- Questions and answers

; Ask for a page.
; In: r0 = page, r1 = part, r2 = way. Out: p0 = a result from board.asm, or below 0 if nobody answers. The
; page is in `text` if all went well.
ask_page:
        stw  [question + ASK_PAGE_AT], r0
        stw  [question + ASK_PART], r1
        stw  [question + ASK_WAY], r2
        mov  r0, #ASK_PAGE
        stb  [question + ASK_WHAT], r0
        movp p0, #ASK_SIZE
        stp  [question_bytes], p0
; The same for a question that is ready but for its number.
ask:    push r8
        push r9
        ldw  r0, [number]
        add  r0, #1
        stw  [number], r0
        mov  r8, #TRIES
@again: movp p0, #0
        stp  [got], p0
        stp  [coming_end], p0
        ldw  r1, [host]
        call send_question
        ldw  r0, [host]                 ; a board on this computer comes after all others
        cmp  r0, #TO_ALL
        jne  @wait
        call ooze_network
        mov  r4, #1
        shl  r4, r2
        cmp  r0, r4                     ; there is nobody else, or not even a network
        jeq  @self
        test r0, r0
        jeq  @self
        cmp  r8, #TRIES
        jeq  @wait
@self:  mov  r1, r2
        call send_question
@wait:  mov  r9, #PATIENCE
@look:  call take_answer
        test r0, r0
        jeq  @nothing
        cmp  r0, #2
        jeq  @all
        jmp  @wait
@nothing:
        movp p0, #1
        call ooze_sleep
        sub  r9, #1
        jne  @look
        ldb  r0, [question + ASK_WHAT]  ; it may have been written, and only the answer lost
        cmp  r0, #ASK_WRITE
        jeq  @lost
        sub  r8, #1
        jne  @again
@lost:  movp p0, #-1
        jmp  @done
@all:   ldw  r0, [answer + ANSWER_RESULT]
        ext  p0, r0
@done:  pop  r9
        pop  r8
        cmpp p0, #0
        ret

; In: r1 = for which computer.
send_question:
        ldw  r0, [number]
        stb  [question + ASK_NUMBER], r0
        ldw  r0, [channel]
        mov  r6, #BOARD_CHANNEL
        movp p1, #question
        ldp  p2, [question_bytes]
        jmp  ooze_send

; Take a piece of the answer, if one has come.
; Out: r0 = 0 if none has, 1 if more have to come, or 2 if that was the last.
take_answer:
        ldw  r0, [channel]
        mov  r1, #1
        movp p1, #answer
        call ooze_receive
        cmpp p0, #0
        jles @none
        cmpp p0, #ANSWER_TEXT           ; whatever is not an answer to the question does not count
        jltu take_answer
        ldb  r4, [answer + ANSWER_WHAT]
        ldb  r5, [question + ASK_WHAT]
        cmp  r4, r5
        jne  take_answer
        ldb  r4, [answer + ANSWER_NUMBER]
        ldb  r5, [question + ASK_NUMBER]
        cmp  r4, r5
        jne  take_answer
        ldw  r4, [host]
        cmp  r4, #TO_ALL                ; the first one that answers is the board
        jne  @known
        stw  [host], r2
        mov  r4, r2
@known: cmp  r2, r4
        jne  take_answer
        ldw  r4, [answer + ANSWER_RESULT]
        cmp  r4, #ALL_WELL
        jne  @last
        ldb  r4, [answer + ANSWER_WHAT]
        cmp  r4, #ASK_WRITE
        jeq  @last
        subp p0, #ANSWER_TEXT           ; the bytes of the piece
        cmpp p0, #PIECE_SIZE
        jgtu take_answer
        movp p3, p0
        ldw  r0, [answer + ANSWER_PIECE]
        cmp  r0, #MOST_PIECES
        jgeu take_answer
        movp p1, #1
        shlp p1, r0
        ldp  p2, [got]
        or   r4, r2
        or   r5, r3
        stp  [got], p2
        mov  r4, #PIECE_SIZE
        mul  p1, r0, r4
        addp p1, #coming
        movp p2, #answer + ANSWER_TEXT
@byte:  cmpp p3, #0
        jeq  @copied
        ldb  r0, [p2]
        stb  [p1], r0
        addp p1, #1
        addp p2, #1
        subp p3, #1
        jmp  @byte
@copied:
        ldp  p0, [coming_end]
        cmpp p1, p0
        jleu @all
        stp  [coming_end], p1
@all:   ldw  r0, [answer + ANSWER_PIECES]
        cmp  r0, #MOST_PIECES
        jgtu @more
        movp p1, #-1                    ; as many bits as there are pieces
        mov  r4, #MOST_PIECES
        sub  r4, r0
        shrp p1, r4
        ldp  p0, [got]
        cmpp p0, p1
        jne  @more
        ldw  r0, [answer + ANSWER_PAGE]
        stw  [page], r0
        ldw  r0, [answer + ANSWER_PART]
        stw  [part], r0
        ldw  r0, [answer + ANSWER_PARTS]
        stw  [parts], r0
        ldw  r0, [answer + ANSWER_GUESTS]
        stw  [guests], r0
        movp p0, #coming
        movp p1, #text
        ldp  p2, [coming_end]
@move:  cmpp p0, p2
        jeq  @moved
        ldb  r6, [p0]
        stb  [p1], r6
        addp p0, #1
        addp p1, #1
        jmp  @move
@moved: stp  [text_end], p1
@last:  mov  r0, #2
        ret
@more:  mov  r0, #1
        ret
@none:  mov  r0, #0
        ret

; ---- The screen

show_page:
        push r8
        pushp p5
        movp p0, #@bar
        call print
        movp p0, #@page
        call print
        ldw  r0, [page]
        ext  p0, r0
        call print_number
        ldw  r0, [parts]
        cmp  r0, #1
        jeq  @whose
        movp p0, #@part
        call print
        ldw  r0, [part]
        add  r0, #1
        ext  p0, r0
        call print_number
        mov  r0, #'/'
        call put_char
        ldw  r0, [parts]
        ext  p0, r0
        call print_number
@whose: movp p0, #@middle
        call print
        ldw  r0, [host]
        ext  p0, r0
        call print_number
        ldp  p0, [CLOCK]
        call work_out_date
        call write_date
        mov  r0, #0
        stb  [date_text + 16], r0
        movp p0, #@right
        call print
        movp p0, #date_text
        call print
        movp p0, #@bar_ends
        call print

        ldp  p5, [text_end]
        movp p4, #text
        mov  r12, #PAGE_ROWS
@row:   call show_row
        sub  r12, #1
        jne  @row
        movp p0, #@under
        call print
        call show_last_row
        call flush
        popp p5
        pop  r8
        ret
@bar:   .byte 27, "[?25l", 27, "[H", 27, "[97;44m", 27, "[K", 0
@page:  .byte " Page ", 0
@part:  .byte "   Part ", 0
@middle:
        .byte 27, "[1;32HThe board of computer ", 0
@right: .byte 27, "[1;64H", 0
@under: .byte 27, "[J", 0               ; what was typed may be there
@bar_ends:
        .byte 27, "[m\n", 27, "[K\n", 0

; Write a row of the page.
; In: p4 = where in the text, p5 = its end. Out: p4 = the next row.
show_row:
        push r12
        push r13
        mov  r12, #TERMINAL_COLUMNS     ; letters that still fit
@next:  cmpp p4, p5
        jeq  @end
        ldb  r13, [p4]
        addp p4, #1
        cmp  r13, #10
        jeq  @end
        cmp  r13, #'{'
        jne  @letter
        call show_color
        jeq  @next
@letter:
        test r12, r12
        jeq  @next                      ; the rest of a long row is not seen
        cmp  r13, #32
        jltu @strange                   ; nothing that a board sends does more than write
        cmp  r13, #127
        jltu @write
@strange:
        mov  r13, #'?'
@write: mov  r0, r13
        call put_char
        sub  r12, #1
        jmp  @next
@end:   test r12, r12
        jeq  @full
        movp p0, #@rest                 ; in the last color of the paper
        call print
@full:  movp p0, #@down
        call print
        pop  r13
        pop  r12
        ret
@rest:  .byte 27, "[K", 0
@down:  .byte 27, "[m\n", 0

; Write the code for a color such as `{red}` or `{on blue}`, or for `{plain}`, which ends them.
; In: p4 = after the `{`. Out: p4 = after the `}` and Z is set, or it is clear if that is no color.
show_color:
        push r14
        movp p0, p4
        mov  r14, #0
        movp p1, #@plain
        call @starts
        jeq  @found
        mov  r14, #90                   ; bright letters
        movp p1, #@on
        call @starts
        jne  @ink
        mov  r14, #40                   ; paper
        addp p4, #3
@ink:   movp p3, #colors
@next:  movp p1, p3
        call @starts
        jeq  @found
        addp p3, #8
        add  r14, #1
        cmpp p3, #colors + 8 * 8
        jne  @next
        movp p4, p0                     ; as it was
        mov  r0, #1
        test r0, r0
        jmp  @done
@found: movp p4, p2
        cmp  r14, #90                   ; bright black would be gray
        jne  @write
        movp p0, #@not_bright
        call print
        mov  r14, #30
@write:
        movp p0, #@code
        call print
        ext  p0, r14
        call print_number
        mov  r0, #'m'
        call put_char
        cmp  r0, r0
@done:  pop  r14
        ret
; Whether the text at p4 goes on with the one at p1. Out: Z is set if so, and p2 = after it. Changes r2 and
; r3.
@starts:
        pushp p3
        movp p2, p4
@look:  ldb  r6, [p1]
        test r6, r6
        jeq  @same
        cmpp p2, p5
        jeq  @other
        ldb  r7, [p2]
        cmp  r6, r7
        jne  @other
        addp p1, #1
        addp p2, #1
        jmp  @look
@other: mov  r6, #1
        test r6, r6
@same:  popp p3
        ret
@on:    .byte "on ", 0
@plain: .byte "plain}", 0
@code:  .byte 27, "[", 0
@not_bright:
        .byte 27, "[39m", 0

colors: .byte "black}", 0, 0            ; in the order of their numbers, 8 bytes each
        .byte "red}", 0, 0, 0, 0
        .byte "green}", 0, 0
        .byte "yellow}", 0
        .byte "blue}", 0, 0, 0
        .byte "purple}", 0
        .byte "cyan}", 0, 0, 0
        .byte "white}", 0, 0

; Say what can be done, or what went wrong.
show_last_row:
        movp p0, #to_last_row
        call print
        ldw  r0, [typed]
        test r0, r0
        jne  @digits
        ldp  p0, [message]
        cmpp p0, #0
        jeq  @keys
        call print
        jmp  @end
@digits:
        movp p0, #@page
        call print
        ldw  r0, [typed_page]
        ext  p0, r0
        call print_number
        mov  r0, #'_'
        call put_char
        jmp  @end
@keys:  movp p0, #@pages
        call print
        ldw  r0, [parts]
        cmp  r0, #1
        jeq  @one
        movp p0, #@parts
        call print
@one:   ldw  r0, [guests]
        test r0, r0
        jeq  @leave
        movp p0, #@write
        call print
@leave: movp p0, #@escape
        call print
@end:   movp p0, #@done
        jmp  print
@page:  .byte " Page ", 0
@pages: .byte " Type a number   Left, Right: other pages", 0
@parts: .byte "   Up, Down: parts", 0
@write: .byte "   W: write", 0
@escape:
        .byte "   Q: leave", 0
@done:  .byte 27, "[m", 0
to_last_row:
        .byte 27, "[29;1H", 27, "[30;42m", 27, "[K", 0

; ---- Keys

read_key:
        movp p0, #0
        stp  [key], p0
        mov  r0, #INPUT
        movp p1, #key
        movp p2, #8
        call ooze_read
        cmpp p0, #0
        jles leave
        cmp  r0, #1
        jne  @done
        ldb  r0, [key]                  ; Escape alone, and Control and C
        cmp  r0, #27
        jeq  leave
        cmp  r0, #3
        jeq  leave
@done:  ret

leave:  movp p0, #@clear
        call print
        jmp  succeed
@clear: .byte 27, "[m", 27, "[2J", 27, "[H", 27, "[?25h", 0

do_key: ldb  r0, [key]
        cmp  r0, #27
        jeq  @arrow
        mov  r1, r0
        sub  r1, #'0'
        cmp  r1, #10
        jltu @digit
        mov  r1, #0                     ; anything else ends a number
        stw  [typed], r1
        cmp  r0, #' '
        jeq  @down
        or   r0, #$20
        cmp  r0, #'q'
        jeq  leave
        cmp  r0, #'w'
        jeq  write
        ret
@digit: ldw  r2, [typed]
        test r2, r2
        jne  @more
        test r1, r1                     ; no page starts with 0
        jeq  @ignore
        mov  r3, #0
        jmp  @add
@more:  ldw  r3, [typed_page]
        mov  r4, r3
        shl  r3, #2
        add  r3, r4
        shl  r3, #1
@add:   add  r3, r1
        stw  [typed_page], r3
        add  r2, #1
        cmp  r2, #3
        jeq  @go
        stw  [typed], r2
@ignore:
        ret
@go:    mov  r2, #0
        stw  [typed], r2
        mov  r0, r3
        mov  r1, #0
        mov  r2, #WAY_THIS
        jmp  go_to
@arrow: mov  r0, #0
        stw  [typed], r0
        ldb  r0, [key + 2]
        cmp  r0, #'A'
        jeq  @up
        cmp  r0, #'B'
        jeq  @down
        cmp  r0, #'5'                   ; Page Up and Page Down
        jeq  @up
        cmp  r0, #'6'
        jeq  @down
        mov  r2, #WAY_NEXT
        cmp  r0, #'C'
        jeq  @other
        mov  r2, #WAY_BACK
        cmp  r0, #'D'
        jne  @ignore
@other: ldw  r0, [page]
        mov  r1, #0
        jmp  go_to
@up:    ldw  r1, [part]
        sub  r1, #1
        jges @part
        ret
@down:  ldw  r1, [part]
        add  r1, #1
        ldw  r0, [parts]
        cmp  r1, r0
        jgeu @ignore
@part:  ldw  r0, [page]
        mov  r2, #WAY_THIS

; Show another page, or say why not.
; In: as for `ask_page`.
go_to:  push r0
        push r2
        call ask_page
        pop  r2
        pop  r3
        jlts @lost
        cmp  r0, #ALL_WELL
        jeq  @done
        cmp  r0, #NO_PAGE
        jeq  @no_page
        jmp  say_result
@no_page:
        cmp  r2, #WAY_THIS
        jne  @last
        movp p0, #@none
        jmp  @say
@last:  movp p0, #@end
        jmp  @say
@lost:  movp p0, #@gone
@say:   stp  [message], p0
@done:  ret
@none:  .byte " There is no such page.", 0
@end:   .byte " That was the last page.", 0
@gone:  .byte " The board does not answer.", 0

; In: r0 = a result other than ALL_WELL.
say_result:
        movp p1, #@no_guests
        cmp  r0, #NOT_FOR_YOU
        jeq  @say
        movp p1, #@full
        cmp  r0, #PAGE_FULL
        jeq  @say
        movp p1, #@not_now
@say:   stp  [message], p1
        ret
@no_guests:
        .byte " Visitors cannot write on this page.", 0
@full:  .byte " This page is full.", 0
@not_now:
        .byte " The board cannot do that now. Try again later.", 0

; ---- Writing

; Ask for a name, the first time, and for what to write, and send it.
write:  ldw  r0, [guests]
        test r0, r0
        jne  @fine
        mov  r0, #NOT_FOR_YOU
        jmp  say_result
@fine:  mov  r0, #TERMINAL_LINES
        call ooze_terminal
        ldb  r0, [name]
        test r0, r0
        jne  @named
        movp p0, #@who
        call read_row
        cmpp p1, #0
        jeq  @nothing
        movp p2, #name
        mov  r0, #MOST_NAME
@letter:
        ldb  r1, [p1]
        stb  [p2], r1
        test r1, r1
        jeq  @named
        addp p1, #1
        addp p2, #1
        sub  r0, #1
        jne  @letter
        mov  r1, #0
        stb  [p2], r1
@named: movp p0, #@what
        call read_row
        cmpp p1, #0
        jeq  @nothing
        pushp p1
        movp p2, #question + ASK_TEXT
        movp p1, #name
        call @copy
        mov  r0, #':'
        stb  [p2], r0
        mov  r0, #' '
        stb  [p2 + 1], r0
        addp p2, #2
        popp p1
        call @copy
        subp p2, #question
        stp  [question_bytes], p2
        ldw  r0, [page]
        stw  [question + ASK_PAGE_AT], r0
        mov  r0, #WAY_THIS
        stw  [question + ASK_WAY], r0
        mov  r0, #ASK_WRITE
        stb  [question + ASK_WHAT], r0
        call ask
        jlts @lost
        cmp  r0, #ALL_WELL
        jne  @refused
        call @keys
        ldw  r0, [page]
        mov  r1, #LAST_PART
        mov  r2, #WAY_THIS
        jmp  go_to
@refused:
        call say_result
        jmp  @keys
@lost:  movp p0, #@gone
        stp  [message], p0
@nothing:
@keys:  mov  r0, #TERMINAL_KEYS
        jmp  ooze_terminal
; In: p1 = text, p2 = where to. Out: p2 = after it. It stops where the message is full.
@copy:  cmpp p2, #question + MOST_TEXT
        jeq  @copied
        ldb  r0, [p1]
        test r0, r0
        jeq  @copied
        stb  [p2], r0
        addp p1, #1
        addp p2, #1
        jmp  @copy
@copied:
        ret
@who:   .byte 27, "[m", 27, "[K", 27, "[?25hYour name: ", 0
@what:  .byte 27, "[29;1H", 27, "[m", 27, "[K", 27, "[?25hYour words: ", 0
@gone:  .byte " The board did not answer. Look whether your words are there.", 0

; Let a person type a row at the bottom of the screen.
; In: p0 = what to ask. Out: p1 = `row`, ending in 0, or p1 = 0 if it is empty.
read_row:
        pushp p0
        movp p0, #to_last_row
        call print
        popp p0
        call print
        call flush
        mov  r0, #INPUT
        movp p1, #row
        movp p2, #MOST_ROW
        call ooze_read
        cmpp p0, #1                     ; a row has at least its end
        jles @empty
        movp p1, #row - 1
        addp p1, p0
        mov  r0, #0
        stb  [p1], r0
        movp p1, #row
        ret
@empty: movp p1, #0
        ret
