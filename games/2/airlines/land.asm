; Land, drawn from close to far with ever larger cells.
;
; It is made of chunks of 8 x 8 cells. A chunk of size n has cells of 2^n of the smallest. Close to the
; camera chunks are split into four of half the size. Each one is a mesh in work RAM, which stays there
; until another one needs the room. A skirt hangs down around each, so that no gap shows next to a chunk of
; another size.

LARGEST     = 4                       ; chunks of this size are never part of another
CHUNK_CELLS = 8
SIDE        = CHUNK_CELLS + 1         ; corners along each side
CORNERS     = SIDE * SIDE
EDGE        = CHUNK_CELLS * 4         ; corners of the skirt
FACES       = CHUNK_CELLS * CHUNK_CELLS * 2
MESH_SPACE  = MESH_SIZE + (CORNERS + EDGE) * CORNER_SIZE + (FACES + EDGE * 2) * TRIANGLE_SIZE

SLOT_KEY    = 0                       ; which chunk it is, or 0
SLOT_USED   = 4                       ; the picture that it was last drawn in
SLOT_SEA    = 6                       ; 1 if it is nothing but sea
SLOT_BASE   = 8                       ; the height that its corners count from, in feet
SLOT_MESH   = 12
SLOT_CORNER = SLOT_MESH + MESH_SIZE
SLOT_SKIRT  = SLOT_CORNER + CORNERS * CORNER_SIZE
SLOT_FACE   = SLOT_SKIRT + EDGE * CORNER_SIZE
SLOT_SIZE   = SLOT_MESH + MESH_SPACE

; A chunk can be in 12 of the slots, and its place decides in which.
SETS        = 8
WAYS        = 12
        .var slots, SETS * WAYS * SLOT_SIZE
        .var grid, CORNERS * 4        ; the samples of the chunk that is made now
        .var edge_from, EDGE * 2      ; the corner that each one of the skirt hangs from, times 16
        .var picture_number, 2
        .var chunks_drawn, 2
        .var chunks_made, 2           ; in all, for tests

; Half of a chunk's side from north to south, in meters.
chunk_halves:
        .float CELL_METERS * 4, CELL_METERS * 8, CELL_METERS * 16, CELL_METERS * 32, CELL_METERS * 64

; ---- Once ----

; Fill in what is the same in every chunk.
make_slots:
        movp p0, #slots
        mov  r2, #CORNERS + EDGE
        stw  [p0 + SLOT_MESH + MESH_CORNERS], r2
        mov  r2, #FACES + EDGE * 2
        stw  [p0 + SLOT_MESH + MESH_TRIANGLES], r2
        mov  r2, #1
        stw  [p0 + SLOT_MESH + MESH_PARTS], r2
        movf p1, #1
        stp  [p0 + SLOT_MESH + MESH_SCALE], p1
        movf p1, #30000
        stp  [p0 + SLOT_MESH + MESH_RADIUS], p1

        movp p4, #slots + SLOT_CORNER
        mov  r12, #0                  ; row
@row:   mov  r13, #0                  ; column
@corner:
        mov  r0, r13
        sub  r0, #4
        shl  r0, #12
        stw  [p4 + CORNER_X], r0
        mov  r0, r12
        sub  r0, #4
        shl  r0, #12
        stw  [p4 + CORNER_Z], r0
        mov  r0, r13
        call texture_place
        stw  [p4 + CORNER_U], r0
        mov  r0, #8
        sub  r0, r12
        call texture_place
        stw  [p4 + CORNER_V], r0
        addp p4, #CORNER_SIZE
        add  r13, #1
        cmp  r13, #SIDE
        jne  @corner
        add  r12, #1
        cmp  r12, #SIDE
        jne  @row

        ; Around the edge: along the south to the east, then north, west and back.
        movp p4, #edge_from
        mov  r12, #0
        mov  r13, #0
@edge:  mov  r0, r13
        ext  p1, r0
        shlp p1, #2
        addp p1, #edge_steps
        ldw  r1, [p1]
        mov  r2, #CHUNK_CELLS
