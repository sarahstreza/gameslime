; Behaviors, and moving without going through solid things.

EMPTY    = 0                          ; what a tile does
SOLID    = 1
PLATFORM = 2                          ; stops only what falls on it from above

BOX_LEFT   = 0                        ; words, in pixels. The right and bottom edges are inside
BOX_RIGHT  = 2
BOX_TOP    = 4
BOX_BOTTOM = 6
BOX_SIZE   = 8

        .var box, BOX_SIZE            ; the object being moved or touched
        .var old_box, BOX_SIZE        ; the same before it moved
        .var other_box, BOX_SIZE
        .var platforms_stop, 1        ; 1 while something falls
        .var walled_in, 1             ; 1 while a walker moves
        .var old_x, 2                 ; where a solid object was
        .var old_y, 2

; Where an object's box is. In: w3 = object, w2 = where to put it.
measure:
        ldw  w1, [w3+OBJECT_KIND]
        ld   r2, [w1+KIND_BOX_X]
        mov  r3, #0
        ldw  w0, [w3+OBJECT_X + 1]
        addw w0, w1
        stw  [w2+BOX_LEFT], w0
        ldw  w1, [w3+OBJECT_KIND]
        ld   r2, [w1+KIND_BOX_W]
        mov  r3, #0
        addw w0, w1
        subw w0, #1
        stw  [w2+BOX_RIGHT], w0
        ldw  w1, [w3+OBJECT_KIND]
        ld   r2, [w1+KIND_BOX_Y]
        mov  r3, #0
        ldw  w0, [w3+OBJECT_Y + 1]
        addw w0, w1
        stw  [w2+BOX_TOP], w0
        ldw  w1, [w3+OBJECT_KIND]
        ld   r2, [w1+KIND_BOX_H]
        mov  r3, #0
        addw w0, w1
        subw w0, #1
        stw  [w2+BOX_BOTTOM], w0
        ret

; Out: r0 = 1 if `box` and `other_box` overlap, or 0, and the flags of testing it.
boxes_meet:
        ldw  w0, [box + BOX_LEFT]
        ldw  w1, [other_box + BOX_RIGHT]
        cmpw w0, w1
        jgts @no
        ldw  w0, [box + BOX_RIGHT]
        ldw  w1, [other_box + BOX_LEFT]
        cmpw w0, w1
        jlts @no
        ldw  w0, [box + BOX_TOP]
        ldw  w1, [other_box + BOX_BOTTOM]
        cmpw w0, w1
        jgts @no
        ldw  w0, [box + BOX_BOTTOM]
        ldw  w1, [other_box + BOX_TOP]
        cmpw w0, w1
        jlts @no
        mov  r0, #1
        test r0, r0
        ret
@no:    mov  r0, #0
        test r0, r0
        ret

; The tile in a cell of the room. In: w0 = column, w1 = row. Out: r0 = tile, 0 outside the room.
cell_at:
        pushw w2
        ldw  w2, [level_columns]
        cmpw w0, w2
        jgeu @outside                 ; numbers below 0 are large when unsigned
        ldw  w2, [level_rows]
        cmpw w1, w2
        jgeu @outside
        shlw w1, #6
        addw w1, w0
        addw w1, #level_tiles
        ld   r0, [w1]
        popw w2
        ret
@outside:
        mov  r0, #0
        popw w2
        ret

; What a cell does to things that move. The sides of the room are walls. For a walker, which has
; no gravity, so are its top and bottom. In: w0 = column, w1 = row. Out: r0 = EMPTY, SOLID or PLATFORM.
wall_at:
        pushw w2
        ldw  w2, [level_columns]
        cmpw w0, w2
        popw w2
        jgeu @side
        push r0
        ld   r0, [walled_in]
        test r0, r0
        pop  r0
        jeq  @open
        pushw w2
        ldw  w2, [level_rows]
        cmpw w1, w2
        popw w2
        jgeu @side
@open:  call cell_at
        ext  w0, r0
        addw w0, #types_of_tiles
        ld   r0, [w0]
        ret
