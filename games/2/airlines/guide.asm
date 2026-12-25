; The instruments that lead without a view of the ground, and the autopilot that follows them.
;
; There are two kinds of stations to receive, and one of them at a time. A beacon only says in which
; direction it is and how far away. A beam leads down to the start of a runway: it says how far the plane is
; beside the middle line and above the glide path.

; ---- What is received ----

        .var nav, NAV_SIZE            ; the station: these four fields
NAV_KIND  = 0
NAV_END   = 2                         ; for a beam: 0 or 4, for the end where one lands
NAV_PLACE = 4                         ; the record of the beacon or the runway
NAV_PORT  = 8                         ; for a beam: the airport
NAV_SIZE  = 12
NAV_OFF    = 0
NAV_BEACON = 1
NAV_BEAM   = 2

BEACON_LON  = 0
BEACON_LAT  = 4
BEACON_TUNE = 8                       ; in steps of 5 kHz
BEACON_CODE = 10
BEACON_NAME = 14
BEACON_SIZE = 32
BEACON_COUNT = 6                      ; how many a pack has
BEACON_LIST  = 8

        .var nav_way, 2               ; the heading to the beacon, or that of a landing, from true north
        .var nav_away, 4              ; meters to the beacon
        .var beam_seen, 2             ; 1 while the plane is where the beam can be received
        .var beam_aside, 4            ; meters to the right of the middle line,
        .var beam_before, 4           ; and before the start of the runway
        .var beam_off, 4              ; how far to the right it is, as an angle in radians
        .var path_height, 4            ; the height of the glide path here, in meters over the sea,
        .var glide_off, 4             ; and how far above it the plane is, as an angle

BEAM_REACH = 45000.0                  ; meters
BEAM_FULL  = 0.0436                   ; the needle is at its end: 2.5 degrees
GLIDE_FULL = 0.0122                   ; and this one: 0.7 degrees

; Where is the plane from there? Changes everything.
measure_nav:
        mov  r0, #0
        stw  [beam_seen], r0
        ldw  r0, [nav + NAV_KIND]
        test r0, r0
        jeq  @done
        ldp  p7, [nav + NAV_PLACE]
        cmp  r0, #NAV_BEAM
        jeq  @beam
        call from_plane
        atan2 r8, p0, p1
        stw  [nav_way], r8
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p0, p0
        stp  [nav_away], p0
@done:  ret
@beam:  ldw  r8, [nav + NAV_END]
        call from_strip
        stw  [nav_way], r9
        stp  [beam_aside], p1
        stp  [beam_before], p2
        ; The beam comes from the far end, and spreads from there.
        movp p4, p2
        addf p4, p3
        addf p4, p3
        addf p4, #300
        cmpf p4, #300
        jles @done
        movp p5, p1
        divf p5, p4
        stp  [beam_off], p5
        ; It reaches far, but not to the sides.
        cmpf p2, #BEAM_REACH
        jgts @done
        absf p5
        cmpf p5, #0.6
        jgts @done
        mov  r0, #1
        stw  [beam_seen], r0
        ; The glide path goes up from where one touches down.
        addf p2, #AIM_POINT
        limit p2, 100.0, 60000.0
        movp p0, p2
        mulf p0, #GLIDE
        ldp  p7, [nav + NAV_PORT]
        ldw  r8, [p7 + AIRPORT_FEET]
        exts p3, r8
        itof p3, p3
        mulf p3, #FOOT
        addf p0, p3
        stp  [path_height], p0
        ldp  p1, [plane_y]
        subf p1, p0
        divf p1, p2
        stp  [glide_off], p1
        ret

; In: p7 = a runway, r8 = the end where one lands: 0 or 4. Out: r9 = the heading of a landing, p1 = how many meters
; the plane is to the right of the middle line, p2 = and before the start, p3 = half the length. Changes p0 and p4 to p6.
from_strip:
        call from_plane
        ldw  r9, [p7 + STRIP_HEADING]
        test r8, r8
        jeq  @first
        add  r9, #$8000
@first: sin  p5, r9
        cos  p6, r9
        movp p2, p0
        mulf p2, p5
        movp p3, p1
        mulf p3, p6
        addf p2, p3                   ; how far ahead the middle of the runway is
        mulf p0, p6
        mulf p1, p5
        subf p1, p0
        ldp  p3, [p7 + STRIP_LONG]
        subf p2, p3
        ret

; ---- What can be received here ----

MOST_NAVS   = 12
MOST_CLOSE_BEACONS = 5
BEACON_REACH = 150000.0
        .var navs, MOST_NAVS * NAV_SIZE
        .var nav_count, 2
        .var close_beacons, MOST_CLOSE_BEACONS * 8 ; meters away and the record, the closest one first

; List them: nothing, the beams of the airports that matter, and the closest beacons. Changes everything.
list_navs:
        fill_bytes 0, navs, NAV_SIZE
        mov  r0, #1
        stw  [nav_count], r0
        ldp  p7, [use_port]
        call add_beams
        ldp  p7, [goal]
        call add_beams
        ldp  p7, [near_ports + NEAR_PORT]
        call add_beams
        ldp  p7, [near_ports + NEAR_SIZE + NEAR_PORT]
        call add_beams
        call find_beacons
        movp p7, #close_beacons
