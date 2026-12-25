; What is only in open missions and in tunnels.

FOE_FREE = HITTABLE | TARGET | WANTED

; They hunt the ship. The value is their speed.
hunter_kind:   kind twist_mesh, move_hunter, touch_foe, 6, 200, FOE_FREE, 20, 1.9, 1.7, 1.6
; The same with more salt on them.
ace_kind:      kind cracker_mesh, move_hunter, touch_foe, 16, 400, FOE_FREE, 26, 1.7, 1.7, 1.7
; Pumps drink the lake. They are what the mission is about.
pump_kind:     kind pump_mesh, stay, touch_foe, 36, 1000, HITTABLE | TARGET | GOAL, 34, 8.0, 13.0, 8.0
; The carrier, which waits above its beam of light, and repairs whoever flies through that.
carrier_kind:  kind carrier_mesh, move_carrier, 0, 1, 0, HOME, 0, 0.0, 0.0, 0.0
light_kind:   kind beam_mesh, stay, 0, 1, 0, CLEAR, 0, 0.0, 0.0, 0.0
; The way into a tunnel, which leads into the next part of the mission.
shaft_kind:    kind shaft_mesh, move_shaft, touch_shaft, 1, 0, GOAL, 0, 11.0, 9.0, 11.0

; In tunnels: slabs across and posts from the floor to the ceiling. The value is how far they move.
slab_kind:     kind slab_mesh, move_slab, touch_land, 1, 0, LAND, 26, 15.0, 3.0, 1.5
post_kind:     kind post_mesh, move_post, touch_land, 1, 0, LAND, 26, 3.0, 15.0, 1.5
; The Drain, and the eye that it opens now and then.
drain_kind:    kind drain_mesh, move_drain, touch_land, 1, 0, HITTABLE | HARD | WANTED, 34, 9.0, 9.0, 1.5
eye_kind:      kind eye_mesh, move_eye, touch_foe, DRAIN_HEALTH, 3000, HITTABLE | TARGET | BOSS, 26, 4.2, 4.2, 3.5

; ---- Hunters

; Turn an angle of p7 toward another one. In: r0 = where to. Out: r5 = how much is missing.
        .macro turn_to field, most
        ldw  r1, [p7 + \field]
        sub  r0, r1
        mov  r5, r0
        cmp  r0, #\most
        jles @not_over
        mov  r0, #\most
@not_over:
        cmp  r0, #-\most
        jges @not_under
        mov  r0, #-\most
@not_under:
        add  r1, r0
        stw  [p7 + \field], r1
        .endm

; It flies past a ship that does a barrel roll, and then ahead of it for a while.
pass_ship:
        sub  r0, #1
        stw  [p7 + THING_PASS], r0
        cmp  r0, #COAST_TIME
        jlts @coast
        ldp  p0, [p7 + THING_SPEED_X]
        ldp  p2, [p7 + THING_SPEED_Z]
        atan2 r0, p0, p2
        turn_to PLACE_ANGLE_Y, $0500
        mov  r0, #0
        turn_to PLACE_ANGLE_X, $0200
        mov  r0, #0
        turn_to PLACE_ANGLE_Z, $0400
        ; Never into the ground.
        ldp  p0, [p7 + PLACE_X]
        ldp  p2, [p7 + PLACE_Z]
        call ground_height
        addf p0, #6
        ldp  p1, [p7 + PLACE_Y]
        cmpf p1, p0
        jges move_on
        stp  [p7 + PLACE_Y], p0
        jmp  move_on
@coast: ; The way that the ship pointed, so that it stays in front of the guns.
        ldp  p0, [barrel_ahead]
        ldp  p2, [barrel_ahead + 4]
        atan2 r0, p0, p2
        turn_to PLACE_ANGLE_Y, $0300
        mov  r0, #0
        turn_to PLACE_ANGLE_X, $0200
        mov  r0, #0
        turn_to PLACE_ANGLE_Z, $0200
        jmp  hunter_flies

move_hunter:
        ldw  r0, [p7 + THING_PASS]
        test r0, r0
        jne  pass_ship
        ldw  r0, [p7 + THING_FROM]
        test r0, r0
        jeq  @chase
        ; It flies on for a while after it came close, turning and climbing.
        sub  r0, #1
        stw  [p7 + THING_FROM], r0
        ldw  r0, [p7 + PLACE_ANGLE_Y]
        add  r0, #130
        stw  [p7 + PLACE_ANGLE_Y], r0
        mov  r0, #$1800
        turn_to PLACE_ANGLE_Z, $0200
        mov  r0, #$0600
        turn_to PLACE_ANGLE_X, 90
        jmp  hunter_flies