@side:  mov  r0, #SOLID
        ret

; Whether a wall in this column stops the box. In: w0 = column. Out: r0 = 1 or 0, and its flags.
column_stops:
        pushw w2
        pushw w3
        movw w2, w0
        ldw  w3, [box + BOX_TOP]
        sarw w3, #3
@row:   movw w0, w2
        movw w1, w3
        call wall_at
        cmp  r0, #SOLID
        jeq  @stops
        addw w3, #1
        ldw  w0, [box + BOX_BOTTOM]
        sarw w0, #3
        cmpw w3, w0
        jles @row
        mov  r0, #0
        jmp  @done
@stops: mov  r0, #1
@done:  popw w3
        popw w2
        test r0, r0
        ret

; The same for a row. Platforms count if `platforms_stop` is 1.
row_stops:
        pushw w2
        pushw w3
        movw w3, w0
        ldw  w2, [box + BOX_LEFT]
        sarw w2, #3
@column:
        movw w0, w2
        movw w1, w3
        call wall_at
        cmp  r0, #SOLID
        jeq  @stops
        cmp  r0, #PLATFORM
        jne  @next
        ld   r0, [platforms_stop]
        test r0, r0
        jne  @stops
@next:  addw w2, #1
        ldw  w0, [box + BOX_RIGHT]
        sarw w0, #3
        cmpw w2, w0
        jles @column
        mov  r0, #0
        jmp  @done
@stops: mov  r0, #1
@done:  popw w3
        popw w2
        test r0, r0
        ret

; Turn A into -A.
negate:
        not  r0
        not  r2
        not  r3
        add  r0, #1
        adc  r2, #0
        adc  r3, #0
        ret

; ---- Behaviors ----
; Each sets the object's speed for this frame. In: w3 = object, w2 = its kind.

behave:
        ld   r0, [w2+KIND_MOVE]
        cmp  r0, #MOVE_PLATFORMER
        jeq  platformer
        cmp  r0, #MOVE_PATROL
        jeq  patrol
        cmp  r0, #MOVE_WALKER
        jeq  walker
        cmp  r0, #MOVE_FALLS
        jeq  fall
        ret

platformer:
        call walk
        ld   r0, [pad_pressed]
        test r0, #PAD_A
        jeq  fall
        ld   r0, [w3+OBJECT_ON_GROUND]
        test r0, r0
        jeq  fall
        ld   r0, [w2+KIND_JUMP]
        ldw  w1, [w2+KIND_JUMP + 1]
        call negate
        st   [w3+OBJECT_SPEED_Y], r0
        stw  [w3+OBJECT_SPEED_Y + 1], w1
        jmp  fall

walker:
        call walk
        mov  r0, #PAD_UP
        mov  r1, #PAD_DOWN
        call steer
        st   [w3+OBJECT_SPEED_Y], r0
        stw  [w3+OBJECT_SPEED_Y + 1], w1
        ret

patrol:
        ld   r0, [w3+OBJECT_HIT_WALL]
        test r0, r0
        jne  @turn
        ld   r0, [w2+KIND_TURNS]
        test r0, r0
        jeq  @go
        ld   r0, [w3+OBJECT_ON_GROUND]
        test r0, r0
        jeq  @go
        call at_drop
        jeq  @go
@turn:  ld   r0, [w3+OBJECT_FLIP]
        test r0, r0
        mov  r0, #0
        jne  @turned
        mov  r0, #1
@turned:
        st   [w3+OBJECT_FLIP], r0
@go:    ld   r0, [w2+KIND_SPEED]
        ldw  w1, [w2+KIND_SPEED + 1]
        push r0
        ld   r0, [w3+OBJECT_FLIP]
        test r0, r0
        pop  r0
        jeq  @right
        call negate
@right: st   [w3+OBJECT_SPEED_X], r0
        stw  [w3+OBJECT_SPEED_X + 1], w1
        ; It also falls.

