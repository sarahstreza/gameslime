; Typing a line, which the arrows, Home, End, Delete and Backspace change. Up and down bring back the
; lines before. A long one goes on in the next rows.

LINE_SIZE = 240                         ; characters in a line
HISTORY   = 16                          ; lines that up brings back

        .var typed, LINE_SIZE + 2       ; the line, ending in 0
        .var typed_size, 2
        .var typed_at, 2                ; characters before the cursor
        .var typed_column, 2            ; where the line starts on the screen
        .var typed_row, 2
        .var typed_shown, 2             ; characters on the screen
        .var history, HISTORY * (LINE_SIZE + 2)
        .var history_size, 2            ; lines ever typed
        .var history_at, 2              ; how many back the one on the screen is

; Out: r0 = 1 and `ready`, or r0 = 0 for the end of the input: Control-D on an empty line.
read_line:
        ldw  r0, [column]
        stw  [typed_column], r0
        ldw  r0, [row]
        stw  [typed_row], r0
        mov  r0, #0
        stw  [typed_shown], r0
        stw  [history_at], r0
        call @set_empty
@key:   call read_key
        test r0, r0
        jeq  @plain
        movp p2, #@keys
@find:  ldw  r2, [p2]
        cmp  r2, r0
        jeq  @found
        addp p2, #6
        test r2, r2
        jne  @find
@plain: cmp  r1, #' '
        jgeu @letter
        cmp  r1, #10
        jeq  @enter
        cmp  r1, #13
        jeq  @enter
        cmp  r1, #3
        jeq  @break
        cmp  r1, #4
        jeq  @no_more
        movp p2, #@backspace
        cmp  r1, #8
        jeq  @change
        movp p2, #@set_empty
        cmp  r1, #'u' - 'a' + 1
        jeq  @change
        jmp  @key
@letter:
        cmp  r1, #127
        jgeu @key                       ; the font has no more letters
        mov  r0, r1
        call insert_char
        call show_line
        jmp  @key
@found: ldp  p2, [p2 + 2]
        cmpp p2, #0
        jeq  @enter
@change:
        call p2
        call show_line
        jmp  @key

@break: call @end
        call show_line
        movp p0, #@break_text
        call show_text
        call @set_empty
        jmp  @finish
@no_more:
        ldw  r0, [typed_size]
        test r0, r0
        jne  @key
        ret
@enter: call @end
        call show_line
        call next_row
        ldw  r0, [typed_size]
        test r0, r0
        jeq  @finish
        ldw  r0, [history_size]
        add  r0, #1
        stw  [history_size], r0
        mov  r0, #1
        call old_line
        movp p1, p0
        movp p0, #typed
        movp p2, #LINE_SIZE + 2
        call copy_memory
@finish:
        ldw  r0, [typed_size]
        ext  p2, r0
        addp p2, #typed
        mov  r1, #10
        stb  [p2], r1
        add  r0, #1
        stw  [ready_bytes], r0
        movp p0, #typed
        stp  [ready], p0
        mov  r0, #1
        ret

@keys:  .word KEY_ENTER
        .long 0
        .word KEY_PAD_ENTER
        .long 0
        .word KEY_BACKSPACE
        .long @backspace
        .word KEY_DELETE
        .long @delete
        .word KEY_LEFT
        .long @left
        .word KEY_RIGHT
        .long @right
        .word KEY_HOME
        .long @home
        .word KEY_END
        .long @end
        .word KEY_UP
        .long @up
        .word KEY_DOWN
        .long @down
        .word 0

@break_text:
        .byte "^C\n", 0

@backspace:
        ldw  r0, [typed_at]
        test r0, r0
        jeq  @nothing
        sub  r0, #1
        stw  [typed_at], r0
@delete:
        ldw  r0, [typed_at]
        ldw  r1, [typed_size]
        cmp  r0, r1
        jeq  @nothing
        sub  r1, #1
        stw  [typed_size], r1
        ext  p1, r0
        addp p1, #typed
@move:  ldb  r0, [p1 + 1]
        stb  [p1], r0
        addp p1, #1
        test r0, r0
        jne  @move
@nothing:
        ret
@left:  ldw  r0, [typed_at]
        test r0, r0
        jeq  @nothing
        sub  r0, #1
        stw  [typed_at], r0
        ret
@right: ldw  r0, [typed_at]
        ldw  r1, [typed_size]
        cmp  r0, r1
        jeq  @nothing
        add  r0, #1
        stw  [typed_at], r0
        ret
@home:  mov  r0, #0
        stw  [typed_at], r0
        ret
@end:   ldw  r0, [typed_size]
        stw  [typed_at], r0
        ret
@up:    ldw  r0, [history_at]
        add  r0, #1
        cmp  r0, #HISTORY
        jgtu @nothing
        ldw  r1, [history_size]
        cmp  r0, r1
        jgtu @nothing
        jmp  @old
@down:  ldw  r0, [history_at]
        test r0, r0
        jeq  @nothing
        sub  r0, #1
        jeq  @newest
@old:   stw  [history_at], r0
        call old_line
        movp p1, #typed
        movp p2, #LINE_SIZE + 2
        call copy_memory
        movp p0, #typed
@count: ldb  r2, [p0]
        test r2, r2
        jeq  @counted
        addp p0, #1
        jmp  @count
@counted:
        subp p0, #typed
        stw  [typed_size], r0
        stw  [typed_at], r0
        ret
@newest:
        stw  [history_at], r0
@set_empty:
        mov  r0, #0
        stw  [typed_size], r0
        stw  [typed_at], r0
        stb  [typed], r0
        ret

; In: r0 = how many lines back, from 1. Out: p0 = the address of that one.
old_line:
        ldw  r1, [history_size]
        sub  r1, r0
        and  r1, #HISTORY - 1
        mov  r2, #LINE_SIZE + 2
        mul  p0, r1, r2
        addp p0, #history
        ret

; Put a character at the cursor, if there is room.
; In: r0 = character.
insert_char:
        ldw  r1, [typed_size]
        cmp  r1, #LINE_SIZE
        jeq  @full
        add  r1, #1
        stw  [typed_size], r1
        ldw  r1, [typed_at]
        mov  r4, r1
        add  r1, #1
        stw  [typed_at], r1
        ext  p1, r4
        addp p1, #typed
@next:  ldb  r1, [p1]                   ; move the rest along
        stb  [p1], r0
        addp p1, #1
        test r0, r0                     ; the 0 was the last to move
        jeq  @full
        mov  r0, r1
        jmp  @next
@full:  ret

; Draw the line again, with spaces where it was longer, and leave the cursor in its place.
show_line:
        push r8
        ldw  r0, [typed_column]
        stw  [column], r0
        ldw  r0, [typed_row]
        stw  [row], r0
        movp p0, #typed
        call show_text
        ldw  r8, [typed_size]
@space: mov  r0, #' '                   ; one more than that, so that the row of the cursor is there
        call show_byte
        ldw  r0, [typed_shown]
        add  r8, #1
        cmp  r8, r0
        jleu @space
        ldw  r0, [typed_size]
        stw  [typed_shown], r0
        ldw  r0, [typed_column]
        ldw  r1, [typed_at]
        add  r0, r1
        ldw  r1, [typed_row]
@row:   cmp  r0, #COLUMNS
        jltu @place
        sub  r0, #COLUMNS
        add  r1, #1
        jmp  @row
@place: and  r1, #MAP_ROWS - 1
        stw  [row], r1
        stw  [column], r0
        pop  r8
        ret
