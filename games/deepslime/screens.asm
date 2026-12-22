; The screens around the game: the title, the map, notices and the ending.
        .bank 2

        ; Print text that stands in this bank, by way of work RAM.
        .macro write_line text, row, color=0
        movw w0, #\text
        call to_buffer
        at_text w1, \row, 0
        movw w2, #\color
        call print_centered
        .endm

        .var line_buffer, 18

; In: w0 = text ending in 0, in this bank. Out: w0 = a copy in work RAM.
to_buffer:
        pushw w2
        movw w1, #line_buffer
@letter:
        ld   r4, [w0]
        st   [w1], r4
        addw w0, #1
        addw w1, #1
        test r4, r4
        jne  @letter
        popw w2
        movw w0, #line_buffer
        ret

; Turn the blocks off, for a screen of text.
hide_room:
        mov  r0, #MODE_OFF
        st   [LAYER0_MODE], r0
        st   [LAYER1_MODE], r0
        call clear_sprites
        jmp  clear_text

; ---- The title

TITLE_PRESS  = 0                      ; title_state: nothing saved, so just start
TITLE_CHOOSE = 1
TITLE_ERASE  = 2                      ; really start over?

        .var title_state, 1
        .var title_choice, 1          ; 0 continue, 1 new game

; Each letter is 3 columns of 5 bits, the top row in the lowest bit.
letter_d: .byte %11111, %10001, %01110
letter_e: .byte %11111, %10101, %10101
letter_p: .byte %11111, %00101, %00010
letter_s: .byte %10110, %10101, %01001
letter_l: .byte %11111, %10000, %10000
letter_i: .byte %10001, %11111, %10001
letter_m: .byte %11111, %00110, %11111
logo:   .word letter_d, letter_e, letter_e, letter_p, letter_s, letter_l, letter_i, letter_m, letter_e
LOGO_LETTERS = 9
LOGO_TOP     = 4                      ; letters in the first word

.far show_title:
        call hide_room
        mov  r0, #0
        st   [room_record + ROOM_AREA], r0
        st   [boss_health], r0
        st   [escape_seconds], r0
        st   [arena], r0
        movw w0, #0
        stw  [camera_x], w0
        call load_colors
        mov  r0, #BRIGHT
        call set_fade
        mov  r0, #MODE_TILES
        st   [LAYER0_MODE], r0
        mov  r0, #STATE_TITLE
        st   [state], r0
        mov  r0, #SONG_DRAIN
        call play_song
        mov  r0, #TITLE_PRESS
        ldw  w1, [save + save_mark]
        cmpw w1, #SAVE_MARK
        jne  @set
        ldw  w1, [save + save_seconds] ; a save may hold no more than the music switch
        cmpw w1, #0
        jeq  @set
        mov  r0, #TITLE_CHOOSE
@set:   st   [title_state], r0
        mov  r0, #0
        st   [title_choice], r0
        retf

.far title_screen:
        pushw w2
        ldw  w0, [FRAME]              ; drift down the drain
        stw  [camera_y], w0
        call draw_logo
        call title_text
        ld   r0, [pad_pressed]
        ld   r1, [title_state]
        cmp  r1, #TITLE_PRESS
        jeq  @press
        cmp  r1, #TITLE_ERASE
        jeq  @erase
        test r0, #PAD_UP | PAD_DOWN
        jeq  @choose
        ld   r1, [title_choice]
        xor  r1, #1
        st   [title_choice], r1
        effect SOUND_TICK
        jmp  @done
@choose:
        call pressed_start
        jeq  @done
        ld   r0, [title_choice]
        test r0, r0
        jeq  @continue
        mov  r0, #TITLE_ERASE
        st   [title_state], r0
        effect SOUND_CLINK
        jmp  @done
@erase: test r0, #PAD_B
        jeq  @sure
        mov  r0, #TITLE_CHOOSE
        st   [title_state], r0
        jmp  @done
@sure:  test r0, #PAD_A
        jeq  @done
        jmp  @new
