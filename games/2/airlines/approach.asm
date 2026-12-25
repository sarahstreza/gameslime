; Flights by instruments: the clearance, the controllers who watch them on radar, and the headings that lead
; to a landing beam. Nobody has to see the ground for any of it.
;
; What a controller has said counts once the pilot has said it back. With help it is then set on the autopilot
; as well, so that the pink bars, and the autopilot if it is on, follow it.

        .var ifr, 2                   ; how far this flight is:
IFR_NONE     = 0
IFR_CLEARED  = 1                      ; it has its clearance
IFR_LEFT     = 2                      ; it has taken off, or was sent around
IFR_WAY      = 3                      ; it flies straight to where it goes
IFR_VECTORS  = 4                      ; it gets headings to fly
IFR_APPROACH = 5                      ; it may follow the beam
IFR_TOWER    = 6                      ; and the tower lets it land
        .var ifr_port, 4              ; where to,
        .var ifr_strip, 4             ; and the runway with the beam, or 0,
        .var ifr_end, 2               ; and its end
        .var ifr_low, 2               ; hundreds of feet over the sea at which one gets to the beam,
        .var ifr_high, 2              ; and those on the way there
        .var ifr_away, 4              ; meters to it
        .var ifr_sent, 2              ; 1 if it has been told whom to call next
        .var told_heading, 2          ; the last heading, or 0
        .var told_feet, 2             ; the last height, in hundreds of feet
        .var told_steer, 2            ; and what to steer by
        .var told_time, 2             ; how long ago, in units of 8 pictures

; ---- Where to go ----

; Choose the runway to land by a beam: the longest one whose beam no hill is in. In: p7 = the airport.
; Out: the flag Z is set if it has none. Changes everything.
choose_ils:
        stp  [ifr_port], p7
        movf p0, #1000000
        stp  [@shorter], p0
@again: movp p0, #0
        stp  [ifr_strip], p0
        stp  [@longest], p0
        ldp  p7, [ifr_port]
        ldw  r10, [p7 + AIRPORT_STRIPS]
        ldp  p6, [p7 + AIRPORT_STRIP]
        ldp  p0, [ports]
        addp p6, p0
@strip: ldw  r0, [p6 + STRIP_BEAM]
        test r0, r0
        jeq  @next
        ldp  p0, [p6 + STRIP_LONG]
        ldp  p1, [@longest]
        cmpf p0, p1
        jles @next
        ldp  p1, [@shorter]
        cmpf p0, p1
        jges @next
        stp  [@longest], p0
        stp  [ifr_strip], p6
@next:  addp p6, #STRIP_SIZE
        sub  r10, #1
        jne  @strip
        ldp  p6, [ifr_strip]
        cmpp p6, #0
        jeq  @done
        ldp  p0, [@longest]
        stp  [@shorter], p0
        call landing_end
        stw  [ifr_end], r9
        call find_low
        jeq  @again
@done:  ret
        .var @longest, 4
        .var @shorter, 4

; Out: p0 = the height of the airport in meters.
ifr_field:
        ldp  p0, [ifr_port]
        ldw  r0, [p0 + AIRPORT_FEET]
        exts p0, r0
        itof p0, p0
        mulf p0, #FOOT
        ret

; Which cell of the land is it? In: p0 = meters before the runway, p1 = and to its right, for who lands there.
; Out: r8 and r9 = the cell. Changes everything.
place_before:
        ldp  p7, [ifr_strip]
        ldw  r8, [p7 + STRIP_HEADING]
        ldw  r9, [ifr_end]
        test r9, r9
        jeq  @first
        add  r8, #$8000
@first: ldp  p2, [p7 + STRIP_LONG]
        addf p0, p2                   ; from its middle,
        negf p0                       ; and ahead
        sin  p2, r8
        cos  p3, r8
        movp p5, p0
        mulf p5, p2
        movp p6, p1
        mulf p6, p3
        addf p5, p6                   ; to the east
        mulf p0, p3
        mulf p1, p2
        subf p0, p1                   ; and north
        ldw  r9, [p7 + STRIP_LAT + 2]
        cos  p1, r9
        mulf p1, #CELL_METERS
        divf p5, p1
        ftoi p5, p5
        ldw  r8, [p7 + STRIP_LON + 2]
        add  r8, r10
        divf p0, #CELL_METERS
        ftoi p0, p0
        add  r9, r0
        ret

; How far before the runway is the gate, where a flight at this height meets the glide path, with some room to turn
; before that? In: p0 = the height in meters. Out: p0 = meters. Changes p1.
gate_of:
        pushp p0
        call ifr_field
        popp p1
        subf p1, p0
        mulf p1, #1 / GLIDE
        addf p1, #2500
        movp p0, p1
        cmpf p0, #9000
        jges @done
        movf p0, #9000
@done:  ret