@along: mov  r0, r12
        shl  r0, #4
        stw  [p4], r0
        addp p4, #2
        add  r12, r1
        sub  r2, #1
        jne  @along
        add  r13, #1
        cmp  r13, #4
        jne  @edge
        movp p4, #edge_from
        movp p5, #slots + SLOT_SKIRT
@skirt: ldw  r0, [p4]
        ext  p0, r0
        addp p0, #slots + SLOT_CORNER
        ldw  r2, [p0 + CORNER_X]
        stw  [p5 + CORNER_X], r2
        ldw  r2, [p0 + CORNER_Z]
        stw  [p5 + CORNER_Z], r2
        ldw  r2, [p0 + CORNER_U]
        stw  [p5 + CORNER_U], r2
        ldw  r2, [p0 + CORNER_V]
        stw  [p5 + CORNER_V], r2
        addp p4, #2
        addp p5, #CORNER_SIZE
        cmpp p4, #edge_from + EDGE * 2
        jne  @skirt

        ; Two triangles for each cell, on the line from southwest to northeast.
        movp p4, #slots + SLOT_FACE
        mov  r12, #0
@cells: mov  r13, #0
@cell:  mov  r0, r12
        mov  r1, #SIDE
        mul  p1, r0, r1
        add  r2, r13                  ; southwest
        stw  [p4], r2
        stw  [p4 + 8], r2
        add  r2, #1
        stw  [p4 + 12], r2            ; southeast
        add  r2, #SIDE - 1
        stw  [p4 + 2], r2             ; northwest
        add  r2, #1
        stw  [p4 + 4], r2             ; northeast
        stw  [p4 + 10], r2
        addp p4, #16
        add  r13, #1
        cmp  r13, #CHUNK_CELLS
        jne  @cell
        add  r12, #1
        cmp  r12, #CHUNK_CELLS
        jne  @cells

        ; And two for each step along the edge.
        mov  r12, #0
@hang:  mov  r13, r12
        add  r13, #1
        and  r13, #EDGE - 1
        mov  r0, r12
        call edge_corner
        stw  [p4], r0
        stw  [p4 + 8], r0
        mov  r0, r13
        call edge_corner
        stw  [p4 + 2], r0
        add  r13, #CORNERS
        stw  [p4 + 4], r13
        stw  [p4 + 10], r13
        mov  r0, r12
        add  r0, #CORNERS
        stw  [p4 + 12], r0
        addp p4, #16
        add  r12, #1
        cmp  r12, #EDGE
        jne  @hang

        copy_rows slots, slots + SLOT_SIZE, SLOT_SIZE, SETS * WAYS - 1, 0, SLOT_SIZE
        ret
edge_steps: .word 1, 0, SIDE, 0, -1, 0, -SIDE, 0

; In: r0 = a corner along a side, 0-8. Out: r0 = its place in the texture, which repeats 16 times. The last
; place is one short, because the number would not fit. Changes p0.
texture_place:
        ext  p0, r0
        subp p0, #4
        shlp p0, #13
        cmpp p0, #32768
        jne  @done
        movp p0, #32767
@done:  ret

; In: r0 = a place along the edge. Out: r0 = the corner there.
edge_corner:
        ext  p0, r0
        shlp p0, #1
        addp p0, #edge_from
        ldw  r0, [p0]
        shr  r0, #4
        ret

; ---- Which chunks ----

        .var cull_x, 4                ; the middle of the chunk that is looked at, from the camera
        .var cull_z, 4

; Put all land that can be seen in the list.
draw_land:
        ldw  r0, [picture_number]
        add  r0, #1
        stw  [picture_number], r0
        mov  r0, #0
        stw  [chunks_drawn], r0
        ; The largest chunks around the camera, two to each side.
        mov  r9, #-2
