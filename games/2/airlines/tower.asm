; Air traffic control: which runway is in use, what the pilot can say to each station, what it answers,
; and the green mark that leads the way.
;
; Nobody has to talk. A controller who is not asked says nothing, and nothing here ever ends a flight.

        .var use_port, 4              ; the airport that the next three belong to
        .var use_strip, 4             ; the runway in use, or 0
        .var use_end, 2               ; 0 to land with its heading, or 4 for the other way: what its name is behind
        .var pattern_side, 2          ; 0 if one turns to the left before landing, or 1
        .var entry, 2                 ; how to come in:
STRAIGHT_IN = 0
BY_BASE     = 1
BY_DOWNWIND = 2

        .var atc, 2                   ; what the controllers of `use_port` have allowed:
ATC_NONE    = 0
ATC_TAXI    = 1                       ; to taxi to the runway
ATC_TAKEOFF = 2
ATC_INBOUND = 3                       ; to come in, but not to land yet
ATC_LAND    = 4
ATC_DOWN    = 5                       ; it has landed, and should leave the runway
ATC_PARK    = 6                       ; to taxi to parking
ATC_HOLD    = 7                       ; to wait before the runway until others are gone
        .var follows, 2               ; 1 if somebody else lands first, and the pilot knows
        .var stays_near, 2            ; 1 if it goes around the airport after the takeoff
        .var touch_goes, 2            ; 1 if it may take off again after touching down
        .var landed_here, 2           ; 1 once it has come down after flying
        .var squawk, 2                ; the code by which approach control knows the plane, or 0
        .var seen_goal, 2             ; 1 once approach control has asked for it, 2 once the pilot sees it

        .var due, 4                   ; what the controller waits to hear again, or 0
        .var after_read, 4            ; what happens once that was said, or 0
        .var said_last, 4             ; 0 as long as there is nothing to repeat
        .var good_calls, 2            ; how often the pilot has said what was due

; ---- The runway in use ----

; At another airport than before, choose one. In: p7 = the airport. Changes everything.
use_airport:
        ldp  p0, [use_port]
        cmpp p0, p7
        jeq  @same
        stp  [use_port], p7
        mov  r0, #0
        stw  [by_middle], r0
        mov  r0, #ATC_NONE
        stw  [atc], r0
        stw  [landed_here], r0
        ; The one with the most wind from ahead. A long one makes up for a little of that.
        movf p0, #-1000
        stp  [best_wind], p0
        ldw  r8, [p7 + AIRPORT_STRIPS]
        ldp  p6, [p7 + AIRPORT_STRIP]
        ldp  p0, [ports]
        addp p6, p0
@strip: ldw  r9, [p6 + STRIP_HEADING]
        sin  p0, r9
        ldp  p1, [wind_x]
        mulf p0, p1
        cos  p1, r9
        ldp  p2, [wind_z]
        mulf p1, p2
        addf p0, p1                   ; the wind from behind for its first end
        ; But nobody sends a big plane to a runway that is too short for it, if there is another.
        ldp  p5, [p6 + STRIP_LONG]
        ldp  p1, [plane]
        ldp  p1, [p1 + P_NEEDS]
        mulf p1, #-0.3
        addf p1, p5
        limit p1, -500.0, 0.0
        mulf p1, #0.1
        limit p5, 0.0, 1300.0
        mulf p5, #0.003
        addf p5, p1
        mov  r9, #4                   ; r9 is not a part of p5
        movp p1, p0
        addf p1, p5
        call @better
        mov  r9, #0
        movp p1, p5
        subf p1, p0
        call @better
        addp p6, #STRIP_SIZE
        sub  r8, #1
        jne  @strip
@same:  ret
@better:
        ldp  p2, [best_wind]
        cmpf p1, p2
        jles @worse
        stp  [best_wind], p1
        stp  [use_strip], p6
        stw  [use_end], r9
@worse: ret
        .var best_wind, 4

; ---- Where the plane is around that runway ----

        .var pattern_leg, 2                   ; the part of the traffic pattern that it flies, or 0
LEG_NONE     = 0
LEG_FINAL    = 1
LEG_DOWNWIND = 2
LEG_BASE     = 3
        .var leg_ahead, 4             ; meters ahead of the middle of the runway, in the direction of a landing,
        .var leg_aside, 4             ; to its right,
        .var leg_before, 4            ; and before its start
        .var leg_turn, 2              ; its heading, from that of the runway

; Changes everything.
find_leg:
        mov  r0, #LEG_NONE
        stw  [pattern_leg], r0
        ldp  p7, [use_strip]
        cmpp p7, #0
        jeq  @done
        call from_plane
        ldw  r9, [p7 + STRIP_HEADING]
        ldw  r8, [use_end]
        test r8, r8
        jeq  @first
        add  r9, #$8000
@first: sin  p5, r9
        cos  p6, r9
        movp p2, p0
        mulf p2, p5
        movp p3, p1
        mulf p3, p6
        addf p2, p3
        negf p2
        stp  [leg_ahead], p2
        mulf p0, p6
        mulf p1, p5
        subf p0, p1
        negf p0
        stp  [leg_aside], p0
        ldp  p3, [p7 + STRIP_LONG]
        movp p5, p2
        addf p5, p3
        negf p5
        stp  [leg_before], p5
        ldw  r8, [plane_angles + 2]
        sub  r8, r9
        stw  [leg_turn], r8
        ; Which quarter does it fly to? 0 is along the runway, 1 to the right.
        add  r8, #$2000
        shr  r8, #14
        ldp  p1, [above_ground]
        cmpf p1, #15
        jles @done
        movp p1, p0
        absf p1
        cmp  r8, #0
        jne  @turned
        cmpf p5, #-100
        jlts @done
        cmpf p5, #16000
        jgts @done
        movp p2, p5
        mulf p2, #0.25
        addf p2, #250
        cmpf p1, p2
        jgts @done
        mov  r0, #LEG_FINAL
        stw  [pattern_leg], r0
@done:  ret
@turned:
        cmpf p1, #6000
        jgts @done
        mov  r9, #0
        cmpf p0, #0
        jlts @left
        mov  r9, #1
@left:  cmp  r8, #2
        jeq  @down
        ; To the right on the left side, or the other way around.
        cmpf p5, #400
        jlts @done
        cmpf p5, #9000
        jgts @done
        mov  r2, r9
        shl  r2, #1
        add  r2, #1
        cmp  r8, r2
        jne  @done
        mov  r0, #LEG_BASE
        jmp  @keep
