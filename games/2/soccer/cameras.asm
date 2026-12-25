; Where the camera is during a match.

CAMERAS = 4
camera_names: .long camera_tv, camera_near, camera_high, camera_end
camera_tv:   .byte "TV", 0
camera_near: .byte "NEAR", 0
camera_high: .byte "HIGH", 0
camera_end:  .byte "BEHIND", 0
; For each: how far away it is, how much it enlarges, how it is tilted and turned.
camera_views:
        .float 60.0, 660.0
        .word $F180, 0
        .float 46.0, 640.0
        .word $F200, 0
        .float 78.0, 690.0
        .word $EC00, 0
        .float 30.0, 330.0
        .word $EA00, $4000

        .var keep_view, 2             ; frames for which the camera only glides back to its place

; Aim for what this frame should show. Changes everything.
direct_camera:
        ldw  r0, [phase]
        cmp  r0, #PHASE_REPLAY
        jeq  @done                    ; the replay has its own
        cmp  r0, #PHASE_GOAL
        jeq  joy_camera
        cmp  r0, #PHASE_INTRO
        jeq  intro_camera
        cmp  r0, #PHASE_READY
        jne  play_camera
        ldw  r0, [restart_kind]
        cmp  r0, #KICK_OFF
        jeq  play_camera
        cmp  r0, #THROW_IN
        jeq  play_camera
        ; The console's own kicks only when the goal is near.
        ldw  r0, [restart_side]
        record p6, r0, 7, teams
        ldp  p0, [p6 + T_PAD]
        cmpp p0, #0
        jne  taker_camera
        ldw  r0, [restart_kind]
        cmp  r0, #GOAL_KICK
        jeq  play_camera
        call far_from_goal
        cmpf p0, #36
        jgts play_camera
        jmp  taker_camera
@done:  ret

; Follow the ball from the side, a little ahead of it. While somebody runs with it, follow them: the ball jumps
; ahead of their feet and waits for them again with every other step, and the camera would lurch with it.
play_camera:
        ldw  r0, [set_camera]
        mov  r1, #12
        mul  p5, r0, r1
        addp p5, #camera_views
        ldp  p0, [p5]
        stp  [look_want + LOOK_FAR], p0
        ldp  p0, [p5 + 4]
        stp  [look_want + LOOK_ZOOM], p0
        ldw  r0, [p5 + 8]
        stw  [look_want + LOOK_PITCH], r0
        ldw  r1, [p5 + 10]
        test r1, r1
        jeq  @turned
        ; Behind the team with the pad.
        ldp  p0, [teams + T_WAY]
        ldp  p1, [teams + T_PAD]
        cmpp p1, #0
        jne  @team
        negf p0
@team:  cmpf p0, #0
        jges @turned
        mov  r1, #$C000
@turned:
        stw  [look_want + LOOK_TURN], r1
        movp p6, #ball_x
        movp p7, #ball_speed_x
        ldw  r0, [ball_owner]
        cmp  r0, #NOBODY
        jeq  @free
        person_at p6, r0
        movp p7, p6
        addp p7, #P_SPEED_X
@free:  ldp  p4, [p6]
        ldp  p0, [p7]
        mulf p0, #0.32
        limit p0, -5.0, 5.0
        addf p4, p0
        ldp  p5, [p6 + P_Z]           ; the ball has its numbers in the same order as a person
        ldp  p0, [p7 + P_SPEED_Z - P_SPEED_X]
        mulf p0, #0.2
        limit p0, -3.0, 3.0
        addf p5, p0
        ; The side with the ball sees more of what is ahead.
        ldw  r0, [side_with_ball]
        record p1, r0, 7, teams
        ldp  p0, [p1 + T_WAY]
        mulf p0, #2.5
        addf p4, p0
        limit p4, -42.0, 42.0
        limit p5, -25.0, 26.0
        stp  [look_want + LOOK_X], p4
        stp  [look_want + LOOK_Z], p5
        movf p0, #0.8
        stp  [look_want + LOOK_Y], p0
        movf p0, #0.07
        stp  [look_ease], p0
        ret

