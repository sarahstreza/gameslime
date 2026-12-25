; Everything that is not a match: the title, choosing the clubs, the settings, the pause and the pages of
; numbers. A page is drawn when something on it changes, and shown at once.

; ---- What the pad asks for in a menu

        .var keys, 2                  ; the buttons that went down in this frame, or repeat
        .var keys_held, 2
        .var keys_time, 2
DIRECTIONS = PAD_UP | PAD_DOWN | PAD_LEFT | PAD_RIGHT

; The stick counts as the directions, and those repeat while they are held. Changes r0 to r3.
read_keys:
        ldw  r0, [PORT1_HELD]
        ldw  r1, [PORT1_LEFT_X]
        cmp  r1, #-150
        jges @not_left
        or   r0, #PAD_LEFT
@not_left:
        cmp  r1, #150
        jles @not_right
        or   r0, #PAD_RIGHT
@not_right:
        ldw  r1, [PORT1_LEFT_Y]
        cmp  r1, #-150
        jges @not_up
        or   r0, #PAD_UP
@not_up:
        cmp  r1, #150
        jles @not_down
        or   r0, #PAD_DOWN
@not_down:
        ldw  r1, [keys_held]
        stw  [keys_held], r0
        mov  r2, r0
        not  r1
        and  r2, r1                   ; what is new
        and  r0, #DIRECTIONS
        jeq  @fresh
        mov  r3, r2
        and  r3, #DIRECTIONS
        jne  @fresh
        ldw  r3, [keys_time]
        add  r3, #1
        cmp  r3, #20
        jltu @keep
        or   r2, r0
        mov  r3, #15
@keep:  stw  [keys_time], r3
        stw  [keys], r2
        ret
@fresh: mov  r3, #0
        jmp  @keep

; ---- Lists of choices: a title and lines, some of which have a value to change

; A line is what it says, the address of its value, and the texts of that: how many, and each of them. Both
; are 0 for a line that does something when it is chosen.
LINE_TEXT   = 0
LINE_VALUE  = 4
LINE_VALUES = 8
LINE_SIZE   = 12
        .macro line words, value, values
        .long \words, \value, \values
        .endm

        .var list_lines, 4            ; the list on the page
        .var list_count, 2
        .var list_chosen, 2
        .var list_top, 2              ; the first line of pixels, and where the sides are
        .var list_left, 2
        .var list_wide, 2

; Draw the lines. Changes everything.
draw_list:
        mov  r8, #0
@next:  ldw  r0, [list_count]
        cmp  r8, r0
        jeq  @done
        mov  r0, #LINE_SIZE
        mul  p6, r8, r0
        ldp  p0, [list_lines]
        addp p6, p0
        mov  r0, r8
        mov  r1, #15
        mul  p0, r8, r1
        mov  r9, r0
        ldw  r0, [list_top]
        add  r9, r0
        mov  r4, #COLOR_PANEL
        ldw  r0, [list_chosen]
        cmp  r0, r8
        jne  @plain
        mov  r4, #COLOR_LIGHT
@plain: ldw  r0, [list_left]
        mov  r1, r9
        ldw  r2, [list_wide]
        mov  r3, #14
        call draw_box
        ldp  p0, [p6 + LINE_VALUE]
        cmpp p0, #0
        jeq  @alone
        ; What it is on the left, and the value on the right.
        ldp  p0, [p6 + LINE_TEXT]
        ldw  r2, [list_left]
        add  r2, #8
        mov  r3, r9
        add  r3, #3
        mov  r4, #WHITE
        call draw_text
        ldp  p0, [p6 + LINE_VALUE]
        ldw  r0, [p0]
        shl  r0, #2
        ext  p1, r0
        ldp  p0, [p6 + LINE_VALUES]
        addp p0, p1
        ldp  p0, [p0 + 4]
        ldw  r2, [list_left]
        ldw  r3, [list_wide]
        add  r2, r3
        sub  r2, #12
        mov  r3, r9
        add  r3, #3
        mov  r4, #GOLD
        call draw_ending
        ldw  r0, [list_chosen]
        cmp  r0, r8
        jne  @over
        movp p0, #to_right
        ldw  r2, [list_left]
        ldw  r3, [list_wide]
        add  r2, r3
        sub  r2, #9
        mov  r3, r9
        add  r3, #3
        mov  r4, #WHITE
        call draw_text
        jmp  @over
@alone: ldp  p0, [p6 + LINE_TEXT]
        ldw  r2, [list_wide]
        shr  r2, #1
        ldw  r3, [list_left]
        add  r2, r3
        mov  r3, r9
        add  r3, #3
        mov  r4, #WHITE
        call draw_centered
@over:  add  r8, #1
        jmp  @next
@done:  ret
to_right: .byte LETTER_RIGHT, 0
to_left:  .byte LETTER_LEFT, 0

; Move through the list, and change values with left and right. Out: r0 = the line on which A was pressed,
; or NOBODY, and r1 = 1 if the page has to be drawn again. Changes everything.
use_list:
        mov  r8, #0
        ldw  r2, [keys]
        ldw  r3, [list_chosen]
        ldw  r4, [list_count]
        test r2, #PAD_UP
        jeq  @down
        sub  r3, #1
        jges @moved
        mov  r3, r4
        sub  r3, #1
        jmp  @moved
@down:  test r2, #PAD_DOWN
        jeq  @value
        add  r3, #1
        cmp  r3, r4
        jltu @moved
        mov  r3, #0
@moved: stw  [list_chosen], r3
        effect sound_move
        mov  r8, #1
@value: ldw  r0, [list_chosen]
        mov  r1, #LINE_SIZE
        mul  p6, r0, r1
        ldp  p0, [list_lines]
        addp p6, p0
        ldp  p5, [p6 + LINE_VALUE]
        cmpp p5, #0
        jeq  @choose
        ldp  p1, [p6 + LINE_VALUES]
        ldw  r4, [p1]                 ; how many
        ldw  r0, [p5]
        ldw  r1, [keys]
        test r1, #PAD_LEFT
        jeq  @right
        sub  r0, #1
        jges @set
        mov  r0, r4
        sub  r0, #1
        jmp  @set
@right: test r1, #PAD_RIGHT | PAD_A
        jeq  @no
        add  r0, #1
        cmp  r0, r4
        jltu @set
        mov  r0, #0
@set:   stw  [p5], r0
        effect sound_move
        mov  r8, #1
@no:    mov  r0, #NOBODY
        mov  r1, r8
        ret
@choose:
        ldw  r1, [keys]
        test r1, #PAD_A | PAD_START
        jeq  @no
        effect sound_choose
        ldw  r0, [list_chosen]
        mov  r1, r8
        ret

        ; Start a list. Changes r0 and p0.
        .macro begin_list lines, count, left, top, wide
        movp p0, #\lines
        stp  [list_lines], p0
        mov  r0, #\count
        stw  [list_count], r0
        mov  r0, #\left
        stw  [list_left], r0
        mov  r0, #\top
        stw  [list_top], r0
        mov  r0, #\wide
        stw  [list_wide], r0
        mov  r0, #0
        stw  [list_chosen], r0
        .endm

; ---- Values

values_off_on:  .word 2, 0
        .long word_off, word_on
values_minutes: .word 4, 0
        .long word_2_minutes, word_3_minutes, word_5_minutes, word_10_minutes
values_level:   .word 4, 0
        .long word_easy, word_normal, word_hard, word_legend
values_assist:  .word 3, 0
        .long word_assisted, word_partly, word_manual
values_camera:  .word CAMERAS, 0
        .long camera_tv, camera_near, camera_high, camera_end
values_sky:     .word 3, 0
        .long word_day, word_evening, word_night
values_ground:  .word 2, 0
        .long word_small, word_large
