; The desert: a sky that changes with the hour, clouds and mountains, and a crust of salt that goes
; into the distance. Each line of the last two moves at its own speed.

; Palettes.
ACTOR_PALETTE  = 0
FLASH_PALETTE  = 1                    ; all white
FIRE_PALETTE   = 2
GOO_PALETTE    = 3
SALT_PALETTE   = 4
TEXT_PALETTE   = 5                    ; this and the next two
LAND_PALETTE   = 8
GROUND_PALETTE = 9

; What is in video RAM after the art.
SKY        = VIDEO + $80000           ; two columns of direct colors
SKY_WIDTH  = 2
SKY_HEIGHT = 256
TILES      = SKY + $1000              ; the letters
TEXT       = TILES + $4000            ; and the map that shows them

GROUND_TOP = 186                      ; its first line
LAND_END   = 190                      ; the line below the mountains' feet

        .var land_lines, SCREEN_HEIGHT * LINE_RECORD_SIZE
        .var ground_lines, SCREEN_HEIGHT * LINE_RECORD_SIZE
        .var ground_starts, SCREEN_HEIGHT * 4   ; the left end of each line before the ground moves
        .var ground_place, 4          ; how far everything has moved, in 16.16 fixed point
        .var band_places, 4 * 4

GROUND_SPEED = 65536 * 2

; Three bands of clouds and the mountains: their speed in 65,536ths, and how many lines each has.
bands:  .long 60_000, 48
        .long 36_000, 36
        .long 20_000, 16
        .long 26_000, LAND_END - 100

load_art:
        movp p0, #copy_art
        stp  [COPY], p0
        copy_asset digits, TILES + '0' * 64
        copy_asset letters, TILES + 'A' * 64
        copy_asset exclamation, TILES + '!' * 64
        copy_asset actor_colors, PALETTES + ACTOR_PALETTE * PALETTE_SIZE
        fill_words rgb(255, 255, 255), PALETTES + FLASH_PALETTE * PALETTE_SIZE, 256
        copy_asset fire_colors, PALETTES + FIRE_PALETTE * PALETTE_SIZE
        copy_asset goo_colors, PALETTES + GOO_PALETTE * PALETTE_SIZE
        copy_asset salt_colors, PALETTES + SALT_PALETTE * PALETTE_SIZE
        ; The letters use colors 15 and 16, for themselves and their shadow.
        copy_bytes text_colors, PALETTES + TEXT_PALETTE * PALETTE_SIZE + 30, 4
        copy_bytes text_colors + 4, PALETTES + (TEXT_PALETTE + 1) * PALETTE_SIZE + 30, 4
        copy_bytes text_colors + 8, PALETTES + (TEXT_PALETTE + 2) * PALETTE_SIZE + 30, 4
        ret
; All of the art at once. Its size is not known early enough for `copy_bytes`.
copy_art:
        .word 0, 1
        .long ship_art, VIDEO, ring_art + 64 * 64 - ship_art
        .word 0, 0
text_colors:
        .word rgb(255, 255, 255), rgb(40, 24, 72)
        .word rgb(255, 224, 96), rgb(96, 32, 40)
        .word rgb(255, 96, 96), rgb(72, 8, 40)

set_scenery:
        ; The sky.
        movp p0, #SKY
        stp  [LAYER0_IMAGE], p0
        mov  r0, #SKY_WIDTH
        stw  [LAYER0_WIDTH], r0
        mov  r0, #SKY_HEIGHT
        stw  [LAYER0_HEIGHT], r0
        mov  r0, #MODE_DIRECT | MODE_WRAP
        stw  [LAYER0_MODE], r0
        ; Clouds and mountains.
        movp p0, #VIDEO + land - ship_art
        stp  [LAYER1_IMAGE], p0
        mov  r0, #width(land)
        stw  [LAYER1_WIDTH], r0
        mov  r0, #height(land)
        stw  [LAYER1_HEIGHT], r0
        mov  r0, #LAND_PALETTE << 8
        stw  [LAYER1_PALETTE], r0
        movp p0, #land_lines
        stp  [LAYER1_LINES], p0
        mov  r0, #SCREEN_HEIGHT - LAND_END
        stw  [LAYER1_CUT_BOTTOM], r0
        ; The ground.
        movp p0, #VIDEO + ground - ship_art
        stp  [LAYER2_IMAGE], p0
        mov  r0, #width(ground)
        stw  [LAYER2_WIDTH], r0
        stw  [LAYER2_HEIGHT], r0
        mov  r0, #GROUND_PALETTE << 8
        stw  [LAYER2_PALETTE], r0
        movp p0, #ground_lines
        stp  [LAYER2_LINES], p0
        mov  r0, #GROUND_TOP
        stw  [LAYER2_CUT_TOP], r0
        mov  r0, #MODE_INDEXED | MODE_WRAP | MODE_LINES
        stw  [LAYER1_MODE], r0
        stw  [LAYER2_MODE], r0
        ; Text.
        movp p0, #TILES
        stp  [LAYER3_IMAGE], p0
        movp p0, #TEXT
        stp  [LAYER3_MAP], p0
        mov  r0, #64
        stw  [LAYER3_WIDTH], r0
        stw  [LAYER3_HEIGHT], r0
        mov  r0, #MODE_TILES
        stw  [LAYER3_MODE], r0

        ; Each line of the land shows its own row at actual size.
        movp p7, #land_lines
        mov  r8, #0
