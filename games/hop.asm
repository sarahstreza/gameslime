; A slime hops back and forth. Shows tiles, sprites and simple physics.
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
REST_FRAMES = 14
JUMP_SPEED  = -$0340                  ; 1/256 pixels per frame, downward
GRAVITY     = $0028

        .var slime_x, 1
        .var direction, 1             ; 1 or -1
        .var height, 2                ; top of the slime in 1/256 pixels
        .var speed, 2                 ; downward, in 1/256 pixels per frame
        .var rest, 1                  ; frames left on the ground, 0 in the air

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

        movw w0, #GROUND_Y * 256
        stw  [height], w0
        mov  r0, #1
        st   [direction], r0
        mov  r0, #REST_FRAMES
        st   [rest], r0
        mov  r0, #20
        st   [slime_x], r0

@frame: vsync
        call move_slime
        call draw_slime
        jmp  @frame

move_slime:
        ld   r0, [rest]
        test r0, r0
        jeq  @in_air
        sub  r0, #1
        st   [rest], r0
        jne  @done
        movw w0, #JUMP_SPEED
        stw  [speed], w0
        ret

@in_air:
        ldw  w0, [speed]
        addw w0, #GRAVITY
        stw  [speed], w0
        ldw  w1, [height]
        addw w1, w0
        stw  [height], w1
        cmpw w1, #GROUND_Y * 256
        jlts @sideways
        movw w1, #GROUND_Y * 256      ; landed
        stw  [height], w1
        mov  r0, #REST_FRAMES
        st   [rest], r0

@sideways:
        ld   r0, [slime_x]
        ld   r1, [direction]
        add  r0, r1
        st   [slime_x], r0
        jeq  @turn
        cmp  r0, #RIGHT_EDGE
        jne  @done
@turn:  neg  r1
        st   [direction], r1
@done:  ret

draw_slime:
        ld   r0, [slime_x]
        st   [SPRITE0_X], r0
        ld   r0, [height + 1]
        st   [SPRITE0_Y], r0
        ld   r1, [rest]               ; the second image is squashed
        movw w1, #SLIME_IMAGE
        test r1, r1
        jeq  @image
        addw w1, #16 * 16
@image: stw  [SPRITE0_IMAGE], w1
        mov  r0, #SPRITE_ON | SPRITE_16X16
        ld   r1, [direction]
        cmp  r1, #1
        jeq  @facing
        or   r0, #SPRITE_FLIP_X
@facing:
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
