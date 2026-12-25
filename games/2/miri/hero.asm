; How Miri moves.
;
; In the air she has a speed across and one down. On the ground and on a rail she has one speed along
; it, and the angle of what she is on.

; What she is doing.
ON_GROUND  = 0
IN_AIR     = 1
ON_RAIL    = 2
FLOWING    = 3                        ; through a grate
GONE       = 4                        ; until she starts again

; Her forms.
ON_FOOT    = 0
AS_BALL    = 1
ON_BLADES  = 2

        .var hero_x, 4                ; the middle of her soles
        .var hero_y, 4
        .var hero_vx, 4               ; in the air
        .var hero_vy, 4
        .var hero_speed, 4            ; on the ground or a rail, below 0 for left
        .var hero_state, 2
        .var hero_form, 2
        .var hero_angle, 2
        .var facing, 2                ; 1 or -1
        .var way, 2                   ; what the pad says: -1, 0 or 1
        .var flow, 2                  ; 1 while she is fast on her blades

        ; Timers, in frames.
        .var coyote, 2                ; that still allow a jump after leaving the ground
        .var jump_wanted, 2           ; that a press of A waits for the ground
        .var trick_wanted, 2          ; and one of B for the end of a trick
        .var splat, 2                 ; until she is up again
        .var stunned, 2               ; without control, after a hit
        .var safe, 2                  ; that nothing hurts her
        .var push_rest, 2             ; until she can push again
        .var rail_rest, 2             ; until she can catch a rail
        .var still, 2                 ; that she has stood still on her blades
        .var off_held, 2              ; that B has been held on the ground, on her blades
        .var flourish, 2              ; that she stays on her hands

        .var jump_rising, 2           ; 1 while letting go of A would cut the jump short
        .var refuse_grate, 2          ; 1 until down is let go, after flowing up through one
        .var hero_part, 4             ; the part of a rail she is on
        .var hero_along, 4            ; and how far along it
        .var flow_x, 2                ; the way through a grate: -1, 0 or 1
        .var flow_y, 2
        .var safe_x, 4                ; the last safe ground
        .var safe_y, 4
        .var start_x, 4               ; where she starts again
        .var start_y, 4
        .var steps_left, 2
        .var step_x, 4
        .var step_y, 4

STILL_TIME  = 90                      ; on her blades, before she stands on her hands
KICK_TIME   = 14                      ; and then until the blades fly off
FLOURISH    = 44                      ; how long she stays like that
OFF_TIME    = 30                      ; that B is held to take them off
COYOTE      = 6
JUMP_BUFFER = 7
TRICK_BUFFER = 8

RUN_SPEED   = 2.25
RUN_PUSH    = 0.35                    ; changes of speed per frame
RUN_STOP    = 0.45
SKATE_SPEED = 4.0                     ; what skating alone gets her to
SKATE_PUSH  = 0.13
SKATE_LOSS  = 0.02                    ; when she is faster than that
SKATE_REST  = 0.045                   ; when no direction is held
SKATE_BRAKE = 0.34
PUSH_SPEED  = 3.4                     ; what putting on the blades gives her at once
FLOW_SPEED  = 5.0
TOP_SPEED   = 8.0
ROLL_SPEED  = 1.8
ROLL_PUSH   = 0.15
ROLL_LOSS   = 0.012
ROLL_BRAKE  = 0.2
KEEP_ROLLING = 2.5                    ; a ball this fast stands up on her blades

SKATE_SLOPE = 0.11                    ; what a slope that goes straight down would add
ROLL_DOWN   = 0.18
ROLL_UP     = 0.07
RAIL_SLOPE  = 0.10
RAIL_LOSS   = 0.004
LOOP_SLOPE  = 0.03                    ; gentler than a rail, so that a loop at a skating pace works
LOOP_LEAST  = 2.2                     ; never slower than this in one, while she holds the way
LOOP_PUSH   = 0.08                    ; in flow it makes her faster all the way around
RAMP_SPEED  = 4.0                     ; the least that makes her fly off the end of a steep slope

GRAVITY     = 0.25
BALL_GRAVITY = 0.35
FALL_SPEED  = 8.0
JUMP_SPEED  = 5.7                     ; 4 blocks high
SHORT_JUMP  = 2.0                     ; what is left of it when A is let go early
HOP_SPEED   = 4.0

; Places to check for walls, up from her soles. The first is above any slope she walks on, so only full
; blocks count there.
HALF_WIDTH  = 7
tall_checks: .word 9, 21, 36, 0
ball_checks: .word 8, 12, 0, 0
TALL        = 38
SMALL       = 14

; Start at the start.
begin:  ldp  p0, [start_x]
        stp  [hero_x], p0
        stp  [safe_x], p0
        ldp  p0, [start_y]
        stp  [hero_y], p0
        stp  [safe_y], p0
        movp p0, #0
        stp  [hero_vx], p0
        stp  [hero_vy], p0
        stp  [hero_speed], p0
        stw  [hero_state], r0
        stw  [hero_form], r0
        stw  [hero_angle], r0
        stw  [stunned], r0
        stw  [splat], r0
        stw  [safe], r0
        stw  [jump_wanted], r0
        stw  [trick_wanted], r0
        stw  [refuse_grate], r0
        set  facing, 1
        set  health, MOST_HEALTH
        call lose_chain
        call place_hair
        jmp  place_camera

; Out: p0 = how fast she goes across the screen.
pace_across:
        ldw  r0, [hero_state]
        cmp  r0, #IN_AIR
        jeq  @air
        ldw  r2, [hero_angle]
        cos  p0, r2
        ldp  p1, [hero_speed]
        mulf p0, p1
        ret
@air:   ldp  p0, [hero_vx]
        ret

