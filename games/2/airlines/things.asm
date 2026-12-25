; What stands on the land: airports, landmarks, and the trees and houses that the kinds of land bring.

; ---- The closest airports ----

NEAR_PORT = 0                         ; its record
NEAR_X    = 4                         ; meters from the plane to the east
NEAR_Z    = 8                         ; and north
NEAR_AWAY = 12
NEAR_SIZE = 16
MOST_NEAR = 2
NEAR_REACH = 22000.0                  ; how far away one is drawn
FIND_REACH = 300000.0                 ; and how far away the panel still knows it
        .var near_ports, MOST_NEAR * NEAR_SIZE ; the closest one first, even if it is too far to be drawn
        .var near_count, 2            ; how many are drawn
        .var lift, 4                  ; how high flat things lie over the ground

; Find them again for each picture. Those that are too far away have 0 as their record.
find_airports:
        movf p0, #1000000
        movp p1, #0
        stp  [near_ports + NEAR_AWAY], p0
        stp  [near_ports + NEAR_PORT], p1
        stp  [near_ports + NEAR_SIZE + NEAR_AWAY], p0
        stp  [near_ports + NEAR_SIZE + NEAR_PORT], p1
        ldp  p0, [lon]
        ldp  p1, [lat]
        movf p2, #FIND_REACH
        movp p3, #@one
        call visit_airports
        jmp  @count
@one:   call from_plane
        movp p2, p0
        mulf p2, p2
        movp p3, p1
        mulf p3, p3
        addf p2, p3
        sqrt p2, p2
        movp p6, #near_ports
        ldp  p3, [near_ports + NEAR_AWAY]
        cmpf p2, p3
        jges @second
        copy_bytes near_ports, near_ports + NEAR_SIZE, NEAR_SIZE
        jmp  @keep
@second:
        addp p6, #NEAR_SIZE
        ldp  p3, [near_ports + NEAR_SIZE + NEAR_AWAY]
        cmpf p2, p3
        jges @skip
@keep:  stp  [p6 + NEAR_PORT], p7
        stp  [p6 + NEAR_X], p0
        stp  [p6 + NEAR_Z], p1
        stp  [p6 + NEAR_AWAY], p2
@skip:  ret
@count:
        mov  r0, #0
        ldp  p1, [near_ports + NEAR_AWAY]
        cmpf p1, #NEAR_REACH
        jgts @counted
        mov  r0, #1
        ldp  p1, [near_ports + NEAR_SIZE + NEAR_AWAY]
        cmpf p1, #NEAR_REACH
        jgts @counted
        mov  r0, #2
@counted:
        stw  [near_count], r0
        ; Flat things would flicker if they lay right on the ground, more so the higher the camera is.
        ldp  p0, [camera + CAMERA_Y]
        ldp  p1, [ground_below]
        subf p0, p1
        mulf p0, #0.007
        addf p0, #0.03
        limit p0, 0.03, 30.0
        stp  [lift], p0
        ret

draw_airports:
        mov  r8, #0
@next:  ldw  r0, [near_count]
        cmp  r8, r0
        jeq  @done
        push r8
        ext  p0, r8
        shlp p0, #4
        addp p0, #near_ports
        ldp  p1, [p0 + NEAR_AWAY]
        stp  [port_away], p1
        ldp  p6, [p0 + NEAR_PORT]
        ldw  r0, [p6 + AIRPORT_FEET]
        exts p0, r0
        itof p0, p0
        mulf p0, #FOOT
        stp  [port_height], p0
        ldw  r0, [p6 + AIRPORT_CLASS]
        stw  [port_class], r0
        ; Its runways.
        ldp  p7, [p6 + AIRPORT_STRIP]
        ldp  p0, [ports]
        addp p7, p0
        ldw  r8, [p6 + AIRPORT_STRIPS]
@strip: push r8
        pushp p6
        pushp p7
        call draw_strip
        popp p7
        popp p6
        pop  r8
        addp p7, #STRIP_SIZE
        sub  r8, #1
        jne  @strip
        ; What stands there.
        ldp  p7, [p6 + AIRPORT_THING]
        ldp  p0, [ports]
        addp p7, p0
        ldw  r8, [p6 + AIRPORT_THINGS]
        test r8, r8
        jeq  @last
@thing: push r8
        ldp  p0, [port_height]
        call draw_thing
        pop  r8
        addp p7, #THING_SIZE
        sub  r8, #1
        jne  @thing
@last:  pop  r8
        add  r8, #1
        jmp  @next
@done:  ret
        .var port_away, 4
        .var port_height, 4
        .var port_class, 2

draw_landmarks:
        ldp  p7, [ports]
        ldw  r8, [p7 + PORT_LANDMARKS]
        ldp  p0, [p7 + PORT_FAR]
        addp p7, p0
@next:  test r8, r8
        jeq  @done
        push r8
        ldp  p0, [p7 + THING_LON]
        ldp  p1, [p7 + THING_LAT]
        call ground_height
        call draw_thing
        pop  r8
        addp p7, #THING_SIZE
        sub  r8, #1
        jmp  @next
