; A match: the clock, when the ball is out, and how play starts again.
;
; `phase` says what goes on. Each has a routine that runs once a frame:
;
; - PLAY: the ball is in play.
; - STOP: the whistle went, or the ball is out. People slow down for a moment.
; - READY: everybody is in place for a kick or a throw, and the taker may go.
; - GOAL: joy and grief. Then comes the replay, and a kick-off.
; - The others show something: the teams before the match, the numbers at half time and at the end.

PHASE_PLAY   = 0
PHASE_STOP   = 1
PHASE_READY  = 2
PHASE_GOAL   = 3
PHASE_REPLAY = 4
PHASE_INTRO  = 5
PHASE_HALF   = 6
PHASE_FULL   = 7
        .var phase, 2
        .var phase_time, 2            ; frames since it began

KICK_OFF   = 0
THROW_IN   = 1
CORNER     = 2
GOAL_KICK  = 3
FREE_KICK  = 4
PENALTY    = 5
        .var restart_kind, 2
        .var restart_side, 2          ; the team that kicks
        .var restart_x, 4
        .var restart_z, 4
        .var restart_taker, 2         ; the person
        .var ball_kicked, 2           ; set when a kick leaves
        .var no_offside, 2            ; 1 after a throw, a goal kick and a corner

        .var match_clock, 4           ; seconds of the match in this half
        .var clock_rate, 4            ; how many of them go by in a frame
        .var match_half, 2            ; 0 or 1, and 2 and 3 for extra time
        .var added_time, 2            ; minutes
        .var first_kick, 2            ; the team that kicked off the first half
        .var half_waits, 2            ; frames that the end of a half waits for an attack

; ---- Settings, which are saved

        .var set_minutes, 2           ; 0 to 3: the length of a half
        .var set_level, 2             ; 0 to 3: how well the console plays
        .var set_assist, 2            ; 0 to 2: how much is left to the pad when it passes and shoots
        .var set_offside, 2           ; 1 with offside, fouls and cards
        .var set_fouls, 2
        .var set_cards, 2
        .var set_camera, 2
        .var set_radar, 2
        .var set_music, 2
half_lengths: .word 2, 3, 5, 10       ; minutes
HALF_SECONDS = 45 * 60

; ---- The beginning

; Set up a match between the clubs in T_CLUB, with the pads in T_PAD. In: r0 = the sky, r1 = 0 for a small
; stadium. Changes everything.
begin_match:
        push r0
        push r1
        ; How well the console plays. Those who play along with somebody, or against the console itself, get
        ; the third level.
        mov  r2, #EVEN_LEVEL
        mov  r3, #EVEN_LEVEL
        ldp  p0, [teams + T_PAD]
        ldp  p2, [teams + T_SIZE + T_PAD]
        cmpp p0, #0
        jne  @first
        cmpp p2, #0
        jeq  @even
        ldw  r2, [set_level]
        jmp  @even
@first: cmpp p2, #0
        jne  @even
        ldw  r3, [set_level]
@even:  stw  [teams + T_LEVEL], r2
        stw  [teams + T_SIZE + T_LEVEL], r3
        pop  r1
        pop  r0
        call prepare_people
        ; The numbers of the match.
        mov  r0, #0
        stw  [goal_count], r0
        stw  [news_time], r0
        stw  [news], r0
        stw  [card_time], r0
        stw  [kept_count], r0
        stw  [hide_ball], r0
        movp p6, #teams
@team:  movp p0, p6
        addp p0, #T_SCORE
        movp p1, p6
        addp p1, #T_LEVEL
        mov  r4, #0
