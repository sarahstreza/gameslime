; The ball: how it flies, bounces and rolls, how it follows the feet of whoever has it, and drawing it.

BALL_RADIUS = 0.11
GRAVITY     = 9.81
AIR         = 0.011                   ; how much of its speed the air takes, for each meter
GRASS_DRAG  = 2.4                     ; meters per second that rolling costs each second
BOUNCE      = 0.58

LONG_HALF   = 52.5                    ; half of the pitch, along and across
WIDE_HALF   = 34.0
GOAL_HALF   = 3.66
GOAL_TALL   = 2.44
GOAL_DEEP   = 2.1
BOX_DEEP    = 16.5
BOX_HALF    = 20.16

        .var ball_x, 4                ; where it is
        .var ball_y, 4
        .var ball_z, 4
        .var ball_speed_x, 4          ; meters per second
        .var ball_speed_y, 4
        .var ball_speed_z, 4
        .var ball_curl, 4             ; how fast its way bends, in radians per second
        .var ball_owner, 2            ; who has it, or NOBODY
        .var ball_last, 2             ; who touched it last
        .var ball_to, 2               ; whom the last pass was for, or NOBODY
        .var ball_held, 2             ; 1 while it is in somebody's hands
        .var ball_turn, 2             ; how it is turned, for its looks
        .var ball_heading, 2
        .var in_net, 2                ; 1 or 2 once it is in the right or the left goal
        .var ball_hit, 2              ; what it hit in this frame: HIT_
        .var ball_free, 2             ; frames since anybody had it

HIT_POST  = 1
HIT_NET   = 2
HIT_GRASS = 4
HIT_BOARD = 8

; Put the ball somewhere, at rest. In: p0 = x, p1 = z.
put_ball:
        stp  [ball_x], p0
        stp  [ball_z], p1
        movf p0, #BALL_RADIUS
        stp  [ball_y], p0
        movf p0, #0
        stp  [ball_speed_x], p0
        stp  [ball_speed_y], p0
        stp  [ball_speed_z], p0
        stp  [ball_curl], p0
        mov  r0, #NOBODY
        stw  [ball_owner], r0
        stw  [ball_to], r0
        mov  r0, #0
        stw  [ball_held], r0
        stw  [in_net], r0
        stw  [ball_free], r0
        ret

; One frame of the ball. Changes everything but p7.
move_ball:
        pushp p7
        mov  r0, #0
        stw  [ball_hit], r0
        ldw  r0, [ball_owner]
        cmp  r0, #NOBODY
        jeq  @free
        mov  r1, #0
        stw  [ball_free], r1
        record p7, r0, 7, people
        ldw  r0, [ball_held]
        test r0, r0
        jne  @hands
        call follow_feet
        jmp  @done
@hands: call follow_hands
        jmp  @done
@free:  ldw  r0, [ball_free]
        add  r0, #1
        jeq  @long
        stw  [ball_free], r0
@long:  call fly
@done:  popp p7
        jmp  roll_ball

; ---- At the feet of p7

; The ball runs ahead of the feet, farther in a sprint, and comes back with every other step.
follow_feet:
        ldp  p4, [p7 + P_SPEED_X]
        ldp  p5, [p7 + P_SPEED_Z]
        length p6, p4, p5, p0
        ldw  r0, [p7 + P_PHASE]
        shl  r0, #1
        sin  p0, r0
        addf p0, #1.6
        mulf p0, #0.036
        mulf p0, p6
        addf p0, #0.48                ; how far ahead
        ldw  r7, [p7 + P_ANGLE]
        sin  p1, r7
        mulf p1, p0
        cos  p2, r7
        mulf p2, p0
        ldp  p3, [p7 + P_X]
        addf p1, p3
        ldp  p3, [p7 + P_Z]
        addf p2, p3
        ; It goes a quarter of the way there, and as far as the feet went.
        .macro follow place, speed, target, feet
        movp p3, \feet
        mulf p3, #STEP
        ldp  p0, [\place]
        addf p3, p0                   ; where it would be
        subf \target, p3
        mulf \target, #0.28
        addf p3, \target
        stp  [\place], p3
        subf p3, p0
        mulf p3, #60
        stp  [\speed], p3
        .endm
        follow ball_x, ball_speed_x, p1, p4
        follow ball_z, ball_speed_z, p2, p5
        ; Down to the grass.
        ldp  p0, [ball_y]
        subf p0, #BALL_RADIUS
        mulf p0, #0.8
        addf p0, #BALL_RADIUS
        stp  [ball_y], p0
        movf p0, #0
        stp  [ball_speed_y], p0
        stp  [ball_curl], p0
        ret