run_hero:
        count_down coyote
        count_down jump_wanted
        count_down trick_wanted
        count_down splat
        count_down stunned
        count_down safe
        count_down push_rest
        count_down rail_rest
        count_down flourish
        count_down stumble
        ldw  r1, [pressed]
        ldw  r2, [held]
        ; Nothing on the pad counts while she lies there.
        ldw  r3, [splat]
        ldw  r4, [stunned]
        or   r3, r4
        jeq  @pad
        mov  r1, #0
        mov  r2, #0
        stw  [held], r2
@pad:   test r1, #PAD_A
        jeq  @b
        set  jump_wanted, JUMP_BUFFER
@b:     test r1, #PAD_B
        jeq  @way
        set  trick_wanted, TRICK_BUFFER
        ; Holding it takes the blades off, if it was pressed with them on.
        mov  r0, #0
        ldw  r3, [hero_form]
        cmp  r3, #ON_BLADES
        jne  @held
        ldw  r3, [hero_state]
        cmp  r3, #ON_GROUND
        jne  @held
        mov  r0, #1
@held:  stw  [off_held], r0
@way:   mov  r0, #0
        test r2, #PAD_RIGHT
        jeq  @left
        add  r0, #1
@left:  test r2, #PAD_LEFT
        jeq  @both
        sub  r0, #1
@both:  stw  [way], r0
        test r2, #PAD_DOWN
        jne  @run
        set  refuse_grate, 0
@run:   test r2, r2
        jeq  @calm
        set  flourish, 0
@calm:   ldw  r0, [hero_state]
        ext  p1, r0
        shlp p1, #2
        addp p1, #@states
        ldp  p1, [p1]
        call p1
        ldw  r0, [hero_state]
        cmp  r0, #GONE
        jeq  @done
        call touch_blocks
        call check_fall
        call see_flow
@done:  ret
@states: .long run_ground, run_air, run_rail, run_grate, run_gone

; ---- Changing her form

; Is there room to stand up? Out: Z is 0 if so.
has_room:
        push r8
        push r9
        ldp  p0, [hero_x]
        floor p0, p0
        mov  r8, r0
        ldp  p0, [hero_y]
        floor p0, p0
        mov  r9, r0
        ; Both sides of her at three heights, which are less than a block apart.
        sub  r9, #SMALL + 1
        call @sides
        jne  @no
        sub  r9, #14
        call @sides
        jne  @no
        sub  r9, #TALL - SMALL - 16
        call @sides
        jne  @no
        mov  r0, #1
        jmp  @done
@no:    mov  r0, #0
@done:  pop  r9
        pop  r8
        test r0, r0
        ret
@sides: mov  r0, r8
        sub  r0, #HALF_WIDTH - 1
        mov  r1, r9
        call solid_at
        jne  @side
        mov  r0, r8
        add  r0, #HALF_WIDTH - 1
        mov  r1, r9
        jmp  solid_at
@side:  ret

; Down makes her a ball. Without it she gets up, if there is room: on her blades if she is fast.
; In: p0 = how fast she is.
choose_form:
        pushp p4
        movp p4, p0
        ldw  r0, [held]
        test r0, #PAD_DOWN
        jeq  @up
        ldw  r0, [hero_form]
        cmp  r0, #AS_BALL
        jeq  @done
        set  hero_form, AS_BALL
        set  squash, 330
        call drop_tricks
        effect sound_melt
        jmp  @done
@up:    ldw  r0, [hero_form]
        cmp  r0, #AS_BALL
        jne  @done
        call has_room
        jeq  @done
        set  squash, 180
        set  still, 0
        set  hero_form, ON_FOOT
        absf p4
        cmpf p4, #KEEP_ROLLING
        jlts @done
        set  hero_form, ON_BLADES
@done:  popp p4
        ret

; Back on foot. The blades fly off.
blades_off:
        set  hero_form, ON_FOOT
        set  off_held, 0
        set  still, 0
        set  trick_wanted, 0
        effect sound_melt
        jmp  throw_blades

; Put on the blades, with a push. In: p0 = her speed. Out: p0 = the new one.
put_on_blades:
        pushp p4
        movp p4, p0
        set  hero_form, ON_BLADES
        set  still, 0
        set  off_held, 0
        set  trick_wanted, 0
        set  push_rest, 20
        set  squash, 300
        effect sound_push
        movp p0, p4
        absf p0
        cmpf p0, #PUSH_SPEED
        jges @keep
        ldw  r0, [facing]
        exts p4, r0
        itof p4, p4
        mulf p4, #PUSH_SPEED
@keep:  movp p0, p4
        popp p4
        ret

; ---- On the ground

run_ground:
        ldp  p0, [hero_speed]
        call choose_form
        ldw  r0, [hero_form]
        cmp  r0, #AS_BALL
        jeq  @roll
        cmp  r0, #ON_BLADES
        jeq  @skate

        ; On foot.
        ldw  r0, [trick_wanted]
        test r0, r0
        jeq  @walk
        ldp  p0, [hero_speed]
        call put_on_blades
        stp  [hero_speed], p0
        jmp  @moved
@walk:  ldw  r0, [way]
        exts p1, r0
        itof p1, p1
        mulf p1, #RUN_SPEED
        movf p2, #RUN_PUSH
        ldp  p0, [hero_speed]
        cmpf p1, #0
        jne  @run
        movf p2, #RUN_STOP
@run:   call approach
        stp  [hero_speed], p0
        call turn_around
        jmp  @moved

@roll:  ; The slope counts for much more on the way down than on the way up.
        ldp  p0, [hero_speed]
        ldw  r7, [hero_angle]
        sin  p1, r7
        movp p2, p1
        mulf p2, p0
        movf p3, #ROLL_DOWN
        cmpf p2, #0
        jges @slope
        movf p3, #ROLL_UP