@zero:  stw  [p0], r4
        addp p0, #2
        cmpp p0, p1
        jne  @zero
        mov  r2, #0
        stw  [p6 + T_OFFSIDES], r2
        stw  [p6 + T_SWITCH], r2
        stw  [p6 + T_RUSH], r2
        addp p6, #T_SIZE
        cmpp p6, #teams + 2 * T_SIZE
        jne  @team
        movf p0, #1
        stp  [teams + T_WAY], p0
        movf p0, #-1
        stp  [teams + T_SIZE + T_WAY], p0
        ; How fast the clock runs.
        ldw  r0, [set_minutes]
        shl  r0, #1
        ext  p0, r0
        addp p0, #half_lengths
        ldw  r0, [p0]
        ext  p1, r0
        itof p1, p1
        movf p0, #45.0 / 60.0
        divf p0, p1
        stp  [clock_rate], p0
        mov  r0, #0
        stw  [match_half], r0
        ldw  r0, [RANDOM]
        and  r0, #1
        stw  [first_kick], r0
        jmp  begin_half

; The stadium, the kits and everybody in them. In: r0 = the sky, r1 = 0 for a small stadium.
; Changes everything.
prepare_people:
        push r0
        push r1
        call choose_kits
        ldp  p4, [teams + T_KIT]
        ldw  r2, [p4 + KIT_FIRST]
        ldw  r3, [p4 + KIT_SECOND]
        pop  r1
        pop  r0
        call set_stadium
        fill_bytes 0, squads, 2 * CLUB_PLAYERS * SQUAD_SIZE
        fill_bytes 0, people, PEOPLE * PERSON_SIZE
        movp p0, #squads
        mov  r2, #32767
@fresh: stw  [p0 + SQUAD_BREATH], r2
        addp p0, #SQUAD_SIZE
        cmpp p0, #squads + 2 * CLUB_PLAYERS * SQUAD_SIZE
        jne  @fresh
        ldw  r0, [career_match]
        ldw  r1, [career_kind]
        and  r0, r1
        jeq  @enter
        call tire_squad
@enter:
        mov  r0, #0
        call enter_team
        mov  r0, #1
        call enter_team
        jmp  enter_referees

; Send the eleven of a team out. In: r0 = its number.
enter_team:
        push r0
        mov  r1, #CLUB_PLAYERS * 2
        mul  p5, r0, r1
        addp p5, #lineups
        mov  r1, #SIDE * PERSON_SIZE
        mul  p7, r0, r1
        addp p7, #people
        mov  r8, #0
@next:  pop  r0
        push r0
        stw  [p7 + P_TEAM], r0
        stw  [p7 + P_SLOT], r8
        mov  r0, #NOBODY
        stw  [p7 + P_MARK], r0
        ldw  r0, [p5]
        push r8
        pushp p5
        call send_player
        popp p5
        pop  r8
        addp p5, #2
        addp p7, #PERSON_SIZE
        add  r8, #1
        cmp  r8, #SIDE
        jne  @next
        pop  r0
        jmp  take_places

enter_referees:
        movp p7, #people + REFEREE * PERSON_SIZE
        mov  r8, #0
@next:  mov  r0, #2
        stw  [p7 + P_TEAM], r0
        stw  [p7 + P_SLOT], r8
        mov  r0, #0
        stw  [p7 + P_SHIRT], r0
        movf p0, #7.5
        stp  [p7 + P_TOP], p0
        push r8
        ldp  p4, [referee_kit]
        mov  r10, #SHIRT_PALETTE + 4
        ldw  r11, [RANDOM]
        and  r11, #15
        mov  r12, #0
        call dress
        pop  r8
        addp p7, #PERSON_SIZE
        add  r8, #1
        cmp  r8, #PEOPLE - REFEREE
        jne  @next
        ret

; A half begins, with a kick-off.
begin_half:
        movf p0, #0
        stp  [match_clock], p0
        mov  r0, #0
        stw  [half_waits], r0
        ldw  r0, [RANDOM]
        and  r0, #1
        add  r0, #1
        ldw  r1, [match_half]
        and  r1, #1
        add  r0, r1
        stw  [added_time], r0
        ldw  r0, [first_kick]
        ldw  r1, [match_half]
        and  r1, #1
        xor  r0, r1
; Kick off next. In: r0 = the team.
kick_off:
        stw  [restart_side], r0
        mov  r0, #KICK_OFF
        stw  [restart_kind], r0
        movp p0, #0
        stp  [restart_x], p0
        stp  [restart_z], p0
        jmp  arrange_restart

        ; Go to another phase.
        .macro go_phase number
        mov  r0, #\number
        call set_phase
        .endm
