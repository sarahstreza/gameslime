; Passes, lobs, crosses, shots and headers: where the ball should go and how fast it has to leave for that,
; and the moment in which it does.
;
; A kick is planned first: the speed of the ball goes to P_KICK_X, _Y and _Z. Then the move begins, and in
; the frame in which the foot meets the ball, `move_action` in moves.asm calls `release_kick`.

        ; The angle of a way: 0 along z, growing toward x.
        .macro way_angle to, x, z
        atan2 \to, \x, \z
        .endm

; Plan a pass along the grass. In: p7 = the person, p0 and p1 = where to, p2 = how fast it should arrive.
; Changes p0 to p3.
plan_ground:
        pushp p4
        ldp  p3, [ball_x]
        subf p0, p3
        ldp  p3, [ball_z]
        subf p1, p3
        length p3, p0, p1, p4
        cmpf p3, #0.5
        jges @far
        movf p3, #0.5
@far:   mulf p2, p2
        movp p4, p3
        mulf p4, #7.6                 ; what the grass and the air take on the way
        addf p2, p4
        sqrt p2, p2
        limit p2, 6.0, 25.0
        divf p2, p3
        mulf p0, p2
        mulf p1, p2
        stp  [p7 + P_KICK_X], p0
        stp  [p7 + P_KICK_Z], p1
        movf p0, #0
        stp  [p7 + P_KICK_Y], p0
        stp  [p7 + P_CURL], p0
        popp p4
        ret

; Plan a high one. In: p7 = the person, p0 and p1 = where to, p2 = how high it is when it gets there,
; p3 = how much time it takes on top of the usual, in seconds. Changes p0 to p3.
plan_lob:
        pushp p4
        pushp p5
        pushp p6
        movp p6, p3
        ldp  p3, [ball_x]
        subf p0, p3
        ldp  p3, [ball_z]
        subf p1, p3
        length p3, p0, p1, p4
        cmpf p3, #1
        jges @far
        movf p3, #1
@far:   ; The time in the air grows with the way.
        addf p6, #0.72
        movp p4, p3
        mulf p4, #0.028
        addf p6, p4
        ; How fast along the grass, with what the air takes.
        movp p4, p3
        mulf p4, #0.0062
        addf p4, #1
        divf p4, p6                   ; the speed for each meter
        mulf p0, p4
        mulf p1, p4
        stp  [p7 + P_KICK_X], p0
        stp  [p7 + P_KICK_Z], p1
        ldp  p5, [ball_y]
        subf p2, p5
        divf p2, p6
        mulf p6, #GRAVITY * 0.52
        addf p2, p6
        stp  [p7 + P_KICK_Y], p2
        movf p0, #0
        stp  [p7 + P_CURL], p0
        popp p6
        popp p5
        popp p4
        ret

; Plan a shot at the goal that the person's team plays to.
; In: p7 = the person, p0 = z and p1 = y in the plane of the goal, p2 = the speed. Changes p0 to p3.
plan_shot:
        pushp p4
        pushp p5
        pushp p6
        ldw  r8, [p7 + P_TEAM]
        record p6, r8, 7, teams
        ldp  p3, [p6 + T_WAY]
        mulf p3, #LONG_HALF
        ldp  p4, [ball_x]
        subf p3, p4                   ; along x
        ldp  p4, [ball_z]
        subf p0, p4                   ; and z
        length p4, p3, p0, p5
        cmpf p4, #1
        jges @far
        movf p4, #1
@far:   movp p5, p4
        mulf p5, #0.0058
        addf p5, #1
        mulf p5, p4
        divf p5, p2                   ; p5 = the time that it takes
        divf p2, p4
        mulf p3, p2
        mulf p0, p2
        stp  [p7 + P_KICK_X], p3
        stp  [p7 + P_KICK_Z], p0
        ldp  p4, [ball_y]
        subf p1, p4
        divf p1, p5
        mulf p5, #GRAVITY * 0.5
        addf p1, p5
        stp  [p7 + P_KICK_Y], p1
        movf p0, #0
        stp  [p7 + P_CURL], p0
        popp p6
        popp p5
        popp p4
        ret

