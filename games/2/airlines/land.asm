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
GRID_SIDE   = SIDE + 2                ; one more on each side, for the slopes at the edge
GRID_ROW    = GRID_SIDE * 4
GRID_FIRST  = GRID_ROW + 4            ; its southwest corner
        .var edge_from, EDGE * 2      ; the corner that each one of the skirt hangs from, times 16
        .var picture_number, 2
        .var chunks_drawn, 2
        .var chunks_made, 2           ; in all, for tests
        .var chunks_new, 2            ; for this picture, with those that the flight before it looked at
        .var chunks_most, 2           ; how many there may be
FEW_CHUNKS  = 2
SPLIT_MARKS = 1024
        .var split_marks, SPLIT_MARKS * 2 ; the last picture in which a chunk was split, by a number made of its place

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
        ldp  p2, [land_narrow]
        mulf p1, p2
        cmpf p0, p1
        jlts @split
        call has_runway
        test r0, r0
        jeq  @whole
@split: ; Its four parts have to be there first. Until this and the next pictures have made them, it does for
        ; now. But what was split in the last picture stays so, or the land would flicker.
        mov  r0, r9
        shr  r0, #4
        mov  r1, r10
        shr  r1, #4
        mov  r2, #37
        mul  p1, r1, r2
        add  r0, r2
        mov  r1, r8
        shl  r1, #8
        add  r0, r1
        and  r0, #SPLIT_MARKS - 1
        ext  p1, r0
        shlp p1, #1
        addp p1, #split_marks
        stp  [split_mark], p1
        sub  r8, #1
        push r11
        push r10
        push r9
        push r8
        ldw  r0, [chunks_most]
        cmp  r0, #FEW_CHUNKS
        jgtu @parts
        ldw  r0, [p1]
        ldw  r1, [picture_number]
        sub  r1, #1
        cmp  r0, r1
        jeq  @parts
        call @again
        call is_made
        jne  @wait
        call @again
        add  r1, r11
        call is_made
        jne  @wait
        call @again
        add  r2, r11
        call is_made
        jne  @wait
        call @again
        add  r1, r11
        add  r2, r11
        call is_made
        jeq  @parts
@wait:  pop  r8
        pop  r9
        pop  r10
        pop  r11
        add  r8, #1
        jmp  @whole
@parts: ldw  r1, [picture_number]
        ldp  p2, [split_mark]
        stw  [p2], r1
        call @again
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
        .var split_mark, 4

; Make a chunk if it is not there and this picture may. In: r0 = its size, r1 and r2 = its southwest cell.
; Out: Z is set if it is there now. Changes everything but p6.
is_made:
        mov  r8, r0
        mov  r9, r1
        mov  r10, r2
        call look_chunk
        cmpp p7, #0
        jne  @there
        ldw  r0, [chunks_new]
        ldw  r1, [chunks_most]
        cmp  r0, r1
        jgeu @not
@there: call find_chunk
        cmp  r0, r0
        ret
@not:   mov  r0, #1
        test r0, r0
        ret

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

; Look for a chunk. In: r8 = its size, r9 and r10 = its southwest cell.
; Out: p7 = its slot, or 0 if it is not there. `chunk_key` is its key, and `chunk_set` its first slot.
; Changes p0 to p3.
look_chunk:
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
        stp  [chunk_set], p7
        ldp  p0, [chunk_key]
        mov  r4, #WAYS
@next:  ldp  p1, [p7]
        cmpp p1, p0
        jeq  @found
        addp p7, #SLOT_SIZE
        sub  r4, #1
        jne  @next
        movp p7, #0
@found: ret
        .var chunk_set, 4

; Find the slot of a chunk, and make the chunk if it is not there.
; In: r8 = its size, r9 and r10 = its southwest cell. Out: p7 = its slot. Changes p0 to p3 and p5.
find_chunk:
        call look_chunk
        ldw  r5, [picture_number]
        cmpp p7, #0
        jne  @found
        ; It takes the place of the one that was not used for the longest time.
        ldp  p7, [chunk_set]
        movp p3, p7
        mov  r4, #0
        mov  r11, #WAYS
@next:  mov  r10, r5
        ldw  r0, [p7 + SLOT_USED]
        sub  r10, r0
        cmp  r10, r4
        jltu @newer
        mov  r4, r10
        movp p3, p7
@newer: addp p7, #SLOT_SIZE
        sub  r11, #1
        jne  @next
        movp p7, p3
        ldp  p0, [chunk_key]
        stp  [p7 + SLOT_KEY], p0
        ldw  r5, [picture_number]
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
        ldw  r0, [chunks_new]
        add  r0, #1
        stw  [chunks_new], r0
        pushp p7
        call fill_grid
        popp p7
        ; Is there nothing but sea?
        movp p0, #grid
@look:  ldp  p2, [p0]
        cmpp p2, #0
        jne  @land
        addp p0, #4
        cmpp p0, #grid + GRID_BYTES
        jne  @look
        mov  r0, #1
        stw  [p7 + SLOT_SEA], r0
        mov  r0, #0
        stw  [p7 + SLOT_BASE], r0
        jmp  @done
