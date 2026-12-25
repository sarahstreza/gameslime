; Short lessons. Each is a flight of a few minutes that says what to do, one thing after the other. All of
; them are open from the start, and a lesson has no way to fail: a step just waits until it is done. For
; each there is also a bonus, for who likes to try something bold.

; ---- What a lesson is made of ----

; A step is done when something in the memory is as it should be, for some pictures without a break.
STEP_TEXT  = 0                        ; two lines to show, or 0 for the usual tips
STEP_PLACE = 4                        ; what to look at,
STEP_VALUE = 8                        ; what it has to be,
STEP_REACH = 12                       ; and how close to that, for IS_NEAR and IS_TOWARD
STEP_KIND  = 16
STEP_HOLD  = 18                       ; pictures
STEP_SIZE  = 20

IS_OVER    = 0                        ; how it has to be: one of these,
IS_UNDER   = 1
IS_NEAR    = 2
IS_TOWARD  = 3                        ; like the last one, but in degrees around a compass
IN_WORD    = 4                        ; and what is there: 16 bits, or otherwise a floating-point number,
IN_CALL    = 8                        ; or a routine that finds it, for p0. It may change everything
IN_SIZE    = 16                       ; without its sign

        .macro step text, kind, place, value, reach, hold
        .long \text, \place
        .float \value, \reach
        .word \kind, \hold
        .endm
; Only wait.
        .macro pause text, pictures
        step \text, IS_UNDER | IN_WORD, paused, 0.5, 0.0, \pictures
        .endm
        .macro last_step
        .long NO_STEP
        .endm
NO_STEP = 1

LESSON_NAME    = 0
LESSON_ABOUT   = 4                    ; one line for the list
LESSON_STEPS   = 8
LESSON_CODE    = 12                   ; of the airport
LESSON_CHOICES = 16                   ; the plane, the start, the time, the weather and the help, as in the menu
LESSON_HIGH    = 26                   ; feet over the airport, if it begins in the air and not before a landing
LESSON_ALONE   = 28                   ; there are no other planes: 1 if nobody talks either, or 2
LESSON_BONUS   = 32                   ; a step for it. Its text is one line for the list
LESSON_SIZE    = 52

lessons:
        .long stick_name, stick_about, stick_steps
        .byte "KBFI"
        .word 0, START_FINAL, 0, 0, 1, 1500, 1, 0
        step stick_bonus, IS_OVER | IN_SIZE, roll_now, 1.047, 0.0, 5

        .long takeoff_name, takeoff_about, takeoff_steps
        .byte "KBFI"
        .word 0, START_RUNWAY, 4, 0, 1, 0, 1, 0
        step takeoff_bonus, IS_OVER | IN_CALL, knots_down_low, 95.0, 0.0, 1

        .long landing_name, landing_about, landing_steps
        .byte "KBFI"
        .word 0, START_FINAL, 0, 1, 1, 0, 1, 0
        step landing_bonus, IS_UNDER | IN_CALL, touch_of_landing, 150.0, 0.0, 1

        .long hand_name, hand_about, hand_steps
        .byte "KSEA"
        .word 0, START_FINAL, 0, 0, 0, 4000, 1, 0
        step hand_bonus, IS_OVER | IN_WORD, HORN + SYNTH_GATE, 0.5, 0.0, 120

        .long around_name, around_about, around_steps
        .byte "KOLM"
        .word 0, START_RUNWAY, 1, 0, 1, 0, 1, 0
        step around_bonus, IS_UNDER | IN_CALL, place_of_landing, 244.0, 0.0, 1

        .long radio_name, radio_about, radio_steps
        .byte "KBFI"
        .word 0, START_PARKED, 4, 1, 1, 0, 2, 0
        step radio_bonus, IS_OVER | IN_CALL, knots_to_runway, 35.0, 0.0, 1

        .long clouds_name, clouds_about, clouds_steps
        .byte "KSEA"
        .word 0, START_FINAL, 3, LOW_CLOUDS, 1, 0, 1, 0
        step clouds_bonus, IS_OVER | IN_CALL, own_hands, 0.5, 0.0, 60

        .long big_name, big_about, big_steps
        .byte "KSEA"
        .word 4, START_RUNWAY, 1, 1, 1, 0, 1, 0
        step big_bonus, IS_OVER | IN_CALL, knots_below_2500, 280.0, 0.0, 1
