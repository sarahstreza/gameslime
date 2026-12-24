; Floors and ceilings that go into the distance, seen by a camera that can turn and tilt.
;
; Set the variables below, then call `fill_floor` with a table of SCREEN_HEIGHT records of
; LINE_RECORD_SIZE bytes. It fills the table for a layer of MODE_LINES, and says which lines of the
; screen show the floor. Leave out the others with the layer's CUT_TOP and CUT_BOTTOM.
;
; It takes about 160 cycles for each line that shows the floor, and 40 for each other line.

; Floating-point numbers. One unit is a pixel of the layer. The layer's columns and rows must fit in
; 16.16 fixed point, so keep the position and the distance below about 10,000.
        .var floor_x, 4               ; where the camera is
        .var floor_y, 4
        .var floor_height, 4          ; how high it is above the floor; below 0 for a ceiling
        .var floor_far, 4             ; how far it can see
; Angles, of which 65,536 are a full turn.
        .var floor_heading, 2         ; 0 looks up the layer, and $4000 to its right
        .var floor_tilt, 2            ; how far the camera looks down

; The distance from the eye to the screen, in pixels. A smaller number shows more at the sides.
FLOOR_LENS = 220.0
; From the middle of the screen to the middle of its first pixel.
FLOOR_LEFT = 0.5 - SCREEN_WIDTH / 2.0
FLOOR_TOP  = 0.5 - SCREEN_HEIGHT / 2.0

; What stays the same on every line. The first four are in 65,536ths of a pixel.
        .var floor_sin, 4             ; of the heading
        .var floor_cos, 4
        .var floor_from_x, 4
        .var floor_from_y, 4
        .var floor_most, 4            ; the largest scale, for the farthest line
        .var floor_ahead_step, 4
        .var floor_down_step, 4
        .var floor_table, 4
        .var floor_end, 4
        .var floor_first, 4           ; the first record that was filled
        .var floor_last, 4            ; the one after the last

; In: p0 = the table.
; Out: r0 = the first line that shows the floor, r1 = the one after the last. Both are 0 if none does.
; Changes: every register.
fill_floor:
        stp  [floor_table], p0
        movp p7, p0
        addp p0, #SCREEN_HEIGHT * LINE_RECORD_SIZE
        stp  [floor_end], p0
        movp p0, #0
        stp  [floor_first], p0
        ldw  r0, [floor_heading]
        sin  p1, r0
        mulf p1, #65536
        stp  [floor_sin], p1
        cos  p1, r0
        mulf p1, #65536
        stp  [floor_cos], p1
        ldp  p1, [floor_x]
        mulf p1, #65536
        stp  [floor_from_x], p1
        ldp  p1, [floor_y]
        mulf p1, #65536
        stp  [floor_from_y], p1
        ldp  p1, [floor_far]
        divf p1, #FLOOR_LENS
        stp  [floor_most], p1
        ; The camera sees a line that is y below the middle of the screen in this direction:
        ;   ahead = lens * cos tilt - y * sin tilt      (p4)
        ;   down  = lens * sin tilt + y * cos tilt      (p5)
        ldw  r0, [floor_tilt]
        sin  p1, r0
        cos  p2, r0
        stp  [floor_down_step], p2
        movp p4, p2
        mulf p4, #FLOOR_LENS
        movp p5, p1
        mulf p5, #FLOOR_LENS
        mulf p2, #FLOOR_TOP
        addf p5, p2
        negf p1
        stp  [floor_ahead_step], p1
        mulf p1, #FLOOR_TOP
        addf p4, p1

@line:  ; The scale: how many pixels of the floor one pixel of the screen covers.
        cmpf p5, #0
        jeq  @next
        ldp  p0, [floor_height]
        divf p0, p5
        jles @next                    ; the floor is behind the camera
        ldp  p1, [floor_most]
        cmpf p0, p1
        jgts @next
        ldp  p1, [floor_first]
        cmpp p1, #0
        jne  @fill
        stp  [floor_first], p7
@fill:  movp p1, p0
        mulf p1, p4                   ; how far ahead of the camera this line is
        ldp  p2, [floor_cos]
        movp p3, p2
        mulf p3, p0
        mulf p2, p1
        ldp  p6, [floor_sin]
        mulf p0, p6
        mulf p1, p6
        floor p6, p3
        stp  [p7+LINE_DU], p6
        floor p6, p0
        stp  [p7+LINE_DV], p6
        mulf p3, #FLOOR_LEFT
        addf p3, p1
        ldp  p1, [floor_from_x]
        addf p3, p1
        floor p3, p3
        stp  [p7+LINE_U], p3
        mulf p0, #FLOOR_LEFT
        subf p0, p2
        ldp  p1, [floor_from_y]
        addf p0, p1
        floor p0, p0
        stp  [p7+LINE_V], p0
        movp p0, p7
        addp p0, #LINE_RECORD_SIZE
        stp  [floor_last], p0
@next:  ldp  p0, [floor_ahead_step]
        addf p4, p0
        ldp  p0, [floor_down_step]
        addf p5, p0
        addp p7, #LINE_RECORD_SIZE
        ldp  p0, [floor_end]
        cmpp p7, p0
        jne  @line

        ldp  p0, [floor_first]
        cmpp p0, #0
        jeq  @none
        ldp  p1, [floor_table]
        subp p0, p1
        shrp p0, #4                   ; 16 bytes in each record
        ldp  p2, [floor_last]
        subp p2, p1
        shrp p2, #4
        mov  r1, r4
@none:  ret
