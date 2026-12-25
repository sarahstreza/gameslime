; edit FILE: changes a text on the whole screen, or starts a new one. docs/station/OOZE.md has its keys.
;
; The text is one block of memory. Places in it are counted from its start. The whole screen is drawn anew
; after each key.
        .console 3
        .title "edit"
        .id    "edit"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"

ROWS   = TERMINAL_ROWS - 1              ; the last one says what is going on
SPARE  = 65536                          ; bytes that the text gets to grow

        .var name, 4                    ; address of the file's path
        .var text, 4                    ; address
        .var size, 4                    ; bytes
        .var room, 4
        .var cursor, 4                  ; the place where the next letter goes
        .var top, 4                     ; where the first line on the screen starts
        .var left, 2                    ; columns that are out of the screen
        .var goal, 2                    ; the column that up and down keep to
        .var changed, 2                 ; 1 if it is not saved
        .var message, 4                 ; what to say in the last row, or 0
        .var cut, 4                     ; address of what was cut, or 0
        .var cut_size, 4
        .var key, 8
        .var key_size, 2
        .var entry, ENTRY_SIZE

start:  call take_arguments
        call next_argument
        jeq  @usage
        stp  [name], p0
        call load_text
        mov  r0, #TERMINAL_KEYS
        call ooze_terminal
@next:  call show_all
        call read_one
        movp p0, #0
        stp  [message], p0
        call do_key                     ; which may have something to say
        jmp  @next
@usage: movp p0, #@text
        jmp  usage
@text:  .byte "Type edit and the name of a file.\n", 0

; Leave a clean screen.
; In: r0 = result.
leave:  push r0
        movp p0, #@clear
        call print
        pop  r0
        jmp  finish
@clear: .byte 27, "[m", 27, "[2J", 27, "[H", 27, "[?25h", 0

; Wait for a key.
; Out: `key` and `key_size`.
read_one:
        mov  r0, #INPUT
        movp p1, #key
        movp p2, #8
        call ooze_read
        stw  [key_size], r0
        cmpp p0, #0
        jles succeed                    ; no more input
        ret

; ---- The file

load_text:
        ldp  p0, [name]
        movp p1, #entry
        call ooze_status
        movp p4, #0                     ; its size
        cmpp p0, #NOT_FOUND
        jeq  @new
        cmpp p0, #0
        jlts @wrong
        ldp  p4, [entry + ENTRY_BYTES]
@new:   addp p4, #SPARE
        stp  [room], p4
        movp p0, p4
        subp p4, #SPARE
        stp  [size], p4
        call ooze_allocate
        cmpp p0, #0
        jles @wrong
        stp  [text], p0
        cmpp p4, #0
        jeq  @done
        ldp  p0, [name]
        mov  r2, #OPEN_READ
        call ooze_open
        cmpp p0, #0
        jlts @wrong
        mov  r12, r0
        ldp  p1, [text]
        movp p2, p4
        call ooze_read
        cmpp p0, #0
        jlts @wrong
        mov  r0, r12
        call ooze_close
@done:  ret
@wrong: movp p1, p0
        ldp  p0, [name]
        call complain
        jmp  fail

; Out: p0 = 0 or an error, and `message`.
save_text:
        ldp  p0, [name]
        mov  r2, #OPEN_REPLACE
        call ooze_open
        cmpp p0, #0
        jlts @wrong
        mov  r12, r0
        ldp  p1, [text]
        ldp  p2, [size]
        call ooze_write
        movp p5, p0
        mov  r0, r12
        call ooze_close
        movp p0, p5
        cmpp p0, #0
        jlts @wrong
        ldp  p1, [size]
        cmpp p0, p1
        movp p0, #DISK_FULL
        jne  @wrong
        mov  r0, #0
        stw  [changed], r0
        movp p0, #@saved
        stp  [message], p0
        movp p0, #0
        ret
@wrong: pushp p0
        call ooze_error_text
        stp  [message], p0
        popp p0
        ret
@saved: .byte "It is saved", 0

; ---- Changing the text

; Put bytes at the cursor, which goes after them.
; In: p1 = address, p2 = how many.
insert:
        pushp p4
        pushp p5
        movp p4, p1
        movp p5, p2
        cmpp p5, #0
        jeq  @done
        ldp  p0, [size]
        addp p0, p5
        ldp  p1, [room]
        cmpp p0, p1
        jleu @fits
        call @grow
        jne  @done
@fits:  ldp  p0, [size]                 ; what comes after it moves, from its end on
        ldp  p1, [text]
        addp p0, p1
        ldp  p2, [cursor]
        addp p2, p1
        movp p1, p0
        addp p1, p5
@move:  cmpp p0, p2
        jeq  @moved
        subp p0, #1
        subp p1, #1
        ldb  r6, [p0]
        stb  [p1], r6
        jmp  @move
