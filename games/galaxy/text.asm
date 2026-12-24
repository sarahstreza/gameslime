; Text, bars and boxes, drawn in the pixel buffer of layer 3.
;
; Letters are as wide as they need to be: about 25 fit on a line. Lines are 8 pixels apart.

TEXT          = $4000                 ; the buffer in video RAM, 128x128
TEXT_WIDTH    = 128
LINE_HEIGHT   = 8
ARROW_RIGHT   = 129                   ; a letter of the font

INK_WHITE     = 0                     ; the order of the font assets
INK_GRAY      = 1
INK_LIME      = 2
INK_RED       = 3

        .var cursor, 2                ; video RAM address of the next letter
        .var ink, 1
        .var glyph_record, COPY_RECORD_SIZE
        .var box_record, COPY_RECORD_SIZE
        .var digits, 11               ; print_long's own

; Write a line of text. Changes w0 and w1.
        .macro say text, x, y, ink=INK_WHITE
        movw w0, #TEXT + (\y) * TEXT_WIDTH + (\x)
        stw  [cursor], w0
        mov  r0, #\ink
        st   [ink], r0
        movw w0, #@text
        call print
        jmp  @end
@text:  .byte \text, 0
@end:
        .endm

; Write a line of text in the middle of the screen. Changes w0 and w1.
        .macro say_middle text, y, ink=INK_WHITE
        mov  r0, #\ink
        st   [ink], r0
        movw w0, #@text
        mov  r2, #\y
        call print_middle
        jmp  @end
@text:  .byte \text, 0
@end:
        .endm

; Move the cursor and choose the ink. Changes w0.
        .macro at x, y, ink=INK_WHITE
        movw w0, #TEXT + (\y) * TEXT_WIDTH + (\x)
        stw  [cursor], w0
        mov  r0, #\ink
        st   [ink], r0
        .endm

; Fill a box with a palette entry; 0 clears it. Changes w0.
        .macro box x, y, width, height, color
        movw w0, #\width
        stw  [box_record + COPY_COUNT], w0
        movw w0, #\height
        stw  [box_record + COPY_ROWS], w0
        movw w0, #TEXT + (\y) * TEXT_WIDTH + (\x)
        stw  [box_record + COPY_TO], w0
        mov  r0, #\color
        st   [box_record + COPY_ID], r0
        movw w0, #box_record
        stw  [COPY], w0
        .endm

start_text:
        mov  r0, #MEM_ASSET
        st   [glyph_record + COPY_SOURCE], r0
        mov  r0, #MEM_FILL_BYTE
        st   [box_record + COPY_SOURCE], r0
        mov  r0, #MEM_VIDEO
        st   [glyph_record + COPY_DEST], r0
        st   [box_record + COPY_DEST], r0
        mov  r0, #COPY_RECTANGLE | COPY_SKIP_0
        st   [glyph_record + COPY_MODE], r0
        mov  r0, #COPY_RECTANGLE
        st   [box_record + COPY_MODE], r0
        movw w0, #8
        stw  [glyph_record + COPY_COUNT], w0
        stw  [glyph_record + COPY_ROWS], w0
        stw  [glyph_record + COPY_FROM_STRIDE], w0
        movw w0, #TEXT_WIDTH
        stw  [glyph_record + COPY_TO_STRIDE], w0
        stw  [box_record + COPY_TO_STRIDE], w0
        ret

clear_text:
        mov  r0, #NO_ROW
        st   [chosen_row], r0
        fill_bytes 0, TEXT_WIDTH * 128, to=video(TEXT)
        ret

; Print one letter and move the cursor past it. In: r0 = letter.
print_char:
        sub  r0, #FIRST_GLYPH
        ext  w0, r0
        stw  [glyph_record + COPY_FIRST], w0
        movw w1, #glyph_widths
        addw w1, w0
        ld   r2, [w1]
        mov  r3, #0                   ; w1 = its width
        test r0, r0
        jeq  @move                    ; a space
        ld   r0, [ink]
        ext  w0, r0
        addw w0, #font_white
        stw  [glyph_record + COPY_ID], w0
        ldw  w0, [cursor]
        stw  [glyph_record + COPY_TO], w0
        movw w0, #glyph_record
        stw  [COPY], w0
