; board [FOLDER]: opens a bulletin board, which `visit` reads from other computers and from this one.
;
; Its pages are the files with names from 100 to 999 in a folder, which is `/board` unless another is named.
; The first time, it gets a copy of those in `/system/board`. A page can have several parts, of 24 rows
; each. Visitors can add to one whose first row is `{guests}`. docs/station/OOZE.md says more.
        .console 3
        .title "board"
        .id    "board"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"
        .include "../../shared/trees.asm"
        .include "../../shared/clock.asm"
        .include "../../shared/board.asm"

MOST_PAGE = 65536                       ; bytes of a file that are read
FULL_PAGE = MOST_PAGE - 1024            ; visitors can write as long as there are fewer
WRITTEN_COLUMNS = 76                    ; letters in a row of what a visitor wrote

        .var asked, 256
        .var asked_bytes, 2
        .var guest, 2                   ; the computer that asked, and its channel
        .var guest_channel, 2
        .var channel, 2                 ; the stream
        .var answer, 256
        .var page, 2
        .var text, MOST_PAGE
        .var text_end, 4                ; address
        .var entry, ENTRY_SIZE
        .var name, 4                    ; of the page's file
        .var note, 1024                 ; what is added to a page

start:  call take_arguments
        call next_argument
        jne  @named
        movp p0, #own_folder
@named: movp p4, p0
        call ooze_set_folder
        cmpp p0, #NOT_FOUND
        jne  @there
        movp p0, #new_folder
        movp p1, p4
        call copy_tree
        movp p1, p0
        movp p0, #failed_path
        cmpp p1, #0
        jlts @wrong
        movp p0, p4
        call ooze_set_folder
@there: movp p1, p0
        movp p0, p4
        cmpp p1, #0
        jlts @wrong
        mov  r0, #BOARD_CHANNEL
        call ooze_channel
        stw  [channel], r0
        movp p1, p0
        movp p0, #@channel
        cmpp p1, #0
        jlts @wrong
        movp p0, #@open
        call print
        call flush
@next:  ldw  r0, [channel]
        mov  r1, #0
        movp p1, #asked
        call ooze_receive
        cmpp p0, #0
        jlts fail
        stw  [asked_bytes], r0
        stw  [guest], r2
        stw  [guest_channel], r3
        cmp  r0, #ASK_SIZE
        jltu @next
        ldp  p0, [asked]                ; an answer starts with what was asked
        stw  [answer], r0
        ldb  r0, [asked + ASK_WHAT]
        cmp  r0, #ASK_PAGE
        jeq  @page
        cmp  r0, #ASK_WRITE
        jne  @next
        call write_page
        jmp  @next
@page:  call send_page
        jmp  @next
@wrong: call complain
        jmp  fail
@channel:
        .byte "A board", 0
@open:  .byte "The board is open. Type visit on a computer to see it. Control and C close it.\n", 0

own_folder: .byte "/board", 0
new_folder: .byte "/system/board", 0

; ---- Answers

; Answer without a text.
; In: r0 = result.
send_result:
        stw  [answer + ANSWER_RESULT], r0
        mov  r0, #0
        stw  [answer + ANSWER_PIECE], r0
        mov  r0, #1
        stw  [answer + ANSWER_PIECES], r0
        movp p2, #ANSWER_TEXT
; In: p2 = bytes of the message.
send_answer:
        ldw  r0, [channel]
        ldw  r1, [guest]
        ldw  r6, [guest_channel]
        movp p1, #answer
        jmp  ooze_send

; Send the part of a page that somebody asked for.
send_page:
        call find_page
        jne  @none
        call load_page
        cmpp p0, #0
        jlts @not_now
        call find_guests
        stw  [answer + ANSWER_GUESTS], r0
        call count_parts
        stw  [answer + ANSWER_PARTS], r0
        ldw  r1, [asked + ASK_PART]
        cmp  r1, r0
        jltu @part
        mov  r1, r0
        sub  r1, #1