; Add gravity to the speed.
fall:
        ld   r0, [w3+OBJECT_SPEED_Y]
        ldw  w1, [w3+OBJECT_SPEED_Y + 1]
        pushw w2
        ld   r1, [w2+KIND_GRAVITY]
        ldw  w2, [w2+KIND_GRAVITY + 1]
        add  r0, r1
        adc  r2, r4
        adc  r3, r5
        popw w2
        cmpw w1, #FASTEST_FALL
        jlts @store
        movw w1, #FASTEST_FALL
        mov  r0, #0
@store: st   [w3+OBJECT_SPEED_Y], r0
        stw  [w3+OBJECT_SPEED_Y + 1], w1
        ret

; Left and Right set the sideways speed, and which way the object faces.
walk:
        mov  r0, #PAD_LEFT
        mov  r1, #PAD_RIGHT
        call steer
        st   [w3+OBJECT_SPEED_X], r0
        stw  [w3+OBJECT_SPEED_X + 1], w1
        test r3, r3
        jlts @left
        or   r0, r2
        or   r0, r3
        jeq  @done                    ; it stands still, facing as before
        mov  r0, #0
        st   [w3+OBJECT_FLIP], r0
@done:  ret
@left:  mov  r0, #1
        st   [w3+OBJECT_FLIP], r0
        ret

; The speed that two buttons ask for.
; In: r0 = button for less, r1 = button for more, w2 = kind. Out: A = speed.
steer:
        ld   r2, [pad_held]
        test r2, r1
        jne  @more
        test r2, r0
        jne  @less
        mov  r0, #0
        movw w1, #0
        ret
@more:  ld   r0, [w2+KIND_SPEED]
        ldw  w1, [w2+KIND_SPEED + 1]
        ret
@less:  ld   r0, [w2+KIND_SPEED]
        ldw  w1, [w2+KIND_SPEED + 1]
        jmp  negate

; Whether there is no ground under the front of an object, though there is under its back. With none
; under either, it stands on another object. In: w3 = object. Out: r0 = 1 or 0, and its flags.
at_drop:
        pushw w2
        movw w2, #box
        call measure
        ld   r0, [w3+OBJECT_FLIP]
        test r0, r0
        ldw  w0, [box + BOX_RIGHT]
        ldw  w1, [box + BOX_LEFT]
        jeq  @right
        subw w1, #1                   ; the next pixel it would cover
        pushw w0
        movw w0, w1
        jmp  @front
@right: pushw w1
        addw w0, #1
@front: call @under
        popw w0
        jne  @no
        call @under
        jeq  @no
        mov  r0, #1
        jmp  @done
@no:    mov  r0, #0
@done:  popw w2
        test r0, r0
        ret

; In: w0 = x in pixels. Out: r0 = the wall just below the box there, and its flags.
@under: sarw w0, #3
        ldw  w1, [box + BOX_BOTTOM]
        addw w1, #1
        sarw w1, #3
        call wall_at
        test r0, r0
        ret

; ---- Moving ----

; Move an object by its speed. In: w3 = object, w2 = its kind.
move_object:
        mov  r0, #0
        st   [w3+OBJECT_HIT_WALL], r0
        st   [w3+OBJECT_HIT_CEILING], r0
        st   [w3+OBJECT_ON_GROUND], r0
        ld   r0, [w3+OBJECT_SOLID]
        test r0, r0
        jne  move_solid

move_by_speed:
        ld   r0, [w2+KIND_MOVE]
        test r0, r0
        jne  @stopped_by_walls
        call advance
        addw w3, #OBJECT_Y - OBJECT_X
        call advance
        subw w3, #OBJECT_Y - OBJECT_X
        ret
@stopped_by_walls:
        cmp  r0, #MOVE_WALKER
        mov  r0, #0
        jne  @set
        mov  r0, #1
@set:
        st   [walled_in], r0
        call move_across
        jmp  move_down

