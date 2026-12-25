; How a plane flies: 60 steps a second, each with the real forces on the wing, the tail, the engine and the
; wheels. Units are meters, seconds, kilograms and radians.

STEP    = 1.0 / 60
GRAVITY = 9.80665

        .var plane, 4                 ; its record
        .var lon, 4                   ; where it is on the Earth
        .var lat, 4
        .var lon_rest, 4              ; and the part of a step that is left over
        .var lat_rest, 4
        .var plane_y, 4               ; meters above the sea
        .var place_step, 4            ; seconds that a step moves it
        .var body_right, 12           ; which way it points
        .var body_up, 12
        .var body_ahead, 12
        .var plane_angles, 6          ; the same as angles: up, heading and roll
        .var speed_x, 4               ; meters a second to the east, up and north
        .var speed_y, 4
        .var speed_z, 4
        .var spin_roll, 4             ; radians a second: rolling right, nose up, nose right
        .var spin_pitch, 4
        .var spin_yaw, 4
        .var wind_x, 4                ; how the air moves
        .var wind_z, 4

        ; The controls, from -1 to 1. Up, right and right are positive.
        .var elevator, 4
        .var aileron, 4
        .var rudder, 4
        .var wheel, 4                 ; the nose wheel
        .var trim, 4
        .var throttle, 4              ; from 0 to 1
        .var flaps, 4                 ; where they are, and where the lever is
        .var flap_lever, 4
        .var brakes, 4
        .var power, 4                 ; what the engine gives
        .var rpm, 4
        .var propeller, 2
        .var wheels, 4                ; 1 while they are out, 0 while they are inside,
        .var wheel_lever, 4           ; and where the lever is
        .var wheels_own, 2            ; 1 while the pilot looks after them, and not the help
        .var air_brakes, 4            ; from 0 to 1. Only jets have them

        ; What the pilot wants, from input.asm.
        .var want_pitch, 4
        .var want_roll, 4
        .var want_yaw, 4
        .var helped, 2                ; 1 if the plane helps

        ; The air, as the plane feels it.
        .var air_right, 4
        .var air_up, 4
        .var air_ahead, 4
        .var air_speed, 4
        .var air_angle, 4             ; between the wing and the air
        .var air_side, 4              ; 1 is all from the right
        .var density, 4               ; 1 at the sea
        .var pressure, 4                  ; pressure times the area of the wing
        .var damp, 4                  ; the same for how it slows its own turning
        .var stalling, 4              ; how far the wing is past its limit, 0 while it is not

        .var force_right, 4
        .var force_up, 4
        .var force_ahead, 4
        .var turn_roll, 4
        .var turn_pitch, 4
        .var turn_yaw, 4

        .var hold_pitch, 4            ; what it holds while the stick is let go
        .var hold_roll, 4
        .var hold_course, 2           ; the same for the heading, while it rolls
        .var pitch_now, 4             ; radians
        .var roll_now, 4

        .var wheels_down, 2           ; how many touch the ground
        .var touch_speed, 4           ; how fast it came down when they last touched it
        .var ground_kind, 2
        .var broken, 4                ; why it can fly no more, or 0

        ; Add a number times one of the plane's. In: p7 = the plane. Changes p0 and p1.
        .macro term sum, number, factor
        ldp  p0, [\number]
        ldp  p1, [p7 + \factor]
        mulf p0, p1
        addf \sum, p0
        .endm

        ; An angle in radians, signed. Changes nothing else.
        .macro radians out, angle
        exts \out, \angle
        itof \out, \out
        mulf \out, #RADIANS
        .endm

fly_step:
        call feel_air
        call move_surfaces
        call run_engine
        call lift_plane
        call turn_plane_forces
        call touch_ground
        call move_plane
        jmp  hit_ground

; ---- The air ----

feel_air:
        ldp  p0, [speed_x]
        ldp  p1, [wind_x]
        subf p0, p1
        ldp  p1, [speed_y]
        ldp  p2, [speed_z]
        ldp  p3, [wind_z]
        subf p2, p3
        along p3, body_right
        stp  [air_right], p3
        movp p4, p3
        along p3, body_ahead
        stp  [air_ahead], p3
        movp p5, p3
        along p3, body_up
        stp  [air_up], p3
        movp p6, p3
        negf p6
        atan2 r0, p6, p5
        radians p1, r0
        stp  [air_angle], p1
        mulf p4, p4
        mulf p5, p5
        mulf p6, p6
        addf p5, p6
        addf p5, p4
        sqrt p6, p5
        stp  [air_speed], p6
        ldp  p0, [air_right]
        movp p1, p6
        addf p1, #0.5
        divf p0, p1
        stp  [air_side], p0
        ; Air is thinner higher up.
        ldp  p0, [plane_y]
        mulf p0, #-0.000022558
        addf p0, #1
        mulf p0, p0
        mulf p0, p0
        stp  [density], p0
        ldp  p7, [plane]
        ldp  p1, [p7 + P_AREA]
        mulf p0, p1
        mulf p0, #1.225 / 2
        mulf p5, p0
        stp  [pressure], p5
        mulf p0, #0.5
        mulf p6, p0
        stp  [damp], p6
        ret

