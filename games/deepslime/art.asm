; Pictures and colors. In the art, one character is one pixel.

; ---- Colors

; Entries 80 to 127: everything that moves, and most special blocks.
        .asset sprite_colors, palette
        .byte 205, 250, 165, 0,  125, 222, 105, 0,  80, 188, 84, 0,  45, 130, 72, 0,  18, 58, 48, 0,  16, 18, 30, 0,  255, 255, 255, 0,  255, 185, 125, 0
        .byte 232, 100, 72, 0,  156, 48, 62, 0,  226, 178, 255, 0,  165, 95, 220, 0,  100, 50, 150, 0,  48, 24, 80, 0,  205, 238, 255, 0,  115, 175, 235, 0
        .byte 62, 104, 176, 0,  28, 44, 92, 0,  255, 242, 155, 0,  240, 190, 62, 0,  168, 108, 42, 0,  212, 217, 227, 0,  140, 148, 166, 0,  85, 92, 112, 0
        .byte 44, 49, 68, 0,  222, 255, 92, 0,  150, 222, 42, 0,  242, 202, 152, 0,  190, 136, 92, 0,  125, 80, 62, 0,  68, 38, 42, 0,  255, 162, 192, 0
        .byte 220, 80, 132, 0,  0, 0, 0, 0,  0, 0, 0, 0,  0, 0, 0, 0,  0, 0, 0, 0,  0, 0, 0, 0,  0, 0, 0, 0,  0, 0, 0, 0
        .byte 0, 0, 0, 0,  0, 0, 0, 0,  0, 0, 0, 0,  0, 0, 0, 0,  0, 0, 0, 0,  0, 0, 0, 0,  0, 0, 0, 0,  0, 0, 0, 0
        .endasset

; Entries 128 to 175: the same in ice, for a color offset of FROZEN_COLOR.
        .asset frozen_colors, palette
        .byte 193, 223, 234, 0,  156, 186, 206, 0,  130, 160, 186, 0,  99, 129, 162, 0,  62, 92, 135, 0,  44, 74, 121, 0,  220, 250, 255, 0,  174, 204, 220, 0
        .byte 129, 159, 186, 0,  91, 121, 157, 0,  184, 214, 228, 0,  135, 165, 190, 0,  93, 123, 158, 0,  61, 91, 134, 0,  202, 232, 241, 0,  155, 185, 206, 0
        .byte 108, 138, 170, 0,  66, 96, 137, 0,  200, 230, 239, 0,  163, 193, 212, 0,  114, 144, 174, 0,  192, 222, 233, 0,  141, 171, 194, 0,  99, 129, 163, 0
        .byte 68, 98, 139, 0,  188, 218, 230, 0,  152, 182, 203, 0,  182, 212, 226, 0,  136, 166, 191, 0,  96, 126, 161, 0,  65, 95, 137, 0,  175, 205, 221, 0
        .byte 128, 158, 185, 0,  30, 60, 110, 0,  30, 60, 110, 0,  30, 60, 110, 0,  30, 60, 110, 0,  30, 60, 110, 0,  30, 60, 110, 0,  30, 60, 110, 0
        .byte 30, 60, 110, 0,  30, 60, 110, 0,  30, 60, 110, 0,  30, 60, 110, 0,  30, 60, 110, 0,  30, 60, 110, 0,  30, 60, 110, 0,  30, 60, 110, 0
        .endasset

; Each area: entries 17 to 21 for the background, and 65 to 72 for the walls.
        .asset drain_colors, palette
        .byte 9, 15, 20, 0,  13, 22, 28, 0,  18, 31, 37, 0,  25, 42, 46, 0,  33, 55, 56, 0
        .endasset

        .asset drain_wall_colors, palette
        .byte 20, 34, 40, 0,  27, 46, 52, 0,  41, 70, 70, 0,  66, 104, 92, 0,  112, 156, 120, 0,  10, 18, 24, 0,  88, 126, 70, 0,  140, 178, 84, 0
        .endasset

        .asset lab_colors, palette
        .byte 13, 13, 26, 0,  19, 20, 38, 0,  26, 28, 52, 0,  36, 40, 70, 0,  50, 90, 110, 0
        .endasset

        .asset lab_wall_colors, palette
        .byte 34, 34, 56, 0,  43, 44, 70, 0,  66, 68, 100, 0,  104, 110, 146, 0,  168, 178, 206, 0,  17, 17, 32, 0,  60, 140, 160, 0,  120, 220, 220, 0
        .endasset

        .asset core_colors, palette
        .byte 20, 8, 14, 0,  30, 12, 18, 0,  42, 17, 22, 0,  60, 24, 26, 0,  120, 50, 30, 0
        .endasset

        .asset core_wall_colors, palette
        .byte 44, 22, 30, 0,  58, 28, 36, 0,  88, 42, 46, 0,  138, 68, 58, 0,  204, 116, 76, 0,  22, 10, 18, 0,  180, 80, 40, 0,  255, 170, 70, 0
        .endasset

; Entries 73 to 76.
        .asset chemical_colors, palette
        .byte 150, 225, 70, 0,  120, 205, 60, 0,  60, 140, 50, 0,  40, 95, 48, 0
        .endasset

; Entries 33 to 40: the map screen.
        .asset map_colors, palette
        .byte 60, 130, 90, 0,  150, 230, 140, 0,  60, 80, 150, 0,  150, 180, 250, 0,  150, 60, 50, 0,  255, 160, 110, 0,  255, 235, 120, 0,  20, 26, 40, 0
        .endasset

; Yellow, gray and green text, each with its shadow.
        .asset text_colors, palette
        .byte 255, 225, 90, 0,  60, 30, 20, 0,  140, 155, 175, 0,  10, 12, 24, 0,  120, 225, 120, 0,  10, 40, 30, 0
        .endasset

; ---- Blocks

