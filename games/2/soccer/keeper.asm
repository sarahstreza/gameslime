; The keepers: where they stand, when they dive, whether they get the ball, and what they do with it.

DIVE_REACH = 1.0                      ; how far a dive gets without a jump to the side

        .var threat, 2                ; 1 while a shot flies at the goal of the keeper who thinks

; What a keeper does. In: p7 = the keeper, p6 = the team. Changes everything but p6 and p7.
think_keeper:
        call find_number
        ldw  r1, [ball_owner]
        cmp  r0, r1
        jne  @without
        ldw  r1, [ball_held]
        test r1, r1
        jne  keeper_holds
        ; At the feet. Neither the crouch nor the stance with the ball in the hands ends by itself, and in them
        ; nobody plays on: the whole match would wait for this keeper.
        call calm_down
        cmp  r0, #ACT_HOLD
        jne  @stands
        mov  r0, #ACT_RUN
        stw  [p7 + P_ACTION], r0
@stands:
        call has_pad
        jeq  @done                    ; the pad plays them like anybody else
        jmp  think_on_ball
@without:
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_RUN
        jeq  @think
        cmp  r0, #ACT_READY
        jeq  @think
        jmp  keeper_reach
@think: mov  r0, #0
        stw  [threat], r0
        ldw  r1, [ball_owner]
        cmp  r1, #NOBODY
        jne  @place
        call watch_shot
        ldw  r0, [threat]
        test r0, r0
        jne  @done
        ; Sent out by the pad?
        ldw  r0, [p6 + T_RUSH]
        test r0, r0
        jne  chase_ball
        ; A loose ball in the box is for the keeper who gets there first.
        call find_number
        ldw  r1, [p6 + T_FIRST]
        cmp  r0, r1
        jne  @place
        call calm_down
        jmp  chase_ball
@place: ldw  r0, [p6 + T_RUSH]
        test r0, r0
        jeq  keeper_place
        call calm_down
        jmp  press_ball
@done:  ret

; Out: r0 = the number of p7. Changes r1.
find_number:
        movp p0, p7
        subp p0, #people
        shrp p0, #7
        ret

; From the crouch back to running. Out: r0 = the action.
calm_down:
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_READY
        jne  @done
        mov  r0, #ACT_RUN
        stw  [p7 + P_ACTION], r0
@done:  ret

; Between the ball and the middle of the goal, farther out when the ball is far away.
keeper_place:
        ldp  p4, [p6 + T_WAY]
        mulf p4, #-LONG_HALF          ; the goal
        ldp  p0, [ball_x]
        subf p0, p4
        ldp  p1, [ball_z]
        length p2, p0, p1, p3
        cmpf p2, #1
        jges @far
        movf p2, #1
@far:   ; A tenth of the way out, from 1 to 9 meters. In front of a near ball a bit more, to make the goal small.
        movp p5, p2
        mulf p5, #0.13
        limit p5, 1.1, 9.0
        cmpf p2, #20
        jgts @out
        cmpf p2, #6
        jlts @out
        movf p3, #26
        subf p3, p2
        mulf p3, #0.12
        addf p5, p3
@out:   divf p5, p2
        mulf p0, p5
        mulf p1, p5
        addf p0, p4
        stp  [p7 + P_WANT_X], p0
        limit p1, -4.4, 4.4
        stp  [p7 + P_WANT_Z], p1
        movf p0, #4.6
        cmpf p2, #30
        jlts @near
        movf p0, #3
        stp  [p7 + P_WANT], p0
        jmp  calm_down
@near:  stp  [p7 + P_WANT], p0
        ldw  r0, [p7 + P_FLAGS]
        or   r0, #FLAG_WATCH
        stw  [p7 + P_FLAGS], r0
        ; Crouching, once there.
        ldp  p0, [p7 + P_WANT_X]
        ldp  p1, [p7 + P_X]
        subf p0, p1
        ldp  p1, [p7 + P_WANT_Z]
        ldp  p2, [p7 + P_Z]
        subf p1, p2
        square p2, p0, p1, p3
        cmpf p2, #1.4
        jgts calm_down
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_READY
        jeq  @done
        mov  r0, #ACT_READY
        mov  r1, #0
        jmp  act
@done:  ret

; Where the ball will cross a line across the pitch, by its worked-out path, which knows of the air, the bend
; and the bounces. In: p5 = the x of the line. Out: Z is set if it will, and then `cross_time`, `cross_y` and
; `cross_z`. Changes p0 to p4.
        .var cross_time, 4
        .var cross_y, 4
        .var cross_z, 4
