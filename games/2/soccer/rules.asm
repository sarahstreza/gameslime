; The rules: free kicks and their takers, throw-ins, goals, offside, fouls and cards, and the referees.

; ---- A kick that waits for its taker

READY_LAST = 720                      ; frames after which even a pad's kick is taken
        .var aim_shown, 2             ; 1 while an arrow shows where the taker looks

ready:  ldw  r0, [restart_kind]
        cmp  r0, #THROW_IN
        jeq  ready_throw
        mov  r0, #0
        call control_side
        mov  r0, #1
        call control_side
        mov  r0, #0
        call move_all
        ldw  r0, [ball_kicked]
        test r0, r0
        jne  play_on
        ldw  r0, [restart_taker]
        person_at p7, r0
        ldw  r0, [p7 + P_TEAM]
        record p6, r0, 7, teams
        ldw  r0, [p7 + P_ACTION]
        test r0, r0
        jne  @done                    ; the kick is on its way
        ldw  r0, [phase_time]
        cmp  r0, #24
        jltu @done
        ldp  p0, [p6 + T_PAD]
        cmpp p0, #0
        jeq  @console
        call aim_kick
        ldw  r0, [phase_time]
        cmp  r0, #READY_LAST
        jgeu kick_for_them
        ldw  r0, [p6 + T_WISH]
        cmp  r0, #WISH_NONE
        jeq  @done
        ldw  r0, [p6 + T_WISH_AGE]
        test r0, r0
        jeq  @done
        ldw  r0, [restart_kind]
        cmp  r0, #KICK_OFF
        jeq  @kick
        movf p0, #0                   ; the kick goes where the taker looks
        stp  [p6 + T_PUSH], p0
@kick:  jmp  do_wish
@console:
        ldw  r0, [phase_time]
        cmp  r0, #75
        jgeu kick_for_them
@done:  ret

; The ball is in play again.
play_on:
        ldw  r0, [restart_taker]
        person_at p7, r0
        mov  r0, #50                  ; nobody may touch it twice
        stw  [p7 + P_WAIT], r0
        mov  r0, #0
        stw  [ball_hold_up], r0
        stw  [aim_shown], r0
        stw  [hide_ball], r0
        mov  r0, #1
        stw  [may_score], r0
        mov  r1, #300
        stw  [keep_view], r1
        go_phase PHASE_PLAY
        ret

; Turn the taker around the ball with the stick. In: p7, p6. Changes everything else.
aim_kick:
        ldw  r0, [restart_kind]
        cmp  r0, #KICK_OFF
        jeq  @done
        mov  r0, #1
        stw  [aim_shown], r0
        ; Only to the left and right, as seen from behind.
        ldp  p5, [p6 + T_PAD]
        ldw  r0, [p5 + PORT_LEFT_X]
        ldw  r2, [p5 + PORT_HELD]
        test r2, #PAD_LEFT
        jeq  @right
        mov  r0, #-256
@right: test r2, #PAD_RIGHT
        jeq  @turn
        mov  r0, #256
@turn:  limit_word r0, -256, 256
        cmp  r0, #0
        jeq  @done
        ; A third of a turn in a second. For a penalty much less.
        mov  r1, #300
        ldw  r2, [restart_kind]
        cmp  r2, #PENALTY
        jne  @speed
        mov  r1, #90
@speed: mulq r0, r0, r1
        ldw  r8, [p7 + P_ANGLE]
        add  r8, r0
        ldw  r1, [aim_angle]
        sub  r8, r1
        mov  r1, #$3800
        cmp  r2, #PENALTY
        jne  @most
        mov  r1, #$0D00
@most:  cmp  r8, r1
        jles @not_over
        mov  r8, r1
@not_over:
        neg  r1
        cmp  r8, r1
        jges @not_under
        mov  r8, r1
@not_under:
        ldw  r1, [aim_angle]
        add  r8, r1
        jmp  stand_behind
@done:  ret

