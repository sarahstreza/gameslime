; The map: the whole Earth from above, to choose an airport or to see where one is.
;
; It is a picture of 512 x 256 pixels that repeats, so it can move forever: 16 x 8 tiles, each of which holds
; the part of the Earth that belongs there now. New tiles are first painted with a few large pixels, and then
; again with all of them, from the middle outward. The land comes from where the flight gets it.

MAP_AT      = VIDEO + $1A0000
MAP_WIDE    = 512
MAP_HIGH    = 256
MAP_TILE    = 32                      ; pixels along each side of a tile
MAP_SHOWN   = 208                     ; lines of the screen that show it. Below is text
MAP_COLUMNS = 11                      ; tiles that can be seen at once
MAP_ROWS    = 8
MAP_CLOSEST = 0                       ; a pixel is 2^zoom of the smallest cells
MAP_WIDEST  = 8                       ; the whole Earth
MAP_FIRST   = 5
MAP_FLIGHT  = 1                       ; and from a flight, for the airports close by
MAP_SLOW    = 0.3
MAP_TOUCH   = 16                      ; pixels from the middle where an airport is taken
MAP_WORK    = 470                     ; lines of a picture's 640 after which no new piece of a tile is begun

        .var map_open, 2              ; 1 while the map is what one sees
        .var map_from, 2              ; 1 if it was opened during a flight
        .var map_zoom, 2
        .var map_left, 4              ; the airport that was there when the last push began
        .var map_rush, 4              ; how much of its speed it has
        .var map_lon, 4               ; its middle
        .var map_lat, 4
        .var map_port, 4              ; the airport in its middle, or 0
        .var map_shown_port, 4        ; the one whose name shows, or 1 if that has to be written again
        .var map_best, 4
        .var goal_from, 2             ; where the flight started for which it was chosen
        .var goal, 4                  ; the airport that the panel leads to, or 0 for the closest one

        ; What each tile holds: its column and its row, and how well it is painted: 0 not at all, 1 a little, 2 all.
TAG_SIZE = 6
        .var map_tags, 16 * MAP_ROWS * TAG_SIZE

        ; The tile that is painted now.
        .var map_buffer, MAP_TILE * MAP_TILE * 2
        .var job_tag, 4               ; 0 if there is none
        .var job_to, 4                ; where it goes in video RAM
        .var job_left, 2              ; the column of its first cell
        .var job_top, 2               ; and how many cells that is from the North Pole
        .var job_row, 2               ; the next one of its pixels
        .var job_fine, 2              ; 1 if each pixel is painted, or 0 for one of 4 x 4
        .var job_cell, 2              ; cells from one sample to the next
        .var job_west, 2              ; how high the last one was
        .var job_left_over, 2         ; samples until the row ends
        .var job_place, 4             ; where the next one goes

; ---- Opening and closing ----

; In: r0 = 1 during a flight.
open_map:
        stw  [map_from], r0
        test r0, r0
        ldp  p0, [lon]
        ldp  p1, [lat]
        jne  @there
        call chosen_strip
        ldp  p0, [p6 + AIRPORT_LON]
        ldp  p1, [p6 + AIRPORT_LAT]
@there: stp  [map_lon], p0
        stp  [map_lat], p1
        mov  r0, #1
        stw  [map_open], r0
        movp p0, #0
        stp  [map_left], p0
        movf p0, #MAP_SLOW
        stp  [map_rush], p0
        mov  r0, #MAP_FIRST
        ldw  r1, [map_from]
        test r1, r1
        jeq  @wide
        mov  r0, #MAP_FLIGHT
@wide:  stw  [map_zoom], r0
        ; Nothing else is on the screen, and the 3D unit has a rest.