@next:  ldp  p6, [p7 + 4]
        cmpp p6, #0
        jeq  @done
        mov  r8, #NAV_BEACON
        mov  r9, #0
        movp p5, #0
        call add_nav
        addp p7, #8
        cmpp p7, #close_beacons + MOST_CLOSE_BEACONS * 8
        jne  @next
@done:  ret

; In: r8 = the kind, r9 = the end, p6 = the place, p5 = the airport. Changes p0 and p1.
add_nav:
        ldw  r0, [nav_count]
        cmp  r0, #MOST_NAVS
        jeq  @full
        mov  r2, #NAV_SIZE
        mul  p1, r0, r2
        addp p1, #navs
        stw  [p1 + NAV_KIND], r8
        stw  [p1 + NAV_END], r9
        stp  [p1 + NAV_PLACE], p6
        stp  [p1 + NAV_PORT], p5
        add  r0, #1
        stw  [nav_count], r0
@full:  ret

; All beams of an airport that lead to where one lands with this wind.
; In: p7 = the airport or 0. Changes everything.
add_beams:
        cmpp p7, #0
        jeq  @done
        ; Is it close enough, and not there yet?
        pushp p7
        call from_plane
        popp p7
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        cmpf p0, #80000.0 * 80000.0
        jgts @done
        movp p0, #navs
        ldw  r2, [nav_count]
@look:  ldp  p2, [p0 + NAV_PORT]
        cmpp p2, p7
        jeq  @done
        addp p0, #NAV_SIZE
        sub  r2, #1
        jne  @look
        ldw  r10, [p7 + AIRPORT_STRIPS]
        ldp  p6, [p7 + AIRPORT_STRIP]
        ldp  p0, [ports]
        addp p6, p0
@strip: ldw  r0, [p6 + STRIP_BEAM]
        test r0, r0
        jeq  @none
        call landing_end
        mov  r8, #NAV_BEAM
        push r10                      ; which is a part of p5
        movp p5, p7
        call add_nav
        pop  r10
@none:  addp p6, #STRIP_SIZE
        sub  r10, #1
        jne  @strip
@done:  ret

; Which end of a runway does one land on? In: p6 = the runway, p7 = its airport. Out: r9 = 0 or 4. Changes p0 to p2.
landing_end:
        ldw  r9, [p6 + STRIP_HEADING]
        ; Where a controller has chosen one, the others go the same way.
        ldp  p0, [use_port]
        cmpp p0, p7
        jne  @wind
        ldp  p0, [use_strip]
        cmpp p0, #0
        jeq  @wind
        ldw  r2, [p0 + STRIP_HEADING]
        ldw  r0, [use_end]
        test r0, r0
        jeq  @same
        add  r2, #$8000
@same:  sub  r9, r2
        add  r9, #$4000
        cmp  r9, #$8000
        mov  r9, #0
        jltu @done
        mov  r9, #4
@done:  ret
@wind:  sin  p0, r9
        ldp  p1, [wind_x]
        mulf p0, p1
        cos  p1, r9
        ldp  p2, [wind_z]
        mulf p1, p2
        addf p0, p1
        mov  r9, #0
        cmpf p0, #0
        jles @done
        mov  r9, #4
        ret

; The closest beacons. The pack has them from the south to the north. Changes everything.
find_beacons:
        fill_bytes 0, close_beacons, MOST_CLOSE_BEACONS * 8
        ldp  p6, [beacons]
        ldw  r8, [p6 + BEACON_COUNT]
        addp p6, #BEACON_LIST
        ; Skip those too far south, by halves.
        ldp  p5, [lat]
        subp p5, #16094000            ; as many steps as the reach
        mov  r9, #0                   ; the first one that may be close is from r9 on, and before r8
@half:  cmp  r9, r8
        jeq  @found
        mov  r0, r9
        add  r0, r8
        shr  r0, #1
        mov  r2, #BEACON_SIZE
        mul  p1, r0, r2
        addp p1, p6
        ldp  p1, [p1 + BEACON_LAT]
        cmpp p1, p5
        jlts @below
        mov  r8, r0
        jmp  @half
@below: mov  r9, r0
        add  r9, #1
        jmp  @half
@found: ldp  p7, [beacons]
        ldw  r8, [p7 + BEACON_COUNT]
        sub  r8, r9
        mov  r2, #BEACON_SIZE
        mul  p7, r9, r2
        addp p7, p6
        addp p5, #2 * 16094000
@next:  test r8, r8
        jeq  @done
        ldp  p0, [p7 + BEACON_LAT]
        cmpp p0, p5
        jgts @done
        call from_plane
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        cmpf p0, #BEACON_REACH * BEACON_REACH
        jgts @skip
        sqrt p0, p0
        ; Put it where it belongs, and move the others back.
        movp p1, p7
        movp p6, #close_beacons
@place: ldp  p3, [p6 + 4]
        cmpp p3, #0
        jeq  @last
        ldp  p2, [p6]
        cmpf p0, p2
        jges @on
        stp  [p6], p0
        stp  [p6 + 4], p1
        movp p0, p2
        movp p1, p3
@on:    addp p6, #8
        cmpp p6, #close_beacons + MOST_CLOSE_BEACONS * 8
        jne  @place
        jmp  @skip
