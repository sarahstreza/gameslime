; Pip and Dollop, who fly along. They shoot and talk, but nothing can hit them, and they never win the
; mission for the player.

MATES = 2
        .var mates, MATES * PLACE_SIZE
        .var mates_here, 2            ; 1 while they fly along
        .var mates_way, 4             ; 0 when they are in their place, and up to 1 when they are out of sight

; Where each one flies: to the right of the ship, above it and ahead of it.
mate_places:
        .float -13.0, 2.5, 16.0
        .float 14.0, 4.5, 22.0

; Bring a coordinate closer to a number, by a part of the way. Changes p0.
        .macro come_closer goal, place, part
        ldp  p0, [p7 + \place]
        subf \goal, p0
        mulf \goal, #\part
        addf \goal, p0
        stp  [p7 + \place], \goal
        .endm

; They come at the start of a mission.
call_wingmates:
        copy_bytes still, mates, PLACE_SIZE
        copy_bytes still, mates + PLACE_SIZE, PLACE_SIZE
        mov  r0, #1
        stw  [mates_here], r0
        movf p0, #1
        stp  [mates_way], p0
        ret

fly_wingmates:
        ; They move in or out slowly.
        movf p0, #1
        ldw  r0, [mates_here]
        test r0, r0
        jeq  @leave
        movf p0, #0
@leave: follow mates_way, 0.02
        movp p7, #mates
        movp p6, #mate_places
        ldw  r8, [stage_time]
        mov  r9, #MATES
@next:  ; Follow half of what the ship does, and drift a little.
        mov  r0, r8
        shl  r0, #7
        sin  p2, r0
        mulf p2, #1.4
        ldw  r0, [open]
        test r0, r0
        jne  @free
        ldp  p0, [p6]
        ldp  p1, [mates_way]
        mulf p1, #6
        addf p1, #1
        mulf p0, p1
        ldp  p1, [ship + PLACE_X]
        mulf p1, #0.5
        addf p0, p1
        addf p0, p2
        ldp  p3, [p7 + PLACE_X]
        subf p0, p3
        mulf p0, #0.05
        addf p3, p0
        stp  [p7 + PLACE_X], p3
        ; Lean into the way they move.
        mulf p0, #24000
        ftoi p0, p0
        stw  [p7 + PLACE_ANGLE_Z], r0
        sar  r0, #1
        stw  [p7 + PLACE_ANGLE_Y], r0
        mov  r0, r8
        mov  r1, #180
        mul  p0, r0, r1
        cos  p2, r0
        ldp  p0, [p6 + 4]
        ldp  p1, [ship + PLACE_Y]
        mulf p1, #0.5
        addf p0, p1
        addf p0, #4
        addf p0, p2
        ldp  p3, [p7 + PLACE_Y]
        subf p0, p3
        mulf p0, #0.05
        addf p3, p0
        stp  [p7 + PLACE_Y], p3
        ldp  p0, [p6 + 8]
        ldp  p1, [ship + PLACE_Z]
        addf p0, p1
        stp  [p7 + PLACE_Z], p0
@armed: ; Now and then they fire.
        ldw  r0, [target + 2]
        test r0, r0
        jeq  @quiet
        ldw  r0, [RANDOM]
        cmp  r0, #1400
        jgeu @quiet
        pushp p6
        movp p0, #mate_bolt_kind
        call new_bit
        jeq  @no_bolt
        start_at_other
        keep_way p6, 8.0
@no_bolt:
        popp p6
@quiet: addp p6, #12
        addp p7, #PLACE_SIZE
        add  r8, #170
        sub  r9, #1
        jne  @next
        ret
@free:  push r8
        push r9
        call free_mate
        pop  r9
        pop  r8
        jmp  @armed

mate_bolt_kind: kind bolts_mesh, move_shot, 0, 1, 0, 0, 0, 0.0, 0.0, 0.0

draw_wingmates:
        ldp  p0, [stage]
        cmpp p0, #title
        jeq  @done
        cmpp p0, #brief
        jeq  @done
        ldp  p0, [mates_way]
        cmpf p0, #0.9
        jgts @done
        movp p0, #berry_ship_mesh
        movp p1, #mates
        call draw
        movp p0, #sky_ship_mesh
        movp p1, #mates + PLACE_SIZE
        call draw
@done:  ret

; In an open mission their places turn with the ship, and they follow it into turns a little later.
; p7 = the wingmate, p6 = its place.
free_mate:
        ldw  r10, [ship_angles + 2]
        ldp  p1, [mates_way]
        mulf p1, #6
        addf p1, #1
        ldp  p0, [p6]
        mulf p0, p1
        ldp  p2, [p6 + 8]
        addf p2, #14                  ; what they lose by being late
        sin  p4, r10
        ldw  r10, [ship_angles + 2]
        cos  p5, r10
        movp p1, p0
        mulf p1, p5
        movp p3, p2
        mulf p3, p4
        addf p1, p3                   ; to the right
        mulf p2, p5
        mulf p0, p4
        subf p2, p0                   ; and ahead
        ldp  p0, [ship + PLACE_X]
        addf p1, p0
        ldp  p0, [ship + PLACE_Z]
        addf p2, p0
        come_closer p1, PLACE_X, 0.08
        come_closer p2, PLACE_Z, 0.08
        ldp  p1, [p6 + 4]
        ldp  p0, [ship + PLACE_Y]
        addf p1, p0
        come_closer p1, PLACE_Y, 0.06
        ldw  r0, [ship_angles + 2]
        stw  [p7 + PLACE_ANGLE_Y], r0
        ldw  r0, [ship_angles]
        stw  [p7 + PLACE_ANGLE_X], r0
        ldw  r0, [ship_angles + 4]
        stw  [p7 + PLACE_ANGLE_Z], r0
        ret
