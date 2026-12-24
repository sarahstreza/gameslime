; The map of the galaxy, for setting a course to another system.

MAP_TOP       = 2                     ; pixels above the map
MAP_BLIPS     = 0                     ; the first sprite it uses
COLOR_LINK    = 5
COLOR_ROUTE   = 3

        .var map_at, 1                ; the system the cursor is on
        .var line_x, 2                ; draw_line's own, in 1/256 pixels
        .var line_y, 2
        .var line_dx, 2
        .var line_dy, 2
        .var line_left, 1
        .var line_color, 1

.far enter_map:
        call clear_sprites
        ld   r0, [course]
        ld   r1, [course_to]
        cmp  r0, #COURSE_SYSTEM
        jeq  @start
        ld   r1, [pilot + PILOT_SYSTEM]
@start: st   [map_at], r1
        call draw_map
        retf

.far run_map:
        pushw w2
        ld   r0, [menu]
        test r0, #MENU_BACK | MENU_CLOSE
        jne  @close
        test r0, #MENU_OK
        jne  @choose
        and  r0, #MENU_UP | MENU_DOWN | MENU_LEFT | MENU_RIGHT
        jeq  @done
        call move_cursor
        mov  r0, #SOUND_PICK
        call play_sound
        call draw_map
        jmp  @done
@choose:
        ld   r0, [map_at]
        ld   r1, [pilot + PILOT_SYSTEM]
        cmp  r0, r1
        jeq  @clear
        st   [course_to], r0
        mov  r0, #COURSE_SYSTEM
        st   [course], r0
        callf plan_route
        jmp  @chosen
@clear: mov  r0, #COURSE_NONE
        st   [course], r0
@chosen:
        mov  r0, #SOUND_OK
        call play_sound
        jmp  @fly
@close: mov  r0, #SOUND_PICK
        call play_sound
@fly:   mov  r0, #MODE_FLY
        call set_mode
@done:  call mark_map
        popw w2
        retf

; Move the cursor to the nearest system roughly in the direction pressed.
; In: r0 = one or more of the bits of `menu` for directions.
        .var map_best, 2
        .var map_found, 1
        .var map_heading, 1
move_cursor:
        pushw w2
        pushw w3
        mov  r1, #0
        test r0, #MENU_UP
        jne  @go
        mov  r1, #64
        test r0, #MENU_RIGHT
        jne  @go
        mov  r1, #128
        test r0, #MENU_DOWN
        jne  @go
        mov  r1, #192
@go:    st   [map_heading], r1
        movw w0, #$FFFF
        stw  [map_best], w0
        ld   r0, [map_at]
        st   [map_found], r0
        call system_row
        movw w2, w0
        mov  r6, #0
@next:  ld   r0, [map_at]
        cmp  r0, r6
        jeq  @skip
        mov  r0, r6
        call map_offset
        pushw w0
        pushw w1
        call heading_to
        ld   r1, [map_heading]
        sub  r0, r1
        test r0, r0
        jges @side
        neg  r0
@side:  mov  r7, r0                   ; how far off the direction it is
        popw w1
        popw w0
        cmp  r7, #44
        jgeu @skip
        call distance
        mov  r2, r7                   ; prefer systems straight ahead
        add  r2, #32
        mul  w0, r0, r2
        ldw  w1, [map_best]
        cmpw w0, w1
        jgeu @skip
        stw  [map_best], w0
        st   [map_found], r6
@skip:  add  r6, #1
        cmp  r6, #SYSTEMS
        jne  @next
        ld   r0, [map_found]
        st   [map_at], r0
        popw w3
        popw w2
        ret

; In: w2 = a system's row, r0 = another system. Out: w0 and w1 = the way to that one on the map.
map_offset:
        call system_row
        ld   r2, [w0+SYSTEM_X]
        ld   r3, [w0+SYSTEM_Y]
        ld   r0, [w2+SYSTEM_X]
        ld   r1, [w2+SYSTEM_Y]
        sub  r2, r0
        sub  r3, r1
        push r3
        exts w0, r2
        pop  r2
        exts w1, r2
        ret

; Draw the whole map.
draw_map:
        pushw w2
        pushw w3
        call clear_text
        movw w2, #galaxy              ; links first, each once
        mov  r6, #0
@from:  mov  r7, #0
@link:  ext  w0, r7
        addw w0, w2
        ld   r0, [w0+SYSTEM_LINKS]
        cmp  r0, #NO_LINK
        jeq  @last
        cmp  r0, r6
        jltu @twice
        mov  r1, #COLOR_LINK
        call draw_link
@twice: add  r7, #1
        cmp  r7, #LINKS
        jne  @link
@last:  addw w2, #SYSTEM_SIZE
        add  r6, #1
        cmp  r6, #SYSTEMS
        jne  @from
        call draw_route

        movw w2, #galaxy              ; then a square for each system
        mov  r6, #0
