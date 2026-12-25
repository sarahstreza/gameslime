; The fleet of the salt, what stands on the land, and what is worth flying through.
; Each kind says what THING_VALUE means for it, which is the last number of `spawn`.

LAND = HITTABLE | HARD
FOE  = HITTABLE | TARGET | WANTED

; Pretzels. The value is how far they sway to the side.
twist_kind:    kind twist_mesh, move_twist, touch_foe, 4, 100, FOE, 20, 1.9, 1.7, 0.8
; Pretzels that fly ahead of the ship for a while and shoot. The value is how far they sway.
guard_kind:    kind twist_mesh, move_guard, touch_foe, 6, 200, FOE, 20, 1.9, 1.7, 0.8
; Crackers that fly at the ship and spin. The value is their speed.
cracker_kind:  kind cracker_mesh, move_cracker, touch_foe, 8, 150, FOE, 26, 1.6, 1.6, 0.9
; Chips that swoop from one side to the other. The value is their speed to the side.
chip_kind:     kind chip_mesh, move_chip, touch_foe, 2, 80, FOE, 16, 2.2, 1.0, 1.7
; Shakers stand on the ground and shoot. The value is not used.
shaker_kind:   kind shaker_mesh, move_shaker, touch_foe, 10, 250, HITTABLE | TARGET, 26, 1.7, 5.0, 1.7
; Crystals float and turn. The value is their size.
crystal_kind:  kind crystal_mesh, move_crystal, touch_foe, 8, 50, HITTABLE, 26, 1.7, 1.8, 1.7

; The land. Pillars turn by the value.
pillar_kind:   kind pillar_mesh, move_pillar, touch_land, 1, 0, LAND, 34, 2.9, 30.0, 2.9
arch_kind:     kind arch_mesh, move_arch, 0, 1, 0, 0, 0, 0.0, 0.0, 0.0
; What an arch is made of for whoever flies into it.
leg_kind:      kind 0, stay, touch_land, 1, 0, LAND, 34, 3.3, 21.0, 3.0
beam_kind:     kind 0, stay, touch_land, 1, 0, LAND, 34, 17.0, 2.8, 3.4
refinery_kind: kind refinery_mesh, stay, touch_foe, 24, 500, HITTABLE | TARGET, 34, 5.0, 14.0, 4.0

; Fly through these. The value is not used.
ring_kind:     kind ring_mesh, move_prize, touch_ring, 1, 0, 0, 0, 2.4, 2.4, 1.0
crate_kind:    kind crate_mesh, move_prize, touch_crate, 1, 0, 0, 0, 1.6, 1.6, 1.4

grain_kind:    kind grain_mesh, move_grain, 0, 4, 0, 0, 14, 0.0, 0.0, 0.0

GRAIN_SPEED = 2.4                     ; how much closer they come in a frame

; Shoot at the ship, so that the grain arrives where the ship is now if it only goes ahead.
; In: p7 = the foe. Changes all but p7.
shoot:  ldw  r0, [open]
        test r0, r0
        jne  shoot_free
        ldp  p5, [p7 + PLACE_Z]
        ldp  p0, [ship + PLACE_Z]
        subf p5, p0
        cmpf p5, #38
        jlts @done
        cmpf p5, #210
        jgts @done
        movp p0, #grain_kind
        call new_grain
        jeq  @done
        start_at_other
        ; Frames until it is there.
        divf p5, #GRAIN_SPEED
        ldp  p0, [ship + PLACE_X]
        ldp  p1, [p7 + PLACE_X]
        subf p0, p1
        divf p0, p5
        stp  [p6 + THING_SPEED_X], p0
        ldp  p0, [ship + PLACE_Y]
        ldp  p1, [p7 + PLACE_Y]
        subf p0, p1
        divf p0, p5
        stp  [p6 + THING_SPEED_Y], p0
        ldp  p0, [pace]
        subf p0, #GRAIN_SPEED
        stp  [p6 + THING_SPEED_Z], p0
        effect sound_spit
@done:  ret

; Count down, and shoot at 0. In: r3 = frames until the next one. Changes all but p7.
shoot_often:
        ldw  r0, [p7 + THING_WAIT]
        test r0, r0
        jeq  @now
        sub  r0, #1
        stw  [p7 + THING_WAIT], r0
        ret
@now:   ; A little earlier or later each time, so that foes do not shoot together.
        ldw  r0, [RANDOM]
        and  r0, #31
        add  r0, r3
        stw  [p7 + THING_WAIT], r0
        jmp  shoot