; Walls of each area. The first 16 are chosen by which neighbors are also solid: up is 1, right 2, down 4, left 8.
; Then two other fillings.
        .asset drain_tiles, tiles
        .art ".=0 0=65 1=66 2=67 3=68 5=70 6=71 7=72"
        ".777777.32111125.777777732111110.777777.32111125.7777777321111107777777.1111112577777777111111107777777.1111112577777777111111101221121011111110"
        "636636363211112563663636321111106366363632111125636636363211111063663636111111256366363611111110636636361111112563663636111111101111111016611110"
        "222622263211112522262226321111102226222632111125222622263211111022262226111111252226222611111110222622261111112522262226111111101111111011111110"
        "320000053200000532000000320000003200000532000005320000003200000000000005000000050000000000000000000000050000000500000000000000000000000000000000"
        "321011253210112532101111321011113210112532101125321011113210111111101125111011251110111111101111111011251110112511101111111011111220121111101111"
        "321011253210112532101111321011113210112532101125321011113210111111101125111011251110111111101111111011251110112511101111111011111110111111101661"
        "320000003200000032000000320000003210112532101125321011113210111100000000000000000000000000000000111011251110112511101111111011111110111111101161"
        ".255552..255552..2555555.2555555320000053200000532000000320000005555552.5555552.5555555555555555000000050000000500000000000000000000000000000000"
        .endasset

        .asset lab_tiles, tiles
        .art ".=0 0=65 1=66 2=67 3=68 4=69 5=70 6=71"
        "344444433211112534444444321111103444444332111125344444443211111044444443111111254444444411111110444444431111112544444444111111101111111011111110"
        "333333333211112533333333321111103333333332111125333333333211111033333333111111253333333311111110333333331111112533333333111111101311131011111110"
        "000000003211112500000000321111100000000032111125000000003211111000000000111111250000000011111110000000001111112500000000111111101111111010000010"
        "321111253211112532111110321111103211112532111125321111103211111011111125111111251111111011111110111111251111112511111110111111101111111016060610"
        "321111253211112532111110321111103211112532111125321111103211111011111125111111251111111011111110111111251111112511111110111111101111111010000010"
        "321111253211112532111110321111103211112532111125321111103211111011111125111111251111111011111110111111251111112511111110111111101311131011111110"
        "320000003200000032000000320000003211112532111125321111103211111000000000000000000000000000000000111111251111112511111110111111101111111011111110"
        ".255552..255552..2555555.2555555320000053200000532000000320000005555552.5555552.5555555555555555000000050000000500000000000000000000000000000000"
        .endasset

        .asset core_tiles, tiles
        .art ".=0 0=65 1=66 2=67 3=68 4=69 5=70 6=71 7=72"
        ".444444.32111125.444444432111111.444444.32111125.4444444321111114444444.0111112544444444011111114444444.0111112544444444011111110121100001111111"
        "733773373211112573377337321111107337733732111125733773373211111073377337111111257337733711111110733773371111112573377337111111100121100011111110"
        "222222223211110522222222321111012222222232111105222222223211110122222222111111052222222211111101222222221111110522222222111111010121100011111101"
        "321110253211102532111011321110113211102532111025321110113211101111111025111110251111101111111011111110251111102511111011111110110121100011166011"
        "321101253211012532110111321101113211012532110125321101113211011111110125111101251111011111110111111101251111012511110111111101110121100011166111"
        "321011253210112532101111321011113210112532101125321011113210111111101125111011251110111111101111111011251110112511101111111011110121100011101111"
        "320000003200000032000000320000003201112532011125320111113201111100000000000000000000000000000000110111251101112511011111110111110121100011011111"
        ".255552..255552..2555555.2555555321111253211112532111111321111115555552.5555552.5555555555555555101111251011112510111111101111110121100010111111"
        .endasset

