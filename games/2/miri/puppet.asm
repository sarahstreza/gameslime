; How Miri looks: her pose, how she turns and stretches, her hair, and the trail behind her in flow.

        .var squash, 2                ; how tall she is drawn, in 256ths; goes back to 256 by itself
        .var drawn_angle, 2           ; follows `hero_angle`
        .var run_way, 4               ; how far she has run, for her legs, floating point
        .var body_x, 2                ; the middle of her image, in the stage
        .var body_y, 2

HERO = table + HERO_SPRITE * SPRITE_SIZE
MIDDLE_UP  = 25.0                     ; from her soles to the middle of her image
BALL_UP    = 9.0

draw_hero:
        pushp p4
        ; Go back to her usual height.
        ldw  r0, [squash]
        mov  r1, #256
        sub  r1, r0
        sar  r1, #2
        add  r0, r1
        stw  [squash], r0
        ; Turn toward the angle that she should have. On foot she stays upright.
        ldw  r1, [hero_angle]
        ldw  r0, [hero_form]
        cmp  r0, #ON_FOOT
        jne  @turns
        mov  r1, #0
@turns: ldw  r0, [drawn_angle]
        sub  r1, r0
        ldw  r2, [hero_state]
        cmp  r2, #ON_RAIL
        jeq  @at_once
        sar  r1, #2
@at_once:
        add  r0, r1
        stw  [drawn_angle], r0

        ldw  r0, [held]
        test r0, r0
        jeq  @same
        set  idle, 0
@same:
        ; What does not change much.
        mov  r0, #0
        stw  [HERO + SPRITE_PALETTE], r0
        stw  [HERO + SPRITE_SHEAR], r0
        mov  r0, #256
        stw  [HERO + SPRITE_ALPHA], r0
        ldw  r0, [hero_state]
        cmp  r0, #GONE
        jeq  @hidden
        ; She blinks while nothing can hurt her.
        ldw  r0, [safe]
        test r0, #4
        jne  @hidden
        mov  r0, #MODE_INDEXED | MODE_TRANSFORM | SPRITE_LAYER1
        stw  [HERO + SPRITE_MODE], r0
        ldw  r0, [hero_form]
        cmp  r0, #AS_BALL
        jeq  @ball
        call draw_girl
        jmp  @trail
@ball:  call draw_ball
        jmp  @trail
@hidden:
        mov  r0, #0
        stw  [HERO + SPRITE_MODE], r0
@trail: call draw_hair
        call draw_trail
        popp p4
        ret

; Put the middle of her image this far from her soles. In: p3 = how far, r8 = half its width, r9 = half
; its height.
place_body:
        ldw  r4, [drawn_angle]
        sin  p0, r4
        mulf p0, p3
        ldp  p1, [hero_x]
        addf p0, p1
        floor p0, p0
        stw  [body_x], r0
        ldw  r1, [view_x]
        sub  r0, r1
        sub  r0, r8
        stw  [HERO + SPRITE_X], r0
        cos  p0, r4
        mulf p0, p3
        negf p0
        ldp  p1, [hero_y]
        addf p0, p1
        floor p0, p0
        stw  [body_y], r0
        ldw  r1, [view_y]
        sub  r0, r1
        sub  r0, r9
        stw  [HERO + SPRITE_Y], r0
        ret

draw_ball:
        movf p3, #BALL_UP
        mov  r8, #11
        mov  r9, #10
        call place_body
        mov  r0, #22
        stw  [HERO + SPRITE_WIDTH], r0
        mov  r0, #20
        stw  [HERO + SPRITE_HEIGHT], r0
        ldw  r0, [drawn_angle]
        stw  [HERO + SPRITE_ANGLE], r0
        ; Rolling, she takes turns to be round and flat. Still, she wobbles.
        ldp  p0, [hero_speed]
        absf p0
        ldw  r2, [ticks]
        shr  r2, #3
        and  r2, #7
        ext  p1, r2
        addp p1, #wobbles
        ldb  r2, [p1]
        cmpf p0, #0.2
        jlts @image
        ldp  p1, [run_way]
        addf p0, p1
        stp  [run_way], p0
        ftoi p0, p0
        mov  r2, r0
        shr  r2, #4
        and  r2, #1
@image: mov  r0, r2
        mov  r1, #22 * 20
        mul  p0, r0, r1
        addp p0, #BALL_IMAGES
        stp  [HERO + SPRITE_IMAGE], p0
        ldw  r0, [squash]
        mov  r1, #512
        sub  r1, r0
        ; In a grate she is long and thin.
        ldw  r2, [hero_state]
        cmp  r2, #FLOWING
        jne  @scale
        mov  r0, #420
        mov  r1, #110
        ldw  r2, [flow_x]
        test r2, r2
        jeq  @scale
        mov  r0, #110
        mov  r1, #420
