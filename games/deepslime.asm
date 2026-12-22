; Deep Slime. A slime is washed down a drain into a flooded laboratory, and has to find a way out.
;
; This file has the memory, the main loop and what happens between rooms. The rest is in deepslime/:
;
;   blocks.asm   the room in memory: what each block does, drawing it, and changing it
;   bodies.asm   how everything moves and collides, and the list of sprites
;   hero.asm     the slime
;   shots.asm    its weapons
;   sound.asm    sound effects, and the music in bank 3
;   enemies.asm  bank 1: everything else that lives in a room
;   bosses.asm   bank 1: the snail, the eel and the Mistake
;   screens.asm  bank 2: the title, the map, notices and the ending
;   rooms.asm    the world, as text
;   art.asm      pictures and colors
;
; Positions are in 1/64ths of a pixel from the top left of the room, and speeds are in the same
; units per frame. A body's position is the middle of its bottom edge.
        .title "Deep Slime"
        .id    "deepslim"
        .reset start

PIXEL        = 64
GRAVITY      = 11
FALL_SPEED   = 210

; ---- Video memory

AREA_TILES   = 128                    ; each area's walls
AREA_TILE_COUNT = 18
SPECIAL_TILES = AREA_TILES + 3 * AREA_TILE_COUNT
MAP_TILES    = 224                    ; 16 for each area
ICON_TILES   = MAP_TILES + 48
ICON_HEART   = ICON_TILES
ICON_BOMB    = ICON_TILES + 1
ICON_SAVE    = ICON_TILES + 2
ICON_BAR     = ICON_TILES + 4         ; full, then empty, then half
ICON_BOX     = ICON_TILES + 7
BACK_TILES   = 320
BACK_LAYER   = $6000
BLOCK_LAYER  = $6800
TEXT_LAYER   = $7000
HERO_IMAGES    = $7800                ; 16x16 images are 256 bytes each
ENEMY_IMAGES   = HERO_IMAGES + 12 * 256
ITEM_IMAGES    = ENEMY_IMAGES + 10 * 256
STATION_IMAGES = ITEM_IMAGES + 10 * 256
SMALL_IMAGES   = STATION_IMAGES + 2 * 256
EEL_IMAGES     = SMALL_IMAGES + 16 * 64
DROP_IMAGES    = EEL_IMAGES + 4 * 256
SNAIL_IMAGES   = DROP_IMAGES + 2 * 256
MISTAKE_IMAGES = SNAIL_IMAGES + 5 * 1024

WALL_COLORS  = 65
CHEMICAL_COLORS = 73
FROZEN_COLOR = 48                     ; color offsets for sprites
WHITE_COLOR  = 96
YELLOW       = COLOR_BANK             ; added to a letter's tile entry
GRAY         = 2 * COLOR_BANK

; ---- Memory. The tests read the first group, so it stays first and in this order.

        .var state, 1
        .var room, 1
        .var hero, BODY_SIZE
        .var energy, 1
        .var bombs, 1
        .var hero_mode, 1
        .var escape_seconds, 1        ; left to get out, or 0
        .var boss_health, 1
        .var save, SAVE_SIZE

; ---- The save. Items, bosses and changes to rooms are flags, one byte each.

SAVE_MARK    = $5344                  ; "DS"
save_mark    = 0
save_room    = 2                      ; the last save room
save_muted   = 3
save_ended   = 4                      ; 1 once the game has been finished
save_seconds = 5                      ; time played, 2 bytes
save_flags   = 8
save_visited = save_flags + FLAGS     ; a byte for each screen of the map
SAVE_SIZE    = save_visited + MAP_COLUMNS * MAP_ROWS
MAP_COLUMNS  = 16
MAP_ROWS     = 6

