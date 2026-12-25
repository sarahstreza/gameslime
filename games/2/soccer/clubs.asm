; The countries, clubs and names of players. `node scripts/draw-soccer.mjs` writes this file from
; scripts/soccer-clubs.mjs; do not edit it.

COUNTRIES = 4
DIVISIONS = 2
LEAGUES = COUNTRIES * DIVISIONS
LEAGUE_CLUBS = 12
CLUBS = LEAGUES * LEAGUE_CLUBS
CLUB_PLAYERS = 18

country_names: .long country_0, country_1, country_2, country_3
country_0: .byte 69, 110, 103, 108, 97, 110, 100, 0
country_1: .byte 83, 112, 97, 105, 110, 0
country_2: .byte 71, 101, 114, 109, 97, 110, 121, 0
country_3: .byte 73, 116, 97, 108, 121, 0
league_names: .long league_0_0, league_0_1, league_1_0, league_1_1, league_2_0, league_2_1, league_3_0, league_3_1
league_0_0: .byte 67, 114, 111, 119, 110, 32, 76, 101, 97, 103, 117, 101, 0
league_0_1: .byte 83, 104, 105, 101, 108, 100, 32, 76, 101, 97, 103, 117, 101, 0
league_1_0: .byte 76, 105, 103, 97, 32, 67, 111, 114, 111, 110, 97, 0
league_1_1: .byte 76, 105, 103, 97, 32, 80, 108, 97, 116, 97, 0
league_2_0: .byte 75, 97, 105, 115, 101, 114, 108, 105, 103, 97, 0
league_2_1: .byte 82, 105, 116, 116, 101, 114, 108, 105, 103, 97, 0
league_3_0: .byte 83, 101, 114, 105, 101, 32, 73, 109, 112, 101, 114, 105, 97, 108, 101, 0
league_3_1: .byte 83, 101, 114, 105, 101, 32, 67, 97, 100, 101, 116, 116, 97, 0

