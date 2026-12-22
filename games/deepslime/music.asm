; The music, all in bank 3. The form of a song is in shared/music.asm.
        .bank 3

songs:  .word 9, drain_lead, drain_bells, drain_bass, no_drums
        .word 8, lab_lead, lab_bells, lab_bass, lab_drums
        .word 7, core_lead, core_bells, core_bass, core_drums
        .word 6, boss_lead, boss_bells, boss_bass, boss_drums
        .word 5, boss_lead, boss_bells, boss_bass, boss_drums
        .word 8, end_lead, end_bells, end_bass, lab_drums

        .include "../shared/music.asm"

; ---- The drain: slow and hollow, in A minor

drain_lead:  .word rest, rest, rest, rest, dl_1, dl_2, dl_3, dl_4, dl_5, dl_6, dl_7, dl_8, 0
drain_bells: .word db_am, db_f, db_dm, db_e, db_am, db_f, db_dm, db_e, db_f, db_g, db_am, db_am, 0
drain_bass:  .word da_a, da_f, da_d, da_e, da_a, da_f, da_d, da_e, da_f, da_g, da_a, da_a, 0
dl_1:   .byte 76, 6,  74, 2,  72, 8,  0, 0
dl_2:   .byte 0, 4,  69, 4,  72, 8,  0, 0
dl_3:   .byte 74, 6,  72, 2,  69, 4,  65, 4,  0, 0
dl_4:   .byte 68, 12,  0, 4,  0, 0
dl_5:   .byte 69, 4,  72, 4,  77, 8,  0, 0
dl_6:   .byte 76, 4,  74, 4,  71, 8,  0, 0
dl_7:   .byte 72, 6,  71, 2,  69, 8,  0, 0
dl_8:   .byte 0, 16,  0, 0
db_am:  .byte 57, 4,  64, 4,  72, 4,  71, 4,  0, 0
db_f:   .byte 53, 4,  60, 4,  69, 4,  64, 4,  0, 0
db_dm:  .byte 50, 4,  57, 4,  65, 4,  64, 4,  0, 0
db_e:   .byte 52, 4,  59, 4,  68, 4,  62, 4,  0, 0
db_g:   .byte 55, 4,  59, 4,  67, 4,  62, 4,  0, 0
da_a:   .byte 33, 12,  40, 4,  0, 0
da_f:   .byte 29, 12,  36, 4,  0, 0
da_d:   .byte 38, 12,  33, 4,  0, 0
da_e:   .byte 28, 12,  35, 4,  0, 0
da_g:   .byte 31, 12,  38, 4,  0, 0

; ---- The lab: glassy arpeggios, in D minor

lab_lead:    .word rest, rest, ll_1, ll_2, ll_3, ll_4, ll_1, ll_5, ll_6, ll_7, 0
lab_bells:   .word lb_dm, lb_bb, lb_dm, lb_bb, lb_gm, lb_a, lb_dm, lb_bb, lb_gm, lb_a, 0
lab_bass:    .word la_d, la_bb, la_d, la_bb, la_g, la_a, la_d, la_bb, la_g, la_a, 0
lab_drums:   .word ld_1, 0
ll_1:   .byte 0, 4,  81, 2,  79, 2,  77, 4,  76, 4,  0, 0
ll_2:   .byte 74, 12,  72, 4,  0, 0
ll_3:   .byte 70, 4,  74, 4,  79, 6,  77, 2,  0, 0
ll_4:   .byte 76, 8,  73, 8,  0, 0
ll_5:   .byte 74, 4,  77, 4,  82, 8,  0, 0
ll_6:   .byte 81, 4,  79, 4,  77, 2,  76, 2,  74, 4,  0, 0
ll_7:   .byte 73, 10,  0, 6,  0, 0
lb_dm:  .byte 62, 2,  69, 2,  74, 2,  76, 2,  77, 2,  76, 2,  74, 2,  69, 2,  0, 0
lb_bb:  .byte 58, 2,  65, 2,  70, 2,  74, 2,  77, 2,  74, 2,  70, 2,  65, 2,  0, 0
lb_gm:  .byte 55, 2,  62, 2,  70, 2,  74, 2,  79, 2,  74, 2,  70, 2,  62, 2,  0, 0
lb_a:   .byte 57, 2,  64, 2,  69, 2,  73, 2,  76, 2,  73, 2,  69, 2,  64, 2,  0, 0
la_d:   .byte 38, 6,  38, 2,  45, 4,  38, 4,  0, 0
la_bb:  .byte 34, 6,  34, 2,  41, 4,  34, 4,  0, 0
la_g:   .byte 31, 6,  31, 2,  38, 4,  31, 4,  0, 0
la_a:   .byte 33, 6,  33, 2,  40, 4,  37, 4,  0, 0
ld_1:   .byte 124, 4,  124, 2,  124, 2,  124, 4,  124, 4,  0, 0

; ---- The core: a machine's heartbeat, in E, with an uneasy F