find_crossing:
        movp p4, #path
        mov  r4, #0
        ldp  p0, [p4]
        subf p0, p5                   ; p0 = how far it is before the line at one point,
@next:  ldp  p1, [p4 + PATH_SIZE]
        subf p1, p5                   ; and p1 at the next one
        movp p3, p0
        mulf p3, p1
        cmpf p3, #0
        jgts @same_side
        movp p3, p0
        subf p3, p1
        cmpf p3, #0
        jeq  @same_side
        divf p0, p3                   ; the share of the way between them
        ext  p1, r4
        itof p1, p1
        addf p1, p0
        mulf p1, #PATH_STEP
        stp  [cross_time], p1
        .macro between axis, to
        ldp  p1, [p4 + PATH_SIZE + \axis]
        ldp  p3, [p4 + \axis]
        subf p1, p3
        mulf p1, p0
        addf p1, p3
        stp  [\to], p1
        .endm
        between 4, cross_y
        between 8, cross_z
        cmp  r0, r0
        ret
@same_side:
        movp p0, p1
        addp p4, #PATH_SIZE
        add  r4, #1
        cmp  r4, #PATH_POINTS - 1
        jne  @next
        cmp  r4, #0
        ret

; Does the free ball fly at the goal? Then move or dive in time. Sets `threat`.
watch_shot:
        ldp  p0, [p6 + T_WAY]
        ldp  p1, [ball_speed_x]
        mulf p1, p0
        cmpf p1, #-5
        jgts @done
        mulf p0, #-LONG_HALF
        movp p5, p0
        call find_crossing
        jne  @done
        ldp  p1, [cross_z]
        stp  [line_z], p1
        absf p1
        cmpf p1, #GOAL_HALF + 0.9
        jgts @done
        ldp  p1, [cross_y]
        cmpf p1, #GOAL_TALL + 0.5
        jgts @done
        ldp  p0, [cross_time]
        stp  [line_time], p0
        ; It takes a moment to see where it goes: from 8 frames to 18.
        ldw  r0, [p7 + P_STRENGTH]
        shr  r0, #3
        mov  r1, #21
        sub  r1, r0
        ldw  r0, [ball_free]
        cmp  r0, r1
        jltu @wait
        ; When does it pass the keeper, and where?
        ldp  p5, [p7 + P_X]
        call find_crossing
        jne  @past
        ; Over their head? Then back to the line, where it comes down.
        ldp  p0, [cross_y]
        cmpf p0, #2.45
        jgts @back
        ldp  p0, [line_time]
        cmpf p0, #1.5
        jgts @done                    ; there is time to go and get it
        mov  r0, #1
        stw  [threat], r0
        ldp  p5, [cross_time]         ; p5 = the time until then
        cmpf p5, #0.02
        jgts @before
        movf p5, #0.02
@before:
        ldp  p4, [cross_z]
        ldp  p1, [p7 + P_Z]
        subf p4, p1                   ; p4 = how far to the side
        ldp  p2, [cross_y]            ; p2 = how high
        cmpf p2, #0
        jges @high
        movf p2, #0
@high:  movp p3, p4
        absf p3
        cmpf p3, #0.6
        jgts @side
        ; Straight at the keeper.
        cmpf p5, #0.24
        jgts @shuffle
        mov  r0, #ACT_CATCH
        cmpf p2, #1.75
        jlts @go
        mov  r0, #ACT_LEAP
@go:    mov  r1, #0
        jmp  begin_save
@side:  ; A dive takes a fifth of a second, and the more the farther it is.
        movp p0, p3
        subf p0, #DIVE_REACH
        mulf p0, #0.16
        addf p0, #0.24
        cmpf p5, p0
        jgts @shuffle
        ; How fast it has to be.
        movp p0, p3
        subf p0, #DIVE_REACH - 0.1
        divf p0, p5
        ldw  r2, [p7 + P_STRENGTH]
        ext  p1, r2
        itof p1, p1
        mulf p1, #0.03
        addf p1, #1.8                 ; the most that this keeper can do
        cmpf p0, p1
        jles @fast
        movp p0, p1
@fast:  cmpf p0, #1.4
        jges @slow
        movf p0, #1.4
@slow:  cmpf p4, #0
        jges @way
        negf p0
@way:   stp  [p7 + P_SPEED_Z], p0
        movf p1, #0
        stp  [p7 + P_SPEED_X], p1
        ; Which side is that for the keeper, who looks along the way of the team?
        ldp  p1, [p6 + T_WAY]
        mulf p0, p1
        mov  r3, #0
        cmpf p0, #0
        jlts @right                   ; looking along x, the right side is toward the viewer
        mov  r3, #1