; The lowest height that is safe where one turns to the beam, 1,000 feet over the hills there, and how far away that is.
; The higher it is, the farther away, where there may be higher hills. Out: `ifr_low` and `ifr_gate`, and the flag Z is
; set if there is a hill in the beam or no end to this. Changes everything.
find_low:
        call ifr_field
        divf p0, #FOOT
        addf p0, #700
        stp  [@highest], p0
        movf p0, #9000
        stp  [ifr_gate], p0
@farther:
        movp p7, #@places
@next:  pushp p7
        ldp  p0, [ifr_gate]
        ldp  p1, [p7]
        addf p0, p1
        ldp  p1, [p7 + 4]
        call place_before
        call land_at
        exts p0, r0
        itof p0, p0
        ldp  p1, [@highest]
        cmpf p0, p1
        jles @lower
        stp  [@highest], p0
@lower: popp p7
        addp p7, #8
        cmpp p7, #@places + 15 * 8
        jne  @next
        ldp  p0, [@highest]
        addf p0, #1000
        call round_up
        stw  [ifr_low], r0
        ext  p0, r0
        itof p0, p0
        mulf p0, #100 * FOOT
        call gate_of
        ldp  p1, [ifr_gate]
        cmpf p0, p1
        jles @found
        stp  [ifr_gate], p0
        cmpf p0, #FAR_GATE
        jles @farther
@blocked:
        mov  r0, #0
        test r0, r0
        ret
@found: ; Now along the beam.
        movf p0, #3000
@along: pushp p0
        movf p1, #0
        call place_before
        call land_at
        exts p0, r0
        itof p0, p0
        mulf p0, #FOOT
        addf p0, #40
        pushp p0
        call ifr_field
        popp p1
        subf p1, p0                   ; so high over the airport
        popp p0
        movp p2, p0
        mulf p2, #GLIDE
        cmpf p1, p2
        jgts @blocked
        addf p0, #1200
        ldp  p1, [ifr_gate]
        cmpf p0, p1
        jlts @along
        mov  r0, #1
        test r0, r0
        ret
        .var @highest, 4
        .var ifr_gate, 4              ; meters before the runway
FAR_GATE = 45000.0
; Where one flies before one turns to the beam: meters before the gate, and to its right.
@places: .float -2500.0, 0.0, 0.0, 0.0, 3000.0, 0.0, 6000.0, 0.0, 9000.0, 0.0
        .float -2500.0, 4500.0, 0.0, 4500.0, 3000.0, 4500.0, 6000.0, 4500.0, 9000.0, 4500.0
        .float -2500.0, -4500.0, 0.0, -4500.0, 3000.0, -4500.0, 6000.0, -4500.0, 9000.0, -4500.0

; In: p0 = feet. Out: r0 = that in hundreds, up to the next five of them. Changes p0.
round_up:
        addf p0, #450
        limit p0, 1500.0, 12500.0
        mulf p0, #0.002
        ftoi p0, p0
        mov  r1, #5
        mul  p0, r0, r1
        ret

; A height for the whole way there: 1,000 feet over the hills between here and there. Changes everything.
find_high:
        ldp  p7, [ifr_port]
        mov  r0, #0
        stw  [@most], r0
        mov  r0, #64
@next:  push r0
        ; In 64 steps. The difference of two longitudes is the shorter way around by itself.
        ldw  r1, [p7 + AIRPORT_LON + 2]
        ldw  r8, [lon + 2]
        sub  r1, r8
        muls p1, r1, r0
        sarp p1, #6
        add  r8, r2
        ldw  r1, [p7 + AIRPORT_LAT + 2]
        ldw  r9, [lat + 2]
        sub  r1, r9
        muls p1, r1, r0
        sarp p1, #6
        add  r9, r2
        pushp p7
        call land_at
        popp p7
        ldw  r1, [@most]
        cmp  r0, r1
        jles @lower
        stw  [@most], r0
@lower: pop  r0
        sub  r0, #1
        jne  @next
        ldw  r0, [@most]
        call over_hills
        stw  [ifr_high], r0
        ret
        .var @most, 2

; In: r0 = how high the hills are, in feet. Out: r0 = the height over them, in hundreds of feet, and not lower than
; `ifr_low`. Changes p0 and p1.
over_hills:
        exts p0, r0
        itof p0, p0
        addf p0, #1000
        call round_up
        ldw  r1, [ifr_low]
        cmp  r0, r1
        jges @done
        mov  r0, r1
@done:  ret

; Which height is safe on the next 50 km to some cell, or to there if it is closer? In: r8 and r9 = the cell.
; Out: r0 = hundreds of feet. Changes everything.
find_safe:
        ldw  r0, [lon + 2]
        sub  r8, r0
        ldw  r0, [lat + 2]
        sub  r9, r0
@long:  mov  r0, r8
        add  r0, #96
        cmp  r0, #192
        jgtu @half
        mov  r0, r9
        add  r0, #96
        cmp  r0, #192
        jleu @near
@half:  sar  r8, #1
        sar  r9, #1
        jmp  @long