@press: call pressed_start
        jeq  @done
@new:   ld   r4, [save + save_muted]
        fill_bytes 0, SAVE_SIZE, to=ram(save)
        st   [save + save_muted], r4
        mov  r0, #START_ROOM
        st   [save + save_room], r0
        ldw  w0, [FRAME]
        stw  [SEED], w0
@continue:
        effect SOUND_CHARGED
        call respawn
@done:  popw w2
        retf

; Out: Z=0 if A or Start has just been pressed.
pressed_start:
        ld   r0, [pad_start]
        and  r0, #PAD_HI_START
        ld   r1, [pad_pressed]
        and  r1, #PAD_A
        or   r0, r1
        ret

title_text:
        call clear_text
        ld   r0, [title_state]
        cmp  r0, #TITLE_CHOOSE
        jeq  @choose
        cmp  r0, #TITLE_ERASE
        jeq  @erase
        ld   r0, [FRAME]
        test r0, #32
        jne  @done
        write_line press_text, 13
@done:  ret
@choose:
        ld   r0, [title_choice]
        test r0, r0
        jne  @second
        write_line continue_text, 12, YELLOW
        write_line new_text, 14, GRAY
        ret
@second:
        write_line continue_text, 12, GRAY
        write_line new_text, 14, YELLOW
        ret
@erase: write_line erase_text, 12, YELLOW
        write_line sure_text, 14
        ret

press_text:    .byte "PRESS A", 0
continue_text: .byte "CONTINUE", 0
new_text:      .byte "NEW GAME", 0
erase_text:    .byte "ERASE THE SAVE!", 0
sure_text:     .byte "A YES   B NO", 0

; The name in drops of slime, which wobble, and the slime itself.
draw_logo:
        pushw w3
        call clear_sprites
        mov  r4, #0                   ; letter
@letter:
        mov  r5, #0                   ; column
@column:
        mov  r7, #0                   ; row
@row:   mov  r0, r4
        ext  w0, r0
        shlw w0, #1
        addw w0, #logo
        ldw  w0, [w0]
        ext  w1, r5
        addw w0, w1
        ld   r0, [w0]
        shr  r0, r7
        test r0, #1
        jeq  @next
        call logo_drop
@next:  add  r7, #1
        cmp  r7, #5
        jne  @row
        add  r5, #1
        cmp  r5, #3
        jne  @column
        add  r4, #1
        cmp  r4, #LOGO_LETTERS
        jne  @letter

        ldw  w0, [FRAME]              ; the slime, breathing
        shrw w0, #5
        and  r0, #1
        ext  w2, r0
        shlw w2, #8
        addw w2, #HERO_IMAGES
        movw w3, #SPRITE_16X16
        movw w0, #96
        ldw  w1, [camera_y]
        addw w1, #28
        call put_sprite
        popw w3
        ret

; In: r4 = letter, r5 = column, r7 = row.
logo_drop:
        pushw w2
        pushw w3
        mov  r0, r4
        mov  r2, #12                  ; where the word starts
        mov  r3, #14
        cmp  r0, #LOGO_TOP
        jltu @word
        sub  r0, #LOGO_TOP
        mov  r2, #10
        mov  r3, #54
@word:  mov  r1, #22                  ; between letters
        mov  r6, r2
        mul  w0, r0, r1
        add  r6, r0
        mov  r0, r5
        mov  r1, #6                   ; between drops
        mul  w0, r0, r1
        add  r6, r0                   ; r6 = x
        mov  r0, r7
        mov  r1, #6
        mul  w0, r0, r1
        add  r3, r0                   ; r3 = y
        ld   r0, [FRAME]
        shl  r0, #1
        mov  r1, r6
        shl  r1, #1
        add  r0, r1
        call sine_of
        sarw w0, #6
        add  r3, r0
        exts w1, r3
        ldw  w0, [camera_y]
        addw w1, w0
        ext  w0, r6
        movw w2, #SMALL_IMAGES + 2 * 64
        movw w3, #SPRITE_8X8
        call put_sprite
        popw w3
        popw w2
        ret

