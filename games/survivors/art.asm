; Pictures and colors.
;
; Color banks of 16: 0 is the slime, its weapons and the interface; 1 to 12 are the LOOK_ of each
; adventurer; 13 is the ground; 14 and 15 are all red and all white, for flashes. Pictures use entries
; 1 to 14 of a bank. Entry 15 and the 0 of the next bank are the letters of a color, as in the font.
        .asset colors, palette
        .byte 74, 132, 84, 0,  26, 24, 52, 0,  38, 84, 176, 0,  72, 152, 236, 0   ; 0: the slime and its things
        .byte 146, 216, 255, 0,  255, 255, 255, 0,  255, 140, 176, 0,  232, 68, 84, 0
        .byte 255, 212, 72, 0,  186, 116, 48, 0,  140, 232, 104, 0,  44, 150, 84, 0
        .byte 190, 132, 255, 0,  104, 66, 44, 0,  255, 166, 88, 0,  255, 255, 255, 0
        .byte 16, 16, 40, 0,  26, 24, 52, 0,  255, 220, 184, 0,  120, 72, 40, 0   ; 1: rookie
        .byte 176, 112, 56, 0,  72, 112, 184, 0,  120, 176, 232, 0,  255, 255, 255, 0
        .byte 216, 224, 236, 0,  120, 132, 156, 0,  40, 40, 80, 0,  200, 48, 64, 0
        .byte 255, 208, 64, 0,  140, 88, 52, 0,  0, 0, 0, 0,  255, 212, 72, 0
        .byte 16, 16, 40, 0,  26, 24, 52, 0,  255, 220, 184, 0,  104, 64, 148, 0   ; 2: thief
        .byte 156, 104, 200, 0,  80, 56, 108, 0,  120, 84, 150, 0,  255, 255, 255, 0
        .byte 216, 224, 236, 0,  120, 132, 156, 0,  40, 40, 80, 0,  200, 48, 64, 0
        .byte 255, 208, 64, 0,  140, 88, 52, 0,  0, 0, 0, 0,  146, 216, 255, 0
        .byte 16, 16, 40, 0,  26, 24, 52, 0,  255, 220, 184, 0,  168, 56, 48, 0   ; 3: fighter
        .byte 232, 96, 64, 0,  160, 100, 48, 0,  224, 152, 72, 0,  255, 255, 255, 0
        .byte 216, 224, 236, 0,  120, 132, 156, 0,  40, 40, 80, 0,  200, 48, 64, 0
        .byte 255, 208, 64, 0,  140, 88, 52, 0,  0, 0, 0, 0,  255, 120, 120, 0
        .byte 16, 16, 40, 0,  26, 24, 52, 0,  255, 220, 184, 0,  56, 64, 168, 0   ; 4: mage
        .byte 88, 108, 232, 0,  140, 72, 176, 0,  200, 120, 232, 0,  255, 255, 255, 0
        .byte 216, 224, 236, 0,  120, 132, 156, 0,  40, 40, 80, 0,  200, 48, 64, 0
        .byte 255, 208, 64, 0,  140, 88, 52, 0,  0, 0, 0, 0,  255, 255, 255, 0
        .byte 16, 16, 40, 0,  26, 24, 52, 0,  255, 220, 184, 0,  168, 40, 56, 0   ; 5: knight
        .byte 240, 72, 80, 0,  44, 76, 156, 0,  72, 120, 216, 0,  255, 255, 255, 0
        .byte 216, 224, 236, 0,  120, 132, 156, 0,  40, 40, 80, 0,  200, 48, 64, 0
        .byte 255, 208, 64, 0,  140, 88, 52, 0,  0, 0, 0, 0,  255, 255, 255, 0
        .byte 16, 16, 40, 0,  26, 24, 52, 0,  255, 220, 184, 0,  48, 48, 76, 0   ; 6: ninja
        .byte 72, 76, 108, 0,  160, 40, 56, 0,  232, 64, 72, 0,  255, 255, 255, 0
        .byte 216, 224, 236, 0,  120, 132, 156, 0,  40, 40, 80, 0,  200, 48, 64, 0
        .byte 255, 208, 64, 0,  140, 88, 52, 0,  0, 0, 0, 0,  255, 255, 255, 0
        .byte 16, 16, 40, 0,  26, 24, 52, 0,  255, 220, 184, 0,  208, 152, 48, 0   ; 7: lancer
        .byte 255, 216, 96, 0,  176, 180, 208, 0,  240, 240, 250, 0,  255, 255, 255, 0
        .byte 216, 224, 236, 0,  120, 132, 156, 0,  40, 40, 80, 0,  200, 48, 64, 0
        .byte 255, 208, 64, 0,  140, 88, 52, 0,  0, 0, 0, 0,  255, 255, 255, 0
        .byte 16, 16, 40, 0,  26, 24, 52, 0,  255, 220, 184, 0,  208, 160, 64, 0   ; 8: veteran
        .byte 255, 224, 120, 0,  168, 44, 56, 0,  232, 80, 72, 0,  255, 255, 255, 0
        .byte 216, 224, 236, 0,  120, 132, 156, 0,  40, 40, 80, 0,  200, 48, 64, 0
        .byte 255, 208, 64, 0,  140, 88, 52, 0,  0, 0, 0, 0,  255, 255, 255, 0
        .byte 16, 16, 40, 0,  26, 24, 52, 0,  255, 220, 184, 0,  216, 168, 56, 0   ; 9: paladin
        .byte 255, 232, 120, 0,  200, 184, 150, 0,  255, 250, 230, 0,  255, 255, 255, 0
        .byte 255, 224, 128, 0,  188, 136, 48, 0,  40, 40, 80, 0,  200, 48, 64, 0
        .byte 255, 208, 64, 0,  140, 88, 52, 0,  0, 0, 0, 0,  255, 255, 255, 0
        .byte 16, 16, 40, 0,  26, 24, 52, 0,  255, 220, 184, 0,  200, 120, 40, 0   ; 10: captain
        .byte 255, 184, 72, 0,  40, 112, 112, 0,  72, 168, 152, 0,  255, 255, 255, 0
        .byte 216, 224, 236, 0,  120, 132, 156, 0,  40, 40, 80, 0,  200, 48, 64, 0
        .byte 255, 208, 64, 0,  140, 88, 52, 0,  0, 0, 0, 0,  255, 255, 255, 0
        .byte 16, 16, 40, 0,  26, 24, 52, 0,  255, 220, 184, 0,  144, 32, 56, 0   ; 11: warlord
        .byte 224, 60, 76, 0,  60, 44, 80, 0,  96, 72, 112, 0,  255, 255, 255, 0
        .byte 170, 150, 190, 0,  96, 76, 120, 0,  40, 40, 80, 0,  200, 48, 64, 0
        .byte 255, 208, 64, 0,  140, 88, 52, 0,  0, 0, 0, 0,  255, 255, 255, 0
        .byte 16, 16, 40, 0,  26, 24, 52, 0,  255, 220, 184, 0,  224, 172, 64, 0   ; 12: hero
        .byte 255, 236, 140, 0,  40, 72, 168, 0,  64, 120, 232, 0,  255, 255, 255, 0
        .byte 216, 224, 236, 0,  120, 132, 156, 0,  40, 40, 80, 0,  200, 48, 64, 0
        .byte 255, 208, 64, 0,  140, 88, 52, 0,  0, 0, 0, 0,  255, 255, 255, 0
        .byte 16, 16, 40, 0,  74, 132, 84, 0,  66, 120, 78, 0,  58, 106, 72, 0   ; 13: ground
        .byte 92, 152, 92, 0,  112, 170, 98, 0,  240, 220, 120, 0,  236, 150, 160, 0
        .byte 232, 236, 240, 0,  128, 136, 140, 0,  98, 106, 114, 0,  150, 120, 210, 0
        .byte 0, 0, 0, 0,  0, 0, 0, 0,  0, 0, 0, 0,  255, 255, 255, 0
        .byte 16, 16, 40, 0,  240, 72, 84, 0,  240, 72, 84, 0,  240, 72, 84, 0   ; 14: red
        .byte 240, 72, 84, 0,  240, 72, 84, 0,  240, 72, 84, 0,  240, 72, 84, 0
        .byte 240, 72, 84, 0,  240, 72, 84, 0,  240, 72, 84, 0,  240, 72, 84, 0
        .byte 240, 72, 84, 0,  240, 72, 84, 0,  240, 72, 84, 0,  255, 255, 255, 0
        .byte 16, 16, 40, 0,  255, 255, 255, 0,  255, 255, 255, 0,  255, 255, 255, 0   ; 15: white
        .byte 255, 255, 255, 0,  255, 255, 255, 0,  255, 255, 255, 0,  255, 255, 255, 0
        .byte 255, 255, 255, 0,  255, 255, 255, 0,  255, 255, 255, 0,  255, 255, 255, 0
        .byte 255, 255, 255, 0,  255, 255, 255, 0,  255, 255, 255, 0,  255, 255, 255, 0
        .endasset