@last:  stp  [p6], p0
        stp  [p6 + 4], p1
@skip:  addp p7, #BEACON_SIZE
        sub  r8, #1
        jmp  @next
@done:  ret

; Receive another one. In: r8 = 1 or -1. Changes everything.
turn_nav:
        push r8
        call list_navs
        pop  r8
        ; Which one is it now?
        movp p7, #navs
        mov  r0, #0
@look:  ldp  p1, [p7 + NAV_KIND]
        ldp  p2, [nav + NAV_KIND]
        cmpp p1, p2
        jne  @next
        ldp  p1, [p7 + NAV_PLACE]
        ldp  p2, [nav + NAV_PLACE]
        cmpp p1, p2
        jeq  @found
@next:  addp p7, #NAV_SIZE
        add  r0, #1
        ldw  r1, [nav_count]
        cmp  r0, r1
        jne  @look
        mov  r0, #0
@found: ldw  r1, [nav_count]
        add  r0, r8
        call wrap
        mov  r1, #NAV_SIZE
        mul  p2, r0, r1
        addp p2, #navs
; In: p2 = the station to receive. Changes p0.
set_nav:
        ldp  p0, [p2]
        stp  [nav], p0
        ldp  p0, [p2 + 4]
        stp  [nav + 4], p0
        ldp  p0, [p2 + 8]
        stp  [nav + 8], p0
        mov  r0, #0
        stw  [on_glide], r0
        ret

; Receive the beam to the runway in use, if it has one. Out: the flag Z is set if not. Changes everything.
nav_to_runway:
        ldp  p6, [use_strip]
        cmpp p6, #0
        jeq  @none
        ldw  r0, [p6 + STRIP_BEAM]
        test r0, r0
        jeq  @none
        mov  r0, #NAV_BEAM
        stw  [nav + NAV_KIND], r0
        ldw  r0, [use_end]
        stw  [nav + NAV_END], r0
        stp  [nav + NAV_PLACE], p6
        ldp  p6, [use_port]
        stp  [nav + NAV_PORT], p6
        mov  r0, #0
        stw  [on_glide], r0
        mov  r0, #1
        test r0, r0
@none:  ret

; ---- The way to fly ----

        .var pilot_on, 2              ; 1 while the autopilot flies
        .var holds_itself, 2          ; 1 while the plane holds its nose and its wings: with help or the autopilot
        .var steer_by, 2              ; one of these:
STEER_HEADING = 0
STEER_MARK    = 1                     ; to the green mark
STEER_NAV     = 2                     ; to the beacon, or along the beam
STEERS        = 3
        .var want_heading, 2          ; magnetic, in degrees from 1 to 360
        .var want_feet, 2             ; hundreds of feet over the sea
        .var wants_set, 2             ; 1 if somebody has set the heading, + 2 the height
        .var guiding, 2               ; 1 while the bars show what to do
        .var guide_bank, 4            ; how far to lean, in radians to the right,
        .var guide_climb, 4           ; and how fast to climb, in meters a second
        .var on_glide, 2              ; 1 once it follows the glide path
        .var bar_x, 4                 ; where the bars are
        .var bar_y, 4

MOST_BANK    = 0.42
CLIMB_FAST   = 9.0
SINK_FAST    = -5.0
MINIMUM_HIGH = 60.0                   ; meters over the ground: from here on one lands by sight

begin_guide:
        fill_bytes 0, nav, NAV_SIZE
        mov  r0, #0
        stw  [pilot_on], r0
        stw  [guiding], r0
        stw  [on_glide], r0
        stw  [wants_set], r0
        stw  [steer_by], r0
        stw  [beam_seen], r0
        stw  [pilot_page], r0
        mov  r0, #30
        stw  [want_feet], r0
        ldw  r0, [helped]
        stw  [holds_itself], r0
        ; Who is about to land already receives the beam. In bad weather the bars lead along it.
        ldw  r0, [start_chosen]
        cmp  r0, #START_FINAL
        jne  @heading
        call nav_to_runway
        jeq  @heading
        ldp  p0, [clear_sight]
        cmpf p0, #6000
        jges @heading
        mov  r0, #STEER_NAV
        stw  [steer_by], r0
@heading:
        jmp  heading_as_now

; Steer to where the nose points now. Changes p0 and p1.
heading_as_now:
        call heading_degrees
        ftoi p0, p0
        stw  [want_heading], r0
        ret

; Work out where to steer, once for each picture, and let the autopilot do it. Changes everything.
guide_plane:
        call measure_nav
        call take_power
        call hold_speed
        ldw  r0, [helped]
        ldw  r1, [pilot_on]
        or   r0, r1
        stw  [holds_itself], r0
        test r1, r1
        jeq  @by_hand
        ; Whoever moves the stick flies.
        ldp  p0, [stick_x]
        absf p0
        ldp  p1, [stick_y]
        absf p1
        addf p0, p1
        cmpf p0, #0.3
        jgts pilot_off
        ldw  r0, [wheels_down]
        test r0, r0
        jne  pilot_off
        mov  r0, #1
        jmp  @guide
