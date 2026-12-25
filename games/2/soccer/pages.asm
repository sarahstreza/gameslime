; Words, boxes and bars on layer 3, which is one picture of indexed pixels in front of everything.
;
; There are two pages. A menu draws the whole of the hidden one and then calls `turn_page`. During a match
; only the shown one is used, and small parts of it are drawn anew when they change.

; Its colors, in palette 0. The ones of the clubs change.
COLOR_WHITE = 1
COLOR_INK   = 2                       ; nearly black
COLOR_GOLD  = 3
COLOR_GRAY  = 4
COLOR_PANEL = 5                       ; the dark blue of all boxes, and lighter for a chosen line
COLOR_LIGHT = 6
COLOR_GREEN = 7
COLOR_RED   = 8
COLOR_HOME  = 9                       ; the shirts of the two teams
COLOR_AWAY  = 10
COLOR_DEEP  = 11                      ; behind menus
COLOR_LINE  = 12
COLOR_HOME_INK = 13                   ; letters on them
COLOR_AWAY_INK = 14
page_colors:
        .word 0, rgb(250, 250, 255), rgb(12, 14, 30), rgb(255, 214, 64), rgb(150, 164, 196), rgb(22, 30, 66)
        .word rgb(52, 78, 160), rgb(80, 220, 96), rgb(236, 64, 72), rgb(200, 0, 0), rgb(0, 0, 200), rgb(12, 18, 44)
        .word rgb(84, 104, 160), rgb(255, 255, 255), rgb(255, 255, 255)
PAGE_COLORS = 15

; The letters are kept once in each of these colors.
WHITE = 0
INK   = 1
GOLD  = 2
GRAY  = 3
SMALL_INKS = 4
LARGE_INKS = 3
SMALL_FONT = LETTERS * LETTER_WIDE * LETTER_TALL
LARGE_FONT = 64 * LARGE_WIDE * LARGE_TALL
        .var small_fonts, SMALL_INKS * SMALL_FONT
        .var large_fonts, LARGE_INKS * LARGE_FONT
        .var page, 4                  ; the one to draw on
        .var page_shown, 4            ; and the one to show from the next frame on
        .var copy, COPY_RECORD_SIZE

make_fonts:
        copy_bytes page_colors, PALETTES, PAGE_COLORS * 2
        movp p0, #PAGES_AT
        stp  [page], p0
        stp  [page_shown], p0
        movp p1, #small_fonts
        mov  r6, #COLOR_WHITE
@small: movp p0, #small_letters
        movp p2, #small_letters + SMALL_FONT
        call color_letters
        add  r6, #1
        cmp  r6, #COLOR_WHITE + SMALL_INKS
        jne  @small
        movp p1, #large_fonts
        mov  r6, #COLOR_WHITE
@large: movp p0, #large_letters
        movp p2, #large_letters + LARGE_FONT
        call color_letters
        add  r6, #1
        cmp  r6, #COLOR_WHITE + LARGE_INKS
        jne  @large
        ret
; In: p0 to p2 = the letters, p1 = where to, r6 = the color.
color_letters:
        ldb  r7, [p0]
        test r7, r7
        jeq  @clear
        mov  r7, r6
@clear: stb  [p1], r7
        addp p0, #1
        addp p1, #1
        cmpp p0, p2
        jne  color_letters
        ret

; Show the page that was drawn on, and draw on the other one from now on. Changes p0.
turn_page:
        ldw  r0, [pages_turned]
        add  r0, #1
        stw  [pages_turned], r0
        ldp  p0, [page]
        stp  [page_shown], p0
        cmpp p0, #PAGES_AT
        jeq  @second
        movp p0, #PAGES_AT
        stp  [page], p0
        ret
@second:
        movp p0, #PAGES_AT + PAGE_BYTES
        stp  [page], p0
        ret
        .var pages_turned, 2
; Draw on the page that is shown. Changes p0.
draw_on_shown:
        ldp  p0, [page_shown]
        stp  [page], p0
        ret

; Fill a box. In: r0 and r1 = its left and top, r2 and r3 = its width and height, r4 = the color.
; Changes p0 to p3.
draw_box:
        stw  [copy + COPY_ROWS], r3
        mov  r5, #SCREEN_WIDTH
        stw  [copy + COPY_TO_STRIDE], r5
        mul  p3, r1, r5
        push r2
        ext  p1, r0
        addp p3, p1
        ldp  p1, [page]
        addp p3, p1
        stp  [copy + COPY_TO], p3
        pop  r2
        ext  p1, r2
        stp  [copy + COPY_COUNT], p1
        mov  r5, r4
        shl  r5, #8
        or   r4, r5
        mov  r5, r4
        stp  [copy + COPY_FROM], p2   ; four pixels of it
        mov  r0, #COPY_FILL
        stw  [copy + COPY_MODE], r0
        movp p0, #copy
        stp  [COPY], p0
        ret

        .macro box left, top, width, height, color
        mov  r0, #\left
        mov  r1, #\top
        mov  r2, #\width
        mov  r3, #\height
        mov  r4, #\color
        call draw_box
        .endm