@scale: stw  [HERO + SPRITE_SCALE_Y], r0
        ldw  r2, [facing]
        muls p0, r1, r2
        stw  [HERO + SPRITE_SCALE_X], r0
        ret

wobbles: .byte 0, 1, 0, 2, 0, 1, 3, 3

draw_girl:
        call choose_pose              ; r8 = the image
        stw  [pose], r8
        mov  r0, #56 * 56
        mul  p0, r8, r0
        addp p0, #HERO_IMAGES
        stp  [HERO + SPRITE_IMAGE], p0
        movf p3, #MIDDLE_UP
        mov  r8, #28
        mov  r9, #28
        call place_body
        mov  r0, #56
        stw  [HERO + SPRITE_WIDTH], r0
        stw  [HERO + SPRITE_HEIGHT], r0
        ; Taller means thinner.
        ldw  r0, [squash]
        stw  [HERO + SPRITE_SCALE_Y], r0
        mov  r1, #512
        sub  r1, r0
        ldw  r2, [facing]
        muls p2, r1, r2               ; r4 = her width
        ldw  r5, [drawn_angle]
        ; Tricks turn her.
        ldw  r6, [trick]
        test r6, r6
        jeq  @draw
        ldw  r7, [trick_time]
        ext  p1, r7
        shlp p1, #16
        ldw  r7, [trick_frames]
        divs p1, p1, r7               ; how much of a turn is done
        cmp  r6, #FLIP
        jeq  @flip
        cmp  r6, #GRAB
        jeq  @lean
        ; A spin, as if she turned around a post: twice as wide as she looks from each side.
        shl  r2, #1
        cos  p0, r2
        exts p1, r4
        itof p1, p1
        mulf p0, p1
        ftoi p0, p0
        mov  r4, r0
        add  r0, #24
        cmp  r0, #48
        jgtu @draw
        mov  r4, #24                  ; never so thin that she is gone
        jmp  @draw
@flip:  ldw  r7, [facing]
        muls p0, r2, r7
        add  r5, r0
        jmp  @draw
@lean:  ; Lean back and return.
        shr  r2, #1
        sin  p0, r2
        ldw  r7, [facing]
        exts p1, r7
        itof p1, p1
        mulf p0, p1
        mulf p0, #-6000.0
        ftoi p0, p0
        add  r5, r0
@draw:  ; On her hands she is upside down, after a quick kick.
        call on_hands
        jeq  @upright
        cmp  r0, #8
        jltu @kicks
        mov  r0, #8
@kicks: shl  r0, #12
        add  r5, r0
@upright:
        stw  [HERO + SPRITE_SCALE_X], r4
        stw  [HERO + SPRITE_ANGLE], r5
        ret

; Out: r0 = for how many frames she has been on her hands, Z is 1 if she is not.
on_hands:
        ldw  r0, [flourish]
        test r0, r0
        jeq  @blades
        mov  r1, #FLOURISH + KICK_TIME + 1
        sub  r1, r0
        ; Down again at the end.
        cmp  r0, #8
        jgeu @there
        mov  r1, r0
@there: mov  r0, r1
        test r0, r0
        ret
@blades:
        mov  r0, #0
        ldw  r1, [hero_form]
        cmp  r1, #ON_BLADES
        jne  @done
        ldw  r1, [still]
        cmp  r1, #STILL_TIME
        jltu @done
        mov  r0, r1
        sub  r0, #STILL_TIME - 1
@done:  test r0, r0
        ret

        .var pose, 2
        .var idle, 2                  ; frames that nothing has been held
SIT_TIME = 180

; Out: r8 = the image for what she does.
choose_pose:
        mov  r8, #POSE_SPLAT
        ldw  r0, [splat]
        test r0, r0
        jne  @done
        mov  r8, #POSE_HURT
        ldw  r0, [stunned]
        test r0, r0
        jne  @done
        call on_hands
        jeq  @feet
        ldw  r8, [ticks]
        shr  r8, #3
        and  r8, #1
        add  r8, #POSE_HANDS
        ldw  r0, [hero_form]
        cmp  r0, #ON_BLADES
        jeq  @done
        add  r8, #2
        ret
