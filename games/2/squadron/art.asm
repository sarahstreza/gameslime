; The art of squadron.asm. `node scripts/draw-squadron.mjs` writes this file; do not edit it.

        .asset actor_colors, palette
        .word 0
        .word rgb(24, 16, 48), rgb(248, 248, 240), rgb(248, 248, 248), rgb(248, 168, 32), rgb(48, 136, 200), rgb(224, 48, 120)
        .word rgb(80, 200, 80), rgb(200, 176, 152), rgb(160, 40, 16), rgb(96, 88, 120), rgb(144, 208, 240), rgb(192, 104, 72)
        .word rgb(216, 248, 144), rgb(32, 136, 64), rgb(96, 200, 168), rgb(152, 128, 200), rgb(240, 112, 168), rgb(136, 152, 104)
        .word rgb(248, 208, 96), rgb(248, 192, 216), rgb(152, 232, 112), rgb(48, 152, 128), rgb(48, 72, 56), rgb(240, 152, 96)
        .word rgb(96, 40, 48), rgb(88, 184, 232), rgb(160, 40, 104), rgb(224, 72, 32), rgb(120, 112, 144), rgb(144, 72, 64)
        .word rgb(160, 176, 216), rgb(184, 232, 208), rgb(32, 104, 176), rgb(240, 208, 168), rgb(224, 120, 24), rgb(144, 176, 144)
        .word rgb(184, 128, 144), rgb(96, 120, 88), rgb(176, 216, 152), rgb(72, 168, 80), rgb(248, 224, 208), rgb(208, 144, 64)
        .word rgb(112, 184, 96), rgb(192, 176, 104), rgb(144, 112, 88), rgb(64, 56, 96), rgb(224, 224, 232), rgb(184, 72, 64)
        .word rgb(152, 40, 56), rgb(240, 192, 120), rgb(120, 232, 80), rgb(200, 80, 136), rgb(168, 96, 40), rgb(232, 176, 64)
        .word rgb(112, 136, 176), rgb(56, 48, 56), rgb(128, 152, 192), rgb(200, 232, 248), rgb(176, 200, 128), rgb(248, 160, 200)
        .word rgb(208, 176, 184), rgb(72, 8, 56), rgb(240, 120, 56), rgb(72, 176, 152), rgb(184, 64, 120), rgb(200, 144, 80)
        .word rgb(232, 120, 88), rgb(152, 144, 176), rgb(48, 104, 64), rgb(248, 224, 128), rgb(128, 112, 184), rgb(120, 56, 24)
        .word rgb(104, 80, 80), rgb(216, 240, 184), rgb(200, 200, 216), rgb(192, 40, 32), rgb(120, 32, 40), rgb(96, 40, 24)
        .word rgb(248, 128, 176), rgb(240, 104, 40), rgb(224, 208, 152), rgb(200, 240, 136), rgb(80, 176, 112), rgb(232, 184, 104)
        .word rgb(152, 208, 112), rgb(144, 176, 112), rgb(224, 104, 80), rgb(168, 144, 104), rgb(248, 224, 168), rgb(192, 120, 32)
        .word rgb(176, 168, 192), rgb(168, 192, 224), rgb(184, 72, 16), rgb(88, 176, 88), rgb(88, 104, 80), rgb(64, 160, 216)
        .word rgb(176, 128, 72), rgb(184, 192, 176), rgb(240, 144, 72), rgb(240, 168, 112), rgb(152, 80, 32), rgb(176, 96, 72)
        .word rgb(216, 24, 112), rgb(112, 48, 56), rgb(104, 96, 128), rgb(8, 72, 48), rgb(216, 96, 48), rgb(200, 184, 128)
        .word rgb(184, 232, 136), rgb(224, 168, 56), rgb(240, 184, 144), rgb(240, 232, 248), rgb(208, 80, 64), rgb(232, 120, 64)
        .word rgb(96, 120, 168), rgb(72, 64, 64), rgb(184, 160, 120), rgb(152, 144, 144), rgb(216, 160, 88), rgb(184, 56, 56)
        .word rgb(80, 144, 80), rgb(208, 240, 160), rgb(120, 160, 144), rgb(240, 216, 184), rgb(168, 216, 208), rgb(48, 160, 72)
        .word rgb(120, 160, 96), rgb(112, 96, 88), rgb(64, 88, 64), rgb(168, 216, 128), rgb(120, 216, 104), rgb(80, 32, 48)
        .word rgb(248, 216, 152), rgb(240, 248, 216), rgb(144, 168, 208), rgb(136, 128, 160), rgb(208, 200, 200), rgb(112, 136, 96)
        .word rgb(248, 208, 144), rgb(88, 56, 56), rgb(248, 240, 224), rgb(80, 72, 104), rgb(144, 96, 80), rgb(232, 112, 56)
        .word rgb(40, 128, 184), rgb(160, 152, 184), rgb(232, 136, 40), rgb(248, 200, 224), rgb(152, 208, 136), rgb(216, 216, 224)
        .word rgb(64, 184, 72), rgb(200, 152, 104), rgb(200, 232, 176), rgb(64, 24, 40), rgb(176, 104, 72), rgb(176, 80, 48)
        .word rgb(64, 120, 72), rgb(216, 168, 120), rgb(176, 216, 240), rgb(232, 248, 200), rgb(184, 184, 200), rgb(136, 232, 88)
        .word rgb(224, 96, 152), rgb(200, 128, 56), rgb(208, 136, 32), rgb(216, 136, 88), rgb(152, 128, 96), rgb(136, 56, 56)
        .word rgb(200, 120, 80), rgb(200, 184, 224), rgb(40, 24, 48), rgb(176, 152, 96), rgb(208, 200, 224), rgb(160, 80, 72)
        .word rgb(224, 184, 136), rgb(176, 160, 216), rgb(248, 240, 184), rgb(136, 200, 104), rgb(224, 168, 88), rgb(232, 80, 144)
        .word rgb(104, 216, 88), rgb(160, 64, 40), rgb(128, 120, 136), rgb(248, 184, 48), rgb(176, 136, 88), rgb(136, 120, 192)
        .word rgb(240, 224, 192), rgb(48, 32, 56), rgb(112, 64, 64), rgb(192, 88, 48), rgb(40, 56, 56)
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
        .asset core_art, sprites, width=12, height=12, file="art/core.png", palette=actor_colors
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