@busy:  ldw  r0, [SCENE_BUSY]
        test r0, r0
        jne  @busy
        mov  r0, #0
        stw  [show_waits], r0
        stw  [LAYER0_MODE], r0
        stw  [LAYER1_MODE], r0
        stw  [LAYER2_CUT_TOP], r0
        fill_bytes 0, SPRITES, (SIGNS + DROPS) * SPRITE_SIZE
        stw  [drops_shown], r0
        call clear_text
        movp p0, #MAP_AT
        stp  [LAYER2_IMAGE], p0
        mov  r0, #MAP_WIDE
        stw  [LAYER2_WIDTH], r0
        mov  r0, #MAP_HIGH
        stw  [LAYER2_HEIGHT], r0
        mov  r0, #SCREEN_WIDTH / 2
        stw  [LAYER2_CENTER_X], r0
        mov  r0, #MAP_SHOWN / 2
        stw  [LAYER2_CENTER_Y], r0
        mov  r0, #SCREEN_HEIGHT - MAP_SHOWN
        stw  [LAYER2_CUT_BOTTOM], r0
        mov  r0, #MODE_DIRECT | MODE_WRAP
        stw  [LAYER2_MODE], r0
        call mix_map_colors
        copy_bytes map_signs, SPRITES, 2 * SPRITE_SIZE
        print_at map_text, 1, 28, GREEN_TEXT
        ldw  r0, [map_from]
        test r0, r0
        jeq  @choose
        copy_bytes map_plane, SPRITES + 2 * SPRITE_SIZE, SPRITE_SIZE
        print_at map_goal_text, 1, 28, GREEN_TEXT
@choose:
        movp p0, #1
        stp  [map_shown_port], p0
        movp p0, #map_stage
        stp  [stage], p0
        jmp  forget_map
map_text:      .byte "A: FROM HERE   L R: ZOOM   B: BACK", 0
map_goal_text: .byte "A: LEAD ME THERE   L R: ZOOM   B: BACK", 0
seen_text:     .byte "BEEN THERE", 0
no_port_text:  .byte "MOVE THE CROSS TO AN AIRPORT", 0
map_signs:
        sign CROSS_AT, SCREEN_WIDTH / 2 - 4, MAP_SHOWN / 2 - 4, 9, 9, STILL
        sign RING_AT, 0, 0, 13, 13, 0
map_plane:
        sign NOSE_AT, 0, 0, 43, 43, 0

; Take everything off it, for another zoom.
forget_map:
        movp p0, #0
        stp  [job_tag], p0
        fill_bytes 0, map_tags, 16 * MAP_ROWS * TAG_SIZE
        fill_words MAP_EMPTY, MAP_AT, MAP_WIDE * MAP_HIGH
        ret
MAP_EMPTY = rgb(16, 24, 40)

close_map:
        mov  r0, #0
        stw  [map_open], r0
        stw  [LAYER2_MODE], r0
        stw  [LAYER2_X], r0
        stw  [LAYER2_CUT_BOTTOM], r0
        stw  [LAYER2_CENTER_X], r0
        stw  [LAYER2_CENTER_Y], r0
        fill_bytes 0, SPRITES, SIGNS * SPRITE_SIZE
        call clear_text
        call set_layers
        mov  r0, #NOWHERE
        stw  [readout], r0
        movp p0, #$7FFF7FFF           ; the flight has other packs around it
        stp  [close_cell], p0
        ldw  r0, [map_from]
        test r0, r0
        jne  @flight
        mov  r0, #LOGO_MENU
        stw  [logo_shown], r0
        movp p0, #menu
        stp  [stage], p0
        jmp  show_menu
@flight:
        movp p0, #play
        stp  [stage], p0
        movp p0, #0
        stp  [tip], p0
        ldw  r0, [paused]
        jmp  show_pause

; ---- Moving ----

map_stage:
        ; Where do the stick and the cross push it?
        call read_left
        ldw  r8, [PORT1_HELD]
        test r8, #PAD_RIGHT
        jeq  @left
        addf p2, #1
@left:  test r8, #PAD_LEFT
        jeq  @down
        subf p2, #1
@down:  test r8, #PAD_DOWN
        jeq  @up
        addf p3, #1
@up:    test r8, #PAD_UP
        jeq  @pushed
        subf p3, #1