; ---- Adventurers. Two pictures each, walking to the right.

        .asset rookie_images, sprites, size=8
        .art ".=0 k=1 s=2 H=3 h=4 C=5 c=6 m=8"
        "..hhhh....hhhh.."
        ".hhhhhh..hhhhhh."
        ".hkskshH.hkskshH"
        ".Hssssh..Hssssh."
        "..cccc.m..cccc.m"
        ".sccccsm.sccccsm"
        "..CCCC....CCCC.."
        "..k..k.....kk..."
        .endasset

        .asset thief_images, sprites, size=8
        .art ".=0 k=1 s=2 H=3 h=4 c=6 w=7 m=8 M=9 y=12"
        "...hh..........."
        "..hhhh.....hh..."
        ".hhhhhh..hhhhhh."
        ".Hywywh..hywywh."
        ".HHHHHH..HHHHHH."
        "m.cccc.mm.cccc.m"
        "MsccccsmMsccccsm"
        "..k..k.....kk..."
        .endasset

        .asset fighter_images, sprites, size=8
        .art ".=0 k=1 s=2 h=4 C=5 c=6 w=7 m=8 M=9 Y=13"
        ".w....w..w....w."
        ".mmmmmm..mmmmmm."
        ".Mkskhm..Mkskhm."
        "..ssss.w..ssss.w"
        ".cccccmw.cccccmw"
        "mmccccswmmccccsw"
        "mMCCCCY.mMCCCCY."
        "..k..k.....kk..."
        .endasset

        .asset mage_images, sprites, size=8
        .art ".=0 k=1 s=2 H=3 h=4 C=5 c=6 e=10 y=12 Y=13"
        "...hh.......hh.."
        "..hhhy....hhhy.."
        ".hhhhhh..hhhhhh."
        "HHHHHHHHHHHHHHHH"
        "..kskse...ksks.y"
        ".ccssc.y.ccssc.Y"
        ".cccccsY.cccccsY"
        "CCCCCC.Y.CCCCCCY"
        .endasset

        .asset knight_images, sprites, size=8
        .art ".=0 k=1 s=2 h=4 C=5 c=6 w=7 m=8 M=9 y=12 Y=13"
        "..hhh......hhh.."
        ".mmmmmm..mmmmmm."
        ".mkkkkm..mkkkkm."
        ".MmmmmMw.MmmmmMw"
        "yccmmm.wyccmmm.w"
        "cccMmmswcccMmmsw"
        ".cCMMMMY.cCMMMMY"
        "..k..k.....kk..."
        .endasset

        .asset ninja_images, sprites, size=8
        .art ".=0 k=1 s=2 H=3 h=4 c=6 w=7 m=8"
        "..hhhhh..hhhhh.."
        ".hhhhhh..hhhhhh."
        "chkskskhchkskskh"
        "c.hhhhh..chhhhh."
        "..HHHH.w..HHHH.w"
        ".hccccmw.hccccmw"
        ".hHHHHm..hHHHHm."
        "..k..k.....kk..."
        .endasset

        .asset lancer_images, sprites, size=8
        .art ".=0 k=1 h=4 C=5 c=6 w=7 m=8 M=9 Y=13"
        "..hhh......hhh.."
        ".mmmmm...mmmmm.."
        ".mkkkm...mkkkm.."
        ".MmmmM...MmmmM.."
        "YYwwwwwwYYwwwwww"
        ".ccccm...ccccm.."
        ".CCCC....CCCC..."
        ".k...k....k.k..."
        .endasset

        .asset captain_images, sprites, size=16
        .art ".=0 k=1 s=2 h=4 C=5 c=6 w=7 m=8 M=9 E=11 y=12 Y=13"
        ".....kkkkk......................"
        "....khhhhhk..........kkkkk......"
        "...khhhhhhhk........khhhhhk....."
        "..khhhhhhhhhk......khhhhhhhk.k.."
        "..khhsshsshhkk....khhhhhhhhhkwk."
        "..khskssksshkwk...khhsshsshhkwk."
        "..khskssksshkwk...khskssksshkwk."
        "...ksssssshkkwk...khskssksshkwk."
        "..kEccccccEkkwk....ksssssshkkwk."
        ".kEmmccccmmkkwk...kEmmccccmmkwk."
        ".kEsmccccmsssYyk.kEEsmccccmssYyk"
        ".kEEccyyccEkkYk..kEEccyyccEkkYk."
        ".kEECCCCCCEk.k...kEECCCCCCEk.k.."
        "..kEMMMkMMMEk....kEEMMMkMMMk...."
        "...kmmk.kmmk......kkkmmkmmk....."
        "...kkkk.kkkk........kkkkkkk....."
        .endasset

        .asset hero_images, sprites, size=32
        .art ".=0 k=1 s=2 H=3 h=4 C=5 c=6 w=7 m=8 M=9 e=10 E=11 y=12 Y=13"
        "....kk......khhk.....kkkhwwwk................kk.........kkwk...."
        "...khhkkkk.kkhhhkkkkkhhhhwwwk.......kk......khhk.....kkkhwwwk..."
        "...khhhhhhkhhhhhhhhhhhhhhwwmk......khhkkkk.kkhhhkkkkkhhhhwwwk..."
        "....khhhhhhhhhhhhhhhhhhhhwwmk......khhhhhhkhhhhhhhhhhhhhhwwmk..."
        "....khhhhhhhhhhhhhhhhhhhkwwmk.......khhhhhhhhhhhhhhhhhhhhwwmk..."
        "....khhhhhhhhhhhhhhhhhhhkwwmk.......khhhhhhhhhhhhhhhhhhhkwwmk..."
        ".....khhhhhhhhhhhhhhhhhhkwwmk.......khhhhhhhhhhhhhhhhhhhkwwmk..."
        ".....khhhhhhhhhhhhhhhhhhkwwmk........khhhhhhhhhhhhhhhhhhkwwmk..."
        "......khhhhhhhhhhhhhhhHhkwwmk........khhhhhhhhhhhhhhhhhhkwwmk..."
        ".....khhhhhhhhhhhshhhhhHkwwmk.........khhhhhhhhhhhhhhhHhkwwmk..."
        "....khhhhhhhsshhssshhhhHHwwmk........khhhhhhhhhhhshhhhhHkwwmk..."
        "...khhhhkshswesssswehhsHHwwmk.......khhhhhhhsshhssshhhhHHwwmk..."
        "....kkhhhssseesssseeshsHHwwmk......khhhhkshswesssswehhsHHwwmk..."
        "......kkkksseesssseeskHkkwwmk.......kkhhhssseesssseeshsHHwwmk..."
        ".........ksseesssseeskk.kwwmk.........kkkksseesssseeskHkkwwmk..."
        ".........kkkssskkkskk...kwwmk............ksseesssseeskk.kwwmk..."
        "........kEmmmmmsmmmmmkkkkwwmk............kkkssskkkskk...kwwmk..."
        ".......kmmmmmmmmmmmmcmmmkwwmkk..........kEmmmmmsmmmmmkkkkwwmk..."
        ".......kmmmmmmmmmmmccmmyyyyyyyk........kmmmmmmmmmmmmcmmmkwwmkk.."
        ".......kmmmcmmmmmmmccmmsssYYkk.........kmmmmmmmmmmmccmmyyyyyyyk."
        "......kEmmmccmmmmmcccmmsssYYk..........kmmmcmmmmmmmccmmsssYYkk.."
        "......kEmmmcccccccccEkksssYYk..........kmmmccmmmmmcccmmsssYYk..."
        "......kEssmYYYYyyYYYYk.kkkYYk..........kmmmcccccccccEkksssYYk..."
        ".....kEEssYYYYYyyYYYYEk...kk..........kEssmYYYYyyYYYYEkkkkYYk..."
        ".....kEEssEcccccccccEEk...............kEssYYYYYyyYYYYEk...kk...."
        ".....kEEEEEcccccccccEEk...............kEssEcccccccccEEk........."
        "....kEEEEEEcccccccccEEk...............kEEEEcccccccccEEk........."
        "....kEEEEEECCCEEECCCEEEk..............kEEEECCCEEECCCEEEk........"
        "....kEEEEEEMMMMEEMMMMEEk.............kEEEEEMMMMEEMMMMEEk........"
        "...kEEEEEEEMMMMkkMMMMkk..............kEEEEEMMMMkkMMMMkk........."
        "....kkkkkkkCCCk.kMMMMk................kkkkkMMMMkkCCCk..........."
        "...........kkk...kkkk......................kkkk..kkk............"
        .endasset