@chase: ldp  p0, [ship + PLACE_X]
        ldp  p3, [p7 + PLACE_X]
        subf p0, p3
        ldp  p1, [ship + PLACE_Y]
        ldp  p3, [p7 + PLACE_Y]
        subf p1, p3
        ldp  p2, [ship + PLACE_Z]
        ldp  p3, [p7 + PLACE_Z]
        subf p2, p3
        atan2 r12, p0, p2
        mulf p0, p0
        mulf p2, p2
        addf p0, p2
        sqrt p0, p0
        atan2 r13, p1, p0
        cmpf p0, #48
        jges @far
        ldw  r0, [RANDOM]
        and  r0, #63
        add  r0, #70
        stw  [p7 + THING_FROM], r0
@far:   mov  r0, r13
        turn_to PLACE_ANGLE_X, 100
        mov  r0, r12
        turn_to PLACE_ANGLE_Y, 150
        push r5
        ; Lean into the turn.
        mov  r0, r5
        cmp  r0, #1024
        jles @not_right
        mov  r0, #1024
@not_right:
        cmp  r0, #-1024
        jges @not_left
        mov  r0, #-1024
@not_left:
        shl  r0, #3
        turn_to PLACE_ANGLE_Z, $0200
        pop  r5
        ; Shoot when the ship is ahead.
        add  r5, #$0800
        cmp  r5, #$1000
        jgeu hunter_flies
        mov  r3, #45
        call shoot_often
hunter_flies:
        ; Never into the ground.
        ldp  p0, [p7 + PLACE_X]
        ldp  p2, [p7 + PLACE_Z]
        call ground_height
        addf p0, #7
        ldp  p1, [p7 + PLACE_Y]
        cmpf p1, p0
        jges @above
        addf p1, #0.9
        stp  [p7 + PLACE_Y], p1
        mov  r0, #$0700
        turn_to PLACE_ANGLE_X, 260
@above: movp p3, p7
        addp p3, #PLACE_ANGLE_X
        call find_ahead
        ldp  p3, [p7 + THING_VALUE]
        mulf p0, p3
        mulf p1, p3
        mulf p2, p3
        stp  [p7 + THING_SPEED_X], p0
        stp  [p7 + THING_SPEED_Y], p1
        stp  [p7 + THING_SPEED_Z], p2
        jmp  move_on

; Copy a number from a variable to the new thing. Changes p2.
        .macro copy_pair from, to
        ldp  p2, [\from]
        stp  [p6 + \to], p2
        .endm

; Shoot at where the ship will be if it does not turn. In: p7 = the foe. Changes all but p7.
FREE_GRAIN = 3.4                      ; how far they fly in a frame
shoot_free:
        ldp  p0, [ship + PLACE_X]
        ldp  p3, [p7 + PLACE_X]
        subf p0, p3
        ldp  p1, [ship + PLACE_Y]
        ldp  p3, [p7 + PLACE_Y]
        subf p1, p3
        ldp  p2, [ship + PLACE_Z]
        ldp  p3, [p7 + PLACE_Z]
        subf p2, p3
        pushp p2
        pushp p1
        pushp p0
        call to_length
        popp p0
        popp p1
        popp p2
        cmpf p3, #25
        jlts @done
        cmpf p3, #210
        jgts @done
        ; Frames until it is there.
        divf p3, #FREE_GRAIN
        divf p0, p3
        divf p1, p3
        divf p2, p3
        ldp  p5, [ship + THING_SPEED_X]
        addf p0, p5
        ldp  p5, [ship + THING_SPEED_Y]
        addf p1, p5
        ldp  p5, [ship + THING_SPEED_Z]
        addf p2, p5
        stp  [ahead_grain], p0
        stp  [ahead_grain + 4], p1
        stp  [ahead_grain + 8], p2
        movp p0, #grain_kind
        call new_grain
        jeq  @done
        start_at_other
        copy_pair ahead_grain, THING_SPEED_X
        copy_pair ahead_grain + 4, THING_SPEED_Y
        copy_pair ahead_grain + 8, THING_SPEED_Z
        effect sound_spit
@done:  ret
        .var ahead_grain, 12

; ---- The carrier and the shaft

BEAM_WIDE = 15.0
move_carrier:
        ldw  r0, [p7 + THING_AGE]
        cmp  r0, #1
        jne  @here
        movp p0, #light_kind
        call new_foe
        start_at_other
        movf p0, #0
        stp  [p6 + PLACE_Y], p0