@done:  ret

; What the numbers of things mean: a mesh, how many times `lift` it lies over the ground, or 0 for what
; stands, and from how far away it is drawn. The order is that of THINGS in scripts/make-world.mjs.
LOOK_MESH  = 0
LOOK_LIFT  = 4
LOOK_REACH = 8
LOOK_SIZE  = 12
        .macro looks mesh, lift, reach
        .long \mesh
        .float \lift, \reach
        .endm
thing_looks:
        looks apron_mesh, 0.4, 16000.0
        looks taxiway_mesh, 0.7, 12000.0
        looks tower, 0.0, 12000.0
        looks hangar, 0.0, 9000.0
        looks terminal, 0.0, 14000.0
        looks parked, 0.0, 2600.0
        looks skyline, 0.0, 48000.0
        looks noodle, 0.0, 30000.0
        looks small_airport, 0.0, 12000.0
        looks medium_airport, 0.0, 12000.0
        looks large_airport, 0.0, 14000.0
FIRST_GROUP = 8                       ; from here on the address is that of a list of buildings

; What stands at an airport, seen from its middle with the runway ahead: a mesh and from how far away it
; is drawn, how far to the right and behind the edge of the apron, its heading, and its size to the right and up.
GROUP_MESH    = 0
GROUP_REACH   = 4
GROUP_X       = 8
GROUP_Z       = 12
GROUP_SCALE   = 16
GROUP_HIGH    = 20
GROUP_HEADING = 24
GROUP_SIZE    = 28
        .macro stands mesh, reach, right, behind, scale, high, heading
        .long \mesh
        .float \reach, \right, -\behind, \scale, \high
        .word \heading, 0
        .endm
        ; Pavement, which lies on the ground. Its depth is where others have their height, but negative.
        .macro paved wide, deep, behind
        .long apron_mesh
        .float 12000.0, 0.0, -\behind, \wide, -\deep
        .word 0, 0
        .endm
small_airport:
        paved 180.0, 72.0, 34.0
        stands tower, 12000.0, 71.0, 95.0, 0.7, 0.6, 0
        stands hangar, 9000.0, -71.0, 88.0, 0.8, 0.8, 0
        stands hangar, 9000.0, -44.0, 88.0, 0.8, 0.8, 0
        stands parked, 2600.0, -48.0, 43.0, 1.0, 1.0, $8000
        stands parked, 2600.0, -2.0, 43.0, 1.0, 1.0, $8000
        stands parked, 2600.0, 43.0, 43.0, 1.0, 1.0, $8000
        .long 0
medium_airport:
        paved 340.0, 112.0, 48.0
        stands tower, 12000.0, 134.0, 135.0, 1.0, 1.2, 0
        stands terminal, 14000.0, 16.0, 124.0, 0.6, 0.55, 0
        stands hangar, 9000.0, -134.0, 128.0, 1.3, 1.2, 0
        stands hangar, 9000.0, -83.0, 128.0, 1.3, 1.2, 0
        stands hangar, 9000.0, -32.0, 128.0, 1.3, 1.2, 0
        stands parked, 2600.0, -90.0, 68.0, 1.0, 1.0, $8000
        stands parked, 2600.0, -38.0, 68.0, 1.0, 1.0, $8000
        stands parked, 2600.0, 13.0, 68.0, 1.0, 1.0, $8000
        stands parked, 2600.0, 64.0, 68.0, 1.0, 1.0, $8000
        stands parked, 2600.0, 115.0, 68.0, 1.0, 1.0, $8000
        .long 0
large_airport:
        paved 1000.0, 180.0, 80.0
        stands tower, 14000.0, 378.0, 205.0, 1.5, 2.2, 0
        stands terminal, 14000.0, -270.0, 190.0, 1.6, 1.0, 0
        stands terminal, 14000.0, 0.0, 190.0, 1.6, 1.0, 0
        stands terminal, 14000.0, 270.0, 190.0, 1.6, 1.0, 0
        stands hangar, 9000.0, -414.0, 198.0, 1.3, 1.2, 0
        stands hangar, 9000.0, -477.0, 198.0, 1.3, 1.2, 0
        stands hangar, 9000.0, -540.0, 198.0, 1.3, 1.2, 0
        stands airliner, 4000.0, -252.0, 112.0, 1.0, 1.0, $8000
        stands airliner, 4000.0, -132.0, 112.0, 1.0, 1.0, $8000
        stands airliner, 4000.0, -12.0, 112.0, 1.0, 1.0, $8000
        stands airliner, 4000.0, 108.0, 112.0, 1.0, 1.0, $8000
        stands airliner, 4000.0, 228.0, 112.0, 1.0, 1.0, $8000
        stands airliner, 4000.0, 348.0, 112.0, 1.0, 1.0, $8000
        .long 0