@right: mov  r0, #ACT_DIVE
        cmpf p2, #0.75
        jges @up
        mov  r0, #ACT_LOW
@up:    mov  r1, r3
        jmp  begin_save
@shuffle:
        call calm_down
        ldp  p0, [p7 + P_X]
        stp  [p7 + P_WANT_X], p0
        ldp  p0, [p7 + P_Z]
        addf p0, p4
        stp  [p7 + P_WANT_Z], p0
        movf p0, #4.4
        stp  [p7 + P_WANT], p0
        ret
@past:  ; It is behind the keeper already.
        call calm_down
        jmp  @hurry
@back:  ; With the back to the goal, at least half a meter in front of the line.
        call calm_down
        ldw  r0, [p7 + P_FLAGS]
        or   r0, #FLAG_WATCH
        stw  [p7 + P_FLAGS], r0
@hurry: mov  r0, #1
        stw  [threat], r0
        ldp  p0, [p6 + T_WAY]
        mulf p0, #-LONG_HALF + 0.5
        stp  [p7 + P_WANT_X], p0
        ldp  p0, [line_z]
        limit p0, -GOAL_HALF, GOAL_HALF
        stp  [p7 + P_WANT_Z], p0
        ldp  p0, [p7 + P_TOP]
        stp  [p7 + P_WANT], p0
        ret
@wait:  ldp  p0, [line_time]
        cmpf p0, #1.5
        jgts @done
        mov  r0, #1
        stw  [threat], r0
        ldp  p0, [p7 + P_X]
        stp  [p7 + P_WANT_X], p0
        ldp  p0, [p7 + P_Z]
        stp  [p7 + P_WANT_Z], p0
@done:  ret
        .var line_time, 4             ; when it gets to the goal, and where
        .var line_z, 4

; In: r0 = the action, r1 = the side. That goes to P_AIM, as `find_first` writes to P_MARK all the time.
begin_save:
        stw  [p7 + P_AIM], r1
        mov  r2, #0
        stw  [p7 + P_KICK], r2
        mov  r2, #$4000
        ldp  p3, [p6 + T_WAY]
        cmpf p3, #0
        jges @right
        mov  r2, #$C000
@right: stw  [p7 + P_ANGLE], r2
        jmp  act

; During a dive or a jump: do the hands meet the ball? In: p7 = the keeper, p6 = the team.
keeper_reach:
        ldw  r0, [p7 + P_KICK]
        test r0, r0
        jne  @done
        ldw  r0, [ball_owner]
        cmp  r0, #NOBODY
        jne  @done
        ldw  r8, [p7 + P_ACTION]
        ldp  p0, [ball_x]
        ldp  p1, [p7 + P_X]
        subf p0, p1
        absf p0
        cmpf p0, #0.55                ; ahead or behind
        jgts @done
        ldp  p5, [ball_z]
        ldp  p1, [p7 + P_Z]
        subf p5, p1
        ldp  p1, [p6 + T_WAY]
        mulf p5, p1
        ldw  r0, [p7 + P_AIM]
        test r0, r0
        jne  @side
        negf p5                       ; p5 = how far to the side of the dive
@side:  ldp  p0, [ball_y]
        cmp  r8, #ACT_DIVE
        jeq  @dive
        cmp  r8, #ACT_LOW
        jeq  @low
        cmp  r8, #ACT_CATCH
        jeq  @stands
        cmp  r8, #ACT_LEAP
        jne  @done
@stands:
        absf p5
        cmpf p5, #0.7
        jgts @done
        cmpf p0, #2.75
        jgts @done
        jmp  @reached
@dive:  movf p1, #1.25                ; how high the arms are
        movf p2, #0.9
        ; From frame 28 on they fall, by 45 millimeters each, down to the grass.
        ldw  r6, [p7 + P_TIME]
        sub  r6, #28
        jles @arms
        ext  p3, r6
        itof p3, p3
        mulf p3, #0.045
        subf p1, p3
        cmpf p1, #0.45
        jges @arms
        movf p1, #0.45
        movf p2, #0.6
        jmp  @arms
@low:   movf p1, #0.35
        movf p2, #0.6
@arms:  subf p0, p1
        absf p0
        cmpf p0, p2
        jgts @done
        ; The arms are stretched after 14 frames.
        ldw  r1, [p7 + P_TIME]
        cmp  r1, #14
        jleu @partly
        mov  r1, #14
