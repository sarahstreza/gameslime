; Touching: which objects and tiles overlap, and the scripts that run when they begin to.

; One entry in a kind's list of touches. A 0 ends the list. The list is in a ROM bank with the
; routine that KIND_TOUCHES names, and that bank is in view whenever this file reads the list.
TOUCH_WHAT   = 0                      ; TOUCH_OBJECT or TOUCH_TILE
TOUCH_ID     = 1                      ; the kind of object, or the tile
TOUCH_SCRIPT = 2                      ; far pointer
TOUCH_BIT    = 5                      ; for a tile, its bit in OBJECT_TILES
TOUCH_SIZE   = 6

TOUCH_OBJECT = 1
TOUCH_TILE   = 2

TOUCH_ROW    = MAX_OBJECTS / 8        ; bytes for one object in `touching`
NEAR         = 34                     ; boxes further apart than this cannot meet

        .var touching, MAX_OBJECTS * TOUCH_ROW ; a bit for each object that each object touches
        .var touch_entry, 2
        .var touch_mask, 1
        .var touch_byte, 2            ; address of the bit's byte in `touching`
        .var touched_x, 2             ; the left and top edges of the tile being touched
        .var touched_y, 2
        .var scan_column, 2
        .var scan_row, 2
        .var inner_left, 2            ; the cells that the box covers
        .var inner_right, 2
        .var inner_top, 2
        .var inner_bottom, 2
        .var outer_left, 2            ; the cells to look at
        .var outer_right, 2
        .var outer_bottom, 2

; Forget what the object at an index touches, and what touches it. In: r0 = index.
forget_touches:
        pushw w2
        push r0
        ext  w1, r0
        shlw w1, #3
        addw w1, #touching
        movw w0, #0
        stw  [w1], w0
        stw  [w1+2], w0
        stw  [w1+4], w0
        stw  [w1+6], w0
        pop  r0
        call find_bit
        not  r0                       ; r1 = the byte in each row
        movw w1, #touching
        ext  w2, r1
        addw w1, w2
        mov  r4, #MAX_OBJECTS
@row:   ld   r1, [w1]
        and  r1, r0
        st   [w1], r1
        addw w1, #TOUCH_ROW
        sub  r4, #1
        jne  @row
        popw w2
        ret

; In: r0 = index. Out: r0 = its bit, r1 = the byte that holds the bit.
find_bit:
        mov  r1, r0
        and  r0, #7
        mov  r2, #1
        shl  r2, r0
        mov  r0, r2
        shr  r1, #3
        ret

run_touches:
        pushw w3
        movw w3, #objects
@next:  ldw  w0, [objects_end]
        cmpw w3, w0
        jgeu @done
        ld   r0, [w3+OBJECT_STATE]
        cmp  r0, #LIVE
        jne  @skip
        ldw  w1, [w3+OBJECT_KIND]
        addw w1, #KIND_TOUCHES
        call run_script
@skip:  addw w3, #OBJECT_SIZE
        jmp  @next
@done:  popw w3
        ret

; Everything that one object can touch. In: w0 = its list, w3 = object.
touch_list:
        pushw w2
        movw w2, w0
@entry: ld   r0, [w2+TOUCH_WHAT]
        test r0, r0
        jeq  @done
        stw  [touch_entry], w2
        cmp  r0, #TOUCH_TILE
        jeq  @tile
        call touch_objects
        jmp  @next
@tile:  call touch_tiles
@next:  ld   r0, [w3+OBJECT_STATE]
        cmp  r0, #LIVE
        jne  @done
        addw w2, #TOUCH_SIZE
        jmp  @entry
@done:  popw w2
        ret

; Whether two objects touch. Solid ones do when they are side by side. `box` is already that of w3.
; In: w3 = object, w2 = the other. Out: r0 = 1 or 0, and its flags.
objects_touch:
        pushw w2
        ldw  w0, [w3+OBJECT_X + 1]
        ldw  w1, [w2+OBJECT_X + 1]
        subw w1, w0
        addw w1, #NEAR
        cmpw w1, #NEAR * 2 + 1
        jgeu @no
        ld   r0, [w3+OBJECT_SOLID]
        ld   r1, [w2+OBJECT_SOLID]
        or   r0, r1
        push r0
        pushw w3
        movw w3, w2
        movw w2, #other_box
        call measure
        popw w3
        pop  r0
        test r0, r0
        jeq  @measured
        ldw  w0, [other_box + BOX_LEFT]
        subw w0, #1
        stw  [other_box + BOX_LEFT], w0
        ldw  w0, [other_box + BOX_RIGHT]
        addw w0, #1
        stw  [other_box + BOX_RIGHT], w0
        ldw  w0, [other_box + BOX_TOP]
        subw w0, #1
        stw  [other_box + BOX_TOP], w0
        ldw  w0, [other_box + BOX_BOTTOM]
        addw w0, #1
        stw  [other_box + BOX_BOTTOM], w0
