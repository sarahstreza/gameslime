; Tricks and what they pay, the chain, points and health.
;
; A trick runs for some frames. When it is over, its points and its push are kept until she lands, and
; only then they count. Landing when most of it is done costs a little speed. Before that she falls, and
; keeps enough of her speed and her chain to go on.

        .var trick, 2                 ; 1 + where the one that runs is in `trick_list`, or 0
        .var trick_time, 2            ; frames of it that are over
        .var trick_frames, 2          ; how many it has
        .var last_trick, 2            ; the one before in this chain, or 0
        .var stumble, 2               ; frames until she stands well again
        .var kept_points, 2           ; until she lands
        .var kept_push, 4
        .var kept_tricks, 2
        .var chain, 2                 ; tricks and rails in a row
        .var chain_left, 2            ; frames without flow until it ends
        .var points, 4
        .var health, 2
        .var gone_time, 2

MOST_HEALTH = 20
MERCY       = 3                       ; a trick with this many frames left counts as done
ENOUGH      = 70                      ; how many percent of one she needs to stay on her feet
STUMBLE_KEEPS = 0.88                  ; how much of her speed is left after that
SPLAT_KEEPS = 0.6                     ; and after a fall
CHAIN_TIME  = 90
MOST_TIMES  = 20                      ; the chain grows on, but points are never more than times this
SPLAT_TIME  = 26
STUMBLE_TIME = 14
SAFE_TIME   = 75
STUNNED_TIME = 24

        .macro trick_line frames, push, points
        .word \frames, \points
        .float \push
        .endm
TRICK_FRAMES = 0
TRICK_POINTS = 2
TRICK_PUSH   = 4
TRICK_SIZE   = 8
SPIN = 1
GRAB = 1 + TRICK_SIZE
FLIP = 1 + 2 * TRICK_SIZE

trick_list:
        trick_line 18, 0.7, 100       ; a spin
        trick_line 30, 1.4, 250       ; a grab
        trick_line 38, 2.4, 600       ; a flip, which takes most of a jump from level ground

; Go on with a trick, or start one. For blades in the air or on a rail.
run_trick:
        ldw  r0, [trick]
        test r0, r0
        jeq  @start
        ldw  r1, [trick_time]
        add  r1, #1
        stw  [trick_time], r1
        ldw  r2, [trick_frames]
        cmp  r1, r2
        jltu @done
        call finish_trick
        ldw  r0, [hero_state]
        cmp  r0, #ON_RAIL
        jne  @start
        call pay                      ; on a rail there is nothing to wait for
@start: ldw  r0, [trick_wanted]
        test r0, r0
        jeq  @done
        set  trick_wanted, 0
        set  trick_time, 0
        ; Up is a flip, against the way she goes is a grab, and anything else a spin.
        mov  r4, #FLIP
        ldw  r0, [held]
        test r0, #PAD_UP
        jne  @chosen
        mov  r4, #SPIN
        ldw  r0, [way]
        ldw  r1, [facing]
        add  r0, r1
        jne  @chosen
        mov  r4, #GRAB
@chosen:
        stw  [trick], r4
        ext  p1, r4
        addp p1, #trick_list - 1
        ldw  r0, [p1 + TRICK_FRAMES]
        stw  [trick_frames], r0
        effect sound_trick
@done:  ret

; Keep what the trick pays. One that is not the same as the last pays double, and pushes more.
finish_trick:
        ldw  r4, [trick]
        test r4, r4
        jeq  @done
        push r8
        mov  r8, #0                   ; 1 if it is another one
        ldw  r0, [last_trick]
        test r0, r0
        jeq  @same
        cmp  r0, r4
        jeq  @same
        mov  r8, #1
@same:  stw  [last_trick], r4
        mov  r0, r4
        mov  r1, r8
        call show_trick
        ldw  r4, [trick]
        ext  p1, r4
        addp p1, #trick_list - 1
        ldw  r4, [p1 + TRICK_POINTS]
        ldp  p3, [p1 + TRICK_PUSH]
        test r8, r8
        jeq  @keep
        shl  r4, #1
        mulf p3, #1.4