; ---- The slime

; Standing, squashed, stretched, and eyes shut.
        .asset slime_images, sprites, size=16
        .art ".=0 k=1 d=2 m=3 l=4 w=5 p=6"
        "................................................................"
        "........................................kk......................"
        "........k.............................kkmmk....................."
        ".......kmk...........................kmmmmk.............k......."
        ".....kkmmmk.............kk..........kmmmmmmk...........kmk......"
        "....kmmmmmmk...........kmmk........kmlmmmmmmk........kkmmmk....."
        "...kmmmmmmmmk........kkmmmk........klllmmmmmk.......kmmmmmmk...."
        "..kmlllmmmmmmk.....kkmmmmmmkk......klllmmmmmk......kllmmmmmmk..."
        "..kmlllmmmmmmk....kmllmmmmmmmk....kmmlwkmmmwkk....kmlllmmmmmmk.."
        "..kmmlwkmmmwkk....kllllmmmmmmk....kmmmkkmmmkkk...kmmlllmmmmmmmk."
        ".kmmmmkkmmmkkmk..kmmllwkmmmwkmk...kmmmkkmmmkkk...kmmmmkkmmmkkmk."
        ".kmmmmkkmmmkkmk..kmmmmkkmmmkkmk...kmmpmmmkmmmp...kmmmmmmmmmmmmk."
        ".kmmmpmmmkmmmpk.kmmmmmkkmmmkkmmk.kmmmmmmmmmmmmk.kmmmmpmmmkmmmpmk"
        ".kmmmddddddmmmk.kmmmmpmmmkmmmpmk..kmmddddddmmk...kmmmmddddmmmmk."
        ".kddddddddddddk..kddddddddddddk...kddddddddddk...kddddddddddddk."
        "..kkkkkkkkkkkk....kkkkkkkkkkkk.....kkkkkkkkkk.....kkkkkkkkkkkk.."
        .endasset