; The console kicks. In: p7 = the taker, p6 = the team. Changes everything else.
kick_for_them:
        ldw  r0, [restart_kind]
        cmp  r0, #KICK_OFF
        jeq  @off
        cmp  r0, #PENALTY
        jeq  @penalty
        cmp  r0, #CORNER
        jeq  plan_cross
        cmp  r0, #GOAL_KICK
        jeq  @long
        ; A free kick: a shot, a cross or a pass, by how far the goal is.
        call far_from_goal
        cmpf p0, #28
        jgts @not_shot
        ldw  r0, [RANDOM]
        cmp  r0, #$C000
        jgtu @not_shot
        ; Over the wall into a corner.
        random_part p0, r0
        mulf p0, #0.9
        addf p0, #2.1
        ldp  p1, [ball_z]
        cmpf p1, #0
        jges @near
        negf p0
@near:  movf p1, #1.9
        movf p2, #23
        call plan_shot
        call bend_shot
        spoil_by P_SHOOT, 0.12
        call count_shot
        mov  r6, #NOBODY
        mov  r0, #ACT_SHOOT
        jmp  begin_kick
@not_shot:
        call far_from_goal
        cmpf p0, #40
        jlts plan_cross
        call find_pass
        ldw  r0, [best_one]
        cmp  r0, #NOBODY
        jeq  clear_ball
        jmp  pass_to_best
@off:   movf p5, #6
        ldw  r8, [p7 + P_ANGLE]
        call find_receiver
        cmp  r0, #NOBODY
        jeq  clear_ball
        push r0
        person_at p5, r0
        call lead_teammate
        movf p2, #6
        call plan_ground
        pop  r6
        mov  r0, #ACT_PASS
        jmp  begin_kick
@long:  ldw  r0, [RANDOM]
        cmp  r0, #$6000
        jltu clear_ball
        call find_pass
        ldp  p0, [best_cost]
        cmpf p0, #0.8
        jlts clear_ball
        jmp  pass_to_best
@penalty:
        random_part p0, r0
        mulf p0, #1.5
        addf p0, #1.6
        ldw  r2, [RANDOM]
        cmp  r2, #$8000
        jltu @side
        negf p0
@side:  random_part p1, r2
        mulf p1, #1.4
        addf p1, #0.25
        movf p2, #22.5
        call plan_shot
        spoil_by P_SHOOT, 0.15
        call count_shot
        mov  r6, #NOBODY
        mov  r0, #ACT_SHOOT
        jmp  begin_kick

; ---- Throw-ins. Everybody goes on running, and whoever is nearest fetches the ball.

arrange_throw:
        ldw  r0, [restart_side]
        mov  r8, r0
        record p6, r0, 7, teams
        ldp  p0, [restart_x]
        ldp  p1, [restart_z]
        call nearest_mate
        stw  [restart_taker], r0
        stw  [p6 + T_CONTROL], r0
        stw  [ball_owner], r0
        mov  r0, #1
        stw  [ball_held], r0
        stw  [hide_ball], r0
        mov  r0, #0
        stw  [throw_state], r0
        go_phase PHASE_READY
        ret
        .var throw_state, 2           ; 0 while the taker runs there, then 1

; The player of a team, not the keeper, who is nearest to where play starts again.
; In: r8 = the team's number. Out: r0 = the person's number. Changes p0 to p3 and p7.
nearest_mate:
        mov  r1, #SIDE * PERSON_SIZE
        mul  p7, r8, r1
        addp p7, #people + PERSON_SIZE
        mov  r0, #NOBODY
        stw  [best_one], r0
        movf p3, #100000.0
        mov  r0, #SIDE - 1
@next:  push r0
        ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        ldp  p0, [p7 + P_X]
        ldp  p2, [restart_x]
        subf p0, p2
        mulf p0, p0
        ldp  p1, [p7 + P_Z]
        ldp  p2, [restart_z]
        subf p1, p2
        mulf p1, p1
        addf p0, p1
        cmpf p0, p3
        jges @skip
        movp p3, p0
        call find_number
        stw  [best_one], r0
@skip:  addp p7, #PERSON_SIZE
        pop  r0
        sub  r0, #1
        jne  @next
        ldw  r0, [best_one]
        ret