; In the hands of p7: before the chest, or above the head for a throw-in.
follow_hands:
        movf p4, #0.34                ; ahead
        movf p5, #1.12                ; up
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_HOLD_UP
        jeq  @above
        cmp  r0, #ACT_THROW
        jeq  @above
        cmp  r0, #ACT_DIVE
        jeq  @lying
        cmp  r0, #ACT_LOW
        jne  @go
@lying: ; At the end of stretched arms, until the keeper gets up.
        ldw  r0, [p7 + P_TIME]
        cmp  r0, #56
        jgeu @go
        movf p4, #0.2
        movf p5, #0.25
        jmp  @go
@above: movf p4, #0.05
        movf p5, #2.05
@go:    ldw  r7, [p7 + P_ANGLE]
        sin  p1, r7
        mulf p1, p4
        cos  p2, r7
        mulf p2, p4
        .macro into_hands place, person, amount
        ldp  p0, [p7 + \person]
        addf \amount, p0
        ldp  p0, [\place]
        subf \amount, p0
        mulf \amount, #0.4
        addf p0, \amount
        stp  [\place], p0
        .endm
        into_hands ball_x, P_X, p1
        into_hands ball_z, P_Z, p2
        into_hands ball_y, P_Y, p5
        ldp  p0, [p7 + P_SPEED_X]
        stp  [ball_speed_x], p0
        ldp  p0, [p7 + P_SPEED_Z]
        stp  [ball_speed_z], p0
        movf p0, #0
        stp  [ball_speed_y], p0
        stp  [ball_curl], p0
        ret

; ---- In the air and on the grass

fly:    ldp  p4, [ball_speed_x]
        ldp  p5, [ball_speed_y]
        ldp  p6, [ball_speed_z]
        ; Its way bends to the side.
        ldp  p3, [ball_curl]
        mulf p3, #STEP
        movp p0, p6
        mulf p0, p3
        movp p1, p4
        mulf p1, p3
        addf p4, p0
        subf p6, p1
        ldp  p3, [ball_curl]
        mulf p3, #0.985
        stp  [ball_curl], p3
        ; The air holds it back, the more so the faster it is.
        length p0, p4, p6, p1
        absf p5
        addf p0, p5
        ldp  p5, [ball_speed_y]
        mulf p0, #-AIR * STEP
        addf p0, #1
        mulf p4, p0
        mulf p5, p0
        mulf p6, p0
        ; Falling, or rolling.
        ldp  p1, [ball_y]
        cmpf p1, #BALL_RADIUS + 0.01
        jgts @air
        cmpf p5, #0.5
        jgts @air
        length p0, p4, p6, p1
        movf p2, #GRASS_DRAG * STEP
        cmpf p0, p2
        jgts @rolls
        movf p4, #0
        movf p6, #0
        jmp  @move
@rolls: movp p1, p2
        divf p1, p0
        negf p1
        addf p1, #1
        mulf p4, p1
        mulf p6, p1
        jmp  @move
@air:   subf p5, #GRAVITY * STEP
@move:  stp  [ball_speed_x], p4
        stp  [ball_speed_y], p5
        stp  [ball_speed_z], p6
        ; Near a goal in four small steps, so that it cannot jump through a post.
        ldp  p0, [ball_x]
        absf p0
        cmpf p0, #LONG_HALF - 2.0
        jgts @small
        movf p7, #STEP
        call step_ball
        ret
@small: mov  r8, #4                   ; p4 is in memory again
@again: movf p7, #STEP / 4.0
        call step_ball
        call hit_goal
        sub  r8, #1
        jne  @again
        ret