@down:  cmpf p1, #400
        jlts @done
        absf p2
        addf p3, #2500
        cmpf p2, p3
        jgts @done
        mov  r0, #LEG_DOWNWIND
@keep:  stw  [pattern_leg], r0
        stw  [pattern_side], r9
        ret

; How should the plane come in from where it is? Sets `entry` and `pattern_side`. Changes everything.
choose_entry:
        call find_leg
        ldw  r0, [pattern_leg]
        cmp  r0, #LEG_DOWNWIND
        jeq  @down
        mov  r8, #0
        ldp  p0, [leg_aside]
        cmpf p0, #0
        jlts @left
        mov  r8, #1
@left:  stw  [pattern_side], r8
        absf p0
        ldp  p1, [leg_before]
        cmpf p1, #3500
        jles @down
        movp p2, p1
        mulf p2, #0.6
        mov  r0, #STRAIGHT_IN
        cmpf p0, p2
        jles @set
        mov  r0, #BY_BASE
        jmp  @set
@down:  mov  r0, #BY_DOWNWIND
@set:   stw  [entry], r0
        ret

; ---- The way ----

; The green mark goes from point to point: around the airport to its runway, or along the taxiway.
        .var path, 8 * 12
        .var path_count, 2
        .var path_at, 2               ; the point that it is over
        .var path_kind, 2
PATH_TAXI   = 0
PATH_FLY    = 1
PATH_PARK   = 2
PATH_LON    = 0
PATH_LAT    = 4
PATH_HIGH   = 8                       ; meters over the sea
PATH_SIZE   = 12
MOST_PATH   = 8
        .var path_strip, 4            ; the runway from which the points are measured,
        .var path_turned, 2           ; and whether from its other end

; In: r0 = its kind. Changes r1.
begin_path:
        stw  [path_kind], r0
        mov  r1, #0
        stw  [path_count], r1
        stw  [path_at], r1
        ret
; Measure from the runway in use. Changes p0.
from_used:
        ldp  p0, [use_strip]
        stp  [path_strip], p0
        ldw  r0, [use_end]
        stw  [path_turned], r0
        ret
; Or from the first one of an airport. In: p6 = the airport. Changes p0 and p1.
from_first:
        ldp  p0, [p6 + AIRPORT_STRIP]
        ldp  p1, [ports]
        addp p0, p1
        stp  [path_strip], p0
        mov  r0, #0
        stw  [path_turned], r0
        ret

; In: p0 and p1 = meters ahead of the middle of that runway and to its right, p2 = and over the airport.
; Changes p0 to p5 and p7.
add_point:
        pushp p6
        pushp p2
        ldw  r8, [path_turned]
        test r8, r8
        jeq  @same
        negf p0
        negf p1
@same:  ldp  p7, [path_strip]
        ldw  r8, [p7 + STRIP_HEADING]
        sin  p2, r8
        cos  p3, r8
        movp p5, p0
        mulf p5, p2
        movp p6, p1
        mulf p6, p3
        addf p5, p6                   ; to the east
        mulf p0, p3
        mulf p1, p2
        subf p0, p1                   ; to the north
        divf p0, #STEP_METERS
        ftoi p6, p0
        ldp  p1, [p7 + STRIP_LAT]
        addp p6, p1
        ldw  r8, [p7 + STRIP_LAT + 2]
        cos  p2, r8
        mulf p2, #STEP_METERS
        divf p5, p2
        ftoi p5, p5
        ldp  p1, [p7 + STRIP_LON]
        addp p5, p1
        popp p2
        ldw  r8, [path_count]
        cmp  r8, #MOST_PATH
        jeq  @full
        mov  r9, #PATH_SIZE
        mul  p0, r8, r9
        addp p0, #path
        stp  [p0 + PATH_LON], p5
        stp  [p0 + PATH_LAT], p6
        ldp  p6, [use_port]
        ldw  r9, [p6 + AIRPORT_FEET]
        exts p1, r9
        itof p1, p1
        mulf p1, #FOOT
        addf p1, p2
        stp  [p0 + PATH_HIGH], p1
        add  r8, #1
        stw  [path_count], r8
@full:  popp p6
        ret

        .macro point high
        movf p2, #\high
        call add_point
        .endm

; Meters from the middle of a runway to where its ends are, for taxiing. In: `path_strip`. Out: p0.
strip_end:
        ldp  p0, [path_strip]
        ldp  p0, [p0 + STRIP_LONG]
        subf p0, #15
        ret

; Where planes park at an airport, and where its taxiway is, from its first runway.
; In: p6 = the airport. Out: p3 = meters ahead, p4 = to the right, p5 = the taxiway to the right. Changes p0 to p2.
find_ramp:
        ldw  r0, [p6 + AIRPORT_PARK_AHEAD]
        exts p3, r0
        itof p3, p3
        ldw  r0, [p6 + AIRPORT_PARK_ASIDE]
        exts p4, r0
        itof p4, p4
        ldw  r0, [p6 + AIRPORT_CLASS]
        ext  p1, r0
        shlp p1, #2
        addp p1, #@behind
        ldp  p1, [p1]
        cmpf p4, #0
        jges @right
        negf p1
@right: movp p5, p4
        subf p5, p1
        ret
@behind: .float 68.0, 93.0, 115.0     ; meters from there to the taxiway, for each class

RAMP_HIGH = 5.0

; From the ramp to the runway in use. Changes everything.
taxi_out:
        mov  r0, #PATH_TAXI
        call begin_path
        ldp  p6, [use_port]
        call from_first
        call find_ramp
        pushp p5
        movp p0, p3
        movp p1, p5
        point RAMP_HIGH
        popp p5
        ldp  p0, [path_strip]
        ldp  p1, [use_strip]
        cmpp p0, p1
        jne  @hold
        ; Nobody rolls for miles to the end of a runway if half of it is enough.
        ldp  p2, [p0 + STRIP_LONG]
        ldp  p0, [plane]
        ldp  p0, [p0 + P_NEEDS]
        cmpf p2, p0
        jlts @all
        mov  r2, #1
        stw  [by_middle], r2
@all:   call hold_ahead
        ldw  r2, [use_end]
        test r2, r2
        jeq  @end
        negf p0
@end:   movp p1, p5
        point RAMP_HIGH
@hold:  ; Before the runway, on this side of it.
        call find_leg
        call from_used
        call hold_side
        call hold_ahead
        point RAMP_HIGH
        ret