; Nobody is perfect: turn a planned kick by up to an angle, and make it a little too hard or too soft.
; In: p7 = the person, p0 = the largest angle, in radians. Changes p0 to p3.
spoil_kick:
        pushp p4
        random_side p1, r4
        random_side p2, r6
        addf p1, p2                   ; the sum of two is small more often than not
        mulf p1, #0.5
        mulf p0, p1
        ldp  p1, [p7 + P_KICK_X]
        ldp  p2, [p7 + P_KICK_Z]
        movp p3, p2
        mulf p3, p0
        movp p4, p1
        mulf p4, p0
        addf p1, p3
        subf p2, p4
        absf p0
        negf p0
        mulf p0, #0.6
        addf p0, #1
        mulf p1, p0
        mulf p2, p0
        stp  [p7 + P_KICK_X], p1
        stp  [p7 + P_KICK_Z], p2
        popp p4
        ret

; How much a pass or a shot goes wrong. In: \stat = the number of the player, 0 to 99. Out: \to, in radians.
        .macro error_of to, stat, share
        movf \to, #104
        subf \to, \stat
        mulf \to, #\share / 100.0
        .endm

; Begin the move for the planned kick. In: p7 = the person, r0 = the action, r6 = whom the ball is for.
; Changes p0 to p3.
begin_kick:
        stw  [p7 + P_TO], r6
        pushp p4
        mov  r8, r0
        ldp  p0, [p7 + P_KICK_X]
        ldp  p1, [p7 + P_KICK_Z]
        way_angle r4, p0, p1
        stw  [p7 + P_AIM], r4
        ; The better foot straight on, and the outer one to the side.
        ldw  r0, [p7 + P_ANGLE]
        sub  r4, r0
        mov  r1, #1                   ; to the right with the left foot
        cmp  r4, #$1800
        jgts @foot
        mov  r1, #0
        cmp  r4, #-$1800
        jlts @foot
        ldw  r1, [p7 + P_FLAGS]
        shr  r1, #1
        and  r1, #1
@foot:  mov  r0, r8
        mov  r2, #1
        stw  [p7 + P_KICK], r2
        call act
        popp p4
        ret

; The ball leaves p7 now. Changes everything but p7.
release_kick:
        mov  r0, #0
        stw  [p7 + P_KICK], r0
        stw  [p7 + P_RUN], r0
        stw  [ball_held], r0
        stw  [ball_free], r0
        stw  [touch_time], r0
        mov  r0, #NOBODY
        stw  [ball_owner], r0
        ldp  p0, [p7 + P_KICK_X]
        stp  [ball_speed_x], p0
        ldp  p0, [p7 + P_KICK_Y]
        stp  [ball_speed_y], p0
        ldp  p0, [p7 + P_KICK_Z]
        stp  [ball_speed_z], p0
        ldp  p0, [p7 + P_CURL]
        stp  [ball_curl], p0
        ldw  r0, [p7 + P_TO]
        stw  [ball_to], r0
        mov  r0, #26
        stw  [p7 + P_WAIT], r0
        mov  r0, #1
        stw  [ball_kicked], r0
        call touch_ball
        ldw  r0, [ball_last]
        stw  [ball_player], r0
        ; For the numbers after the match.
        ldw  r0, [p7 + P_TEAM]
        stw  [pass_side], r0
        record p6, r0, 7, teams
        ldw  r0, [ball_to]
        cmp  r0, #NOBODY
        jeq  @no_pass
        ldw  r0, [p6 + T_PASSES]
        add  r0, #1
        stw  [p6 + T_PASSES], r0
@no_pass:
        call find_offside
        ldp  p0, [ball_speed_x]
        ldp  p1, [ball_speed_z]
        length p2, p0, p1, p3
        cmpf p2, #19
        jgts @hard
        effect sound_pass
        jmp  find_path
@hard:  effect sound_shot
        jmp  find_path

; Whoever touches the ball. In: p7. Changes r0 and r1.
touch_ball:
        movp p0, p7
        subp p0, #people
        shrp p0, #7
        ldw  r1, [ball_last]
        cmp  r0, r1
        jeq  @same
        stw  [ball_before], r1