@keep:  call keep
        set  trick, 0
        pop  r8
@done:  ret

; Something that counts as a trick. In: r4 = its points, p3 = its push.
keep:   ldw  r0, [kept_tricks]
        add  r0, #1
        stw  [kept_tricks], r0
        ; Its points, times how long the chain will be then.
        ldw  r1, [chain]
        add  r1, r0
        cmp  r1, #MOST_TIMES
        jleu @times
        mov  r1, #MOST_TIMES
@times: mul  p0, r1, r4
        ldw  r2, [kept_points]
        add  r0, r2
        stw  [kept_points], r0
        ldp  p0, [kept_push]
        addf p0, p3
        stp  [kept_push], p0
        ret

; Forget about tricks that have not been landed.
drop_tricks:
        movp p0, #0
        stp  [kept_push], p0
        stw  [kept_points], r0
        stw  [kept_tricks], r0
        stw  [trick], r0
        ret

; Pay what was kept: points, and speed the way she goes.
pay:    ldw  r0, [kept_tricks]
        test r0, r0
        jne  pay_now
        ret
pay_now:
        ldw  r1, [chain]
        ldw  r0, [kept_tricks]
        add  r1, r0
        stw  [chain], r1
        set  chain_left, CHAIN_TIME
        ldw  r0, [kept_points]
        call add_points
        call show_points
        ldp  p0, [kept_push]
        ldp  p1, [hero_speed]
        cmpf p1, #0
        jges @add
        negf p0
@add:   addf p0, p1
        call limit_speed
        stp  [hero_speed], p0
        effect sound_pay
        jmp  drop_tricks

; She is on the ground again.
land_tricks:
        ldw  r0, [hero_form]
        cmp  r0, #ON_BLADES
        jne  drop_tricks
        ldw  r0, [trick]
        test r0, r0
        jeq  pay
        ldw  r5, [trick_frames]
        ldw  r1, [trick_time]
        mov  r0, r5
        sub  r0, r1
        cmp  r0, #MERCY
        jgtu @rough
        call finish_trick
        jmp  pay
@rough: ; How much of it is done?
        mov  r0, #100
        mul  p1, r1, r0
        div  p1, p1, r5
        cmp  r2, #ENOUGH
        jltu @fall
        ; Enough. Half of its points, and it does not count for the chain.
        ldw  r0, [trick]
        ext  p1, r0
        addp p1, #trick_list - 1
        ldw  r1, [p1 + TRICK_POINTS]
        shr  r1, #1
        ldw  r0, [kept_points]
        add  r0, r1
        stw  [kept_points], r0
        call pay_now
        ldp  p0, [hero_speed]
        mulf p0, #STUMBLE_KEEPS
        stp  [hero_speed], p0
        set  stumble, STUMBLE_TIME
        set  squash, 190
        mov  r0, #2
        call splash
        effect sound_stumble
        ret
@fall:  call drop_tricks
        ldw  r0, [chain]
        shr  r0, #1
        stw  [chain], r0
        set  last_trick, 0
        ldp  p0, [hero_speed]
        mulf p0, #SPLAT_KEEPS
        stp  [hero_speed], p0
        set  splat, SPLAT_TIME
        set  squash, 150
        mov  r0, #6
        call splash
        effect sound_splat
        ret

; She is on a rail, which counts like a trick. One that still runs goes on there.
land_on_rail:
        ; Its push is small, and all of it comes a moment later, from `count_chain`.
        mov  r4, #50
        movf p3, #0.3
        call keep
        set  rail_pays, 1
        ret
        .var rail_pays, 2

lose_chain:
        set  chain, 0
        set  chain_left, 0
        set  last_trick, 0
        ret