@near:  stw  [@east], r8
        stw  [@north], r9
        mov  r0, #0
        stw  [@most], r0
        mov  r0, #16
@next:  stw  [@step], r0
        movp p7, #@around
@place: pushp p7
        ldw  r0, [@step]
        ldw  r1, [@east]
        ldw  r8, [lon + 2]
        muls p1, r1, r0
        sarp p1, #4
        add  r8, r2
        ldw  r1, [@north]
        ldw  r9, [lat + 2]
        muls p1, r1, r0
        sarp p1, #4
        add  r9, r2
        ldw  r1, [p7]
        add  r8, r1
        ldw  r1, [p7 + 2]
        add  r9, r1
        call land_at
        ldw  r1, [@most]
        cmp  r0, r1
        jles @lower
        stw  [@most], r0
@lower: popp p7
        addp p7, #4
        cmpp p7, #@around + 5 * 4
        jne  @place
        ldw  r0, [@step]
        sub  r0, #1
        jges @next
        ldw  r0, [@most]
        jmp  over_hills
        .var @most, 2
        .var @east, 2
        .var @north, 2
        .var @step, 2
@around: .word 0, 0, 4, 4, -4, 4, 4, -4, -4, -4

; How far is it? Out: p0 = meters. Changes p1, p2 and p7.
measure_ifr:
        ldp  p7, [ifr_port]
        call from_plane
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p0, p0
        stp  [ifr_away], p0
        ret

; ---- Which heading leads to the beam? ----

        .var way_heading, 2           ; the best one now, from true north
        .var way_before, 4            ; meters before the runway
        .var way_feet, 2              ; hundreds of feet
        .var way_close, 2             ; 1 if it is time for the beam
SIDE_FAR   = 7000.0                   ; one turns to the beam from here: so many meters before the gate,
SIDE_ASIDE = 4500.0                   ; and to its side. Faster planes need more room to turn

; Changes everything.
find_way:
        mov  r0, #0
        stw  [way_close], r0
        ldp  p7, [ifr_strip]
        ldw  r8, [ifr_end]
        call from_strip
        stp  [way_before], p2
        push r9
        ; The gate is where a level flight meets the glide path, and some way before that.
        movp p5, p1                   ; to the right
        movp p6, p2                   ; before
        ldp  p1, [ifr_gate]
        stp  [@before], p1
        movf p0, #0
        stp  [@aside], p0
        movp p2, p6
        subf p2, p1                   ; how far the plane is before the gate
        movp p3, p5
        absf p3
        cmpf p2, #500
        jles @side
        movp p0, p2
        mulf p0, #0.7
        cmpf p3, p0
        jgts @side
        ; Straight to the gate.
        negf p5
        atan2 r8, p5, p2
        ldp  p0, [plane]
        ldp  p0, [p0 + P_PATTERN]
        mulf p0, #9000
        cmpf p2, p0
        jges @on
        mov  r0, #1
        stw  [way_close], r0
        jmp  @on
@side:  ; First beside it, on the side where the plane is.
        ldp  p3, [plane]
        ldp  p3, [p3 + P_PATTERN]
        movf p0, #SIDE_ASIDE
        mulf p0, p3
        mulf p3, #SIDE_FAR
        cmpf p5, #0
        jges @right
        negf p0
@right: stp  [@aside], p0
        ldp  p1, [@before]
        addf p1, p3
        stp  [@before], p1
        subf p0, p5                   ; to the right,
        subf p2, p3                   ; and ahead
        atan2 r8, p0, p2
@on:    pop  r9
        add  r9, r8
        ; Turn into the wind, so that it does not carry the plane away.
        ldp  p2, [air_speed]
        addf p2, #5
        sin  p0, r9
        mulf p0, p2
        ldp  p1, [wind_x]
        subf p0, p1
        cos  p1, r9
        mulf p1, p2
        ldp  p2, [wind_z]
        subf p1, p2
        atan2 r9, p0, p1
        stw  [way_heading], r9
        ; And the height for that.
        ldp  p0, [@before]
        ldp  p1, [@aside]
        call place_before
        call find_safe
        stw  [way_feet], r0
        ret
        .var @before, 4
        .var @aside, 4

; Out: r0 = that heading as a controller says it: magnetic, in tens of degrees, from 10 to 360. Changes p0 and p1.
round_way:
        ldw  r0, [way_heading]
        ldw  r1, [north_here]
        sub  r0, r1
        call degrees_of
        divf p0, #10
        addf p0, #0.5
        ftoi p0, p0
        cmp  r0, #0
        jne  @some
        mov  r0, #36
@some:  mov  r1, #10
        mul  p0, r0, r1
        ret

; ---- What the pilot can ask for ----