core_lead:   .word rest, rest, cl_1, cl_2, cl_1, cl_3, cl_4, cl_5, 0
core_bells:  .word cb_1, cb_1, cb_1, cb_2, cb_1, cb_2, cb_3, cb_1, 0
core_bass:   .word ca_e, ca_e, ca_e, ca_f, ca_e, ca_f, ca_g, ca_e, 0
core_drums:  .word cd_1, 0
cl_1:   .byte 76, 8,  77, 4,  76, 4,  0, 0
cl_2:   .byte 72, 8,  71, 4,  69, 4,  0, 0
cl_3:   .byte 72, 4,  74, 4,  77, 8,  0, 0
cl_4:   .byte 79, 6,  77, 2,  74, 4,  71, 4,  0, 0
cl_5:   .byte 76, 12,  0, 4,  0, 0
cb_1:   .byte 0, 2,  64, 2,  0, 2,  67, 2,  0, 2,  71, 2,  0, 2,  67, 2,  0, 0
cb_2:   .byte 0, 2,  65, 2,  0, 2,  69, 2,  0, 2,  72, 2,  0, 2,  69, 2,  0, 0
cb_3:   .byte 0, 2,  62, 2,  0, 2,  67, 2,  0, 2,  71, 2,  0, 2,  67, 2,  0, 0
ca_e:   .byte 28, 2,  28, 4,  28, 2,  40, 2,  28, 2,  29, 2,  28, 2,  0, 0
ca_f:   .byte 29, 2,  29, 4,  29, 2,  41, 2,  29, 2,  28, 2,  29, 2,  0, 0
ca_g:   .byte 31, 2,  31, 4,  31, 2,  43, 2,  31, 2,  30, 2,  29, 2,  0, 0
cd_1:   .byte 60, 2,  60, 4,  122, 2,  92, 4,  122, 2,  122, 2,  0, 0

; ---- Bosses and the escape: fast, in E minor

boss_lead:   .word bl_1, bl_2, bl_1, bl_3, bl_4, bl_5, bl_4, bl_6, 0
boss_bells:  .word bb_em, bb_em, bb_c, bb_b, bb_am, bb_em, bb_c, bb_b, 0
boss_bass:   .word ba_e, ba_e, ba_c, ba_b, ba_a, ba_e, ba_c, ba_b, 0
boss_drums:  .word bd_1, 0
bl_1:   .byte 76, 3,  75, 1,  76, 2,  79, 2,  78, 3,  76, 1,  75, 2,  71, 2,  0, 0
bl_2:   .byte 76, 3,  78, 1,  79, 2,  83, 2,  82, 4,  79, 4,  0, 0
bl_3:   .byte 75, 3,  76, 1,  78, 2,  81, 2,  79, 2,  78, 2,  75, 4,  0, 0
bl_4:   .byte 81, 4,  79, 2,  78, 2,  79, 4,  76, 4,  0, 0
bl_5:   .byte 78, 2,  79, 2,  78, 2,  76, 2,  75, 4,  71, 4,  0, 0
bl_6:   .byte 75, 2,  78, 2,  81, 2,  84, 2,  83, 8,  0, 0
bb_em:  .byte 64, 2,  67, 2,  71, 2,  67, 2,  64, 2,  67, 2,  71, 2,  67, 2,  0, 0
bb_c:   .byte 60, 2,  64, 2,  67, 2,  64, 2,  60, 2,  64, 2,  67, 2,  64, 2,  0, 0
bb_b:   .byte 59, 2,  63, 2,  66, 2,  63, 2,  59, 2,  63, 2,  66, 2,  69, 2,  0, 0
bb_am:  .byte 57, 2,  60, 2,  64, 2,  60, 2,  57, 2,  60, 2,  64, 2,  60, 2,  0, 0
ba_e:   .byte 40, 1,  40, 1,  52, 2,  40, 2,  40, 2,  40, 1,  40, 1,  52, 2,  43, 2,  42, 2,  0, 0
ba_c:   .byte 36, 1,  36, 1,  48, 2,  36, 2,  36, 2,  36, 1,  36, 1,  48, 2,  40, 2,  43, 2,  0, 0
ba_b:   .byte 35, 1,  35, 1,  47, 2,  35, 2,  35, 2,  35, 1,  35, 1,  47, 2,  39, 2,  42, 2,  0, 0
ba_a:   .byte 33, 1,  33, 1,  45, 2,  33, 2,  33, 2,  33, 1,  33, 1,  45, 2,  36, 2,  38, 2,  0, 0
bd_1:   .byte 60, 2,  124, 2,  95, 2,  124, 1,  60, 1,  60, 2,  124, 2,  95, 2,  124, 2,  0, 0

; ---- Outside again, in C

end_lead:    .word el_1, el_2, el_3, el_4, el_1, el_2, el_5, el_6, 0
end_bells:   .word eb_c, eb_am, eb_f, eb_g, eb_c, eb_am, eb_f, eb_c, 0
end_bass:    .word ea_c, ea_a, ea_f, ea_g, ea_c, ea_a, ea_f, ea_c, 0
el_1:   .byte 76, 4,  79, 4,  84, 6,  83, 2,  0, 0
el_2:   .byte 81, 4,  79, 4,  76, 8,  0, 0
el_3:   .byte 77, 4,  81, 4,  79, 4,  77, 4,  0, 0
el_4:   .byte 74, 12,  0, 4,  0, 0
el_5:   .byte 77, 4,  76, 4,  74, 4,  71, 4,  0, 0
el_6:   .byte 72, 14,  0, 2,  0, 0
eb_c:   .byte 60, 2,  64, 2,  67, 2,  72, 2,  76, 2,  72, 2,  67, 2,  64, 2,  0, 0
eb_am:  .byte 57, 2,  60, 2,  64, 2,  69, 2,  72, 2,  69, 2,  64, 2,  60, 2,  0, 0
eb_f:   .byte 53, 2,  57, 2,  60, 2,  65, 2,  69, 2,  65, 2,  60, 2,  57, 2,  0, 0
eb_g:   .byte 55, 2,  59, 2,  62, 2,  67, 2,  71, 2,  67, 2,  62, 2,  59, 2,  0, 0
ea_c:   .byte 36, 8,  43, 4,  40, 4,  0, 0
ea_a:   .byte 33, 8,  40, 4,  36, 4,  0, 0
ea_f:   .byte 29, 8,  36, 4,  33, 4,  0, 0
ea_g:   .byte 31, 8,  38, 4,  35, 4,  0, 0