ready_throw:
        ldw  r0, [restart_taker]
        person_at p7, r0
        ldw  r0, [p7 + P_TEAM]
        record p6, r0, 7, teams
        ldw  r0, [throw_state]
        test r0, r0
        jne  @throws
        ; Run to the line.
        ldp  p0, [restart_x]
        stp  [p7 + P_WANT_X], p0
        ldp  p0, [restart_z]
        mulf p0, #34.45 / 34.0
        stp  [p7 + P_WANT_Z], p0
        ldp  p0, [p7 + P_TOP]
        stp  [p7 + P_WANT], p0
        mov  r0, #1
        call move_all
        call ball_kept
        ldp  p0, [p7 + P_X]
        ldp  p1, [p7 + P_WANT_X]
        subf p0, p1
        ldp  p1, [p7 + P_Z]
        ldp  p2, [p7 + P_WANT_Z]
        subf p1, p2
        square p2, p0, p1, p3
        cmpf p2, #0.3
        jles @there
        ldw  r0, [phase_time]
        cmp  r0, #200
        jltu @done
        ldp  p0, [p7 + P_WANT_X]
        ldp  p1, [p7 + P_WANT_Z]
        call put_person
@there: mov  r0, #1
        stw  [throw_state], r0
        mov  r0, #0
        stw  [hide_ball], r0
        stw  [phase_time], r0
        movp p0, #0
        stp  [p7 + P_SPEED_X], p0
        stp  [p7 + P_SPEED_Z], p0
        ldp  p1, [restart_z]
        mov  r0, #$8000               ; to the pitch
        cmpf p1, #0
        jges @far
        mov  r0, #0
@far:   stw  [p7 + P_ANGLE], r0
        mov  r0, #ACT_HOLD_UP
        mov  r1, #0
        call act
        movf p0, #2.0
        stp  [ball_y], p0
@done:  ret

@throws:
        mov  r0, #1
        call move_all
        call ball_kept
        ldw  r0, [ball_kicked]
        test r0, r0
        jne  play_on
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_HOLD_UP
        jne  @done
        ldp  p0, [p6 + T_PAD]
        cmpp p0, #0
        jeq  @console
        ldw  r0, [phase_time]
        cmp  r0, #480
        jgtu @choose
        ; Look where the stick points, unless that is out.
        ldp  p0, [p6 + T_PUSH]
        cmpf p0, #0.25
        jlts @wish
        ldp  p1, [p6 + T_STICK_Z]
        ldp  p2, [restart_z]
        mulf p2, p1
        cmpf p2, #0
        jgts @wish
        ldp  p0, [p6 + T_STICK_X]
        way_angle r9, p0, p1
        call turn_to
@wish:  ldw  r0, [p6 + T_WISH]
        cmp  r0, #WISH_NONE
        jeq  @done
        ldw  r1, [p6 + T_WISH_AGE]
        test r1, r1
        jeq  @done
        mov  r1, #WISH_NONE
        stw  [p6 + T_WISH], r1
        movf p5, #9
        cmp  r0, #WISH_PASS
        jeq  @near
        movf p5, #20
@near:  ldw  r8, [p7 + P_ANGLE]
        call find_receiver
        jmp  @throw
@console:
        ldw  r0, [phase_time]
        cmp  r0, #45
        jltu @done
@choose:
        call find_pass
        ldw  r0, [best_one]
        cmp  r0, #NOBODY
        jeq  @any
        person_at p5, r0
        ldp  p0, [p5 + P_X]
        ldp  p1, [ball_x]
        subf p0, p1
        absf p0
        cmpf p0, #24
        jles @throw
@any:   movf p5, #12
        mov  r8, #$8000
        ldp  p1, [restart_z]
        cmpf p1, #0
        jges @down
        mov  r8, #0
@down:  call find_receiver
@throw: ldw  r0, [best_one]
        push r0
        cmp  r0, #NOBODY
        jeq  @space
        person_at p5, r0
        call lead_teammate
        jmp  @plan
@space: movf p5, #12
        point_ahead p5
@plan:  movf p2, #0.8
        movf p3, #-0.28
        call plan_lob
        pop  r6
        mov  r0, #ACT_THROW
        jmp  begin_kick

; The ball does not count as out while it is held at the line. In: nothing. Finds p7 and p6 again.
ball_kept:
        ldw  r0, [restart_taker]
        person_at p7, r0
        ldw  r0, [p7 + P_TEAM]
        record p6, r0, 7, teams
        ret

