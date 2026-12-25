; The dials of the small planes, the numbers in the outside view, and everything else that moves over the
; picture. All of it goes into `show` and comes on the screen together with the picture it belongs to.

ONE_X   = 28                          ; the middles of the dials in the panel
TWO_X   = 79
THREE_X = 130
FOUR_X  = 181
ROW1_Y  = PANEL_TOP + 28
ROW2_Y  = PANEL_TOP + 78

DEGREE  = 65536.0 / 360

SIGN_CARD    = 0
SIGN_NOSE    = 1
SIGN_WINGS   = 2
SIGN_TURN    = 3
SIGN_BALL    = 4
SIGN_SPEED   = 5
SIGN_SHORT   = 6
SIGN_LONG    = 7
SIGN_CLIMB   = 8
SIGN_RPM     = 9
SIGN_POWER   = 10
SIGN_FLAPS   = 11
SIGN_TRIM    = 12
PANEL_SIGNS  = 13
SIGN_GOAL    = 13                     ; these two only if there is a goal
SIGN_WAY     = 14

STILL = MODE_DIRECT | SPRITE_LAYER2
TURNS = MODE_DIRECT | SPRITE_LAYER2 | MODE_TRANSFORM

panel_signs:
        sign CARD_AT, TWO_X - 21, ROW2_Y - 21, 43, 43, TURNS
        sign NOSE_AT, TWO_X - 21, ROW2_Y - 21, 43, 43, STILL
        sign WINGS_AT, TWO_X - 21, ROW1_Y - 21, 43, 43, STILL
        sign TURN_AT, ONE_X - 21, ROW2_Y - 23, 43, 43, TURNS
        sign BALL_AT, ONE_X - 2, ROW2_Y + 12, 5, 5, STILL
        sign LONG_AT, ONE_X - 4, ROW1_Y - 21, 9, 43, TURNS
        sign SHORT_AT, THREE_X - 4, ROW1_Y - 21, 9, 43, TURNS
        sign LONG_AT, THREE_X - 4, ROW1_Y - 21, 9, 43, TURNS
        sign LONG_AT, THREE_X - 4, ROW2_Y - 21, 9, 43, TURNS
        sign LONG_AT, FOUR_X - 4, ROW2_Y - 21, 9, 43, TURNS
        sign KNOB_AT, 223, 0, 12, 5, STILL
        sign KNOB_AT, 253, 0, 12, 5, STILL
        sign KNOB_AT, 285, 0, 12, 5, STILL

SHOW_SPRITES = show + SHOW_SIGNS
        .var ball_place, 4            ; where the ball in its tube is
        .var climb_shown, 4           ; meters a second, as its slow dial shows them
        .var knots, 4                 ; as the dial shows them

; Work out how the sky and the signs go with the picture. The last part of `make_picture`.
make_signs:
        call place_signs
        jmp  mark_goal

place_signs:
        ; The horizon: how far it is below the middle of the picture.
        ldp  p0, [camera_ahead]
        mulf p0, p0
        ldp  p1, [camera_ahead + 8]
        mulf p1, p1
        addf p0, p1
        sqrt p1, p0
        addf p1, #0.001
        ldp  p0, [camera_ahead + 4]
        divf p0, p1
        mulf p0, #-ZOOM
        limit p0, -500.0, 500.0
        addf p0, #SKY_ROWS / 2
        mulf p0, #65536
        ftoi p0, p0
        stp  [show + SHOW_SKY_Y], p0
        ldw  r0, [camera + CAMERA_ANGLE_Z]
        neg  r0
        stw  [show + SHOW_ANGLE], r0
        ldw  r0, [camera + CAMERA_CENTER_Y]
        stw  [show + SHOW_CENTER], r0
        ; What is in front of it?
        call read_dials
        ldw  r0, [panel_shown]
        test r0, r0
        jne  move_dials
        mov  r0, #FRONT_STRIP
        stw  [show + SHOW_FRONT], r0
        fill_bytes 0, SHOW_SPRITES, SIGNS * SPRITE_SIZE
        ldw  r0, [logo_shown]
        test r0, r0
        jeq  @done
        copy_bytes logo_sign, SHOW_SPRITES, SPRITE_SIZE
