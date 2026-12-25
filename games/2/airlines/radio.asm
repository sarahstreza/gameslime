; The radio: which station is on which frequency, the window that X opens, and the numbers that a
; template of speech.asm can have. What controllers do is in tower.asm.

; What a station can be, in the order of the frequencies of an airport.
ATIS     = 0                          ; the weather, over and over
DELIVERY = 1                          ; clearances, before the engines run
GROUND   = 2
TOWER    = 3                          ; without a tower, this is what all planes there share
APPROACH = 4
STATIONS = 5

        .var tuned, 2                 ; the frequency, in steps of 5 kHz
        .var station_port, 4          ; the airport of whoever is there and in reach, or 0
        .var station_kind, 2
        .var station_away, 4          ; meters
        .var station_wait, 2          ; pictures until the next look for it
        .var contacted, 2             ; 1 once this station has answered

reaches: .float 110000.0, 15000.0, 9000.0, 45000.0, 110000.0 ; meters that each of them is heard

; Set another frequency. In: r0 = it. Changes everything.
tune_to:
        stw  [tuned], r0
        mov  r0, #0
        stw  [contacted], r0
        stw  [next_wait], r0
        stw  [weather_heard], r0
        movp p0, #0
        stp  [due], p0
        stp  [after_read], p0
        call clear_speech
        call hush_radio
; Who is on it? Changes everything.
find_station:
        mov  r0, #30
        stw  [station_wait], r0
        movp p0, #0
        stp  [station_port], p0
        movf p0, #1000000
        stp  [station_away], p0
        ldp  p0, [lon]
        ldp  p1, [lat]
        movf p2, #110000
        movp p3, #@one
        jmp  visit_airports
@one:   call from_plane
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p5, p0
        ldp  p1, [station_away]
        cmpf p5, p1
        jges @no
        mov  r8, #0
        movp p6, p7
        addp p6, #AIRPORT_TUNES
        movp p3, #reaches
@next:  ldw  r0, [p6]
        test r0, r0
        jeq  @other
        ldw  r1, [tuned]
        sub  r0, r1
        add  r0, #2                   ; half a step of the dial to either side
        cmp  r0, #4
        jgtu @other
        ldp  p0, [p3]
        cmpf p5, p0
        jgts @other
        stp  [station_port], p7
        stp  [station_away], p5
        stw  [station_kind], r8
        ret
@other: addp p6, #2
        addp p3, #4
        add  r8, #1
        cmp  r8, #STATIONS
        jne  @next
@no:    ret

; ---- What the templates stand for. In: nothing. They may change everything ----

say_me: ldw  r0, [contacted]
        test r0, r0
        jeq  say_full
        add_text callsign_short
        ret
say_full:
        add_text callsign_full
        ret
callsign_full:  .byte "SESSILE 405GS", 0
callsign_short: .byte "SESSILE 5GS", 0

say_airport:
        ldp  p0, [station_port]
        cmpp p0, #0
        jeq  @done
        addp p0, #AIRPORT_CALL
        call add_words
@done:  ret

say_station:
        ldp  p7, [station_port]
        ldw  r8, [station_kind]
; In: p7 = an airport or 0, r8 = which of its stations.
add_station:
        cmpp p7, #0
        jeq  @nobody
        cmp  r8, #APPROACH
        jeq  @radar
        push r8
        movp p0, p7
        addp p0, #AIRPORT_CALL
        call add_words
        pop  r8
        ldw  r2, [p7 + AIRPORT_RADIO]
        cmp  r8, #TOWER
        jne  @named
        test r2, #HAS_TOWER
        jne  @named
        mov  r8, #DELIVERY - 1 + STATIONS ; the name for those without
@named: ext  p0, r8
        shlp p0, #2
        addp p0, #station_names
        ldp  p0, [p0]
        jmp  add_words
@radar: ldp  p0, [p7 + AIRPORT_RADAR]
        ldp  p1, [ports]
        addp p0, p1
        jmp  add_words
@nobody:
        add_text nobody_name
        ret
station_names: .long atis_name, delivery_name, ground_name, tower_name, tower_name, traffic_name
atis_name:     .byte " ATIS", 0
delivery_name: .byte " CLEARANCE", 0
ground_name:   .byte " GROUND", 0
tower_name:    .byte " TOWER", 0
traffic_name:  .byte " TRAFFIC", 0
nobody_name:   .byte "NOBODY IN REACH", 0

