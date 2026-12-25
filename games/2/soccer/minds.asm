; What everybody does whom no pad controls: who goes for the ball, who marks whom, and what to do with the
; ball at their feet.
;
; Many numbers here are "along the way" of a team: x and z times T_WAY, so that the goal it plays to is always
; at the positive end.

; ---- Who gets there first

; When can each of a team be at the ball? Finds T_FIRST and T_SECOND, and for each person P_FAR, the time,
; and P_MARK, the point of the ball's path where they meet it.
; In: p6 = the team, r0 = its number. Changes everything but p6.
find_first:
        pushp p6
        mov  r1, #SIDE * PERSON_SIZE
        mul  p7, r0, r1
        addp p7, #people
        mov  r8, #SIDE
        mov  r0, #NOBODY
        stw  [first_one], r0
        stw  [second_one], r0
        movf p0, #50.0
        stp  [first_time], p0
        stp  [second_time], p0
@next:  movf p0, #90.0
        stp  [p7 + P_FAR], p0
        ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        ldw  r0, [ball_owner]
        cmp  r0, #NOBODY
        jeq  @free
        call ball_distance
        mulf p0, #1.0 / 7.0
        jmp  @rated
@free:  ldw  r0, [p7 + P_FLAGS]
        test r0, #FLAG_OFFSIDE
        jne  @skip
        ; The first point of the path that they can reach in the time that it takes the ball.
        movp p5, #path
        mov  r9, #0
        ; It takes the others a moment to see where a pass goes.
        ldw  r0, [ball_to]
        cmp  r0, #NOBODY
        jeq  @sees
        ldw  r1, [pass_side]
        ldw  r0, [p7 + P_TEAM]
        cmp  r0, r1
        jeq  @sees
        ldw  r9, [touch_time]
        shr  r9, #3
        neg  r9
        ldw  r2, [p7 + P_TEAM]
        record p1, r2, 7, teams
        ldw  r2, [p1 + T_LEVEL]
        shl  r2, #1
        ext  p1, r2
        addp p1, #level_sees
        ldw  r2, [p1]
        add  r9, r2
        jgts @late
        mov  r9, #0
@late:  mov  r1, #PATH_SIZE
        mul  p0, r9, r1
        addp p5, p0
@sees:  movf p6, #0.6                 ; how far they get
        ldp  p3, [p7 + P_TOP]
        mulf p3, #0.92 * PATH_STEP    ; and how much farther with each point
@point: ldp  p0, [p5]
        ldp  p1, [p7 + P_X]
        subf p0, p1
        mulf p0, p0
        ldp  p1, [p5 + 8]
        ldp  p2, [p7 + P_Z]
        subf p1, p2
        mulf p1, p1
        addf p0, p1
        movp p1, p6
        mulf p1, p1
        cmpf p0, p1
        jgts @far
        ldp  p1, [p5 + 4]
        cmpf p1, #1.5
        jgts @far
        ; A keeper only goes for it in the box.
        ldw  r2, [p7 + P_SLOT]
        test r2, r2
        jne  @there
        ldp  p1, [p5]
        absf p1
        cmpf p1, #LONG_HALF - BOX_DEEP + 0.5
        jlts @far
        ldp  p1, [p5 + 8]
        absf p1
        cmpf p1, #BOX_HALF
        jgts @far
@there: stw  [p7 + P_MARK], r9
        sqrt p0, p0
        mulf p0, #0.03                ; so that of two the nearer one goes
        ext  p1, r9
        itof p1, p1
        mulf p1, #PATH_STEP
        addf p0, p1
        jmp  @rated
@far:   addp p5, #PATH_SIZE
        addf p6, p3
        add  r9, #1
        cmp  r9, #PATH_POINTS
        jne  @point
        ; Not in time. Then to where it ends.
        sub  r9, #1
        stw  [p7 + P_MARK], r9
        ldw  r2, [p7 + P_SLOT]
        test r2, r2
        jeq  @skip
        sqrt p0, p0
        mulf p0, #0.15
        addf p0, #3
@rated: ldw  r2, [p7 + P_ACTION]
        cmp  r2, #ACT_RUN
        jeq  @runs
        cmp  r2, #ACT_READY
        jeq  @runs
        addf p0, #0.7
@runs:  movp p1, p7
        subp p1, #people
        shrp p1, #7                   ; r2 = the number
        ldw  r3, [ball_to]
        cmp  r3, r2
        jne  @compare
        subf p0, #0.35                ; the pass was for them
@compare:
        stp  [p7 + P_FAR], p0
        ldp  p3, [first_time]
        cmpf p0, p3
        jges @not_first
        stp  [second_time], p3
        stp  [first_time], p0
        ldw  r3, [first_one]
        stw  [second_one], r3
        stw  [first_one], r2
        jmp  @skip
@not_first:
        ldp  p3, [second_time]
        cmpf p0, p3
        jges @skip
        stp  [second_time], p0
        stw  [second_one], r2
@skip:  addp p7, #PERSON_SIZE
        sub  r8, #1
        jne  @next
        popp p6
        ldw  r0, [first_one]
        stw  [p6 + T_FIRST], r0
        ldw  r0, [second_one]
        stw  [p6 + T_SECOND], r0
        ret
        .var pass_side, 2             ; the team of whom the pass is for
        .var first_one, 2
        .var second_one, 2
        .var first_time, 4
        .var second_time, 4