; Clear the whole page, or fill it with a color.
        .macro clear_page color
        box  0, 0, SCREEN_WIDTH, SCREEN_HEIGHT, \color
        .endm

; Write a line of small letters. In: p0 = the text, which ends in 0, r2 and r3 = the column and the line,
; r4 = WHITE, INK, GOLD or GRAY. Out: r2 = the column after it. Changes p0, p2 and p3.
draw_text:
        pushp p4
        pushp p5
        movp p4, p0
        mov  r10, r2
        mov  r5, #SMALL_FONT / 2      ; too large for one word
        mul  p0, r4, r5
        shlp p0, #1
        addp p0, #small_fonts
        stp  [font_at], p0
        mov  r5, #SCREEN_WIDTH
        mul  p3, r3, r5
        ldp  p0, [page]
        addp p3, p0
        stp  [text_line], p3
        mov  r5, #SCREEN_WIDTH
        stw  [copy + COPY_TO_STRIDE], r5
        mov  r5, #LETTER_WIDE
        stw  [copy + COPY_FROM_STRIDE], r5
        movp p2, #LETTER_WIDE
        stp  [copy + COPY_COUNT], p2
        mov  r5, #LETTER_TALL
        stw  [copy + COPY_ROWS], r5
        mov  r5, #COPY_SKIP_0
        stw  [copy + COPY_MODE], r5
@next:  ldb  r6, [p4]
        test r6, r6
        jeq  @done
        addp p4, #1
        sub  r6, #FIRST_LETTER
        mov  r7, #LETTER_WIDE * LETTER_TALL
        mul  p0, r6, r7
        ldp  p2, [font_at]
        addp p0, p2
        stp  [copy + COPY_FROM], p0
        ext  p0, r10
        ldp  p2, [text_line]
        addp p0, p2
        stp  [copy + COPY_TO], p0
        movp p0, #copy
        stp  [COPY], p0
        ext  p0, r6
        addp p0, #small_widths
        ldb  r6, [p0]
        add  r10, r6
        jmp  @next
@done:  mov  r2, r10
        popp p5
        popp p4
        ret
        .var font_at, 4
        .var text_line, 4

; How wide a text is. In: p0 = the text. Out: r2. Changes p0 and p2.
text_width:
        mov  r2, #0
@next:  ldb  r4, [p0]
        test r4, r4
        jeq  @done
        addp p0, #1
        sub  r4, #FIRST_LETTER
        ext  p2, r4
        addp p2, #small_widths
        ldb  r4, [p2]
        add  r2, r4
        jmp  @next
@done:  ret

; Write a text with its middle, or its end, at column r2. In: as for `draw_text`.
draw_centered:
        push r2
        push r4
        pushp p0
        call text_width
        shr  r2, #1
        jmp  draw_before
draw_ending:
        push r2
        push r4
        pushp p0
        call text_width
draw_before:
        mov  r5, r2
        popp p0
        pop  r4
        pop  r2
        sub  r2, r5
        jges draw_text
        mov  r2, #0
        jmp  draw_text

        .macro text words, column, line, ink
        movp p0, #\words
        mov  r2, #\column
        mov  r3, #\line
        mov  r4, #\ink
        call draw_text
        .endm
        .macro centered words, column, line, ink
        movp p0, #\words
        mov  r2, #\column
        mov  r3, #\line
        mov  r4, #\ink
        call draw_centered
        .endm

; The same with large letters: capitals, digits and marks. In and out: as for `draw_text`.
draw_large:
        pushp p4
        pushp p5
        movp p4, p0
        mov  r10, r2
        mov  r5, #LARGE_FONT
        mul  p0, r4, r5
        addp p0, #large_fonts
        stp  [font_at], p0
        mov  r5, #SCREEN_WIDTH
        mul  p3, r3, r5
        ldp  p0, [page]
        addp p3, p0
        stp  [text_line], p3
        mov  r5, #SCREEN_WIDTH
        stw  [copy + COPY_TO_STRIDE], r5
        mov  r5, #LARGE_WIDE
        stw  [copy + COPY_FROM_STRIDE], r5
        movp p2, #LARGE_WIDE
        stp  [copy + COPY_COUNT], p2
        mov  r5, #LARGE_TALL
        stw  [copy + COPY_ROWS], r5
        mov  r5, #COPY_SKIP_0
        stw  [copy + COPY_MODE], r5