; On the ground: is there a clearance for a flight to the airport from the map? Out: r0 = 1 if so. Changes p0 and p1.
may_clear:
        ldw  r0, [ifr]
        test r0, r0
        jne  @no
        ldp  p0, [goal]
        cmpp p0, #0
        jeq  @no
        ldp  p1, [station_port]
        cmpp p0, p1
        jeq  @no
        ldw  r2, [p1 + AIRPORT_RADIO]
        test r2, #HAS_TOWER
        jeq  @no
        mov  r0, #1
        ret
@no:    mov  r0, #0
        ret

; The lines for this, before the others. Changes everything.
list_ifr:
        ldw  r0, [station_kind]
        cmp  r0, #APPROACH
        jeq  @radar
        ldw  r1, [wheels_down]
        test r1, r1
        jeq  @tower
        ; Who has nobody for clearances gives them on the next frequency that there is.
        ldp  p7, [station_port]
        cmp  r0, #DELIVERY
        jeq  @clears
        ldw  r2, [p7 + AIRPORT_TUNES + DELIVERY * 2]
        test r2, r2
        jne  @done
        cmp  r0, #GROUND
        jeq  @clears
        ldw  r2, [p7 + AIRPORT_TUNES + GROUND * 2]
        test r2, r2
        jne  @done
        cmp  r0, #TOWER
        jne  @done
@clears:
        call may_clear
        test r0, r0
        jeq  @done
        item ask_ifr, ifr_label
@done:  ret
@tower: cmp  r0, #TOWER
        jne  @done
        ldw  r1, [ifr]
        cmp  r1, #IFR_TOWER
        jne  @done
        ldw  r1, [atc]
        cmp  r1, #ATC_LAND
        jeq  @done
        item ask_beam, beam_label
        ret
@radar: ldw  r0, [wheels_down]
        test r0, r0
        jne  @done
        ldw  r0, [ifr]
        test r0, r0
        jeq  @new
        ldw  r0, [contacted]
        test r0, r0
        jne  @drop
        item ask_radar, check_in_label
        ret
@drop:  item ask_drop, drop_label
        ret
@new:   call close_ils
        jeq  @done
        item ask_ils, ils_label
        ret
ifr_label:  .byte "IFR CLEARANCE", SAY_TO_GOAL, 0
beam_label: .byte "CHECK IN ON THE ", SAY_ILS, 0
drop_label: .byte "CANCEL IFR", 0
ils_label:  .byte "REQUEST ", SAY_ILS, " AT ", SAY_IFR_PORT, 0

; Which airport with a beam does this controller have? The one from the map if it is close, or the closest one.
; Out: the flag Z is set if there is none. Changes everything.
close_ils:
        ldp  p7, [goal]
        call @here
        jne  @done
        ldp  p7, [near_ports + NEAR_PORT]
        call @here
        jne  @done
        ldp  p7, [near_ports + NEAR_SIZE + NEAR_PORT]
        call @here
        jne  @done
        ldp  p7, [station_port]
@here:  cmpp p7, #0
        jeq  @done
        ldp  p0, [station_port]
        ldp  p0, [p0 + AIRPORT_RADAR]
        ldp  p1, [p7 + AIRPORT_RADAR]
        cmpp p0, p1
        jne  @no
        pushp p7
        stp  [ifr_port], p7
        call measure_ifr
        popp p7
        cmpf p0, #80000
        jgts @no
        jmp  choose_ils
@no:    mov  r0, #0
        test r0, r0
@done:  ret

; ---- The clearance ----

ask_ifr:
        call close_radio
        say  ifr_text
        answer @clears
        ret
@clears:
        ldp  p7, [goal]
        call choose_ils
        jne  @beam
        mov  r0, #30
        stw  [ifr_low], r0
@beam:  call find_high
        call new_squawk
        ; First only as high as here: from the runway one sees the hills.
        ldp  p7, [station_port]
        ldw  r0, [p7 + AIRPORT_FEET]
        exts p0, r0
        itof p0, p0
        addf p0, #2600
        call round_up
        ldw  r1, [ifr_high]
        cmp  r0, r1
        jles @first
        mov  r0, r1
@first: stw  [told_feet], r0
        mov  r0, #STEER_HEADING
        stw  [told_steer], r0
        ldw  r0, [use_end]
        ldp  p7, [use_strip]
        ldw  r9, [p7 + STRIP_HEADING]
        test r0, r0
        jeq  @same
        add  r9, #$8000
@same:  stw  [way_heading], r9
        call round_way
        stw  [told_heading], r0
        mov  r0, #0
        stw  [ifr_sent], r0
        mov  r0, #IFR_CLEARED
        stw  [ifr], r0
        call american_here
        movp p0, #ifr_reply_us
        jne  @say
        movp p0, #ifr_reply_else
@say:   movp p1, #ifr_back
        movp p2, #@correct
        jmp  reply
@correct:
        call set_told
        ldw  r0, [station_kind]
        ldp  p0, [station_port]
        stp  [next_port], p0
        mov  r2, #GROUND
        ldw  r1, [p0 + AIRPORT_TUNES + GROUND * 2]
        test r1, r1
        jne  @send
        mov  r2, #TOWER
