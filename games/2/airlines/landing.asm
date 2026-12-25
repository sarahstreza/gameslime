; Where a flight starts, tips along the way, and how good the landing was.

        .var port_chosen, 2           ; the number of the airport in its pack
        .var strip_chosen, 2          ; the number of the runway × 2, and 1 more for its other end
        .var start_chosen, 2          ; where to start
START_RUNWAY = 0
START_FINAL  = 1
START_PARKED = 2

FINAL_AWAY  = 5000.0                  ; meters before the runway, if no hill is in the way
FINAL_CLOSE = 1000.0                  ; and at least
HILL_ROOM   = 45.0                    ; meters over the hills
AIM_POINT   = 300.0                    ; where one touches down, behind the start of the runway
GLIDE       = 0.0524                   ; 3 degrees

; Out: p6 = the record of the chosen airport, p7 = that of its runway. Changes p0 and p1.
chosen_strip:
        ldw  r0, [port_chosen]
        call airport_at
        movp p6, p0
        ldp  p7, [p6 + AIRPORT_STRIP]
        ldp  p0, [ports]
        addp p7, p0
        ldw  r0, [strip_chosen]
        shr  r0, #1
        mov  r1, #STRIP_SIZE
        mul  p0, r0, r1
        addp p7, p0
        ret

        .var final_away, 4
        .var chosen_heading, 2

; Put the plane somewhere before the chosen end of the runway, in line with it.
; In: p7 = the runway, p0 = meters from where it starts. Changes p0 to p5.
before_runway:
        ldp  p5, [p7 + STRIP_LONG]
        addf p5, p0
        ldw  r8, [chosen_heading]
        cos  p1, r8
        mulf p1, p5
        mulf p1, #-1 / STEP_METERS
        ftoi p1, p1
        ldp  p0, [p7 + STRIP_LAT]
        ldw  r9, [p7 + STRIP_LAT + 2]
        addp p1, p0
        stp  [lat], p1
        cos  p2, r9
        mulf p2, #STEP_METERS
        sin  p1, r8
        mulf p1, p5
        divf p1, p2
        negf p1
        ftoi p1, p1
        ldp  p0, [p7 + STRIP_LON]
        addp p1, p0
        stp  [lon], p1
        ret

; Put it among the parked planes. In: p6 = the airport. Out: r8 = where it looks. Changes everything but p6.
take_ramp:
        stp  [use_port], p6
        mov  r0, #0
        call begin_path
        call from_first
        call find_ramp
        pushp p4
        movp p0, p3
        movp p1, p4
        movf p2, #0
        call add_point
        ldp  p0, [path + PATH_LON]
        stp  [lon], p0
        ldp  p0, [path + PATH_LAT]
        stp  [lat], p0
        popp p0
        ldp  p7, [path_strip]
        ldw  r8, [p7 + STRIP_HEADING]
        sub  r8, #$4000               ; toward the runway
        cmpf p0, #0
        jges @right
        add  r8, #$8000
@right: ret

; Put the plane where the flight starts. Changes everything.
take_place:
        mov  r0, #FIRST_SCENERY
        stw  [scenery_most], r0
        mov  r0, #1000                ; the first picture has to have all its land, and may take longer
        stw  [chunks_most], r0
        movf p0, #FIRST_DETAIL
        stp  [land_detail], p0
        call still_plane
        call chosen_strip
        ldw  r8, [p7 + STRIP_HEADING]
        ldw  r0, [strip_chosen]
        test r0, #1
        jeq  @first
        add  r8, #$8000
@first: stw  [chosen_heading], r8
        movf p0, #-45                 ; on the runway, a little behind where it starts
        ldw  r9, [start_chosen]
        cmp  r9, #START_RUNWAY
        jeq  @there
        cmp  r9, #START_PARKED
        jeq  @there
        ; In the air: as far away as the hills allow.
        movf p0, #FINAL_CLOSE