@pushed:
        movp p0, p2
        soften
        movp p5, p0
        movp p0, p3
        soften
        movp p6, p0
        ; Pixels, and how many steps of a longitude those are.
        mov  r0, #1
        ldw  r1, [map_zoom]
        shl  r0, r1
        ext  p4, r0
        itof p4, p4
        mulf p4, #65536 * 5.0
        ; It starts slowly, or it would jump over what is close.
        ldp  p0, [map_rush]
        mulf p4, p0
        movp p0, p5
        absf p0
        movp p1, p6
        absf p1
        addf p0, p1
        cmpf p0, #0
        jne  @move
        movf p0, #MAP_SLOW
        stp  [map_rush], p0
        ; Nobody pushes it, so it goes to the airport that is next to its middle.
        ldp  p7, [map_port]
        cmpp p7, #0
        jeq  @moved
        ldp  p0, [map_left]
        cmpp p0, p7
        jeq  @moved                   ; not back to the one that it was pushed away from
        ldp  p0, [p7 + AIRPORT_LON]
        ldp  p1, [map_lon]
        subp p0, p1
        sarp p0, #2
        addp p0, p1
        stp  [map_lon], p0
        ldp  p0, [p7 + AIRPORT_LAT]
        ldp  p1, [map_lat]
        subp p0, p1
        sarp p0, #2
        addp p0, p1
        stp  [map_lat], p0
        jmp  @moved
@move:  ldp  p0, [map_rush]
        cmpf p0, #MAP_SLOW
        jne  @going
        ldp  p1, [map_port]
        stp  [map_left], p1
@going:
        addf p0, #0.03
        limit p0, MAP_SLOW, 1.2
        stp  [map_rush], p0
        mulf p5, p4
        ftoi p5, p5
        ldp  p0, [map_lon]
        addp p0, p5
        stp  [map_lon], p0
        mulf p6, p4
        ftoi p6, p6
        ldp  p0, [map_lat]
        subp p0, p6
        cmpp p0, #LAST_LAT
        jles @south
        movp p0, #LAST_LAT
@south: cmpp p0, #-LAST_LAT
        jges @north
        movp p0, #-LAST_LAT
@north: stp  [map_lat], p0
@moved:
        ; Closer or farther?
        ldw  r8, [pressed]
        ldw  r9, [map_zoom]
        test r8, #PAD_R
        jeq  @farther
        cmp  r9, #MAP_CLOSEST
        jeq  @buttons
        sub  r9, #1
        jmp  @zoom
@farther:
        test r8, #PAD_L
        jeq  @buttons
        cmp  r9, #MAP_WIDEST
        jeq  @buttons
        add  r9, #1
@zoom:  stw  [map_zoom], r9
        effect sound_click
        call forget_map
@buttons:
        call find_map_packs
        call find_map_port
        call place_map
        call show_map_port
        ldw  r8, [pressed]
        test r8, #PAD_B | PAD_START | PAD_X
        jne  @leave
        test r8, #PAD_A
        jeq  @done
        ldp  p7, [map_port]
        cmpp p7, #0
        jeq  @done
        effect sound_choose
        ldp  p7, [map_port]
        ldw  r0, [map_from]
        test r0, r0
        jne  @lead
        ; A flight from there. Which number does it have?
        movp p0, p7
        ldp  p1, [ports]
        subp p0, p1
        subp p0, #PORT_LIST
        mov  r2, #AIRPORT_SIZE
        div  p0, p0, r2
        stw  [port_chosen], r0
        mov  r0, #0
        stw  [strip_chosen], r0
        jmp  close_map
@lead:  ; The panel shows the way there. The same one again ends that.
        ldp  p0, [goal]
        mov  r4, #240
        cmpp p0, p7
        jne  @new
        movp p7, #0
        mov  r4, #0
@new:   stp  [goal], p7
        stw  [goal_new], r4
        ldw  r0, [port_chosen]
        stw  [goal_from], r0
        jmp  close_map
@leave: effect sound_click
        jmp  close_map
@done:  ret