say_runway:
        add_text runway_name
; Only its name.
add_runway:
        ldp  p0, [use_strip]
        cmpp p0, #0
        jeq  @done
        ldw  r2, [use_end]
        ext  p1, r2
        addp p0, p1
        addp p0, #STRIP_NAMES
        call add_words
@done:  ret
runway_name: .byte "RUNWAY ", 0

; In: r0 = an angle from true north. Magnetic, in tens of degrees.
add_ten_degrees:
        ldw  r1, [north_here]
        sub  r0, r1
        call degrees_of
        divf p0, #10
        ftoi p0, p0
        cmp  r0, #0
        jne  @some
        mov  r0, #36
@some:  mov  r8, #2
        call add_number
        mov  r2, #'0'
        jmp  add_letter

say_wind:
        add_text wind_name
        ldp  p5, [wind]
        mulf p5, #1.94384
        cmpf p5, #3
        jges @blows
        add_text calm_name
        ret
@blows: pushp p5
        ldw  r0, [wind_from]
        add  r0, #910                 ; five degrees, to round it
        call add_ten_degrees
        call american_here
        jeq  @metric
        add_text at_name
        popp p0
        jmp  @speed
@metric:
        add_text degrees_name
        popp p0
        addf p0, #0.5
        ftoi p0, p0
        mov  r8, #1
        call add_number
        add_text knots_name
        ret
@speed: addf p0, #0.5
        ftoi p0, p0
        mov  r8, #1
        jmp  add_number
wind_name:    .byte "WIND ", 0
calm_name:    .byte "CALM", 0
at_name:      .byte " AT ", 0
degrees_name: .byte " DEGREES ", 0
knots_name:   .byte " KNOTS", 0

; Out: the flag Z is clear if one talks as in the USA. Changes p0.
american_here:
        ldp  p0, [station_port]
        cmpp p0, #0
        jeq  @no
        ldw  r0, [p0 + AIRPORT_RADIO]
        test r0, #AMERICAN
@no:    ret

; The weather report gets another letter each hour.
report_letter:
        ldp  p0, [clock]
        mov  r2, #24
        mul  p0, r1, r2
        ldp  p2, [station_port]
        ldw  r2, [p2 + AIRPORT_CODE + 2]
        add  r1, r2
        ldw  r2, [weather_now]
        add  r1, r2
        ext  p0, r1
        mov  r2, #26
        mod  r0, p0, r2
        ret
say_letter:
        call report_letter
; In: r0 = a letter, from 0.
add_spelled:
        ext  p1, r0
        shlp p1, #2
        addp p1, #letter_names
        ldp  p0, [p1]
        jmp  add_words
letter_names:
        .long l_a, l_b, l_c, l_d, l_e, l_f, l_g, l_h, l_i, l_j, l_k, l_l, l_m
        .long l_n, l_o, l_p, l_q, l_r, l_s, l_t, l_u, l_v, l_w, l_x, l_y, l_z
l_a: .byte "ALPHA", 0
l_b: .byte "BRAVO", 0
l_c: .byte "CHARLIE", 0
l_d: .byte "DELTA", 0
l_e: .byte "ECHO", 0
l_f: .byte "FOXTROT", 0
l_g: .byte "GOLF", 0
l_h: .byte "HOTEL", 0
l_i: .byte "INDIA", 0
l_j: .byte "JULIET", 0
l_k: .byte "KILO", 0
l_l: .byte "LIMA", 0
l_m: .byte "MIKE", 0
l_n: .byte "NOVEMBER", 0
l_o: .byte "OSCAR", 0
l_p: .byte "PAPA", 0
l_q: .byte "QUEBEC", 0
l_r: .byte "ROMEO", 0
l_s: .byte "SIERRA", 0
l_t: .byte "TANGO", 0
l_u: .byte "UNIFORM", 0
l_v: .byte "VICTOR", 0
l_w: .byte "WHISKEY", 0
l_x: .byte "X-RAY", 0
l_y: .byte "YANKEE", 0
l_z: .byte "ZULU", 0

        .var weather_heard, 2         ; how often this weather report has been read
        .var letter_port, 4           ; the airport whose report the pilot has heard, or 0
        .var letter_known, 2