@measured:
        popw w2
        jmp  boxes_meet
@no:    popw w2
        mov  r0, #0
        test r0, r0
        ret

measure_self:
        pushw w2
        movw w2, #box
        call measure
        popw w2
        ret

; Run the script of `touch_entry` for each object that w3 has begun to touch.
touch_objects:
        pushw w2
        call measure_self
        movw w2, #objects
@next:  ldw  w0, [objects_end]
        cmpw w2, w0
        jgeu @done
        ldw  w0, [touch_entry]
        ld   r0, [w0+TOUCH_ID]
        ld   r1, [w2+OBJECT_KIND_ID]
        cmp  r0, r1
        jne  @skip
        ld   r0, [w2+OBJECT_STATE]
        cmp  r0, #LIVE
        jne  @skip
        cmpw w2, w3
        jeq  @skip

        ld   r0, [w2+OBJECT_INDEX]
        call find_bit
        st   [touch_mask], r0
        ld   r2, [w3+OBJECT_INDEX]
        ext  w0, r1
        ext  w1, r2
        shlw w1, #3
        addw w1, w0
        addw w1, #touching
        stw  [touch_byte], w1
        call objects_touch
        ldw  w1, [touch_byte]
        ld   r1, [w1]
        jeq  @apart
        ld   r0, [touch_mask]
        test r1, r0
        jne  @skip                    ; it was touching already
        or   r1, r0
        st   [w1], r1
        stw  [other], w2
        ldw  w1, [touch_entry]
        addw w1, #TOUCH_SCRIPT
        call run_script
        ld   r0, [w3+OBJECT_STATE]
        cmp  r0, #LIVE
        jne  @done
        call measure_self             ; the script may have moved it
        jmp  @skip
@apart: ld   r0, [touch_mask]
        not  r0
        and  r1, r0
        st   [w1], r1
@skip:  addw w2, #OBJECT_SIZE
        jmp  @next
@done:  popw w2
        ret

; `touching` an object. In: r0 = kind, w3 = object. Out: A = 1 or 0. For scripts.
touching_object:
        push r0
        call measure_self
        movw w2, #objects
@next:  ldw  w0, [objects_end]
        cmpw w2, w0
        jgeu @no
        ld   r0, [w2+OBJECT_KIND_ID]
        pop  r1
        push r1
        cmp  r0, r1
        jne  @skip
        ld   r0, [w2+OBJECT_STATE]
        cmp  r0, #LIVE
        jne  @skip
        cmpw w2, w3
        jeq  @skip
        call objects_touch
        jne  @yes
@skip:  addw w2, #OBJECT_SIZE
        jmp  @next
@yes:   movw w1, #1
        jmp  @done
@no:    movw w1, #0
@done:  pop  r0
        mov  r0, #0
        ret

; Find the cells to look at for a tile. In: r0 = tile, w3 = object.
; A tile that is solid or a platform is touched from beside it, but not from corner to corner.
find_cells:
        push r0
        call measure_self
        ldw  w0, [box + BOX_LEFT]
        sarw w0, #3
        stw  [inner_left], w0
        ldw  w0, [box + BOX_RIGHT]
        sarw w0, #3
        stw  [inner_right], w0
        ldw  w0, [box + BOX_TOP]
        sarw w0, #3
        stw  [inner_top], w0
        ldw  w0, [box + BOX_BOTTOM]
        sarw w0, #3
        stw  [inner_bottom], w0
        pop  r0
        ext  w0, r0
        addw w0, #types_of_tiles
        ld   r0, [w0]
        test r0, r0
        mov  r0, #0
        jeq  @reach
        mov  r0, #1
@reach: mov  r1, #0
        ldw  w1, [box + BOX_LEFT]
        subw w1, w0
        sarw w1, #3
        stw  [outer_left], w1
        stw  [scan_column], w1
        ldw  w1, [box + BOX_TOP]
        subw w1, w0
        sarw w1, #3
        stw  [scan_row], w1
        ldw  w1, [box + BOX_RIGHT]
        addw w1, w0
        sarw w1, #3
        stw  [outer_right], w1
        ldw  w1, [box + BOX_BOTTOM]
        addw w1, w0
        sarw w1, #3
        stw  [outer_bottom], w1
        ret