; Go on for the time in p7, and bounce. Changes p0 to p3.
step_ball:
        .macro step_on place, speed
        ldp  p0, [\speed]
        mulf p0, p7
        ldp  p1, [\place]
        addf p1, p0
        stp  [\place], p1
        .endm
        step_on ball_x, ball_speed_x
        step_on ball_z, ball_speed_z
        step_on ball_y, ball_speed_y
        cmpf p1, #BALL_RADIUS
        jgts @boards
        movf p1, #BALL_RADIUS
        stp  [ball_y], p1
        ldp  p0, [ball_speed_y]
        cmpf p0, #-0.9
        jgts @flat
        mulf p0, #-BOUNCE
        stp  [ball_speed_y], p0
        ldp  p0, [ball_speed_x]
        mulf p0, #0.86
        stp  [ball_speed_x], p0
        ldp  p0, [ball_speed_z]
        mulf p0, #0.86
        stp  [ball_speed_z], p0
        ldw  r0, [ball_hit]
        or   r0, #HIT_GRASS
        stw  [ball_hit], r0
        jmp  @boards
@flat:  movf p0, #0
        stp  [ball_speed_y], p0
@boards:
        ; The boards around the pitch, and behind them the wall of the stands.
        .macro board place, speed, far, wall
        ldp  p0, [\place]
        movp p1, p0
        absf p1
        cmpf p1, #\far
        jlts @inside
        ldp  p2, [ball_y]
        cmpf p1, #\far + 0.7
        jgts @behind                  ; it is over them
        cmpf p2, #1.05
        jgts @inside
        movf p3, #\far - 0.02
        jmp  @back
@behind:
        cmpf p1, #\wall
        jlts @inside
        movf p3, #\wall - 0.02
@back:  cmpf p0, #0
        jges @side
        negf p3
@side:  stp  [\place], p3
        ldp  p0, [\speed]
        mulf p0, #-0.35
        stp  [\speed], p0
        ldw  r0, [ball_hit]
        or   r0, #HIT_BOARD
        stw  [ball_hit], r0
@inside:
        .endm
        board ball_x, ball_speed_x, 57.4, 69.5
        board ball_z, ball_speed_z, 38.9, 49.5
        ret

; The posts, the bar and the net of the goal where the ball is.
POST_WIDE = 0.18                      ; of a post and the ball together
hit_goal:
        ldw  r0, [in_net]
        test r0, r0
        jne  hold_in_net
        ldp  p0, [ball_x]
        absf p0
        subf p0, #LONG_HALF + 0.06    ; p0 = how far it is behind the posts
        ldp  p1, [ball_z]
        absf p1
        ldp  p2, [ball_y]
        ; A post.
        cmpf p2, #GOAL_TALL + 0.1
        jgts @over
        movp p3, p1
        subf p3, #GOAL_HALF + 0.06
        pushp p4
        pushp p5
        movp p4, p0
        mulf p4, p4
        movp p5, p3
        mulf p5, p5
        addf p4, p5
        cmpf p4, #POST_WIDE * POST_WIDE
        jges @no_post
        ; Turn the speed around along the way from the post to the ball.
        sqrt p4, p4
        cmpf p4, #0.02
        jlts @no_post
        divf p0, p4                   ; along x, away from the middle
        divf p3, p4
        ldp  p4, [ball_x]
        cmpf p4, #0
        jges @right
        negf p0
@right: ldp  p4, [ball_z]
        cmpf p4, #0
        jges @far
        negf p3
@far:   ldp  p4, [ball_speed_x]
        mulf p4, p0
        ldp  p5, [ball_speed_z]
        mulf p5, p3
        addf p4, p5                   ; how fast it goes away from the post
        cmpf p4, #0
        jges @no_post
        mulf p4, #-1.7
        mulf p0, p4
        mulf p3, p4
        ldp  p4, [ball_speed_x]
        addf p4, p0
        stp  [ball_speed_x], p4
        ldp  p4, [ball_speed_z]
        addf p4, p3
        stp  [ball_speed_z], p4
        popp p5
        popp p4
        jmp  @clang
@no_post:
        popp p5
        popp p4
@over:  ; The bar.
        cmpf p1, #GOAL_HALF
        jgts @done
        ldp  p0, [ball_x]
        absf p0
        subf p0, #LONG_HALF + 0.06
        movp p3, p2
        subf p3, #GOAL_TALL + 0.06
        pushp p4
        pushp p5
        movp p4, p0
        mulf p4, p4
        movp p5, p3
        mulf p5, p5
        addf p4, p5
        cmpf p4, #POST_WIDE * POST_WIDE
        jges @no_bar
        sqrt p4, p4
        cmpf p4, #0.02
        jlts @no_bar
        divf p0, p4
        divf p3, p4
        ldp  p4, [ball_x]
        cmpf p4, #0
        jges @right_bar
        negf p0
