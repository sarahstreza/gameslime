; What lies over the picture during a match: the score, the radar, names, power and news.
;
; It is drawn right after the frame begins, before the screen shows any of it, and only where it changed.

; ---- News: a line that says why the referee whistled

NEWS_OFFSIDE = 1
NEWS_FOUL    = 2
NEWS_PENALTY = 3
NEWS_YELLOW  = 4
NEWS_RED     = 5
NEWS_ADDED   = 6
        .var news, 2
        .var news_time, 2             ; frames that it is still shown
news_texts: .long 0, news_offside, news_foul, news_penalty, news_yellow, news_red, news_added
news_offside: .byte "OFFSIDE", 0
news_foul:    .byte "FREE KICK", 0
news_penalty: .byte "PENALTY!", 0
news_yellow:  .byte "YELLOW CARD", 0
news_red:     .byte "RED CARD", 0
news_added:   .byte "MORE TIME: ", 0

; In: r0 = one of them. Changes r0.
tell_news:
        stw  [news], r0
        mov  r0, #130
        stw  [news_time], r0
        ret

; ---- Goals, for the page after a half

GOALS_KEPT = 16
GOAL_SIDE   = 0                       ; the team that got it
GOAL_SQUAD  = 1                       ; whose it was, plus 128 for an own goal
GOAL_MINUTE = 2
        .var goals_seen, GOALS_KEPT * 4
        .var goal_count, 2

; Changes everything but r8 and r9.
remember_goal:
        call this_minute
        mov  r4, r0
        ldw  r0, [goal_count]
        cmp  r0, #GOALS_KEPT
        jgeu @done
        record p1, r0, 2, goals_seen
        ldw  r0, [goal_count]
        add  r0, #1
        stw  [goal_count], r0
        ldw  r0, [goal_side]
        stb  [p1 + GOAL_SIDE], r0
        ldw  r0, [scorer_squad]
        ldw  r5, [own_goal]
        test r5, r5
        jeq  @theirs
        or   r0, #128
@theirs:
        stb  [p1 + GOAL_SQUAD], r0
        stw  [p1 + GOAL_MINUTE], r4
@done:  ret

; ---- What is drawn

        .var hud_shown, 2             ; 1 while the score and so on are on the page
        .var hud_second, 2            ; what the score bar shows: the second, and the two scores together
        .var hud_score, 2
        .var hud_added, 2
        .var hud_person, 4            ; for each team the player who is shown, and with how much breath,
        .var hud_breath, 4
        .var hud_power, 4             ; and how long a button has been held
        .var hud_news, 2              ; the news on the page, or 0
        .var hud_goal, 2              ; 1 while the page has the word for a goal, 2 for a replay

NOT_SHOWN = $FFFF

; Everything has to be drawn anew. Changes everything.
clear_hud:
        call draw_on_shown
        clear_page 0
        mov  r0, #NOT_SHOWN
        stw  [hud_second], r0
        stw  [hud_score], r0
        stw  [hud_added], r0
        stw  [hud_person], r0
        stw  [hud_person + 2], r0
        mov  r0, #0
        stw  [hud_news], r0
        stw  [hud_goal], r0
        stw  [hud_shown], r0
        jmp  hide_sprites

; Once a frame, right after vsync. Changes everything.
draw_hud:
        call draw_on_shown
        ldw  r0, [phase]
        cmp  r0, #PHASE_REPLAY
        jeq  replay_hud
        cmp  r0, #PHASE_GOAL
        jeq  goal_hud
        cmp  r0, #PHASE_GOAL
        jgtu @done                    ; other phases have pages of their own
        ldw  r0, [hud_goal]
        test r0, r0
        jeq  @play
        call clear_hud
@play:  mov  r0, #1
        stw  [hud_shown], r0
        call draw_score
        call draw_news
        mov  r0, #0
        call draw_person_panel
        mov  r0, #1
        call draw_person_panel
        jmp  draw_radar