@slope: mulf p1, p3
        addf p0, p1
        ldw  r6, [way]
        exts p2, r6
        itof p2, p2                   ; the way she wants
        movf p1, #0
        test r6, r6
        jne  @wants
        movf p2, #ROLL_LOSS
        jmp  @rolled
@wants: movp p3, p2
        mulf p3, p0
        cmpf p3, #0
        jlts @back
        cmpf p3, #ROLL_SPEED
        jgts @fast
        movp p1, p2
        mulf p1, #ROLL_SPEED
        movf p2, #ROLL_PUSH
        jmp  @rolled
@back:  movf p2, #ROLL_BRAKE
        jmp  @rolled
@fast:  movf p2, #ROLL_LOSS
@rolled:
        call approach
        call limit_speed
        stp  [hero_speed], p0
        call turn_around
        jmp  @moved

@skate: ldp  p0, [hero_speed]
        ldw  r7, [hero_angle]
        sin  p1, r7
        mulf p1, #SKATE_SLOPE
        addf p0, p1
        ldw  r6, [way]
        movf p1, #0
        test r6, r6
        jne  @leans
        movf p2, #SKATE_REST
        jmp  @skated
@leans: exts p2, r6
        itof p2, p2
        movp p3, p2
        mulf p3, p0                   ; how fast she goes the way she wants
        cmpf p3, #-0.1
        jlts @brake
        movp p1, p2
        mulf p1, #SKATE_SPEED
        cmpf p3, #SKATE_SPEED
        movf p2, #SKATE_LOSS
        jgts @skated
        movf p2, #SKATE_PUSH
        jmp  @skated
@brake: movf p2, #SKATE_BRAKE
@skated:
        call approach
        call limit_speed
        stp  [hero_speed], p0
        call turn_around
        ; B, held, takes the blades off.
        ldw  r0, [off_held]
        test r0, r0
        jeq  @push
        ldw  r1, [held]
        test r1, #PAD_B
        jeq  @let_go
        add  r0, #1
        stw  [off_held], r0
        cmp  r0, #OFF_TIME
        jltu @push
        call blades_off
        jmp  @moved
@let_go:
        set  off_held, 0
@push:  ; And pressed, it gives a push when she is slow.
        ldw  r0, [trick_wanted]
        test r0, r0
        jeq  @stand
        ldw  r0, [push_rest]
        test r0, r0
        jne  @stand
        ldp  p0, [hero_speed]
        absf p0
        cmpf p0, #PUSH_SPEED
        jgts @stand
        addf p0, #1
        ldw  r2, [facing]
        exts p1, r2
        itof p1, p1
        mulf p0, p1
        stp  [hero_speed], p0
        set  trick_wanted, 0
        set  push_rest, 20
        effect sound_push
@stand: ; Standing still takes the blades off.
        ldp  p0, [hero_speed]
        absf p0
        cmpf p0, #0.2
        jges @rolls
        ldw  r0, [way]
        test r0, r0
        jne  @rolls
        ldw  r0, [still]
        add  r0, #1
        stw  [still], r0
        cmp  r0, #STILL_TIME + KICK_TIME
        jltu @moved
        set  flourish, FLOURISH
        call blades_off
        jmp  @moved
@rolls: set  still, 0

@moved: ldw  r0, [jump_wanted]
        test r0, r0
        jeq  move_on_ground

; Jump, from the ground or shortly after leaving it.
jump:   ldw  r0, [hero_state]
        cmp  r0, #ON_GROUND
        jne  jump_off
        ldw  r7, [hero_angle]
        ldp  p1, [hero_speed]
        cos  p0, r7
        mulf p0, p1
        stp  [hero_vx], p0
        sin  p0, r7
        mulf p0, p1
        ; A slope that goes down does not take away from the jump.
        cmpf p0, #0
        jlts @up
        movf p0, #0
@up:    stp  [hero_vy], p0
jump_off:
        ldw  r0, [hero_form]
        movf p1, #JUMP_SPEED
        cmp  r0, #AS_BALL
        jne  @high
        movf p1, #HOP_SPEED
@high:  ldp  p0, [hero_vy]
        subf p0, p1
        stp  [hero_vy], p0
        set  jump_rising, 1
        set  jump_wanted, 0
        set  coyote, 0
        set  hero_state, IN_AIR
        set  hero_angle, 0
        set  squash, 320
        effect sound_jump
        ret

; Look the way she goes. On foot that is what the pad says. On blades and as a ball she only follows the
; pad when she is almost still, so not while she brakes.
turn_around:
        ldw  r4, [way]
        ldw  r5, [hero_form]
        cmp  r5, #ON_FOOT
        jeq  @pad
        ldp  p0, [hero_speed]
        mov  r5, #1
        cmpf p0, #0.3
        jgts @turn
        mov  r5, #-1
        cmpf p0, #-0.3
        jlts @turn
@pad:   mov  r5, r4
        test r5, r5
        jeq  @done
@turn:  stw  [facing], r5
@done:  ret

; In: p0 = a speed. Out: p0 = the same, within `TOP_SPEED`.
limit_speed:
        cmpf p0, #TOP_SPEED
        jles @low
        movf p0, #TOP_SPEED
@low:   cmpf p0, #-TOP_SPEED
        jges @done
        movf p0, #-TOP_SPEED
@done:  ret

; ---- Walls

; What is in the way at a new place? Checks the side of her that goes ahead.
; In: p0 = x there, p1 = y, floating point; r4 = the way, 1 or -1.
; Out: r0 = the kind of block or 0, and the flags for it. p1 = its address, r2 is not kept.
        .var wall_x, 2                ; the column of pixels that was checked
in_the_way:
        pushp p4
        pushp p5
        pushp p6
        floor p0, p0
        floor p1, p1
        mov  r8, r0
        mov  r9, r2
        mov  r5, #HALF_WIDTH
        cmp  r4, #0
        jgts @side
        mov  r5, #-HALF_WIDTH
