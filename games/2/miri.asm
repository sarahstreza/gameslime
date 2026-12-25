; Miri the Slime Girl: a platformer. She runs, melts into a ball, and skates on rails.
;
; So far this is a room for testing how she moves. games/2/miri/DESIGN.md has the plan. This file has
; the main loop, and the rest is in miri/:
;
;   world.asm    blocks: the stage in memory, what is solid where, the camera, and the tiles it needs
;   rails.asm    rails: laying them, catching one and riding it
;   hero.asm     how Miri moves in all of her forms
;   tricks.asm   tricks, the chain, points and health
;   puppet.asm   how she looks: poses, hair, and the trail behind her
;   bits.asm     drops of slime and other small things that fly
;   signs.asm    letters, bars and numbers
;   sounds.asm   sound effects
;   room.asm     the test room, as text
;   art.asm      written by scripts/draw-miri.mjs
;
; Places are floating-point numbers in pixels, from the top left of the stage. Speeds are in pixels per
; frame. Miri's place is the middle of her soles.
        .console 2
        .title "Miri the Slime Girl"
        .id    "miri"
        .reset start

; What the sprites are for. Later ones are in front.
RAIL_SPRITES  = 0
RAILS_SHOWN   = 80
TRAIL_SPRITES = RAIL_SPRITES + RAILS_SHOWN
TRAILS        = 3
HAIR_SPRITES  = TRAIL_SPRITES + TRAILS
STRANDS       = 5                     ; each has a dark edge, and then itself
HERO_SPRITE   = HAIR_SPRITES + 2 * STRANDS
BIT_SPRITES   = HERO_SPRITE + 1
BITS          = 64
BAR_SPRITES   = BIT_SPRITES + BITS
BARS          = 6
SPRITES_USED  = BAR_SPRITES + BARS

        .var table, SPRITES_USED * SPRITE_SIZE ; what goes to the sprites next
        .var ticks, 2                 ; frames that were played
        .var paused, 2
        .var held, 2                  ; the pad
        .var pressed, 2

; ---- Macros. The first two change r0, and the last p0.

        ; Count a timer down to 0.
        .macro count_down timer
        ldw  r0, [\timer]
        test r0, r0
        jeq  @zero
        sub  r0, #1
        stw  [\timer], r0
@zero:
        .endm

        .macro set variable, value
        mov  r0, #\value
        stw  [\variable], r0
        .endm

        .macro setf variable, value
        movf p0, #\value
        stp  [\variable], p0
        .endm

; ---- The rest of the game

        .include "miri/art.asm"
        .include "miri/sounds.asm"
        .include "miri/world.asm"
        .include "miri/rails.asm"
        .include "miri/hero.asm"
        .include "miri/tricks.asm"
        .include "miri/puppet.asm"
        .include "miri/bits.asm"
        .include "miri/signs.asm"
        .include "miri/room.asm"

start:  call load_art
        call set_sound
        call load_room
        call begin
@frame: vsync
        ; The picture is done, so change what it shows. Everything here ends before the next one starts.
        copy_bytes table, SPRITES, SPRITES_USED * SPRITE_SIZE
        call scroll
        ; Now there is time to get the next one ready.
        call play_sounds
        ldw  r0, [PORT1_HELD]
        stw  [held], r0
        ldw  r0, [PORT1_PRESSED]
        stw  [pressed], r0
        test r0, #PAD_START
        jeq  @go_on
        ldw  r1, [paused]
        xor  r1, #1
        stw  [paused], r1
        call show_pause
@go_on: ldw  r0, [paused]
        test r0, r0
        jne  @frame
        ldw  r0, [pressed]
        test r0, #PAD_SELECT
        jeq  @play
        call load_room
        call begin
@play:  ldw  r0, [ticks]
        add  r0, #1
        stw  [ticks], r0
        call run_hero
        call count_chain
        call move_camera
        call draw_stage
        call draw_rails
        call draw_hero
        call run_bits
        call draw_signs
        jmp  @frame

; ---- Art

; Video RAM.
HERO_IMAGES   = VIDEO
BALL_IMAGES   = HERO_IMAGES + POSES * 56 * 56
STRAND_IMAGES = BALL_IMAGES + BALLS * 22 * 20
BIT_IMAGES    = STRAND_IMAGES + 10 * 16 * 16
RAIL_IMAGE    = BIT_IMAGES + BIT_KINDS * 8 * 8
BACK_IMAGE    = VIDEO + $80000
BLOCK_TILES   = BACK_IMAGE + 128 * 128
BLOCK_MAP     = VIDEO + $90000        ; 64 by 64 tiles
TEXT_TILES    = BLOCK_MAP + 64 * 64 * 4
TEXT          = TEXT_TILES + $4000    ; and as many

