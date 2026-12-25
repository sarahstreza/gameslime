; What is only in space: dust, and what drifts in a belt.

; ---- Dust, which shows how fast the ship flies. Each speck stays in a box around the camera: one that
; leaves on one side comes back on the other one.

DUST      = 44
DUST_WIDE = 110.0

        .var dust_places, DUST * PLACE_SIZE
        .var dust_ready, 2

; Bring one coordinate of a speck back into the box. Changes p0 to p2.
        .macro stay_near place, eye
        ldp  p0, [p7 + \place]
        ldp  p1, [camera + \eye]
        subf p0, p1
        divf p0, #DUST_WIDE
        addf p0, #0.5
        floor p2, p0
        itof p2, p2
        subf p0, p2
        subf p0, #0.5
        mulf p0, #DUST_WIDE
        addf p0, p1
        stp  [p7 + \place], p0
        .endm

draw_dust:
        movp p7, #dust_places
        mov  r8, #DUST
        ldw  r0, [dust_ready]
        test r0, r0
        jne  @next
        mov  r0, #1
        stw  [dust_ready], r0
        mov  r9, #DUST * 3
@any:   call any_way
        mulf p0, #DUST_WIDE / 2
        stp  [p7 + PLACE_X], p0
        addp p7, #4
        sub  r9, #1
        test r9, r9
        jeq  @all
        ; After three numbers comes the next place.
        ext  p0, r9
        mov  r3, #3
        mod  r0, p0, r3
        test r0, r0
        jne  @any
        addp p7, #PLACE_SIZE - 12
        jmp  @any
@all:   movp p7, #dust_places
@next:  stay_near PLACE_X, CAMERA_X
        stay_near PLACE_Y, CAMERA_Y
        stay_near PLACE_Z, CAMERA_Z
        addp p7, #PLACE_SIZE
        sub  r8, #1
        jne  @next
        add_command SCENE_MESH, DUST, #speck_mesh, #dust_places
        ret

; ---- What drifts

; Rock candy breaks. The value is how fast it drifts to the side.
candy_kind:    kind candy_mesh, move_rock, touch_foe, 8, 100, HITTABLE | TARGET, 20, 3.2, 3.2, 3.2
; These do not. The value is the same.
boulder_kind:  kind boulder_mesh, move_rock, touch_land, 1, 0, LAND, 34, 7.0, 6.6, 7.0
cookie_kind:   kind cookie_mesh, move_rock, touch_land, 1, 0, LAND, 34, 6.0, 6.0, 5.0
; A doughnut to fly through.
donut_kind:    kind donut_mesh, move_donut, touch_donut, 1, 0, 0, 34, 24.0, 24.0, 3.6

move_rock:
        ; Each turns another way.
        ldw  r0, [p7 + THING_AGE]
        cmp  r0, #1
        jne  @here
        ldw  r0, [RANDOM]
        stw  [p7 + PLACE_ANGLE_Y], r0
        ldw  r0, [RANDOM]
        and  r0, #255
        add  r0, #60
        stw  [p7 + THING_FROM], r0
@here:  ldw  r1, [p7 + THING_FROM]
        ldw  r0, [p7 + PLACE_ANGLE_X]
        add  r0, r1
        stw  [p7 + PLACE_ANGLE_X], r0
        ldw  r0, [p7 + PLACE_ANGLE_Z]
        shr  r1, #1
        add  r0, r1
        stw  [p7 + PLACE_ANGLE_Z], r0
        ldp  p0, [p7 + THING_VALUE]
        stp  [p7 + THING_SPEED_X], p0
        jmp  move_on

move_donut:
        ldw  r0, [p7 + PLACE_ANGLE_Z]
        add  r0, #40
        stw  [p7 + PLACE_ANGLE_Z], r0
        jmp  stay

; Only its dough is solid. In: p7 = the doughnut.
touch_donut:
        ldp  p0, [ship + PLACE_X]
        ldp  p1, [p7 + PLACE_X]
        subf p0, p1
        mulf p0, p0
        ldp  p1, [ship + PLACE_Y]
        ldp  p2, [p7 + PLACE_Y]
        subf p1, p2
        mulf p1, p1
        addf p0, p1
        cmpf p0, #11.2 * 11.2
        jlts @done
        cmpf p0, #22.6 * 22.6
        jlts crash
@done:  ret
