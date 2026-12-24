; Letters, the score, and the signs along the top of the screen.

        .include "../../shared/font.asm"

; The upper half of a tile entry, which has the palette.
WHITE_TEXT = TEXT_PALETTE << 8
GOLD_TEXT  = TEXT_PALETTE + 1 << 8
RED_TEXT   = TEXT_PALETTE + 2 << 8
MESSAGE    = TEXT + 16 * 64 * 4       ; the row for messages

        .var score, 4
        .var next_life, 4             ; the score that gives another life
        .var lives, 2                 ; with the one that is flying
        .var bombs, 2
        .var flash, 2                 ; how bright the whole screen is lit up, 0-256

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
        fill_bytes 0, TEXT, 64 * 30 * 4
        ret

; Take the message away.
hush:   fill_bytes 0, MESSAGE, 64 * 3 * 4
        ret

; Show a message in the middle of the screen. In: p0 = the text.
say:    call hush
        movp p1, #MESSAGE + 20 * 4
        movp p2, p0
@count: ldb  r6, [p2]
        test r6, r6
        jeq  @print
        addp p2, #2
        subp p1, #4
        ; Two letters move it one place to the left, unless the text ends between them.
        ldb  r6, [p2 - 1]
        test r6, r6
        jne  @count
@print: mov  r4, #WHITE_TEXT
        jmp  print

; Seven digits. In: p0 = the number, p1 = where the first one goes.
print_score:
        addp p1, #6 * 4
        mov  r8, #7
        mov  r9, #10
        mov  r7, #WHITE_TEXT
@digit: mod  r6, p0, r9
        div  p0, p0, r9
        add  r6, #'0'
        stp  [p1], p3
        subp p1, #4
        sub  r8, #1
        jne  @digit
        ret

draw_score:
        ldp  p0, [score]
        movp p1, #TEXT + (1 * 64 + 1) * 4
        jmp  print_score

; Add to the score. In: r0 = tens of points.
add_points:
        mov  r1, #10
        mul  p0, r0, r1
        ldp  p1, [score]
        addp p1, p0
        stp  [score], p1
        ldp  p0, [next_life]
        cmpp p1, p0
        jgeu @life
        ret
@life:  addp p0, #NEXT_LIFE
        stp  [next_life], p0
; One more life, if there is room.
add_life:
        ldw  r0, [lives]
        cmp  r0, #MOST
        jgeu @done
        add  r0, #1
        stw  [lives], r0
        effect sound_life
@done:  ret

show_pause:
        test r0, r0
        jeq  hush
        movp p0, #pause_text
        jmp  say
pause_text: .byte "PAUSE", 0

; ---- Signs ----

; Where each sign is in the table, and its picture.
        .macro sign number, image, x, y, wide, tall, palette
        .word (FIRST_SIGN + \number) * SPRITE_SIZE, \x, \y
        .long VIDEO + \image - ship_art
        .word \wide, \tall, \palette << 8
        .endm
SIGN_ON    = MODE_INDEXED | MODE_TRANSFORM | SPRITE_LAYER3
LIFE_SIGNS = table + FIRST_SIGN * SPRITE_SIZE
BOMB_SIGNS = LIFE_SIGNS + MOST * SPRITE_SIZE
GAUGE_BACK = BOMB_SIGNS + MOST * SPRITE_SIZE
GAUGE      = GAUGE_BACK + SPRITE_SIZE
LOGO       = GAUGE + SPRITE_SIZE
FLASH      = LOGO + SPRITE_SIZE
CORE       = FLASH + SPRITE_SIZE
GAUGE_LONG = 192                      ; pixels

sign_list:
        sign 0, signs_art, 304, 5, 12, 12, ACTOR_PALETTE
        sign 1, signs_art, 290, 5, 12, 12, ACTOR_PALETTE
        sign 2, signs_art, 276, 5, 12, 12, ACTOR_PALETTE
        sign 3, signs_art, 262, 5, 12, 12, ACTOR_PALETTE
        sign 4, signs_art, 248, 5, 12, 12, ACTOR_PALETTE
        sign 5, signs_art + 144, 304, 19, 12, 12, ACTOR_PALETTE
        sign 6, signs_art + 144, 290, 19, 12, 12, ACTOR_PALETTE
        sign 7, signs_art + 144, 276, 19, 12, 12, ACTOR_PALETTE
        sign 8, signs_art + 144, 262, 19, 12, 12, ACTOR_PALETTE
        sign 9, signs_art + 144, 248, 19, 12, 12, ACTOR_PALETTE
        sign 10, signs_art + 288, 154, 224, 12, 12, ACTOR_PALETTE
        sign 11, signs_art + 288, 154, 224, 12, 12, ACTOR_PALETTE
        sign 12, logo_art, 40, 14, 240, 100, ACTOR_PALETTE
        sign 13, signs_art + 288, 154, 114, 12, 12, FLASH_PALETTE
        sign 14, core_art, 0, 0, 12, 12, ACTOR_PALETTE

; What stays the same about each sign.
place_signs:
        movp p7, #sign_list
        mov  r8, #SIGNS