@node:  call draw_node
        addw w2, #SYSTEM_SIZE
        add  r6, #1
        cmp  r6, #SYSTEMS
        jne  @node
        call mark_jobs

        box  0, 97, 128, 1, COLOR_GAUGE ; and what is known about the one at the cursor
        at   2, 100, INK_WHITE
        ld   r0, [map_at]
        callf print_system_name
        ld   r0, [map_at]
        call system_row
        ld   r0, [w0+SYSTEM_SIDE]
        push r0
        at   2, 109, INK_GRAY
        pop  r0
        call side_name
        call print
        at   72, 100, INK_GRAY
        ld   r0, [map_at]
        ld   r1, [pilot + PILOT_SYSTEM]
        cmp  r0, r1
        jne  @away
        movw w0, #@here
        call print
        jmp  @fuel
@away:  call jumps_to_cursor
        call print_jumps
@fuel:  movw w0, #TEXT + 109 * TEXT_WIDTH + 72
        stw  [cursor], w0
        ld   r0, [pilot + PILOT_FUEL]
        shr  r0, #5
        ext  w0, r0
        call print_number
        movw w0, #@tank
        call print
        at   2, 119, INK_LIME
        ld   r0, [map_at]
        callf job_in_system
        jeq  @no_job
        push r0
        movw w0, #@job
        call print
        pop  r0
        callf print_place_name
        jmp  @done
@no_job:
        mov  r0, #INK_GRAY
        st   [ink], r0
        movw w0, #@help
        call print
@done:
        popw w3
        popw w2
        ret
@here:  .byte "You are here", 0
@tank:  .byte " in the tank", 0
@job:   .byte "A job leads to ", 0
@help:  .byte KEY_OK, " Set course   ", KEY_BACK, " Close", 0

; Put a "!" at every system where a job leads.
mark_jobs:
        mov  r6, #0
        mov  r0, #INK_LIME
        st   [ink], r0
@next:  mov  r0, r6
        callf job_in_system
        jeq  @other
        mov  r0, r6
        call system_row
        movw w2, w0
        ld   r0, [w2+SYSTEM_X]
        add  r0, #4
        ld   r2, [w2+SYSTEM_Y]
        sub  r2, #2
        call set_cursor
        mov  r0, #'!'
        call print_char
@other: add  r6, #1
        cmp  r6, #SYSTEMS
        jne  @next
        ret

; Out: r0 = jumps from the player to the system at the cursor.
jumps_to_cursor:
        ld   r0, [course_to]          ; plan a course there, then put the real one back
        push r0
        ld   r0, [course_next]
        push r0
        ld   r0, [course_jumps]
        push r0
        ld   r0, [map_at]
        st   [course_to], r0
        callf plan_route
        ld   r2, [course_jumps]
        pop  r0
        st   [course_jumps], r0
        pop  r0
        st   [course_next], r0
        pop  r0
        st   [course_to], r0
        mov  r0, r2
        ret

; Draw the way to the system at the cursor over the links. plan_route finds one step from the
; pilot's system, so this moves the pilot along, step by step, and then puts everything back.
draw_route:
        pushw w2
        pushw w3
        ld   r0, [map_at]
        ld   r1, [pilot + PILOT_SYSTEM]
        cmp  r0, r1
        jeq  @done
        ld   r0, [course_to]
        push r0
        ld   r0, [course_next]
        push r0
        ld   r0, [course_jumps]
        push r0
        ld   r0, [pilot + PILOT_SYSTEM]
        push r0
        ld   r0, [map_at]
        st   [course_to], r0
@step:  callf plan_route
        ld   r0, [pilot + PILOT_SYSTEM]
        call system_row
        movw w2, w0
        ld   r0, [course_next]
        st   [pilot + PILOT_SYSTEM], r0
        mov  r1, #COLOR_ROUTE
        call draw_link
        ld   r0, [pilot + PILOT_SYSTEM]
        ld   r1, [map_at]
        cmp  r0, r1
        jne  @step
        pop  r0
        st   [pilot + PILOT_SYSTEM], r0
        pop  r0
        st   [course_jumps], r0
        pop  r0
        st   [course_next], r0
        pop  r0
        st   [course_to], r0
@done:  popw w3
        popw w2
        ret

; A square in the color of whoever rules, hollow until the player has been there.
; In: w2 = system's row, r6 = system.
draw_node:
        movw w0, #3
        stw  [box_record + COPY_COUNT], w0
        stw  [box_record + COPY_ROWS], w0
        ld   r0, [w2+SYSTEM_SIDE]
        shl  r0, #3
        add  r0, #LIVERY_COLORS + 6   ; the side's slime
        st   [box_record + COPY_ID], r0
        ld   r0, [w2+SYSTEM_X]
        ld   r1, [w2+SYSTEM_Y]
        call map_address
        pushw w0
        subw w0, #TEXT_WIDTH + 1
        stw  [box_record + COPY_TO], w0
        movw w0, #box_record
        stw  [COPY], w0
        popw w0
        stw  [box_record + COPY_TO], w0
        movw w1, #1
        shlw w1, r6
        ldw  w0, [pilot + PILOT_SEEN]
        and  r0, r2
        and  r1, r3
        or   r0, r1
        jne  @done
        movw w0, #1
        stw  [box_record + COPY_COUNT], w0
        stw  [box_record + COPY_ROWS], w0
        mov  r0, #COLOR_PANEL
        st   [box_record + COPY_ID], r0
        movw w0, #box_record
        stw  [COPY], w0