word_off:        .byte "OFF", 0
word_on:         .byte "ON", 0
word_2_minutes:  .byte "2 MINUTES", 0
word_3_minutes:  .byte "3 MINUTES", 0
word_5_minutes:  .byte "5 MINUTES", 0
word_10_minutes: .byte "10 MINUTES", 0
word_easy:       .byte "AMATEUR", 0
word_normal:     .byte "PROFESSIONAL", 0
word_hard:       .byte "WORLD CLASS", 0
word_legend:     .byte "LEGENDARY", 0
word_assisted:   .byte "ASSISTED", 0
word_partly:     .byte "SEMI", 0
word_manual:     .byte "MANUAL", 0
word_day:        .byte "DAY", 0
word_evening:    .byte "EVENING", 0
word_night:      .byte "NIGHT", 0
word_small:      .byte "SMALL", 0
word_large:      .byte "LARGE", 0

; ---- The title

FOOT_LINE = 226                       ; where the last line of a page is
        .var menu_turn, 2             ; how far the camera has gone around the stadium

title_begins:
        mov  r0, #0
        stw  [with_people], r0
        mov  r0, #SKY_EVENING
        mov  r1, #1
        mov  r2, #rgb(208, 48, 48)
        mov  r3, #rgb(244, 244, 244)
        call set_stadium
        begin_list title_lines, TITLE_LINES, 100, 145, 120
        movp p0, #title_song
        call play_tune
        call draw_title
        movp p0, #title
        stp  [stage], p0
        call circle_camera
        jmp  cut_camera

title_lines:
        line word_quick, 0, 0
        line word_season, 0, 0
        line word_manager, 0, 0
        line word_settings, 0, 0
TITLE_LINES = 4
word_quick:    .byte "QUICK MATCH", 0
word_settings: .byte "SETTINGS", 0
word_slime:    .byte "SLIME FC", 0
word_choose:   .byte "A  CHOOSE", 0
word_season_of: .byte "FOUR COUNTRIES   96 CLUBS", 0

draw_title:
        call hide_sprites
        clear_page 0
        box  0, 40, SCREEN_WIDTH, 62, COLOR_DEEP
        box  0, 40, SCREEN_WIDTH, 2, COLOR_GOLD
        box  0, 100, SCREEN_WIDTH, 2, COLOR_GOLD
        call draw_logo
        centered word_season_of, 160, 87, GRAY
        call draw_list
        box  0, FOOT_LINE - 3, SCREEN_WIDTH, 17, COLOR_DEEP
        centered word_choose, 160, FOOT_LINE, WHITE
        jmp  turn_page

; The name in letters twice as large: each pixel of the page's usual ones becomes four.
LOGO_TOP = 47
draw_logo:
        large word_slime, 160, LOGO_TOP, GOLD
        ldp  p4, [page]
        addp p4, #LOGO_TOP * SCREEN_WIDTH + 80
        stp  [copy + COPY_FROM], p4
        movp p0, #logo_small
        stp  [copy + COPY_TO], p0
        movp p0, #160
        stp  [copy + COPY_COUNT], p0
        mov  r0, #LARGE_TALL
        stw  [copy + COPY_ROWS], r0
        mov  r0, #SCREEN_WIDTH
        stw  [copy + COPY_FROM_STRIDE], r0
        mov  r0, #160
        stw  [copy + COPY_TO_STRIDE], r0
        mov  r0, #0
        stw  [copy + COPY_MODE], r0
        movp p0, #copy
        stp  [COPY], p0
        box  0, LOGO_TOP, SCREEN_WIDTH, LARGE_TALL, COLOR_DEEP
        movp p4, #logo_small
        ldp  p5, [page]
        addp p5, #(LOGO_TOP - 1) * SCREEN_WIDTH
        mov  r6, #LARGE_TALL
@row:   mov  r7, #160
@pixel: ldb  r0, [p4]
        test r0, r0
        jeq  @clear
        cmp  r0, #COLOR_DEEP
        jeq  @clear
        mov  r1, r0
        shl  r1, #8
        or   r0, r1
        ; The upper half is white, and the lower one gold.
        cmp  r6, #LARGE_TALL / 2 + 1
        jltu @gold
        mov  r0, #COLOR_WHITE * 257
@gold:  stw  [p5], r0
        stw  [p5 + SCREEN_WIDTH], r0
@clear: addp p4, #1
        addp p5, #2
        sub  r7, #1
        jne  @pixel
        addp p5, #SCREEN_WIDTH
        sub  r6, #1
        jne  @row
        ret
        .var logo_small, 160 * LARGE_TALL

title:  call circle_camera
        call use_list
        push r0
        test r1, r1
        jeq  @same
        call draw_title
@same:  pop  r0
        cmp  r0, #0
        jeq  @quick
        cmp  r0, #1
        jeq  @season
        cmp  r0, #2
        jeq  @manager
        cmp  r0, #3
        jeq  @settings
        ret
@manager:
        mov  r0, #1
        jmp  @career
@season:
        mov  r0, #0
@career:
        stw  [career_kind], r0
        movp p0, #season_begins
        jmp  go_to
@quick: movp p0, #choosing_begins
        jmp  go_to
@settings:
        movp p0, #title_begins
        stp  [settings_back], p0
        movp p0, #settings_begin
        jmp  go_to

; Around the pitch, from the stands.
circle_camera:
        ldw  r0, [menu_turn]
        add  r0, #14
        stw  [menu_turn], r0
        stw  [look_want + LOOK_TURN], r0
        movf p0, #0
        stp  [look_want + LOOK_X], p0
        stp  [look_want + LOOK_Z], p0
        movf p0, #3
        stp  [look_want + LOOK_Y], p0
        movf p0, #46
        stp  [look_want + LOOK_FAR], p0
        movf p0, #230
        stp  [look_want + LOOK_ZOOM], p0
        mov  r0, #$F700
        stw  [look_want + LOOK_PITCH], r0
        movf p0, #1
        stp  [look_ease], p0
        ret

; ---- Settings

        .var settings_back, 4         ; the stage to go back to
setting_lines:
        line word_length, set_minutes, values_minutes
        line word_level, set_level, values_level
        line word_assist, set_assist, values_assist
        line word_offsides, set_offside, values_off_on
        line word_fouls, set_fouls, values_off_on
        line word_cards, set_cards, values_off_on
        line word_camera, set_camera, values_camera
        line word_radar, set_radar, values_off_on
        line word_music, set_music, values_off_on
        line word_back, 0, 0
SETTING_LINES = 10
word_length:   .byte "LENGTH OF A HALF", 0
word_level:    .byte "DIFFICULTY", 0
word_assist:   .byte "PASSES AND SHOTS", 0
word_offsides: .byte "OFFSIDE", 0
word_fouls:    .byte "FOULS", 0
word_cards:    .byte "CARDS", 0
word_camera:   .byte "CAMERA", 0
word_radar:    .byte "RADAR", 0
word_music:    .byte "MUSIC", 0
word_back:     .byte "BACK", 0
word_change:   .byte "< >  CHANGE      B  BACK", 0

settings_begin:
        begin_list setting_lines, SETTING_LINES, 60, 46, 200
        call draw_settings
        movp p0, #settings
        stp  [stage], p0
        ret
draw_settings:
        call hide_sprites
        clear_page 0
        box  50, 14, 220, 206, COLOR_DEEP
        box  50, 14, 220, 2, COLOR_GOLD
        large word_settings, 160, 21, WHITE
        call draw_list
        centered word_change, 160, 204, GRAY
        jmp  turn_page

settings:
        call circle_if_free
        call use_list
        mov  r8, r0
        test r1, r1
        jeq  @same
        push r8
        call set_volumes
        call draw_settings
        pop  r8
@same:  ldw  r0, [keys]
        test r0, #PAD_B
        jne  @back
        cmp  r8, #SETTING_LINES - 1
        jeq  @back
        ret
@back:  call save_settings
        ldp  p0, [settings_back]
        jmp  go_to

; The camera only turns while no match is waiting.
circle_if_free:
        ldw  r0, [with_people]
        test r0, r0
        jeq  circle_camera
        ret

SETTINGS_MARK = $51FC                 ; the first word of saved settings
SETTINGS = 9
        .var save_words, (SETTINGS + 1) * 2
saved_things: .long set_minutes, set_level, set_assist, set_offside, set_fouls, set_cards, set_camera, set_radar, set_music
usual_settings: .word 1, 0, 0, 1, 1, 1, 0, 1, 1
save_settings:
        mov  r0, #SETTINGS_MARK
        stw  [save_words], r0
        movp p1, #saved_things
        movp p2, #save_words + 2