; In: p4 and p6 = where the group is, from the plane, p0 = how far away that is, p1 = its look, p7 = the
; thing. Changes everything but p7.
draw_group:
        pushp p7
        stp  [group_away], p0
        ldp  p0, [p1 + LOOK_MESH]
        stp  [group_x], p4
        stp  [group_z], p6
        ldw  r8, [p7 + THING_HEADING]
        stw  [group_heading], r8
        movp p7, p0
@next:  ldp  p0, [p7 + GROUP_MESH]
        cmpp p0, #0
        jeq  @done
        ldp  p0, [group_away]
        ldp  p1, [p7 + GROUP_REACH]
        cmpf p0, p1
        jgts @skip
        call new_place
        ldw  r8, [group_heading]
        sin  p0, r8
        cos  p1, r8
        ldp  p2, [p7 + GROUP_X]
        ldp  p3, [p7 + GROUP_Z]
        movp p6, p2
        mulf p6, p1
        movp p4, p3
        mulf p4, p0
        addf p6, p4
        ldp  p4, [group_x]
        addf p6, p4
        stp  [p5 + PLACE_X], p6
        mulf p3, p1
        mulf p2, p0
        subf p3, p2
        ldp  p4, [group_z]
        addf p3, p4
        stp  [p5 + PLACE_Z], p3
        ldp  p0, [thing_height]
        stp  [p5 + PLACE_Y], p0
        ldp  p0, [p7 + GROUP_SCALE]
        stp  [p5 + PLACE_SCALE_X], p0
        stp  [p5 + PLACE_SCALE_Z], p0
        ldp  p0, [p7 + GROUP_HIGH]
        stp  [p5 + PLACE_SCALE_Y], p0
        cmpf p0, #0
        jges @stands
        negf p0
        stp  [p5 + PLACE_SCALE_Z], p0
        movf p0, #1
        stp  [p5 + PLACE_SCALE_Y], p0
        ldp  p0, [lift]
        mulf p0, #0.4
        ldp  p1, [thing_height]
        addf p0, p1
        stp  [p5 + PLACE_Y], p0
@stands:
        ldw  r0, [p7 + GROUP_HEADING]
        ldw  r1, [group_heading]
        add  r0, r1
        stw  [p5 + PLACE_ANGLE_Y], r0
        ldp  p0, [p7 + GROUP_MESH]
        ldp  p1, [group_away]
        call plain_from_far
        call add_mesh
@skip:  addp p7, #GROUP_SIZE
        jmp  @next
@done:  popp p7
        ret
; Six airliners in a row are a lot to draw, so far away they are simple ones.
; In: p0 = a mesh, p1 = how many meters away it is. Out: p0 = the mesh to draw.
plain_from_far:
        cmpp p0, #airliner
        jne  @same
        cmpf p1, #PLAIN_FROM
        jles @same
        movp p0, #airliner_far
@same:  ret
PLAIN_FROM = 900.0

        .var group_away, 4
        .var group_x, 4
        .var group_z, 4
        .var group_heading, 2

; In: p7 = the thing, p0 = the height of the ground there. Changes everything but p7.
draw_thing:
        stp  [thing_height], p0
        call from_plane
        movp p4, p0
        movp p6, p1
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p0, p0
        ldw  r2, [p7 + THING_KIND]
        mov  r3, #LOOK_SIZE
        mul  p1, r2, r3
        addp p1, #thing_looks
        ldp  p2, [p1 + LOOK_REACH]
        cmpf p0, p2
        jgts @done
        ldw  r4, [p7 + THING_KIND]
        cmp  r4, #FIRST_GROUP
        jgeu draw_group
        pushp p1
        call new_place
        popp p1
        stp  [p5 + PLACE_X], p4
        stp  [p5 + PLACE_Z], p6
        ldp  p0, [p1 + LOOK_LIFT]
        ldp  p2, [lift]
        mulf p0, p2
        ldp  p2, [thing_height]
        addf p0, p2
        stp  [p5 + PLACE_Y], p0
        ldw  r0, [p7 + THING_HEADING]
        stw  [p5 + PLACE_ANGLE_Y], r0
        ldp  p0, [p7 + THING_SCALE]
        stp  [p5 + PLACE_SCALE_X], p0
        ldp  p0, [p7 + THING_SCALE + 4]
        stp  [p5 + PLACE_SCALE_Y], p0
        ldp  p0, [p7 + THING_SCALE + 8]
        stp  [p5 + PLACE_SCALE_Z], p0
        ldp  p0, [p1 + LOOK_MESH]
        jmp  add_mesh
@done:  ret
        .var thing_height, 4

; ---- A runway ----

        .var strip_x, 4               ; its middle, from the plane
        .var strip_z, 4
        .var strip_sin, 4             ; of its heading
        .var strip_cos, 4
        .var strip_heading, 2
        .var strip_long, 4            ; half its length and width
        .var strip_wide, 4
        .var strip_ahead, 4           ; for the end that is drawn: how far it is from the middle
        .var end_long, 4              ; the length of the piece at each end