; Where the layer and the signs are now.
place_map:
        ldw  r2, [map_zoom]
        ldw  r0, [map_lon + 2]
        shr  r0, r2
        stw  [LAYER2_X], r0
        mov  r1, #$4000
        ldw  r0, [map_lat + 2]
        sub  r1, r0
        shr  r1, r2
        stw  [LAYER2_Y], r1
        ; The ring around the airport.
        ldp  p7, [map_port]
        mov  r0, #0
        cmpp p7, #0
        jeq  @ring
        mov  r0, #6
        movp p6, #SPRITES + SPRITE_SIZE
        call @put
        mov  r0, #STILL
@ring:  stw  [SPRITES + SPRITE_SIZE + SPRITE_MODE], r0
        ldw  r0, [map_from]
        test r0, r0
        jeq  @done
        ; The plane.
        movp p7, #lon
        mov  r0, #21
        movp p6, #SPRITES + 2 * SPRITE_SIZE
        call @put
        mov  r0, #100
        stw  [p6 + SPRITE_SCALE_X], r0
        stw  [p6 + SPRITE_SCALE_Y], r0
        ldw  r0, [plane_angles + 2]
        stw  [p6 + SPRITE_ANGLE], r0
        mov  r0, #TURNS
        stw  [p6 + SPRITE_MODE], r0
@done:  ret
; In: p7 = a place, p6 = the sprite for it, r0 = its half.
@put:   mov  r5, r0
        ldw  r4, [map_zoom]
        ldp  p0, [p7]
        ldp  p1, [map_lon]
        subp p0, p1
        sar  r1, r4
        mov  r0, r1
        add  r0, #SCREEN_WIDTH / 2
        call @near
        sub  r0, r5
        stw  [p6 + SPRITE_X], r0
        ldp  p0, [map_lat]
        ldp  p1, [p7 + 4]
        subp p0, p1
        sar  r1, r4
        mov  r0, r1
        add  r0, #MAP_SHOWN / 2
        call @near
        sub  r0, r5
        stw  [p6 + SPRITE_Y], r0
        ret
; Far away is just outside of the screen.
@near:  cmp  r0, #400
        jles @least
        mov  r0, #400
@least: cmp  r0, #-60
        jges @far
        mov  r0, #-60
@far:   ret

; ---- The airport in the middle ----

find_map_port:
        call map_dots
        movp p0, #0
        stp  [map_port], p0
        mov  r0, #MAP_TOUCH
        ldw  r1, [map_zoom]
        shl  r0, r1
        ext  p0, r0
        itof p0, p0
        mulf p0, #65536
        stp  [map_best], p0
        mulf p0, #STEP_METERS
        movp p2, p0
        ldp  p0, [map_lon]
        ldp  p1, [map_lat]
        movp p3, #@one
        jmp  visit_airports
@one:   ldw  r0, [p7 + AIRPORT_CLASS]
        ldw  r1, [dot_least]
        cmp  r0, r1
        jltu @done
        ldp  p0, [p7 + AIRPORT_LON]
        ldp  p1, [map_lon]
        subp p0, p1
        itof p0, p0
        absf p0
        ldp  p1, [p7 + AIRPORT_LAT]
        ldp  p2, [map_lat]
        subp p1, p2
        itof p1, p1
        absf p1
        cmpf p0, p1
        jges @wide
        movp p0, p1
@wide:  ldp  p1, [map_best]
        cmpf p0, p1
        jges @done
        stp  [map_best], p0
        stp  [map_port], p7
@done:  ret

show_map_port:
        ldp  p7, [map_port]
        ldp  p0, [map_shown_port]
        cmpp p0, p7
        jeq  @done
        stp  [map_shown_port], p7
        fill_bytes 0, TEXT + 26 * 64 * 4, 64 * 4
        cmpp p7, #0
        jeq  @none
        movp p0, p7
        addp p0, #AIRPORT_CODE
        movp p1, #TEXT + (26 * 64 + 1) * 4
        mov  r4, #GOLD_TEXT
        call print
        movp p0, p7
        addp p0, #AIRPORT_NAME
        movp p1, #TEXT + (26 * 64 + 6) * 4
        mov  r4, #23
        call print_name
        call is_seen
        jeq  @done
        print_at seen_text, 29, 26, GREEN_TEXT
        ret