@next:  ldp  p0, [p1]
        ldw  r0, [p0]
        stw  [p2], r0
        addp p1, #4
        addp p2, #2
        cmpp p1, #saved_things + SETTINGS * 4
        jne  @next
        copy_bytes save_words, SAVE, (SETTINGS + 1) * 2
        ret
load_settings:
        copy_bytes SAVE, save_words, (SETTINGS + 1) * 2
        ldw  r0, [save_words]
        cmp  r0, #SETTINGS_MARK
        jeq  @saved
        copy_bytes usual_settings, save_words + 2, SETTINGS * 2
@saved: movp p1, #saved_things
        movp p2, #save_words + 2
@next:  ldp  p0, [p1]
        ldw  r6, [p2]
        stw  [p0], r6
        addp p1, #4
        addp p2, #2
        cmpp p1, #saved_things + SETTINGS * 4
        jne  @next
        ret

; ---- Choosing two clubs

ROLE_CONSOLE = 0
ROLE_PAD_1   = 1
ROLE_PAD_2   = 2
        .var choice_role, 4           ; for each side: one of these,
        .var choice_country, 4        ; and which club of which division
        .var choice_division, 4
        .var choice_club, 4
        .var choice_sky, 2
        .var choice_ground, 2
        .var choosing, 2              ; which side, or 2 for the match itself
        .var choice_own, 2            ; 1 while a club for a season is chosen, on the first card alone
        .var choice_row, 2
CHOICE_ROWS = 4
choice_limits: .word 3, COUNTRIES, DIVISIONS, LEAGUE_CLUBS
choice_vars: .long choice_role, choice_country, choice_division, choice_club
        .var chosen_before, 2         ; 1 once two clubs have been chosen

; A club for a season.
choose_own:
        mov  r0, #1
        stw  [choice_own], r0
        jmp  choose
choosing_begins:
        mov  r0, #0
        stw  [choice_own], r0
choose: movp p0, #players
        stp  [players_at], p0
        mov  r0, #0
        stw  [career_match], r0
        ldw  r0, [chosen_before]
        test r0, r0
        jne  @again
        mov  r0, #1
        stw  [chosen_before], r0
        ; The first time: you against the console, with two clubs that chance picks.
        stw  [choice_role], r0
        stw  [choice_ground], r0
        mov  r0, #ROLE_CONSOLE
        stw  [choice_role + 2], r0
        ldw  r0, [RANDOM]
        ext  p0, r0
        mov  r4, #LEAGUE_CLUBS
        mod  r5, p0, r4
        stw  [choice_club], r5
        add  r5, #5
        cmp  r5, #LEAGUE_CLUBS
        jltu @other
        sub  r5, #LEAGUE_CLUBS
@other: stw  [choice_club + 2], r5
@again: mov  r0, #0
        stw  [choosing], r0
        mov  r0, #CHOICE_ROWS - 1
        stw  [choice_row], r0
        mov  r0, #1
        stw  [with_people], r0
        mov  r0, #0
        call new_club
        mov  r0, #1
        call new_club
        call show_clubs
        call draw_choice
        movp p0, #choose_clubs
        stp  [stage], p0
        ret

; Another club for a side: its players, their usual formation and the best eleven. In: r0 = the side.
new_club:
        mov  r8, r0
        record p6, r8, 7, teams
        shl  r0, #1
        ext  p5, r0
        movp p4, p5
        addp p4, #choice_country
        ldw  r0, [p4]
        mov  r1, #DIVISIONS
        mul  p0, r0, r1
        movp p4, p5
        addp p4, #choice_division
        ldw  r1, [p4]
        add  r0, r1
        mov  r1, #LEAGUE_CLUBS
        mul  p0, r0, r1
        movp p4, p5
        addp p4, #choice_club
        ldw  r2, [p4]
        add  r0, r2
; The same with a known club. In: r0 = its number, p6 = the team.
take_club:
        stw  [p6 + T_CLUB], r0
        push r0
        mov  r1, #CLUB_PLAYERS * PLAYER_SIZE
        mul  p1, r0, r1
        ldp  p2, [players_at]
        addp p1, p2
        stp  [p6 + T_PLAYERS], p1
        pop  r0
        mov  r4, #5
        mul  p0, r0, r4
        mov  r4, #FORMATIONS
        mod  r0, p0, r4
        stw  [p6 + T_FORMATION], r0
        mov  r0, #0
        stw  [p6 + T_TACTIC], r0
        movp p0, p6
        subp p0, #teams
        shrp p0, #7
        push r0
        call pick_team
        pop  r0
        shl  r0, #1
        ext  p1, r0
        mov  r1, r2
        shr  r1, #1
        ldw  r0, [p6 + T_CLUB]
        jmp  load_crest

; Two of their players stand there in what they would wear.
SHOW_ONE = 1
SHOW_TWO = SIDE + 9
show_clubs:
        ldw  r0, [choice_sky]
        ldw  r1, [choice_ground]
        call prepare_people
        ; Everybody else is gone.
        movp p7, #people
        mov  r0, #2
@next:  stw  [p7 + P_CARDS], r0
        addp p7, #PERSON_SIZE
        cmpp p7, #people + PEOPLE * PERSON_SIZE
        jne  @next
        movp p7, #people + SHOW_ONE * PERSON_SIZE
        movf p0, #-0.52
        ldw  r2, [choice_own]
        test r2, r2
        jeq  @both
        movf p0, #0.6
        call @stand
        jmp  @look
@both:  call @stand
        movp p7, #people + SHOW_TWO * PERSON_SIZE
        movf p0, #0.52
        call @stand
@look:  mov  r0, #1
        stw  [hide_ball], r0
        ; They look at the ball, which nobody sees, between them and the camera.
        movf p0, #-3
        stp  [ball_z], p0
        movf p0, #0
        stp  [ball_x], p0
        stp  [look_want + LOOK_X], p0
        stp  [look_want + LOOK_Z], p0
        movf p0, #0.98
        stp  [look_want + LOOK_Y], p0
        movf p0, #6.4
        stp  [look_want + LOOK_FAR], p0
        movf p0, #430
        stp  [look_want + LOOK_ZOOM], p0
        mov  r0, #$FE00
        stw  [look_want + LOOK_PITCH], r0
        mov  r0, #0
        stw  [look_want + LOOK_TURN], r0
        jmp  cut_camera
@stand: movf p1, #0
        call put_person
        mov  r0, #0
        stw  [p7 + P_CARDS], r0
        mov  r0, #$8000
        stw  [p7 + P_ANGLE], r0
        ret

CHOICE_WIDE = 104
RIGHT_CHOICE = SCREEN_WIDTH - 6 - CHOICE_WIDE
choice_tops: .word 30, 45, 58, 126    ; the lines of pixels of the rows

draw_choice:
        call set_team_colors
        call hide_sprites
        clear_page 0
        box  0, 0, SCREEN_WIDTH, 24, COLOR_DEEP
        box  0, 23, SCREEN_WIDTH, 1, COLOR_GOLD
        movp p0, #word_quick
        ldw  r2, [choice_own]
        test r2, r2
        jeq  @head
        movp p0, #word_new_season
        ldw  r2, [career_kind]
        test r2, r2
        jeq  @head
        movp p0, #word_new_job
@head:  mov  r2, #160
        mov  r3, #3
        mov  r4, #WHITE
        call draw_large_centered
        mov  r8, #0
        call draw_club
        ldw  r2, [choice_own]
        test r2, r2
        jne  @foot
        mov  r8, #1
        call draw_club
@foot:  box  0, FOOT_LINE - 3, SCREEN_WIDTH, 17, COLOR_DEEP
        ldw  r0, [choosing]
        cmp  r0, #2
        jeq  @match
        centered word_next, 160, FOOT_LINE, WHITE
        jmp  turn_page
@match: call draw_list
        centered word_play, 160, FOOT_LINE, WHITE
        jmp  turn_page