@farther:
        stp  [final_away], p0
        cmpf p0, #FINAL_AWAY
        jges @there
        addf p0, #500
        call before_runway
        ldp  p0, [lon]
        ldp  p1, [lat]
        call ground_height
        ldw  r2, [p6 + AIRPORT_FEET]
        exts p1, r2
        itof p1, p1
        mulf p1, #FOOT
        subf p0, p1
        addf p0, #HILL_ROOM
        ldp  p1, [final_away]
        movp p2, p1
        addf p2, #500 + AIM_POINT
        mulf p2, #GLIDE
        cmpf p0, p2
        movp p0, p1
        jgts @there
        addf p0, #500
        jmp  @farther
@there: stp  [final_away], p0
        call before_runway
        ldw  r8, [chosen_heading]
        ldw  r9, [start_chosen]
        cmp  r9, #START_PARKED
        jne  @faces
        call take_ramp
        mov  r9, #START_RUNWAY        ; the rest is as on the runway
@faces: push r9
        push r8
        ; Its height.
        ldw  r0, [p6 + AIRPORT_FEET]
        exts p6, r0
        itof p6, p6
        mulf p6, #FOOT
        ldp  p7, [plane]
        pop  r8
        pop  r9
        test r9, r9
        jne  @final
        ldp  p0, [p7 + P_LEGS]
        ldp  p0, [p0 + LEG_PLACE + 4]
        subf p6, p0
        subf p6, #0.08                ; the wheels carry it already
        stp  [plane_y], p6
        ; What needs flaps for a landing also takes off with some.
        ldp  p0, [p7 + P_APPROACH_FLP]
        cmpf p0, #0.9
        jles @clean
        movf p0, #FLAP_STEP
        stp  [flap_lever], p0
        stp  [flaps], p0
@clean: mov  r9, #0
        jmp  @point
@final: ldp  p0, [final_away]
        addf p0, #AIM_POINT
        mulf p0, #GLIDE
        addf p6, p0
        stp  [plane_y], p6
        ldp  p0, [p7 + P_APPROACH_PWR]
        stp  [throttle], p0
        stp  [power], p0
        ldp  p0, [p7 + P_APPROACH_FLP]
        stp  [flap_lever], p0
        stp  [flaps], p0
        ldp  p1, [p7 + P_APPROACH]
        sin  p0, r8
        mulf p0, p1
        stp  [speed_x], p0
        cos  p0, r8
        mulf p0, p1
        stp  [speed_z], p0
        mulf p1, #-GLIDE
        stp  [speed_y], p1
        ldp  p0, [p7 + P_APPROACH_UP]
        stp  [hold_pitch], p0
        mulf p0, #1 / RADIANS
        ftoi p0, p0
        mov  r9, r0
@point: ldp  p0, [p7 + P_TRIM]
        stp  [trim], p0
        mov  r0, r8
        mov  r1, r9
; Point the plane somewhere. In: r0 = the heading, r1 = how far up.
point_plane:
        stw  [hold_course], r0
        stw  [chase_heading + 2], r0
        movp p4, #body_right
        call set_axes
        movp p4, #body_right
        movp p5, #plane_angles
        call find_angles
        movf p0, #700
        ldp  p1, [throttle]
        mulf p1, #2000
        addf p0, p1
        stp  [rpm], p0
        jmp  measure_height

; Everything that moves or turns begins at 0.
still_plane:
        fill_bytes 0, speed_x, 6 * 4
        fill_bytes 0, elevator, 9 * 4
        movf p0, #1
        stp  [wheels], p0
        stp  [wheel_lever], p0
        fill_bytes 0, want_pitch, 3 * 4
        movf p0, #0
        stp  [power], p0
        stp  [air_brakes], p0
        stp  [hold_pitch], p0
        stp  [hold_roll], p0
        stp  [stick_x], p0
        stp  [stick_y], p0
        stp  [lon_rest], p0
        stp  [lat_rest], p0
        stp  [climb_shown], p0
        stp  [ball_place], p0
        stp  [touch_speed], p0
        movp p0, #0
        stp  [broken], p0
        mov  r0, #0
        stw  [wheels_down], r0
        ret

