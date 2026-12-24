; Slime Squadron: a shoot-em-up. A slime in a jam jar flies against the fleet of the salt.
; Shows off sprites: up to 366 things in the air, turned, enlarged and glowing, over a desert whose
; every line moves at its own speed.
; Run it with: slime run games/2/squadron.slime --input games/pictures/2/squadron.input --frames 2950 --png squadron.png
        .console 2
        .title "Slime Squadron"
        .id    "squadron"
        .sticks
        .reset start

        .include "squadron/objects.asm"
        .include "squadron/sounds.asm"
        .include "squadron/songs.asm"
        .include "squadron/scene.asm"
        .include "squadron/text.asm"
        .include "squadron/effects.asm"
        .include "squadron/ship.asm"
        .include "squadron/foes.asm"
        .include "squadron/mill.asm"
        .include "squadron/waves.asm"
        .include "squadron/art.asm"

; What happens now: an address, which each frame calls.
        .var scene, 4
        .var scene_time, 2            ; frames since it began
        .var paused, 2

LIVES       = 3
BOMBS       = 2
MOST        = 5                       ; of lives or bombs
NEXT_LIFE   = 30_000                  ; points for another life, and again after as many

; ---- Every frame ----

start:  call load_art
        call set_scenery
        call place_signs
        call load_best
        call set_sound
        movp p0, #title_begins
        call go_to
@frame: vsync
        ; The picture is done, so change what it shows. Everything here ends before the next one starts.
        copy_bytes table, SPRITES, SPRITES_USED * SPRITE_SIZE
        call scroll_land
        ; Now there is time to get the next one ready.
        call play_music
        call play_sounds
        ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_SELECT
        jeq  @start
        call switch_music
        ldw  r0, [PORT1_PRESSED]
@start: test r0, #PAD_START
        jeq  @go_on
        ldp  p1, [scene]
        cmpp p1, #play
        jne  @go_on
        ldw  r0, [paused]
        xor  r0, #1
        stw  [paused], r0
        call set_volume
        effect sound_choose
        ldw  r0, [paused]
        call show_pause
@go_on: ldw  r0, [paused]
        test r0, r0
        jne  @frame
        ldw  r0, [scene_time]
        add  r0, #1
        stw  [scene_time], r0
        ldp  p0, [scene]
        call p0
        call move_scenery
        call draw_objects
        call draw_signs
        jmp  @frame

; Change to another scene. In: p0 = its first routine, which runs now and sets `scene`.
go_to:  mov  r2, #0
        stw  [scene_time], r2
        jmp  p0

; ---- The title ----

title_begins:
        call clear_objects
        call clear_text
        mov  r0, #0
        stw  [lives], r0
        stw  [bombs], r0
        mov  r0, #mood_day - moods
        stw  [mood_goal], r0
        movp p0, #title
        stp  [scene], p0
        movp p0, #title_song
        call play_tune
        call launch_ship
        print_at fire_text, 13, 19, GOLD_TEXT
        print_at best_text, 14, 21, WHITE_TEXT
        ldp  p0, [best]
        movp p1, #TEXT + (21 * 64 + 19) * 4
        jmp  print_score

title:  ; The ship flies by itself.
        ldw  r8, [scene_time]
        movp p7, #ship
        mov  r9, r8
        shl  r9, #7
        sin  p0, r9
        mulf p0, #60 * 65536
        ftoi p0, p0
        addp p0, #160 * 65536
        stp  [p7 + OB_X], p0
        cos  p0, r9
        mulf p0, #2.0 * 1024
        ftoi p0, p0
        stw  [p7 + OB_ANGLE], r0
        shl  r9, #1
        sin  p0, r9
        mulf p0, #12 * 65536
        ftoi p0, p0
        addp p0, #204 * 65536
        stp  [p7 + OB_Y], p0
        call draw_flame
        call update_effects
        ; Blink.
        ldw  r8, [scene_time]
        and  r8, #31
        jne  @wait
        ldw  r8, [scene_time]
        movp p0, #start_text
        test r8, #32
        jne  @blink
        movp p0, #no_text
@blink: call say
@wait:  ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_START | PAD_A | PAD_R2
        jeq  @done
        effect sound_choose
        movp p0, #play_begins
        jmp  go_to
@done:  ret

start_text: .byte "PRESS START", 0
no_text:    .byte "           ", 0
fire_text:  .byte "A FIRE  B BOMB", 0
best_text:  .byte "BEST", 0

; ---- Playing ----

play_begins:
        call clear_objects
        call clear_text
        movp p0, #0
        stp  [score], p0
        movp p0, #NEXT_LIFE
        stp  [next_life], p0
        mov  r0, #LIVES
        stw  [lives], r0
        mov  r0, #BOMBS
        stw  [bombs], r0
        mov  r0, #1
        stw  [power], r0
        mov  r0, #0
        stw  [round], r0
        stw  [kills], r0
        stw  [paused], r0
        call begin_round
        call launch_ship
        movp p0, #play
        stp  [scene], p0
        movp p0, #ready_text
        jmp  say
ready_text: .byte "GUARD YOUR CORE!", 0

play:   ldw  r0, [scene_time]
        cmp  r0, #100
        jne  @busy
        call hush
@busy:  call run_waves
        call fly_ship
        call update_foes
        call move_objects
        call hit_foes
        call hit_ship
        call update_effects
        jmp  draw_score

; ---- The end of a game ----

lose_begins:
        movp p0, #lose
        stp  [scene], p0
        movp p0, #lost_text
        call say
        movp p0, #lost_song
        call play_tune
        ; Keep a new best score.
        ldp  p0, [score]
        ldp  p1, [best]
        cmpp p0, p1
        jleu @done
        stp  [best], p0
        call save_best
        print_at new_text, 13, 18, GOLD_TEXT
@done:  ret
lost_text:  .byte "GAME OVER", 0
new_text:   .byte "NEW BEST SCORE", 0

lose:   call update_foes
        call move_objects
        call update_effects
        call draw_score
        ldw  r0, [scene_time]
        cmp  r0, #300
        jeq  @leave
        cmp  r0, #60
        jltu @done
        ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_START | PAD_A | PAD_R2
        jeq  @done
@leave: movp p0, #title_begins
        jmp  go_to
@done:  ret
