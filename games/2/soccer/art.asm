; The art of soccer.asm. `node scripts/draw-soccer.mjs` writes this file; do not edit it.

; ---- People: their parts and clothes, as the models name them

PART_PELVIS = 0
PART_CHEST = 1
PART_HEAD = 2
PART_LEFT_ARM = 3
PART_LEFT_HAND = 4
PART_RIGHT_ARM = 5
PART_RIGHT_HAND = 6
PART_LEFT_LEG = 7
PART_LEFT_FOOT = 8
PART_RIGHT_LEG = 9
PART_RIGHT_FOOT = 10
PARTS = 11

WEAR_SHIRT = 0
WEAR_SLEEVE = 1
WEAR_FOREARM = 2
WEAR_HAND = 3
WEAR_SHORTS = 4
WEAR_SOCK = 5
WEAR_BOOT = 6
WEAR_SKIN = 7
WEAR_HAIR = 8
WEAR_FACE = 9
WEAR_NUMBER = 10
CLOTHES = 11

; For each part, the one that it hangs on, and where its joint is there.
joints:
        .word PART_PELVIS
        .float 0.0000, 0.0000, 0.0000
        .word PART_PELVIS
        .float 0.0000, 0.0800, 0.0000
        .word PART_CHEST
        .float 0.0000, 0.4700, 0.0000
        .word PART_CHEST
        .float -0.2000, 0.4000, 0.0000
        .word PART_LEFT_ARM
        .float -0.0300, -0.2700, 0.0000
        .word PART_CHEST
        .float 0.2000, 0.4000, 0.0000
        .word PART_RIGHT_ARM
        .float 0.0300, -0.2700, 0.0000
        .word PART_PELVIS
        .float -0.1000, -0.0400, 0.0000
        .word PART_LEFT_LEG
        .float -0.0050, -0.4100, 0.0000
        .word PART_PELVIS
        .float 0.1000, -0.0400, 0.0000
        .word PART_RIGHT_LEG
        .float 0.0050, -0.4100, 0.0000

        .asset person_plain, mesh, file="art/person_plain.obj", parts=1, radius=2.2
        .asset person_usual, mesh, file="art/person_usual.obj", parts=1, radius=2.2
        .asset person_fine, mesh, file="art/person_fine.obj", parts=1, radius=2.2

; ---- Moves

MOVE_STAND = 0
MOVE_WALK = 1
MOVE_JOG = 2
MOVE_SPRINT = 3
MOVE_SHUFFLE = 4
MOVE_READY = 5
MOVE_PASS = 6
MOVE_PASS_LEFT = 7
MOVE_SHOOT = 8
MOVE_SHOOT_LEFT = 9
MOVE_LOB = 10
MOVE_LOB_LEFT = 11
MOVE_HEAD = 12
MOVE_TACKLE = 13
MOVE_TACKLE_LEFT = 14
MOVE_SLIDE = 15
MOVE_SLIDE_LEFT = 16
MOVE_FALL = 17
MOVE_STUMBLE = 18
MOVE_THROW = 19
MOVE_HOLD_UP = 20
MOVE_DIVE = 21
MOVE_DIVE_LEFT = 22
MOVE_DIVE_LOW = 23
MOVE_DIVE_LOW_LEFT = 24
MOVE_CATCH = 25
MOVE_LEAP = 26
MOVE_HOLD = 27
MOVE_ROLL = 28
MOVE_ARMS_OUT = 29
MOVE_FIST = 30
MOVE_KNEES = 31
MOVE_SAD = 32
MOVE_POINT = 33
MOVE_CARD = 34

POSE_WORDS = 34

; For each move: where its poses are, how many there are, and the frame in which the ball leaves.
MOVE_SIZE = 8
moves:
        .long poses + 0          ; STAND
        .word 16, 0
        .long poses + 1088          ; WALK
        .word 16, 0
        .long poses + 2176          ; JOG
        .word 16, 0
        .long poses + 3264          ; SPRINT
        .word 16, 0
        .long poses + 4352          ; SHUFFLE
        .word 16, 0
        .long poses + 5440          ; READY
        .word 16, 0
        .long poses + 6528          ; PASS
        .word 12, 8
        .long poses + 7344          ; PASS_LEFT
        .word 12, 8
        .long poses + 8160          ; SHOOT
        .word 16, 10
        .long poses + 9248          ; SHOOT_LEFT
        .word 16, 10
        .long poses + 10336          ; LOB
        .word 16, 10
        .long poses + 11424          ; LOB_LEFT
        .word 16, 10
        .long poses + 12512          ; HEAD
        .word 17, 10
        .long poses + 13668          ; TACKLE
        .word 15, 8
        .long poses + 14688          ; TACKLE_LEFT
        .word 15, 8
        .long poses + 15708          ; SLIDE
        .word 31, 12
        .long poses + 17816          ; SLIDE_LEFT
        .word 31, 12
        .long poses + 19924          ; FALL
        .word 41, 0
        .long poses + 22712          ; STUMBLE
        .word 15, 0
        .long poses + 23732          ; THROW
        .word 21, 18
        .long poses + 25160          ; HOLD_UP
        .word 2, 0
        .long poses + 25296          ; DIVE
        .word 41, 0
        .long poses + 28084          ; DIVE_LEFT
        .word 41, 0
        .long poses + 30872          ; DIVE_LOW
        .word 38, 0
        .long poses + 33456          ; DIVE_LOW_LEFT
        .word 38, 0
        .long poses + 36040          ; CATCH
        .word 14, 0
        .long poses + 36992          ; LEAP
        .word 19, 0
        .long poses + 38284          ; HOLD
        .word 2, 0
        .long poses + 38420          ; ROLL
        .word 21, 16
        .long poses + 39848          ; ARMS_OUT
        .word 19, 0
        .long poses + 41140          ; FIST
        .word 29, 0
        .long poses + 43112          ; KNEES
        .word 46, 0
        .long poses + 46240          ; SAD
        .word 41, 0
        .long poses + 49028          ; POINT
        .word 33, 0
        .long poses + 51272          ; CARD
        .word 43, 0

        .asset poses, data, file="art/poses.bin"