LESSONS = 8

stick_steps:
        pause watch_step, 170
        step power_step, IS_OVER, throttle, 0.95, 0.0, 1
        step raise_step, IS_OVER, pitch_now, 0.1, 0.0, 30
        step climbs_step, IS_OVER, plane_y, 3000 * FOOT, 0.0, 1
        step left_step, IS_UNDER, roll_now, -0.25, 0.0, 45
        step right_step, IS_OVER, roll_now, 0.25, 0.0, 45
        step south_step, IS_TOWARD | IN_CALL, heading_degrees, 180.0, 10.0, 45
        step lower_step, IS_UNDER, plane_y, 2500 * FOOT, 0.0, 1
        last_step
takeoff_steps:
        step power_tip, IS_OVER, throttle, 0.95, 0.0, 1
        step roll_tip, IS_OVER, knots, 53.0, 0.0, 1
        step pull_tip, IS_OVER, above_ground, 8.0, 0.0, 1
        step climb_tip, IS_OVER, above_ground, 150.0, 0.0, 1
        step lake_step, IS_TOWARD | IN_CALL, heading_degrees, 50.0, 10.0, 30
        step level_step, IS_OVER, above_ground, 300.0, 0.0, 1
        last_step
landing_steps:
        step 0, IS_OVER | IN_WORD, report_time, 0.5, 0.0, 75
        step 0, IS_UNDER | IN_WORD, news, 0.5, 0.0, 75 ; read them all first
        last_step
hand_steps:
        pause alone_step, 170
        step idle_step, IS_UNDER, throttle, 0.05, 0.0, 1
        step horn_step, IS_OVER | IN_WORD, HORN + SYNTH_GATE, 0.5, 0.0, 1
        step dive_step, IS_OVER, knots, 75.0, 0.0, 15
        step flaps_step, IS_OVER, flaps, 0.9, 0.0, 1
        step slow_step, IS_NEAR, knots, 57.0, 8.0, 150
        step clean_step, IS_UNDER, flap_lever, 0.05, 0.0, 1
        step fast_step, IS_OVER, knots, 90.0, 0.0, 1
        last_step
around_steps:
        step 0, IS_OVER, above_ground, 150.0, 0.0, 1
        step crosswind_step, IS_TOWARD | IN_CALL, heading_degrees, 80.0, 14.0, 240
        step downwind_step, IS_TOWARD | IN_CALL, heading_degrees, 350.0, 12.0, 15
        step along_step, IS_OVER | IN_CALL, before_landing, 2600.0, 0.0, 1
        step base_step, IS_TOWARD | IN_CALL, heading_degrees, 260.0, 14.0, 10
        step final_step, IS_TOWARD | IN_CALL, heading_degrees, 170.0, 20.0, 10
        step 0, IS_OVER | IN_WORD, report_time, 0.5, 0.0, 75
        step 0, IS_UNDER | IN_WORD, news, 0.5, 0.0, 75 ; read them all first
        last_step
radio_steps:
        step open_step, IS_OVER | IN_WORD, radio_open, 0.5, 0.0, 1
        step ground_step, IS_NEAR | IN_WORD, station_kind, GROUND, 0.5, 1
        step call_step, IS_NEAR | IN_WORD, atc, ATC_TAXI, 0.5, 1
        step 0, IS_NEAR | IN_WORD, station_kind, TOWER, 0.5, 1
        step tower_step, IS_NEAR | IN_WORD, atc, ATC_TAKEOFF, 0.5, 1
        step 0, IS_OVER, above_ground, 120.0, 0.0, 1
        last_step
clouds_steps:
        step pilot_step, IS_OVER | IN_WORD, pilot_on, 0.5, 0.0, 1
        step trust_step, IS_UNDER, above_ground, 75.0, 0.0, 1
        step 0, IS_OVER | IN_WORD, report_time, 0.5, 0.0, 75
        step 0, IS_UNDER | IN_WORD, news, 0.5, 0.0, 75 ; read them all first
        last_step
big_steps:
        step power_tip, IS_OVER, throttle, 0.95, 0.0, 1
        step 0, IS_OVER, above_ground, 25.0, 0.0, 1
        step wheels_step, IS_UNDER, wheels, 0.05, 0.0, 1
        step thousands_step, IS_OVER, plane_y, 2500 * FOOT, 0.0, 1
        step west_step, IS_TOWARD | IN_CALL, heading_degrees, 270.0, 10.0, 30
        step 0, IS_OVER, plane_y, 3000 * FOOT, 0.0, 60
        last_step

