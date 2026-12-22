; Text: 16 rows of 16 letters over everything else. It stays still when the camera moves.

        .var text, TEXT_CELLS * VIEW_STRIDE ; as the layer's map
        .var text_at, 2               ; where in `text` the next letter goes
        .var text_left, 1             ; letters that still fit on the row

NUMBER_CELLS = 6                      ; the most a number needs, as in -32768

; `clear_text`. For scripts.
clear_text:
        fill_bytes 0, count=TEXT_CELLS * VIEW_STRIDE, to=ram(text)
        mov  r0, #1
        st   [text_changed], r0
        ret

; Choose where `write` starts. In: A = column, B = row. For scripts.
write_at:
        mov  r0, #0
        st   [text_left], r0
        cmpw w1, #TEXT_CELLS
        jgeu @done                    ; off the screen, so nothing fits
        cmpw w2, #TEXT_CELLS
        jgeu @done
        mov  r0, #TEXT_CELLS
        sub  r0, r2
        st   [text_left], r0
        shlw w2, #6
        shlw w1, #1
        addw w1, w2
        addw w1, #text
        stw  [text_at], w1
        mov  r0, #1
        st   [text_changed], r0
@done:  ret

; Write one letter, if it fits. In: r0 = letter, ' ' to '_'. Changes w0 and w1 only.
write_letter:
        ld   r1, [text_left]
        test r1, r1
        jeq  @done
        sub  r1, #1
        st   [text_left], r1
        sub  r0, #' '
        ext  w0, r0
        addw w0, #FONT_TILE
        ldw  w1, [text_at]
        stw  [w1], w0
        addw w1, #2
        stw  [text_at], w1
@done:  ret

; Write letters up to a 0. In: w2 = text, in bank 0 or the script's own bank. For scripts.
write_text:
        ld   r0, [w2]
        test r0, r0
        jeq  @done
        call write_letter
        addw w2, #1
        jmp  write_text
@done:  ret

; Write the whole part of A. Out: r4 = how many letters it took. For scripts.
write_number:
        movw w0, w1
        mov  r4, #0
        test r1, r1
        jges @positive
        not  r0
        not  r1
        addw w0, #1
        pushw w0
        mov  r0, #'-'
        call write_letter
        popw w0
        mov  r4, #1
@positive:
        mov  r5, #0                   ; digits on the stack, the last one first
@digit: mov  r3, #10
        mod  r2, w0, r3
        push r2
        div  w0, w0, r3
        add  r5, #1
        cmpw w0, #0
        jne  @digit
        add  r4, r5
@write: pop  r0
        add  r0, #'0'
        call write_letter
        sub  r5, #1
        jne  @write
        ret

; The same, then spaces, so that a shorter number covers a longer one. For scripts.
write_last_number:
        call write_number
@space: cmp  r4, #NUMBER_CELLS
        jgeu @done
        mov  r0, #' '
        call write_letter
        add  r4, #1
        jmp  @space
@done:  ret