@side:  add  r8, r5
        stw  [wall_x], r8
        movp p5, #tall_checks
        ldw  r0, [hero_form]
        cmp  r0, #AS_BALL
        jne  @first
        movp p5, #ball_checks
@first: ; Slopes do not count here.
        ldw  r1, [p5]
        neg  r1
        add  r1, r9
        mov  r0, r8
        call cell_at
        mov  r12, r0
        call traits_of
        test r0, #SOLID
        jne  @found
@next:  addp p5, #2
        ldw  r1, [p5]
        test r1, r1
        jeq  @free
        neg  r1
        add  r1, r9
        mov  r0, r8
        call solid_at
        mov  r12, r0
        jne  @found
        jmp  @next
@free:  mov  r12, #0
@found: mov  r0, r12
        popp p6
        popp p5
        popp p4
        test r0, r0
        ret

; Something is in the way. Break it, flow into it or stop at it.
; In: r0 = its kind, p1 = its address, r4 = the way, p0 is lost. Out: Z is 0 if she can go on.
meet_wall:
        cmp  r0, #CRATE
        jne  @hard
        ; Balls and blades go through crates, unless they are almost still.
        push r4
        pushp p1
        call pace_across
        popp p1
        pop  r4
        absf p0
        ldw  r5, [hero_form]
        cmp  r5, #AS_BALL
        jeq  @ball
        cmp  r5, #ON_BLADES
        jne  @stop
        cmpf p0, #KEEP_ROLLING
        jlts @stop
        cmpf p0, #FLOW_SPEED - 0.3
        jges @break
        ; Without flow it costs her a little.
        ldp  p0, [hero_speed]
        mulf p0, #0.92
        stp  [hero_speed], p0
        ldp  p0, [hero_vx]
        mulf p0, #0.92
        stp  [hero_vx], p0
        jmp  @break
@ball:  cmpf p0, #KEEP_ROLLING
        jlts @stop
@break: call break_crate
        mov  r0, #1
        test r0, r0
        ret
@hard:  cmp  r0, #GRATE
        jne  @stop
        ldw  r5, [hero_form]
        cmp  r5, #AS_BALL
        jne  @stop
        ; Through it. She is in the block before the grate, so in the right row already.
        stw  [flow_x], r4
        set  flow_y, 0
        jmp  enter_grate
@stop:  ; Right up to it.
        ldw  r0, [wall_x]
        and  r0, #$FFF0
        cmp  r4, #0
        jgts @left
        add  r0, #16 + 2 * HALF_WIDTH + 1
@left:  sub  r0, #HALF_WIDTH + 1
        exts p0, r0
        itof p0, p0
        stp  [hero_x], p0
        movp p0, #0
        stp  [hero_speed], p0
        stp  [hero_vx], p0
        mov  r0, #0
        test r0, r0
        ret

; In: p1 = its address.
break_crate:
        mov  r0, #EMPTY
        pushp p1
        call change_cell
        popp p1
        call scatter_crate
        mov  r0, #50
        call add_points
        effect sound_break
        ret

; ---- Moving on the ground, in steps of up to 3 pixels

move_on_ground:
        pushp p4
        pushp p5
        pushp p6
        ldp  p0, [hero_speed]
        absf p0
        divf p0, #3
        ftoi p0, p0
        add  r0, #1
        stw  [steps_left], r0
        ext  p1, r0
        itof p1, p1
        ldp  p6, [hero_speed]
        divf p6, p1                   ; how far each step goes
@step:  ldw  r7, [hero_angle]
        cos  p0, r7
        mulf p0, p6
        stp  [step_x], p0
        sin  p1, r7
        mulf p1, p6
        stp  [step_y], p1
        ldp  p4, [hero_x]
        addf p4, p0
        ldp  p5, [hero_y]

        cmpf p6, #0
        jeq  @free
        mov  r4, #1
        jgts @side
        mov  r4, #-1
@side:  movp p0, p4
        movp p1, p5
        call in_the_way
        jeq  @free
        call meet_wall
        jeq  @done
        ldw  r0, [hero_state]
        cmp  r0, #ON_GROUND
        jne  @done
@free:  movp p0, p4
        movp p1, p5
        mov  r4, #9
        mov  r5, #9
        call find_ground
        jne  @ground
        ; Nothing below the middle of her. On foot, the edge can still hold her.
        ldw  r0, [hero_form]
        cmp  r0, #ON_FOOT
        jne  @leave
        call edge_holds
        jeq  @leave

@ground:
        ; At the end of a steep way up she takes off, if she is fast.
        ldw  r0, [hero_form]
        cmp  r0, #ON_FOOT
        jeq  @stay
        ldw  r0, [hero_angle]
        ldw  r1, [ground_angle]
        cmp  r0, r1
        jeq  @stay
        movp p1, p6
        cmp  r0, #STEEP
        jeq  @climbs
        cmp  r0, #-STEEP
        jne  @stay
        negf p1
@climbs:
        cmpf p1, #0
        jges @stay                    ; that way the slope goes down
        ldp  p0, [hero_speed]
        absf p0
        cmpf p0, #RAMP_SPEED
        jges @leave
@stay:  stp  [hero_x], p4
        ldp  p0, [ground_y]
        stp  [hero_y], p0
        ldw  r0, [ground_angle]
        stw  [hero_angle], r0
        ; Blades get on a rail that starts here.
        ldw  r0, [hero_form]
        cmp  r0, #ON_BLADES
        jne  @still
        ldw  r0, [rail_rest]
        test r0, r0
        jne  @still
        ldp  p5, [hero_y]
        pushp p6
        ldp  p6, [step_x]
        call find_rail_end
        popp p6
        jeq  @still
        ldp  p0, [hero_speed]
        call get_on_rail
        jmp  @done
