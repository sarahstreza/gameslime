; The 25 people on the pitch: what is known about each one, how they move their bodies, and drawing them.
;
; A person has 11 parts, and a move says how each is turned in each of its frames. Every frame the parts
; go half of the way to where the move wants them. So one move flows into the next, and moves need only
; half as many frames as the game shows.

PEOPLE   = 25
PLAYERS  = 22                         ; 0 to 10 are the first team, 11 to 21 the second one
REFEREE  = 22                         ; and then two at the lines
SIDE     = 11
NOBODY   = $FFFF

P_X        = 0                        ; where they are, three numbers
P_Y        = 4
P_Z        = 8
P_SPEED_X  = 12                       ; meters per second
P_POSE     = 16                       ; the frame of the move that they are in
P_SPEED_Z  = 20
P_ANGLE    = 24                       ; the way that they face
P_MOVE     = 26                       ; one of MOVE_
P_PHASE    = 28                       ; how far a move that repeats has got: 65,536 is once
P_LIFT     = 30                       ; how high their hips are, in millimeters
P_TURN     = 32                       ; how the hips turn on top of the angle
P_ACTION   = 34                       ; what they do, one of the ACT_ below, and since when
P_TIME     = 36
P_TEAM     = 38                       ; 0, 1, or 2 for the referees
P_SLOT     = 40                       ; the place in the team, 0 for the keeper
P_SQUAD    = 42                       ; the place in the squad
P_THINK    = 44                       ; frames until the next decision
P_ROLE     = 46                       ; one of the ROLE_ in plans.asm
P_WANT_X   = 48                       ; where they would like to be, and how fast they go there
P_WANT_Z   = 52
P_WANT     = 56
P_TOP      = 60                       ; the fastest that they run
P_FAR      = 64                       ; how far the ball is
P_HOME_X   = 68                       ; their place in the formation, from -1 to 1
P_HOME_Z   = 72
P_PACE     = 76                       ; what they are good at, 0 to 99 each
P_SHOOT    = 78
P_PASS     = 80
P_DRIBBLE  = 82
P_DEFEND   = 84
P_STRENGTH = 86                       ; for a keeper: how good a keeper
P_BREATH   = 88                       ; 0 to 32,767, which is fresh
P_CARDS    = 90                       ; 1 for a yellow one, 2 when they are off the pitch
P_FLAGS    = 92                       ; a sum of the FLAG_ below
P_WAIT     = 94                       ; frames in which they cannot touch the ball
P_KICK     = 96                       ; the kick that waits for its frame, one of KICK_
P_KICK_X   = 100                      ; the ball's speed then
P_KICK_Y   = 104
P_KICK_Z   = 108
P_CURL     = 112
P_TO       = 116                      ; who it is for, or NOBODY
P_DETAIL   = 118                      ; how fine the model is that is drawn: 0 to 2, or NOBODY for none
P_RUN      = 120                      ; frames that a run behind the defense still lasts
P_SHIRT    = 122                      ; the number on it
P_MARK     = 124                      ; whom they mark, or NOBODY
P_AIM      = 126                      ; the way that they turn to while they kick
PERSON_SIZE = 128

FLAG_OFFSIDE = 1                      ; was offside when the ball was last played
FLAG_LEFT    = 2                      ; the left foot is the better one
FLAG_HURT    = 4
FLAG_WATCH   = 8                      ; looks at the ball, and runs sideways for that

        .var people, PEOPLE * PERSON_SIZE
        .var places, PEOPLE * PARTS * PLACE_SIZE
        .var wear, PEOPLE * CLOTHES * MATERIAL_SIZE
        .var shadow_places, PEOPLE * PLACE_SIZE

; ---- What people can do. The numbers of `actions` below.