; From behind the taker.
taker_camera:
        ldw  r0, [restart_taker]
        person_at p7, r0
        ldw  r7, [p7 + P_ANGLE]
        stw  [look_want + LOOK_TURN], r7
        sin  p0, r7
        mulf p0, #6
        ldp  p1, [ball_x]
        addf p0, p1
        stp  [look_want + LOOK_X], p0
        cos  p0, r7
        mulf p0, #6
        ldp  p1, [ball_z]
        addf p0, p1
        stp  [look_want + LOOK_Z], p0
        movf p0, #1.0
        stp  [look_want + LOOK_Y], p0
        movf p0, #17.0
        stp  [look_want + LOOK_FAR], p0
        movf p0, #330
        stp  [look_want + LOOK_ZOOM], p0
        mov  r0, #$F600
        ldw  r1, [restart_kind]
        cmp  r1, #CORNER
        jne  @tilt
        mov  r0, #$F300
@tilt:  stw  [look_want + LOOK_PITCH], r0
        movf p0, #0.2
        stp  [look_ease], p0
        ret

; Around the scorer.
JOY_SHOWN = 66                        ; the frame when the camera goes there
joy_camera:
        ldw  r0, [phase_time]
        cmp  r0, #JOY_SHOWN
        jltu play_camera
        ldw  r0, [scorer]
        person_at p7, r0
        ldp  p0, [p7 + P_X]
        stp  [look_want + LOOK_X], p0
        ldp  p0, [p7 + P_Z]
        stp  [look_want + LOOK_Z], p0
        movf p0, #1.05
        stp  [look_want + LOOK_Y], p0
        movf p0, #8
        stp  [look_want + LOOK_FAR], p0
        movf p0, #330
        stp  [look_want + LOOK_ZOOM], p0
        mov  r0, #$FB00
        stw  [look_want + LOOK_PITCH], r0
        ; From the corner that they run to, slowly going around.
        ldw  r1, [phase_time]
        mov  r2, #30
        mul  p1, r1, r2               ; r2 = how far
        mov  r4, #$A000 - $1000
        ldp  p0, [p7 + P_Z]
        cmpf p0, #0
        jges @side
        mov  r4, #$E000 + $1000
        neg  r2
@side:  add  r4, r2
        ldp  p0, [p7 + P_X]
        cmpf p0, #0
        jges @turn
        neg  r4
@turn:  stw  [look_want + LOOK_TURN], r4
        movf p0, #0.16
        stp  [look_ease], p0
        ldw  r0, [phase_time]
        cmp  r0, #JOY_SHOWN
        jeq  cut_camera
        ret

; Everything has moved elsewhere at once, and so does the camera.
cut_restart:
        go_phase PHASE_READY
        call direct_camera
        call cut_camera
        ldw  r0, [restart_kind]
        cmp  r0, #KICK_OFF
        jeq  @done
        jmp  begin_wipe
@done:  ret

; ---- The change from one place to another: the picture comes back out of the dark

        .var wipe_time, 2
WIPE_FRAMES = 16
begin_wipe:
        mov  r0, #WIPE_FRAMES
        stw  [wipe_time], r0
        ret

; Once a frame. Changes r0 and r1.
show_wipe:
        ldw  r0, [wipe_time]
        test r0, r0
        jeq  @clear
        sub  r0, #1
        stw  [wipe_time], r0
        mov  r1, #WIPE_FRAMES
        sub  r1, r0
        shl  r1, #4
        stw  [LAYER1_ALPHA], r1
        mov  r0, #MODE_DIRECT | BLEND_MIX
        stw  [LAYER1_MODE], r0
        ret
@clear: mov  r0, #MODE_DIRECT
        stw  [LAYER1_MODE], r0
        ret