@here:  ; Is the ship in the light, and does it need anything?
        near_ship PLACE_X, BEAM_WIDE, @done
        near_ship PLACE_Z, BEAM_WIDE, @done
        ldw  r0, [hull]
        cmp  r0, #MOST_HULL
        jne  @repair
        ldw  r0, [rockets]
        cmp  r0, #MOST_ROCKETS
        jeq  @done
@repair:
        mov  r0, #MOST_HULL
        stw  [hull], r0
        stw  [shield], r0
        stw  [boost], r0
        mov  r0, #MOST_ROCKETS
        stw  [rockets], r0
        effect sound_catch
        movp p0, #@text
        mov  r2, #WHO_MAMA
        jmp  radio
@done:  ret
@text:  .byte "GOOD AS NEW, DEAR.", 10, "MIND THE GLASS.", 0

        .var entered, 2               ; 1 when the ship flew into a shaft
move_shaft:
        ldw  r0, [p7 + PLACE_ANGLE_Y]
        add  r0, #60
        stw  [p7 + PLACE_ANGLE_Y], r0
        ret
touch_shaft:
        mov  r0, #1
        stw  [entered], r0
        ret

; ---- In tunnels

TUNNEL_MIDDLE = 14.0

; They sway around where they were made. FROM keeps that place.
        .macro sway_from place
        ldw  r0, [p7 + THING_AGE]
        cmp  r0, #1
        jne  @here
        ldp  p0, [p7 + \place]
        stp  [p7 + THING_FROM], p0
@here:  ldw  r0, [p7 + THING_AGE]
        mov  r1, #560
        mul  p0, r0, r1
        sin  p0, r0
        ldp  p1, [p7 + THING_VALUE]
        mulf p0, p1
        ldp  p1, [p7 + THING_FROM]
        addf p0, p1
        stp  [p7 + \place], p0
        .endm
move_slab:
        sway_from PLACE_Y
        jmp  stay
move_post:
        sway_from PLACE_X
        jmp  stay

DRAIN_HEALTH = 150
DRAIN_FAR    = 60.0

; It stays ahead of the ship and turns.
move_drain:
        ldw  r8, [p7 + THING_AGE]
        cmp  r8, #1
        jne  @here
        mov  r0, #DRAIN_HEALTH
        stw  [boss_most], r0
        stw  [boss_health], r0
        movp p0, #eye_kind
        call new_foe
        stp  [p6 + THING_FROM], p7
@here:  ldp  p0, [ship + PLACE_Z]
        addf p0, #DRAIN_FAR
        ldp  p1, [p7 + PLACE_Z]
        subf p0, p1
        mulf p0, #0.05
        ldp  p2, [pace]
        addf p0, p2
        stp  [p7 + THING_SPEED_Z], p0
        addf p1, p0
        stp  [p7 + PLACE_Z], p1
        mov  r1, #260
        mul  p0, r8, r1
        sin  p0, r0
        mulf p0, #5
        stp  [p7 + PLACE_X], p0
        mov  r1, #370
        mul  p0, r8, r1
        cos  p0, r0
        mulf p0, #4
        addf p0, #TUNNEL_MIDDLE
        stp  [p7 + PLACE_Y], p0
        ldw  r0, [boss_health]
        test r0, r0
        jeq  @gone
        ; Faster when there is little left of it.
        mov  r1, #90
        cmp  r0, #DRAIN_HEALTH / 2
        jgeu @turn
        mov  r1, #240
@turn:  ldw  r0, [p7 + PLACE_ANGLE_Z]
        add  r0, r1
        stw  [p7 + PLACE_ANGLE_Z], r0
        ret
@gone:  mov  r0, #0
        stw  [boss_most], r0
        mov  r0, #50
        stw  [shake], r0
        effect sound_blast
        movf p0, #9
        call explode
        movf p0, #6
        call explode
        jmp  remove

; The eye looks out in the middle of the wheel, and shoots while it is there. After 4 seconds it hides
; behind the wheel for a while.
move_eye:
        ldp  p6, [p7 + THING_FROM]
        ldp  p0, [p6 + THING_KIND]
        cmpp p0, #drain_kind
        jne  remove
        ldp  p2, [p6 + PLACE_X]
        stp  [p7 + PLACE_X], p2
        ldp  p2, [p6 + PLACE_Y]
        stp  [p7 + PLACE_Y], p2
        ldp  p2, [p6 + PLACE_Z]
        ldw  r0, [p7 + THING_AGE]
        ext  p0, r0
        mov  r3, #330
        mod  r0, p0, r3
        cmp  r0, #240
        jgeu @hides
        subf p2, #3
        stp  [p7 + PLACE_Z], p2
        mov  r3, #22
        jmp  shoot_often
@hides: addf p2, #6
        stp  [p7 + PLACE_Z], p2
        ret