say_with:
        ldp  p0, [letter_port]
        ldp  p1, [station_port]
        cmpp p0, p1
        jne  @done
        add_text with_name
        ldw  r0, [letter_known]
        jmp  add_spelled
@done:  ret
with_name: .byte ", INFORMATION ", 0

say_height:
        ldp  p0, [plane_y]
        mulf p0, #0.01 / FOOT
        addf p0, #0.5
        limit p0, 1.0, 600.0
        ftoi p0, p0
        mov  r2, #100
        mul  p0, r0, r2
        mov  r8, #3
        call add_number
        add_text feet_name
        ret
feet_name: .byte " FEET", 0

; The air pressure goes with the weather. The altimeter of the plane sets itself.
say_pressure:
        ldw  r0, [weather_now]
        ext  p5, r0
        shlp p5, #2
        addp p5, #pressures
        ldp  p0, [station_port]
        cmpp p0, #0
        jeq  @metric
        ldw  r0, [p0 + AIRPORT_RADIO]
        test r0, #IN_INCHES
        jeq  @metric
        pushp p5
        add_text altimeter_name
        popp p5
        ldw  r0, [p5]
        jmp  @number
@metric:
        pushp p5
        add_text qnh_name
        popp p5
        ldw  r0, [p5 + 2]
@number:
        ext  p0, r0
        mov  r8, #4
        jmp  add_number
altimeter_name: .byte "ALTIMETER ", 0
qnh_name:       .byte "QNH ", 0
pressures: .word 2998, 1015, 3021, 1023, 2979, 1009, 2954, 1000, 3007, 1018, 2984, 1010

say_side:
        ldw  r0, [pattern_side]
        test r0, r0
        jne  @right
        add_text left_name
        ret
@right: add_text right_name
        ret
left_name:  .byte "LEFT", 0
right_name: .byte "RIGHT", 0

say_next:
        ldp  p7, [next_port]
        cmpp p7, #0
        jeq  @done
        ldw  r8, [next_kind]
        call add_station
        mov  r2, #' '
        call add_letter
        ldp  p7, [next_port]
        ldw  r8, [next_kind]
        ext  p0, r8
        shlp p0, #1
        addp p0, p7
        ldw  r0, [p0 + AIRPORT_TUNES]
        mov  r8, #1
        jmp  add_tune
@done:  ret
        .var next_port, 4             ; where the controller sends the plane, or 0
        .var next_kind, 2

say_squawk:
        ldw  r9, [squawk]
        mov  r8, #4
@digit: mov  r2, r9
        shr  r2, #9
        and  r2, #7
        add  r2, #'0'
        push r8
        call add_letter
        pop  r8
        shl  r9, #3
        sub  r8, #1
        jne  @digit
        ret

say_to_goal:
        ldp  p0, [goal]
        cmpp p0, #0
        jeq  @done
        add_text to_name
        jmp  say_goal
@done:  ret
to_name: .byte " TO ", 0
say_goal:
        ldp  p0, [goal]
        cmpp p0, #0
        jeq  @done
        addp p0, #AIRPORT_CALL
        call add_words
@done:  ret

say_time:
        ldp  p0, [clock]
        mov  r2, #1440
        mul  p0, r1, r2
        ext  p0, r1
        mov  r2, #60
        mod  r11, p0, r2
        div  p0, p0, r2
        push r11
        mov  r8, #2
        call add_number
        pop  r11
        ext  p0, r11
        mov  r8, #2
        call add_number
        add_text zulu_name
        ret
zulu_name: .byte " ZULU", 0

; How far one sees, and which clouds there are.
say_sky:
        add_text visibility_name
        ldp  p5, [clear_sight]
        call american_here
        jeq  @kilometers
        divf p5, #1609
        cmpf p5, #10
        jges @ten
        cmpf p5, #3
        jges @miles
        ; Below three there are halves.
        addf p5, p5
        ftoi p0, p5
        mov  r4, #2
        mod  r5, p0, r4
        div  p0, p0, r4
        push r5
        cmpp p0, #0
        jeq  @half
        mov  r8, #1
        call add_number
        pop  r5
        test r5, r5
        jeq  @clouds
        mov  r2, #' '
        call add_letter
        push r5