; In order: platform, spikes up, spikes down, chem top, chem, ice, moss, cracked, bridge, chain, latch, laser, terminal, broken, glass, fall, frozen fall, door, gate, pipe, pipe mouth, grate.
        .asset special_tiles, tiles
        .art ".=0 0=65 1=66 2=67 3=68 5=70 X=73 Y=74 Z=75 W=76 b=81 c=82 d=83 k=85 w=86 g=88 n=94 o=95 p=96 q=97 r=98 s=99 t=100 u=101 v=102 x=103 y=104 z=105 A=106 F=111"
        "uuuuuuuu........uvvvxuvv........ZZZZZZZZwnnnnnnw0d0d00d033323332"
        "vvvvvvvv...u.....uvvxuvv..XX....ZZYZZZZZnwnooonndcddcdcd2k122212"
        "xyxxxxyx...u...u.uvvx.uv.XYYXXX.ZZZZZZWZnnoooooncbcbccbc21k21122"
        "yy....yy..uv...u..uv..uvXYYYYYYXZWZZZZZZnoonooopbcbcbbcb222k2k12"
        "..........uv..uv..uv...uYYYYYYYYZZZZZYZZnoooonopcbcdbcbc21k22k21"
        ".........uvvx.uv...u...uZYYYZZYYZZZZZZZZnoooooppdc.cd.cb122k2k22"
        ".........uvvxuvv...u....ZZZYZZZZZZZWZZZZnooopppp.d..c..c2222k112"
        "........uvvvxuvv........ZZZZZZZZZZZZZZZZwppppppq....d...55555555"
        "yyyyyyyy...vx...ssssssss...gF...yuuuuuuyyu..uuuynowo..onYXYZYYXZ"
        "uuuuuuuu..v..x..sttttttk...Fg...uqqqqqqxuk.kkkkxno.o...oYXYYZYXY"
        "vvvvvvvv..v..x..strrrrtk...gw...uqoqooqxukkkskkxn.ow...oZXYYZYYY"
        "vyvvvvyv...vx...strggrtk...wF...uqqqqqqxukskkkkxn..o..woYYXYZYYX"
        "vyvvvvyv...vx...strggrtk...Fg...uqooqoqxukkkkskxn.wo...oYYXZYYYX"
        "xxxxxxxx..v..x..strrrrtk...gw...uqqqqqqxukkkkkkxno.o...oYZXZYXYX"
        "xxxxxxxx..v..x..sttttttk...wF...uxxxxxxxuxkkxxxxnw.ow.ooXZYYYXYY"
        "yyyyyyyy...vx...kkkkkkkk...Fg...yggxbbxyyxxkxxxyno.o..onXYYYZXYZ"
        "ononponoyAAzzAAyyuvxyuvx..yvuxy.yyyyyyyyy.uy.uy................."
        "ononoonoAyyyyyyAyuvxyuvx..yvuxy.yuvkkkkyy.vy.vy................."
        "pnoonoooAyAzzAyAyuvxyuvx..yvuxy.uvkkkkkkyyyyyyyy................"
        "oonopoonzyzkkzyzyssssssx..yvuxy.vxkkkkkku.vu.vu................."
        "oonpooonzyzkkzyzyttttttx..yvuxy.vxkkkkkky.vy.vy................."
        "opnpono.AyAzzAyAyuvxyuvx..yvuxy.xykkkkkky.vy.vy................."
        ".pooono.AyyyyyyAyuvxyuvx..yvuxy.yxykkkkyyyyyyyyy................"
        ".o.o.n..yAAzzAAyyuvxyuvx..yvuxy.yyyyyyyyu.vu.vu................."
        .endasset

        .asset drain_back_tiles, tiles
        .art ".=0 !=17 $=18 &=19 *=20 +=21"
        "$$$$$$$$$$$$$$$!++****&&&&&&&&&$!!!!!!!!++++++++********&&$$$$$$"
        "$$$$$$$$$$$$$$$!++****&&&&&&&&&$!!!!!!!!****************&&$$$$$$"
        "$$$$$$$$$$$$$$$!++****&&&&&&&&&$!!!!!!!!********&&&&&&&&&&$$$$$$"
        "$$$$$$$$$$$$$$$!++****&&&&&&&&&$!!!!!!!!********&&&&&&&&&&$$$$$$"
        "$$$$$$$$$$$$$$$!++****&&&&&&&&&$!!!!!!!!********&&&&&&&&&&$$$$$$"
        "$$$$$$$$$$$$$$$!++****&&&&&&&&&$!!!!!!!!********&&&&&&&&&&$$$$$$"
        "$$$$$$$$$$$$$$$!++****&&&&&&&&&$!!!!!!!!********&&&&&&&&&&$$$$$$"
        "!!!!!!!!!!!!!!!!++****&&&&&&&&&$!!!!!!!!********!!!!!!!!&&$$$$$$"
        "$$$$$$$$&&&&&&&&................................................"
        "$$$$$$$$&&&&&&&&................................................"
        "$$$$$$$$&&&&&&&&................................................"
        "$$$$$$$$&&&&&&&&................................................"
        "$$$$$$$$&&&&&&&&................................................"
        "$$$$$$$$&&&&&&&&................................................"
        "$$$$$$$$&&&&&&&&................................................"
        "$$$$$$$$&&&&&&&&................................................"
        .endasset

        .asset drain_back_map, tilemap, width=16, height=16
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 5, BACK_TILES + 5, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 5, BACK_TILES + 5, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0
        .word BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6, BACK_TILES + 6
        .word BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 7, BACK_TILES + 8, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0
        .word BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 7, BACK_TILES + 8, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 7, BACK_TILES + 8, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 5, BACK_TILES + 5, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 7, BACK_TILES + 8, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 5, BACK_TILES + 5, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 7, BACK_TILES + 8, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 7, BACK_TILES + 8, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 9, BACK_TILES + 9, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .endasset

        .asset lab_back_tiles, tiles
        .art ".=0 !=17 $=18 &=19 *=20 +=21"
        "$$$$$$$$$$$$$$$$$$!!!!!!********!!!!!!!!&**++**********&$$$$$$$$"
        "$$$$$$$$$$$$$$$$$$!!!!!!********!!!!!!!!&**++**********&$$$$$$$$"
        "$$!!!!!!!!!!!!!!$$!!!!!!&&&&&&&&!!!!!!!!&**++**********&$$******"
        "$$!!!!!!!!!!!!!!$$!!!!!!&&&&&&&&!!!!!!!!&**++**********&$$******"
        "$$!!!!!!!!!!!!!!$$!!!!!!&&&&&&&&!!!!!!!!&**++**********&$$******"
        "$$!!!!!!!!!!!!!!$$!!!!!!&&&&&&&&!!!!!!!!&**++**********&$$$$$$$$"
        "$$!!!!!!!!!!!!!!$$!!!!!!&&&&&&&&!!!!!!!!&**++**********&$$$$$$$$"
        "$$!!!!!!!!!!!!!!$$!!!!!!&&&&&&&&!!!!!!!!&**++**********&$$$$$$$$"
        "$$$$$$$$$$++++++$$$$$$$$&&&&&&&&................................"
        "$$$$$$$$$$++++++$$$$$$$$&&&&&&&&................................"
        "******$$$$$$$$$$$$$$$$$$&&&&&&&&................................"
        "******$$$$$$$$$$$$$$$$$$&&&&&&&&................................"
        "******$$$$$$$$$$$$$$$$$$&&&&&&&&................................"
        "$$$$$$$$$$$$$$$$$$$$$$$$&&&&&&&&................................"
        "$$$$$$$$$$$$$$$$$$$$$$$$!!!!!!!!................................"
        "$$$$$$$$$$$$$$$$$$$$$$$$!!!!!!!!................................"
        .endasset

        .asset lab_back_map, tilemap, width=16, height=16
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 1
        .word BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 2, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 7, BACK_TILES + 8, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 2, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 9, BACK_TILES + 10, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 0, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 1
        .word BACK_TILES + 2, BACK_TILES + 11, BACK_TILES + 11, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 11, BACK_TILES + 11, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 1
        .word BACK_TILES + 2, BACK_TILES + 7, BACK_TILES + 8, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 3, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 3, BACK_TILES + 4
        .word BACK_TILES + 2, BACK_TILES + 9, BACK_TILES + 10, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 7, BACK_TILES + 8, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 4
        .word BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 9, BACK_TILES + 10, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 4
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 1
        .word BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 11, BACK_TILES + 11, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 11, BACK_TILES + 11, BACK_TILES + 4
        .word BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 2, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .endasset

        .asset core_back_tiles, tiles
        .art ".=0 !=17 $=18 &=19 *=20 +=21"
        "!!!!!!!$$!!!!!!!****************&&&&&&&&!!!!!!!$$!!!!!!!!!!!!!!$"
        "!!!!!!!$$!!!!!!!****************&&&&&&&&!!!!!!!$$!!!!******!!!!$"
        "!!!!!!!$$!!!!!!!&&&&&&&&&&&&&&&&&&&&&&&&!!!!!!!$$!!!!******!!!!$"
        "!!!!!!!$$!!!!!!!&&&&&&&&&&&&&&&&&&&&&&&&!!!!!!!$$!!!!!****!!!!!$"
        "!!!!!!!$$!!!!!!!&&&&&&&&&&&&&&&&&&&&&&&&!!!!!!**$!!!!!****!!!!!$"
        "!!!!!!!$$!!!!!!!&&&&&&&&&&&&&&&&&&&&&&&&!!!!!****!!!!******!!!!*"
        "!!!!!!!$$!!!!!!!&&&++&&&&&&&&&&&&&&&&&&&!!!!********************"
        "!!!!!!!$$!!!!!!!&&&++&&&&&&&&&&&$$$$$$$$!!!!********************"
        "$!!!!!!!!!!!!**********************!!!!!!**********!!!!!!!!!!***"
        "$!!!!!!!!!!!!!********************!!!!!!!**********!!!!!!!!!!***"
        "$!!!!!!!!!!!!!********************!!!!!!!**!!*******!!!!!!!!****"
        "$!!!!!!!!!!!!!********!!!!********!!!!!!!!!!!!******!!!!!!!!****"
        "**!!!!!!!!!!!!******!!!!!!!!******!!!!!!!!!!!!********!!!!******"
        "***!!!!!!**!!*******!!!!!!!!*******!!**!!!!!!!******************"
        "****!!!!!**********!!!!!!!!!!**********!!!!!!!******************"
        "****!!!!!**********!!!!!!!!!!**********!!!!!!*******************"
        "*******!!!!!************************!!!!........................"
        "*******!!!!!************************!!!!........................"
        "***!!**!!!!!!****!!!!******!!!!****!!!!!........................"
        "**!!!!!!!!!!!!**$!!!!!****!!!!!$**!!!!!!........................"
        "**!!!!!!!!!!!!!$$!!!!!****!!!!!$$!!!!!!!........................"
        "**!!!!!!!!!!!!!$$!!!!******!!!!$$!!!!!!!........................"
        "**!!!!!!!!!!!!!$$!!!!******!!!!$$!!!!!!!........................"
        "***!!!!!!!!!!!!$$!!!!!!!!!!!!!!$$!!!!!!!........................"
        .endasset

        .asset core_back_map, tilemap, width=16, height=16
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3
        .word BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 7, BACK_TILES + 8, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 9, BACK_TILES + 10, BACK_TILES + 11, BACK_TILES + 12, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 13, BACK_TILES + 14, BACK_TILES + 15, BACK_TILES + 16, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 17, BACK_TILES + 18, BACK_TILES + 19, BACK_TILES + 20, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3, BACK_TILES + 2, BACK_TILES + 3
        .word BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4, BACK_TILES + 4
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 5, BACK_TILES + 6, BACK_TILES + 7, BACK_TILES + 8, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 9, BACK_TILES + 10, BACK_TILES + 11, BACK_TILES + 12, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 13, BACK_TILES + 14, BACK_TILES + 15, BACK_TILES + 16, BACK_TILES + 0, BACK_TILES + 1
        .word BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 0, BACK_TILES + 1, BACK_TILES + 17, BACK_TILES + 18, BACK_TILES + 19, BACK_TILES + 20, BACK_TILES + 0, BACK_TILES + 1
        .endasset

; ---- Map and text