@land:  mov  r0, #0
        stw  [p7 + SLOT_SEA], r0
        ; Heights count from the middle.
        ldw  r10, [grid + GRID_FIRST + (SIDE / 2) * (GRID_ROW + 4)]
        stw  [p7 + SLOT_BASE], r10

        movp p4, #grid + GRID_FIRST
        movp p6, p7
        addp p6, #SLOT_CORNER
        mov  r11, #SIDE
@row:   mov  r7, #SIDE
@corner:
        ldw  r0, [p4]
        ; Some corners are a little darker. Which ones depends only on the land, so chunks agree.
        mov  r2, r0
        shr  r2, #4
        xor  r2, r0
        and  r2, #6
        ext  p1, r2
        addp p1, #tints
        ldw  r2, [p1]
        stw  [p6 + CORNER_COLOR], r2
        sub  r0, r10
        stw  [p6 + CORNER_Y], r0
        ; Where it faces, from how much it rises between the corners next to it. Water is level.
        mov  r2, #0
        mov  r3, #0
        ldw  r1, [p4 + 2]
        test r1, r1
        jeq  @level
        ldw  r2, [p4 - 4]
        ldw  r1, [p4 + 4]
        sub  r2, r1
        call @slope
        mov  r3, r2
        ldw  r2, [p4 - GRID_ROW]
        ldw  r1, [p4 + GRID_ROW]
        sub  r2, r1
        call @slope
@level: stb  [p6 + CORNER_NORMAL], r3
        mov  r0, #127
        stb  [p6 + CORNER_NORMAL + 1], r0
        stb  [p6 + CORNER_NORMAL + 2], r2
        addp p4, #4
        addp p6, #CORNER_SIZE
        sub  r7, #1
        jne  @corner
        addp p4, #8
        sub  r11, #1
        jne  @row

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
        movp p4, #grid + GRID_FIRST
        mov  r5, #CHUNK_CELLS
@rows:  mov  r6, #CHUNK_CELLS
@cell:  ldw  r0, [p4 + 2]             ; southwest
        ldw  r1, [p4 + GRID_ROW + 2]  ; northwest
        ldw  r2, [p4 + GRID_ROW + 6]  ; northeast
        ldw  r3, [p4 + 6]             ; southeast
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
        addp p4, #GRID_ROW - CHUNK_CELLS * 4
        sub  r5, #1
        jne  @rows

        ; The skirt is made of what is above it.
        movp p5, #edge_from
@hang:  ldw  r0, [p5]
        shr  r0, #4
        ext  p1, r0
        mov  r3, #SIDE
        div  p0, p1, r3               ; its row
        mod  r2, p1, r3               ; and its column
        mov  r3, #GRID_SIDE
        mul  p0, r0, r3
        add  r0, r2
        ext  p0, r0
        shlp p0, #2
        addp p0, #grid + GRID_FIRST
        ldw  r2, [p0 + 2]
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
; In: r2 = feet over two cells. Out: r2 = that as part of a direction, where 127 is up.
@slope: sar  r2, #6
        cmp  r2, #127
        jles @not_steep
        mov  r2, #127
@not_steep:
        cmp  r2, #-127
        jges @sloped
        mov  r2, #-127
@sloped:
        ret
tints:  .word rgb(255, 255, 255), rgb(238, 240, 238), rgb(248, 246, 240), rgb(228, 232, 230)

; Read the land of a chunk. In: p7 = its slot. Changes everything.
fill_grid:
        ldp  p5, [p7 + SLOT_KEY]
        mov  r12, r10
        and  r12, #7                  ; its size
        and  r10, #-8                 ; its southwest cell
        and  r11, #-8
        mov  r0, #1
        shl  r0, r12
        stw  [fill_step], r0
        ; From afar nobody sees that the ground is level around a runway.
        mov  r0, #0
        stw  [flat_count], r0
        cmp  r12, #2
        jgtu @wide
        pushp p5
        mov  r0, #4
        shl  r0, r12
        add  r10, r0
        add  r11, r0
        ext  p0, r12
        shlp p0, #2
        addp p0, #chunk_halves
        ldp  p2, [p0]
        mulf p2, #1.8
        mov  r0, #0
        mov  r1, r10
        mov  r2, #0
        mov  r3, r11
        call find_flats
        popp p5
@wide:  ldw  r0, [fill_step]
        sub  r10, r0
        sub  r11, r0
        stw  [fill_west], r10
        stw  [fill_south], r11
        mov  r9, r11
        movp p7, #grid
@row:   ldw  r8, [fill_west]
        mov  r0, #GRID_SIDE
@next:  push r0
        pushp p7
        call land_at
        popp p7
        stp  [p7], p0
        addp p7, #4
        ldw  r1, [fill_step]
        add  r8, r1
        pop  r0
        sub  r0, #1
        jne  @next
        ldw  r1, [fill_step]
        add  r9, r1
        cmpp p7, #grid + GRID_BYTES
        jne  @row
        jmp  level_grid
        .var fill_step, 2             ; from one corner to the next, in cells
        .var fill_west, 2
        .var fill_south, 2