; ---- The controls ----

; How much of the elevator's way the stick has left: less when it is fast. Out: p3. Changes p1 and p2.
firmness:
        ldp  p7, [plane]
        ldp  p1, [p7 + P_FIRM]
        ldp  p2, [air_speed]
        movf p3, #1
        cmpf p2, p1
        jles @done
        movp p3, p1
        divf p3, p2
        mulf p3, p3
@done:  ret

move_surfaces:
        ldw  r0, [plane_angles]
        radians p1, r0
        stp  [pitch_now], p1
        ldw  r0, [plane_angles + 4]
        radians p1, r0
        stp  [roll_now], p1
        call firmness
        ldp  p4, [want_pitch]
        mulf p4, p3                   ; the elevator
        ldp  p5, [want_roll]          ; the ailerons
        ldp  p6, [want_yaw]           ; the rudder
        ldw  r0, [holds_itself]
        test r0, r0
        jeq  @move
        ldw  r0, [wheels_down]
        test r0, r0
        jeq  @flying
        ; On the ground the stick also steers, and the plane remembers how it left it.
        ; With the stick let go it rolls straight ahead.
        ldp  p0, [want_roll]
        addf p6, p0
        cmpf p6, #0
        jeq  @ahead
        ldw  r0, [plane_angles + 2]
        stw  [hold_course], r0
        jmp  @level
@ahead: ldw  r0, [hold_course]
        ldw  r1, [plane_angles + 2]
        sub  r0, r1
        radians p6, r0
        mulf p6, #4
        ldp  p0, [spin_yaw]
        subf p6, p0
@level: ldp  p0, [pitch_now]
        stp  [hold_pitch], p0
        movf p0, #0
        stp  [hold_roll], p0
        jmp  @limits
@flying:
        ldw  r0, [plane_angles + 2]
        stw  [hold_course], r0
        ; With the stick let go, the nose stays where it was.
        ldp  p0, [want_pitch]
        cmpf p0, #0
        jeq  @hold
        ldp  p0, [pitch_now]
        stp  [hold_pitch], p0
        ; What the last quarter of a second did not settle yet.
        ldp  p1, [spin_pitch]
        mulf p1, #0.2
        addf p0, p1
        stp  [hold_pitch], p0
        jmp  @roll
@hold:  ldp  p0, [hold_pitch]
        limit p0, -0.5, 0.45
        ldp  p1, [pitch_now]
        subf p0, p1
        movp p1, p0
        mulf p1, #STEP * 1.6
        ldp  p2, [trim]
        addf p1, p2
        limit p1, -1.0, 1.0
        stp  [trim], p1
        mulf p0, #6
        ldp  p1, [spin_pitch]
        ldp  p2, [p7 + P_CALM_PITCH]
        mulf p1, p2
        subf p0, p1
        mulf p0, p3
        addf p4, p0
@roll:  ; The same for the bank, except that it comes back to level from a small one.
        ldp  p0, [want_roll]
        cmpf p0, #0
        jeq  @bank
        ldp  p0, [spin_roll]
        mulf p0, #0.12
        ldp  p1, [roll_now]
        addf p0, p1
        limit p0, -0.8, 0.8
        movp p1, p0
        absf p1
        cmpf p1, #0.08
        jgts @remember
        movf p0, #0
@remember:
        stp  [hold_roll], p0
        jmp  @turn
@bank:  ldp  p0, [hold_roll]
        ldp  p1, [roll_now]
        subf p0, p1
        mulf p0, #2.2
        ldp  p1, [spin_roll]
        ldp  p2, [p7 + P_CALM_ROLL]
        mulf p1, p2
        subf p0, p1
        limit p0, -0.7, 0.7
        addf p5, p0
@turn:  ; Rudder against the drag of the ailerons, and so that the air comes from ahead.
        movp p0, p5
        mulf p0, #0.7
        addf p6, p0
        ldp  p0, [air_side]
        ldw  r2, [p7 + P_FLAGS]
        test r2, #FLAG_JET
        jne  @calm
        mulf p0, #4
        addf p6, p0
        jmp  @limits