; Add the sideways speed to the sideways position. With 3 added to w3, it does the same for the
; other direction. In: w3 = object.
advance:
        pushw w2
        ld   r0, [w3+OBJECT_X]
        ldw  w1, [w3+OBJECT_X + 1]
        ld   r1, [w3+OBJECT_SPEED_X]
        ldw  w2, [w3+OBJECT_SPEED_X + 1]
        add  r0, r1
        adc  r2, r4
        adc  r3, r5
        st   [w3+OBJECT_X], r0
        stw  [w3+OBJECT_X + 1], w1
        popw w2
        ret

; Keep a speed within 8 pixels a frame, so that nothing is jumped over.
; In: w0 = address of the speed. Out: r3 = its top byte.
limit_speed:
        ldw  w1, [w0+1]
        cmpw w1, #8
        jlts @not_fast
        movw w1, #8
        jmp  @limit
@not_fast:
        cmpw w1, #-8
        jges @done
        movw w1, #-8
@limit: stw  [w0+1], w1
        mov  r2, #0
        st   [w0], r2
@done:  ret

; Put `box` in `old_box`.
keep_box:
        ldw  w0, [box + BOX_LEFT]
        stw  [old_box + BOX_LEFT], w0
        ldw  w0, [box + BOX_RIGHT]
        stw  [old_box + BOX_RIGHT], w0
        ldw  w0, [box + BOX_TOP]
        stw  [old_box + BOX_TOP], w0
        ldw  w0, [box + BOX_BOTTOM]
        stw  [old_box + BOX_BOTTOM], w0
        ret

; Move sideways until something is in the way. In: w3 = object, w2 = its kind.
move_across:
        ld   r0, [w3+OBJECT_SPEED_X]
        ldw  w1, [w3+OBJECT_SPEED_X + 1]
        or   r0, r2
        or   r0, r3
        jeq  @done
        pushw w2
        movw w2, #box
        call measure
        call keep_box
        movw w0, w3
        addw w0, #OBJECT_SPEED_X
        call limit_speed
        call advance
        call measure
        ld   r0, [w3+OBJECT_SPEED_X + 2]
        test r0, r0
        jlts @left

        ld   r0, [w3+OBJECT_X]
        test r0, r0
        ldw  w0, [box + BOX_RIGHT]
        jeq  @whole
        addw w0, #1                   ; it covers part of the next pixel
        stw  [box + BOX_RIGHT], w0
@whole: sarw w0, #3
        movw w2, w0
        call column_stops
        jeq  @objects
        movw w0, w2
        shlw w0, #3
        call against_right
        jmp  @objects

@left:  ldw  w0, [box + BOX_LEFT]
        sarw w0, #3
        movw w2, w0
        call column_stops
        jeq  @objects
        movw w0, w2
        shlw w0, #3
        addw w0, #7
        call against_left

@objects:
        ld   r0, [solids]
        test r0, r0
        jeq  @moved
        movw w2, #objects
@next:  ldw  w0, [objects_end]
        cmpw w2, w0
        jgeu @moved
        call solid_in_way
        jeq  @skip
        ldw  w0, [other_box + BOX_LEFT]
        ldw  w1, [old_box + BOX_RIGHT]
        cmpw w0, w1
        jgts @on_right
        ldw  w0, [other_box + BOX_RIGHT]
        ldw  w1, [old_box + BOX_LEFT]
        cmpw w0, w1
        jges @skip                    ; they overlapped already
        call against_left
        jmp  @skip
@on_right:
        call against_right
@skip:  addw w2, #OBJECT_SIZE
        jmp  @next
@moved: popw w2
@done:  ret

; Put the right of an object's box just left of x. In: w0 = x, w3 = object.
against_right:
        ldw  w1, [w3+OBJECT_KIND]
        ld   r2, [w1+KIND_BOX_X]
        mov  r3, #0
        subw w0, w1
        ldw  w1, [w3+OBJECT_KIND]
        ld   r2, [w1+KIND_BOX_W]
        jmp  against_wall

; Put the left of an object's box just right of x.
against_left:
        addw w0, #1
        ldw  w1, [w3+OBJECT_KIND]
        ld   r2, [w1+KIND_BOX_X]