@half:  pop  r5
        add_text half_name
        jmp  @clouds
@miles: ftoi p0, p5
        mov  r8, #1
        call add_number
        jmp  @clouds
@ten:   add_text ten_name
        jmp  @clouds
@kilometers:
        divf p5, #1000
        cmpf p5, #10
        jges @far
        ftoi p0, p5
        mov  r8, #1
        call add_number
        add_text kilometers_name
        jmp  @clouds
@far:   add_text far_name
@clouds:
        ldp  p0, [rain]
        cmpf p0, #0.3
        jles @dry
        add_text rain_name
@dry:   ldp  p0, [gray_clouds]
        ldp  p5, [cloud_base]
        cmpf p0, #SHEET_BROKEN
        jles @few
        cmpf p5, #60
        jles @fog
        cmpf p0, #SHEET_WHOLE
        jles @broken
        add_text overcast_name
        jmp  @base
@broken:
        add_text broken_name
        jmp  @base
@few:   ldp  p0, [few_clouds]
        cmpf p0, #0.05
        jles @clear
        add_text few_name
@base:  ldp  p0, [cloud_base]
        mulf p0, #0.01 / FOOT
        ftoi p0, p0
        mov  r2, #100
        mul  p0, r0, r2
        mov  r8, #3
        jmp  add_number
@clear: add_text clear_name
        ret
@fog:   add_text fog_name
        ret
visibility_name: .byte "VISIBILITY ", 0
half_name:       .byte "1/2", 0
ten_name:        .byte "10", 0
kilometers_name: .byte " KILOMETERS", 0
far_name:        .byte "10 KILOMETERS OR MORE", 0
rain_name:       .byte ", RAIN", 0
overcast_name:   .byte ", OVERCAST ", 0
broken_name:     .byte ", BROKEN CLOUDS AT ", 0
few_name:        .byte ", FEW CLOUDS AT ", 0
clear_name:      .byte ", SKY CLEAR", 0
fog_name:        .byte ", FOG, SKY OBSCURED", 0

; Warmer toward the equator, colder up high, at night and in the rain.
say_warmth:
        add_text warmth_name
        ldw  r0, [lat + 2]
        exts p0, r0
        itof p0, p0
        absf p0
        mulf p0, #-0.42 / DEGREE
        addf p0, #31
        ldp  p7, [station_port]
        cmpp p7, #0
        jeq  @level
        ldw  r2, [p7 + AIRPORT_FEET]
        exts p1, r2
        itof p1, p1
        mulf p1, #-0.002
        addf p0, p1
@level: ldp  p1, [sun_way + 4]
        mulf p1, #6
        addf p0, p1
        ldp  p1, [rain]
        mulf p1, #-4
        addf p0, p1
        ftoi p0, p0
        cmpp p0, #0
        jges @plus
        negp p0
        pushp p0
        add_text minus_name
        popp p0
@plus:  mov  r8, #1
        jmp  add_number
warmth_name: .byte "TEMPERATURE ", 0
minus_name:  .byte "MINUS ", 0

say_service:
        call american_here
        jeq  @other
        add_text following_name
        ret
@other: add_text information_name
        ret
following_name:   .byte "FLIGHT FOLLOWING", 0
information_name: .byte "TRAFFIC INFORMATION", 0

say_taxi:
        call american_here
        jeq  @other
        add_text taxi_us
        ret
@other: add_text taxi_else
        ret
taxi_us:   .byte SAY_RUNWAY, SAY_SPOT, ", TAXI VIA ALPHA", 0
taxi_else: .byte "TAXI TO HOLDING POINT ", SAY_RUNWAY, SAY_SPOT, " VIA ALPHA", 0

; The taxiways to the runway are Alpha 1 to 3, and the second one is in the middle.
say_spot:
        ldw  r0, [by_middle]
        test r0, r0
        jeq  @done
        add_text spot_name
@done:  ret
spot_name: .byte " AT ALPHA 2", 0

say_circuit:
        call american_here
        jeq  @other
        add_text circuit_us
        ret
@other: add_text circuit_else
        ret
circuit_us:   .byte "MAKE ", SAY_SIDE, " TRAFFIC", 0
circuit_else: .byte SAY_SIDE, " HAND CIRCUIT", 0

