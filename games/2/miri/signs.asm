; Letters, bars and numbers in front of the stage.

        .include "../../shared/font.asm"

; The upper half of a tile entry, which has the palette.
WHITE_TEXT = TEXT_PALETTE << 8
GOLD_TEXT  = GOLD_PALETTE << 8

POINTS_ROW = 1
CHAIN_ROW  = 2
TRICK_ROW  = 5
PAID_ROW   = 7
HINT_ROW   = 28
HINTS_BELOW = 200.0                   ; pixels from the top of the stage

        .var paid_time, 2             ; until the points in the middle go
        .var hint, 4                  ; the text at the bottom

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

; A number that ends at a place. In: p0 = the number, p1 = where its last digit goes, r4 = its ink.
print_number:
        mov  r7, r4
        mov  r5, #10
@digit: mod  r6, p0, r5
        add  r6, #'0'
        stp  [p1], p3
        subp p1, #4
        div  p0, p0, r5
        cmpp p0, #0
        jne  @digit
        ret

; Print a text in the middle of a row. In: p0 = the text, p1 = the start of the row, r4 = its ink.
print_middle:
        movp p3, p0
        addp p1, #20 * 4
@count: ldb  r5, [p3]
        test r5, r5
        jeq  print
        ldb  r5, [p3 + 1]
        test r5, r5
        jeq  print
        addp p3, #2
        subp p1, #4
        jmp  @count

show_pause:
        fill_bytes 0, TEXT + 14 * 64 * 4, 64 * 4
        ldw  r0, [paused]
        test r0, r0
        jeq  @done
        mov  r0, #0
        call hiss
        print_at pause_text, 17, 14, WHITE_TEXT
@done:  ret
pause_text: .byte "PAUSE", 0

; What a landing paid, from `kept_points`.
show_points:
        fill_bytes 0, TEXT + PAID_ROW * 64 * 4, 64 * 4
        ldw  r0, [kept_points]
        ext  p0, r0
        movp p1, #TEXT + (PAID_ROW * 64 + 21) * 4
        mov  r4, #GOLD_TEXT
        call print_number
        set  paid_time, 60
        ret

; The name of a trick that is done. In: r0 = the trick, r1 = 1 if it is not the same as the last one.
show_trick:
        push r8
        push r9
        mov  r8, r0
        mov  r9, r1
        fill_bytes 0, TEXT + TRICK_ROW * 64 * 4, 64 * 4
        ext  p0, r8
        shrp p0, #3
        shlp p0, #3
        addp p0, #trick_names
        movp p1, #TEXT + (TRICK_ROW * 64 + 18) * 4
        mov  r4, #WHITE_TEXT
        test r9, r9
        jeq  @name
        mov  r4, #GOLD_TEXT
@name:  call print
        test r9, r9
        jeq  @done
        print_at mix_text, 23, TRICK_ROW, GOLD_TEXT
@done:  set  paid_time, 60
        pop  r9
        pop  r8
        ret
trick_names:                          ; 8 bytes for each, like a line of `trick_list`
        .byte "SPIN", 0, 0, 0, 0
        .byte "GRAB", 0, 0, 0, 0
        .byte "FLIP", 0, 0, 0, 0
mix_text: .byte "MIX", 0

; ---- Bars

        .macro bar_at number, column, row, tall, palette
        .word (BAR_SPRITES + \number) * SPRITE_SIZE, \column, \row, \tall * 256 / 8, \palette << 8
        .endm
bar_list:
        bar_at 0, 7, 7, 10, DARK_PALETTE        ; behind her health, which is 100 pixels long
        bar_at 1, 9, 9, 6, TEAL_PALETTE
        bar_at 2, 7, 19, 6, DARK_PALETTE        ; behind her speed
        bar_at 3, 9, 20, 4, WHITE_PALETTE
        bar_at 4, 69, 18, 8, PINK_PALETTE       ; where flow starts
        bar_at 5, 0, 220, 14, DARK_PALETTE      ; behind what the room says
SPEED_PIXELS = 12                     ; for each pixel per frame

draw_signs:
        pushp p4
        pushp p5
        call @hiss
        ; Bars.
        movp p4, #bar_list
        movp p5, #bar_lengths
        ldw  r0, [health]
        mov  r1, #5
        mul  p0, r0, r1
        stw  [bar_lengths + 2], r0
        call pace_across
        ldw  r2, [hero_state]
        cmp  r2, #IN_AIR
        jeq  @pace
        ldp  p0, [hero_speed]