; ---- A whole side

        .var shape_center, 4          ; along the way: where the middle of the formation is,
        .var shape_half, 4            ; how far it is from there to the first line and the last one,
        .var shape_wide, 4            ; how far to the sides,
        .var shape_follow, 4          ; and how much it moves with the ball
        .var team_attacks, 2          ; 1 if they have the ball
        .var team_number, 2

; Everybody of a team thinks. In: r0 = the team's number. Changes everything.
think_side:
        stw  [team_number], r0
        record p6, r0, 7, teams
        ldw  r1, [FRAME]
        xor  r1, r0
        and  r1, #1
        jne  @known
        call find_first
@known: ldw  r0, [team_number]
        call find_line
        ; The shape of the team.
        mov  r8, #0
        ldw  r0, [team_number]
        ldw  r1, [side_with_ball]
        cmp  r0, r1
        jne  @defend
        mov  r8, #1
        movf p2, #22
        movf p3, #30
        movf p0, #14
        movf p1, #0.24
        jmp  @shape
@defend:
        movf p2, #15.5
        movf p3, #20
        movf p0, #-9
        movf p1, #0.42
@shape: stw  [team_attacks], r8
        stp  [shape_half], p2
        stp  [shape_wide], p3
        stp  [shape_follow], p1
        ldw  r2, [p6 + T_TACTIC]
        exts p1, r2
        itof p1, p1
        mulf p1, #3.2
        addf p0, p1
        ldp  p1, [ball_x]
        ldp  p2, [p6 + T_WAY]
        mulf p1, p2
        mulf p1, #0.68
        addf p0, p1
        stp  [shape_center], p0
        ; The keeper, and then the ten others.
        ldw  r0, [team_number]
        mov  r1, #SIDE * PERSON_SIZE
        mul  p7, r0, r1
        addp p7, #people
        ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @others
        pushp p6
        call think_keeper
        popp p6
@others:
        mov  r8, #SIDE - 1
@next:  addp p7, #PERSON_SIZE
        ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        call has_pad
        jeq  @skip
        call waits_for_kick
        jeq  @skip
        push r8
        call think_person
        pop  r8
@skip:  sub  r8, #1
        jne  @next
        ret

; Is p7 the one that a pad controls? In: p6 = the team. Out: Z is set if so. Changes p0 and r2.
has_pad:
        ldp  p0, [p6 + T_PAD]
        cmpp p0, #0
        jeq  @no
        call find_number
        ldw  r2, [p6 + T_CONTROL]
        cmp  r0, r2
        ret
@no:    cmp  r0, #1                   ; r0 is 0, so that is not equal
        ret

; Does p7 stand ready for a free kick or the like? Out: Z is set if so. Changes p0 and r2.
waits_for_kick:
        ldw  r2, [phase]
        cmp  r2, #PHASE_READY
        jne  @no
        call find_number
        ldw  r2, [restart_taker]
        cmp  r0, r2
@no:    ret

; The offside line for a team: the second to last of the opponents, the ball or the middle, whichever is
; the farthest along its way. In: p6 = the team, r0 = its number. Changes everything but p6 and p7.
find_line:
        pushp p7
        xor  r0, #1
        mov  r1, #SIDE * PERSON_SIZE
        mul  p7, r0, r1
        addp p7, #people
        ldp  p3, [p6 + T_WAY]
        movf p4, #-60                 ; the last one
        movf p5, #-60                 ; and the one before
        mov  r4, #SIDE
@next:  ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        ldp  p0, [p7 + P_X]
        mulf p0, p3
        cmpf p0, p5
        jles @skip
        cmpf p0, p4
        jles @second
        movp p5, p4
        movp p4, p0
        jmp  @skip
@second:
        movp p5, p0
@skip:  addp p7, #PERSON_SIZE
        sub  r4, #1
        jne  @next
        ldp  p0, [ball_x]
        mulf p0, p3
        cmpf p5, p0
        jges @ball
        movp p5, p0
@ball:  cmpf p5, #0
        jges @half
        movf p5, #0
@half:  stp  [p6 + T_LINE], p5
        popp p7
        ret

; ---- One person

; In: p7 = the person, p6 = the team. Changes everything but p6 and p7.
think_person:
        ldw  r0, [p7 + P_FLAGS]
        and  r0, #$FFFF - FLAG_WATCH
        stw  [p7 + P_FLAGS], r0
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_RUN
        jne  @done
        call find_number
        mov  r8, r0
        ldw  r1, [ball_owner]
        cmp  r1, r8
        jeq  think_on_ball
        cmp  r1, #NOBODY
        jne  @owned
        mov  r2, #WISH_NONE
        call meet_header
        jeq  @done
        call find_number
        mov  r8, r0
        ldw  r1, [p6 + T_FIRST]
        cmp  r1, r8
        jeq  chase_ball
        ldw  r1, [ball_to]
        cmp  r1, r8
        jeq  chase_ball
        jmp  keep_place
@owned: ldw  r0, [team_attacks]
        test r0, r0
        jne  keep_place
        ldw  r0, [ball_held]
        test r0, r0
        jne  keep_place
        ldw  r1, [p6 + T_FIRST]
        cmp  r1, r8
        jne  @second
        ; The two lower levels wait for the ball in their own half.
        ldw  r0, [p6 + T_LEVEL]
        cmp  r0, #EVEN_LEVEL
        jgeu press_ball
        ldp  p0, [ball_x]
        ldp  p1, [p6 + T_WAY]
        mulf p0, p1
        cmpf p0, #5
        jgts cover_ball
        jmp  press_ball