word_next: .byte "< >  CHANGE      A  NEXT      B  BACK", 0
word_play: .byte "A  CHOOSE      B  BACK", 0

; In: r8 = the side.
draw_club:
        record p6, r8, 7, teams
        mov  r9, #6
        test r8, r8
        jeq  @left
        mov  r9, #RIGHT_CHOICE
@left:  mov  r0, r9
        mov  r1, #28
        mov  r2, #CHOICE_WIDE
        mov  r3, #166
        mov  r4, #COLOR_PANEL
        call draw_box
        ; A stripe in the color of the shirts.
        mov  r0, r9
        mov  r1, #194
        mov  r2, #CHOICE_WIDE
        mov  r3, #4
        mov  r4, #COLOR_HOME
        add  r4, r8
        call draw_box
        ; The row that is being changed.
        ldw  r0, [choosing]
        cmp  r0, r8
        jne  @texts
        ldw  r0, [choice_row]
        shl  r0, #1
        ext  p0, r0
        addp p0, #choice_tops
        ldw  r1, [p0]
        push r1
        mov  r0, r9
        sub  r1, #2
        mov  r2, #CHOICE_WIDE
        mov  r3, #13
        mov  r4, #COLOR_LIGHT
        call draw_box
        movp p0, #to_left
        mov  r2, r9
        add  r2, #2
        pop  r3
        push r3
        mov  r4, #WHITE
        call draw_text
        movp p0, #to_right
        mov  r2, r9
        add  r2, #CHOICE_WIDE - 8
        pop  r3
        mov  r4, #WHITE
        call draw_text
@texts: ; Who plays, the country, the league and the club.
        mov  r0, r8
        shl  r0, #1
        ext  p5, r0
        movp p2, p5
        addp p2, #choice_role
        ldw  r0, [p2]
        movp p1, #role_names
        call @name
        mov  r3, #30
        mov  r4, #GOLD
        call @middle
        movp p2, p5
        addp p2, #choice_country
        ldw  r0, [p2]
        movp p1, #country_names
        call @name
        mov  r3, #45
        mov  r4, #WHITE
        call @middle
        ldw  r0, [p6 + T_CLUB]
        call league_name
        mov  r3, #58
        mov  r4, #GRAY
        call @middle
        ldw  r0, [p6 + T_CLUB]
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r3, #126
        mov  r4, #WHITE
        call @middle
        ldw  r0, [p6 + T_CLUB]
        call club_record
        ldw  r0, [p0 + CLUB_STRENGTH]
        call stars_text
        mov  r3, #140
        mov  r4, #GOLD
        call @middle
        call rate_team
        movp p5, #team_rates
        movp p7, #rate_names
        mov  r3, #154
@rate:  push r3
        ldp  p0, [p7]
        mov  r2, r9
        add  r2, #8
        mov  r4, #GRAY
        call draw_text
        ldw  r0, [p5]
        ext  p0, r0
        call number_text
        pop  r3
        push r3
        mov  r2, r9
        add  r2, #46
        mov  r4, #WHITE
        call draw_ending
        ; A bar for 40 to 99.
        ldw  r2, [p5]
        sub  r2, #40
        jgts @some
        mov  r2, #1
@some:  mov  r3, #218
        mulq r2, r2, r3
        mov  r0, r9
        add  r0, #50
        pop  r1
        push r1
        add  r1, #1
        mov  r3, #5
        mov  r4, #COLOR_GREEN
        call draw_box
        pop  r3
        add  r3, #13
        addp p7, #4
        addp p5, #2
        cmpp p5, #team_rates + 6
        jne  @rate
        ; The crest.
        mov  r0, r8
        mov  r1, r9
        add  r1, #CHOICE_WIDE / 2 - 24
        mov  r2, #73
        mov  r3, #384
        jmp  show_crest
; The text number r0 of the list in p1.
@name:  shl  r0, #2
        ext  p0, r0
        addp p0, p1
        ldp  p0, [p0]
        ret
@middle:
        mov  r2, r9
        add  r2, #CHOICE_WIDE / 2
        jmp  draw_centered
role_names: .long word_computer, word_you, word_pad_2
word_computer: .byte "COMPUTER", 0
word_you:      .byte "YOU", 0
word_pad_2:    .byte "SECOND PAD", 0
rate_names: .long word_attack, word_middle, word_defense
word_attack:   .byte "ATT", 0
word_middle:   .byte "MID", 0
word_defense:  .byte "DEF", 0

; In: r0 = a club. Out: p0 = the name of its league. Changes p1.
league_name:
        ext  p0, r0
        mov  r2, #LEAGUE_CLUBS
        div  p0, p0, r2
        shl  r0, #2
        ext  p0, r0
        addp p0, #league_names
        ldp  p0, [p0]
        ret

; Up to five stars. In: r0 = how good a club is. Out: p0 = the text. Changes p1 and r4.
stars_text:
        movp p1, #words
        sub  r0, #50
        mov  r4, #LETTER_STAR
@next:  stb  [p1], r4
        addp p1, #1
        sub  r0, #8
        jgts @next
        mov  r4, #0
        stb  [p1], r4
        movp p0, #words
        ret

; How good a team is in front, in the middle and at the back: the mean of its players there.
; In: p6 = the team. Out: team_rates. Changes everything but p6, r8 and r9.
        .var team_rates, 6
        .var rate_sums, 16            ; for each position the sum and the number
rate_team:
        pushp p7
        pushp p4
        fill_bytes 0, rate_sums, 16
        movp p0, p6
        subp p0, #teams
        shrp p0, #7
        mov  r1, #CLUB_PLAYERS * 2
        mul  p7, r0, r1
        addp p7, #lineups
        mov  r10, #SIDE
@next:  ldw  r0, [p7]
        player_record
        ldb  r4, [p0 + PLAYER_KIND]
        shr  r4, #4
        and  r4, #3
        ldb  r5, [p0 + PLAYER_OVERALL]
        record p1, r4, 2, rate_sums
        ldw  r4, [p1]
        add  r4, r5
        stw  [p1], r4
        ldw  r4, [p1 + 2]
        add  r4, #1
        stw  [p1 + 2], r4
        addp p7, #2
        sub  r10, #1
        jne  @next
        .macro mean position, to
        ldw  r0, [rate_sums + \position * 4]
        ext  p0, r0
        ldw  r4, [rate_sums + \position * 4 + 2]
        div  p0, p0, r4
        stw  [team_rates + \to * 2], r0
        .endm
        mean IS_FORWARD, 0
        mean IS_MIDDLE, 1
        ; The keeper counts with the defense.
        ldw  r0, [rate_sums]
        ldw  r1, [rate_sums + IS_DEFENDER * 4]
        add  r0, r1
        ext  p0, r0
        ldw  r4, [rate_sums + IS_DEFENDER * 4 + 2]
        add  r4, #1
        div  p0, p0, r4
        stw  [team_rates + 4], r0
        popp p4
        popp p7
        ret

choose_clubs:
        call idle_people
        ldw  r0, [choosing]
        cmp  r0, #2
        jeq  choose_match
        ldw  r1, [keys]
        test r1, #PAD_B
        jne  @back
        test r1, #PAD_A | PAD_START
        jne  @next
        test r1, #PAD_UP
        jne  @up
        test r1, #PAD_DOWN
        jne  @down
        test r1, #PAD_LEFT | PAD_RIGHT
        jne  @change
        ret
@up:    ldw  r0, [choice_row]
        sub  r0, #1
        ldw  r1, [choice_own]         ; it is always the pad that plays it
        cmp  r0, r1
        jges @row
        mov  r0, #CHOICE_ROWS - 1
        jmp  @row
@down:  ldw  r0, [choice_row]
        add  r0, #1
        cmp  r0, #CHOICE_ROWS
        jltu @row
        ldw  r0, [choice_own]
@row:   stw  [choice_row], r0
        effect sound_move
        jmp  draw_choice
@back:  effect sound_choose
        ldw  r0, [choosing]
        test r0, r0
        jeq  @title
        sub  r0, #1
        stw  [choosing], r0
        jmp  draw_choice
@title: movp p0, #title_begins
        jmp  go_to