ACT_RUN     = 0                       ; anything on two feet, at any speed
ACT_PASS    = 1
ACT_SHOOT   = 2
ACT_LOB     = 3
ACT_HEAD    = 4
ACT_TACKLE  = 5
ACT_SLIDE   = 6
ACT_FALL    = 7
ACT_STUMBLE = 8
ACT_THROW   = 9
ACT_HOLD_UP = 10                      ; a throw-in, before the throw
ACT_DIVE    = 11
ACT_LOW     = 12
ACT_CATCH   = 13
ACT_LEAP    = 14
ACT_HOLD    = 15                      ; a keeper with the ball
ACT_ROLL    = 16
ACT_WINGS   = 17
ACT_FIST    = 18
ACT_KNEES   = 19
ACT_SAD     = 20
ACT_POINT   = 21
ACT_CARD    = 22
ACT_READY   = 23                      ; a keeper who waits for a shot

; For each: its move, and the same for the left; how many frames it takes, or 0 if it goes on until
; something else begins; and how much of their speed they keep, in 256ths per frame.
ACTION_MOVE  = 0
ACTION_LEFT  = 2
ACTION_TIME  = 4
ACTION_KEEP  = 6
actions:
        .word MOVE_STAND, MOVE_STAND, 0, 256
        .word MOVE_PASS, MOVE_PASS_LEFT, 20, 250
        .word MOVE_SHOOT, MOVE_SHOOT_LEFT, 28, 246
        .word MOVE_LOB, MOVE_LOB_LEFT, 28, 246
        .word MOVE_HEAD, MOVE_HEAD, 30, 250
        .word MOVE_TACKLE, MOVE_TACKLE_LEFT, 26, 244
        .word MOVE_SLIDE, MOVE_SLIDE_LEFT, 58, 247
        .word MOVE_FALL, MOVE_FALL, 82, 240
        .word MOVE_STUMBLE, MOVE_STUMBLE, 28, 251
        .word MOVE_THROW, MOVE_THROW, 40, 200
        .word MOVE_HOLD_UP, MOVE_HOLD_UP, 0, 200
        .word MOVE_DIVE, MOVE_DIVE_LEFT, 80, 252
        .word MOVE_DIVE_LOW, MOVE_DIVE_LOW_LEFT, 74, 250
        .word MOVE_CATCH, MOVE_CATCH, 26, 230
        .word MOVE_LEAP, MOVE_LEAP, 36, 246
        .word MOVE_HOLD, MOVE_HOLD, 0, 200
        .word MOVE_ROLL, MOVE_ROLL, 40, 220
        .word MOVE_ARMS_OUT, MOVE_ARMS_OUT, 0, 256
        .word MOVE_FIST, MOVE_FIST, 0, 220
        .word MOVE_KNEES, MOVE_KNEES, 0, 247
        .word MOVE_SAD, MOVE_SAD, 0, 200
        .word MOVE_POINT, MOVE_POINT, 64, 200
        .word MOVE_CARD, MOVE_CARD, 84, 200
        .word MOVE_READY, MOVE_READY, 0, 240

; Begin an action. In: p7 = the person, r0 = the action, r1 = 0 for the right side and 1 for the left.
; Changes p1.
act:    stw  [p7 + P_ACTION], r0
        record p1, r0, 3, actions
        test r1, r1
        jeq  @right
        addp p1, #ACTION_LEFT
@right: ldw  r2, [p1]
        stw  [p7 + P_MOVE], r2
        mov  r2, #0
        stw  [p7 + P_TIME], r2
        ret

; ---- Moving their bodies

WALKING   = 0.35                      ; the speeds from which on people walk, jog and sprint
JOGGING   = 2.3
SPRINTING = 6.2
; How much of a step a meter is, for each: 65,536 / 60 / its length.
WALK_STEP   = 65536.0 / 60.0 / 1.5
JOG_STEP    = 65536.0 / 60.0 / 2.7
SPRINT_STEP = 65536.0 / 60.0 / 4.2

