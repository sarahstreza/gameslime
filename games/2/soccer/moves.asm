; How people get about: running to where they want to be, what happens during a kick, a tackle or a fall,
; keeping apart, and taking the ball.

TURNING = $0900                       ; how far they turn in a frame

; One frame of p7: speed, place and angle. Changes everything but p7.
move_person:
        ldw  r0, [p7 + P_WAIT]
        test r0, r0
        jeq  @ready
        sub  r0, #1
        stw  [p7 + P_WAIT], r0
@ready: ldw  r0, [p7 + P_ACTION]
        test r0, r0
        jeq  @run
        cmp  r0, #ACT_READY
        jeq  @run
        cmp  r0, #ACT_WINGS
        jeq  @run
        call move_action
        jmp  @go

@run:   ; Toward the place where they want to be, slower when it is near.
        ldp  p4, [p7 + P_WANT_X]
        ldp  p0, [p7 + P_X]
        subf p4, p0
        ldp  p5, [p7 + P_WANT_Z]
        ldp  p0, [p7 + P_Z]
        subf p5, p0
        length p6, p4, p5, p0
        ldp  p1, [p7 + P_WANT]
        cmpf p6, #0.25
        jgts @away
        movf p4, #0
        movf p5, #0
        jmp  @steer
@away:  movp p0, p6
        mulf p0, #3.4
        cmpf p0, p1
        jges @fast
        movp p1, p0
@fast:  divf p1, p6
        mulf p4, p1
        mulf p5, p1
@steer: ; p4 and p5 = the speed that they want. They get there only so fast, the more slowly the faster they are.
        ldp  p0, [p7 + P_SPEED_X]
        ldp  p1, [p7 + P_SPEED_Z]
        length p2, p0, p1, p3
        negf p2
        mulf p2, #1.1
        addf p2, #19
        mulf p2, #STEP                ; the most in this frame
        subf p4, p0
        subf p5, p1
        length p6, p4, p5, p3
        cmpf p6, p2
        jles @all
        divf p2, p6
        mulf p4, p2
        mulf p5, p2
@all:   addf p0, p4
        addf p1, p5
        stp  [p7 + P_SPEED_X], p0
        stp  [p7 + P_SPEED_Z], p1
        ; They look where they run, or at the ball when they are slow or on guard.
        length p2, p0, p1, p3
        ldw  r8, [p7 + P_FLAGS]
        test r8, #FLAG_WATCH
        jeq  @free
        cmpf p2, #4.2
        jlts @watch
@free:  cmpf p2, #1.1
        jlts @watch
        way_angle r9, p0, p1
        jmp  @turn
@watch: ldw  r0, [ball_owner]
        movp p1, p7
        subp p1, #people
        shrp p1, #7
        cmp  r0, r2
        jeq  @go                      ; whoever has the ball keeps their way
        ldp  p0, [ball_x]
        ldp  p1, [p7 + P_X]
        subf p0, p1
        ldp  p1, [ball_z]
        ldp  p2, [p7 + P_Z]
        subf p1, p2
        way_angle r9, p0, p1
@turn:  call turn_to
@go:
        .macro go_on place, speed
        ldp  p0, [p7 + \speed]
        mulf p0, #STEP
        ldp  p1, [p7 + \place]
        addf p1, p0
        .endm
        go_on P_X, P_SPEED_X
        limit p1, -56.8, 56.8
        stp  [p7 + P_X], p1
        go_on P_Z, P_SPEED_Z
        limit p1, -38.3, 38.3
        stp  [p7 + P_Z], p1
        ldw  r0, [p7 + P_TIME]
        add  r0, #1
        jeq  @long
        stw  [p7 + P_TIME], r0
@long:  jmp  move_body

; Turn p7 toward the angle in r9. Changes r0 and r1.
turn_to:
        ldw  r0, [p7 + P_ANGLE]
        mov  r1, r9
        sub  r1, r0
        limit_word r1, -TURNING, TURNING
        add  r0, r1
        stw  [p7 + P_ANGLE], r0
        ret

; ---- During an action