@move:  ldw  w0, [cursor]
        addw w0, w1
        stw  [cursor], w0
        ret

; Print a text, which may hold KEY values. In: w0 = text ending in 0, in the caller's bank,
; bank 0 or work RAM.
print:
        pushw w2
        movw w2, w0
@next:  ld   r0, [w2]
        test r0, r0
        jeq  @done
        call print_any
        addw w2, #1
        jmp  @next
@done:  popw w2
        ret

; Print a letter, or a KEY value as the name of its button. In: r0.
print_any:
        cmp  r0, #KEY
        jltu print_char
        pushw w2
        ld   r4, [ink]
        mov  r1, #INK_LIME
        st   [ink], r1
        call button_name
        call print                    ; names hold no KEY values
        st   [ink], r4
        popw w2
        ret

; In: w0 = text. Out: r0 = its width in pixels.
text_width:
        pushw w2
        pushw w3
        movw w2, w0
        mov  r6, #0
@next:  ld   r0, [w2]
        test r0, r0
        jeq  @done
        call letter_width
        add  r6, r0
        addw w2, #1
        jmp  @next
@done:  mov  r0, r6
        popw w3
        popw w2
        ret

; In: r0 = letter or KEY value. Out: r0 = its width.
letter_width:
        cmp  r0, #KEY
        jltu @letter
        call button_name
        jmp  text_width
@letter:
        sub  r0, #FIRST_GLYPH
        ext  w0, r0
        addw w0, #glyph_widths
        ld   r0, [w0]
        ret

; Move the cursor. In: r0 = column of pixels, r2 = row of pixels.
set_cursor:
        mov  r3, r2                   ; w1 = the row x 128
        mov  r2, #0
        shrw w1, #1
        ext  w0, r0
        addw w0, w1
        addw w0, #TEXT
        stw  [cursor], w0
        ret

; Print a number that ends at a column. In: w0 = number, r2 = row, r3 = column.
print_number_right:
        stw  [digits], w0
        movw w0, #0
        stw  [digits + 2], w0
        movw w0, #digits
; Continue into print_long_right.

; The same for a 32-bit number. In: w0 = its address.
print_long_right:
        pushw w1
        call write_long
        popw w1
; Continue into print_right.

; Print a text that ends at a column. In: w0 = text, r2 = row, r3 = column.
print_right:
        pushw w0
        pushw w1
        call text_width
        popw w1
        sub  r3, r0
        mov  r0, r3
        call set_cursor
        popw w0
        jmp  print

; Clear a row of text, but for the 10 pixels at its left. In: r2 = row of pixels.
clear_row:
        mov  r0, #118
        push r0
        mov  r0, #10
        jmp  clear_part

; Clear the 8 pixels at the left of a row, where lists show which line is chosen. In: r2.
clear_choice:
        mov  r0, #8
        push r0
        mov  r0, #2
clear_part:                           ; r0 = first column, r2 = row, and the width on the stack
        call set_cursor
        stw  [box_record + COPY_TO], w0
        pop  r0
        ext  w0, r0
        stw  [box_record + COPY_COUNT], w0
        movw w0, #LINE_HEIGHT
        stw  [box_record + COPY_ROWS], w0
        mov  r0, #0
        st   [box_record + COPY_ID], r0
        movw w0, #box_record
        stw  [COPY], w0
        ret

        .var chosen_row, 1            ; where show_choice last drew, or NO_ROW since the text was cleared
NO_ROW        = 255

; Point at a line of a list, instead of at another one. In: r0 = its row of pixels.
show_choice:
        push r0
        ld   r2, [chosen_row]
        cmp  r2, #NO_ROW
        jeq  @first
        call clear_choice