@done:  ret
logo_sign:
        sign LOGO_AT, 32, 14, width(logo), height(logo), MODE_DIRECT | SPRITE_LAYER3
        .var logo_shown, 2

; What the dials feel, some of them slowly.
read_dials:
        ldp  p0, [density]
        sqrt p0, p0
        ldp  p1, [air_speed]
        mulf p0, p1
        mulf p0, #1.94384             ; knots
        ease knots, 0.4
        ldp  p0, [speed_y]
        ease climb_shown, 0.12
        ; The ball rolls to where the seat pushes it.
        ldp  p0, [air_side]
        mulf p0, #-60
        limit p0, -8.0, 8.0
        ease ball_place, 0.15
        ret

        ; Turn a hand. In: p0 = degrees.
        .macro turn_sign number
        mulf p0, #DEGREE
        ftoi p0, p0
        stw  [SHOW_SPRITES + \number * SPRITE_SIZE + SPRITE_ANGLE], r0
        .endm

move_dials:
        mov  r0, #FRONT_PANEL
        stw  [show + SHOW_FRONT], r0
        fill_bytes 0, SHOW_SPRITES, SIGNS * SPRITE_SIZE
        copy_bytes panel_signs, SHOW_SPRITES, PANEL_SIGNS * SPRITE_SIZE
        ; Speed: 2 degrees for each knot.
        ldp  p0, [knots]
        limit p0, 0.0, 176.0
        mulf p0, #2
        turn_sign SIGN_SPEED
        ; Height: a turn is 1,000 feet for one hand and 10,000 for the other.
        ldp  p4, [plane_y]
        mulf p4, #1 / FOOT
        limit p4, -900.0, 60000.0
        movp p0, p4
        mulf p0, #0.36
        turn_sign SIGN_LONG
        movp p0, p4
        mulf p0, #0.036
        turn_sign SIGN_SHORT
        ; Climb: 8.5 degrees for each 100 feet a minute.
        ldp  p0, [climb_shown]
        mulf p0, #60 / FOOT * 0.085
        limit p0, -172.0, 172.0
        subf p0, #90
        turn_sign SIGN_CLIMB
        ldp  p0, [rpm]
        mulf p0, #0.1
        subf p0, #175
        turn_sign SIGN_RPM
        ; The card turns against the plane, and shows magnetic north.
        call magnetic_heading
        neg  r0
        stw  [SHOW_SPRITES + SIGN_CARD * SPRITE_SIZE + SPRITE_ANGLE], r0
        ; Its little plane leans 20 degrees for a turn of 3 degrees a second.
        ldp  p0, [spin_yaw]
        ldp  p1, [body_up + 4]
        mulf p0, p1
        ldp  p1, [spin_pitch]
        ldp  p2, [body_right + 4]
        mulf p1, p2
        subf p0, p1
        mulf p0, #57.296 * 20 / 3
        limit p0, -40.0, 40.0
        turn_sign SIGN_TURN
        ldp  p0, [ball_place]
        ftoi p0, p0
        add  r0, #ONE_X - 2
        stw  [SHOW_SPRITES + SIGN_BALL * SPRITE_SIZE + SPRITE_X], r0
        ; The levers.
        ldp  p0, [throttle]
        mulf p0, #-31
        addf p0, #PANEL_TOP + 94.5
        ftoi p0, p0
        stw  [SHOW_SPRITES + SIGN_POWER * SPRITE_SIZE + SPRITE_Y], r0
        ldp  p0, [flap_lever]
        mulf p0, #30
        addf p0, #PANEL_TOP + 63.5
        ftoi p0, p0
        stw  [SHOW_SPRITES + SIGN_FLAPS * SPRITE_SIZE + SPRITE_Y], r0
        ldp  p0, [trim]
        mulf p0, #15
        addf p0, #PANEL_TOP + 79.0
        ftoi p0, p0
        stw  [SHOW_SPRITES + SIGN_TRIM * SPRITE_SIZE + SPRITE_Y], r0
        jmp  place_needles

; Out: r0 = where the nose points from magnetic north. Changes p1.
magnetic_heading:
        ldp  p1, [near_ports + NEAR_PORT]
        cmpp p1, #0
        jeq  @far                     ; far from any airport it stays what it was
        ldw  r1, [p1 + AIRPORT_NORTH]
        stw  [north_here], r1