@moved: ldp  p0, [size]
        addp p0, p5
        stp  [size], p0
        ldp  p0, [cursor]
        addp p0, p5
        stp  [cursor], p0
@copy:  ldb  r6, [p4]
        stb  [p2], r6
        addp p4, #1
        addp p2, #1
        subp p5, #1
        jne  @copy
        mov  r0, #1
        stw  [changed], r0
@done:  popp p5
        popp p4
        ret

@grow:  addp p0, #SPARE                 ; out: Z is set if there was memory
        stp  [room], p0
        call ooze_allocate
        cmpp p0, #0
        jles @no_memory
        pushp p0
        ldp  p1, [text]
        ldp  p2, [size]
@next:  cmpp p2, #0
        jeq  @grown
        ldb  r6, [p1]
        stb  [p0], r6
        addp p0, #1
        addp p1, #1
        subp p2, #1
        jmp  @next
@grown: ldp  p0, [text]
        popp p1
        stp  [text], p1
        call ooze_free
        cmp  r0, r0
        ret
@no_memory:
        ldp  p1, [size]
        stp  [room], p1
        movp p0, #NO_MEMORY
        call ooze_error_text
        stp  [message], p0
        mov  r0, #1
        test r0, r0
        ret

; Take bytes out after the cursor.
; In: p2 = how many.
remove:
        cmpp p2, #0
        jeq  @done
        ldp  p0, [size]
        subp p0, p2
        stp  [size], p0
        ldp  p1, [text]
        addp p0, p1                     ; where it ends now
        ldp  p3, [cursor]
        addp p1, p3
        movp p3, p1
        addp p3, p2
@move:  cmpp p1, p0
        jeq  @moved
        ldb  r5, [p3]
        stb  [p1], r5
        addp p1, #1
        addp p3, #1
        jmp  @move
@moved: mov  r0, #1
        stw  [changed], r0
@done:  ret

; ---- Places

; In: p0 = place. Out: r4 = the byte there. p0 stays, and p1 is its address.
byte_at:
        ldp  p1, [text]
        addp p1, p0
        ldb  r4, [p1]
        ret

; In: p0 = place. Out: p0 = where its line starts.
line_start:
        cmpp p0, #0
        jeq  @done
        subp p0, #1
        call byte_at
        cmp  r4, #10
        jne  line_start
        addp p0, #1
@done:  ret

; In: p0 = place. Out: p0 = where its line ends: at a line feed or at the end of the text.
line_end:
        ldp  p2, [size]
        cmpp p0, p2
        jeq  @done
        call byte_at
        cmp  r4, #10
        jeq  @done
        addp p0, #1
        jmp  line_end
@done:  ret

; The column after a character.
; In: r4 = byte, r6 = its column. Out: r6 = the next.
after_byte:
        cmp  r4, #9
        jeq  @tab
        cmp  r4, #$80
        jltu @one
        cmp  r4, #$C0
        jltu @done                      ; a further byte of a character
@one:   add  r6, #1
@done:  ret
@tab:   add  r6, #8
        and  r6, #$FFF8
        ret

; Out: r6 = column of the cursor.
cursor_column:
        ldp  p0, [cursor]
        call line_start
        mov  r6, #0
@next:  ldp  p2, [cursor]
        cmpp p0, p2
        jeq  @done
        call byte_at
        call after_byte
        addp p0, #1
        jmp  @next
@done:  ret

; Put the cursor into a line, at the column `goal` or at the line's end.
; In: p0 = where the line starts.
go_to_column:
        mov  r6, #0
@next:  ldp  p2, [size]
        cmpp p0, p2
        jeq  @there
        call byte_at
        cmp  r4, #10
        jeq  @there
        mov  r7, r6
        call after_byte
        ldw  r2, [goal]
        cmp  r6, r2
        jgtu @there
        addp p0, #1
        jmp  @next
@there: stp  [cursor], p0
        jmp  whole_character

; Go back to the first byte of a character.
whole_character:
        ldp  p0, [cursor]
        cmpp p0, #0
        jeq  @done
        ldp  p2, [size]
        cmpp p0, p2
        jeq  @done
        call byte_at
        and  r4, #$C0
        cmp  r4, #$80
        jne  @done
        subp p0, #1
        stp  [cursor], p0
        jmp  whole_character
@done:  ret

; In: p0 = where a line starts. Out: p0 = where the next one does, or Z is set if it is the last.
next_line:
        call line_end
        ldp  p2, [size]
        cmpp p0, p2
        jeq  @done
        addp p0, #1                     ; which is not 0
@done:  ret

; ---- Keys

do_key: ldb  r0, [key]
        ldw  r1, [key_size]
        cmp  r0, #27
        jeq  @code
        cmp  r0, #' '
        jltu @control
        cmp  r0, #127
        jeq  key_delete