stick_name:    .byte "THE STICK", 0
stick_about:   .byte "CLIMB, TURN AND GO DOWN AGAIN.", 0
stick_bonus:   .byte "LEAN MORE THAN 60 DEGREES.", 0
takeoff_name:  .byte "TAKING OFF", 0
takeoff_about: .byte "OFF THE GROUND, AND OVER THE LAKE.", 0
takeoff_bonus: .byte "95 KNOTS BEFORE 100 FEET.", 0
landing_name:  .byte "LANDING", 0
landing_about: .byte "THE RUNWAY IS STRAIGHT AHEAD.", 0
landing_bonus: .byte "TOUCH WITH LESS THAN 150 FT/MIN.", 0
hand_name:     .byte "ALL BY HAND", 0
hand_about:    .byte "NO HELP, NO POWER, AND A STALL.", 0
hand_bonus:    .byte "MAKE THE HORN SOUND FOR 4 SECONDS.", 0
around_name:   .byte "AROUND THE AIRPORT", 0
around_about:  .byte "TAKE OFF, FOUR TURNS, AND LAND.", 0
around_bonus:  .byte "TOUCH DOWN IN THE FIRST 800 FEET.", 0
radio_name:    .byte "THE RADIO", 0
radio_about:   .byte "FROM A PARKING PLACE INTO THE AIR.", 0
radio_bonus:   .byte "TAXI WITH 35 KNOTS.", 0
clouds_name:   .byte "THROUGH THE CLOUDS", 0
clouds_about:  .byte "THE AUTOPILOT FINDS THE RUNWAY.", 0
clouds_bonus:  .byte "FLY BY HAND FROM 500 FEET.", 0
big_name:      .byte "THE BIG ONE", 0
big_about:     .byte "A BORING 747, INTO THE SUNSET.", 0
big_bonus:     .byte "280 KNOTS BELOW 2500 FEET.", 0

watch_step:     .byte "THE PLANE FLIES BY ITSELF. THE RIGHT", 0, "STICK LOOKS AROUND.", 0
power_step:     .byte "HOLD R2 UNTIL IT HAS FULL POWER.", 0, "L2 IS LESS POWER.", 0
raise_step:     .byte "RAISE THE NOSE A LITTLE WITH THE", 0, "LEFT STICK, AND LET GO.", 0
climbs_step:    .byte "IT STAYS THERE, AND CLIMBS.", 0, "WAIT FOR 3000 FEET.", 0
left_step:      .byte "LEAN TO THE LEFT, AND LET GO.", 0, "IT TURNS.", 0
right_step:     .byte "AND NOW TO THE RIGHT.", 0, 0
south_step:     .byte "TURN UNTIL THE HEADING IS 180, AND", 0, "THEN LEVEL THE WINGS.", 0
lower_step:     .byte "LOWER THE NOSE A LITTLE,", 0, "AND GO DOWN TO 2500 FEET.", 0
lake_step:      .byte "LEAN TO THE LEFT, AND FLY OVER THE", 0, "LAKE WITH A HEADING OF 050.", 0
level_step:     .byte "CLIMB TO 1000 FEET.", 0, "SELECT SHOWS THE PLANE FROM OUTSIDE.", 0
alone_step:     .byte "THE HELP IS OFF. THE NOSE GOES WHERE", 0, "IT WANTS, SO KEEP A HAND ON THE STICK.", 0
idle_step:      .byte "HOLD L2 UNTIL THERE IS NO POWER.", 0, 0
horn_step:      .byte "KEEP THE NOSE UP, AND GET SLOWER,", 0, "UNTIL THE HORN SOUNDS.", 0
dive_step:      .byte "THE WING STALLS. NOSE DOWN, AND FULL", 0, "POWER, UNTIL 75 KNOTS.", 0
flaps_step:     .byte "NOW ALL FLAPS: HOLD B, AND PUSH THE", 0, "STICK TO THE RIGHT THREE TIMES.", 0
slow_step:      .byte "WITH FLAPS IT CAN FLY SLOWLY. KEEP", 0, "50 TO 65 KNOTS FOR 5 SECONDS.", 0
clean_step:     .byte "THE FLAPS IN AGAIN: HOLD B, AND PUSH", 0, "THE STICK TO THE LEFT.", 0
fast_step:      .byte "FULL POWER, AND 90 KNOTS.", 0, 0
crosswind_step: .byte "TURN LEFT, TO A HEADING OF 080,", 0, "AND CLIMB TO 1200 FEET.", 0
downwind_step:  .byte "LEVEL OFF, AND TURN LEFT AGAIN,", 0, "TO 350.", 0
along_step:     .byte "THE RUNWAY IS ON THE LEFT NOW. FLY", 0, "PAST IT, AND SOME WAY ON.", 0
base_step:      .byte "TURN LEFT TO 260,", 0, "AND BEGIN TO GO DOWN.", 0
final_step:     .byte "LEFT ONCE MORE, TO 170,", 0, "AND TO THE RUNWAY.", 0
open_step:      .byte "X OPENS THE RADIO, AND B CLOSES IT.", 0, 0
ground_step:    .byte "CHOOSE THE FREQUENCY OF GROUND", 0, "WITH A. THAT TUNES IT.", 0
call_step:      .byte "X AGAIN, AND ASK FOR THE WAY TO THE", 0, "RUNWAY. THEN X SAYS IT BACK.", 0
tower_step:     .byte "TELL THE TOWER THAT YOU ARE READY,", 0, "AND SAY BACK WHAT IT ALLOWS.", 0
pilot_step:     .byte "X, AND THEN Y, HAS THE AUTOPILOT.", 0, "SWITCH IT ON WITH A.", 0
trust_step:     .byte "B CLOSES THE WINDOW. IT FOLLOWS THE", 0, "BEAM. KEEP 65 KNOTS WITH R2 AND L2.", 0
wheels_step:    .byte "THE WHEELS GO UP BY THEMSELVES. IF", 0, "NOT: HOLD B AND PRESS A.", 0
thousands_step: .byte "CLIMB TO 2500 FEET. IT WEIGHS MORE", 0, "THAN 200 SMALL PLANES: BE PATIENT.", 0
west_step:      .byte "TURN RIGHT TO A HEADING OF 270,", 0, "INTO THE SUN.", 0