@far:   ldw  r1, [north_here]
        ldw  r0, [plane_angles + 2]
        sub  r0, r1
        ret
        .var north_here, 2            ; magnetic north, from true north

; ---- Numbers and words ----

        ; Show a floating-point number in p0.
        .macro number where, digits
        movp p1, #\where
        mov  r8, #\digits
        call print_float
        .endm

NOWHERE = 0
ON_PANEL = 1
ON_STRIP = 2
        .var readout, 2               ; where the numbers are now
PANEL_LINE = TEXT + (19 * 64 + 21) * 4
STRIP_LINE = TEXT + (26 * 64 + 1) * 4

; Show the numbers of the flight, in the panel or in the strip of the outside view.
show_numbers:
        mov  r8, #ON_STRIP
        ldw  r0, [panel_shown]
        test r0, r0
        jeq  @where
        mov  r8, #ON_PANEL
@where: ldw  r0, [readout]
        cmp  r0, r8
        jeq  @same
        stw  [readout], r8
        call clear_numbers
        ldw  r8, [readout]
        cmp  r8, #ON_PANEL
        jeq  @panel
        print_at strip_words, 1, 26, GREEN_TEXT
        print_at flaps_word, 27, 28, GREEN_TEXT
        jmp  @same
@panel: print_at panel_words, 21, 21, GREEN_TEXT
@same:  ldw  r8, [readout]
        cmp  r8, #ON_PANEL
        jeq  @in_panel
        ; Two lines with a free one between them, as everywhere: the letters fill their tiles.
        ldp  p0, [knots]
        number STRIP_LINE + 3 * 4, 3
        ldp  p0, [plane_y]
        mulf p0, #1 / FOOT
        number STRIP_LINE + 11 * 4, 5
        call heading_degrees
        number STRIP_LINE + 22 * 4, 3
        ldp  p0, [throttle]
        mulf p0, #100
        number STRIP_LINE + 31 * 4, 3
        movp p7, #STRIP_LINE + 128 * 4
        call show_nearest
        ldp  p0, [flaps]
        mulf p0, #30
        number STRIP_LINE + (128 + 31) * 4, 3
        ret
@in_panel:
        movp p7, #PANEL_LINE
        call show_nearest
        ldp  p0, [above_ground]
        ldp  p1, [plane]
        ldp  p1, [p1 + P_LEGS]
        ldp  p1, [p1 + LEG_PLACE + 4]
        addf p0, p1
        mulf p0, #1 / FOOT
        limit p0, 0.0, 99999.0
        number PANEL_LINE + (128 + 4) * 4, 5
        call heading_degrees
        number PANEL_LINE + (128 + 14) * 4, 3
        ret
strip_words: .byte "KT      FT        HDG      PWR", 0
panel_words: .byte "GND       HDG", 0
flaps_word: .byte "FLAP", 0

; Remove them. Changes p0.
clear_numbers:
        fill_bytes 0, TEXT + 19 * 64 * 4, 11 * 64 * 4
        ret

; Out: p0 = the magnetic heading in degrees, from 1 to 360. Changes p1.
heading_degrees:
        call magnetic_heading
; In: r0 = an angle. Out: p0 = the same from 1 to 360 degrees.
degrees_of:
        ext  p0, r0
        itof p0, p0
        divf p0, #DEGREE
        addf p0, #0.5
        cmpf p0, #1
        jges @done
        addf p0, #360
@done:  ret

nothing_near: .byte "NO AIRPORT CLOSE ", 0

; The way to the airport that was chosen on the map, along the shortest line on the round Earth.
; In: p6 = its record, p7 = where it goes. Changes p0 to p6.
show_goal:
        movp p0, p6
        addp p0, #AIRPORT_CODE
        movp p1, p7
        mov  r4, #GREEN_TEXT
        call print
        ldp  p0, [goal_away]
        call show_miles
        ldw  r0, [goal_way]
        ldw  r1, [p6 + AIRPORT_NORTH]
        sub  r0, r1
        jmp  show_bearing