; Leave if a thing is farther than this from the ship along one direction. Changes p0 and p1.
        .macro near_ship offset, reach, else
        ldp  p0, [p7 + \offset]
        ldp  p1, [ship + \offset]
        subf p0, p1
        absf p0
        cmpf p0, #\reach
        jgts \else
        .endm

; Grains hit the ship, unless it rolls: then they fly back as shots.
move_grain:
        call move_on
        ldp  p0, [p7 + THING_KIND]
        cmpp p0, #0
        jeq  @done
        ldw  r0, [p7 + PLACE_ANGLE_Y]
        add  r0, #$0A00
        stw  [p7 + PLACE_ANGLE_Y], r0
        call in_ground
        jlts remove
        ldw  r0, [p7 + THING_AGE]
        cmp  r0, #130
        jgeu remove
        near_ship PLACE_Z, 2.4, @done
        near_ship PLACE_X, 1.7, @done
        near_ship PLACE_Y, 1.1, @done
        ldw  r0, [hull]
        cmp  r0, #0
        jles @done
        ldw  r0, [dodge_time]
        ldw  r1, [barrel_time]
        or   r0, r1
        test r0, r0
        jne  @back
        ldw  r0, [safe_time]
        test r0, r0
        jne  @done
        mov  r0, #14
        call hurt_ship
        jmp  remove
@back:  movp p0, #grain_back_kind
        call new_shot
        jeq  remove
        start_at_other
        keep_way p6, 7.5
        effect sound_tick
        jmp  remove
@done:  ret

grain_back_kind: kind grain_mesh, move_shot, 0, 4, 0, 0, 0, 0.0, 0.0, 0.0

; ---- Foes that fly

; The speed to the side of something that sways. In: r1 = how fast. Out: p0. Changes p1.
sway:   ldw  r0, [p7 + THING_AGE]
        mul  p0, r0, r1
        cos  p0, r0
        ldp  p1, [p7 + THING_VALUE]
        mulf p0, p1
        mulf p0, #0.035
        stp  [p7 + THING_SPEED_X], p0
; Lean into it.
lean:   mulf p0, #-9000
        ftoi p0, p0
        stw  [p7 + PLACE_ANGLE_Z], r0
        ret

move_twist:
        mov  r1, #380
        call sway
        movf p0, #-0.35
        stp  [p7 + THING_SPEED_Z], p0
        mov  r3, #90
        call shoot_often
        jmp  move_on

GUARD_FAR  = 62.0
GUARD_TIME = 420
move_guard:
        mov  r1, #420
        call sway
        mov  r1, #610
        ldw  r0, [p7 + THING_AGE]
        mul  p0, r0, r1
        cos  p0, r0
        mulf p0, #0.09
        stp  [p7 + THING_SPEED_Y], p0
        ldw  r0, [p7 + THING_AGE]
        cmp  r0, #GUARD_TIME
        jgeu @leave
        ; Go where it stays ahead of the ship, slower the closer it is to that place.
        ldp  p0, [ship + PLACE_Z]
        addf p0, #GUARD_FAR
        ldp  p1, [p7 + PLACE_Z]
        subf p0, p1
        mulf p0, #0.03
        ldp  p1, [pace]
        addf p0, p1
        stp  [p7 + THING_SPEED_Z], p0
        mov  r3, #70
        call shoot_often
        jmp  move_on
@leave: movf p0, #0.9
        stp  [p7 + THING_SPEED_Y], p0
        cmp  r0, #GUARD_TIME + 70
        jgeu remove
        jmp  move_on

move_cracker:
        ldw  r0, [p7 + PLACE_ANGLE_Z]
        add  r0, #$0200
        stw  [p7 + PLACE_ANGLE_Z], r0
        ldp  p0, [p7 + THING_VALUE]
        negf p0
        stp  [p7 + THING_SPEED_Z], p0
        ; It drifts to where the ship is.
        ldp  p0, [ship + PLACE_X]
        ldp  p1, [p7 + PLACE_X]
        subf p0, p1
        limit p0, 6.0
        mulf p0, #0.018
        stp  [p7 + THING_SPEED_X], p0
        ldp  p0, [ship + PLACE_Y]
        ldp  p1, [p7 + PLACE_Y]
        subf p0, p1
        limit p0, 6.0
        mulf p0, #0.018
        stp  [p7 + THING_SPEED_Y], p0
        jmp  move_on

