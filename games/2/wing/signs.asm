; The signs on the screen: sprites for the instruments, the sights, the radio and the title.

        .var signs, SIGNS * SPRITE_SIZE       ; for the next picture
        .var signs_shown, SIGNS * SPRITE_SIZE ; for the one that the 3D unit is making

SIGN_PANEL   = 0                      ; behind the radio
SIGN_FAR     = 1
SIGN_NEAR    = 2
SIGN_MARK    = 3                      ; what a missile would follow
SIGN_BARS    = 4                      ; three pairs: a frame and what fills it
SIGN_BOSS    = 10
SIGN_ROCKETS = 12
MOST_ROCKETS = 6
SIGN_FACE    = SIGN_ROCKETS + MOST_ROCKETS
SIGN_ICONS   = SIGN_FACE + 1
SIGN_WAY     = SIGN_ICONS + 3         ; where the next goal is
SIGN_RADAR   = SIGN_WAY + 1
SIGN_DOTS    = SIGN_RADAR + 1
MOST_DOTS    = 14
SIGN_LOGO    = SIGN_DOTS + MOST_DOTS
SIGN_FLASH   = SIGN_LOGO + 1
SIGNS        = SIGN_FLASH + 1

BAR_LONG = 96
ON_TOP   = MODE_DIRECT | SPRITE_LAYER3
RADAR_X  = 263
RADAR_Y  = 36

        .macro sign x, y, image, width, height, mode=0, scale=256, alpha=0, tall=256
        .word \x, \y
        .long \image
        .word \width, \height, \mode, 0, 0, \scale, \tall, 0, \alpha, 0, 0, 0
        .endm

; What they are at first. Those with a mode of 0 are off.
sign_list:
        sign 180, 207, NIGHT_AT, 8, 8, 0, 33 * 256, 130, 6 * 256
        sign 0, 0, FAR_AT, 14, 14
        sign 0, 0, NEAR_AT, 26, 26
        sign 0, 0, MARK_AT, 18, 18
        sign 20, 8, FRAME_AT, 100, 9
        sign 22, 10, SHIELD_AT, BAR_LONG, 5
        sign 20, 20, FRAME_AT, 100, 9
        sign 22, 22, HULL_AT, BAR_LONG, 5
        sign 20, 32, FRAME_AT, 100, 9
        sign 22, 34, BOOST_AT, BAR_LONG, 5
        sign 134, 8, FRAME_AT, 100, 9
        sign 136, 10, LOW_AT, BAR_LONG, 5
        sign 302, 18, ROCKET_AT, 9, 16
        sign 291, 18, ROCKET_AT, 9, 16
        sign 280, 18, ROCKET_AT, 9, 16
        sign 269, 18, ROCKET_AT, 9, 16
        sign 258, 18, ROCKET_AT, 9, 16
        sign 247, 18, ROCKET_AT, 9, 16
        sign 8, 192, FACES_AT, 40, 40
        sign 7, 8, SIGNS_AT, 10, 10
        sign 7, 20, SIGNS_AT + SIGN_AREA, 10, 10
        sign 7, 32, SIGNS_AT + 2 * SIGN_AREA, 10, 10
        sign 0, 0, WAY_AT, 15, 15
        sign RADAR_X, RADAR_Y, RADAR_AT, 49, 49
        sign 0, 0, DOTS_AT, 3, 3
        sign 0, 0, DOTS_AT, 3, 3
        sign 0, 0, DOTS_AT, 3, 3
        sign 0, 0, DOTS_AT, 3, 3
        sign 0, 0, DOTS_AT, 3, 3
        sign 0, 0, DOTS_AT, 3, 3
        sign 0, 0, DOTS_AT, 3, 3
        sign 0, 0, DOTS_AT, 3, 3
        sign 0, 0, DOTS_AT, 3, 3
        sign 0, 0, DOTS_AT, 3, 3
        sign 0, 0, DOTS_AT, 3, 3
        sign 0, 0, DOTS_AT, 3, 3
        sign 0, 0, DOTS_AT, 3, 3
        sign 0, 0, DOTS_AT, 3, 3
        sign 40, 34, LOGO_AT, 240, 96
        sign 156, 116, DOT_AT, 8, 8, 0, 40 * 256, 0, 30 * 256

        .macro show_sign number, mode
        mov  r0, #\mode
        stw  [signs + (\number) * SPRITE_SIZE + SPRITE_MODE], r0
        .endm