; A club: its name, three letters, how good it is, and two kits. A kit has the two colors of the shirt, its
; pattern, the shorts, the socks, the sleeves and the numbers.
CLUB_NAME = 0
CLUB_SHORT = 4
CLUB_STRENGTH = 8
CLUB_HOME = 12
CLUB_AWAY = 26
CLUB_SIZE = 40
KIT_FIRST = 0
KIT_SECOND = 2
KIT_PATTERN = 4
KIT_SHORTS = 6
KIT_SOCKS = 8
KIT_SLEEVE = 10
KIT_INK = 12
KIT_SIZE = 14
clubs:
        .long club_0
        .byte 75, 73, 78, 0
        .word 86, 0
        .word rgb(208, 32, 48), rgb(244, 244, 244), PATTERN_PLAIN, rgb(244, 244, 244), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .word rgb(20, 42, 102), rgb(208, 32, 48), PATTERN_YOKE, rgb(20, 42, 102), rgb(20, 42, 102), rgb(20, 42, 102), rgb(248, 248, 248)
        .long club_1
        .byte 82, 65, 86, 0
        .word 84, 0
        .word rgb(112, 184, 240), rgb(244, 244, 244), PATTERN_PLAIN, rgb(244, 244, 244), rgb(112, 184, 240), rgb(112, 184, 240), rgb(24, 24, 40)
        .word rgb(32, 32, 44), rgb(112, 184, 240), PATTERN_YOKE, rgb(32, 32, 44), rgb(32, 32, 44), rgb(32, 32, 44), rgb(248, 248, 248)
        .long club_2
        .byte 65, 76, 68, 0
        .word 81, 0
        .word rgb(244, 244, 244), rgb(20, 42, 102), PATTERN_PLAIN, rgb(20, 42, 102), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .word rgb(248, 208, 40), rgb(244, 244, 244), PATTERN_YOKE, rgb(248, 208, 40), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .long club_3
        .byte 66, 76, 65, 0
        .word 80, 0
        .word rgb(32, 32, 44), rgb(244, 244, 244), PATTERN_STRIPES, rgb(32, 32, 44), rgb(32, 32, 44), rgb(32, 32, 44), rgb(248, 216, 40)
        .word rgb(24, 160, 160), rgb(32, 32, 44), PATTERN_YOKE, rgb(24, 160, 160), rgb(24, 160, 160), rgb(24, 160, 160), rgb(248, 248, 248)
        .long club_4
        .byte 84, 72, 79, 0
        .word 77, 0
        .word rgb(32, 80, 200), rgb(244, 244, 244), PATTERN_HALVES, rgb(244, 244, 244), rgb(32, 80, 200), rgb(32, 80, 200), rgb(248, 216, 40)
        .word rgb(208, 32, 48), rgb(32, 80, 200), PATTERN_YOKE, rgb(208, 32, 48), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .long club_5
        .byte 72, 65, 82, 0
        .word 76, 0
        .word rgb(20, 42, 102), rgb(244, 244, 244), PATTERN_STRIPES, rgb(20, 42, 102), rgb(20, 42, 102), rgb(20, 42, 102), rgb(248, 216, 40)
        .word rgb(240, 120, 32), rgb(20, 42, 102), PATTERN_YOKE, rgb(240, 120, 32), rgb(240, 120, 32), rgb(240, 120, 32), rgb(24, 24, 40)
        .long club_6
        .byte 69, 65, 83, 0
        .word 74, 0
        .word rgb(248, 208, 40), rgb(32, 32, 44), PATTERN_PLAIN, rgb(32, 32, 44), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .word rgb(32, 80, 200), rgb(248, 208, 40), PATTERN_YOKE, rgb(32, 80, 200), rgb(32, 80, 200), rgb(32, 80, 200), rgb(248, 248, 248)
        .long club_7
        .byte 67, 82, 79, 0
        .word 73, 0
        .word rgb(240, 120, 32), rgb(32, 32, 44), PATTERN_PLAIN, rgb(32, 32, 44), rgb(240, 120, 32), rgb(240, 120, 32), rgb(24, 24, 40)
        .word rgb(244, 244, 244), rgb(240, 120, 32), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_8
        .byte 70, 69, 82, 0
        .word 72, 0
        .word rgb(24, 136, 72), rgb(32, 32, 44), PATTERN_SASH, rgb(32, 32, 44), rgb(24, 136, 72), rgb(24, 136, 72), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(24, 136, 72), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_9
        .byte 83, 73, 76, 0
        .word 71, 0
        .word rgb(32, 80, 200), rgb(244, 244, 244), PATTERN_HOOPS, rgb(244, 244, 244), rgb(208, 32, 48), rgb(32, 80, 200), rgb(248, 216, 40)
        .word rgb(140, 144, 160), rgb(32, 80, 200), PATTERN_YOKE, rgb(140, 144, 160), rgb(140, 144, 160), rgb(140, 144, 160), rgb(24, 24, 40)
        .long club_10
        .byte 77, 69, 82, 0
        .word 69, 0
        .word rgb(128, 24, 48), rgb(112, 184, 240), PATTERN_SIDES, rgb(244, 244, 244), rgb(112, 184, 240), rgb(112, 184, 240), rgb(248, 248, 248)
        .word rgb(248, 208, 40), rgb(128, 24, 48), PATTERN_YOKE, rgb(248, 208, 40), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .long club_11
        .byte 70, 79, 88, 0
        .word 68, 0
        .word rgb(208, 32, 48), rgb(244, 244, 244), PATTERN_SASH, rgb(244, 244, 244), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .word rgb(24, 136, 72), rgb(208, 32, 48), PATTERN_YOKE, rgb(24, 136, 72), rgb(24, 136, 72), rgb(24, 136, 72), rgb(248, 248, 248)
        .long club_12
        .byte 67, 79, 80, 0
        .word 66, 0
        .word rgb(128, 24, 48), rgb(112, 184, 240), PATTERN_YOKE, rgb(112, 184, 240), rgb(128, 24, 48), rgb(112, 184, 240), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(128, 24, 48), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_13
        .byte 71, 82, 69, 0
        .word 65, 0
        .word rgb(244, 244, 244), rgb(32, 32, 44), PATTERN_BAND, rgb(32, 32, 44), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .word rgb(208, 32, 48), rgb(244, 244, 244), PATTERN_YOKE, rgb(208, 32, 48), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .long club_14
        .byte 65, 83, 72, 0
        .word 64, 0
        .word rgb(106, 48, 160), rgb(244, 244, 244), PATTERN_PLAIN, rgb(244, 244, 244), rgb(106, 48, 160), rgb(106, 48, 160), rgb(248, 248, 248)
        .word rgb(248, 208, 40), rgb(106, 48, 160), PATTERN_YOKE, rgb(248, 208, 40), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .long club_15
        .byte 68, 85, 78, 0
        .word 63, 0
        .word rgb(208, 32, 48), rgb(32, 32, 44), PATTERN_STRIPES, rgb(32, 32, 44), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .word rgb(112, 184, 240), rgb(208, 32, 48), PATTERN_YOKE, rgb(112, 184, 240), rgb(112, 184, 240), rgb(112, 184, 240), rgb(24, 24, 40)
        .long club_16
        .byte 73, 82, 79, 0
        .word 62, 0
        .word rgb(32, 32, 44), rgb(240, 120, 32), PATTERN_SIDES, rgb(32, 32, 44), rgb(240, 120, 32), rgb(240, 120, 32), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(32, 32, 44), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_17
        .byte 76, 65, 82, 0
        .word 61, 0
        .word rgb(32, 80, 200), rgb(248, 208, 40), PATTERN_PLAIN, rgb(248, 208, 40), rgb(32, 80, 200), rgb(32, 80, 200), rgb(248, 248, 248)
        .word rgb(24, 136, 72), rgb(32, 80, 200), PATTERN_YOKE, rgb(24, 136, 72), rgb(24, 136, 72), rgb(24, 136, 72), rgb(248, 248, 248)
        .long club_18
        .byte 79, 88, 77, 0
        .word 60, 0
        .word rgb(248, 208, 40), rgb(32, 80, 200), PATTERN_CENTER, rgb(32, 80, 200), rgb(248, 208, 40), rgb(248, 208, 40), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(248, 208, 40), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_19
        .byte 70, 69, 78, 0
        .word 59, 0
        .word rgb(24, 136, 72), rgb(244, 244, 244), PATTERN_HOOPS, rgb(244, 244, 244), rgb(24, 136, 72), rgb(24, 136, 72), rgb(248, 216, 40)
        .word rgb(106, 48, 160), rgb(24, 136, 72), PATTERN_YOKE, rgb(106, 48, 160), rgb(106, 48, 160), rgb(106, 48, 160), rgb(248, 248, 248)
        .long club_20
        .byte 72, 79, 76, 0
        .word 58, 0
        .word rgb(112, 184, 240), rgb(128, 24, 48), PATTERN_PLAIN, rgb(128, 24, 48), rgb(112, 184, 240), rgb(112, 184, 240), rgb(24, 24, 40)
        .word rgb(244, 244, 244), rgb(112, 184, 240), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_21
        .byte 80, 69, 78, 0
        .word 57, 0
        .word rgb(244, 244, 244), rgb(208, 32, 48), PATTERN_SASH, rgb(208, 32, 48), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .word rgb(20, 42, 102), rgb(244, 244, 244), PATTERN_YOKE, rgb(20, 42, 102), rgb(20, 42, 102), rgb(20, 42, 102), rgb(248, 248, 248)
        .long club_22
        .byte 83, 65, 76, 0
        .word 56, 0
        .word rgb(24, 160, 160), rgb(244, 244, 244), PATTERN_HALVES, rgb(32, 32, 44), rgb(24, 160, 160), rgb(24, 160, 160), rgb(24, 24, 40)
        .word rgb(240, 120, 32), rgb(24, 160, 160), PATTERN_YOKE, rgb(240, 120, 32), rgb(240, 120, 32), rgb(240, 120, 32), rgb(24, 24, 40)
        .long club_23
        .byte 66, 82, 65, 0
        .word 55, 0
        .word rgb(232, 120, 176), rgb(32, 32, 44), PATTERN_PLAIN, rgb(32, 32, 44), rgb(232, 120, 176), rgb(232, 120, 176), rgb(24, 24, 40)
        .word rgb(244, 244, 244), rgb(232, 120, 176), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_24
        .byte 86, 65, 76, 0
        .word 88, 0
        .word rgb(244, 244, 244), rgb(106, 48, 160), PATTERN_PLAIN, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .word rgb(20, 42, 102), rgb(244, 244, 244), PATTERN_YOKE, rgb(20, 42, 102), rgb(20, 42, 102), rgb(20, 42, 102), rgb(248, 248, 248)
        .long club_25
        .byte 77, 73, 82, 0
        .word 84, 0
        .word rgb(208, 32, 48), rgb(244, 244, 244), PATTERN_STRIPES, rgb(32, 80, 200), rgb(208, 32, 48), rgb(208, 32, 48), rgb(24, 24, 40)
        .word rgb(32, 32, 44), rgb(208, 32, 48), PATTERN_YOKE, rgb(32, 32, 44), rgb(32, 32, 44), rgb(32, 32, 44), rgb(248, 248, 248)
        .long club_26
        .byte 85, 67, 79, 0
        .word 82, 0
        .word rgb(24, 136, 72), rgb(244, 244, 244), PATTERN_STRIPES, rgb(244, 244, 244), rgb(24, 136, 72), rgb(24, 136, 72), rgb(248, 216, 40)
        .word rgb(240, 120, 32), rgb(24, 136, 72), PATTERN_YOKE, rgb(240, 120, 32), rgb(240, 120, 32), rgb(240, 120, 32), rgb(24, 24, 40)
        .long club_27
        .byte 82, 73, 79, 0
        .word 79, 0
        .word rgb(32, 80, 200), rgb(128, 24, 48), PATTERN_HALVES, rgb(32, 80, 200), rgb(32, 80, 200), rgb(32, 80, 200), rgb(248, 248, 248)
        .word rgb(248, 208, 40), rgb(32, 80, 200), PATTERN_YOKE, rgb(248, 208, 40), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .long club_28
        .byte 67, 65, 83, 0
        .word 77, 0
        .word rgb(248, 208, 40), rgb(32, 80, 200), PATTERN_PLAIN, rgb(32, 80, 200), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .word rgb(244, 244, 244), rgb(248, 208, 40), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_29
        .byte 77, 79, 78, 0
        .word 76, 0
        .word rgb(244, 244, 244), rgb(24, 136, 72), PATTERN_SASH, rgb(244, 244, 244), rgb(24, 136, 72), rgb(244, 244, 244), rgb(24, 24, 40)
        .word rgb(208, 32, 48), rgb(244, 244, 244), PATTERN_YOKE, rgb(208, 32, 48), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .long club_30
        .byte 80, 85, 69, 0
        .word 74, 0
        .word rgb(244, 244, 244), rgb(32, 80, 200), PATTERN_HOOPS, rgb(32, 80, 200), rgb(244, 244, 244), rgb(244, 244, 244), rgb(248, 216, 40)
        .word rgb(240, 120, 32), rgb(244, 244, 244), PATTERN_YOKE, rgb(240, 120, 32), rgb(240, 120, 32), rgb(240, 120, 32), rgb(24, 24, 40)
        .long club_31
        .byte 83, 73, 69, 0
        .word 73, 0
        .word rgb(112, 184, 240), rgb(244, 244, 244), PATTERN_STRIPES, rgb(244, 244, 244), rgb(112, 184, 240), rgb(112, 184, 240), rgb(24, 24, 40)
        .word rgb(208, 32, 48), rgb(112, 184, 240), PATTERN_YOKE, rgb(208, 32, 48), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .long club_32
        .byte 84, 79, 82, 0
        .word 71, 0
        .word rgb(32, 32, 44), rgb(208, 32, 48), PATTERN_SIDES, rgb(32, 32, 44), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(32, 32, 44), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_33
        .byte 76, 85, 78, 0
        .word 70, 0
        .word rgb(20, 42, 102), rgb(248, 208, 40), PATTERN_BAND, rgb(20, 42, 102), rgb(20, 42, 102), rgb(20, 42, 102), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(20, 42, 102), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_34
        .byte 67, 73, 69, 0
        .word 69, 0
        .word rgb(128, 24, 48), rgb(244, 244, 244), PATTERN_PLAIN, rgb(128, 24, 48), rgb(128, 24, 48), rgb(128, 24, 48), rgb(248, 248, 248)
        .word rgb(112, 184, 240), rgb(128, 24, 48), PATTERN_YOKE, rgb(112, 184, 240), rgb(112, 184, 240), rgb(112, 184, 240), rgb(24, 24, 40)
        .long club_35
        .byte 65, 90, 85, 0
        .word 68, 0
        .word rgb(32, 80, 200), rgb(244, 244, 244), PATTERN_THIN, rgb(244, 244, 244), rgb(32, 80, 200), rgb(32, 80, 200), rgb(248, 248, 248)
        .word rgb(248, 208, 40), rgb(32, 80, 200), PATTERN_YOKE, rgb(248, 208, 40), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .long club_36
        .byte 79, 76, 73, 0
        .word 66, 0
        .word rgb(24, 136, 72), rgb(32, 32, 44), PATTERN_PLAIN, rgb(32, 32, 44), rgb(24, 136, 72), rgb(24, 136, 72), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(24, 136, 72), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_37
        .byte 80, 69, 78, 0
        .word 65, 0
        .word rgb(208, 32, 48), rgb(248, 208, 40), PATTERN_CENTER, rgb(208, 32, 48), rgb(248, 208, 40), rgb(208, 32, 48), rgb(24, 24, 40)
        .word rgb(244, 244, 244), rgb(208, 32, 48), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_38
        .byte 67, 65, 77, 0
        .word 64, 0
        .word rgb(106, 48, 160), rgb(244, 244, 244), PATTERN_HALVES, rgb(244, 244, 244), rgb(106, 48, 160), rgb(106, 48, 160), rgb(248, 216, 40)
        .word rgb(248, 208, 40), rgb(106, 48, 160), PATTERN_YOKE, rgb(248, 208, 40), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .long club_39
        .byte 77, 65, 89, 0
        .word 63, 0
        .word rgb(112, 184, 240), rgb(20, 42, 102), PATTERN_HOOPS, rgb(20, 42, 102), rgb(112, 184, 240), rgb(112, 184, 240), rgb(248, 216, 40)
        .word rgb(240, 120, 32), rgb(112, 184, 240), PATTERN_YOKE, rgb(240, 120, 32), rgb(240, 120, 32), rgb(240, 120, 32), rgb(24, 24, 40)
        .long club_40
        .byte 83, 69, 82, 0
        .word 62, 0
        .word rgb(244, 244, 244), rgb(32, 32, 44), PATTERN_TIP, rgb(32, 32, 44), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .word rgb(208, 32, 48), rgb(244, 244, 244), PATTERN_YOKE, rgb(208, 32, 48), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .long club_41
        .byte 70, 82, 73, 0
        .word 61, 0
        .word rgb(24, 160, 160), rgb(244, 244, 244), PATTERN_PLAIN, rgb(244, 244, 244), rgb(24, 160, 160), rgb(24, 160, 160), rgb(248, 248, 248)
        .word rgb(128, 24, 48), rgb(24, 160, 160), PATTERN_YOKE, rgb(128, 24, 48), rgb(128, 24, 48), rgb(128, 24, 48), rgb(248, 248, 248)
        .long club_42
        .byte 83, 65, 76, 0
        .word 60, 0
        .word rgb(244, 244, 244), rgb(208, 32, 48), PATTERN_STRIPES, rgb(208, 32, 48), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .word rgb(32, 80, 200), rgb(244, 244, 244), PATTERN_YOKE, rgb(32, 80, 200), rgb(32, 80, 200), rgb(32, 80, 200), rgb(248, 248, 248)
        .long club_43
        .byte 66, 82, 73, 0
        .word 59, 0
        .word rgb(248, 208, 40), rgb(24, 136, 72), PATTERN_SASH, rgb(24, 136, 72), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .word rgb(106, 48, 160), rgb(248, 208, 40), PATTERN_YOKE, rgb(106, 48, 160), rgb(106, 48, 160), rgb(106, 48, 160), rgb(248, 248, 248)
        .long club_44
        .byte 65, 82, 69, 0
        .word 58, 0
        .word rgb(240, 120, 32), rgb(244, 244, 244), PATTERN_PLAIN, rgb(244, 244, 244), rgb(240, 120, 32), rgb(240, 120, 32), rgb(24, 24, 40)
        .word rgb(20, 42, 102), rgb(240, 120, 32), PATTERN_YOKE, rgb(20, 42, 102), rgb(20, 42, 102), rgb(20, 42, 102), rgb(248, 248, 248)
        .long club_45
        .byte 77, 79, 76, 0
        .word 57, 0
        .word rgb(32, 80, 200), rgb(208, 32, 48), PATTERN_CHECKS, rgb(32, 80, 200), rgb(32, 80, 200), rgb(32, 80, 200), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(32, 80, 200), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_46
        .byte 86, 69, 71, 0
        .word 56, 0
        .word rgb(248, 208, 40), rgb(208, 32, 48), PATTERN_PLAIN, rgb(208, 32, 48), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .word rgb(24, 160, 160), rgb(248, 208, 40), PATTERN_YOKE, rgb(24, 160, 160), rgb(24, 160, 160), rgb(24, 160, 160), rgb(248, 248, 248)
        .long club_47
        .byte 76, 65, 71, 0
        .word 55, 0
        .word rgb(128, 24, 48), rgb(24, 136, 72), PATTERN_HALVES, rgb(244, 244, 244), rgb(128, 24, 48), rgb(128, 24, 48), rgb(248, 248, 248)
        .word rgb(112, 184, 240), rgb(128, 24, 48), PATTERN_YOKE, rgb(112, 184, 240), rgb(112, 184, 240), rgb(112, 184, 240), rgb(24, 24, 40)
        .long club_48
        .byte 70, 65, 76, 0
        .word 88, 0
        .word rgb(208, 32, 48), rgb(244, 244, 244), PATTERN_THIN, rgb(208, 32, 48), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(208, 32, 48), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_49
        .byte 65, 68, 76, 0
        .word 83, 0
        .word rgb(248, 208, 40), rgb(32, 32, 44), PATTERN_PLAIN, rgb(32, 32, 44), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .word rgb(244, 244, 244), rgb(248, 208, 40), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_50
        .byte 69, 73, 83, 0
        .word 80, 0
        .word rgb(32, 80, 200), rgb(244, 244, 244), PATTERN_PLAIN, rgb(244, 244, 244), rgb(32, 80, 200), rgb(32, 80, 200), rgb(248, 248, 248)
        .word rgb(24, 136, 72), rgb(32, 80, 200), PATTERN_YOKE, rgb(24, 136, 72), rgb(24, 136, 72), rgb(24, 136, 72), rgb(248, 248, 248)
        .long club_51
        .byte 78, 76, 73, 0
        .word 79, 0
        .word rgb(244, 244, 244), rgb(24, 136, 72), PATTERN_BAND, rgb(24, 136, 72), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .word rgb(32, 32, 44), rgb(244, 244, 244), PATTERN_YOKE, rgb(32, 32, 44), rgb(32, 32, 44), rgb(32, 32, 44), rgb(248, 248, 248)
        .long club_52
        .byte 68, 79, 78, 0
        .word 77, 0
        .word rgb(32, 32, 44), rgb(248, 208, 40), PATTERN_SIDES, rgb(32, 32, 44), rgb(32, 32, 44), rgb(248, 208, 40), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(32, 32, 44), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_53
        .byte 83, 73, 87, 0
        .word 75, 0
        .word rgb(140, 144, 160), rgb(32, 32, 44), PATTERN_STRIPES, rgb(32, 32, 44), rgb(32, 32, 44), rgb(140, 144, 160), rgb(248, 248, 248)
        .word rgb(208, 32, 48), rgb(140, 144, 160), PATTERN_YOKE, rgb(208, 32, 48), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .long club_54
        .byte 71, 82, 65, 0
        .word 74, 0
        .word rgb(244, 244, 244), rgb(208, 32, 48), PATTERN_CENTER, rgb(208, 32, 48), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .word rgb(32, 80, 200), rgb(244, 244, 244), PATTERN_YOKE, rgb(32, 80, 200), rgb(32, 80, 200), rgb(32, 80, 200), rgb(248, 248, 248)
        .long club_55
        .byte 76, 73, 78, 0
        .word 73, 0
        .word rgb(208, 32, 48), rgb(244, 244, 244), PATTERN_PLAIN, rgb(244, 244, 244), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .word rgb(20, 42, 102), rgb(208, 32, 48), PATTERN_YOKE, rgb(20, 42, 102), rgb(20, 42, 102), rgb(20, 42, 102), rgb(248, 248, 248)
        .long club_56
        .byte 72, 79, 72, 0
        .word 71, 0
        .word rgb(20, 42, 102), rgb(112, 184, 240), PATTERN_HOOPS, rgb(20, 42, 102), rgb(112, 184, 240), rgb(20, 42, 102), rgb(248, 216, 40)
        .word rgb(240, 120, 32), rgb(20, 42, 102), PATTERN_YOKE, rgb(240, 120, 32), rgb(240, 120, 32), rgb(240, 120, 32), rgb(24, 24, 40)
        .long club_57
        .byte 87, 69, 73, 0
        .word 70, 0
        .word rgb(128, 24, 48), rgb(244, 244, 244), PATTERN_PLAIN, rgb(244, 244, 244), rgb(128, 24, 48), rgb(128, 24, 48), rgb(248, 248, 248)
        .word rgb(248, 208, 40), rgb(128, 24, 48), PATTERN_YOKE, rgb(248, 208, 40), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .long club_58
        .byte 83, 84, 69, 0
        .word 69, 0
        .word rgb(32, 80, 200), rgb(248, 208, 40), PATTERN_SASH, rgb(32, 80, 200), rgb(248, 208, 40), rgb(32, 80, 200), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(32, 80, 200), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_59
        .byte 77, 79, 79, 0
        .word 67, 0
        .word rgb(24, 136, 72), rgb(244, 244, 244), PATTERN_CHECKS, rgb(244, 244, 244), rgb(24, 136, 72), rgb(24, 136, 72), rgb(248, 216, 40)
        .word rgb(106, 48, 160), rgb(24, 136, 72), PATTERN_YOKE, rgb(106, 48, 160), rgb(106, 48, 160), rgb(106, 48, 160), rgb(248, 248, 248)
        .long club_60
        .byte 82, 65, 66, 0
        .word 66, 0
        .word rgb(32, 32, 44), rgb(208, 32, 48), PATTERN_HALVES, rgb(32, 32, 44), rgb(208, 32, 48), rgb(32, 32, 44), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(32, 32, 44), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_61
        .byte 75, 65, 76, 0
        .word 65, 0
        .word rgb(112, 184, 240), rgb(244, 244, 244), PATTERN_PLAIN, rgb(244, 244, 244), rgb(112, 184, 240), rgb(112, 184, 240), rgb(24, 24, 40)
        .word rgb(128, 24, 48), rgb(112, 184, 240), PATTERN_YOKE, rgb(128, 24, 48), rgb(128, 24, 48), rgb(128, 24, 48), rgb(248, 248, 248)
        .long club_62
        .byte 87, 79, 76, 0
        .word 64, 0
        .word rgb(24, 136, 72), rgb(32, 32, 44), PATTERN_STRIPES, rgb(32, 32, 44), rgb(24, 136, 72), rgb(24, 136, 72), rgb(248, 248, 248)
        .word rgb(248, 208, 40), rgb(24, 136, 72), PATTERN_YOKE, rgb(248, 208, 40), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .long club_63
        .byte 83, 69, 69, 0
        .word 63, 0
        .word rgb(24, 160, 160), rgb(244, 244, 244), PATTERN_HOOPS, rgb(244, 244, 244), rgb(24, 160, 160), rgb(24, 160, 160), rgb(24, 24, 40)
        .word rgb(208, 32, 48), rgb(24, 160, 160), PATTERN_YOKE, rgb(208, 32, 48), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .long club_64
        .byte 65, 76, 84, 0
        .word 62, 0
        .word rgb(244, 244, 244), rgb(32, 32, 44), PATTERN_THIN, rgb(32, 32, 44), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .word rgb(240, 120, 32), rgb(244, 244, 244), PATTERN_YOKE, rgb(240, 120, 32), rgb(240, 120, 32), rgb(240, 120, 32), rgb(24, 24, 40)
        .long club_65
        .byte 84, 65, 78, 0
        .word 61, 0
        .word rgb(24, 136, 72), rgb(248, 208, 40), PATTERN_YOKE, rgb(24, 136, 72), rgb(24, 136, 72), rgb(248, 208, 40), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(24, 136, 72), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_66
        .byte 66, 73, 82, 0
        .word 60, 0
        .word rgb(244, 244, 244), rgb(24, 136, 72), PATTERN_STRIPES, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(248, 216, 40)
        .word rgb(32, 80, 200), rgb(244, 244, 244), PATTERN_YOKE, rgb(32, 80, 200), rgb(32, 80, 200), rgb(32, 80, 200), rgb(248, 248, 248)
        .long club_67
        .byte 75, 85, 80, 0
        .word 59, 0
        .word rgb(240, 120, 32), rgb(20, 42, 102), PATTERN_PLAIN, rgb(20, 42, 102), rgb(240, 120, 32), rgb(240, 120, 32), rgb(24, 24, 40)
        .word rgb(244, 244, 244), rgb(240, 120, 32), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_68
        .byte 76, 79, 87, 0
        .word 58, 0
        .word rgb(248, 208, 40), rgb(32, 80, 200), PATTERN_HALVES, rgb(32, 80, 200), rgb(248, 208, 40), rgb(248, 208, 40), rgb(248, 248, 248)
        .word rgb(208, 32, 48), rgb(248, 208, 40), PATTERN_YOKE, rgb(208, 32, 48), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .long club_69
        .byte 87, 73, 78, 0
        .word 57, 0
        .word rgb(112, 184, 240), rgb(208, 32, 48), PATTERN_SIDES, rgb(208, 32, 48), rgb(112, 184, 240), rgb(208, 32, 48), rgb(24, 24, 40)
        .word rgb(32, 32, 44), rgb(112, 184, 240), PATTERN_YOKE, rgb(32, 32, 44), rgb(32, 32, 44), rgb(32, 32, 44), rgb(248, 248, 248)
        .long club_70
        .byte 66, 69, 82, 0
        .word 56, 0
        .word rgb(106, 48, 160), rgb(248, 208, 40), PATTERN_PLAIN, rgb(106, 48, 160), rgb(248, 208, 40), rgb(106, 48, 160), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(106, 48, 160), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_71
        .byte 77, 85, 72, 0
        .word 55, 0
        .word rgb(208, 32, 48), rgb(32, 80, 200), PATTERN_HOOPS, rgb(32, 80, 200), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(208, 32, 48), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_72
        .byte 77, 67, 79, 0
        .word 85, 0
        .word rgb(208, 32, 48), rgb(32, 32, 44), PATTERN_STRIPES, rgb(244, 244, 244), rgb(32, 32, 44), rgb(208, 32, 48), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(208, 32, 48), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_73
        .byte 83, 82, 86, 0
        .word 84, 0
        .word rgb(32, 80, 200), rgb(32, 32, 44), PATTERN_STRIPES, rgb(32, 32, 44), rgb(32, 32, 44), rgb(32, 80, 200), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(32, 80, 200), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_74
        .byte 80, 79, 82, 0
        .word 82, 0
        .word rgb(112, 184, 240), rgb(244, 244, 244), PATTERN_PLAIN, rgb(244, 244, 244), rgb(112, 184, 240), rgb(112, 184, 240), rgb(24, 24, 40)
        .word rgb(208, 32, 48), rgb(112, 184, 240), PATTERN_YOKE, rgb(208, 32, 48), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .long club_75
        .byte 67, 82, 83, 0
        .word 79, 0
        .word rgb(128, 24, 48), rgb(248, 208, 40), PATTERN_PLAIN, rgb(128, 24, 48), rgb(128, 24, 48), rgb(128, 24, 48), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(128, 24, 48), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_76
        .byte 65, 67, 81, 0
        .word 78, 0
        .word rgb(32, 32, 44), rgb(244, 244, 244), PATTERN_STRIPES, rgb(244, 244, 244), rgb(32, 32, 44), rgb(32, 32, 44), rgb(248, 216, 40)
        .word rgb(248, 208, 40), rgb(32, 32, 44), PATTERN_YOKE, rgb(248, 208, 40), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .long club_77
        .byte 70, 73, 79, 0
        .word 76, 0
        .word rgb(24, 160, 160), rgb(244, 244, 244), PATTERN_PLAIN, rgb(24, 160, 160), rgb(24, 160, 160), rgb(24, 160, 160), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(24, 160, 160), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_78
        .byte 80, 79, 78, 0
        .word 74, 0
        .word rgb(244, 244, 244), rgb(112, 184, 240), PATTERN_SASH, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .word rgb(20, 42, 102), rgb(244, 244, 244), PATTERN_YOKE, rgb(20, 42, 102), rgb(20, 42, 102), rgb(20, 42, 102), rgb(248, 248, 248)
        .long club_79
        .byte 76, 85, 77, 0
        .word 73, 0
        .word rgb(112, 184, 240), rgb(20, 42, 102), PATTERN_BAND, rgb(20, 42, 102), rgb(112, 184, 240), rgb(112, 184, 240), rgb(24, 24, 40)
        .word rgb(240, 120, 32), rgb(112, 184, 240), PATTERN_YOKE, rgb(240, 120, 32), rgb(240, 120, 32), rgb(240, 120, 32), rgb(24, 24, 40)
        .long club_80
        .byte 82, 79, 67, 0
        .word 71, 0
        .word rgb(240, 120, 32), rgb(24, 136, 72), PATTERN_HALVES, rgb(32, 32, 44), rgb(240, 120, 32), rgb(240, 120, 32), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(240, 120, 32), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_81
        .byte 83, 65, 78, 0
        .word 70, 0
        .word rgb(24, 136, 72), rgb(244, 244, 244), PATTERN_STRIPES, rgb(32, 32, 44), rgb(24, 136, 72), rgb(24, 136, 72), rgb(248, 216, 40)
        .word rgb(208, 32, 48), rgb(24, 136, 72), PATTERN_YOKE, rgb(208, 32, 48), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .long club_82
        .byte 67, 79, 76, 0
        .word 69, 0
        .word rgb(208, 32, 48), rgb(32, 80, 200), PATTERN_HALVES, rgb(32, 80, 200), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(208, 32, 48), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_83
        .byte 86, 84, 79, 0
        .word 68, 0
        .word rgb(248, 208, 40), rgb(32, 80, 200), PATTERN_PLAIN, rgb(32, 80, 200), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .word rgb(244, 244, 244), rgb(248, 208, 40), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_84
        .byte 80, 82, 79, 0
        .word 66, 0
        .word rgb(244, 244, 244), rgb(32, 32, 44), PATTERN_HALVES, rgb(32, 32, 44), rgb(244, 244, 244), rgb(244, 244, 244), rgb(248, 216, 40)
        .word rgb(208, 32, 48), rgb(244, 244, 244), PATTERN_YOKE, rgb(208, 32, 48), rgb(208, 32, 48), rgb(208, 32, 48), rgb(248, 248, 248)
        .long club_85
        .byte 77, 65, 82, 0
        .word 65, 0
        .word rgb(24, 160, 160), rgb(240, 120, 32), PATTERN_PLAIN, rgb(244, 244, 244), rgb(24, 160, 160), rgb(24, 160, 160), rgb(248, 248, 248)
        .word rgb(106, 48, 160), rgb(24, 160, 160), PATTERN_YOKE, rgb(106, 48, 160), rgb(106, 48, 160), rgb(106, 48, 160), rgb(248, 248, 248)
        .long club_86
        .byte 84, 70, 79, 0
        .word 64, 0
        .word rgb(128, 24, 48), rgb(112, 184, 240), PATTERN_HOOPS, rgb(112, 184, 240), rgb(128, 24, 48), rgb(128, 24, 48), rgb(248, 216, 40)
        .word rgb(244, 244, 244), rgb(128, 24, 48), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_87
        .byte 86, 69, 78, 0
        .word 63, 0
        .word rgb(24, 136, 72), rgb(240, 120, 32), PATTERN_SIDES, rgb(32, 32, 44), rgb(24, 136, 72), rgb(240, 120, 32), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(24, 136, 72), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_88
        .byte 80, 73, 69, 0
        .word 62, 0
        .word rgb(208, 32, 48), rgb(244, 244, 244), PATTERN_CHECKS, rgb(244, 244, 244), rgb(208, 32, 48), rgb(208, 32, 48), rgb(24, 24, 40)
        .word rgb(32, 80, 200), rgb(208, 32, 48), PATTERN_YOKE, rgb(32, 80, 200), rgb(32, 80, 200), rgb(32, 80, 200), rgb(248, 248, 248)
        .long club_89
        .byte 79, 77, 66, 0
        .word 61, 0
        .word rgb(20, 42, 102), rgb(208, 32, 48), PATTERN_SASH, rgb(20, 42, 102), rgb(20, 42, 102), rgb(20, 42, 102), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(20, 42, 102), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_90
        .byte 83, 69, 76, 0
        .word 60, 0
        .word rgb(24, 136, 72), rgb(244, 244, 244), PATTERN_CENTER, rgb(244, 244, 244), rgb(24, 136, 72), rgb(24, 136, 72), rgb(248, 216, 40)
        .word rgb(248, 208, 40), rgb(24, 136, 72), PATTERN_YOKE, rgb(248, 208, 40), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .long club_91
        .byte 66, 79, 82, 0
        .word 59, 0
        .word rgb(32, 32, 44), rgb(248, 208, 40), PATTERN_HOOPS, rgb(32, 32, 44), rgb(248, 208, 40), rgb(32, 32, 44), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(32, 32, 44), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_92
        .byte 82, 73, 86, 0
        .word 58, 0
        .word rgb(32, 80, 200), rgb(244, 244, 244), PATTERN_TIP, rgb(244, 244, 244), rgb(32, 80, 200), rgb(32, 80, 200), rgb(248, 248, 248)
        .word rgb(240, 120, 32), rgb(32, 80, 200), PATTERN_YOKE, rgb(240, 120, 32), rgb(240, 120, 32), rgb(240, 120, 32), rgb(24, 24, 40)
        .long club_93
        .byte 70, 79, 78, 0
        .word 57, 0
        .word rgb(244, 244, 244), rgb(32, 80, 200), PATTERN_THIN, rgb(32, 80, 200), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .word rgb(24, 136, 72), rgb(244, 244, 244), PATTERN_YOKE, rgb(24, 136, 72), rgb(24, 136, 72), rgb(24, 136, 72), rgb(248, 248, 248)
        .long club_94
        .byte 81, 85, 69, 0
        .word 56, 0
        .word rgb(248, 208, 40), rgb(24, 136, 72), PATTERN_STRIPES, rgb(24, 136, 72), rgb(248, 208, 40), rgb(248, 208, 40), rgb(248, 248, 248)
        .word rgb(244, 244, 244), rgb(248, 208, 40), PATTERN_YOKE, rgb(244, 244, 244), rgb(244, 244, 244), rgb(244, 244, 244), rgb(24, 24, 40)
        .long club_95
        .byte 83, 79, 76, 0
        .word 55, 0
        .word rgb(248, 208, 40), rgb(128, 24, 48), PATTERN_PLAIN, rgb(128, 24, 48), rgb(248, 208, 40), rgb(248, 208, 40), rgb(24, 24, 40)
        .word rgb(112, 184, 240), rgb(248, 208, 40), PATTERN_YOKE, rgb(112, 184, 240), rgb(112, 184, 240), rgb(112, 184, 240), rgb(24, 24, 40)