@calm:  ; A jet's tail swings for long. Its rudder is against every turn that the bank does not make.
        mulf p0, #1.5
        addf p6, p0
        ldp  p0, [hold_roll]
        ldp  p1, [air_speed]
        addf p1, #20
        divf p0, p1
        mulf p0, #GRAVITY
        ldp  p1, [spin_yaw]
        subf p0, p1
        mulf p0, #1.6
        addf p6, p0
@limits:
        ; Push before the wing stalls.
        ldp  p0, [air_angle]
        ldp  p1, [p7 + P_STALL]
        subf p1, #0.08                ; room for a gust
        subf p0, p1
        ldp  p1, [spin_pitch]
        mulf p1, #0.0833              ; where it will be in a moment
        ldp  p2, [p7 + P_CALM_PITCH]
        mulf p1, p2
        addf p0, p1
        cmpf p0, #0
        jles @move
        mulf p0, #22
        limit p0, 0.0, 2.0
        subf p4, p0
@move:  limit p4, -1.0, 1.0
        movp p0, p4
        ease elevator, 0.3
        limit p5, -1.0, 1.0
        movp p0, p5
        ease aileron, 0.3
        limit p6, -1.0, 1.0
        movp p0, p6
        ease rudder, 0.2
        ; The nose wheel turns less the faster it rolls.
        ldp  p1, [air_speed]
        addf p1, #4
        movf p2, #2.2
        divf p2, p1
        mulf p0, p2
        stp  [wheel], p0
        ; The flaps need five seconds for their way.
        ldp  p0, [flap_lever]
        ldp  p1, [flaps]
        subf p0, p1
        limit p0, -STEP / 5, STEP / 5
        addf p0, p1
        stp  [flaps], p0
        ; So do the wheels.
        ldp  p0, [wheel_lever]
        ldp  p1, [wheels]
        subf p0, p1
        limit p0, -STEP / 5, STEP / 5
        addf p0, p1
        stp  [wheels], p0
        ; In a jet the brakes also work in the air.
        movf p0, #0
        ldw  r2, [p7 + P_FLAGS]
        test r2, #FLAG_JET
        jeq  @brakes
        ldp  p0, [brakes]
@brakes:
        ease air_brakes, 0.05
        ret

run_engine:
        ldp  p7, [plane]
        ldp  p0, [throttle]
        ldp  p1, [power]
        subf p0, p1
        ldp  p2, [p7 + P_SPOOL]
        mulf p0, p2
        addf p0, p1
        stp  [power], p0
        ldw  r2, [p7 + P_FLAGS]
        test r2, #FLAG_JET
        jeq  @propeller
        mulf p0, #2050
        addf p0, #750
        stp  [rpm], p0
        ret
@propeller:
        ; Turns a minute: the air helps the propeller around.
        mulf p0, #1650
        addf p0, #650
        ldp  p1, [air_speed]
        mulf p1, #6.2
        addf p0, p1
        limit p0, 0.0, 2850.0
        ease rpm, 0.06
        mulf p0, #65536.0 / 3600
        ftoi p0, p0
        ldw  r2, [propeller]
        add  r2, r0
        stw  [propeller], r2
        ret

; ---- Forces ----

; Lift, drag and thrust.
lift_plane:
        ldp  p7, [plane]
        ; The lift grows with the angle, up to the stall. Past it, there is less.
        ldp  p4, [air_angle]
        movf p5, #0
        ldp  p1, [p7 + P_STALL]
        cmpf p4, p1
        jles @under
        subf p4, p1
        movp p5, p4
        movp p4, p1
        jmp  @angle
@under: negf p1
        addf p1, #0.03
        cmpf p4, p1
        jges @angle
        subf p4, p1
        movp p5, p4
        movp p4, p1
@angle: ldp  p0, [p7 + P_LIFT_ANGLE]
        mulf p4, p0
        ldp  p0, [p7 + P_LIFT]
        addf p4, p0
        movp p0, p5
        absf p0
        stp  [stalling], p0
        mulf p0, #4
        limit p0, 0.0, 0.6
        cmpf p5, #0
        jles @below
        negf p0
@below: addf p4, p0
        term p4, flaps, P_LIFT_FLAPS
        ldp  p0, [elevator]
        ldp  p1, [p7 + P_FULL_TAIL]
        mulf p0, p1
        ldp  p1, [p7 + P_LIFT_TAIL]
        mulf p0, p1
        subf p4, p0                   ; p4 = the coefficient of lift
        ; Air brakes let it sink, and press the wheels on the runway.
        ldp  p0, [air_brakes]
        mulf p0, #-0.35
        ldw  r2, [wheels_down]
        test r2, r2
        jeq  @floats
        mulf p0, #2