@done:  ret

; ---- The score

draw_score:
        ldp  p0, [match_clock]
        ftoi p0, p0
        ldw  r2, [hud_second]
        ldw  r1, [teams + T_SCORE]
        shl  r1, #8
        ldw  r3, [teams + T_SIZE + T_SCORE]
        or   r1, r3
        ldw  r3, [hud_score]
        cmp  r1, r3
        jne  @all
        cmp  r0, r2
        jeq  @done
        stw  [hud_second], r0
        jmp  @time
@all:   stw  [hud_second], r0
        stw  [hud_score], r1
        ; [color] ABC  1-0  XYZ [color]  12:34
        box  8, 8, 4, 13, COLOR_HOME
        box  12, 8, 30, 13, COLOR_PANEL
        box  42, 8, 34, 13, COLOR_WHITE
        box  76, 8, 30, 13, COLOR_PANEL
        box  106, 8, 4, 13, COLOR_AWAY
        ldw  r0, [teams + T_CLUB]
        call club_record
        addp p0, #CLUB_SHORT
        mov  r2, #27
        mov  r3, #10
        mov  r4, #WHITE
        call draw_centered
        ldw  r0, [teams + T_SIZE + T_CLUB]
        call club_record
        addp p0, #CLUB_SHORT
        mov  r2, #91
        mov  r3, #10
        mov  r4, #WHITE
        call draw_centered
        ldw  r7, [teams + T_SCORE]
        number r7, 55, 10, INK
        text dash, 57, 10, INK
        ldw  r7, [teams + T_SIZE + T_SCORE]
        ext  p0, r7
        call number_text
        mov  r2, #64
        mov  r3, #10
        mov  r4, #INK
        call draw_text
@time:  box  111, 8, 34, 13, COLOR_INK
        call clock_text
        mov  r2, #128
        mov  r3, #10
        mov  r4, #WHITE
        call draw_centered
        ; How much is added, once that has been said.
        ldp  p1, [match_clock]
        mov  r0, #0
        cmpf p1, #HALF_SECONDS - 60
        jlts @not_yet
        ldw  r0, [added_time]
@not_yet:
        ldw  r1, [hud_added]
        cmp  r0, r1
        jeq  @done
        stw  [hud_added], r0
        test r0, r0
        jne  @added
        box  146, 8, 18, 13, 0
        ret
@added: box  146, 8, 18, 13, COLOR_GOLD
        text plus, 149, 10, INK
        ldw  r0, [added_time]
        push r2
        ext  p0, r0
        call number_text
        pop  r2
        mov  r3, #10
        mov  r4, #INK
        jmp  draw_text
@done:  ret
dash:   .byte "-", 0
plus:   .byte "+", 0

; The time of the match as a text like 12:34. Out: p0. Changes p1 to p3.
clock_text:
        ldp  p0, [match_clock]
        ftoi p0, p0
        ldw  r2, [match_half]
        shl  r2, #1
        ext  p1, r2
        addp p1, #half_starts
        ldw  r2, [p1]
        add  r0, r2
        ext  p0, r0
        mov  r4, #60
        mod  r5, p0, r4               ; the seconds
        div  p0, p0, r4
        push r5
        call number_text
        movp p1, #words
        call add_text
        mov  r4, #':'
        stb  [p1], r4
        pop  r5
        ext  p0, r5
        mov  r4, #10
        mod  r5, p0, r4
        div  p0, p0, r4
        add  r0, #'0'
        stb  [p1 + 1], r0
        add  r5, #'0'
        stb  [p1 + 2], r5
        mov  r4, #0
        stb  [p1 + 3], r4
        movp p0, #words
        ret
half_starts: .word 0, 45 * 60, 90 * 60, 105 * 60

; In: r0 = a club's number. Out: p0 = its record. Changes r2.
club_record:
        mov  r2, #CLUB_SIZE
        mul  p0, r0, r2
        addp p0, #clubs
        ret