say_entry:
        ldw  r0, [entry]
        ext  p0, r0
        shlp p0, #2
        addp p0, #entry_texts
        ldp  p0, [p0]
        jmp  add_words
entry_texts:   .long straight_entry, base_entry, down_entry
straight_entry: .byte "MAKE STRAIGHT IN ", SAY_RUNWAY, ", REPORT 3 MILE FINAL", 0
base_entry:    .byte "ENTER ", SAY_SIDE, " BASE ", SAY_RUNWAY, ", REPORT BASE", 0
down_entry:    .byte "ENTER ", SAY_SIDE, " DOWNWIND ", SAY_RUNWAY, ", REPORT MIDFIELD", 0

; In: r0 = a direction from true north. As one of eight words.
add_direction:
        ldw  r1, [north_here]
        sub  r0, r1
        add  r0, #$1000
        shr  r0, #13
        ext  p0, r0
        shlp p0, #2
        addp p0, #directions
        ldp  p0, [p0]
        jmp  add_words
directions: .long d_n, d_ne, d_e, d_se, d_s, d_sw, d_w, d_nw
d_n:  .byte "NORTH", 0
d_ne: .byte "NORTHEAST", 0
d_e:  .byte "EAST", 0
d_se: .byte "SOUTHEAST", 0
d_s:  .byte "SOUTH", 0
d_sw: .byte "SOUTHWEST", 0
d_w:  .byte "WEST", 0
d_nw: .byte "NORTHWEST", 0

; In: p0 = meters. In nautical miles, at least one.
add_miles:
        divf p0, #1852
        addf p0, #0.5
        limit p0, 1.0, 999.0
        ftoi p0, p0
        push r0
        mov  r8, #1
        call add_number
        pop  r0
        cmp  r0, #1
        jeq  @one
        add_text miles_name
        ret
@one:   add_text mile_name
        ret
miles_name: .byte " MILES", 0
mile_name:  .byte " MILE", 0

; Where the plane is, as a pilot would say it: a leg of the traffic pattern, or miles from the airport.
say_place:
        ldw  r0, [station_kind]
        cmp  r0, #APPROACH
        jeq  @from_near
        call find_leg
        ldw  r0, [pattern_leg]
        cmp  r0, #LEG_FINAL
        jeq  @final
        cmp  r0, #LEG_DOWNWIND
        jeq  @down
        cmp  r0, #LEG_BASE
        jeq  @base
        ldp  p7, [station_port]
        cmpp p7, #0
        jeq  @lost
        jmp  add_from
@from_near:
        ldp  p7, [near_ports + NEAR_PORT]
        cmpp p7, #0
        jeq  @lost
        pushp p7
        call add_from
        add_text of_name
        popp p0
        addp p0, #AIRPORT_CALL
        jmp  add_words
@lost:  add_text lost_name
        ret
@final: ldp  p0, [leg_before]
        cmpf p0, #1500
        jges @miles
        add_text short_name
        ret
@miles: divf p0, #1852
        addf p0, #0.5
        ftoi p0, p0
        mov  r8, #1
        call add_number
        add_text final_name
        ret
@down:  ldp  p0, [leg_ahead]
        absf p0
        cmpf p0, #900
        jges @side
        add_text midfield_name
@side:  add_text downwind_name
        ret
@base:  add_text base_name
        ret
short_name:    .byte "SHORT FINAL", 0
final_name:    .byte " MILE FINAL", 0
midfield_name: .byte "MIDFIELD ", 0
downwind_name: .byte SAY_SIDE, " DOWNWIND", 0
base_name:     .byte SAY_SIDE, " BASE", 0
of_name:       .byte " OF ", 0
lost_name:     .byte "POSITION UNKNOWN", 0

; In: p7 = an airport. How far away the plane is from it, and where.
add_from:
        call from_plane
        negf p0
        negf p1
        atan2 r12, p0, p1
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p0, p0
        cmpf p0, #1400
        jlts @over
        push r12
        call add_miles
        mov  r2, #' '
        call add_letter
        pop  r0
        jmp  add_direction
@over:  add_text over_name
        ret
over_name: .byte "OVER THE FIELD", 0