@next:  effect sound_choose
        ldw  r0, [choice_own]
        test r0, r0
        jne  own_chosen
        ldw  r0, [choosing]
        add  r0, #1
        stw  [choosing], r0
        cmp  r0, #2
        jne  draw_choice
        begin_list match_lines, MATCH_LINES, 112, 156, 96
        jmp  draw_choice
@change:
        ; One more or less, around the end.
        ldw  r8, [choice_row]
        shl  r8, #1
        ext  p5, r8
        movp p4, p5
        addp p4, #choice_limits
        ldw  r6, [p4]
        shlp p5, #1
        addp p5, #choice_vars
        ldp  p5, [p5]
        ldw  r2, [choosing]
        shl  r2, #1
        ext  p1, r2
        addp p5, p1
        ldw  r0, [p5]
        ldw  r1, [keys]
        test r1, #PAD_LEFT
        jeq  @more
        sub  r0, #1
        jges @set
        mov  r0, r6
        sub  r0, #1
        jmp  @set
@more:  add  r0, #1
        cmp  r0, r6
        jltu @set
        mov  r0, #0
@set:   stw  [p5], r0
        effect sound_move
        ldw  r0, [choice_row]
        test r0, r0
        jeq  draw_choice
        ldw  r0, [choosing]
        call new_club
        call show_clubs
        jmp  draw_choice

match_lines:
        line word_kick_off, 0, 0
        line word_team, 0, 0
        line word_time, choice_sky, values_sky
        line word_ground, choice_ground, values_ground
MATCH_LINES = 4
word_kick_off: .byte "KICK OFF", 0
word_team:     .byte "TEAM SHEETS", 0
word_time:     .byte "TIME", 0
word_ground:   .byte "GROUND", 0

choose_match:
        ldw  r0, [keys]
        test r0, #PAD_B
        jeq  @list
        effect sound_choose
        mov  r0, #1
        stw  [choosing], r0
        jmp  draw_choice
@list:  call use_list
        push r0
        test r1, r1
        jeq  @same
        ldw  r0, [list_chosen]
        cmp  r0, #2
        jltu @no_light
        call show_clubs
@no_light:
        call draw_choice
@same:  pop  r0
        cmp  r0, #0
        jeq  start_match
        cmp  r0, #1
        jeq  @sheets
        ret
@sheets:
        movp p0, #choice_again
        stp  [sheet_back], p0
        mov  r0, #0
        stw  [sheet_side], r0
        movp p0, #sheet_begins
        jmp  go_to

; Back from the team sheets.
choice_again:
        movp p0, #choose_clubs
        stp  [stage], p0
        begin_list match_lines, MATCH_LINES, 112, 156, 96
        call show_clubs
        jmp  draw_choice

; People who only stand there. Changes everything.
idle_people:
        movp p7, #people
@next:  ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        call move_person
@skip:  addp p7, #PERSON_SIZE
        cmpp p7, #people + PEOPLE * PERSON_SIZE
        jne  @next
        ret

; ---- Team sheets: who plays, where, and how

SHEET_ROWS = 2 + CLUB_PLAYERS         ; the formation and the way to play, then everybody
NO_PICK    = $FFFF
        .var sheet_side, 2
        .var sheet_row, 2
        .var sheet_pick, 2            ; the place that is to be swapped, or NO_PICK
        .var sheet_back, 4            ; the stage after this one
        .var in_match, 2              ; 1 while a match goes on, or waits
MOST_SUBS = 5
tactic_names: .word 5, 0
        .long word_all_back, word_careful, word_balanced, word_forward, word_all_out
word_all_back: .byte "ALL BACK", 0
word_careful:  .byte "CAREFUL", 0
word_balanced: .byte "BALANCED", 0
word_forward:  .byte "ATTACKING", 0
word_all_out:  .byte "ALL OUT", 0
word_formation: .byte "FORMATION", 0
word_style:     .byte "STYLE", 0
word_bench:     .byte "BENCH", 0
word_sheet:     .byte "A  SWAP     L R  OTHER TEAM     B  DONE", 0
word_subs:      .byte "SUBSTITUTIONS LEFT", 0

sheet_begins:
        mov  r0, #0
        stw  [sheet_row], r0
        mov  r0, #NO_PICK
        stw  [sheet_pick], r0
        call draw_sheet
        movp p0, #team_sheet
        stp  [stage], p0
        ret

; Where a row is. In: r0 = its number. Out: r3. Changes r1.
sheet_line:
        mov  r3, r0
        mov  r1, #10
        push r2
        mul  p0, r3, r1
        pop  r2
        mov  r3, r0
        add  r3, #18
        cmp  r3, #18 + 20
        jltu @top
        add  r3, #3
        cmp  r3, #18 + 20 + 3 + 110
        jltu @top
        add  r3, #3                   ; a gap before the bench
@top:   ret

draw_sheet:
        call set_team_colors
        call hide_sprites
        clear_page 0
        box  20, 2, 280, 236, COLOR_DEEP
        ldw  r8, [sheet_side]
        record p6, r8, 7, teams
        mov  r0, #20
        mov  r1, #2
        mov  r2, #4
        mov  r3, #236
        mov  r4, #COLOR_HOME
        add  r4, r8
        call draw_box
        ldw  r0, [p6 + T_CLUB]
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #32
        mov  r3, #6
        mov  r4, #GOLD
        call draw_text
        ; The row, and the one to swap with.
        ldw  r0, [sheet_pick]
        cmp  r0, #NO_PICK
        jeq  @row
        add  r0, #2
        call sheet_line
        mov  r1, r3
        sub  r1, #1
        mov  r0, #26
        mov  r2, #272
        mov  r3, #10
        mov  r4, #COLOR_LINE
        call draw_box
@row:   ldw  r0, [sheet_row]
        call sheet_line
        mov  r1, r3
        sub  r1, #1
        mov  r0, #26
        mov  r2, #272
        mov  r3, #10
        mov  r4, #COLOR_LIGHT
        call draw_box
        text word_formation, 32, 18, GRAY
        ldw  r0, [p6 + T_FORMATION]
        shl  r0, #2
        ext  p0, r0
        addp p0, #formation_names
        ldp  p0, [p0]
        mov  r2, #120
        mov  r3, #18
        mov  r4, #WHITE
        call draw_text
        text word_style, 32, 28, GRAY
        ldw  r0, [p6 + T_TACTIC]
        add  r0, #2
        shl  r0, #2
        ext  p0, r0
        addp p0, #tactic_names + 4
        ldp  p0, [p0]
        mov  r2, #120
        mov  r3, #28
        mov  r4, #WHITE
        call draw_text
        ; Everybody: the number, the position, the name, the breath and how good they are.
        mov  r8, #0
@next:  mov  r0, r8
        add  r0, #2
        call sheet_line
        stw  [sheet_y], r3
        call sheet_player             ; r9 = the place in the squad
        call sheet_state
        mov  r4, #WHITE
        cmp  r0, #GONE
        jne  @here
        mov  r4, #GRAY
@here:  stw  [sheet_ink], r4
        mov  r7, r9
        add  r7, #1
        ext  p0, r7
        call number_text
        mov  r2, #46
        call @write_end
        mov  r0, r9
        player_record
        movp p5, p0
        ldb  r0, [p5 + PLAYER_KIND]
        shr  r0, #4
        and  r0, #3
        shl  r0, #2
        ext  p0, r0
        addp p0, #position_names
        ldp  p0, [p0]
        mov  r2, #54
        call @write
        movp p0, p5
        call player_name
        mov  r2, #76
        call @write
        ldb  r0, [p5 + PLAYER_OVERALL]
        ext  p0, r0
        call number_text
        mov  r2, #210
        call @write_end
        ; Cards and goals.
        call sheet_entry
        movp p5, p0
        ldb  r0, [p5 + SQUAD_CARDS]
        test r0, r0
        jeq  @no_card
        mov  r4, #COLOR_GOLD
        cmp  r0, #1
        jeq  @card
        mov  r4, #COLOR_RED
@card:  ldw  r1, [sheet_y]
        mov  r0, #218
        mov  r2, #5
        mov  r3, #7
        call draw_box