; ---- News

draw_news:
        ldw  r0, [news_time]
        test r0, r0
        jeq  @none
        sub  r0, #1
        stw  [news_time], r0
        ldw  r0, [news]
        ldw  r1, [hud_news]
        cmp  r0, r1
        jeq  @done
        stw  [hud_news], r0
        box  88, 34, 144, 24, 0
        box  90, 34, 140, 13, COLOR_PANEL
        ldw  r0, [news]
        mov  r4, #COLOR_LIGHT
        cmp  r0, #NEWS_YELLOW
        jne  @not_yellow
        mov  r4, #COLOR_GOLD
@not_yellow:
        cmp  r0, #NEWS_RED
        jne  @not_red
        mov  r4, #COLOR_RED
@not_red:
        mov  r0, #90
        mov  r1, #34
        mov  r2, #6
        mov  r3, #13
        call draw_box
        ldw  r0, [news]
        shl  r0, #2
        ext  p0, r0
        addp p0, #news_texts
        ldp  p0, [p0]
        mov  r2, #163
        mov  r3, #36
        mov  r4, #WHITE
        call draw_centered
        ; And whose card it is.
        ldw  r0, [news]
        cmp  r0, #NEWS_YELLOW
        jeq  @card
        cmp  r0, #NEWS_RED
        jne  @done
@card:  box  90, 47, 140, 11, COLOR_INK
        ldw  r0, [card_person]
        person_at p7, r0
        call person_name
        mov  r2, #163
        mov  r3, #48
        mov  r4, #WHITE
        jmp  draw_centered
@none:  ldw  r0, [hud_news]
        test r0, r0
        jeq  @done
        mov  r0, #0
        stw  [hud_news], r0
        box  88, 34, 144, 24, 0
@done:  ret

; ---- The player with the pad, or with the ball

PANEL_WIDE = 84

; In: r0 = the team.
draw_person_panel:
        mov  r9, r0
        record p6, r0, 7, teams
        mov  r0, r9
        shl  r0, #1
        ext  p5, r0                   ; where the words of this team are
        ldp  p0, [p6 + T_PAD]
        cmpp p0, #0
        jeq  @owner
        ldw  r8, [p6 + T_CONTROL]
        jmp  @known
@owner: ldw  r8, [ball_owner]
        cmp  r8, #PLAYERS
        jgeu @done                    ; whoever is shown stays
        person_at p7, r8
        ldw  r0, [p7 + P_TEAM]
        cmp  r0, r9
        jne  @done
@known: person_at p7, r8
        movp p0, p5
        addp p0, #hud_person
        ldw  r1, [p0]                 ; (that is half of p0)
        cmp  r1, r8
        jeq  @same
        movp p0, p5
        addp p0, #hud_person
        stw  [p0], r8
        ; The box with the name.
        mov  r0, #NOT_SHOWN
        movp p2, p5
        addp p2, #hud_breath
        stw  [p2], r0
        movp p2, p5
        addp p2, #hud_power
        stw  [p2], r0
        call @left
        mov  r1, #217
        mov  r2, #PANEL_WIDE
        mov  r3, #12
        mov  r4, #COLOR_PANEL
        call draw_box
        call @left
        mov  r1, #217
        mov  r2, #3
        mov  r3, #15
        mov  r4, #COLOR_HOME
        add  r4, r9
        call draw_box
        ldw  r0, [p7 + P_SHIRT]
        ext  p0, r0
        call number_text
        call @column
        add  r2, #17
        mov  r3, #219
        mov  r4, #GOLD
        call draw_ending
        call person_name
        movp p0, p1
        call @column
        add  r2, #21
        mov  r3, #219
        mov  r4, #WHITE
        call draw_text