@by_hand:
        ; The bars also help to land by hand.
        mov  r0, #0
        ldw  r1, [steer_by]
        cmp  r1, #STEER_NAV
        jne  @told
        ldw  r0, [beam_seen]
        test r0, r0
        jne  @guide
@told:  ; And to do what a controller says.
        ldw  r1, [ifr]
        cmp  r1, #IFR_WAY
        jltu @guide
        cmp  r1, #IFR_APPROACH
        jgtu @guide
        ldw  r1, [wants_set]
        cmp  r1, #3
        jne  @guide
        ldw  r0, [helped]
@guide: stw  [guiding], r0
        test r0, r0
        jeq  @done
        call choose_bank
        call choose_climb
        ; The bars: a stick to the right and back brings them to the middle.
        ldp  p0, [guide_bank]
        ldp  p1, [roll_now]
        subf p0, p1
        mulf p0, #33
        limit p0, -14.0, 14.0
        ease bar_x, 0.3
        ldp  p0, [guide_climb]
        ldp  p1, [speed_y]
        subf p0, p1
        ldp  p1, [air_speed]
        addf p1, #10
        divf p0, p1
        mulf p0, #-140
        limit p0, -14.0, 14.0
        ease bar_y, 0.3
        ldw  r0, [pilot_on]
        test r0, r0
        jeq  @done
        ldp  p0, [guide_bank]
        stp  [hold_roll], p0
        ldp  p0, [guide_climb]
        stp  [fast_wanted], p0
        call climb_by_pitch
        ; It lands no plane.
        ldw  r0, [on_glide]
        test r0, r0
        jeq  @done
        ldp  p0, [above_ground]
        cmpf p0, #MINIMUM_HIGH
        jgts @done
        movp p0, #minimum_text
        jmp  give_back
@done:  ret
minimum_text: .byte "200 FEET. THE PLANE IS YOURS: LAND IT.", 0
off_text:     .byte "AUTOPILOT OFF.", 0

pilot_off:
        movp p0, #off_text
; The pilot flies again. In: p0 = a note. Changes everything.
give_back:
        pushp p0
        mov  r0, #0
        stw  [pilot_on], r0
        ldw  r0, [helped]
        stw  [holds_itself], r0
        movf p0, #0
        stp  [hold_roll], p0
        effect sound_off
        popp p0
        ldw  r2, [speech_on]          ; what a controller says is more important
        cmp  r2, #SPEECH_TALKS
        jne  say_note
        ret

; The speeds that belong to the plane.
say_rotate:
        ldp  p0, [plane]
        ldp  p0, [p0 + P_ROTATE]
        jmp  say_speed
say_climb:
        ldp  p0, [plane]
        ldp  p0, [p0 + P_CLIMB]
        jmp  say_speed
say_land:
        ldp  p0, [plane]
        ldp  p0, [p0 + P_LAND]
say_speed:
        ftoi p0, p0
        mov  r8, #1
        jmp  add_number

; How slow may it fly? A jet with its flaps inside has to be faster. Out: p1 = meters a second. Changes p0 and p3.
least_speed:
        ldp  p3, [plane]
        ldp  p1, [p3 + P_APPROACH]
        ldw  r0, [p3 + P_FLAGS]
        test r0, #FLAG_JET
        jeq  @done
        ldp  p0, [flap_lever]
        mulf p0, #-0.4
        addf p0, #1.4
        mulf p1, p0
@done:  ret

; In a jet, the autopilot also has the power. R2 and L2 then move the speed that it holds.
        .var auto_power, 2            ; 1 while it does
        .var want_knots, 4

; Once for each picture, before the plane flies. Changes everything.
hold_speed:
        ldw  r0, [auto_power]
        test r0, r0
        jeq  @done
        ldw  r0, [on_glide]
        ldw  r1, [slowed]
        stw  [slowed], r0
        cmp  r0, r1
        jeq  @hold
        test r0, r0
        jeq  @hold
        ; It has met the glide path, and gets slower for the landing.
        ldp  p0, [plane]
        ldp  p0, [p0 + P_LAND]
        ldp  p1, [want_knots]
        cmpf p1, p0
        jles @hold
        stp  [want_knots], p0
@hold:  call least_speed
        ldp  p0, [want_knots]
        mulf p0, #1 / 1.94384
        cmpf p0, p1
        jges @air
        movp p0, p1
@air:   ; The same knots are faster where the air is thin.
        ldp  p1, [density]
        sqrt p1, p1
        divf p0, p1
        jmp  keep_speed
@done:  ret
        .var slowed, 2

; Does it have the power now? Changes p0 and r2.
take_power:
        mov  r0, #0
        ldw  r1, [pilot_on]
        test r1, r1
        jeq  @set
        ldp  p1, [plane]
        ldw  r2, [p1 + P_FLAGS]
        test r2, #FLAG_JET
        jeq  @set
        mov  r0, #1
        ldw  r1, [auto_power]
        test r1, r1
        jne  @set
        ldp  p1, [knots]
        stp  [want_knots], p1
        stw  [slowed], r1
@set:   stw  [auto_power], r0
        ret