; ---- Is it on a runway? ----

        .var strip_found, 4           ; the record of the runway below, or 0
        .var strip_port, 4            ; the airport that it belongs to
        .var strip_end_found, 2       ; which end it came from: 0 or 4, for its name
        .var strip_aside, 4           ; meters from its middle line
        .var strip_past, 4            ; and from where it starts
STRIP_FINDS = 18                      ; bytes, from `strip_found` to here
        .var strip_kept, STRIP_FINDS

; Look for a runway below the plane. Changes everything.
find_strip:
        movp p0, #0
        stp  [strip_found], p0
        movp p5, #near_ports
@port:  pushp p5
        ldp  p6, [p5 + NEAR_PORT]
        cmpp p6, #0
        jeq  @other
        stp  [strip_port], p6
        ldw  r8, [p6 + AIRPORT_STRIPS]
        ldp  p7, [p6 + AIRPORT_STRIP]
        ldp  p0, [ports]
        addp p7, p0
@strip: call from_plane
        ldw  r9, [p7 + STRIP_HEADING]
        sin  p5, r9
        cos  p6, r9
        ; How far the plane is ahead of its middle, and to the right.
        movp p2, p0
        mulf p2, p5
        movp p3, p1
        mulf p3, p6
        addf p2, p3
        negf p2
        mulf p0, p6
        mulf p1, p5
        subf p0, p1
        negf p0
        movp p1, p0
        absf p1
        ldp  p3, [p7 + STRIP_WIDE]
        addf p3, #1
        cmpf p1, p3
        jgts @next
        movp p1, p2
        absf p1
        ldp  p3, [p7 + STRIP_LONG]
        cmpf p1, p3
        jles @found
@next:  addp p7, #STRIP_SIZE
        sub  r8, #1
        jne  @strip
@other: popp p5
        addp p5, #NEAR_SIZE
        cmpp p5, #near_ports + MOST_NEAR * NEAR_SIZE
        jne  @port
        ret
@found: popp p5
        stp  [strip_found], p7
        stp  [strip_aside], p1
        absf p0
        stp  [strip_aside], p0
        ; Which way does it go?
        mov  r4, #0
        ldw  r0, [plane_angles + 2]
        sub  r0, r9
        add  r0, #$4000
        cmp  r0, #$8000
        jltu @first
        mov  r4, #4
@first: stw  [strip_end_found], r4
        test r4, r4
        jne  @back
        addf p2, p3
        jmp  @keep
@back:  subf p3, p2
        movp p2, p3
@keep:  stp  [strip_past], p2
        ret

; ---- Landings ----

        .var steps_up, 2              ; how long all wheels have been in the air, in steps
        .var landing, 2               ; 1 after it has come down, until it stands or is up again
        .var report_time, 2           ; pictures that the report stays
        .var worst_touch, 4           ; how fast it came down, in feet a minute
        .var landings, 2              ; for the logbook
        .var best_touch, 2            ; feet a minute, or 0
        .var book_landings, 2         ; how many of them were as the controllers wanted
FLOWN = 120                           ; less than two seconds in the air is only a bounce

begin_landing:
        mov  r0, #0
        stw  [steps_up], r0
        stw  [landing], r0
        stw  [report_time], r0
        stw  [tip_step], r0
        stw  [too_low], r0
        stw  [goal_new], r0
        movp p0, #0
        stp  [tip], p0
        ret

; After each step.
watch_wheels:
        ldw  r0, [wheels_down]
        test r0, r0
        jne  @down
        ldw  r0, [steps_up]
        add  r0, #1
        jeq  @done
        stw  [steps_up], r0
        cmp  r0, #FLOWN
        jne  @done
        mov  r0, #0                   ; it goes around
        stw  [landing], r0
        ret
@down:  mov  r0, #0
        stw  [steps_up], r0
@done:  ret