@floats:
        addf p0, #1
        mulf p4, p0
        ; Drag: always some, more with lift, but less of that close to the ground.
        ldp  p0, [above_ground]
        addf p0, #1
        ldp  p1, [p7 + P_SPAN]
        divf p0, p1
        mulf p0, #16
        mulf p0, p0
        movp p5, p0
        addf p0, #1
        divf p5, p0
        mulf p5, p4
        mulf p5, p4
        ldp  p0, [p7 + P_DRAG_LIFT]
        mulf p5, p0
        ldp  p0, [p7 + P_DRAG]
        addf p5, p0
        term p5, flaps, P_DRAG_FLAPS
        term p5, wheels, P_DRAG_WHEELS
        term p5, air_brakes, P_DRAG_BRAKES
        ; Close to the speed of sound the air does not get out of the way any more.
        ldp  p0, [air_speed]
        ldp  p1, [p7 + P_FASTEST]
        subf p0, p1
        cmpf p0, #0
        jles @slower
        mulf p0, #0.0025
        addf p5, p0
@slower:
        ldp  p0, [stalling]
        mulf p0, #1.5
        limit p0, 0.0, 1.2
        addf p5, p0
        ldp  p0, [air_side]
        absf p0
        mulf p0, #0.2
        addf p5, p0                   ; p5 = the coefficient of drag
        ; Lift is across the air, and drag along it.
        ldp  p0, [air_angle]
        mulf p0, #1 / RADIANS
        ftoi p0, p0
        sin  p2, r0
        cos  p3, r0
        ldp  p6, [pressure]
        movp p0, p4
        mulf p0, p2
        movp p1, p5
        mulf p1, p3
        subf p0, p1
        mulf p0, p6
        stp  [force_ahead], p0
        mulf p4, p3
        mulf p5, p2
        addf p4, p5
        mulf p4, p6
        stp  [force_up], p4
        ; Sideways.
        movf p4, #0
        term p4, air_side, P_SIDE
        ldp  p0, [rudder]
        ldp  p1, [p7 + P_FULL_RUDDER]
        mulf p0, p1
        ldp  p1, [p7 + P_SIDE_RUDDER]
        mulf p0, p1
        addf p4, p0
        mulf p4, p6
        stp  [force_right], p4
        ; The propeller pulls less the faster the plane is.
        ldp  p0, [air_speed]
        mulf p0, p0
        movp p2, p0
        ldp  p1, [p7 + P_THRUST_ENDS]
        mulf p0, p1
        negf p0
        addf p0, #1
        ldp  p1, [p7 + P_THRUST]
        mulf p0, p1
        ldp  p1, [power]
        mulf p0, p1
        negf p1
        addf p1, #1
        mulf p1, p2
        ldp  p2, [p7 + P_WINDMILL]
        mulf p1, p2
        subf p0, p1
        ; On the ground, jets help to brake once their power is off.
        ldw  r2, [wheels_down]
        test r2, r2
        jeq  @pulls
        ldp  p1, [throttle]
        cmpf p1, #0.05
        jgts @pulls
        ldp  p1, [air_speed]
        mulf p1, #0.0125
        limit p1, 0.0, 1.0
        ldp  p2, [air_brakes]
        mulf p1, p2
        ldp  p2, [p7 + P_THRUST]
        mulf p1, p2
        mulf p1, #0.3
        subf p0, p1
@pulls: ldp  p1, [density]
        mulf p0, p1
        ldp  p1, [force_ahead]
        addf p0, p1
        stp  [force_ahead], p0
        ret

        ; Add what a surface does. In: p7 = the plane.
        .macro surface sum, where, full, factor
        ldp  p0, [\where]
        ldp  p1, [p7 + \full]
        mulf p0, p1
        ldp  p1, [p7 + \factor]
        mulf p0, p1
        addf \sum, p0
        .endm

; What turns the plane.
turn_plane_forces:
        ldp  p7, [plane]
        ; Rolling.
        movf p4, #0
        term p4, air_side, P_ROLL_SIDE
        surface p4, aileron, P_FULL_AILERON, P_ROLL_AILERON
        surface p4, rudder, P_FULL_RUDDER, P_ROLL_RUDDER
        movf p5, #0
        term p5, spin_roll, P_ROLL_ROLL
        ; A stalled wing does not slow a roll any more, and so it drops.
        ldp  p0, [stalling]
        cmpf p0, #0
        jeq  @firm
        mulf p5, #0.15