@no_card:
        call sheet_breath
        test r2, r2
        jeq  @out
        shr  r2, #9
        add  r2, #1
        mov  r4, #COLOR_GREEN
        cmp  r2, #24
        jgeu @fresh
        mov  r4, #COLOR_RED
@fresh: mov  r0, #228
        ldw  r1, [sheet_y]
        add  r1, #2
        mov  r3, #3
        call draw_box
        jmp  @drawn
@out:   ; For how many rounds?
        movp p0, #word_out
        mov  r2, #228
        call @write
        push r2
        mov  r0, r9
        player_record
        ldb  r0, [p0 + PLAYER_FORM]
        and  r0, #OUT_ROUNDS
        ext  p0, r0
        call number_text
        pop  r2
        call @write
@drawn: add  r8, #1
        cmp  r8, #CLUB_PLAYERS
        jne  @next
        box  0, FOOT_LINE + 1, SCREEN_WIDTH, 13, COLOR_DEEP
        centered word_sheet, 160, FOOT_LINE + 3, GRAY
        ldw  r0, [in_match]
        test r0, r0
        jeq  @show
        text word_subs, 180, 18, GRAY
        ldw  r1, [p6 + T_SUBS]
        mov  r7, #MOST_SUBS
        sub  r7, r1
        number r7, 276, 18, WHITE
@show:  jmp  turn_page
@write: ldw  r3, [sheet_y]
        ldw  r4, [sheet_ink]
        jmp  draw_text
@write_end:
        ldw  r3, [sheet_y]
        ldw  r4, [sheet_ink]
        jmp  draw_ending
word_out: .byte "OUT ", 0
        .var sheet_y, 2
        .var sheet_ink, 2

; In: r8 = a place on the sheet, p6 = the team. Out: r9 = the place in the squad, p0 = the address of that.
sheet_player:
        ldw  r0, [sheet_side]
        mov  r1, #CLUB_PLAYERS
        mul  p0, r0, r1
        add  r0, r8
        shl  r0, #1
        ext  p0, r0
        addp p0, #lineups
        ldw  r9, [p0]
        ret
; In: r9. Out: p0 = the entry in `squads`.
sheet_entry:
        ldw  r0, [sheet_side]
        mov  r1, #CLUB_PLAYERS
        mul  p0, r0, r1
        add  r0, r9
        record p0, r0, 3, squads
        ret
; How much breath somebody has. In: r9 = the place in the squad, p5 = the entry in `squads`.
; Out: r2, or 0 for who is out. Changes p0 and p1.
sheet_breath:
        ldw  r2, [p5 + SQUAD_BREATH]
        ldw  r0, [in_match]
        test r0, r0
        jne  @done
        mov  r2, #32767
        ; Before a match of the career, the own squad may be tired or hurt.
        ldw  r0, [career_match]
        ldw  r1, [career_kind]
        and  r0, r1
        jeq  @done
        ldw  r0, [sheet_side]
        ldw  r1, [my_side]
        cmp  r0, r1
        jne  @done
        mov  r0, r9
        push r2
        player_record
        pop  r2
        ldb  r4, [p0 + PLAYER_FORM]
        test r4, r4
        jne  @out
        record p0, r9, 0, office + OFFICE_TIRED
        ldb  r4, [p0]
        mov  r5, #160
        mul  p0, r4, r5
        sub  r2, r0
        ret
@out:   mov  r2, #0
@done:  ret

; Out: r0 = SQUAD_STATE, or ON_BENCH before a match, or GONE for who is out.
sheet_state:
        call sheet_entry
        ldb  r2, [p0 + SQUAD_STATE]
        ldb  r3, [p0 + SQUAD_CARDS]
        mov  r0, #GONE
        cmp  r3, #2
        jeq  @match
        mov  r0, r2
@match: ldw  r1, [in_match]
        test r1, r1
        jne  @done
        mov  r0, r9
        player_record
        ldb  r2, [p0 + PLAYER_FORM]
        mov  r0, #ON_BENCH
        test r2, r2
        jeq  @done
        mov  r0, #GONE
@done:  ret

team_sheet:
        call circle_if_free
        ldw  r8, [sheet_side]
        record p6, r8, 7, teams
        ldw  r1, [keys]
        test r1, #PAD_B | PAD_START
        jne  @back
        test r1, #PAD_L | PAD_R
        jne  @other
        test r1, #PAD_UP
        jne  @up
        test r1, #PAD_DOWN
        jne  @down
        test r1, #PAD_A
        jne  @choose
        test r1, #PAD_LEFT | PAD_RIGHT
        jne  @change
        ret
@back:  effect sound_choose
        ldw  r0, [sheet_pick]
        cmp  r0, #NO_PICK
        jeq  @leave
        mov  r0, #NO_PICK             ; first only let go
        stw  [sheet_pick], r0
        jmp  draw_sheet
@leave: ldp  p0, [sheet_back]
        jmp  go_to
@other: ; In a match only of those with a pad.
        effect sound_move
        ldw  r0, [sheet_side]
        xor  r0, #1
        stw  [sheet_side], r0
        mov  r0, #NO_PICK
        stw  [sheet_pick], r0
        jmp  draw_sheet
@up:    ldw  r0, [sheet_row]
        sub  r0, #1
        jges @row
        mov  r0, #SHEET_ROWS - 1
        jmp  @row
@down:  ldw  r0, [sheet_row]
        add  r0, #1
        cmp  r0, #SHEET_ROWS
        jltu @row
        mov  r0, #0
@row:   stw  [sheet_row], r0
        effect sound_move
        jmp  draw_sheet
@change:
        ldw  r0, [sheet_row]
        cmp  r0, #1
        jeq  @tactic
        jgtu @done
        ldw  r0, [p6 + T_FORMATION]
        test r1, #PAD_LEFT
        jeq  @more
        sub  r0, #1
        jges @formation
        mov  r0, #FORMATIONS - 1
        jmp  @formation
@more:  add  r0, #1
        cmp  r0, #FORMATIONS
        jltu @formation
        mov  r0, #0
@formation:
        stw  [p6 + T_FORMATION], r0
        effect sound_move
        ldw  r0, [in_match]
        test r0, r0
        jne  @places
        ldw  r0, [sheet_side]         ; before a match the best eleven for it
        call pick_team
        jmp  draw_sheet
@places:
        ldw  r0, [sheet_side]
        call take_places
        jmp  draw_sheet
@tactic:
        ldw  r0, [p6 + T_TACTIC]
        test r1, #PAD_LEFT
        jeq  @braver
        cmp  r0, #-2
        jeq  @done
        sub  r0, #1
        jmp  @set
@braver:
        cmp  r0, #2
        jeq  @done
        add  r0, #1
@set:   stw  [p6 + T_TACTIC], r0
        effect sound_move
        jmp  draw_sheet
@choose:
        ldw  r8, [sheet_row]
        sub  r8, #2
        jlts @done
        ldw  r9, [sheet_pick]
        cmp  r9, #NO_PICK
        jne  @swap
        push r8
        call sheet_player
        call sheet_state
        pop  r8
        cmp  r0, #GONE                ; nothing to do with them
        jeq  @no
        effect sound_choose
        stw  [sheet_pick], r8
        jmp  draw_sheet
@swap:  call swap_players
        jne  @no
        effect sound_choose
        mov  r0, #NO_PICK
        stw  [sheet_pick], r0
        jmp  draw_sheet
@no:    effect sound_move
@done:  ret

; Swap two places of the sheet. In: r8 and r9 = the places, p6 = the team, sheet_side.
; Out: Z is set if they could be. Changes everything but p6.
swap_players:
        cmp  r8, r9
        jeq  @done
        jltu @order
        mov  r0, r8
        mov  r8, r9
        mov  r9, r0