; A screen of the map in each area. The walls it has: up is 1, right 2, down 4, left 8.
        .asset map_tiles, tiles
        .art ".=0 H=33 I=34 J=35 K=36 L=37 M=38"
        "HHHHHHHHIIIIIIIIHHHHHHHIIIIIIIIIHHHHHHHHIIIIIIIIHHHHHHHIIIIIIIIIIHHHHHHHIIIIIIIIIHHHHHHIIIIIIIIIIHHHHHHHIIIIIIIIIHHHHHHIIIIIIIII"
        "HHHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIHHHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIIHHHHHHHIHHHHHHHIHHHHHHIIHHHHHHIIHHHHHHHIHHHHHHHIHHHHHHIIHHHHHHI"
        "HHHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIHHHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIIHHHHHHHIHHHHHHHIHHHHHHIIHHHHHHIIHHHHHHHIHHHHHHHIHHHHHHIIHHHHHHI"
        "HHHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIHHHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIIHHHHHHHIHHHHHHHIHHHHHHIIHHHHHHIIHHHHHHHIHHHHHHHIHHHHHHIIHHHHHHI"
        "HHHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIHHHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIIHHHHHHHIHHHHHHHIHHHHHHIIHHHHHHIIHHHHHHHIHHHHHHHIHHHHHHIIHHHHHHI"
        "HHHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIHHHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIIHHHHHHHIHHHHHHHIHHHHHHIIHHHHHHIIHHHHHHHIHHHHHHHIHHHHHHIIHHHHHHI"
        "HHHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIHHHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIIHHHHHHHIHHHHHHHIHHHHHHIIHHHHHHIIHHHHHHHIHHHHHHHIHHHHHHIIHHHHHHI"
        "HHHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIHHHHHHHIHHHHHHHIHHHHHHIIHHHHHHIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIII"
        "JJJJJJJJKKKKKKKKJJJJJJJKKKKKKKKKJJJJJJJJKKKKKKKKJJJJJJJKKKKKKKKKKJJJJJJJKKKKKKKKKJJJJJJKKKKKKKKKKJJJJJJJKKKKKKKKKJJJJJJKKKKKKKKK"
        "JJJJJJJJJJJJJJJJJJJJJJJKJJJJJJJKJJJJJJJJJJJJJJJJJJJJJJJKJJJJJJJKKJJJJJJJKJJJJJJJKJJJJJJKKJJJJJJKKJJJJJJJKJJJJJJJKJJJJJJKKJJJJJJK"
        "JJJJJJJJJJJJJJJJJJJJJJJKJJJJJJJKJJJJJJJJJJJJJJJJJJJJJJJKJJJJJJJKKJJJJJJJKJJJJJJJKJJJJJJKKJJJJJJKKJJJJJJJKJJJJJJJKJJJJJJKKJJJJJJK"
        "JJJJJJJJJJJJJJJJJJJJJJJKJJJJJJJKJJJJJJJJJJJJJJJJJJJJJJJKJJJJJJJKKJJJJJJJKJJJJJJJKJJJJJJKKJJJJJJKKJJJJJJJKJJJJJJJKJJJJJJKKJJJJJJK"
        "JJJJJJJJJJJJJJJJJJJJJJJKJJJJJJJKJJJJJJJJJJJJJJJJJJJJJJJKJJJJJJJKKJJJJJJJKJJJJJJJKJJJJJJKKJJJJJJKKJJJJJJJKJJJJJJJKJJJJJJKKJJJJJJK"
        "JJJJJJJJJJJJJJJJJJJJJJJKJJJJJJJKJJJJJJJJJJJJJJJJJJJJJJJKJJJJJJJKKJJJJJJJKJJJJJJJKJJJJJJKKJJJJJJKKJJJJJJJKJJJJJJJKJJJJJJKKJJJJJJK"
        "JJJJJJJJJJJJJJJJJJJJJJJKJJJJJJJKJJJJJJJJJJJJJJJJJJJJJJJKJJJJJJJKKJJJJJJJKJJJJJJJKJJJJJJKKJJJJJJKKJJJJJJJKJJJJJJJKJJJJJJKKJJJJJJK"
        "JJJJJJJJJJJJJJJJJJJJJJJKJJJJJJJKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJJJJJJJKJJJJJJJKJJJJJJKKJJJJJJKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKK"
        "LLLLLLLLMMMMMMMMLLLLLLLMMMMMMMMMLLLLLLLLMMMMMMMMLLLLLLLMMMMMMMMMMLLLLLLLMMMMMMMMMLLLLLLMMMMMMMMMMLLLLLLLMMMMMMMMMLLLLLLMMMMMMMMM"
        "LLLLLLLLLLLLLLLLLLLLLLLMLLLLLLLMLLLLLLLLLLLLLLLLLLLLLLLMLLLLLLLMMLLLLLLLMLLLLLLLMLLLLLLMMLLLLLLMMLLLLLLLMLLLLLLLMLLLLLLMMLLLLLLM"
        "LLLLLLLLLLLLLLLLLLLLLLLMLLLLLLLMLLLLLLLLLLLLLLLLLLLLLLLMLLLLLLLMMLLLLLLLMLLLLLLLMLLLLLLMMLLLLLLMMLLLLLLLMLLLLLLLMLLLLLLMMLLLLLLM"
        "LLLLLLLLLLLLLLLLLLLLLLLMLLLLLLLMLLLLLLLLLLLLLLLLLLLLLLLMLLLLLLLMMLLLLLLLMLLLLLLLMLLLLLLMMLLLLLLMMLLLLLLLMLLLLLLLMLLLLLLMMLLLLLLM"
        "LLLLLLLLLLLLLLLLLLLLLLLMLLLLLLLMLLLLLLLLLLLLLLLLLLLLLLLMLLLLLLLMMLLLLLLLMLLLLLLLMLLLLLLMMLLLLLLMMLLLLLLLMLLLLLLLMLLLLLLMMLLLLLLM"
        "LLLLLLLLLLLLLLLLLLLLLLLMLLLLLLLMLLLLLLLLLLLLLLLLLLLLLLLMLLLLLLLMMLLLLLLLMLLLLLLLMLLLLLLMMLLLLLLMMLLLLLLLMLLLLLLLMLLLLLLMMLLLLLLM"
        "LLLLLLLLLLLLLLLLLLLLLLLMLLLLLLLMLLLLLLLLLLLLLLLLLLLLLLLMLLLLLLLMMLLLLLLLMLLLLLLLMLLLLLLMMLLLLLLMMLLLLLLLMLLLLLLLMLLLLLLMMLLLLLLM"
        "LLLLLLLLLLLLLLLLLLLLLLLMLLLLLLLMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMLLLLLLLMLLLLLLLMLLLLLLMMLLLLLLMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMM"
        .endasset

; Heart, bomb, save, item, a boss bar full, empty and half, a box, then : . / %
        .asset icon_tiles, tiles
        .art ".=0 N=39 O=40 k=85 w=86 f=87 g=88 h=89 t=100 y=104 z=105 A=106"
        "................................yyyyyyyyyyyyyyyyyyyyyyyyOOOOOOOO"
        ".gg.gg......t.....NNN...........ggggggggkkkkkkkkggggkkkkOOOOOOOO"
        "ggggggg...yyy.z..N..............ggggggggkkkkkkkkggggkkkkOOOOOOOO"
        "gfggggg..yAzAy....NN.......NN...hhhhhhhhkkkkkkkkhhhhkkkkOOOOOOOO"
        "ggggggg..yzAAy......N......NN...hhhhhhhhkkkkkkkkhhhhkkkkOOOOOOOO"
        ".ggggg...yAAAy...NNN............yyyyyyyyyyyyyyyyyyyyyyyyOOOOOOOO"
        "..ggg.....yyy...........................................OOOOOOOO"
        "...g....................................................OOOOOOOO"
        "......................w..ww...w................................."
        ".....................ww..ww..ww................................."
        "...ww................w.......w.................................."
        "...ww...............w.......w..................................."
        "...................ww......w...................................."
        "...ww......ww.....ww......ww.ww................................."
        "...ww......ww.....w.......w..ww................................."
        "................................................................"
        .endasset

; ---- Sprites