; In: r0 = the phase. Changes r1.
set_phase:
        stw  [phase], r0
        mov  r1, #0
        stw  [phase_time], r1
        ret

; ---- Every frame of a match

phases: .long play, stopped, ready, joy, replay, introduce, half_time, full_time

match_frame:
        ldw  r0, [phase_time]
        add  r0, #1
        stw  [phase_time], r0
        ldw  r0, [phase]
        shl  r0, #2
        ext  p0, r0
        addp p0, #phases
        ldp  p0, [p0]
        jmp  p0

; Everybody moves, and so does the ball. In: r0 = 1 if people think, 0 if they only go on.
        .var thinking, 2
move_all:
        stw  [thinking], r0
        test r0, r0
        jeq  @move
        mov  r0, #0
        call control_side
        mov  r0, #1
        call control_side
        mov  r0, #0
        call think_side
        mov  r0, #1
        call think_side
        call think_referees
@move:  movp p7, #people
@next:  ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        call move_person
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_TACKLE
        jeq  @tackle
        cmp  r0, #ACT_SLIDE
        jne  @skip
@tackle:
        call tackle
@skip:  addp p7, #PERSON_SIZE
        cmpp p7, #people + PEOPLE * PERSON_SIZE
        jne  @next
        call part_people
        call move_ball
        ldw  r0, [touch_time]
        add  r0, #1
        jeq  @long
        stw  [touch_time], r0
@long:  ; Where a free ball goes from here, every other frame.
        ldw  r0, [ball_owner]
        cmp  r0, #NOBODY
        jne  @done
        ldw  r0, [FRAME]
        and  r0, #1
        jne  find_path
@done:  ret

play:   call run_clock
        mov  r0, #1
        call move_all
        call take_ball
        call ball_noises
        call count_ball
        call tire_people
        ; Out?
        ldw  r0, [in_net]
        test r0, r0
        jne  goal_scored
        ldw  r0, [ball_hold_up]       ; a foul or an offside in this frame
        test r0, r0
        jne  @done
        ldp  p0, [ball_z]
        absf p0
        cmpf p0, #WIDE_HALF + BALL_RADIUS
        jgts out_at_side
        ldp  p0, [ball_x]
        absf p0
        cmpf p0, #LONG_HALF + BALL_RADIUS
        jgts out_at_end
        ; Is the half over?
        jmp  maybe_half
@done:  ret

; Frames with the ball, for the numbers.
count_ball:
        ldw  r0, [side_with_ball]
        record p1, r0, 7, teams
        ldp  p0, [p1 + T_BALL]
        addp p0, #1
        stp  [p1 + T_BALL], p0
        ret

run_clock:
        ldp  p0, [match_clock]
        ldp  p1, [clock_rate]
        addf p0, p1
        stp  [match_clock], p0
        ret

; Is this half over? Not while somebody attacks.
maybe_half:
        call time_is_up
        jne  @done
        ldw  r0, [half_waits]
        add  r0, #1
        stw  [half_waits], r0
        cmp  r0, #900
        jgtu @over
        ldp  p0, [ball_x]
        absf p0
        cmpf p0, #24
        jgts @done
@over:  jmp  end_half
@done:  ret

; Out: Z is set if the time of this half is up. Changes p0 to p2.
time_is_up:
        ldw  r0, [added_time]
        ext  p1, r0
        itof p1, p1
        mulf p1, #60
        ldw  r4, [match_half]
        movf p0, #HALF_SECONDS
        cmp  r4, #2
        jltu @long
        movf p0, #15 * 60
@long:  addf p0, p1
        ldp  p1, [match_clock]
        cmpf p1, p0
        jlts @no
        cmp  r0, r0
        ret
@no:    cmp  r0, #100
        ret

end_half:
        effect sound_long_whistle
        call hold_up
        ldw  r0, [match_half]
        test r0, #1
        jne  @last
        go_phase PHASE_HALF
        ret
@last:  go_phase PHASE_FULL
        ret