@feet:  mov  r8, #POSE_BRAKE
        ldw  r0, [stumble]
        test r0, r0
        jne  @done
        ldw  r0, [trick]
        test r0, r0
        jeq  @no_trick
        mov  r8, #POSE_SPIN
        cmp  r0, #SPIN
        jeq  @done
        mov  r8, #POSE_GRAB
        cmp  r0, #GRAB
        jeq  @done
        mov  r8, #POSE_TUCK
        ret
@no_trick:
        ldw  r0, [hero_state]
        ldw  r1, [hero_form]
        mov  r8, #POSE_GRIND
        cmp  r0, #ON_RAIL
        jeq  @done
        cmp  r0, #IN_AIR
        jeq  @air
        ldp  p2, [hero_speed]
        absf p2
        cmp  r1, #ON_BLADES
        jeq  @skates
        ; Standing, or running: a step for every 6 pixels.
        cmpf p2, #0.2
        jgts @runs
        ; After a while she sits down.
        ldw  r0, [idle]
        cmp  r0, #SIT_TIME
        jgeu @sits
        add  r0, #1
        stw  [idle], r0
        ldw  r8, [ticks]
        shr  r8, #5
        and  r8, #1
        add  r8, #POSE_IDLE
        ret
@sits:  ldw  r8, [ticks]
        shr  r8, #5
        and  r8, #3
        add  r8, #POSE_SIT
        ret
@runs:  ldp  p0, [run_way]
        addf p0, p2
        stp  [run_way], p0
        divf p0, #6
        ftoi p0, p0
        mov  r8, r0
        and  r8, #7
        add  r8, #POSE_RUN
        ret
@skates:
        cmpf p2, #0.2
        jges @moves
        ldw  r8, [ticks]
        shr  r8, #3
        and  r8, #3
        add  r8, #POSE_ROCK
        ret
@moves:
        ; Does she brake, push or glide?
        ldw  r2, [way]
        test r2, r2
        jeq  @glides
        exts p0, r2
        itof p0, p0
        ldp  p1, [hero_speed]
        mulf p0, p1
        mov  r8, #POSE_BRAKE
        cmpf p0, #-0.3
        jlts @done
        cmpf p2, #SKATE_SPEED + 0.3
        jgts @glides
        ldw  r8, [ticks]
        shr  r8, #3
        and  r8, #3
        add  r8, #POSE_PUSH
        ret
@glides:
        ldw  r8, [ticks]
        shr  r8, #4
        and  r8, #1
        add  r8, #POSE_GLIDE
        ret
@air:   mov  r8, #POSE_LEAP
        cmp  r1, #ON_BLADES
        jeq  @done
        mov  r8, #POSE_RISE
        ldp  p0, [hero_vy]
        cmpf p0, #0
        jlts @done
        mov  r8, #POSE_FALL
@done:  ret

; ---- Her hair: each strand follows the one before it, a moment late

        .var strands, STRANDS * 8     ; x and y in the stage, floating point
        .var root_x, 4
        .var root_y, 4

; Where it hangs from: a place in her image, turned as the image is.
find_root:
        pushp p4
        ldw  r9, [HERO + SPRITE_ANGLE]
        ldw  r0, [pose]
        ext  p1, r0
        shlp p1, #2
        addp p1, #hair_roots
        ldw  r8, [p1 + 2]
        ldw  r0, [p1]
        ldw  r1, [facing]
        muls p2, r0, r1
        itof p2, p2                   ; across, the way she looks
        exts p3, r8
        itof p3, p3                   ; and down
        cos  p0, r9
        mulf p0, p2
        sin  p1, r9
        mulf p1, p3
        subf p0, p1
        ldw  r2, [body_x]
        exts p1, r2
        itof p1, p1
        addf p0, p1
        stp  [root_x], p0
        sin  p0, r9
        mulf p0, p2
        cos  p1, r9
        mulf p1, p3
        addf p0, p1
        ldw  r2, [body_y]
        exts p1, r2
        itof p1, p1
        addf p0, p1
        stp  [root_y], p0
        popp p4
        ret

; She is somewhere else at once.
place_hair:
        movp p2, #strands
        ldp  p0, [hero_x]
        ldp  p1, [hero_y]
        subf p1, #30
@next:  stp  [p2], p0
        stp  [p2 + 4], p1
        addp p2, #8
        cmpp p2, #strands + STRANDS * 8
        jne  @next
        ret

STRAND_LONG = 4.5                     ; the most from one to the next

draw_hair:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        call find_root
        movp p7, #strands
        mov  r12, #0
        ldp  p4, [root_x]
        ldp  p5, [root_y]