; Pick the pose of this frame and move all parts toward it. In: p7 = the person. Preserves p7.
move_body:
        pushp p4
        pushp p5
        pushp p6
        ldw  r8, [p7 + P_ACTION]
        test r8, r8
        jne  @action
        ; On two feet: by how fast they go, and whether they look that way.
        ldp  p4, [p7 + P_SPEED_X]
        ldp  p5, [p7 + P_SPEED_Z]
        length p2, p4, p5, p3
        cmpf p2, #WALKING
        jlts @still
        atan2 r0, p4, p5
        ldw  r1, [p7 + P_ANGLE]
        sub  r0, r1
        jges @side
        neg  r0
@side:  cmp  r0, #$2800               ; about 56 degrees
        jgtu @shuffle
        cmpf p2, #JOGGING
        jlts @walk
        cmpf p2, #SPRINTING
        jlts @jog
        mov  r0, #MOVE_SPRINT
        mulf p2, #SPRINT_STEP
        jmp  @go
@jog:   mov  r0, #MOVE_JOG
        mulf p2, #JOG_STEP
        jmp  @go
@walk:  mov  r0, #MOVE_WALK
        mulf p2, #WALK_STEP
        jmp  @go
@shuffle:
        mov  r0, #MOVE_SHUFFLE
        mulf p2, #WALK_STEP
        jmp  @go
@still: movf p2, #420                 ; breathing
        mov  r0, #MOVE_STAND
        ldw  r1, [p7 + P_FLAGS]
@go:    stw  [p7 + P_MOVE], r0
        ftoi p2, p2
        ldw  r1, [p7 + P_PHASE]
        add  r1, r4
        stw  [p7 + P_PHASE], r1
        shr  r1, #12                  ; one of 16 frames
        jmp  @pose

@action:
        ldw  r0, [p7 + P_MOVE]
        ; Flying with the arms out and waiting for a shot repeat.
        cmp  r8, #ACT_WINGS
        jeq  @wings
        cmp  r8, #ACT_READY
        jeq  @ready
        ldw  r1, [p7 + P_TIME]
        shr  r1, #1
        jmp  @pose
@wings: ldw  r1, [p7 + P_TIME]
        ext  p2, r1
        mov  r3, #36
        mod  r1, p2, r3
        shr  r1, #1
        jmp  @pose
@ready: ldw  r1, [p7 + P_TIME]
        shr  r1, #2
        and  r1, #15

@pose:  call take_pose
        popp p6
        popp p5
        popp p4
        ret

; Move all parts of p7 half of the way to a pose. In: r0 = the move, r1 = its frame. Changes p0 to p6.
take_pose:
        stw  [p7 + P_POSE], r1
        record p1, r0, 3, moves
        ldw  r4, [p1 + 4]
        cmp  r1, r4
        jltu @inside
        mov  r1, r4
        sub  r1, #1
@inside:
        mov  r4, #POSE_WORDS * 2
        mul  p2, r1, r4
        ldp  p5, [p1]
        addp p5, p2                   ; the pose
        ldw  r0, [p7 + P_LIFT]
        ldw  r1, [p5]
        sub  r1, r0
        sar  r1, #1
        add  r0, r1
        stw  [p7 + P_LIFT], r0
        ; Hips: the turn is kept apart from the angle.
        ldw  r0, [p7 + P_TURN]
        ldw  r1, [p5 + 4]
        sub  r1, r0
        sar  r1, #1
        add  r0, r1
        stw  [p7 + P_TURN], r0
        call find_places
        .macro half_way from, to
        ldw  r1, [p6 + \to]
        ldw  r0, [p5 + \from]
        sub  r0, r1
        sar  r0, #1
        add  r1, r0
        stw  [p6 + \to], r1
        .endm
        half_way 2, PLACE_ANGLE_X
        half_way 6, PLACE_ANGLE_Z
        .macro move_part number
        half_way 2 + \number * 6, PLACE_ANGLE_X + \number * PLACE_SIZE
        half_way 4 + \number * 6, PLACE_ANGLE_Y + \number * PLACE_SIZE
        half_way 6 + \number * 6, PLACE_ANGLE_Z + \number * PLACE_SIZE
        .endm
        ; Elbows and knees only bend one way.
        .macro move_joint number
        half_way 2 + \number * 6, PLACE_ANGLE_X + \number * PLACE_SIZE
        .endm
        move_part PART_CHEST
        move_part PART_HEAD
        move_part PART_LEFT_ARM
        move_joint PART_LEFT_HAND
        move_part PART_RIGHT_ARM
        move_joint PART_RIGHT_HAND
        move_part PART_LEFT_LEG
        move_joint PART_LEFT_FOOT
        move_part PART_RIGHT_LEG
        move_joint PART_RIGHT_FOOT
        ret