; ---- The stadium

        .asset grass_00_mesh, mesh, file="art/grass_00.obj"
        .asset grass_10_mesh, mesh, file="art/grass_10.obj"
        .asset grass_01_mesh, mesh, file="art/grass_01.obj"
        .asset grass_11_mesh, mesh, file="art/grass_11.obj"
        .asset around_mesh, mesh, file="art/around.obj"
        .asset boards_mesh, mesh, file="art/boards.obj"
        .asset stand_small_mesh, mesh, file="art/stand_small.obj"
        .asset stand_large_mesh, mesh, file="art/stand_large.obj"
        .asset end_small_mesh, mesh, file="art/end_small.obj"
        .asset end_large_mesh, mesh, file="art/end_large.obj"
        .asset goal_mesh, mesh, file="art/goal.obj"
        .asset net_mesh, mesh, file="art/net.obj"
        .asset ball_mesh, mesh, file="art/ball.obj"
        .asset ball_plain_mesh, mesh, file="art/ball_plain.obj"
        .asset shadow_day_mesh, mesh, file="art/shadow_day.obj"
        .asset shadow_night_mesh, mesh, file="art/shadow_night.obj"
        .asset shadow_ball_mesh, mesh, file="art/shadow_ball.obj"
        .asset marker_mesh, mesh, file="art/marker.obj"
        .asset aim_mesh, mesh, file="art/aim.obj"

; ---- Textures

        .asset turf_00, direct, levels=5, file="art/turf_00.png"
        .asset turf_10, direct, levels=5, file="art/turf_10.png"
        .asset turf_01, direct, levels=5, file="art/turf_01.png"
        .asset turf_11, direct, levels=5, file="art/turf_11.png"
        .asset net_art, direct, file="art/net_art.png"
        .asset net_far, direct, file="art/net_far.png"
        .asset crowd_colors, palette, file="art/crowd_colors.png"
        .asset crowd_calm, indexed, palette=crowd_colors, levels=4, file="art/crowd_calm.png"
        .asset crowd_cheer, indexed, palette=crowd_colors, levels=4, file="art/crowd_cheer.png"
        .asset face_art, direct, levels=3, file="art/face_art.png"

; ---- Shirts: 32 by 32 for each pattern, in colors 1 and 2 of a palette. 3 is for the collar and the hem.

PATTERN_PLAIN = 0
PATTERN_STRIPES = 1
PATTERN_HOOPS = 2
PATTERN_HALVES = 3
PATTERN_SASH = 4
PATTERN_CENTER = 5
PATTERN_BAND = 6
PATTERN_THIN = 7
PATTERN_CHECKS = 8
PATTERN_YOKE = 9
PATTERN_SIDES = 10
PATTERN_TIP = 11
PATTERNS = 12

        .asset shirts, data, file="art/shirts.bin"
        .asset numbers, data, file="art/numbers.bin"

; ---- Letters. A small one has 8 by 9 pixels and a large one 20 by 18, and then come their widths.

FIRST_LETTER = 32
LETTER_WIDE = 8
LETTER_TALL = 9
LARGE_WIDE = 20
LARGE_TALL = 18
LETTERS = 118
        .asset small_letters, data, file="art/small_letters.bin"
        .asset small_widths, data, file="art/small_widths.bin"
; In these texts, letters that ASCII does not have.
LETTER_UP = 144
LETTER_DOWN = 145
LETTER_LEFT = 146
LETTER_RIGHT = 147
LETTER_STAR = 148
LETTER_CROSS = 149
        .asset large_letters, data, file="art/large_letters.bin"
        .asset large_widths, data, file="art/large_widths.bin"

; ---- Crests: 32 by 32, one below the other, in the order of the clubs

CREST_SIDE = 32
CREST_BYTES = 2048
        .asset crests, direct, file="art/crests.png"
        .asset board_art, direct, levels=4, file="art/board_art.png"

; ---- Paints of things, as the models name them

PAINT_POST = 0
PAINT_NET = 1
PAINT_BOARD = 2
PAINT_CROWD = 3
PAINT_CONCRETE = 4
PAINT_ROOF = 5
PAINT_BALL = 6
PAINT_SHADOW = 7
PAINT_DIRT = 8
PAINT_WALL = 9
PAINTS = 10