; ---- Notices: what an upgrade does

NOTICE_ESCAPE = ITEMS + 1             ; after the items, which have their flag as the number

        .var notice, 1

notices:
        .word squish_text, long_text, cling_text, frost_text, charge_text, dangle_text, double_text, bombs_text
        .word tank_text, tank_text, tank_text, tank_text, tank_text, tank_text
        .word pack_text, pack_text, pack_text, pack_text, pack_text, pack_text, escape_text

; The first line is a name. Then up to three lines, and a 0.
squish_text: .byte "SQUISH", 0, "DOWN  GET FLAT", 0, "UP  STAND AGAIN", 0, 0
long_text:   .byte "LONG SPIT", 0, "YOUR SPIT GOES", 0, "RIGHT ACROSS THE", 0, "SCREEN", 0, 0
cling_text:  .byte "WALL CLING", 0, "PUSH INTO A WALL", 0, "AS YOU FALL", 0, "A  JUMP OFF IT", 0, 0
frost_text:  .byte "FROST SPIT", 0, "FREEZES ENEMIES", 0, "TO STAND ON", 0, "AND CHEMICALS", 0, 0
charge_text: .byte "CHARGE SPIT", 0, "HOLD B", 0, "THEN LET GO", 0, "BREAKS GLASS", 0, 0
dangle_text: .byte "DANGLE", 0, "HOLD UP UNDER", 0, "MOSS THEN ROCK", 0, "A  LET GO", 0, 0
double_text: .byte "DOUBLE JUMP", 0, "A  IN THE AIR", 0, "JUMP AGAIN", 0, 0
bombs_text:  .byte "ACID BOMBS", 0, "X  SWITCH", 0, "MELT SEALS AND", 0, "COMPUTERS", 0, 0
tank_text:   .byte "ENERGY TANK", 0, "20 MORE ENERGY", 0, 0
pack_text:   .byte "BOMB PACK", 0, "3 MORE BOMBS", 0, 0
escape_text: .byte "IT IS ALL GOING", 0, "TO COLLAPSE!", 0, "GET BACK UP", 0, "THE DRAIN!", 0, 0

; Dim the room and explain something. In: r0 = item, or NOTICE_ESCAPE.
.far show_notice:
        pushw w2
        pushw w3
        st   [notice], r0
        mov  r0, #STATE_NOTICE
        st   [state], r0
        mov  r0, #40
        st   [timer], r0
        mov  r0, #2
        call set_fade
        call clear_text
        ld   r0, [notice]
        sub  r0, #1
        ext  w0, r0
        shlw w0, #1
        addw w0, #notices
        ldw  w3, [w0]                 ; the line
        movw w2, #YELLOW
        movw w1, #text_map + 5 * 64
@line:  movw w0, w3
        pushw w1
        call to_buffer
        popw w1
        pushw w1
        call print_centered
        popw w1
        cmpw w2, #YELLOW
        jne  @more
        addw w1, #32
        addw w1, #32                  ; a gap below the name
@more:  addw w1, #64
        movw w2, #0
@skip:  ld   r0, [w3]                 ; to the end of this line
        addw w3, #1
        test r0, r0
        jne  @skip
        ld   r0, [w3]
        test r0, r0
        jne  @line
        popw w3
        popw w2
        retf

.far notice_screen:
        ld   r0, [timer]
        test r0, r0
        jeq  @ready
        sub  r0, #1
        st   [timer], r0
        retf
@ready: ld   r0, [pad_pressed]
        test r0, #PAD_A | PAD_B
        jne  @close
        ld   r0, [pad_start]
        test r0, #PAD_HI_START
        jeq  @done
@close: call clear_text
        mov  r0, #BRIGHT
        call set_fade
        mov  r0, #STATE_PLAY
        st   [state], r0
@done:  retf