move_action:
        ldw  r8, [p7 + P_ACTION]
        record p6, r8, 3, actions
        ; They slow down.
        ldw  r0, [p6 + ACTION_KEEP]
        ext  p0, r0
        itof p0, p0
        mulf p0, #1.0 / 256.0
        ldp  p1, [p7 + P_SPEED_X]
        mulf p1, p0
        stp  [p7 + P_SPEED_X], p1
        ldp  p1, [p7 + P_SPEED_Z]
        mulf p1, p0
        stp  [p7 + P_SPEED_Z], p1
        ; Does the ball leave now?
        ldw  r0, [p7 + P_KICK]
        cmp  r0, #1
        jne  @over
        ldw  r9, [p7 + P_AIM]
        call turn_to
        ldw  r0, [p7 + P_MOVE]
        record p5, r0, 3, moves
        ldw  r1, [p5 + 6]             ; the frame for that
        ldw  r0, [p7 + P_TIME]
        cmp  r8, #ACT_HEAD
        jeq  @head
        cmp  r0, r1
        jltu @over
        ; Only if the ball is still there.
        ldw  r0, [ball_owner]
        cmp  r0, #NOBODY
        jeq  @near
        movp p1, p7
        subp p1, #people
        shrp p1, #7
        cmp  r0, r2
        jeq  @kick
@miss:  mov  r0, #0
        stw  [p7 + P_KICK], r0
        jmp  @over
@near:  call ball_distance
        cmpf p0, #1.6
        jgts @miss
@kick:  call release_kick
        jmp  @over
@head:  ; A header hits the ball whenever it comes by.
        cmp  r0, #6
        jltu @over
        cmp  r0, #17
        jgtu @miss
        ldw  r0, [ball_owner]
        cmp  r0, #NOBODY
        jne  @miss
        ldp  p0, [ball_y]
        cmpf p0, #1.1
        jlts @over
        cmpf p0, #2.75
        jgts @over
        call ball_distance
        cmpf p0, #1.0
        jgts @over
        call release_kick
@over:  ; Is it over?
        ldw  r8, [p7 + P_ACTION]
        record p6, r8, 3, actions
        ldw  r1, [p6 + ACTION_TIME]
        test r1, r1
        jeq  @done                    ; it goes on until something else begins
        ldw  r0, [p7 + P_TIME]
        cmp  r0, r1
        jltu @done
        mov  r0, #ACT_RUN
        stw  [p7 + P_ACTION], r0
        stw  [p7 + P_TIME], r0
        stw  [p7 + P_KICK], r0
        ; Who holds the ball goes on holding it.
        ldw  r0, [ball_held]
        test r0, r0
        jeq  @done
        ldw  r0, [ball_owner]
        movp p1, p7
        subp p1, #people
        shrp p1, #7
        cmp  r0, r2
        jne  @done
        mov  r0, #ACT_HOLD
        mov  r1, #0
        jmp  act
@done:  ret

; How far the ball is from p7, along the grass. Out: p0. Changes p1 to p3.
ball_distance:
        ldp  p1, [ball_x]
        ldp  p2, [p7 + P_X]
        subf p1, p2
        ldp  p2, [ball_z]
        ldp  p3, [p7 + P_Z]
        subf p2, p3
        length p0, p1, p2, p3
        ret

; ---- Keeping apart

APART = 0.62                          ; how near two people can get

; Push people apart who stand in each other. Changes everything but p7.
part_people:
        pushp p7
        movp p7, #people
@first: ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @next
        ldp  p4, [p7 + P_X]
        ldp  p5, [p7 + P_Z]
        movp p6, p7
        addp p6, #PERSON_SIZE
@second:
        ldp  p0, [p6 + P_X]
        subf p0, p4
        movp p2, p0
        absf p2
        cmpf p2, #APART
        jges @far
        ldp  p1, [p6 + P_Z]
        subf p1, p5
        movp p2, p1
        absf p2
        cmpf p2, #APART
        jges @far
        ldw  r7, [p6 + P_CARDS]
        cmp  r7, #2
        jeq  @far
        length p2, p0, p1, p3
        cmpf p2, #APART
        jges @far
        cmpf p2, #0.02
        jges @push
        movf p0, #0.02                ; in the very same place
        movf p2, #0.02
