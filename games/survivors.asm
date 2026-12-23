; Slime Survivors. A small slime tries to escape a meadow full of adventurers, who all want to level
; up on it. Its weapons fire by themselves; the player only moves, and chooses upgrades.
;
; This file has the memory, the main loop and the status line. The rest is in survivors/:
;
;   math.asm     directions
;   slime.asm    the player
;   foes.asm     the crowd: moving, being hit, and the Hero
;   waves.asm    who comes, and when
;   weapons.asm  the slime's weapons, and everything that flies
;   pickups.asm  gems and what else lies on the ground
;   sound.asm    the list of sound effects, and which song plays
;   upgrades.asm bank 1: the cards
;   screens.asm  bank 1: the title, the pause screen and the end
;   music.asm    bank 2
;   art.asm      pictures and colors
;
; Read survivors/DESIGN.md for why things are as they are.
;
; The meadow is 256 pixels wide and high, and wraps. So one byte holds a place, subtracting two places
; gives the short way between them as a signed byte, and a place minus the camera is a sprite's position.
; Things that move keep a second, lower byte for 1/256ths of a pixel.
        .title "Slime Survivors"
        .id    "survivor"
        .reset start

FOES         = 150
SHOTS        = 40
PICKUPS      = 56

; ---- Video memory

MARK_TILES   = 1                      ; colon and plus
PIP_TILES    = MARK_TILES + 2         ; a level the slime has, the next one, and one to come
PANEL_TILES  = 96
XP_BAR       = PANEL_TILES            ; 0 to 8 pixels full
BOSS_BAR     = PANEL_TILES + 9        ; 0 to 4 quarters full
PANEL_BACK   = PANEL_TILES + 14
CARD_BACK    = PANEL_TILES + 15
CHOSEN_BACK  = PANEL_TILES + 16
SHADE        = PANEL_TILES + 17
GROUND_TILES = 128
GROUND_MAP   = $4000
PANEL_MAP    = $4800
TEXT_MAP     = $5000
FOE_IMAGES     = $5800                ; two 8x8 images for each kind, 128 bytes, so a pair is in one page
CAPTAIN_IMAGES = $5C00                ; two 16x16
HERO_IMAGES    = $5E00                ; two 32x32
SLIME_IMAGES   = $6600
BIG_SLIME      = $6A00
CHEST_IMAGE    = $6E00
SHOT_IMAGES    = $6F00
PUFF_IMAGES    = SHOT_IMAGES + 6 * 64
PICKUP_IMAGES  = PUFF_IMAGES + 3 * 64
HEALTH_IMAGES  = PICKUP_IMAGES + 5 * 64
PUDDLE_IMAGES  = $7800
GEYSER_IMAGES  = PUDDLE_IMAGES + 5 * 1024
ICON_IMAGES    = GEYSER_IMAGES + 3 * 1024
LOGO_IMAGES    = ICON_IMAGES + 11 * 256
STATUS_MAP     = $B000

LOOK         = 16                     ; colors in a bank, as a sprite's offset
RED_LOOK     = 14 * LOOK
WHITE_LOOK   = 15 * LOOK
GROUND_COLOR = 13 * COLOR_BANK
YELLOW       = COLOR_BANK             ; added to a letter's tile entry
BLUE         = 2 * COLOR_BANK
PINK         = 3 * COLOR_BANK

; ---- Sprites, back to front

PUDDLE_SPRITE = 0                     ; four quarters
PICKUP_SPRITE = 4
FOE_SPRITE    = PICKUP_SPRITE + PICKUPS
SHOT_SPRITE   = FOE_SPRITE + FOES
SLIME_SPRITE  = SHOT_SPRITE + SHOTS
HEALTH_SPRITE = SLIME_SPRITE + 1      ; two halves
ICON_SPRITE   = HEALTH_SPRITE + 2     ; three; the title uses more from PICKUP_SPRITE

; ---- Memory

        .var state, 1
        .var pad_held, 1
        .var pad_pressed, 1
        .var pad_start, 1             ; the high byte of the buttons just pressed
        .var ticks, 2                 ; frames the game has run, for motion
        .var shake, 1
        .var panel, 1                 ; what is in front of the meadow