; ---- Goals

        .var goal_side, 2             ; the team that scored
        .var scorer, 2                ; the person
        .var own_goal, 2
        .var scorer_squad, 2          ; and the place in the squad, for the message

goal_scored:
        call count_goal
        call hold_up
        ; Who plays to that goal?
        mov  r8, #0
        ldp  p0, [teams + T_WAY]
        ldp  p1, [ball_x]
        mulf p0, p1
        cmpf p0, #0
        jges @first
        mov  r8, #1
@first: stw  [goal_side], r8
        record p6, r8, 7, teams
        ldw  r0, [p6 + T_SCORE]
        add  r0, #1
        stw  [p6 + T_SCORE], r0
        ; Whose goal is it? Of whoever touched it last, or else of whoever played it last, if they are of
        ; that team. So a shot that a keeper or a defender only turns stays a goal of who shot. It is an own
        ; goal only when the other side had the ball or kicked it there.
        mov  r9, #0
        ldw  r0, [ball_last]
        call @of_team
        jeq  @theirs
        ldw  r0, [ball_player]
        call @of_team
        jeq  @theirs
        mov  r9, #1
        ldw  r0, [ball_last]
        person_at p7, r0
@theirs:
        stw  [scorer], r0
        stw  [own_goal], r9
        ldw  r1, [p7 + P_SQUAD]
        stw  [scorer_squad], r1
        test r9, r9
        jne  @message
        call squad_entry
        ldb  r4, [p0 + SQUAD_GOALS]
        add  r4, #1
        stb  [p0 + SQUAD_GOALS], r4
        pushp p0
        call this_minute
        mov  r4, r0
        popp p0
        stw  [p0 + SQUAD_MINUTE], r4
@message:
        call remember_goal
        mov  r0, r8
        xor  r0, #1
        stw  [restart_side], r0
        go_phase PHASE_GOAL
        effect sound_whistle
        jmp  begin_joy
; Is r0 somebody of the team r8? Out: Z is set if so, and p7 = the person. Changes r1.
@of_team:
        cmp  r0, #PLAYERS
        jgeu @nobody
        person_at p7, r0
        ldw  r1, [p7 + P_TEAM]
        cmp  r1, r8
        ret
@nobody:
        mov  r1, #1
        test r1, r1
        ret

; A shot that goes in is one on target.
count_goal:
        ldw  r0, [shot_counts]
        mov  r1, #0
        stw  [shot_counts], r1
        test r0, r0
        jeq  @done
        ldw  r0, [shooter]
        person_at p0, r0
        ldw  r0, [p0 + P_TEAM]
        record p1, r0, 7, teams
        ldw  r0, [p1 + T_ON_TARGET]
        add  r0, #1
        stw  [p1 + T_ON_TARGET], r0
@done:  ret

; Out: r0 = the minute of the match, from 1 on. A half stays at its last one. Changes p0 to p2.
this_minute:
        ldp  p0, [match_clock]
        mulf p0, #1.0 / 60.0
        ftoi p0, p0
        ldw  r2, [match_half]
        shl  r2, #2
        ext  p1, r2
        addp p1, #half_minutes
        ldw  r4, [p1]                 ; when the half began, and how long it is
        ldw  r5, [p1 + 2]
        cmp  r0, r5
        jltu @inside
        mov  r0, r5
        sub  r0, #1
@inside:
        add  r0, r4
        ret
half_minutes: .word 1, 45, 46, 45, 91, 15, 106, 15

JOY_FRAMES = 230

; Who does what after a goal.
begin_joy:
        ldw  r0, [RANDOM]
        and  r0, #3
        stw  [joy_kind], r0
        ret
        .var joy_kind, 2

joy:    movp p7, #people
@next:  call find_number
        ldw  r1, [scorer]
        cmp  r0, r1
        jne  @other
        ldw  r1, [own_goal]
        test r1, r1
        jne  @sad
        ; The scorer runs to the corner and shows what is in them.
        ldw  r1, [phase_time]
        cmp  r1, #24
        jltu @slow
        ldp  p1, [ball_x]
        movf p0, #46
        cmpf p1, #0
        jges @right
        negf p0