; The first wheel has just touched the ground. In: `touch_speed`. Changes p0 to p7.
touched_down:
        ldp  p5, [touch_speed]
        mulf p5, #60 / FOOT
        ldw  r0, [landing]
        test r0, r0
        jne  @again
        ldw  r0, [steps_up]
        cmp  r0, #FLOWN
        jltu @done
        mov  r0, #1
        stw  [landing], r0
        effect sound_squeal
        movf p0, #0
        stp  [worst_touch], p0
        pushp p5
        call find_strip
        popp p5
@again: ldp  p0, [worst_touch]
        cmpf p5, p0
        jles @done
        stp  [worst_touch], p5
        cmpf p5, #400
        jles @done
        effect sound_bump
@done:  ret

; When it stands still after a landing, say how it was.
judge_landing:
        ldw  r0, [report_time]
        test r0, r0
        jeq  @look
        sub  r0, #1
        stw  [report_time], r0
        jeq  clear_report
        jmp  show_news
@done:  ret
@look:  ldw  r0, [landing]
        test r0, r0
        jeq  @done
        ldp  p0, [speed_x]            ; over the ground, because there is wind
        mulf p0, p0
        ldp  p1, [speed_z]
        mulf p1, p1
        addf p0, p1
        cmpf p0, #4
        jgts @done
        mov  r0, #0
        stw  [landing], r0
        ldw  r0, [radio_open]
        test r0, r0
        jeq  @shows
        call close_radio
@shows: mov  r0, #360
        stw  [report_time], r0
        call clear_report
        ldp  p0, [strip_found]
        cmpp p0, #0
        jne  @runway
        print_at field_text, 7, 7, RED_TEXT
        jmp  @sink
@runway:
        print_at landed_text, 7, 7, GOLD_TEXT
        ldp  p0, [strip_port]
        addp p0, #AIRPORT_CODE
        movp p1, #TEXT + (7 * 64 + 17) * 4
        mov  r4, #GOLD_TEXT
        call print
        print_at runway_text, 22, 7, GOLD_TEXT
        ldp  p0, [strip_found]
        ldw  r2, [strip_end_found]
        ext  p1, r2
        addp p0, p1
        addp p0, #STRIP_NAMES
        movp p1, #TEXT + (7 * 64 + 29) * 4
        mov  r4, #GOLD_TEXT
        call print
        print_at middle_text, 7, 11, WHITE_TEXT
        ldp  p0, [strip_aside]
        mulf p0, #1 / FOOT
        number TEXT + (11 * 64 + 22) * 4, 4
        print_at past_text, 7, 13, WHITE_TEXT
        ldp  p0, [strip_past]
        mulf p0, #1 / FOOT
        number TEXT + (13 * 64 + 22) * 4, 4
@sink:  print_at sink_text, 7, 9, WHITE_TEXT
        ldp  p0, [worst_touch]
        number TEXT + (9 * 64 + 22) * 4, 4
        ; The verdict.
        ldp  p5, [worst_touch]
        movp p0, #hard_verdict
        cmpf p5, #480
        jgts @say
        movp p0, #firm_verdict
        cmpf p5, #280
        jgts @say
        movp p0, #good_verdict
        cmpf p5, #140
        jgts @say
        movp p0, #great_verdict
@say:   movp p1, #TEXT + (15 * 64 + 7) * 4
        mov  r4, #GREEN_TEXT
        call print
        ; Did everybody know that it was coming?
        ldw  r0, [by_book]
        ldw  r1, [good_calls]
        test r1, r1
        jeq  @said
        test r0, r0
        jeq  @said
        ldw  r1, [book_landings]
        add  r1, #1
        stw  [book_landings], r1
        print_at book_text, 7, 17, GOLD_TEXT
        ldw  r0, [good_calls]
        ext  p0, r0
        movp p1, #TEXT + (17 * 64 + 31) * 4
        mov  r8, #3
        call print_value
@said:  effect sound_good
        call note_landing
        ldp  p5, [worst_touch]
        ; Landings beside a runway are not counted.
        ldp  p0, [strip_found]
        cmpp p0, #0
        jeq  @save
        ldw  r0, [landings]
        add  r0, #1
        stw  [landings], r0
        ftoi p0, p5
        add  r0, #1
        ldw  r1, [best_touch]
        test r1, r1
        jeq  @best
        cmp  r0, r1
        jgeu @save