; Move the power for a speed. In: p0 = that, in meters a second. Changes p0 to p3 and p7.
keep_speed:
        ldp  p1, [air_speed]
        subf p0, p1
        ldp  p2, [speed_known]
        stp  [speed_known], p1
        subf p1, p2                   ; how much faster it got since the last picture
        ldp  p7, [plane]
        ldp  p2, [p7 + P_APPROACH]
        movf p3, #1.2
        divf p3, p2                   ; a fast plane has more meters a second to lose
        mulf p0, #0.02
        limit p0, -0.4, 0.4
        subf p0, p1
        mulf p0, p3
        limit p0, -0.02, 0.02
        ldp  p1, [throttle]
        addf p0, p1
        limit p0, 0.0, 1.0
        stp  [throttle], p0
        ret
        .var speed_known, 4

; Out: r0 = 1 if there is a mark. Changes p1.
is_marked:
        mov  r0, #1
        ldw  r1, [path_count]
        test r1, r1
        jne  @done
        ldp  p1, [goal]
        cmpp p1, #0
        jne  @done
        mov  r0, #0
@done:  ret

; How far to lean? Changes everything.
choose_bank:
        ldw  r8, [steer_by]
        cmp  r8, #STEER_MARK
        jne  @nav
        call is_marked
        test r0, r0
        jeq  @heading
        ldw  r9, [mark_way]
        jmp  @track
@nav:   cmp  r8, #STEER_NAV
        jne  @heading
        ldw  r9, [nav_way]
        ldw  r8, [nav + NAV_KIND]
        cmp  r8, #NAV_BEACON
        jeq  @track
        ldw  r8, [beam_seen]
        test r8, r8
        jeq  @heading
        ; Toward the middle line, at most at 30 degrees. The faster it flies, the earlier it turns.
        ldp  p0, [air_speed]
        ldw  r2, [time_rate]
        ext  p2, r2
        itof p2, p2
        mulf p0, p2
        addf p0, #10
        ldp  p1, [beam_aside]
        mulf p1, #0.044
        divf p1, p0
        limit p1, -0.52, 0.52
        mulf p1, #1 / RADIANS
        ftoi p1, p1
        sub  r9, r2
@track: ; It flies over the ground in that direction, whatever the wind does.
        ldp  p0, [speed_x]
        ldp  p1, [speed_z]
        atan2 r8, p0, p1
        jmp  @turn
@heading:
        ldw  r0, [want_heading]
        ext  p0, r0
        itof p0, p0
        mulf p0, #DEGREE
        ftoi p0, p0
        ldw  r9, [north_here]
        add  r9, r0
        ldw  r8, [plane_angles + 2]
@turn:  sub  r9, r8
        radians p0, r9
        mulf p0, #1.5
        limit p0, -MOST_BANK, MOST_BANK
        stp  [guide_bank], p0
        ret

; How fast to climb? Changes everything.
choose_climb:
        ldw  r0, [steer_by]
        cmp  r0, #STEER_NAV
        jne  @level
        ldw  r0, [beam_seen]
        test r0, r0
        jeq  @level
        ldw  r0, [on_glide]
        test r0, r0
        jne  @glide
        ; It meets the glide path from below, once it is about on the middle line.
        ldp  p0, [beam_off]
        absf p0
        cmpf p0, #BEAM_FULL
        jgts @level
        ldp  p0, [glide_off]
        cmpf p0, #-0.002
        jlts @level
        mov  r0, #1
        stw  [on_glide], r0
@glide: ldp  p0, [path_height]
        ldp  p1, [plane_y]
        subf p0, p1
        mulf p0, #0.12
        limit p0, -3.0, 3.0
        ldp  p1, [speed_x]
        mulf p1, p1
        ldp  p2, [speed_z]
        mulf p2, p2
        addf p1, p2
        sqrt p1, p1
        mulf p1, #GLIDE
        subf p0, p1
        stp  [guide_climb], p0
        ret
@level: mov  r0, #0
        stw  [on_glide], r0
        call wanted_height
        ldp  p1, [plane_y]
        subf p0, p1
        mulf p0, #0.08
        ; Faster planes also climb faster.
        ldp  p2, [plane]
        ldp  p2, [p2 + P_APPROACH]
        mulf p2, #1 / 34.0
        movp p1, p2
        mulf p1, #SINK_FAST
        mulf p2, #CLIMB_FAST
        cmpf p0, p1
        jges @sinks
        movp p0, p1
@sinks: cmpf p0, p2
        jles @climbs
        movp p0, p2
@climbs:
        ; It never flies into the ground.
        ldp  p1, [above_ground]
        cmpf p1, #150
        jges @clear
        movf p0, #CLIMB_FAST
@clear: stp  [guide_climb], p0
        ret

; Out: p0 = the height that is set, in meters.
wanted_height:
        ldw  r0, [want_feet]
        ext  p0, r0
        itof p0, p0
        mulf p0, #100 * FOOT
        ret

; ---- The page of the window ----

; Y in the radio's window shows it, and the last line of that does too.
        .var pilot_page, 2            ; 1 while the window has this page
        .var pilot_item, 2            ; the line that is lit
        .var turn_time, 2             ; pictures that the cross has been held to the side
PILOT_LINES = 5

show_pilot:
        fill_bytes 0, TEXT + RADIO_ROW * 64 * 4, 11 * 64 * 4
        print_at pilot_title, 1, RADIO_ROW, GREEN_TEXT
        mov  r8, #0