@first: pop  r2
        st   [chosen_row], r2
        mov  r0, #4
        call set_cursor
        mov  r0, #INK_LIME
        st   [ink], r0
        mov  r0, #ARROW_RIGHT
        jmp  print_char

; Print a text in the middle of the screen. In: w0 = text, r2 = row of pixels.
print_middle:
        pushw w2
        movw w2, w0
        push r2
        call text_width
        shr  r0, #1
        sub  r0, #64
        neg  r0
        ext  w0, r0
        pop  r3                       ; w1 = the row x 128
        mov  r2, #0
        shrw w1, #1
        addw w0, w1
        addw w0, #TEXT
        stw  [cursor], w0
        movw w0, w2
        call print
        popw w2
        ret

        .var wrap_right, 1            ; print_wrapped stays left of this column
        .var wrap_lines, 1

; Print a text on as many lines as it needs, from the cursor to `wrap_right`.
; Later lines start below the first letter. In: w0 = text.
print_wrapped:
        mov  r2, #255
; Continue into print_page.

; The same, but on so many lines at most. In: w0 = text, r2 = lines. Out: w0 = what is left of it.
print_page:
        st   [wrap_lines], r2
        pushw w2
        pushw w3
        movw w2, w0
        ldw  w3, [cursor]             ; where this line starts
@word:  ld   r0, [w2]
        test r0, r0
        jeq  @done
        movw w0, w2                   ; how wide is the next word?
        call word_width
        ldw  w1, [cursor]             ; count from the line's start, because a space may have moved
        subw w1, w3                   ; the cursor past the edge of the screen, onto the next row
        add  r0, r2
        mov  r1, r6
        and  r1, #TEXT_WIDTH - 1
        add  r0, r1
        ld   r1, [wrap_right]
        cmp  r0, r1
        jleu @letter
        ld   r0, [wrap_lines]
        sub  r0, #1
        jeq  @done
        st   [wrap_lines], r0
        addw w3, #TEXT_WIDTH * LINE_HEIGHT
        stw  [cursor], w3
@letter:
        ld   r0, [w2]
        test r0, r0
        jeq  @done
        addw w2, #1
        cmp  r0, #' '
        jeq  @space
        call print_any
        jmp  @letter
@space: call print_char
        jmp  @word
@done:  movw w0, w2
        popw w3
        popw w2
        ret

; In: w0 = text. Out: r0 = the width up to its first space or its end.
word_width:
        pushw w2
        pushw w3
        movw w2, w0
        mov  r6, #0
@next:  ld   r0, [w2]
        test r0, r0
        jeq  @done
        cmp  r0, #' '
        jeq  @done
        call letter_width
        add  r6, r0
        addw w2, #1
        jmp  @next
@done:  mov  r0, r6
        popw w3
        popw w2
        ret

; Print a number. In: w0 = 0-65,535.
print_number:
        stw  [digits], w0
        movw w0, #0
        stw  [digits + 2], w0
        movw w0, #digits
; Continue into print_long.

; Print a 32-bit number. In: w0 = its address.
print_long:
        call write_long
        jmp  print

; Write a 32-bit number as text. In: w0 = its address. Out: w0 = the text, in work RAM.
write_long:
        pushw w2
        pushw w3
        ldw  w2, [w0]                 ; w3:w2 = what is left to write
        ldw  w3, [w0+2]
        movw w0, #0
        st   [digits + 10], r0        ; the end of the text
        movw w1, #digits + 10
@digit: subw w1, #1
        call @tenth
        add  r0, #'0'
        st   [w1], r0
        mov  r0, r4
        or   r0, r5
        or   r0, r6
        or   r0, r7
        jne  @digit
        movw w0, w1
        popw w3
        popw w2
        ret
; Divide w3:w2 by 10, a byte at a time from the top. Out: r0 = the remainder.
@tenth: pushw w1
        mov  r3, #0
        mov  r2, r7
        call @byte
        mov  r7, r0
        mov  r2, r6
        call @byte
        mov  r6, r0
        mov  r2, r5
        call @byte
        mov  r5, r0
        mov  r2, r4
        call @byte
        mov  r4, r0
        mov  r0, r3
        popw w1
        ret