@best:  stw  [best_touch], r0
@save:  jmp  save_all

; The report leaves the lines above it to the radio. Changes p0.
clear_report:
        fill_bytes 0, TEXT + 7 * 64 * 4, 11 * 64 * 4
        ret
book_text:     .byte "BY THE BOOK. GOOD CALLS:", 0
landed_text:   .byte "LANDED AT", 0
runway_text:   .byte "RUNWAY", 0
field_text:    .byte "LANDED BESIDE THE RUNWAY", 0
sink_text:     .byte "CAME DOWN AT        FT/MIN", 0
middle_text:   .byte "OFF THE MIDDLE      FT", 0
past_text:     .byte "FROM ITS START      FT", 0
great_verdict: .byte "HARDLY ANYBODY NOTICED.", 0
good_verdict:  .byte "A GOOD LANDING.", 0
firm_verdict:  .byte "FIRM, BUT GOOD.", 0
hard_verdict:  .byte "HARD. RAISE THE NOSE EARLIER.", 0

; ---- Tips ----

; Two lines at the top of the screen, for who has the help switched on.
        .var tip, 4                   ; the text that shows now, or 0
        .var tip_step, 2
        .var goal_new, 2              ; for so many pictures yet, explain the mark over the goal
        .var too_low, 2               ; for so many pictures yet, say why time does not run faster

give_tips:
        ; This one is for everybody.
        ldw  r0, [HORN + SYNTH_GATE]
        test r0, r0
        movp p0, #stall_tip
        jne  show_tip
        ; So is this one: nobody should land without wheels.
        ldp  p1, [wheel_lever]
        cmpf p1, #0.5
        jges @rolls_on
        ldp  p1, [above_ground]
        cmpf p1, #180
        jgts @rolls_on
        ldp  p1, [speed_y]
        cmpf p1, #-1
        movp p0, #wheels_tip
        jlts show_tip
@rolls_on:
        ldw  r0, [too_low]
        test r0, r0
        jeq  @helped
        sub  r0, #1
        stw  [too_low], r0
        movp p0, #fast_tip
        jmp  show_tip
@helped:
        ldw  r0, [goal_new]
        test r0, r0
        jeq  @learn
        sub  r0, #1
        stw  [goal_new], r0
        movp p0, #goal_tip
        jmp  show_tip
@learn: ; A lesson says what is next, if it is not what the tips say anyway.
        ldp  p1, [lesson_step]
        cmpp p1, #0
        jeq  @usual
        ldp  p0, [p1 + STEP_TEXT]
        cmpp p0, #0
        jne  show_tip
@usual: ldw  r0, [helped]
        test r0, r0
        movp p0, #0
        jeq  show_tip
        ldw  r0, [wheels_down]
        test r0, r0
        jne  @ground
        call is_flaps_time
        movp p0, #flaps_tip
        jne  show_tip
        call is_brakes_time
        movp p0, #brakes_tip
        jne  show_tip
        ldw  r0, [pilot_on]           ; there is nothing to do
        test r0, r0
        jne  @nothing
        ldw  r0, [start_chosen]
        ldw  r1, [tip_step]
        test r1, r1
        jne  @after
        test r0, r0
        jne  @final
        ; The first climb.
        ldp  p1, [above_ground]
        movp p0, #climb_tip
        cmpf p1, #240
        jles show_tip
        mov  r2, #1                   ; r1 is a part of p0
        stw  [tip_step], r2
        jmp  show_tip
@after: ; Then five more things, and no more after that.
        mov  r2, r1
        cmp  r2, #1500
        jgeu @quiet
        add  r2, #1
        stw  [tip_step], r2
        movp p0, #trim_tip
        cmp  r2, #300
        jltu show_tip
        movp p0, #look_tip
        cmp  r2, #600
        jltu show_tip
        movp p0, #radio_tip
        cmp  r2, #900
        jltu show_tip
        movp p0, #map_tip
        cmp  r2, #1200
        jltu show_tip
        movp p0, #pilot_tip
        jmp  show_tip