; Nothing counts any more until the next kick.
hold_up:
        mov  r0, #1
        stw  [ball_hold_up], r0
        mov  r0, #0
        stw  [may_score], r0
        ret

; ---- Out

; Stop, and start again with something. In: r0 = the kind, r1 = the team that gets the ball,
; p1 and p2 = where. Changes r0 and r1.
stop_for:
        stw  [restart_kind], r0
        stw  [restart_side], r1
        stp  [restart_x], p1
        stp  [restart_z], p2
        call hold_up
        go_phase PHASE_STOP
        ret

out_at_side:
        ldp  p1, [ball_x]
        limit p1, -LONG_HALF + 0.5, LONG_HALF - 0.5
        movf p2, #WIDE_HALF
        ldp  p0, [ball_z]
        cmpf p0, #0
        jges @far
        negf p2
@far:   ldw  r1, [side_with_ball]
        xor  r1, #1
        mov  r0, #THROW_IN
        jmp  stop_for

out_at_end:
        call miss_noise
        ; Whose end is it?
        ldp  p0, [ball_x]
        ldp  p1, [teams + T_WAY]
        mulf p0, p1
        mov  r4, #1                   ; where the first team plays to, the second one defends
        cmpf p0, #0
        jges @end
        mov  r4, #0
@end:   mov  r1, r4
        ldw  r0, [side_with_ball]
        cmp  r0, r1
        jeq  @corner
        ; A goal kick, from the side where the ball went out.
        push r1
        movf p1, #LONG_HALF - 5.5
        movf p2, #7
        call @signs
        pop  r1
        mov  r0, #GOAL_KICK
        jmp  stop_for
@corner:
        xor  r1, #1
        push r1
        record p0, r1, 7, teams
        ldw  r2, [p0 + T_CORNERS]
        add  r2, #1
        stw  [p0 + T_CORNERS], r2
        movf p1, #LONG_HALF - 0.3
        movf p2, #WIDE_HALF - 0.3
        call @signs
        pop  r1
        mov  r0, #CORNER
        jmp  stop_for
; Give p1 and p2 the signs of where the ball is.
@signs: ldp  p0, [ball_x]
        cmpf p0, #0
        jges @right
        negf p1
@right: ldp  p0, [ball_z]
        cmpf p0, #0
        jges @far
        negf p2
@far:   ret

; ---- A moment without play

STOP_FRAMES = 55
        .var stop_frames, 2           ; how long this one takes

stopped:
        call run_clock
        ldw  r0, [phase_time]
        cmp  r0, #2
        jgtu @goes_on
        mov  r1, #STOP_FRAMES
        ldw  r0, [restart_kind]
        cmp  r0, #THROW_IN
        jne  @long
        mov  r1, #24
@long:  ldw  r0, [card_time]
        test r0, r0
        jeq  @set
        mov  r1, #150
@set:   stw  [stop_frames], r1
@goes_on:
        call stand_down
        mov  r0, #0
        call move_all
        call ball_noises
        call show_cards
        ldw  r0, [phase_time]
        ldw  r1, [stop_frames]
        cmp  r0, r1
        jltu @done
        ; The time may be up by now.
        call time_is_up
        jeq  end_half
        jmp  arrange_restart
@done:  ret

; Whoever only runs walks on a little and looks at the ball.
stand_down:
        movp p7, #people
@next:  ldp  p0, [p7 + P_X]
        ldp  p1, [p7 + P_SPEED_X]
        mulf p1, #0.5
        addf p0, p1
        stp  [p7 + P_WANT_X], p0
        ldp  p0, [p7 + P_Z]
        ldp  p1, [p7 + P_SPEED_Z]
        mulf p1, #0.5
        addf p0, p1
        stp  [p7 + P_WANT_Z], p0
        movf p0, #2.5
        stp  [p7 + P_WANT], p0
        addp p7, #PERSON_SIZE
        cmpp p7, #people + PEOPLE * PERSON_SIZE
        jne  @next
        ret

; ---- Everybody in place

NEAR_BALL = 9.3                       ; how far opponents have to be away