; Where is the goal? In: p6 = its record. Changes p0 to p5 and p7.
find_goal:
        ldw  r8, [lat + 2]
        ldw  r9, [p6 + AIRPORT_LAT + 2]
        ldp  p0, [p6 + AIRPORT_LON]
        ldp  p1, [lon]
        subp p0, p1
        mov  r10, r1                  ; how far around
        sin  p0, r10
        cos  p1, r9
        mulf p0, p1                   ; to the east
        cos  p2, r8
        sin  p3, r9
        mulf p2, p3
        sin  p3, r8
        mulf p3, p1
        cos  p7, r10
        mulf p3, p7
        subf p2, p3                   ; and to the north
        atan2 r11, p0, p2
        ; How long is that, as an angle?
        mulf p0, p0
        mulf p2, p2
        addf p0, p2
        sqrt p0, p0
        sin  p2, r8
        sin  p3, r9
        mulf p2, p3
        cos  p3, r8
        mulf p3, p1
        mulf p3, p7
        addf p2, p3
        atan2 r9, p0, p2
        stw  [goal_way], r11
        ext  p0, r9
        itof p0, p0
        mulf p0, #CELL_METERS
        ; That is only good to 600 m, so close by the map is flat.
        cmpf p0, #100000
        jges @far
        movp p7, p6
        call from_plane
        atan2 r11, p0, p1
        stw  [goal_way], r11
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p0, p0
@far:   stp  [goal_away], p0
        ret
        .var goal_way, 2              ; the heading to it, from true north
        .var goal_away, 4             ; and how many meters it is
        .var mark_way, 2              ; the same for what the green mark is over,
        .var mark_away, 4
        .var mark_high, 4             ; and its height over the sea in meters

; The mark over the goal, or at the side where it is. The compass has one too. Changes everything.
mark_goal:
        ldp  p6, [goal]
        cmpp p6, #0
        jeq  @way
        call find_goal
        ldp  p0, [goal_away]
        stp  [mark_away], p0
        ldw  r0, [goal_way]
        stw  [mark_way], r0
        ldw  r8, [p6 + AIRPORT_FEET]
        exts p1, r8
        itof p1, p1
        mulf p1, #FOOT
        stp  [mark_high], p1
@way:   ; What a controller has said comes before that.
        ldw  r0, [path_count]
        test r0, r0
        jne  @path
        cmpp p6, #0
        jeq  @done
        jmp  @mark
@path:  call path_point
        call from_plane
        atan2 r8, p0, p1
        stw  [mark_way], r8
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p0, p0
        stp  [mark_away], p0
        ldp  p0, [p7 + PATH_HIGH]
        stp  [mark_high], p0
@mark:  copy_bytes goal_signs, SHOW_SPRITES + SIGN_GOAL * SPRITE_SIZE, 2 * SPRITE_SIZE
        ldw  r0, [mark_way]
        ldw  r1, [plane_angles + 2]
        sub  r0, r1
        stw  [SHOW_SPRITES + SIGN_WAY * SPRITE_SIZE + SPRITE_ANGLE], r0
        ldw  r0, [panel_shown]
        test r0, r0
        jne  @compass
        stw  [SHOW_SPRITES + SIGN_WAY * SPRITE_SIZE + SPRITE_MODE], r0
@compass:
        ; Which way is it from the camera?
        ldp  p1, [mark_high]
        ldp  p2, [camera + CAMERA_Y]
        subf p1, p2
        ldp  p2, [mark_away]
        addf p2, #1
        divf p1, p2
        limit p1, -20.0, 1.0
        ldw  r8, [mark_way]
        sin  p0, r8
        cos  p2, r8
        along p3, camera_right
        along p4, camera_up
        along p5, camera_ahead
        cmpf p5, #0.1
        jles @side
        movp p0, p3
        divf p0, p5
        mulf p0, #ZOOM
        movp p1, p0
        absf p1
        cmpf p1, #SCREEN_WIDTH / 2 - 10
        jgts @side
        addf p0, #SCREEN_WIDTH / 2 - 6
        ftoi p0, p0
        stw  [SHOW_SPRITES + SIGN_GOAL * SPRITE_SIZE + SPRITE_X], r0
        ; Its tip is a little above the airport.
        divf p4, p5
        mulf p4, #-ZOOM
        limit p4, -500.0, 500.0
        ldw  r0, [camera + CAMERA_CENTER_Y]
        ext  p0, r0
        itof p0, p0
        addf p0, p4
        subf p0, #16
        movp p1, p0
        movf p0, #SCREEN_HEIGHT - 48
        ldw  r8, [panel_shown]
        test r8, r8
        jeq  @low
        movf p0, #PANEL_TOP - 16