NO_PANEL     = 0
STATUS_PANEL = 1                      ; a shade behind the status line
FULL_PANEL   = 2

        .var health, 1
        .var most_health, 1
        .var level, 1
        .var seconds, 2               ; of this run
        .var kills, 2
        .var xp, 2
        .var xp_needed, 2             ; for the next level
        .var levels, UPGRADES         ; of each upgrade, 0 to 5
        .var treasures, 1             ; chests to open

        .var camera_x, 1              ; the place at the top left of the screen
        .var camera_y, 1
        .var text_map, 16 * 64        ; the text layer's first 16 rows
        .var sprites, 256 * 8         ; copied to the sprite table once a frame
        .var save, SAVE_SIZE

SAVE_MARK    = $5353                  ; "SS"
save_mark    = 0
save_muted   = 2
save_seconds = 4                      ; the longest run
save_kills   = 6                      ; the most in one run
save_escapes = 8                      ; times the Hero was beaten, up to 255
SAVE_SIZE    = 16

MIDDLE       = 64                     ; where the slime is on the screen

        .macro at_text pair, row, column ; the address of a place on the text layer
        movw \pair, #text_map + (\row * 32 + \column) * 2
        .endm

        .include "shared/font.asm"
        .include "shared/sound.asm"
        .include "survivors/sound.asm"
        .include "survivors/math.asm"
        .include "survivors/slime.asm"
        .include "survivors/foes.asm"
        .include "survivors/waves.asm"
        .include "survivors/weapons.asm"
        .include "survivors/pickups.asm"

; ---- States

STATE_TITLE  = 0                      ; the order of run_states
STATE_PLAY   = 1
STATE_CARDS  = 2
STATE_PAUSE  = 3
STATE_END    = 4                      ; dead or escaped, and the meadow is still showing
STATE_RESULT = 5

run_states: .word run_title, run_play, run_cards, run_pause, run_end, run_result

run_title:  callf title_screen
        ret
run_cards:  callf cards_screen
        ret
run_pause:  callf pause_screen
        ret
run_result: callf result_screen
        ret

start:  copy_palette colors, to=color(0)
        copy_tiles digits, to=tile('0')
        copy_tiles letters, to=tile('A')
        copy_tiles exclamation, to=tile('!')
        copy_tiles marks, to=tile(MARK_TILES)
        copy_tiles panel_tiles, to=tile(PANEL_TILES)
        copy_tiles ground_tiles, to=tile(GROUND_TILES)
        copy_sprites rookie_images, to=video(FOE_IMAGES)
        copy_sprites thief_images, to=video(FOE_IMAGES + 128)
        copy_sprites fighter_images, to=video(FOE_IMAGES + 2 * 128)
        copy_sprites mage_images, to=video(FOE_IMAGES + 3 * 128)
        copy_sprites knight_images, to=video(FOE_IMAGES + 4 * 128)
        copy_sprites ninja_images, to=video(FOE_IMAGES + 5 * 128)
        copy_sprites lancer_images, to=video(FOE_IMAGES + 6 * 128)
        copy_sprites captain_images, to=video(CAPTAIN_IMAGES)
        copy_sprites hero_images, to=video(HERO_IMAGES)
        copy_sprites slime_images, to=video(SLIME_IMAGES)
        copy_sprites big_slime_image, to=video(BIG_SLIME)
        copy_sprites shot_images, to=video(SHOT_IMAGES)
        copy_sprites puff_images, to=video(PUFF_IMAGES)
        copy_sprites pickup_images, to=video(PICKUP_IMAGES)
        copy_sprites chest_image, to=video(CHEST_IMAGE)
        copy_sprites health_images, to=video(HEALTH_IMAGES)
        copy_sprites puddle_images, to=video(PUDDLE_IMAGES)
        copy_sprites geyser_images, to=video(GEYSER_IMAGES)
        copy_sprites icon_images, to=video(ICON_IMAGES)
        copy_sprites logo_images, to=video(LOGO_IMAGES)
        call grow_meadow

        movw w0, #GROUND_MAP
        stw  [LAYER0_ADDRESS], w0
        fill_words SHADE, 32, to=video(STATUS_MAP + 64)
        movw w0, #TEXT_MAP
        stw  [LAYER3_ADDRESS], w0
        mov  r0, #MODE_TILES
        st   [LAYER0_MODE], r0
        st   [LAYER3_MODE], r0
        call start_sound

        ; If the mark is missing, this game has never saved.
        save_read from=save(0), count=SAVE_SIZE, to=ram(save)
        ldw  w0, [save + save_mark]
        cmpw w0, #SAVE_MARK
        jeq  @saved
        fill_bytes 0, SAVE_SIZE, to=ram(save)