@firm:  term p5, spin_yaw, P_ROLL_YAW
        ldp  p6, [p7 + P_SPAN]
        call @both
        stp  [turn_roll], p4
        ; The nose up.
        ldp  p4, [p7 + P_PITCH]
        term p4, air_angle, P_PITCH_ANGLE
        surface p4, elevator, P_FULL_TAIL, P_PITCH_TAIL
        surface p4, trim, P_FULL_TAIL, P_PITCH_TAIL
        movf p5, #0
        term p5, spin_pitch, P_PITCH_PITCH
        ldp  p6, [p7 + P_CHORD]
        call @both
        stp  [turn_pitch], p4
        ; And to the right.
        movf p4, #0
        term p4, air_side, P_YAW_SIDE
        surface p4, aileron, P_FULL_AILERON, P_YAW_AILERON
        surface p4, rudder, P_FULL_RUDDER, P_YAW_RUDDER
        movf p5, #0
        term p5, spin_roll, P_YAW_ROLL
        term p5, spin_yaw, P_YAW_YAW
        ldp  p6, [p7 + P_SPAN]
        call @both
        ; The propeller's air pulls the nose to the left at low speed, unless the plane helps.
        ldw  r0, [helped]
        test r0, r0
        jne  @done
        ldp  p0, [air_speed]
        mulf p0, #-1.0 / 60
        addf p0, #1
        limit p0, 0.0, 1.0
        ldp  p1, [power]
        mulf p0, p1
        ldp  p1, [p7 + P_TORQUE]
        mulf p0, p1
        subf p4, p0
@done:  stp  [turn_yaw], p4
        ret
; p4 = (p4 × pressure + p5 × damping × length) × length. In: p6 = the length. Changes p0.
@both:  ldp  p0, [pressure]
        mulf p4, p0
        ldp  p0, [damp]
        mulf p5, p0
        mulf p5, p6
        addf p4, p5
        mulf p4, p6
        ret

; ---- The ground ----

        .var leg, 12                  ; where a wheel is from the plane, east, up and north
        .var leg_speed, 12
        .var leg_force, 12
        .var legs_left, 2

; Where a point of the plane is, from its middle. In: p6 = its place on the plane.
; Out: p0, p1 and p2 = east, up and north. Changes p3 to p5.
point_on_plane:
        ldp  p3, [p6]
        ldp  p0, [body_right]
        mulf p0, p3
        ldp  p1, [body_right + 4]
        mulf p1, p3
        ldp  p2, [body_right + 8]
        mulf p2, p3
        ldp  p3, [p6 + 4]
        movp p5, #body_up
        call @add
        ldp  p3, [p6 + 8]
        movp p5, #body_ahead
@add:   ldp  p4, [p5]
        mulf p4, p3
        addf p0, p4
        ldp  p4, [p5 + 4]
        mulf p4, p3
        addf p1, p4
        ldp  p4, [p5 + 8]
        mulf p4, p3
        addf p2, p4
        ret

; Wheels are springs with dampers. They roll easily ahead, and hardly to the side.
touch_ground:
        mov  r0, #0
        stw  [new_wheels], r0
        ldp  p7, [plane]
        ldp  p0, [above_ground]
        ldp  p1, [p7 + P_REACH]
        cmpf p0, p1
        jgts @done
        ; Forces grow with what it weighs.
        ldp  p1, [p7 + P_MASS]
        movp p2, p1
        mulf p1, #43
        stp  [leg_most], p1
        mulf p2, #-2.9
        stp  [leg_grip], p2
        ldp  p6, [p7 + P_LEGS]
        mov  r0, #LEGS
        stw  [legs_left], r0
@leg:   ; Without wheels only the tail is left.
        ldw  r0, [legs_left]
        cmp  r0, #1
        jeq  @there
        ldp  p0, [wheels]
        cmpf p0, #0.9
        jlts @inside
@there: call @one
@inside:
        addp p6, #LEG_SIZE
        ldw  r0, [legs_left]
        sub  r0, #1
        stw  [legs_left], r0
        jne  @leg
@done:  ldw  r0, [new_wheels]
        ldw  r1, [wheels_down]
        stw  [wheels_down], r0
        test r1, r1
        jne  @old
        test r0, r0
        jeq  @old
        ; It has just touched down.
        ldp  p0, [speed_y]
        negf p0
        stp  [touch_speed], p0
        call touched_down
@old:   ret