@same:  ; The breath, as a line below.
        ldw  r0, [p7 + P_BREATH]
        shr  r0, #9                   ; 0 to 63
        movp p2, p5
        addp p2, #hud_breath
        ldw  r6, [p2]
        cmp  r0, r6
        jeq  @power
        stw  [p2], r0
        push r0
        call @left
        add  r0, #3
        mov  r1, #229
        mov  r2, #PANEL_WIDE - 3
        mov  r3, #3
        mov  r4, #COLOR_INK
        call draw_box
        pop  r2
        push r2
        add  r2, #16
        mov  r4, #COLOR_GREEN
        cmp  r2, #40
        jgeu @fresh
        mov  r4, #COLOR_RED
@fresh: call @left
        add  r0, #3
        mov  r1, #229
        mov  r3, #2
        call draw_box
        pop  r2
@power: ; How long a button was held: above.
        ldp  p0, [p6 + T_PAD]
        cmpp p0, #0
        jeq  @done
        ldw  r8, [p6 + T_WISH_TIME]
        ldw  r0, [p6 + T_WISH]
        cmp  r0, #WISH_NONE
        jne  @held
        mov  r8, #0
@held:  movp p2, p5
        addp p2, #hud_power
        ldw  r6, [p2]
        cmp  r8, r6
        jeq  @done
        stw  [p2], r8
        call @left
        mov  r1, #211
        mov  r2, #PANEL_WIDE
        mov  r3, #5
        mov  r4, #0
        test r8, r8
        jeq  draw_box
        mov  r4, #COLOR_INK
        call draw_box
        mov  r2, r8
        shl  r2, #1
        cmp  r2, #PANEL_WIDE - 2
        jleu @inside
        mov  r2, #PANEL_WIDE - 2
@inside:
        mov  r4, #COLOR_GREEN
        cmp  r8, #16
        jltu @color
        mov  r4, #COLOR_GOLD
        cmp  r8, #30
        jltu @color
        mov  r4, #COLOR_RED
@color: call @left
        add  r0, #1
        mov  r1, #212
        mov  r3, #3
        jmp  draw_box
@done:  ret
; Out: r0, or r2, = the left end of the box.
@left:  mov  r0, #8
        test r9, r9
        jeq  @there
        mov  r0, #SCREEN_WIDTH - 8 - PANEL_WIDE
@there: ret
@column:
        mov  r2, #8
        test r9, r9
        jeq  @there
        mov  r2, #SCREEN_WIDTH - 8 - PANEL_WIDE
        ret

; ---- The radar: the whole pitch, 0.7 pixels for a meter

RADAR_X    = 122
RADAR_Y    = 184
RADAR_WIDE = 77
RADAR_TALL = 50
        .var radar_page, RADAR_WIDE * RADAR_TALL + 1
        .var radar_pitch, RADAR_WIDE * RADAR_TALL + 1
        .var radar_copy, COPY_RECORD_SIZE
        .var radar_there, 2

; r1 rows of r0 pixels in the color r4 from p1 on.
radar_box:
        mov  r6, r0
        mov  r5, r1
@row:   movp p0, p1
        mov  r7, r6
@pixel: stb  [p0], r4
        addp p0, #1
        sub  r7, #1
        jne  @pixel
        addp p1, #RADAR_WIDE
        sub  r5, #1
        jne  @row
        ret

; Draw the lines of the pitch, once. Changes p0 to p3.
make_radar:
        fill_bytes 0, radar_pitch, RADAR_WIDE * RADAR_TALL
        .macro radar_line x, y, wide, tall
        movp p1, #radar_pitch + (\y) * RADAR_WIDE + (\x)
        mov  r0, #\wide
        mov  r1, #\tall
        call radar_box
        .endm
        mov  r4, #COLOR_WHITE
        radar_line 0, 0, RADAR_WIDE, 1
        radar_line 0, RADAR_TALL - 1, RADAR_WIDE, 1
        radar_line 0, 1, 1, RADAR_TALL - 2
        radar_line RADAR_WIDE - 1, 1, 1, RADAR_TALL - 2
        radar_line RADAR_WIDE / 2, 1, 1, RADAR_TALL - 2
        radar_line 1, 10, 12, 1
        radar_line 1, 39, 12, 1
        radar_line 12, 11, 1, 28
        radar_line RADAR_WIDE - 13, 10, 12, 1
        radar_line RADAR_WIDE - 13, 39, 12, 1
        radar_line RADAR_WIDE - 13, 11, 1, 28
        ret