; ---- What only lessons ask for. Out: p0 ----

; How fast it flies while it is lower than 100 feet?
knots_down_low:
        movf p0, #0
        ldw  r2, [wheels_down]
        test r2, r2
        jne  @done
        ldp  p1, [above_ground]
        cmpf p1, #32
        jges @done
        ldp  p0, [knots]
@done:  ret

; And while it taxis to the runway?
knots_to_runway:
        movf p0, #0
        ldw  r2, [atc]
        cmp  r2, #ATC_TAXI
        jne  @done
        ldp  p0, [knots]
@done:  ret

; And below 2,500 feet?
knots_below_2500:
        movf p0, #0
        ldp  p1, [plane_y]
        cmpf p1, #2500 * FOOT
        jges @done
        ldp  p0, [knots]
@done:  ret

; How hard was the landing on a runway, and how far was it from where that starts?
touch_of_landing:
        ldp  p1, [worst_touch]
        jmp  only_landed
place_of_landing:
        ldp  p1, [strip_past]
only_landed:
        movf p0, #100000
        ldw  r4, [report_time]
        test r4, r4
        jeq  @done
        ldp  p2, [strip_found]
        cmpp p2, #0
        jeq  @done
        movp p0, p1
@done:  ret

; How many meters before the runway in use?
before_landing:
        ldp  p7, [use_strip]
        ldw  r8, [use_end]
        call from_strip
        movp p0, p2
        ret

; Does somebody steer by hand between 500 feet and the end of the clouds?
own_hands:
        movf p0, #0
        ldw  r2, [pilot_on]
        test r2, r2
        jne  @done
        ldp  p1, [above_ground]
        cmpf p1, #155
        jges @done
        cmpf p1, #62
        jles @done
        movf p0, #1
@done:  ret

; ---- During a flight ----

        .var lesson, 2                ; its number and 1 more, or 0 without one
        .var lesson_step, 4           ; 0 once it is over
        .var lesson_held, 2           ; pictures for which this step has been as it should be
        .var bonus_held, 2
        .var bonus_got, 2             ; 1 in this flight
        .var lessons_done, 2          ; a bit for each
        .var bonuses_done, 2

