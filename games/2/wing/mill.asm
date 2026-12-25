; The Grinder: a pepper mill of chrome that went over to the salt. Shots bounce off it. Four pods turn
; around it, and when they are gone its core opens.

        .var boss_most, 2             ; its health at first, or 0 while there is no boss
        .var boss_health, 2
        .var pods_left, 2             ; how many pods moved in this frame
        .var core_open, 2

POD_HEALTH  = 30
CORE_HEALTH = 90
MILL_HEALTH = 4 * POD_HEALTH + CORE_HEALTH
MILL_FAR    = 54.0
DYING_TIME  = 150

mill_kind:  kind mill_body_mesh, move_mill, touch_land, 1, 0, HITTABLE | HARD | WANTED, 34, 4.4, 9.0, 4.0
crank_kind: kind mill_crank_mesh, move_crank, 0, 1, 0, 0, 0, 0.0, 0.0, 0.0
pod_kind:   kind mill_pod_mesh, move_pod, touch_foe, POD_HEALTH, 500, HITTABLE | TARGET | BOSS, 26, 1.8, 2.1, 1.8
core_kind:  kind mill_core_mesh, move_core, touch_foe, CORE_HEALTH, 2000, HITTABLE | TARGET | BOSS, 26, 2.2, 2.2, 2.2

; It comes from above, with everything that belongs to it.
move_mill:
        ldw  r8, [p7 + THING_AGE]
        cmp  r8, #1
        jne  @here
        mov  r0, #MILL_HEALTH
        stw  [boss_most], r0
        stw  [boss_health], r0
        mov  r0, #0
        stw  [core_open], r0
        movp p0, #crank_kind
        call new_foe
        stp  [p6 + THING_FROM], p7
        mov  r9, #0
@pod:   movp p0, #pod_kind
        call new_foe
        stp  [p6 + THING_FROM], p7
        stw  [p6 + THING_VALUE], r9
        mov  r0, r9
        shr  r0, #9
        add  r0, #120
        stw  [p6 + THING_WAIT], r0
        add  r9, #$4000
        jne  @pod
        mov  r0, #4
        stw  [pods_left], r0
@here:  ldw  r0, [p7 + THING_FROM]    ; frames since its end began
        test r0, r0
        jne  @dying

        ; It sways ahead of the ship.
        mov  r1, #150
        mul  p0, r8, r1
        sin  p0, r0
        mulf p0, #9
        ldp  p1, [p7 + PLACE_X]
        subf p0, p1
        mulf p0, #0.04
        addf p0, p1
        stp  [p7 + PLACE_X], p0
        mov  r1, #230
        mul  p0, r8, r1
        cos  p0, r0
        mulf p0, #3
        addf p0, #14
        ldp  p1, [p7 + PLACE_Y]
        subf p0, p1
        mulf p0, #0.03
        addf p0, p1
        stp  [p7 + PLACE_Y], p0
        ldp  p0, [ship + PLACE_Z]
        addf p0, #MILL_FAR
        stp  [p7 + PLACE_Z], p0
        ldp  p0, [pace]
        stp  [p7 + THING_SPEED_Z], p0
        mov  r1, #300
        mul  p0, r8, r1
        sin  p0, r0
        mulf p0, #3000
        ftoi p0, p0
        stw  [p7 + PLACE_ANGLE_Z], r0

        ldw  r0, [boss_health]
        test r0, r0
        jeq  @ends
        ldw  r0, [pods_left]
        mov  r1, #0
        stw  [pods_left], r1
        test r0, r0
        jne  @done
        ldw  r0, [core_open]
        test r0, r0
        jne  @angry
        mov  r0, #1
        stw  [core_open], r0
        movp p0, #core_kind
        call new_foe
        stp  [p6 + THING_FROM], p7
        effect sound_blast
        mov  r0, #20
        stw  [shake], r0
        movp p0, #core_text
        mov  r2, #WHO_PIP
        call radio
@done:  ret
@angry: ; It throws crackers.
        mov  r0, r8
        and  r0, #127
        jne  @done
        movp p0, #cracker_kind
        call new_foe
        jeq  @done
        start_at_other
        movf p0, #-0.2
        stp  [p6 + THING_VALUE], p0
        ret

@ends:  mov  r0, #1
        stw  [p7 + THING_FROM], r0
        ldw  r0, [flash_time]
        effect sound_blast
        movp p0, #dying_text
        mov  r2, #WHO_GRINDER
        jmp  radio
