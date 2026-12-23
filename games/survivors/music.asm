; The music, all in bank 2. The form of a song is in shared/music.asm.
        .bank 2

songs:  .word 9, title_lead, field_bells, field_bass, no_drums
        .word 7, field_lead, field_bells, field_bass, field_drums
        .word 6, hero_lead, hero_bells, hero_bass, hero_drums

        .include "../shared/music.asm"

; ---- The meadow: quick and a little worried, in A minor. The title is the same without its tune.

title_lead:  .word rest, 0
field_lead:  .word fl_1, fl_2, fl_3, fl_4, fl_1, fl_5, fl_6, fl_7, fl_1, fl_2, fl_3, fl_4, fl_1, fl_5, fl_6, fl_7
             .word fl_8, fl_9, fl_10, fl_11, fl_12, fl_13, fl_14, fl_15, rest, rest, rest, rest, 0
field_bells: .word fb_am, fb_f, fb_c, fb_g, fb_am, fb_f, fb_g, fb_am, fb_am, fb_f, fb_c, fb_g, fb_am, fb_f, fb_g, fb_am
             .word fb_f, fb_g, fb_am, fb_c, fb_f, fb_g, fb_e, fb_e, fb_am, fb_f, fb_g, fb_e, 0
field_bass:  .word fa_a, fa_f, fa_c, fa_g, fa_a, fa_f, fa_g, fa_a, fa_a, fa_f, fa_c, fa_g, fa_a, fa_f, fa_g, fa_a
             .word fa_f, fa_g, fa_a, fa_c, fa_f, fa_g, fa_e, fa_e, fa_a, fa_f, fa_g, fa_e, 0
field_drums: .word fd_1, fd_1, fd_1, fd_2, 0
fl_1: .byte 69, 3,  72, 3,  76, 2,  76, 4,  74, 2,  72, 2,  0, 0
fl_2: .byte 72, 3,  69, 3,  65, 2,  69, 6,  0, 2,  0, 0
fl_3: .byte 67, 3,  72, 3,  76, 2,  79, 4,  76, 2,  74, 2,  0, 0
fl_4: .byte 74, 3,  71, 3,  67, 2,  74, 6,  0, 2,  0, 0
fl_5: .byte 77, 3,  76, 3,  72, 2,  69, 6,  0, 2,  0, 0
fl_6: .byte 71, 2,  72, 2,  74, 4,  76, 4,  71, 4,  0, 0
fl_7: .byte 69, 10,  0, 6,  0, 0
fl_8: .byte 77, 4,  76, 2,  74, 2,  72, 4,  69, 4,  0, 0
fl_9: .byte 74, 4,  72, 2,  71, 2,  67, 8,  0, 0
fl_10: .byte 72, 4,  71, 2,  69, 2,  76, 8,  0, 0
fl_11: .byte 79, 6,  76, 2,  72, 8,  0, 0
fl_12: .byte 77, 4,  79, 2,  81, 2,  77, 8,  0, 0
fl_13: .byte 79, 4,  77, 2,  74, 2,  71, 8,  0, 0
fl_14: .byte 76, 3,  75, 3,  76, 2,  80, 8,  0, 0
fl_15: .byte 76, 12,  0, 4,  0, 0
fb_am: .byte 57, 2,  64, 2,  69, 2,  72, 2,  69, 2,  64, 2,  69, 2,  64, 2,  0, 0
fb_f: .byte 53, 2,  60, 2,  65, 2,  69, 2,  65, 2,  60, 2,  65, 2,  60, 2,  0, 0
fb_c: .byte 55, 2,  60, 2,  64, 2,  67, 2,  64, 2,  60, 2,  64, 2,  60, 2,  0, 0
fb_g: .byte 55, 2,  59, 2,  62, 2,  67, 2,  62, 2,  59, 2,  62, 2,  59, 2,  0, 0
fb_e: .byte 52, 2,  59, 2,  64, 2,  68, 2,  64, 2,  59, 2,  64, 2,  59, 2,  0, 0
fa_a: .byte 33, 2,  33, 2,  45, 2,  33, 2,  33, 2,  33, 2,  45, 2,  40, 2,  0, 0
fa_f: .byte 29, 2,  29, 2,  41, 2,  29, 2,  29, 2,  29, 2,  41, 2,  36, 2,  0, 0
fa_c: .byte 36, 2,  36, 2,  48, 2,  36, 2,  36, 2,  36, 2,  48, 2,  43, 2,  0, 0
fa_g: .byte 31, 2,  31, 2,  43, 2,  31, 2,  31, 2,  31, 2,  43, 2,  38, 2,  0, 0
fa_e: .byte 28, 2,  28, 2,  40, 2,  28, 2,  28, 2,  28, 2,  40, 2,  35, 2,  0, 0
fd_1: .byte 48, 2,  100, 2,  84, 2,  100, 2,  48, 2,  48, 2,  84, 2,  100, 2,  0, 0
fd_2: .byte 48, 2,  100, 2,  84, 2,  100, 2,  48, 2,  84, 2,  84, 1,  84, 1,  84, 2,  0, 0