@row:   mov  r10, #-2
@next:  mov  r0, #LARGEST
        ldw  r1, [lon + 2]
        and  r1, #-128
        mov  r3, r10
        shl  r3, #7
        add  r1, r3
        ldw  r2, [lat + 2]
        and  r2, #-128
        mov  r3, r9
        shl  r3, #7
        add  r2, r3
        push r9
        push r10
        call draw_part
        pop  r10
        pop  r9
        add  r10, #1
        cmp  r10, #3
        jne  @next
        add  r9, #1
        cmp  r9, #3
        jne  @row
        ret

; Draw a chunk, or the four that it consists of. In: r0 = its size, r1 and r2 = its southwest cell.
; Changes everything.
draw_part:
        mov  r8, r0
        mov  r9, r1
        mov  r10, r2
        ; Its middle, from the camera.
        mov  r11, #4
        shl  r11, r8
        mov  r0, #0
        mov  r1, r9
        add  r1, r11
        ldp  p1, [lon]
        subp p0, p1
        itof p0, p0
        ldp  p1, [east_meters]
        mulf p0, p1
        ldp  p1, [camera + CAMERA_X]
        subf p0, p1
        stp  [cull_x], p0
        mov  r2, #0
        mov  r3, r10
        add  r3, r11
        ldp  p2, [lat]
        subp p1, p2
        itof p1, p1
        mulf p1, #STEP_METERS
        ldp  p2, [camera + CAMERA_Z]
        subf p1, p2
        stp  [cull_z], p1
        ; Half its side.
        ext  p2, r8
        shlp p2, #2
        addp p2, #chunk_halves
        ldp  p6, [p2]
        ; How far is its closest side?
        absf p0
        ldp  p2, [across]             ; the cosine of the latitude
        mulf p2, p6
        subf p0, p2
        absf p1
        subf p1, p6
        cmpf p0, p1
        jges @farther
        movp p0, p1
@farther:
        ldp  p1, [view_far]
        cmpf p0, p1
        jgts @done
        stp  [chunk_away], p0
        call is_hidden
        jne  @done
        ; Split it if it is close for its size, or if a runway close by is on it.
        test r8, r8
        jeq  @whole
        ldp  p0, [chunk_away]
        ldp  p1, [above_ground]
        mulf p1, #0.8
        cmpf p0, p1
        jges @lower
        movp p0, p1
@lower: movp p1, p6
        ldp  p2, [land_detail]
        mulf p1, p2
        cmpf p0, p1
        jlts @split
        call has_runway
        test r0, r0
        jeq  @whole
@split: sub  r8, #1
        push r11
        push r10
        push r9
        push r8
        mov  r0, r8
        mov  r1, r9
        mov  r2, r10
        call draw_part
        call @again
        add  r1, r11
        call draw_part
        call @again
        add  r2, r11
        call draw_part
        call @again
        add  r1, r11
        add  r2, r11
        call draw_part
        pop  r8
        pop  r9
        pop  r10
        pop  r11
@done:  ret
@whole: jmp  draw_chunk
; The four numbers on the stack, below the address of who asks.
@again: popp p3
        pop  r0
        pop  r1
        pop  r2
        pop  r11
        push r11
        push r2
        push r1
        push r0
        jmp  p3
        .var chunk_away, 4

; Is a chunk outside of the picture? Takes a ball around it, at the height of the ground here.
; In: p6 = half its side, `cull_x` and `cull_z` = its middle from the camera.
; Out: Z is clear if it is. Changes p0 to p3 and p7.
is_hidden:
        pushp p4
        pushp p5
        movp p5, p6
        mulf p5, #1.42
        addf p5, #400
        ldp  p0, [cull_x]
        ldp  p1, [ground_below]
        ldp  p2, [camera + CAMERA_Y]
        subf p1, p2
        ldp  p2, [cull_z]
        along p3, camera_ahead
        addf p3, p5
        cmpf p3, #0
        jlts @hidden
        subf p3, p5
        absf p3
        mulf p3, #0.64
        mulf p5, #1.2
        addf p3, p5
        along p4, camera_right
        absf p4
        cmpf p4, p3
        jgts @hidden
        popp p5
        popp p4
        cmp  r0, r0
        ret