@line:  push r8
        ext  p7, r8
        shlp p7, #2
        addp p7, #pilot_lines
        ldp  p0, [p7]
        call compose_label
        pop  r8
        push r8
        mov  r0, r8
        shl  r0, #7
        add  r0, #(RADIO_ROW + 2) * 64 + 1
        ext  p1, r0
        shlp p1, #2
        addp p1, #TEXT
        mov  r4, #WHITE_TEXT
        ldw  r0, [pilot_item]
        cmp  r0, r8
        jne  @dark
        mov  r4, #GOLD_TEXT
        mov  r6, #'>'
        mov  r7, r4
        stp  [p1], p3
@dark:  addp p1, #2 * 4
        movp p0, #label
        call print
        pop  r8
        add  r8, #1
        cmp  r8, #PILOT_LINES
        jne  @line
        ret
pilot_title:  .byte "AUTOPILOT                   Y: RADIO", 0
pilot_lines:  .long pilot_line, steer_line, heading_line, height_line, nav_line
pilot_line:   .byte "AUTOPILOT: ", SAY_PILOT, 0
steer_line:   .byte "STEER BY: ", SAY_STEER, 0
heading_line: .byte "HEADING: ", SAY_WANT_HEADING, 0
height_line:  .byte "HEIGHT: ", SAY_WANT_HEIGHT, " FEET", 0
nav_line:     .byte "RECEIVE: ", SAY_NAV, 0

; What the buttons do there. In: r4 = those that went down. Changes everything.
use_pilot:
        test r4, #PAD_Y
        jeq  @moves
        mov  r0, #0
        stw  [pilot_page], r0
        effect sound_click
        jmp  show_radio
@moves: ldw  r0, [pilot_item]
        mov  r1, #PILOT_LINES
        test r4, #PAD_DOWN
        jeq  @up
        add  r0, #1
        jmp  @move
@up:    test r4, #PAD_UP
        jeq  @chosen
        sub  r0, #1
@move:  call wrap
        stw  [pilot_item], r0
        effect sound_click
        jmp  show_pilot
@chosen:
        mov  r8, #0
        test r4, #PAD_A
        jne  @do
        ; Held to the side, it goes on, and faster after a while.
        ldw  r1, [PORT1_HELD]
        ldw  r9, [turn_time]
        test r1, #PAD_LEFT | PAD_RIGHT
        jne  @turns
        mov  r9, #0
        stw  [turn_time], r9
        ret
@turns: add  r9, #1
        stw  [turn_time], r9
        mov  r8, #1
        cmp  r9, #1
        jeq  @side
        cmp  r9, #14
        jltu @done
        test r9, #1
        jne  @done
        cmp  r9, #50
        jltu @side
        mov  r8, #5
@side:  test r1, #PAD_LEFT
        jeq  @do
        neg  r8
@do:    ldw  r0, [pilot_item]
        ext  p0, r0
        shlp p0, #2
        addp p0, #@routines
        ldp  p0, [p0]
        call p0
        ldw  r0, [radio_open]
        test r0, r0
        jne  show_pilot
@done:  ret
@routines: .long turn_pilot, turn_steer, turn_heading, turn_height, turn_receiver

; In: r8 = 0 for A, or how far to the right.
turn_pilot:
        ldw  r0, [turn_time]          ; only once for each press
        cmp  r0, #1
        jgtu @done
        ldw  r0, [pilot_on]
        test r0, r0
        jne  @off
        ldp  p0, [above_ground]
        cmpf p0, #MINIMUM_HIGH
        jles @low
        mov  r0, #1
        stw  [pilot_on], r0
        stw  [holds_itself], r0
        ; It goes on as the plane does now, but for what somebody has set.
        ldw  r0, [wants_set]
        push r0
        test r0, #1
        jne  @height
        call heading_as_now
@height:
        pop  r0
        test r0, #2
        jne  @set
        ldp  p0, [plane_y]
        mulf p0, #0.01 / FOOT
        addf p0, #0.5
        limit p0, 1.0, 600.0
        ftoi p0, p0
        stw  [want_feet], r0
@set:   ldp  p0, [speed_y]
        stp  [fast_climb], p0
        movf p0, #0
        stp  [fast_miss], p0
        ldp  p0, [pitch_now]
        stp  [hold_pitch], p0
        effect sound_on
        jmp  close_radio
@off:   mov  r0, #0
        stw  [wants_set], r0
        call close_radio
        jmp  pilot_off
@low:   call close_radio
        movp p0, #@low_text
        jmp  say_note
@done:  ret
@low_text: .byte "THE AUTOPILOT WORKS FROM 200 FEET UP.", 0

turn_steer:
        ldw  r0, [turn_time]
        cmp  r0, #1
        jgtu @done
        test r8, r8
        jne  @side
        mov  r8, #1
@side:  ldw  r0, [steer_by]
        add  r0, r8
        mov  r1, #STEERS
        call wrap
        stw  [steer_by], r0
        mov  r1, #0
        stw  [on_glide], r1
        effect sound_click
@done:  ret

turn_heading:
        ldw  r0, [want_heading]
        mov  r1, #5
        mul  p1, r8, r1
        add  r0, r2
        cmp  r0, #0
        jgts @most
        add  r0, #360