@send:  stw  [next_kind], r2
        ldw  r1, [station_kind]
        cmp  r1, r2
        jeq  @stay
        replies correct_reply, next_back
@stay:  replies stays_reply, 0
ifr_text:       .byte SAY_STATION, ", ", SAY_FULL, ", REQUEST IFR CLEARANCE", SAY_TO_GOAL, SAY_WITH, ".", 0
ifr_reply_us:   .byte SAY_FULL, ", CLEARED TO ", SAY_IFR_PORT, " AIRPORT, RADAR VECTORS, THEN DIRECT. ", SAY_LEVEL
                .byte ", EXPECT ", SAY_IFR_HIGH, " 10 MINUTES AFTER DEPARTURE. SQUAWK ", SAY_SQUAWK, ".", 0
ifr_reply_else: .byte SAY_FULL, ", CLEARED TO ", SAY_IFR_PORT, ", DIRECT, FLIGHT PLANNED LEVEL ", SAY_IFR_HIGH, " FEET. "
                .byte SAY_LEVEL, ". SQUAWK ", SAY_SQUAWK, ".", 0
ifr_back:       .byte "CLEARED TO ", SAY_IFR_PORT, ", ", SAY_LEVEL, ", SQUAWK ", SAY_SQUAWK, ", ", SAY_ME, ".", 0
correct_reply:  .byte SAY_ME, ", READBACK CORRECT. CONTACT ", SAY_NEXT, " WHEN READY TO TAXI.", 0
stays_reply:    .byte SAY_ME, ", READBACK CORRECT. REPORT READY TO TAXI.", 0

; With help, what was said is set at once. Without, the pilot does that. Changes p0.
set_told:
        ldw  r0, [helped]
        test r0, r0
        jeq  @done
        ldw  r0, [told_heading]
        test r0, r0
        jeq  @high
        stw  [want_heading], r0
@high:  ldw  r0, [told_feet]
        stw  [want_feet], r0
        mov  r0, #3
        stw  [wants_set], r0
        mov  r0, #0
        stw  [on_glide], r0
        ldw  r0, [told_steer]
        stw  [steer_by], r0
        cmp  r0, #STEER_NAV
        jne  @done
        mov  r0, #NAV_BEAM
        stw  [nav + NAV_KIND], r0
        ldw  r0, [ifr_end]
        stw  [nav + NAV_END], r0
        ldp  p0, [ifr_strip]
        stp  [nav + NAV_PLACE], p0
        ldp  p0, [ifr_port]
        stp  [nav + NAV_PORT], p0
@done:  ret

; ---- On the frequency of approach control ----

ask_ils:
        call close_radio
        say  ils_text
        answer start_vectors
        ret
ils_text: .byte SAY_STATION, ", ", SAY_FULL, ", ", SAY_PLACE, ", ", SAY_HEIGHT, ", REQUEST ", SAY_ILS, " AT ", SAY_IFR_PORT, ".", 0

; The first heading. Changes everything.
start_vectors:
        mov  r0, #0
        stw  [squawk], r0
        mov  r0, #IFR_VECTORS
        stw  [ifr], r0
        mov  r0, #STEER_HEADING
        stw  [told_steer], r0
        call find_way
        call tell_way
        movp p0, #first_reply
        movp p1, #vector_back
        movp p2, #set_told
        jmp  reply
first_reply: .byte SAY_ME, ", ", SAY_STATION, ", RADAR CONTACT. ", SAY_TURN, ", ", SAY_LEVEL, ", VECTORS ", SAY_ILS, ".", 0
vector_back: .byte SAY_TURN, ", ", SAY_LEVEL, ", ", SAY_ME, ".", 0

; Changes p0 and p1.
tell_way:
        call round_way
        stw  [told_heading], r0
        ldw  r0, [way_feet]
        stw  [told_feet], r0
        mov  r0, #0
        stw  [told_time], r0
        ret

ask_radar:
        call close_radio
        say  radar_text
        answer @hears
        ret
@hears: mov  r0, #0
        stw  [ifr_sent], r0
        stw  [squawk], r0
        call measure_ifr
        ldp  p0, [ifr_strip]
        cmpp p0, #0
        jeq  @way
        ldp  p0, [ifr_away]
        cmpf p0, #VECTORS_FROM
        jles start_vectors
@way:   ; Straight there.
        mov  r0, #IFR_WAY
        stw  [ifr], r0
        ldp  p0, [ifr_port]
        stp  [goal], p0
        mov  r0, #0
        stw  [told_heading], r0
        call find_high
        ldw  r0, [ifr_high]
        stw  [told_feet], r0
        mov  r0, #STEER_MARK
        stw  [told_steer], r0
        movp p0, #direct_reply
        movp p1, #direct_back
        movp p2, #set_told
        jmp  reply
