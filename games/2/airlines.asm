; Slime Airlines: a flight simulator, with five planes and the whole Earth.
; Read airlines/DESIGN.md first.
; Run it with: slime run games/2/airlines.slime --input games/pictures/2/airlines.input --frames 1800 --png airlines.png
        .console 2
        .title "Slime Airlines"
        .id    "airlines"
        .sticks
        .reset  start
        .vblank next_frame

        .include "airlines/maths.asm"
        .include "airlines/packs.asm"
        .include "shared/letters.asm"
        .include "airlines/sounds.asm"
        .include "airlines/view.asm"
        .include "airlines/sky.asm"
        .include "airlines/kinds.asm"
        .include "airlines/ground.asm"
        .include "airlines/land.asm"
        .include "airlines/things.asm"
        .include "airlines/panel.asm"
        .include "airlines/input.asm"
        .include "airlines/flight.asm"
        .include "airlines/landing.asm"
        .include "airlines/speech.asm"
        .include "airlines/radio.asm"
        .include "airlines/traffic.asm"
        .include "airlines/tower.asm"
        .include "airlines/guide.asm"
        .include "airlines/approach.asm"
        .include "airlines/map.asm"
        .include "airlines/menu.asm"
        .include "airlines/lessons.asm"
        .include "airlines/logbook.asm"
        .include "airlines/planes.asm"

FRAMES_EACH = 2                       ; for each picture, so there are 30 in a second

; What happens now: an address, which each picture calls.
        .var stage, 4
        .var stage_time, 2            ; pictures since it began
        .var paused, 2
        .var longest_work, 2          ; the most lines that the CPU needed for a picture, for tests
        .var late, 2                  ; how many pictures took longer than they should

; ---- Every picture ----

; While the 3D unit draws one picture, the CPU flies on and makes the list for the next. Both have two
; frames for it. The interrupt below puts a finished picture on the screen, with the signs that belong to
; it, and keeps the music going.
start:  mov  r0, #1
        stw  [helped], r0
        call load_packs
        call load_art
        call make_slots
        call set_layers
        call set_sound
        call load_save
        call load_panel
        movp p0, #title_begins
        call go_to
        mov  r0, #INT_VBLANK
        stw  [INT_ENABLE], r0
        ei
        call draw_next
@picture:
        vsync
        ldw  r0, [FRAME]
        ldw  r1, [picture_time]
        sub  r0, r1
        cmp  r0, #FRAMES_EACH
        jltu @picture
        ldw  r1, [SCENE_BUSY]
        test r1, r1
        jne  @picture
        ldw  r1, [show_waits]         ; what goes with the last one is not on the screen yet
        test r1, r1
        jne  @picture
        cmp  r0, #FRAMES_EACH
        jeq  @on_time
        ldw  r1, [late]
        add  r1, #1
        stw  [late], r1
@on_time:
        ; The flight keeps its speed even if a picture took longer.
        cmp  r0, #6
        jleu @steps
        mov  r0, #6
@steps: stw  [steps], r0
        mov  r0, #0
        stw  [flown], r0
        stw  [chunks_new], r0
        call start_picture
        call read_pad
        ldw  r0, [stage_time]
        add  r0, #1
        stw  [stage_time], r0
        ldp  p0, [stage]
        call p0
        call draw_next
        ; How long did all that take?
        ldw  r0, [FRAME]
        ldw  r1, [picture_time]
        sub  r0, r1
        mov  r1, #SCREEN_LINES
        mul  p0, r0, r1
        ldw  r1, [LINE]
        add  r0, r1
        sub  r0, #SCREEN_HEIGHT       ; it began with a vertical blank
        ldw  r1, [longest_work]
        cmp  r0, r1
        jleu @picture
        stw  [longest_work], r0
        jmp  @picture
SCREEN_LINES = 320                    ; with those in the vertical blank

; Changes everything.
draw_next:
        ldw  r0, [map_open]
        test r0, r0
        jne  paint_map
        call make_picture
        ldw  r0, [numbers_shown]
        test r0, r0
        jne  show_numbers
        ret
        .var numbers_shown, 2

; At the start of each vertical blank.
next_frame:
        pushp p0
        pushp p1
        pushp p2
        pushp p3
        call show_picture
        ldw  r0, [PORT1_PRESSED]
        ldw  r1, [presses]
        or   r0, r1
        stw  [presses], r0
        call play_music
        call play_sounds
        popp p3
        popp p2
        popp p1
        popp p0
        reti