SQUISH       = 1                      ; upgrades, in the order of item_images
LONG_SPIT    = 2
CLING        = 3
FROST_SPIT   = 4
CHARGE_SPIT  = 5
DANGLE       = 6
DOUBLE_JUMP  = 7
ACID_BOMBS   = 8
UPGRADES     = 8
FIRST_TANK   = 9                      ; six energy tanks
FIRST_PACK   = 15                     ; six bomb packs
ITEMS        = 20
SNAIL_BEATEN   = 21
EEL_BEATEN     = 22
MISTAKE_BEATEN = 23
BRIDGE_DOWN  = 24                     ; changes to rooms
POOL_FROZEN  = 25
TANK_BROKEN  = 26
SEAL_MELTED  = 27
LASERS_OFF   = 28
CORE_OPEN    = 29
SHAFT_DRAINED = 30
FLAGS        = 32

        .macro has flag               ; Z=0 if the flag is set. Changes r0.
        ld   r0, [save + save_flags + \flag]
        test r0, r0
        .endm

        ; Ask for a sound effect. Changes nothing but the flags.
        .macro effect sound
        push r0
        mov  r0, #\sound
        call want_sound
        pop  r0
        .endm

        .macro at_text pair, row, column ; the address of a place on the text layer
        movw \pair, #text_map + (\row * 32 + \column) * 2
        .endm

        .var frame_count, 1           ; frames of the current second
        .var timer, 1                 ; for the current state
        .var next_room, 1             ; when leaving a room
        .var next_x, 2                ; where the hero will be
        .var next_y, 2
        .var fade, 1                  ; how bright the screen is, 0 to 8
        .var shake, 1
        .var pad_held, 1
        .var pad_pressed, 1
        .var pad_released, 1
        .var pad_start, 1             ; the high byte of the buttons just pressed
        .var text_map, 16 * 64        ; the text layer's first 16 rows
        .var color_area, 1            ; the area whose colors are loaded, plus 1
        .var full_colors, 224 * 4     ; the palette at full brightness
        .var shown_colors, 224 * 4

BLACK        = 0
BRIGHT       = 8

        .include "shared/font.asm"
        .include "deepslime/bodies.asm"
        .include "deepslime/blocks.asm"
        .include "deepslime/hero.asm"
        .include "deepslime/shots.asm"
        .include "deepslime/sound.asm"

; ---- States

STATE_TITLE  = 0                      ; the order of run_states
STATE_PLAY   = 1
STATE_LEAVE  = 2                      ; the screen is going dark
STATE_ENTER  = 3                      ; and light again
STATE_MAP    = 4
STATE_NOTICE = 5
STATE_DEATH  = 6
STATE_ENDING = 7

run_states: .word run_title, run_play, run_leave, run_enter, run_map, run_notice, run_death, run_ending

run_title:  callf title_screen
        ret
run_map:    callf map_screen
        ret
run_notice: callf notice_screen
        ret
run_ending: callf ending_screen
        ret

start:  copy_tiles digits, to=tile('0')
        copy_tiles letters, to=tile('A')
        copy_tiles exclamation, to=tile('!')
        copy_tiles drain_tiles, to=tile(AREA_TILES)
        copy_tiles lab_tiles, to=tile(AREA_TILES + AREA_TILE_COUNT)
        copy_tiles core_tiles, to=tile(AREA_TILES + 2 * AREA_TILE_COUNT)
        copy_tiles special_tiles, to=tile(SPECIAL_TILES)
        copy_tiles map_tiles, to=tile(MAP_TILES)
        copy_tiles icon_tiles, to=tile(ICON_TILES)
        copy_sprites hero_images, to=video(HERO_IMAGES)
        copy_sprites enemy_images, to=video(ENEMY_IMAGES)
        copy_sprites item_images, to=video(ITEM_IMAGES)
        copy_sprites station_images, to=video(STATION_IMAGES)
        copy_sprites small_images, to=video(SMALL_IMAGES)
        copy_sprites eel_images, to=video(EEL_IMAGES)
        copy_sprites mistake_drop_images, to=video(DROP_IMAGES)
        copy_sprites snail_images, to=video(SNAIL_IMAGES)
        copy_sprites mistake_images, to=video(MISTAKE_IMAGES)

        ; Colors go through full_colors, so that fades have something to work from.
        copy_data sprite_colors, to=ram(full_colors + 80 * 4)
        copy_data frozen_colors, to=ram(full_colors + 128 * 4)
        fill_bytes 255, 48 * 4, to=ram(full_colors + 176 * 4)
        copy_data chemical_colors, to=ram(full_colors + CHEMICAL_COLORS * 4)
        copy_data map_colors, to=ram(full_colors + 33 * 4)
        copy_data text_colors, first=0, count=2, to=ram(full_colors + 31 * 4)
        copy_data text_colors, first=2, count=2, to=ram(full_colors + 47 * 4)
        copy_data text_colors, first=4, count=2, to=ram(full_colors + 63 * 4)
        movw w0, #$FFFF
        stw  [full_colors + 15 * 4], w0
        stw  [full_colors + 15 * 4 + 2], w0

        movw w0, #BACK_LAYER
        stw  [LAYER0_ADDRESS], w0
        movw w0, #BLOCK_LAYER
        stw  [LAYER1_ADDRESS], w0
        movw w0, #TEXT_LAYER
        stw  [LAYER3_ADDRESS], w0
        mov  r0, #MODE_TILES
        st   [LAYER3_MODE], r0
        call start_sound
        call start_letters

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
        ld   r0, [PORT1_RELEASED]
        st   [pad_released], r0
        ld   r0, [PORT1_PRESSED_HI]
        st   [pad_start], r0
        test r0, #PAD_HI_SELECT
        jeq  @run
        call switch_music