@low:   cmpf p1, p0
        jgts @high
        movp p0, p1
@high:  limit p0, 36.0, 239.0
        ftoi p0, p0
        jmp  @put
@side:  ; It is not in the picture, so point to where to turn.
        mov  r1, #SCREEN_WIDTH - 16
        mov  r2, #-$4000
        cmpf p3, #0
        jges @right
        mov  r1, #3
        mov  r2, #$4000
@right: stw  [SHOW_SPRITES + SIGN_GOAL * SPRITE_SIZE + SPRITE_X], r1
        stw  [SHOW_SPRITES + SIGN_GOAL * SPRITE_SIZE + SPRITE_ANGLE], r2
        ldw  r0, [camera + CAMERA_CENTER_Y]
        sub  r0, #6
@put:   stw  [SHOW_SPRITES + SIGN_GOAL * SPRITE_SIZE + SPRITE_Y], r0
@done:  ret
goal_signs:
        sign MARK_AT, 0, 0, 13, 13, TURNS
        sign WAY_AT, TWO_X - 21, ROW2_Y - 21, 43, 43, TURNS

; Which airport is the closest, how far away in nautical miles, and where from here.
; In: p7 = where it goes. Changes p0 to p6.
show_nearest:
        ldp  p6, [goal]
        cmpp p6, #0
        jne  show_goal
        ldp  p6, [near_ports + NEAR_PORT]
        cmpp p6, #0
        jne  @there
        movp p0, #nothing_near
        movp p1, p7
        mov  r4, #GOLD_TEXT
        jmp  print
@there: movp p0, p6
        addp p0, #AIRPORT_CODE
        movp p1, p7
        mov  r4, #GOLD_TEXT
        call print
        ldp  p0, [near_ports + NEAR_AWAY]
        call show_miles
        ldp  p0, [near_ports + NEAR_X]
        ldp  p1, [near_ports + NEAR_Z]
        atan2 r0, p0, p1
        ldw  r1, [p6 + AIRPORT_NORTH]
        sub  r0, r1
; In: r0 = a heading, p7 = where the line begins.
show_bearing:
        call degrees_of
        movp p1, p7
        addp p1, #14 * 4
        mov  r8, #3
        jmp  print_float

; In: p0 = meters, p7 = where the line begins. Changes p0 to p5.
show_miles:
        cmpf p0, #1849000
        jlts @tenths
        divf p0, #1852
        movp p1, p7
        addp p1, #5 * 4
        mov  r8, #5
        jmp  print_float
@tenths:
        mulf p0, #10.0 / 1852
        limit p0, 0.0, 9999.0
        ftoi p0, p0
        mov  r4, #10
        mod  r5, p0, r4
        div  p0, p0, r4
        push r5
        movp p1, p7
        addp p1, #5 * 4
        mov  r8, #3
        call print_value
        ; A point and a tenth.
        mov  r6, #'.'
        mov  r7, #WHITE_TEXT
        stp  [p7 + 8 * 4], p3
        pop  r6
        add  r6, #'0'
        stp  [p7 + 9 * 4], p3
        ret

; In: p0 = a floating-point number, p1 = where it goes in the map, r8 = how many digits.
print_float:
        ftoi p0, p0
; The same for a whole number, with blanks before it. Below 0 it has a minus. Changes p0 to p3, r8 and r9.
print_value:
        mov  r10, #0
        cmpp p0, #0
        jges @plus
        negp p0
        mov  r10, #1
@plus:  ext  p3, r8
        shlp p3, #2
        addp p1, p3
        mov  r9, #10
        mov  r7, #WHITE_TEXT
@digit: mod  r6, p0, r9
        div  p0, p0, r9
        add  r6, #'0'
        subp p1, #4
        stp  [p1], p3
        sub  r8, #1
        jeq  @done
        cmpp p0, #0
        jne  @digit
        ; Blanks, and the sign.
        mov  r6, #'-'
        test r10, r10
        jne  @fill
@blank: mov  r6, #0
@fill:  subp p1, #4
        stp  [p1], p3
        sub  r8, #1
        jne  @blank
@done:  ret