@one:   call point_on_plane
        ldp  p3, [above_ground]
        addf p3, p1
        cmpf p3, #0
        jges @up
        stp  [leg_deep], p3
        ldw  r0, [new_wheels]
        add  r0, #1
        stw  [new_wheels], r0
        ; How fast it moves, with the plane's turning: first on the plane's own axes.
        ldp  p3, [p6 + 4]             ; to the right: height × roll + ahead × yaw
        ldp  p0, [spin_roll]
        mulf p3, p0
        ldp  p4, [p6 + 8]
        ldp  p1, [spin_yaw]
        mulf p4, p1
        addf p3, p4
        stp  [leg], p3
        ldp  p3, [p6 + 8]             ; up: ahead × pitch - right × roll
        ldp  p2, [spin_pitch]
        mulf p3, p2
        ldp  p4, [p6]
        mulf p4, p0
        subf p3, p4
        stp  [leg + 4], p3
        ldp  p3, [p6]                 ; ahead: - right × yaw - height × pitch
        mulf p3, p1
        ldp  p4, [p6 + 4]
        mulf p4, p2
        addf p3, p4
        negf p3
        stp  [leg + 8], p3
        pushp p6
        movp p6, #leg
        call point_on_plane
        popp p6
        ldp  p3, [speed_x]
        addf p0, p3
        ldp  p3, [speed_y]
        addf p1, p3
        ldp  p3, [speed_z]
        addf p2, p3
        stp  [leg_speed], p0
        stp  [leg_speed + 8], p2
        ; Up: the spring and the damper.
        ldp  p3, [p6 + LEG_DAMPER]
        mulf p3, p1
        ldp  p4, [leg_deep]
        ldp  p5, [p6 + LEG_SPRING]
        mulf p4, p5
        addf p4, p3
        negf p4
        cmpf p4, #0
        jges @pushes
        movf p4, #0
@pushes:
        ldp  p5, [leg_most]
        cmpf p4, p5
        jles @holds
        movp p4, p5
@holds:
        stp  [leg_force + 4], p4
        ; Which way the wheel rolls.
        ldp  p0, [p6 + LEG_STEER]
        ldp  p1, [wheel]
        mulf p0, p1
        mulf p0, #1 / RADIANS
        ftoi p0, p0
        ldw  r1, [plane_angles + 2]
        add  r0, r1
        sin  p5, r0
        cos  p7, r0
        ; Along it: easy, but for the brakes.
        ldp  p0, [p6 + LEG_BRAKE]
        ldp  p1, [brakes]
        mulf p0, p1
        mulf p0, #0.42
        ldp  p1, [rolling]
        addf p0, p1
        mulf p0, p4                   ; the most that friction can do
        ldp  p1, [leg_speed]
        mulf p1, p5
        ldp  p2, [leg_speed + 8]
        mulf p2, p7
        addf p1, p2
        call @drag
        pushp p1
        ; Across it.
        movp p0, p4
        mulf p0, #0.75
        ldp  p1, [leg_speed]
        mulf p1, p7
        ldp  p2, [leg_speed + 8]
        mulf p2, p5
        subf p1, p2
        call @drag
        popp p0                       ; p0 = ahead, p1 = to the right
        movp p2, p0
        mulf p2, p5
        movp p3, p1
        mulf p3, p7
        addf p2, p3
        stp  [leg_force], p2
        mulf p0, p7
        mulf p1, p5
        subf p0, p1
        stp  [leg_force + 8], p0
        ; Back to the plane's axes.
        load_vector leg_force
        along p3, body_right
        stp  [leg], p3
        along p3, body_up
        stp  [leg + 4], p3
        along p3, body_ahead
        stp  [leg + 8], p3
        ldp  p0, [force_right]
        ldp  p1, [leg]
        addf p0, p1
        stp  [force_right], p0
        ldp  p0, [force_up]
        ldp  p2, [leg + 4]
        addf p0, p2
        stp  [force_up], p0
        ldp  p0, [force_ahead]
        addf p0, p3
        stp  [force_ahead], p0
        ; What they turn. It is how the speeds above depend on each spin.
        ldp  p4, [p6]
        ldp  p5, [p6 + 4]
        ldp  p7, [p6 + 8]
        movp p0, p5
        mulf p0, p1
        pushp p2
        mulf p2, p4
        subf p0, p2
        ldp  p2, [turn_roll]
        addf p0, p2
        stp  [turn_roll], p0
        popp p2
        mulf p2, p7
        mulf p5, p3
        subf p2, p5
        ldp  p0, [turn_pitch]
        addf p2, p0
        stp  [turn_pitch], p2
        mulf p1, p7
        mulf p3, p4
        subf p1, p3
        ldp  p0, [turn_yaw]
        addf p1, p0
        stp  [turn_yaw], p1