@still: ldw  r0, [steps_left]
        sub  r0, #1
        stw  [steps_left], r0
        jne  @step
        ; A slow ball on a grate flows down through it.
        ldw  r0, [hero_form]
        cmp  r0, #AS_BALL
        jne  @flat
        ldw  r0, [ground_kind]
        cmp  r0, #GRATE
        jne  @flat
        ldw  r0, [refuse_grate]
        test r0, r0
        jne  @flat
        ldp  p0, [hero_speed]
        absf p0
        cmpf p0, #2
        jgts @flat
        set  flow_x, 0
        set  flow_y, 1
        call enter_grate
        jmp  @done
@flat:  call remember_ground
        jmp  @done

@leave: ; Off the ground, the way she was going.
        stp  [hero_x], p4
        ldw  r7, [hero_angle]
        ldp  p1, [hero_speed]
        cos  p0, r7
        mulf p0, p1
        stp  [hero_vx], p0
        sin  p0, r7
        mulf p0, p1
        stp  [hero_vy], p0
        ldp  p0, [step_y]
        ldp  p1, [hero_y]
        addf p0, p1
        stp  [hero_y], p0
        set  hero_state, IN_AIR
        set  hero_angle, 0
        set  jump_rising, 0
        set  coyote, COYOTE
@done:  popp p6
        popp p5
        popp p4
        ret

; Someone on foot can stand at the edge of level ground. In: p4 and p5 = her place. Out: Z is 0 if it holds.
edge_holds:
        movp p0, p4
        addf p0, #5
        call @look
        jne  @done
        movp p0, p4
        subf p0, #5
@look:  movp p1, p5
        mov  r4, #3
        mov  r5, #1
        call find_ground
        jeq  @done
        ldw  r0, [ground_angle]
        test r0, r0
        mov  r0, #0
        jne  @no
        mov  r0, #1
@no:    test r0, r0
@done:  ret

; Keep this place for after a fall, if it is level and wide.
remember_ground:
        ldw  r0, [hero_angle]
        test r0, r0
        jne  @done
        ldw  r0, [ground_kind]
        cmp  r0, #WALL
        jne  @done
        ldp  p1, [ground_cell]
        cmpp p1, #nowhere
        jeq  @done
        ldb  r0, [p1 - 1]
        cmp  r0, #WALL
        jne  @done
        ldb  r0, [p1 + 1]
        cmp  r0, #WALL
        jne  @done
        ldp  p0, [hero_x]
        stp  [safe_x], p0
        ldp  p0, [hero_y]
        stp  [safe_y], p0
@done:  ret

; ---- In the air

run_air:
        ldp  p0, [hero_vx]
        call choose_form
        ldw  r0, [coyote]
        test r0, r0
        jeq  @no_jump
        ldw  r0, [jump_wanted]
        test r0, r0
        jeq  @no_jump
        ; As if she still stood there.
        movp p0, #0
        ldp  p1, [hero_vy]
        cmpf p1, #0
        jlts @jump
        stp  [hero_vy], p0
@jump:  call jump_off
@no_jump:
        ; Gravity, and letting go of A.
        ldp  p0, [hero_vy]
        ldw  r2, [jump_rising]
        test r2, r2
        jeq  @pull
        ldw  r2, [held]
        test r2, #PAD_A
        jne  @pull
        set  jump_rising, 0
        ldp  p0, [hero_vy]
        cmpf p0, #-SHORT_JUMP
        jges @pull
        movf p0, #-SHORT_JUMP
@pull:  movf p1, #GRAVITY
        ldw  r4, [hero_form]
        cmp  r4, #AS_BALL
        jne  @heavy
        movf p1, #BALL_GRAVITY
@heavy: addf p0, p1
        cmpf p0, #FALL_SPEED
        jles @fell
        movf p0, #FALL_SPEED
@fell:  stp  [hero_vy], p0

        ; B: blades, or a trick.
        ldw  r0, [hero_form]
        cmp  r0, #ON_FOOT
        jne  @trick
        ldw  r0, [trick_wanted]
        test r0, r0
        jeq  @steer
        ldp  p0, [hero_vx]
        call put_on_blades
        stp  [hero_vx], p0
        jmp  @steer
@trick: cmp  r0, #ON_BLADES
        jne  @steer
        call run_trick
        ldw  r0, [trick]
        test r0, r0
        jne  move_in_air              ; no steering in the middle of one

@steer: ldw  r2, [way]
        test r2, r2
        jeq  move_in_air
        ldw  r0, [hero_form]
        cmp  r0, #ON_BLADES
        jeq  @look
        stw  [facing], r2
@look:  exts p1, r2
        itof p1, p1
        movf p2, #RUN_SPEED
        movf p3, #0.22
        cmp  r0, #ON_FOOT
        jeq  @push
        movf p2, #ROLL_SPEED
        movf p3, #0.06
        cmp  r0, #AS_BALL
        jeq  @push
        movf p2, #SKATE_SPEED
        movf p3, #0.12
@push:  ; Nothing to do if she is that fast already.
        ldp  p0, [hero_vx]
        mulf p0, p1
        cmpf p0, p2
        jges move_in_air
        mulf p1, p2
        movp p2, p3
        ldp  p0, [hero_vx]
        call approach
        stp  [hero_vx], p0
        ; fall through

; Move through the air, in steps of up to 3 pixels.
move_in_air:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        ldp  p0, [hero_vx]
        absf p0
        ldp  p1, [hero_vy]
        absf p1
        cmpf p0, p1
        jges @longer
        movp p0, p1
@longer:
        divf p0, #3
        ftoi p0, p0
        add  r0, #1
        stw  [steps_left], r0
@step:  ldw  r2, [steps_left]
        test r2, r2
        jeq  @done
        ldw  r4, [steps_left]
        sub  r4, #1
        stw  [steps_left], r4
        ; The rest of the way, divided by the steps that are left, would drift when a wall stops her, so
        ; each step is a fixed part of her speed.
        ldp  p6, [hero_vx]
        ldp  p7, [hero_vy]
        movp p0, p6
        absf p0
        movp p1, p7
        absf p1
        cmpf p0, p1
        jges @size
        movp p0, p1