; For the title.
        .asset big_slime_image, sprites, size=32
        .art ".=0 k=1 d=2 m=3 l=4 w=5 p=6 r=7"
        "................................"
        "................................"
        "................................"
        "................................"
        "................kkkk............"
        "...............kmmmmk..........."
        ".............kkmmmmmmk.........."
        "...........kkmmmmmmmmk.........."
        "..........kmmmmmmmmmmk.........."
        ".........kmmmmmmmmmmmmk........."
        "........kmmmmmmmmmmmmmmk........"
        ".......kmmmmmmmmmmmmmmmmk......."
        "......kmlllllmmmmmmmmmmmmk......"
        ".....kmllllllmmmmmmmmmmmmmk....."
        ".....kmlllllllmmmmmmmmmmmmk....."
        "....kmmlllllllmmmmmmmmmmmmmk...."
        "....kmmllllllkmmmmmmmmkmmmmk...."
        "....kmmmllllwwkmmmmmmwwkmmmk...."
        "...kmmmmmlllwwkmmmmmmwwkmmmmk..."
        "...kmmmmmmmmkkkmmmmmmkkkmmmmk..."
        "...kmmmmmmmmkkkmmmmmmkkkmmmmk..."
        "..kmmmmmmmmmkklmmmmmmkklmmmmmk.."
        "..kmmmmmmmmmkkkmkmmkmkkkmmmmmk.."
        "..kmmmmmpppmmkmmmrrmmmkmmpppmk.."
        "..kmmmmmpppmmmmmmrrmmmmmmpppmk.."
        "..kmmmmmmmmmmmmmmkkmmmmmmmmmmk.."
        "..kmmmmmmmmmmmmmmmmmmmmmmmmmmk.."
        "..kmmmmmmmddddddddddddmmmmmmmk.."
        "..kmmmmddddddddddddddddddmmmmk.."
        "...kmddddddddddddddddddddddmk..."
        "....kddddddddddddddddddddddk...."
        ".....kkkkkkkkkkkkkkkkkkkkkk....."
        .endasset