@second:
        ldw  r1, [p6 + T_SECOND]
        cmp  r1, r8
        jne  keep_place
        ; The second one covers. Near the own goal they go for the ball as well, and so they do if the one
        ; with the pad is somewhere else.
        ldp  p0, [ball_x]
        ldp  p1, [p6 + T_WAY]
        mulf p0, p1
        cmpf p0, #-29
        jlts press_ball
        ldp  p1, [p6 + T_PAD]
        cmpp p1, #0
        jeq  cover_ball
        ldw  r0, [p6 + T_CONTROL]
        person_at p1, r0
        ldp  p0, [p1 + P_FAR]
        cmpf p0, #0.4                 ; in seconds
        jgts press_ball
        jmp  cover_ball
@done:  ret

; Run to where the ball will be.
chase_ball:
        ldw  r0, [p7 + P_MARK]
        cmp  r0, #PATH_POINTS
        jltu @point
        mov  r0, #0
@point: mov  r1, #PATH_SIZE
        mul  p1, r0, r1
        addp p1, #path
        ldp  p0, [p1]
        limit p0, -55.0, 55.0
        stp  [p7 + P_WANT_X], p0
        ldp  p0, [p1 + 8]
        limit p0, -37.5, 37.5
        stp  [p7 + P_WANT_Z], p0
        ldp  p0, [p7 + P_TOP]
        stp  [p7 + P_WANT], p0
        ret

; Is there a high ball for the head of p7? Then jump. In: r2 = what to do with it, one of WISH_, or WISH_NONE
; for what is best there. Out: Z is set if so. Changes p0 to p5.
meet_header:
        stw  [head_wish], r2
        ldp  p0, [ball_y]
        cmpf p0, #1.2
        jlts @no
        call ball_distance
        cmpf p0, #6
        jgts @no
        ldw  r0, [p7 + P_WAIT]
        test r0, r0
        jne  @no
        ldw  r0, [p7 + P_FLAGS]
        test r0, #FLAG_OFFSIDE
        jne  @no
        ; The move takes a sixth of a second until the head is up.
        ldp  p0, [path + 1 * PATH_SIZE + 4]
        cmpf p0, #1.6
        jlts @no
        cmpf p0, #2.6
        jgts @no
        ldp  p4, [path + 1 * PATH_SIZE]
        ldp  p0, [p7 + P_X]
        subf p4, p0
        ldp  p5, [path + 1 * PATH_SIZE + 8]
        ldp  p0, [p7 + P_Z]
        subf p5, p0
        length p0, p4, p5, p1
        ; A defender near the own goal gets to more of them, as they see the ball come.
        movf p2, #1.35
        ldp  p1, [p7 + P_X]
        ldp  p3, [p6 + T_WAY]
        mulf p1, p3
        cmpf p1, #-34
        jgts @reach
        movf p2, #1.8
@reach: cmpf p0, p2
        jgts @no
        ; Jump to it.
        mulf p4, #1.0 / 0.17
        mulf p5, #1.0 / 0.17
        stp  [p7 + P_SPEED_X], p4
        stp  [p7 + P_SPEED_Z], p5
        ; Near the goal it is a try, near the own one it goes far away.
        ldp  p0, [p7 + P_X]
        ldp  p1, [p6 + T_WAY]
        mulf p0, p1
        mov  r2, #WISH_LOB
        cmpf p0, #-22
        jlts @head
        mov  r2, #WISH_PASS
        cmpf p0, #LONG_HALF - 13.0
        jlts @head
        ldp  p0, [p7 + P_Z]
        absf p0
        cmpf p0, #11
        jgts @head
        mov  r2, #WISH_SHOOT
@head:  ldw  r0, [head_wish]
        test r0, r0
        jne  @asked
        mov  r0, r2
@asked: call head_ball
        cmp  r0, r0
        ret
@no:    mov  r0, #1
        test r0, r0
        ret
        .var head_wish, 2

; ---- Without the ball

; Get between the ball and the goal, near enough to take it. In: p7, p6. Changes p0 to p5.
go_press:
        ldw  r0, [ball_owner]
        person_at p5, r0
        call ball_distance
        stp  [ball_far], p0
        ; The point is 0.7 meters from the ball toward the goal, and a little ahead of where it goes.
        ldp  p0, [p6 + T_WAY]
        mulf p0, #-LONG_HALF
        ldp  p1, [ball_x]
        subf p0, p1
        ldp  p1, [ball_z]
        negf p1
        length p2, p0, p1, p3
        cmpf p2, #1
        jges @far
        movf p2, #1
@far:   movf p3, #0.7
        divf p3, p2
        mulf p0, p3
        mulf p1, p3
        ldp  p2, [ball_x]
        addf p0, p2
        ldp  p2, [ball_z]
        addf p1, p2
        ldp  p2, [p5 + P_SPEED_X]
        mulf p2, #0.3
        addf p0, p2
        ldp  p2, [p5 + P_SPEED_Z]
        mulf p2, #0.3
        addf p1, p2
        stp  [p7 + P_WANT_X], p0
        stp  [p7 + P_WANT_Z], p1
        ldp  p0, [p7 + P_TOP]
        ldp  p1, [ball_far]
        cmpf p1, #3.5
        jgts @run
        ldw  r2, [p7 + P_FLAGS]
        or   r2, #FLAG_WATCH
        stw  [p7 + P_FLAGS], r2
        mulf p0, #0.84