@push:  ; Each goes half of the way back, but nobody who lies there moves for others.
        movf p3, #APART
        subf p3, p2
        divf p3, p2
        mulf p3, #0.5
        mulf p0, p3
        mulf p1, p3
        ldp  p2, [p6 + P_X]
        addf p2, p0
        stp  [p6 + P_X], p2
        ldp  p2, [p6 + P_Z]
        addf p2, p1
        stp  [p6 + P_Z], p2
        subf p4, p0
        subf p5, p1
@far:   addp p6, #PERSON_SIZE
        cmpp p6, #people + PEOPLE * PERSON_SIZE
        jltu @second
        stp  [p7 + P_X], p4
        stp  [p7 + P_Z], p5
@next:  addp p7, #PERSON_SIZE
        cmpp p7, #people + (PEOPLE - 1) * PERSON_SIZE
        jne  @first
        popp p7
        ret

; ---- Taking the ball

TAKE_NEAR   = 0.85                    ; how near a loose ball has to come,
TAKE_HIGH   = 1.55                    ; and how low
KNOCK_AHEAD = 0.95                    ; how far from its owner's feet others can just run off with it

; See who takes the ball in this frame. Changes everything but p7.
take_ball:
        ldw  r0, [ball_held]
        test r0, r0
        jne  @done
        ldp  p0, [ball_y]
        cmpf p0, #TAKE_HIGH
        jgts @done
        pushp p7
        ; The nearest of all who can.
        mov  r8, #NOBODY
        movf p5, #TAKE_NEAR
        movp p7, #people
        ldw  r9, [ball_owner]
        cmp  r9, #NOBODY
        jeq  @next
        ; It is somebody's: only when it rolls well ahead of them.
        person_at p6, r9
        pushp p7
        movp p7, p6
        call ball_distance
        popp p7
        cmpf p0, #KNOCK_AHEAD
        jlts @none
        movf p5, #0.6
@next:  ldw  r0, [p7 + P_WAIT]
        test r0, r0
        jne  @skip
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_RUN
        jeq  @able
        cmp  r0, #ACT_READY
        jne  @skip
@able:  ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        cmp  r9, #NOBODY
        jeq  @loose
        ldw  r0, [p7 + P_TEAM]
        ldw  r1, [p6 + P_TEAM]
        cmp  r0, r1
        jeq  @skip
@loose: call ball_distance
        cmpf p0, p5
        jges @skip
        movp p5, p0
        movp p0, p7
        subp p0, #people
        shrp p0, #7
        mov  r8, r0
@skip:  addp p7, #PERSON_SIZE
        cmpp p7, #people + PLAYERS * PERSON_SIZE
        jne  @next
        cmp  r8, #NOBODY
        jeq  @none
        person_at p7, r8
        call first_touch
@none:  popp p7
@done:  ret

; p7 gets to the ball. Whoever is good at it has it at their feet. For others a fast one jumps away.
first_touch:
        call is_offside
        jeq  @fine
        jmp  call_offside
@fine:  ldp  p0, [ball_speed_x]
        ldp  p1, [p7 + P_SPEED_X]
        subf p0, p1
        ldp  p1, [ball_speed_z]
        ldp  p2, [p7 + P_SPEED_Z]
        subf p1, p2
        length p6, p0, p1, p2         ; how fast it comes
        call touch_ball
        mov  r0, #0
        stw  [shot_counts], r0
        ; Was it for them? Then the pass arrived.
        ldw  r0, [ball_last]
        ldw  r1, [ball_to]
        cmp  r0, r1
        jeq  @arrived
        cmpf p6, #25                  ; nobody can stop such a ball
        jgts @bounce
        jmp  @control
@arrived:
        ldw  r1, [p7 + P_TEAM]
        record p5, r1, 7, teams
        ldw  r1, [p5 + T_ARRIVED]
        add  r1, #1
        stw  [p5 + T_ARRIVED], r1
@control:
        ; 14 meters per second are easy for everybody, and up to 10 more for the best.
        ldw  r1, [p7 + P_DRIBBLE]
        ext  p0, r1
        itof p0, p0
        mulf p0, #0.12
        addf p0, #14
        cmpf p6, p0
        jgts @heavy
        ldw  r0, [ball_last]
        ; In the box, a keeper takes it with the hands.
        ldw  r1, [p7 + P_SLOT]
        test r1, r1
        jne  give_ball
        jmp  keeper_gets
