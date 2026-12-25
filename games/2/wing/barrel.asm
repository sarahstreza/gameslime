; The barrel roll, with L and R together in an open mission. The ship brakes and flies once around a big
; circle, and whatever is on its tail flies past and ends up in front of the guns. That takes all that a
; full afterburner has. With less, the buttons do the small roll.

BARREL_TIME = 72
BARREL_PACE = 0.35                    ; how fast it still goes ahead
BARREL_WIDE = 7.0                     ; the radius of the circle
TAIL_FAR    = 220.0                   ; how far behind it reaches
TAIL_NARROW = 0.62                    ; the square of the cosine of how far to the side: 38 degrees
PASS_FAR    = 48.0                    ; how far ahead of the ship they end up
COAST_TIME  = 110                     ; frames that they then fly on before they turn back

        .var barrel_time, 2           ; frames left of it
        .var barrel_way, 4            ; which way around: 1.0 or -1.0
        .var barrel_off, 12           ; how far the ship is from the middle of its flight, three numbers
        .var barrel_goal, 12          ; where the next one that flies past ends up, in the way of the ship
        .var barrel_ahead, 8          ; the way that the ship points on the map, x and z

THING_PASS = THING_FROM + 2           ; for hunters: frames left of flying past and on

; Begin one if the player presses both buttons, or go on with it. Changes all but r8 and r9.
update_barrel:
        ldw  r0, [barrel_time]
        test r0, r0
        jeq  @ready
        sub  r0, #1
        stw  [barrel_time], r0
@done:  ret
@ready: ldw  r0, [open]
        test r0, r0
        jeq  @done
        ldw  r0, [PORT1_HELD]
        and  r0, #PAD_L | PAD_R
        cmp  r0, #PAD_L | PAD_R
        jne  @done
        ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_L | PAD_R
        jeq  @done
        ldw  r0, [boost]
        cmp  r0, #MOST_BOOST
        jlts @done
        push r8
        push r9
        ; The way of the button that came first, if any did.
        movf p0, #1
        ldw  r2, [dodge_time]
        test r2, r2
        jeq  @way
        ldw  r2, [dodge_way]
        cmp  r2, #0
        jges @way
        movf p0, #-1
@way:   stp  [barrel_way], p0
        mov  r0, #BARREL_TIME
        stw  [barrel_time], r0
        mov  r0, #0
        stw  [boost], r0
        stw  [dodge_time], r0
        stw  [turning], r0
        movf p0, #0
        stp  [barrel_off], p0
        stp  [barrel_off + 4], p0
        stp  [barrel_off + 8], p0
        effect sound_barrel
        ldw  r2, [ship_angles + 2]
        sin  p0, r2
        stp  [barrel_ahead], p0
        cos  p1, r2
        stp  [barrel_ahead + 4], p1
        ; How far the ship gets while it slows down, and then what is on its tail in front of it.
        ldp  p2, [pace]
        subf p2, #BARREL_PACE
        mulf p2, #10.5
        addf p2, #BARREL_PACE * BARREL_TIME + PASS_FAR
        mulf p0, p2
        mulf p1, p2
        ldp  p2, [ship + PLACE_X]
        addf p0, p2
        stp  [barrel_goal], p0
        ldp  p2, [ship + PLACE_Z]
        addf p1, p2
        stp  [barrel_goal + 8], p1
        ldp  p0, [ship + PLACE_Y]
        addf p0, #2
        stp  [barrel_goal + 4], p0
        movp p7, #foes
        mov  r8, #FOES
        movf p5, #0                   ; how far to the side the next one ends up
@next:  ldp  p6, [p7 + THING_KIND]
        cmpp p6, #0
        jeq  @other
        ldp  p6, [p6 + KIND_MOVE]
        cmpp p6, #move_hunter
        jeq  @hunts
        cmpp p6, #move_baron
        jne  @other
@hunts:
        call on_tail
        jeq  @other
        call fly_past
        ; To the right, to the left, and farther to the right.
        negf p5
        cmpf p5, #0
        jlts @other
        addf p5, #9
@other: addp p7, #THING_SIZE
        sub  r8, #1
        jne  @next
        pop  r9
        pop  r8
        ret