@right: stp  [p7 + P_WANT_X], p0
        movf p0, #27
        ldp  p1, [p7 + P_Z]
        cmpf p1, #0
        jges @far
        negf p0
@far:   stp  [p7 + P_WANT_Z], p0
        movf p0, #6
        stp  [p7 + P_WANT], p0
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_RUN
        jne  @later
        mov  r0, #ACT_WINGS
        ldw  r2, [joy_kind]
        cmp  r2, #2
        jgeu @skip
        mov  r1, #0
        call act
        jmp  @skip
@later: ldw  r1, [phase_time]
        cmp  r1, #110
        jne  @skip
@finish:
        ldw  r2, [joy_kind]
        mov  r0, #ACT_KNEES
        test r2, #1
        jeq  @show
        mov  r0, #ACT_FIST
@show:  mov  r1, #0
        call act
        jmp  @skip
@other: ldw  r2, [p7 + P_TEAM]
        ldw  r1, [goal_side]
        cmp  r2, r1
        jne  @sad
        ldw  r1, [p7 + P_SLOT]
        test r1, r1
        jeq  @cheer
        ; Teammates run after the scorer.
        ldw  r1, [scorer]
        person_at p1, r1
        ldp  p2, [p1 + P_X]
        ldp  p3, [p1 + P_Z]
        mov  r1, r0
        and  r1, #3
        ext  p0, r1
        itof p0, p0
        mulf p0, #0.9
        subf p2, p0
        subf p3, p0
        stp  [p7 + P_WANT_X], p2
        stp  [p7 + P_WANT_Z], p3
        movf p0, #5.6
        stp  [p7 + P_WANT], p0
        jmp  @skip
@cheer: ldw  r1, [phase_time]
        cmp  r1, #30
        jne  @skip
        mov  r0, #ACT_FIST
        mov  r1, #0
        call act
        jmp  @skip
@sad:   cmp  r2, #2
        jeq  @slow
        ldw  r1, [phase_time]
        mov  r2, r0
        shl  r2, #2
        add  r2, #20
        cmp  r1, r2
        jne  @slow
        ldw  r1, [p7 + P_ACTION]
        test r1, r1
        jne  @slow
        test r0, #1
        jeq  @slow
        mov  r0, #ACT_SAD
        mov  r1, #0
        call act
@slow:  ldp  p0, [p7 + P_X]
        stp  [p7 + P_WANT_X], p0
        ldp  p0, [p7 + P_Z]
        stp  [p7 + P_WANT_Z], p0
@skip:  addp p7, #PERSON_SIZE
        cmpp p7, #people + PEOPLE * PERSON_SIZE
        jne  @next
        ; Who had just kicked or fallen gets up first; the scorer's end comes even while they run.
        ldw  r0, [phase_time]
        cmp  r0, #110
        jne  @move
        ldw  r0, [own_goal]
        test r0, r0
        jne  @move
        ldw  r0, [scorer]
        person_at p7, r0
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_RUN
        jne  @move
        mov  r0, #ACT_KNEES
        mov  r1, #0
        call act
@move:  mov  r0, #0
        call move_all
        call ball_noises
        ldw  r0, [phase_time]
        cmp  r0, #JOY_FRAMES
        jgeu @over
        cmp  r0, #60
        jltu @done
        call pressed_any
        jeq  @done
@over:  go_phase PHASE_REPLAY
        jmp  begin_replay
@done:  ret

; Did anybody press A, B or START in this frame? Out: Z is clear if so. Changes r0.
pressed_any:
        ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_A | PAD_B | PAD_START
        ret

; ---- Offside

; When the ball leaves p7: who of the team is offside now? In: p7 = who kicks, p6 = the team. Changes p0 to p5.
find_offside:
        call clear_offside
        ldw  r0, [set_offside]
        test r0, r0
        jeq  @done
        ldw  r0, [phase]
        cmp  r0, #PHASE_READY
        jne  @plays
        ; Nobody is after a throw, a corner or a goal kick.
        ldw  r0, [restart_kind]
        cmp  r0, #THROW_IN
        jeq  @done
        cmp  r0, #CORNER
        jeq  @done
        cmp  r0, #GOAL_KICK
        jeq  @done