club_0: .byte 75, 105, 110, 103, 115, 109, 101, 114, 101, 32, 85, 110, 105, 116, 101, 100, 0
club_1: .byte 82, 97, 118, 101, 110, 115, 112, 111, 114, 116, 32, 67, 105, 116, 121, 0
club_2: .byte 65, 108, 100, 101, 114, 109, 111, 111, 114, 32, 65, 116, 104, 108, 101, 116, 105, 99, 0
club_3: .byte 66, 108, 97, 99, 107, 119, 97, 116, 101, 114, 32, 70, 67, 0
club_4: .byte 84, 104, 111, 114, 110, 98, 114, 105, 100, 103, 101, 32, 82, 111, 118, 101, 114, 115, 0
club_5: .byte 72, 97, 114, 98, 111, 117, 114, 110, 101, 32, 65, 108, 98, 105, 111, 110, 0
club_6: .byte 69, 97, 115, 116, 109, 97, 114, 99, 104, 32, 84, 111, 119, 110, 0
club_7: .byte 67, 114, 111, 119, 110, 102, 105, 101, 108, 100, 32, 87, 97, 110, 100, 101, 114, 101, 114, 115, 0
club_8: .byte 70, 101, 114, 110, 119, 105, 99, 107, 32, 85, 110, 105, 116, 101, 100, 0
club_9: .byte 83, 105, 108, 118, 101, 114, 100, 97, 108, 101, 32, 82, 97, 110, 103, 101, 114, 115, 0
club_10: .byte 77, 101, 114, 114, 111, 119, 100, 111, 119, 110, 32, 67, 105, 116, 121, 0
club_11: .byte 70, 111, 120, 104, 111, 108, 116, 32, 84, 111, 119, 110, 0
club_12: .byte 67, 111, 112, 112, 101, 114, 116, 111, 110, 32, 73, 114, 111, 110, 0
club_13: .byte 71, 114, 101, 121, 119, 97, 116, 101, 114, 32, 65, 116, 104, 108, 101, 116, 105, 99, 0
club_14: .byte 65, 115, 104, 99, 111, 109, 98, 101, 32, 86, 97, 108, 101, 0
club_15: .byte 68, 117, 110, 109, 101, 114, 101, 32, 66, 111, 114, 111, 117, 103, 104, 0
club_16: .byte 73, 114, 111, 110, 118, 97, 108, 101, 32, 87, 111, 114, 107, 115, 0
club_17: .byte 76, 97, 114, 107, 115, 116, 111, 110, 101, 32, 82, 111, 118, 101, 114, 115, 0
club_18: .byte 79, 120, 109, 111, 111, 114, 32, 67, 105, 116, 121, 0
club_19: .byte 70, 101, 110, 119, 105, 99, 107, 32, 80, 97, 114, 107, 0
club_20: .byte 72, 111, 108, 108, 111, 119, 101, 108, 108, 32, 84, 111, 119, 110, 0
club_21: .byte 80, 101, 110, 110, 121, 119, 101, 108, 108, 32, 85, 110, 105, 116, 101, 100, 0
club_22: .byte 83, 97, 108, 116, 109, 97, 114, 115, 104, 32, 86, 105, 99, 116, 111, 114, 105, 97, 0
club_23: .byte 66, 114, 97, 109, 98, 108, 101, 119, 105, 99, 107, 0
club_24: .byte 82, 101, 97, 108, 32, 86, 97, 108, 100, 111, 114, 105, 97, 0
club_25: .byte 65, 116, 108, 129, 116, 105, 99, 111, 32, 77, 105, 114, 97, 118, 97, 108, 0
club_26: .byte 85, 110, 105, 131, 110, 32, 67, 111, 115, 116, 97, 118, 101, 114, 100, 101, 0
club_27: .byte 68, 101, 112, 111, 114, 116, 105, 118, 111, 32, 82, 130, 111, 115, 111, 108, 0
club_28: .byte 83, 112, 111, 114, 116, 105, 110, 103, 32, 67, 97, 115, 116, 101, 108, 97, 114, 0
club_29: .byte 82, 97, 99, 105, 110, 103, 32, 77, 111, 110, 116, 101, 108, 117, 122, 0
club_30: .byte 67, 70, 32, 80, 117, 101, 114, 116, 111, 98, 108, 97, 110, 99, 111, 0
club_31: .byte 82, 101, 97, 108, 32, 83, 105, 101, 114, 114, 97, 110, 111, 118, 97, 0
club_32: .byte 79, 108, 130, 109, 112, 105, 99, 111, 32, 84, 111, 114, 114, 101, 109, 97, 114, 0
club_33: .byte 67, 108, 117, 98, 32, 86, 97, 108, 100, 101, 108, 117, 110, 97, 0
club_34: .byte 65, 116, 108, 129, 116, 105, 99, 111, 32, 67, 105, 101, 110, 102, 117, 101, 110, 116, 101, 115, 0
club_35: .byte 68, 101, 112, 111, 114, 116, 105, 118, 111, 32, 65, 108, 109, 97, 122, 117, 108, 0
club_36: .byte 85, 110, 105, 131, 110, 32, 79, 108, 105, 118, 97, 114, 101, 115, 0
club_37: .byte 67, 70, 32, 80, 101, 133, 97, 114, 114, 111, 106, 97, 0
club_38: .byte 82, 101, 97, 108, 32, 67, 97, 109, 112, 111, 97, 108, 116, 111, 0
club_39: .byte 83, 112, 111, 114, 116, 105, 110, 103, 32, 82, 105, 111, 109, 97, 121, 111, 114, 0
club_40: .byte 82, 97, 99, 105, 110, 103, 32, 86, 105, 108, 108, 97, 115, 101, 114, 101, 110, 97, 0
club_41: .byte 67, 68, 32, 77, 111, 110, 116, 101, 102, 114, 130, 111, 0
club_42: .byte 65, 116, 108, 129, 116, 105, 99, 111, 32, 83, 97, 108, 105, 110, 101, 114, 97, 0
club_43: .byte 67, 108, 117, 98, 32, 66, 114, 105, 115, 97, 109, 97, 114, 0
club_44: .byte 85, 68, 32, 65, 114, 101, 110, 97, 108, 101, 106, 111, 0
club_45: .byte 67, 70, 32, 77, 111, 108, 105, 110, 97, 114, 116, 101, 0
club_46: .byte 79, 108, 130, 109, 112, 105, 99, 111, 32, 86, 101, 103, 97, 115, 111, 108, 0
club_47: .byte 68, 101, 112, 111, 114, 116, 105, 118, 111, 32, 76, 97, 103, 111, 115, 101, 99, 111, 0
club_48: .byte 70, 67, 32, 70, 97, 108, 107, 101, 110, 98, 117, 114, 103, 0
club_49: .byte 84, 83, 86, 32, 65, 100, 108, 101, 114, 115, 116, 97, 100, 116, 0
club_50: .byte 86, 102, 76, 32, 69, 105, 115, 101, 110, 104, 97, 102, 101, 110, 0
club_51: .byte 83, 67, 32, 78, 111, 114, 100, 108, 105, 99, 104, 116, 0
club_52: .byte 83, 86, 32, 68, 111, 110, 110, 101, 114, 98, 101, 114, 103, 0
club_53: .byte 69, 105, 110, 116, 114, 97, 99, 104, 116, 32, 83, 105, 108, 98, 101, 114, 119, 97, 108, 100, 0
club_54: .byte 86, 102, 82, 32, 71, 114, 97, 117, 101, 110, 102, 101, 108, 115, 0
club_55: .byte 70, 111, 114, 116, 117, 110, 97, 32, 76, 105, 110, 100, 101, 110, 116, 97, 108, 0
club_56: .byte 84, 117, 83, 32, 72, 111, 104, 101, 110, 98, 114, 117, 99, 104, 0
club_57: .byte 49, 46, 32, 70, 67, 32, 87, 101, 105, 100, 101, 110, 97, 117, 0
club_58: .byte 86, 105, 107, 116, 111, 114, 105, 97, 32, 83, 116, 101, 114, 110, 97, 117, 0
club_59: .byte 83, 67, 32, 77, 111, 111, 114, 104, 97, 117, 115, 101, 110, 0
club_60: .byte 70, 67, 32, 82, 97, 98, 101, 110, 115, 116, 101, 105, 110, 0
club_61: .byte 84, 83, 86, 32, 75, 97, 108, 116, 101, 110, 98, 114, 117, 110, 110, 0
club_62: .byte 83, 86, 32, 87, 111, 108, 102, 115, 103, 114, 117, 110, 100, 0
club_63: .byte 86, 102, 76, 32, 83, 101, 101, 102, 101, 108, 100, 101, 110, 0
club_64: .byte 71, 101, 114, 109, 97, 110, 105, 97, 32, 65, 108, 116, 109, 111, 111, 114, 0
club_65: .byte 83, 112, 86, 103, 103, 32, 84, 97, 110, 110, 101, 110, 97, 117, 0
club_66: .byte 70, 67, 32, 66, 105, 114, 107, 101, 110, 119, 97, 108, 100, 0
club_67: .byte 84, 117, 83, 32, 75, 117, 112, 102, 101, 114, 97, 117, 0
club_68: .byte 86, 102, 66, 32, 76, 135, 119, 101, 110, 116, 97, 108, 0
club_69: .byte 83, 86, 32, 87, 105, 110, 100, 104, 101, 105, 100, 101, 0
club_70: .byte 67, 111, 110, 99, 111, 114, 100, 105, 97, 32, 66, 101, 114, 103, 115, 116, 101, 116, 116, 0
club_71: .byte 83, 67, 32, 77, 134, 104, 108, 101, 110, 103, 114, 117, 110, 100, 0
club_72: .byte 65, 67, 32, 77, 111, 110, 116, 101, 99, 111, 114, 118, 111, 0
club_73: .byte 86, 105, 114, 116, 117, 115, 32, 83, 101, 114, 114, 97, 118, 101, 110, 116, 111, 0
club_74: .byte 85, 83, 32, 80, 111, 114, 116, 111, 102, 111, 115, 99, 111, 0
club_75: .byte 65, 83, 32, 67, 97, 115, 116, 101, 108, 114, 111, 115, 115, 111, 0
club_76: .byte 83, 83, 32, 65, 99, 113, 117, 97, 110, 101, 114, 97, 0
club_77: .byte 65, 117, 114, 111, 114, 97, 32, 70, 105, 111, 114, 118, 101, 110, 116, 111, 0
club_78: .byte 74, 117, 118, 101, 110, 105, 97, 32, 80, 111, 110, 116, 97, 108, 116, 111, 0
club_79: .byte 65, 67, 32, 76, 117, 110, 97, 109, 97, 114, 101, 0
club_80: .byte 85, 83, 32, 82, 111, 99, 99, 97, 98, 114, 117, 110, 97, 0
club_81: .byte 79, 108, 105, 109, 112, 105, 97, 32, 83, 97, 110, 102, 105, 111, 114, 101, 0
club_82: .byte 70, 67, 32, 67, 111, 108, 108, 101, 97, 108, 116, 111, 0
club_83: .byte 65, 117, 114, 111, 114, 97, 32, 86, 97, 108, 116, 111, 114, 114, 101, 0
club_84: .byte 80, 114, 111, 32, 86, 97, 108, 108, 101, 115, 99, 117, 114, 97, 0
club_85: .byte 65, 83, 32, 77, 97, 114, 101, 108, 117, 110, 103, 97, 0
club_86: .byte 85, 83, 32, 84, 111, 114, 114, 101, 102, 111, 114, 116, 101, 0
club_87: .byte 65, 67, 32, 86, 101, 110, 116, 111, 109, 97, 114, 101, 0
club_88: .byte 83, 83, 32, 80, 105, 101, 116, 114, 97, 118, 105, 118, 97, 0
club_89: .byte 86, 105, 114, 116, 117, 115, 32, 79, 109, 98, 114, 111, 115, 97, 0
club_90: .byte 65, 117, 114, 111, 114, 97, 32, 83, 101, 108, 118, 97, 112, 105, 97, 110, 97, 0
club_91: .byte 85, 83, 32, 66, 111, 114, 103, 111, 110, 101, 114, 111, 0
club_92: .byte 70, 67, 32, 82, 105, 118, 97, 115, 99, 117, 114, 97, 0
club_93: .byte 79, 108, 105, 109, 112, 105, 97, 32, 70, 111, 110, 116, 101, 108, 97, 116, 97, 0
club_94: .byte 65, 83, 32, 81, 117, 101, 114, 99, 105, 97, 98, 101, 108, 108, 97, 0
club_95: .byte 85, 83, 32, 83, 111, 108, 101, 109, 97, 114, 101, 0