@run:   stp  [p7 + P_WANT], p0
        ret

; The same, and take it.
press_ball:
        call go_press
        ldp  p1, [ball_far]
        cmpf p1, #1.7
        jgts @slide
        ldw  r0, [p6 + T_LEVEL]
        shl  r0, #1
        ext  p1, r0
        addp p1, #tackle_chances
        ldw  r1, [p1]
        ldw  r0, [p7 + P_DEFEND]
        mul  p1, r1, r0               ; the chance in this frame, in 65,536ths
        ldw  r0, [RANDOM]
        cmp  r0, r2
        jgeu @done
        mov  r0, #ACT_TACKLE
        jmp  start_tackle
@slide: ; Only from the side, when the other one gets away, and seldom.
        cmpf p1, #2.7
        jgts @done
        ldw  r0, [RANDOM]
        cmp  r0, #150
        jgeu @done
        ldw  r0, [p7 + P_CARDS]       ; and never with a yellow card
        test r0, r0
        jne  @done
        ; A teammate of a pad's owner leaves that to them.
        ldp  p0, [p6 + T_PAD]
        cmpp p0, #0
        jne  @done
        mov  r0, #ACT_SLIDE
        jmp  start_tackle
@done:  ret
        .var ball_far, 4
; By how well the console plays: times the defending of the player, that is the chance for a tackle in a frame.
tackle_chances: .word 5, 7, 13, 22

; Go for the ball with the foot. In: p7 = the person, r0 = ACT_TACKLE or ACT_SLIDE. Changes p0 to p5.
start_tackle:
        push r0
        mov  r1, #0
        stw  [p7 + P_KICK], r1
        ; Toward where the ball will be in a sixth of a second.
        ldp  p4, [ball_speed_x]
        mulf p4, #0.16
        ldp  p0, [ball_x]
        addf p4, p0
        ldp  p0, [p7 + P_X]
        subf p4, p0
        ldp  p5, [ball_speed_z]
        mulf p5, #0.16
        ldp  p0, [ball_z]
        addf p5, p0
        ldp  p0, [p7 + P_Z]
        subf p5, p0
        way_angle r7, p4, p5
        stw  [p7 + P_ANGLE], r7
        ; A step, or a long slide.
        ldp  p0, [p7 + P_SPEED_X]
        ldp  p1, [p7 + P_SPEED_Z]
        length p2, p0, p1, p3
        pop  r0
        push r0
        cmp  r0, #ACT_SLIDE
        jeq  @slide
        limit p2, 2.4, 5.0
        jmp  @go
@slide: limit p2, 6.6, 8.2
@go:    ldw  r7, [p7 + P_ANGLE]
        sin  p0, r7
        mulf p0, p2
        stp  [p7 + P_SPEED_X], p0
        cos  p0, r7
        mulf p0, p2
        stp  [p7 + P_SPEED_Z], p0
        pop  r0
        push r0
        ldw  r1, [p7 + P_FLAGS]
        shr  r1, #1
        and  r1, #1
        call act
        pop  r0
        cmp  r0, #ACT_SLIDE
        jne  @done
        effect sound_slide
@done:  ret

; Behind the one who presses.
cover_ball:
        ldp  p0, [p6 + T_WAY]
        mulf p0, #-LONG_HALF
        ldp  p1, [ball_x]
        subf p0, p1
        ldp  p1, [ball_z]
        negf p1
        length p2, p0, p1, p3
        cmpf p2, #6
        jges @far
        movf p2, #6
@far:   movf p3, #5.5
        divf p3, p2
        mulf p0, p3
        mulf p1, p3
        ldp  p2, [ball_x]
        addf p0, p2
        ldp  p2, [ball_z]
        addf p1, p2
        stp  [p7 + P_WANT_X], p0
        stp  [p7 + P_WANT_Z], p1
        ldp  p0, [p7 + P_TOP]
        mulf p0, #0.88
        stp  [p7 + P_WANT], p0
        ldw  r0, [p7 + P_FLAGS]
        or   r0, #FLAG_WATCH
        stw  [p7 + P_FLAGS], r0
        ret

; The place in the formation, which moves with the ball. p4 and p5 are along the way here.
keep_place:
        ldp  p4, [p7 + P_HOME_X]
        ldp  p0, [shape_half]
        mulf p4, p0
        ldp  p0, [shape_center]
        addf p4, p0
        ldp  p5, [p7 + P_HOME_Z]
        ldp  p0, [shape_wide]
        mulf p5, p0
        ldp  p0, [ball_z]
        ldp  p1, [p6 + T_WAY]
        mulf p0, p1
        ldp  p1, [shape_follow]
        mulf p0, p1
        addf p5, p0
        ldw  r0, [team_attacks]
        test r0, r0
        jeq  @defend

        ; Run behind the defense now and then: along its line, and off when the pass comes.
        ldw  r0, [p7 + P_RUN]
        test r0, r0
        jne  @runs
        ldw  r1, [p7 + P_ROLE]
        cmp  r1, #ROLE_WIDE
        jltu @line
        ldw  r1, [RANDOM]
        cmp  r1, #1500
        jgtu @line
        ldw  r1, [ball_owner]
        cmp  r1, #NOBODY
        jeq  @line
        mov  r0, #90
