; The screens around the game: the title, the pause screen and how a run went. In bank 1.

        ; Text in the middle of a row.
        .macro write_line text, row, color=0
        movw w0, #\text
        at_text w1, \row, 0
        movw w2, #\color
        call print_centered
        .endm

        ; An image that stays where it is. Changes w0.
        .macro set_picture number, image, x, y, size, look=0
        movw w0, #\image
        stw  [sprites + (\number) * 8 + SPRITE_IMAGE], w0
        mov  r0, #\x
        st   [sprites + (\number) * 8 + SPRITE_X], r0
        mov  r0, #\y
        st   [sprites + (\number) * 8 + SPRITE_Y], r0
        mov  r0, #\look
        st   [sprites + (\number) * 8 + SPRITE_COLOR], r0
        mov  r0, #SPRITE_ON | \size
        st   [sprites + (\number) * 8 + SPRITE_ATTR], r0
        .endm

; ---- The title

MARCHERS     = 9
MARCH_ROW    = 104                    ; the top of those who march by

survivors_text: .byte "SURVIVORS", 0
press_text:     .byte "PRESS A", 0
best_text:      .byte "BEST", 0
marchers:       .byte 0, 1, 2, 3, 4, 5, 6, 0, 4 ; kinds of picture, and their looks
march_looks:    .byte 1, 2, 3, 4, 5, 6, 7, 8, 9

.far show_title:
        call clear_sprites
        call clear_text
        mov  r0, #0                   ; NO_PANEL
        st   [panel], r0
        st   [boss_unit], r0
        st   [banner_timer], r0
        set_picture 0, LOGO_IMAGES, 24, 12, SPRITE_16X16
        set_picture 1, LOGO_IMAGES + 256, 40, 12, SPRITE_16X16
        set_picture 2, LOGO_IMAGES + 2 * 256, 56, 12, SPRITE_16X16
        set_picture 3, LOGO_IMAGES + 3 * 256, 72, 12, SPRITE_16X16
        set_picture 4, LOGO_IMAGES + 4 * 256, 88, 12, SPRITE_16X16
        set_picture 5, BIG_SLIME, 48, 46, SPRITE_32X32
        mov  r0, #STATE_TITLE
        st   [state], r0
        mov  r0, #SONG_TITLE
        call play_song
        retf

.far title_screen:
        pushw w2
        pushw w3
        ldw  w0, [ticks]
        shrw w0, #2
        st   [camera_x], r0           ; drift over the meadow
        ldw  w0, [ticks]              ; the slime bobs
        shrw w0, #4
        and  r0, #1
        add  r0, #46
        st   [sprites + 5 * 8 + SPRITE_Y], r0
        write_line survivors_text, 4, YELLOW
        ldw  w0, [save + save_seconds]
        cmpw w0, #0
        jeq  @press
        at_text w1, 15, 9
        movw w2, #BLUE
        call print_time
        movw w0, #best_text
        at_text w1, 15, 2
        call print
@press: fill_words 0, 16, to=ram(text_map + 11 * 64)
        ld   r0, [ticks]
        test r0, #32
        jne  @march
        write_line press_text, 11

@march: mov  r7, #0
@next:  ext  w0, r7
        addw w0, #marchers
        ld   r5, [w0]
        ext  w0, r7
        addw w0, #march_looks
        ld   r4, [w0]
        ext  w0, r7
        shlw w0, #3
        addw w0, #sprites + 8 * 8
        movw w1, w0                   ; its sprite
        shl  r4, #4
        st   [w1+SPRITE_COLOR], r4
        mov  r0, r5                   ; its picture, which changes as it walks
        mov  r4, #0
        shrw w2, #1                   ; r5 * 128
        addw w2, #FOE_IMAGES
        ld   r0, [ticks]
        shl  r0, #3
        and  r0, #64
        test r7, #1
        jeq  @step
        xor  r0, #64
@step:  or   r4, r0
        stw  [w1+SPRITE_IMAGE], w2
        ldw  w2, [ticks]
        shrw w2, #1
        mov  r0, r7
        shl  r0, #4
        sub  r4, r0
        mov  r0, r7                   ; not all in one line
        shl  r0, #2
        add  r4, r0
        st   [w1+SPRITE_X], r4
        mov  r0, r7
        mov  r5, r7
        shl  r5, #1
        add  r0, r5
        and  r0, #7
        add  r0, #MARCH_ROW
        st   [w1+SPRITE_Y], r0
        mov  r0, #SPRITE_ON | SPRITE_8X8
        st   [w1+SPRITE_ATTR], r0
        add  r7, #1
        cmp  r7, #MARCHERS
        jne  @next

        ld   r0, [pad_pressed]
        test r0, #PAD_A
        jne  @start
        ld   r0, [pad_start]
        test r0, #PAD_HI_START
        jeq  @done