@same:  stw  [ball_last], r0
        ldw  r0, [p7 + P_TEAM]
        stw  [side_with_ball], r0
        ret
        .var ball_player, 2           ; who kicked it or had it at their feet last. Whom it only hits does not count
        .var ball_before, 2           ; who had touched it before the last one did
        .var side_with_ball, 2        ; the team that has the ball, or had it last
        .var touch_time, 2            ; frames since the last kick

; ---- Who gets it

; Where a teammate will be when a ball gets there that leaves now.
; In: p5 = the teammate. Out: p0 and p1. Changes p2 and p3.
lead_teammate:
        ldp  p0, [p5 + P_X]
        ldp  p1, [p5 + P_Z]
        ldp  p2, [ball_x]
        subf p2, p0
        ldp  p3, [ball_z]
        subf p3, p1
        mulf p2, p2
        mulf p3, p3
        addf p2, p3
        sqrt p2, p2
        mulf p2, #1.0 / 16.0
        addf p2, #0.25                ; the time, about
        ldp  p3, [p5 + P_SPEED_X]
        mulf p3, p2
        addf p0, p3
        ldp  p3, [p5 + P_SPEED_Z]
        mulf p3, p2
        addf p1, p3
        ; Not over the line.
        limit p0, -LONG_HALF + 2.0, LONG_HALF - 2.0
        limit p1, -WIDE_HALF + 2.5, WIDE_HALF - 2.5
        ret

; The teammate that a kick means who goes in some direction.
; In: p7 = the person, r8 = the angle, p5 = how far away they should be. Out: r0 = the person's number, or
; NOBODY. Changes p0 to p3.
find_receiver:
        pushp p6
        pushp p5
        pushp p4
        mov  r0, #NOBODY
        stw  [best_one], r0
        movf p0, #1000.0
        stp  [best_cost], p0
        ; How far to the side of the angle they may be: 62 degrees, or 20 with less help. With none, the
        ; ball goes just where the stick points. A throw and the like always find somebody.
        ldw  r0, [p7 + P_TEAM]
        record p1, r0, 7, teams
        mov  r4, #$2C00
        ldp  p1, [p1 + T_PAD]
        cmpp p1, #0
        jeq  @helped
        ldw  r0, [phase]
        cmp  r0, #PHASE_PLAY
        jne  @helped
        ldw  r0, [set_assist]
        cmp  r0, #1
        jltu @helped
        jgtu @chosen
        mov  r4, #$0E00
@helped:
        stw  [widest], r4
        ldw  r0, [p7 + P_TEAM]
        mov  r1, #SIDE * PERSON_SIZE
        mul  p6, r0, r1
        addp p6, #people
        mov  r9, #SIDE