; Change to another stage. In: p0 = its first routine, which runs now and sets `stage`.
go_to:  mov  r2, #0
        stw  [stage_time], r2
        jmp  p0

; Fly on for as long as the last picture took. The clock can be faster than that.
fly_on: ldw  r0, [steps]
        ldw  r1, [time_rate]
        mul  p1, r0, r1
        stw  [flown], r2
        mov  r1, #CLOCK_STEP
        mul  p0, r2, r1
        ldp  p1, [clock]
        addp p0, p1
        stp  [clock], p0
        ldw  r1, [time_rate]
        ext  p0, r1
        itof p0, p0
        mulf p0, #STEP
        stp  [place_step], p0
        ; Once a parked plane stands still, not even the wind moves it.
        ldw  r0, [stands]
        test r0, r0
        jeq  @flies
        ldw  r0, [wheels_down]
        cmp  r0, #3
        jltu @flies
        ldp  p0, [speed_x]
        absf p0
        ldp  p1, [speed_z]
        absf p1
        addf p0, p1
        cmpf p0, #0.3
        jlts @done
@flies: ldw  r0, [steps]
@step:  push r0
        call fly_step
        call watch_wheels
        pop  r0
        ldp  p1, [broken]
        cmpp p1, #0
        jne  @done
        sub  r0, #1
        jne  @step
@done:  ret
        .var flown, 2                 ; how much time that was, in 1/60 of a second
        .var time_rate, 2             ; how many times faster the clock is: 1, 2, 4, 8 or 16

; ---- Faster time ----

FASTEST   = 16
GOAL_CLOSE = 8000.0                   ; meters
        .var goal_before, 4           ; how far the goal was in the last picture, or 0 without one
FAST_ROOM = 300.0                     ; meters over the ground. Lower than this, time is as always
TURN_RATE = 4
FAST_TEXT = TEXT + (16 * 64 + 34) * 4
        .var fast_wanted, 4           ; how fast it climbed when it began, in meters a second,
        .var fast_climb, 4            ; and how fast it climbs meanwhile
        .var fast_miss, 4             ; how much that was more than what it really did, in the last picture

; Y makes time faster, and then as always again. So does everything that needs a pilot. Changes everything.
choose_rate:
        ldw  r8, [time_rate]
        ldw  r0, [pressed]
        test r0, #PAD_Y
        jeq  @check
        shl  r8, #1
        cmp  r8, #FASTEST
        jleu @faster
        mov  r8, #1
@faster:
        push r8
        effect sound_click
        pop  r8
        ; It stays as high as it is now, or goes on to climb or sink as it does.
        cmp  r8, #2
        jne  @high
        ldp  p0, [speed_y]
        limit p0, -5.0, 4.0
        movp p1, p0
        absf p1
        cmpf p1, #1.5
        jges @climbs
        movf p0, #0
@climbs:
        stp  [fast_wanted], p0
        stp  [fast_climb], p0
        ldp  p1, [speed_y]
        subf p0, p1
        stp  [fast_miss], p0
@high:
        ldp  p0, [above_ground]
        cmpf p0, #FAST_ROOM
        jges @check
        mov  r0, #100
        stw  [too_low], r0
@check: ; It also ends when the goal comes close, or one would fly past it.
        ldp  p1, [goal_before]
        ldp  p0, [goal]
        cmpp p0, #0
        movf p0, #0
        jeq  @goal
        ldp  p0, [goal_away]
@goal:  stp  [goal_before], p0
        cmp  r8, #1
        jeq  @set
        ldw  r4, [speech_on]          ; nobody talks 16 times as fast
        cmp  r4, #SPEECH_TALKS
        jne  @silent
        ldw  r4, [overheard]
        test r4, r4
        jeq  @slow
@silent:
        cmpf p0, #GOAL_CLOSE
        jges @away
        cmpf p1, #GOAL_CLOSE
        jges @slow
@away:
        ldp  p0, [above_ground]
        cmpf p0, #FAST_ROOM
        jlts @slow
        ldp  p0, [stick_x]
        absf p0
        ldp  p1, [stick_y]
        absf p1
        addf p0, p1
        ldp  p1, [want_yaw]
        absf p1
        addf p0, p1
        cmpf p0, #0.25
        jgts @slow
        ldp  p0, [stalling]
        cmpf p0, #0
        jgts @slow
        ldw  r0, [pilot_on]
        test r0, r0
        jne  @pilot
        ; With help it also holds its height, or how fast it climbs. A real pilot would trim it.
        ldw  r0, [helped]
        test r0, r0
        jeq  @alone
        movf p0, #0
        stp  [hold_roll], p0
        push r8
        call climb_by_pitch
        pop  r8
        jmp  @set