; Put the ball down and everybody around it, and wait for the kick. Changes everything.
arrange_restart:
        mov  r0, #0
        stw  [ball_kicked], r0
        stw  [ball_hit], r0
        stw  [card_time], r0
        stw  [excited], r0
        stw  [shot_counts], r0
        call hold_up
        ldp  p0, [restart_x]
        ldp  p1, [restart_z]
        call put_ball
        mov  r0, #NOBODY
        stw  [ball_last], r0
        stw  [ball_before], r0
        stw  [ball_player], r0
        ldw  r0, [restart_side]
        stw  [side_with_ball], r0
        call clear_offside
        ; No kick from before.
        movp p6, #teams
@team:  mov  r0, #WISH_NONE
        stw  [p6 + T_WISH], r0
        addp p6, #T_SIZE
        cmpp p6, #teams + 2 * T_SIZE
        jne  @team
        call find_path
        ldw  r0, [restart_kind]
        cmp  r0, #THROW_IN
        jeq  arrange_throw
        ; Everybody goes on two feet to the place that the formation gives them.
        movp p7, #people
@stand: mov  r0, #ACT_RUN
        stw  [p7 + P_ACTION], r0
        stw  [p7 + P_KICK], r0
        stw  [p7 + P_WAIT], r0
        stw  [p7 + P_RUN], r0
        addp p7, #PERSON_SIZE
        cmpp p7, #people + PEOPLE * PERSON_SIZE
        jne  @stand
        ; Those with the ball go first, so that the others know whom to mark.
        ldw  r0, [restart_side]
        call place_side
        ldw  r0, [restart_side]
        xor  r0, #1
        call place_side
        call choose_taker
        call special_places
        call place_taker
        call face_ball
        call place_referees
        call cut_restart
        go_phase PHASE_READY
        ret

; Everybody of a team to their places at once. In: r0 = the team's number. Changes everything.
place_side:
        push r0
        call think_side
        pop  r0
        record p6, r0, 7, teams
        mov  r1, #SIDE * PERSON_SIZE
        mul  p7, r0, r1
        addp p7, #people
        ; The keeper.
        call keeper_place
        call calm_down
        mov  r8, #SIDE
        jmp  @put
@next:  push r8
        call keep_place
        pop  r8
@put:   ldp  p0, [p7 + P_WANT_X]
        ldp  p1, [p7 + P_WANT_Z]
        call put_person
        addp p7, #PERSON_SIZE
        sub  r8, #1
        jne  @next
        ret

; In: p7 = the person, p0 and p1 = where. They want to be there, too, and stand still. Changes p2.
put_person:
        stp  [p7 + P_X], p0
        stp  [p7 + P_WANT_X], p0
        stp  [p7 + P_Z], p1
        stp  [p7 + P_WANT_Z], p1
        movp p2, #0
        stp  [p7 + P_SPEED_X], p2
        stp  [p7 + P_SPEED_Z], p2
        stp  [p7 + P_Y], p2
        ret

; Who kicks: the keeper, the best shot, the best cross, or whoever is nearest. Changes everything.
choose_taker:
        ldw  r0, [restart_side]
        record p6, r0, 7, teams
        mov  r1, #SIDE
        mul  p1, r0, r1               ; r2 = the first of the team
        ldw  r1, [restart_kind]
        cmp  r1, #GOAL_KICK
        jeq  @take
        ; A striker kicks off.
        cmp  r1, #KICK_OFF
        jne  @best
        add  r2, #SIDE - 1
        jmp  @take
@best:  mov  r9, #P_SHOOT
        cmp  r1, #PENALTY
        jeq  @search
        mov  r9, #P_PASS
@search:
        person_at p7, r2
        mov  r8, #SIDE
        mov  r10, #0                  ; the best number
        mov  r11, r2
@next:  ldw  r0, [p7 + P_SLOT]
        test r0, r0
        jeq  @skip
        ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        ext  p0, r9
        addp p0, p7
        ldw  r0, [p0]
        ; Somebody from the back only if the kick is there.
        cmp  r0, r10
        jleu @skip
        mov  r10, r0
        call find_number
        mov  r11, r0