; In: p7 = its record. Changes everything.
draw_strip:
        call from_plane
        stp  [strip_x], p0
        stp  [strip_z], p1
        ldw  r8, [p7 + STRIP_HEADING]
        call turn_strip
        ldp  p0, [p7 + STRIP_LONG]
        stp  [strip_long], p0
        mulf p0, #0.8
        limit p0, 0.0, 330.0
        stp  [end_long], p0
        ldp  p0, [p7 + STRIP_WIDE]
        stp  [strip_wide], p0
        ; The middle, in pieces of up to 427 m, because the texture cannot repeat more often.
        ldp  p0, [strip_long]
        ldp  p1, [end_long]
        subf p0, p1
        movp p4, p0
        negf p4                       ; where the first piece starts
        mulf p0, #2
        movp p1, p0
        divf p1, #427
        ftoi p1, p1
        addp p1, #1
        movp p6, p1                   ; how many
        itof p1, p1
        divf p0, p1
        movp p5, p0                   ; how long each is
@piece: movp p0, p5
        mulf p0, #0.5
        addf p0, p4
        movf p1, #0
        ldp  p2, [strip_wide]
        addf p2, p2
        movp p3, p5
        pushp p5
        movp p5, #strip_mesh
        stp  [piece_mesh], p5
        movf p5, #1
        stp  [piece_lift], p5
        call put_piece
        call is_near
        jgts @far
        movp p0, #strip_marks
        ldw  r4, [port_class]
        test r4, r4
        jne  @marks
        movp p0, #small_strip_marks
@marks: call add_mesh
        jmp  @next
@far:   call simplify
@next:
        popp p5
        addf p4, p5
        subp p6, #1
        jne  @piece
        pushp p7
        call light_edges
        popp p7
        ; Both ends, seen by who lands there.
        movp p6, p7
        addp p6, #STRIP_NAMES
        call draw_end
        ldw  r8, [strip_heading]
        add  r8, #$8000
        call turn_strip
        addp p6, #4
        jmp  draw_end

; In: r8 = a heading. Changes p0.
turn_strip:
        stw  [strip_heading], r8
        sin  p0, r8
        stp  [strip_sin], p0
        cos  p0, r8
        stp  [strip_cos], p0
        ret

        .var piece_mesh, 4
        .var piece_lift, 4

; Is a piece of runway so close that one sees what is painted on it? Those marks are a mesh of their own in
; the same place, and 1 unit above it, which is a part of `lift` there.
; In: p5 = its place. Out: the flags, for `jgts` if it is far away. Changes p1 and p2.
is_near:
        ldp  p1, [p5 + PLACE_X]
        mulf p1, p1
        ldp  p2, [p5 + PLACE_Z]
        mulf p2, p2
        addf p1, p2
        cmpf p1, #MARKS_REACH * MARKS_REACH
        ret
MARKS_REACH = 2200.0                  ; meters from the plane

; Give the piece that was put last a mesh with only two triangles. Changes p1 and p2.
simplify:
        ldp  p2, [list_end]
        movp p1, #far_strip_mesh
        stp  [p2 + COMMAND_RECORD - COMMAND_SIZE], p1
        ret

; Put a mesh on the runway.
; In: p0 and p1 = how far it is ahead of the middle and to the right, p2 and p3 = its width and length,
; `piece_mesh` and `piece_lift`. Out: p5 = its place. Changes p0 to p3.
put_piece:
        pushp p4
        pushp p0
        call new_place
        popp p0
        stp  [p5 + PLACE_SCALE_X], p2
        stp  [p5 + PLACE_SCALE_Z], p3
        ldp  p2, [strip_sin]
        ldp  p3, [strip_cos]
        movp p4, p0
        mulf p4, p2
        mulf p0, p3
        mulf p3, p1
        addf p4, p3
        mulf p1, p2
        subf p0, p1
        ldp  p1, [strip_x]
        addf p4, p1
        stp  [p5 + PLACE_X], p4
        ldp  p1, [strip_z]
        addf p0, p1
        stp  [p5 + PLACE_Z], p0
        ldp  p0, [lift]
        movp p1, p0
        mulf p1, #0.4
        stp  [p5 + PLACE_SCALE_Y], p1
        ldp  p1, [piece_lift]
        mulf p0, p1
        ldp  p1, [port_height]
        addf p0, p1
        stp  [p5 + PLACE_Y], p0
        ldw  r0, [strip_heading]
        stw  [p5 + PLACE_ANGLE_Y], r0
        ldp  p0, [piece_mesh]
        popp p4
        jmp  add_mesh

; The end of a runway where one lands with the heading that is set now, with its number and its lamps.
; In: p6 = its name. Changes p0 to p5.
draw_end:
        movp p0, #strip_end_mesh
        stp  [piece_mesh], p0
        movf p0, #1
        stp  [piece_lift], p0
        ldp  p0, [end_long]
        movp p3, p0
        mulf p0, #0.5
        ldp  p1, [strip_long]
        subf p0, p1
        ldp  p2, [strip_wide]
        addf p2, p2
        movf p1, #0
        call put_piece
        call is_near
        jgts @far
        movp p0, #strip_end_marks
        ldw  r4, [port_class]
        test r4, r4
        jne  @marks
        movp p0, #small_end_marks