@runs:  sub  r0, #1
        stw  [p7 + P_RUN], r0
        ldp  p4, [p6 + T_LINE]
        subf p4, #0.5
        ldp  p5, [p7 + P_Z]
        ldp  p0, [p6 + T_WAY]
        mulf p5, p0
        mulf p5, #0.93                ; a little toward the goal
@line:  ; Never offside.
        ldp  p0, [p6 + T_LINE]
        subf p0, #0.6
        cmpf p4, p0
        jles @go
        movp p4, p0
        jmp  @go

@defend:
        mov  r0, #0
        stw  [p7 + P_RUN], r0
        limit p4, -47.5, 40.0
        ; Back from a keeper with the ball, so that they can play it to somebody.
        ldw  r0, [ball_held]
        test r0, r0
        jeq  @playing
        limit p4, -47.5, 19.0
@playing:
        ldw  r0, [p7 + P_ROLE]
        cmp  r0, #ROLE_STRIKER
        jeq  @go
        call mark_somebody
@go:    limit p4, -49.0, 48.0
        limit p5, -32.5, 32.5
        ldp  p0, [p6 + T_WAY]
        mulf p4, p0
        mulf p5, p0
        ; How far is it?
        ldp  p0, [p7 + P_X]
        subf p0, p4
        ldp  p1, [p7 + P_Z]
        subf p1, p5
        length p2, p0, p1, p3
        cmpf p2, #1.1
        jges @away
        ldp  p4, [p7 + P_X]           ; near enough
        ldp  p5, [p7 + P_Z]
@away:  stp  [p7 + P_WANT_X], p4
        stp  [p7 + P_WANT_Z], p5
        ldw  r0, [p7 + P_FLAGS]
        ldw  r1, [team_attacks]
        test r1, r1
        jne  @speed
        or   r0, #FLAG_WATCH
        stw  [p7 + P_FLAGS], r0
        addf p2, #4                   ; more of a hurry
@speed: movf p0, #2.0
        cmpf p2, #3.5
        jlts @set
        movf p0, #4.2
        cmpf p2, #7
        jlts @set
        movf p0, #6.0
        cmpf p2, #13
        jlts @set
        ldp  p0, [p7 + P_TOP]
        mulf p0, #0.95
@set:   ldw  r2, [p7 + P_RUN]
        test r2, r2
        jeq  @store
        ldp  p0, [p7 + P_TOP]
@store: stp  [p7 + P_WANT], p0
        ret

; Move the place of a defender toward the nearest opponent there, on the side of the own goal.
; In: p4 and p5 = the place, along the way. Out: the same. Changes p0 to p3.
mark_somebody:
        pushp p6
        pushp p7
        ldp  p0, [p6 + T_WAY]
        stp  [mark_way], p0
        ldw  r0, [team_number]
        xor  r0, #1
        mov  r1, #SIDE * PERSON_SIZE
        mul  p6, r0, r1
        addp p6, #people + PERSON_SIZE
        movp p7, #0
        movf p3, #95.0                ; the square of how far they look
        mov  r0, #SIDE - 1