@size:  divf p0, #3
        ftoi p0, p0
        add  r0, #1
        ext  p0, r0
        itof p0, p0
        divf p6, p0
        divf p7, p0

        ; Across.
        ldp  p4, [hero_x]
        ldp  p5, [hero_y]
        cmpf p6, #0
        jeq  @down
        mov  r4, #1
        jgts @side
        mov  r4, #-1
@side:  movp p0, p4
        addf p0, p6
        movp p1, p5
        call in_the_way
        jeq  @across
        call meet_wall
        jne  @through
        ldp  p4, [hero_x]
        movf p6, #0
        jmp  @down
@through:
        ldw  r0, [hero_state]
        cmp  r0, #IN_AIR
        jne  @done
@across:
        addf p4, p6
        stp  [hero_x], p4

@down:  addf p5, p7
        cmpf p7, #0
        jlts @rise
        ; Falling: is there ground between where she was and where she is?
        movp p0, p4
        movp p1, p5
        movp p2, p7
        ftoi p2, p2
        add  r4, #10
        mov  r5, #0
        call find_ground
        jne  @land
        ldw  r0, [hero_form]
        cmp  r0, #ON_FOOT
        jne  @rail
        call edge_holds
        jne  @land
@rail:  stp  [hero_y], p5
        ldw  r0, [hero_form]
        cmp  r0, #AS_BALL
        jeq  @step
        ldw  r0, [rail_rest]
        ldw  r1, [stunned]
        or   r0, r1
        jne  @step
        call find_rail
        jeq  @step
        call catch_rail
        jmp  @done

@rise:  ; Her head.
        movp p0, p4
        floor p0, p0
        mov  r12, r0                  ; p6 is not needed again in this step
        movp p1, p5
        floor p1, p1
        mov  r13, r2
        mov  r0, r12
        mov  r1, r13
        sub  r1, #SMALL
        ldw  r2, [hero_form]
        cmp  r2, #AS_BALL
        jeq  @head
        sub  r1, #TALL - SMALL
@head:  call solid_at
        jne  @bump
        stp  [hero_y], p5
        ; A slope that comes toward her.
        mov  r0, r12
        mov  r1, r13
        sub  r1, #1
        call solid_at
        jeq  @step
        call traits_of
        test r0, #SLOPED
        jeq  @step
        movp p0, p4
        movp p1, p5
        mov  r4, #16
        mov  r5, #0
        call find_ground
        jeq  @step
        jmp  @land
@bump:  cmp  r0, #GRATE
        jne  @hard
        ldw  r2, [hero_form]
        cmp  r2, #AS_BALL
        jne  @hard
        set  flow_x, 0
        set  flow_y, -1
        call enter_grate
        jmp  @done
@hard:  movp p0, #0
        stp  [hero_vy], p0
        stw  [jump_rising], r0
        jmp  @step

@land:  ; A heavy ball breaks a crate below it, and bounces.
        ldw  r0, [ground_kind]
        cmp  r0, #CRATE
        jne  @hold
        ldw  r0, [hero_form]
        cmp  r0, #AS_BALL
        jne  @hold
        ldp  p0, [hero_vy]
        cmpf p0, #3
        jlts @hold
        ldp  p1, [ground_cell]
        call break_crate
        movf p0, #-3.0
        stp  [hero_vy], p0
        jmp  @done
@hold:  ldp  p0, [ground_y]
        stp  [hero_y], p0
        call land
@done:  popp p7
        popp p6
        popp p5
        popp p4
        ret

; On the ground again, which `find_ground` has found.
land:   ldw  r7, [ground_angle]
        stw  [hero_angle], r7
        set  hero_state, ON_GROUND
        set  jump_rising, 0
        ldp  p0, [hero_vy]
        ftoi p0, p0
        shl  r0, #3
        neg  r0
        add  r0, #240
        stw  [squash], r0             ; flatter after a longer fall
        ; What she keeps is her speed along the ground.
        cos  p0, r7
        ldp  p1, [hero_vx]
        mulf p0, p1
        ldw  r2, [hero_form]
        cmp  r2, #ON_FOOT
        jeq  @keep
        sin  p1, r7
        ldp  p2, [hero_vy]
        mulf p1, p2
        addf p0, p1
@keep:  call limit_speed
        stp  [hero_speed], p0
        effect sound_land
        jmp  land_tricks

; ---- On a rail

; Fall onto a rail, which `find_rail` has found.
catch_rail:
        ldw  r0, [hero_form]
        cmp  r0, #ON_BLADES
        jeq  @on
        set  hero_form, ON_BLADES
@on:    ldp  p3, [caught]
        ldp  p0, [p3 + PART_ACROSS]
        ldp  p1, [hero_vx]
        mulf p0, p1
        ldp  p1, [p3 + PART_DOWN]
        ldp  p2, [hero_vy]
        mulf p1, p2
        addf p0, p1
        ; Never so slow that she gets stuck there.
        movp p1, p0
        absf p1
        cmpf p1, #2.5
        jges @fast
        ldw  r2, [facing]
        exts p0, r2
        itof p0, p0
        mulf p0, #2.5
@fast:  pushp p0
        set  squash, 200
        call land_on_rail
        popp p0
        ; fall through

; In: p0 = her speed along it; `caught` is the part.
get_on_rail:
        call limit_speed
        stp  [hero_speed], p0
        ldp  p0, [caught]
        stp  [hero_part], p0
        ldp  p0, [caught_at]
        stp  [hero_along], p0
        set  hero_state, ON_RAIL
        set  jump_rising, 0
        set  loop_way, 0
        effect sound_rail
        jmp  place_on_rail