@hidden:
        popp p5
        popp p4
        mov  r0, #1
        test r0, r0
        ret

; Does a runway that is drawn need this chunk to be fine? In: p6 = half its side, `cull_x` and `cull_z`.
; Out: r0. Changes p0 to p3.
has_runway:
        push r8
        mov  r8, #0
@next:  ldw  r0, [near_count]
        cmp  r8, r0
        jeq  @no
        ext  p3, r8
        shlp p3, #4
        addp p3, #near_ports
        ldp  p0, [p3 + NEAR_X]
        ldp  p1, [camera + CAMERA_X]
        subf p0, p1
        ldp  p1, [cull_x]
        subf p0, p1
        absf p0
        ldp  p1, [p3 + NEAR_Z]
        ldp  p2, [camera + CAMERA_Z]
        subf p1, p2
        ldp  p2, [cull_z]
        subf p1, p2
        absf p1
        movp p2, p6
        addf p2, #2400
        add  r8, #1
        cmpf p1, p2
        jgts @next
        cmpf p0, p2
        jgts @next
        mov  r0, #1
        pop  r8
        ret
@no:    mov  r0, #0
        pop  r8
        ret

; Put a chunk in the list. In: r8 = its size, r9 and r10 = its southwest cell, p6 = half its side.
draw_chunk:
        call find_chunk
        ldw  r0, [chunks_drawn]
        add  r0, #1
        stw  [chunks_drawn], r0
        call new_place
        ldp  p0, [cull_x]
        ldp  p1, [camera + CAMERA_X]
        addf p0, p1
        stp  [p5 + PLACE_X], p0
        ldp  p0, [cull_z]
        ldp  p1, [camera + CAMERA_Z]
        addf p0, p1
        stp  [p5 + PLACE_Z], p0
        ldw  r0, [p7 + SLOT_BASE]
        exts p0, r0
        itof p0, p0
        mulf p0, #FOOT
        stp  [p5 + PLACE_Y], p0
        movf p0, #FOOT
        stp  [p5 + PLACE_SCALE_Y], p0
        movp p0, p6
        divf p0, #16384
        stp  [p5 + PLACE_SCALE_Z], p0
        ldp  p1, [across]
        mulf p0, p1
        stp  [p5 + PLACE_SCALE_X], p0
        movp p0, p7
        addp p0, #SLOT_MESH
        ldw  r2, [p7 + SLOT_SEA]
        test r2, r2
        jeq  add_mesh
        movp p0, #sea_mesh
        jmp  add_mesh

        .macro sea_corner x, z, u, v
        .word \x, 0, \z
        .byte 0, 1, 0, 0
        .word \u, \v, $FFFF
        .endm

; A chunk of sea, a little larger than the others so that no gap is left between two of them.
sea_mesh:
        .word 4, 2, 1, 0
        .float 1.0, 30000.0
        sea_corner -16400, -16400, -32768, 32767
        sea_corner -16400, 16400, -32768, -32768
        sea_corner 16400, 16400, 32767, -32768
        sea_corner 16400, -16400, 32767, 32767
        .word 0, 1, 2, LAND_PAINT + WATER
        .word 0, 2, 3, LAND_PAINT + WATER

; Find the slot of a chunk, and make the chunk if it is not there.
; In: r8 = its size, r9 and r10 = its southwest cell. Out: p7 = its slot. Changes p0 to p3 and p5.
find_chunk:
        ; Its key: the cell, whose low bits are 0 and leave room for the size and a mark.
        mov  r0, r9
        or   r0, r8
        mov  r1, r10
        or   r1, #1
        stp  [chunk_key], p0
        ; Its set. Neighbors are in different ones.
        mov  r2, r8
        add  r2, #3
        mov  r3, r9
        shr  r3, r2
        mov  r4, r10
        shr  r4, r2
        add  r3, r4
        add  r3, r4
        add  r3, r4
        mov  r4, r8
        shl  r4, #2
        add  r3, r4
        add  r3, r8
        and  r3, #SETS - 1
        mov  r4, #SLOT_SIZE
        mul  p2, r3, r4
        mov  r3, #WAYS
        mul  p7, r4, r3               ; p2 is at most 23,604, so its low half is all of it
        addp p7, #slots
        ldw  r5, [picture_number]
        mov  r4, #0                   ; the longest that one was not used
        movp p1, p7
        movp p3, p7