@plays: ldw  r0, [p7 + P_TEAM]
        push r0
        call find_line
        pop  r0
        mov  r1, #SIDE * PERSON_SIZE
        mul  p5, r0, r1
        addp p5, #people
        ldp  p1, [p6 + T_WAY]
        ldp  p2, [p6 + T_LINE]
        addf p2, #0.3                 ; the linesmen are kind
        mov  r8, #SIDE
@next:  cmpp p5, p7
        jeq  @skip
        ldp  p0, [p5 + P_X]
        mulf p0, p1
        cmpf p0, p2
        jles @skip
        ldw  r0, [p5 + P_FLAGS]
        or   r0, #FLAG_OFFSIDE
        stw  [p5 + P_FLAGS], r0
@skip:  addp p5, #PERSON_SIZE
        sub  r8, #1
        jne  @next
@done:  ret

; Changes p0 and p1.
clear_offside:
        movp p0, #people
@next:  ldw  r2, [p0 + P_FLAGS]
        and  r2, #$FFFF - FLAG_OFFSIDE
        stw  [p0 + P_FLAGS], r2
        addp p0, #PERSON_SIZE
        cmpp p0, #people + PEOPLE * PERSON_SIZE
        jne  @next
        ret

; Out: Z is set if p7 may play the ball. Then nobody is offside any more. Changes p0 and p1.
is_offside:
        ldw  r0, [p7 + P_FLAGS]
        test r0, #FLAG_OFFSIDE
        jne  @done
        call clear_offside
        cmp  r0, r0
@done:  ret

call_offside:
        ldw  r1, [p7 + P_TEAM]
        record p6, r1, 7, teams
        ldw  r0, [p6 + T_OFFSIDES]
        add  r0, #1
        stw  [p6 + T_OFFSIDES], r0
        call clear_offside
        effect sound_whistle
        mov  r0, #NEWS_OFFSIDE
        call tell_news
        ldw  r1, [p7 + P_TEAM]
        xor  r1, #1
        ldp  p1, [p7 + P_X]
        ldp  p2, [p7 + P_Z]
        mov  r0, #FREE_KICK
        jmp  stop_for

; ---- Fouls and cards

        .var card_time, 2             ; frames that a card is still shown, or 0
        .var card_person, 2
        .var card_red, 2

; p7 has brought p6 down. Changes everything but p7.
call_foul:
        ldw  r0, [set_fouls]
        test r0, r0
        jeq  @done
        ldw  r0, [phase]
        cmp  r0, #PHASE_PLAY
        jne  @done
        ldw  r8, [p7 + P_TEAM]
        record p5, r8, 7, teams
        ldw  r0, [p5 + T_FOULS]
        add  r0, #1
        stw  [p5 + T_FOULS], r0
        effect sound_whistle
        ; In the own box it is a penalty.
        ldp  p1, [p6 + P_X]
        ldp  p2, [p6 + P_Z]
        limit p1, -LONG_HALF + 0.5, LONG_HALF - 0.5
        limit p2, -WIDE_HALF + 0.5, WIDE_HALF - 0.5
        mov  r9, #FREE_KICK
        ldp  p3, [p5 + T_WAY]
        mulf p3, p1
        cmpf p3, #-LONG_HALF + BOX_DEEP
        jgts @outside
        movp p3, p2
        absf p3
        cmpf p3, #BOX_HALF
        jgts @outside
        mov  r9, #PENALTY
        ldp  p1, [p5 + T_WAY]
        mulf p1, #-LONG_HALF + 11.0
        movf p2, #0
@outside:
        pushp p1
        pushp p2
        mov  r0, #NEWS_FOUL
        cmp  r9, #PENALTY
        jne  @news
        mov  r0, #NEWS_PENALTY
@news:  call tell_news
        call maybe_card
        popp p2
        popp p1
        mov  r0, r9
        mov  r1, r8
        xor  r1, #1
        jmp  stop_for
@done:  ret

; Does the foul of p7 on p6 cost a card? In: p5 = the team of p7, r9 = PENALTY or FREE_KICK.
maybe_card:
        ldw  r0, [set_cards]
        test r0, r0
        jeq  @done
        ; One in six fouls, one in three when sliding, and more often near the goal.
        mov  r1, #$2800
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_SLIDE
        jne  @standing
        mov  r1, #$6000