; ---- One cell ----

; The land is what is drawn, so whoever asks how high it is looks at the finest chunk there.
        .var cell_key, 4              ; which cell this is: its column and its row
        .var cell_feet, 8             ; at its corners: southwest, southeast, northwest and northeast
        .var cell_kinds, 4            ; of its two triangles, the one in the northwest first

; May this picture look at a cell? Not if that needs new land and there was enough of that.
; In: r0 and r1 = the column and the row. Out: Z is clear if it may. Changes everything.
can_load:
        mov  r2, #1
        ldw  r3, [chunks_new]
        cmp  r3, #FEW_CHUNKS
        jltu @yes
        mov  r8, #0
        mov  r9, r0
        and  r9, #-8
        mov  r10, r1
        and  r10, #-8
        call look_chunk
        cmpp p7, #0
        ret
@yes:   test r2, r2
        ret

; In: r0 and r1 = the column and the row. Changes p0 to p3.
load_cell:
        ldp  p1, [cell_key]
        cmpp p0, p1
        jne  @other
        ret
@other: stp  [cell_key], p0
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        mov  r8, #0
        mov  r9, r0
        and  r9, #-8
        mov  r10, r1
        and  r10, #-8
        call find_chunk
        ldw  r0, [p7 + SLOT_SEA]
        test r0, r0
        jeq  @land
        movp p0, #0
        stp  [cell_feet], p0
        stp  [cell_feet + 4], p0
        stp  [cell_kinds], p0
        jmp  @done
@land:  ldp  p0, [cell_key]
        and  r0, #7
        and  r1, #7
        mov  r5, #SIDE
        mul  p1, r1, r5
        add  r2, r0
        shlp p1, #4                   ; the size of a corner, and of the two triangles of a cell
        addp p1, p7
        ldw  r6, [p7 + SLOT_BASE]
        ldw  r5, [p1 + SLOT_CORNER + CORNER_Y]
        add  r5, r6
        stw  [cell_feet], r5
        ldw  r5, [p1 + SLOT_CORNER + CORNER_SIZE + CORNER_Y]
        add  r5, r6
        stw  [cell_feet + 2], r5
        ldw  r5, [p1 + SLOT_CORNER + SIDE * CORNER_SIZE + CORNER_Y]
        add  r5, r6
        stw  [cell_feet + 4], r5
        ldw  r5, [p1 + SLOT_CORNER + (SIDE + 1) * CORNER_SIZE + CORNER_Y]
        add  r5, r6
        stw  [cell_feet + 6], r5
        shl  r1, #3
        add  r0, r1
        ext  p1, r0
        shlp p1, #4
        addp p1, p7
        ldw  r5, [p1 + SLOT_FACE + 6]
        sub  r5, #LAND_PAINT
        stw  [cell_kinds], r5
        ldw  r5, [p1 + SLOT_FACE + 14]
        sub  r5, #LAND_PAINT
        stw  [cell_kinds + 2], r5
@done:  popp p7
        popp p6
        popp p5
        popp p4
        ret

; One corner of the cell as a height in feet. Changes p3.
        .macro corner_height out, corner
        ldw  r7, [cell_feet + \corner * 2]
        exts \out, r7                 ; some land is lower than the sea
        itof \out, \out
        .endm

; How high the land is in the cell that was loaded last, on the same two triangles that are drawn.
; In: p0 and p1 = how far into the cell, east and north, from 0 to 1.
; Out: p0 = meters above the sea, r2 = the kind of land. Changes p1 to p3.
height_in_cell:
        pushp p4
        pushp p5
        corner_height p4, 0
        corner_height p5, 3
        cmpf p1, p0
        jlts @right
        ; Southwest, northwest, northeast.
        corner_height p2, 2
        subf p5, p2
        mulf p0, p5
        subf p2, p4
        mulf p1, p2
        addf p0, p1
        addf p0, p4
        ldw  r2, [cell_kinds]
        jmp  @done
@right: ; Southwest, northeast, southeast.
        corner_height p2, 1
        subf p5, p2
        mulf p1, p5
        subf p2, p4
        mulf p0, p2
        addf p0, p1
        addf p0, p4
        ldw  r2, [cell_kinds + 2]
@done:  mulf p0, #FOOT
        popp p5
        popp p4
        ret

; How high the ground is somewhere. In: p0 = the longitude, p1 = the latitude.
; Out: p0 = meters above the sea, r2 = the kind of land. Changes p1 to p3.
ground_height:
        pushp p4
        pushp p5
        ext  p4, r0
        ext  p5, r2
        mov  r0, r1
        mov  r1, r3
        call load_cell
        itof p0, p4
        divf p0, #65536
        itof p1, p5
        divf p1, #65536
        call height_in_cell
        popp p5
        popp p4
        ret