ENOUGH_RUNWAY = 1000.0                ; meters
        .var by_middle, 2             ; 1 if it takes off from the taxiway in the middle

; Where one gets onto the runway in use. Out: p0 = meters ahead of its middle. Changes nothing else.
hold_ahead:
        movf p0, #0
        push r2
        ldw  r2, [by_middle]
        test r2, r2
        pop  r2
        jne  @done
        call strip_end
        negf p0
@done:  ret
; Out: p1 = meters to the right of the runway where one waits, on the side where the plane is. Changes p0.
hold_side:
        ldp  p1, [path_strip]
        ldp  p1, [p1 + STRIP_WIDE]
        addf p1, #30
        ldp  p0, [leg_aside]
        cmpf p0, #0
        jges @done
        negf p1
@done:  ret

; Onto the runway, to where one begins to roll. Changes everything.
line_up:
        call from_used
        call hold_ahead
        movf p1, #0
        point RAMP_HIGH
        call hold_ahead
        addf p0, #150
        movf p1, #0
        point RAMP_HIGH
        ret

; From the runway to where planes park. Changes everything.
taxi_in:
        mov  r0, #PATH_PARK
        call begin_path
        call find_leg
        ldp  p6, [use_port]
        call from_first
        ldp  p0, [path_strip]
        ldp  p1, [use_strip]
        cmpp p0, p1
        jne  @ramp
        ; The next way off the runway, ahead of the plane: there is one at each end, and one in the middle.
        ldp  p5, [leg_ahead]
        addf p5, #60
        call strip_end
        movf p1, #0
        cmpf p5, p1
        jgts @far
        movp p0, p1
@far:   ldw  r2, [use_end]
        test r2, r2
        jeq  @same
        negf p0
@same:  pushp p0
        movf p1, #0
        point RAMP_HIGH
        call find_ramp
        popp p0
        movp p1, p5
        point RAMP_HIGH
@ramp:  call find_ramp
        pushp p3
        pushp p4
        movp p0, p3
        movp p1, p5
        point RAMP_HIGH
        popp p1
        popp p0
        point RAMP_HIGH
        ret

; Around the airport. In: `entry` and `pattern_side`. Changes everything.
PATTERN_WIDE  = 1700.0                ; meters from the runway to the downwind leg
PATTERN_BASE  = 2300.0                ; and from its start to the base leg
PATTERN_HIGH  = 300.0
; After a takeoff or a landing that was broken off it goes straight on, turns, and then comes in like the others.
; The same, but higher for faster planes.
        .macro pattern_point high
        movf p2, #\high
        ldp  p5, [plane]
        ldp  p5, [p5 + P_PATTERN]
        mulf p2, p5
        call add_point
        .endm

fly_around:
        mov  r0, #BY_DOWNWIND
        stw  [entry], r0
        mov  r0, #PATH_FLY
        call begin_path
        call from_used
        ldp  p0, [path_strip]
        ldp  p0, [p0 + STRIP_LONG]
        addf p0, #1500
        call to_downwind
        mulf p1, #0.5
        pattern_point PATTERN_HIGH * 0.7
        jmp  enter_pattern
fly_in: mov  r0, #PATH_FLY
        call begin_path
        call from_used
enter_pattern:
        ldw  r0, [entry]
        cmp  r0, #STRAIGHT_IN
        jeq  @final
        cmp  r0, #BY_BASE
        jeq  @base
        movf p0, #0
        call to_downwind
        pattern_point PATTERN_HIGH
@base:  call base_corner
        call to_downwind
        pattern_point PATTERN_HIGH - 60
@final: call base_corner
        movf p1, #0
        pattern_point (PATTERN_BASE + AIM_POINT) * GLIDE
        call strip_end
        negf p0
        addf p0, #AIM_POINT
        movf p1, #0
        point 12.0
        ret
base_corner:
        ldp  p0, [path_strip]
        ldp  p0, [p0 + STRIP_LONG]
        ldp  p5, [plane]
        ldp  p5, [p5 + P_PATTERN]
        mulf p5, #PATTERN_BASE
        addf p0, p5
        negf p0
        ret
to_downwind:
        ldp  p1, [plane]
        ldp  p1, [p1 + P_PATTERN]
        mulf p1, #PATTERN_WIDE
        ldw  r8, [pattern_side]
        test r8, r8
        jne  @right
        negf p1
@right: ret

; Has the plane reached the point under the mark? Once for each picture. Changes everything.
follow_path:
        ldw  r0, [path_count]
        test r0, r0
        jeq  @done
        call path_point
        call from_plane
        movp p3, p0                   ; is it behind the plane?
        ldw  r8, [plane_angles + 2]
        sin  p2, r8
        mulf p3, p2
        cos  p2, r8
        mulf p2, p1
        addf p3, p2
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p5, p0
        movf p0, #16                  ; so close is there,
        movf p1, #45                  ; and so close is there too if it is behind
        ldw  r8, [path_kind]
        cmp  r8, #PATH_FLY
        jne  @near
        ldw  r8, [wheels_down]
        test r8, r8
        jne  @done
        ldp  p2, [plane]
        ldp  p2, [p2 + P_PATTERN]
        movf p0, #600
        mulf p0, p2
        movf p1, #2500
        mulf p1, p2
@near:  cmpf p5, p0
        jles @there
        cmpf p3, #0
        jges @done
        cmpf p5, p1
        jgts @done
@there: ldw  r0, [path_at]
        add  r0, #1
        stw  [path_at], r0
        ldw  r1, [path_count]
        cmp  r0, r1
        jne  @done
        mov  r0, #0
        stw  [path_count], r0
        ldw  r8, [path_kind]
        cmp  r8, #PATH_PARK
        jne  @done
        mov  r0, #ATC_NONE
        stw  [atc], r0
        stw  [landed_here], r0
        mov  r0, #1
        stw  [stands], r0
        effect sound_good
        movp p0, #parked_text
        jmp  say_note
@done:  ret
parked_text: .byte "PARKED. SET THE BRAKES AND STRETCH YOUR LEGS.", 0

; Out: p7 = the point. Changes p0.
path_point:
        ldw  r0, [path_at]
        mov  r1, #PATH_SIZE
        mul  p7, r0, r1
        addp p7, #path
        ret

; ---- What the pilot says, and what comes back ----

        .macro answer routine
        movp p0, #\routine
        mov  r2, #28
        call speak_later
        .endm
        .macro say text
        movp p0, #\text
        call say_pilot
        .endm

