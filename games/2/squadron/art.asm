; The art of squadron.asm. `node scripts/draw-squadron.mjs` writes this file; do not edit it.

        .asset actor_colors, palette
        .word 0
        .word rgb(24, 16, 48), rgb(248, 248, 240), rgb(248, 248, 248), rgb(216, 160, 48), rgb(48, 144, 200), rgb(216, 24, 112)
        .word rgb(240, 136, 176), rgb(48, 152, 72), rgb(168, 232, 120), rgb(144, 72, 32), rgb(136, 208, 240), rgb(104, 96, 128)
        .word rgb(144, 160, 112), rgb(240, 192, 128), rgb(144, 128, 200), rgb(224, 96, 80), rgb(208, 200, 200), rgb(88, 208, 88)
        .word rgb(64, 88, 72), rgb(232, 80, 144), rgb(112, 208, 160), rgb(112, 32, 48), rgb(184, 128, 144), rgb(216, 112, 24)
        .word rgb(48, 144, 144), rgb(192, 40, 32), rgb(152, 112, 80), rgb(224, 248, 176), rgb(24, 104, 168), rgb(96, 120, 168)
        .word rgb(152, 40, 104), rgb(240, 152, 96), rgb(80, 176, 232), rgb(192, 224, 240), rgb(176, 200, 120), rgb(80, 176, 120)
        .word rgb(144, 168, 208), rgb(64, 56, 88), rgb(112, 80, 72), rgb(80, 120, 80), rgb(248, 176, 208), rgb(224, 72, 32)
        .word rgb(248, 224, 136), rgb(240, 184, 72), rgb(240, 112, 56), rgb(248, 208, 224), rgb(240, 200, 168), rgb(168, 56, 56)
        .word rgb(200, 136, 56), rgb(200, 184, 224), rgb(120, 232, 80), rgb(72, 48, 56), rgb(184, 224, 160), rgb(128, 120, 136)
        .word rgb(144, 176, 144), rgb(128, 200, 104), rgb(200, 160, 120), rgb(176, 104, 40), rgb(168, 216, 216), rgb(152, 144, 176)
        .word rgb(176, 96, 72), rgb(248, 232, 216), rgb(80, 168, 80), rgb(72, 8, 56), rgb(168, 136, 96), rgb(112, 48, 24)
        .word rgb(8, 72, 48), rgb(184, 192, 176), rgb(232, 104, 160), rgb(136, 112, 184), rgb(208, 192, 144), rgb(160, 40, 16)
        .word rgb(88, 144, 88), rgb(240, 216, 176), rgb(112, 48, 56), rgb(216, 248, 144), rgb(184, 72, 16), rgb(144, 224, 112)
        .word rgb(48, 104, 64), rgb(224, 176, 96), rgb(200, 72, 136), rgb(208, 136, 32), rgb(200, 96, 48), rgb(248, 208, 96)
        .word rgb(216, 128, 88), rgb(128, 152, 192), rgb(104, 184, 96), rgb(152, 208, 136), rgb(240, 168, 120), rgb(208, 200, 224)
        .word rgb(240, 104, 40), rgb(104, 184, 128), rgb(240, 232, 248), rgb(104, 104, 88), rgb(168, 160, 192), rgb(56, 176, 72)
        .word rgb(80, 72, 112), rgb(80, 56, 64), rgb(136, 24, 32), rgb(64, 160, 224), rgb(208, 232, 184), rgb(216, 160, 88)
        .word rgb(144, 128, 104), rgb(208, 176, 184), rgb(224, 112, 56), rgb(160, 184, 216), rgb(80, 96, 80), rgb(168, 48, 112)
        .word rgb(224, 48, 120), rgb(152, 80, 64), rgb(192, 112, 80), rgb(160, 64, 40), rgb(120, 112, 144), rgb(240, 144, 80)
        .word rgb(248, 216, 152), rgb(168, 160, 208), rgb(32, 120, 184), rgb(112, 136, 176), rgb(208, 80, 72), rgb(120, 216, 96)
        .word rgb(152, 144, 144), rgb(232, 136, 40), rgb(248, 208, 144), rgb(176, 160, 96), rgb(200, 184, 112), rgb(144, 136, 168)
        .word rgb(40, 48, 56), rgb(120, 160, 144), rgb(56, 144, 176), rgb(240, 168, 104), rgb(200, 72, 56), rgb(152, 184, 112)
        .word rgb(184, 232, 208), rgb(176, 224, 128), rgb(40, 32, 56), rgb(200, 232, 168), rgb(144, 40, 56), rgb(160, 144, 120)
        .word rgb(232, 176, 56), rgb(80, 32, 48), rgb(208, 144, 64), rgb(176, 200, 232), rgb(248, 152, 192), rgb(96, 40, 48)
        .word rgb(192, 232, 136), rgb(160, 88, 32), rgb(248, 224, 200), rgb(32, 136, 64), rgb(120, 120, 96), rgb(72, 192, 72)
        .word rgb(128, 120, 152), rgb(136, 96, 80), rgb(64, 24, 48), rgb(200, 192, 208), rgb(208, 232, 248), rgb(80, 72, 96)
        .word rgb(200, 176, 128), rgb(232, 128, 96), rgb(88, 40, 16), rgb(200, 152, 104), rgb(248, 232, 168), rgb(184, 176, 200)
        .word rgb(192, 120, 24), rgb(208, 88, 144), rgb(56, 64, 64), rgb(136, 200, 120), rgb(224, 120, 24), rgb(152, 208, 120)
        .word rgb(200, 144, 80), rgb(232, 128, 64), rgb(72, 168, 80), rgb(120, 64, 24), rgb(184, 72, 64), rgb(240, 248, 216)
        .word rgb(200, 104, 64), rgb(176, 72, 40), rgb(120, 192, 240), rgb(216, 96, 48), rgb(232, 248, 200), rgb(136, 64, 56)
        .word rgb(192, 120, 40), rgb(240, 184, 112), rgb(240, 176, 136), rgb(112, 160, 96), rgb(168, 216, 240), rgb(168, 216, 144)
        .word rgb(224, 112, 80), rgb(224, 216, 232), rgb(96, 176, 88), rgb(248, 232, 184), rgb(240, 208, 184)
        .endasset
        .asset ship_art, sprites, width=56, height=34, file="art/ship.png", palette=actor_colors
        .asset flame_art, sprites, width=28, height=14, file="art/flame.png", palette=actor_colors
        .asset glob_art, sprites, width=18, height=10, file="art/glob.png", palette=actor_colors
        .asset pretzel_art, sprites, width=36, height=36, file="art/pretzel.png", palette=actor_colors
        .asset cracker_art, sprites, width=36, height=36, file="art/cracker.png", palette=actor_colors
        .asset chip_art, sprites, width=40, height=28, file="art/chip.png", palette=actor_colors
        .asset shaker_art, sprites, width=44, height=64, file="art/shaker.png", palette=actor_colors
        .asset crystal_art, sprites, width=36, height=36, file="art/crystal.png", palette=actor_colors
        .asset mill_art, sprites, width=96, height=128, file="art/mill.png", palette=actor_colors
        .asset crank_art, sprites, width=112, height=24, file="art/crank.png", palette=actor_colors
        .asset grain_art, sprites, width=12, height=12, file="art/grain.png", palette=actor_colors
        .asset bits_art, sprites, width=10, height=10, file="art/bits.png", palette=actor_colors
        .asset prize_art, sprites, width=24, height=24, file="art/prize.png", palette=actor_colors
        .asset signs_art, sprites, width=12, height=12, file="art/signs.png", palette=actor_colors
        .asset logo_art, sprites, width=240, height=100, file="art/logo.png", palette=actor_colors

        .asset land_colors, palette
        .word 0
        .word rgb(248, 248, 248), rgb(152, 152, 200), rgb(192, 200, 232), rgb(176, 176, 216), rgb(224, 224, 240), rgb(160, 160, 216)
        .word rgb(184, 184, 224), rgb(208, 208, 240), rgb(240, 240, 248), rgb(192, 192, 224), rgb(208, 208, 232), rgb(160, 152, 200)
        .word rgb(216, 216, 232), rgb(168, 168, 208), rgb(184, 184, 216), rgb(168, 168, 216), rgb(176, 176, 224), rgb(200, 208, 240)
        .word rgb(184, 192, 232), rgb(216, 216, 240), rgb(200, 200, 224), rgb(192, 184, 224), rgb(176, 168, 216), rgb(160, 160, 208)
        .word rgb(232, 232, 240), rgb(232, 224, 240), rgb(168, 160, 208), rgb(160, 152, 208), rgb(192, 192, 232), rgb(200, 200, 240)
        .endasset
        .asset land, indexed, file="art/land.png", palette=land_colors

        .asset ground_colors, palette
        .word 0
        .word rgb(248, 248, 248), rgb(56, 144, 184), rgb(136, 216, 216), rgb(216, 192, 224), rgb(96, 184, 200), rgb(232, 216, 232)
        .word rgb(80, 168, 192), rgb(112, 200, 208), rgb(240, 208, 224), rgb(224, 200, 232), rgb(208, 184, 216), rgb(88, 176, 200)
        .word rgb(120, 208, 216), rgb(104, 192, 208), rgb(72, 160, 192), rgb(224, 200, 224), rgb(208, 192, 224), rgb(232, 208, 224)
        .word rgb(216, 192, 216), rgb(216, 200, 224), rgb(224, 208, 232), rgb(64, 152, 192), rgb(128, 208, 216)
        .endasset
        .asset ground, indexed, file="art/ground.png", palette=ground_colors

        .asset light_steps, palette
        .word 0
        .word rgb(8, 8, 8), rgb(16, 16, 16), rgb(24, 24, 24), rgb(32, 32, 32), rgb(40, 40, 40), rgb(48, 48, 48)
        .word rgb(56, 56, 56), rgb(64, 64, 64), rgb(72, 72, 72), rgb(80, 80, 80), rgb(88, 88, 88), rgb(96, 96, 96)
        .word rgb(104, 104, 104), rgb(112, 112, 112), rgb(120, 120, 120), rgb(128, 128, 128), rgb(136, 136, 136), rgb(144, 144, 144)
        .word rgb(152, 152, 152), rgb(160, 160, 160), rgb(168, 168, 168), rgb(176, 176, 176), rgb(184, 184, 184), rgb(192, 192, 192)
        .word rgb(200, 200, 200), rgb(208, 208, 208), rgb(216, 216, 216), rgb(224, 224, 224), rgb(232, 232, 232), rgb(240, 240, 240)
        .word rgb(248, 248, 248)
        .endasset
        .asset glow_art, sprites, width=64, height=64, file="art/glow.png", palette=light_steps
        .asset ring_art, sprites, width=64, height=64, file="art/ring.png", palette=light_steps

        .asset fire_colors, palette
        .word 0
        .word rgb(19, 4, 2), rgb(37, 8, 4), rgb(56, 12, 6), rgb(74, 17, 8), rgb(93, 21, 10), rgb(111, 25, 12)
        .word rgb(130, 29, 14), rgb(147, 35, 17), rgb(159, 45, 19), rgb(172, 55, 21), rgb(184, 66, 23), rgb(197, 76, 25)
        .word rgb(209, 86, 27), rgb(221, 96, 29), rgb(234, 107, 31), rgb(241, 119, 36), rgb(243, 132, 44), rgb(245, 145, 53)
        .word rgb(247, 159, 61), rgb(249, 172, 69), rgb(251, 186, 77), rgb(253, 199, 86), rgb(255, 213, 94), rgb(255, 220, 111)
        .word rgb(255, 225, 132), rgb(255, 230, 152), rgb(255, 235, 173), rgb(255, 240, 193), rgb(255, 245, 214), rgb(255, 250, 234)
        .word rgb(255, 255, 255)
        .endasset

        .asset goo_colors, palette
        .word 0
        .word rgb(2, 11, 5), rgb(4, 23, 10), rgb(6, 34, 15), rgb(8, 45, 21), rgb(10, 57, 26), rgb(12, 68, 31)
        .word rgb(14, 79, 36), rgb(18, 92, 41), rgb(25, 109, 45), rgb(32, 125, 49), rgb(39, 142, 53), rgb(47, 158, 58)
        .word rgb(54, 175, 62), rgb(61, 191, 66), rgb(68, 208, 70), rgb(81, 218, 76), rgb(98, 224, 83), rgb(116, 229, 90)
        .word rgb(133, 234, 97), rgb(151, 239, 104), rgb(168, 244, 112), rgb(186, 249, 119), rgb(204, 254, 126), rgb(213, 255, 140)
        .word rgb(219, 255, 157), rgb(225, 255, 173), rgb(231, 255, 189), rgb(237, 255, 206), rgb(243, 255, 222), rgb(249, 255, 238)
        .word rgb(255, 255, 255)
        .endasset

        .asset salt_colors, palette
        .word 0
        .word rgb(9, 4, 14), rgb(19, 8, 29), rgb(28, 12, 43), rgb(37, 17, 58), rgb(46, 21, 72), rgb(56, 25, 87)
        .word rgb(65, 29, 101), rgb(77, 34, 115), rgb(95, 44, 125), rgb(114, 53, 135), rgb(132, 62, 146), rgb(151, 71, 156)
        .word rgb(169, 81, 166), rgb(188, 90, 176), rgb(207, 99, 187), rgb(218, 110, 195), rgb(224, 123, 201), rgb(229, 135, 207)
        .word rgb(234, 147, 214), rgb(239, 160, 220), rgb(244, 172, 226), rgb(249, 184, 232), rgb(254, 197, 238), rgb(255, 205, 241)
        .word rgb(255, 212, 243), rgb(255, 219, 245), rgb(255, 227, 247), rgb(255, 234, 249), rgb(255, 241, 251), rgb(255, 248, 253)
        .word rgb(255, 255, 255)
        .endasset
