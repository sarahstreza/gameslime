; Mission 4's own: tankers full of stolen milk, and the pretzel who guards them.

; They fly in a circle around the middle of the map. The value is which way one points at first, in turns.
; The script puts it where that way leads around: at -cos and sin of it, times TANKER_ROUND.
tanker_kind:  kind tanker_mesh, move_tanker, touch_foe, 44, 1000, HITTABLE | TARGET | GOAL, 34, 13.0, 7.0, 13.0

TANKER_SPEED = 0.3
TANKER_TURNS = 9                      ; of 65,536 in a frame, which makes a circle of
TANKER_ROUND = 347.7

move_tanker:
        ldw  r0, [p7 + THING_AGE]
        cmp  r0, #1
        jne  @here
        ldp  p0, [p7 + THING_VALUE]
        mulf p0, #65536
        ftoi p0, p0
        stw  [p7 + PLACE_ANGLE_Y], r0
@here:  ldw  r0, [p7 + PLACE_ANGLE_Y]
        add  r0, #TANKER_TURNS
        stw  [p7 + PLACE_ANGLE_Y], r0
        sin  p1, r0
        mulf p1, #TANKER_SPEED
        stp  [p7 + THING_SPEED_X], p1
        cos  p1, r0
        mulf p1, #TANKER_SPEED
        stp  [p7 + THING_SPEED_Z], p1
        call move_on
        mov  r3, #70
        jmp  shoot_often

; ---- The Baron. He hunts like the others, but shoots three grains at a time, and rolls out of the way
; when the guns have been locked on him for a while. With half of his health left he gets angry.

BARON_HEALTH = 56
BARON_WAITS  = 150                    ; frames from one roll to the next
BARON_ROLLS  = 20                     ; and how long one takes

baron_kind:   kind baron_mesh, move_baron, touch_foe, BARON_HEALTH, 3000, FOE_FREE | BOSS, 26, 2.9, 2.2, 1.9

        .var baron_roll, 2            ; frames until he can roll again
        .var baron_way, 4             ; how far to the side he rolls in a frame
        .var baron_angry, 2

move_baron:
        ldw  r0, [p7 + THING_AGE]
        cmp  r0, #1
        jne  @here
        mov  r0, #BARON_HEALTH
        stw  [boss_most], r0
        stw  [boss_health], r0
        mov  r0, #0
        stw  [baron_roll], r0
        stw  [baron_angry], r0
        movf p0, #0.9
        stp  [baron_way], p0
@here:  ldw  r0, [baron_angry]
        test r0, r0
        jne  @burst
        ldw  r0, [boss_health]
        cmp  r0, #BARON_HEALTH / 2
        jgtu @burst
        ; Faster from now on, and no longer alone.
        mov  r0, #1
        stw  [baron_angry], r0
        movf p0, #1.6
        stp  [p7 + THING_VALUE], p0
        movf p5, #16
        call @friend
        movf p5, #-16
        call @friend
        movp p0, #@angry
        mov  r2, #WHO_BARON
        call radio
@burst: ldw  r0, [p7 + THING_PASS]
        test r0, r0
        jne  @hunts                   ; not while he flies past
        ldw  r0, [p7 + THING_AGE]
        ext  p0, r0
        mov  r3, #130
        mod  r0, p0, r3
        cmp  r0, #0
        jeq  @shoots
        cmp  r0, #7
        jeq  @shoots
        cmp  r0, #14
        jne  @hunts
@shoots:
        call shoot_free
@hunts: call move_hunter
        ldw  r0, [baron_roll]
        test r0, r0
        jne  @waits
        ldp  p0, [lock]
        cmpp p0, p7
        jne  @done
        ldw  r0, [lock_time]
        cmp  r0, #45
        jltu @done
        ; To the other side than the last time.
        ldp  p0, [baron_way]
        negf p0
        stp  [baron_way], p0
        effect sound_roll
        mov  r0, #BARON_WAITS
@waits: sub  r0, #1
        stw  [baron_roll], r0
        cmp  r0, #BARON_WAITS - BARON_ROLLS
        jltu @done
        ldw  r0, [p7 + PLACE_ANGLE_Z]
        add  r0, #65536 / BARON_ROLLS
        stw  [p7 + PLACE_ANGLE_Z], r0
        ldp  p2, [baron_way]
        ldw  r0, [p7 + PLACE_ANGLE_Y]
        cos  p1, r0
        mulf p1, p2
        ldp  p3, [p7 + PLACE_X]
        addf p1, p3
        stp  [p7 + PLACE_X], p1
        ldw  r0, [p7 + PLACE_ANGLE_Y]
        sin  p1, r0
        mulf p1, p2
        ldp  p3, [p7 + PLACE_Z]
        subf p3, p1
        stp  [p7 + PLACE_Z], p3
@done:  ret

@friend: ; In: p5 = how far beside him.
        movp p0, #hunter_kind
        pushp p5
        call new_foe
        popp p5
        jeq  @done
        start_at_other
        ldp  p0, [p6 + PLACE_X]
        addf p0, p5
        stp  [p6 + PLACE_X], p0
        movf p0, #1.3
        stp  [p6 + THING_VALUE], p0
        ret

@angry: .byte "MY BEAUTIFUL GLAZE! TWISTS,", 10
        .byte "TO ME! NO MORE MANNERS!", 0