@done:  ret

; In: r0 = x, r1 = y on the map. Out: w0 = that pixel's address in video RAM.
map_address:
        add  r1, #MAP_TOP
        mov  r2, r0
        mov  r0, #0
        shrw w0, #1                   ; y x 128
        ext  w1, r2
        addw w0, w1
        addw w0, #TEXT
        ret

; Draw a line between two systems. In: w2 = one's row, r0 = the other, r1 = color.
draw_link:
        pushw w3
        st   [line_color], r1
        call map_offset
        movw w3, w1
        pushw w0                      ; the longer side is the number of pixels
        test r1, r1
        jges @x
        negate r0, r1, w0
@x:     mov  r2, r0
        movw w0, w3
        test r1, r1
        jges @y
        negate r0, r1, w0
@y:     cmp  r0, r2
        jgeu @longer
        mov  r0, r2
@longer:
        st   [line_left], r0
        popw w0
        mov  r1, r0                   ; x 256
        mov  r0, #0
        ld   r2, [line_left]
        divs w0, w0, r2
        stw  [line_dx], w0
        mov  r1, r6
        mov  r0, #0
        ld   r2, [line_left]
        divs w0, w0, r2
        stw  [line_dy], w0
        mov  r0, #128                 ; start in the middle of a pixel
        ld   r1, [w2+SYSTEM_X]
        stw  [line_x], w0
        ld   r1, [w2+SYSTEM_Y]
        stw  [line_y], w0
        movw w0, #1
        stw  [box_record + COPY_COUNT], w0
        stw  [box_record + COPY_ROWS], w0
        ld   r0, [line_color]
        st   [box_record + COPY_ID], r0
@pixel: ldw  w0, [line_x]
        ldw  w1, [line_dx]
        addw w0, w1
        stw  [line_x], w0
        mov  r6, r1
        ldw  w0, [line_y]
        ldw  w1, [line_dy]
        addw w0, w1
        stw  [line_y], w0
        mov  r0, r6
        call map_address
        stw  [box_record + COPY_TO], w0
        movw w0, #box_record
        stw  [COPY], w0
        ld   r0, [line_left]
        sub  r0, #1
        st   [line_left], r0
        jne  @pixel
        popw w3
        ret

; Show where the player is and where the cursor is, with sprites.
mark_map:
        pushw w3
        movw w3, #sprites
        ld   r0, [map_at]
        mov  r2, #MARK_WHITE
        call mark_system
        ld   r0, [FRAME]              ; the player's own system blinks
        and  r0, #16
        jeq  @hide
        movw w3, #sprites + 32
        ld   r0, [pilot + PILOT_SYSTEM]
        mov  r2, #MARK_LIME
        call mark_system
        popw w3
        ret
@hide:  st   [sprites + 32 + SPRITE_ATTR], r0
        st   [sprites + 40 + SPRITE_ATTR], r0
        st   [sprites + 48 + SPRITE_ATTR], r0
        st   [sprites + 56 + SPRITE_ATTR], r0
        popw w3
        ret

; Frame a system with 4 corners. In: r0 = system, r2 = color offset, w3 = the first of 4 sprites.
mark_system:
        pushw w2
        push r2
        call system_row
        movw w2, w0
        pop  r2
        mov  r3, #MARK_ON
        ld   r0, [w2+SYSTEM_X]
        ld   r1, [w2+SYSTEM_Y]
        sub  r0, #4
        add  r1, #MAP_TOP - 4
        call map_corner
        add  r0, #5
        mov  r3, #MARK_ON | SPRITE_FLIP_X
        call map_corner
        add  r1, #5
        mov  r3, #MARK_ON | SPRITE_FLIP_X | SPRITE_FLIP_Y
        call map_corner
        sub  r0, #5
        mov  r3, #MARK_ON | SPRITE_FLIP_Y
        call map_corner
        popw w2
        ret

; In: r0 = x, r1 = y, r2 = color offset, r3 = attributes, w3 = sprite. Changes only w3, to the next.
map_corner:
        st   [w3+SPRITE_X], r0
        st   [w3+SPRITE_Y], r1
        st   [w3+SPRITE_COLOR], r2
        st   [w3+SPRITE_ATTR], r3
        pushw w0
        movw w0, #MARK_CORNER
        stw  [w3+SPRITE_IMAGE], w0
        popw w0
        addw w3, #8
        ret