; Family names: 64 for each country, and then those of players from elsewhere.
family_names:
        .long name_0_0, name_0_1, name_0_2, name_0_3, name_0_4, name_0_5, name_0_6, name_0_7
        .long name_0_8, name_0_9, name_0_10, name_0_11, name_0_12, name_0_13, name_0_14, name_0_15
        .long name_0_16, name_0_17, name_0_18, name_0_19, name_0_20, name_0_21, name_0_22, name_0_23
        .long name_0_24, name_0_25, name_0_26, name_0_27, name_0_28, name_0_29, name_0_30, name_0_31
        .long name_0_32, name_0_33, name_0_34, name_0_35, name_0_36, name_0_37, name_0_38, name_0_39
        .long name_0_40, name_0_41, name_0_42, name_0_43, name_0_44, name_0_45, name_0_46, name_0_47
        .long name_0_48, name_0_49, name_0_50, name_0_51, name_0_52, name_0_53, name_0_54, name_0_55
        .long name_0_56, name_0_57, name_0_58, name_0_59, name_0_60, name_0_61, name_0_62, name_0_63
        .long name_1_0, name_1_1, name_1_2, name_1_3, name_1_4, name_1_5, name_1_6, name_1_7
        .long name_1_8, name_1_9, name_1_10, name_1_11, name_1_12, name_1_13, name_1_14, name_1_15
        .long name_1_16, name_1_17, name_1_18, name_1_19, name_1_20, name_1_21, name_1_22, name_1_23
        .long name_1_24, name_1_25, name_1_26, name_1_27, name_1_28, name_1_29, name_1_30, name_1_31
        .long name_1_32, name_1_33, name_1_34, name_1_35, name_1_36, name_1_37, name_1_38, name_1_39
        .long name_1_40, name_1_41, name_1_42, name_1_43, name_1_44, name_1_45, name_1_46, name_1_47
        .long name_1_48, name_1_49, name_1_50, name_1_51, name_1_52, name_1_53, name_1_54, name_1_55
        .long name_1_56, name_1_57, name_1_58, name_1_59, name_1_60, name_1_61, name_1_62, name_1_63
        .long name_2_0, name_2_1, name_2_2, name_2_3, name_2_4, name_2_5, name_2_6, name_2_7
        .long name_2_8, name_2_9, name_2_10, name_2_11, name_2_12, name_2_13, name_2_14, name_2_15
        .long name_2_16, name_2_17, name_2_18, name_2_19, name_2_20, name_2_21, name_2_22, name_2_23
        .long name_2_24, name_2_25, name_2_26, name_2_27, name_2_28, name_2_29, name_2_30, name_2_31
        .long name_2_32, name_2_33, name_2_34, name_2_35, name_2_36, name_2_37, name_2_38, name_2_39
        .long name_2_40, name_2_41, name_2_42, name_2_43, name_2_44, name_2_45, name_2_46, name_2_47
        .long name_2_48, name_2_49, name_2_50, name_2_51, name_2_52, name_2_53, name_2_54, name_2_55
        .long name_2_56, name_2_57, name_2_58, name_2_59, name_2_60, name_2_61, name_2_62, name_2_63
        .long name_3_0, name_3_1, name_3_2, name_3_3, name_3_4, name_3_5, name_3_6, name_3_7
        .long name_3_8, name_3_9, name_3_10, name_3_11, name_3_12, name_3_13, name_3_14, name_3_15
        .long name_3_16, name_3_17, name_3_18, name_3_19, name_3_20, name_3_21, name_3_22, name_3_23
        .long name_3_24, name_3_25, name_3_26, name_3_27, name_3_28, name_3_29, name_3_30, name_3_31
        .long name_3_32, name_3_33, name_3_34, name_3_35, name_3_36, name_3_37, name_3_38, name_3_39
        .long name_3_40, name_3_41, name_3_42, name_3_43, name_3_44, name_3_45, name_3_46, name_3_47
        .long name_3_48, name_3_49, name_3_50, name_3_51, name_3_52, name_3_53, name_3_54, name_3_55
        .long name_3_56, name_3_57, name_3_58, name_3_59, name_3_60, name_3_61, name_3_62, name_3_63
        .long name_4_0, name_4_1, name_4_2, name_4_3, name_4_4, name_4_5, name_4_6, name_4_7
        .long name_4_8, name_4_9, name_4_10, name_4_11, name_4_12, name_4_13, name_4_14, name_4_15
        .long name_4_16, name_4_17, name_4_18, name_4_19, name_4_20, name_4_21, name_4_22, name_4_23
        .long name_4_24, name_4_25, name_4_26, name_4_27, name_4_28, name_4_29, name_4_30, name_4_31
        .long name_4_32, name_4_33, name_4_34, name_4_35, name_4_36, name_4_37, name_4_38, name_4_39
        .long name_4_40, name_4_41, name_4_42, name_4_43, name_4_44, name_4_45, name_4_46, name_4_47
        .long name_4_48, name_4_49, name_4_50, name_4_51, name_4_52, name_4_53, name_4_54, name_4_55
        .long name_4_56, name_4_57, name_4_58, name_4_59, name_4_60, name_4_61, name_4_62, name_4_63