@none:  print_at no_port_text, 1, 26, WHITE_TEXT
@done:  ret

; As much of a name as fits. In: p0 = the text, p1 = where it goes, r4 = how many letters.
print_name:
        mov  r7, #WHITE_TEXT
@name:  ldb  r6, [p0]
        test r6, r6
        jeq  @named
        stp  [p1], p3
        addp p0, #1
        addp p1, #4
        sub  r4, #1
        jne  @name
@named: ret

; ---- Painting ----

; The colors of the kinds on the map. The game makes 8 shades of each, for slopes.
map_colors:
        .byte 38, 74, 118                         ; water
        .byte 232, 236, 244                       ; snow
        .byte 134, 126, 116                       ; rock
        .byte 212, 184, 124                       ; desert
        .byte 128, 158, 78                        ; grass
        .byte 168, 160, 78                        ; savanna
        .byte 160, 170, 86                        ; farmland
        .byte 74, 122, 58                         ; broadleaf forest
        .byte 50, 96, 66                          ; conifer forest
        .byte 34, 104, 46                         ; rainforest
        .byte 88, 122, 104                        ; swamp
        .byte 150, 152, 132                       ; tundra
        .byte 176, 142, 132                       ; suburb
        .byte 184, 120, 112                       ; city
        .byte 200, 104, 96                        ; downtown
        .byte 158, 160, 170                       ; airfield
SHADES     = 8
SHADE_EVEN = 3                        ; the one for level land
        .var map_shades, KINDS * SHADES * 2

mix_map_colors:
        movp p7, #map_colors
        movp p6, #map_shades
@kind:  mov  r8, #0
@shade: ; From 64 % to 148 %.
        mov  r9, #12
        mul  p2, r8, r9
        add  r4, #64
        mov  r9, r4
        ldb  r0, [p7 + 2]
        call @channel
        mov  r10, r0
        shl  r10, #5
        ldb  r0, [p7 + 1]
        call @channel
        or   r10, r0
        shl  r10, #5
        ldb  r0, [p7]
        call @channel
        or   r10, r0
        or   r10, #COLOR_SOLID
        stw  [p6], r10
        addp p6, #2
        add  r8, #1
        cmp  r8, #SHADES
        jne  @shade
        addp p7, #3
        cmpp p7, #map_colors + KINDS * 3
        jne  @kind
        ret
; In: r0 = 0 to 255, r9 = percent. Out: r0 = 0 to 31. Changes r1 to r4.
@channel:
        mul  p1, r0, r9
        mov  r4, #800
        div  p1, p1, r4
        mov  r0, r2
        cmp  r0, #31
        jleu @fits
        mov  r0, #31
@fits:  ret

; Which airports have a dot, and how large it is, for each zoom.
        .macro dots least, size
        .word \least, \size
        .endm
dot_sizes:
        dots 0, 3
        dots 0, 3
        dots 0, 2
        dots 0, 2
        dots 1, 2
        dots 1, 1
        dots 2, 1
        dots 2, 1
        dots 2, 1
        .var dot_least, 2
        .var dot_size, 2
map_dots:
        ldw  r0, [map_zoom]
        ext  p1, r0
        shlp p1, #2
        addp p1, #dot_sizes
        ldp  p0, [p1]
        stp  [dot_least], p0
        ret

; Go on painting for as long as this picture lasts.
paint_map:
@next:  ldw  r0, [FRAME]
        ldw  r1, [picture_time]
        sub  r0, r1
        mov  r1, #SCREEN_LINES
        mul  p0, r0, r1
        ldw  r1, [LINE]
        add  r0, r1
        sub  r0, #SCREEN_HEIGHT
        cmp  r0, #MAP_WORK
        jges @done
        ldp  p0, [job_tag]
        cmpp p0, #0
        jne  @paint
        call choose_tile
        ldp  p0, [job_tag]
        cmpp p0, #0
        jeq  @done