@byte:  mov  r0, #10                  ; In: r3 = remainder so far, r2 = byte. Out: r0 = quotient, r3
        mod  r1, w1, r0
        push r1
        div  w0, w1, r0
        pop  r3
        ret

; Draw a gauge: a box filled from the left. In: w0 = the address of its top left pixel,
; r2 = amount, r3 = the amount that is full, [gauge_color]. It is GAUGE_WIDTH x 2 pixels.
        .var gauge_color, 1
GAUGE_WIDTH   = 30
COLOR_GAUGE   = 11
draw_gauge:
        pushw w3
        stw  [box_record + COPY_TO], w0
        test r3, r3
        jne  @some
        mov  r2, #0                   ; nothing to hold is always empty
        mov  r3, #1
@some:  mov  r6, #GAUGE_WIDTH
        mul  w0, r2, r6
        mov  r7, #0
        test r2, r2
        jeq  @filled
        div  w0, w0, r3
        mov  r7, r0
        test r7, r7
        jne  @filled
        mov  r7, #1                   ; a little must not look like none
@filled:
        movw w0, #2
        stw  [box_record + COPY_ROWS], w0
        ext  w0, r7
        stw  [box_record + COPY_COUNT], w0
        ld   r2, [gauge_color]
        st   [box_record + COPY_ID], r2
        movw w1, #box_record
        stw  [COPY], w1
        ldw  w1, [box_record + COPY_TO]
        addw w1, w0
        stw  [box_record + COPY_TO], w1
        sub  r6, r7
        ext  w0, r6
        stw  [box_record + COPY_COUNT], w0
        mov  r0, #COLOR_GAUGE
        st   [box_record + COPY_ID], r0
        movw w1, #box_record
        stw  [COPY], w1
        popw w3
        ret

; ---- Messages, shown for a while at the bottom of the screen in flight

MESSAGE_SIZE  = 60
MESSAGE_FRAMES = 150
        .var message, MESSAGE_SIZE
        .var message_end, 2           ; where more text goes
        .var message_limit, 2         ; and the last byte it may use
        .var message_top, 1           ; the row it starts on
MESSAGE_ROW   = 102                   ; for one of two lines
        .var message_timer, 1
        .var message_changed, 1

; Show a short message. Changes w0 and w1.
        .macro announce text
        call start_message
        movw w0, #@text
        call add_message
        jmp  @end
@text:  .byte \text, 0
@end:
        .endm

; Forget the message, so that it is not shown in flight.
clear_message:
        mov  r0, #0
        st   [message], r0
        st   [message_timer], r0
        ret

; Start the message one line higher, for a text that may take three. After start_message.
raise_message:
        mov  r0, #MESSAGE_ROW - LINE_HEIGHT
        st   [message_top], r0
        ret

start_message:
        movw w0, #message
        stw  [message_end], w0
        movw w0, #message + MESSAGE_SIZE - 1
        stw  [message_limit], w0
        mov  r0, #MESSAGE_ROW
        st   [message_top], r0
        mov  r0, #0
        st   [message], r0
        mov  r0, #MESSAGE_FRAMES
        st   [message_timer], r0
        mov  r0, #1
        st   [message_changed], r0
        ret

; Add text to the message. In: w0 = text, as for print.
add_message:
        pushw w2
        movw w2, w0
        ldw  w1, [message_end]
@next:  ld   r0, [w2]
        st   [w1], r0
        test r0, r0
        jeq  @done
        ldw  w0, [message_limit]
        cmpw w1, w0
        jeq  @full
        addw w1, #1
        addw w2, #1
        jmp  @next
@full:  mov  r0, #0
        st   [w1], r0
@done:  stw  [message_end], w1
        popw w2
        ret

; Add a number to the message. In: w0.
add_message_number:
        stw  [digits], w0
        movw w0, #0
        stw  [digits + 2], w0
        movw w0, #digits
        call write_long
        jmp  add_message