@pace:  absf p0
        mulf p0, #SPEED_PIXELS
        ftoi p0, p0
        stw  [bar_lengths + 6], r0
        set  bar_lengths, 104
        set  bar_lengths + 4, 100
        set  bar_lengths + 8, 2
        ldp  p1, [hint]
        cmpp p1, #0
        jeq  @no_hint
        mov  r2, #320
@no_hint:
        stw  [bar_lengths + 10], r2
@bar:   ldw  r0, [p4]
        ext  p1, r0
        addp p1, #table
        ldw  r4, [p5]                 ; its length
        mov  r0, r4
        shl  r0, #5                   ; the picture is 8 pixels wide
        stw  [p1 + SPRITE_SCALE_X], r0
        ; The picture stays around its own middle when it grows.
        shr  r4, #1
        ldw  r0, [p4 + 2]
        add  r0, r4
        sub  r0, #4
        stw  [p1 + SPRITE_X], r0
        ldw  r0, [p4 + 6]
        stw  [p1 + SPRITE_SCALE_Y], r0
        shr  r0, #6
        ldw  r4, [p4 + 4]
        add  r0, r4
        sub  r0, #4
        stw  [p1 + SPRITE_Y], r0
        ldw  r0, [p4 + 8]
        stw  [p1 + SPRITE_PALETTE], r0
        mov  r0, #8
        stw  [p1 + SPRITE_WIDTH], r0
        stw  [p1 + SPRITE_HEIGHT], r0
        mov  r0, #0
        stw  [p1 + SPRITE_ANGLE], r0
        stw  [p1 + SPRITE_SHEAR], r0
        movp p0, #BIT_IMAGES + 5 * 64
        stp  [p1 + SPRITE_IMAGE], p0
        mov  r0, #MODE_INDEXED | MODE_TRANSFORM | SPRITE_LAYER2
        stw  [p1 + SPRITE_MODE], r0
        addp p4, #10
        addp p5, #2
        cmpp p4, #bar_list + BARS * 10
        jne  @bar
        ; The bar of her speed is pink in flow.
        ldw  r0, [flow]
        test r0, r0
        jeq  @numbers
        mov  r0, #PINK_PALETTE << 8
        stw  [table + (BAR_SPRITES + 3) * SPRITE_SIZE + SPRITE_PALETTE], r0

@numbers:
        ldp  p0, [points]
        movp p1, #TEXT + (POINTS_ROW * 64 + 38) * 4
        mov  r4, #WHITE_TEXT
        call print_number
        fill_bytes 0, TEXT + (CHAIN_ROW * 64 + 30) * 4, 10 * 4
        ldw  r0, [chain]
        test r0, r0
        jeq  @paid
        print_at chain_text, 31, CHAIN_ROW, GOLD_TEXT
        ldw  r0, [chain]
        ext  p0, r0
        movp p1, #TEXT + (CHAIN_ROW * 64 + 38) * 4
        mov  r4, #GOLD_TEXT
        call print_number
@paid:  ldw  r0, [paid_time]
        test r0, r0
        jeq  @hint
        sub  r0, #1
        stw  [paid_time], r0
        jne  @hint
        fill_bytes 0, TEXT + TRICK_ROW * 64 * 4, 3 * 64 * 4

@hint:  ; What the room says at this place. On the way home it says nothing.
        movp p2, #0
        ldp  p0, [hero_y]
        cmpf p0, #HINTS_BELOW
        jlts @show
        ldp  p0, [hero_x]
        ftoi p0, p0
        shr  r0, #4
        movp p1, #hints
@look:  ldw  r1, [p1]
        cmp  r0, r1
        jltu @show
        ldp  p2, [p1 + 2]
        addp p1, #6
        jmp  @look
@show:  ldp  p0, [hint]
        cmpp p0, p2
        jeq  @done
        stp  [hint], p2
        fill_bytes 0, TEXT + HINT_ROW * 64 * 4, 64 * 4
        cmpp p2, #0
        jeq  @done
        movp p0, p2
        movp p1, #TEXT + HINT_ROW * 64 * 4
        mov  r4, #WHITE_TEXT
        call print_middle
@done:  popp p5
        popp p4
        ret

@hiss:  ldp  p1, [hero_speed]
        absf p1
        mov  r0, #0
        ldw  r4, [hero_form]
        cmp  r4, #ON_BLADES
        jne  hiss
        ldw  r4, [hero_state]
        cmp  r4, #ON_RAIL
        jeq  @rail
        cmp  r4, #ON_GROUND
        jne  hiss
        mov  r0, #1
        jmp  hiss
@rail:  pushp p1
        call spark
        popp p1
        mov  r0, #2
        jmp  hiss

chain_text: .byte "CHAIN", 0
        .var bar_lengths, BARS * 2    ; in pixels
