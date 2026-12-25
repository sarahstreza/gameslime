; A screen of text: a bar of one row at the top, and below it 29 rows of 80 letters that scroll.
;
;       call open_screen
;       mov  r0, #GREEN_INK
;       stw  [ink], r0
;       movp p0, #greeting
;       call print
;
; Layer 0 holds the text. Its map has 32 rows of letters and repeats, so scrolling only moves the layer
; and empties one row. Layer 1 holds the bar. A sprite is the cursor: `update_cursor` puts it where the
; next letter goes. Palette 0 has the inks.

        .include "font.asm"

COLUMNS  = SCREEN_WIDTH / 8
ROWS     = SCREEN_HEIGHT / 16 - 1       ; without the bar
MAP_ROWS = 32                           ; in letters

; Each ink has a paper in the palette too. `PAPER` is the same for all but the last. The first 16 are in the
; order that terminals have, 8 colors and then brighter ones.
BLACK_INK  = 0
PINK_INK   = 1
GREEN_INK  = 2
YELLOW_INK = 3
BLUE_INK   = 4
PURPLE_INK = 5
CYAN_INK   = 6
WHITE_INK  = 7
DIM_INK    = 8
BAR_INK    = 16

PAPER = rgb(16, 20, 40)

FONT_TILES   = VIDEO                    ; two tiles for each character from 32 on
CURSOR_IMAGE = VIDEO + $3000
TEXT_MAP     = VIDEO + $4000
BAR_MAP      = VIDEO + $C000
ACROSS       = 128                      ; tiles across a map
MAP_ROW      = ACROSS * 2 * 4           ; bytes from one row of letters to the next
FREE_VIDEO   = VIDEO + $10000           ; what this leaves to others

        .var column, 2                  ; where the next letter goes, 0 to COLUMNS
        .var row, 2                     ; and its row in the map
        .var first_row, 2               ; the row of the map that is first on the screen
        .var used_rows, 2               ; rows on the screen that have been used, 1 to ROWS
        .var ink, 2
        .var cursor_since, 2            ; the frame when the cursor last moved, to blink from there

        .asset text_colors, palette
        .word 0
        .word PAPER, rgb(0, 0, 0)
        .word PAPER, rgb(255, 112, 136)
        .word PAPER, rgb(120, 232, 104)
        .word PAPER, rgb(255, 208, 80)
        .word PAPER, rgb(104, 168, 255)
        .word PAPER, rgb(208, 136, 255)
        .word PAPER, rgb(96, 224, 224)
        .word PAPER, rgb(232, 240, 232)
        .word PAPER, rgb(128, 144, 168)
        .word PAPER, rgb(255, 168, 184)
        .word PAPER, rgb(176, 255, 160)
        .word PAPER, rgb(255, 240, 152)
        .word PAPER, rgb(168, 208, 255)
        .word PAPER, rgb(232, 192, 255)
        .word PAPER, rgb(176, 255, 248)
        .word PAPER, rgb(255, 255, 255)
        .word rgb(96, 216, 88), rgb(8, 32, 24)
        .endasset

; Show an empty screen.
open_screen:
        copy_asset text_colors, to=PALETTES
        copy_asset font, to=FONT_TILES
        fill_bytes WHITE_INK * 2 + 2, CURSOR_IMAGE, 8 * 16
        mov  r0, #PAPER
        stw  [BACKDROP], r0
        movp p0, #FONT_TILES
        stp  [LAYER0_IMAGE], p0
        stp  [LAYER1_IMAGE], p0
        movp p0, #TEXT_MAP
        stp  [LAYER0_MAP], p0
        movp p0, #BAR_MAP
        stp  [LAYER1_MAP], p0
        mov  r0, #ACROSS
        stw  [LAYER0_WIDTH], r0
        stw  [LAYER1_WIDTH], r0
        mov  r0, #MAP_ROWS * 2
        stw  [LAYER0_HEIGHT], r0
        stw  [LAYER1_HEIGHT], r0
        mov  r0, #16
        stw  [LAYER0_CUT_TOP], r0
        mov  r0, #SCREEN_HEIGHT - 16
        stw  [LAYER1_CUT_BOTTOM], r0
        movp p0, #CURSOR_IMAGE
        stp  [SPRITE0_IMAGE], p0
        mov  r0, #8
        stw  [SPRITE0_WIDTH], r0
        mov  r0, #16
        stw  [SPRITE0_HEIGHT], r0
        mov  r0, #160
        stw  [SPRITE0_ALPHA], r0
        call clear_screen
        mov  r0, #0                     ; fill the bar
@next:  push r0
        mov  r1, #' '
        call bar_char
        pop  r0
        add  r0, #1
        cmp  r0, #COLUMNS
        jne  @next
        mov  r0, #MODE_TILES + MODE_WRAP
        stw  [LAYER0_MODE], r0
        mov  r0, #MODE_TILES
        stw  [LAYER1_MODE], r0
        ret

; Empty the text, and go on from its top left.
clear_screen:
        fill_bytes 0, TEXT_MAP, MAP_ROWS * MAP_ROW
        mov  r0, #0
        stw  [column], r0
        stw  [row], r0
        stw  [first_row], r0
        mov  r0, #1
        stw  [used_rows], r0
        mov  r0, #-16                   ; the bar is above the first row
        stw  [LAYER0_Y], r0
        ret

; The two tiles of a letter.
; In: r0 = character, r1 = ink. Out: p1 = the entry of its upper half. The lower one is 1 more.
letter_entry:
        cmp  r0, #127
        jgtu @box
        sub  r0, #32
        jgeu @known
@box:   mov  r0, #127 - 32
@known: shl  r0, #1
        shl  r1, #1                     ; an ink has 2 colors, and the offset is the entry's third byte
        mov  r3, r1
        mov  r2, r0
        ret