; Her place and angle from the part she is on.
place_on_rail:
        ldp  p3, [hero_part]
        ldp  p2, [hero_along]
        ldp  p0, [p3 + PART_ACROSS]
        mulf p0, p2
        ldp  p1, [p3 + PART_X]
        addf p0, p1
        stp  [hero_x], p0
        ldp  p0, [p3 + PART_DOWN]
        mulf p0, p2
        ldp  p1, [p3 + PART_Y]
        addf p0, p1
        stp  [hero_y], p0
        ldw  r0, [p3 + PART_ANGLE]
        stw  [hero_angle], r0
        ret

run_rail:
        ldp  p3, [hero_part]
        ldw  r0, [p3 + PART_BEND]
        cmp  r0, #-LOOP_BEND
        jlts @loop
        ; The slope and a little loss. Holding the way she goes keeps her at the speed of skating.
        ldw  r7, [hero_angle]
        sin  p0, r7
        mulf p0, #RAIL_SLOPE
        ldp  p1, [hero_speed]
        addf p0, p1
        movf p1, #0
        movf p2, #RAIL_LOSS
        ldw  r6, [way]
        test r6, r6
        jeq  @slide
        exts p3, r6
        itof p3, p3
        movp p2, p0
        mulf p2, p3                   ; her speed, the way that she wants
        cmpf p2, #SKATE_SPEED
        jges @fast
        cmpf p2, #-2
        jlts @fast
        movf p1, #SKATE_SPEED
        mulf p1, p3
        movf p2, #0.05
        jmp  @slide
@fast:  movf p2, #RAIL_LOSS
@slide: call approach
        jmp  @go

@loop:  ; A loop is a thrill and not a test. In flow it speeds her up. Slower, she feels how steep it is,
        ; but gets around as long as she holds the way.
        ldp  p0, [hero_speed]
        ldw  r6, [way]
        exts p3, r6
        itof p3, p3
        movp p2, p0
        mulf p2, p3
        cmpf p2, #FLOW_SPEED - 0.2
        jlts @slow
        movp p1, p3
        mulf p1, #LOOP_PUSH
        addf p0, p1
        jmp  @round
@slow:  ldw  r4, [hero_angle]
        sin  p1, r4
        mulf p1, #LOOP_SLOPE
        addf p0, p1
        cmpf p3, #0
        jeq  @round
        movp p2, p0
        mulf p2, p3
        cmpf p2, #LOOP_LEAST
        jges @round
        movp p1, p3
        mulf p1, #LOOP_LEAST
        movf p2, #0.3
        call approach
@round: ; Upside down, remember which way she goes around.
        ldp  p3, [hero_part]
        ldp  p1, [p3 + PART_ACROSS]
        cmpf p1, #-0.9
        jgts @go
        mov  r4, #1
        cmpf p0, #0
        jgts @over
        mov  r4, #-1
@over:  stw  [loop_way], r4
@go:    call limit_speed
        stp  [hero_speed], p0
        set  facing, 1
        ldp  p0, [hero_speed]
        cmpf p0, #0
        jges @right
        set  facing, -1
@right: call run_trick

        ldw  r0, [jump_wanted]
        test r0, r0
        jne  @jump
        ldw  r0, [held]
        test r0, #PAD_DOWN
        jne  @drop

        ; Along it, from part to part.
        ldp  p0, [hero_along]
        ldp  p1, [hero_speed]
        addf p0, p1
@part:  ldp  p3, [hero_part]
        cmpf p0, #0
        jlts @before
        ldp  p1, [p3 + PART_LENGTH]
        cmpf p0, p1
        jles @there
        ldp  p2, [p3 + PART_NEXT]
        cmpp p2, #0
        jeq  @off
        subf p0, p1
        stp  [hero_part], p2
        jmp  @part
@before:
        ldp  p2, [p3 + PART_PREV]
        cmpp p2, #0
        jeq  @off
        ldp  p1, [p2 + PART_LENGTH]
        addf p0, p1
        stp  [hero_part], p2
        jmp  @part
@there: stp  [hero_along], p0
        ldw  r4, [loop_way]
        test r4, r4
        jeq  place_on_rail
        ldw  r0, [p3 + PART_BEND]
        cmp  r0, #-LOOP_BEND
        jlts place_on_rail
        call end_loop
        jmp  place_on_rail

@off:   ; Past its end.
        stp  [hero_along], p0
        call place_on_rail
        set  rail_rest, 4
        jmp  leave_rail
@drop:  set  rail_rest, 15
        jmp  leave_rail
@jump:  set  rail_rest, 6
        call leave_rail
        ; Upside down, there is nothing to push against.
        ldp  p3, [hero_part]
        ldp  p0, [p3 + PART_ACROSS]
        cmpf p0, #0
        jges jump_off
        set  jump_wanted, 0
        ret

; Out of the loop. If she went all the way around it counts like a trick, and in flow it throws her out.
; In: r4 = the way she went at the top.
end_loop:
        set  loop_way, 0
        exts p0, r4
        itof p0, p0
        ldp  p1, [hero_speed]
        mulf p0, p1
        cmpf p0, #0
        jlts @done                    ; she slid back
        mov  r4, #200
        movf p3, #0
        cmpf p0, #FLOW_SPEED - 0.2
        jlts @pay
        mov  r4, #500
        movf p3, #1.2
@pay:   call keep
        set  rail_pays, 1
        call sparkle
        call sparkle
@done:  ret
        .var loop_way, 2              ; 1 or -1 once she has been upside down in one, or 0

leave_rail:
        ldp  p3, [hero_part]
        ldp  p2, [hero_speed]
        ldp  p0, [p3 + PART_ACROSS]
        mulf p0, p2
        stp  [hero_vx], p0
        ldp  p0, [p3 + PART_DOWN]
        mulf p0, p2
        stp  [hero_vy], p0
        set  hero_state, IN_AIR
        set  hero_angle, 0
        set  coyote, 0
        ldp  p0, [hero_vx]
        jmp  choose_form

