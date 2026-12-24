; What is drawn over the game in flight: gauges, radar, messages, and marks for targets.

RADAR_X       = 100
RADAR_Y       = 100
RADAR_SIZE    = 27
RADAR_REACH   = 12                    ; pixels from its middle to its edge
RADAR_SHIFT   = 6                     ; 64 pixels of space to a pixel, or 128 with a scanner
COLOR_SHIELD  = 8                     ; palette entries
COLOR_ARMOR   = 9
COLOR_FUEL    = 10
COLOR_PANEL   = 12

MARK_DOT      = SMALL_IMAGES + 192    ; images
MARK_SQUARE   = SMALL_IMAGES + 208
MARK_CORNER   = SMALL_IMAGES + 224
MARK_RING     = SMALL_IMAGES + 240
POINTER       = POINTED_IMAGES + 27 * 64

MARK_WHITE    = 0                     ; color offsets that turn white into the other inks
MARK_GRAY     = 1
MARK_LIME     = 2
MARK_RED      = 3
MARK_ON       = SPRITE_ON | SPRITE_4X4 | SPRITE_LAYER3

corner_sprites  = 90
target_pointer  = 94
course_pointer  = 95
ship_blips      = 96
place_blips     = 106

        .var shown_target, 2          ; what is on screen now, so it is only redrawn when it changes
        .var shown_hostile, 1
        .var shown_missiles, 1
        .var shown_course, 2

; Draw it all again, on an empty text layer.
.far redraw_hud:
        mov  r0, #255
        st   [shown_missiles], r0
        st   [shown_course], r0
        st   [shown_hostile], r0
        mov  r0, #1
        st   [message_changed], r0
        box  RADAR_X, RADAR_Y, RADAR_SIZE, RADAR_SIZE, COLOR_GAUGE
        box  RADAR_X + 1, RADAR_Y + 1, RADAR_SIZE - 2, RADAR_SIZE - 2, COLOR_PANEL
        retf

.far draw_hud:
        pushw w2
        pushw w3
        mov  r0, #COLOR_SHIELD
        st   [gauge_color], r0
        movw w0, #TEXT + 2 * TEXT_WIDTH + 2
        ld   r2, [ships + SHIP_SHIELD]
        ld   r3, [ships + SHIP_STATS + STAT_SHIELD]
        call draw_gauge
        mov  r0, #COLOR_ARMOR
        st   [gauge_color], r0
        ld   r2, [ships + SHIP_ARMOR]
        ld   r0, [ships + SHIP_HULL]
        test r0, r0
        jne  @alive
        mov  r2, #0
@alive: movw w0, #TEXT + 5 * TEXT_WIDTH + 2
        ld   r3, [ships + SHIP_STATS + STAT_ARMOR]
        call draw_gauge
        mov  r0, #COLOR_FUEL
        st   [gauge_color], r0
        ld   r3, [own + OWN_FUEL]
        ld   r2, [pilot + PILOT_FUEL]
        movw w0, #TEXT + 8 * TEXT_WIDTH + 2
        call draw_gauge
        call draw_missiles
        call draw_target
        call draw_message
        call draw_course
        popw w3
        popw w2
        retf

draw_missiles:
        ld   r0, [ships + SHIP_MISSILES]
        ld   r1, [shown_missiles]
        cmp  r0, r1
        jeq  @done
        st   [shown_missiles], r0
        box  35, 1, 14, 8, 0
        at   36, 2, INK_WHITE
        ld   r0, [ships + SHIP_MISSILES]
        ext  w0, r0
        call print_number
@done:  ret

; The target's name at the top right, with its shield and armor below.
draw_target:
        ldw  w2, [ships + SHIP_TARGET]
        mov  r6, #0                   ; r6 = whether it is hostile
        cmpw w2, #0
        jeq  @compare
        ld   r6, [w2+SHIP_HOSTILE]
@compare:
        ldw  w0, [shown_target]
        cmpw w0, w2
        jne  @new
        ld   r0, [shown_hostile]
        cmp  r0, r6
        jeq  @gauges
@new:   stw  [shown_target], w2
        st   [shown_hostile], r6
        box  50, 0, 78, 16, 0
        cmpw w2, #0
        jeq  @done
        mov  r0, #INK_WHITE
        test r6, r6
        jeq  @ink
        mov  r0, #INK_RED