; Two of breathing, two of walking, rising, falling, two of squished, clinging, dangling, hurt, looking up.
        .asset hero_images, sprites, size=16
        .art ".=0 a=80 b=81 c=82 d=83 e=84 k=85"
        "................................................................................................"
        "................................................................................................"
        "......................................................................eeee......................"
        ".......................................................eeee..........ebbbbe....................."
        ".....................................................eebbbce........ebbkbcck...................."
        ".....eeeeee..........................................ebbcccce.......eabkccck.........eeeeee....."
        "....ebbbbbce.........eeeeee...........eeeeee........eabckccck.......ebbkccck.......eebbbbbcee..."
        "...ebbbbcccce......eebbbbccee.......eebbbcccee......ebcckcccke.....ebbcccccce.....ebbbbbccccce.."
        "..ebabcckcccke....ebbbbcccccce.....ebbbcccccce.....ebccckcccke.....ebccccccde.....ebaacckcccke.."
        "..ebcccckcccke....ebaacckcccke....ebbaacckcccke....ecccccccdde.....eccccccdde....ebbcccckccckde."
        "..eccccckccdke...ebccccckccckde...ecccccckccdke....ecccccdddde.....ecccccddde....ecccccccccddde."
        "..eccccccdddde...ecccccckcddkde...ecccccckdddke....eccccddddde.....eccccdddde....ecccccccddddde."
        "..ecccccddddde...eccccccdddddde..eccccccdddddde....ecccdddddde.....ecccddddde....eccccccdddddde."
        ".eccccdddddddde..eccccdddddddde..eccccdddddddde....eccddddddde.....eccdddddde....eccccdddddddde."
        ".eccdddddddddde..eccdddddddddde..eccdddddddddde....eddddddddde.....ecddddddde....eeeddddddddeee."
        "..eeeeeeeeeeee....eeeeeeeeeeee....eeeeeeeeeeee.....eeeeeeeeee.......eeeeeeee........eeeeeeee...."
        "................................................................................................"
        "................................................................................................"
        "..........................................ee..........eeee......................................"
        "......................................eeeedde.........ebbe......................................"
        ".....................................eccdddde.........ebbe......................................"
        ".....................................eccdddde........ebbcce..........eeeeee..........eeeeee....."
        "....................................eccccddde.......ebccccce........ebbbbbce........ebbkbbck...."
        "....................................eccccddde......ebccccccce......ebbbbcccce......ebbbkcccke..."
        "....................................ekccckdde......ecckccckde.....ebabckccckce....ebabckccckce.."
        "....................eeeeeeee........ekccckdde......ecckccckde.....ebcccckckcce....ebccccccccce.."
        "....eeeeeeee......eebbbbccccee......ekbcckcde......ecckccdkde.....ecccckccckde....eccccccccdde.."
        ".eeebbbccccceee..ebbaaccckcckce.....ebbccccde......eccccdddde.....eccccccdddde....eccccccdddde.."
        "ebbaacccckcckcde.eccccccckcdkde......eabcccce.....eccccdddddde....ecccccddddde....ecccccddddde.."
        "ecccccccckddkdde.eccccccdddddde......ebbcccce.....eccdddddddde...eccccdddddddde..eccccdddddddde."
        "ecccccdddddddddeeccccdddddddddde......eeeecce.....ecddddddddde...eccdddddddddde..eccdddddddddde."
        ".eeeeeeeeeeeeee..eeeeeeeeeeeeee...........ee.......eeeeeeeeee.....eeeeeeeeeeee....eeeeeeeeeeee.."
        .endasset

; Two each of the crawler, flitter, spitter, hopper and drone.
        .asset enemy_images, sprites, size=16
        .art ".=0 b=81 c=82 d=83 e=84 k=85 f=87 g=88 h=89 i=90 j=91 l=92 m=93 n=94 o=95 q=97 r=98 s=99 t=100 u=101 v=102 x=103 y=104 z=105 A=106"
        "................................................................................................"
        "................................................................................................"
        "..................................nn......nn...................................................."
        "..................................nnn....nnn...................................................."
        "...................................nno..onn.........................AAA..zz........AAAA.zzz....."
        "....................................nnooon.........................AzzAA.zAA......AzzAAAzAAA...."
        "....................................mjjjjm..........mjjjjm........AzAAAAAAhA.....AzAAAAAAhhA...."
        "...................................mjjiijjm........mjjiijjm.......AAAAAAAhhA.....AAAAAAAhhhA...."
        "...................................mjkjjkjm......nnmjkjjkjmnn.....dAAAAAAAhA.....dAAAAAAAhhA...."
        "...................................mjkjjkjm.....nnomjkjjkjmonn.....dAAAAddAA......dAAAAddAAA...."
        "......hhhh...........hhhh..hhh......mjjjjm.......nn.mjjjjm.nn.......dddd..d........dddd..dd....."
        "....hhggffhh.......hhgffghhffh.......mllm............mllm............dc..............dc........."
        ".hhhgghgghghhh....hhgghgghggkgh.......mm..............mm..........cc.dc.cc........cc.dc.cc......"
        "hgghgghgghggkgh..hgghgghhhhgggh.......m...............m..........cbbcdccbbc......cbbcdccbbc....."
        "hgghgghgghggggh.hgghgghh..hhhhh...................................ccddddcc........ccddddcc......"
        ".hhhhhhhhhhhhh...hhhhhh............................................eddddde.........eddddde......"
        "................................................................................................"
        "................................................................................................"
        ".....................................yyyyyy..........yyyyyy....................................."
        "...................................yyuuuuvvyy......yyuuuuvvyy..................................."
        "..................................yuuvvvvvvxy.....yuuvvvvvvxy..................................."
        "..................................yuvvyyyyyxxy....yuvvyyyyyxxy.................................."
        ".......................tttt......yxvvyqooonyxy...yxvvyqoonnyxy.................................."
        ".......tttt..........ttrrsstt....yxvvyqoonnyxy...yxvvyqooonyxy.................................."
        ".....ttrrsstt.......tsrrssskst....yxvyyyyyyxy.....yxvyyyyyyxy..................................."
        "....tsrrssskst.....ttsssskkst.....yxxvvvvxxxy.....yxxvvvvxxxy..................................."
        "....tssssskkst....tsttsssssst......yyxxxxxyy.......yyxxxxxyy...................................."
        "...ttssssssst....tss.tttttttt........yyyyyy..........yyyyyy....................................."
        ".ttsttssssttt...tst...tst...........oo....oo........n.....n....................................."
        "tsstssttttt.....st....ts.............n....n.........oo....oo...................................."
        ".ttsst.tsst.....t.....tst............................n....n....................................."
        "..tttttttttt....tt.....tt......................................................................."
        .endasset