; What the menu says is set aside during a lesson.
choice_places: .long plane_chosen, start_chosen, time_chosen, weather_chosen, helped, port_chosen, strip_chosen
CHOICES = 7
        .var own_choices, CHOICES * 2

; Change those that are set and those that are kept against each other. Changes p0, p2 and p5 to p7.
swap_choices:
        movp p6, #choice_places
        movp p7, #own_choices
@next:  ldp  p5, [p6]
        ldw  r0, [p5]
        ldw  r1, [p7]
        stw  [p5], r1
        stw  [p7], r0
        addp p6, #4
        addp p7, #2
        cmpp p6, #choice_places + CHOICES * 4
        jne  @next
        ret

; In: r0 = its number. Out: p7 = the lesson. Changes p0 and p1.
lesson_at:
        mov  r2, #LESSON_SIZE
        mul  p0, r0, r2
        addp p0, #lessons
        movp p7, p0
        ret

; Begin the one that is lit. Changes everything.
begin_lesson:
        ldw  r0, [lesson]
        test r0, r0
        jne  @kept
        call swap_choices
@kept:  ldw  r0, [lesson_item]
        mov  r4, r0
        add  r4, #1
        stw  [lesson], r4
        call lesson_at
        ; As if somebody had chosen it all in the menu.
        movp p6, #choice_places
        movp p5, p7
        addp p5, #LESSON_CHOICES
        mov  r4, #5
@next:  ldp  p0, [p6]
        ldw  r6, [p5]
        stw  [p0], r6
        addp p6, #4
        addp p5, #2
        sub  r4, #1
        jne  @next
        ldw  r0, [p7 + LESSON_ALONE]
        stw  [traffic_pause], r0
        ldp  p5, [p7 + LESSON_CODE]
        call find_code
        stw  [port_chosen], r8
        mov  r0, #0
        stw  [strip_chosen], r0
        movp p0, #0
        stp  [goal], p0
        call take_plane
        call load_panel
        movp p0, #play_begins
        jmp  go_to

; After all else has begun. Changes everything.
place_lesson:
        mov  r0, #0
        stw  [lesson_held], r0
        stw  [bonus_held], r0
        stw  [bonus_got], r0
        movp p1, #0
        stp  [lesson_step], p1
        ldw  r0, [lesson]
        test r0, r0
        jeq  @done
        sub  r0, #1
        call lesson_at
        ldp  p0, [p7 + LESSON_STEPS]
        stp  [lesson_step], p0
        ldw  r0, [p7 + LESSON_ALONE]
        cmp  r0, #1
        jne  @high
        mov  r0, #0                   ; the tower keeps what it has to say
        stw  [next_wait], r0
        stw  [atc], r0
@high:  ldw  r0, [p7 + LESSON_HIGH]
        test r0, r0
        jeq  @done
        ext  p0, r0
        itof p0, p0
        mulf p0, #FOOT
        ldp  p1, [plane_y]
        addf p0, p1
        stp  [plane_y], p0
        jmp  pose_plane
@done:  ret

; Back to what the menu says. Changes everything.
leave_lesson:
        ldw  r0, [lesson]
        test r0, r0
        jeq  @done
        call swap_choices
        mov  r0, #0
        stw  [lesson], r0
        stw  [traffic_pause], r0
        movp p0, #0
        stp  [lesson_step], p0
        call take_plane
        jmp  load_panel
@done:  ret

; Once for each picture. Out: r0 = 1 if that was the last step. Changes everything.
watch_lesson:
        ldp  p7, [lesson_step]
        cmpp p7, #0
        jeq  @on
        ldw  r0, [bonus_got]
        test r0, r0
        jne  @step
        ldw  r0, [lesson]
        sub  r0, #1
        call lesson_at
        addp p7, #LESSON_BONUS
        movp p6, #bonus_held
        call hold_step
        jeq  @step
        mov  r0, #1
        stw  [bonus_got], r0
        effect sound_good
@step:  ldp  p7, [lesson_step]
        movp p6, #lesson_held
        call hold_step
        jeq  @on
        mov  r0, #0
        stw  [lesson_held], r0
        addp p7, #STEP_SIZE
        stp  [lesson_step], p7
        ldp  p0, [p7]
        cmpp p0, #NO_STEP
        jeq  @over
        effect sound_choose
@on:    mov  r0, #0
        ret