@marks: call add_mesh
        jmp  @lamps
@far:   call simplify
@lamps:
        ldp  p0, [port_away]
        cmpf p0, #12000
        jgts @done
        call draw_lamps
        ldp  p0, [port_away]
        cmpf p0, #5000
        jgts @done
        movf p0, #1.5
        stp  [piece_lift], p0
        ; The number: one digit in the middle, or two next to each other. A letter stands before them.
        ldb  r8, [p6]
        ldb  r9, [p6 + 1]
        cmp  r9, #'0'
        jltu @one
        cmp  r9, #'9'
        jgtu @one
        mov  r0, r8
        movf p1, #-5.5
        call @digit
        mov  r0, r9
        movf p1, #5.5
        call @digit
        ldb  r9, [p6 + 2]
        jmp  @letter
@one:   mov  r0, r8
        movf p1, #0
        call @digit
@letter:
        test r9, r9
        jeq  @done
        movp p0, #digit_l
        cmp  r9, #'L'
        jeq  @which
        movp p0, #digit_c
        cmp  r9, #'C'
        jeq  @which
        movp p0, #digit_r
@which: movf p1, #0
        movf p2, #64
        jmp  @glyph
@done:  ret
@digit: sub  r0, #'0'
        ext  p0, r0
        shlp p0, #2
        addp p0, #digit_meshes
        ldp  p0, [p0]
        movf p2, #88
; p0 = the mesh, p1 = how far it is to the right, p2 = how far from the end of the runway.
@glyph: stp  [piece_mesh], p0
        movp p0, p2
        ldp  p3, [strip_long]
        subf p0, p3
        ; Narrow runways have smaller numbers.
        ldp  p3, [strip_wide]
        mulf p3, #0.045
        limit p3, 0.4, 1.0
        mulf p1, p3
        movp p2, p3
        mulf p2, #10
        mulf p3, #20
        jmp  put_piece
digit_meshes:
        .long digit_0, digit_1, digit_2, digit_3, digit_4, digit_5, digit_6, digit_7, digit_8, digit_9

; In the dark and in fog there are lamps along both edges, one each 61 m, and fewer of them far away. Across
; its ends they are green for who comes in there, and red for who has the whole runway behind them.
EDGE_LAMPS  = 61.0

; Changes everything.
light_edges:
        ldw  r0, [lamps_on]
        test r0, r0
        jeq  @none
        ldp  p0, [port_away]
        cmpf p0, #NEAR_REACH
        jgts @none
        ldp  p6, [strip_long]
        negf p6
@next:  movp p0, p6
        ldp  p1, [strip_wide]
        addf p1, #2
        movp p7, #white_lamp
        call put_lamp
        ; How far away was that? The next one is farther off, the farther away it is.
        movp p7, p0
        movp p0, p6
        ldp  p1, [strip_wide]
        addf p1, #2
        negf p1
        pushp p7
        movp p7, #white_lamp
        call put_lamp
        popp p7
        movf p0, #EDGE_LAMPS
        cmpf p7, #1500
        jlts @step
        movf p0, #EDGE_LAMPS * 2
        cmpf p7, #4000
        jlts @step
        movf p0, #EDGE_LAMPS * 4
@step:  addf p6, p0
        ldp  p0, [strip_long]
        cmpf p6, p0
        jles @next
        ; Its ends.
        movf p0, #-1
        call @end
        movf p0, #1
; In: p0 = -1 for the end behind and 1 for the one ahead.
@end:   ldp  p6, [strip_long]
        addf p6, #3
        mulf p6, p0
        ; Is the camera past it?
        ldp  p1, [strip_x]
        ldp  p2, [strip_sin]
        mulf p1, p2
        ldp  p2, [strip_z]
        ldp  p3, [strip_cos]
        mulf p2, p3
        addf p1, p2
        addf p1, p6                   ; how far it is ahead of the plane, along the runway
        mulf p1, p0
        movp p7, #red_lamp
        cmpf p1, #0
        jgts @color
        movp p7, #green_lamp
@color: ldp  p5, [strip_wide]
        negf p5
@lamp:  movp p0, p6
        movp p1, p5
        pushp p5
        call put_lamp
        popp p5
        ldp  p0, [strip_wide]
        mulf p0, #0.3333
        addf p5, p0
        ldp  p0, [strip_wide]
        addf p0, #1
        cmpf p5, p0
        jles @lamp
@none:  ret

LAMP_PLACES = MOST_PLACES - 300      ; the rest is for what is drawn after the lamps