@type:  movp p1, #key
        ldw  r4, [key_size]
        ext  p2, r4
        call insert
        jmp  new_goal
@control:
        cmp  r0, #9
        jeq  @type
        movp p1, #@controls
        jmp  @find
@code:  cmp  r1, #1
        jeq  ask_to_leave
        ldb  r0, [key + 2]
        movp p1, #@codes
@find:  ldw  r4, [p1]
        test r4, r4
        jeq  @nothing
        cmp  r4, r0
        jeq  @found
        addp p1, #6
        jmp  @find
@found: ldp  p1, [p1 + 2]
        jmp  p1
@nothing:
        ret

@codes: .word 'A'
        .long key_up
        .word 'B'
        .long key_down
        .word 'C'
        .long key_right
        .word 'D'
        .long key_left
        .word 'H'
        .long key_home
        .word 'F'
        .long key_end
        .word '3'
        .long key_delete
        .word '5'
        .long key_page_up
        .word '6'
        .long key_page_down
        .word 0
@controls:
        .word 8
        .long key_backspace
        .word 10
        .long key_enter
        .word 13
        .long key_enter
        .word 's' - 96
        .long save_text
        .word 'x' - 96
        .long key_cut
        .word 'v' - 96
        .long key_paste
        .word 0

key_enter:
        movp p1, #@line_feed
        movp p2, #1
        call insert
        jmp  new_goal
@line_feed:
        .byte 10, 0

key_left:
        ldp  p0, [cursor]
        cmpp p0, #0
        jeq  new_goal
        subp p0, #1
        stp  [cursor], p0
        call whole_character
        jmp  new_goal

key_right:
        call after_cursor
        ldp  p0, [cursor]
        addp p0, p2
        stp  [cursor], p0
new_goal:
        call cursor_column
        stw  [goal], r6
        ret

; Out: p2 = bytes of the character after the cursor, 0 at the end.
after_cursor:
        ldp  p0, [cursor]
@next:  ldp  p2, [size]
        cmpp p0, p2
        jeq  @there
        addp p0, #1
        cmpp p0, p2
        jeq  @there
        call byte_at
        and  r4, #$C0
        cmp  r4, #$80
        jeq  @next
@there: ldp  p1, [cursor]
        movp p2, p0
        subp p2, p1
        ret

key_backspace:
        ldp  p0, [cursor]
        cmpp p0, #0
        jne  @back
        ret
@back:  call key_left
key_delete:
        call after_cursor
        call remove
        jmp  new_goal

key_home:
        ldp  p0, [cursor]
        call line_start
        stp  [cursor], p0
        jmp  new_goal
key_end:
        ldp  p0, [cursor]
        call line_end
        stp  [cursor], p0
        jmp  new_goal

key_up: ldp  p0, [cursor]
        call line_start
        cmpp p0, #0
        jeq  @done
        subp p0, #1
        call line_start
        jmp  go_to_column
@done:  ret

key_down:
        ldp  p0, [cursor]
        call next_line
        jne  go_to_column
        ret

key_page_up:
        movp p7, #key_up
        jmp  page
key_page_down:
        movp p7, #key_down
page:   mov  r12, #ROWS - 1
@next:  call p7
        sub  r12, #1
        jne  @next
        ret

; Take the line away, and keep it for `key_paste`.
key_cut:
        call key_home
        ldp  p0, [cut]
        cmpp p0, #0
        jeq  @measure
        call ooze_free
        movp p0, #0
        stp  [cut], p0
@measure:
        ldp  p0, [cursor]
        call next_line
        ldp  p1, [cursor]
        subp p0, p1
        stp  [cut_size], p0
        jeq  @done
        call ooze_allocate
        cmpp p0, #0
        jles @done
        stp  [cut], p0
        ldp  p1, [text]
        ldp  p2, [cursor]
        addp p1, p2
        ldp  p2, [cut_size]
@copy:  ldb  r6, [p1]
        stb  [p0], r6
        addp p0, #1
        addp p1, #1
        subp p2, #1
        jne  @copy
        ldp  p2, [cut_size]
        call remove
@done:  jmp  new_goal

key_paste:
        ldp  p1, [cut]
        cmpp p1, #0
        jeq  @done
        ldp  p2, [cut_size]
        call insert
        jmp  new_goal
@done:  ret

ask_to_leave:
        ldw  r0, [changed]
        test r0, r0
        jeq  leave                      ; r0 = 0
        movp p0, #@question
        stp  [message], p0
        call show_all
@again: call read_one
        ldb  r0, [key]
        cmp  r0, #27
        jeq  @stay
        or   r0, #$20
        cmp  r0, #'n'
        jeq  @leave
        cmp  r0, #'y'
        jne  @again
        call save_text
        cmpp p0, #0
        jne  @done                      ; `message` says why