@over:  mov  r0, #1
        ret

; Has a step been done for long enough? In: p7 = the step, p6 = where its pictures are counted.
; Out: r0 = 1 if so, and the flags for that. Keeps p6 and p7.
hold_step:
        pushp p6
        pushp p7
        ldw  r8, [p7 + STEP_KIND]
        ldp  p0, [p7 + STEP_PLACE]
        test r8, #IN_CALL
        jeq  @reads
        push r8
        call p0
        pop  r8
        jmp  @found
@reads: test r8, #IN_WORD
        jeq  @float
        ldw  r0, [p0]
        exts p0, r0
        itof p0, p0
        jmp  @found
@float: ldp  p0, [p0]
@found: popp p7
        popp p6
        test r8, #IN_SIZE
        jeq  @signed
        absf p0
@signed:
        ldp  p1, [p7 + STEP_VALUE]
        and  r8, #3
        cmp  r8, #IS_UNDER
        jeq  @under
        jgtu @near
        cmpf p0, p1
        jges @yes
        jmp  @no
@under: cmpf p0, p1
        jles @yes
        jmp  @no
@near:  subf p0, p1
        cmp  r8, #IS_NEAR
        jeq  @reach
        ; The shorter way around.
        cmpf p0, #180
        jles @west
        subf p0, #360
@west:  cmpf p0, #-180
        jges @reach
        addf p0, #360
@reach: absf p0
        ldp  p1, [p7 + STEP_REACH]
        cmpf p0, p1
        jles @yes
@no:    mov  r0, #0
        stw  [p6], r0
        test r0, r0
        ret
@yes:   ldw  r1, [p6]
        add  r1, #1
        stw  [p6], r1
        mov  r0, #0
        ldw  r2, [p7 + STEP_HOLD]
        cmp  r1, r2
        jltu @say
        mov  r0, #1
@say:   test r0, r0
        ret

; ---- When it is over ----

; The picture stands still, and whoever likes to can fly on from there.
praise_begins:
        ldw  r0, [radio_open]
        test r0, r0
        jeq  @closed
        call close_radio
@closed:
        mov  r0, #1
        stw  [time_rate], r0
        call show_rate
        call hush_plane
        call clear_speech
        call hush_radio
        movp p0, #0
        stp  [lesson_step], p0
        call show_tip
        call clear_message
        ; Keep it.
        ldw  r1, [lesson]
        sub  r1, #1
        mov  r0, #1
        shl  r0, r1
        ldw  r2, [lessons_done]
        or   r2, r0
        stw  [lessons_done], r2
        ldw  r3, [bonus_got]
        test r3, r3
        jeq  @keep
        ldw  r2, [bonuses_done]
        or   r2, r0
        stw  [bonuses_done], r2
@keep:  call save_all
        ldw  r0, [lesson]
        sub  r0, #1
        call lesson_at
        ldp  p0, [p7 + LESSON_NAME]
        movp p1, #TEXT + (5 * 64 + 6) * 4
        mov  r4, #WHITE_TEXT
        call print
        print_at done_text, 6, 7, GOLD_TEXT
        ldw  r0, [bonus_got]
        test r0, r0
        jeq  @missed
        print_at got_text, 6, 9, GREEN_TEXT
        jmp  @choices
@missed:
        print_at missed_text, 6, 9, GREEN_TEXT
        ldw  r0, [lesson]
        sub  r0, #1
        call lesson_at
        ldp  p0, [p7 + LESSON_BONUS]
        movp p1, #TEXT + (11 * 64 + 6) * 4
        mov  r4, #GREEN_TEXT
        call print
@choices:
        print_at next_text, 6, 13, WHITE_TEXT
        print_at on_text, 6, 15, WHITE_TEXT
        print_at list_text, 6, 17, WHITE_TEXT
        effect sound_good
        movp p0, #praise
        stp  [stage], p0
        ret
done_text:   .byte "DONE. WELL FLOWN!", 0
got_text:    .byte "AND WITH THE BONUS!", 0
missed_text: .byte "FOR THE BONUS, ANOTHER TIME:", 0
next_text:   .byte "A: THE NEXT LESSON", 0
on_text:     .byte "Y: FLY ON FROM HERE", 0
list_text:   .byte "B: ALL LESSONS", 0