; ---- Things

; Spit; a spike to the right, up, and up and left; a droplet; and the wave from the Hero's sword.
        .asset shot_images, sprites, size=8
        .art ".=0 k=1 d=2 m=3 l=4 w=5 y=8 g=10 G=11"
        "...................k.....kkkkk....kkkk.....yyyy."
        "..llll.....k......kwk....kwggk...kllllk...ywwwy."
        ".lwlllm...kgk.....kwk....kgwgGk.klwlmmmk.ywwwy.."
        ".lllmmm.kkggggkk.kgggk...kggggGkklllmmmk.ywwy..."
        ".llmmmd.GggggwwGkGgggGk..kkGggk.klmmmddk.ywwy..."
        ".lmmmdd.kkGGGGkk.kGggk....kGGk..kmmmdddk.ywwwy.."
        "..mddd....kGk.....kGk......kk....kddddk...ywwwy."
        "..................kk..............kkkk.....yyyy."
        .endasset

        .asset puff_images, sprites, size=8
        .art ".=0 w=5"
        ".........ww..w..w......w"
        "..ww....wwww.ww........."
        ".wwwww...ww........w...."
        ".wwwwww.......w........."
        "..wwwww.w.....ww........"
        ".wwwww..ww..w.w.w.....w."
        "..w..w...w.www.........."
        "............w......w...w"
        .endasset

; Three sizes of gem, a heart and a magnet.
        .asset pickup_images, sprites, size=8
        .art ".=0 k=1 d=2 w=5 p=6 r=7 y=8 b=9 v=12"
        "...........kk.....kkkk...kk.kk...kkkkkk."
        "...kk.....kwyk...kwwppk.krrkrrk.krrkkbbk"
        "..kwpk...kwyyyk.kwwpprrkkrwrrrk.krrkkbbk"
        ".kwpvvk.kwyyyybkkwppprrkkrrrrrk.krrkkbbk"
        ".kpvvdk.kyyyybbkkppprrrk.krrrk..krrrbbbk"
        "..kvdk...kyybbk..kprrrk...krk....krrbbk."
        "...kk.....kbbk....krrk.....k......kkkk.."
        "...........kk......kk..................."
        .endasset

        .asset chest_image, sprites, size=16
        .art ".=0 k=1 w=5 y=8 b=9 B=13 o=14"
        "................"
        "................"
        "...kkkkkkkkkk..."
        "..kbbbbbbbbbbk.."
        ".kbooooooooobbk."
        ".kbooooooooobbk."
        ".kyyyyyyyyyyyyk."
        ".kkkkkkykkkkkkk."
        ".kBBBBywyBBBBBk."
        ".kBbbbykybbbbBk."
        ".kBbbbbybbbbbBk."
        ".kBbbbbbbbbbbBk."
        ".kyyyyyyyyyyyyk."
        ".kBBBBBBBBBBBBk."
        "..kkkkkkkkkkkk.."
        "................"
        .endasset

; Half of the bar under the slime, with 0 to 8 pixels full.
        .asset health_images, sprites, size=8
        .art ".=0 k=1 g=10 B=13"
        "kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkk"
        "BBBBBBBBgBBBBBBBggBBBBBBgggBBBBBggggBBBBgggggBBBggggggBBgggggggBgggggggg"
        "BBBBBBBBgBBBBBBBggBBBBBBgggBBBBBggggBBBBgggggBBBggggggBBgggggggBgggggggg"
        "kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkk"
        "........................................................................"
        "........................................................................"
        "........................................................................"
        "........................................................................"
        .endasset