@right_bar:
        ldp  p4, [ball_speed_x]
        mulf p4, p0
        ldp  p5, [ball_speed_y]
        mulf p5, p3
        addf p4, p5
        cmpf p4, #0
        jges @no_bar
        mulf p4, #-1.7
        mulf p0, p4
        mulf p3, p4
        ldp  p4, [ball_speed_x]
        addf p4, p0
        stp  [ball_speed_x], p4
        ldp  p4, [ball_speed_y]
        addf p4, p3
        stp  [ball_speed_y], p4
        popp p5
        popp p4
@clang: ldw  r0, [ball_hit]
        or   r0, #HIT_POST
        stw  [ball_hit], r0
        ret
@no_bar:
        popp p5
        popp p4
        ; Behind the line and between the posts it is in. That is for good.
        cmpf p2, #GOAL_TALL
        jgts @done
        ldp  p0, [ball_x]
        movp p3, p0
        absf p3
        cmpf p3, #LONG_HALF + BALL_RADIUS
        jles @done
        cmpf p3, #LONG_HALF + GOAL_DEEP
        jgts @done                    ; it came from behind
        ldw  r2, [may_score]
        test r2, r2
        jeq  @done
        mov  r2, #1
        cmpf p0, #0
        jges @goal
        mov  r2, #2
@goal:  stw  [in_net], r2
@done:  ret
        .var may_score, 2             ; 0 when the ball was out before, so that it cannot be in

; It is in the net and stays there.
hold_in_net:
        ldp  p0, [ball_x]
        absf p0
        ldp  p1, [ball_y]
        ; The net leans: 2.1 deep at the grass and half of that at the top.
        cmpf p1, #GOAL_TALL - 0.12
        jles @low
        movf p1, #GOAL_TALL - 0.12
        stp  [ball_y], p1
        movf p2, #-0.5
        stp  [ball_speed_y], p2
@low:   movp p2, p1
        mulf p2, #-GOAL_DEEP * 0.5 / GOAL_TALL
        addf p2, #LONG_HALF + GOAL_DEEP - 0.12
        cmpf p0, p2
        jles @sides
        ldp  p3, [ball_x]
        cmpf p3, #0
        jges @right
        negf p2
@right: stp  [ball_x], p2
        ldp  p0, [ball_speed_x]
        absf p0
        cmpf p0, #3
        jlts @quiet
        ldw  r0, [ball_hit]
        or   r0, #HIT_NET
        stw  [ball_hit], r0
@quiet: ldp  p0, [ball_speed_x]
        mulf p0, #-0.12
        stp  [ball_speed_x], p0
        ldp  p0, [ball_speed_z]
        mulf p0, #0.4
        stp  [ball_speed_z], p0
@sides: ldp  p0, [ball_z]
        movp p1, p0
        absf p1
        cmpf p1, #GOAL_HALF - 0.12
        jles @done
        movf p2, #GOAL_HALF - 0.12
        cmpf p0, #0
        jges @far
        negf p2
@far:   stp  [ball_z], p2
        ldp  p0, [ball_speed_z]
        mulf p0, #-0.2
        stp  [ball_speed_z], p0
@done:  ret

; ---- Where it will be

; The way of a free ball from now on: PATH_POINTS places, PATH_STEP seconds apart. Whoever wants the ball
; looks here for a place that they can reach in time.
PATH_POINTS = 24
PATH_STEP   = 0.125
PATH_SIZE   = 12                      ; x, y and z
        .var path, PATH_POINTS * PATH_SIZE

; Work it out. Changes everything but p7.
find_path:
        pushp p7
        ldp  p4, [ball_speed_x]
        ldp  p5, [ball_speed_y]
        ldp  p6, [ball_speed_z]
        copy_bytes ball_x, path, PATH_SIZE
        movp p7, #path
@next:  ; The curl and the air, as in `fly`, for a longer time.
        ldp  p3, [ball_curl]
        mulf p3, #PATH_STEP
        movp p0, p6
        mulf p0, p3
        movp p1, p4
        mulf p1, p3
        addf p4, p0
        subf p6, p1
        length p0, p4, p6, p1
        movp p1, p5
        absf p1
        addf p1, p0
        mulf p1, #-AIR * PATH_STEP
        addf p1, #1
        ldp  p2, [p7 + 4]
        cmpf p2, #BALL_RADIUS + 0.05
        jgts @air
        cmpf p5, #0.8
        jgts @air
        movf p5, #0
        cmpf p0, #GRASS_DRAG * PATH_STEP
        jgts @rolls
        movf p1, #0
        jmp  @go