@next:  ldb  r6, [p4]
        test r6, r6
        jeq  @done
        addp p4, #1
        call large_letter
        mov  r7, #LARGE_WIDE * LARGE_TALL
        mul  p0, r6, r7
        ldp  p2, [font_at]
        addp p0, p2
        stp  [copy + COPY_FROM], p0
        ext  p0, r10
        ldp  p2, [text_line]
        addp p0, p2
        stp  [copy + COPY_TO], p0
        movp p0, #copy
        stp  [COPY], p0
        ext  p0, r6
        addp p0, #large_widths
        ldb  r6, [p0]
        add  r10, r6
        jmp  @next
@done:  mov  r2, r10
        popp p5
        popp p4
        ret

; Which large letter a character is: small ones become capitals, and those with accents lose them.
; In and out: r6. Changes p0.
large_letter:
        cmp  r6, #128
        jltu @plain
        sub  r6, #128
        ext  p0, r6
        addp p0, #without_accents
        ldb  r6, [p0]
@plain: cmp  r6, #'a'
        jltu @there
        sub  r6, #32
@there: sub  r6, #FIRST_LETTER
        ret
without_accents: .byte "AEIOUNUOAAEOUCSO      "

large_width:
        mov  r2, #0
@next:  ldb  r6, [p0]
        test r6, r6
        jeq  @done
        pushp p0
        call large_letter
        popp p0
        addp p0, #1
        ext  p2, r6
        addp p2, #large_widths
        ldb  r4, [p2]
        add  r2, r4
        jmp  @next
@done:  ret

draw_large_centered:
        push r2
        push r4
        pushp p0
        call large_width
        shr  r2, #1
        mov  r5, r2
        popp p0
        pop  r4
        pop  r2
        sub  r2, r5
        jges draw_large
        mov  r2, #0
        jmp  draw_large

        .macro large words, column, line, ink
        movp p0, #\words
        mov  r2, #\column
        mov  r3, #\line
        mov  r4, #\ink
        call draw_large_centered
        .endm

; ---- Numbers

        .var number_digits, 12
; Turn a number into a text. In: p0 = the number. Out: p0 = the text. Changes p1 to p3.
number_text:
        movp p1, #number_digits + 11
        mov  r4, #0
        stb  [p1], r4
        mov  r4, #10
@next:  mod  r5, p0, r4
        add  r5, #'0'
        subp p1, #1
        stb  [p1], r5
        div  p0, p0, r4
        cmpp p0, #0
        jne  @next
        movp p0, p1
        ret

; The same with a minus. In: r0 = the number.
signed_text:
        cmp  r0, #0
        jges @plain
        neg  r0
        ext  p0, r0
        call number_text
        subp p0, #1
        mov  r4, #'-'
        stb  [p0], r4
        ret
@plain: ext  p0, r0
        jmp  number_text

        ; Write the number in a register, with its end at a column.
        .macro number value, column, line, ink
        ext  p0, \value
        call number_text
        mov  r2, #\column
        mov  r3, #\line
        mov  r4, #\ink
        call draw_ending
        .endm

; Put texts together. In: p0 = a text, p1 = where its characters go. Out: p1 = where the 0 after them is.
; Changes p0 and r4.
add_text:
        ldb  r4, [p0]
        stb  [p1], r4
        test r4, r4
        jeq  @done
        addp p0, #1
        addp p1, #1
        jmp  add_text
@done:  ret
        .var words, 80                ; for lines that are put together

; ---- Sprites. The game writes them here. A picture is seen two frames after its list was written, so they
; wait for a frame too.

SHOWN_SPRITES = 16
        .var sprites, SHOWN_SPRITES * SPRITE_SIZE
        .var sprites_wait, SHOWN_SPRITES * SPRITE_SIZE

show_sprites:
        copy_bytes sprites_wait, SPRITES, SHOWN_SPRITES * SPRITE_SIZE
        copy_bytes sprites, sprites_wait, SHOWN_SPRITES * SPRITE_SIZE
        ldp  p0, [page_shown]
        stp  [LAYER3_IMAGE], p0
        ret

hide_sprites:
        fill_bytes 0, sprites, SHOWN_SPRITES * SPRITE_SIZE
        ret