; It is put together in memory, and then copied to the page at once.
draw_radar:
        ldw  r0, [set_radar]
        test r0, r0
        jne  @on
        ldw  r0, [radar_there]
        test r0, r0
        jeq  @off
        mov  r0, #0
        stw  [radar_there], r0
        box  RADAR_X, RADAR_Y, RADAR_WIDE, RADAR_TALL, 0
@off:   ret
@on:    stw  [radar_there], r0
        push r8
        copy_bytes radar_pitch, radar_page, RADAR_WIDE * RADAR_TALL
        ; Everybody.
        movp p7, #people
        mov  r8, #PLAYERS
@next:  ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @skip
        push r8
        ldp  p4, [p7 + P_X]
        ldp  p5, [p7 + P_Z]
        call @place
        ldw  r4, [p7 + P_TEAM]
        add  r4, #COLOR_HOME
        call @dot
        pop  r8
@skip:  addp p7, #PERSON_SIZE
        sub  r8, #1
        jne  @next
        ; Whoever has a pad stands out.
        movp p6, #teams
@pads:  ldp  p0, [p6 + T_PAD]
        cmpp p0, #0
        jeq  @no_pad
        ldw  r0, [p6 + T_CONTROL]
        person_at p7, r0
        ldp  p4, [p7 + P_X]
        ldp  p5, [p7 + P_Z]
        call @place
        mov  r4, #COLOR_GOLD
        call @dot
@no_pad:
        addp p6, #T_SIZE
        cmpp p6, #teams + 2 * T_SIZE
        jne  @pads
        ldp  p4, [ball_x]
        ldp  p5, [ball_z]
        call @place
        mov  r4, #COLOR_WHITE
        call @dot
        pop  r8
        ; Onto the page.
        movp p0, #radar_page
        stp  [radar_copy + COPY_FROM], p0
        ldp  p0, [page]
        addp p0, #RADAR_Y * SCREEN_WIDTH + RADAR_X
        stp  [radar_copy + COPY_TO], p0
        movp p0, #RADAR_WIDE
        stp  [radar_copy + COPY_COUNT], p0
        mov  r0, #RADAR_TALL
        stw  [radar_copy + COPY_ROWS], r0
        mov  r0, #RADAR_WIDE
        stw  [radar_copy + COPY_FROM_STRIDE], r0
        mov  r0, #SCREEN_WIDTH
        stw  [radar_copy + COPY_TO_STRIDE], r0
        mov  r0, #0
        stw  [radar_copy + COPY_MODE], r0
        movp p0, #radar_copy
        stp  [COPY], p0
        ret
; Where p4 and p5 are on the radar. Out: p1 = the address there. Changes everything up to p5.
@place: limit p4, -53.0, 53.0
        limit p5, -34.5, 34.5
        mulf p4, #0.7
        addf p4, #RADAR_WIDE / 2 - 0.5
        mulf p5, #-0.68
        addf p5, #RADAR_TALL / 2 - 0.5
        ftoi p0, p4
        ftoi p1, p5
        mov  r4, #RADAR_WIDE
        mul  p1, r2, r4
        addp p1, p0
        addp p1, #radar_page
        ret
; Two by two pixels in the color r4.
@dot:   stb  [p1], r4
        stb  [p1 + 1], r4
        stb  [p1 + RADAR_WIDE], r4
        stb  [p1 + RADAR_WIDE + 1], r4
        ret

; ---- After a goal