; Out: p6 = the places of the parts of p7. Changes p0 and p1.
find_places:
        movp p0, p7
        subp p0, #people
        shrp p0, #7                   ; which person
        mov  r2, #PARTS * PLACE_SIZE
        mul  p6, r0, r2
        addp p6, #places
        ret
; The same for what they wear. Out: p6.
find_wear:
        movp p0, p7
        subp p0, #people
        shrp p0, #7
        mov  r2, #CLOTHES * MATERIAL_SIZE
        mul  p6, r0, r2
        addp p6, #wear
        ret

; Put the hips of a person where they are, for the 3D unit. In: p7 = the person, p6 = their places.
; Changes p0 to p2.
place_hips:
        ldp  p0, [p7 + P_X]
        stp  [p6 + PLACE_X], p0
        ldp  p0, [p7 + P_Z]
        stp  [p6 + PLACE_Z], p0
        ldw  r0, [p7 + P_LIFT]
        ext  p1, r0
        itof p1, p1
        mulf p1, #0.001
        ldp  p2, [p6 + PLACE_SCALE_Y]
        mulf p1, p2
        ldp  p2, [p7 + P_Y]
        addf p1, p2
        stp  [p6 + PLACE_Y], p1
        ldw  r0, [p7 + P_ANGLE]
        ldw  r1, [p7 + P_TURN]
        add  r0, r1
        stw  [p6 + PLACE_ANGLE_Y], r0
        ret

        .macro copy_joint to, from
        ldp  p0, [p5 + \from]
        stp  [p6 + \to], p0
        .endm

; Set up the joints of everybody, once.
make_bodies:
        movp p7, #people
@person:
        call find_places
        movp p5, #joints
        mov  r8, #PARTS
        movf p2, #1
@part:  ldw  r0, [p5]
        stw  [p6 + PLACE_PARENT], r0
        copy_joint PLACE_X, 2
        copy_joint PLACE_Y, 6
        copy_joint PLACE_Z, 10
        stp  [p6 + PLACE_SCALE_X], p2
        stp  [p6 + PLACE_SCALE_Y], p2
        stp  [p6 + PLACE_SCALE_Z], p2
        addp p5, #14
        addp p6, #PLACE_SIZE
        sub  r8, #1
        jne  @part
        mov  r0, #950
        stw  [p7 + P_LIFT], r0
        addp p7, #PERSON_SIZE
        cmpp p7, #people + PEOPLE * PERSON_SIZE
        jne  @person
        ret

; ---- What they wear

; Palettes: shirts and numbers of the two teams, their keepers and the referees.
SHIRT_PALETTE = 8