@ink:   st   [ink], r0
        ld   r0, [w2+SHIP_ROLE]
        sub  r0, #ROLE_WANTED
        cmp  r0, #JOBS_MOST
        jgeu @hull
        callf job_ship_name
        jmp  @name
@hull:  ld   r0, [w2+SHIP_HULL]
        call hull_name
@name:  movw w3, w0
        call text_width
        mov  r1, r0
        mov  r0, #127
        sub  r0, r1
        ext  w0, r0
        addw w0, #TEXT + TEXT_WIDTH * 2
        stw  [cursor], w0
        movw w0, w3
        call print
@gauges:
        cmpw w2, #0
        jeq  @done
        mov  r0, #COLOR_SHIELD
        st   [gauge_color], r0
        ld   r2, [w2+SHIP_SHIELD]
        ld   r3, [w2+SHIP_STATS + STAT_SHIELD]
        movw w0, #TEXT + 11 * TEXT_WIDTH + 96
        call draw_gauge
        mov  r0, #COLOR_ARMOR
        st   [gauge_color], r0
        ld   r2, [w2+SHIP_ARMOR]
        ld   r3, [w2+SHIP_STATS + STAT_ARMOR]
        movw w0, #TEXT + 14 * TEXT_WIDTH + 96
        call draw_gauge
@done:  ret

draw_message:
        ld   r0, [message_timer]
        test r0, r0
        jeq  @check
        sub  r0, #1
        st   [message_timer], r0
        jne  @check
        mov  r0, #0
        st   [message], r0
        mov  r0, #1
        st   [message_changed], r0
@check: ld   r0, [message_changed]
        test r0, r0
        jeq  @done
        mov  r0, #0
        st   [message_changed], r0
        box  0, 93, 99, 25, 0
        ld   r2, [message_top]
        mov  r0, #2
        call set_cursor
        mov  r0, #INK_WHITE
        st   [ink], r0
        mov  r0, #98
        st   [wrap_right], r0
        movw w0, #message
        call print_wrapped
@done:  ret

; Where the course leads, at the bottom left.
draw_course:
        ld   r0, [course]
        shl  r0, #6
        ld   r1, [course_to]
        or   r0, r1
        ld   r1, [course_jumps]
        ldw  w1, [shown_course]
        cmpw w0, w1
        jeq  @done
        stw  [shown_course], w0
        box  0, 119, 99, 9, 0
        at   2, 119, INK_GRAY
        ld   r0, [course]
        cmp  r0, #COURSE_NONE
        jeq  @done
        cmp  r0, #COURSE_SYSTEM
        jeq  @system
        ld   r0, [system + SYSTEM_PLACE]
        ld   r1, [course_to]
        add  r0, r1
        callf print_place_name
        ret
@system:
        ld   r0, [course_to]
        callf print_system_name
        movw w0, #@comma
        call print
        ld   r0, [course_jumps]
        call print_jumps
@done:  ret
@comma: .byte ", ", 0

; Print "1 jump" or "2 jumps". In: r0 = how many.
print_jumps:
        push r0
        ext  w0, r0
        call print_number
        pop  r0
        movw w1, #@one
        cmp  r0, #1
        jeq  @print
        movw w1, #@more
@print: movw w0, w1
        jmp  print
@one:   .byte " jump", 0
@more:  .byte " jumps", 0

.far print_jump_count:                ; the same for other banks
        call print_jumps
        retf

; ---- Marks, made of sprites

.far draw_marks:
        pushw w2
        pushw w3
        call draw_corners
        call draw_blips
        call draw_pointers
        popw w3
        popw w2
        retf

        .var corner_low, 1            ; from a target's center to the corners above and left of it
        .var corner_high, 1           ; and to those below and right
        .var mark_color, 1

; Show one corner of the frame around the target in w2. Changes w0.
        .macro corner number, x, y, flips
        ld   r0, [w2+SHIP_SCREEN_X]
        ld   r1, [\x]
        add  r0, r1                   ; past 127 it wraps to where nobody sees it
        st   [sprites + (corner_sprites + \number) * 8 + SPRITE_X], r0
        ld   r0, [w2+SHIP_SCREEN_Y]
        ld   r1, [\y]
        add  r0, r1
        st   [sprites + (corner_sprites + \number) * 8 + SPRITE_Y], r0
        ld   r0, [mark_color]
        st   [sprites + (corner_sprites + \number) * 8 + SPRITE_COLOR], r0
        movw w0, #MARK_CORNER
        stw  [sprites + (corner_sprites + \number) * 8 + SPRITE_IMAGE], w0
        mov  r0, #MARK_ON | \flips
        st   [sprites + (corner_sprites + \number) * 8 + SPRITE_ATTR], r0
        .endm