; Look for a tile in the cells that `find_cells` chose. `scan_column` and `scan_row` say where it is.
; In: r0 = tile. Out: r0 = 1 if found, or 0, and its flags.
scan_cells:
        pushw w2
        mov  r4, r0
@cell:  ldw  w0, [scan_row]
        ldw  w1, [outer_bottom]
        cmpw w0, w1
        jgts @none
        ldw  w0, [scan_column]
        ldw  w1, [scan_row]
        call cell_at
        cmp  r0, r4
        jne  @next
        ; Leave out the corners.
        ldw  w0, [scan_column]
        ldw  w1, [inner_left]
        cmpw w0, w1
        jlts @beside
        ldw  w1, [inner_right]
        cmpw w0, w1
        jles @found
@beside:
        ldw  w0, [scan_row]
        ldw  w1, [inner_top]
        cmpw w0, w1
        jlts @next
        ldw  w1, [inner_bottom]
        cmpw w0, w1
        jgts @next
@found: mov  r0, #1
        jmp  @done
@next:  call next_cell
        jmp  @cell
@none:  mov  r0, #0
@done:  popw w2
        test r0, r0
        ret

next_cell:
        ldw  w0, [scan_column]
        ldw  w1, [outer_right]
        cmpw w0, w1
        jges @row
        addw w0, #1
        stw  [scan_column], w0
        ret
@row:   ldw  w0, [outer_left]
        stw  [scan_column], w0
        ldw  w0, [scan_row]
        addw w0, #1
        stw  [scan_row], w0
        ret

; Run the script of `touch_entry` if w3 has begun to touch its tile. If the script changes that
; tile, as picking up a coin does, the next one counts as another touch.
touch_tiles:
        pushw w2
        ldw  w2, [touch_entry]
@scan:  ld   r0, [w2+TOUCH_ID]
        call find_cells
        ld   r0, [w2+TOUCH_ID]
        call scan_cells
        jeq  @apart
        ld   r0, [w2+TOUCH_BIT]
        ld   r1, [w3+OBJECT_TILES]
        test r1, r0
        jne  @done                    ; it was touching already
        ldw  w0, [scan_column]
        shlw w0, #3
        stw  [touched_x], w0
        ldw  w0, [scan_row]
        shlw w0, #3
        stw  [touched_y], w0
        movw w1, w2
        addw w1, #TOUCH_SCRIPT
        call run_script
        ld   r0, [w3+OBJECT_STATE]
        cmp  r0, #LIVE
        jne  @done
        ldw  w0, [touched_x]
        sarw w0, #3
        ldw  w1, [touched_y]
        sarw w1, #3
        call cell_at
        ld   r1, [w2+TOUCH_ID]
        cmp  r0, r1
        jne  @scan                    ; from the start, as the script may have moved w3
        ld   r0, [w2+TOUCH_BIT]
        ld   r1, [w3+OBJECT_TILES]
        or   r1, r0
        st   [w3+OBJECT_TILES], r1
        jmp  @done
@apart: ld   r0, [w2+TOUCH_BIT]
        not  r0
        ld   r1, [w3+OBJECT_TILES]
        and  r1, r0
        st   [w3+OBJECT_TILES], r1
@done:  popw w2
        ret

; `touching` a tile. In: r0 = tile, w3 = object. Out: A = 1 or 0. For scripts.
touching_tile:
        push r0
        call find_cells
        pop  r0
        call scan_cells
        ext  w1, r0
        mov  r0, #0
        ret

; `tile_at`. In: A = x, B = y, in pixels. Out: A = tile. For scripts.
get_tile:
        movw w0, w1
        movw w1, w2
        sarw w0, #3
        sarw w1, #3
        call cell_at
        ext  w1, r0
        mov  r0, #0
        ret

; `set_tile`. Places outside the room are left alone. In: `spot_x`, `spot_y`, r0 = tile. For scripts.
set_tile_at:
        push r0
        ldw  w0, [spot_x]
        sarw w0, #3
        ldw  w1, [level_columns]
        cmpw w0, w1
        jgeu @done
        ldw  w1, [spot_y]
        sarw w1, #3
        ldw  w2, [level_rows]
        cmpw w1, w2
        jgeu @done
        shlw w1, #6
        addw w1, w0
        addw w1, #level_tiles
        pop  r0
        st   [w1], r0
        push r0
        movw w0, #$FFFF               ; matches no camera, so the room is drawn again
        stw  [drawn_column], w0
@done:  pop  r0
        ret