skins:  .word rgb(248, 200, 164), rgb(224, 164, 124), rgb(164, 108, 76), rgb(108, 70, 52)
hairs:  .word rgb(40, 32, 32), rgb(96, 60, 36), rgb(212, 164, 88), rgb(152, 76, 36), rgb(150, 146, 146), 0
boots:  .word rgb(32, 32, 40), rgb(240, 240, 240), rgb(224, 72, 32), rgb(200, 232, 48), rgb(56, 120, 224), rgb(32, 32, 40), rgb(32, 32, 40), rgb(248, 200, 40)

        .macro wear_plain what, ink
        movp p5, #plain_wear
        ldp  p0, [p5]
        stp  [p6 + \what * MATERIAL_SIZE], p0
        mov  r0, #0
        stw  [p6 + \what * MATERIAL_SIZE + MATERIAL_LEVELS], r0
        stw  [p6 + \what * MATERIAL_SIZE + MATERIAL_ALPHA], r0
        stw  [p6 + \what * MATERIAL_SIZE + MATERIAL_GLOW], r0
        stw  [p6 + \what * MATERIAL_SIZE + MATERIAL_COLOR], \ink
        .endm
plain_wear: .word 0, 0

; Dress a person.
; In: p7 = the person, p4 = the kit, r10 = the palette of their shirt, r11 = the look: the skin in bits 0
; and 1, the hair in bits 2 to 4, and which boots in bits 5 to 7. r12 is 1 for a keeper, with long sleeves
; and gloves. Changes r0 to r7.
dress:  pushp p5
        pushp p6
        push r12
        push r10
        call find_wear
        pop  r5
        pop  r4
        ; The shirt has a pattern.
        ldp  p5, [p4 + KIT_FIRST]
        mov  r7, r10                  ; its first color
        mov  r0, #MODE_INDEXED
        mov  r1, r5
        shl  r1, #8
        stp  [p6 + WEAR_SHIRT * MATERIAL_SIZE], p0
        ldw  r2, [p4 + KIT_PATTERN]
        shl  r2, #10
        ext  p0, r2
        addp p0, #SHIRTS_AT
        stp  [p6 + WEAR_SHIRT * MATERIAL_SIZE + MATERIAL_IMAGE], p0
        mov  r0, #32
        stw  [p6 + WEAR_SHIRT * MATERIAL_SIZE + MATERIAL_WIDTH], r0
        stw  [p6 + WEAR_SHIRT * MATERIAL_SIZE + MATERIAL_HEIGHT], r0
        mov  r0, #0
        stw  [p6 + WEAR_SHIRT * MATERIAL_SIZE + MATERIAL_LEVELS], r0
        mov  r0, #$FFFF
        stw  [p6 + WEAR_SHIRT * MATERIAL_SIZE + MATERIAL_COLOR], r0
        ; The number on it.
        mov  r0, #MODE_INDEXED
        mov  r1, r5
        shl  r1, #8
        stp  [p6 + WEAR_NUMBER * MATERIAL_SIZE], p0
        ldw  r2, [p7 + P_SHIRT]
        shl  r2, #8
        ext  p0, r2
        addp p0, #NUMBERS_AT
        stp  [p6 + WEAR_NUMBER * MATERIAL_SIZE + MATERIAL_IMAGE], p0
        mov  r0, #16
        stw  [p6 + WEAR_NUMBER * MATERIAL_SIZE + MATERIAL_WIDTH], r0
        stw  [p6 + WEAR_NUMBER * MATERIAL_SIZE + MATERIAL_HEIGHT], r0
        mov  r0, #$FFFF
        stw  [p6 + WEAR_NUMBER * MATERIAL_SIZE + MATERIAL_COLOR], r0
        ; Skin, and the face, which is a picture in its color.
        mov  r0, r11
        and  r0, #3
        shl  r0, #1
        ext  p1, r0
        addp p1, #skins
        ldw  r3, [p1]
        wear_plain WEAR_SKIN, r3
        wear_plain WEAR_FOREARM, r3
        wear_plain WEAR_HAND, r3
        movp p0, #MODE_DIRECT
        stp  [p6 + WEAR_FACE * MATERIAL_SIZE], p0
        movp p0, #FACE_AT
        stp  [p6 + WEAR_FACE * MATERIAL_SIZE + MATERIAL_IMAGE], p0
        mov  r0, #32
        stw  [p6 + WEAR_FACE * MATERIAL_SIZE + MATERIAL_WIDTH], r0
        stw  [p6 + WEAR_FACE * MATERIAL_SIZE + MATERIAL_HEIGHT], r0
        mov  r0, #levels(face_art)
        stw  [p6 + WEAR_FACE * MATERIAL_SIZE + MATERIAL_LEVELS], r0
        stw  [p6 + WEAR_FACE * MATERIAL_SIZE + MATERIAL_COLOR], r3
        mov  r0, r11
        shr  r0, #1
        and  r0, #14
        ext  p1, r0
        addp p1, #hairs
        ldw  r2, [p1]
        test r2, r2
        jne  @hair
        ldw  r2, [p6 + WEAR_SKIN * MATERIAL_SIZE + MATERIAL_COLOR] ; none