@most:  cmp  r0, #360
        jles @set
        sub  r0, #360
@set:   stw  [want_heading], r0
        mov  r1, #1
        jmp  now_set
turn_height:
        ldw  r0, [want_feet]
        add  r0, r8
        cmp  r0, #1
        jges @most
        mov  r0, #1
@most:  cmp  r0, #450
        jles @set
        mov  r0, #450
@set:   stw  [want_feet], r0
        mov  r1, #2
; In: r1 = what was set.
now_set:
        ldw  r0, [wants_set]
        or   r0, r1
        stw  [wants_set], r0
        ret
turn_receiver:
        ldw  r0, [turn_time]
        cmp  r0, #1
        jeq  @one
        and  r0, #7
        jne  @done
@one:   cmp  r8, #0
        mov  r8, #1
        jges @turn
        mov  r8, #-1
@turn:  call turn_nav
        effect sound_click
        jmp  measure_nav
@done:  ret

; ---- What the templates of this page stand for ----

say_pilot_state:
        ldw  r0, [pilot_on]
        test r0, r0
        jeq  @off
        add_text on_name
        ret
@off:   add_text off_name
        ret
on_name:  .byte "ON", 0
off_name: .byte "OFF", 0

say_steer:
        ldw  r0, [steer_by]
        cmp  r0, #STEER_MARK
        jeq  @mark
        cmp  r0, #STEER_NAV
        jeq  @nav
        add_text heading_name
        ret
@mark:  add_text mark_name
        ret
@nav:   ldw  r0, [nav + NAV_KIND]
        test r0, r0
        jne  say_short_nav
        add_text no_nav_name
        ret
heading_name: .byte "HEADING", 0
mark_name:    .byte "THE GREEN MARK", 0
no_nav_name:  .byte "WHAT I RECEIVE", 0

say_want_heading:
        ldw  r0, [want_heading]
        ext  p0, r0
        mov  r8, #3
        jmp  add_number
say_want_height:
        ldw  r0, [want_feet]
        mov  r2, #100
        mul  p0, r0, r2
        mov  r8, #3
        jmp  add_number

; "ILS 14R" or "SEA"
say_short_nav:
        ldw  r0, [nav + NAV_KIND]
        ldp  p7, [nav + NAV_PLACE]
        cmp  r0, #NAV_BEAM
        jeq  @beam
        addp p7, #BEACON_CODE
        movp p0, p7
        jmp  add_words
@beam:  add_text beam_name
; In: `nav`. Only the name of its runway.
add_beam_runway:
        ldp  p0, [nav + NAV_PLACE]
        ldw  r2, [nav + NAV_END]
        ext  p1, r2
        addp p0, p1
        addp p0, #STRIP_NAMES
        jmp  add_words
beam_name: .byte "ILS ", 0

; Its frequency, and what it is.
say_nav:
        ldw  r0, [nav + NAV_KIND]
        test r0, r0
        jeq  @off
        ldp  p7, [nav + NAV_PLACE]
        cmp  r0, #NAV_BEAM
        jeq  @beam
        ldw  r0, [p7 + BEACON_TUNE]
        mov  r8, #2
        call add_tune
        mov  r2, #' '
        call add_letter
        call say_short_nav
        mov  r2, #' '
        call add_letter
        ldp  p0, [nav + NAV_PLACE]
        addp p0, #BEACON_NAME
        jmp  add_words
@beam:  ldw  r0, [p7 + STRIP_BEAM]
        shl  r0, #1
        mov  r8, #2
        call add_tune
        mov  r2, #' '
        call add_letter
        call say_short_nav
        mov  r2, #' '
        call add_letter
        ldp  p0, [nav + NAV_PORT]
        addp p0, #AIRPORT_CALL
        jmp  add_words
@off:   add_text nothing_name
        ret
nothing_name: .byte "NOTHING", 0

; ---- What it says over the panel ----

STATUS_ROW  = 16
STATUS_WIDE = 33
        .var status_shown, 2          ; 1 while there is something

; What the autopilot does, and what is received. Changes everything.
show_status:
        ldw  r0, [radio_open]
        ldw  r1, [paused]
        or   r0, r1
        jne  @done
        ldp  p0, [report_time]
        test r0, r0
        jne  @done
        movp p1, #label
        stp  [compose_at], p1
        movp p1, #label + STATUS_WIDE
        stp  [compose_end], p1
        ldw  r0, [pilot_on]
        test r0, r0
        jeq  @hand
        add_text pilot_status
        ldw  r0, [steer_by]
        cmp  r0, #STEER_MARK
        jeq  @mark
        cmp  r0, #STEER_NAV
        jne  @heading
        ldw  r0, [nav + NAV_KIND]
        test r0, r0
        jeq  @heading
        call say_short_nav
        ldw  r0, [nav + NAV_KIND]
        cmp  r0, #NAV_BEAM
        jne  @high
        ldw  r0, [beam_seen]
        test r0, r0
        jne  @glide
        add_text far_status
        jmp  @high
@glide: ldw  r0, [on_glide]
        test r0, r0
        jeq  @high
        add_text glide_status
        jmp  @end
@mark:  call is_marked
        test r0, r0
        jeq  @heading
        add_text mark_status
        jmp  @high