@run:   ld   r0, [state]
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
        movw w0, #block_record
        stw  [COPY], w0
        movw w0, #text_record
        stw  [COPY], w0
        movw w0, #color_record
        stw  [COPY], w0

        ldw  w0, [camera_x]
        ldw  w1, [camera_y]
        stw  [LAYER1_SCROLL_X], w0
        shrw w0, #1                   ; the background is twice as far away
        stw  [LAYER0_SCROLL_X], w0
        ld   r0, [shake]
        test r0, r0
        jeq  @still
        sub  r0, #1
        st   [shake], r0
        and  r0, #2
        ext  w0, r0
        addw w1, w0
@still: stw  [LAYER1_SCROLL_Y], w1
        shrw w1, #1
        stw  [LAYER0_SCROLL_Y], w1
        ret

sprite_record:
        .byte MEM_RAM, MEM_RAM, 0, 0
        .word 0, sprites, 0, SPRITES * 8, SPRITE0, 0, 0, 0
block_record:
        .byte MEM_RAM, MEM_VIDEO, 0, 0
        .word 0, block_map, 0, 2048, BLOCK_LAYER, 0, 0, 0
text_record:
        .byte MEM_RAM, MEM_VIDEO, 0, 0
        .word 0, text_map, 0, 16 * 64, TEXT_LAYER, 0, 0, 0
color_record:
        .byte MEM_RAM, MEM_RAM, 0, 0
        .word 0, shown_colors, 0, 224 * 4, PALETTE, 0, 0, 0

        .macro scale_part part
        ld   r0, [w2+\part]
        mul  w0, r0, r2
        shrw w0, #3
        st   [w3+\part], r0
        .endm

; Set the brightness of everything but text. In: r0 = 0 to 8.
set_fade:
        st   [fade], r0
        cmp  r0, #BRIGHT
        jne  @dim
        movw w0, #full_color_record
        stw  [COPY], w0
        ret
@dim:   pushw w2
        pushw w3
        fill_bytes 0, 224 * 4, to=ram(shown_colors)
        ld   r2, [fade]
        test r2, r2
        jeq  @text
        movw w2, #full_colors + 16 * 4
        movw w3, #shown_colors + 16 * 4
        mov  r3, #224 - 16
@color: scale_part 0                  ; red, green and blue
        scale_part 1
        scale_part 2
        addw w2, #4
        addw w3, #4
        sub  r3, #1
        jne  @color
@text:  movw w2, #full_colors + 15 * 4 ; white, yellow, gray and green text stay as they are
        movw w3, #shown_colors + 15 * 4
        mov  r3, #4