hide_signs:
        copy_bytes sign_list, signs, SIGNS * SPRITE_SIZE
        mov  r0, #0
        stw  [flash_time], r0
        ret

hide_sights:
        show_sign SIGN_FAR, 0
        show_sign SIGN_NEAR, 0
        show_sign SIGN_MARK, 0
        ret

show_instruments:
        show_sign SIGN_ICONS, ON_TOP
        show_sign SIGN_ICONS + 1, ON_TOP
        show_sign SIGN_ICONS + 2, ON_TOP
        show_sign SIGN_BARS, ON_TOP
        show_sign SIGN_BARS + 1, ON_TOP
        show_sign SIGN_BARS + 2, ON_TOP
        show_sign SIGN_BARS + 3, ON_TOP
        show_sign SIGN_BARS + 4, ON_TOP
        show_sign SIGN_BARS + 5, ON_TOP
        ret

; Fill a bar. In: r0 = how much, up to 96, p1 = its sign. Changes r0.
fill_bar:
        cmp  r0, #1
        jges @some
        mov  r0, #0
        stw  [p1 + SPRITE_MODE], r0
        ret
@some:  cmp  r0, #BAR_LONG
        jles @fits
        mov  r0, #BAR_LONG
@fits:  stw  [p1 + SPRITE_WIDTH], r0
        mov  r0, #ON_TOP
        stw  [p1 + SPRITE_MODE], r0
        ret

        .var flash_time, 2            ; frames that the screen is red

update_instruments:
        ldw  r0, [shield]
        movp p1, #signs + (SIGN_BARS + 1) * SPRITE_SIZE
        call fill_bar
        ldw  r0, [hull]
        movp p1, #signs + (SIGN_BARS + 3) * SPRITE_SIZE
        call fill_bar
        ; The hull's bar is red when there is little left.
        movp p0, #HULL_AT
        ldw  r2, [hull]
        cmp  r2, #32
        jgts @healthy
        movp p0, #LOW_AT
@healthy:
        stp  [signs + (SIGN_BARS + 3) * SPRITE_SIZE + SPRITE_IMAGE], p0
        ldw  r0, [boost]
        movp p1, #signs + (SIGN_BARS + 5) * SPRITE_SIZE
        call fill_bar
        ; Missiles.
        movp p1, #signs + SIGN_ROCKETS * SPRITE_SIZE
        ldw  r4, [rockets]
        mov  r5, #MOST_ROCKETS
@rocket:
        mov  r0, #0
        cmp  r4, #0
        jles @empty
        mov  r0, #ON_TOP
@empty: stw  [p1 + SPRITE_MODE], r0
        sub  r4, #1
        addp p1, #SPRITE_SIZE
        sub  r5, #1
        jne  @rocket
        ; What is left of the boss.
        ldw  r0, [boss_most]
        test r0, r0
        jeq  @no_boss
        mov  r4, r0
        ldw  r2, [boss_health]
        mov  r3, #BAR_LONG
        mul  p0, r2, r3
        div  p0, p0, r4
        movp p1, #signs + (SIGN_BOSS + 1) * SPRITE_SIZE
        call fill_bar
        mov  r0, #ON_TOP
@no_boss:
        stw  [signs + SIGN_BOSS * SPRITE_SIZE + SPRITE_MODE], r0
        test r0, r0
        jne  @boss
        stw  [signs + (SIGN_BOSS + 1) * SPRITE_SIZE + SPRITE_MODE], r0
@boss:  ; A hit colors the whole screen for a moment.
        ldw  r0, [flash_time]
        mov  r1, #0
        test r0, r0
        jeq  @calm
        sub  r0, #1
        stw  [flash_time], r0
        shl  r0, #4
        stw  [signs + SIGN_FLASH * SPRITE_SIZE + SPRITE_ALPHA], r0
        mov  r1, #MODE_DIRECT | MODE_TRANSFORM | BLEND_ADD | SPRITE_LAYER1