@leave: mov  r0, #0
        jmp  leave
@stay:  movp p0, #0
        stp  [message], p0
@done:  ret
@question:
        .byte "Save the changes? Y: yes   N: no   Escape: go on", 0

; ---- The screen

show_all:
        call follow_cursor
        movp p0, #@start
        call print
        ldp  p4, [top]
        mov  r12, #ROWS
@row:   mov  r6, #0                     ; the column
@letter:
        ldp  p0, [size]
        cmpp p4, p0
        jeq  @end
        movp p0, p4
        call byte_at
        cmp  r4, #10
        jeq  @end
        mov  r7, r6
        call after_byte
        ldw  r2, [left]
        mov  r5, r2
        add  r5, #TERMINAL_COLUMNS
        cmp  r6, r5
        jgtu @next                      ; right of the screen
        cmp  r4, #9
        jeq  @tab
        cmp  r4, #' '
        jgeu @shown
        mov  r4, #'?'
@shown: cmp  r7, r2
        jltu @next                      ; left of it
        mov  r0, r4
        push r6
        call put_char
        pop  r6
@next:  addp p4, #1
        jmp  @letter
@tab:   cmp  r7, r6
        jeq  @next
        ldw  r2, [left]
        cmp  r7, r2
        jltu @not_yet
        push r6
        push r7
        mov  r0, #' '
        call put_char
        pop  r7
        pop  r6
@not_yet:
        add  r7, #1
        jmp  @tab
@end:   movp p0, #@row_end
        call print
        ldp  p0, [size]
        cmpp p4, p0
        jeq  @following
        addp p4, #1                     ; after the line feed
@following:
        sub  r12, #1
        jne  @row

        movp p0, #@status               ; the last row
        call print
        ldp  p0, [message]
        cmpp p0, #0
        jne  @say
        movp p0, #@keys
@say:   mov  r2, #50
        call print_wide
        movp p0, #@line
        call print
        ldp  p0, [text]                 ; count the lines up to the cursor
        ldp  p1, [cursor]
        addp p1, p0
        movp p4, #1
@count: cmpp p0, p1
        jeq  @counted
        ldb  r4, [p0]
        addp p0, #1
        cmp  r4, #10
        jne  @count
        addp p4, #1
        jmp  @count
@counted:
        movp p0, p4
        call print_number
        ldw  r0, [changed]
        test r0, r0
        movp p0, #@changed
        jne  @mark
        movp p0, #@same
@mark:  call print
        movp p0, #@place                ; and the cursor
        call print
        ldw  r0, [cursor_row]
        add  r0, #1
        ext  p0, r0
        call print_number
        mov  r0, #';'
        call put_char
        call cursor_column
        ldw  r0, [left]
        sub  r6, r0
        add  r6, #1
        ext  p0, r6
        call print_number
        movp p0, #@show
        call print
        jmp  flush
@start:   .byte 27, "[?25l", 27, "[H", 0
@row_end: .byte 27, "[K\n", 0
@status:  .byte 27, "[7m ", 0
@keys:    .byte "Control and S: save   X: cut line   V: paste it", 0
@line:    .byte "Escape: end   Line ", 0
@changed: .byte " *", 27, "[K", 27, "[m", 0
@same:    .byte 27, "[K", 27, "[m", 0
@place:   .byte 27, "[", 0
@show:    .byte "H", 27, "[?25h", 0

        .var cursor_row, 2              ; on the screen, from 0

; Choose `top` and `left` so that the cursor is on the screen.
follow_cursor:
        ldp  p0, [cursor]
        call line_start
        movp p5, p0                     ; its line
        ldp  p0, [top]
        cmpp p5, p0
        jgeu @below
        stp  [top], p5
@below: ldp  p0, [top]
        mov  r12, #0
@next:  cmpp p0, p5
        jeq  @there
        call next_line
        add  r12, #1
        jmp  @next
@there: cmp  r12, #ROWS
        jltu @row
        ldp  p0, [top]
        call next_line
        stp  [top], p0
        sub  r12, #1
        jmp  @there
@row:   stw  [cursor_row], r12
        call cursor_column
        ldw  r0, [left]
        cmp  r6, r0
        jltu @further_left
        add  r0, #TERMINAL_COLUMNS - 1
        cmp  r6, r0
        jleu @done
        sub  r6, #TERMINAL_COLUMNS - 8
        stw  [left], r6
@done:  ret
@further_left:
        mov  r0, #0
        cmp  r6, #TERMINAL_COLUMNS - 8
        jltu @store
        mov  r0, r6
        sub  r0, #TERMINAL_COLUMNS - 8
@store: stw  [left], r0
        ret