; The controller says something. In: p0 = a template, p1 = what the pilot has to say back, or 0,
; p2 = a routine for after that, or 0. Changes everything.
reply:  stp  [due], p1
        stp  [after_read], p2
        call say_controller
        mov  r0, #1
        stw  [contacted], r0
        ext  p0, r0
        stp  [said_last], p0
        ret
        .macro replies text, back
        movp p0, #\text
        movp p1, #\back
        movp p2, #0
        jmp  reply
        .endm

read_back:
        ldp  p0, [due]
        movp p1, #0
        stp  [due], p1
        ldw  r2, [good_calls]
        add  r2, #1
        stw  [good_calls], r2
        call say_pilot
        ldp  p0, [after_read]
        cmpp p0, #0
        jeq  @done
        mov  r2, #80
        call speak_later
        movp p0, #0
        stp  [after_read], p0
@done:  ret

ask_again:
        call close_radio
        say  again_text
        answer @repeat
        ret
@repeat:
        copy_bytes speech_kept, speech, SPEECH_SIZE
        mov  r0, #WHITE_TEXT
        stw  [speech_ink], r0
        mov  r0, #230
        stw  [voice_rate], r0
        jmp  begin_speech
again_text: .byte "SAY AGAIN?", 0

; What can be said on this frequency now? Changes everything.
list_words:
        ldp  p7, [station_port]
        cmpp p7, #0
        jne  @there
        item call_nobody, check_label
        ret
@there: call list_ifr
        ldw  r0, [station_kind]
        cmp  r0, #APPROACH
        jeq  @approach
        ldp  p7, [station_port]
        call use_airport
        ldw  r0, [station_kind]
        cmp  r0, #ATIS
        jeq  @atis
        cmp  r0, #DELIVERY
        jeq  @delivery
        cmp  r0, #GROUND
        jeq  @ground
        ldp  p7, [station_port]
        ldw  r1, [p7 + AIRPORT_RADIO]
        ldw  r0, [wheels_down]
        test r1, #HAS_TOWER
        jeq  @alone
        test r0, r0
        jeq  @flies
        item ask_leave, leave_label
        item ask_stay, stay_label
        ret
@flies: ldw  r0, [atc]
        cmp  r0, #ATC_LAND
        jeq  @landing
        cmp  r0, #ATC_INBOUND
        jeq  @inbound
        item ask_inbound, inbound_label
        ret
@inbound:
        item ask_report, report_label
        item ask_option, option_label
        ret
@landing:
        item ask_around, around_label
        ret
@alone: test r0, r0
        jeq  @comes
        ldw  r0, [landed_here]
        test r0, r0
        jne  @clear
        item call_takeoff, takeoff_label
        ret
@clear: item call_clear, clear_label
        ret
@comes: item call_inbound, inbound_label
        ret
@atis:  item listen_again, listen_label
        ret
@delivery:
        ldw  r0, [wheels_down]
        test r0, r0
        jeq  @check
        item ask_clearance, clearance_label
        ret
@ground:
        ldw  r0, [wheels_down]
        test r0, r0
        jeq  @check
        ldw  r0, [landed_here]
        test r0, r0
        jne  @park
        item ask_taxi, taxi_label
        ret
@park:  item ask_parking, parking_label
        ret
@check: item ask_check, check_label
        ret
@approach:
        ldw  r0, [wheels_down]
        test r0, r0
        jne  @check
        ldw  r0, [ifr]
        test r0, r0
        jne  @done
        ldw  r0, [squawk]
        test r0, r0
        jne  @followed
        item ask_following, following_label
        ret
@followed:
        ldw  r0, [contacted]
        test r0, r0
        jne  @known
        item ask_check_in, check_in_label
        ret
@known: ldw  r0, [seen_goal]
        cmp  r0, #1
        jne  @cancel
        item ask_sight, sight_label
@cancel:
        item ask_cancel, cancel_label
@done:  ret
check_label:     .byte "RADIO CHECK", 0
leave_label:     .byte "READY FOR DEPARTURE", 0
stay_label:      .byte "READY, STAYING IN THE PATTERN", 0
inbound_label:   .byte "INBOUND FOR LANDING", 0
report_label:    .byte "REPORT: ", SAY_PLACE, 0
option_label:    .byte "REQUEST TOUCH AND GO", 0
around_label:    .byte "GOING AROUND", 0
takeoff_label:   .byte "TAKING OFF, ", SAY_RUNWAY, 0
clear_label:     .byte "CLEAR OF THE RUNWAY", 0
listen_label:    .byte "LISTEN TO IT AGAIN", 0
clearance_label: .byte "REQUEST CLEARANCE", 0
taxi_label:      .byte "READY TO TAXI", 0
parking_label:   .byte "TAXI TO PARKING", 0
following_label: .byte "REQUEST ", SAY_SERVICE, 0
check_in_label:  .byte "CHECK IN", 0
sight_label:     .byte "FIELD IN SIGHT", 0
cancel_label:    .byte "CANCEL ", SAY_SERVICE, 0

; Anywhere.
call_nobody:
        call close_radio
        say  nobody_call
        movp p0, #@silence
        mov  r2, #100
        jmp  speak_later
@silence:
        movp p0, #silence_text
        jmp  say_note
nobody_call:  .byte "ANY STATION, ", SAY_FULL, ", RADIO CHECK.", 0
silence_text: .byte "NOBODY ANSWERS. IS THIS THE RIGHT FREQUENCY?", 0
ask_check:
        call close_radio
        say  check_text
        answer @hears
        ret
@hears: replies check_reply, 0
check_text:  .byte SAY_STATION, ", ", SAY_FULL, ", RADIO CHECK.", 0
check_reply: .byte SAY_ME, ", ", SAY_STATION, ", READ YOU LOUD AND CLEAR.", 0

; ---- The weather report

listen_again:
        call close_radio
        mov  r0, #0
        stw  [weather_heard], r0
        ret
hear_weather:
        ldp  p7, [station_port]
        cmpp p7, #0
        jeq  @done
        ldw  r0, [station_kind]
        cmp  r0, #ATIS
        jne  @done
        ldw  r0, [speech_on]
        test r0, r0
        jne  @done
        ldw  r0, [weather_heard]
        cmp  r0, #2
        jgeu @done
        add  r0, #1
        stw  [weather_heard], r0
        stp  [letter_port], p7
        call use_airport
        call report_letter
        stw  [letter_known], r0
        call american_here
        movp p0, #weather_us
        jne  say_controller
        movp p0, #weather_else
        jmp  say_controller
