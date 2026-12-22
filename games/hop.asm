; A slime that walks and jumps. Shows tiles, sprites, the pad, sound and simple physics.
        .title "Hop"
        .id    "hop"
        .reset start

MAP         = $0800                   ; video RAM: the tile map
SLIME_IMAGE = $1000                   ; video RAM: two 16x16 images

GRASS       = 5                       ; tiles, counting from 1; tile 0 stays empty
DIRT        = 6

GROUND_ROW  = 12                      ; in tiles
GROUND_Y    = GROUND_ROW * 8 - 16     ; the slime's top when it stands
RIGHT_EDGE  = 128 - 16
SQUASH_FRAMES = 6
JUMP_SPEED  = -$0340                  ; 1/256 pixels per frame, downward
GRAVITY     = $0028

        .var slime_x, 1
        .var flip, 1                  ; SPRITE_FLIP_X when it faces left, or 0
        .var height, 2                ; top of the slime in 1/256 pixels
        .var speed, 2                 ; downward, in 1/256 pixels per frame
        .var in_air, 1                ; 1 while it jumps
        .var squash, 1                ; frames left to look squashed after landing

start:  copy_tiles tiles, to=tile(1)
        copy_sprites slime, to=video(SLIME_IMAGE)
        fill_words GRASS, 32, to=video(MAP + GROUND_ROW * 64)
        fill_words DIRT, 96, to=video(MAP + GROUND_ROW * 64 + 64)
        copy_map hello_map, to=video(MAP), col=5, row=3
        movw w0, #MAP
        stw  [LAYER0_ADDRESS], w0
        mov  r0, #MODE_TILES
        st   [LAYER0_MODE], r0
        movw w0, #$2010               ; the sky: red $10, green $20
        stw  [PALETTE], w0
        mov  r0, #$38                 ; blue
        st   [PALETTE + 2], r0

        ; The jump sound: a pulse that fades over 24 frames.
        mov  r0, #WAVE_PULSE
        st   [SYNTH0_WAVE], r0
        mov  r0, #64
        st   [SYNTH0_PULSE], r0
        mov  r0, #24
        st   [SYNTH0_DECAY], r0
        mov  r0, #160
        st   [SYNTH0_LEFT], r0
        st   [SYNTH0_RIGHT], r0

        movw w0, #GROUND_Y * 256
        stw  [height], w0
        mov  r0, #56
        st   [slime_x], r0

@frame: vsync
        call move_slime
        call draw_slime
        jmp  @frame

; Left and Right walk, even in the air. A jumps from the ground.
move_slime:
        ld   r0, [PORT1_HELD]
        ld   r1, [slime_x]
        test r0, #PAD_RIGHT
        jeq  @left
        mov  r2, #0
        st   [flip], r2
        cmp  r1, #RIGHT_EDGE
        jeq  @left
        add  r1, #1
@left:  test r0, #PAD_LEFT
        jeq  @walked
        mov  r2, #SPRITE_FLIP_X
        st   [flip], r2
        cmp  r1, #0
        jeq  @walked
        sub  r1, #1
@walked:
        st   [slime_x], r1

        ld   r0, [squash]
        test r0, r0
        jeq  @not_squashed
        sub  r0, #1
        st   [squash], r0
@not_squashed:
        ld   r0, [in_air]
        test r0, r0
        jne  @fall
        ld   r0, [PORT1_PRESSED]
        test r0, #PAD_A
        jeq  @done
        mov  r0, #1
        st   [in_air], r0
        movw w0, #NOTE_C4
        stw  [SYNTH0_PITCH], w0
        movw w0, #JUMP_SPEED
        stw  [speed], w0
        mov  r0, #1
        st   [SYNTH0_GATE], r0        ; the jump sound; @fall slides its pitch up

@fall:  ldw  w0, [speed]
        addw w0, #GRAVITY
        stw  [speed], w0
        ldw  w1, [SYNTH0_PITCH]
        addw w1, #$0080               ; half a semitone per frame
        cmpw w1, #NOTE_C6
        jgeu @pitch_done              ; high enough, so let it fade
        stw  [SYNTH0_PITCH], w1
@pitch_done:
        ldw  w1, [height]
        addw w1, w0
        cmpw w1, #GROUND_Y * 256
        jlts @store_height
        movw w1, #GROUND_Y * 256      ; landed
        mov  r0, #0
        st   [in_air], r0
        mov  r0, #SQUASH_FRAMES
        st   [squash], r0
@store_height:
        stw  [height], w1
@done:  ret

draw_slime:
        ld   r0, [slime_x]
        st   [SPRITE0_X], r0
        ld   r0, [height + 1]         ; whole pixels
        st   [SPRITE0_Y], r0
        movw w1, #SLIME_IMAGE
        ld   r0, [squash]
        test r0, r0
        jeq  @image
        addw w1, #16 * 16             ; the second image is squashed
@image: stw  [SPRITE0_IMAGE], w1
        ld   r0, [flip]
        or   r0, #SPRITE_ON | SPRITE_16X16
        st   [SPRITE0_ATTR], r0
        ret

; Tiles 1 to 4 are the letters H, E, L and O. Then GRASS, DIRT and two empty ones.
        .asset tiles, tiles
        .art ".=0 w=194 g=76 G=34 d=94 D=58"
        "ww..ww..wwwwww..ww.......wwww..."
        "ww..ww..ww......ww......ww..ww.."
        "ww..ww..ww......ww......ww..ww.."
        "wwwwww..wwwww...ww......ww..ww.."
        "ww..ww..ww......ww......ww..ww.."
        "ww..ww..ww......ww......ww..ww.."
        "ww..ww..wwwwww..wwwwww...wwww..."
        "................................"
        .art "g=76 G=34 d=94 D=58 .=0"
        "gggGggggdddddDdd................"
        "GgggggGgdDdddddd................"
        "gGgGgggGdddddddd................"
        "GGgGGgGGddddddDd................"
        "dGGdGGdGdddDdddd................"
        "dddddddddddddddd................"
        "ddDdddddddDddddd................"
        "ddddddDddddddddD................"
        .endasset

        .asset hello_map, tilemap, width=5, height=1
        .word 1, 2, 3, 3, 4
        .endasset

        .asset slime, sprites, size=16
        .art ".=0 g=77 l=157 d=28 k=16"
        "................"
        "................"
        "................"
        ".....gggggg....."
        "...gggggggggg..."
        "..ggllgggggggg.."
        "..gllggggggggg.."
        ".ggllggggkggkgg."
        ".ggggggggkggkgg."
        ".ggggggggkggkgg."
        "gggggggggggggggg"
        "ggggggggggkkgggg"
        "gggggggggggggggg"
        "gggggggggggggggg"
        "dggggggggggggggd"
        ".dddddddddddddd."
        "................"
        "................"
        "................"
        "................"
        "................"
        "................"
        "................"
        ".....gggggg....."
        "..gggggggggggg.."
        ".ggllggggkggkgg."
        "ggllgggggkggkggg"
        "gggggggggggggggg"
        "gggggggggggkkggg"
        "gggggggggggggggg"
        "dggggggggggggggd"
        ".dddddddddddddd."
        .endasset