@paint: call paint_rows
        ldw  r0, [job_row]
        cmp  r0, #MAP_TILE
        jne  @next
        call finish_tile
        jmp  @next
@done:  ret

; Which tile needs paint most? Those with none come first, and of the others the closest to the middle.
choose_tile:
        mov  r0, #$7FFF
        stw  [tile_score], r0
        mov  r0, #0
        stw  [tile_j], r0
        ldw  r2, [map_zoom]
        ldw  r0, [LAYER2_X]
        sub  r0, #SCREEN_WIDTH / 2
        shr  r0, #5
        stw  [tile_west], r0
        ldw  r0, [LAYER2_Y]
        sub  r0, #MAP_SHOWN / 2
        sar  r0, #5
        stw  [tile_north], r0
@row:   ldw  r9, [tile_north]
        ldw  r0, [tile_j]
        add  r9, r0                   ; r9 = its row
        sub  r0, #MAP_ROWS / 2 - 1
        jges @below
        neg  r0
@below: stw  [tile_away], r0
        mov  r10, #0
@tile:  ldw  r8, [tile_west]
        add  r8, r10
        and  r8, #2047                ; r8 = its column
        ; Its tag.
        mov  r0, r9
        and  r0, #MAP_ROWS - 1
        shl  r0, #4
        mov  r1, r8
        and  r1, #15
        or   r0, r1
        mov  r1, #TAG_SIZE
        mul  p1, r0, r1
        addp p1, #map_tags
        mov  r5, #0
        ldp  p0, [p1]
        cmpp p0, p4
        jne  @other
        ldw  r5, [p1 + 4]
        cmp  r5, #2
        jeq  @skip
@other: mov  r0, r10
        sub  r0, #MAP_COLUMNS / 2
        jges @right
        neg  r0
@right: ldw  r1, [tile_away]
        add  r0, r1
        test r5, r5
        jeq  @score
        add  r0, #100
@score: ldw  r1, [tile_score]
        cmp  r0, r1
        jges @skip
        stw  [tile_score], r0
        stp  [job_tag], p1
        stp  [tile_best], p4
        stw  [job_fine], r5
@skip:  add  r10, #1
        cmp  r10, #MAP_COLUMNS
        jne  @tile
        ldw  r0, [tile_j]
        add  r0, #1
        stw  [tile_j], r0
        cmp  r0, #MAP_ROWS
        jne  @row
        ldw  r0, [tile_score]
        cmp  r0, #$7FFF
        jne  @found
        movp p0, #0
        stp  [job_tag], p0
        ret
@found: ; Begin it.
        ldp  p4, [tile_best]
        ldw  r2, [map_zoom]
        add  r2, #5
        mov  r0, r8
        shl  r0, r2
        stw  [job_left], r0
        mov  r0, r9
        shl  r0, r2
        stw  [job_top], r0
        mov  r0, #0
        stw  [job_row], r0
        mov  r0, #1
        ldw  r1, [job_fine]
        test r1, r1
        jne  @cells
        mov  r0, #4
@cells: ldw  r1, [map_zoom]
        shl  r0, r1
        stw  [job_cell], r0
        ; Where does it go?
        mov  r0, r9
        and  r0, #MAP_ROWS - 1
        mov  r1, r8
        and  r1, #15
        ext  p1, r0
        shlp p1, #15                  ; 32 rows of 1,024 bytes
        ext  p2, r1
        shlp p2, #6
        addp p1, p2
        addp p1, #MAP_AT
        stp  [job_to], p1
        ; Nothing is past the poles.
        ldw  r2, [map_zoom]
        mov  r0, #1024
        shr  r0, r2
        cmp  r9, r0
        jltu @done
        fill_words MAP_EMPTY, map_buffer, MAP_TILE * MAP_TILE
        mov  r0, #MAP_TILE
        stw  [job_row], r0
        mov  r0, #1
        stw  [job_fine], r0
        ldp  p1, [job_tag]
        stp  [p1], p4
        ret