radar_text:   .byte SAY_STATION, ", ", SAY_FULL, ", ", SAY_HEIGHT, ".", 0
direct_reply: .byte SAY_ME, ", ", SAY_STATION, ", RADAR CONTACT. PROCEED DIRECT ", SAY_IFR_PORT, ", ", SAY_LEVEL, ".", 0
direct_back:  .byte "DIRECT ", SAY_IFR_PORT, ", ", SAY_LEVEL, ", ", SAY_ME, ".", 0
VECTORS_FROM = 60000.0                ; meters

ask_drop:
        call close_radio
        say  drop_text
        answer @ends
        ret
@ends:  mov  r0, #IFR_NONE
        stw  [ifr], r0
        replies drop_reply, cancel_back
drop_text:  .byte SAY_ME, ", CANCEL IFR.", 0
drop_reply: .byte SAY_ME, ", IFR CANCELLATION RECEIVED, SQUAWK VFR, FREQUENCY CHANGE APPROVED.", 0

ask_beam:
        call close_radio
        say  beam_text
        answer clear_landing
        ret
beam_text: .byte SAY_STATION, ", ", SAY_FULL, ", ", SAY_ILS, ".", 0

; What they say unasked, when nobody talks and the plane is in the air. In: r0 = `ifr`. Changes everything.
watch_ifr:
        ldw  r2, [told_time]
        add  r2, #1
        jeq  @long
        stw  [told_time], r2
@long:  cmp  r0, #IFR_CLEARED
        jne  @radar
        ; Off the ground, the tower sends it to the radar.
        ldp  p0, [above_ground]
        cmpf p0, #180
        jles @done
        mov  r0, #IFR_LEFT
        stw  [ifr], r0
        mov  r0, #0
        stw  [squawk], r0
        stw  [atc], r0
        ldp  p0, [station_port]
        cmpp p0, #0
        jeq  @done
        ldw  r2, [station_kind]
        cmp  r2, #TOWER
        jne  @done
        stp  [next_port], p0
        mov  r2, #APPROACH
        stw  [next_kind], r2
        replies tower_reply, next_back
@radar: ldw  r1, [station_kind]
        cmp  r1, #APPROACH
        jne  @done
        ldw  r1, [contacted]
        test r1, r1
        jeq  @done
        cmp  r0, #IFR_WAY
        jeq  @way
        cmp  r0, #IFR_VECTORS
        jeq  @vectors
        cmp  r0, #IFR_APPROACH
        jeq  @approach
@done:  ret

@way:   ldw  r0, [told_time]
        cmp  r0, #40
        jltu @no_hill
        mov  r0, #0
        stw  [told_time], r0
        ldp  p7, [ifr_port]
        ldw  r8, [p7 + AIRPORT_LON + 2]
        ldw  r9, [p7 + AIRPORT_LAT + 2]
        call find_safe
        ldw  r1, [told_feet]
        cmp  r0, r1
        jles @no_hill
        stw  [told_feet], r0
        movp p0, #climb_reply
        movp p1, #level_back
        movp p2, #set_told
        jmp  reply
@no_hill:
        call measure_ifr
        ldw  r0, [ifr_sent]
        test r0, r0
        jne  @done
        ldp  p0, [ifr_away]
        ldp  p1, [ifr_strip]
        cmpp p1, #0
        jeq  @no_beam
        cmpf p0, #VECTORS_FROM
        jgts @far
        ; Is this the controller there? Otherwise that one is next.
        ldp  p0, [ifr_port]
        ldp  p1, [station_port]
        ldp  p2, [p0 + AIRPORT_RADAR]
        ldp  p3, [p1 + AIRPORT_RADAR]
        cmpp p2, p3
        jeq  start_vectors
        call @next_one
        replies tower_reply, next_back
@far:   ldp  p0, [station_away]
        cmpf p0, #75000
        jles @done
        call @next_one
        replies alone_reply, alone_back
@no_beam:
        cmpf p0, #15000
        jgts @far
        ; It has to be found by sight.
        mov  r0, #IFR_NONE
        stw  [ifr], r0
        ldp  p0, [ifr_port]
        stp  [next_port], p0
        mov  r2, #TOWER
        stw  [next_kind], r2
        replies sight_reply, next_back
@next_one:
        mov  r0, #1
        stw  [ifr_sent], r0
        ldp  p0, [ifr_port]
        stp  [next_port], p0
        mov  r2, #APPROACH
        stw  [next_kind], r2
        ret

@vectors:
        call find_way
        ldw  r0, [way_close]
        test r0, r0
        jne  @clear
        ; There may be a hill, or it may go lower now.
        ldw  r1, [told_time]
        ldw  r0, [way_feet]
        ldw  r2, [told_feet]
        cmp  r0, r2
        jeq  @same_height
        jgts @height
        cmp  r1, #100
        jgeu @height
