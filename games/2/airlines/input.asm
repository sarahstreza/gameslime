; What the player does. DESIGN.md lists the controls.
;
; Pads and touch screens have a stick, and the keyboard has only a cross. So the cross steers until a stick
; has moved. From then on it trims and sets the flaps, which the cross or the stick with B held always do.

        .var pressed, 2               ; buttons that went down since the last picture
        .var presses, 2               ; the same, still being collected by the interrupt
        .var sticks_seen, 2
        .var stick_x, 4               ; from -1 to 1, to the right and down
        .var stick_y, 4
        .var levers, 2                ; the cross as it moves the levers: PAD_UP and so on
        .var levers_before, 2
        .var up_climbs, 2             ; 1 if up on the stick climbs
        .var stands, 2                ; 1 while its parking brake is set
        .var steps, 2                 ; how many steps of the flight this picture has

DEAD = 0.09                           ; a stick this close to its middle is let go
LEVER_CROSS = PAD_UP | PAD_DOWN | PAD_LEFT | PAD_RIGHT

; Read the pad for the next picture.
read_pad:
        di
        ldw  r0, [presses]
        stw  [pressed], r0
        mov  r0, #0
        stw  [presses], r0
        ei
        call read_left
        ; Has a stick moved?
        movp p0, p2
        absf p0
        movp p1, p3
        absf p1
        addf p0, p1
        cmpf p0, #0.25
        jles @seen
        mov  r0, #1
        stw  [sticks_seen], r0
@seen:  ldw  r0, [PORT1_HELD]
        mov  r1, r0
        and  r1, #LEVER_CROSS
        ldw  r2, [radio_open]         ; the window has the cross while it is open
        test r2, r2
        jeq  @plane
        mov  r1, #0
@plane: test r0, #PAD_B
        jne  @levers
        ldw  r2, [sticks_seen]
        test r2, r2
        jne  @stick
        ; The cross steers. It takes a moment to get there, as a stick does.
        mov  r3, #0
        stw  [levers], r3
        movf p2, #0
        test r1, #PAD_RIGHT
        jeq  @left
        movf p2, #0.75
@left:  test r1, #PAD_LEFT
        jeq  @down
        subf p2, #0.75
@down:  movf p3, #0
        test r1, #PAD_DOWN
        jeq  @up
        movf p3, #0.7
@up:    test r1, #PAD_UP
        jeq  @cross
        subf p3, #0.7
@cross: movp p0, p2
        ease stick_x, 0.3
        movp p0, p3
        ease stick_y, 0.3
        ret
@stick: stw  [levers], r1
        call read_left
        stp  [stick_x], p2
        stp  [stick_y], p3
        ret
@levers:
        push r1
        call read_left
        pop  r2
        cmpf p2, #0.5
        jles @no_right
        or   r2, #PAD_RIGHT
@no_right:
        cmpf p2, #-0.5
        jges @no_left
        or   r2, #PAD_LEFT
@no_left:
        cmpf p3, #0.5
        jles @no_down
        or   r2, #PAD_DOWN
@no_down:
        cmpf p3, #-0.5
        jges @no_up
        or   r2, #PAD_UP
@no_up: stw  [levers], r2
        movf p0, #0
        stp  [stick_x], p0
        stp  [stick_y], p0
        ret

; Out: p2 and p3 = the left stick, from -1 to 1. Changes p0.
read_left:
        ldw  r0, [PORT1_LEFT_X]
        exts p0, r0
        itof p2, p0
        divf p2, #256
        ldw  r0, [PORT1_LEFT_Y]
        exts p0, r0
        itof p3, p0
        divf p3, #256
        ret

        ; Around its middle a stick does nothing, and next to that only a little.
        ; In: p0 = the stick. Out: p0. Changes p1.
        .macro soften
        movp p1, p0
        absf p1
        cmpf p1, #DEAD
        jgts @pushed
        movf p0, #0
@pushed:
        mulf p1, #0.5
        addf p1, #0.5
        mulf p0, p1
        .endm

; Turn what is held into what the pilot wants.
fly_by_hand:
        call tend_wheels
        ldp  p0, [stick_x]
        soften
        stp  [want_roll], p0
        ldp  p0, [stick_y]
        soften
        ldw  r2, [up_climbs]
        test r2, r2
        jeq  @pull
        negf p0
@pull:  stp  [want_pitch], p0
        ; The rudder.
        ldw  r5, [PORT1_HELD]
        movf p0, #0
        test r5, #PAD_R
        jeq  @left
        movf p0, #1
@left:  test r5, #PAD_L
        jeq  @yaw
        subf p0, #1
@yaw:   ease want_yaw, 0.25
        ; The brakes.
        movf p0, #0
        ldw  r4, [radio_open]
        test r4, r4
        jne  @brake
        test r5, #PAD_A
        jeq  @brake
        test r5, #PAD_B               ; both are for the wheels
        jne  @wheels
        movf p0, #1
        jmp  @brake
@wheels:
        ldw  r4, [pressed]
        test r4, #PAD_A
        jeq  @brake
        call pull_wheels
        movf p0, #0