; A quarter of the puddle for each level, the lower right one. The circle's middle is the top left corner.
        .asset puddle_images, sprites, size=32
        .art ".=0 g=10 G=11"
        "G...G...G...G.g.................G...G...G...G...Gg..............G...G...G...G...G...g...........G...G...G...G...G...G...g.......G...G...G...G...G...G...G...g..."
        ".G...G...G...Gg..................G...G...G...G...g...............G...G...G...G...G..g............G...G...G...G...G...G..g........G...G...G...G...G...G...G..g..."
        "..G...G...G...gg..................G...G...G...G..gg...............G...G...G...G...G.g.............G...G...G...G...G...G.g.........G...G...G...G...G...G...G.g..."
        "...G...G...G..g....................G...G...G...G.g.................G...G...G...G...Gg..............G...G...G...G...G...Gg..........G...G...G...G...G...G...Gg..."
        "G...G...G...Ggg.................G...G...G...G...Gg..............G...G...G...G...G...g...........G...G...G...G...G...G...g.......G...G...G...G...G...G...G...g..."
        ".G...G...G..gg...................G...G...G...G..gg...............G...G...G...G...G.gg............G...G...G...G...G...G..g........G...G...G...G...G...G...G..g..."
        "..G...G...Ggg.....................G...G...G...Ggg.................G...G...G...G...Ggg.............G...G...G...G...G...Ggg.........G...G...G...G...G...G...G.g..."
        "...G...G..gg.......................G...G...G..gg...................G...G...G...G..gg...............G...G...G...G...G...g...........G...G...G...G...G...G...gg..."
        "G...G...G.g.....................G...G...G...Ggg.................G...G...G...G...Ggg.............G...G...G...G...G...G.gg........G...G...G...G...G...G...G..g...."
        ".G...G...Gg......................G...G...G...g...................G...G...G...G..gg...............G...G...G...G...G...gg..........G...G...G...G...G...G...Ggg...."
        "..G...G..gg.......................G...G...G.gg....................G...G...G...Ggg.................G...G...G...G...G.gg............G...G...G...G...G...G..gg....."
        "...G...Ggg.........................G...G...Gg......................G...G...G...gg..................G...G...G...G...Ggg.............G...G...G...G...G...G.gg....."
        "G.gggggggg......................G...G...G..gg...................G...G...G...G.gg................G...G...G...G...G..gg...........G...G...G...G...G...G...gg......"
        "gggggggg.........................G...G...G.g.....................G...G...G...Ggg.................G...G...G...G...Ggg.............G...G...G...G...G...G.gg......."
        "g.................................G...G..ggg......................G...G...G..gg...................G...G...G...G...g...............G...G...G...G...G...gg........"
        "...................................gggggggg........................G...G...G.g.....................G...G...G...G.gg................G...G...G...G...G..gg........"
        "................................gggggggg........................G...G...G...gg..................G...G...G...G...Gg..............G...G...G...G...G...Ggg........."
        "................................g................................G...G...Gggg....................G...G...G...G..gg...............G...G...G...G...G...g.........."
        "..................................................................Ggggggggg.......................G...G...G...Ggg.................G...G...G...G...G.gg.........."
        "................................................................ggggggg............................G...G...G..gg...................G...G...G...G...gg..........."
        "................................................................gg..............................G...G...G...Gggg................G...G...G...G...G..gg..........."
        ".................................................................................................G...G...Ggggg...................G...G...G...G...Ggg............"
        "..................................................................................................Gggggggggg......................G...G...G...G..gg............."
        "................................................................................................gggggg.............................G...G...G...Ggg.............."
        "................................................................................................gg..............................G...G...G...G.ggg..............."
        ".................................................................................................................................G...G...Gggggg................."
        "..................................................................................................................................G.gggggggg...................."
        "................................................................................................................................gggggg.........................."
        "................................................................................................................................gg.............................."
        "................................................................................................................................................................"
        "................................................................................................................................................................"
        "................................................................................................................................................................"
        .endasset

        .asset geyser_images, sprites, size=32
        .art ".=0 k=1 d=2 m=3 l=4 w=5"
        "........................................kk....klk.....kk........................................"
        ".......................................kllk..klllk...kllk......................................."
        "......................................kllllkklllllk.kllllk......................................"
        "......................................kllllklllwwllkkllllk......................................"
        ".......................................kllkklllwwlllkkllk......................................."
        "......................................kkkk.kllwwwwllk.kk...........................ll..........."
        ".....................................kllk..kllwwwwllk...kk.................ll.....llll.........."
        "....................................kllllk.kllwwwwllk..kllk...............llll....llll.........."
        "....................................kllllk.kllwwwwllk.kllllk..............llll.....ll..........."
        ".....................................kllk..kllwwwwllk.kllllk...............ll..................."
        "......................................kk...kllwwwwllk..kllk..........ll........................."
        "...........................................kllwwwwllk...kk..........llll.................ll....."
        "....................................kk.....kllwwwwllk...............llll.......ll.......llll...."
        "...................................kllk...klllwwwwlllk....kk.........ll.......llll......llll...."
        "..................................kllllk..klllwwwwlllk...kllk..............dddllllddd....ll....."
        "..................................kllllkkkklllwwwwlllkkkkllllk..........dddddddllddddddd........"
        "...................................kllkkdddlllwwwwllldddkllllk........ddddd..........ddddd......"
        "............kkkkkkkk................kkddmmmlllwwwwlllmmmddllk.......dddd................dddd...."
        "..........kkddddddddkk..............kddmmmmlllwwwwlllmmmmddk.......ddd....................ddd..."
        ".........kddddmmmmddddk............kddmmmmmlllwwwwlllmmmmmddk......dd......................dd..."
        "........kddmmllllllmmddk..........kddmmmmmmlllwwwwlllmmmmmmddk....dd........................dd.."
        ".......kddmmmllllllmmmddk.........kddmmmmmmlllwwwwlllmmmmmmddk....dd........................dd.."
        ".......kddmmmmmmmmmmmmddk.........kddmmmmmmmmmmmmmmmmmmmmmmddk....dd........................dd.."
        "........kddmmmmmmmmmmddk..........kdddmmmmmmmmmmmmmmmmmmmmdddk....dd........................dd.."
        ".........kddddmmmmddddk............kdddmmmmmmmmmmmmmmmmmmdddk......dd......................dd..."
        "..........kkddddddddkk..............kdddmmmmmmmmmmmmmmmmdddk.......ddd....................ddd..."
        "............kkkkkkkk.................kdddddmmmmmmmmmmdddddk.........dddd................dddd...."
        "......................................kkddddddddddddddddkk............ddddd..........ddddd......"
        "........................................kkkddddddddddkkk................dddddddddddddddd........"
        "...........................................kkkkkkkkkk......................dddddddddd..........."
        "................................................................................................"
        "................................................................................................"
        .endasset