@part:  stw  [answer + ANSWER_PART], r1
        call find_part
        movp p4, p0
        movp p5, p1
        subp p5, p0                     ; its bytes
        cmpp p5, #MOST_PIECES * PIECE_SIZE
        jleu @fits
        movp p5, #MOST_PIECES * PIECE_SIZE
@fits:  movp p0, p5
        addp p0, #PIECE_SIZE - 1
        mov  r2, #PIECE_SIZE
        div  p0, p0, r2
        test r0, r0
        jne  @some
        mov  r0, #1
@some:  stw  [answer + ANSWER_PIECES], r0
        mov  r0, #0
        stw  [answer + ANSWER_PIECE], r0
        stw  [answer + ANSWER_RESULT], r0
@piece: movp p2, #PIECE_SIZE
        cmpp p5, p2
        jgeu @whole
        movp p2, p5
@whole: subp p5, p2
        movp p0, #answer + ANSWER_TEXT
        movp p3, p2
@byte:  cmpp p3, #0
        jeq  @send
        ldb  r2, [p4]
        stb  [p0], r2
        addp p4, #1
        addp p0, #1
        subp p3, #1
        jmp  @byte
@send:  movp p2, p0
        subp p2, #answer
        call send_answer
        ldw  r0, [answer + ANSWER_PIECE]
        add  r0, #1
        stw  [answer + ANSWER_PIECE], r0
        ldw  r1, [answer + ANSWER_PIECES]
        cmp  r0, r1
        jne  @piece
        movp p0, #@reads
        jmp  report
@none:  mov  r0, #NO_PAGE
        jmp  send_result
@not_now:
        mov  r0, #NOT_NOW
        jmp  send_result
@reads: .byte " reads ", 0

; Say who does what: `09:31 Computer 2 reads 100`.
; In: p0 = what.
report: pushp p0
        ldp  p0, [CLOCK]
        call work_out_date
        call write_date
        mov  r0, #0
        stb  [date_text + 16], r0       ; without the seconds
        movp p0, #date_text + 11
        call print
        movp p0, #@computer
        call print
        ldw  r0, [guest]
        ext  p0, r0
        call print_number
        popp p0
        call print
        ldw  r0, [page]
        ext  p0, r0
        call print_number
        call new_line
        jmp  flush
@computer:
        .byte " Computer ", 0

; ---- Pages

; Find the page that somebody means.
; Out: `page` and `name`, and Z is set if there is one.
find_page:
        push r8
        push r9
        push r10
        ldw  r8, [asked + ASK_PAGE_AT]
        ldw  r9, [asked + ASK_WAY]
        mov  r10, #0                    ; the best so far
        movp p0, #@here
        mov  r2, #OPEN_READ
        call ooze_open
        cmpp p0, #0
        jlts @end
        push r0
@next:  pop  r0
        push r0
        movp p1, #entry
        call ooze_next
        cmpp p0, #0
        jles @close
        ldw  r0, [entry + ENTRY_KIND]
        cmp  r0, #IS_FILE
        jne  @next
        ldb  r0, [entry + ENTRY_NAME + 3]
        test r0, r0
        jne  @next
        movp p0, #entry + ENTRY_NAME
        call parse_number
        jne  @next
        cmp  r0, #100
        jltu @next
        cmp  r0, r8
        jeq  @same
        jltu @before
        cmp  r9, #WAY_NEXT              ; the first after it
        jne  @next
        test r10, r10
        jeq  @take
        cmp  r0, r10
        jltu @take
        jmp  @next
@before:
        cmp  r9, #WAY_BACK              ; the last before it
        jne  @next
        cmp  r0, r10
        jleu @next
        jmp  @take
@same:  cmp  r9, #WAY_THIS
        jne  @next
@take:  mov  r10, r0
        jmp  @next
@close: pop  r0
        call ooze_close