@rolls: movf p3, #-GRASS_DRAG * PATH_STEP
        divf p3, p0
        addf p1, p3
        jmp  @go
@air:   subf p5, #GRAVITY * PATH_STEP
@go:    mulf p4, p1
        mulf p6, p1
        .macro path_on axis, speed
        ldp  p2, [p7 + \axis]
        movp p3, \speed
        mulf p3, #PATH_STEP
        addf p2, p3
        stp  [p7 + PATH_SIZE + \axis], p2
        .endm
        path_on 0, p4
        path_on 8, p6
        path_on 4, p5
        cmpf p2, #BALL_RADIUS
        jges @up
        movf p2, #BALL_RADIUS
        stp  [p7 + PATH_SIZE + 4], p2
        mulf p5, #-BOUNCE
        mulf p4, #0.86
        mulf p6, #0.86
@up:    addp p7, #PATH_SIZE
        cmpp p7, #path + (PATH_POINTS - 1) * PATH_SIZE
        jne  @next
        popp p7
        ret

; ---- Its looks

; Turn it as it rolls.
roll_ball:
        ldp  p0, [ball_speed_x]
        ldp  p1, [ball_speed_z]
        length p2, p0, p1, p3
        cmpf p2, #0.2
        jlts @still
        atan2 r7, p0, p1
        stw  [ball_heading], r7
        mulf p2, #65536.0 / 60.0 / 0.69 ; around it is 0.69
        ftoi p2, p2
        ldw  r0, [ball_turn]
        add  r0, r4
        stw  [ball_turn], r0
@still: ret

        .var ball_places, 2 * PLACE_SIZE
        .var marker_places, 2 * PLACE_SIZE
        .var hide_ball, 2

; Add the ball and its shadow to the list.
draw_ball:
        ldw  r0, [hide_ball]
        test r0, r0
        jne  @done
        movf p2, #1
        movp p3, #0
        .macro ball_place number
        stp  [ball_places + \number * PLACE_SIZE], p3
        stp  [ball_places + \number * PLACE_SIZE + PLACE_ANGLE_Y], p3
        ldp  p0, [ball_x]
        stp  [ball_places + \number * PLACE_SIZE + PLACE_X], p0
        ldp  p0, [ball_z]
        stp  [ball_places + \number * PLACE_SIZE + PLACE_Z], p0
        .endm
        ball_place 0
        ball_place 1
        .macro ball_scale number
        stp  [ball_places + \number * PLACE_SIZE + PLACE_SCALE_X], p2
        stp  [ball_places + \number * PLACE_SIZE + PLACE_SCALE_Y], p2
        stp  [ball_places + \number * PLACE_SIZE + PLACE_SCALE_Z], p2
        .endm
        ; From far away a little larger than it is, so that it is never less than 3 pixels wide.
        ldp  p1, [camera + CAMERA_ZOOM]
        ldp  p0, [look + LOOK_FAR]
        divf p1, p0                   ; pixels for a meter
        mulf p1, #BALL_RADIUS * 2.0
        movf p2, #3.4
        divf p2, p1
        cmpf p2, #1
        jges @small
        movf p2, #1
@small: ball_scale 0
        ball_scale 1
        movf p0, #0.04
        stp  [ball_places + PLACE_Y], p0
        ldp  p0, [ball_y]
        stp  [ball_places + PLACE_SIZE + PLACE_Y], p0
        ldw  r0, [ball_turn]
        stw  [ball_places + PLACE_SIZE + PLACE_ANGLE_X], r0
        ldw  r0, [ball_heading]
        stw  [ball_places + PLACE_SIZE + PLACE_ANGLE_Y], r0
        movp p0, #paints
        mov  r5, #PAINTS
        call add_materials
        draw_one shadow_ball_mesh, ball_places
        ldp  p0, [ball_places + PLACE_SCALE_X]
        cmpf p0, #1.4
        jgts @plain
        draw_one ball_mesh, ball_places + PLACE_SIZE
        ret
@plain: draw_one ball_plain_mesh, ball_places + PLACE_SIZE
@done:  ret