@hair:  wear_plain WEAR_HAIR, r2
        mov  r0, r11
        shr  r0, #4
        and  r0, #14
        ext  p1, r0
        addp p1, #boots
        ldw  r2, [p1]
        wear_plain WEAR_BOOT, r2
        ldw  r2, [p4 + KIT_SHORTS]
        wear_plain WEAR_SHORTS, r2
        ldw  r2, [p4 + KIT_SOCKS]
        wear_plain WEAR_SOCK, r2
        ldw  r2, [p4 + KIT_SLEEVE]
        wear_plain WEAR_SLEEVE, r2
        test r4, r4
        jeq  @done
        wear_plain WEAR_FOREARM, r2
        mov  r2, #rgb(236, 236, 240)
        wear_plain WEAR_HAND, r2
@done:  popp p6
        popp p5
        ret

; Colors for a shirt and its number. In: p4 = the kit, r0 = the palette. Changes p0 to p2.
set_shirt_colors:
        mov  r2, #PALETTE_SIZE
        mul  p1, r0, r2
        addp p1, #PALETTES
        ldp  p0, [p4 + KIT_FIRST]
        stp  [p1 + 2], p0             ; 1 and 2
        ldw  r1, [p4 + KIT_INK]
        stw  [p1 + 6], r1
        stw  [p1 + 8], r1
        ret

; ---- Drawing them

; How large a person has to be, in pixels for a meter, for the finer models.
FINE_FROM  = 46.0
USUAL_FROM = 11.0
; What the 3D unit may spend on people, in lines. A frame has 320. The costs are in 16ths of a line.
PEOPLE_LINES = 150
COST_PLAIN = 5 * 16                   ; a person takes about 5 lines with the plain model,
COST_USUAL = 8 * 16                   ; 8 with the usual one
COST_FINE  = 17 * 16                  ; and 17 with the fine one

        .var seen_count, 2
        .var shadow_count, 2
        .var finest, 2                ; the finest model of this picture

; Find out who is in the picture and which model they get, then place them. The list gets them later.
sort_people:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        mov  r0, #0
        stw  [seen_count], r0
        stw  [shadow_count], r0
        movp p7, #people
        movp p5, #0                   ; what they cost with the models that fit their size
@person:
        mov  r10, #NOBODY
        ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @next
        ldp  p0, [p7 + P_X]
        ldp  p1, [p7 + P_Y]
        addf p1, #0.9
        ldp  p2, [p7 + P_Z]
        call find_on_screen
        jlts @next                    ; behind the camera
        ; In pixels for a meter.
        ldp  p2, [camera + CAMERA_ZOOM]
        divf p2, p3
        ; Outside by more than a person is large?
        movf p3, #1.7
        mulf p3, p2
        ftoi p3, p3
        cmp  r0, #0
        jges @right
        add  r0, r6
        jlts @next
        mov  r0, #0
@right: sub  r0, #SCREEN_WIDTH
        cmp  r0, r6
        jgts @next
        cmp  r1, #0
        jges @below
        add  r1, r6
        jlts @next
        mov  r1, #0
