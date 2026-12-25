; Typing: a line of text that the keyboard changes, with a cursor in it.
;
; `on_keys` is the handler for the keyboard interrupt. It moves events from the machine into a line of
; its own, so they are safe while a program is busy.

        .include "screen.asm"

KEYS_WAITING = 64                       ; events that fit, a power of 2
LINE_SIZE    = 76                       ; characters in a line of typing

KEY_EVENT_CODE = 0
KEY_EVENT_CHAR = 2

        .var key_events, KEYS_WAITING * 4
        .var keys_in, 2                 ; events that have ever come
        .var keys_out, 2                ; and those that `read_key` took
        .var last_key, 2                ; what was last pressed, and what was held with it
        .var last_modifiers, 2

        .var typed, LINE_SIZE + 2       ; the line, ending in 0
        .var typed_size, 2
        .var typed_at, 2                ; characters before the cursor
        .var typed_column, 2            ; where the line starts on the screen
        .var last_typed, LINE_SIZE + 2  ; the one before, for the up key

on_keys:
        pushp p0
        pushp p1
        push r4
@next:  ldw  r0, [KEY_COUNT]
        test r0, r0
        jeq  @done
        ldw  r0, [KEY_CODE]
        ldw  r1, [KEY_CHAR]
        ldw  r4, [KEY_MODIFIERS]
        stw  [last_modifiers], r4
        mov  r4, #1
        stw  [KEY_NEXT], r4
        test r0, #KEY_RELEASED
        jne  @next
        mov  r4, r0
        and  r4, #KEY_NUMBER
        stw  [last_key], r4
        ldw  r4, [keys_in]
        ldw  r2, [keys_out]
        sub  r2, r4
        neg  r2
        cmp  r2, #KEYS_WAITING
        jgeu @next                      ; full, so this one is lost
        mov  r2, r4
        add  r4, #1
        stw  [keys_in], r4
        and  r2, #KEYS_WAITING - 1
        ext  p1, r2
        shlp p1, #2
        addp p1, #key_events
        stp  [p1], p0
        jmp  @next
@done:  pop  r4
        popp p1
        popp p0
        reti

; Wait for a key to be pressed.
; Out: r0 = its number, 0 for a character without a key, r1 = its character, or 0.
read_key:
@wait:  ldw  r2, [keys_out]
        ldw  r3, [keys_in]
        cmp  r2, r3
        jne  @take
        vsync
        jmp  @wait
@take:  mov  r3, r2
        add  r3, #1
        and  r2, #KEYS_WAITING - 1
        ext  p2, r2
        shlp p2, #2
        addp p2, #key_events
        ldp  p0, [p2]
        and  r0, #KEY_NUMBER
        stw  [keys_out], r3
        ret

; Out: r0 = how many events `read_key` can take without waiting.
keys_ready:
        ldw  r0, [keys_in]
        ldw  r1, [keys_out]
        sub  r0, r1
        ret

; Let a person type a line where the cursor is, up to Enter.
; Out: `typed` = the line, ending in 0.
read_line:
        ldw  r0, [column]
        stw  [typed_column], r0
        mov  r0, #0
        stw  [typed_size], r0
        stw  [typed_at], r0
        stb  [typed], r0
@key:   call read_key
        movp p2, #@keys
@find:  ldw  r2, [p2]
        cmp  r2, r0
        jeq  @found
        addp p2, #6
        test r2, r2
        jne  @find
        cmp  r1, #' '
        jltu @key                       ; types nothing
        cmp  r1, #127
        jeq  @key
        cmp  r1, #$100
        jgeu @key                       ; does not fit in a byte
        mov  r0, r1
        call insert_char
        jmp  @show
@found: test r0, r0
        jeq  @no_key
        ldp  p2, [p2 + 2]
        call p2
@show:  call show_line
        jmp  @key
@no_key:                                ; the screen's own keyboard: only the character is known
        cmp  r1, #10
        jeq  @enter
        cmp  r1, #8
        jne  @other
        call @backspace
        jmp  @show
@other: cmp  r1, #' '
        jltu @key
        cmp  r1, #127
        jeq  @key
        cmp  r1, #$100
        jgeu @key
        mov  r0, r1
        call insert_char
        jmp  @show

@keys:  .word KEY_ENTER
        .long @enter_key
        .word KEY_PAD_ENTER
        .long @enter_key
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
        .long 0

@enter_key:
        popp p0                         ; it does not go on with the next key
@enter: call @end
        call show_line
        ldb  r0, [typed]
        test r0, r0
        jeq  @empty                     ; the up key still gives the one before
        copy_bytes typed, last_typed, LINE_SIZE + 2
@empty: jmp  new_row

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
@up:    copy_bytes last_typed, typed, LINE_SIZE + 2
        jmp  @measure
@down:  mov  r0, #0
        stb  [typed], r0
@measure:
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

; Put a character at the cursor, if there is room.
; In: r0 = character.
insert_char:
        ldw  r1, [typed_size]
        cmp  r1, #LINE_SIZE
        jeq  @full
        add  r1, #1
        stw  [typed_size], r1
        ldw  r1, [typed_at]
        ext  p1, r1
        add  r1, #1
        stw  [typed_at], r1
        addp p1, #typed
@next:  ldb  r1, [p1]                   ; move the rest along
        stb  [p1], r0
        addp p1, #1
        test r0, r0                     ; the 0 was the last to move
        jeq  @full
        mov  r0, r1
        jmp  @next
@full:  ret

; Draw the line again, with spaces after it, and leave the cursor in its place.
show_line:
        ldw  r0, [typed_column]
        stw  [column], r0
        movp p0, #typed
        call print
@space: ldw  r0, [typed_column]
        add  r0, #LINE_SIZE + 1
        ldw  r1, [column]
        cmp  r1, r0
        jgeu @place
        cmp  r1, #COLUMNS
        jgeu @place
        mov  r0, #' '
        call put_char
        jmp  @space
@place: ldw  r0, [typed_column]
        ldw  r1, [typed_at]
        add  r0, r1
        stw  [column], r0
        ret