; In: p0 and p1 = how far it is ahead of the middle of the runway and to the right, p7 = its mesh.
; Out: p0 = how far away it is. Changes p1 to p5.
put_lamp:
        pushp p6
        ldp  p2, [strip_sin]
        ldp  p3, [strip_cos]
        movp p4, p0
        mulf p4, p2
        mulf p0, p3
        mulf p3, p1
        addf p4, p3
        mulf p1, p2
        subf p0, p1
        ldp  p1, [strip_x]
        addf p4, p1                   ; to the east
        ldp  p1, [strip_z]
        addf p0, p1
        movp p6, p0                   ; and to the north
        ; Behind the camera there is none.
        ldp  p2, [camera_ahead]
        mulf p2, p4
        ldp  p3, [camera_ahead + 8]
        mulf p3, p6
        addf p2, p3
        movp p0, p4
        mulf p0, p0
        movp p1, p6
        mulf p1, p1
        addf p0, p1
        sqrt p0, p0
        cmpf p2, #-20
        jlts @done
        ldp  p2, [next_place]
        cmpp p2, #places + LAMP_PLACES * PLACE_SIZE
        jgeu @done
        pushp p0
        call new_place
        stp  [p5 + PLACE_X], p4
        stp  [p5 + PLACE_Z], p6
        popp p0
        movp p1, p0
        mulf p1, #0.0045
        limit p1, 0.5, 40.0
        stp  [p5 + PLACE_SCALE_X], p1
        stp  [p5 + PLACE_SCALE_Y], p1
        stp  [p5 + PLACE_SCALE_Z], p1
        mulf p1, #0.5
        ldp  p2, [port_height]
        addf p1, p2
        ldp  p2, [lift]
        addf p1, p2
        stp  [p5 + PLACE_Y], p1
        pushp p0
        movp p0, p7
        ; One command draws all that follow each other and look the same.
        ldp  p2, [list_end]
        ldp  p1, [p2 + COMMAND_RECORD - COMMAND_SIZE]
        cmpp p1, p0
        jne  @first
        ldp  p1, [p2 + COMMAND_PLACES - COMMAND_SIZE]
        ldw  r8, [p2 + COMMAND_COUNT - COMMAND_SIZE]
        ext  p0, r8
        shlp p0, #5
        addp p1, p0
        cmpp p1, p5
        movp p0, p7
        jne  @first
        add  r8, #1
        stw  [p2 + COMMAND_COUNT - COMMAND_SIZE], r8
        jmp  @drawn
@first: call add_mesh
@drawn: popp p0
@done:  popp p6
        ret

; Four lamps on the left say how high one comes in: two red and two white is right, more red is too low,
; and more white too high.
draw_lamps:
        ldp  p4, [strip_wide]
        addf p4, #15
        negf p4                       ; the lamp next to the runway
        pushp p6
        movp p6, #lamp_slopes
@next:  movf p0, #300
        ldp  p1, [strip_long]
        subf p0, p1
        movp p1, p4
        movf p2, #1
        movf p3, #1
        pushp p5
        movp p5, #white_lamp
        stp  [piece_mesh], p5
        popp p5
        call put_piece
        ; Where is the camera from here?
        ldp  p0, [camera + CAMERA_X]
        ldp  p1, [p5 + PLACE_X]
        subf p0, p1
        ldp  p1, [camera + CAMERA_Z]
        ldp  p2, [p5 + PLACE_Z]
        subf p1, p2
        movp p2, p0
        ldp  p3, [strip_sin]
        mulf p2, p3
        ldp  p3, [strip_cos]
        mulf p3, p1
        addf p2, p3
        cmpf p2, #0
        jgts @behind                  ; they shine only toward who comes in
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p0, p0
        addf p0, #1
        ; Far away they are drawn larger than they are, or no pixel would show them.
        movp p1, p0
        mulf p1, #0.006
        limit p1, 0.7, 60.0
        stp  [p5 + PLACE_SCALE_X], p1
        stp  [p5 + PLACE_SCALE_Y], p1
        stp  [p5 + PLACE_SCALE_Z], p1
        ldp  p2, [p5 + PLACE_Y]
        ldp  p3, [camera + CAMERA_Y]
        subf p3, p2
        mulf p1, #0.4
        addf p1, p2
        stp  [p5 + PLACE_Y], p1
        divf p3, p0
        ldp  p1, [p6]
        cmpf p3, p1
        jgts @white
        ; The mesh is in the last command.
        ldp  p2, [list_end]
        movp p1, #red_lamp
        stp  [p2 + COMMAND_RECORD - COMMAND_SIZE], p1
@white: subf p4, #9
        addp p6, #4
        cmpp p6, #lamp_slopes + 16
        jne  @next
        popp p6
        ret
@behind:
        ldp  p2, [list_end]
        subp p2, #COMMAND_SIZE
        stp  [list_end], p2
        popp p6
        ret
; 3.5, 3.17, 2.83 and 2.5 degrees.
lamp_slopes: .float 0.0612, 0.0554, 0.0494, 0.0437

; ---- Trees and houses ----