@next:  ; It wants to hang below the one before, a little behind her.
        addf p5, #3.4
        ldw  r0, [facing]
        exts p0, r0
        itof p0, p0
        subf p4, p0
        ldp  p0, [p7]
        subf p0, p4
        mulf p0, #0.62
        ldp  p1, [p7 + 4]
        subf p1, p5
        mulf p1, #0.62
        ; Not further away than it is long.
        movp p2, p0
        mulf p2, p0
        movp p3, p1
        mulf p3, p1
        addf p2, p3
        sqrt p2, p2
        cmpf p2, #STRAND_LONG
        jles @near
        movf p3, #STRAND_LONG
        divf p3, p2
        mulf p0, p3
        mulf p1, p3
@near:  addf p4, p0
        addf p5, p1
        stp  [p7], p4
        stp  [p7 + 4], p5

        ; The last ones are drawn first, and all of the dark edges before the hair.
        mov  r0, #STRANDS - 1
        sub  r0, r12
        ext  p3, r0
        shlp p3, #5
        addp p3, #table + HAIR_SPRITES * SPRITE_SIZE
        mov  r0, r12
        call @draw
        addp p3, #STRANDS * SPRITE_SIZE
        mov  r0, r12
        add  r0, #STRANDS
        call @draw
        addp p7, #8
        add  r12, #1
        cmp  r12, #STRANDS
        jne  @next
        popp p7
        popp p6
        popp p5
        popp p4
        ret

; In: r0 = its image, p3 = its sprite, p4 and p5 = its place.
@draw:  ext  p0, r0
        shlp p0, #8
        addp p0, #STRAND_IMAGES
        stp  [p3 + SPRITE_IMAGE], p0
        floor p0, p4
        ldw  r1, [view_x]
        sub  r0, r1
        sub  r0, #8
        stw  [p3 + SPRITE_X], r0
        floor p0, p5
        ldw  r1, [view_y]
        sub  r0, r1
        sub  r0, #8
        stw  [p3 + SPRITE_Y], r0
        mov  r0, #16
        stw  [p3 + SPRITE_WIDTH], r0
        stw  [p3 + SPRITE_HEIGHT], r0
        mov  r0, #0
        stw  [p3 + SPRITE_PALETTE], r0
        ; Only the girl has hair.
        ldw  r1, [hero_form]
        cmp  r1, #AS_BALL
        jeq  @off
        ldw  r1, [HERO + SPRITE_MODE]
        test r1, r1
        jeq  @off
        mov  r0, #MODE_INDEXED | SPRITE_LAYER1
@off:   stw  [p3 + SPRITE_MODE], r0
        ret

; ---- The trail: where she was 3, 6 and 9 frames ago

TRAIL_STEP = 3
        .var past, TRAILS * SPRITE_SIZE ; copies of her sprite, with places in the stage

draw_trail:
        mov  r3, #TRAIL_STEP
        ldw  r0, [ticks]
        ext  p0, r0
        mod  r0, p0, r3
        jne  @draw
        ; Everything moves on by one.
        copy_bytes past, past + SPRITE_SIZE, (TRAILS - 1) * SPRITE_SIZE
        copy_bytes HERO, past, SPRITE_SIZE
        ldw  r0, [past + SPRITE_X]
        ldw  r1, [view_x]
        add  r0, r1
        stw  [past + SPRITE_X], r0
        ldw  r0, [past + SPRITE_Y]
        ldw  r1, [view_y]
        add  r0, r1
        stw  [past + SPRITE_Y], r0
        ldw  r0, [flow]
        test r0, r0
        jne  @draw
        stw  [past + SPRITE_MODE], r0
@draw:  copy_bytes past, table + TRAIL_SPRITES * SPRITE_SIZE, TRAILS * SPRITE_SIZE
        movp p2, #table + TRAIL_SPRITES * SPRITE_SIZE
        mov  r3, #150                 ; how much of the first shows
@next:  ldw  r0, [p2 + SPRITE_X]
        ldw  r1, [view_x]
        sub  r0, r1
        stw  [p2 + SPRITE_X], r0
        ldw  r0, [p2 + SPRITE_Y]
        ldw  r1, [view_y]
        sub  r0, r1
        stw  [p2 + SPRITE_Y], r0
        stw  [p2 + SPRITE_ALPHA], r3
        sub  r3, #45
        ldw  r0, [p2 + SPRITE_MODE]
        test r0, r0
        jeq  @off
        or   r0, #BLEND_MIX
        stw  [p2 + SPRITE_MODE], r0
@off:   addp p2, #SPRITE_SIZE
        cmpp p2, #table + (TRAIL_SPRITES + TRAILS) * SPRITE_SIZE
        jne  @next
        ret