@next:  ldw  w0, [w2]
        stw  [w3], w0
        ldw  w0, [w2+2]
        stw  [w3+2], w0
        addw w2, #16 * 4
        addw w3, #16 * 4
        sub  r3, #1
        jne  @next
        popw w3
        popw w2
        ret

full_color_record:
        .byte MEM_RAM, MEM_RAM, 0, 0
        .word 0, full_colors, 0, 224 * 4, shown_colors, 0, 0, 0

; The chemical shimmers: every 16 frames its two light colors trade places.
shimmer:
        ld   r0, [FRAME]
        and  r0, #15
        jne  @done
        ld   r0, [fade]
        cmp  r0, #BRIGHT
        jne  @done
        ldw  w0, [shown_colors + CHEMICAL_COLORS * 4] ; red and green, then blue
        ldw  w1, [shown_colors + CHEMICAL_COLORS * 4 + 4]
        stw  [shown_colors + CHEMICAL_COLORS * 4], w1
        stw  [shown_colors + CHEMICAL_COLORS * 4 + 4], w0
        ldw  w0, [shown_colors + CHEMICAL_COLORS * 4 + 2]
        ldw  w1, [shown_colors + CHEMICAL_COLORS * 4 + 6]
        stw  [shown_colors + CHEMICAL_COLORS * 4 + 2], w1
        stw  [shown_colors + CHEMICAL_COLORS * 4 + 6], w0
@done:  ret

; ---- Playing

run_play:
        ld   r0, [pad_start]
        test r0, #PAD_HI_START
        jeq  @play
        callf show_map
        ret
@play:  call count_time
        ld   r0, [state]
        cmp  r0, #STATE_PLAY
        jne  @done                    ; time ran out
        call run_hero
        ld   r0, [state]
        cmp  r0, #STATE_ENDING
        jeq  @done                    ; it got out, so there is no room to draw
        call run_shots
        callf run_entities
        call run_sweep
        call run_puffs
        call move_camera
        call shimmer
        call draw_scene
        jmp  draw_status
@done:  ret

; Draw everything where it is now, without moving it.
draw_scene:
        call clear_sprites
        call draw_puffs
        call draw_shots
        call draw_hero
        callf draw_entities
        ret

count_time:
        ld   r0, [frame_count]
        add  r0, #1
        cmp  r0, #60
        jltu @same
        ldw  w0, [save + save_seconds]
        addw w0, #1
        cmpw w0, #59999               ; 999 minutes
        jgtu @full
        stw  [save + save_seconds], w0
@full:  ld   r0, [escape_seconds]
        test r0, r0
        jeq  @tick
        sub  r0, #1
        st   [escape_seconds], r0
        jeq  start_death
        and  r0, #7
        jne  @warn
        mov  r0, #24
        st   [shake], r0
        effect SOUND_BOOM
        jmp  @tick
@warn:  effect SOUND_TICK
@tick:  mov  r0, #0
@same:  st   [frame_count], r0
        ret

; In: w0 = the first of six flags. Out: r0 = how many are set.
count_six:
        pushw w2
        movw w1, w0
        mov  r4, #0
        mov  r5, #6
@flag:  ld   r0, [w1]
        test r0, r0
        jeq  @next
        add  r4, #1
@next:  addw w1, #1
        sub  r5, #1
        jne  @flag
        mov  r0, r4
        popw w2
        ret

; Out: r0 = the most energy the hero can have: 60, and 20 for each tank.
most_energy:
        movw w0, #save + save_flags + FIRST_TANK
        call count_six
        mov  r1, #20
        mul  w0, r0, r1
        add  r0, #60
        ret

; Out: r0 = the most bombs the hero can carry: 5, and 3 for each pack.
most_bombs:
        has  ACID_BOMBS
        jeq  @none
        movw w0, #save + save_flags + FIRST_PACK
        call count_six
        mov  r1, #3
        mul  w0, r0, r1
        add  r0, #5
        ret
@none:  mov  r0, #0
        ret

refill: call most_energy
        st   [energy], r0
        call most_bombs
        st   [bombs], r0
        ret

; ---- Status line