SCENERY_REACH = 2500.0
SCENERY_RINGS = 6
MOST_SCENERY  = 100                   ; what is closest comes first
LEAST_SCENERY = 20
ENOUGH_SCENERY = 60                   ; the land gets finer again only when there is this much
FIRST_SCENERY = 30                    ; in a new place, where nobody knows yet how heavy a picture is
HEAVY         = 575                   ; lines for a picture, of the 640 that it has. Above that there is less
        .var scenery_most, 2          ; how many there are now
        .var scenery_left, 2
        .var scenery_ring, 2
        .var scenery_i, 2
        .var scenery_j, 2
        .var scenery_cell, 4          ; the column and the row
        .var scenery_x, 4             ; the southwest corner of the cell, from the plane
        .var scenery_z, 4
        .var scenery_wide, 4          ; meters across a cell
        .var scenery_dice, 2
        .var scenery_lines, 2

MOST_DETAIL  = 2.1                    ; how many times its half side away a chunk of land is split
LEAST_DETAIL = 1.3
FIRST_DETAIL = 1.7
FIRST_DARK_DETAIL = 1.45              ; with lamps to draw as well
        .var land_detail, 4

; Look at how long the last picture took. If it was too long, the next one has less scenery, and then
; coarser land. Changes r0, r4 and p1.
spare_time:
        ldw  r0, [scenery_most]
        ldp  p1, [land_detail]
        ldw  r4, [SCENE_TIME]
        cmp  r4, #HEAVY
        jgtu @fewer
        cmp  r0, #MOST_SCENERY
        jeq  @finer
        add  r0, #1
        cmp  r0, #ENOUGH_SCENERY
        jltu @done
@finer: cmp  r4, #HEAVY - 60
        jgtu @done
        addf p1, #0.01
        jmp  @done
@fewer: sub  r0, #8
        cmp  r0, #LEAST_SCENERY
        jges @done
        mov  r0, #LEAST_SCENERY
        subf p1, #0.05
@done:  stw  [scenery_most], r0
        limit p1, LEAST_DETAIL, MOST_DETAIL
        stp  [land_detail], p1
        ret

; What the kinds of land around the plane bring. It is always the same in the same place.
draw_scenery:
        ldp  p0, [above_ground]
        cmpf p0, #1500
        jgts @done
        ldw  r0, [scenery_most]
        stw  [scenery_left], r0
        ldp  p0, [across]
        mulf p0, #CELL_METERS
        stp  [scenery_wide], p0
        mov  r0, #0
        stw  [scenery_ring], r0
@ring:  ldw  r0, [scenery_ring]
        neg  r0
        stw  [scenery_j], r0
@row:   ldw  r0, [scenery_ring]
        neg  r0
        stw  [scenery_i], r0
@next:  call draw_scenery_cell
        ldw  r0, [scenery_left]
        test r0, r0
        jles @done
        ; Only the cells at the edge of the ring: whole rows at its ends, and two in each other row.
        ldw  r2, [scenery_ring]
        ldw  r1, [scenery_j]
        test r1, r1
        jges @plus
        neg  r1
@plus:  ldw  r0, [scenery_i]
        cmp  r0, r2
        jeq  @row_done
        add  r0, #1
        cmp  r1, r2
        jeq  @set
        mov  r0, r2
@set:   stw  [scenery_i], r0
        jmp  @next
@row_done:
        ldw  r0, [scenery_j]
        add  r0, #1
        stw  [scenery_j], r0
        cmp  r0, r2
        jles @row
        add  r2, #1
        stw  [scenery_ring], r2
        cmp  r2, #SCENERY_RINGS
        jles @ring
@done:  ret