@order: stw  [swap_first], r8         ; the one nearer to the front
        stw  [swap_second], r9
        push r9
        call sheet_player
        call sheet_state
        pop  r9
        cmp  r0, #GONE
        jeq  @no
        mov  r8, r9
        call sheet_player
        call sheet_state
        cmp  r0, #GONE
        jeq  @no
        ldw  r0, [in_match]
        test r0, r0
        jeq  @only
        ldw  r8, [swap_second]
        cmp  r8, #SIDE
        jltu @only
        ldw  r8, [swap_first]
        cmp  r8, #SIDE
        jgeu @only
        ; A substitution.
        ldw  r0, [p6 + T_SUBS]
        cmp  r0, #MOST_SUBS
        jgeu @no
        add  r0, #1
        stw  [p6 + T_SUBS], r0
        call sheet_player
        call sheet_entry
        mov  r2, #GONE
        stb  [p0 + SQUAD_STATE], r2
@only:  ldw  r8, [swap_first]
        call sheet_player
        pushp p0
        push r9
        ldw  r8, [swap_second]
        call sheet_player
        pop  r2                       ; whoever was first
        stw  [p0], r2
        popp p0
        stw  [p0], r9
        ldw  r0, [in_match]
        test r0, r0
        jeq  @yes
        ; Those on the pitch become somebody else at once.
        ldw  r8, [swap_first]
        call @send
        ldw  r8, [swap_second]
        call @send
@yes:   cmp  r0, r0
@done:  ret
@no:    mov  r0, #1
        test r0, r0
        ret
@send:  cmp  r8, #SIDE
        jgeu @bench
        call sheet_player
        ldw  r0, [sheet_side]
        mov  r1, #SIDE
        mul  p0, r0, r1
        add  r0, r8
        person_at p7, r0
        pushp p6
        mov  r0, r9
        call send_player
        popp p6
@bench: ret
        .var swap_first, 2
        .var swap_second, 2

; ---- The match, its pause and its end

start_match:
        call save_settings
        ; Who plays which side?
        mov  r8, #0
@side:  record p6, r8, 7, teams
        mov  r0, r8
        shl  r0, #1
        ext  p0, r0
        addp p0, #choice_role
        ldw  r2, [p0]
        movp p0, #0
        cmp  r2, #ROLE_CONSOLE
        jeq  @pad
        movp p0, #PORT1
        cmp  r2, #ROLE_PAD_1
        jeq  @pad
        movp p0, #PORT2
@pad:   stp  [p6 + T_PAD], p0
        add  r8, #1
        cmp  r8, #2
        jne  @side
        movp p0, #choosing_begins
        stp  [match_back], p0
        stp  [match_left], p0
        ldw  r0, [choice_sky]
        ldw  r1, [choice_ground]
        .var match_back, 4            ; the stage after a match, and after one that was left early
        .var match_left, 4
; The two teams come out. In: r0 = the sky, r1 = 0 for a small ground. Changes everything.
enter_match:
        stw  [ground_large], r1
        push r0
        push r1
        mov  r0, #1
        stw  [with_people], r0
        movp p0, #0
        call play_tune
        pop  r1
        pop  r0
        call begin_match
        mov  r0, #1
        stw  [in_match], r0
        call begin_crowd
        call set_team_colors
        call clear_hud
        movp p0, #playing
        stp  [stage], p0
        go_phase PHASE_INTRO
        jmp  draw_intro

playing:
        ; Pause? This comes first, because START also ends the introduction.
        ldw  r0, [phase]
        cmp  r0, #PHASE_READY
        jgtu @goes_on
        ldw  r0, [keys]
        test r0, #PAD_START
        jeq  @goes_on
        effect sound_choose
        movp p0, #pause_begins
        jmp  go_to
@goes_on:
        call match_frame
        call keep_frame
        call crowd_frame
        jmp  direct_camera

pause_lines:
        line word_go_on, 0, 0
        line word_team, 0, 0
        line word_settings, 0, 0
        line word_leave, 0, 0
PAUSE_LINES = 4
word_go_on: .byte "GO ON", 0
word_leave: .byte "LEAVE THE MATCH", 0
word_pause: .byte "PAUSE", 0

pause_begins:
        begin_list pause_lines, PAUSE_LINES, 95, 100, 130
        call draw_pause
        movp p0, #pause
        stp  [stage], p0
        ret
draw_pause:
        call hide_sprites
        clear_page 0
        box  80, 60, 160, 112, COLOR_DEEP
        box  80, 60, 160, 2, COLOR_GOLD
        large word_pause, 160, 72, WHITE
        call draw_list
        jmp  turn_page
pause:  call use_list
        push r0
        test r1, r1
        jeq  @same
        call draw_pause
@same:  pop  r0
        ldw  r1, [keys]
        test r1, #PAD_B
        jne  @go_on
        cmp  r0, #NOBODY
        jeq  @done
        cmp  r0, #1
        jeq  @sheet
        cmp  r0, #2
        jeq  @settings
        cmp  r0, #3
        jeq  @leave
@go_on: call clear_hud
        movp p0, #playing
        stp  [stage], p0
        ret
@leave: call end_match
        ldp  p0, [match_left]
        jmp  go_to
@sheet: movp p0, #pause_begins
        stp  [sheet_back], p0
        ; The one with the pad first.
        mov  r2, #0
        ldp  p0, [teams + T_PAD]
        cmpp p0, #0
        jne  @side
        mov  r2, #1
@side:  stw  [sheet_side], r2
        movp p0, #sheet_begins
        jmp  go_to
@settings:
        movp p0, #pause_begins
        stp  [settings_back], p0
        movp p0, #settings_begin
        jmp  go_to
@done:  ret

end_match:
        mov  r0, #0
        stw  [in_match], r0
        call end_crowd
        movp p0, #title_song
        jmp  play_tune

; ---- Before the kick-off: the camera comes down, and the clubs are named

INTRO_FRAMES = 330
draw_intro:
        clear_page 0
        box  30, 150, 260, 46, COLOR_PANEL
        box  30, 196, 130, 4, COLOR_HOME
        box  160, 196, 130, 4, COLOR_AWAY
        ldw  r0, [teams + T_CLUB]
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #72
        mov  r3, #157
        mov  r4, #WHITE
        call draw_text
        ldw  r0, [teams + T_SIZE + T_CLUB]
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #248
        mov  r3, #179
        mov  r4, #WHITE
        call draw_ending
        ldw  r0, [teams + T_CLUB]
        call league_name
        mov  r2, #160
        mov  r3, #168
        mov  r4, #GRAY
        call draw_centered
        mov  r0, #0
        mov  r1, #35
        mov  r2, #156
        mov  r3, #256
        call show_crest
        mov  r0, #1
        mov  r1, #253
        mov  r2, #156
        mov  r3, #256
        call show_crest
        jmp  turn_page

introduce:
        call idle_people
        ldw  r0, [phase_time]
        cmp  r0, #INTRO_FRAMES
        jgeu @over
        cmp  r0, #20
        jltu @done
        call pressed_any
        jeq  @done
@over:  call clear_hud
        effect sound_whistle
        jmp  cut_restart
@done:  ret

; From high up behind a goal down to the side of the pitch.
intro_camera:
        ldw  r4, [phase_time]
        ext  p1, r4
        itof p1, p1
        divf p1, #INTRO_FRAMES        ; 0 to 1
        movf p2, #1
        subf p2, p1
        mulf p2, p2                   ; 1 to 0, slower and slower
        movp p0, p2
        mulf p0, #22
        addf p0, #44
        stp  [look_want + LOOK_FAR], p0
        movp p0, p2
        mulf p0, #-150
        addf p0, #460
        stp  [look_want + LOOK_ZOOM], p0
        movf p0, #0
        stp  [look_want + LOOK_X], p0
        stp  [look_want + LOOK_Z], p0
        movf p0, #1
        stp  [look_want + LOOK_Y], p0
        mulf p2, #-20000
        ftoi p0, p2
        stw  [look_want + LOOK_TURN], r0
        mov  r0, #$F400
        stw  [look_want + LOOK_PITCH], r0
        movf p0, #1
        stp  [look_ease], p0
        ret

; ---- The pages after each half: the goals and the numbers

        .var page_drawn, 2            ; 1 once the page of this phase is there
        .var restart_page, 2