@quiet: ldp  p1, [above_ground]
        cmpf p1, #60
        jgts @nothing
@final: ; In the clouds there is nothing to aim at.
        ldw  r2, [guiding]
        test r2, r2
        jeq  @sees
        ldp  p1, [above_ground]
        movp p0, #bars_tip
        cmpf p1, #90
        jgts show_tip
@sees:  ; Faster planes come down faster, and so they begin earlier.
        ldp  p1, [plane]
        ldp  p1, [p1 + P_APPROACH]
        mulf p1, #0.4
        ldp  p0, [above_ground]
        cmpf p0, p1
        movp p0, #flare_tip
        jles show_tip
        ldp  p1, [above_ground]
        movp p0, #lamps_tip
        cmpf p1, #150
        jles show_tip
        movp p0, #aim_tip
        jmp  show_tip
@ground:
        ldw  r0, [report_time]
        test r0, r0
        jne  @nothing
        ldw  r0, [landing]
        test r0, r0
        movp p0, #brake_tip
        jne  show_tip
        ldw  r2, [path_count]
        test r2, r2
        movp p0, #taxi_tip
        jne  show_tip
        ldw  r2, [atc]
        cmp  r2, #ATC_TAXI
        movp p0, #hold_tip
        jeq  show_tip
        ldp  p1, [throttle]
        cmpf p1, #0.9
        jgts @rolls
        ldw  r2, [landed_here]
        test r2, r2
        movp p0, #again_tip
        jne  show_tip
        ; From the ramp it first has to get to the runway.
        ldw  r2, [start_chosen]
        cmp  r2, #START_PARKED
        jne  @rolls
        ldw  r2, [atc]
        cmp  r2, #ATC_NONE
        movp p0, #ramp_tip
        jeq  show_tip
@rolls:
        ldp  p1, [throttle]
        movp p0, #power_tip
        cmpf p1, #0.9
        jlts show_tip
        ldp  p1, [plane]
        ldp  p1, [p1 + P_ROTATE]
        subf p1, #3
        ldp  p0, [knots]
        cmpf p1, p0
        movp p0, #roll_tip
        jgts show_tip
        movp p0, #pull_tip
        jmp  show_tip
@nothing:
        movp p0, #0
; Is it so slow that a jet needs more flaps? The answer is in the flags: not equal. Changes p0 to p3.
is_flaps_time:
        mov  r4, #0
        ldp  p3, [plane]
        ldw  r0, [p3 + P_FLAGS]
        test r0, #FLAG_JET
        jeq  @say
        ldp  p0, [flap_lever]
        cmpf p0, #0.9
        jges @say
        ldp  p0, [speed_y]            ; after a takeoff it only gets faster
        cmpf p0, #1
        jgts @say
        call least_speed
        mulf p1, #1.94384 * 1.05
        ldp  p0, [knots]
        cmpf p0, p1
        jges @say
        mov  r4, #1
@say:   test r4, r4
        ret

; Does a jet come in much too fast? In the same way. Changes p0 to p3.
is_brakes_time:
        mov  r4, #0
        ldp  p3, [plane]
        ldw  r0, [p3 + P_FLAGS]
        test r0, #FLAG_JET
        jeq  @say
        ldp  p0, [wheel_lever]
        cmpf p0, #0.5
        jlts @say
        ldp  p0, [speed_y]
        cmpf p0, #-2
        jges @say
        ldp  p1, [p3 + P_LAND]
        mulf p1, #1.25
        ldp  p0, [knots]
        cmpf p0, p1
        jles @say
        mov  r4, #1
@say:   test r4, r4
        ret

; In: p0 = two templates after each other, or 0. Changes everything.
show_tip:
        ldp  p1, [tip]
        cmpp p0, p1
        jeq  @done
        stp  [tip], p0
        fill_bytes 0, TEXT + 64 * 4, 3 * 64 * 4
        cmpp p0, #0
        jeq  @done
        call compose_label
        movp p1, #TEXT + (64 + 2) * 4
        mov  r4, #GOLD_TEXT
        call print
        ldp  p0, [tip]
