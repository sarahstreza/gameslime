; The last seconds of a match, kept in memory, and showing a goal once more.
;
; Every frame is kept for as long as the ring has room: for the ball its place, and for each person their
; place, their angle and the frame of their move. From that the bodies move just as they did.

KEPT_FRAMES = 400
KEPT_BALL   = 8                       ; x, y and z in 256ths of a meter, and how it is turned
KEPT_PERSON = 8                       ; x and z the same way, the angle, the move and its frame
KEPT_SIZE   = KEPT_BALL + PEOPLE * KEPT_PERSON
        .var kept, KEPT_FRAMES * KEPT_SIZE
        .var kept_next, 2             ; where the next frame goes
        .var kept_count, 2            ; how many there are

        ; A distance in p0 as a word, and back.
        .macro pack_word to
        mulf p0, #256
        ftoi p0, p0
        stw  [p5 + \to], r0
        .endm
        .macro unpack_word field
        ldw  r0, [p5 + \field]
        exts p0, r0
        itof p0, p0
        mulf p0, #1.0 / 256.0
        .endm

; Keep this frame, except what comes after a goal, or in a replay. Changes everything.
KEPT_AFTER = 45
keep_frame:
        ldw  r0, [phase]
        cmp  r0, #PHASE_REPLAY
        jeq  @not
        cmp  r0, #PHASE_GOAL
        jne  @keep
        ldw  r0, [phase_time]
        cmp  r0, #KEPT_AFTER
        jltu @keep
@not:   ret
@keep:
        ldw  r0, [kept_next]
        mov  r1, #KEPT_SIZE
        mul  p5, r0, r1
        addp p5, #kept
        add  r0, #1
        cmp  r0, #KEPT_FRAMES
        jltu @room
        mov  r0, #0
@room:  stw  [kept_next], r0
        ldw  r0, [kept_count]
        cmp  r0, #KEPT_FRAMES
        jgeu @full
        add  r0, #1
        stw  [kept_count], r0
@full:  ldp  p0, [ball_x]
        pack_word 0
        ldp  p0, [ball_y]
        pack_word 2
        ldp  p0, [ball_z]
        pack_word 4
        ldw  r0, [ball_turn]
        stw  [p5 + 6], r0
        addp p5, #KEPT_BALL
        movp p7, #people
@next:  ldp  p0, [p7 + P_X]
        pack_word 0
        ldp  p0, [p7 + P_Z]
        pack_word 2
        ldw  r0, [p7 + P_ANGLE]
        stw  [p5 + 4], r0
        ldw  r0, [p7 + P_MOVE]
        ldw  r1, [p7 + P_POSE]
        ldw  r2, [p7 + P_CARDS]
        cmp  r2, #2
        jne  @there
        mov  r0, #GONE_MOVE
@there: stb  [p5 + 6], r0
        stb  [p5 + 7], r1
        addp p5, #KEPT_PERSON
        addp p7, #PERSON_SIZE
        cmpp p7, #people + PEOPLE * PERSON_SIZE
        jne  @next
        ret
GONE_MOVE = 255

; Put the ball and everybody where they were. In: r0 = how many frames ago. Changes everything.
show_frame:
        ldw  r1, [kept_next]
        sub  r1, r0
        jges @inside
        add  r1, #KEPT_FRAMES
@inside:
        mov  r0, #KEPT_SIZE
        mul  p5, r1, r0
        addp p5, #kept
        unpack_word 0
        stp  [ball_x], p0
        unpack_word 2
        stp  [ball_y], p0
        unpack_word 4
        stp  [ball_z], p0
        ldw  r0, [p5 + 6]
        stw  [ball_turn], r0
        addp p5, #KEPT_BALL
        movp p7, #people
@next:  unpack_word 0
        stp  [p7 + P_X], p0
        unpack_word 2
        stp  [p7 + P_Z], p0
        ldw  r0, [p5 + 4]
        stw  [p7 + P_ANGLE], r0
        ldb  r0, [p5 + 6]
        ldb  r1, [p5 + 7]
        cmp  r0, #GONE_MOVE
        jeq  @gone
        stw  [p7 + P_MOVE], r0
        pushp p5
        call take_pose
        popp p5
@gone:  addp p5, #KEPT_PERSON
        addp p7, #PERSON_SIZE
        cmpp p7, #people + PEOPLE * PERSON_SIZE
        jne  @next
        ret

; ---- The replay of a goal

REPLAY_FROM = 300                     ; how many frames before the last one that was kept it begins,
REPLAY_SLOW = 120                     ; and from where on it is half as fast
        .var replay_at, 2             ; how many frames ago the one is that is shown
        .var replay_half, 2
        .var replay_view, 2           ; where the camera is: 0 to 2

begin_replay:
        ldw  r0, [kept_count]
        cmp  r0, #REPLAY_FROM
        jleu @from
        mov  r0, #REPLAY_FROM
@from:  stw  [replay_at], r0
        ldw  r0, [RANDOM]
        mov  r1, #3
        ext  p1, r0
        mod  r0, p1, r1
        stw  [replay_view], r0
        mov  r0, #0
        stw  [replay_half], r0
        stw  [hide_ball], r0
        call begin_wipe
        ldw  r0, [replay_at]
        call show_frame
        call replay_camera
        jmp  cut_camera

replay: ldw  r0, [replay_at]
        call show_frame
        call replay_camera
        ldw  r0, [replay_at]
        cmp  r0, #REPLAY_SLOW
        jgeu @step
        ldw  r1, [replay_half]
        xor  r1, #1
        stw  [replay_half], r1
        jne  @same
@step:  sub  r0, #1
        stw  [replay_at], r0
@same:  cmp  r0, #1
        jles @over
        ldw  r1, [phase_time]
        cmp  r1, #20
        jltu @done
        call pressed_any
        jeq  @done
@over:  mov  r0, #0
        stw  [kept_count], r0
        call begin_wipe
        ldw  r0, [restart_side]
        call time_is_up
        jeq  end_half
        ldw  r0, [restart_side]
        jmp  kick_off
@done:  ret

; Three ways to look at a goal: from behind it, from the side near the grass, and from above.
replay_camera:
        ldp  p0, [ball_x]
        ldp  p1, [ball_z]
        mulf p1, #0.8
        stp  [look_want + LOOK_X], p0
        stp  [look_want + LOOK_Z], p1
        movf p1, #1.0
        stp  [look_want + LOOK_Y], p1
        ldw  r2, [replay_view]
        mov  r3, #16
        mul  p2, r2, r3
        addp p2, #replay_views
        ldp  p0, [p2]
        stp  [look_want + LOOK_FAR], p0
        ldp  p0, [p2 + 4]
        stp  [look_want + LOOK_ZOOM], p0
        ldw  r0, [p2 + 8]
        stw  [look_want + LOOK_PITCH], r0
        ; Which goal? The angles are for the right one.
        ldw  r0, [p2 + 10]
        ldw  r1, [in_net]
        cmp  r1, #2
        jne  @right
        neg  r0
@right: stw  [look_want + LOOK_TURN], r0
        ldp  p0, [p2 + 12]
        stp  [look_ease], p0
        ret
replay_views:
        .float 15.0, 300.0
        .word $F500, $B000
        .float 0.1
        .float 20.0, 420.0
        .word $FA00, $0C00
        .float 0.12
        .float 24.0, 330.0
        .word $EC00, $5800
        .float 0.1