@same_height:
        call round_way
        ldw  r1, [told_time]
        cmp  r1, #40
        jltu @done
        ; Another heading, if it is another one by 20 degrees.
        ldw  r1, [told_heading]
        sub  r0, r1
        call @turned
        cmp  r0, #20
        jges @again
        ; Or the same, if the pilot does not follow it.
        ldw  r1, [told_time]
        cmp  r1, #300
        jltu @done
        call heading_degrees
        ftoi p0, p0
        ldw  r1, [told_heading]
        sub  r0, r1
        call @turned
        cmp  r0, #35
        jlts @done
@again: call tell_way
        movp p0, #turn_reply
        movp p1, #turn_back
@orders:
        movp p2, #set_told
        jmp  reply
@height: ; Another height, and another heading if there is one.
        ldw  r1, [told_heading]
        push r1
        call tell_way
        pop  r1
        movp p2, #level_reply
        movp p3, #level_back
        ldw  r0, [told_heading]
        cmp  r0, r1
        jeq  @orders_too
        movp p2, #both_reply
        movp p3, #vector_back
@orders_too:
        movp p0, p2
        movp p1, p3
        jmp  @orders
@turned: ; In: r0 = degrees. Out: how many at least, from 0 to 180. Changes r1.
        cmp  r0, #0
        jges @plus
        neg  r0
@plus:  cmp  r0, #180
        jles @less
        mov  r1, #360
        sub  r1, r0
        mov  r0, r1
@less:  ret
@clear: call tell_way
        mov  r0, #IFR_APPROACH
        stw  [ifr], r0
        mov  r0, #STEER_NAV
        stw  [told_steer], r0
        call american_here
        movp p0, #clear_reply_us
        jne  @cleared
        movp p0, #clear_reply_else
@cleared:
        movp p1, #clear_back
        movp p2, #set_told
        jmp  reply

@approach:
        ldp  p7, [ifr_strip]
        ldw  r8, [ifr_end]
        call from_strip
        cmpf p2, #1500
        jles @missed
        absf p1
        movp p0, p2
        mulf p0, #0.03
        addf p0, #60
        cmpf p1, p0
        jgts @aside
        cmpf p2, #13000
        jgts @done
        ; It is on the beam, so the tower takes it.
        mov  r0, #IFR_TOWER
        stw  [ifr], r0
        ldp  p0, [ifr_port]
        stp  [use_port], p0
        stp  [next_port], p0
        ldp  p1, [ifr_strip]
        stp  [use_strip], p1
        ldw  r1, [ifr_end]
        stw  [use_end], r1
        mov  r1, #ATC_INBOUND
        stw  [atc], r1
        mov  r1, #0
        stw  [follows], r1
        stw  [touch_goes], r1
        stw  [landed_here], r1
        mov  r1, #TOWER
        stw  [next_kind], r1
        ldp  p0, [ifr_port]           ; r1 is a part of p0
        ldw  r1, [p0 + AIRPORT_RADIO]
        test r1, #HAS_TOWER
        jeq  @alone
        replies tower_reply, next_back
@alone: replies advisory_reply, advisory_back
@aside: ; Has it flown through the beam?
        mulf p2, #0.3
        cmpf p1, p2
        jles @done
@missed:
        mov  r0, #IFR_VECTORS
        stw  [ifr], r0
        mov  r0, #STEER_HEADING
        stw  [told_steer], r0
        mov  r0, #1000                ; the next heading comes at once
        stw  [told_time], r0
        mov  r0, #0
        stw  [told_heading], r0
        ret
turn_reply:     .byte SAY_ME, ", ", SAY_TURN, ".", 0
turn_back:      .byte SAY_TURN, ", ", SAY_ME, ".", 0
both_reply:     .byte SAY_ME, ", ", SAY_TURN, ", ", SAY_LEVEL, ".", 0
level_reply:    .byte SAY_ME, ", ", SAY_LEVEL, ".", 0
climb_reply:    .byte SAY_ME, ", ", SAY_LEVEL, " DUE TO TERRAIN.", 0
level_back:     .byte SAY_LEVEL, ", ", SAY_ME, ".", 0
clear_reply_us: .byte SAY_ME, ", ", SAY_WAY_MILES, " FROM THE RUNWAY, ", SAY_TURN, ", MAINTAIN ", SAY_TOLD_HEIGHT
                .byte " UNTIL ESTABLISHED ON THE LOCALIZER, CLEARED ", SAY_ILS, " APPROACH.", 0
clear_reply_else: .byte SAY_ME, ", ", SAY_WAY_MILES, " FROM TOUCHDOWN, ", SAY_TURN, ", CLEARED ", SAY_ILS, " APPROACH, MAINTAIN "
                .byte SAY_TOLD_HEIGHT, " FEET UNTIL ESTABLISHED.", 0
