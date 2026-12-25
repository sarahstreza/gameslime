; The radar of open missions, with the way to the next goal.

RADAR_REACH = 700.0                   ; what the edge of the radar stands for
RADAR_WIDE  = 21.0                    ; and how many pixels from the middle that is

        .var next_goal, 4             ; the goal that is closest, or 0
        .var next_far, 4              ; how far away it is
        .var radar_sin, 4
        .var radar_cos, 4

update_radar:
        ; First without any dots.
        movp p6, #signs + SIGN_DOTS * SPRITE_SIZE
        mov  r5, #MOST_DOTS
        mov  r0, #0
@off:   stw  [p6 + SPRITE_MODE], r0
        addp p6, #SPRITE_SIZE
        sub  r5, #1
        jne  @off
        stw  [signs + SIGN_WAY * SPRITE_SIZE + SPRITE_MODE], r0
        ldw  r1, [open]
        test r1, r1
        jeq  @closed
        show_sign SIGN_RADAR, ON_TOP
        movp p0, #0
        stp  [next_goal], p0
        movf p0, #9999
        stp  [next_far], p0
        ldw  r0, [camera + CAMERA_ANGLE_Y]
        sin  p1, r0
        stp  [radar_sin], p1
        cos  p1, r0
        stp  [radar_cos], p1
        movp p7, #foes
        movp p6, #signs + SIGN_DOTS * SPRITE_SIZE
        mov  r9, #FOES
@next:  ldp  p5, [p7 + THING_KIND]
        cmpp p5, #0
        jeq  @no
        ldw  r0, [p5 + KIND_FLAGS]
        test r0, #GOAL | WANTED | HOME
        jeq  @no
        push r9
        call @dot
        pop  r9
@no:    addp p7, #THING_SIZE
        sub  r9, #1
        jne  @next
        ; How far it is to the next goal, below the radar.
        ldp  p0, [next_goal]
        cmpp p0, #0
        jeq  @nothing
        ldp  p0, [next_far]
        ftoi p0, p0
        movp p1, #TEXT + (11 * 64 + 34) * 4
        mov  r8, #4
        jmp  print_number
@nothing:
        fill_bytes 0, TEXT + (11 * 64 + 34) * 4, 4 * 4
        ret
@closed:
        stw  [signs + SIGN_RADAR * SPRITE_SIZE + SPRITE_MODE], r0
        jmp  @nothing

@dot:   ; In: p7 = a thing, r0 = its flags, p6 = the next sprite.
        push r0
        ldp  p0, [p7 + PLACE_X]
        ldp  p2, [ship + PLACE_X]
        subf p0, p2
        ldp  p1, [p7 + PLACE_Z]
        ldp  p2, [ship + PLACE_Z]
        subf p1, p2
        ; To the right and ahead.
        ldp  p4, [radar_sin]
        ldp  p5, [radar_cos]
        movp p2, p0
        mulf p2, p5
        movp p3, p1
        mulf p3, p4
        subf p2, p3
        mulf p0, p4
        mulf p1, p5
        addf p1, p0
        movp p0, p2
        ; How far?
        mulf p2, p2
        movp p3, p1
        mulf p3, p3
        addf p2, p3
        addf p2, #0.01
        sqrt p2, p2
        pop  r8
        test r8, #GOAL
        jeq  @no_goal
        ldp  p3, [next_far]
        cmpf p2, p3
        jges @no_goal
        stp  [next_far], p2
        stp  [next_goal], p7
@no_goal:
        ; What is too far stays at the edge, but foes vanish there.
        movf p3, #RADAR_WIDE / RADAR_REACH
        cmpf p2, #RADAR_REACH
        jles @inside
        test r8, #GOAL | HOME
        jeq  @gone
        movf p3, #RADAR_WIDE
        divf p3, p2
@inside:
        mulf p0, p3
        ftoi p0, p0
        add  r0, #RADAR_X + 23
        stw  [p6 + SPRITE_X], r0
        mulf p1, p3
        ftoi p1, p1
        neg  r2
        add  r2, #RADAR_Y + 23
        stw  [p6 + SPRITE_Y], r2
        movp p0, #DOTS_AT
        test r8, #GOAL
        jne  @color
        addp p0, #DOT_SIZE
        test r8, #HOME
        jeq  @color
        addp p0, #DOT_SIZE
@color: stp  [p6 + SPRITE_IMAGE], p0
        cmpp p6, #signs + (SIGN_DOTS + MOST_DOTS) * SPRITE_SIZE
        jeq  @gone
        mov  r0, #ON_TOP
        stw  [p6 + SPRITE_MODE], r0
        addp p6, #SPRITE_SIZE
@gone:  ret

; Mark the next goal, or the edge of the screen on its side. For `place_signs`.
WAY_LEFT = 14
WAY_RIGHT = SCREEN_WIDTH - 14
WAY_TOP = 62
WAY_BOTTOM = 172
place_way:
        ldp  p5, [next_goal]
        cmpp p5, #0
        jeq  @done
        ldw  r0, [open]
        test r0, r0
        jeq  @done
        ldp  p0, [p5 + PLACE_X]
        ldp  p1, [p5 + PLACE_Y]
        addf p1, #18
        ldp  p2, [p5 + PLACE_Z]
        pushp p0
        pushp p2
        call find_on_screen
        popp p5
        popp p4
        jges @ahead
        ; It is behind: which way around is shorter?
        ldp  p0, [camera + CAMERA_X]
        subf p4, p0
        ldp  p0, [camera + CAMERA_Z]
        subf p5, p0
        ldp  p0, [camera_right]
        mulf p4, p0
        ldp  p0, [camera_right + 8]
        mulf p5, p0
        addf p4, p5
        mov  r2, #SCREEN_HEIGHT / 2
        mov  r0, #WAY_RIGHT
        cmpf p4, #0
        jges @ahead
        mov  r0, #WAY_LEFT
@ahead: cmp  r0, #WAY_LEFT
        jges @not_left
        mov  r0, #WAY_LEFT
@not_left:
        cmp  r0, #WAY_RIGHT
        jles @not_right
        mov  r0, #WAY_RIGHT
@not_right:
        cmp  r2, #WAY_TOP
        jges @not_high
        mov  r2, #WAY_TOP
@not_high:
        cmp  r2, #WAY_BOTTOM
        jles @not_low
        mov  r2, #WAY_BOTTOM
@not_low:
        sub  r0, #7
        sub  r2, #7
        stw  [signs + SIGN_WAY * SPRITE_SIZE + SPRITE_X], r0
        stw  [signs + SIGN_WAY * SPRITE_SIZE + SPRITE_Y], r2
        show_sign SIGN_WAY, ON_TOP
@done:  ret