@skip:  addp p7, #PERSON_SIZE
        sub  r8, #1
        jne  @next
        mov  r2, r11
@take:  ; Sent off? Then the one before.
        person_at p7, r2
        ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jne  @fine
        sub  r2, #1
        jmp  @take
@fine:  stw  [restart_taker], r2
        stw  [p6 + T_CONTROL], r2
        ret

; The taker stands behind the ball and looks where the kick will probably go.
place_taker:
        ldw  r0, [restart_taker]
        person_at p7, r0
        ldw  r0, [p7 + P_TEAM]
        record p6, r0, 7, teams
        ldw  r0, [restart_kind]
        cmp  r0, #KICK_OFF
        jeq  @back
        cmp  r0, #GOAL_KICK
        jeq  @ahead
        ; To the goal. From a corner that is right across.
        ldp  p0, [p6 + T_WAY]
        mulf p0, #LONG_HALF - 9.0
        ldp  p1, [ball_x]
        subf p0, p1
        ldp  p1, [ball_z]
        negf p1
        way_angle r8, p0, p1
        jmp  @angle
@ahead: ldp  p0, [p6 + T_WAY]
        movf p1, #0
        way_angle r8, p0, p1
        jmp  @angle
@back:  ldp  p0, [p6 + T_WAY]
        negf p0
        movf p1, #0.4
        way_angle r8, p0, p1
@angle: stw  [p7 + P_ANGLE], r8
        stw  [aim_angle], r8
        jmp  stand_behind

; In: p7 = the taker, r8 = the angle. Changes p0 to p2.
stand_behind:
        stw  [p7 + P_ANGLE], r8
        sin  p0, r8
        mulf p0, #-0.85
        ldp  p1, [ball_x]
        addf p0, p1
        cos  p1, r8
        mulf p1, #-0.85
        ldp  p2, [ball_z]
        addf p1, p2
        jmp  put_person
        .var aim_angle, 2

; Everybody but the taker looks at the ball.
face_ball:
        movp p7, #people
@next:  call find_number
        ldw  r1, [restart_taker]
        cmp  r0, r1
        jeq  @skip
        ldp  p0, [ball_x]
        ldp  p1, [p7 + P_X]
        subf p0, p1
        ldp  p1, [ball_z]
        ldp  p2, [p7 + P_Z]
        subf p1, p2
        way_angle r0, p0, p1
        stw  [p7 + P_ANGLE], r0
@skip:  addp p7, #PERSON_SIZE
        cmpp p7, #people + PEOPLE * PERSON_SIZE
        jne  @next
        ret

; ---- Places that are different for each kind of kick

special_places:
        ldw  r0, [restart_kind]
        cmp  r0, #KICK_OFF
        jeq  kick_off_places
        cmp  r0, #GOAL_KICK
        jeq  goal_kick_places
        cmp  r0, #PENALTY
        jeq  penalty_places
        cmp  r0, #CORNER
        jeq  box_places
        ; A free kick: near the goal it is like a corner, but with a wall.
        call far_from_goal
        cmpf p0, #38
        jgts keep_away
        call box_places
        call far_from_goal
        cmpf p0, #31
        jgts keep_away
        call build_wall
        call clear_view
        jmp  keep_away

; Nobody of the kicking team stands between the ball and the goal: they offer a short pass to the side.
clear_view:
        movp p4, #@place
        jmp  each_player
@place: ldw  r1, [p7 + P_TEAM]
        ldw  r2, [restart_side]
        cmp  r1, r2
        jne  @done
        ldp  p0, [p7 + P_X]
        ldp  p1, [ball_x]
        subf p0, p1
        ldp  p1, [p7 + P_Z]
        ldp  p2, [ball_z]
        subf p1, p2
        length p2, p0, p1, p3
        cmpf p2, #NEAR_BALL
        jges @done
        ldp  p0, [ball_x]
        movp p1, p5
        mulf p1, #2
        subf p0, p1
        ldw  r2, [p7 + P_SLOT]
        ext  p1, r2
        itof p1, p1
        mulf p1, #0.8
        addf p1, #4
        ldp  p2, [ball_z]
        cmpf p2, #0
        jlts @near
        negf p1