@saved: callf show_title

@frame: vsync
        call show_frame
        ld   r0, [PORT1_HELD]
        st   [pad_held], r0
        ld   r0, [PORT1_PRESSED]
        st   [pad_pressed], r0
        ld   r0, [PORT1_PRESSED_HI]
        st   [pad_start], r0
        test r0, #PAD_HI_SELECT
        jeq  @run
        call switch_music
@run:   ldw  w0, [ticks]
        addw w0, #1
        stw  [ticks], w0
        ld   r0, [state]
        ext  w2, r0
        shlw w2, #1
        addw w2, #run_states
        ldw  w2, [w2]
        call w2
        call play_sounds
        ld   r0, [save + save_muted]
        test r0, r0
        jne  @frame
        callf play_music
        jmp  @frame

write_save:
        movw w0, #SAVE_MARK
        stw  [save + save_mark], w0
        save_write from=ram(save), count=SAVE_SIZE, to=save(0)
        ret

; ---- Showing a frame. Runs first thing in vertical blank, so that nothing changes while it is drawn.

show_frame:
        movw w0, #sprite_record
        stw  [COPY], w0
        movw w0, #text_record
        stw  [COPY], w0
        ld   r0, [camera_x]
        ext  w0, r0
        stw  [LAYER0_SCROLL_X], w0
        ld   r0, [camera_y]
        ext  w0, r0
        ld   r2, [shake]
        test r2, r2
        jeq  @still
        sub  r2, #1
        st   [shake], r2
        and  r2, #2
        ext  w1, r2
        addw w0, w1
@still: stw  [LAYER0_SCROLL_Y], w0
        mov  r2, #MODE_OFF
        ld   r3, [panel]
        cmp  r3, #NO_PANEL
        jeq  @panel
        mov  r2, #MODE_TILES
        movw w0, #STATUS_MAP
        cmp  r3, #STATUS_PANEL
        jeq  @map
        movw w0, #PANEL_MAP
@map:   stw  [LAYER2_ADDRESS], w0
@panel: st   [LAYER2_MODE], r2
        ret

sprite_record:
        .byte MEM_RAM, MEM_RAM, 0, 0
        .word 0, sprites, 0, 256 * 8, SPRITE0, 0, 0, 0
text_record:
        .byte MEM_RAM, MEM_VIDEO, 0, 0
        .word 0, text_map, 0, 16 * 64, TEXT_MAP, 0, 0, 0

clear_sprites:
        fill_bytes 0, 256 * 8, to=ram(sprites)
        ret

; ---- The meadow

        .var tile_entry, 2
        .var tile_record, COPY_RECORD_SIZE

; Fill the ground with grass, and now and then something else.
grow_meadow:
        pushw w2
        mov  r0, #MEM_RAM
        st   [tile_record + COPY_SOURCE], r0
        mov  r0, #MEM_VIDEO
        st   [tile_record + COPY_DEST], r0
        movw w0, #tile_entry
        stw  [tile_record + COPY_FIRST], w0
        movw w0, #2
        stw  [tile_record + COPY_COUNT], w0
        movw w2, #GROUND_MAP
@tile:  ld   r0, [RANDOM]
        and  r0, #31
        ext  w0, r0
        addw w0, #meadow
        ld   r0, [w0]
        ext  w0, r0
        addw w0, #GROUND_TILES + GROUND_COLOR
        stw  [tile_entry], w0
        stw  [tile_record + COPY_TO], w2
        movw w0, #tile_record
        stw  [COPY], w0
        addw w2, #2
        cmpw w2, #GROUND_MAP + 2048
        jne  @tile
        popw w2
        ret
meadow: .byte 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 2, 2, 2, 3, 3, 3, 4, 5, 6, 7, 7