@next:  ldp  p5, [p7]
        cmpp p5, p0
        jeq  @found
        mov  r10, r5
        ldw  r11, [p7 + SLOT_USED]
        sub  r10, r11
        cmp  r10, r4
        jltu @newer
        mov  r4, r10
        movp p3, p7
@newer: addp p7, #SLOT_SIZE
        movp p5, p7
        subp p5, p1
        cmpp p5, #WAYS * SLOT_SIZE
        jne  @next
        ; It takes the place of the one that was not used for the longest time.
        movp p7, p3
        stp  [p7 + SLOT_KEY], p0
        stw  [p7 + SLOT_USED], r5
        jmp  make_chunk
@found: stw  [p7 + SLOT_USED], r5
        ret
        .var chunk_key, 4

; ---- Making one ----

; In: p7 = its slot, with its key. Changes p0 to p3 and p5.
make_chunk:
        pushp p4
        pushp p6
        ldw  r0, [chunks_made]
        add  r0, #1
        stw  [chunks_made], r0
        call fill_grid
        ; Is there nothing but sea?
        movp p0, #grid
@look:  ldp  p2, [p0]
        cmpp p2, #0
        jne  @land
        addp p0, #4
        cmpp p0, #grid + CORNERS * 4
        jne  @look
        mov  r0, #1
        stw  [p7 + SLOT_SEA], r0
        mov  r0, #0
        stw  [p7 + SLOT_BASE], r0
        jmp  @done
@land:  mov  r0, #0
        stw  [p7 + SLOT_SEA], r0
        ; Heights count from the middle.
        ldw  r10, [grid + (CORNERS / 2) * 4]
        stw  [p7 + SLOT_BASE], r10
        ; A larger chunk has the same slopes over larger cells, so its corners face up less.
        ldw  r2, [p7 + SLOT_KEY]
        and  r2, #7
        mov  r11, #64
        shr  r11, r2

        movp p4, #grid
        movp p6, p7
        addp p6, #SLOT_CORNER
        mov  r7, #CORNERS
@corner:
        ldp  p0, [p4]
        ; Some corners are a little darker. Which ones depends only on the land, so chunks agree.
        mov  r2, r1
        shr  r2, #3
        xor  r2, r0
        and  r2, #6
        ext  p1, r2
        addp p1, #tints
        ldw  r2, [p1]
        stw  [p6 + CORNER_COLOR], r2
        sub  r0, r10
        stw  [p6 + CORNER_Y], r0
        mov  r2, r1
        shl  r2, #6
        sar  r2, #10
        neg  r2
        stb  [p6 + CORNER_NORMAL], r2
        stb  [p6 + CORNER_NORMAL + 1], r11
        sar  r1, #10
        neg  r1
        stb  [p6 + CORNER_NORMAL + 2], r1
        addp p4, #4
        addp p6, #CORNER_SIZE
        sub  r7, #1
        jne  @corner

        ; The skirt hangs down farther from larger chunks.
        ldw  r4, [p7 + SLOT_KEY]
        and  r4, #7
        mov  r5, #250
        shl  r5, r4
        movp p5, #edge_from
@skirt: ldw  r0, [p5]
        ext  p0, r0
        addp p0, p7
        ldw  r2, [p0 + SLOT_CORNER + CORNER_Y]
        sub  r2, r5
        stw  [p6 + CORNER_Y], r2
        ldp  p1, [p0 + SLOT_CORNER + CORNER_NORMAL]
        stp  [p6 + CORNER_NORMAL], p1
        ldw  r2, [p0 + SLOT_CORNER + CORNER_COLOR]
        stw  [p6 + CORNER_COLOR], r2
        addp p5, #2
        addp p6, #CORNER_SIZE
        cmpp p5, #edge_from + EDGE * 2
        jne  @skirt

        ; A triangle has the kind that two of its corners share, or else that of the first.
        movp p4, #grid
        mov  r5, #CHUNK_CELLS