say_ahead:
        ldp  p7, [goal]
        cmpp p7, #0
        jeq  @done
        call from_plane
        atan2 r12, p0, p1
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p5, p0
        ldw  r0, [plane_angles + 2]
        sub  r12, r0
        add  r12, #2731               ; half an hour
        mov  r0, #12
        mul  p0, r12, r0
        cmp  r1, #0
        jne  @hour
        mov  r1, #12
@hour:  ext  p0, r1
        pushp p5
        mov  r8, #1
        call add_number
        add_text clock_name
        popp p0
        jmp  add_miles
@done:  ret
clock_name: .byte " O'CLOCK, ", 0

; ---- The window ----

        .var radio_open, 2
        .var radio_item, 2            ; the line that is lit
        .var radio_top, 2             ; the first one that shows
        .var items, 14 * 16
        .var item_count, 2
        .var hold_time, 2             ; pictures that the cross has been held, to tune faster
ITEM_DO    = 0                        ; the routine that runs when it is chosen
ITEM_LABEL = 4                        ; a template
ITEM_PORT  = 8                        ; or a station
ITEM_KIND  = 12
ITEM_TUNE  = 14
ITEM_SIZE  = 16
MOST_ITEMS = 14
RADIO_ROW  = 7
RADIO_LINES = 5
LOWEST_TUNE = 118 * 200
HIGHEST_TUNE = 137 * 200 - 5

; In: p0 = the routine, p1 = the label. Changes p0 to p3.
add_item:
        ldw  r4, [item_count]
        cmp  r4, #MOST_ITEMS
        jeq  @done
        mov  r5, #ITEM_SIZE
        mul  p3, r4, r5
        addp p3, #items
        stp  [p3 + ITEM_DO], p0
        stp  [p3 + ITEM_LABEL], p1
        add  r4, #1
        stw  [item_count], r4
@done:  ret
        .macro item routine, text
        movp p0, #\routine
        movp p1, #\text
        call add_item
        .endm

; In: p7 = an airport, r8 = one of its stations. Changes p0 to p3.
add_dial:
        cmpp p7, #0
        jeq  @done
        ext  p0, r8
        shlp p0, #1
        addp p0, p7
        ldw  r9, [p0 + AIRPORT_TUNES]
        test r9, r9
        jeq  @done
        ldw  r0, [tuned]
        cmp  r0, r9
        jeq  @done
        ; Not twice.
        movp p1, #items
        ldw  r0, [item_count]
@look:  test r0, r0
        jeq  @new
        ldw  r1, [p1 + ITEM_TUNE]     ; r1 is not a part of p1, which is r2 and r3
        cmp  r1, r9
        jeq  @same
@go_on: addp p1, #ITEM_SIZE
        sub  r0, #1
        jmp  @look
@same:  ldp  p2, [p1 + ITEM_LABEL]
        cmpp p2, #0
        jne  @go_on
        ret
@new:   movp p0, #choose_dial
        movp p1, #0
        ldw  r4, [item_count]
        push r4
        call add_item
        pop  r4
        cmp  r4, #MOST_ITEMS
        jeq  @done
        mov  r5, #ITEM_SIZE
        mul  p3, r4, r5
        addp p3, #items
        stp  [p3 + ITEM_PORT], p7
        stw  [p3 + ITEM_KIND], r8
        stw  [p3 + ITEM_TUNE], r9
@done:  ret
        .macro dial kind
        mov  r8, #\kind
        call add_dial
        .endm

; What can be done now. Changes everything.
list_items:
        mov  r0, #0
        stw  [item_count], r0
        call list_words               ; what there is to say
        ldp  p0, [said_last]
        cmpp p0, #0
        jeq  @sent
        item ask_again, again_label
@sent:  ; Where the controller has sent us comes first, then what is close, and what is ahead.
        ldp  p7, [next_port]
        ldw  r8, [next_kind]
        call add_dial
        ldw  r0, [wheels_down]
        test r0, r0
        jeq  @flies
        ldp  p7, [near_ports + NEAR_PORT]
        dial ATIS
        dial DELIVERY
        dial GROUND
        dial TOWER
        dial APPROACH
        jmp  @hand