@up:    ret
; Friction. In: p0 = the most it can be, p1 = the speed. Out: p1 = the force against it. Changes p0.
@drag:  pushp p2
        ldp  p2, [leg_grip]
        mulf p1, p2
        popp p2
        cmpf p1, p0
        jles @most
        movp p1, p0
@most:  negf p0
        cmpf p1, p0
        jges @least
        movp p1, p0
@least: ret
        .var leg_deep, 4
        .var leg_most, 4              ; the most that a wheel pushes, in newtons,
        .var leg_grip, 4              ; and how much for each meter a second against sliding
        .var new_wheels, 2
        .var rolling, 4               ; friction ahead, which grass has more of

; What must not touch the ground, and how hard the wheels may.
hit_ground:
        ldp  p0, [above_ground]
        ldp  p7, [plane]
        ldp  p1, [p7 + P_REACH]
        addf p1, #4
        cmpf p0, p1
        jgts @fine
        ldw  r0, [wheels_down]
        test r0, r0
        jeq  @tips
        ldw  r0, [ground_kind]
        test r0, r0
        jne  @solid
        ; A runway at the shore can lie on a cell of water, and is solid all the same.
        copy_bytes strip_found, strip_kept, STRIP_FINDS
        call find_strip
        ldp  p4, [strip_found]
        copy_bytes strip_kept, strip_found, STRIP_FINDS
        cmpp p4, #0
        movp p0, #sunk_text
        jeq  @break
@solid:
        ldp  p1, [touch_speed]
        movp p0, #hard_text
        cmpf p1, #5
        jgts @break
@tips:  ldp  p7, [plane]
        ldp  p6, [p7 + P_CORNERS]
        mov  r0, #TIPS
        stw  [legs_left], r0
@tip:   call point_on_plane
        ldp  p3, [above_ground]
        addf p1, p3
        cmpf p1, #0
        jlts @hit
        addp p6, #TIP_SIZE
        ldw  r0, [legs_left]
        sub  r0, #1
        stw  [legs_left], r0
        jne  @tip
@fine:  ret
@hit:   ldp  p0, [p6 + TIP_TEXT]
        ; Did somebody forget something?
        cmpp p0, #tip_nose
        jne  @break
        ldp  p1, [wheels]
        cmpf p1, #0.9
        jges @break
        movp p0, #wheels_text
@break: ldp  p1, [broken]
        cmpp p1, #0
        jne  @fine
        stp  [broken], p0
        ret
sunk_text: .byte "IT CANNOT SWIM", 0
wheels_text: .byte "THE WHEELS WERE STILL INSIDE", 0
hard_text: .byte "THE WHEELS CAME DOWN TOO HARD", 0

; ---- Moving ----

; In: p1 = what turns it, p2 = how hard that is, `place` = the spin. Changes p0 to p2.
        .macro spin place
        divf p1, p2
        mulf p1, #STEP
        ldp  p0, [\place]
        addf p1, p0
        limit p1, -4.0, 4.0
        stp  [\place], p1
        .endm

        ; Add one direction to another, by an angle. Changes p0 and p1.
        .macro lean to, from, angle
        ldp  p0, [\from]
        mulf p0, \angle
        ldp  p1, [\to]
        addf p0, p1
        stp  [\to], p0
        .endm

        .macro lean_all to, from, angle
        lean \to, \from, \angle
        lean \to + 4, \from + 4, \angle
        lean \to + 8, \from + 8, \angle
        .endm

move_plane:
        ldp  p7, [plane]
        ldp  p1, [turn_roll]
        ldp  p2, [p7 + P_ROLL_MASS]
        spin spin_roll
        ldp  p1, [turn_pitch]
        ldp  p2, [p7 + P_PITCH_MASS]
        spin spin_pitch
        ldp  p1, [turn_yaw]
        ldp  p2, [p7 + P_YAW_MASS]
        spin spin_yaw

        ; Turn it: the nose goes up and to the right, and the right wing back and down.
        copy_bytes body_ahead, old_ahead, 12
        ldp  p4, [spin_pitch]
        mulf p4, #STEP
        ldp  p5, [spin_yaw]
        mulf p5, #STEP
        ldp  p6, [spin_roll]
        mulf p6, #STEP
        lean_all body_ahead, body_up, p4
        lean_all body_ahead, body_right, p5
        negf p5
        negf p6
        lean_all body_right, old_ahead, p5
        lean_all body_right, body_up, p6
        call square_axes
        movp p4, #body_right
        movp p5, #plane_angles
        call find_angles

        ; Its speed.
        ldp  p7, [plane]
        ldp  p0, [p7 + P_MASS]
        movf p6, #STEP
        divf p6, p0
        ldp  p0, [force_right]
        mulf p0, p6
        ldp  p1, [force_up]
        mulf p1, p6
        ldp  p2, [force_ahead]
        mulf p2, p6
        movp p6, #speed_x
        movp p5, #body_right
        mov  r9, #3