; Put an object at w0 - r2, and stop it there.
against_wall:
        mov  r3, #0
        subw w0, w1
        stw  [w3+OBJECT_X + 1], w0
        mov  r0, #0
        st   [w3+OBJECT_X], r0
        st   [w3+OBJECT_SPEED_X], r0
        mov  r1, #0
        stw  [w3+OBJECT_SPEED_X + 1], w0
        mov  r0, #1
        st   [w3+OBJECT_HIT_WALL], r0
        pushw w2
        movw w2, #box
        call measure
        popw w2
        ret

; Whether w2 is a live, solid object, other than w3, that overlaps `box`.
; Out: r0 = 1 or 0, and its flags, and `other_box`.
solid_in_way:
        ld   r0, [w2+OBJECT_SOLID]
        test r0, r0
        jeq  @no
        ld   r0, [w2+OBJECT_STATE]
        cmp  r0, #LIVE
        jne  @no
        cmpw w2, w3
        jeq  @no
        pushw w2
        pushw w3
        movw w3, w2
        movw w2, #other_box
        call measure
        popw w3
        popw w2
        jmp  boxes_meet
@no:    mov  r0, #0
        test r0, r0
        ret

; Move up or down until something is in the way. In: w3 = object, w2 = its kind.
move_down:
        ld   r0, [w3+OBJECT_SPEED_Y]
        ldw  w1, [w3+OBJECT_SPEED_Y + 1]
        or   r0, r2
        or   r0, r3
        jeq  @done
        pushw w2
        movw w2, #box
        call measure
        ld   r0, [w3+OBJECT_Y]
        test r0, r0
        jeq  @at_pixel
        ldw  w0, [box + BOX_BOTTOM]
        addw w0, #1
        stw  [box + BOX_BOTTOM], w0
@at_pixel:
        call keep_box
        movw w0, w3
        addw w0, #OBJECT_SPEED_Y
        call limit_speed
        addw w3, #OBJECT_Y - OBJECT_X
        call advance
        subw w3, #OBJECT_Y - OBJECT_X
        call measure
        ld   r0, [w3+OBJECT_SPEED_Y + 2]
        test r0, r0
        jlts @up

        ld   r0, [w3+OBJECT_Y]
        test r0, r0
        ldw  w0, [box + BOX_BOTTOM]
        jeq  @whole
        addw w0, #1                   ; it covers part of the next pixel
        stw  [box + BOX_BOTTOM], w0
@whole: sarw w0, #3
        movw w2, w0
        ; A platform stops only what was all above it.
        ldw  w1, [old_box + BOX_BOTTOM]
        sarw w1, #3
        cmpw w0, w1
        mov  r0, #0
        jeq  @same_row
        mov  r0, #1
@same_row:
        st   [platforms_stop], r0
        movw w0, w2
        call row_stops
        jeq  @objects
        movw w0, w2
        shlw w0, #3
        call against_bottom
        jmp  @objects

@up:    mov  r0, #0
        st   [platforms_stop], r0
        ldw  w0, [box + BOX_TOP]
        sarw w0, #3
        movw w2, w0
        call row_stops
        jeq  @objects
        movw w0, w2
        shlw w0, #3
        addw w0, #7
        call against_top

@objects:
        ld   r0, [solids]
        test r0, r0
        jeq  @moved
        movw w2, #objects
@next:  ldw  w0, [objects_end]
        cmpw w2, w0
        jgeu @moved
        call solid_in_way
        jeq  @skip
        ldw  w0, [other_box + BOX_TOP]
        ldw  w1, [old_box + BOX_BOTTOM]
        cmpw w0, w1
        jgts @below
        ldw  w0, [other_box + BOX_BOTTOM]
        ldw  w1, [old_box + BOX_TOP]
        cmpw w0, w1
        jges @skip                    ; they overlapped already
        call against_top
        jmp  @skip
@below: call against_bottom
@skip:  addw w2, #OBJECT_SIZE
        jmp  @next
@moved: popw w2
@done:  ret