@end:   test r10, r10
        jeq  @none
        stw  [page], r10
        stw  [answer + ANSWER_PAGE], r10
        ext  p0, r10
        mov  r4, #10
        movp p1, #name + 3
        mov  r5, #0
        stb  [p1], r5
@digit: subp p1, #1
        mod  r5, p0, r4
        add  r5, #'0'
        stb  [p1], r5
        div  p0, p0, r4
        cmpp p1, #name
        jne  @digit
        cmp  r0, r0
        jmp  @done
@none:  mov  r0, #1
        test r0, r0
@done:  pop  r10
        pop  r9
        pop  r8
        ret
@here:  .byte ".", 0

; Read the page's file.
; Out: `text` and `text_end`, or p0 = an error.
load_page:
        movp p0, #name
        mov  r2, #OPEN_READ
        call ooze_open
        cmpp p0, #0
        jlts @done
        push r0
        movp p1, #text
        movp p2, #MOST_PAGE
        call ooze_read
        movp p1, p0
        pop  r0
        pushp p1
        call ooze_close
        popp p0
        cmpp p0, #0
        jlts @done
        movp p1, #text
        addp p1, p0
        stp  [text_end], p1
@done:  ret

        .var text_start, 4              ; after the row `{guests}`, if there is one

; Out: r0 = 1 if visitors can write on the page, or 0, and `text_start`.
find_guests:
        movp p0, #text
        stp  [text_start], p0
        movp p1, #@mark
        ldp  p2, [text_end]
@next:  ldb  r6, [p1]
        test r6, r6
        jeq  @yes
        cmpp p0, p2
        jeq  @no
        ldb  r7, [p0]
        cmp  r6, r7
        jne  @no
        addp p0, #1
        addp p1, #1
        jmp  @next
@yes:   cmpp p0, p2                     ; the rest of that row does not matter
        jeq  @start
        ldb  r7, [p0]
        addp p0, #1
        cmp  r7, #10
        jne  @yes
@start: stp  [text_start], p0
        mov  r0, #1
        ret
@no:    mov  r0, #0
        ret
@mark:  .byte "{guests}", 0

; Out: r0 = how many parts of PAGE_ROWS the page has, at least 1.
count_parts:
        ldp  p1, [text_start]
        ldp  p2, [text_end]
        movp p0, #0
        mov  r6, #0                     ; whether a row has begun
@next:  cmpp p1, p2
        jeq  @end
        ldb  r7, [p1]
        addp p1, #1
        mov  r6, #1
        cmp  r7, #10
        jne  @next
        mov  r6, #0
        addp p0, #1
        jmp  @next
@end:   ext  p3, r6
        addp p0, p3
        addp p0, #PAGE_ROWS - 1
        mov  r4, #PAGE_ROWS
        div  p0, p0, r4
        test r0, r0
        jne  @done
        mov  r0, #1
@done:  ret

; In: r1 = part. Out: p0 = where it starts, p1 = where it ends.
find_part:
        mov  r4, #PAGE_ROWS
        mov  r0, r1
        mul  p2, r0, r4
        ldp  p0, [text_start]
        call @skip
        pushp p0
        movp p2, #PAGE_ROWS
        call @skip
        movp p1, p0
        popp p0
        ret
; In: p0 = where, p2 = rows. Out: p0 = after them, or at the end.
@skip:  ldp  p1, [text_end]
@row:   cmpp p2, #0
        jeq  @done
@byte:  cmpp p0, p1
        jeq  @done
        ldb  r7, [p0]
        addp p0, #1
        cmp  r7, #10
        jne  @byte
        subp p2, #1
        jmp  @row
@done:  ret

; ---- What visitors write