; ---- A run

start_run:
        ldw  w0, [FRAME]              ; the moment of the press makes each run different
        stw  [SEED], w0
        fill_bytes 0, sizeof(foes), to=ram(foes)
        fill_bytes 0, sizeof(shots), to=ram(shots)
        fill_bytes 0, sizeof(pickups), to=ram(pickups)
        fill_bytes 0, UPGRADES, to=ram(levels)
        fill_bytes 0, sizeof(weapon_timers), to=ram(weapon_timers)
        fill_bytes 0, sizeof(bursts), to=ram(bursts)
        call clear_sprites
        call clear_text
        movw w0, #0
        stw  [seconds], w0
        stw  [kills], w0
        stw  [xp], w0
        st   [treasures], r0
        st   [shake], r0
        mov  r0, #STATUS_PANEL
        st   [panel], r0
        mov  r0, #1
        st   [level], r0
        st   [levels + SPIT], r0
        movw w0, #FIRST_XP
        stw  [xp_needed], w0
        call start_slime
        call start_foes
        call start_waves
        mov  r0, #SONG_FIELD
        call play_song
        mov  r0, #STATE_PLAY
        st   [state], r0
        ret

run_play:
        ld   r0, [pad_start]
        test r0, #PAD_HI_START
        jeq  @play
        callf show_pause
        ret
@play:  call run_waves
        call run_slime
        call run_foes
        call run_weapons
        call run_shots
        call run_pickups
        call take_damage
        call draw_slime
        call draw_status
        ld   r0, [state]
        cmp  r0, #STATE_PLAY
        jne  @done
        ld   r0, [treasures]
        test r0, r0
        jne  @cards
        ldw  w0, [xp]
        ldw  w1, [xp_needed]
        cmpw w0, w1
        jltu @done
@cards: callf show_cards
@done:  ret

; The run is over, and the meadow goes on for a moment.
END_FRAMES   = 110

        .var end_timer, 1
        .var escaped, 1               ; 1 if the Hero was beaten

; In: r0 = 1 if the slime escaped.
end_run:
        st   [escaped], r0
        mov  r0, #STATE_END
        st   [state], r0
        mov  r0, #END_FRAMES
        st   [end_timer], r0
        mov  r0, #SONG_NONE
        jmp  play_song

run_end:
        call run_foes
        call run_shots
        call draw_slime
        call draw_status
        ld   r0, [end_timer]
        sub  r0, #1
        st   [end_timer], r0
        jne  @done
        callf show_result
@done:  ret

; ---- Status line

draw_status:
        pushw w2
        pushw w3
        ldw  w0, [xp_needed]          ; one pixel of 128 is worth xp_needed / 128, so scale both to a byte
        ldw  w1, [xp]
        cmpw w1, w0
        jltu @scale
        movw w1, w0
@scale: cmpw w0, #256
        jltu @scaled
        shrw w0, #1
        shrw w1, #1
        jmp  @scale
@scaled:
        mov  r4, r0
        mov  r0, #127
        mul  w0, r2, r0
        div  w0, w0, r4
        mov  r4, r0                   ; pixels full
        movw w1, #text_map
        mov  r5, #16
@bar:   mov  r0, r4
        cmp  r0, #8
        jleu @part
        mov  r0, #8
@part:  sub  r4, r0
        add  r0, #XP_BAR
        mov  r1, #0
        stw  [w1], w0
        addw w1, #2
        sub  r5, #1
        jne  @bar

        movw w0, #'L'
        stw  [text_map + 64], w0
        movw w0, #'V'
        stw  [text_map + 66], w0
        fill_words 0, 5, to=ram(text_map + 64 + 11 * 2)
        ld   r0, [level]
        at_text w1, 1, 2
        cmp  r0, #10
        jltu @level
        addw w1, #2
@level: ext  w0, r0
        movw w2, #0
        call print_number
        ldw  w0, [seconds]
        at_text w1, 1, 5
        movw w2, #0
        call print_time
        ldw  w0, [kills]
        at_text w1, 1, 15
        movw w2, #YELLOW
        call print_number

        call draw_banner
        call draw_boss_bar
        popw w3
        popw w2
        ret

        .var banner, 2                ; text to show, or 0
        .var banner_timer, 1