@near:  addf p1, p2
        jmp  put_person
@done:  ret

; How far the ball is from the goal that the kicking team plays to. Out: p0. Changes p1 to p3.
far_from_goal:
        ldw  r0, [restart_side]
        record p1, r0, 7, teams
        ldp  p1, [p1 + T_WAY]
        mulf p1, #LONG_HALF
        ldp  p2, [ball_x]
        subf p1, p2
        ldp  p2, [ball_z]
        length p0, p1, p2, p3
        ret

; Run something for every player. In: p4 = the routine, which gets p7, p6 = the team and p5 = its way, and
; preserves those and p4.
each_player:
        movp p7, #people
@next:  ldw  r0, [p7 + P_TEAM]
        record p6, r0, 7, teams
        ldp  p5, [p6 + T_WAY]
        ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        call p4
@skip:  addp p7, #PERSON_SIZE
        cmpp p7, #people + PLAYERS * PERSON_SIZE
        jne  @next
        ret

; All in their own half, and nobody of the other team in the circle.
kick_off_places:
        movp p4, #@place
        jmp  each_player
@place: ldw  r0, [p7 + P_SLOT]
        test r0, r0
        jeq  @done
        ldp  p0, [p7 + P_HOME_X]
        mulf p0, #15.5
        subf p0, #19
        ldp  p1, [p7 + P_HOME_Z]
        mulf p1, #27
        ldw  r4, [p7 + P_TEAM]
        ldw  r5, [restart_side]
        cmp  r4, r5
        jne  @other
        ; The one before the last helps with the kick.
        ldw  r4, [p7 + P_SLOT]
        cmp  r4, #SIDE - 2
        jne  @turn
        movf p0, #-4.5
        movf p1, #2
        jmp  @turn
@other: ; Out of the circle.
        square p2, p0, p1, p3
        cmpf p2, #100
        jges @turn
        subf p0, #7
@turn:  mulf p0, p5
        mulf p1, p5
        jmp  put_person
@done:  ret

; Before a goal kick the opponents go well back, so that a short one is safe.
GOAL_KICK_LINE = 22.0
goal_kick_places:
        movp p4, #@place
        jmp  each_player
@place: ldw  r1, [p7 + P_TEAM]
        ldw  r2, [restart_side]
        cmp  r1, r2
        jeq  @done
        ldw  r0, [p7 + P_SLOT]
        test r0, r0
        jeq  @done
        ldp  p0, [p7 + P_X]
        mulf p0, p5
        cmpf p0, #GOAL_KICK_LINE
        jles @done
        movf p0, #GOAL_KICK_LINE
        mulf p0, p5
        ldp  p1, [p7 + P_Z]
        jmp  put_person
@done:  ret

; Everybody but two out of the box and away from the spot.
penalty_places:
        movp p4, #@place
        jmp  each_player
@place: ldw  r0, [p7 + P_SLOT]
        ldw  r1, [p7 + P_TEAM]
        ldw  r2, [restart_side]
        test r0, r0
        jne  @field
        cmp  r1, r2
        jeq  @done
        ; The keeper stands on the line.
        movp p0, p5
        mulf p0, #-LONG_HALF + 0.3
        movf p1, #0
        jmp  put_person
@field: ; Along the edge of the box, the two teams mixed.
        mov  r3, #SIDE - 1
        sub  r3, r0
        shl  r3, #1
        add  r3, r1
        exts p1, r3
        itof p1, p1
        subf p1, #9
        mulf p1, #1.9                 ; across
        movp p0, p1
        absf p0
        mulf p0, #0.28
        addf p0, #LONG_HALF - BOX_DEEP - 5.0
        subf p0, #2.6
        ldw  r4, [p7 + P_TEAM]
        ldw  r5, [restart_side]
        cmp  r4, r5
        jeq  @way
        negf p0
@way:   mulf p0, p5
        jmp  put_person
@done:  ret