@heavy: ; It jumps off their foot, a little ahead.
        ldp  p0, [p7 + P_SPEED_X]
        ldp  p1, [ball_speed_x]
        mulf p1, #0.24
        addf p0, p1
        stp  [ball_speed_x], p0
        ldp  p0, [p7 + P_SPEED_Z]
        ldp  p1, [ball_speed_z]
        mulf p1, #0.24
        addf p0, p1
        stp  [ball_speed_z], p0
        movf p0, #1.2
        stp  [ball_speed_y], p0
        mov  r0, #8
        jmp  @let_go
@bounce:
        ; Off the legs, somewhere.
        ldp  p0, [ball_speed_x]
        mulf p0, #-0.25
        random_side p1, r4
        mulf p1, #4
        addf p0, p1
        stp  [ball_speed_x], p0
        random_side p1, r4
        mulf p1, #7
        ldp  p0, [ball_speed_z]
        mulf p0, #0.3
        addf p0, p1
        stp  [ball_speed_z], p0
        random_part p0, r2
        mulf p0, #5
        stp  [ball_speed_y], p0
        mov  r0, #14
@let_go:
        stw  [p7 + P_WAIT], r0
        mov  r0, #NOBODY
        stw  [ball_owner], r0
        stw  [ball_to], r0
        movf p0, #0
        stp  [ball_curl], p0
        effect sound_touch
        jmp  find_path

; From now on the ball belongs to p7. Changes p0 and p1.
give_ball:
        movp p0, p7
        subp p0, #people
        shrp p0, #7
        stw  [ball_owner], r0
        stw  [ball_player], r0
        mov  r0, #NOBODY
        stw  [ball_to], r0
        mov  r0, #0
        stw  [ball_held], r0
        ldw  r0, [RANDOM]
        and  r0, #7
        add  r0, #5
        stw  [p7 + P_THINK], r0
        jmp  touch_ball

; ---- Tackles

; What a tackle does in this frame. In: p7 = who tackles. Changes everything but p7.
tackle: ldw  r0, [p7 + P_ACTION]
        ldw  r1, [p7 + P_TIME]
        ldw  r2, [p7 + P_KICK]
        test r2, r2
        jne  @done                    ; it has met something already
        cmp  r0, #ACT_SLIDE
        jeq  @slide
        cmp  r0, #ACT_TACKLE
        jne  @done
        cmp  r1, #4
        jltu @done
        cmp  r1, #14
        jgtu @done
        movf p5, #0.75                ; how far ahead the foot is
        movf p6, #0.72                ; and how far it reaches there
        jmp  @reach
@slide: cmp  r1, #6
        jltu @done
        cmp  r1, #34
        jgtu @done
        movf p5, #0.95
        movf p6, #0.8
@reach: ldw  r0, [ball_held]
        test r0, r0
        jne  @done
        ldw  r7, [p7 + P_ANGLE]
        sin  p4, r7
        mulf p4, p5
        ldp  p0, [p7 + P_X]
        addf p4, p0
        cos  p2, r7
        mulf p5, p2
        ldp  p0, [p7 + P_Z]
        addf p5, p0                   ; p4 and p5 = the foot
        ; The ball?
        ldp  p0, [ball_y]
        cmpf p0, #0.7
        jgts @man
        ldp  p0, [ball_x]
        subf p0, p4
        ldp  p1, [ball_z]
        subf p1, p5
        length p2, p0, p1, p3
        cmpf p2, p6
        jgts @man
        jmp  win_ball
@man:   ; Or a leg? Only that of whoever has the ball, or just had it.
        ldw  r0, [ball_owner]
        cmp  r0, #NOBODY
        jne  @owner
        ldw  r0, [ball_last]
        ldw  r1, [touch_time]
        cmp  r1, #20
        jgtu @done
        cmp  r0, #NOBODY
        jeq  @done