@next:  push r0
        ldw  r0, [p6 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        ldp  p0, [p6 + P_X]
        ldp  p2, [mark_way]
        mulf p0, p2
        subf p0, p4
        mulf p0, p0
        ldp  p1, [p6 + P_Z]
        mulf p1, p2
        subf p1, p5
        mulf p1, p1
        addf p0, p1
        cmpf p0, p3
        jges @skip
        movp p3, p0
        movp p7, p6
@skip:  addp p6, #PERSON_SIZE
        pop  r0
        sub  r0, #1
        jne  @next
        cmpp p7, #0
        jeq  @done
        movf p3, #0.5                 ; closely near the own goal, and loosely elsewhere
        cmpf p4, #-22
        jles @close
        movf p3, #0.3
@close: ldp  p2, [mark_way]
        ldp  p0, [p7 + P_X]
        mulf p0, p2
        subf p0, #1.5
        subf p0, p4
        mulf p0, p3
        addf p4, p0
        ldp  p0, [p7 + P_Z]
        mulf p0, p2
        mulf p0, #0.95
        subf p0, p5
        mulf p0, p3
        addf p5, p0
@done:  popp p7
        popp p6
        ret
        .var mark_way, 4

; ---- With the ball

        .var pressure, 4              ; how far the nearest opponent is

; In: p7 = who has the ball, p6 = the team. Changes everything but p6 and p7.
think_on_ball:
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_RUN
        jne  @done
        ldw  r0, [p7 + P_THINK]
        test r0, r0
        jeq  @decide
        sub  r0, #1
        stw  [p7 + P_THINK], r0
        jmp  run_on
@decide:
        ldw  r0, [p6 + T_LEVEL]
        shl  r0, #1
        ext  p0, r0
        addp p0, #think_times
        ldw  r1, [p0]
        ldw  r0, [RANDOM]
        and  r0, #3
        add  r0, r1
        stw  [p7 + P_THINK], r0
        call find_pressure
        call maybe_shoot
        jeq  @done
        call maybe_cross
        jeq  @done
        call find_pass
        ; How good does a pass have to be? Less so with somebody near.
        movf p1, #4.1
        ldp  p0, [pressure]
        cmpf p0, #6
        jgts @free
        movf p1, #2.7
        cmpf p0, #3
        jgts @free
        movf p1, #1.2
@free:  ldp  p0, [best_cost]
        cmpf p0, p1
        jgts @pass
        ; Out of there, if it is dangerous.
        ldp  p0, [pressure]
        cmpf p0, #2.4
        jgts @dribble
        ldp  p0, [ball_x]
        ldp  p1, [p6 + T_WAY]
        mulf p0, p1
        cmpf p0, #-30
        jgts @dribble
        jmp  clear_ball
@dribble:
        call choose_way
        jmp  run_on
@pass:  jmp  pass_to_best
@done:  ret
think_times: .word 34, 26, 13, 8

; Run where they decided to go.
run_on: ldw  r4, [p7 + P_AIM]
        sin  p0, r4
        mulf p0, #6
        ldp  p1, [p7 + P_X]
        addf p0, p1
        stp  [p7 + P_WANT_X], p0
        cos  p0, r4
        mulf p0, #6
        ldp  p1, [p7 + P_Z]
        addf p0, p1
        stp  [p7 + P_WANT_Z], p0
        ret

; The opponents of p7: their first record in \to. Changes r0, r1.
        .macro opponents to
        ldw  r0, [p7 + P_TEAM]
        xor  r0, #1
        mov  r1, #SIDE * PERSON_SIZE
        mul  \to, r0, r1
        addp \to, #people
        .endm

find_pressure:
        opponents p5
        ldp  p0, [p7 + P_X]
        ldp  p1, [p7 + P_Z]
        call nearest_there
        stp  [pressure], p0
        ret

; How far the nearest of 11 people is from a point. In: p5 = the first of them, p0 and p1 = the point.
; Out: p0. Changes p1 to p3.
nearest_there:
        pushp p4
        pushp p5
        movf p4, #2500.0
        push r12
        mov  r12, #SIDE
@next:  ldw  r7, [p5 + P_CARDS]
        cmp  r7, #2
        jeq  @skip
        ldp  p2, [p5 + P_X]
        subf p2, p0
        ldp  p3, [p5 + P_Z]
        subf p3, p1
        mulf p2, p2
        mulf p3, p3
        addf p2, p3
        cmpf p2, p4
        jges @skip
        movp p4, p2
@skip:  addp p5, #PERSON_SIZE
        sub  r12, #1
        jne  @next
        pop  r12
        sqrt p0, p4
        popp p5
        popp p4
        ret

; Choose the way to dribble: of seven, the one that goes ahead and away from others. Changes p0 to p5.
choose_way:
        pushp p6
        ; Toward the goal, or straight ahead while it is far away.
        ldp  p0, [p6 + T_WAY]
        movp p1, p0
        mulf p1, #LONG_HALF
        ldp  p2, [ball_x]
        subf p1, p2
        absf p1
        cmpf p1, #26
        jgts @straight
        mulf p1, p0
        ldp  p2, [ball_z]
        negf p2
        way_angle r8, p1, p2
        jmp  @base
@straight:
        mov  r8, #$4000
        cmpf p0, #0
        jges @base
        mov  r8, #$C000
@base:  stw  [base_way], r8
        movf p0, #-100.0
        stp  [way_worth], p0
        mov  r9, #0
@next:  ext  p0, r9
        shlp p0, #1
        addp p0, #ways
        ldw  r0, [p0]
        ldw  r8, [base_way]
        add  r8, r0
        ; What is it worth to go there?
        sin  p6, r8
        mulf p6, #4.5
        ldp  p0, [p7 + P_X]
        addf p6, p0
        cos  p1, r8
        mulf p1, #4.5
        ldp  p0, [p7 + P_Z]
        addf p1, p0
        pushp p1
        opponents p5
        popp p1
        movp p0, p6
        call nearest_there
        limit p0, 0.0, 5.0
        mulf p0, #0.75
        ; Straight on is better than to the side.
        ldw  r2, [base_way]
        sub  r2, r8
        cos  p2, r2
        mulf p2, #2.1
        addf p0, p2
        ; It is no use beyond the lines.
        absf p6
        cmpf p6, #LONG_HALF - 1.5
        jgts @out
        cos  p1, r8
        mulf p1, #4.5
        ldp  p2, [p7 + P_Z]
        addf p1, p2
        absf p1
        cmpf p1, #WIDE_HALF - 1.5
        jles @in
@out:   subf p0, #6
@in:    ldp  p1, [way_worth]
        cmpf p0, p1
        jles @worse
        stp  [way_worth], p0
        stw  [p7 + P_AIM], r8
@worse: add  r9, #1
        cmp  r9, #7
        jne  @next
        popp p6
        ; Fast if there is room.
        ldp  p0, [p7 + P_TOP]
        ldp  p1, [way_worth]
        cmpf p1, #4.6
        jges @fast
        mulf p0, #0.8
@fast:  stp  [p7 + P_WANT], p0
        ret
ways:   .word 0, $1400, -$1400, $2800, -$2800, $4400, -$4400
        .var base_way, 2
        .var way_worth, 4

; Shoot, if the goal is near and open enough. Out: Z is set if so.
maybe_shoot:
        ldp  p0, [p6 + T_WAY]
        mulf p0, #LONG_HALF
        ldp  p1, [ball_x]
        subf p0, p1
        ldp  p1, [ball_z]
        length p4, p0, p1, p2         ; how far it is
        cmpf p4, #31
        jgts @no
        cmpf p4, #0.5
        jlts @no
        absf p0
        divf p0, p4                   ; how much of the goal can be seen: 1 from straight ahead
        cmpf p0, #0.36
        jlts @no
        movf p1, #37
        subf p1, p4
        mulf p1, #1.0 / 22.0
        mulf p1, p1
        mulf p0, p1
        level_number p1, level_tries, p1
        mulf p0, p1
        ; Somebody in the way makes it less likely.
        ldp  p1, [pressure]
        cmpf p1, #1.4
        jges @room
        mulf p0, #0.6
@room:  random_part p1, r4
        cmpf p1, p0
        jgts @no
        ; Toward the corner that is farther from the keeper: nearer to it the better they play.
        opponents p5
        random_part p1, r4
        mulf p1, #1.1
        addf p1, #2.95
        level_number p2, level_aims, p2
        mulf p2, #0.9
        subf p1, p2
        ldp  p0, [p5 + P_Z]
        cmpf p0, #0
        jlts @corner
        negf p1
@corner:
        movp p0, p1
        random_part p1, r6
        mulf p1, p1
        mulf p1, #1.9
        addf p1, #0.2
        ldw  r8, [p7 + P_SHOOT]
        ext  p2, r8
        itof p2, p2
        mulf p2, #0.075
        addf p2, #20.5
        call plan_shot
        ldw  r0, [RANDOM]
        cmp  r0, #$4000
        jgtu @straight
        call bend_shot
@straight:
        ldw  r0, [p7 + P_SHOOT]
        ext  p1, r0
        itof p1, p1
        error_of p0, p1, 0.16
        level_number p1, level_aims, p1
        mulf p0, p1
        call spoil_kick
        mov  r6, #NOBODY
        mov  r0, #ACT_SHOOT
        call begin_kick
        call count_shot
        cmp  r0, r0
        ret
@no:    mov  r0, #1
        test r0, r0
        ret

; Cross from near the corner. Out: Z is set if so.
maybe_cross:
        ldp  p0, [ball_x]
        ldp  p1, [p6 + T_WAY]
        mulf p0, p1
        cmpf p0, #33
        jlts @no
        ldp  p1, [ball_z]
        absf p1
        cmpf p1, #13
        jlts @no
        mov  r2, #$5000
        cmpf p0, #43
        jlts @chance
        mov  r2, #$9000
@chance:
        ldw  r0, [RANDOM]
        cmp  r0, r2
        jgtu @no
        call plan_cross
        cmp  r0, r0
        ret
@no:    mov  r0, #1
        test r0, r0
        ret

; Get it far away from the own goal.
clear_ball:
        ldp  p0, [p6 + T_WAY]
        mulf p0, #38
        ldp  p1, [ball_x]
        addf p0, p1
        ldp  p1, [ball_z]
        mulf p1, #1.4
        random_side p2, r4
        mulf p2, #8
        addf p1, p2
        limit p1, -30.0, 30.0
        movf p2, #0.3
        movf p3, #0.2
        call plan_lob
        spoil_by P_PASS, 0.15
        mov  r6, #NOBODY
        mov  r0, #ACT_LOB
        jmp  begin_kick

; ---- Whom to pass to

PASS_GROUND  = 0
PASS_HIGH    = 1
PASS_THROUGH = 2

        .var best_kind, 2
        .var best_x, 4                ; where the pass goes
        .var best_z, 4
        .var lane_x, 4                ; the way of a pass, one meter long, and how long it is
        .var lane_z, 4
        .var lane_far, 4
        .var lane_free, 4             ; how far the nearest opponent is from it
        .var lane_space, 4            ; and from its end
        .var pass_kind, 2

; How free is the way from the ball to a point? In: p7 = who has the ball, p0 and p1 = the point.
; Out: the `lane_` numbers. Changes p0 to p3.
find_lane:
        pushp p4
        pushp p5
        pushp p6
        movp p4, p0
        movp p5, p1
        ldp  p2, [ball_x]
        subf p0, p2
        ldp  p2, [ball_z]
        subf p1, p2
        length p2, p0, p1, p3
        cmpf p2, #0.5
        jges @far
        movf p2, #0.5
@far:   stp  [lane_far], p2
        divf p0, p2
        divf p1, p2
        stp  [lane_x], p0
        stp  [lane_z], p1
        movf p0, #400.0
        stp  [lane_space], p0
        movf p0, #20.0
        stp  [lane_free], p0
        opponents p6
        mov  r7, #SIDE
@next:  push r7
        ldw  r0, [p6 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        ; Near the end?
        ldp  p0, [p6 + P_X]
        ldp  p1, [p6 + P_Z]
        movp p2, p0
        subf p2, p4
        mulf p2, p2
        movp p3, p1
        subf p3, p5
        mulf p3, p3
        addf p2, p3
        ldp  p3, [lane_space]
        cmpf p2, p3
        jges @lane
        stp  [lane_space], p2
@lane:  ldp  p2, [ball_x]
        subf p0, p2
        ldp  p2, [ball_z]
        subf p1, p2
        ldp  p2, [lane_x]
        mulf p2, p0
        ldp  p3, [lane_z]
        mulf p3, p1
        addf p2, p3                   ; how far along
        cmpf p2, #0.4
        jlts @skip
        ldp  p3, [lane_far]
        addf p3, #0.6
        cmpf p2, p3
        jgts @skip
        ldp  p3, [lane_z]
        mulf p0, p3
        ldp  p3, [lane_x]
        mulf p1, p3
        subf p0, p1
        absf p0                       ; how far to the side
        mulf p2, #0.24                ; the longer it takes, the farther they get
        subf p0, p2
        subf p0, #0.4
        ldp  p3, [lane_free]
        cmpf p0, p3
        jges @skip
        stp  [lane_free], p0
@skip:  pop  r7
        addp p6, #PERSON_SIZE
        sub  r7, #1
        jne  @next
        ldp  p0, [lane_space]
        sqrt p0, p0
        stp  [lane_space], p0
        popp p6
        popp p5
        popp p4
        ret

; Rate a pass to every teammate. In: p7 = who has the ball, p6 = the team.
; Out: best_one, best_kind, best_x, best_z, and best_cost, which is how good it is: about 0 to 4.
; Changes p0 to p5.
find_pass:
        movf p0, #-50.0
        stp  [best_cost], p0
        mov  r0, #NOBODY
        stw  [best_one], r0
        ldw  r0, [p7 + P_TEAM]
        mov  r1, #SIDE * PERSON_SIZE
        mul  p5, r0, r1
        addp p5, #people
        mov  r9, #SIDE
@next:  cmpp p5, p7
        jeq  @skip
        ldw  r0, [p5 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        ldw  r0, [p5 + P_ACTION]
        cmp  r0, #ACT_RUN
        jne  @skip
        ; Not to somebody who is offside.
        ldp  p0, [p5 + P_X]
        ldp  p1, [p6 + T_WAY]
        mulf p0, p1
        ldp  p1, [p6 + T_LINE]
        cmpf p0, p1
        jgts @skip
        call lead_teammate
        mov  r8, #PASS_GROUND
        ; Somebody who runs along the last line gets it behind that.
        ldw  r4, [p5 + P_RUN]
        test r4, r4
        jeq  @point
        ldp  p2, [p6 + T_LINE]
        cmpf p2, #38
        jgts @point
        ldp  p2, [p6 + T_WAY]
        mulf p2, #9
        addf p0, p2
        mov  r8, #PASS_THROUGH
@point: stp  [pass_x], p0
        stp  [pass_z], p1
        call find_lane
        ldp  p0, [lane_far]
        cmpf p0, #5
        jlts @skip
        cmpf p0, #42
        jgts @skip
        ; A way that is not free may still be free above.
        ldp  p1, [lane_free]
        cmpf p1, #0.3
        jges @open
        cmpf p0, #17
        jlts @skip
        ldp  p1, [lane_space]
        cmpf p1, #3
        jlts @skip
        mov  r8, #PASS_HIGH
@open:  ; What it is worth: how far ahead it gets,
        ldp  p2, [pass_x]
        ldp  p1, [ball_x]
        subf p2, p1
        ldp  p1, [p6 + T_WAY]
        mulf p2, p1
        mulf p2, #0.13
        limit p2, -2.0, 3.2
        ; how free the way is and how much room there is at its end,
        ldp  p1, [lane_free]
        limit p1, 0.0, 3.0
        mulf p1, #0.5
        addf p2, p1
        ldp  p1, [lane_space]
        cmpf p1, #2.8
        jges @alone
        subf p2, #1.2                 ; somebody marks them closely
@alone: limit p1, 0.0, 7.0
        mulf p1, #0.18
        addf p2, p1
        ; less for a long one,
        subf p0, #16
        cmpf p0, #0
        jles @short
        mulf p0, #0.07
        subf p2, p0
@short: cmp  r8, #PASS_HIGH
        jne  @not_high
        subf p2, #0.8
@not_high:
        cmp  r8, #PASS_THROUGH
        jne  @not_through
        addf p2, #1.0
@not_through:
        ldw  r0, [p5 + P_SLOT]
        test r0, r0
        jne  @field
        subf p2, #1.3                 ; the keeper only if it has to be
@field: ; and never twice the same.
        random_part p1, r6
        mulf p1, #0.8
        addf p2, p1
        ldp  p1, [best_cost]
        cmpf p2, p1
        jles @skip
        stp  [best_cost], p2
        stw  [best_kind], r8
        ldp  p0, [pass_x]
        stp  [best_x], p0
        ldp  p0, [pass_z]
        stp  [best_z], p0
        movp p0, p5
        subp p0, #people
        shrp p0, #7
        stw  [best_one], r0
@skip:  addp p5, #PERSON_SIZE
        sub  r9, #1
        jne  @next
        ret
        .var pass_x, 4
        .var pass_z, 4

; Play the pass that find_pass found.
pass_to_best:
        ldp  p0, [best_x]
        ldp  p1, [best_z]
        ldw  r8, [best_kind]
        cmp  r8, #PASS_HIGH
        jeq  @high
        movf p2, #10.5
        cmp  r8, #PASS_THROUGH
        jne  @ground
        movf p2, #4.5
@ground:
        call plan_ground
        spoil_by P_PASS, 0.1
        ldw  r6, [best_one]
        mov  r0, #ACT_PASS
        jmp  begin_kick
@high:  movf p2, #0.4
        movf p3, #0.15
        call plan_lob
        spoil_by P_PASS, 0.12
        ldw  r6, [best_one]
        mov  r0, #ACT_LOB
        jmp  begin_kick