@standing:
        cmp  r9, #PENALTY
        jne  @chance
        add  r1, #$2000
@chance:
        ldw  r0, [RANDOM]
        cmp  r0, r1
        jgtu @done
        ; Red at once only seldom.
        mov  r2, #0
        ldw  r0, [RANDOM]
        cmp  r0, #$0C00
        jgtu @yellow
        mov  r2, #1
@yellow:
        ldw  r0, [p7 + P_CARDS]
        test r0, r0
        jeq  @first
        mov  r2, #1                   ; the second one
@first: stw  [card_red], r2
        mov  r0, #1
        stw  [card_time], r0
        push r2
        call find_number
        pop  r2
        stw  [card_person], r0
        test r2, r2
        jne  @red
        mov  r0, #1
        stw  [p7 + P_CARDS], r0
        ldw  r0, [p5 + T_YELLOWS]
        add  r0, #1
        stw  [p5 + T_YELLOWS], r0
        call squad_entry
        mov  r4, #1
        stb  [p0 + SQUAD_CARDS], r4
        mov  r0, #NEWS_YELLOW
        jmp  tell_news
@red:   ldw  r0, [p5 + T_REDS]
        add  r0, #1
        stw  [p5 + T_REDS], r0
        call squad_entry
        mov  r4, #2
        stb  [p0 + SQUAD_CARDS], r4
        mov  r4, #GONE
        stb  [p0 + SQUAD_STATE], r4
        mov  r0, #NEWS_RED
        jmp  tell_news
@done:  ret

; While play has stopped for a card: the referee comes and shows it, and who was sent off leaves.
show_cards:
        ldw  r0, [card_time]
        test r0, r0
        jeq  @done
        movp p7, #people + REFEREE * PERSON_SIZE
        ldw  r0, [card_person]
        person_at p6, r0
        ldp  p0, [p6 + P_X]
        ldp  p1, [p7 + P_X]
        subf p0, p1
        ldp  p1, [p6 + P_Z]
        ldp  p2, [p7 + P_Z]
        subf p1, p2
        way_angle r8, p0, p1
        length p2, p0, p1, p3
        ldw  r0, [phase_time]
        cmp  r0, #60
        jgtu @shown
        jeq  @show
        ; Come nearer.
        cmpf p2, #2.4
        jles @done
        ldp  p0, [p6 + P_X]
        stp  [p7 + P_WANT_X], p0
        ldp  p0, [p6 + P_Z]
        stp  [p7 + P_WANT_Z], p0
        movf p0, #7
        stp  [p7 + P_WANT], p0
        ret
@show:  stw  [p7 + P_ANGLE], r8
        movp p0, #0
        stp  [p7 + P_SPEED_X], p0
        stp  [p7 + P_SPEED_Z], p0
        mov  r0, #ACT_CARD
        mov  r1, #0
        call act
        add  r8, #$8000
        stw  [p6 + P_ANGLE], r8
        ret
@shown: cmp  r0, #148
        jne  @done
        ldw  r0, [card_red]
        test r0, r0
        jeq  @done
        mov  r0, #2
        stw  [p6 + P_CARDS], r0
@done:  ret

; ---- The referees

; One runs after the ball, and two along the lines with the last defender.
think_referees:
        movp p7, #people + REFEREE * PERSON_SIZE
        ldw  r0, [p7 + P_ACTION]
        test r0, r0
        jne  @lines
        ; Behind the ball and to the side of it, where nobody passes.
        ldp  p0, [ball_x]
        mulf p0, #0.88
        ldp  p1, [ball_z]
        mulf p1, #0.6
        movf p2, #8.5
        cmpf p1, #0
        jlts @side
        negf p2
@side:  addf p1, p2
        stp  [p7 + P_WANT_X], p0
        stp  [p7 + P_WANT_Z], p1
        ldp  p2, [p7 + P_X]
        subf p0, p2
        ldp  p2, [p7 + P_Z]
        subf p1, p2
        length p2, p0, p1, p3
        mulf p2, #0.5
        limit p2, 1.2, 7.0
        cmpf p2, #1.6
        jges @runs
        ldp  p0, [p7 + P_X]
        stp  [p7 + P_WANT_X], p0
        ldp  p0, [p7 + P_Z]
        stp  [p7 + P_WANT_Z], p0