@flies: ldp  p7, [goal]
        dial ATIS
        dial TOWER
        ldp  p7, [near_ports + NEAR_PORT]
        dial APPROACH
        dial TOWER
        dial ATIS
        ldp  p7, [near_ports + NEAR_SIZE + NEAR_PORT]
        dial TOWER
        ldp  p7, [goal]
        dial APPROACH
@hand:  item choose_hand, hand_label
        item choose_pilot, pilot_label
        ; The list may have become shorter.
        ldw  r0, [item_count]
        sub  r0, #1
        ldw  r1, [radio_item]
        cmp  r1, r0
        jleu @done
        stw  [radio_item], r0
@done:  ret
again_label: .byte "SAY AGAIN", 0
hand_label:  .byte "TUNE BY HAND, WITH < AND >", 0
pilot_label: .byte "AUTOPILOT (Y)", 0

; Open it. Changes everything.
open_radio:
        mov  r0, #1
        stw  [radio_open], r0
        mov  r0, #0
        stw  [pilot_page], r0
        stw  [report_time], r0        ; the report of a landing is in the same place
        stw  [radio_item], r0
        stw  [radio_top], r0
        effect sound_click
        call find_station
; Paint it. Changes everything.
show_radio:
        call list_items
        fill_bytes 0, TEXT + RADIO_ROW * 64 * 4, 11 * 64 * 4
        print_at radio_word, 1, RADIO_ROW, GREEN_TEXT
        ldw  r0, [tuned]
        movp p1, #TEXT + (RADIO_ROW * 64 + 7) * 4
        mov  r4, #GOLD_TEXT
        call print_tune
        ; Who is there?
        movp p1, #label
        stp  [compose_at], p1
        movp p1, #label + 24
        stp  [compose_end], p1
        call say_station
        call end_words
        movp p0, #label
        movp p1, #TEXT + (RADIO_ROW * 64 + 15) * 4
        mov  r4, #GOLD_TEXT
        call print
        ; Its lines. The one that is lit has to be among those that show.
        ldw  r0, [radio_item]
        ldw  r1, [radio_top]
        cmp  r0, r1
        jgeu @below
        mov  r1, r0
@below: mov  r2, r0
        sub  r2, #RADIO_LINES - 1
        jles @top
        cmp  r1, r2
        jgeu @top
        mov  r1, r2
@top:   stw  [radio_top], r1
        mov  r8, #0
@line:  ldw  r9, [radio_top]
        add  r9, r8
        ldw  r0, [item_count]
        cmp  r9, r0
        jgeu @done
        push r8
        ; Where it goes: every other row.
        mov  r4, r8
        shl  r4, #7
        add  r4, #(RADIO_ROW + 2) * 64 + 1
        ext  p6, r4
        shlp p6, #2
        addp p6, #TEXT
        ldw  r0, [radio_item]
        mov  r10, #WHITE_TEXT
        cmp  r0, r9
        jne  @dark
        mov  r6, #'>'
        mov  r7, #GOLD_TEXT
        stp  [p6], p3
        mov  r10, #GOLD_TEXT
@dark:  addp p6, #2 * 4
        mov  r0, #ITEM_SIZE
        mul  p7, r9, r0
        addp p7, #items
        push r10
        pushp p6
        ldp  p0, [p7 + ITEM_LABEL]
        cmpp p0, #0
        jeq  @dial
        call compose_label
        popp p1
        pop  r4
        call print
        jmp  @next
@dial:  movp p1, p6
        ldw  r0, [p7 + ITEM_TUNE]
        mov  r4, r10
        call print_tune
        movp p1, #label
        stp  [compose_at], p1
        movp p1, #label + 28
        stp  [compose_end], p1
        ldw  r8, [p7 + ITEM_KIND]
        ldp  p7, [p7 + ITEM_PORT]
        call add_station
        call end_words
        popp p1
        pop  r4
        addp p1, #8 * 4
        movp p0, #label
        call print
@next:  pop  r8
        add  r8, #1
        cmp  r8, #RADIO_LINES
        jne  @line
@done:  ret
radio_word: .byte "RADIO", 0

; In: r0 = a frequency, p1 = where it goes in the map, r4 = its ink. Changes everything but p7 and r8 to r12.
print_tune:
        push r8
        push r12
        pushp p5
        pushp p7
        push r4
        pushp p1
        movp p1, #label
        stp  [compose_at], p1
        movp p1, #label + 12
        stp  [compose_end], p1
        mov  r8, #3
        call add_tune
        call end_words
        popp p1
        pop  r4
        movp p0, #label
        call print
        popp p7
        popp p5
        pop  r12
        pop  r8
        ret