; One for each upgrade, then the snack.
        .asset icon_images, sprites, size=16
        .art ".=0 k=1 d=2 m=3 l=4 w=5 p=6 r=7 y=8 b=9 g=10 G=11 v=12 B=13 o=14"
        "......................kmmk...............kk.....kgggggggkkk........k........k..........krk............kbbk...........................kkkkkk...........................krrk......"
        ".......kk............kmwmmk.............kggk.....kkggggggggkkkk...klk..kk..klk.........krk............kbbk.......kkk...kkk.........kkrrrrrrkk......kkkk..kkkk.......kkrrrrkk...."
        "......kmmk..........kmwwmmmk........kk.kgwggk......kGGGGGGGGGGGk.klllkkllkklllk........krrk.........kkyyyykk....kvvvk.kvvvk.......krrrrrrrrrrk....krrrrkkrrrrk.....kppprrpppk..."
        ".....kmmmmk.........kmmmmmmk.......kggkkggggk....kkGGGGGGGGkkkk...klkkllllkklk........krrrk.k......kyyyyyyyyk....kvvvk.kvvvk......krrrrrrrrrrk...krrprrrrrrrrrk...kppppppppppk.."
        ".....kmmmmk..........kmmmmk.......kgwggkkggk....kGGGGGGGkkk......kkk.kllllk.kkk.....k.krrrkkrk....kyywwwwwwyyk....kvvvk.kvvvk....krrrrkkkkrrrrk.krrppprrrrrrrrrk..kpppppppyppk.."
        "....kmmmmmmk..........kmmk........kggggk.kkkk....kkkkkkkkk......klllkklwwlkklllk...krkkrrrrrrk...kyywwwkkwwwyyk...kvvvvkkvvvvk...krrrk....krrrk.krrppprrrrrrrrrk.kpppwppppppppk."
        "...kmmmmmmmmk..........kk..........kggkkkkkwgk...kggggggggkkk...klllkklwwlkklllk..krrrroorrrrk...kyywwwkkwwwyyk....kvvvvkkvvvvk..krrrk....krrrk.krrrrrrrrrrrrrrk.kppppplppppppk."
        "..kmmwwmmmmmmk....kkk.kllk.kkk.....kkGGGGGGggk....kggggggggggk...kkk.klwwlk.kkk...krrrroorrrrk...kywwwwkkwwwwyk.....kvvvvkkvvvvkkrrrrk....krrrrk.krrrrrrrrrrrrk..kppppppppppppk."
        "..kmmwwmmmmmmk...kmmmkkllkkmmmk...kGggggggggGk....kGGGGGGGGGGk......kllwwlk.......krrroooorrrk..kyywwwwkkkkkwyyk....kvvvvkkvvvvkkrrrrk....krrrrk..krrrrrrrrrrk...kppppppppppppk."
        "..kmmwwmdddmmk..kmwwmmkllkmwmmmk.kGggggggggggGk..kGGGGGGGGkkk.......kllwwllk......krroooooorrk...kywwwwkkkkkwyk....kvvvvkkvvvvk.krrrrk....krrrrk..krrrrrrrrrrk...kbbbbBbbBbbbbk."
        "..kmmwwdddddmk..kmwwmmkkkkmwwmmkkGggggggggggggGk.kkkkkkkkk.........kkllwwllkk....krrroooooorrrk..kyywwwwwwwwyyk...kvvvvkkvvvvk..krrrrk....krrrrk...krrrrrrrrk....kbbbbBbbBbbbk.."
        "..kmmmdddddddk..kmmmmmk..kmmmmmkkGGggggggggggGGkkgggggggkkk.......kddllwwllddk....kroooyyooork...kyywwwwwwwwyyk...kvvvk.kvvvk...kwwwwk....kwwwwk....krrrrrrk......kbbbBbbBbbbk.."
        "...kmmmdddddk...kmmmmmk..kmmmmmk.kGGggggggggGGk..kkggggggggkkkk..kdddllwwlldddk...krooyyyyoork....kyywwwwwwyyk...kvvvk.kvvvk....kwwwwk....kwwwwk.....krrrrk.......kbbbBbbBbbbk.."
        "....kkmmdddk.....kmmmk....kmmmk...kGGGGGGGGGGk.....kGGGGGGGGGGGk.kddddddddddddk....kroyyyyork......kyyyyyyyyk...kvvvk.kvvvk.....kwwwwk....kwwwwk......krrk........kbbbBbbBbbk..."
        "......kkkkk.......kkk......kkk.....kkGGGGGGkk....kkGGGGGGGGkkkk...kddddddddddk......kroyyork........kkyyyykk.....kkk...kkk.......kkkk......kkkk........kk..........kbbBbbBbbk..."
        ".....................................kkkkkk.....kGGGGGGGkkk........kkkddddkkk........kkkkkk...........kkkk..........................................................kkkkkkkk...."
        .endasset

        .asset logo_images, sprites, size=16
        .art ".=0 k=1 w=5 g=10 G=11"
        ".kkkkkkkkkkkk....kkk................kkkkkk.......kkk......kkk....kkkkkkkkkkkk..."
        "kwgwwgwwgwwgwk..kwgwk..............kwgwwgwk.....kwgwk....kwgwk..kwgwwgwwgwwgwk.."
        "kggggggggggggk..kgggk..............kggggggk.....kgggk....kgggk..kggggggggggggk.."
        "kgggGGGGGGGGGk..kgggk..............kggggggk.....kgggkkkkkkgggk..kgggGGGGGGGGGk.."
        "kgggkkkkkkkkk...kgggk..............kggggggk.....kgggwgwwgwgggk..kgggkkkkkkkkk..."
        "kgggk...........kgggk..............kggggggk.....kggggggggggggk..kgggk..........."
        "kgggkkkkkkkkk...kgggk..............kggggggk.....kggggggggggggk..kgggkkkkkk......"
        "kgggwgwwgwwgwk..kgggk..............kggggggk.....kggggggggggggk..kgggwgwwgwk....."
        "kggggggggggggk..kgggk..............kggggggk.....kggggggggggggk..kgggggggggk....."
        "kGGGGGGGGGgggk..kgggk..............kggggggk.....kgggGGGGGGgggk..kgggGGGGGGk....."
        ".kkkkkkkkkgggk..kgggk..............kggggggk.....kgggkkkkkkgggk..kgggkkkkkk......"
        ".........kgggk..kgggk..............kggggggk.....kgggk....kgggk..kgggk..........."
        ".kkkkkkkkkgggk..kgggkkkkkkkkk......kggggggk.....kgggk....kgggk..kgggkkkkkkkkk..."
        "kwgwwgwwgwgggk..kgggwgwwgwwgwk.....kggggggk.....kgggk....kgggk..kgggwgwwgwwgwk.."
        "kggggggggggggk..kggggggggggggk.....kggggggk.....kgggk....kgggk..kggggggggggggk.."
        "kGGGGGGGGGGGGk..kGGGGGGGGGGGGk.....kGGGGGGk.....kGGGk....kGGGk..kGGGGGGGGGGGGk.."
        .endasset