; ---- Through a grate

GRATE_SPEED = 1.5

; `flow_x` and `flow_y` say which way. Out: Z is 0.
enter_grate:
        ; The first bit of the way, so that she touches it.
        ldw  r2, [flow_x]
        exts p0, r2
        itof p0, p0
        mulf p0, #3
        ldp  p1, [hero_x]
        addf p0, p1
        stp  [hero_x], p0
        ldw  r2, [flow_y]
        exts p0, r2
        itof p0, p0
        mulf p0, #3
        ldp  p1, [hero_y]
        addf p0, p1
        stp  [hero_y], p0
        set  hero_state, FLOWING
        set  hero_angle, 0
        effect sound_melt
        mov  r0, #1
        test r0, r0
        ret

run_grate:
        pushp p4
        ldw  r0, [flow_x]
        exts p0, r0
        itof p0, p0
        mulf p0, #GRATE_SPEED
        ldp  p1, [hero_x]
        addf p1, p0
        ; Up or down, she goes to the middle of the block.
        ldw  r0, [flow_y]
        test r0, r0
        jeq  @across
        floor p2, p1
        and  r4, #$FFF0
        add  r4, #8
        exts p2, r4
        itof p2, p2
        movp p0, p1
        movp p1, p2
        movf p2, #1
        call approach
        movp p1, p0
@across:
        stp  [hero_x], p1
        ldw  r0, [flow_y]
        exts p0, r0
        itof p0, p0
        mulf p0, #GRATE_SPEED
        ldp  p1, [hero_y]
        addf p1, p0
        stp  [hero_y], p1
        ; She is out once neither end of her is in it. A block is a little longer than she is.
        floor p1, p1
        ldp  p0, [hero_x]
        floor p0, p0
        mov  r8, r0
        mov  r9, r2
        sub  r9, #SMALL / 2
        ldw  r0, [flow_x]
        ldw  r1, [flow_y]
        call @end
        jeq  @done
        ldw  r0, [flow_x]
        ldw  r1, [flow_y]
        neg  r0
        neg  r1
        call @end
        jeq  @done
        ; Out, into the air on the other side.
        ldw  r0, [flow_x]
        exts p0, r0
        itof p0, p0
        mulf p0, #GRATE_SPEED
        stp  [hero_vx], p0
        movf p0, #0
        ldw  r2, [flow_y]
        test r2, r2
        jges @fall
        set  refuse_grate, 1
        movf p0, #-3.5
@fall:  stp  [hero_vy], p0
        set  hero_state, IN_AIR
        set  jump_rising, 0
        set  jump_wanted, 0
        set  coyote, 0
        set  squash, 340
@done:  popp p4
        ret

; Is one of her ends in a grate? In: r8 and r9 = the middle of her, r0 and r1 = the way to that end, each
; -1, 0 or 1. Out: Z is 1 if so.
@end:   mov  r5, #SMALL / 2 - 1
        muls p3, r0, r5
        mov  r4, r6
        muls p3, r1, r5
        mov  r0, r8
        add  r0, r4
        mov  r1, r9
        add  r1, r6
        call cell_at
        cmp  r0, #GRATE
        ret

; ---- What she touches

touch_blocks:
        pushp p4
        ldp  p0, [hero_x]
        floor p0, p0
        mov  r8, r0
        ldp  p0, [hero_y]
        floor p0, p0
        mov  r9, r0
        mov  r1, #3
        call @touch
        ldw  r1, [hero_form]
        cmp  r1, #AS_BALL
        jeq  @done
        mov  r1, #TALL / 2
        call @touch
        mov  r1, #TALL - 4
        call @touch
@done:  popp p4
        ret

; In: r1 = how far up from her soles.
@touch: neg  r1
        add  r1, r9
        mov  r0, r8
        call cell_at
        cmp  r0, #CHECKPOINT
        jeq  @checkpoint
        ext  p2, r0
        shlp p2, #3
        addp p2, #blocks
        ldw  r1, [p2 + BLOCK_TRAITS]
        test r1, #HEALS
        jne  heal
        test r1, #HURTS
        jeq  @nothing
        ldw  r0, [p2 + BLOCK_VALUE]
        jmp  hurt
@nothing:
        ret
@checkpoint:
        ; She starts again in front of it.
        pushp p1
        movp p0, p1
        subp p0, #cells
        mov  r2, r0
        shrp p0, #10
        add  r0, #1
        shl  r0, #4
        ext  p0, r0
        itof p0, p0
        stp  [start_y], p0
        and  r2, #STAGE_STRIDE - 1
        shl  r2, #4
        add  r2, #8
        ext  p0, r2
        itof p0, p0
        stp  [start_x], p0
        popp p1
        mov  r0, #REACHED
        call change_cell
        effect sound_checkpoint
        ret

; Below the stage.
check_fall:
        ldw  r2, [stage_height]
        shl  r2, #4
        add  r2, #48
        ext  p1, r2
        itof p1, p1
        ldp  p0, [hero_y]
        cmpf p0, p1
        jlts @done
        set  safe, 0
        mov  r0, #5
        call hurt
        ldw  r0, [hero_state]
        cmp  r0, #GONE
        jeq  @done
        ldp  p0, [safe_x]
        stp  [hero_x], p0
        ldp  p0, [safe_y]
        stp  [hero_y], p0
        movp p0, #0
        stp  [hero_vx], p0
        stp  [hero_vy], p0
        call place_hair
        jmp  place_camera
@done:  ret

; Until she starts again.
run_gone:
        ldw  r0, [gone_time]
        sub  r0, #1
        stw  [gone_time], r0
        jeq  begin
        ret