@rows:  mov  r6, #CHUNK_CELLS
@cell:  ldw  r0, [p4 + 2]             ; southwest
        ldw  r1, [p4 + SIDE * 4 + 2]  ; northwest
        ldw  r2, [p4 + SIDE * 4 + 6]  ; northeast
        ldw  r3, [p4 + 6]             ; southeast
        and  r0, #15
        and  r1, #15
        and  r2, #15
        and  r3, #15
        mov  r4, r0
        cmp  r1, r2
        jne  @first
        mov  r4, r1
@first: add  r4, #LAND_PAINT
        stw  [p6 + 6], r4
        mov  r4, r0
        cmp  r3, r2
        jne  @second
        mov  r4, r3
@second:
        add  r4, #LAND_PAINT
        stw  [p6 + 14], r4
        addp p4, #4
        addp p6, #16
        sub  r6, #1
        jne  @cell
        addp p4, #4
        sub  r5, #1
        jne  @rows

        movp p5, #edge_from
@hang:  ldw  r0, [p5]
        ext  p0, r0
        shrp p0, #2
        addp p0, #grid
        ldw  r2, [p0 + 2]
        and  r2, #15
        add  r2, #LAND_PAINT
        stw  [p6 + 6], r2
        stw  [p6 + 14], r2
        addp p5, #2
        addp p6, #16
        cmpp p5, #edge_from + EDGE * 2
        jne  @hang
@done:  popp p6
        popp p4
        ret
tints:  .word rgb(255, 255, 255), rgb(238, 240, 238), rgb(248, 246, 240), rgb(228, 232, 230)

; Read the samples of a chunk. In: p7 = its slot. Changes everything but p7.
fill_grid:
        pushp p7
        ldp  p0, [p7 + SLOT_KEY]
        mov  r10, r0
        and  r10, #7                  ; its size
        mov  r8, r0
        and  r8, #-8                  ; its southwest cell
        mov  r9, r1
        and  r9, #-8
        ; A pack with cells of the same size or smaller, with one tile that has all of the chunk.
        movp p7, #land_packs
@pack:  ldp  p6, [p7]
        addp p7, #4
        cmpp p6, #0
        jeq  @slow
        ldw  r2, [p6 + LAND_LEVEL]
        cmp  r2, r10
        jgtu @pack
        add  r2, #3
        cmp  r2, r10
        jltu @pack
        call find_tile
        test r2, r2
        jeq  @pack
        cmpp p0, #0
        jeq  @sea
        ldw  r2, [p6 + LAND_LEVEL]
        call place_in_tile
        addp p0, p2
        ; From one sample to the next, and from one row to the next.
        mov  r3, r10
        sub  r3, r2
        movp p2, #4
        shlp p2, r3
        movp p5, #TILE_ROW
        shlp p5, r3
        movp p6, #grid
        mov  r14, #SIDE
@row:   movp p1, p0
        mov  r15, #SIDE
@next:  ldp  p3, [p1]
        stp  [p6], p3
        addp p1, p2
        addp p6, #4
        sub  r15, #1
        jne  @next
        addp p0, p5
        sub  r14, #1
        jne  @row
        popp p7
        ret
@sea:   fill_bytes 0, grid, CORNERS * 4
        popp p7
        ret
@slow:  ; One by one, from wherever each is.
        movp p6, #grid
        mov  r11, #1
        shl  r11, r10
        mov  r14, #SIDE
@rows:  push r8
        mov  r15, #SIDE
@each:  mov  r0, r8
        mov  r1, r9
        call land_at
        stp  [p6], p0
        addp p6, #4
        add  r8, r11
        sub  r15, #1
        jne  @each
        pop  r8
        add  r9, r11
        sub  r14, #1
        jne  @rows
        popp p7
        ret