; Before a corner or a free kick from the side: the tall ones into the box, each with a guard.
box_places:
        movp p4, #@place
        jmp  each_player
@place: ldw  r0, [p7 + P_SLOT]
        test r0, r0
        jeq  @done
        ldw  r1, [p7 + P_TEAM]
        ldw  r2, [restart_side]
        ; From the front to the back: strikers first.
        mov  r3, #SIDE - 1
        sub  r3, r0
        cmp  r1, r2
        jne  @guard
        cmp  r3, #7
        jgeu @done                    ; three stay back
        call @spot
        jmp  @put
@guard: ; Who guards counts from the back.
        mov  r3, r0
        sub  r3, #1
        cmp  r3, #8
        jgeu @done                    ; two stay in front
        call @spot
        addf p0, #1.1                 ; between them and the goal
        mulf p1, #0.92
        negf p0                       ; the other way is their own goal
        negf p1
@put:   ; A little at random.
        mulf p0, p5
        mulf p1, p5
        random_side p2, r4
        mulf p2, #0.5
        addf p0, p2
        random_side p2, r4
        mulf p2, #0.8
        addf p1, p2
        jmp  put_person
@done:  ret
; Out: p0 and p1 = spot r3 in the box, along the way of the kicking team.
@spot:  shl  r3, #3
        ext  p1, r3
        addp p1, #box_spots
        ldp  p0, [p1]
        ldp  p1, [p1 + 4]
        ret
box_spots:
        .float 45.5, -1.5, 44.0, 3.0, 42.0, -5.0, 40.5, 1.0, 46.5, 5.5, 38.5, -2.0, 34.0, 6.0, 33.0, -8.0

; Four in a row between the ball and the goal.
build_wall:
        ldw  r0, [restart_side]
        xor  r0, #1
        mov  r1, #SIDE * PERSON_SIZE
        mul  p7, r0, r1
        addp p7, #people + 5 * PERSON_SIZE
        ; The way from the ball to the goal, one meter long.
        record p6, r0, 7, teams
        ldp  p4, [p6 + T_WAY]
        mulf p4, #-LONG_HALF
        ldp  p0, [ball_x]
        subf p4, p0
        ldp  p5, [ball_z]
        negf p5
        length p0, p4, p5, p1
        divf p4, p0
        divf p5, p0
        movf p3, #-0.93               ; how far each is to the side
@next:  ldp  p0, [ball_x]
        movp p2, p4
        mulf p2, #NEAR_BALL + 0.05
        addf p0, p2
        movp p2, p5
        mulf p2, p3
        addf p0, p2
        ldp  p1, [ball_z]
        movp p2, p5
        mulf p2, #NEAR_BALL + 0.05
        addf p1, p2
        movp p2, p4
        mulf p2, p3
        subf p1, p2
        call put_person
        addp p7, #PERSON_SIZE
        addf p3, #0.62
        cmpf p3, #1
        jlts @next
        ret

; Opponents who are too near go away from the ball.
keep_away:
        movp p4, #@place
        jmp  each_player
@place: ldw  r1, [p7 + P_TEAM]
        ldw  r2, [restart_side]
        cmp  r1, r2
        jeq  @done
        ldp  p0, [p7 + P_X]
        ldp  p1, [ball_x]
        subf p0, p1
        ldp  p1, [p7 + P_Z]
        ldp  p2, [ball_z]
        subf p1, p2
        length p2, p0, p1, p3
        cmpf p2, #NEAR_BALL
        jges @done
        cmpf p2, #0.5
        jges @push
        movp p0, p5
        negf p0
        movf p1, #0
        movf p2, #1
@push:  movf p3, #NEAR_BALL
        divf p3, p2
        mulf p0, p3
        mulf p1, p3
        ldp  p2, [ball_x]
        addf p0, p2
        limit p0, -LONG_HALF + 0.3, LONG_HALF - 0.3
        ldp  p2, [ball_z]
        addf p1, p2
        limit p1, -WIDE_HALF + 0.3, WIDE_HALF - 0.3
        jmp  put_person
@done:  ret