@done:  ldp  p1, [job_tag]
        stp  [p1], p4
        mov  r0, #0
        stw  [p1 + 4], r0
        ret
        .var tile_score, 2
        .var tile_j, 2
        .var tile_west, 2
        .var tile_north, 2
        .var tile_away, 2
        .var tile_best, 4

; Paint the next 4 rows of the tile.
paint_rows:
        ldw  r0, [job_row]
        cmp  r0, #MAP_TILE
        jeq  @done                    ; there was nothing to paint
        ldw  r1, [job_fine]
        test r1, r1
        jeq  @coarse
        call paint_row
        call paint_row
        call paint_row
        jmp  paint_row
@coarse:
        call paint_row
        ; Three more of the same.
        ldw  r0, [job_row]
        add  r0, #3
        stw  [job_row], r0
        ldp  p5, [job_place]
        subp p5, #MAP_TILE * 2
        movp p6, p5
        addp p6, #MAP_TILE * 2
        mov  r8, #3 * MAP_TILE / 2
@same:  ldp  p0, [p5]
        stp  [p6], p0
        addp p5, #4
        addp p6, #4
        sub  r8, #1
        jne  @same
@done:  ret

; One row, with each sample as 1 or 4 pixels.
paint_row:
        ldw  r0, [job_row]
        ext  p1, r0
        shlp p1, #6
        addp p1, #map_buffer
        stp  [job_place], p1
        ldw  r2, [map_zoom]
        shl  r0, r2
        ldw  r1, [job_top]
        add  r0, r1
        mov  r9, #$4000
        sub  r9, r0
        ldw  r8, [job_left]
        ldw  r0, [job_cell]
        sub  r8, r0
        call map_sample
        stw  [job_west], r0
        mov  r0, #MAP_TILE
        ldw  r1, [job_fine]
        test r1, r1
        jne  @many
        mov  r0, #MAP_TILE / 4
@many:  stw  [job_left_over], r0
@next:  ldw  r0, [job_cell]
        add  r8, r0
        call map_sample
        ; The light comes from the west, so land that rises to the east is lighter.
        mov  r2, #SHADE_EVEN
        test r1, r1
        jeq  @even
        ldw  r3, [job_west]
        mov  r2, r0
        sub  r2, r3
        ldw  r3, [map_zoom]
        shr  r3, #1
        add  r3, #7
        ldw  r4, [job_fine]
        shl  r4, #1
        sub  r3, r4                   ; from one sample to the next is less than between large pixels
        sar  r2, r3
        add  r2, #SHADE_EVEN
        jges @least
        mov  r2, #0
@least: cmp  r2, #SHADES - 1
        jles @even
        mov  r2, #SHADES - 1
@even:  stw  [job_west], r0
        shl  r1, #3
        add  r1, r2
        ext  p1, r1
        shlp p1, #1
        addp p1, #map_shades
        ldw  r4, [p1]
        mov  r5, r4
        ldp  p0, [job_place]
        ldw  r6, [job_fine]
        test r6, r6
        jne  @one
        stp  [p0], p2
        stp  [p0 + 4], p2
        addp p0, #8
        jmp  @stored
@one:   stw  [p0], r4
        addp p0, #2
@stored:
        stp  [job_place], p0
        ldw  r0, [job_left_over]
        sub  r0, #1
        stw  [job_left_over], r0
        jne  @next
        ldw  r0, [job_row]
        add  r0, #1
        stw  [job_row], r0
        ret

; The land at one place. In: r8 and r9 = the cell. Out: r0 = feet, r1 = the kind. Keeps r8 and r9.
map_sample:
        ldp  p6, [world_pack]
        ldw  r0, [map_zoom]
        ldw  r1, [p6 + LAND_LEVEL]
        cmp  r0, r1
        jltu land_at
        ; From so far away the coarse land is all one can see.
        call find_tile
        test r2, r2
        jeq  @ice
        cmpp p0, #0
        jeq  @sea
        ldw  r2, [p6 + LAND_LEVEL]
        call place_in_tile
        addp p0, p2
        ldw  r3, [p0]
        mov  r4, r3
        and  r4, #511
        mul  p0, r4, r4
        shrp p0, #3
        shr  r3, #12
        mov  r1, r3
        ret