@brake: ; A parked plane stays where it is until it gets some power.
        ldw  r4, [stands]
        test r4, r4
        jeq  @brakes
        ldp  p1, [throttle]
        cmpf p1, #0.12
        jles @hold
        mov  r4, #0
        stw  [stands], r4
@hold:  movf p0, #1
@brakes:
        stp  [brakes], p0
        ; The throttle.
        ldw  r0, [steps]
        ext  p3, r0
        itof p3, p3
        mulf p3, #STEP                ; seconds since the last picture
        ldw  r5, [PORT1_HELD]         ; r5 is half of p2
        movf p0, #0
        test r5, #PAD_R2
        jeq  @less
        movf p0, #0.6
@less:  test r5, #PAD_L2
        jeq  @power
        subf p0, #0.6
@power: ldw  r5, [auto_power]
        test r5, r5
        jeq  @lever
        ; The autopilot has the lever, and only wants to know how fast.
        mulf p0, p3
        mulf p0, #40
        ldp  p1, [want_knots]
        addf p0, p1
        limit p0, 60.0, 400.0
        stp  [want_knots], p0
        jmp  @trims
@lever: mulf p0, p3
        ldp  p1, [throttle]
        addf p0, p1
        limit p0, 0.0, 1.0
        stp  [throttle], p0
@trims: ; The trim.
        ldw  r5, [levers]
        movf p0, #0
        test r5, #PAD_DOWN
        jeq  @lower
        movf p0, #1
@lower: test r5, #PAD_UP
        jeq  @trim
        subf p0, #1
@trim:  ldw  r5, [up_climbs]
        test r5, r5
        jeq  @same
        negf p0
@same:  mulf p0, p3
        ldw  r5, [helped]
        test r5, r5
        jeq  @by_hand
        ; When the plane helps, it holds its nose where it is, so this moves that.
        mulf p0, #0.06
        ldp  p1, [hold_pitch]
        addf p0, p1
        stp  [hold_pitch], p0
        jmp  @flaps
@by_hand:
        mulf p0, #0.25
        ldp  p1, [trim]
        addf p0, p1
        limit p0, -1.0, 1.0
        stp  [trim], p0
@flaps: ; The flaps have four places, and move by one for each press.
        ldw  r5, [levers]
        ldw  r4, [levers_before]
        stw  [levers_before], r5
        not  r4
        and  r5, r4
        movf p0, #0
        test r5, #PAD_RIGHT
        jeq  @in
        movf p0, #FLAP_STEP
@in:    test r5, #PAD_LEFT
        jeq  @move
        subf p0, #FLAP_STEP
@move:  cmpf p0, #0
        jeq  @done
        ldp  p1, [flap_lever]
        addf p0, p1
        limit p0, 0.0, FLAP_STEP * 3
        cmpf p0, p1
        jeq  @done
        stp  [flap_lever], p0
        effect sound_click
@done:  ret
FLAP_STEP = 0.3333

; ---- The wheels ----

; The pilot pulls their lever. Keeps p3 to p7. Changes the others.
pull_wheels:
        ldp  p0, [plane]
        ldw  r4, [p0 + P_FLAGS]
        test r4, #FLAG_WHEELS
        jeq  @done
        ldw  r1, [wheels_down]
        test r1, r1
        jne  @done
        mov  r1, #1
        stw  [wheels_own], r1
        movf p1, #1
        ldp  p0, [wheel_lever]
        subf p1, p0
        jmp  move_wheels
@done:  ret
; In: p1 = where to. Changes p0 to p2.
move_wheels:
        stp  [wheel_lever], p1
        effect sound_wheels
        ret

; With help they go up after a takeoff, and come out before a landing. Once the pilot has moved them, they are
; the pilot's until the plane is far from the ground, or stands on it. Changes p0 to p2.
tend_wheels:
        ldp  p0, [plane]
        ldw  r4, [p0 + P_FLAGS]
        test r4, #FLAG_WHEELS
        jeq  @done
        ldw  r4, [wheels_down]
        test r4, r4
        jne  @ours
        ldp  p1, [above_ground]
        cmpf p1, #900
        jles @low
@ours:  mov  r4, #0
        stw  [wheels_own], r4
@low:   ldw  r4, [helped]
        test r4, r4
        jeq  @done
        ldw  r4, [wheels_own]
        test r4, r4
        jne  @done
        ldp  p1, [wheel_lever]
        cmpf p1, #0.5
        jlts @inside
        ; Up, once it climbs for good.
        ldp  p1, [above_ground]
        cmpf p1, #110
        jles @done
        ldp  p2, [speed_y]
        cmpf p2, #2
        jles @fast
        movf p1, #0
        jmp  move_wheels
@fast:  ldp  p2, [air_speed]
        ldp  p1, [p0 + P_APPROACH]
        mulf p1, #1.8
        cmpf p2, p1
        jles @done
        movf p1, #0
        jmp  move_wheels
@inside:
        ldp  p1, [above_ground]
        cmpf p1, #550
        jgts @done
        ldp  p2, [speed_y]
        cmpf p2, #-1
        jges @done
        ldp  p2, [air_speed]
        ldp  p1, [p0 + P_APPROACH]
        mulf p1, #1.5
        cmpf p2, p1
        jgts @done
        movf p1, #1
        jmp  move_wheels
@done:  ret