; Show a message for a while. In: w0 = text ending in 0, in bank 0.
say:    stw  [banner], w0
        mov  r0, #150
        st   [banner_timer], r0
        ret

draw_banner:
        ld   r0, [banner_timer]
        test r0, r0
        jeq  @done
        sub  r0, #1
        st   [banner_timer], r0
        fill_words 0, 16, to=ram(text_map + 3 * 64)
        jeq  @done
        test r0, #8                   ; it blinks at first
        jeq  @show
        cmp  r0, #110
        jgtu @done
@show:  ldw  w0, [banner]
        at_text w1, 3, 0
        movw w2, #YELLOW
        call print_centered
@done:  ret

; Eight tiles at the bottom while the Hero is here.
draw_boss_bar:
        ld   r0, [boss_unit]
        test r0, r0
        jeq  @done
        ldw  w1, [boss_health]
        div  w0, w1, r0
        cmpw w1, #0
        jeq  @bar
        addw w0, #1                   ; never empty while the Hero stands
        cmpw w0, #32
        jleu @bar
        movw w0, #32
@bar:   mov  r4, r0
        at_text w1, 15, 4
        mov  r5, #8
@tile:  mov  r0, r4
        cmp  r0, #4
        jleu @part
        mov  r0, #4
@part:  sub  r4, r0
        add  r0, #BOSS_BAR
        mov  r1, #0
        stw  [w1], w0
        addw w1, #2
        sub  r5, #1
        jne  @tile
@done:  ret

; ---- Text

; In: w0 = text ending in 0, w1 = start of a row, w2 = color.
print_centered:
        pushw w3
        pushw w0
        movw w3, w0
        mov  r1, #17                  ; one more than the row, to round up
@letter:
        ld   r0, [w3]
        test r0, r0
        jeq  @found
        sub  r1, #1
        addw w3, #1
        jmp  @letter
@found: and  r1, #$FE                 ; half of what is left, times 2 bytes
        ext  w0, r1
        addw w1, w0
        popw w0
        popw w3

; In: w0 = text ending in 0, w1 = place on the text layer, w2 = color. Letters are A to Z, 0 to 9, ! : and +.
print:  pushw w2
@next:  ld   r4, [w0]                 ; a tile number is the letter's ASCII code
        test r4, r4
        jeq  @done
        cmp  r4, #':'
        jeq  @colon
        cmp  r4, #'+'
        jeq  @plus
        cmp  r4, #' '
        jne  @put
        mov  r4, #0
@put:   stw  [w1], w2
        addw w0, #1
        addw w1, #2
        jmp  @next
@colon: mov  r4, #MARK_TILES
        jmp  @put
@plus:  mov  r4, #MARK_TILES + 1
        jmp  @put
@done:  popw w2
        ret

; Without leading zeros. In: w0 = number, w1 = place on the text layer of its last digit, w2 = color.
print_number:
        pushw w2
        pushw w3
        movw w3, w1
        mov  r2, #10
@digit: mod  r4, w0, r2
        div  w0, w0, r2
        add  r4, #'0'
        stw  [w3], w2
        subw w3, #2
        cmpw w0, #0
        jne  @digit
        popw w3
        popw w2
        ret

; Minutes and seconds. In: w0 = seconds, w1 = place of the first of 5 letters, w2 = color.
print_time:
        pushw w2
        pushw w3
        movw w3, w1
        mov  r2, #60
        mod  r4, w0, r2               ; as in print_number, r4 is free and r5 is the color
        push r4
        div  w0, w0, r2
        movw w1, w3
        addw w1, #2
        call print_number
        mov  r4, #MARK_TILES
        stw  [w3+4], w2
        pop  r0
        ext  w0, r0
        movw w1, w3
        addw w1, #8
        cmpw w0, #10
        jgeu @seconds
        mov  r4, #'0'
        stw  [w3+6], w2
@seconds:
        call print_number
        popw w3
        popw w2
        ret

clear_text:
        fill_words 0, 512, to=ram(text_map)
        ret

        .include "survivors/upgrades.asm"
        .include "survivors/screens.asm"
        .include "survivors/music.asm"
        .bank 0
        .include "survivors/art.asm"