; ---- Tiles

; Two plain ones, grass, flowers and stones.
        .asset ground_tiles, tiles
        .art ".=0 g=1 G=2 d=3 l=4 y=6 r=7 w=8 s=9 p=10"
        "gggggggggGgggggggggggggggggggggggggggggGggGggggggggggggggggggggg"
        "gggggggggggggGggGgglgggggGggglGgggwgggggggggrggGgGswwgggggGggggg"
        "gGggggggggggGgggglglgglgglgglggggwywgggggggryrgggssswsgggggsgggg"
        "gggggggggggggggggglGglggggllGgggGgwgggggggggrggggsspssggGgspdGgg"
        "gGgggggggggGgggggggdggggggdgggggggdggwggGgggdggggppppdggggggggsg"
        "gggggggggggggggggggggggGggggggggggggwywgggggggggGgdddggggggggpdg"
        "gggggggggggggggggggggggggggggggggggggwggggggggggGgggggggggGggggg"
        "ggggggGGggggggggggggGgggggGggggggggggggggggggGgggggggggggggggggg"
        .endasset

; Colon, plus, and a card's pips: a level the slime has, the one it would get, and one still to come.
        .asset marks, tiles
        .art ".=0 k=1 d=2 w=15 s=16 y=8 p=6"
        "........................................"
        "..ww.......ww......kkk.....kkk.....kkk.."
        "..wws......wws....kyyyk...kpppk...kdddk."
        "...ss....wwwwww...kyyyk...kpppk...kdddk."
        "..ww......swwsss..kyyyk...kpppk...kdddk."
        "..wws......wws.....kkk.....kkk.....kkk.."
        "...ss.......ss.........................."
        "........................................"
        .endasset

; The experience bar with 0 to 8 pixels full, the boss bar with 0 to 4 quarters full, the backs of a panel, a card and the chosen card, and a shade.
        .asset panel_tiles, tiles
        .art ".=0 k=1 d=2 m=3 r=7 v=12 B=13"
        "kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkk........................................kkkkkkkkddddddddmmmmmmmmk.k.k.k."
        "BBBBBBBBvBBBBBBBvvBBBBBBvvvBBBBBvvvvBBBBvvvvvBBBvvvvvvBBvvvvvvvBvvvvvvvv........................................kkkkkkkkddddddddmmmmmmmm.k.k.k.k"
        "BBBBBBBBvBBBBBBBvvBBBBBBvvvBBBBBvvvvBBBBvvvvvBBBvvvvvvBBvvvvvvvBvvvvvvvv........................................kkkkkkkkddddddddmmmmmmmmk.k.k.k."
        "BBBBBBBBvBBBBBBBvvBBBBBBvvvBBBBBvvvvBBBBvvvvvBBBvvvvvvBBvvvvvvvBvvvvvvvvkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkddddddddmmmmmmmm.k.k.k.k"
        "kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkBBBBBBBBrrBBBBBBrrrrBBBBrrrrrrBBrrrrrrrrkkkkkkkkddddddddmmmmmmmmk.k.k.k."
        "........................................................................BBBBBBBBrrBBBBBBrrrrBBBBrrrrrrBBrrrrrrrrkkkkkkkkddddddddmmmmmmmm.k.k.k.k"
        "........................................................................BBBBBBBBrrBBBBBBrrrrBBBBrrrrrrBBrrrrrrrrkkkkkkkkddddddddmmmmmmmmk.k.k.k."
        "........................................................................kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkddddddddmmmmmmmm.k.k.k.k"
        .endasset