draw_status:
        fill_words 0, 16, to=ram(text_map)
        movw w0, #ICON_HEART
        stw  [text_map], w0
        ld   r0, [energy]
        ext  w0, r0
        at_text w1, 0, 3
        call print_number
        has  ACID_BOMBS
        jeq  @time
        movw w0, #ICON_BOMB
        ld   r2, [weapon]
        test r2, r2
        jne  @chosen
        movw w0, #ICON_BOMB + GRAY
@chosen:
        stw  [text_map + 5 * 2], w0
        ld   r0, [bombs]
        ext  w0, r0
        at_text w1, 0, 7
        call print_number
@time:  movw w0, #'R' + GRAY            ; the room's number, so players can say where they are
        stw  [text_map + 10 * 2], w0
        ld   r0, [room]
        ext  w0, r0
        at_text w1, 0, 12
        call print_number
        ld   r0, [escape_seconds]
        test r0, r0
        jeq  @boss
        ext  w0, r0
        at_text w1, 0, 15
        call print_number
@boss:  ld   r0, [say_timer]
        test r0, r0
        jeq  @bar
        sub  r0, #1
        st   [say_timer], r0
        jne  @bar
        fill_words 0, 16, to=ram(text_map + 2 * 64)
@bar:   fill_words 0, 16, to=ram(text_map + 15 * 64)
        ld   r0, [boss_health]
        test r0, r0
        jeq  @done
        pushw w2                      ; eight tiles, each worth 2
        mov  r4, r0
        at_text w1, 15, 4
        mov  r5, #8
@tile:  movw w0, #ICON_BAR
        cmp  r4, #2
        jgeu @full
        movw w0, #ICON_BAR + 2
        test r4, r4
        jne  @full
        movw w0, #ICON_BAR + 1
@full:  stw  [w1], w0
        addw w1, #2
        cmp  r4, #2
        jgeu @take
        mov  r4, #2
@take:  sub  r4, #2
        sub  r5, #1
        jne  @tile
        popw w2
@done:  ret

        .var centered, 2              ; for print_centered
        .var say_timer, 1             ; frames until the message goes away

; Show a message near the top for a while. In: w0 = text ending in 0, in bank 0.
say:    pushw w2
        fill_words 0, 16, to=ram(text_map + 2 * 64)
        at_text w1, 2, 0
        movw w2, #YELLOW
        call print_centered
        mov  r0, #150
        st   [say_timer], r0
        popw w2
        ret
saved_text: .byte "SAVED", 0

; In: w0 = text ending in 0, in bank 0 or work RAM, w1 = start of a row, w2 = color.
print_centered:
        stw  [centered], w0
        pushw w3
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
        popw w3
        ldw  w0, [centered]
        jmp  print

; In: w0 = text ending in 0, in bank 0 or work RAM, w1 = place on the text layer, w2 = color.
print:  pushw w2
@next:  ld   r4, [w0]                 ; a tile number is the letter's ASCII code
        test r4, r4
        jeq  @done
        cmp  r4, #' '
        jeq  @space
        stw  [w1], w2
@space: addw w0, #1
        addw w1, #2
        jmp  @next
@done:  popw w2
        ret

; White, without leading zeros. In: w0 = number, w1 = place on the text layer of its last digit.
print_number:
        pushw w2
        pushw w3
        movw w2, w1
        mov  r3, #10
        mov  r7, #0
@digit: mod  r6, w0, r3
        div  w0, w0, r3
        add  r6, #'0'
        stw  [w2], w3
        subw w2, #2
        cmpw w0, #0
        jne  @digit
        popw w3
        popw w2
        ret

clear_text:
        fill_words 0, 512, to=ram(text_map)
        ret

; ---- Leaving a room

SAME_ROOM    = $FF                    ; for next_room: only move the hero

; Go dark, then put the hero at next_x and next_y in next_room.
start_leaving:
        mov  r0, #STATE_LEAVE
        st   [state], r0
        ret

run_leave:
        ld   r0, [fade]
        sub  r0, #1
        call set_fade
        ld   r0, [fade]
        test r0, r0
        jne  @done
        ld   r0, [next_room]
        cmp  r0, #SAME_ROOM
        jeq  @place
        call load_room
