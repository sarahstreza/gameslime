; Slime Wing: a space shooter in 3D. The slime in the jam jar takes the fight to the fleet of the salt.
; Read wing/DESIGN.md first. Each mission is a file of its own in wing/levels.
; Run it with: slime run games/2/wing.slime --input games/pictures/2/wing.input --frames 3440 --png wing.png
        .console 2
        .title "Slime Wing"
        .id    "wing"
        .sticks
        .reset start

        .include "shared/scene.asm"
        .include "wing/view.asm"
        .include "wing/text.asm"
        .include "wing/sounds.asm"
        .include "wing/voices.asm"
        .include "wing/signs.asm"
        .include "wing/radar.asm"
        .include "wing/things.asm"
        .include "wing/terrain.asm"
        .include "wing/effects.asm"
        .include "wing/ship.asm"
        .include "wing/wingmates.asm"
        .include "wing/foes.asm"
        .include "wing/free.asm"
        .include "wing/barrel.asm"
        .include "wing/convoy.asm"
        .include "wing/cellar.asm"
        .include "wing/space.asm"
        .include "wing/frigate.asm"
        .include "wing/mill.asm"
        .include "wing/script.asm"
        .include "wing/levels.asm"
        .include "wing/art.asm"

; What happens now: an address, which each frame calls.
        .var stage, 4
        .var stage_time, 2            ; frames since it began
        .var paused, 2
        .var mission, 2               ; its place in the list of missions

; ---- Every frame ----

; At the start of a frame the 3D unit gets the list that the last frame made. While it draws, the CPU
; makes the next one. So both have nearly the whole frame.
start:  call load_art
        call set_layers
        call load_save
        call set_sound
        movp p0, #title_begins
        call go_to
        call make_picture
@frame: vsync
        call show_picture
        call show_cockpit
        call play_music
        call play_sounds
        ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_SELECT
        jeq  @start
        call switch_music
        ldw  r0, [PORT1_PRESSED]
@start: test r0, #PAD_START
        jeq  @go_on
        ldp  p1, [stage]
        cmpp p1, #play
        jne  @go_on
        ldw  r0, [paused]
        xor  r0, #1
        stw  [paused], r0
        call set_volume
        call hush_voice
        effect sound_choose
        ldw  r0, [paused]
        call show_pause
@go_on: ldw  r0, [paused]
        test r0, r0
        jne  @frame
        ldw  r0, [stage_time]
        add  r0, #1
        stw  [stage_time], r0
        ldp  p0, [stage]
        call p0
        call make_picture
        jmp  @frame

; Change to another stage. In: p0 = its first routine, which runs now and sets `stage`.
go_to:  mov  r2, #0
        stw  [stage_time], r2
        jmp  p0

; ---- The title ----

title_begins:
        mov  r0, #0
        stw  [mission], r0
        stw  [cockpit], r0
        call load_mission
        call clear_things
        call clear_text
        call hide_signs
        call launch
        movp p0, #title
        stp  [stage], p0
        movp p0, #title_song
        call play_tune
        show_sign SIGN_LOGO, MODE_DIRECT | SPRITE_LAYER3
        print_at how_text, 9, 24, GOLD_TEXT
        print_at best_text, 14, 27, WHITE_TEXT
        ldp  p0, [best]
        movp p1, #TEXT + (27 * 64 + 19) * 4
        call print_score
        jmp  show_climb

; The ship flies by itself, up and down and from side to side. Out: r8 and r9, for `steer`.
fly_by_itself:
        ldw  r8, [stage_time]
        shl  r8, #6
        sin  p0, r8
        mulf p0, #200
        ftoi p0, p0
        mov  r8, r0
        ldw  r9, [stage_time]
        mov  r1, #90
        mul  p5, r9, r1
        cos  p0, r10
        mulf p0, #110
        ftoi p0, p0
        mov  r9, r0
        ret

title:  call fly_by_itself
        call steer
        call follow_ship
        call update_things
        ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_Y
        jeq  @blink
        ldw  r1, [dives]
        xor  r1, #1
        stw  [dives], r1
        effect sound_choose
        call save_all
        call show_climb
@blink: ldw  r8, [stage_time]
        and  r8, #31
        jne  @wait
        ldw  r8, [stage_time]
        movp p0, #start_text
        test r8, #32
        jne  @say
        movp p0, #no_text
@say:   movp p1, #TEXT + (20 * 64 + 14) * 4
        mov  r4, #WHITE_TEXT
        call print
@wait:  ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_START | PAD_A
        jeq  @done
        effect sound_choose
        movp p0, #0
        stp  [score], p0
        movp p0, #brief_begins
        jmp  go_to
@done:  ret

; Say what up on the stick does.
show_climb:
        movp p0, #climb_text
        ldw  r2, [dives]
        test r2, r2
        jeq  @show
        movp p0, #dive_text
@show:  movp p1, #TEXT + (22 * 64 + 9) * 4
        mov  r4, #GOLD_TEXT
        jmp  print

start_text: .byte "PRESS START", 0
no_text:    .byte "           ", 0
climb_text: .byte "Y: STICK UP CLIMBS", 0
dive_text:  .byte "Y: STICK UP DIVES ", 0
how_text:   .byte "A FIRE    B MISSILE", 0
best_text:  .byte "BEST", 0

; ---- Before a mission ----