draw_scenery_cell:
        ldw  r1, [lon + 2]
        ldw  r0, [scenery_i]
        add  r1, r0
        stw  [scenery_cell], r1
        mov  r0, #0
        ldp  p1, [lon]
        subp p0, p1
        itof p4, p0
        ldp  p0, [east_meters]
        mulf p4, p0
        stp  [scenery_x], p4
        ldw  r1, [lat + 2]
        ldw  r0, [scenery_j]
        add  r1, r0
        stw  [scenery_cell + 2], r1
        mov  r0, #0
        ldp  p1, [lat]
        subp p0, p1
        itof p5, p0
        mulf p5, #STEP_METERS
        stp  [scenery_z], p5
        ; Its middle, from the camera. Leave out what is behind it or far to the side.
        ldp  p0, [scenery_wide]
        mulf p0, #0.5
        addf p4, p0
        ldp  p0, [camera + CAMERA_X]
        subf p4, p0
        addf p5, #CELL_METERS / 2
        ldp  p0, [camera + CAMERA_Z]
        subf p5, p0
        ldp  p0, [camera_ahead]
        mulf p0, p4
        ldp  p1, [camera_ahead + 8]
        mulf p1, p5
        addf p0, p1
        cmpf p0, #-450
        jlts @done
        absf p0
        mulf p0, #0.64
        addf p0, #650
        ldp  p1, [camera_right]
        mulf p1, p4
        ldp  p2, [camera_right + 8]
        mulf p2, p5
        addf p1, p2
        absf p1
        cmpf p1, p0
        jgts @done
        ; What is there? Nothing stands in a cell that touches water or an airport.
        ldw  r0, [scenery_cell]
        ldw  r1, [scenery_cell + 2]
        call can_load
        jeq  @done                    ; this picture has made enough new land
        ldw  r0, [scenery_cell]
        ldw  r1, [scenery_cell + 2]
        call load_cell
        ldw  r2, [cell_kinds]
        test r2, r2
        jeq  @done
        cmp  r2, #AIRFIELD
        jeq  @done
        ldw  r3, [cell_kinds + 2]
        test r3, r3
        jeq  @done
        cmp  r3, #AIRFIELD
        jeq  @done
        ext  p7, r2
        shlp p7, #4
        addp p7, #land_kinds
        ldw  r0, [p7 + KIND_LINES]
        stw  [scenery_lines], r0
        ; Every cell has dice of its own, which always fall the same way.
        ldw  r0, [scenery_cell]
        mov  r1, #$9E35
        mul  p1, r0, r1
        ldw  r0, [scenery_cell + 2]
        mov  r1, #$6A09
        mul  p2, r0, r1
        xor  r2, r4
        xor  r2, #$3C6F
        stw  [scenery_dice], r2
        ldp  p6, [p7 + KIND_FIRST]
        ldw  r8, [p7 + KIND_COUNT]
        call scatter
        ldp  p6, [p7 + KIND_SECOND]
        ldw  r8, [p7 + KIND_MORE]
        jmp  scatter
@done:  ret

; Roll the dice. Out: r0 = 16 random bits. Changes p0 and p1.
roll:   ldw  r2, [scenery_dice]
        mov  r3, #25173
        mul  p1, r2, r3
        add  r2, #13849
        stw  [scenery_dice], r2
        mov  r0, r2
        ror  r0, #7
        ret

; In: p6 = a mesh, r8 = how many of it. Keeps p7. Changes the others.
scatter:
@next:  test r8, r8
        jeq  @done
        ldw  r0, [scenery_left]
        test r0, r0
        jeq  @done
        sub  r8, #1
        push r8
        call @put
        pop  r8
        jmp  @next
@put:   call roll
        ldw  r1, [scenery_lines]
        test r1, r1
        jeq  @anywhere
        and  r0, #$C0C0               ; in the blocks between streets
        or   r0, #$2020
@anywhere:
        mov  r1, r0
        shr  r1, #8
        and  r0, #255
        ext  p1, r1
        ext  p0, r0
        itof p0, p0
        itof p1, p1
        divf p0, #256
        divf p1, #256
        stp  [spot], p0
        stp  [spot + 4], p1
        ldp  p2, [scenery_wide]
        mulf p0, p2
        ldp  p2, [scenery_x]
        addf p0, p2
        stp  [spot + 8], p0
        mulf p1, #CELL_METERS
        ldp  p2, [scenery_z]
        addf p1, p2
        stp  [spot + 12], p1
        ; From the camera: is it close enough, and in the picture?
        ldp  p2, [camera + CAMERA_X]
        subf p0, p2
        ldp  p2, [camera + CAMERA_Z]
        subf p1, p2
        ldp  p2, [camera_ahead]
        mulf p2, p0
        ldp  p3, [camera_ahead + 8]
        mulf p3, p1
        addf p2, p3
        cmpf p2, #-60
        jlts @done
        cmpf p2, #SCENERY_REACH
        jgts @done
        movp p5, p2
        ldp  p3, [camera_right]
        mulf p3, p0
        ldp  p4, [camera_right + 8]
        mulf p4, p1
        addf p3, p4
        absf p3
        absf p2
        mulf p2, #0.64
        addf p2, #90
        cmpf p3, p2
        jgts @done
        ; It grows out of the ground at the edge, instead of being there all at once.
        negf p5
        addf p5, #SCENERY_REACH
        mulf p5, #0.002
        limit p5, 0.05, 1.0
        movp p4, p5
        call new_place
        stp  [p5 + PLACE_SCALE_Y], p4
        ldp  p0, [spot + 8]
        stp  [p5 + PLACE_X], p0
        ldp  p0, [spot + 12]
        stp  [p5 + PLACE_Z], p0
        ldp  p0, [spot]
        ldp  p1, [spot + 4]
        call height_in_cell
        subf p0, #0.4
        stp  [p5 + PLACE_Y], p0
        call roll
        ldw  r1, [scenery_lines]
        test r1, r1
        jeq  @turned
        and  r0, #$C000
@turned:
        stw  [p5 + PLACE_ANGLE_Y], r0
        ldw  r0, [scenery_left]
        sub  r0, #1
        stw  [scenery_left], r0
        movp p0, p6
        jmp  add_mesh
@done:  ret
        .var spot, 16