@dying: add  r0, #1
        stw  [p7 + THING_FROM], r0
        cmp  r0, #DYING_TIME
        jgeu @gone
        push r0
        ; It falls behind and down, and leans over.
        ldp  p1, [p7 + PLACE_Y]
        subf p1, #0.05
        stp  [p7 + PLACE_Y], p1
        ldp  p1, [p7 + PLACE_Z]
        ldp  p0, [pace]
        addf p1, p0
        stp  [p7 + PLACE_Z], p1
        ldw  r1, [p7 + PLACE_ANGLE_Z]
        add  r1, #50
        stw  [p7 + PLACE_ANGLE_Z], r1
        pop  r0
        mov  r2, r0
        and  r0, #7
        jne  @done
        test r2, #15
        jeq  @loud
        effect sound_burst
        jmp  @blast
@loud:  effect sound_break
@blast: ; A blast somewhere on it.
        movp p0, #flash_kind
        call new_bit
        jeq  @done
        start_at_other
        call any_way
        mulf p0, #5
        ldp  p1, [p6 + PLACE_X]
        addf p0, p1
        stp  [p6 + PLACE_X], p0
        call any_way
        mulf p0, #8
        ldp  p1, [p6 + PLACE_Y]
        addf p0, p1
        stp  [p6 + PLACE_Y], p0
        ldp  p0, [p6 + PLACE_Z]
        subf p0, #5
        stp  [p6 + PLACE_Z], p0
        ldp  p0, [pace]
        stp  [p6 + THING_SPEED_Z], p0
        movf p0, #2.4
        stp  [p6 + THING_VALUE], p0
        ret
@gone:  mov  r0, #0
        stw  [boss_most], r0
        mov  r0, #40
        stw  [shake], r0
        effect sound_blast
        movf p0, #9
        call explode
        movf p0, #6
        call explode
        jmp  remove

core_text:  .byte "THE PODS ARE GONE! ITS CORE IS", 10, "OPEN! GET IT, GET IT!", 0
dying_text: .byte "NO! I WAS GOING TO SEASON", 10, "THE WHOLE GALAXY!", 0

; Go where the mill is. In: p7 = a part. Out: p6 = the mill, and Z is set if it is gone, along with
; this part. Changes p0 and p2.
stay_on_mill:
        ldp  p6, [p7 + THING_FROM]
        ldp  p0, [p6 + THING_KIND]
        cmpp p0, #mill_kind
        jne  @gone
        ldp  p2, [p6 + PLACE_X]
        stp  [p7 + PLACE_X], p2
        ldp  p2, [p6 + PLACE_Y]
        stp  [p7 + PLACE_Y], p2
        ldp  p2, [p6 + PLACE_Z]
        stp  [p7 + PLACE_Z], p2
        cmpp p0, #0
        ret
@gone:  call remove
        cmpp p0, #0
        ret

move_crank:
        call stay_on_mill
        jeq  @done
        ldw  r0, [p6 + PLACE_ANGLE_Z]
        stw  [p7 + PLACE_ANGLE_Z], r0
        ldw  r0, [p7 + PLACE_ANGLE_Y]
        add  r0, #$0240
        stw  [p7 + PLACE_ANGLE_Y], r0
@done:  ret

POD_FAR = 9.0
move_pod:
        call stay_on_mill
        jeq  @done
        ldw  r0, [pods_left]
        add  r0, #1
        stw  [pods_left], r0
        ldw  r4, [p7 + THING_VALUE]
        add  r4, #150
        stw  [p7 + THING_VALUE], r4
        cos  p0, r4
        mulf p0, #POD_FAR
        ldp  p1, [p7 + PLACE_X]
        addf p0, p1
        stp  [p7 + PLACE_X], p0
        sin  p0, r4
        mulf p0, #POD_FAR * 0.8
        ldp  p1, [p7 + PLACE_Y]
        addf p0, p1
        stp  [p7 + PLACE_Y], p0
        ldp  p0, [p7 + PLACE_Z]
        subf p0, #5
        stp  [p7 + PLACE_Z], p0
        ldw  r0, [p7 + PLACE_ANGLE_Y]
        add  r0, #$0300
        stw  [p7 + PLACE_ANGLE_Y], r0
        mov  r3, #110
        jmp  shoot_often
@done:  ret

; The core glows at the mill's waist, and shoots quickly.
move_core:
        call stay_on_mill
        jeq  @done
        ldp  p0, [p7 + PLACE_Z]
        subf p0, #4.6
        stp  [p7 + PLACE_Z], p0
        ldw  r0, [p7 + PLACE_ANGLE_Z]
        add  r0, #$0500
        stw  [p7 + PLACE_ANGLE_Z], r0
        mov  r3, #26
        jmp  shoot_often
@done:  ret