; Is a thing behind the ship? In: p7 = the thing. Out: Z is set if not. Changes p0 to p3 and p6.
on_tail:
        ldp  p0, [ship + PLACE_X]
        ldp  p6, [p7 + PLACE_X]
        subf p0, p6
        ldp  p1, [ship + PLACE_Y]
        ldp  p6, [p7 + PLACE_Y]
        subf p1, p6
        ldp  p2, [ship + PLACE_Z]
        ldp  p6, [p7 + PLACE_Z]
        subf p2, p6
        ; The part of the distance that is straight behind.
        movp p3, p0
        ldp  p6, [barrel_ahead]
        mulf p3, p6
        ldp  p6, [barrel_ahead + 4]
        mulf p6, p2
        addf p3, p6
        cmpf p3, #4
        jlts @no
        cmpf p3, #TAIL_FAR
        jgts @no
        mulf p0, p0
        mulf p1, p1
        mulf p2, p2
        addf p0, p1
        addf p0, p2
        mulf p0, #TAIL_NARROW
        mulf p3, p3
        cmpf p3, p0
        jlts @no
        movp p0, #1
        cmpp p0, #0
        ret
@no:    movp p0, #0
        cmpp p0, #0
        ret

; Send a hunter past the ship. In: p7 = the hunter, p5 = how far to the side it ends up.
; Changes p0 to p2 and p6.
fly_past:
        mov  r0, #BARREL_TIME + COAST_TIME
        stw  [p7 + THING_PASS], r0
        mov  r0, #0
        stw  [p7 + THING_FROM], r0
        ldp  p0, [barrel_goal]
        ldp  p2, [barrel_ahead + 4]
        mulf p2, p5
        addf p0, p2
        ldp  p2, [p7 + PLACE_X]
        subf p0, p2
        divf p0, #BARREL_TIME
        stp  [p7 + THING_SPEED_X], p0
        ldp  p0, [barrel_goal + 4]
        ldp  p2, [p7 + PLACE_Y]
        subf p0, p2
        divf p0, #BARREL_TIME
        stp  [p7 + THING_SPEED_Y], p0
        ldp  p0, [barrel_goal + 8]
        ldp  p2, [barrel_ahead]
        mulf p2, p5
        subf p0, p2
        ldp  p2, [p7 + PLACE_Z]
        subf p0, p2
        divf p0, #BARREL_TIME
        stp  [p7 + THING_SPEED_Z], p0
        ret

; Turn the ship around the middle of its flight. In and out: p0 to p2 = its speed. Changes p3 to p7.
swing_ship:
        ldw  r6, [barrel_time]
        test r6, r6
        jeq  @done
        call barrel_angle
        sin  p7, r6
        cos  p6, r6
        movf p5, #1
        subf p5, p6
        mulf p5, #BARREL_WIDE         ; up
        mulf p7, #BARREL_WIDE
        ldp  p6, [barrel_way]
        mulf p7, p6                   ; to the right
        ; The speed gets what has changed since the last frame.
        ldp  p4, [barrel_off + 4]
        stp  [barrel_off + 4], p5
        subf p5, p4
        addf p1, p5
        ldp  p5, [barrel_ahead + 4]
        mulf p5, p7
        ldp  p4, [barrel_off]
        stp  [barrel_off], p5
        subf p5, p4
        addf p0, p5
        ldp  p5, [barrel_ahead]
        mulf p5, p7
        negf p5
        ldp  p4, [barrel_off + 8]
        stp  [barrel_off + 8], p5
        subf p5, p4
        addf p2, p5
@done:  ret

; How far around it is: slow at both ends. Out: r6 = the angle. Changes p4 to p6.
barrel_angle:
        mov  r8, #BARREL_TIME
        ldw  r9, [barrel_time]
        sub  r8, r9
        ext  p4, r8
        itof p4, p4
        divf p4, #BARREL_TIME
        movp p5, p4
        mulf p5, #-2
        addf p5, #3
        mulf p5, p4
        mulf p5, p4
        mulf p5, #65535
        ftoi p5, p5
        mov  r6, r10
        ret