@below: sub  r1, #SCREEN_HEIGHT
        cmp  r1, r6
        jgts @next
        mov  r10, #2
        cmpf p2, #FINE_FROM
        jges @seen
        mov  r10, #1
        cmpf p2, #USUAL_FROM
        jges @seen
        mov  r10, #0
@seen:  ldw  r0, [seen_count]
        add  r0, #1
        stw  [seen_count], r0
        mov  r0, r10
        shl  r0, #1
        ext  p1, r0
        addp p1, #model_costs
        ldw  r1, [p1]
        ldw  r0, [people_cost]
        add  r0, r1
        stw  [people_cost], r0
        call find_places
        call place_hips
@next:  stw  [p7 + P_DETAIL], r10
        addp p7, #PERSON_SIZE
        cmpp p7, #people + PEOPLE * PERSON_SIZE
        jne  @person
        ; Too much for one frame? Then everybody gets a plainer model.
        mov  r8, #2
        ldw  r0, [people_cost]
        cmp  r0, #PEOPLE_LINES * 16
        jleu @fits
        mov  r8, #1
        ldw  r1, [seen_count]
        mov  r2, #COST_USUAL
        mul  p0, r1, r2
        cmpp p0, #PEOPLE_LINES * 16
        jleu @fits
        mov  r8, #0
@fits:  stw  [finest], r8
        mov  r0, #0
        stw  [people_cost], r0
        popp p7
        popp p6
        popp p5
        popp p4
        ret
model_costs: .word COST_PLAIN, COST_USUAL, COST_FINE
model_list: .long person_plain, person_usual, person_fine
        .var people_cost, 2

        ; A place that is not turned and has its own size: the first words of it.
        .macro copy_still
        movp p0, #0
        stp  [p6], p0
        stp  [p6 + 4], p0
        stp  [p6 + PLACE_SCALE_X], p2
        stp  [p6 + PLACE_SCALE_Y], p2
        stp  [p6 + PLACE_SCALE_Z], p2
        .endm

; Shadows of everybody in the picture, in one command.
draw_shadows:
        pushp p6
        pushp p7
        movp p7, #people
        movp p6, #shadow_places
        movf p2, #1
        mov  r6, #0
@person:
        ldw  r0, [p7 + P_DETAIL]
        cmp  r0, #NOBODY
        jeq  @next
        copy_still
        ldp  p0, [p7 + P_X]
        stp  [p6 + PLACE_X], p0
        ldp  p0, [p7 + P_Z]
        stp  [p6 + PLACE_Z], p0
        movf p0, #0.03
        stp  [p6 + PLACE_Y], p0
        addp p6, #PLACE_SIZE
        add  r6, #1
@next:  addp p7, #PERSON_SIZE
        cmpp p7, #people + PEOPLE * PERSON_SIZE
        jne  @person
        test r6, r6
        jeq  @done
        mov  r5, r6
        ldp  p0, [shadow_mesh]
        movp p1, #shadow_places
        call add_mesh
@done:  popp p7
        popp p6
        ret
draw_people:
        pushp p6
        pushp p7
        movp p7, #people
@person:
        ldw  r5, [p7 + P_DETAIL]
        cmp  r5, #NOBODY
        jeq  @next
        ldw  r0, [finest]
        cmp  r5, r0
        jleu @fine
        mov  r5, r0
@fine:  push r5
        call find_wear
        movp p0, p6
        mov  r5, #CLOTHES
        call add_materials
        call find_places
        pop  r5
        shl  r5, #2
        ext  p0, r5
        addp p0, #model_list
        ldp  p0, [p0]
        movp p1, p6
        mov  r5, #1
        call add_mesh
@next:  addp p7, #PERSON_SIZE
        cmpp p7, #people + PEOPLE * PERSON_SIZE
        jne  @person
        popp p7
        popp p6
        ret