close_radio:
        mov  r0, #0
        stw  [radio_open], r0
        fill_bytes 0, TEXT + RADIO_ROW * 64 * 4, 11 * 64 * 4
        jmp  show_rate

; What the buttons do with the radio, before the plane gets them. Changes everything.
use_radio:
        ldw  r4, [pressed]
        ldw  r0, [radio_open]
        test r0, r0
        jne  @open
        test r4, #PAD_X
        jeq  @done
        ; Is the controller waiting for an answer?
        ldp  p0, [due]
        cmpp p0, #0
        jne  read_back
        jmp  open_radio
@open:  test r4, #PAD_X | PAD_B
        jeq  @moves
        effect sound_click
        jmp  close_radio
@moves: ldw  r0, [pilot_page]
        test r0, r0
        jne  use_pilot
        test r4, #PAD_Y
        jne  choose_pilot
        ldw  r0, [radio_item]
        test r4, #PAD_DOWN
        jeq  @up
        add  r0, #1
        ldw  r1, [item_count]
        cmp  r0, r1
        jltu @move
        mov  r0, #0
        jmp  @move
@up:    test r4, #PAD_UP
        jeq  @chosen
        sub  r0, #1
        jges @move
        ldw  r0, [item_count]
        sub  r0, #1
@move:  stw  [radio_item], r0
        effect sound_click
        jmp  show_radio
@chosen:
        mov  r1, #ITEM_SIZE
        mul  p7, r0, r1
        addp p7, #items
        ldp  p0, [p7 + ITEM_DO]
        test r4, #PAD_A
        jeq  @hand
        jmp  p0
@hand:  cmpp p0, #choose_hand
        jne  @done
        ; Left and right turn the dial, slowly at first.
        ldw  r1, [PORT1_HELD]
        ldw  r8, [hold_time]
        test r1, #PAD_LEFT | PAD_RIGHT
        jne  @turns
        test r8, r8
        jeq  @done
        mov  r8, #0
        stw  [hold_time], r8
        ldw  r0, [tuned]
        call tune_to
        ; Another station has other lines, and the dial has to stay lit.
        call list_items
        movp p7, #items
        mov  r0, #0
@dial:  ldp  p1, [p7 + ITEM_DO]
        cmpp p1, #choose_hand
        jeq  @found
        addp p7, #ITEM_SIZE
        add  r0, #1
        ldw  r1, [item_count]
        cmp  r0, r1
        jltu @dial
        mov  r0, #0
@found: stw  [radio_item], r0
        jmp  show_radio
@done:  ret
@turns: add  r8, #1
        stw  [hold_time], r8
        mov  r9, #0
        cmp  r8, #1
        jeq  @one
        cmp  r8, #12
        jltu @done
        cmp  r8, #45
        jltu @one
        mov  r9, #20                  ; more than a tenth of a megahertz at a time
@one:   add  r9, #5
        test r1, #PAD_LEFT
        jeq  @right
        neg  r9
@right: ldw  r0, [tuned]
        ; Onto a multiple of 25 kHz, as the dial has them.
        ext  p1, r0
        mov  r4, #5
        mod  r4, p1, r4
        sub  r0, r4
        add  r0, r9
        cmp  r0, #LOWEST_TUNE
        jgeu @low
        mov  r0, #HIGHEST_TUNE
@low:   cmp  r0, #HIGHEST_TUNE
        jleu @high
        mov  r0, #LOWEST_TUNE
@high:  stw  [tuned], r0
        movp p1, #TEXT + (RADIO_ROW * 64 + 7) * 4
        mov  r4, #GOLD_TEXT
        jmp  print_tune

choose_hand:
        ret
choose_pilot:
        mov  r0, #1
        stw  [pilot_page], r0
        effect sound_click
        jmp  show_pilot
choose_dial:
        ldw  r0, [p7 + ITEM_TUNE]
        call tune_to
        effect sound_choose
        ; Now there may be something to say here.
        mov  r0, #0
        stw  [radio_item], r0
        jmp  show_radio
