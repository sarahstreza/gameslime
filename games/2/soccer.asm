; Slime FC: soccer between 96 clubs of four countries.
; Read soccer/DESIGN.md first.
; Run it with: slime run games/2/soccer.slime --input games/pictures/2/soccer.input --frames 2200 --png soccer.png
        .console 2
        .title "Slime FC"
        .id    "slimefc"
        .sticks
        .reset start

        .include "shared/scene.asm"
        .include "soccer/art.asm"
        .include "soccer/clubs.asm"
        .include "soccer/math.asm"
        .include "soccer/sounds.asm"
        .include "soccer/view.asm"
        .include "soccer/people.asm"
        .include "soccer/squads.asm"
        .include "soccer/ball.asm"
        .include "soccer/kicks.asm"
        .include "soccer/moves.asm"
        .include "soccer/keeper.asm"
        .include "soccer/minds.asm"
        .include "soccer/control.asm"
        .include "soccer/match.asm"
        .include "soccer/rules.asm"
        .include "soccer/cameras.asm"
        .include "soccer/replay.asm"
        .include "soccer/pages.asm"
        .include "soccer/hud.asm"
        .include "soccer/menus.asm"
        .include "soccer/season.asm"
        .include "soccer/manager.asm"

        .var stage, 4                 ; what happens now: an address, which each frame calls
        .var last_frame, 2            ; when the loop below ran last
        .var frames_lost, 2           ; how many frames went by without it, which only a test looks at

; At the start of a frame the 3D unit gets the list that the last frame made. While it draws, the CPU makes
; the next one. So both have nearly the whole frame.
start:  call load_art
        call make_fonts
        call load_marks
        call make_radar
        call set_layers
        call load_settings
        call set_sound
        movp p0, #title_begins
        call go_to
        call make_picture
@frame: vsync
        call show_picture
        call show_sprites
        call show_wipe
        ldp  p0, [stage]
        cmpp p0, #playing
        jne  @menu
        call draw_hud
@menu:  ; Drawing a page takes a moment longer than a frame. The music goes on by the clock.
        ldw  r0, [FRAME]
        ldw  r8, [last_frame]
        stw  [last_frame], r0
        sub  r0, r8
        mov  r8, r0
        cmp  r8, #4
        jleu @music
        mov  r8, #1                   ; the start, or a state from long ago
@music: ldw  r0, [frames_lost]
        add  r0, r8
        sub  r0, #1
        stw  [frames_lost], r0
@step:  call play_music
        sub  r8, #1
        jne  @step
        call play_sounds
        call read_keys
        ldp  p0, [stage]
        call p0
        call move_camera
        call aim_camera
        ldp  p0, [stage]
        cmpp p0, #playing
        jne  @picture
        call place_marks
@picture:
        call make_picture
        jmp  @frame

; Go to another stage. In: p0 = its first routine, which sets `stage`.
go_to:  jmp  p0