; Put the bottom of an object's box just above y. In: w0 = y, w3 = object.
against_bottom:
        mov  r2, #1
        st   [w3+OBJECT_ON_GROUND], r2
        ldw  w1, [w3+OBJECT_KIND]
        ld   r2, [w1+KIND_BOX_Y]
        mov  r3, #0
        subw w0, w1
        ldw  w1, [w3+OBJECT_KIND]
        ld   r2, [w1+KIND_BOX_H]
        jmp  against_floor

; Put the top of an object's box just below y.
against_top:
        mov  r2, #1
        st   [w3+OBJECT_HIT_CEILING], r2
        addw w0, #1
        ldw  w1, [w3+OBJECT_KIND]
        ld   r2, [w1+KIND_BOX_Y]

; Put an object at w0 - r2, and stop it there.
against_floor:
        mov  r3, #0
        subw w0, w1
        stw  [w3+OBJECT_Y + 1], w0
        mov  r0, #0
        st   [w3+OBJECT_Y], r0
        st   [w3+OBJECT_SPEED_Y], r0
        mov  r1, #0
        stw  [w3+OBJECT_SPEED_Y + 1], w0
        pushw w2
        movw w2, #box
        call measure
        popw w2
        ret

; Move a solid object, and everything that stands on it. In: w3 = object, w2 = its kind.
move_solid:
        ldw  w0, [w3+OBJECT_X + 1]
        stw  [old_x], w0
        ldw  w0, [w3+OBJECT_Y + 1]
        stw  [old_y], w0
        call move_by_speed
        ldw  w0, [w3+OBJECT_X + 1]
        ldw  w1, [old_x]
        subw w0, w1
        ldw  w1, [w3+OBJECT_Y + 1]
        pushw w2
        ldw  w2, [old_y]
        subw w1, w2
        stw  [old_x], w0              ; from here on, how far it moved
        stw  [old_y], w1
        or   r0, r1
        or   r0, r2
        or   r0, r3
        jeq  @done

        pushw w3
        movw w2, #other_box
        call measure
        ; Riders are where it was, so put its box back there.
        ldw  w0, [other_box + BOX_LEFT]
        ldw  w1, [old_x]
        subw w0, w1
        stw  [other_box + BOX_LEFT], w0
        ldw  w0, [other_box + BOX_RIGHT]
        subw w0, w1
        stw  [other_box + BOX_RIGHT], w0
        ldw  w0, [other_box + BOX_TOP]
        ldw  w1, [old_y]
        subw w0, w1
        stw  [other_box + BOX_TOP], w0

        movw w3, #objects
        movw w2, #box
@next:  ldw  w0, [objects_end]
        cmpw w3, w0
        jgeu @carried
        ld   r0, [w3+OBJECT_STATE]
        cmp  r0, #LIVE
        jne  @skip
        ldw  w0, [w3+OBJECT_KIND]
        ld   r0, [w0+KIND_MOVE]
        test r0, r0
        jeq  @skip
        ld   r0, [w3+OBJECT_SPEED_Y + 2]
        test r0, r0
        jlts @skip                    ; it is jumping off
        call measure
        ldw  w0, [box + BOX_BOTTOM]
        addw w0, #1
        ldw  w1, [other_box + BOX_TOP]
        cmpw w0, w1
        jne  @skip
        ldw  w0, [box + BOX_LEFT]
        ldw  w1, [other_box + BOX_RIGHT]
        cmpw w0, w1
        jgts @skip
        ldw  w0, [box + BOX_RIGHT]
        ldw  w1, [other_box + BOX_LEFT]
        cmpw w0, w1
        jlts @skip
        ldw  w0, [w3+OBJECT_X + 1]
        ldw  w1, [old_x]
        addw w0, w1
        stw  [w3+OBJECT_X + 1], w0
        ldw  w0, [w3+OBJECT_Y + 1]
        ldw  w1, [old_y]
        addw w0, w1
        stw  [w3+OBJECT_Y + 1], w0
@skip:  addw w3, #OBJECT_SIZE
        jmp  @next
@carried:
        popw w3
@done:  popw w2
        ret