; Write a letter in the bar.
; In: r0 = column, r1 = character.
bar_char:
        ext  p3, r0
        shlp p3, #2
        addp p3, #BAR_MAP
        mov  r0, r1
        mov  r1, #BAR_INK
        call letter_entry
        stp  [p3], p1
        addp p1, #1
        stp  [p3 + ACROSS * 4], p1
        ret

; Write text in the bar.
; In: r0 = column, p1 = text ending in 0.
bar_print:
        push r8
        pushp p5
        mov  r8, r0
        movp p5, p1
@next:  ldb  r1, [p5]
        test r1, r1
        jeq  @done
        mov  r0, r8
        call bar_char
        add  r8, #1
        addp p5, #1
        jmp  @next
@done:  popp p5
        pop  r8
        ret

; Write two digits in the bar.
; In: r0 = column, r1 = number, 0-99.
bar_two_digits:
        push r8
        push r9
        ext  p1, r1
        mov  r4, #10
        mod  r9, p1, r4
        div  p1, p1, r4
        mov  r1, r2
        mov  r8, r0
        add  r1, #'0'
        call bar_char
        mov  r0, r8
        add  r0, #1
        mov  r1, r9
        add  r1, #'0'
        call bar_char
        pop  r9
        pop  r8
        ret

; Write the time of day at the right of the bar: 00:00:00.
; In: p0 = seconds since any midnight.
bar_time:
        pushp p4
        movp p4, p0
        mov  r0, #COLUMNS - 3
        call @two
        mov  r0, #COLUMNS - 6
        call @two
        mov  r2, #24
        mod  r1, p4, r2
        mov  r0, #COLUMNS - 9
        call bar_two_digits
        mov  r0, #COLUMNS - 4
        mov  r1, #':'
        call bar_char
        mov  r0, #COLUMNS - 7
        mov  r1, #':'
        call bar_char
        popp p4
        ret

@two:   mov  r2, #60                    ; two digits of p4, and then the rest of it
        mod  r1, p4, r2
        div  p4, p4, r2
        jmp  bar_two_digits

; Write a letter and go on to the next place. 10 goes to a new row.
; In: r0 = character.
put_char:
        cmp  r0, #10
        jeq  new_row
        ldw  r1, [column]
        cmp  r1, #COLUMNS
        jltu @fits
        push r0
        call new_row
        pop  r0
@fits:  ldw  r1, [ink]
        call letter_entry
        ldw  r6, [row]
        ext  p3, r6
        shlp p3, #10                    ; MAP_ROW
        ldw  r0, [column]
        ext  p2, r0
        shlp p2, #2
        addp p3, p2
        addp p3, #TEXT_MAP
        stp  [p3], p1
        addp p1, #1
        stp  [p3 + ACROSS * 4], p1
        add  r0, #1
        stw  [column], r0
        ret

; Go to the start of the next row, and scroll if the screen is full.
new_row:
        mov  r0, #0
        stw  [column], r0
        ldw  r0, [row]
        add  r0, #1
        and  r0, #MAP_ROWS - 1
        stw  [row], r0
        ext  p0, r0
        shlp p0, #10
        addp p0, #TEXT_MAP
        mov  r2, #COLUMNS * 2           ; empty it, two entries at a time
        movp p2, #0
@next:  stp  [p0], p2
        addp p0, #4
        sub  r2, #1
        cmp  r2, #COLUMNS
        jne  @half
        addp p0, #(ACROSS - COLUMNS) * 4
@half:  test r2, r2
        jne  @next
        ldw  r0, [used_rows]
        cmp  r0, #ROWS
        jeq  @scroll
        add  r0, #1
        stw  [used_rows], r0
        ret
@scroll:
        ldw  r0, [LAYER0_Y]
        add  r0, #16
        stw  [LAYER0_Y], r0
        ldw  r0, [first_row]
        add  r0, #1
        and  r0, #MAP_ROWS - 1
        stw  [first_row], r0
        ret

; Write text.
; In: p0 = text ending in 0.
print:
        pushp p4
        movp p4, p0
@next:  ldb  r0, [p4]
        test r0, r0
        jeq  @done
        call put_char
        addp p4, #1
        jmp  @next
@done:  popp p4
        ret

; Write a whole number in decimal.
; In: p0 = the number, unsigned.
print_number:
        push r8
        mov  r8, #0                     ; digits on the stack
@digit: mov  r4, #10
        mod  r5, p0, r4
        push r5
        add  r8, #1
        div  p0, p0, r4
        cmpp p0, #0
        jne  @digit
@write: pop  r0
        add  r0, #'0'
        call put_char
        sub  r8, #1
        jne  @write
        pop  r8
        ret

; Put the cursor where the next letter goes, and make it blink. Call this once a frame.
update_cursor:
        ldw  r0, [column]
        shl  r0, #3
        ldw  r1, [SPRITE0_X]
        cmp  r0, r1
        jeq  @same
        stw  [SPRITE0_X], r0
        ldw  r1, [FRAME]
        stw  [cursor_since], r1
@same:  ldw  r0, [row]
        shl  r0, #4
        ldw  r1, [LAYER0_Y]
        sub  r0, r1
        and  r0, #MAP_ROWS * 16 - 1
        stw  [SPRITE0_Y], r0
        ldw  r0, [FRAME]
        ldw  r1, [cursor_since]
        sub  r0, r1
        and  r0, #32
        jne  hide_cursor
        mov  r0, #MODE_INDEXED + BLEND_MIX
        stw  [SPRITE0_MODE], r0
        ret

hide_cursor:
        mov  r0, #0
        stw  [SPRITE0_MODE], r0
        ret