; Frame the target, in red if it is hostile.
draw_corners:
        ldw  w2, [ships + SHIP_TARGET]
        cmpw w2, #0
        jeq  @hide
        ldw  w0, [w2+SHIP_SCREEN_X]
        cmpw w0, #128
        jgeu @hide
        ldw  w0, [w2+SHIP_SCREEN_Y]
        cmpw w0, #128
        jgeu @hide
        ld   r0, [w2+SHIP_STATS + STAT_RADIUS]
        st   [corner_high], r0
        add  r0, #4
        neg  r0
        st   [corner_low], r0
        call ship_color
        corner 0, corner_low, corner_low, 0
        corner 1, corner_high, corner_low, SPRITE_FLIP_X
        corner 2, corner_low, corner_high, SPRITE_FLIP_Y
        corner 3, corner_high, corner_high, SPRITE_FLIP_X | SPRITE_FLIP_Y
        ret
@hide:  mov  r0, #0
        st   [sprites + corner_sprites * 8 + SPRITE_ATTR], r0
        st   [sprites + corner_sprites * 8 + SPRITE_ATTR + 8], r0
        st   [sprites + corner_sprites * 8 + SPRITE_ATTR + 16], r0
        st   [sprites + corner_sprites * 8 + SPRITE_ATTR + 24], r0
        ret

; Choose the color of marks for a ship. In: w2 = ship. Out: [mark_color].
ship_color:
        mov  r0, #MARK_LIME
        cmpw w2, #ships
        jeq  @set
        mov  r0, #MARK_RED
        ld   r1, [w2+SHIP_HOSTILE]
        test r1, r1
        jne  @set
        ldw  w0, [escort_ship]        ; a friend
        cmpw w0, w2
        mov  r0, #MARK_LIME
        jeq  @set
        mov  r0, #MARK_WHITE
@set:   st   [mark_color], r0
        ret

        .var blip_x, 1                ; pixels from the edge of the radar
        .var blip_y, 1

; Squares on the radar for foes and the target, dots for other ships, and rings for places.
draw_blips:
        movw w2, #ships
        movw w3, #sprites + ship_blips * 8
@ship:  ld   r0, [w2+SHIP_HULL]
        test r0, r0
        jeq  @no_ship
        ldw  w0, [w2+PIXEL_X]
        ldw  w1, [ships + PIXEL_X]
        call radar_offset
        jgtu @no_ship
        st   [blip_x], r0
        ldw  w0, [w2+PIXEL_Y]
        ldw  w1, [ships + PIXEL_Y]
        call radar_offset
        jgtu @no_ship
        st   [blip_y], r0
        call ship_color
        movw w0, #MARK_SQUARE
        ld   r2, [w2+SHIP_HOSTILE]
        test r2, r2
        jne  @image
        ldw  w1, [ships + SHIP_TARGET]
        cmpw w1, w2
        jeq  @image
        movw w0, #MARK_DOT
@image: call show_blip
        jmp  @next_ship
@no_ship:
        mov  r0, #0
        st   [w3+SPRITE_ATTR], r0
@next_ship:
        addw w3, #8
        addw w2, #SHIP_SIZE
        cmpw w2, #ships + SHIPS * SHIP_SIZE
        jne  @ship

        movw w2, #here
        movw w3, #sprites + place_blips * 8
        mov  r0, #0
@place: push r0
        ld   r1, [system + SYSTEM_PLACES]
        cmp  r0, r1
        jgeu @no_place
        mov  r2, #MARK_GRAY
        ld   r1, [course]
        cmp  r1, #COURSE_PLACE
        jne  @color
        ld   r1, [course_to]
        cmp  r0, r1
        jne  @color
        mov  r2, #MARK_LIME
@color: st   [mark_color], r2
        ldw  w0, [w2+HERE_X]
        ldw  w1, [ships + PIXEL_X]
        call radar_offset             ; one that is far away stays at the edge
        sub  r0, #1                   ; the ring's middle is a pixel further in than a dot
        st   [blip_x], r0
        ldw  w0, [w2+HERE_Y]
        ldw  w1, [ships + PIXEL_Y]
        call radar_offset
        sub  r0, #1
        st   [blip_y], r0
        movw w0, #MARK_RING
        call show_blip
        jmp  @next_place