@done:  ret
weather_us:   .byte SAY_AIRPORT, " INFORMATION ", SAY_LETTER, ", ", SAY_TIME, ". ", SAY_WIND, ". ", SAY_SKY, ". "
              .byte SAY_WARMTH, ", ", SAY_PRESSURE, ". LANDING AND DEPARTING ", SAY_RUNWAY
              .byte ". ADVISE YOU HAVE ", SAY_LETTER, ".", 0
weather_else: .byte SAY_AIRPORT, " INFORMATION ", SAY_LETTER, ", TIME ", SAY_TIME, ". ", SAY_RUNWAY, " IN USE. "
              .byte SAY_WIND, ". ", SAY_SKY, ". ", SAY_WARMTH, ", ", SAY_PRESSURE
              .byte ". ACKNOWLEDGE INFORMATION ", SAY_LETTER, ".", 0

; ---- On the ground

ask_clearance:
        call close_radio
        say  clearance_text
        answer @none
        ret
@none:  ldp  p0, [station_port]
        stp  [next_port], p0
        mov  r2, #GROUND
        ldw  r1, [p0 + AIRPORT_TUNES + GROUND * 2]
        test r1, r1
        jne  @send
        mov  r2, #TOWER
@send:  stw  [next_kind], r2
        replies clearance_reply, next_back
clearance_text:  .byte SAY_STATION, ", ", SAY_FULL, ", VFR DEPARTURE", SAY_TO_GOAL, SAY_WITH, ".", 0
clearance_reply: .byte SAY_ME, ", NO CLEARANCE REQUIRED FOR VFR. CONTACT ", SAY_NEXT, " WHEN READY TO TAXI.", 0
next_back:       .byte SAY_NEXT, ", ", SAY_ME, ".", 0

ask_taxi:
        call close_radio
        say  taxi_text
        answer @go
        ret
@go:    mov  r0, #ATC_TAXI
        stw  [atc], r0
        call taxi_out
        ldp  p0, [station_port]
        stp  [next_port], p0
        mov  r2, #TOWER
        stw  [next_kind], r2
        replies taxi_reply, taxi_back
taxi_text:  .byte SAY_STATION, ", ", SAY_FULL, ", READY TO TAXI", SAY_WITH, ".", 0
taxi_reply: .byte SAY_ME, ", ", SAY_STATION, ", ", SAY_TAXI, ". ", SAY_PRESSURE, ".", 0
taxi_back:  .byte SAY_TAXI, ", ", SAY_ME, ".", 0

ask_parking:
        call close_radio
        say  parking_text
        answer @go
        ret
@go:    mov  r0, #ATC_PARK
        stw  [atc], r0
        call taxi_in
        replies parking_reply, parking_back
parking_text:  .byte SAY_STATION, ", ", SAY_FULL, ", LEAVING ", SAY_RUNWAY, ", TAXI TO PARKING.", 0
parking_reply: .byte SAY_ME, ", ", SAY_STATION, ", TAXI TO PARKING VIA ALPHA.", 0
parking_back:  .byte "TO PARKING VIA ALPHA, ", SAY_ME, ".", 0

; ---- Taking off

ask_leave:
        mov  r0, #0
        stw  [stays_near], r0
        call close_radio
        say  leave_text
        answer clear_takeoff
        ret
ask_stay:
        mov  r0, #1
        stw  [stays_near], r0
        mov  r0, #0
        stw  [pattern_side], r0
        call close_radio
        say  stay_text
        answer clear_takeoff
        ret
clear_takeoff:
        busy_within 1500
        jeq  @free
        mov  r1, #ATC_HOLD
        stw  [atc], r1
        cmp  r0, #1
        jeq  @lands
        ldw  r1, [player_on]
        test r1, r1
        jne  @waits
        replies short_reply, short_back
@lands: ldw  r1, [player_on]
        test r1, r1
        jne  @free                    ; that one goes around
        replies final_reply, short_back
@waits: replies line_up_reply, line_up_back
@free:  mov  r0, #ATC_TAKEOFF
        stw  [atc], r0
        mov  r0, #0
        stw  [landed_here], r0
        ; Show the way onto the runway, unless it stands there.
        call find_leg
        mov  r0, #PATH_TAXI
        call begin_path
        ldp  p0, [leg_aside]
        absf p0
        cmpf p0, #20
        jles @say
        cmpf p0, #90
        jles @close
        call taxi_out
@close: call line_up
@say:   ldw  r0, [stays_near]
        test r0, r0
        jne  @near
        replies leave_reply, takeoff_back
@near:  replies stay_reply, stay_back
final_reply:   .byte SAY_ME, ", HOLD SHORT ", SAY_RUNWAY, ", TRAFFIC ON SHORT FINAL.", 0
short_reply:   .byte SAY_ME, ", HOLD SHORT ", SAY_RUNWAY, ", TRAFFIC ON THE RUNWAY.", 0
short_back:    .byte "HOLDING SHORT ", SAY_RUNWAY, ", ", SAY_ME, ".", 0
line_up_reply: .byte SAY_ME, ", ", SAY_RUNWAY, ", LINE UP AND WAIT.", 0
line_up_back:  .byte SAY_RUNWAY, ", LINE UP AND WAIT, ", SAY_ME, ".", 0
leave_text:   .byte SAY_STATION, ", ", SAY_FULL, ", HOLDING SHORT ", SAY_RUNWAY, SAY_SPOT, ", READY FOR DEPARTURE.", 0
stay_text:    .byte SAY_STATION, ", ", SAY_FULL, ", HOLDING SHORT ", SAY_RUNWAY, SAY_SPOT, ", READY FOR DEPARTURE, STAYING IN THE PATTERN.", 0
leave_reply:  .byte SAY_ME, ", ", SAY_STATION, ", ", SAY_WIND, ", ", SAY_RUNWAY, SAY_SPOT, ", CLEARED FOR TAKEOFF.", 0
stay_reply:   .byte SAY_ME, ", ", SAY_STATION, ", ", SAY_CIRCUIT, ", ", SAY_WIND, ", ", SAY_RUNWAY, SAY_SPOT, ", CLEARED FOR TAKEOFF.", 0
takeoff_back: .byte SAY_RUNWAY, SAY_SPOT, ", CLEARED FOR TAKEOFF, ", SAY_ME, ".", 0
stay_back:    .byte SAY_CIRCUIT, ", ", SAY_RUNWAY, SAY_SPOT, ", CLEARED FOR TAKEOFF, ", SAY_ME, ".", 0