; ---- The map

MAP_FIRST_ROW = 2                     ; on the text layer

.far show_map:
        pushw w2
        pushw w3
        call hide_room
        mov  r0, #STATE_MAP
        st   [state], r0
        effect SOUND_TICK

        mov  r4, #0                   ; column
        mov  r5, #0                   ; row
@screen:
        mov  r0, r5
        shl  r0, #4
        add  r0, r4
        ext  w0, r0
        addw w0, #save + save_visited
        ld   r0, [w0]
        test r0, r0
        jeq  @next
        movw w0, w2
        call find_room
        jne  @next
        movw w3, w0
        ld   r0, [w3+ROOM_KIND]
        movw w1, #ICON_SAVE
        cmp  r0, #KIND_SAVE
        jeq  @put
        call map_tile
@put:   ext  w0, r5
        shlw w0, #6
        ext  w3, r4
        shlw w3, #1
        addw w0, w3
        addw w0, #text_map + MAP_FIRST_ROW * 64
        stw  [w0], w1
@next:  add  r4, #1
        cmp  r4, #MAP_COLUMNS
        jne  @screen
        mov  r4, #0
        add  r5, #1
        cmp  r5, #MAP_ROWS
        jne  @screen

        write_line map_text, 0, YELLOW
        write_line resume_text, 15, GRAY
        call write_results
        popw w3
        popw w2
        retf

map_text:    .byte "MAP", 0
resume_text: .byte "START  RESUME", 0
time_text:   .byte "TIME", 0
items_text:  .byte "ITEMS", 0

; The tile for one screen of a room. In: r4 = across, r5 = down, w3 = the room. Out: w1 = tile.
map_tile:
        mov  r1, #0                   ; which sides are the room's edges
        ld   r0, [w3+ROOM_TOP]
        cmp  r0, r5
        jne  @right
        or   r1, #1
@right: ld   r0, [w3+ROOM_LEFT]
        ld   r2, [w3+ROOM_WIDTH]
        add  r0, r2
        sub  r0, #1
        cmp  r0, r4
        jne  @bottom
        or   r1, #2
@bottom:
        ld   r0, [w3+ROOM_TOP]
        ld   r2, [w3+ROOM_HEIGHT]
        add  r0, r2
        sub  r0, #1
        cmp  r0, r5
        jne  @left
        or   r1, #4
@left:  ld   r0, [w3+ROOM_LEFT]
        cmp  r0, r4
        jne  @area
        or   r1, #8
@area:  ld   r0, [w3+ROOM_AREA]
        shl  r0, #4
        or   r0, r1
        ext  w1, r0
        addw w1, #MAP_TILES
        ret

; Time played and items found, on rows 9 and 10. Changes w2 and w3.
write_results:
        movw w0, #time_text
        call to_buffer
        at_text w1, 9, 1
        movw w2, #0
        call print
        ldw  w0, [save + save_seconds]
        mov  r2, #60
        mod  r4, w0, r2               ; seconds
        div  w0, w0, r2
        at_text w1, 9, 11
        call print_number
        ext  w0, r4
        addw w0, #100                 ; for a leading zero
        at_text w1, 9, 14
        call print_number
        movw w0, #ICON_BOX + 1
        stw  [text_map + 9 * 64 + 12 * 2], w0

        movw w0, #items_text
        call to_buffer
        at_text w1, 10, 1
        movw w2, #0
        call print
        movw w1, #save + save_flags + 1
        mov  r4, #0
        mov  r5, #ITEMS
@item:  ld   r0, [w1]
        test r0, r0
        jeq  @next
        add  r4, #1
@next:  addw w1, #1
        sub  r5, #1
        jne  @item
        mov  r0, r4                   ; 20 items, so 5% each
        mov  r1, #100 / ITEMS
        mul  w0, r0, r1
        at_text w1, 10, 13
        call print_number
        movw w0, #ICON_BOX + 4
        stw  [text_map + 10 * 64 + 14 * 2], w0
        ret