@land:  mov  r0, #0
        mov  r1, r8
        stp  [p7 + LINE_V], p0
        movp p0, #65536
        stp  [p7 + LINE_DU], p0
        movp p0, #0
        stp  [p7 + LINE_DV], p0
        addp p7, #LINE_RECORD_SIZE
        add  r8, #1
        cmp  r8, #SCREEN_HEIGHT
        jne  @land

        ; A line of the ground that is n lines below the horizon is 55 / n times as far away as one
        ; at actual size. The horizon is behind the mountains.
        movp p7, #ground_lines + GROUND_TOP * LINE_RECORD_SIZE
        movp p6, #ground_starts + GROUND_TOP * 4
        mov  r8, #GROUND_TOP - 170
@ground:
        ext  p0, r8
        itof p1, p0
        movf p0, #55 * 65536
        divf p0, p1
        ftoi p1, p0
        stp  [p7 + LINE_DU], p1
        movp p1, p0
        mulf p1, #0.5 - SCREEN_WIDTH / 2.0
        ftoi p1, p1
        stp  [p6], p1
        mulf p0, #120
        ftoi p0, p0
        stp  [p7 + LINE_V], p0
        movp p0, #0
        stp  [p7 + LINE_DV], p0
        addp p6, #4
        addp p7, #LINE_RECORD_SIZE
        add  r8, #1
        cmp  r8, #SCREEN_HEIGHT - 170
        jne  @ground

        call place_stars
        ; Start at the hour the title has.
        copy_bytes mood_day, mood, MOOD_PARTS * 2
        mov  r8, #SKY_HEIGHT / SKY_STEP
@sky:   push r8
        call paint_sky
        pop  r8
        sub  r8, #1
        jne  @sky
        ret

; Move the land. This changes the line tables, so it has to be done before the picture starts.
scroll_land:
        ldw  r0, [paused]
        test r0, r0
        jne  @done
        movp p7, #land_lines
        movp p6, #bands
        movp p5, #band_places
@band:  ldp  p0, [p5]
        ldp  p1, [p6]
        addp p0, p1
        stp  [p5], p0
        addp p5, #4
        ldw  r8, [p6 + 4]
        addp p6, #8
@line:  stp  [p7 + LINE_U], p0
        addp p7, #LINE_RECORD_SIZE
        sub  r8, #1
        jne  @line
        cmpp p6, #bands + 4 * 8
        jne  @band
        ldp  p1, [ground_place]
        addp p1, #GROUND_SPEED
        stp  [ground_place], p1
        movp p7, #ground_lines + GROUND_TOP * LINE_RECORD_SIZE
        movp p6, #ground_starts + GROUND_TOP * 4
@ground:
        ldp  p0, [p6]
        addp p0, p1
        stp  [p7 + LINE_U], p0
        addp p6, #4
        addp p7, #LINE_RECORD_SIZE
        cmpp p7, #ground_lines + SCREEN_HEIGHT * LINE_RECORD_SIZE
        jne  @ground
@done:  ret

; ---- The hour ----

; A mood is what the hour does to colors, as red, green and blue: the top of the sky and the
; horizon, 0-255, and how much of the land's own colors one sees, 0-256. Then how bright stars are.
MOOD_PARTS = 10
moods:
mood_day:     .word  40, 112, 216,  176, 224, 248,  256, 256, 256,  0
mood_evening: .word  64,  40, 128,  255, 152,  88,  256, 184, 176,  40
mood_night:   .word   8,   8,  40,   56,  48, 120,  112, 112, 176,  256
mood_storm:   .word  40,   8,  32,  200,  40,  56,  224, 120, 136,  120

        .var mood, MOOD_PARTS * 2     ; now
        .var mood_goal, 2             ; the place in `moods` of the one it turns into
        .var sky_row, 2               ; the next row to paint

SKY_STEP = 16                         ; rows to paint in each frame

; Everything about the scenery that takes time but need not wait for the end of a picture.
move_scenery:
        ; Every second frame, each part of the mood goes 1 toward its goal.
        ldw  r0, [FRAME]
        test r0, #1
        jne  @kept
        movp p6, #mood
        ldw  r0, [mood_goal]
        ext  p5, r0
        addp p5, #moods
        mov  r8, #MOOD_PARTS
@part:  ldw  r0, [p6]
        ldw  r1, [p5]
        cmp  r0, r1
        jeq  @same
        jltu @up
        sub  r0, #2
@up:    add  r0, #1
        stw  [p6], r0
@same:  addp p5, #2
        addp p6, #2
        sub  r8, #1
        jne  @part