@ice:   mov  r0, #0
        mov  r1, #SNOW
        ret
@sea:   mov  r0, #0
        mov  r1, #WATER
        ret

; Put the airports on the tile, and then the tile on the map.
finish_tile:
        call map_dots
        ; Those around its middle.
        ldw  r2, [map_zoom]
        mov  r3, #MAP_TILE / 2
        shl  r3, r2
        ldw  r0, [job_left]
        add  r0, r3
        mov  r1, r0
        mov  r0, #0
        movp p4, p0
        mov  r0, #$4000
        ldw  r1, [job_top]
        sub  r0, r1
        sub  r0, r3
        mov  r1, r0
        mov  r0, #0
        movp p5, p0
        ext  p2, r3
        itof p2, p2
        mulf p2, #CELL_METERS * 1.2
        movp p0, p4
        movp p1, p5
        movp p3, #@dot
        call visit_airports
        copy_bytes @tile_copy, map_copy, COPY_RECORD_SIZE
        ldp  p0, [job_to]
        stp  [map_copy + COPY_TO], p0
        movp p0, #map_copy
        stp  [COPY], p0
        ldp  p1, [job_tag]
        ldw  r0, [job_fine]
        add  r0, #1
        stw  [p1 + 4], r0
        movp p0, #0
        stp  [job_tag], p0
        ret
@tile_copy:
        .word 0, MAP_TILE
        .long map_buffer, 0, MAP_TILE * 2
        .word MAP_TILE * 2, MAP_WIDE * 2
        .var map_copy, COPY_RECORD_SIZE
@dot:   ldw  r0, [p7 + AIRPORT_CLASS]
        ldw  r1, [dot_least]
        cmp  r0, r1
        jltu @none
        ldw  r2, [map_zoom]
        ldw  r8, [p7 + AIRPORT_LON + 2]
        ldw  r1, [job_left]
        sub  r8, r1
        sar  r8, r2
        mov  r9, #$4000
        ldw  r1, [p7 + AIRPORT_LAT + 2]
        sub  r9, r1
        ldw  r1, [job_top]
        sub  r9, r1
        sar  r9, r2
        ; A dark square, and a lighter one in it.
        ldw  r10, [dot_size]
        mov  r3, r10
        shr  r3, #1
        sub  r8, r3
        sub  r9, r3
        cmp  r10, #1
        jeq  @light
        sub  r8, #1
        sub  r9, #1
        add  r10, #2
        mov  r11, #rgb(20, 24, 40)
        call map_square
        add  r8, #1
        add  r9, #1
        sub  r10, #2
@light: mov  r11, #rgb(255, 232, 120)
        ldw  r0, [p7 + AIRPORT_CLASS]
        cmp  r0, #2
        jeq  map_square
        mov  r11, #rgb(255, 255, 255)
        jmp  map_square
@none:  ret

; In: r8 and r9 = its first pixel in the tile, which it may reach out of, r10 = how large it is, r11 = the color.
; Changes r0 to r3 and p6.
map_square:
        mov  r12, #0
@row:   mov  r1, r9
        add  r1, r12
        cmp  r1, #MAP_TILE
        jgeu @below
        shl  r1, #5
        mov  r13, #0
@pixel: mov  r0, r8
        add  r0, r13
        cmp  r0, #MAP_TILE
        jgeu @right
        add  r0, r1
        ext  p1, r0
        shlp p1, #1
        addp p1, #map_buffer
        stw  [p1], r11
@right: add  r13, #1
        cmp  r13, r10
        jne  @pixel
@below: add  r12, #1
        cmp  r12, r10
        jne  @row
        ret