move_chip:
        ; Down in the first second and up in the next one.
        ldw  r0, [p7 + THING_AGE]
        mov  r1, #500
        mul  p0, r0, r1
        cos  p0, r0
        mulf p0, #-0.16
        stp  [p7 + THING_SPEED_Y], p0
        ldp  p0, [p7 + THING_VALUE]
        stp  [p7 + THING_SPEED_X], p0
        mulf p0, #-14000
        ftoi p0, p0
        stw  [p7 + PLACE_ANGLE_Z], r0
        ; They fly the way that the ship does, but slower.
        movf p0, #0.35
        stp  [p7 + THING_SPEED_Z], p0
        mov  r3, #130
        call shoot_often
        jmp  move_on

move_shaker:
        ldw  r0, [p7 + PLACE_ANGLE_Y]
        add  r0, #$0100
        stw  [p7 + PLACE_ANGLE_Y], r0
        mov  r3, #60
        call shoot_often
        jmp  stay

move_crystal:
        ldw  r0, [p7 + PLACE_ANGLE_Y]
        add  r0, #$00C0
        stw  [p7 + PLACE_ANGLE_Y], r0
        ldp  p0, [p7 + THING_VALUE]
        call resize
        jmp  stay

; ---- The land

move_pillar:
        ldw  r0, [p7 + THING_VALUE + 2]
        stw  [p7 + PLACE_ANGLE_Y], r0
        jmp  stay

; An arch brings the things that stop the ship, on its first frame.
move_arch:
        ldw  r0, [p7 + THING_AGE]
        cmp  r0, #1
        jne  stay
        movp p0, #leg_kind
        movf p5, #13
        movf p4, #0
        call @part
        movp p0, #leg_kind
        movf p5, #-13
        movf p4, #0
        call @part
        movp p0, #beam_kind
        movf p5, #0
        movf p4, #23.6
        call @part
        jmp  stay
@part:  call new_foe
        jeq  @full
        start_at_other
        ldp  p0, [p6 + PLACE_X]
        addf p0, p5
        stp  [p6 + PLACE_X], p0
        stp  [p6 + PLACE_Y], p4
@full:  ret

; ---- Prizes

PULL = 2.0
        ; Move a prize along one coordinate of the way to the ship.
        .macro pull way, place
        mulf \way, #PULL
        ldp  p4, [p7 + \place]
        addf \way, p4
        stp  [p7 + \place], \way
        .endm

move_prize:
        ldw  r0, [p7 + PLACE_ANGLE_Z]
        add  r0, #$0180
        stw  [p7 + PLACE_ANGLE_Z], r0
        ldw  r0, [open]
        test r0, r0
        jeq  stay
        ; In open missions prizes turn to the ship, and come closer when it is near.
        ldw  r0, [camera + CAMERA_ANGLE_Y]
        stw  [p7 + PLACE_ANGLE_Y], r0
        near_ship PLACE_X, 55.0, @done
        near_ship PLACE_Z, 55.0, @done
        ldp  p0, [ship + PLACE_X]
        ldp  p3, [p7 + PLACE_X]
        subf p0, p3
        ldp  p1, [ship + PLACE_Y]
        ldp  p3, [p7 + PLACE_Y]
        subf p1, p3
        ldp  p2, [ship + PLACE_Z]
        ldp  p3, [p7 + PLACE_Z]
        subf p2, p3
        call to_length
        pull p0, PLACE_X
        pull p1, PLACE_Y
        pull p2, PLACE_Z
        cmpf p3, #5
        jgts @done
        ldp  p5, [p7 + THING_KIND]
        ldp  p0, [p5 + KIND_TOUCH]
        jmp  p0
@done:  ret

; Rings fill the shield and the afterburner.
touch_ring:
        ldw  r0, [shield]
        add  r0, #32
        call @most
        stw  [shield], r0
        ldw  r0, [boost]
        add  r0, #32
        call @most
        stw  [boost], r0
        mov  r0, #100
        call add_points
        effect sound_catch
        jmp  remove
@most:  cmp  r0, #96
        jleu @fits
        mov  r0, #96
@fits:  ret

touch_crate:
        ldw  r0, [rockets]
        add  r0, #2
        cmp  r0, #MOST_ROCKETS
        jleu @fits
        mov  r0, #MOST_ROCKETS
@fits:  stw  [rockets], r0
        effect sound_catch
        jmp  remove