brief_begins:
        call load_mission
        call clear_things
        call clear_text
        call hide_signs
        call launch
        movp p0, #brief
        stp  [stage], p0
        movp p0, #brief_song
        call play_tune
        print_at mission_text, 5, 4, GOLD_TEXT
        ldw  r0, [mission]
        add  r0, #'1'
        mov  r6, r0
        mov  r7, #GOLD_TEXT
        stp  [TEXT + (4 * 64 + 13) * 4], p3
        ldp  p5, [level]
        ldp  p0, [p5 + LEVEL_NAME]
        movp p1, #TEXT + (6 * 64 + 5) * 4
        mov  r4, #WHITE_TEXT
        call print
        ldp  p0, [p5 + LEVEL_BRIEF]
        mov  r2, #WHO_MAMA
        jmp  radio

brief:  mov  r8, #0
        mov  r9, #0
        call steer
        call follow_ship
        call update_radio
        call update_things
        ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_START | PAD_A
        jeq  @done
        ; The first press shows the whole text, and the second one begins.
        call finish_radio
        jne  @done
        effect sound_choose
        movp p0, #play_begins
        jmp  go_to
@done:  ret
mission_text: .byte "MISSION", 0

; ---- Playing ----

play_begins:
        call load_mission
; The same part of a mission again.
part_begins:
        call clear_things
        call clear_text
        call hush_radio
        call launch
        call arm_ship
        call show_instruments
        call call_wingmates
        call begin_script
        ldp  p5, [level]
        ldp  p0, [p5 + LEVEL_SONG]
        call play_tune
        mov  r0, #0
        stw  [paused], r0
        ldp  p0, [score]
        stp  [first_score], p0
        movp p0, #play
        stp  [stage], p0
        ret

play:   call run_script
        call fly_ship
        call follow_ship
        call find_target
        call fire_guns
        call fly_wingmates
        call update_things
        call hit_things
        call hit_ship
        call update_radio
        call update_instruments
        ; Has it ended?
        ldw  r0, [hull]
        cmp  r0, #0
        jgts @alive
        movp p0, #lose_begins
        jmp  go_to
@alive: ldw  r0, [won]
        test r0, r0
        jeq  @done
        movp p0, #win_begins
        jmp  go_to
@done:  ret

; ---- After a mission ----

lose_begins:
        movp p0, #lose
        stp  [stage], p0
        movp p7, #ship
        movf p0, #4
        call explode
        effect sound_glass
        call hide_sights
        movp p0, #lost_song
        call play_tune
        print_at lost_text, 11, 12, RED_TEXT
        print_at again_text, 12, 15, WHITE_TEXT
        ret
lost_text:  .byte "YOUR JAR IS BROKEN", 0
again_text: .byte "A TO TRY AGAIN", 0

lose:   call update_things
        call update_radio
        call update_instruments
        ldw  r0, [stage_time]
        cmp  r0, #40
        jltu @done
        ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_START
        jne  @leave
        test r0, #PAD_A
        jeq  @done
        ; The same part of the mission again, with the score that it began with.
        ldp  p0, [first_score]
        stp  [score], p0
        ldp  p5, [level]
        call load_part
        movp p0, #part_begins
        jmp  go_to
@leave: movp p0, #title_begins
        jmp  go_to
@done:  ret
        .var first_score, 4

win_begins:
        movp p0, #win
        stp  [stage], p0
        call hide_sights
        movp p0, #won_song
        call play_tune
        print_at won_text, 11, 10, GOLD_TEXT
        print_at score_text, 11, 13, WHITE_TEXT
        ldp  p0, [score]
        movp p1, #TEXT + (13 * 64 + 21) * 4
        call print_score
        ldp  p0, [score]
        ldp  p1, [best]
        cmpp p0, p1
        jleu @done
        stp  [best], p0
        call save_all
        print_at new_text, 13, 15, GOLD_TEXT
@done:  ret
won_text:   .byte "MISSION COMPLETE", 0
score_text: .byte "SCORE", 0
new_text:   .byte "NEW BEST SCORE", 0

win:    ; Fly off.
        mov  r8, #0
        mov  r9, #60
        call steer
        call fly_wingmates
        call update_things
        call update_radio
        call update_instruments
        ldw  r0, [stage_time]
        cmp  r0, #90
        jltu @done
        ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_START | PAD_A
        jeq  @done
        ldw  r0, [mission]
        add  r0, #1
        stw  [mission], r0
        shl  r0, #2
        ext  p1, r0
        addp p1, #missions
        ldp  p1, [p1]
        cmpp p1, #0
        jeq  @last
        movp p0, #brief_begins
        jmp  go_to
@last:  movp p0, #ending_begins
        jmp  go_to
@done:  ret

; ---- After the last mission ----

ending_begins:
        ldp  p5, [ending]
        call load_part
        call clear_things
        call clear_text
        call hide_signs
        call hush_radio
        call launch
        call call_wingmates
        call begin_script
        ldp  p5, [level]
        ldp  p0, [p5 + LEVEL_SONG]
        call play_tune
        movp p0, #home
        stp  [stage], p0
        ret

; The ship flies by itself while the crew talks. Then it says that this is the end.
home:   call run_script
        call fly_by_itself
        sar  r8, #1                   ; but calmly
        sar  r9, #1
        call steer
        call follow_ship
        call fly_wingmates
        call update_things
        call update_radio
        ldw  r0, [won]
        test r0, r0
        jeq  @leave
        call hush_radio
        print_at the_end_text, 17, 3, GOLD_TEXT
        print_at thanks_text, 10, 5, WHITE_TEXT
        print_at score_text, 13, 7, WHITE_TEXT
        ldp  p0, [score]
        movp p1, #TEXT + (7 * 64 + 20) * 4
        call print_score
@leave: ldw  r0, [stage_time]
        cmp  r0, #60
        jltu @done
        ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_START
        jeq  @done
        movp p0, #title_begins
        jmp  go_to
@done:  ret
the_end_text: .byte "THE END", 0
thanks_text: .byte "THANK YOU FOR FLYING!", 0