@axis:  ldp  p3, [p5]
        mulf p3, p0
        ldp  p7, [p5 + 12]
        mulf p7, p1
        addf p3, p7
        ldp  p7, [p5 + 24]
        mulf p7, p2
        addf p3, p7
        ldp  p7, [p6]
        addf p3, p7
        stp  [p6], p3
        addp p5, #4
        addp p6, #4
        sub  r9, #1
        jne  @axis
        ldp  p0, [speed_y]
        subf p0, #GRAVITY * STEP
        stp  [speed_y], p0

        ; Its place. A faster clock changes only this, so it flies as well as always. But the smallest nod would
        ; be a large jump, so with help its height changes as fast as it is meant to.
        ldw  r2, [time_rate]
        cmp  r2, #1
        jeq  @nods
        ldw  r2, [holds_itself]
        test r2, r2
        jeq  @nods
        ldp  p0, [fast_climb]
@nods:  ldp  p6, [place_step]
        mulf p0, p6
        ldp  p1, [plane_y]
        addf p0, p1
        stp  [plane_y], p0
        ldw  r0, [lat + 2]
        cos  p1, r0
        mulf p1, #STEP_METERS
        ldp  p0, [speed_x]
        mulf p0, p6
        divf p0, p1
        ldp  p1, [lon_rest]
        addf p0, p1
        floor p1, p0
        itof p2, p1
        subf p0, p2
        stp  [lon_rest], p0
        ldp  p0, [lon]
        addp p0, p1
        stp  [lon], p0
        ldp  p0, [speed_z]
        mulf p0, p6
        mulf p0, #1 / STEP_METERS
        ldp  p1, [lat_rest]
        addf p0, p1
        floor p1, p0
        itof p2, p1
        subf p0, p2
        stp  [lat_rest], p0
        ldp  p0, [lat]
        addp p0, p1
        cmpp p0, #LAST_LAT            ; right at the poles the map ends, and one flies along its edge
        jles @south
        movp p0, #LAST_LAT
@south: cmpp p0, #-LAST_LAT
        jges @north
        movp p0, #-LAST_LAT
@north: stp  [lat], p0
LAST_LAT = $3CAA0000                  ; 85.3 degrees
; How high it is over the ground.
measure_height:
        ldp  p0, [lon]
        ldp  p1, [lat]
        call ground_height
        stp  [ground_below], p0
        stw  [ground_kind], r2
        movf p1, #0.022
        cmp  r2, #AIRFIELD
        jeq  @hard
        movf p1, #0.07
@hard:  stp  [rolling], p1
        ldp  p1, [plane_y]
        subf p1, p0
        stp  [above_ground], p1
        ret
        .var old_ahead, 12

        ; One number of the direction that is across `body_ahead` and `body_right`.
        .macro cross to, first, second
        ldp  p0, [body_ahead + \first]
        ldp  p1, [body_right + \second]
        mulf p0, p1
        ldp  p1, [body_ahead + \second]
        ldp  p2, [body_right + \first]
        mulf p1, p2
        subf p0, p1
        stp  [\to], p0
        .endm

; Make the three directions stand on each other again, each 1 long.
square_axes:
        movp p6, #body_ahead
        call @one_long
        ; Take from the right what is ahead.
        load_vector body_right
        along p3, body_ahead
        negf p3
        movp p6, p3
        lean_all body_right, body_ahead, p6
        movp p6, #body_right
        call @one_long
        ; Up is across both.
        cross body_up, 4, 8
        cross body_up + 4, 8, 0
        cross body_up + 8, 0, 4
        ret
; In: p6 = a direction. Changes p0 to p3.
@one_long:
        load_vector p6
        movp p3, p0
        mulf p3, p3
        movp p4, p1
        mulf p4, p4
        addf p3, p4
        movp p4, p2
        mulf p4, p4
        addf p3, p4
        sqrt p3, p3
        divf p0, p3
        divf p1, p3
        divf p2, p3
        keep_vector p6
        ret