name_0_0: .byte 65, 115, 104, 100, 111, 119, 110, 0
name_0_1: .byte 66, 97, 114, 108, 111, 119, 0
name_0_2: .byte 66, 101, 99, 107, 108, 101, 121, 0
name_0_3: .byte 66, 105, 114, 99, 104, 0
name_0_4: .byte 66, 108, 97, 99, 107, 101, 116, 116, 0
name_0_5: .byte 66, 114, 97, 109, 108, 101, 121, 0
name_0_6: .byte 66, 114, 105, 110, 100, 108, 101, 0
name_0_7: .byte 67, 97, 108, 100, 101, 114, 0
name_0_8: .byte 67, 97, 114, 114, 111, 119, 0
name_0_9: .byte 67, 104, 105, 108, 116, 111, 110, 0
name_0_10: .byte 67, 108, 101, 103, 103, 0
name_0_11: .byte 67, 111, 108, 98, 121, 0
name_0_12: .byte 67, 111, 114, 108, 101, 121, 0
name_0_13: .byte 67, 114, 97, 103, 103, 0
name_0_14: .byte 68, 97, 108, 98, 121, 0
name_0_15: .byte 68, 101, 110, 104, 111, 108, 109, 0
name_0_16: .byte 68, 114, 97, 121, 99, 111, 116, 116, 0
name_0_17: .byte 68, 117, 110, 109, 111, 114, 101, 0
name_0_18: .byte 69, 97, 115, 116, 104, 97, 109, 0
name_0_19: .byte 69, 108, 108, 119, 111, 111, 100, 0
name_0_20: .byte 70, 97, 105, 114, 108, 101, 121, 0
name_0_21: .byte 70, 97, 114, 114, 111, 119, 0
name_0_22: .byte 70, 101, 110, 116, 111, 110, 0
name_0_23: .byte 71, 97, 114, 115, 105, 100, 101, 0
name_0_24: .byte 71, 105, 108, 114, 111, 121, 0
name_0_25: .byte 71, 111, 115, 115, 0
name_0_26: .byte 72, 97, 100, 108, 101, 121, 0
name_0_27: .byte 72, 97, 108, 100, 101, 110, 0
name_0_28: .byte 72, 97, 114, 107, 101, 114, 0
name_0_29: .byte 72, 97, 114, 116, 110, 101, 108, 108, 0
name_0_30: .byte 72, 97, 121, 119, 111, 111, 100, 0
name_0_31: .byte 72, 111, 108, 114, 111, 121, 100, 0
name_0_32: .byte 72, 117, 114, 115, 116, 0
name_0_33: .byte 73, 110, 103, 114, 97, 109, 0
name_0_34: .byte 74, 101, 115, 115, 111, 112, 0
name_0_35: .byte 75, 101, 97, 116, 105, 110, 103, 0
name_0_36: .byte 75, 101, 114, 114, 105, 100, 103, 101, 0
name_0_37: .byte 76, 97, 110, 103, 116, 111, 110, 0
name_0_38: .byte 76, 101, 97, 100, 108, 101, 121, 0
name_0_39: .byte 76, 111, 99, 107, 101, 116, 116, 0
name_0_40: .byte 77, 97, 114, 108, 111, 119, 0
name_0_41: .byte 77, 101, 114, 99, 101, 114, 0
name_0_42: .byte 77, 105, 108, 98, 117, 114, 110, 0
name_0_43: .byte 78, 101, 116, 116, 108, 101, 0
name_0_44: .byte 78, 111, 114, 99, 111, 116, 116, 0
name_0_45: .byte 79, 97, 107, 101, 115, 0
name_0_46: .byte 79, 114, 109, 111, 110, 100, 0
name_0_47: .byte 80, 97, 100, 108, 101, 121, 0
name_0_48: .byte 80, 101, 110, 114, 111, 115, 101, 0
name_0_49: .byte 80, 105, 99, 107, 97, 114, 100, 0
name_0_50: .byte 81, 117, 105, 108, 108, 0
name_0_51: .byte 82, 97, 100, 108, 101, 121, 0
name_0_52: .byte 82, 101, 100, 102, 101, 114, 110, 0
name_0_53: .byte 82, 111, 119, 110, 116, 114, 101, 101, 0
name_0_54: .byte 83, 101, 100, 103, 119, 105, 99, 107, 0
name_0_55: .byte 83, 104, 105, 112, 108, 101, 121, 0
name_0_56: .byte 83, 116, 97, 110, 119, 105, 99, 107, 0
name_0_57: .byte 84, 97, 110, 110, 101, 114, 0
name_0_58: .byte 84, 104, 97, 99, 107, 101, 114, 121, 0
name_0_59: .byte 84, 111, 108, 108, 101, 121, 0
name_0_60: .byte 85, 110, 100, 101, 114, 104, 105, 108, 108, 0
name_0_61: .byte 87, 97, 100, 108, 101, 121, 0
name_0_62: .byte 87, 101, 120, 102, 111, 114, 100, 0
name_0_63: .byte 87, 104, 105, 116, 108, 111, 99, 107, 0
name_1_0: .byte 65, 98, 97, 115, 99, 97, 108, 0
name_1_1: .byte 65, 108, 100, 97, 110, 97, 0
name_1_2: .byte 65, 108, 99, 128, 122, 97, 114, 0
name_1_3: .byte 65, 114, 97, 117, 106, 111, 0
name_1_4: .byte 65, 114, 114, 111, 121, 111, 0
name_1_5: .byte 66, 97, 114, 114, 105, 111, 115, 0
name_1_6: .byte 66, 101, 108, 108, 105, 100, 111, 0
name_1_7: .byte 66, 101, 114, 109, 101, 106, 111, 0
name_1_8: .byte 67, 97, 98, 97, 108, 108, 101, 114, 111, 0
name_1_9: .byte 67, 97, 108, 118, 111, 0
name_1_10: .byte 67, 97, 114, 114, 97, 110, 122, 97, 0
name_1_11: .byte 67, 97, 115, 116, 97, 133, 111, 0
name_1_12: .byte 67, 111, 114, 100, 101, 114, 111, 0
name_1_13: .byte 67, 117, 101, 115, 116, 97, 0
name_1_14: .byte 68, 101, 108, 103, 97, 100, 111, 0
name_1_15: .byte 68, 117, 114, 128, 110, 0
name_1_16: .byte 69, 110, 99, 105, 110, 97, 115, 0
name_1_17: .byte 69, 115, 99, 117, 100, 101, 114, 111, 0
name_1_18: .byte 69, 115, 112, 105, 110, 111, 0
name_1_19: .byte 70, 117, 101, 110, 116, 101, 115, 0
name_1_20: .byte 71, 97, 108, 105, 110, 100, 111, 0
name_1_21: .byte 71, 97, 108, 108, 97, 114, 100, 111, 0
name_1_22: .byte 71, 97, 114, 114, 105, 100, 111, 0
name_1_23: .byte 72, 101, 114, 101, 100, 105, 97, 0
name_1_24: .byte 72, 101, 114, 114, 101, 114, 111, 0
name_1_25: .byte 73, 98, 97, 114, 114, 97, 0
name_1_26: .byte 74, 117, 114, 97, 100, 111, 0
name_1_27: .byte 76, 111, 122, 97, 110, 111, 0
name_1_28: .byte 76, 117, 99, 101, 110, 97, 0
name_1_29: .byte 77, 97, 99, 104, 97, 100, 111, 0
name_1_30: .byte 77, 97, 110, 122, 97, 110, 111, 0
name_1_31: .byte 77, 101, 106, 130, 97, 0
name_1_32: .byte 77, 101, 114, 105, 110, 111, 0
name_1_33: .byte 77, 111, 110, 116, 97, 108, 118, 111, 0
name_1_34: .byte 77, 111, 121, 97, 0
name_1_35: .byte 78, 97, 114, 118, 128, 101, 122, 0
name_1_36: .byte 78, 97, 118, 97, 115, 0
name_1_37: .byte 79, 99, 97, 133, 97, 0
name_1_38: .byte 79, 108, 109, 101, 100, 111, 0
name_1_39: .byte 79, 116, 101, 114, 111, 0
name_1_40: .byte 80, 97, 99, 104, 101, 99, 111, 0
name_1_41: .byte 80, 97, 114, 101, 100, 101, 115, 0
name_1_42: .byte 80, 97, 115, 116, 111, 114, 0
name_1_43: .byte 80, 101, 114, 97, 108, 116, 97, 0
name_1_44: .byte 81, 117, 105, 110, 116, 97, 110, 97, 0
name_1_45: .byte 82, 101, 98, 111, 108, 108, 111, 0
name_1_46: .byte 82, 101, 113, 117, 101, 110, 97, 0
name_1_47: .byte 82, 105, 110, 99, 131, 110, 0
name_1_48: .byte 82, 111, 98, 108, 101, 100, 111, 0
name_1_49: .byte 82, 111, 108, 100, 128, 110, 0
name_1_50: .byte 83, 97, 108, 99, 101, 100, 111, 0
name_1_51: .byte 83, 97, 110, 116, 97, 110, 97, 0
name_1_52: .byte 83, 101, 114, 114, 97, 110, 111, 0
name_1_53: .byte 83, 111, 108, 101, 114, 0
name_1_54: .byte 84, 101, 106, 97, 100, 97, 0
name_1_55: .byte 84, 111, 108, 101, 100, 97, 110, 111, 0
name_1_56: .byte 85, 114, 98, 105, 110, 97, 0
name_1_57: .byte 86, 97, 108, 100, 101, 114, 114, 101, 121, 0
name_1_58: .byte 86, 101, 103, 97, 0
name_1_59: .byte 86, 101, 108, 97, 0
name_1_60: .byte 86, 105, 99, 97, 114, 105, 111, 0
name_1_61: .byte 86, 105, 108, 108, 97, 108, 98, 97, 0
name_1_62: .byte 89, 117, 115, 116, 101, 0
name_1_63: .byte 90, 97, 109, 111, 114, 97, 0
name_2_0: .byte 65, 104, 114, 101, 110, 115, 0
name_2_1: .byte 65, 108, 98, 114, 101, 99, 104, 116, 0
name_2_2: .byte 66, 97, 99, 104, 109, 97, 110, 110, 0
name_2_3: .byte 66, 97, 117, 109, 97, 110, 110, 0
name_2_4: .byte 66, 101, 104, 114, 101, 110, 115, 0
name_2_5: .byte 66, 135, 104, 109, 0
name_2_6: .byte 66, 114, 97, 110, 100, 116, 0
name_2_7: .byte 66, 117, 99, 104, 104, 111, 108, 122, 0
name_2_8: .byte 68, 105, 101, 116, 114, 105, 99, 104, 0
name_2_9: .byte 68, 114, 101, 120, 108, 101, 114, 0
name_2_10: .byte 69, 98, 101, 114, 104, 97, 114, 116, 0
name_2_11: .byte 69, 99, 107, 101, 114, 116, 0
name_2_12: .byte 69, 110, 103, 101, 108, 0
name_2_13: .byte 70, 97, 108, 107, 0
name_2_14: .byte 70, 105, 101, 100, 108, 101, 114, 0
name_2_15: .byte 70, 135, 114, 115, 116, 101, 114, 0
name_2_16: .byte 70, 114, 97, 110, 107, 0
name_2_17: .byte 71, 101, 114, 108, 97, 99, 104, 0
name_2_18: .byte 71, 114, 105, 109, 109, 0
name_2_19: .byte 72, 97, 97, 115, 0
name_2_20: .byte 72, 97, 114, 116, 109, 97, 110, 110, 0
name_2_21: .byte 72, 101, 105, 110, 114, 105, 99, 104, 0
name_2_22: .byte 72, 101, 108, 98, 105, 103, 0
name_2_23: .byte 72, 111, 102, 101, 114, 0
name_2_24: .byte 74, 97, 110, 115, 101, 110, 0
name_2_25: .byte 74, 136, 103, 101, 114, 0
name_2_26: .byte 75, 97, 105, 115, 101, 114, 0
name_2_27: .byte 75, 101, 108, 108, 101, 114, 0
name_2_28: .byte 75, 105, 114, 115, 99, 104, 0
name_2_29: .byte 75, 135, 104, 108, 101, 114, 0
name_2_30: .byte 75, 114, 97, 102, 116, 0
name_2_31: .byte 75, 114, 134, 103, 101, 114, 0
name_2_32: .byte 76, 97, 110, 103, 0
name_2_33: .byte 76, 101, 104, 109, 97, 110, 110, 0
name_2_34: .byte 76, 105, 110, 100, 110, 101, 114, 0
name_2_35: .byte 76, 111, 114, 101, 110, 122, 0
name_2_36: .byte 77, 97, 117, 114, 101, 114, 0
name_2_37: .byte 77, 101, 110, 122, 101, 108, 0
name_2_38: .byte 77, 101, 116, 122, 103, 101, 114, 0
name_2_39: .byte 78, 101, 117, 98, 101, 114, 116, 0
name_2_40: .byte 78, 111, 119, 97, 107, 0
name_2_41: .byte 79, 115, 116, 101, 114, 109, 97, 110, 110, 0
name_2_42: .byte 80, 102, 101, 105, 102, 102, 101, 114, 0
name_2_43: .byte 80, 111, 104, 108, 0
name_2_44: .byte 82, 97, 117, 99, 104, 0
name_2_45: .byte 82, 101, 105, 110, 104, 97, 114, 100, 116, 0
name_2_46: .byte 82, 105, 99, 104, 116, 101, 114, 0
name_2_47: .byte 82, 105, 116, 116, 101, 114, 0
name_2_48: .byte 83, 97, 117, 101, 114, 0
name_2_49: .byte 83, 99, 104, 97, 100, 101, 0
name_2_50: .byte 83, 99, 104, 136, 102, 101, 114, 0
name_2_51: .byte 83, 99, 104, 114, 101, 105, 98, 101, 114, 0
name_2_52: .byte 83, 101, 105, 100, 101, 108, 0
name_2_53: .byte 83, 111, 109, 109, 101, 114, 0
name_2_54: .byte 83, 116, 97, 104, 108, 0
name_2_55: .byte 83, 116, 101, 105, 110, 101, 114, 0
name_2_56: .byte 84, 104, 111, 109, 97, 0
name_2_57: .byte 85, 108, 108, 114, 105, 99, 104, 0
name_2_58: .byte 86, 111, 103, 116, 0
name_2_59: .byte 87, 97, 103, 110, 101, 114, 0
name_2_60: .byte 87, 101, 105, 115, 115, 0
name_2_61: .byte 87, 101, 110, 100, 116, 0
name_2_62: .byte 87, 105, 110, 107, 108, 101, 114, 0
name_2_63: .byte 90, 105, 101, 103, 108, 101, 114, 0
name_3_0: .byte 65, 103, 111, 115, 116, 105, 110, 105, 0
name_3_1: .byte 65, 108, 98, 97, 110, 101, 115, 101, 0
name_3_2: .byte 65, 109, 97, 116, 111, 0
name_3_3: .byte 66, 97, 114, 111, 110, 101, 0
name_3_4: .byte 66, 97, 115, 105, 108, 101, 0
name_3_5: .byte 66, 101, 108, 108, 105, 110, 105, 0
name_3_6: .byte 66, 101, 110, 101, 100, 101, 116, 116, 105, 0
name_3_7: .byte 66, 105, 97, 110, 99, 111, 0
name_3_8: .byte 66, 114, 117, 110, 105, 0
name_3_9: .byte 67, 97, 108, 97, 98, 114, 101, 115, 101, 0
name_3_10: .byte 67, 97, 112, 117, 116, 111, 0
name_3_11: .byte 67, 97, 114, 98, 111, 110, 101, 0
name_3_12: .byte 67, 97, 114, 117, 115, 111, 0
name_3_13: .byte 67, 97, 115, 116, 101, 108, 108, 105, 0
name_3_14: .byte 67, 97, 116, 116, 97, 110, 101, 111, 0
name_3_15: .byte 67, 111, 108, 111, 109, 98, 111, 0
name_3_16: .byte 67, 111, 110, 116, 105, 0
name_3_17: .byte 67, 111, 112, 112, 111, 108, 97, 0
name_3_18: .byte 67, 111, 115, 116, 97, 0
name_3_19: .byte 68, 97, 109, 105, 97, 110, 105, 0
name_3_20: .byte 68, 111, 110, 97, 116, 105, 0
name_3_21: .byte 69, 115, 112, 111, 115, 105, 116, 111, 0
name_3_22: .byte 70, 97, 98, 98, 114, 105, 0
name_3_23: .byte 70, 97, 114, 105, 110, 97, 0
name_3_24: .byte 70, 101, 114, 114, 97, 110, 116, 101, 0
name_3_25: .byte 70, 101, 114, 114, 105, 0
name_3_26: .byte 70, 111, 110, 116, 97, 110, 97, 0
name_3_27: .byte 70, 114, 97, 110, 99, 104, 105, 0
name_3_28: .byte 71, 97, 108, 108, 111, 0
name_3_29: .byte 71, 97, 116, 116, 105, 0
name_3_30: .byte 71, 101, 110, 116, 105, 108, 101, 0
name_3_31: .byte 71, 105, 111, 114, 100, 97, 110, 111, 0
name_3_32: .byte 71, 114, 97, 115, 115, 111, 0
name_3_33: .byte 71, 114, 101, 99, 111, 0
name_3_34: .byte 71, 114, 105, 109, 97, 108, 100, 105, 0
name_3_35: .byte 76, 101, 111, 110, 101, 0
name_3_36: .byte 76, 111, 109, 98, 97, 114, 100, 105, 0
name_3_37: .byte 76, 111, 110, 103, 111, 0
name_3_38: .byte 77, 97, 110, 99, 117, 115, 111, 0
name_3_39: .byte 77, 97, 114, 99, 104, 101, 116, 116, 105, 0
name_3_40: .byte 77, 97, 114, 105, 97, 110, 105, 0
name_3_41: .byte 77, 97, 114, 105, 110, 111, 0
name_3_42: .byte 77, 97, 114, 116, 105, 110, 101, 108, 108, 105, 0
name_3_43: .byte 77, 105, 108, 97, 110, 105, 0
name_3_44: .byte 77, 111, 110, 116, 105, 0
name_3_45: .byte 77, 111, 114, 101, 108, 108, 105, 0
name_3_46: .byte 78, 101, 103, 114, 105, 0
name_3_47: .byte 79, 114, 108, 97, 110, 100, 111, 0
name_3_48: .byte 80, 97, 108, 117, 109, 98, 111, 0
name_3_49: .byte 80, 97, 114, 105, 115, 105, 0
name_3_50: .byte 80, 101, 108, 108, 101, 103, 114, 105, 110, 105, 0
name_3_51: .byte 80, 105, 110, 105, 0
name_3_52: .byte 82, 105, 99, 99, 105, 0
name_3_53: .byte 82, 105, 110, 97, 108, 100, 105, 0
name_3_54: .byte 82, 105, 118, 97, 0
name_3_55: .byte 82, 111, 109, 97, 110, 111, 0
name_3_56: .byte 82, 111, 115, 101, 116, 116, 105, 0
name_3_57: .byte 83, 97, 108, 97, 0
name_3_58: .byte 83, 97, 110, 116, 111, 114, 111, 0
name_3_59: .byte 83, 101, 114, 114, 97, 0
name_3_60: .byte 83, 105, 108, 118, 101, 115, 116, 114, 105, 0
name_3_61: .byte 84, 101, 115, 116, 97, 0
name_3_62: .byte 86, 97, 108, 101, 110, 116, 105, 110, 105, 0
name_3_63: .byte 86, 105, 116, 97, 108, 101, 0
name_4_0: .byte 65, 98, 101, 98, 101, 0
name_4_1: .byte 65, 100, 101, 121, 101, 109, 105, 0
name_4_2: .byte 65, 109, 97, 100, 105, 0
name_4_3: .byte 65, 110, 100, 101, 114, 115, 101, 110, 0
name_4_4: .byte 65, 115, 97, 110, 116, 101, 0
name_4_5: .byte 66, 97, 108, 111, 103, 117, 110, 0
name_4_6: .byte 66, 97, 107, 107, 101, 114, 0
name_4_7: .byte 66, 101, 114, 103, 115, 116, 114, 135, 109, 0
name_4_8: .byte 66, 111, 97, 107, 121, 101, 0
name_4_9: .byte 67, 97, 109, 97, 114, 97, 0
name_4_10: .byte 67, 105, 115, 115, 129, 0
name_4_11: .byte 68, 97, 104, 108, 0
name_4_12: .byte 68, 97, 110, 115, 111, 0
name_4_13: .byte 68, 101, 109, 105, 114, 0
name_4_14: .byte 68, 105, 97, 108, 108, 111, 0
name_4_15: .byte 68, 117, 98, 111, 105, 115, 0
name_4_16: .byte 68, 117, 97, 114, 116, 101, 0
name_4_17: .byte 69, 114, 105, 107, 115, 101, 110, 0
name_4_18: .byte 70, 97, 121, 101, 0
name_4_19: .byte 70, 101, 114, 114, 101, 105, 114, 97, 0
name_4_20: .byte 70, 111, 102, 97, 110, 97, 0
name_4_21: .byte 71, 105, 114, 97, 114, 100, 0
name_4_22: .byte 72, 97, 105, 100, 97, 114, 97, 0
name_4_23: .byte 72, 97, 115, 115, 97, 110, 0
name_4_24: .byte 72, 111, 114, 118, 128, 116, 104, 0
name_4_25: .byte 73, 116, 111, 0
name_4_26: .byte 74, 97, 110, 115, 115, 111, 110, 0
name_4_27: .byte 75, 111, 117, 97, 115, 115, 105, 0
name_4_28: .byte 75, 97, 121, 97, 0
name_4_29: .byte 75, 105, 109, 0
name_4_30: .byte 75, 111, 110, 129, 0
name_4_31: .byte 75, 111, 118, 97, 99, 0
name_4_32: .byte 75, 111, 119, 97, 108, 0
name_4_33: .byte 75, 117, 121, 112, 101, 114, 0
name_4_34: .byte 76, 97, 117, 114, 101, 110, 116, 0
name_4_35: .byte 76, 101, 102, 101, 118, 114, 101, 0
name_4_36: .byte 76, 105, 110, 100, 0
name_4_37: .byte 77, 98, 101, 108, 101, 0
name_4_38: .byte 77, 101, 110, 115, 97, 104, 0
name_4_39: .byte 77, 111, 114, 101, 97, 117, 0
name_4_40: .byte 78, 97, 107, 97, 116, 97, 0
name_4_41: .byte 78, 100, 105, 97, 121, 101, 0
name_4_42: .byte 78, 105, 108, 115, 101, 110, 0
name_4_43: .byte 78, 111, 118, 128, 107, 0
name_4_44: .byte 79, 107, 97, 102, 111, 114, 0
name_4_45: .byte 79, 107, 111, 114, 111, 0
name_4_46: .byte 79, 108, 115, 101, 110, 0
name_4_47: .byte 79, 119, 117, 115, 117, 0
name_4_48: .byte 80, 97, 114, 107, 0
name_4_49: .byte 80, 101, 114, 101, 105, 114, 97, 0
name_4_50: .byte 80, 101, 116, 114, 111, 118, 0
name_4_51: .byte 80, 105, 110, 116, 111, 0
name_4_52: .byte 80, 111, 112, 101, 115, 99, 117, 0
name_4_53: .byte 82, 111, 99, 104, 97, 0
name_4_54: .byte 83, 97, 116, 111, 0
name_4_55: .byte 83, 105, 108, 118, 97, 0
name_4_56: .byte 83, 105, 115, 115, 111, 107, 111, 0
name_4_57: .byte 84, 97, 110, 97, 107, 97, 0
name_4_58: .byte 84, 97, 118, 97, 114, 101, 115, 0
name_4_59: .byte 84, 111, 117, 114, 129, 0
name_4_60: .byte 84, 114, 97, 111, 114, 129, 0
name_4_61: .byte 86, 97, 110, 32, 68, 111, 114, 110, 0
name_4_62: .byte 86, 105, 100, 101, 105, 114, 97, 0
name_4_63: .byte 86, 105, 115, 115, 101, 114, 0

; Everybody who plays, in the order of the clubs. people.asm explains the records.
        .asset players, data, file="art/players.bin"