; ---- Coming in

ask_inbound:
        call close_radio
        say  inbound_text
        answer let_in
        ret
let_in: call choose_entry
        mov  r0, #ATC_INBOUND
        stw  [atc], r0
        mov  r0, #0
        stw  [touch_goes], r0
        stw  [follows], r0
        ldp  p0, [station_away]
        cmpf p0, #6500
        jges @told
        ldw  r0, [pattern_leg]
        cmp  r0, #LEG_FINAL
        jeq  clear_landing
@told:  call fly_in
        replies entry_reply, entry_back
inbound_text: .byte SAY_STATION, ", ", SAY_FULL, ", ", SAY_PLACE, ", ", SAY_HEIGHT, ", INBOUND FOR LANDING", SAY_WITH, ".", 0
entry_reply:  .byte SAY_ME, ", ", SAY_STATION, ", ", SAY_ENTRY, ".", 0
entry_back:   .byte SAY_ENTRY, ", ", SAY_ME, ".", 0

ask_option:
        mov  r0, #1
        stw  [touch_goes], r0
        call close_radio
        say  option_text
        jmp  hear_report
ask_report:
        call close_radio
        say  report_text
hear_report:
        answer @hears
        ret
@hears: call find_leg
        ldw  r0, [pattern_leg]
        test r0, r0
        jne  clear_landing
        ldp  p0, [station_away]
        cmpf p0, #6500
        jlts clear_landing
        ldw  r0, [touch_goes]
        push r0
        call let_in
        pop  r0
        stw  [touch_goes], r0
        ret
option_text: .byte SAY_ME, ", ", SAY_PLACE, ", ", SAY_RUNWAY, ", REQUEST TOUCH AND GO.", 0
report_text: .byte SAY_ME, ", ", SAY_PLACE, ", ", SAY_RUNWAY, ".", 0

clear_landing:
        call find_leg
        call others_first
        jeq  @free
        ldw  r1, [p7 + T_NAME]
        stw  [heard_name], r1
        push r0
        mov  r1, #1
        stw  [follows], r1
        mov  r1, #ATC_INBOUND
        stw  [atc], r1
        ldw  r0, [path_count]
        test r0, r0
        jne  @way
        call choose_entry
        call fly_in
@way:   pop  r0
        cmp  r0, #1
        jeq  @second
        replies expect_reply, second_back
@second:
        replies second_reply, second_back
@free:  mov  r0, #0
        stw  [follows], r0
        mov  r0, #ATC_LAND
        stw  [atc], r0
        ldw  r0, [path_count]
        test r0, r0
        jne  @led
        call choose_entry
        call fly_in
@led:   ldw  r0, [touch_goes]
        test r0, r0
        jne  @option
        replies land_reply, land_back
@option:
        replies option_reply, option_back
second_reply: .byte SAY_ME, ", NUMBER 2, FOLLOW THE ", SAY_KIND, " ON FINAL.", 0
expect_reply: .byte SAY_ME, ", NUMBER 2 BEHIND THE ", SAY_KIND, " ON THE RUNWAY.", 0
second_back:  .byte "NUMBER 2 BEHIND THE ", SAY_KIND, ", ", SAY_ME, ".", 0
land_reply:   .byte SAY_ME, ", ", SAY_WIND, ", ", SAY_RUNWAY, ", CLEARED TO LAND.", 0
land_back:    .byte SAY_RUNWAY, ", CLEARED TO LAND, ", SAY_ME, ".", 0
option_reply: .byte SAY_ME, ", ", SAY_WIND, ", ", SAY_RUNWAY, ", CLEARED TOUCH AND GO.", 0
option_back:  .byte SAY_RUNWAY, ", CLEARED TOUCH AND GO, ", SAY_ME, ".", 0

; Does somebody land before the player? In: `leg_before`. Out: like `runway_busy`, but never if the player is about
; to touch down: then the other one will be gone in time.
others_first:
        ldp  p0, [leg_before]
        cmpf p0, #1300
        jles @nobody
        busy_within 6500
        ret
@nobody:
        mov  r0, #0
        test r0, r0
        ret

ask_around:
        call close_radio
        say  around_text
        answer send_around
        ret
send_around:
        ldw  r0, [ifr]
        cmp  r0, #IFR_TOWER
        jeq  send_to_radar
        mov  r0, #ATC_INBOUND
        stw  [atc], r0
        call fly_around
        replies around_reply, around_back
around_text:  .byte SAY_ME, ", GOING AROUND.", 0
around_reply: .byte SAY_ME, ", ROGER, ", SAY_CIRCUIT, ", REPORT MIDFIELD ", SAY_SIDE, " DOWNWIND.", 0
around_back:  .byte SAY_CIRCUIT, ", ", SAY_ME, ".", 0

; ---- Without a tower, planes tell each other where they are

call_takeoff:
        mov  r0, #0
        stw  [landed_here], r0
        call close_radio
        say  air_takeoff
        jmp  told_all
call_clear:
        call close_radio
        say  air_clear
        call taxi_in
        jmp  told_all
call_inbound:
        call close_radio
        call find_leg
        ldw  r0, [atc]
        cmp  r0, #ATC_INBOUND
        jeq  @again
        call choose_entry
        call fly_in
        mov  r0, #ATC_INBOUND
        stw  [atc], r0
@again: ldw  r4, [pattern_leg]
        movp p0, #air_inbound
        test r4, r4
        jeq  @far
        movp p0, #air_leg
@far:   call say_pilot
told_all:
        ldw  r0, [good_calls]
        add  r0, #1
        stw  [good_calls], r0
        ret
air_takeoff: .byte SAY_STATION, ", ", SAY_FULL, ", TAKING OFF ", SAY_RUNWAY, ", ", SAY_AIRPORT, ".", 0
air_clear:   .byte SAY_STATION, ", ", SAY_FULL, ", CLEAR OF ", SAY_RUNWAY, ", ", SAY_AIRPORT, ".", 0
air_inbound: .byte SAY_STATION, ", ", SAY_FULL, ", ", SAY_PLACE, ", ", SAY_HEIGHT, ", INBOUND FOR LANDING ", SAY_RUNWAY
             .byte ", ", SAY_AIRPORT, ".", 0
air_leg:     .byte SAY_STATION, ", ", SAY_FULL, ", ", SAY_PLACE, ", ", SAY_RUNWAY, ", ", SAY_AIRPORT, ".", 0