half_time:
        mov  r0, #0
        call move_all
        call after_half
        jeq  @done
        ; The sides change ends.
        ldp  p0, [teams + T_WAY]
        ldp  p1, [teams + T_SIZE + T_WAY]
        stp  [teams + T_WAY], p1
        stp  [teams + T_SIZE + T_WAY], p0
        ldw  r0, [match_half]
        add  r0, #1
        stw  [match_half], r0
        call clear_hud
        call rest_people
        jmp  begin_half
@done:  ret

full_time:
        mov  r0, #0
        call move_all
        call after_half
        jeq  @done
        call end_match
        ldp  p0, [match_back]
        jmp  go_to
@done:  ret

; Fifteen minutes give some breath back. Changes p0 and p1.
rest_people:
        movp p0, #squads
@next:  ldw  r2, [p0 + SQUAD_BREATH]
        add  r2, #4000
        cmp  r2, #32767
        jleu @set
        mov  r2, #32767
@set:   stw  [p0 + SQUAD_BREATH], r2
        addp p0, #SQUAD_SIZE
        cmpp p0, #squads + 2 * CLUB_PLAYERS * SQUAD_SIZE
        jne  @next
        movp p7, #people
@person:
        call squad_entry
        ldw  r2, [p0 + SQUAD_BREATH]
        stw  [p7 + P_BREATH], r2
        addp p7, #PERSON_SIZE
        cmpp p7, #people + PLAYERS * PERSON_SIZE
        jne  @person
        ret

; Show the page after a moment. Out: Z is clear when A or START was pressed on it. Changes everything.
after_half:
        ldw  r0, [phase_time]
        cmp  r0, #70
        jltu @no
        jne  @there
        call clear_hud
        call draw_numbers
@there: ldw  r0, [phase_time]
        cmp  r0, #90
        jltu @no
        ldw  r0, [keys]
        test r0, #PAD_A | PAD_START
        jeq  @both
        effect sound_choose
        mov  r0, #1
        test r0, r0
        ret
@both:  ; With only the console playing, nobody may be there to press it.
        ldp  p0, [teams + T_PAD]
        ldp  p1, [teams + T_SIZE + T_PAD]
        addp p0, p1
        cmpp p0, #0
        jne  @no
        ldw  r0, [phase_time]
        cmp  r0, #600
        jltu @no
        mov  r0, #1
        test r0, r0
        ret
@no:    cmp  r0, r0
        ret

word_half_time: .byte "HALF TIME", 0
word_full_time: .byte "FULL TIME", 0
word_go:        .byte "A  GO ON", 0

NUMBERS_TOP = 124
        ; A line of numbers: the first team's, what it is, and the second one's.
        .macro numbers_line words, field, line
        ldw  r7, [teams + \field]
        number r7, 96, \line, WHITE
        ldw  r7, [teams + T_SIZE + \field]
        ext  p0, r7
        call number_text
        mov  r2, #224
        mov  r3, #\line
        mov  r4, #WHITE
        call draw_text
        centered \words, 160, \line, GRAY
        .endm

draw_numbers:
        clear_page 0
        box  24, 14, 272, 208, COLOR_DEEP
        box  24, 14, 136, 4, COLOR_HOME
        box  160, 14, 136, 4, COLOR_AWAY
        ldw  r0, [phase]
        cmp  r0, #PHASE_FULL
        jeq  @full
        centered word_half_time, 160, 22, GOLD
        jmp  @names
@full:  centered word_full_time, 160, 22, GOLD
@names: ldw  r0, [teams + T_CLUB]
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #76
        mov  r3, #70
        mov  r4, #WHITE
        call draw_centered
        ldw  r0, [teams + T_SIZE + T_CLUB]
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #244
        mov  r3, #70
        mov  r4, #WHITE
        call draw_centered
        ldw  r0, [teams + T_SCORE]
        ext  p0, r0
        call number_text
        mov  r2, #138
        mov  r3, #42
        mov  r4, #WHITE
        call draw_large_centered
        ldw  r0, [teams + T_SIZE + T_SCORE]
        ext  p0, r0
        call number_text
        mov  r2, #182
        mov  r3, #42
        mov  r4, #WHITE
        call draw_large_centered
        large dash, 160, 42, GOLD
        call draw_goals_list
        box  40, NUMBERS_TOP - 6, 240, 1, COLOR_LINE
        ; Who had the ball how much, in hundredths.
        ldp  p0, [teams + T_BALL]
        ldp  p1, [teams + T_SIZE + T_BALL]
        addp p1, p0
        addp p1, #1
        itof p0, p0
        itof p1, p1
        divf p0, p1
        mulf p0, #100
        addf p0, #0.5
        ftoi p0, p0
        mov  r8, r0
        number r8, 96, NUMBERS_TOP, WHITE
        mov  r7, #100
        sub  r7, r8
        ext  p0, r7
        call number_text
        mov  r2, #224
        mov  r3, #NUMBERS_TOP
        mov  r4, #WHITE
        call draw_text
        centered word_ball, 160, NUMBERS_TOP, GRAY
        numbers_line word_shots, T_SHOTS, NUMBERS_TOP + 11
        numbers_line word_on_target, T_ON_TARGET, NUMBERS_TOP + 22
        numbers_line word_corners, T_CORNERS, NUMBERS_TOP + 33
        numbers_line word_fouls_made, T_FOULS, NUMBERS_TOP + 44
        numbers_line word_offsides, T_OFFSIDES, NUMBERS_TOP + 55
        numbers_line word_yellows, T_YELLOWS, NUMBERS_TOP + 66
        numbers_line word_reds, T_REDS, NUMBERS_TOP + 77
        centered word_go, 160, 211, WHITE
        mov  r0, #0
        mov  r1, #60
        mov  r2, #34
        mov  r3, #256
        call show_crest
        mov  r0, #1
        mov  r1, #228
        mov  r2, #34
        mov  r3, #256
        call show_crest
        jmp  turn_page
word_ball:       .byte "BALL %", 0
word_shots:      .byte "SHOTS", 0
word_on_target:  .byte "ON TARGET", 0
word_corners:    .byte "CORNERS", 0
word_fouls_made: .byte "FOULS", 0
word_yellows:    .byte "YELLOW CARDS", 0
word_reds:       .byte "RED CARDS", 0

; Who scored, and when: up to four for each team. Changes everything.
draw_goals_list:
        movp p4, #goals_seen
        mov  r12, #0
        mov  r0, #0
        stw  [goals_left], r0
        stw  [goals_left + 2], r0
@next:  ldw  r0, [goal_count]
        cmp  r12, r0
        jeq  @done
        ldb  r0, [p4 + GOAL_SIDE]
        mov  r13, r0
        shl  r0, #1
        ext  p1, r0
        addp p1, #goals_left
        ldw  r1, [p1]
        cmp  r1, #4
        jgeu @skip
        mov  r0, r1
        add  r0, #1
        stw  [p1], r0
        mov  r0, #9
        push r2
        mul  p0, r1, r0
        pop  r2
        add  r0, #82
        stw  [sheet_y], r0
        ; An own goal is by somebody of the other team.
        ldb  r0, [p4 + GOAL_SQUAD]
        mov  r5, r13
        test r0, #128
        jeq  @theirs
        xor  r5, #1
        and  r0, #127
@theirs:
        pushp p6
        record p6, r5, 7, teams
        player_record
        popp p6
        call player_name
        ; "Name 12'", with (og) if it is one.
        movp p0, p1
        movp p1, #words
        call add_text
        mov  r4, #' '
        stb  [p1], r4
        addp p1, #1
        pushp p1
        ldw  r0, [p4 + GOAL_MINUTE]
        ext  p0, r0
        call number_text
        popp p1
        call add_text
        movp p0, #word_minute
        call add_text
        ldb  r0, [p4 + GOAL_SQUAD]
        test r0, #128
        jeq  @write
        movp p0, #word_og
        call add_text
@write: movp p0, #words
        mov  r2, #76
        test r13, r13
        jeq  @left
        mov  r2, #244
@left:  ldw  r3, [sheet_y]
        mov  r4, #GRAY
        call draw_centered
@skip:  addp p4, #4
        add  r12, #1
        jmp  @next
@done:  ret
        .var goals_left, 4
word_og: .byte " (OG)", 0