@over:  ldb  r2, [p0]
        addp p0, #1
        test r2, r2
        jne  @over
        call compose_label
        movp p1, #TEXT + (3 * 64 + 2) * 4
        mov  r4, #GOLD_TEXT
        jmp  print
@done:  ret
wheels_tip: .byte "THE WHEELS ARE STILL INSIDE!", 0, "HOLD B AND PRESS A.", 0
flaps_tip: .byte "TO FLY SLOWER IT NEEDS MORE FLAPS:", 0, "HOLD B, AND PUSH THE STICK RIGHT.", 0
brakes_tip: .byte "TOO FAST? A OPENS THE AIR BRAKES.", 0, "LAND WITH ", SAY_LAND, " KNOTS.", 0
stall_tip: .byte "TOO SLOW! NOSE DOWN, AND MORE POWER.", 0, 0
fast_tip:  .byte "TIME CAN RUN FASTER ONLY WITH", 0, "1000 FEET OF AIR BELOW.", 0
ramp_tip:  .byte "X OPENS THE RADIO. ASK FOR THE WAY,", 0, "OR JUST TAXI TO THE RUNWAY.", 0
taxi_tip:  .byte "FOLLOW THE GREEN MARK SLOWLY.", 0, "R2: MORE POWER, A: BRAKE, L R: STEER.", 0
hold_tip:  .byte "STOP BEFORE THE RUNWAY WITH A. THEN", 0, "TUNE THE TOWER WITH X, AND CALL IT.", 0
again_tip: .byte "R2: TAKE OFF ONCE MORE.", 0, "X: ASK THE WAY TO A PARKING PLACE.", 0
power_tip: .byte "HOLD R2 FOR FULL POWER.", 0, "STEER WITH THE STICK.", 0
roll_tip:  .byte "STAY IN THE MIDDLE.", 0, "AT ", SAY_ROTATE, " KNOTS, PULL THE STICK BACK.", 0
pull_tip:  .byte "PULL BACK GENTLY.", 0, 0
climb_tip: .byte "CLIMB WITH ", SAY_CLIMB, " KNOTS. IF IT IS SLOWER,", 0, "LOWER THE NOSE A LITTLE.", 0
trim_tip:  .byte "LET GO, AND THE NOSE STAYS THERE.", 0, "LEAN TO ONE SIDE TO TURN.", 0
look_tip:  .byte "SELECT SHOWS THE PLANE FROM OUTSIDE.", 0, "L2 IS LESS POWER.", 0
radio_tip: .byte "X OPENS THE RADIO. TELL THE TOWER", 0, "THAT YOU WOULD LIKE TO LAND.", 0
map_tip:   .byte "START, AND THEN X, OPENS THE MAP.", 0, "IT LEADS YOU TO ANY AIRPORT.", 0
pilot_tip: .byte "X, AND THEN Y, HAS THE AUTOPILOT.", 0, "IT HOLDS WHAT YOU SET.", 0
bars_tip:  .byte "KEEP THE PINK BARS CROSSED IN THE", 0, "MIDDLE. POWER KEEPS ", SAY_LAND, " KNOTS.", 0
goal_tip:  .byte "THE GREEN MARK IS OVER YOUR AIRPORT.", 0, "AT THE EDGE, IT SHOWS WHERE TO TURN.", 0
aim_tip:   .byte "KEEP THE START OF THE RUNWAY IN ONE", 0, "PLACE IN THE WINDOW, WITH ", SAY_LAND, " KNOTS.", 0
lamps_tip: .byte "AIM FOR TWO RED AND TWO WHITE LAMPS.", 0, "MORE RED IS TOO LOW.", 0
flare_tip: .byte "HOLD L2. RAISE THE NOSE BIT BY BIT,", 0, "AND LET IT SINK.", 0
brake_tip: .byte "HOLD A TO BRAKE.", 0, 0