@calm:  stw  [signs + SIGN_FLASH * SPRITE_SIZE + SPRITE_MODE], r1
        call update_radar
        ldp  p0, [score]
        movp p1, #TEXT + (1 * 64 + 32) * 4
        jmp  print_score

; Put a sign where a point is on the screen, or turn it off if it is behind.
; In: p0, p1, p2 = the point, p7 = the sign, r8 = its mode, r9 = half its size. Changes p0 to p6.
place_at:
        push r8
        push r9
        call find_on_screen
        pop  r9
        pop  r8
        jges @ahead
        mov  r8, #0
@ahead: sub  r0, r9
        sub  r2, r9
        stw  [p7 + SPRITE_X], r0
        stw  [p7 + SPRITE_Y], r2
        stw  [p7 + SPRITE_MODE], r8
        ret

; Hold a sign back on its way. In: from = where it comes from, r3 = frames until it is there, negative.
; Changes r2 to r5.
        .macro slide place, from
        ldw  r2, [p7 + \place]
        push r3
        sub  r2, \from
        muls p2, r2, r3
        mov  r3, #LOCK_SLIDE
        divs p2, p2, r3
        pop  r3
        ldw  r5, [p7 + \place]
        add  r4, r5
        stw  [p7 + \place], r4
        .endm

; Signs that belong to things in the picture.
place_signs:
        ; The two sights show where the bolts go. The near one jumps to what the guns are locked on, and a
        ; third one marks what a missile would follow.
        ldp  p0, [stage]
        cmpp p0, #play
        jne  @done
        call place_way
        movf p3, #45
        movp p7, #signs + SIGN_NEAR * SPRITE_SIZE
        mov  r9, #13
        call @sight
        call @snap
        movf p3, #130
        movp p7, #signs + SIGN_FAR * SPRITE_SIZE
        mov  r9, #7
        call @sight
        movp p7, #signs + SIGN_MARK * SPRITE_SIZE
        ldp  p5, [target]
        cmpp p5, #0
        jeq  @no_target
        ldp  p0, [lock]
        cmpp p0, #0
        jne  @no_target
        ldp  p0, [p5 + PLACE_X]
        ldp  p1, [p5 + PLACE_Y]
        ldp  p2, [p5 + PLACE_Z]
        mov  r8, #ON_TOP
        mov  r9, #9
        jmp  place_at
@no_target:
        mov  r0, #0
        stw  [p7 + SPRITE_MODE], r0
@done:  ret

; Move the near sight to the lock. In: p7 = its sign, which shows where the ship points.
@snap:  movp p0, #NEAR_AT
        mov  r2, #26
        ldp  p5, [lock]
        cmpp p5, #0
        jeq  @open
        ldw  r0, [p7 + SPRITE_X]
        push r0
        ldw  r0, [p7 + SPRITE_Y]
        push r0
        ldp  p0, [p5 + PLACE_X]
        ldp  p1, [p5 + PLACE_Y]
        ldp  p2, [p5 + PLACE_Z]
        mov  r8, #ON_TOP
        mov  r9, #15
        call place_at
        pop  r1
        pop  r0
        ; It takes some frames to get there.
        ldw  r3, [lock_time]
        sub  r3, #LOCK_SLIDE
        jges @there
        slide SPRITE_X, r0
        slide SPRITE_Y, r1
@there: movp p0, #LOCK_AT
        mov  r2, #30
@open:  stp  [p7 + SPRITE_IMAGE], p0
        stw  [p7 + SPRITE_WIDTH], r2
        stw  [p7 + SPRITE_HEIGHT], r2
        ret

@sight: ; In: p3 = how far ahead.
        ldp  p0, [ahead]
        mulf p0, p3
        ldp  p5, [ship + PLACE_X]
        addf p0, p5
        ldp  p1, [ahead + 4]
        mulf p1, p3
        ldp  p5, [ship + PLACE_Y]
        addf p1, p5
        ldp  p2, [ahead + 8]
        mulf p2, p3
        ldp  p5, [ship + PLACE_Z]
        addf p2, p5
        mov  r8, #ON_TOP
        jmp  place_at