@owner: person_at p6, r0
        ldw  r0, [p6 + P_TEAM]
        ldw  r1, [p7 + P_TEAM]
        cmp  r0, r1
        jeq  @done
        ldp  p0, [p6 + P_X]
        subf p0, p4
        ldp  p1, [p6 + P_Z]
        subf p1, p5
        length p2, p0, p1, p3
        cmpf p2, #0.5
        jgts @done
        jmp  trip
@done:  ret

; The foot of p7 meets the ball. Who wins it?
win_ball:
        mov  r0, #2
        stw  [p7 + P_KICK], r0
        ldw  r0, [ball_owner]
        cmp  r0, #NOBODY
        jeq  @clean
        person_at p6, r0
        ldw  r0, [p6 + P_TEAM]
        ldw  r1, [p7 + P_TEAM]
        cmp  r0, r1
        jeq  @done
        ; 60 in 100, more for a better defender and less against a better dribbler or a strong one.
        ldw  r0, [p7 + P_DEFEND]
        ldw  r1, [p6 + P_DRIBBLE]
        sub  r0, r1
        ldw  r1, [p7 + P_STRENGTH]
        add  r0, r1
        ldw  r1, [p6 + P_STRENGTH]
        sub  r0, r1
        sar  r0, #1
        add  r0, #62
        ; It is harder from behind.
        ldw  r1, [p6 + P_ANGLE]
        ldw  r2, [p7 + P_ANGLE]
        sub  r1, r2
        jges @side
        neg  r1
@side:  cmp  r1, #$2000
        jgtu @chance
        sub  r0, #22
@chance:
        mov  r8, r0
        ldw  r0, [RANDOM]
        ext  p1, r0
        mov  r4, #100
        mod  r0, p1, r4
        cmp  r0, r8
        jges @lost
        ; Whoever had it stumbles.
        pushp p7
        movp p7, p6
        mov  r0, #ACT_STUMBLE
        mov  r1, #0
        call act
        mov  r0, #34
        stw  [p7 + P_WAIT], r0
        popp p7
@clean: call touch_ball
        effect sound_tackle
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_SLIDE
        jeq  @away
        ; A standing tackle keeps the ball, now and then.
        ldw  r0, [RANDOM]
        cmp  r0, #$B000
        jgtu @away
        jmp  give_ball
@away:  ldw  r7, [p7 + P_ANGLE]
        ldw  r0, [RANDOM]
        sar  r0, #3
        add  r7, r0
        movf p2, #8
        sin  p0, r7
        mulf p0, p2
        stp  [ball_speed_x], p0
        cos  p0, r7
        mulf p0, p2
        stp  [ball_speed_z], p0
        movf p0, #1.5
        stp  [ball_speed_y], p0
        mov  r0, #NOBODY
        stw  [ball_owner], r0
        stw  [ball_to], r0
        mov  r0, #16
        stw  [p7 + P_WAIT], r0
        jmp  find_path
@lost:  mov  r0, #30
        stw  [p7 + P_WAIT], r0
@done:  ret

; p7 hits the leg of p6. Is it a foul?
trip:   mov  r0, #2
        stw  [p7 + P_KICK], r0
        ldw  r0, [ball_hold_up]
        test r0, r0
        jne  @done
        ; From behind, or sliding, it nearly always is one. Else in two of five cases.
        mov  r8, #$6600
        ldw  r1, [p6 + P_ANGLE]
        ldw  r2, [p7 + P_ANGLE]
        sub  r1, r2
        jges @side
        neg  r1
@side:  cmp  r1, #$2000
        jgtu @front
        add  r8, #$4000
@front: ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_SLIDE
        jne  @chance
        add  r8, #$3000
@chance:
        ldw  r0, [RANDOM]
        cmp  r0, r8
        jgtu @stumble
        pushp p7
        movp p7, p6
        mov  r0, #ACT_FALL
        mov  r1, #0
        call act
        mov  r0, #90
        stw  [p7 + P_WAIT], r0
        popp p7
        effect sound_tackle
        jmp  call_foul
@stumble:
        pushp p7
        movp p7, p6
        mov  r0, #ACT_STUMBLE
        mov  r1, #0
        call act
        popp p7
@done:  ret
        .var ball_hold_up, 2          ; 1 while nothing that happens counts, since play has stopped