; Palettes. The plain ones have a single color, for bars and flashes.
MIRI_PALETTE  = 0
BLOCK_PALETTE = 1
BACK_PALETTE  = 2
WHITE_PALETTE = 3
TEAL_PALETTE  = 4
DARK_PALETTE  = 5
PINK_PALETTE  = 6
TEXT_PALETTE  = 7                     ; and the next one
GOLD_PALETTE  = 8

load_art:
        copy_asset hero_art, HERO_IMAGES
        copy_asset ball_art, BALL_IMAGES
        copy_asset strand_art, STRAND_IMAGES
        copy_asset bits_art, BIT_IMAGES
        copy_asset rail_art, RAIL_IMAGE
        copy_asset back_art, BACK_IMAGE
        copy_asset blocks_art, BLOCK_TILES
        copy_asset digits, TEXT_TILES + '0' * 64
        copy_asset letters, TEXT_TILES + 'A' * 64
        copy_asset exclamation, TEXT_TILES + '!' * 64
        copy_asset miri_colors, PALETTES + MIRI_PALETTE * PALETTE_SIZE
        copy_asset blocks_colors, PALETTES + BLOCK_PALETTE * PALETTE_SIZE
        copy_asset back_colors, PALETTES + BACK_PALETTE * PALETTE_SIZE
        fill_words rgb(255, 255, 255), PALETTES + WHITE_PALETTE * PALETTE_SIZE, 256
        fill_words rgb(80, 240, 200), PALETTES + TEAL_PALETTE * PALETTE_SIZE, 256
        fill_words rgb(24, 16, 64), PALETTES + DARK_PALETTE * PALETTE_SIZE, 256
        fill_words rgb(248, 96, 208), PALETTES + PINK_PALETTE * PALETTE_SIZE, 256
        ; The letters use colors 15 and 16, for themselves and their shadow.
        copy_bytes text_colors, PALETTES + TEXT_PALETTE * PALETTE_SIZE + 30, 4
        copy_bytes text_colors + 4, PALETTES + GOLD_PALETTE * PALETTE_SIZE + 30, 4

        ; The wall far behind.
        movp p0, #BACK_IMAGE
        stp  [LAYER0_IMAGE], p0
        mov  r0, #128
        stw  [LAYER0_WIDTH], r0
        stw  [LAYER0_HEIGHT], r0
        mov  r0, #BACK_PALETTE << 8
        stw  [LAYER0_PALETTE], r0
        mov  r0, #MODE_INDEXED | MODE_WRAP
        stw  [LAYER0_MODE], r0
        ; Blocks.
        movp p0, #BLOCK_TILES
        stp  [LAYER1_IMAGE], p0
        movp p0, #BLOCK_MAP
        stp  [LAYER1_MAP], p0
        mov  r0, #64
        stw  [LAYER1_WIDTH], r0
        stw  [LAYER1_HEIGHT], r0
        stw  [LAYER3_WIDTH], r0
        stw  [LAYER3_HEIGHT], r0
        mov  r0, #BLOCK_PALETTE << 8
        stw  [LAYER1_PALETTE], r0
        mov  r0, #MODE_TILES | MODE_WRAP
        stw  [LAYER1_MODE], r0
        ; Text.
        movp p0, #TEXT_TILES
        stp  [LAYER3_IMAGE], p0
        movp p0, #TEXT
        stp  [LAYER3_MAP], p0
        mov  r0, #MODE_TILES
        stw  [LAYER3_MODE], r0
        ret
text_colors:
        .word rgb(255, 255, 255), rgb(24, 12, 64)
        .word rgb(255, 224, 96), rgb(72, 16, 80)

; ---- Numbers

; Move a number toward another, and stop there.
; In: p0 = the number, p1 = where to, p2 = how far, all floating point. Out: p0.
approach:
        cmpf p0, p1
        jgts @down
        addf p0, p2
        cmpf p0, p1
        jgts @there
        ret
@down:  subf p0, p2
        cmpf p0, p1
        jlts @there
        ret
@there: movp p0, p1
        ret