; ---- The Hero: faster, in E minor

hero_lead:  .word hl_1, hl_2, hl_3, hl_4, hl_1, hl_2, hl_5, hl_6, hl_7, hl_8, hl_7, hl_9, 0
hero_bells: .word hb_e, hb_e, hb_c, hb_d, hb_e, hb_e, hb_c, hb_b, hb_c, hb_d, hb_c, hb_b, 0
hero_bass:  .word ha_e, ha_e, ha_c, ha_d, ha_e, ha_e, ha_c, ha_b, ha_c, ha_d, ha_c, ha_b, 0
hero_drums: .word hd_1, hd_1, hd_1, hd_2, 0
hl_1: .byte 76, 2,  76, 2,  79, 2,  76, 2,  83, 4,  81, 2,  79, 2,  0, 0
hl_2: .byte 78, 2,  76, 2,  74, 2,  78, 2,  76, 6,  0, 2,  0, 0
hl_3: .byte 72, 2,  72, 2,  76, 2,  79, 2,  84, 4,  83, 2,  79, 2,  0, 0
hl_4: .byte 81, 3,  78, 3,  74, 2,  81, 6,  0, 2,  0, 0
hl_5: .byte 79, 4,  78, 2,  76, 2,  72, 4,  76, 4,  0, 0
hl_6: .byte 75, 4,  78, 4,  83, 6,  0, 2,  0, 0
hl_7: .byte 84, 6,  83, 2,  79, 4,  76, 4,  0, 0
hl_8: .byte 81, 6,  79, 2,  78, 4,  74, 4,  0, 0
hl_9: .byte 83, 4,  81, 4,  78, 4,  75, 4,  0, 0
hb_e: .byte 52, 2,  59, 2,  64, 2,  67, 2,  64, 2,  59, 2,  64, 2,  59, 2,  0, 0
hb_c: .byte 48, 2,  55, 2,  60, 2,  64, 2,  60, 2,  55, 2,  60, 2,  55, 2,  0, 0
hb_d: .byte 50, 2,  57, 2,  62, 2,  66, 2,  62, 2,  57, 2,  62, 2,  57, 2,  0, 0
hb_b: .byte 47, 2,  54, 2,  59, 2,  63, 2,  59, 2,  54, 2,  59, 2,  54, 2,  0, 0
ha_e: .byte 28, 2,  28, 1,  28, 1,  40, 2,  28, 2,  28, 2,  28, 1,  28, 1,  40, 2,  38, 2,  0, 0
ha_c: .byte 24, 2,  24, 1,  24, 1,  36, 2,  24, 2,  24, 2,  24, 1,  24, 1,  36, 2,  34, 2,  0, 0
ha_d: .byte 26, 2,  26, 1,  26, 1,  38, 2,  26, 2,  26, 2,  26, 1,  26, 1,  38, 2,  36, 2,  0, 0
ha_b: .byte 23, 2,  23, 1,  23, 1,  35, 2,  23, 2,  23, 2,  23, 1,  23, 1,  35, 2,  33, 2,  0, 0
hd_1: .byte 48, 2,  100, 1,  100, 1,  84, 2,  100, 2,  48, 1,  48, 1,  100, 2,  84, 2,  100, 2,  0, 0
hd_2: .byte 48, 2,  100, 1,  100, 1,  84, 2,  48, 2,  84, 1,  84, 1,  84, 2,  84, 1,  84, 1,  84, 2,  0, 0
