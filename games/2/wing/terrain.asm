; Hills. A map has 32×32 cells of 64, with 0 in the middle, and the water is at a height of 0.
; scripts/draw-wing.mjs makes the maps: numbers for the heights, and 8×8 meshes, some of which are empty.

TERRAIN_HEIGHTS = 0
TERRAIN_CHUNKS  = 4
MAP_CELLS       = 32
CHUNKS          = 8                   ; along each side
CHUNK_SIZE      = 256.0
NO_GROUND       = -9000.0

        .var terrain, 4               ; the address of its record, or 0 for flat land
        .var land_place, PLACE_SIZE

; How high the ground is. In: p0 and p2 = x and z. Out: p0. Changes p1 to p3.
ground_height:
        ldp  p3, [terrain]
        cmpp p3, #0
        jeq  @flat
        ldp  p3, [p3 + TERRAIN_HEIGHTS]
        pushp p4
        pushp p5
        divf p0, #64
        addf p0, #MAP_CELLS / 2
        divf p2, #64
        addf p2, #MAP_CELLS / 2
        ; The cell, and where in it.
        floor p4, p0
        floor p5, p2
        itof p1, p4
        subf p0, p1
        itof p1, p5
        subf p2, p1
        cmpp p4, #MAP_CELLS
        jgeu @outside
        cmpp p5, #MAP_CELLS
        jgeu @outside
        ; Each row has one more number than there are cells.
        mov  r9, r10
        shl  r9, #5
        add  r9, r10
        add  r9, r8
        shl  r9, #2
        ext  p4, r9
        addp p3, p4
        cmpf p0, p2
        jgts @right
        ; The triangle on the far side: along z first, then along x.
        ldp  p5, [p3 + (MAP_CELLS + 1) * 4]
        ldp  p4, [p3]
        subf p5, p4
        mulf p2, p5
        addf p2, p4
        ldp  p5, [p3 + (MAP_CELLS + 2) * 4]
        ldp  p4, [p3 + (MAP_CELLS + 1) * 4]
        subf p5, p4
        mulf p0, p5
        addf p0, p2
        jmp  @water
@right: ldp  p5, [p3 + 4]
        ldp  p4, [p3]
        subf p5, p4
        mulf p0, p5
        addf p0, p4
        ldp  p5, [p3 + (MAP_CELLS + 2) * 4]
        ldp  p4, [p3 + 4]
        subf p5, p4
        mulf p2, p5
        addf p0, p2
@water: cmpf p0, #0
        jges @leave
@outside:
        movf p0, #0
@leave: popp p5
        popp p4
        ret
@flat:  ; There is none in space, so it is far below.
        ldp  p1, [level]
        ldw  r0, [p1 + LEVEL_LAND]
        test r0, r0
        movf p0, #0
        jne  @done
        movf p0, #NO_GROUND
@done:  ret

; Is a thing in the ground of an open mission? In: p7 = the thing.
; Out: the signed flags, where `jlts` goes if it is. Changes p0 to p3.
in_ground:
        ldp  p0, [p7 + PLACE_Y]
        ldp  p1, [terrain]
        cmpp p1, #0
        jeq  @flat
        cmpf p0, #90                  ; higher than any hill
        jgts @done
        ldp  p0, [p7 + PLACE_X]
        ldp  p2, [p7 + PLACE_Z]
        call ground_height
        ldp  p1, [p7 + PLACE_Y]
        cmpf p1, p0
@done:  ret
@flat:  ldp  p1, [level]
        ldw  r2, [p1 + LEVEL_LAND]
        test r2, r2
        jeq  @done                    ; nothing is below what flies in space: this leaves Z set
        cmpf p0, #0
        ret

; Draw the parts of the map that are ahead.
draw_land:
        ldp  p0, [terrain]
        cmpp p0, #0
        jeq  @done
        ldp  p7, [p0 + TERRAIN_CHUNKS]
        ; Along each row and each column, work with the middle of a part.
        movf p5, #-3.5 * CHUNK_SIZE
        mov  r8, #CHUNKS
@row:   movf p6, #-3.5 * CHUNK_SIZE
        mov  r9, #CHUNKS
@next:  ldp  p0, [p7]
        cmpp p0, #0
        jeq  @skip
        ; How far ahead is it?
        movp p0, p6
        ldp  p2, [camera + CAMERA_X]
        subf p0, p2
        movp p1, p5
        ldp  p2, [camera + CAMERA_Z]
        subf p1, p2
        ldp  p2, [camera_ahead]
        mulf p2, p0
        ldp  p3, [camera_ahead + 8]
        mulf p3, p1
        addf p2, p3
        cmpf p2, #-180
        jlts @skip
        cmpf p2, #650
        jgts @skip
        ; And how far to the side?
        ldp  p3, [camera_right]
        mulf p3, p0
        ldp  p0, [camera_right + 8]
        mulf p0, p1
        addf p3, p0
        absf p3
        mulf p2, #0.62
        addf p2, #230
        cmpf p3, p2
        jgts @skip
        ldp  p0, [p7]
        movp p1, #land_place
        call draw
@skip:  addp p7, #4
        addf p6, #CHUNK_SIZE
        sub  r9, #1
        jne  @next
        addf p5, #CHUNK_SIZE
        sub  r8, #1
        jne  @row
@done:  ret