; Once a frame: the chain ends some time after flow does. In the air and on a rail it waits.
count_chain:
        ldw  r0, [rail_pays]
        test r0, r0
        jeq  @count
        set  rail_pays, 0
        ldw  r0, [hero_state]
        cmp  r0, #ON_RAIL
        jne  @count
        call pay
@count: ldw  r0, [flow]
        test r0, r0
        jne  @full
        ldw  r0, [hero_state]
        cmp  r0, #ON_GROUND
        jne  @done
        ldw  r0, [chain_left]
        test r0, r0
        jeq  @done
        sub  r0, #1
        stw  [chain_left], r0
        jeq  lose_chain
@done:  ret
@full:  ldw  r0, [chain]
        test r0, r0
        jeq  @done
        set  chain_left, CHAIN_TIME
        ret

; Is she in flow? In the air it stays as it was, unless a wall stopped her.
see_flow:
        ldw  r4, [hero_form]
        cmp  r4, #ON_BLADES
        jne  @none
        ldw  r5, [flow]
        ldw  r4, [hero_state]
        cmp  r4, #IN_AIR
        jeq  @air
        ldp  p0, [hero_speed]
        absf p0
        test r5, r5
        jne  @lasts
        cmpf p0, #FLOW_SPEED
        jlts @done
        set  flow, 1
        effect sound_flow
@done:  ret
@lasts: ; It ends a little below where it starts, or it would flicker.
        cmpf p0, #FLOW_SPEED - 0.2
        jges @done
@none:  set  flow, 0
        ret
@air:   ldp  p0, [hero_vx]
        absf p0
        cmpf p0, #2.5
        jlts @none
        ret

; In: r0 = how many.
add_points:
        ext  p0, r0
        ldp  p1, [points]
        addp p0, p1
        cmpp p0, #9_999_999
        jleu @fits
        movp p0, #9_999_999
@fits:  stp  [points], p0
        ret

; ---- Health

; Something hurts her. Light hits slow her down. Others throw her back, off her blades.
; In: r0 = how much slime she loses.
hurt:   ldw  r1, [safe]
        ldw  r2, [splat]
        or   r1, r2
        ldw  r2, [stunned]
        or   r1, r2
        jne  @done
        ldw  r1, [hero_state]
        cmp  r1, #FLOWING
        jeq  @done
        push r8
        mov  r8, r0
        set  safe, SAFE_TIME
        ldw  r0, [health]
        sub  r0, r8
        jgts @alive
        mov  r0, #0
@alive: stw  [health], r0
        mov  r0, r8
        shl  r0, #1
        add  r0, #2
        call splash
        call drop_tricks
        call lose_chain
        ldw  r0, [health]
        test r0, r0
        jeq  @gone
        effect sound_hurt
        cmp  r8, #3
        jltu @light
        set  hero_state, IN_AIR
        set  hero_form, ON_FOOT
        set  hero_angle, 0
        set  jump_rising, 0
        set  coyote, 0
        set  stunned, STUNNED_TIME
        ldw  r2, [facing]
        exts p0, r2
        itof p0, p0
        mulf p0, #-2.0
        stp  [hero_vx], p0
        setf hero_vy, -3.5
        jmp  @end
@light: ldp  p0, [hero_speed]
        mulf p0, #0.6
        stp  [hero_speed], p0
        ldp  p0, [hero_vx]
        mulf p0, #0.6
        stp  [hero_vx], p0
        jmp  @end
@gone:  set  hero_state, GONE
        set  gone_time, 80
        set  flow, 0
        mov  r0, #30
        call splash
        effect sound_gone
@end:   pop  r8
@done:  ret

; A glen gives her some back, bit by bit.
heal:   ldw  r0, [ticks]
        and  r0, #7
        jne  @done
        ldw  r0, [health]
        cmp  r0, #MOST_HEALTH
        jgeu @done
        add  r0, #1
        stw  [health], r0
        effect sound_heal
        jmp  sparkle
@done:  ret