@heading:
        add_text heading_status
        call say_want_heading
@high:  mov  r2, #' '
        call add_letter
        mov  r2, #' '
        call add_letter
        call say_want_height
        add_text feet_status
        ldw  r0, [auto_power]
        test r0, r0
        jeq  @hand
        add_text speed_status
        ldp  p0, [want_knots]
        ftoi p0, p0
        mov  r8, #1
        call add_number
        jmp  @end                     ; there is no room for more
@hand:  ; What is received, unless that has been said.
        ldw  r0, [nav + NAV_KIND]
        test r0, r0
        jeq  @end
        cmp  r0, #NAV_BEACON
        jeq  @beacon
        ldw  r0, [pilot_on]
        test r0, r0
        jeq  @beam
        ldw  r0, [steer_by]
        cmp  r0, #STEER_NAV
        jeq  @end
@beam:  call say_short_nav
        jmp  @end
@beacon:
        call say_short_nav
        mov  r2, #' '
        call add_letter
        ldp  p0, [nav_away]
        call add_miles
@end:   call end_words
        ; Is there nothing, as before?
        ldb  r0, [label]
        ldw  r1, [status_shown]
        stw  [status_shown], r0
        or   r1, r0
        jeq  @done
        fill_bytes 0, TEXT + STATUS_ROW * 64 * 4, STATUS_WIDE * 4
        movp p0, #label
        movp p1, #TEXT + (STATUS_ROW * 64 + 1) * 4
        mov  r4, #GREEN_TEXT
        jmp  print
@done:  ret
pilot_status:   .byte "AP ", 0
heading_status: .byte "HDG ", 0
mark_status:    .byte "MARK", 0
far_status:     .byte " FAR", 0
glide_status:   .byte " GLIDE", 0
feet_status:    .byte " FT  ", 0
speed_status:   .byte "SPD ", 0

; ---- The needles in the dials ----

SIGN_BAR_X  = 15
SIGN_BAR_Y  = 16
SIGN_COURSE = 17
SIGN_SIDE   = 18
SIGN_GLIDE  = 19
guide_signs:
        sign BAR_X_AT, TWO_X - 2, ROW1_Y - 14, 3, 29, STILL
        sign BAR_Y_AT, TWO_X - 14, ROW1_Y - 2, 29, 3, STILL
        sign COURSE_AT, TWO_X - 21, ROW2_Y - 21, 43, 43, TURNS
        sign SIDE_AT, TWO_X - 21, ROW2_Y - 21, 43, 43, TURNS
        sign GLIDE_AT, TWO_X + 16, ROW1_Y - 2, 5, 5, STILL

; Changes everything.
place_needles:
        ldw  r0, [guiding]
        test r0, r0
        jeq  @course
        copy_bytes guide_signs, SHOW_SPRITES + SIGN_BAR_X * SPRITE_SIZE, 2 * SPRITE_SIZE
        ldp  p0, [bar_x]
        ftoi p0, p0
        add  r0, #TWO_X - 2
        stw  [SHOW_SPRITES + SIGN_BAR_X * SPRITE_SIZE + SPRITE_X], r0
        ldp  p0, [bar_y]
        ftoi p0, p0
        add  r0, #ROW1_Y - 2
        stw  [SHOW_SPRITES + SIGN_BAR_Y * SPRITE_SIZE + SPRITE_Y], r0
@course:
        ldw  r0, [nav + NAV_KIND]
        test r0, r0
        jeq  @done
        copy_bytes guide_signs + 2 * SPRITE_SIZE, SHOW_SPRITES + SIGN_COURSE * SPRITE_SIZE, SPRITE_SIZE
        ldw  r8, [nav_way]
        ldw  r1, [plane_angles + 2]
        sub  r8, r1
        stw  [SHOW_SPRITES + SIGN_COURSE * SPRITE_SIZE + SPRITE_ANGLE], r8
        ldw  r0, [beam_seen]
        test r0, r0
        jeq  @done
        copy_bytes guide_signs + 3 * SPRITE_SIZE, SHOW_SPRITES + SIGN_SIDE * SPRITE_SIZE, 2 * SPRITE_SIZE
        ; The middle of the arrow is where the beam is.
        stw  [SHOW_SPRITES + SIGN_SIDE * SPRITE_SIZE + SPRITE_ANGLE], r8
        ldp  p5, [beam_off]
        mulf p5, #-12 / BEAM_FULL
        limit p5, -12.0, 12.0
        cos  p0, r8
        mulf p0, p5
        ftoi p0, p0
        add  r0, #TWO_X - 21
        stw  [SHOW_SPRITES + SIGN_SIDE * SPRITE_SIZE + SPRITE_X], r0
        sin  p0, r8
        mulf p0, p5
        ftoi p0, p0
        add  r0, #ROW2_Y - 21
        stw  [SHOW_SPRITES + SIGN_SIDE * SPRITE_SIZE + SPRITE_Y], r0
        ldp  p0, [glide_off]
        mulf p0, #14 / GLIDE_FULL
        limit p0, -16.0, 16.0
        ftoi p0, p0
        add  r0, #ROW1_Y - 2
        stw  [SHOW_SPRITES + SIGN_GLIDE * SPRITE_SIZE + SPRITE_Y], r0
@done:  ret