@alone: ldp  p0, [body_right + 4]
        absf p0
        cmpf p0, #0.35                ; nobody levels the wings, and they lean 20 degrees
        jles @set
@slow:  mov  r8, #1
        jmp  @set
@pilot: ; A turn takes as long as always, and at 16 times the speed it would go around half a county.
        mov  r9, #TURN_RATE
        ldp  p0, [plane]
        ldw  r2, [p0 + P_FLAGS]
        test r2, #FLAG_JET
        jeq  @rate
        shr  r9, #1                   ; it is twice as fast, and turns half as well
@rate:  cmp  r8, r9
        jleu @set
        ldp  p0, [guide_bank]
        absf p0
        cmpf p0, #0.2
        jgts @turns
        ldw  r0, [ifr]
        cmp  r0, #IFR_VECTORS
        jeq  @turns
        cmp  r0, #IFR_APPROACH
        jne  @set
@turns: mov  r8, r9
        ldw  r0, [pressed]
        test r0, #PAD_Y
        jne  @slow
@set:   ldw  r0, [time_rate]
        stw  [time_rate], r8
        cmp  r0, r8
        jne  show_rate
        ret

; Move the nose so that the plane climbs with `fast_wanted` meters a second. Once for each picture.
; Changes p0, p1, p3 and p4.
climb_by_pitch:
        ; Without enough power for that it gets slow, and then it climbs less, or sinks.
        ldp  p0, [plane]
        ldp  p4, [p0 + P_APPROACH]
        mulf p4, #1 / 34.0            ; how much faster this plane is than the Sessile
        call least_speed
        ldp  p0, [knots]
        mulf p0, #1 / 1.94384
        subf p0, p1
        addf p0, #0.5
        ldp  p1, [fast_wanted]
        cmpf p0, p1
        jles @able
        movp p0, p1
@able:  divf p0, p4
        limit p0, -6.0, 4.0
        mulf p0, p4
        ; Jets have power for more.
        cmpf p0, #0
        jles @sinks
        ldw  r2, [p3 + P_FLAGS]
        test r2, #FLAG_JET
        jeq  @sinks
        mulf p0, #2
@sinks:
        ease fast_climb, 0.1
        ldp  p1, [speed_y]
        subf p0, p1                   ; how much faster it should climb,
        ldp  p1, [fast_miss]
        stp  [fast_miss], p0
        negf p1
        addf p1, p0                   ; and how much that has changed
        ; A heavy plane follows its nose late, so that takes more patience.
        ldp  p3, [p3 + P_PATTERN]
        mulf p3, p3
        mulf p0, #0.0005
        divf p0, p3
        mulf p1, #0.012
        addf p0, p1
        ; And the faster it is, the more a little does.
        ldp  p1, [air_speed]
        cmpf p1, #38
        jles @slowly
        mulf p0, #38
        divf p0, p1
@slowly:
        limit p0, -0.004, 0.004
        ldp  p1, [hold_pitch]
        addf p0, p1
        limit p0, -0.15, 0.2
        stp  [hold_pitch], p0
        ret

; Show it over the panel.
show_rate:
        fill_bytes 0, FAST_TEXT, 5 * 4
        ldw  r0, [time_rate]
        cmp  r0, #1
        jeq  @done
        ext  p0, r0
        movp p1, #FAST_TEXT
        mov  r8, #3
        call print_value
        mov  r6, #'X'
        mov  r7, #GOLD_TEXT
        stp  [FAST_TEXT + 3 * 4], p3
@done:  ret

; ---- Flying ----

play_begins:
        call clear_text
        ; A flight from somewhere else does not go to the same place.
        ldw  r0, [port_chosen]
        ldw  r1, [goal_from]
        cmp  r0, r1
        jeq  @same
        movp p0, #0
        stp  [goal], p0
@same:
        mov  r0, #0
        stw  [readout], r0
        stw  [logo_shown], r0
        stw  [paused], r0
        stw  [view], r0
        mov  r0, #1
        stw  [time_rate], r0
        call begin_landing
        call take_place
        call begin_day
        call begin_radio
        call begin_traffic
        call begin_guide
        call begin_logbook
        call place_lesson
        movp p0, #0
        call play_tune
        mov  r0, #1
        stw  [numbers_shown], r0
        mov  r0, #STRIP_TOP
        stw  [strip_from], r0
        movp p0, #play
        stp  [stage], p0
        ret