; Squish, long, cling, frost, charge, dangle, double jump, bombs; then an energy tank and a bomb pack.
        .asset item_images, sprites, size=16
        .art ".=0 b=81 c=82 d=83 k=85 w=86 h=89 n=94 o=95 q=97 r=98 s=99 t=100 u=101 z=105 A=106 F=111 G=112"
        "................................................................................"
        "......qqqq............qqqq............qqqq............qqqq............qqqq......"
        "....qqooooqq........qqooooqq........qqooooqq........qqooooqq........qqooooqq...."
        "...qnnkkkkooq......qnnkkkkooq......qnnkkkkooq......qnnkkkkooq......qnnkkkkooq..."
        "..qnkkkkkkkkoq....qnkkkkkkkkoq....qnkkkkkkkkoq....qnkkknkkkkoq....qnkkkkkkkkoq.."
        ".qookkkkkkkkooq..qookkkkkkkkooq..qookuukkkkkooq..qooknknknkkooq..qookkrrrkkkooq."
        ".qokkkkkkkkkkoq..qokkkkkkbkkkoq..qokkuukbbkkkoq..qokkknnnkkkkoq..qokkrwwsrkkkoq."
        ".qokkkkkkkkkkoq..qokbbbbbbbkkoq..qokkuubccbkkoq..qoknnnwnnnkkoq..qokkrwssrkkkoq."
        ".qokkkbbbbkkkoq..qokccccccbbkoq..qokkuubccbkkoq..qokkknnnkkkkoq..qokkrsssrkkkoq."
        ".qokkbccccbkkoq..qokkkkkkbkkkoq..qokkuukbbkkkoq..qokknknknkkkoq..qokkkrrrkkkkoq."
        ".qokbccccccbkoq..qokkkkkkkkkkoq..qokkuukkkkkkoq..qokkkknkkkkkoq..qokkkkkkkkkkoq."
        ".qookkkkkkkkooq..qookkkkkkkkooq..qookkkkkkkkooq..qookkkkkkkkooq..qookkkkkkkkooq."
        "..qokkkkkkkkoq....qokkkkkkkkoq....qokkkkkkkkoq....qokkkkkkkkoq....qokkkkkkkkoq.."
        "...qookkkkooq......qookkkkooq......qookkkkooq......qookkkkooq......qookkkkooq..."
        "....qqooooqq........qqooooqq........qqooooqq........qqooooqq........qqooooqq...."
        "......qqqq............qqqq............qqqq............qqqq............qqqq......"
        "................................................................................"
        "......qqqq............qqqq............qqqq............hhhh............dddd......"
        "....qqooooqq........qqooooqq........qqooooqq........hhGGGGhh........ddAAAAdd...."
        "...qnnkkkkooq......qnnkkkkooq......qnnkkkkooq......hFFkkkkGGh......dzzkkkkAAd..."
        "..qnbbbbbbbkoq....qnkkkbkkkkoq....qnkkkkkzkkoq....hFkkkkkkkkGh....dzkkkkkzkkAd.."
        ".qookkkbkkkkooq..qookkbbbkkkooq..qookkkktkkkooq..hGGkGGkGGkkGGh..dAAkkkktkkkAAd."
        ".qokkkkkbkkkkoq..qokkbkbkbkkkoq..qokkkAAAkkkkoq..hGkGFGGGGkkkGh..dAkkkAAAkkkkAd."
        ".qokkkkkkbkkkoq..qokkkknkkkkkoq..qokkAzAAAkkkoq..hGkGGGGGGkkkGh..dAkkAzAAAkkkAd."
        ".qokkkkkbbbkkoq..qokkknnnkkkkoq..qokkAAAAAkkkoq..hGkkGGGGkkkkGh..dAkkAAAAAkkkAd."
        ".qokkkkkbcbkkoq..qokknknknkkkoq..qokkAAAAAkkkoq..hGkkkGGkkkkkGh..dAkkkAAAkkkkAd."
        ".qokkkkkbbbkkoq..qokkkkkkkkkkoq..qokkkAAAkkkkoq..hGkkkkkkkkkkGh..dAkkkkkkkkkkAd."
        ".qookkkkkkkkooq..qookkkkkkkkooq..qookkkkkkkkooq..hGGkkkkkkkkGGh..dAAkkkkkkkkAAd."
        "..qokkkkkkkkoq....qokkkkkkkkoq....qokkkkkkkkoq....hGkkkkkkkkGh....dAkkkkkkkkAd.."
        "...qookkkkooq......qookkkkooq......qookkkkooq......hGGkkkkGGh......dAAkkkkAAd..."
        "....qqooooqq........qqooooqq........qqooooqq........hhGGGGhh........ddAAAAdd...."
        "......qqqq............qqqq............qqqq............hhhh............dddd......"
        .endasset

; The save basin.
        .asset station_images, sprites, size=16
        .art ".=0 n=94 o=95 u=101 v=102 x=103 y=104"
        ".....................o.........."
        ".....................o......n..."
        ".....o.........................."
        ".....o......n..........n........"
        "................................"
        ".......n..................o....."
        "....................o.....o....."
        "..........o.........o..........."
        "....o.....o....................."
        "....o..........................."
        "................................"
        "yuuuuuuuuuuuuuuyyuuuuuuuuuuuuuuy"
        "yvnnooonnnooonvyyvnnooonnnooonvy"
        ".yvoooooooooovy..yvoooooooooovy."
        "..yxxxxxxxxxxy....yxxxxxxxxxxy.."
        "...yyyyyyyyyy......yyyyyyyyyy..."
        .endasset

; Spit, frost spit, charged, charged frost, bomb, glob, bolt, heart; ammo, slime string, three of a puff, beam, bubble, spark.
        .asset small_images, sprites, size=8
        .art ".=0 a=80 b=81 c=82 d=83 e=84 w=86 f=87 g=88 h=89 n=94 o=95 p=96 r=98 t=100 u=101 v=102 x=103 y=104 z=105 A=106 F=111 G=112"
        "..................eeee....nnnn.......z.........................."
        "...........n.....ebaabe..nwwwon.....t.....hhhh...........hh.hh.."
        "...ee.....nnn...ebawabcenwwwwoon..yyy....hgffgh..poooop.hGGhGGh."
        "..eabe...nowwon.ebaabbcenwwwooon.yAzAy...hgfggh.onwwwwnohGFGGGh."
        "..ebce....nwwn..ebbbbcdenwwoooon.yzAAy...hggggh.onwwwwnohGGGGGh."
        "...ee.....onno..ebbccddenooooppn.yAAAy...hggghh..poooop..hGGGh.."
        "...........n.....eccdde..nooppnn..yyy.....hhhh............hGh..."
        "..................eeee....nnnn.............................h...."
        ".........................u....u.v......vyyyyyyyy...........r...."
        "....t..............ww...u.uuuu.u..v..v..uuuuuuuu...oo.....rr...."
        "..yyy.z....ee.....wuuw...uu..uu.........vvvvvvvv..o..o...rwr...."
        ".yAzAy....ebde...wuuuuw..u....u.v......vvyvvvvyv.o.n..o...rwrr.."
        ".yzAAy....ebde...wuuuuw..u....u.........vyvvvvyv.o....o....rwr.."
        ".yAAAy.....ee.....wuuw...uu..uu...v..v..xxxxxxxx..o..o....rwr..."
        "..yyy..............ww...u.uuuu.u........xxxxxxxx...oo.....rr...."
        ".........................u....u.v..v...vyyyyyyyy..........r....."
        .endasset