; Add what a visitor wrote to the end of a page.
write_page:
        call find_page
        jne  @none
        call load_page
        cmpp p0, #0
        jlts @not_now
        call find_guests
        test r0, r0
        jeq  @not_for_you
        ldp  p0, [text_end]
        cmpp p0, #text + FULL_PAGE
        jgtu @full
        call make_note
        movp p5, p0
        movp p0, #name
        mov  r2, #OPEN_APPEND
        call ooze_open
        cmpp p0, #0
        jlts @not_now
        mov  r12, r0
        movp p1, #note
        movp p2, p5
        call ooze_write
        movp p4, p0
        mov  r0, r12
        call ooze_close
        cmpp p4, p5
        jne  @not_now
        mov  r0, #ALL_WELL
        call send_result
        movp p0, #@writes
        jmp  report
@none:  mov  r0, #NO_PAGE
        jmp  send_result
@not_for_you:
        mov  r0, #NOT_FOR_YOU
        jmp  send_result
@full:  mov  r0, #PAGE_FULL
        jmp  send_result
@not_now:
        mov  r0, #NOT_NOW
        jmp  send_result
@writes:
        .byte " writes on ", 0

; Make what is added: the date, and the words of the visitor in rows that fit.
; Out: p0 = its bytes, at `note`.
make_note:
        ldp  p0, [CLOCK]
        call work_out_date
        call write_date
        mov  r0, #10
        stb  [date_text + 16], r0
        mov  r0, #0
        stb  [date_text + 17], r0
        movp p1, #note
        ldp  p0, [text_end]             ; a file whose last row has no end gets one
        cmpp p0, #text
        jeq  @starts
        ldb  r0, [p0 - 1]
        cmp  r0, #10
        jeq  @starts
        mov  r0, #10
        stb  [p1], r0
        addp p1, #1
@starts:
        movp p0, #@yellow
        call @copy
        movp p0, #date_text
        call @copy
        movp p2, #asked + ASK_TEXT
        ldw  r0, [asked_bytes]
        ext  p3, r0
        addp p3, #asked                 ; their end
@row:   cmpp p2, p3
        jeq  @end
        mov  r0, #' '
        stb  [p1], r0
        stb  [p1 + 1], r0
        addp p1, #2
        call @measure                   ; r0 letters go in this row
@letter:
        test r0, r0
        jeq  @break
        ldb  r1, [p2]
        addp p2, #1
        call @harmless
        stb  [p1], r1
        addp p1, #1
        sub  r0, #1
        jmp  @letter
@break: mov  r0, #10
        stb  [p1], r0
        addp p1, #1
@space: cmpp p2, p3                     ; the spaces between two rows go
        jeq  @end
        ldb  r1, [p2]
        cmp  r1, #' '
        jne  @row
        addp p2, #1
        jmp  @space
@end:   movp p0, p1
        subp p0, #note
        ret

; In: p2 = letters, p3 = their end. Out: r0 = how many fit in a row, up to a space if there is one. Changes
; r1.
@measure:
        pushp p4
        pushp p5
        movp p4, p2
        movp p5, p2                     ; after the last word that fits
        mov  r0, #0
@look:  cmpp p4, p3
        jeq  @all
        ldb  r1, [p4]
        cmp  r1, #' '
        jne  @word
        movp p5, p4
@word:  cmp  r0, #WRITTEN_COLUMNS
        jeq  @long
        addp p4, #1
        add  r0, #1
        jmp  @look
@long:  cmpp p5, p2
        jeq  @all                       ; one word that is too long is cut
        subp p5, p2
        mov  r0, r10
@all:   popp p5
        popp p4
        ret

; Nothing that a visitor writes can be a color or a code. In: r1 = letter. Out: r1.
@harmless:
        cmp  r1, #'{'
        jeq  @bracket
        cmp  r1, #32
        jltu @strange
        cmp  r1, #127
        jgeu @strange
        ret
@bracket:
        mov  r1, #'('
        ret
@strange:
        mov  r1, #'?'
        ret

; In: p0 = text, p1 = where to. Out: p1 = after it.
@copy:  ldb  r4, [p0]
        test r4, r4
        jeq  @copied
        stb  [p1], r4
        addp p0, #1
        addp p1, #1
        jmp  @copy
@copied:
        ret
@yellow:
        .byte "{yellow}", 0