@place: ldw  w0, [next_x]
        stw  [hero + BODY_X], w0
        ldw  w0, [next_y]
        stw  [hero + BODY_Y], w0
        call hero_arrived
        call center_camera
        call draw_scene
        call draw_status
        mov  r0, #STATE_ENTER
        st   [state], r0
@done:  ret

run_enter:
        ld   r0, [fade]
        add  r0, #1
        call set_fade
        ld   r0, [fade]
        cmp  r0, #BRIGHT
        jne  @done
        mov  r0, #STATE_PLAY
        st   [state], r0
@done:  ret

; The hero has gone through an opening. In: r0 = screen across, r1 = screen down, on the map.
; Out: Z=0 if there is no room there. Otherwise next_room is the room and w0 is its entry.
find_room:
        pushw w2
        pushw w3
        movw w2, w0
        movw w3, #rooms
        mov  r2, #0
@room:  mov  r0, r4
        ld   r1, [w3+ROOM_LEFT]
        sub  r0, r1
        ld   r1, [w3+ROOM_WIDTH]
        cmp  r0, r1
        jgeu @next                    ; also when it is to the left, as that wraps
        mov  r0, r5
        ld   r1, [w3+ROOM_TOP]
        sub  r0, r1
        ld   r1, [w3+ROOM_HEIGHT]
        cmp  r0, r1
        jltu @found
@next:  addw w3, #ROOM_SIZE
        add  r2, #1
        cmp  r2, #ROOMS
        jne  @room
        test r2, r2                   ; Z=0
        jmp  @done
@found: st   [next_room], r2
        movw w0, w3
        cmp  r2, r2                   ; Z=1
@done:  popw w3
        popw w2
        ret

; Start playing from the last save room, or from where the escape begins.
respawn:
        mov  r0, #0
        st   [escape_seconds], r0
        call refill
        has  MISTAKE_BEATEN
        jeq  @saved
        ld   r0, [save + save_ended]
        test r0, r0
        jne  @saved
        mov  r0, #ESCAPE_SECONDS
        st   [escape_seconds], r0
        mov  r0, #ESCAPE_ROOM
        st   [save + save_room], r0
@saved: ld   r0, [save + save_room]
        call load_room
        ldw  w0, [spawn_x]
        stw  [hero + BODY_X], w0
        ldw  w0, [spawn_y]
        stw  [hero + BODY_Y], w0
        movw w0, #0
        stw  [hero + BODY_VX], w0
        stw  [hero + BODY_VY], w0
        st   [hero_mode], r0
        st   [hurt_timer], r0
        st   [weapon], r0
        call hero_arrived
        call center_camera
        mov  r0, #MODE_TILES
        st   [LAYER0_MODE], r0
        st   [LAYER1_MODE], r0
        call clear_text
        call draw_scene
        call draw_status
        mov  r0, #BLACK
        call set_fade
        mov  r0, #STATE_ENTER
        st   [state], r0
        ret

ESCAPE_SECONDS = 90

; ---- Losing

start_death:
        mov  r0, #STATE_DEATH
        st   [state], r0
        mov  r0, #70
        st   [timer], r0
        mov  r0, #0
        st   [energy], r0
        mov  r0, #HERO_GONE
        st   [hero_mode], r0
        ldw  w0, [hero + BODY_X]
        ldw  w1, [hero + BODY_Y]
        call burst
        effect SOUND_DEATH
        ret

run_death:
        call run_puffs
        call draw_scene
        call draw_status
        ld   r0, [timer]
        sub  r0, #1
        st   [timer], r0
        jeq  respawn
        cmp  r0, #16
        jgeu @done
        shr  r0, #1
        call set_fade
@done:  ret

        .include "deepslime/enemies.asm"
        .include "deepslime/bosses.asm"
        .include "deepslime/screens.asm"
        .include "deepslime/music.asm"
        .bank 0
        .include "deepslime/rooms.asm"
        .include "deepslime/art.asm"