@partly:
        ext  p1, r1
        itof p1, p1
        mulf p1, #1.05 / 14.0
        addf p1, #0.6
        cmpf p5, p1
        jgts @done
        cmpf p5, #-0.35
        jlts @done
@reached:
        mov  r0, #2
        stw  [p7 + P_KICK], r0
        ldp  p0, [ball_speed_x]
        ldp  p1, [ball_speed_z]
        length p4, p0, p1, p2
        ; A hard one can go through the hands: with each meter per second above 17 one in 40 more often, and
        ; more so at the end of a stretch. One straight at the keeper hardly ever does.
        movp p0, p4
        subf p0, #17
        mulf p0, #0.025
        cmpf p0, #0
        jles @sure                    ; never a slow one
        movp p1, p5
        subf p1, #1.0
        mulf p1, #0.6
        cmpf p1, #0
        jles @no_stretch
        addf p0, p1
@no_stretch:
        ldw  r5, [p7 + P_ACTION]
        cmp  r5, #ACT_CATCH
        jeq  @straight
        cmp  r5, #ACT_LEAP
        jne  @hands
@straight:
        mulf p0, #0.25
@hands: ; That is for a keeper of 75. The best ones do so half as often.
        ldw  r2, [p7 + P_STRENGTH]
        neg  r2
        add  r2, #110
        ext  p1, r2
        itof p1, p1
        mulf p1, #1.0 / 35.0
        mulf p0, p1
        random_part p1, r2
        cmpf p1, p0
        jlts @through
@sure:  call count_save
        ; Held, or only turned away?
        mov  r1, #$E800
        ldw  r5, [p7 + P_ACTION]      ; (r8 is part of p4)
        cmp  r5, #ACT_CATCH
        jeq  @hold
        cmp  r5, #ACT_LEAP
        jeq  @hold
        mov  r1, #$7800
@hold:  cmpf p4, #21
        jlts @slow
        shr  r1, #1
@slow:  ldw  r0, [RANDOM]
        cmp  r0, r1
        jltu keeper_takes
        ; Away from the goal, and to the side of the dive.
        effect sound_glove
        call touch_ball
        ldp  p1, [p6 + T_WAY]
        random_part p0, r0
        mulf p0, #4
        addf p0, #2.5
        mulf p0, p1
        ; Half of the time around the post.
        ldw  r4, [RANDOM]
        cmp  r4, #$8000
        jltu @front
        mulf p0, #-1.4
@front: movp p2, p0
        random_part p0, r0
        mulf p0, #6
        addf p0, #5
        mulf p0, p1
        ldw  r6, [p7 + P_AIM]
        test r6, r6
        jne  @left
        negf p0
@left:  stp  [ball_speed_z], p0
        ; But never into the own goal: if it would not pass the post, it goes to the front.
        movp p3, p2
        mulf p3, p1
        cmpf p3, #0
        jges @beside
        ldp  p3, [ball_x]
        absf p3
        negf p3
        addf p3, #LONG_HALF           ; how far it is to the line
        mulf p3, p0
        movp p0, p2
        absf p0
        divf p3, p0
        ldp  p0, [ball_z]
        addf p3, p0
        absf p3
        cmpf p3, #GOAL_HALF + 0.8
        jges @beside
        absf p2
        mulf p2, p1
@beside:
        stp  [ball_speed_x], p2
        random_part p0, r0
        mulf p0, #4.5
        stp  [ball_speed_y], p0
        movf p0, #0
        stp  [ball_curl], p0
        mov  r0, #NOBODY
        stw  [ball_to], r0
        jmp  find_path
@through:
        ldp  p0, [ball_speed_x]
        mulf p0, #0.6
        stp  [ball_speed_x], p0
@done:  ret

; Count a shot as one on target. In: p6 = the keeper's team. Changes p0 and p1.
count_save:
        ldw  r0, [shot_counts]
        test r0, r0
        jeq  @done
        mov  r0, #0
        stw  [shot_counts], r0
        movp p0, #teams
        cmpp p6, #teams
        jne  @other
        movp p0, #teams + T_SIZE
@other: ldw  r2, [p0 + T_ON_TARGET]
        add  r2, #1
        stw  [p0 + T_ON_TARGET], r2
        mov  r2, #1
        stw  [excited], r2            ; the crowd has seen something
@done:  ret
        .var excited, 2