; The snail in its shell, looking out twice, and rolling twice.
        .asset snail_images, sprites, size=32
        .art ".=0 k=85 w=86 f=87 g=88 h=89 B=107 C=108 E=110"
        "................................................................................................................................................................"
        ".............E...............................E...............................E.................................................................................."
        "........EEEEEEEEEEE.....................EEEEEEEEEEE.....................EEEEEEEEEEE.........................EEEEEEEE........................EEEEEEEE............"
        ".......EEEEEEEEEEEEE...................EEEEEEEEEEEEE...................EEEEEEEEEEEEE......................EEEBBBBBfEEE....................EEEBBBBBfEEE.........."
        ".....EEEEBBBBBBfffEEEE...............EEEEBBBBBBfffEEEE...............EEEEBBBBBBfffEEEE..................EEBBBBBBBfffffEE................EEBBBBBEEEEfffEE........"
        "....EEEBBBBBBBffffffEEE.............EEEBBBBBBBffffffEEEEE...........EEEBBBBBBBffffffEEE.....EEE........EEBBBBBBBfffffffEE..............EEBBBEEBBfffEEEfEE......."
        "...EEEBBBBBEEEEEEEfggEEE...........EEEBBBBBEEEEEEEfggEEwwE..EEE....EEEBBBBBEEEEEEEfggEEEE..EwwwE......EBBBBBBEEEEEEEEfgggE............EBBBEEBBBfffffffEEgE......"
        "..EEEBBBBEEBffffffEEggEEE.........EEEBBBBEEBffffffEEggEEwE.EwwwE..EEEBBBBEEBffffffEEggEEwE.EwkwE.....EBBBBBEEBfffffffEEgggE..........EBBBEBBBBfffffffgggEgE....."
        "..EEBBBBEBBffffffgggEggEE.........EEBBBBEBBffffffgggEggEwE.EwkwE..EEBBBBEBBffffffgggEggEwE.EwwwE....EEBBBBEBBfffffffgggEggEE........EEBBEBBBBfffffffgggggEEE...."
        ".EEBBBBEBBffffffgggggEggEE.......EEBBBBEBBffffffgggggEggEE.EwwwE.EEBBBBEBBffffffgggggEggEE..EBE.....EBBBBEBBfffffffgggggEggE........EBBEBBBBfffffffgggggggEE...."
        "EEEBBBEBBffffffgggggggEgEEE.....EEEBBBEBBffffffgggggggEgEEE.EBE.EEEBBBEBBffffffgggggggEgEEE.ECE....EBBBBEBBfffffffgggggggEggE......EBBBEBBBfffEEEEEEggggggEgE..."
        "EEBBBBEBffffEEEEEgggggEggEE.....EEBBBBEBffffEEEEEgggggEggEE.ECE.EEBBBBEBffffEEEEEgggggEggEE.ECE....EBBBBEBfffffEEEEggggggEggE......EBBEBBBffEEfffgggEggggggEE..."
        "EEBBBEBffffEfggggEgggggEhEE.....EEBBBEBffffEfggggEgggggEhEE.ECE.EEBBBEBffffEfggggEgggggEhEE..E....EEBBBEBffffEEfgggEEgggggEhEE....EEBBEBBfffEfffgggggEgggggEEE.."
        "EEBBBEffffEfggggggEggggEhEE.....EEBBBEffffEfggggggEggggEhEE..E..EEBBBEffffEfggggggEggggEhEE.......EBBBBEfffffEfgggggEgggggEhhE....EBBBEBfffEfffgggggggEggghhEE.."
        "EEBBBEffffEgggggggEggghEhEE.....EEBBBEffffEgggggggEggghEhEEE....EEBBBEffffEgggggggEggghEhEEE......EBBBBEffffEfgggggggEggghhhhE....EBBBEffffEffggggggggEgghhhEE.."
        "EEBBfEffffEggEggggEgghhEhEEE....EEBBfEffffEggEggggEgghhEhEEBE...EEBBfEffffEggEggggEgghhEhEEBE.....EBBBfEffffEggggggggEgghhhEhE....EBBBEffffEfgggEEgggggEhhhhEE.."
        "EEBffEfffggEggEggggghhhhhEE.....EEBffEfffggEggEggggghhhhhEBBBE..EEBffEfffggEggEggggghhhhhEBBBE....EBBffEffffgEggEggggEghhhhEhE....EBBfEffffEgggggggggggEhhhhEE.."
        "EEffffEfggggEEggggEhhhhEhEE.....EEffffEfggggEEggggEhhhhEhEBBBBE.EEffffEfggggEEggggEhhhhEhEBBBBE...EBfffEfffggEEgEggggEhhhhhEhE....EBffEffffgEggggEgggghEhhhhEE.."
        "EEffffEgggggggggggEhhhhEhEE.....EEffffEgggggggggggEhhhhEhEBBBBE.EEffffEgggggggggggEhhhhEhEBBBBE...EfffffEfgggggggggggEhhhhhEhE....EfffEfffggEEggEEggghhEhhhhEE.."
        "EEffffgEgggggggggEhhhhhEhEE.....EEffffgEgggggggggEhhhhhEhEBBBBE.EEffffgEgggggggggEhhhhhEhEBBBBE...EEffffEggggggggggghEhhhhEhEE....EEfffEfgggggEEgggghhEhhhhhEE.."
        "EEEffgggEgggggggEEhhhhhEEEE.....EEEffgggEgggggggEEhhhhhEEEBBBBBEEEEffgggEgggggggEEhhhhhEEEBBBBBE...EffffgEggggggggghEhhhhhEhE......EfffEggggggggggghhhEhhhhhE..."
        ".EEfgggggEEggggEEhhhhhEhEE.......EEfgggggEEggggEEhhhhhEhEBBBBBBE.EEfgggggEEggggEEhhhhhEhEBBBBBBE...EfffgggEggggggghEhhhhhhEhE......EfffgEggggggggghhhEhhhhhEE..."
        "..EEgggggggEEEhhhhhhhEhEE.........EEgggggggEEEhhhhhhhEhECBEEEEBE..EEgggggggEEEhhhhhhhEhECBEEEEBE....EfgggggEEggggEEhhhhhhEhE........EfgggEggggggghhhEhhhhhhE...."
        "..EEEgggggggghhhhhhhhEEEE.........EEEgggggggghhhhhhhhEEECBhhhEE...EEEgggggggghhhhhhhhEEECBhhhEE.....EEgggggggEEEEhhhhhhhhEEE........EEggggEEgggghhEEhhhhhhEE...."
        "...EEEgggggghhhhhhhEEEEE...........EEEgggggghhhhhhhEEEECCBBBBBE....EEEgggggghhhhhhhEEEECCBBBBBE......EggggggggghhhhhhhhhEhE..........EggggggEEEEEEhhhhhhhEE....."
        "....EEEgggghhhhhhhEEEEE.............EEEgggghhhhhhhEEEECCCBBBBBE.....EEEgggghhhhhhhEEEECCCBBBBBE.......EEgggggghhhhhhhhhEhE............EggggggghhhhhhhhhhhE......"
        ".....EBEEEhhhhhEEEEEBBBE............EBBEEEhhhhhEEEEEBBBCCBBBBE......EBBEEEhhhhhEEEEEBBBCCBBBBE.........EEgggghhhhhhhhEEEE..............EEgggghhhhhhhhhhEE......."
        "....EBBBEEEEEEEEEEEBBBBBE..........EBBBBEEEEEEEEEEEBBBBBCBBBBE.....EBBBBEEEEEEEEEEEBBBBBCBBBBE..........EEEghhhhhhhEEhEE................EEgghhhhhhhhhhEE........"
        "....ECCCCCCCCECCCCCCCCCCCE.........ECCCCCCCCCECCCCCCCCCCCCCCCCE....ECCCCCCCCCECCCCCCCCCCCCCCCCE...........EEEEEEEEEEEE....................EEEhhhhhhEEE.........."
        "...ECCCCCCCCCCCCCCCCCCCCCCE.......ECCCCCCCCCCCCCCCCCCCCCCCCCCCCE..ECCCCCCCCCCCCCCCCCCCCCCCCCCCCE............EEEEEEEE........................EEEEEEEE............"
        "...ECCCCCCCCCCCCCCCCCCCCCCCE......ECCCCCCCCCCCCCCCCCCCCCCCCCCCCC..ECCCCCCCCCCCCCCCCCCCCCCCCCCCCC................................................................"
        "..ECCCCCCCCCCCCCCCCCCCCCCCCCE....ECCCCCCCCCCCCCCCCCCCCCCCCCCCCCC.ECCCCCCCCCCCCCCCCCCCCCCCCCCCCCC................................................................"
        .endasset

