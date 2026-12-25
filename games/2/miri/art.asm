; The art of miri.asm. `node scripts/draw-miri.mjs` writes this file; do not edit it.

        .asset miri_colors, palette
        .word 0
        .word rgb(16, 8, 56), rgb(240, 248, 240), rgb(88, 224, 184), rgb(40, 160, 160), rgb(24, 168, 176), rgb(88, 224, 216)
        .word rgb(24, 104, 160), rgb(120, 64, 216), rgb(40, 32, 88), rgb(240, 88, 200), rgb(248, 208, 72), rgb(80, 32, 168)
        .word rgb(192, 152, 48), rgb(240, 144, 216), rgb(48, 104, 120), rgb(240, 216, 104), rgb(88, 32, 168), rgb(144, 144, 160)
        .word rgb(200, 72, 184), rgb(40, 144, 176), rgb(144, 216, 216), rgb(128, 184, 128), rgb(160, 56, 152), rgb(40, 48, 96)
        .word rgb(224, 208, 208), rgb(136, 88, 152), rgb(96, 144, 192), rgb(64, 88, 176), rgb(80, 184, 160), rgb(200, 160, 184)
        .word rgb(168, 112, 184), rgb(64, 152, 144), rgb(64, 64, 120), rgb(176, 120, 56), rgb(136, 184, 192), rgb(96, 64, 176)
        .word rgb(176, 144, 192), rgb(232, 176, 80), rgb(32, 168, 176), rgb(136, 48, 184), rgb(216, 192, 128), rgb(200, 192, 200)
        .word rgb(240, 232, 168), rgb(56, 128, 184), rgb(72, 168, 184), rgb(184, 80, 168), rgb(32, 104, 160), rgb(200, 200, 96)
        .word rgb(88, 224, 208), rgb(56, 40, 120), rgb(88, 96, 120), rgb(232, 176, 224), rgb(64, 192, 192), rgb(192, 240, 232)
        .word rgb(48, 72, 104), rgb(104, 40, 144), rgb(120, 128, 184), rgb(232, 216, 224), rgb(216, 112, 200), rgb(96, 80, 200)
        .word rgb(72, 48, 152), rgb(80, 112, 192), rgb(56, 128, 136), rgb(104, 112, 144)
        .endasset
        .asset hero_art, sprites, width=56, height=56, file="art/hero.png", palette=miri_colors
        .asset ball_art, sprites, width=22, height=20, file="art/ball.png", palette=miri_colors
        .asset strand_art, sprites, width=16, height=16, file="art/strand.png", palette=miri_colors
        .asset bits_art, sprites, width=8, height=8, file="art/bits.png", palette=miri_colors
        .asset rail_art, sprites, width=16, height=6, file="art/rail.png", palette=miri_colors

        .asset blocks_colors, palette
        .word 0
        .word rgb(48, 40, 104), rgb(240, 248, 240), rgb(208, 152, 80), rgb(56, 200, 176), rgb(240, 88, 200), rgb(104, 64, 200)
        .word rgb(248, 232, 136), rgb(136, 88, 40), rgb(176, 168, 208), rgb(192, 80, 120), rgb(40, 112, 120), rgb(8, 8, 40)
        .word rgb(136, 40, 88), rgb(176, 248, 200), rgb(232, 136, 160), rgb(112, 224, 160), rgb(136, 128, 176), rgb(208, 200, 232)
        .word rgb(48, 176, 128), rgb(80, 64, 136), rgb(240, 240, 184), rgb(176, 120, 56), rgb(32, 80, 96), rgb(80, 200, 144)
        .word rgb(208, 104, 144), rgb(24, 32, 64), rgb(168, 56, 104), rgb(56, 224, 192), rgb(48, 168, 160), rgb(64, 56, 104)
        .word rgb(224, 224, 240), rgb(152, 144, 192), rgb(192, 184, 216), rgb(240, 248, 216), rgb(152, 104, 48), rgb(248, 240, 160)
        .word rgb(32, 160, 120), rgb(96, 216, 152), rgb(64, 184, 136), rgb(64, 56, 120), rgb(40, 32, 88), rgb(24, 16, 56)
        .word rgb(88, 72, 144), rgb(192, 96, 136), rgb(160, 72, 112), rgb(160, 160, 200), rgb(240, 248, 224), rgb(240, 240, 200)
        .word rgb(176, 80, 120), rgb(192, 192, 224), rgb(224, 128, 160), rgb(184, 128, 64), rgb(184, 176, 208), rgb(48, 184, 176)
        .word rgb(24, 40, 72), rgb(48, 160, 152), rgb(248, 232, 144), rgb(24, 16, 64), rgb(240, 248, 232), rgb(32, 24, 88)
        .word rgb(48, 40, 96), rgb(16, 24, 64), rgb(208, 200, 224), rgb(40, 32, 96), rgb(248, 240, 152), rgb(16, 8, 56)
        .word rgb(72, 56, 128), rgb(72, 64, 136), rgb(232, 128, 160), rgb(184, 120, 64), rgb(248, 232, 152)
        .endasset
        .asset blocks_art, tiles, file="art/blocks.png", palette=blocks_colors

        .asset back_colors, palette
        .word 0
        .word rgb(32, 16, 88), rgb(56, 40, 144), rgb(8, 8, 48), rgb(56, 32, 112), rgb(88, 32, 136)
        .endasset
        .asset back_art, indexed, file="art/back.png", palette=back_colors

; The number of each pose's first image.
POSE_IDLE    = 0
POSE_SIT     = 2
POSE_RUN     = 6
POSE_RISE    = 14
POSE_FALL    = 15
POSE_ROCK    = 16
POSE_HANDS   = 20
POSE_GLIDE   = 24
POSE_PUSH    = 26
POSE_BRAKE   = 30
POSE_LEAP    = 31
POSE_GRIND   = 32
POSE_TUCK    = 33
POSE_GRAB    = 34
POSE_SPIN    = 35
POSE_SPLAT   = 36
POSE_HURT    = 37
POSES        = 38
BALLS        = 4
BIT_KINDS    = 7

; Where her hair hangs from in each pose: x and y from the middle of the image.
hair_roots:
        .word -8, -3,  -8, -3,  -9, 8,  -8, 7,  -8, 7,  -8, 7,  -7, -2,  -7, -3
        .word -7, -3,  -7, -3,  -7, -2,  -7, -3,  -7, -3,  -7, -3,  -8, -3,  -8, -4
        .word -7, -6,  -8, -6,  -9, -5,  -8, -6,  -8, -4,  -8, -5,  -8, -1,  -8, -2
        .word -6, -4,  -5, -4,  -5, -4,  -5, -4,  -5, -4,  -5, -4,  -10, -4,  -7, -3
        .word -7, -5,  -3, -2,  -4, -3,  -8, -8,  -1, 13,  -11, -2