@kept:  call paint_sky
        call move_stars
        movp p7, #land_colors
        movp p6, #PALETTES + LAND_PALETTE * PALETTE_SIZE
        mov  r8, #count(land_colors)
        call tint
        movp p7, #ground_colors
        movp p6, #PALETTES + GROUND_PALETTE * PALETTE_SIZE
        mov  r8, #count(ground_colors)

; Load colors as they look at this hour. In: p7 = the colors, p6 = where they go, r8 = how many.
tint:   ldw  r0, [p7]
        mov  r9, #0
        test r0, r0
        jeq  @store                   ; clear
        ; Blue first, so that red ends up lowest.
        movp p5, #mood + 8 * 2
        mov  r7, #10
@channel:
        mov  r1, r0
        shr  r1, r7
        and  r1, #31
        ldw  r2, [p5]
        mul  p1, r1, r2
        shr  r2, #8
        shl  r9, #5
        or   r9, r2
        subp p5, #2
        sub  r7, #5
        jges @channel
        or   r9, #COLOR_SOLID
@store: stw  [p6], r9
        addp p6, #2
        addp p7, #2
        sub  r8, #1
        jne  tint
        ret

; Paint a few more rows of the sky. Two columns that alternate give the shades between two colors.
paint_sky:
        ldw  r8, [sky_row]
        mov  r9, #SKY_STEP
@row:   mov  r0, r8
        shl  r0, #2
        ext  p7, r0
        addp p7, #SKY
        ; How far down the sky this is, 0-256.
        mov  r7, r8
        mov  r0, #356
        mul  p0, r7, r0
        shr  r0, #8
        cmp  r1, #0
        jeq  @above
        mov  r0, #256
@above: mov  r7, r0
        mov  r10, #0                  ; one color
        mov  r11, #0                  ; and the other
        movp p6, #mood + 2 * 2
        mov  r6, #3
@channel:
        ldw  r0, [p6]
        ldw  r1, [p6 + 6]
        sub  r1, r0
        mulq r1, r1, r7
        add  r0, r1
        ; To 5 bits, once rounded down and once up.
        shl  r10, #5
        shl  r11, #5
        mov  r1, r0
        shr  r1, #3
        or   r10, r1
        add  r0, #4
        cmp  r0, #255
        jleu @fits
        mov  r0, #255
@fits:  shr  r0, #3
        or   r11, r0
        subp p6, #2
        sub  r6, #1
        jne  @channel
        or   r10, #COLOR_SOLID
        or   r11, #COLOR_SOLID
        ; Trade places on every second row.
        test r8, #1
        jeq  @even
        stw  [p7], r11
        stw  [p7 + 2], r10
        jmp  @next
@even:  stp  [p7], p5
@next:  add  r8, #1
        and  r8, #SKY_HEIGHT - 1
        sub  r9, #1
        jne  @row
        stw  [sky_row], r8
        ret

; ---- Stars ----

        .var star_places, STARS * 4   ; across, in 16.16 fixed point

place_stars:
        movp p7, #table
        movp p6, #star_places
        movp p5, #VIDEO + bits_art - ship_art + 3 * 100
        mov  r8, #STARS
@star:  ldw  r1, [RANDOM]
        mov  r2, #SCREEN_WIDTH + 10
        mul  p0, r1, r2
        stp  [p6], p0
        ldw  r1, [RANDOM]
        mov  r2, #150
        mul  p0, r1, r2
        stw  [p7 + SPRITE_Y], r1
        stp  [p7 + SPRITE_IMAGE], p5
        mov  r0, #10
        stw  [p7 + SPRITE_WIDTH], r0
        stw  [p7 + SPRITE_HEIGHT], r0
        ; Between a fifth and a half of the picture's size.
        ldw  r0, [RANDOM]
        and  r0, #63
        add  r0, #56
        stw  [p7 + SPRITE_SCALE_X], r0
        stw  [p7 + SPRITE_SCALE_Y], r0
        addp p6, #4
        addp p7, #SPRITE_SIZE
        sub  r8, #1
        jne  @star
        ret

; Stars drift, twinkle, and are only there when it is dark.
move_stars:
        movp p7, #table
        movp p6, #star_places
        mov  r8, #STARS
        ldw  r9, [mood + 9 * 2]
        mov  r10, #0
        test r9, r9
        jeq  @star
        mov  r10, #MODE_INDEXED | MODE_TRANSFORM | BLEND_ADD | SPRITE_LAYER0
@star:  ldp  p0, [p6]
        subp p0, #3000
        jges @here
        movp p0, #(SCREEN_WIDTH + 10) * 65536
@here:  stp  [p6], p0
        sub  r1, #10
        stw  [p7 + SPRITE_X], r1
        ; Each star has its own time to dim.
        ldw  r0, [FRAME]
        mov  r1, r8
        shl  r1, #5
        add  r0, r1
        and  r0, #255
        add  r0, #160
        cmp  r0, #256
        jleu @bright
        mov  r0, #256
@bright:
        mulq r0, r0, r9
        stw  [p7 + SPRITE_ALPHA], r0
        stw  [p7 + SPRITE_MODE], r10
        addp p6, #4
        addp p7, #SPRITE_SIZE
        sub  r8, #1
        jne  @star
        ret