goal_hud:
        ldw  r0, [hud_goal]
        test r0, r0
        jne  @done
        ldw  r0, [phase_time]
        cmp  r0, #16
        jltu @done
        call clear_hud
        mov  r0, #1
        stw  [hud_goal], r0
        call draw_score
        large word_goal, 162, 42, INK
        large word_goal, 160, 40, GOLD
        ; The crest, whose goal it was, and when.
        box  60, 192, 200, 32, COLOR_PANEL
        box  60, 224, 200, 3, COLOR_HOME
        ldw  r0, [goal_side]
        test r0, r0
        jeq  @color
        box  60, 224, 200, 3, COLOR_AWAY
@color: ldw  r0, [scorer]
        person_at p7, r0
        call person_name
        mov  r2, #100
        mov  r3, #197
        mov  r4, #WHITE
        call draw_text
        ldw  r0, [own_goal]
        test r0, r0
        jeq  @minute
        text word_own, 100, 210, GOLD
        jmp  @when
@minute:
        ldw  r0, [goal_side]
        mov  r1, #T_SIZE
        mul  p0, r0, r1
        addp p0, #teams
        ldw  r0, [p0 + T_CLUB]
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #100
        mov  r3, #210
        mov  r4, #GRAY
        call draw_text
@when:  call this_minute
        ext  p0, r0
        call number_text
        mov  r2, #246
        mov  r3, #197
        mov  r4, #GOLD
        call draw_ending
        text word_minute, 247, 197, GOLD
        ldw  r0, [goal_side]
        mov  r1, #64
        mov  r2, #192
        mov  r3, #256
        jmp  show_crest
@done:  ret
word_goal:   .byte "GOAL!", 0
word_own:    .byte "OWN GOAL", 0
word_minute: .byte "'", 0

replay_hud:
        ldw  r0, [hud_goal]
        cmp  r0, #2
        jeq  @done
        call clear_hud
        mov  r0, #2
        stw  [hud_goal], r0
        box  8, 8, 50, 13, COLOR_RED
        text word_replay, 13, 10, WHITE
@done:  ret
word_replay: .byte "REPLAY", 0

; ---- Crests, as sprites

CREST_PLACES = 4
FIRST_CREST  = 8                      ; the sprite of the first one

; Bring a club's crest to video RAM. In: r0 = the club, r1 = the place, 0 to 3. Changes p0 to p3.
load_crest:
        mov  r4, r1
        mov  r2, #CREST_BYTES
        mul  p0, r0, r2
        addp p0, #crests
        stp  [copy + COPY_FROM], p0
        mov  r2, #CREST_BYTES
        mul  p0, r4, r2
        addp p0, #CRESTS_AT
        stp  [copy + COPY_TO], p0
        movp p0, #CREST_BYTES
        stp  [copy + COPY_COUNT], p0
        mov  r0, #1
        stw  [copy + COPY_ROWS], r0
        mov  r0, #0
        stw  [copy + COPY_MODE], r0
        movp p0, #copy
        stp  [COPY], p0
        ret

; Show one. In: r0 = the place, r1 and r2 = its left and top, r3 = how large, in 256ths. Changes p0 to p3.
show_crest:
        mov  r5, r0
        mov  r6, r1
        mov  r7, r2
        mov  r4, r3
        record p1, r5, 5, sprites + FIRST_CREST * SPRITE_SIZE
        ; Scaling keeps the middle where it is, so move that.
        mov  r0, r4
        sub  r0, #256
        sar  r0, #4
        add  r6, r0
        add  r7, r0
        stw  [p1 + SPRITE_X], r6
        stw  [p1 + SPRITE_Y], r7
        stw  [p1 + SPRITE_SCALE_X], r4
        stw  [p1 + SPRITE_SCALE_Y], r4
        mov  r0, #CREST_SIDE
        stw  [p1 + SPRITE_WIDTH], r0
        stw  [p1 + SPRITE_HEIGHT], r0
        mov  r0, #0
        stw  [p1 + SPRITE_ANGLE], r0
        stw  [p1 + SPRITE_SHEAR], r0
        mov  r0, #MODE_DIRECT | MODE_TRANSFORM | SPRITE_LAYER3
        stw  [p1 + SPRITE_MODE], r0
        mov  r0, r5
        movp p3, p1
        mov  r2, #CREST_BYTES
        mul  p0, r0, r2
        addp p0, #CRESTS_AT
        stp  [p3 + SPRITE_IMAGE], p0
        ret