clear_back:     .byte SAY_TURN, ", CLEARED ", SAY_ILS, " APPROACH, ", SAY_ME, ".", 0
alone_reply:    .byte SAY_ME, ", RESUME OWN NAVIGATION, CONTACT ", SAY_NEXT, " WITHIN 50 MILES.", 0
alone_back:     .byte "OWN NAVIGATION, ", SAY_NEXT, ", ", SAY_ME, ".", 0
sight_reply:    .byte SAY_ME, ", ", SAY_IFR_PORT, " AIRPORT, ", SAY_AHEAD, ". CLEARED VISUAL APPROACH, CONTACT ", SAY_NEXT, ".", 0
advisory_reply: .byte SAY_ME, ", CHANGE TO ADVISORY FREQUENCY APPROVED. GOOD DAY.", 0
advisory_back:  .byte "GOOD DAY, ", SAY_ME, ".", 0

; Around again, from the tower. Changes everything.
send_to_radar:
        mov  r0, #IFR_LEFT
        stw  [ifr], r0
        mov  r0, #0
        stw  [atc], r0
        stw  [path_count], r0
        ldw  r0, [ifr_low]
        stw  [told_feet], r0
        mov  r0, #STEER_HEADING
        stw  [told_steer], r0
        ldp  p7, [ifr_strip]
        ldw  r9, [p7 + STRIP_HEADING]
        ldw  r8, [ifr_end]
        test r8, r8
        jeq  @same
        add  r9, #$8000
@same:  stw  [way_heading], r9
        call round_way
        stw  [told_heading], r0
        ldp  p0, [ifr_port]
        stp  [next_port], p0
        mov  r2, #APPROACH
        stw  [next_kind], r2
        movp p0, #missed_reply
        movp p1, #missed_back
        movp p2, #set_told
        jmp  reply
missed_reply: .byte SAY_ME, ", FLY RUNWAY HEADING, ", SAY_LEVEL, ", CONTACT ", SAY_NEXT, ".", 0
missed_back:  .byte "RUNWAY HEADING, ", SAY_LEVEL, ", ", SAY_NEXT, ", ", SAY_ME, ".", 0

; ---- What the templates stand for ----

say_ils:
        add_text ils_name
        ldp  p0, [ifr_strip]
        cmpp p0, #0
        jeq  @done
        ldw  r2, [ifr_end]
        ext  p1, r2
        addp p0, p1
        addp p0, #STRIP_NAMES
        jmp  add_words
@done:  ret
ils_name: .byte "ILS RUNWAY ", 0

say_ifr_port:
        ldp  p0, [ifr_port]
        cmpp p0, #0
        jeq  @done
        addp p0, #AIRPORT_CALL
        jmp  add_words
@done:  ret

; "TURN LEFT HEADING 230"
say_turn:
        call heading_degrees
        ftoi p0, p0
        ldw  r2, [told_heading]
        sub  r2, r0                   ; how far to the right
        cmp  r2, #180
        jles @over
        sub  r2, #360
@over:  cmp  r2, #-180
        jges @under
        add  r2, #360
@under: movp p0, #fly_name
        cmp  r2, #-6
        jges @right
        movp p0, #turn_left_name
@right: cmp  r2, #6
        jles @say
        movp p0, #turn_right_name
@say:   call add_words
        ldw  r0, [told_heading]
        ext  p0, r0
        mov  r8, #3
        jmp  add_number
fly_name:        .byte "FLY HEADING ", 0
turn_left_name:  .byte "TURN LEFT HEADING ", 0
turn_right_name: .byte "TURN RIGHT HEADING ", 0

; "CLIMB AND MAINTAIN 3000", or elsewhere "CLIMB TO 3000 FEET"
say_level:
        call american_here
        mov  r9, #0
        jne  @here
        mov  r9, #12
@here:  ldw  r0, [told_feet]
        ext  p0, r0
        itof p0, p0
        mulf p0, #100 * FOOT
        ldp  p1, [plane_y]
        subf p0, p1
        mov  r8, #0
        cmpf p0, #60
        jgts @up
        mov  r8, #4
        cmpf p0, #-60
        jlts @up
        mov  r8, #8
@up:    push r9
        add  r8, r9
        ext  p1, r8
        addp p1, #@names
        ldp  p0, [p1]
        call add_words
        call say_told_height
        pop  r9
        test r9, r9
        jeq  @done
        add_text feet_name
@done:  ret
@names: .long @up_us, @down_us, @stay, @up_else, @down_else, @stay
@up_us:     .byte "CLIMB AND MAINTAIN ", 0
@down_us:   .byte "DESCEND AND MAINTAIN ", 0
@stay:      .byte "MAINTAIN ", 0
@up_else:   .byte "CLIMB TO ", 0
@down_else: .byte "DESCEND TO ", 0

say_ifr_high:
        ldw  r0, [ifr_high]
        jmp  hundreds
say_told_height:
        ldw  r0, [told_feet]
hundreds:
        mov  r2, #100
        mul  p0, r0, r2
        mov  r8, #3
        jmp  add_number

say_way_miles:
        ldp  p0, [way_before]
        jmp  add_miles