@next:  ldw  r0, [p7]
        ext  p6, r0
        addp p6, #table
        ldw  r0, [p7 + 2]
        stw  [p6 + SPRITE_X], r0
        ldw  r0, [p7 + 4]
        stw  [p6 + SPRITE_Y], r0
        ldp  p0, [p7 + 6]
        stp  [p6 + SPRITE_IMAGE], p0
        ldp  p0, [p7 + 10]
        stp  [p6 + SPRITE_WIDTH], p0
        ldw  r0, [p7 + 14]
        stw  [p6 + SPRITE_PALETTE], r0
        mov  r0, #256
        stw  [p6 + SPRITE_SCALE_X], r0
        stw  [p6 + SPRITE_SCALE_Y], r0
        addp p7, #16
        sub  r8, #1
        jne  @next
        ; The gauge: a dark bar with a bright one on it.
        mov  r0, #GAUGE_LONG * 256 / 12 + 48
        stw  [GAUGE_BACK + SPRITE_SCALE_X], r0
        mov  r0, #$C0
        stw  [GAUGE_BACK + SPRITE_SCALE_Y], r0
        mov  r0, #160
        stw  [GAUGE_BACK + SPRITE_ALPHA], r0
        mov  r0, #$80
        stw  [GAUGE + SPRITE_SCALE_Y], r0
        ; The flash covers the screen.
        mov  r0, #28 * 256
        stw  [FLASH + SPRITE_SCALE_X], r0
        stw  [FLASH + SPRITE_SCALE_Y], r0
        ret

draw_signs:
        ldw  r0, [lives]
        movp p6, #LIFE_SIGNS
        call @count
        ldw  r0, [bombs]
        movp p6, #BOMB_SIGNS
        call @count

        ; The logo grows, then sways.
        mov  r0, #0
        ldp  p1, [scene]
        cmpp p1, #title
        jne  @logo
        ldw  r8, [scene_time]
        mov  r1, r8
        shl  r1, #3
        cmp  r8, #32
        jltu @grow
        mov  r1, #256
@grow:  stw  [LOGO + SPRITE_SCALE_X], r1
        stw  [LOGO + SPRITE_SCALE_Y], r1
        mov  r1, r8
        shl  r1, #9
        sin  p2, r1
        mulf p2, #36
        ftoi p2, p2
        stw  [LOGO + SPRITE_SHEAR], r4
        mov  r0, #SIGN_ON
@logo:  stw  [LOGO + SPRITE_MODE], r0

        ; The flash fades.
        ldw  r0, [flash]
        mov  r1, #0
        test r0, r0
        jeq  @flash
        stw  [FLASH + SPRITE_ALPHA], r0
        sub  r0, #4
        stw  [flash], r0
        mov  r1, #SIGN_ON | BLEND_ADD
@flash: stw  [FLASH + SPRITE_MODE], r1

        ; The core is in front of everything, so that one always sees what must not be hit.
        mov  r1, #0
        ldp  p1, [scene]
        cmpp p1, #play
        jne  @core
        ldw  r0, [ship + OB_KIND]
        test r0, r0
        jeq  @core
        ldw  r0, [core_x]
        sub  r0, #6
        stw  [CORE + SPRITE_X], r0
        ldw  r0, [core_y]
        sub  r0, #6
        stw  [CORE + SPRITE_Y], r0
        mov  r1, #SIGN_ON
@core:  stw  [CORE + SPRITE_MODE], r1

        ; The gauge shows how much of the mill is left.
        mov  r8, #0
        mov  r9, #0
        ldw  r0, [foes + OB_KIND]
        cmp  r0, #foe_mill - foe_types
        jne  @gauge
        ldw  r1, [foes + OB_HEALTH]
        test r1, r1
        jles @gauge
        ; As long as the health: the block is 12 pixels wide.
        mov  r2, #GAUGE_LONG
        mul  p0, r1, r2
        ldw  r2, [mill_health]
        div  p0, p0, r2
        mov  r3, r0
        sub  r3, #GAUGE_LONG
        sar  r3, #1
        add  r3, #154                 ; so that its left end stays
        stw  [GAUGE + SPRITE_X], r3
        mov  r1, #256
        mul  p0, r0, r1
        mov  r2, #12
        div  p0, p0, r2
        stw  [GAUGE + SPRITE_SCALE_X], r0
        mov  r8, #SIGN_ON | BLEND_SUBTRACT
        mov  r9, #SIGN_ON
@gauge: stw  [GAUGE_BACK + SPRITE_MODE], r8
        stw  [GAUGE + SPRITE_MODE], r9
        ret

; Show the first r0 of MOST sprites from p6 on.
@count: mov  r8, #MOST
@sign:  mov  r1, #0
        test r0, r0
        jeq  @off
        sub  r0, #1
        mov  r1, #SIGN_ON
@off:   stw  [p6 + SPRITE_MODE], r1
        addp p6, #SPRITE_SIZE
        sub  r8, #1
        jne  @sign
        ret

; ---- The best score ----

; Save RAM holds BEST_MARK, the score, and the score again with every bit the other way round.
BEST_MARK = $51534C53                 ; "SLSQ"
        .var best, 4

load_best:
        ldp  p0, [SAVE]
        cmpp p0, #BEST_MARK
        jne  @none
        ldp  p0, [SAVE + 4]
        ldp  p1, [SAVE + 8]
        not  r2
        not  r3
        cmpp p0, p1
        jne  @none
        cmpp p0, #9_999_999
        jgtu @none
        stp  [best], p0
@none:  ret

save_best:
        movp p0, #BEST_MARK
        stp  [SAVE], p0
        ldp  p0, [best]
        stp  [SAVE + 4], p0
        not  r0
        not  r1
        stp  [SAVE + 8], p0
        ret