; ---- The arrows above the players with a pad

MARK_WIDE = 9
MARK_TALL = 6
mark_picture:
        .byte 2, 2, 2, 2, 2, 2, 2, 2, 2
        .byte 2, 1, 1, 1, 1, 1, 1, 1, 2
        .byte 0, 2, 1, 1, 1, 1, 1, 2, 0
        .byte 0, 0, 2, 1, 1, 1, 2, 0, 0
        .byte 0, 0, 0, 2, 1, 2, 0, 0, 0
        .byte 0, 0, 0, 0, 2, 0, 0, 0, 0
MARK_PALETTE = 1                      ; and the one after it, for the two teams
mark_colors: .word 0, rgb(255, 214, 64), rgb(12, 14, 30), 0
        .word 0, rgb(120, 236, 255), rgb(12, 14, 30), 0

load_marks:
        copy_bytes mark_picture, DOTS_AT, MARK_WIDE * MARK_TALL
        copy_bytes mark_colors, PALETTES + MARK_PALETTE * PALETTE_SIZE, 8
        copy_bytes mark_colors + 8, PALETTES + (MARK_PALETTE + 1) * PALETTE_SIZE, 8
        ret

; Put them where the picture of this frame will have the heads. Changes everything.
place_marks:
        mov  r8, #0
@next:  record p5, r8, 5, sprites
        mov  r0, #0
        stw  [p5 + SPRITE_MODE], r0
        ldw  r0, [phase]
        cmp  r0, #PHASE_READY
        jgtu @skip
        record p6, r8, 7, teams
        ldp  p0, [p6 + T_PAD]
        cmpp p0, #0
        jeq  @skip
        ldw  r0, [p6 + T_CONTROL]
        person_at p7, r0
        ldp  p0, [p7 + P_X]
        ldp  p2, [p7 + P_Z]
        movf p1, #2.25
        push r8
        call find_on_screen
        pop  r8
        jlts @skip
        sub  r0, #MARK_WIDE / 2
        sub  r1, #MARK_TALL
        ; At the edge if they are off the screen.
        limit_word r0, 4, SCREEN_WIDTH - MARK_WIDE - 4
        limit_word r1, 4, SCREEN_HEIGHT - MARK_TALL - 34
        stw  [p5 + SPRITE_X], r0
        stw  [p5 + SPRITE_Y], r1
        movp p0, #DOTS_AT
        stp  [p5 + SPRITE_IMAGE], p0
        mov  r0, #MARK_WIDE
        stw  [p5 + SPRITE_WIDTH], r0
        mov  r0, #MARK_TALL
        stw  [p5 + SPRITE_HEIGHT], r0
        mov  r0, r8
        add  r0, #MARK_PALETTE
        shl  r0, #8
        stw  [p5 + SPRITE_PALETTE], r0
        mov  r0, #MODE_INDEXED | SPRITE_LAYER1
        stw  [p5 + SPRITE_MODE], r0
@skip:  add  r8, #1
        cmp  r8, #2
        jne  @next
        ret

; The colors of the two teams on the page. Changes p0 to p2.
set_team_colors:
        ldp  p2, [teams + T_KIT]
        ldw  r0, [p2 + KIT_FIRST]
        stw  [PALETTES + 2 * COLOR_HOME], r0
        ldp  p2, [teams + T_SIZE + T_KIT]
        ldw  r0, [p2 + KIT_FIRST]
        stw  [PALETTES + 2 * COLOR_AWAY], r0
        ret
