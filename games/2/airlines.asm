; Slime Airlines: a flight simulator. So far it has a Sessile 172 and the whole Earth.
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
        .include "airlines/map.asm"
        .include "airlines/menu.asm"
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

; Fly on for as long as the last picture took.
fly_on: ldw  r0, [steps]
        stw  [flown], r0
        mov  r1, #CLOCK_STEP
        mul  p0, r0, r1
        ldp  p1, [clock]
        addp p0, p1
        stp  [clock], p0
        ldw  r0, [steps]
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

; ---- Flying ----

play_begins:
        call clear_text
        mov  r0, #0
        stw  [readout], r0
        stw  [logo_shown], r0
        stw  [paused], r0
        stw  [view], r0
        call begin_landing
        call take_place
        call begin_day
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
        call set_volume
        call show_pause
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
@fly:   call fly_by_hand
        call fly_on
        call hear_plane
        ldp  p0, [broken]
        cmpp p0, #0
        jne  @crash
        call judge_landing
        jmp  give_tips
@crash: movp p0, #crash_begins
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
@hide:  jmp  clear_message
pause_text:  .byte "PAUSE", 0
pause_start: .byte "START: FLY ON", 0
pause_map:   .byte "X: MAP", 0
pause_levers: .byte "B + STICK: FLAPS, TRIM", 0
pause_again: .byte "A: FROM THE START AGAIN", 0
pause_menu:  .byte "B: BACK TO THE MENU", 0

; The middle of the screen has messages of several rows.
clear_message:
        fill_bytes 0, TEXT + 4 * 64 * 4, 15 * 64 * 4
        ret

; ---- After a crash ----

crash_begins:
        call hush_plane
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
