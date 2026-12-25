; Text on a layer of tiles, for a 64 x 32 map at TEXT with its tiles at TILES, which the game defines.
; A tile number is an ASCII code: capital letters, digits and ! . , ' ? - : / + < >
;
;       call load_letters
;       print_at hello, 3, 5, WHITE_TEXT  ; text ending in 0, a column and a row

        .include "../../shared/font.asm"

        .asset marks, tiles           ; . , ' ? - : / + < >
        .art ".=0 w=15 s=16"
        "..................ww.....wwww........................ww.............ww...ww....."
        "..................wws...wwssww............ww........wws....ww......wwss..swww..."
        "..................ws.....ss.wws...........wws......wws.....wws....wwss....swww.."
        "...................s......wwss...wwwww.....ss.....wws....wwwwww..wwss......swww."
        "..........................wss.....sssss...ww.....wws......swwss...wws......wwss."
        ".ww......ww................s..............wws...wws........wws....swws....wwss.."
        ".wws.....wws..............ww...............ss....ss.........ss.....sww...wwss..."
        "..ss.....ws................ss.......................................sss...ss...."
        .endasset

; The upper half of a tile entry, which has the palette.
WHITE_TEXT = 0
GOLD_TEXT  = 1 << 8
RED_TEXT   = 2 << 8
GREEN_TEXT = 3 << 8

        .macro letter_at mark, number
        copy_asset marks, TILES + \mark * 64, first=\number, count=1
        .endm

load_letters:
        copy_asset digits, TILES + '0' * 64
        copy_asset letters, TILES + 'A' * 64
        copy_asset exclamation, TILES + '!' * 64
        letter_at '.', 0
        letter_at ',', 1
        letter_at 39, 2
        letter_at '?', 3
        letter_at '-', 4
        letter_at ':', 5
        letter_at '/', 6
        letter_at '+', 7
        letter_at '<', 8
        letter_at '>', 9
        ; The letters use colors 15 and 16, for themselves and their shadow.
        copy_rows text_colors, PALETTES + 30, 4, 4, 4, PALETTE_SIZE
        ret
text_colors:
        .word rgb(255, 255, 255), rgb(32, 20, 60)
        .word rgb(255, 224, 96), rgb(96, 32, 40)
        .word rgb(255, 112, 96), rgb(72, 8, 40)
        .word rgb(176, 255, 120), rgb(16, 64, 48)

        .macro print_at text, column, row, ink
        movp p0, #\text
        movp p1, #TEXT + (\row * 64 + \column) * 4
        mov  r4, #\ink
        call print
        .endm

; In: p0 = text that ends with 0, p1 = where it goes in the map, r4 = its ink.
print:  mov  r7, r4
@next:  ldb  r6, [p0]
        test r6, r6
        jeq  @done
        stp  [p1], p3
        addp p0, #1
        addp p1, #4
        jmp  @next
@done:  ret

clear_text:
        fill_bytes 0, TEXT, 64 * 32 * 4
        ret