@start: effect SOUND_SNACK
        call start_run
@done:  popw w3
        popw w2
        retf

; ---- Pausing

paused_text: .byte "PAUSED", 0

.far show_pause:
        pushw w2
        pushw w3
        call clear_text
        mov  r0, #0
        mov  r1, #16
        mov  r2, #PANEL_BACK
        call fill_panel
        mov  r0, #FULL_PANEL
        st   [panel], r0
        mov  r0, #STATE_PAUSE
        st   [state], r0
        write_line paused_text, 1, YELLOW
        mov  r7, #0                   ; upgrade
        movw w2, #text_map + (4 * 32 + 1) * 2 ; place of its name
@next:  ext  w0, r7
        addw w0, #levels
        ld   r3, [w0]
        test r3, r3
        jeq  @no
        push r3
        ext  w0, r7
        shlw w0, #1
        addw w0, #names
        ldw  w0, [w0]
        movw w1, w2
        pushw w2
        movw w2, #0
        call print
        popw w2
        pop  r0
        ext  w0, r0
        movw w1, w2
        addw w1, #13 * 2
        pushw w2
        movw w2, #YELLOW
        call print_number
        popw w2
        addw w2, #64
@no:    add  r7, #1
        cmp  r7, #UPGRADES
        jne  @next
        effect SOUND_TICK
        popw w3
        popw w2
        retf

.far pause_screen:
        ld   r0, [pad_start]
        test r0, #PAD_HI_START
        jeq  @done
        mov  r0, #STATUS_PANEL
        st   [panel], r0
        call clear_text
        call draw_status
        mov  r0, #STATE_PLAY
        st   [state], r0
@done:  retf

; ---- How it went

escaped_text: .byte "YOU ESCAPED!", 0
splat_text:   .byte "SPLAT!", 0
time_text:    .byte "TIME", 0
felled_text:  .byte "BEATEN", 0
reached_text: .byte "LEVEL", 0
record_text:  .byte "A NEW BEST!", 0

        .var new_best, 1

.far show_result:
        pushw w2
        mov  r0, #0
        st   [new_best], r0
        st   [boss_unit], r0
        ldw  w0, [seconds]
        ldw  w1, [save + save_seconds]
        cmpw w0, w1
        jleu @kills
        stw  [save + save_seconds], w0
        mov  r0, #1
        st   [new_best], r0
@kills: ldw  w0, [kills]
        ldw  w1, [save + save_kills]
        cmpw w0, w1
        jleu @escapes
        stw  [save + save_kills], w0
@escapes:
        ld   r0, [escaped]
        test r0, r0
        jeq  @save
        ld   r0, [save + save_escapes]
        cmp  r0, #255
        jeq  @save
        add  r0, #1
        st   [save + save_escapes], r0
@save:  call write_save

        call clear_sprites
        call clear_text
        mov  r0, #0
        mov  r1, #16
        mov  r2, #PANEL_BACK
        call fill_panel
        mov  r0, #FULL_PANEL
        st   [panel], r0
        mov  r0, #LOCK_FRAMES
        st   [lock_timer], r0
        mov  r0, #STATE_RESULT
        st   [state], r0
        ld   r0, [escaped]
        test r0, r0
        jeq  @splat
        set_picture 0, BIG_SLIME, 48, 26, SPRITE_32X32 | SPRITE_LAYER3
        write_line escaped_text, 1, YELLOW
        ldw  w0, [win_song]
        jmp  @notes
@splat: set_picture 0, GEYSER_IMAGES + 2 * 1024, 48, 20, SPRITE_32X32 | SPRITE_LAYER3
        write_line splat_text, 1, PINK
        ldw  w0, [lose_song]
@notes: call start_jingle

        movw w2, #0
        movw w0, #time_text
        at_text w1, 8, 2
        call print
        ldw  w0, [seconds]
        at_text w1, 8, 9
        call print_time
        movw w0, #felled_text
        at_text w1, 10, 2
        call print
        ldw  w0, [kills]
        at_text w1, 10, 13
        call print_number
        movw w0, #reached_text
        at_text w1, 12, 2
        call print
        ld   r0, [level]
        ext  w0, r0
        at_text w1, 12, 13
        call print_number
        ld   r0, [new_best]
        test r0, r0
        jeq  @done
        write_line record_text, 14, BLUE
@done:  popw w2
        retf
win_song:  .word win_notes
lose_song: .word lose_notes

.far result_screen:
        ld   r0, [lock_timer]
        test r0, r0
        jeq  @read
        sub  r0, #1
        st   [lock_timer], r0
        jmp  @done
@read:  ld   r0, [pad_pressed]
        test r0, #PAD_A
        jne  @leave
        ld   r0, [pad_start]
        test r0, #PAD_HI_START
        jeq  @done
@leave: callf show_title
@done:  retf