praise: ldw  r0, [stage_time]
        cmp  r0, #20
        jltu @done
        ldw  r4, [pressed]
        test r4, #PAD_Y
        jne  @on
        test r4, #PAD_B | PAD_START
        jne  @list
        test r4, #PAD_A
        jeq  @done
        ldw  r0, [lesson_item]
        add  r0, #1
        cmp  r0, #LESSONS
        jeq  @list
        stw  [lesson_item], r0
        jmp  begin_lesson
@list:  call title_begins
        call clear_text
        jmp  open_lessons
@on:    call clear_message
        movp p0, #play
        stp  [stage], p0
@done:  ret

; ---- The list ----

        .var lesson_item, 2           ; the one that is lit

; From the menu, the first one that is not done is lit. Changes everything.
first_lesson:
        ldw  r1, [lessons_done]
        mov  r0, #0
@next:  test r1, #1
        jeq  @lit
        shr  r1, #1
        add  r0, #1
        cmp  r0, #LESSONS
        jne  @next
        mov  r0, #0
@lit:   stw  [lesson_item], r0
open_lessons:
        call open_page
        movp p0, #lessons_page
        stp  [stage], p0
        jmp  show_lessons

; Darken all of the picture behind a page of the menu, and take the rest away. Changes everything.
open_page:
        mov  r0, #0
        stw  [logo_shown], r0
        stw  [strip_from], r0
        jmp  clear_text

lessons_page:
        call fly_itself
        call read_choice
        test r4, #PAD_B | PAD_START | PAD_Y
        jne  @back
        test r4, #PAD_A
        jne  @begin
        ldw  r0, [lesson_item]
        test r4, #PAD_DOWN
        jeq  @up
        add  r0, #1
        jmp  @move
@up:    test r4, #PAD_UP
        jeq  @done
        sub  r0, #1
@move:  mov  r1, #LESSONS
        call wrap
        stw  [lesson_item], r0
        effect sound_click
        jmp  show_lessons
@begin: effect sound_choose
        jmp  begin_lesson
@back:  effect sound_click
        jmp  open_menu
@done:  ret

LESSON_ROW = 5
show_lessons:
        call clear_text
        print_at lessons_title, 3, 2, GREEN_TEXT
        mov  r8, #0
        movp p5, #TEXT + (LESSON_ROW * 64 + 1) * 4
@next:  mov  r0, r8
        call lesson_at
        mov  r4, #WHITE_TEXT
        ldw  r0, [lesson_item]
        cmp  r0, r8
        jne  @dark
        mov  r4, #GOLD_TEXT
        mov  r6, #'>'
        mov  r7, r4
        stp  [p5], p3
@dark:  mov  r6, #'1'
        add  r6, r8
        mov  r7, r4
        stp  [p5 + 2 * 4], p3
        ldp  p0, [p7 + LESSON_NAME]
        movp p1, p5
        addp p1, #4 * 4
        call print
        mov  r9, #1
        shl  r9, r8
        ldw  r0, [lessons_done]
        test r0, r9
        jeq  @other
        movp p0, #lesson_done_text
        movp p1, p5
        addp p1, #26 * 4
        mov  r4, #GREEN_TEXT
        call print
@other: ldw  r0, [bonuses_done]
        test r0, r9
        jeq  @plain
        movp p0, #lesson_bonus_text
        movp p1, p5
        addp p1, #32 * 4
        mov  r4, #GOLD_TEXT
        call print
@plain: addp p5, #2 * 64 * 4
        add  r8, #1
        cmp  r8, #LESSONS
        jne  @next
        ldw  r0, [lesson_item]
        call lesson_at
        ldp  p0, [p7 + LESSON_ABOUT]
        movp p1, #TEXT + (22 * 64 + 3) * 4
        mov  r4, #WHITE_TEXT
        call print
        print_at bonus_word, 3, 24, GOLD_TEXT
        ldp  p0, [p7 + LESSON_BONUS]
        movp p1, #TEXT + (26 * 64 + 3) * 4
        mov  r4, #GOLD_TEXT
        call print
        print_at lessons_keys, 3, 28, GREEN_TEXT
        ret
lessons_title:     .byte "SHORT LESSONS", 0
lesson_done_text:  .byte "DONE", 0
lesson_bonus_text: .byte "BONUS", 0
bonus_word:        .byte "BONUS:", 0
lessons_keys:      .byte "A: BEGIN   B: BACK", 0
