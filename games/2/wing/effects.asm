; Light, blasts and pieces.

flash_kind:  kind glow_hot_mesh, move_flash, 0, 1, 0, CLEAR | FACING, 0, 0.0, 0.0, 0.0
piece_kind:  kind shard_mesh, move_piece, 0, 1, 0, 0, 0, 0.0, 0.0, 0.0
goo_kind:    kind glow_goo_mesh, move_spark, 0, 1, 0, CLEAR | FACING, 0, 0.0, 0.0, 0.0

; A small flash of goo where a shot hits. In: p7 = where, p0 = its size. Changes p1 to p3 and p6.
spark:  pushp p0
        movp p0, #goo_kind
        call new_bit
        popp p0
        jeq  @done
        stp  [p6 + THING_VALUE], p0
        start_at_other
@done:  ret

move_spark:
        ldw  r2, [p7 + THING_AGE]
        cmp  r2, #7
        jgeu remove
        ext  p0, r2
        itof p0, p0
        mulf p0, #0.25
        addf p0, #0.6
        ldp  p1, [p7 + THING_VALUE]
        mulf p0, p1
; Make a thing as large as p0 in all directions.
resize: stp  [p7 + PLACE_SCALE_X], p0
        stp  [p7 + PLACE_SCALE_Y], p0
        stp  [p7 + PLACE_SCALE_Z], p0
        ret

; A blast with pieces that fly off. In: p7 = where, p0 = its size. Changes all but p7.
explode:
        pushp p0
        movp p0, #flash_kind
        call new_bit
        popp p0
        jeq  @done
        stp  [p6 + THING_VALUE], p0
        start_at_other
        ; As fast as half of what was there.
        ldp  p0, [p7 + THING_SPEED_Z]
        mulf p0, #0.5
        stp  [p6 + THING_SPEED_Z], p0
        mov  r8, #4
@piece: movp p0, #piece_kind
        call new_bit
        jeq  @done
        start_at_other
        call any_way
        mulf p0, #0.5
        stp  [p6 + THING_SPEED_X], p0
        call any_way
        mulf p0, #0.4
        addf p0, #0.25
        stp  [p6 + THING_SPEED_Y], p0
        call any_way
        mulf p0, #0.5
        addf p0, #0.4
        stp  [p6 + THING_SPEED_Z], p0
        sub  r8, #1
        jne  @piece
@done:  ret

; A random number from -1 to 1. Out: p0.
any_way:
        ldw  r0, [RANDOM]
        exts p0, r0
        itof p0, p0
        divf p0, #32768
        ret

MOST_GLOW = 0.45                      ; how large a flash can be, for each unit of distance

; From white over orange to a dark red.
move_flash:
        ldw  r2, [p7 + THING_AGE]
        cmp  r2, #20
        jgeu remove
        movp p2, #glow_hot_mesh
        cmp  r2, #5
        jltu @color
        movp p2, #glow_warm_mesh
        cmp  r2, #12
        jltu @color
        movp p2, #glow_dim_mesh
@color: stp  [p7 + THING_MESH], p2
        ext  p0, r2
        itof p0, p0
        mulf p0, #0.13
        addf p0, #0.8
        ldp  p1, [p7 + THING_VALUE]
        mulf p0, p1
        ; Not so large that it covers the screen when it is close, because mixing so many pixels is slow.
        pushp p0
        ldp  p0, [p7 + PLACE_X]
        ldp  p3, [camera + CAMERA_X]
        subf p0, p3
        ldp  p1, [p7 + PLACE_Y]
        ldp  p3, [camera + CAMERA_Y]
        subf p1, p3
        ldp  p2, [p7 + PLACE_Z]
        ldp  p3, [camera + CAMERA_Z]
        subf p2, p3
        call to_length
        mulf p3, #MOST_GLOW
        popp p0
        cmpf p0, p3
        jles @fits
        movp p0, p3
@fits:  call resize
        jmp  move_on

move_piece:
        ldw  r2, [p7 + THING_AGE]
        cmp  r2, #44
        jgeu remove
        ldw  r0, [p7 + PLACE_ANGLE_X]
        add  r0, #$0900
        stw  [p7 + PLACE_ANGLE_X], r0
        ldw  r0, [p7 + PLACE_ANGLE_Y]
        add  r0, #$0500
        stw  [p7 + PLACE_ANGLE_Y], r0
        ldp  p0, [p7 + THING_SPEED_Y]
        subf p0, #0.02
        stp  [p7 + THING_SPEED_Y], p0
        jmp  move_on