; The eel: mouth shut, mouth open, body, tail.
        .asset eel_images, sprites, size=16
        .art ".=0 k=85 w=86 h=89 o=95 p=96 q=97 r=98 s=99 G=112"
        "....qqqqq...........qqqqq......................................."
        ".qqqssoooqqq.....qqqssoooqqq..........qqqq......................"
        "qoooooooooooq...qoooooooooooq.......qqqooqqq...................."
        "ooooooooorrroq..ooooooooorrroq....qqoosrrsooqq........qqqq......"
        "ooooooooorkrooq.ooooooooorkrooq...qooooooooooq......qqooooqq...."
        "soooooooorrooooqsoooooooorrooooq.qqooooooooooqq....qqosrrsoqq..."
        "sppppppppppppppqsppppppppppppppq.qppppppppppppq....qppppppppq..."
        "spppppppppppppppsppppppppppppppp.qppppppppppppq....qppppppppq..."
        "pppppppppppppppppppppppppGGGGGGG.qppppppppppppq....qppppppppq..."
        "ppppppppppqqqqqqpppppppppGhhhhhG.qppppppppppppq....qpppsspppq..."
        "pppppppppppwpwpwpppppppppGhhhhhG.qqppppssppppqq....qqppppppqq..."
        "ppppppppppppppq.pppppppppwGwGwGG..qppppppppppq......qqppppqq...."
        "qqqqqqqqqqqqqq..qqqqqqqqqqqqqq....qqppppppppqq........qqqq......"
        "qqqqqqqqqqqqq...qqqqqqqqqqqqq.......qqqppqqq...................."
        ".qqqqqqqqqqq.....qqqqqqqqqqq..........qqqq......................"
        "....qqqqq...........qqqqq......................................."
        .endasset

; The Mistake, two each of whole and halved.
        .asset mistake_images, sprites, size=32
        .art ".=0 k=85 w=86 i=90 j=91 l=92 m=93 F=111"
        "................................................................................................................................"
        "............................................mmmmmmmm............................................................................"
        ".........................................mmmjjjjjjjjmmm........................................................................."
        "........................................mjjjjjjjjjjjjjjm........................................................................"
        ".......................................mjjjjjjjjjjjjjjjjm......................................................................."
        "...........mmmmmmmmmm.................mjjjjjjjjjwwjjjjjjjm......................................................................"
        "........mmmjjjjjjjjjjmmm.............mjjjjjjjjjjkwjjjjjjjjm....................................................................."
        ".......mjjjjjjjjjjjjjjjjm............mjjjjjjjjjjjjjjjjjjjjm....................................................................."
        "......mjjjjjjjjjjjjjjjjjjm..........mjjjiiijjjjjjjjwwwwjjjjm...................................................................."
        ".....mjjjjjjjjjjwwjjjjjjjjm.........mjjjjjjwwwwwjjjwkkwjjjjm...................................................................."
        "....mjjjjjjjjjjjkwjjjjjjjjjm........mjjjjjjwwkkwjjjwwwwjjjjm...................................................................."
        "...mjjjiiijjjjjjjjjjjjjjjjjjm......mjjjjjjjwwkkwjjjjjjjjjjjjm..................................................................."
        "...mjjjjjjjjjjjjjjjwwwwjjjjjm......mjjjjjjjwwwwwjjjjjjjjjjjjm................................................mmmmmm............."
        "..mjjjjjjjjwwwwwjjjwkkwjjjjjjm.....mjjjiijjjjjjjjjjjjjjjjjllm..............................................mmjjjjjjmm..........."
        "..mjjjjjjjjwwkkwjjjwwwwjjjjjjm.....mjjjijjjjjjjjjjjjjjjjiillm.............................................mjjjjjjjjjjm.........."
        "..mjjjjjjjjwwkkwjjjjjjjjjjjjlm....mjjjjjjjjjjjjjjjjjjjjjillllm..............mmmmmmmm......................mjjjjjjjjjjm.........."
        ".mjjjjjjjjjwwwwwjjjjjjjjjjllllm...mjjjjjjjjjjjjjjjjjjjlllllllm............mmjjjjjjjjmm...................mjjjjjjjjjjjjm........."
        ".mjjjjjiijjjjjjjjjjjjjjjjlllllm...mjjjjjjjmmmmmmmmmmmmlllllllm...........mjjjjjjjjjjjjm..................mjiiwwwjjjjjjm........."
        ".mjjjjjijjjjjjjjjjjjjjjliillllm...mjjjjjjjmwmwmmwmwmwmlllliilm...........mjjjjjjjjjjjjm.................mjjjjwkwjjwwjjjm........"
        ".mjjjjjjjjjjjjjjjjjjjlllilllllm...mjjiijjjmmFFFFFFFFmmllllillm..........mjjiijjjjjjjjjjm................mjjjjwwwjjkwjjjm........"
        ".mjjjjjjjjmmmmmmmmmmmmllllllllm...mjjijjjjjmmmmmmmmmmllllllllm..........mjjjjwwwjjjjjjjm................mjjjjjjjjjjjjjlm........"
        ".mjjjjjjjjmwmwmmwmwmwmllllllllm...mjjjjjjjjjjjjjlllllllllllllm.........mjjjjjwkwjjwwjjjjm...............mjjjjjjjjjjjlllm........"
        ".mjjjjjjjjmmFFFFFFFFmmlllliillm...mjjjjjjjjjjjjllllllllllllllm.........mjjjjjwwwjjkwjjllm...............mjjjjjjjjjjllllm........"
        ".mjjjiijjjjmmmmmmmmmmlllllilllm...mjjjjjjjjjjllllllllllllllllm.........mjjjjjjjjjjjjllllm...............mjjjjmmmmmmllllm........"
        "mjjjjijjjjjjjllllllllllllllllllm..mjjjjjjjjjlllllllllllllllllm.........mjjjjjjjjjjjlllllm...............mjjjjmwmmwmllllm........"
        "mjjjjjjjjjjjlllllllllllllllllllm..mjjjjjjjjllllllllllllllllllm.........mjjjjjmmmmmmlllllm...............mjjjjjmmmmlllllm........"
        "mjjjjjjjjjlllllllllllllllllllllm..mjjjjjjllllllllllllllllllllm.........mjjjjjmwmmwmlllllm..............mjjjjjjllllllllllm......."
        "mjjjjjjjlllllllllllllllllllllllm..mjjjjjlllllllllllllllllllllm........mjjjjjjjmmmmlllllllm.............mjjjjjlllllllllllm......."
        "mjjjjjjllllllllllllllllllllllllm..mjjjjllllllllllllllllllllllm........mjjjjjlllllllllllllm.............mjjjjllllllllllllm......."
        "mjjjjllllllllllllllllllllllllllm..mjjjlllllllllllllllllllllllm........mjjjjllllllllllllllm.............mjjjlllllllllllllm......."
        "mjjllllllllllllllllllllllllllllm..mjlllllllllllllllllllllllllm........mjjllllllllllllllllm.............mjjllllllllllllllm......."
        ".mmmmmmmmmmmmmmmmmmmmmmmmmmmmmm....mmmmmmmmmmmmmmmmmmmmmmmmmm..........mmmmmmmmmmmmmmmmmm...............mmmmmmmmmmmmmmmm........"
        .endasset

; What is left of it.
        .asset mistake_drop_images, sprites, size=16
        .art ".=0 k=85 w=86 i=90 j=91 l=92 m=93"
        "................................"
        "................................"
        "................................"
        "......................mmmm......"
        ".....................mjjjjm....."
        ".....mmmmmm.........mjjjjjjm...."
        "....mjjjjjjm.......mjijwkkjjm..."
        "...mjjjjjjjjm......mjjjwkkjjm..."
        "..mjijjwkkjjjm.....mjjjjjjjjm..."
        "..mjjjjwkkjjjm.....mjjjjjjjlm..."
        "..mjjjjjjjjllm.....mjjjjjlllm..."
        "..mjjjjjjllllm.....mjjjjllllm..."
        "..mjjjjjlllllm....mjjjjllllllm.."
        ".mjjjjllllllllm...mjjjlllllllm.."
        ".mjjllllllllllm...mjlllllllllm.."
        "..mmmmmmmmmmmm.....mmmmmmmmmm..."
        .endasset