; ---- Approach control, which watches planes on its radar

ask_following:
        call close_radio
        say  following_text
        answer @code
        ret
@code:  call new_squawk
        mov  r0, #0
        stw  [seen_goal], r0
        movp p0, #squawk_reply
        movp p1, #squawk_back
        movp p2, #@contact
        jmp  reply
@contact:
        replies contact_reply, 0

; Changes p0.
new_squawk:
        ldw  r0, [FRAME]
        mov  r1, #40503
        mul  p0, r0, r1
        shr  r0, #4
        ; From 1000 to 6777, because 7 is for emergencies.
        mov  r1, r0
        shr  r1, #9
        jeq  @other
        cmp  r1, #7
        jne  @good
@other: and  r0, #$1FF
        or   r0, #$800
@good:  stw  [squawk], r0
        ret
following_text: .byte SAY_STATION, ", ", SAY_FULL, ", ", SAY_PLACE, ", ", SAY_HEIGHT, ", REQUEST ", SAY_SERVICE, SAY_TO_GOAL, ".", 0
squawk_reply:   .byte SAY_ME, ", ", SAY_STATION, ", SQUAWK ", SAY_SQUAWK, ".", 0
squawk_back:    .byte "SQUAWK ", SAY_SQUAWK, ", ", SAY_ME, ".", 0
contact_reply:  .byte SAY_ME, ", RADAR CONTACT, ", SAY_PLACE, ". ", SAY_PRESSURE, ".", 0

ask_check_in:
        call close_radio
        say  check_in_text
        answer @hears
        ret
@hears: replies check_in_reply, 0
check_in_text:  .byte SAY_STATION, ", ", SAY_FULL, ", ", SAY_HEIGHT, ".", 0
check_in_reply: .byte SAY_ME, ", ", SAY_STATION, ", ROGER. ", SAY_PRESSURE, ".", 0

ask_sight:
        call close_radio
        say  sight_text
        answer @sends
        ret
@sends: mov  r0, #2
        stw  [seen_goal], r0
        mov  r0, #0
        stw  [squawk], r0
        ldp  p0, [goal]
        stp  [next_port], p0
        mov  r2, #TOWER
        stw  [next_kind], r2
        cmpp p0, #0
        jeq  end_following
        ldw  r1, [p0 + AIRPORT_RADIO]
        test r1, #HAS_TOWER
        jeq  end_following
        replies tower_reply, next_back
sight_text:  .byte SAY_ME, ", ", SAY_GOAL, " IN SIGHT.", 0
tower_reply: .byte SAY_ME, ", CONTACT ", SAY_NEXT, ". GOOD DAY.", 0

ask_cancel:
        call close_radio
        say  cancel_text
        answer end_following
        ret
end_following:
        mov  r0, #0
        stw  [squawk], r0
        replies cancel_reply, cancel_back
cancel_text:  .byte SAY_ME, ", CANCEL ", SAY_SERVICE, ".", 0
cancel_reply: .byte SAY_ME, ", RADAR SERVICE TERMINATED, SQUAWK VFR, FREQUENCY CHANGE APPROVED.", 0
cancel_back:  .byte "SQUAWK VFR, ", SAY_ME, ". GOOD DAY.", 0

; ---- What controllers say unasked ----

        .var was_up, 2                ; 1 while the last landing is not over
        .var touched, 2               ; 1 once the wheels came down since then
        .var by_book, 2               ; 1 if the last landing was one that others knew of

; Everything of the radio, once for each picture. Changes everything.
run_radio:
        call run_speech
        ldw  r0, [station_wait]
        sub  r0, #1
        stw  [station_wait], r0
        jgts @known
        call find_station
@known: call run_traffic
        call hear_weather
        call follow_path
        ldw  r0, [stage_time]
        and  r0, #7
        jeq  watch_tower
        ret

watch_tower:
        ldp  p5, [above_ground]
        ldw  r0, [wheels_down]
        test r0, r0
        jne  @ground
        cmpf p5, #40
        jles @done
        ldw  r0, [was_up]
        test r0, r0
        jne  @up
        ; It has taken off.
        mov  r0, #1
        stw  [was_up], r0
        mov  r0, #0
        stw  [by_book], r0
        stw  [landed_here], r0
        stw  [by_middle], r0
        ldw  r0, [path_kind]
        cmp  r0, #PATH_FLY
        jeq  @up
        mov  r0, #0
        stw  [path_count], r0
@up:    ldw  r0, [touched]
        test r0, r0
        jeq  @in_air
        ; It came down, and is up again.
        mov  r0, #0
        stw  [touched], r0
        call @quiet
        jne  @in_air
        call @in_contact
        jne  @in_air
        ldw  r0, [atc]
        cmp  r0, #ATC_LAND
        jeq  send_around
        jmp  @in_air
@ground:
        ; Is the runway free now?
        ldw  r0, [atc]
        cmp  r0, #ATC_HOLD
        jne  @lands
        call @quiet
        jne  @done
        call @in_contact
        jne  @done
        busy_within 1500
        jeq  clear_takeoff
        ret
@lands: ldw  r0, [was_up]
        test r0, r0
        jeq  @done
        mov  r0, #1
        stw  [touched], r0
        ldp  p0, [knots]
        cmpf p0, #42
        jgts @done
        ; It has landed.
        call @quiet
        jne  @done
        mov  r0, #0
        stw  [was_up], r0
        stw  [touched], r0
        stw  [path_count], r0
        stw  [ifr], r0
        mov  r0, #1
        stw  [landed_here], r0
        ldw  r0, [atc]
        cmp  r0, #ATC_LAND
        jeq  @book
        cmp  r0, #ATC_INBOUND
        jne  @done
        call @in_contact
        jne  @done
@book:  mov  r0, #1
        stw  [by_book], r0
        call @in_contact
        jne  @done
        ldp  p0, [station_port]
        ldw  r2, [p0 + AIRPORT_RADIO]
        test r2, #HAS_TOWER
        jeq  @done
        mov  r2, #ATC_DOWN
        stw  [atc], r2
        ldw  r2, [p0 + AIRPORT_TUNES + GROUND * 2]
        test r2, r2
        jeq  @no_ground
        stp  [next_port], p0
        mov  r2, #GROUND
        stw  [next_kind], r2
        replies down_reply, next_back
@no_ground:
        mov  r2, #ATC_PARK
        stw  [atc], r2
        call taxi_in
        replies parking_reply, parking_back