; A keeper gets to a ball on the grass, perhaps out of the crouch.
keeper_gets:
        call calm_down
        ldw  r1, [p7 + P_TEAM]
        record p6, r1, 7, teams
        ; Only in the box, and not when a teammate passed it back to them with the foot. A tackle, or a pass
        ; that was for somebody else, does not count.
        ldp  p0, [p7 + P_X]
        ldp  p1, [p6 + T_WAY]
        mulf p0, p1
        cmpf p0, #-LONG_HALF + BOX_DEEP
        jgts give_ball
        ldp  p1, [p7 + P_Z]
        absf p1
        cmpf p1, #BOX_HALF
        jgts give_ball
        call find_number
        ldw  r1, [ball_to]
        cmp  r0, r1
        jne  @hands
        ldw  r0, [ball_before]
        cmp  r0, #NOBODY
        jeq  @hands
        person_at p1, r0
        ldw  r0, [p1 + P_TEAM]
        ldw  r1, [p7 + P_TEAM]
        cmp  r0, r1
        jne  @hands
        ldw  r0, [p1 + P_ACTION]
        cmp  r0, #ACT_HEAD
        jne  give_ball
@hands: mov  r0, #ACT_CATCH
        mov  r1, #0
        call act
; The keeper has it in the hands.
keeper_takes:
        call give_ball
        mov  r0, #1
        stw  [ball_held], r0
        mov  r0, #0
        stw  [p7 + P_RUN], r0
        stw  [p7 + P_KICK], r0
        effect sound_glove
        ret

; ---- With the ball in the hands

KEEPER_WAITS = 80                     ; frames until the console throws, and until anybody has to
KEEPER_LAST  = 420

keeper_holds:
        ldp  p0, [p7 + P_X]
        stp  [p7 + P_WANT_X], p0
        ldp  p0, [p7 + P_Z]
        stp  [p7 + P_WANT_Z], p0
        call calm_down
        cmp  r0, #ACT_RUN
        jne  @busy
        mov  r0, #ACT_HOLD
        mov  r1, #0
        call act
@busy:  ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_HOLD
        jne  @done                    ; still on the ground, or throwing
        ldw  r8, [p7 + P_RUN]
        add  r8, #1
        stw  [p7 + P_RUN], r8
        ldp  p0, [p6 + T_PAD]
        cmpp p0, #0
        jeq  @console
        cmp  r8, #KEEPER_LAST
        jgtu @throw
        ; Look where the stick points.
        ldp  p0, [p6 + T_PUSH]
        cmpf p0, #0.25
        jlts @wish
        ldp  p0, [p6 + T_STICK_X]
        ldp  p1, [p6 + T_STICK_Z]
        way_angle r9, p0, p1
        call turn_to
@wish:  ldw  r0, [p6 + T_WISH]
        cmp  r0, #WISH_NONE
        jeq  @done
        ldw  r1, [p6 + T_WISH_AGE]
        test r1, r1
        jeq  @done                    ; the button is still down
        cmp  r0, #WISH_LOB
        jgeu @punt
        call do_wish                  ; a pass, but with the hand
        mov  r0, #ACT_ROLL
        mov  r1, #0
        jmp  act
@punt:  mov  r0, #WISH_NONE
        stw  [p6 + T_WISH], r0
        ldp  p5, [p6 + T_WISH_TIME]
        jmp  @long
@console:
        cmp  r8, #KEEPER_WAITS
        jltu @done
@throw: ; To a free teammate, else far away.
        call find_pass
        ldp  p0, [best_cost]
        cmpf p0, #0.6
        jlts @long
        ldw  r0, [best_one]
        cmp  r0, #NOBODY
        jeq  @long
        push r0
        person_at p5, r0
        call lead_teammate
        movf p2, #7
        call plan_ground
        pop  r6
        mov  r0, #ACT_ROLL
        jmp  begin_kick
@long:  ldw  r8, [p7 + P_ANGLE]
        ldp  p0, [p6 + T_PAD]
        cmpp p0, #0
        jne  @aimed
        mov  r8, #$4000
        ldp  p0, [p6 + T_WAY]
        cmpf p0, #0
        jges @right
        mov  r8, #$C000
@right: ldw  r0, [RANDOM]
        sar  r0, #3
        add  r8, r0
@aimed: movf p5, #48
        call find_receiver
        push r0
        cmp  r0, #NOBODY
        jeq  @space
        person_at p5, r0
        call lead_teammate
        jmp  @kick
@space: movf p5, #48
        point_ahead p5
@kick:  movf p2, #0.5
        movf p3, #0.5
        call plan_lob
        spoil_by P_PASS, 0.12
        pop  r6
        mov  r0, #ACT_LOB
        jmp  begin_kick
@done:  ret