.far map_screen:
        pushw w2
        pushw w3
        movw w0, #0
        stw  [camera_x], w0
        stw  [camera_y], w0
        call clear_sprites
        ld   r0, [FRAME]              ; a drop of slime blinks where the hero is
        test r0, #16
        jeq  @upgrades
        call hero_screen
        ext  w3, r1
        ext  w0, r0
        shlw w0, #3
        movw w1, w3
        addw w1, #MAP_FIRST_ROW
        shlw w1, #3
        movw w2, #SMALL_IMAGES
        movw w3, #SPRITE_8X8
        call put_sprite
@upgrades:
        mov  r4, #0
@upgrade:
        ext  w0, r4
        addw w0, #save + save_flags + 1
        ld   r0, [w0]
        test r0, r0
        jeq  @next
        pushw w2
        ext  w0, r4
        shlw w0, #4
        ext  w2, r4
        shlw w2, #8
        addw w2, #ITEM_IMAGES
        movw w1, #96
        movw w3, #SPRITE_16X16
        call put_sprite
        popw w2
@next:  add  r4, #1
        cmp  r4, #UPGRADES
        jne  @upgrade

        ld   r0, [pad_start]
        test r0, #PAD_HI_START
        jne  @resume
        ld   r0, [pad_pressed]
        test r0, #PAD_A | PAD_B
        jeq  @done
@resume:
        call clear_text
        call center_camera
        mov  r0, #MODE_TILES
        st   [LAYER0_MODE], r0
        st   [LAYER1_MODE], r0
        mov  r0, #STATE_PLAY
        st   [state], r0
        call draw_scene
        call draw_status
@done:  popw w3
        popw w2
        retf

; ---- The ending

.far show_ending:
        pushw w2
        pushw w3
        call hide_room
        mov  r0, #0
        st   [escape_seconds], r0
        st   [boss_health], r0
        mov  r0, #1
        st   [save + save_ended], r0
        mov  r0, #START_ROOM
        st   [save + save_room], r0
        call write_save
        mov  r0, #STATE_ENDING
        st   [state], r0
        mov  r0, #120
        st   [timer], r0
        mov  r0, #SONG_END
        call play_song
        movw w0, #$2414               ; a night sky
        stw  [shown_colors], w0
        mov  r0, #$4C
        st   [shown_colors + 2], r0
        movw w0, #0
        stw  [camera_x], w0
        stw  [camera_y], w0

        movw w1, #text_map + 13 * 64  ; the ground
        mov  r5, #16
@ground:
        movw w0, #AREA_TILES + 14
        stw  [w1], w0
        movw w0, #AREA_TILES + 15
        stw  [w1+64], w0
        stw  [w1+128], w0
        addw w1, #2
        sub  r5, #1
        jne  @ground
        write_line out_text, 2, YELLOW
        write_line free_text, 4
        call write_results
        popw w3
        popw w2
        retf

out_text:  .byte "YOU GOT OUT!", 0
free_text: .byte "THE SEA AT LAST", 0

.far ending_screen:
        pushw w2
        pushw w3
        call clear_sprites
        ld   r0, [FRAME]              ; hop for joy
        shl  r0, #2
        call sine_of
        cmpw w0, #0
        jges @up
        movw w1, #0
        subw w1, w0
        movw w0, w1
@up:    sarw w0, #3
        movw w1, #88
        subw w1, w0
        movw w2, #HERO_IMAGES + 4 * 256
        cmpw w0, #5
        jgts @draw
        movw w2, #HERO_IMAGES
@draw:  movw w0, #56
        movw w3, #SPRITE_16X16
        call put_sprite
        ld   r0, [timer]
        test r0, r0
        jeq  @ready
        sub  r0, #1
        st   [timer], r0
        jmp  @done
@ready: ld   r0, [pad_pressed]
        test r0, #PAD_A
        jeq  @done
        callf show_title
@done:  popw w3
        popw w2
        retf