play:   ldw  r0, [pressed]
        test r0, #PAD_START
        jeq  @on
        ldw  r1, [paused]
        xor  r1, #1
        stw  [paused], r1
        mov  r0, r1
        push r0
        call set_volume
        call hush_radio
        pop  r0
        call show_pause
        mov  r0, #0
        stw  [radio_open], r0
@on:    ldw  r0, [paused]
        test r0, r0
        jne  @waiting
        ldw  r0, [pressed]
        test r0, #PAD_SELECT
        jeq  @fly
        ldw  r1, [view]
        xor  r1, #1
        stw  [view], r1
        ldw  r1, [plane_angles + 2]
        stw  [chase_heading + 2], r1
@fly:   call use_radio
        call fly_by_hand
        call guide_plane
        call choose_rate
        call fly_on
        call count_time
        call hear_plane
        ldp  p0, [broken]
        cmpp p0, #0
        jne  @crash
        call run_radio
        call judge_landing
        call watch_lesson
        test r0, r0
        jne  @learned
        ldw  r0, [stage_time]
        and  r0, #7
        cmp  r0, #4                   ; not in the same picture as the controllers
        jne  @said
        call show_status
@said:
        ldw  r0, [speech_on]          ; the tips wait while somebody talks
        test r0, r0
        jeq  give_tips
        ret
@crash: movp p0, #crash_begins
        jmp  go_to
@learned:
        movp p0, #praise_begins
        jmp  go_to
@waiting:
        ldw  r0, [pressed]
        test r0, #PAD_A
        jne  @again
        test r0, #PAD_X
        jne  @map
        test r0, #PAD_B
        jeq  @done
        movp p0, #title_begins
        jmp  @leave
@again: movp p0, #play_begins
@leave: pushp p0
        mov  r0, #0
        call set_volume
        popp p0
        jmp  go_to
@done:  ret
@map:   effect sound_click
        mov  r0, #1
        jmp  open_map

; In: r0 = whether the game is paused.
show_pause:
        test r0, r0
        jeq  @hide
        call clear_message
        print_at pause_text, 17, 6, GOLD_TEXT
        print_at pause_start, 9, 8, WHITE_TEXT
        print_at pause_map, 9, 10, WHITE_TEXT
        print_at pause_again, 9, 12, WHITE_TEXT
        print_at pause_menu, 9, 14, WHITE_TEXT
        print_at pause_levers, 9, 16, GREEN_TEXT
        ; What time is it here?
        movp p1, #TEXT + (6 * 64 + 26) * 4
        jmp  show_clock
@hide:  call clear_message
        jmp  show_rate
pause_text:  .byte "PAUSE", 0
pause_start: .byte "START: FLY ON", 0
pause_map:   .byte "X: MAP, TO FIND AN AIRPORT", 0
pause_levers: .byte "B + STICK: FLAPS, TRIM", 0
pause_again: .byte "A: FROM THE START AGAIN", 0
pause_menu:  .byte "B: BACK TO THE MENU", 0

; The middle of the screen has messages of several rows.
clear_message:
        fill_bytes 0, TEXT + 4 * 64 * 4, 15 * 64 * 4
        ret

; ---- After a crash ----

crash_begins:
        mov  r0, #1
        stw  [time_rate], r0
        call show_rate
        call hush_plane
        call clear_speech
        call hush_radio
        effect sound_crash
        movp p0, #0
        call show_tip
        call clear_message
        mov  r0, #VIEW_CHASE
        stw  [view], r0
        ldw  r0, [plane_angles + 2]
        stw  [chase_heading + 2], r0
        print_at crash_text, 11, 6, RED_TEXT
        ldp  p0, [broken]
        movp p1, #TEXT + (8 * 64 + 6) * 4
        mov  r4, #WHITE_TEXT
        call print
        print_at crash_again, 6, 10, GOLD_TEXT
        print_at crash_menu, 6, 12, GOLD_TEXT
        movp p0, #crash
        stp  [stage], p0
        ret
crash_text:  .byte "THE FLIGHT IS OVER", 0
crash_again: .byte "A: TRY THAT AGAIN", 0
crash_menu:  .byte "START: BACK TO THE MENU", 0

crash:  ldw  r0, [stage_time]
        cmp  r0, #20
        jltu @done
        ldw  r0, [pressed]
        test r0, #PAD_A
        jeq  @menu
        movp p0, #play_begins
        jmp  go_to
@menu:  test r0, #PAD_START
        jeq  @done
        movp p0, #title_begins
        jmp  go_to
@done:  ret