@runs:  stp  [p7 + P_WANT], p2
        ldw  r0, [p7 + P_FLAGS]
        or   r0, #FLAG_WATCH
        stw  [p7 + P_FLAGS], r0
@lines: ; The line for whoever plays to the right, on the near side, and to the left on the far one.
        ldp  p0, [teams + T_LINE]
        ldp  p1, [teams + T_SIZE + T_LINE]
        ldp  p2, [teams + T_WAY]
        cmpf p2, #0
        jges @ways
        movp p2, p0
        movp p0, p1
        movp p1, p2
@ways:  negf p1
        stp  [people + (REFEREE + 1) * PERSON_SIZE + P_WANT_X], p0
        stp  [people + (REFEREE + 2) * PERSON_SIZE + P_WANT_X], p1
        movf p0, #-35.2
        stp  [people + (REFEREE + 1) * PERSON_SIZE + P_WANT_Z], p0
        movf p0, #35.2
        stp  [people + (REFEREE + 2) * PERSON_SIZE + P_WANT_Z], p0
        movf p0, #6.5
        stp  [people + (REFEREE + 1) * PERSON_SIZE + P_WANT], p0
        stp  [people + (REFEREE + 2) * PERSON_SIZE + P_WANT], p0
        mov  r0, #FLAG_WATCH
        stw  [people + (REFEREE + 1) * PERSON_SIZE + P_FLAGS], r0
        stw  [people + (REFEREE + 2) * PERSON_SIZE + P_FLAGS], r0
        ret

; Put them in place at once.
place_referees:
        movp p0, #0
        stp  [people + REFEREE * PERSON_SIZE + P_SPEED_X], p0
        call think_referees
        movp p7, #people + REFEREE * PERSON_SIZE
        mov  r8, #PEOPLE - REFEREE
@next:  ldp  p0, [p7 + P_WANT_X]
        ldp  p1, [p7 + P_WANT_Z]
        call put_person
        addp p7, #PERSON_SIZE
        sub  r8, #1
        jne  @next
        ; The first one out of the way of the ball.
        movp p7, #people + REFEREE * PERSON_SIZE
        ldp  p0, [ball_x]
        mulf p0, #0.78
        ldp  p1, [ball_z]
        movf p2, #9
        cmpf p1, #0
        jlts @side
        negf p2
@side:  mulf p1, #0.5
        addf p1, p2
        jmp  put_person

; ---- Getting tired

; Running costs breath, sprinting much more. Once in a while for each person.
tire_people:
        ldw  r0, [FRAME]
        and  r0, #31
        cmp  r0, #PLAYERS
        jgeu @done
        person_at p7, r0
        ldp  p0, [p7 + P_SPEED_X]
        ldp  p1, [p7 + P_SPEED_Z]
        length p2, p0, p1, p3
        ; A match of any length costs the same.
        movf p0, #0.4
        cmpf p2, #3
        jlts @cost
        movf p0, #2.0
        cmpf p2, #6.6
        jlts @cost
        movf p0, #6.0
@cost:  ldp  p1, [clock_rate]
        mulf p0, p1
        mulf p0, #32.0
        ftoi p0, p0
        ldw  r2, [p7 + P_BREATH]
        sub  r2, r0
        jges @left
        mov  r2, #0
@left:  stw  [p7 + P_BREATH], r2
        push r2
        call squad_entry
        pop  r2
        stw  [p0 + SQUAD_BREATH], r2
        ; The top speed goes with it: a seventh less for somebody who has nothing left.
        ldw  r0, [p7 + P_PACE]
        ext  p0, r0
        itof p0, p0
        mulf p0, #FASTER / 99.0
        addf p0, #SLOWEST
        ldw  r2, [p7 + P_BREATH]
        ext  p1, r2
        itof p1, p1
        mulf p1, #0.14 / 32767.0
        addf p1, #0.86
        mulf p0, p1
        stp  [p7 + P_TOP], p0
@done:  ret