@no_place:
        mov  r0, #0
        st   [w3+SPRITE_ATTR], r0
@next_place:
        addw w2, #HERE_SIZE
        addw w3, #8
        pop  r0
        add  r0, #1
        cmp  r0, #PLACES_HERE
        jne  @place
        ret

; In: w0 = a position, w1 = the player's on the same axis. Out: r0 = pixels from the edge of the
; radar, at most RADAR_REACH x 2, and "greater, unsigned" if the position is past an edge.
radar_offset:
        subw w0, w1
        ld   r2, [own + OWN_SCANNER]
        sarw w0, r2
        addw w0, #1 << (RADAR_SHIFT - 1)
        sarw w0, #RADAR_SHIFT
        addw w0, #RADAR_REACH
        jlts @low
        cmpw w0, #RADAR_REACH * 2
        jleu @done
        mov  r0, #RADAR_REACH * 2
        cmp  r0, #0                   ; greater
        ret
@low:   mov  r0, #1
        cmp  r0, #0                   ; greater
        mov  r0, #0
@done:  ret

; In: w0 = image, w3 = sprite, [blip_x], [blip_y], [mark_color].
show_blip:
        stw  [w3+SPRITE_IMAGE], w0
        ld   r0, [blip_x]
        add  r0, #RADAR_X + 1
        st   [w3+SPRITE_X], r0
        ld   r0, [blip_y]
        add  r0, #RADAR_Y + 1
        st   [w3+SPRITE_Y], r0
        ld   r0, [mark_color]
        st   [w3+SPRITE_COLOR], r0
        mov  r0, #MARK_ON
        st   [w3+SPRITE_ATTR], r0
        ret

; Arrows toward the target and the course, when they are off screen.
draw_pointers:
        movw w3, #sprites + target_pointer * 8
        ldw  w2, [ships + SHIP_TARGET]
        cmpw w2, #0
        jeq  @no_target
        call ship_color
        ldw  w0, [w2+SHIP_SCREEN_X]
        ldw  w1, [w2+SHIP_SCREEN_Y]
        call point_at
        jmp  @course
@no_target:
        mov  r0, #0
        st   [w3+SPRITE_ATTR], r0
@course:
        movw w3, #sprites + course_pointer * 8
        ldw  w2, [escort_ship]        ; or toward the ship to keep safe
        cmpw w2, #0
        jeq  @place
        call ship_color
        ldw  w0, [w2+SHIP_SCREEN_X]
        ldw  w1, [w2+SHIP_SCREEN_Y]
        jmp  point_at
@place:
        ld   r0, [course]
        cmp  r0, #COURSE_PLACE
        jne  @no_course
        ld   r0, [course_to]
        call place_here
        movw w2, w0
        mov  r0, #MARK_LIME
        st   [mark_color], r0
        ldw  w0, [w2+HERE_X]
        ldw  w1, [camera_x]
        subw w0, w1
        pushw w0
        ldw  w1, [w2+HERE_Y]
        ldw  w0, [camera_y]
        subw w1, w0
        popw w0
        jmp  point_at
@no_course:
        mov  r0, #0
        st   [w3+SPRITE_ATTR], r0
        ret

; Show an arrow toward a point, or nothing if it is on screen.
; In: w0 and w1 = its place on screen, w3 = sprite, [mark_color].
point_at:
        cmpw w0, #128
        jgeu @away
        cmpw w1, #128
        jgeu @away
        mov  r0, #0
        st   [w3+SPRITE_ATTR], r0
        ret
@away:  subw w0, #64
        subw w1, #64
        call heading_to
        push r0
        mov  r1, #46
        call step_along
        sarw w0, #7
        sarw w1, #7
        add  r0, #60
        add  r2, #60
        st   [w3+SPRITE_X], r0
        st   [w3+SPRITE_Y], r2
        pop  r0
        call heading_look
        or   r1, #SPRITE_ON | SPRITE_8X8 | SPRITE_LAYER3
        st   [w3+SPRITE_ATTR], r1
        ext  w0, r0
        shlw w0, #6
        addw w0, #POINTER
        stw  [w3+SPRITE_IMAGE], w0
        ld   r0, [mark_color]
        st   [w3+SPRITE_COLOR], r0
        ret