@next:  cmpp p6, p7
        jeq  @skip
        ldw  r0, [p6 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        ldp  p0, [p6 + P_X]
        ldp  p1, [ball_x]
        subf p0, p1
        ldp  p1, [p6 + P_Z]
        ldp  p2, [ball_z]
        subf p1, p2
        length p2, p0, p1, p3
        cmpf p2, #2.5
        jlts @skip
        way_angle r6, p0, p1
        sub  r6, r8
        jges @turned
        neg  r6
@turned:
        ldw  r2, [widest]
        cmp  r6, r2
        jgtu @skip
        ext  p0, r6
        itof p0, p0
        mulf p0, #1.0 / 420.0         ; a degree costs as much as 0.43 meters
        subf p2, p5
        absf p2
        mulf p2, #0.8
        addf p0, p2
        ; The keeper only if there is nobody else.
        ldw  r2, [p6 + P_SLOT]
        test r2, r2
        jne  @field
        addf p0, #40
@field: ldp  p1, [best_cost]
        cmpf p0, p1
        jges @skip
        ; With an opponent in the way, somebody else who is about there is better.
        pushp p0
        ldp  p0, [p6 + P_X]
        ldp  p1, [p6 + P_Z]
        call find_lane
        popp p0
        ldp  p1, [lane_free]
        cmpf p1, #0.3
        jges @open
        addf p0, #11
        ldp  p1, [best_cost]
        cmpf p0, p1
        jges @skip
@open:
        stp  [best_cost], p0
        movp p0, p6
        subp p0, #people
        shrp p0, #7
        stw  [best_one], r0
@skip:  addp p6, #PERSON_SIZE
        sub  r9, #1
        jne  @next
@chosen:
        popp p4
        popp p5
        popp p6
        ldw  r0, [best_one]
        ret
        .var widest, 2
        .var best_one, 2
        .var best_cost, 4

; ---- What the pad, or the console, asks for

WISH_NONE    = 0
WISH_PASS    = 1
WISH_THROUGH = 2
WISH_LOB     = 3
WISH_SHOOT   = 4
WISH_CURL    = 5                      ; a shot that bends around the keeper

        ; The error of a kick by one of the numbers of p7.
        .macro spoil_by stat, share
        ldw  r0, [p7 + \stat]
        ext  p1, r0
        itof p1, p1
        error_of p0, p1, \share
        call spoil_kick
        .endm

; Do what the team's wish says, with the ball at the feet of p7. In: p6 = the team. Changes p0 to p3.
do_wish:
        pushp p4
        pushp p5
        ; Where to: the stick, or straight on.
        ldw  r8, [p7 + P_ANGLE]
        ldp  p0, [p6 + T_PUSH]
        cmpf p0, #0.25
        jlts @ahead
        ldp  p0, [p6 + T_STICK_X]
        ldp  p1, [p6 + T_STICK_Z]
        way_angle r8, p0, p1
@ahead: ldw  r0, [p6 + T_WISH_TIME]
        ext  p5, r0
        itof p5, p5
        ldw  r9, [p6 + T_WISH]
        mov  r0, #WISH_NONE
        stw  [p6 + T_WISH], r0
        cmp  r9, #WISH_PASS
        jeq  @pass
        cmp  r9, #WISH_THROUGH
        jeq  @through
        cmp  r9, #WISH_LOB
        jeq  @lob
        call wish_shot
        jmp  @done
@pass:  call wish_pass
        jmp  @done
@through:
        call wish_through
        jmp  @done
@lob:   call wish_lob
@done:  popp p5
        popp p4
        ret

        ; The person with the number r0.
        .macro person_at to, number
        ext  \to, \number
        shlp \to, #7
        addp \to, #people
        .endm

        ; A point ahead of the ball. In: r8 = the angle, \far = a pair with how far. Out: p0 and p1.
        .macro point_ahead far
        sin  p0, r8
        mulf p0, \far
        ldp  p2, [ball_x]
        addf p0, p2
        cos  p1, r8
        mulf p1, \far
        ldp  p2, [ball_z]
        addf p1, p2
        .endm

; These get the angle in r8 and in p5 for how many frames the button was held.
wish_pass:
        mulf p5, #0.8
        addf p5, #8                   ; how far
        call find_receiver
        push r0
        cmp  r0, #NOBODY
        jeq  @space
        person_at p5, r0
        call lead_teammate
        movf p2, #10.5
        jmp  @plan
@space: point_ahead p5
        movf p2, #3
@plan:  call plan_ground
        spoil_by P_PASS, 0.07
        pop  r6
        mov  r0, #ACT_PASS
        jmp  begin_kick

wish_through:
        mulf p5, #0.6
        addf p5, #13
        call find_receiver
        push r0
        cmp  r0, #NOBODY
        jeq  @space
        person_at p5, r0
        call lead_teammate
        ; Into the space ahead of them, toward the goal.
        ldp  p2, [p6 + T_WAY]
        mulf p2, #8.5
        addf p0, p2
        limit p0, -LONG_HALF + 5.0, LONG_HALF - 5.0
        movf p2, #5.5
        jmp  @plan
@space: addf p5, #6
        point_ahead p5
        movf p2, #3
@plan:  call plan_ground
        spoil_by P_PASS, 0.08
        pop  r6
        mov  r0, #ACT_PASS
        jmp  begin_kick

wish_lob:
        ; From the side near the goal it is a cross.
        ldp  p0, [ball_x]
        ldp  p1, [p6 + T_WAY]
        mulf p0, p1
        cmpf p0, #29
        jlts @lob
        ldp  p1, [ball_z]
        absf p1
        cmpf p1, #13
        jgts plan_cross
@lob:   addf p5, #18
        call find_receiver
        push r0
        cmp  r0, #NOBODY
        jeq  @space
        person_at p5, r0
        call lead_teammate
        jmp  @plan
@space: point_ahead p5
@plan:  movf p2, #0.4
        movf p3, #0.15
        call plan_lob
        spoil_by P_PASS, 0.1
        pop  r6
        mov  r0, #ACT_LOB
        jmp  begin_kick

; A cross to the teammate who is nearest to the spot before the goal, at the height of a head.
; In: p7 = the person, p6 = the team. Changes p0 to p3 and p5.
plan_cross:
        push r8
        push r9
        pushp p6
        ; From 8 to 15 meters in front of the goal.
        random_part p5, r0
        mulf p5, #-7
        addf p5, #LONG_HALF - 8.0
        ldp  p0, [p6 + T_WAY]
        mulf p5, p0
        ldw  r0, [p7 + P_TEAM]
        mov  r1, #SIDE * PERSON_SIZE
        mul  p6, r0, r1
        addp p6, #people + PERSON_SIZE
        mov  r9, #SIDE - 1
        mov  r8, #NOBODY
        movf p0, #400.0               ; no farther than 20 meters
        stp  [best_cost], p0
@next:  cmpp p6, p7
        jeq  @skip
        ldw  r0, [p6 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        ldp  p0, [p6 + P_X]
        subf p0, p5
        ldp  p1, [p6 + P_Z]
        square p2, p0, p1, p3
        ldp  p0, [best_cost]
        cmpf p2, p0
        jges @skip
        stp  [best_cost], p2
        movp p0, p6
        subp p0, #people
        shrp p0, #7
        mov  r8, r0
@skip:  addp p6, #PERSON_SIZE
        sub  r9, #1
        jne  @next
        movp p0, p5
        movf p1, #0
        cmp  r8, #NOBODY
        jeq  @plan
        person_at p5, r8
        call lead_teammate
@plan:  movf p2, #1.75
        movf p3, #0.12
        call plan_lob
        popp p6
        spoil_by P_PASS, 0.3
        mov  r6, r8
        pop  r9
        pop  r8
        mov  r0, #ACT_LOB
        jmp  begin_kick

FULL_POWER = 34.0                     ; frames until a shot is as hard as it gets

wish_shot:
        ldp  p0, [ball_x]
        ldp  p1, [p6 + T_WAY]
        mulf p0, p1
        cmpf p0, #4
        jges @shot
        ; From the own half it is a long ball out of there.
        movf p5, #46
        point_ahead p5
        movf p2, #0.3
        movf p3, #0.3
        call plan_lob
        mov  r6, #NOBODY
        mov  r0, #ACT_LOB
        jmp  begin_kick
@shot:  divf p5, #FULL_POWER
        cmpf p5, #1
        jles @power
        movf p5, #1
@power: ; Across: where the taker of a free kick looks, where the stick points, or into the far corner.
        ldw  r0, [phase]
        cmp  r0, #PHASE_READY
        jeq  @looks
        ldw  r0, [set_assist]
        cmp  r0, #2
        jne  @plays
@looks:
        ldp  p0, [p6 + T_WAY]
        mulf p0, #LONG_HALF
        ldp  p1, [ball_x]
        subf p0, p1
        cos  p1, r8
        mulf p0, p1
        sin  p1, r8
        absf p1
        cmpf p1, #0.3
        jges @steep
        movf p1, #0.3
@steep: divf p0, p1
        absf p0
        cos  p1, r8
        cmpf p1, #0
        jges @away
        negf p0
@away:  ldp  p1, [ball_z]
        addf p0, p1
        jmp  @height
@plays:
        ldp  p0, [p6 + T_STICK_Z]
        movp p1, p0
        absf p1
        cmpf p1, #0.2
        jlts @corner
        ldw  r2, [set_assist]
        test r2, r2
        jne  @partly
        mulf p0, #4.4
        limit p0, -3.05, 3.05         ; always between the posts
        jmp  @height
@partly:
        mulf p0, #5.6
        jmp  @height
@corner:
        ldp  p1, [ball_z]
        movf p0, #2.6
        cmpf p1, #0
        jlts @height
        negf p0
@height:
        ; Up: with the square of the power, and over the bar when it is too much.
        movp p1, p5
        mulf p1, p1
        mulf p1, #2.35
        addf p1, #0.3
        ; How hard, by the power and by who shoots.
        movp p2, p5
        mulf p2, #9
        addf p2, #18
        ldw  r8, [p7 + P_SHOOT]
        ext  p3, r8
        itof p3, p3
        mulf p3, #0.055
        addf p2, p3
        cmp  r9, #WISH_CURL
        jeq  @curl
        call plan_shot
        spoil_by P_SHOOT, 0.13
        mov  r6, #NOBODY
        mov  r0, #ACT_SHOOT
        call begin_kick
        jmp  count_shot
@curl:  mulf p2, #0.86
        call plan_shot
        call bend_shot
        spoil_by P_SHOOT, 0.09
        mov  r6, #NOBODY
        mov  r0, #ACT_SHOOT
        call begin_kick
        jmp  count_shot

; Let a planned shot leave to one side and come back. In: p7. Changes p0 to p3.
CURL = 0.42                           ; radians in a second
bend_shot:
        ; It bends toward the middle: away from the side where the shooter stands.
        movf p0, #-CURL
        ldp  p1, [ball_z]
        cmpf p1, #0
        jges @side
        negf p0
@side:  ldp  p2, [p7 + P_KICK_X]
        cmpf p2, #0
        jges @way
        negf p0
@way:   stp  [p7 + P_CURL], p0
        ; Turned the other way at first, by half of what it bends on its way of about 0.8 seconds.
        mulf p0, #-0.3
        ldp  p1, [p7 + P_KICK_X]
        ldp  p2, [p7 + P_KICK_Z]
        movp p3, p2
        mulf p3, p0
        addf p3, p1
        stp  [p7 + P_KICK_X], p3
        mulf p1, p0
        subf p2, p1
        stp  [p7 + P_KICK_Z], p2
        ret

; In: p7 = who shoots, p6 = the team. Changes p0.
count_shot:
        ldw  r0, [p6 + T_SHOTS]
        add  r0, #1
        stw  [p6 + T_SHOTS], r0
        mov  r0, #1
        stw  [shot_counts], r0
        call find_number
        stw  [shooter], r0
        ret
        .var shooter, 2               ; who shot last
        .var shot_counts, 2           ; 1 while a shot flies that could still count as one on target

; ---- Headers

; Meet the ball with the head. In: p7 = the person, p6 = the team, r0 = WISH_SHOOT to try for the goal,
; WISH_PASS for a teammate and WISH_LOB to get it away. Changes p0 to p3.
head_ball:
        pushp p4
        pushp p5
        cmp  r0, #WISH_SHOOT
        jeq  @goal
        cmp  r0, #WISH_PASS
        jeq  @pass
        ; Away, up and to the front.
        ldp  p0, [p6 + T_WAY]
        mulf p0, #20
        ldp  p1, [ball_x]
        addf p0, p1
        ldp  p1, [ball_z]
        mulf p1, #1.5
        random_side p2, r4
        mulf p2, #6
        addf p1, p2
        movf p2, #0.3
        movf p3, #0.15
        call plan_lob
        mov  r6, #NOBODY
        jmp  @jump
@goal:  random_side p0, r0
        mulf p0, #2.9
        movf p1, #0.6
        movf p2, #14
        call plan_shot
        spoil_by P_SHOOT, 0.6
        ldw  r0, [shot_counts]        ; two may jump for the same ball
        test r0, r0
        jne  @both
        call count_shot
@both:
        mov  r6, #NOBODY
        jmp  @jump
@pass:  ldw  r8, [p7 + P_ANGLE]
        ldp  p0, [p6 + T_PUSH]
        cmpf p0, #0.25
        jlts @ahead
        ldp  p0, [p6 + T_STICK_X]
        ldp  p1, [p6 + T_STICK_Z]
        way_angle r8, p0, p1
@ahead: movf p5, #10
        call find_receiver
        cmp  r0, #NOBODY
        jeq  @nobody
        push r0
        person_at p5, r0
        call lead_teammate
        movf p2, #0.3
        movf p3, #-0.35
        call plan_lob
        pop  r6
        jmp  @jump
@nobody:
        movf p5, #9
        point_ahead p5
        movf p2, #0.3
        movf p3, #-0.3
        call plan_lob
        mov  r6, #NOBODY
@jump:  mov  r0, #ACT_HEAD
        call begin_kick
        popp p5
        popp p4
        ret