@in_air:
        call @quiet
        jne  @done
        ldw  r0, [ifr]
        test r0, r0
        jeq  @sees
        cmp  r0, #IFR_TOWER
        jne  watch_ifr
@sees:  ldw  r0, [squawk]
        test r0, r0
        jne  @radar
        call @in_contact
        jne  @done
        ldw  r0, [atc]
        cmp  r0, #ATC_TAKEOFF
        jeq  @leaves
        cmp  r0, #ATC_INBOUND
        jne  @done
        ; Whoever is on the final leg may land, even if nobody has asked.
        ldp  p0, [station_port]
        ldw  r2, [p0 + AIRPORT_RADIO]
        test r2, #HAS_TOWER
        jeq  @done
        call find_leg
        ldw  r0, [pattern_leg]
        cmp  r0, #LEG_FINAL
        jne  @done
        ldp  p0, [leg_before]
        cmpf p0, #4500
        jges @done
        ldw  r0, [follows]
        test r0, r0
        jeq  clear_landing
        call others_first             ; that has been said already
        jeq  clear_landing
        ret
@leaves:
        ldw  r0, [stays_near]
        test r0, r0
        jeq  @far
        cmpf p5, #90
        jles @done
        mov  r0, #ATC_INBOUND
        stw  [atc], r0
        jmp  fly_around
@far:   ldp  p0, [station_away]
        cmpf p0, #7500
        jles @done
        mov  r0, #ATC_NONE
        stw  [atc], r0
        replies leaving_reply, leaving_back

@radar: ; Only on the frequency of approach control.
        ldw  r0, [station_kind]
        cmp  r0, #APPROACH
        jne  @done
        ldw  r0, [contacted]
        test r0, r0
        jeq  @done
        ldp  p0, [goal]
        cmpp p0, #0
        jeq  @other
        ldp  p0, [goal_away]
        cmpf p0, #16000
        jges @other
        ldw  r0, [seen_goal]
        test r0, r0
        jne  @done
        mov  r0, #1
        stw  [seen_goal], r0
        replies field_reply, 0
@other: ; Has it come to where another one watches?
        ldp  p0, [station_away]
        cmpf p0, #40000
        jles @done
        ldp  p7, [near_ports + NEAR_PORT]
        cmpp p7, #0
        jeq  @done
        ldp  p0, [near_ports + NEAR_AWAY]
        cmpf p0, #20000
        jges @done
        ldw  r0, [p7 + AIRPORT_TUNES + APPROACH * 2]
        test r0, r0
        jeq  @done
        stp  [next_port], p7
        mov  r2, #APPROACH
        stw  [next_kind], r2
        replies tower_reply, next_back
@done:  ret

; Out: the flag Z is set if nobody talks and nobody waits. Changes r0 and r1.
@quiet: ldw  r0, [speech_on]
        cmp  r0, #SPEECH_TALKS
        jeq  @busy
        ldw  r0, [next_wait]
        test r0, r0
        jne  @busy
        ldp  p0, [due]
        cmpp p0, #0
        ret
@busy:  mov  r0, #1
        test r0, r0
        ret
; Out: the flag Z is set if the radio is on the tower of the airport in use, which has answered.
; Changes p0 and p1.
@in_contact:
        ldp  p0, [station_port]
        ldp  p1, [use_port]
        cmpp p0, p1
        jne  @no
        ldw  r0, [station_kind]
        cmp  r0, #TOWER
@no:    ret
down_reply:    .byte SAY_ME, ", TURN OFF WHEN ABLE, CONTACT ", SAY_NEXT, ".", 0
leaving_reply: .byte SAY_ME, ", FREQUENCY CHANGE APPROVED. GOOD DAY.", 0
leaving_back:  .byte "GOOD DAY, ", SAY_ME, ".", 0
field_reply:   .byte SAY_ME, ", ", SAY_GOAL, " AIRPORT, ", SAY_AHEAD, ". REPORT IT IN SIGHT.", 0

; ---- The start of a flight ----

; Changes everything.
begin_radio:
        mov  r0, #0
        stw  [radio_open], r0
        stw  [atc], r0
        stw  [squawk], r0
        stw  [seen_goal], r0
        stw  [good_calls], r0
        stw  [by_book], r0
        stw  [touched], r0
        stw  [landed_here], r0
        stw  [path_count], r0
        stw  [stays_near], r0
        stw  [touch_goes], r0
        stw  [follows], r0
        stw  [pattern_side], r0
        stw  [by_middle], r0
        stw  [ifr], r0
        movp p0, #0
        stp  [said_last], p0
        stp  [next_port], p0
        stp  [letter_port], p0
        ; The runway that was chosen is the one in use.
        call chosen_strip
        stp  [use_port], p6
        stp  [use_strip], p7
        ldw  r0, [strip_chosen]
        and  r0, #1
        shl  r0, #2
        stw  [use_end], r0
        ldw  r0, [p6 + AIRPORT_NORTH]
        stw  [north_here], r0
        mov  r0, #0
        ldw  r1, [start_chosen]
        cmp  r1, #START_PARKED
        jne  @free
        mov  r0, #1
@free:  stw  [stands], r0
        mov  r0, #0
        cmp  r1, #START_FINAL
        jne  @down
        mov  r0, #1
@down:  stw  [was_up], r0
        ; Before the engine warms up one hears the weather.
        ldw  r0, [p6 + AIRPORT_TUNES + ATIS * 2]
        cmp  r1, #START_PARKED
        jne  @tower
        test r0, r0
        jne  @tune
        ldw  r0, [p6 + AIRPORT_TUNES + GROUND * 2]
        test r0, r0
        jne  @tune
@tower: ldw  r0, [p6 + AIRPORT_TUNES + TOWER * 2]
@tune:  call tune_to
        ; Otherwise the tower knows the plane already.
        ldw  r1, [start_chosen]
        cmp  r1, #START_PARKED
        jeq  @done
        ldp  p6, [use_port]
        ldw  r0, [p6 + AIRPORT_RADIO]
        test r0, #HAS_TOWER
        jeq  @done
        mov  r0, #1
        stw  [contacted], r0
        cmp  r1, #START_FINAL
        jeq  @lands
        movp p0, #clear_takeoff
        mov  r2, #30
        jmp  speak_later
@lands: mov  r0, #ATC_INBOUND
        stw  [atc], r0
        movp p0, #clear_landing
        mov  r2, #30
        jmp  speak_later
@done:  ret
