; A season: 22 rounds in all eight leagues, of which the pad plays one club's matches. It is saved after
; every round. Tables are worked out from the results when somebody looks at them.

ROUNDS        = (LEAGUE_CLUBS - 1) * 2
ROUND_MATCHES = LEAGUE_CLUBS / 2
LEAGUE_MATCHES = ROUNDS * ROUND_MATCHES
NOT_PLAYED    = $FF
MOVES_UP      = 2                     ; how many clubs change places between two divisions

; ---- What is saved

CAREER_MARK      = 0
CAREER_CLUB      = 2                  ; the club that the pad plays
CAREER_YEAR      = 4                  ; from 1 on
CAREER_ROUND     = 6                  ; the next one, or ROUNDS when all are over
CAREER_FORMATION = 8
CAREER_TACTIC    = 10
CAREER_LINEUP    = 12                 ; as in `lineups`
CAREER_PLACES    = CAREER_LINEUP + CLUB_PLAYERS * 2 ; a byte for each place in each league: which club has it
CAREER_RESULTS   = CAREER_PLACES + CLUBS            ; a byte for each match: the goals of the home team times 16, and of the other
CAREER_GOALS     = CAREER_RESULTS + LEAGUES * LEAGUE_MATCHES ; a byte for each player
CAREER_SIZE      = CAREER_GOALS + CLUBS * CLUB_PLAYERS

SEASON_MARK = $5EA1
SEASON_SAVE = SAVE + 64               ; the settings are before it
        .var career, CAREER_SIZE

save_season:
        ldw  r0, [career_kind]
        test r0, r0
        jne  save_manager
        copy_bytes career, SEASON_SAVE, CAREER_SIZE
        ret
; Out: Z is set if there is one.
load_season:
        ldw  r0, [career_kind]
        test r0, r0
        jne  load_manager
        copy_bytes SEASON_SAVE, career, CAREER_SIZE
        ldw  r0, [career + CAREER_MARK]
        cmp  r0, #SEASON_MARK
        ret

; ---- Who plays whom

; Every club meets each other one, and in the second half of the season again, at the other's ground.
; In: r0 = the round, r1 = the match in it. Out: r2 = the place in the league of the home team, r3 = that of
; the other. Changes r0, r6 and r7.
fixture:
        mov  r7, #0
        cmp  r0, #LEAGUE_CLUBS - 1
        jltu @first_half
        mov  r7, #1
        sub  r0, #LEAGUE_CLUBS - 1
@first_half:
        test r1, r1
        jne  @pair
        ; The last club stays where it is, and the others go around it.
        mov  r2, r0
        mov  r3, #LEAGUE_CLUBS - 1
        and  r0, #1
        jmp  @sides
@pair:  mov  r2, r0
        add  r2, r1
        cmp  r2, #LEAGUE_CLUBS - 1
        jltu @other
        sub  r2, #LEAGUE_CLUBS - 1
@other: mov  r3, r0
        sub  r3, r1
        jges @there
        add  r3, #LEAGUE_CLUBS - 1
@there: mov  r0, r1
        add  r0, #1
        and  r0, #1
@sides: cmp  r0, r7
        jeq  @done
        mov  r0, r2
        mov  r2, r3
        mov  r3, r0
@done:  ret

; Where a result is. In: r0 = the league, r1 = the round, r2 = the match. Out: p0. Changes p2.
result_at:
        mov  r4, r1
        shl  r4, #1
        mov  r5, r4
        shl  r5, #1
        add  r5, r4                   ; six matches in a round
        add  r5, r2
        mov  r4, #LEAGUE_MATCHES
        mul  p0, r0, r4
        add  r0, r5
        ext  p0, r0
        addp p0, #career + CAREER_RESULTS
        ret

; Which club has a place. In: r0 = the league, r1 = the place. Out: r0. Changes r1 and r4.
club_at:
        mov  r4, r1
        shl  r0, #2
        mov  r1, r0
        shl  r0, #1
        add  r0, r1                   ; twelve clubs in a league
        add  r0, r4
        ext  p0, r0
        addp p0, #career + CAREER_PLACES
        ldb  r0, [p0]
        ret

        .var my_league, 2
        .var my_place, 2
        .var my_match, 2              ; the next one: its number in the round,
        .var my_side, 2               ; 0 at home, else 1,
        .var home_place, 2            ; and the places of the two
        .var away_place, 2

; Find the club of the pad and its next match. Changes everything but p4 to p7.
find_mine:
        movp p1, #career + CAREER_PLACES
        ldw  r4, [career + CAREER_CLUB]
        mov  r5, #0
@next:  ldb  r0, [p1]
        cmp  r0, r4
        jeq  @found
        addp p1, #1
        add  r5, #1
        jmp  @next
@found: ext  p0, r5
        mov  r4, #LEAGUE_CLUBS
        div  p0, p0, r4
        stw  [my_league], r0
        mov  r1, r0
        shl  r0, #2
        shl  r1, #3
        add  r0, r1
        sub  r5, r0
        stw  [my_place], r5
        ldw  r0, [career + CAREER_ROUND]
        cmp  r0, #ROUNDS
        jgeu @done
        mov  r1, #0
@match: push r1
        ldw  r0, [career + CAREER_ROUND]
        call fixture
        pop  r1
        ldw  r4, [my_place]
        mov  r5, #0
        cmp  r2, r4
        jeq  @mine
        mov  r5, #1
        cmp  r3, r4
        jeq  @mine
        add  r1, #1
        jmp  @match
@mine:  stw  [my_match], r1
        stw  [my_side], r5
        stw  [home_place], r2
        stw  [away_place], r3
@done:  ret

; ---- Matches that nobody sees

        .var club_rates, CLUBS        ; how good each club is, a byte

; The mean of everybody in it. Changes everything.
rate_clubs:
        movp p4, #club_rates
        ldp  p5, [players_at]
@club:  mov  r4, #0
        mov  r6, #CLUB_PLAYERS
@player:
        ldb  r5, [p5 + PLAYER_OVERALL]
        add  r4, r5
        addp p5, #PLAYER_SIZE
        sub  r6, #1
        jne  @player
        ext  p0, r4
        mov  r4, #CLUB_PLAYERS
        div  p0, p0, r4
        stb  [p4], r0
        addp p4, #1
        cmpp p4, #club_rates + CLUBS
        jne  @club
        ret

CHANCES      = 12                     ; that each side gets, and how many of 65536 go in
HOME_CHANCE  = 7900
AWAY_CHANCE  = 6200
BETTER       = 640                    ; more for every point that they are better

; In: r8 = the club, r9 = the opponents, r4 = its usual chance. Out: r0 = its goals. Changes p0 to p2.
count_goals:
        record p0, r8, 0, club_rates
        ldb  r5, [p0]
        record p0, r9, 0, club_rates
        ldb  r0, [p0]
        sub  r5, r0
        mov  r0, #BETTER
        mulq r5, r5, r0
        add  r4, r5
        limit_word r4, 900, 30000
        mov  r0, #0
        mov  r2, #CHANCES
@next:  ldw  r5, [RANDOM]
        cmp  r5, r4
        jgeu @no
        add  r0, #1
@no:    sub  r2, #1
        jne  @next
        ret

scorer_chances: .word 0, 7000, 30000, 65535 ; by position

; Somebody of a club scored. In: r8 = the club. Changes p0 to p3.
credit_goal:
        mov  r7, #200                 ; tries: only a squad without strikers needs many
@again: sub  r7, #1
        jeq  @done
        ldw  r6, [RANDOM]
        and  r6, #31
        cmp  r6, #CLUB_PLAYERS
        jgeu @again
        mov  r2, #CLUB_PLAYERS
        mul  p0, r8, r2
        add  r0, r6
        mov  r6, r0
        ext  p0, r0
        shlp p0, #3
        ldp  p1, [players_at]
        addp p0, p1
        ldb  r4, [p0 + PLAYER_KIND]
        ldb  r5, [p0 + PLAYER_OVERALL]
        shr  r4, #3
        and  r4, #6
        ext  p0, r4
        addp p0, #scorer_chances
        ldw  r4, [p0]
        ldw  r0, [RANDOM]
        cmp  r0, r4
        jgeu @again
        ; The better ones more often, and those who only sit on the bench hardly.
        record p0, r8, 0, club_rates
        ldb  r0, [p0]
        sub  r5, r0
        add  r5, #8
        ldw  r0, [RANDOM]
        and  r0, #31
        cmp  r0, r5
        jges @again
        ext  p0, r6
        addp p0, #career + CAREER_GOALS
        ldb  r4, [p0]
        cmp  r4, #255
        jeq  @done
        add  r4, #1
        stb  [p0], r4
@done:  ret

; Work out a match. In: r8 = the club at home, r9 = the other. Out: r0 = the result as a byte.
; Changes everything but p7.
work_out:
        mov  r4, #HOME_CHANCE
        call count_goals
        mov  r10, r0
        mov  r0, r8
        mov  r8, r9
        mov  r9, r0
        mov  r4, #AWAY_CHANCE
        call count_goals
        mov  r11, r0
        mov  r12, r10
        shl  r12, #4
        or   r12, r11
@away:  test r11, r11
        jeq  @home
        call credit_goal
        sub  r11, #1
        jmp  @away
@home:  mov  r8, r9
@next:  test r10, r10
        jeq  @done
        call credit_goal
        sub  r10, #1
        jmp  @next
@done:  mov  r0, r12
        ret

        .var round_league, 2
        .var round_match, 2

; Every match of this round that has no result gets one. Changes everything.
finish_round:
        mov  r0, #0
        stw  [round_league], r0
@league:
        mov  r0, #0
        stw  [round_match], r0
@match: ldw  r0, [round_league]
        ldw  r1, [career + CAREER_ROUND]
        ldw  r2, [round_match]
        call result_at
        movp p7, p0
        ldb  r0, [p7]
        cmp  r0, #NOT_PLAYED
        jne  @over
        ldw  r0, [career + CAREER_ROUND]
        ldw  r1, [round_match]
        call fixture
        push r3
        ldw  r0, [round_league]
        mov  r1, r2
        call club_at
        mov  r8, r0
        pop  r1
        ldw  r0, [round_league]
        call club_at
        mov  r9, r0
        call work_out
        stb  [p7], r0
@over:  ldw  r0, [round_match]
        add  r0, #1
        stw  [round_match], r0
        cmp  r0, #ROUND_MATCHES
        jne  @match
        ldw  r0, [round_league]
        add  r0, #1
        stw  [round_league], r0
        cmp  r0, #LEAGUES
        jne  @league
        ldw  r0, [career + CAREER_ROUND]
        add  r0, #1
        stw  [career + CAREER_ROUND], r0
        ret

; ---- Tables

ROW_KEY     = 0                       ; the points in the upper word, then the difference and the goals
ROW_WON     = 4
ROW_DRAWN   = 6
ROW_LOST    = 8
ROW_FOR     = 10
ROW_AGAINST = 12
ROW_SIZE    = 16
        .var table, LEAGUE_CLUBS * ROW_SIZE ; for each place
        .var ranks, LEAGUE_CLUBS * 2        ; the places from the first to the last

; Work out the table of a league. In: r0 = the league. Changes everything.
make_table:
        mov  r12, r0
        fill_bytes 0, table, LEAGUE_CLUBS * ROW_SIZE
        mov  r0, r12
        mov  r1, #0
        mov  r2, #0
        call result_at
        movp p7, p0
        mov  r8, #0                   ; the round and the match
@round: mov  r9, #0
@match: ldb  r10, [p7]
        addp p7, #1
        cmp  r10, #NOT_PLAYED
        jeq  @next
        mov  r0, r8
        mov  r1, r9
        call fixture
        mov  r4, r10
        shr  r4, #4
        mov  r5, r10
        and  r5, #15
        push r3
        call @add
        pop  r2
        mov  r5, r10
        shr  r5, #4
        mov  r4, r10
        and  r4, #15
        call @add
@next:  add  r9, #1
        cmp  r9, #ROUND_MATCHES
        jne  @match
        add  r8, #1
        cmp  r8, #ROUNDS
        jne  @round
        ; What they are sorted by.
        movp p7, #table
@key:   ldw  r0, [p7 + ROW_WON]
        mov  r1, r0
        shl  r0, #1
        add  r1, r0
        ldw  r0, [p7 + ROW_DRAWN]
        add  r1, r0
        stw  [p7 + ROW_KEY + 2], r1
        ldw  r0, [p7 + ROW_FOR]
        ldw  r1, [p7 + ROW_AGAINST]
        mov  r2, r0
        sub  r2, r1
        limit_word r2, -127, 127
        add  r2, #128
        shl  r2, #8
        limit_word r0, 0, 255
        or   r2, r0
        stw  [p7 + ROW_KEY], r2
        addp p7, #ROW_SIZE
        cmpp p7, #table + LEAGUE_CLUBS * ROW_SIZE
        jne  @key
        ; Each one's rank is how many are better.
        mov  r8, #0
@rank:  record p0, r8, 4, table
        ldp  p2, [p0 + ROW_KEY]
        mov  r6, #0
        mov  r7, #0
        movp p1, #table
@other: ldp  p0, [p1 + ROW_KEY]
        cmpp p0, p2
        jltu @worse
        jne  @better
        cmp  r7, r8
        jgeu @worse
@better:
        add  r6, #1
@worse: addp p1, #ROW_SIZE
        add  r7, #1
        cmp  r7, #LEAGUE_CLUBS
        jne  @other
        record p0, r6, 1, ranks
        stw  [p0], r8
        add  r8, #1
        cmp  r8, #LEAGUE_CLUBS
        jne  @rank
        ret
; In: r2 = the place, r4 = its goals, r5 = the opponents'. Changes p0 and p1.
@add:   record p0, r2, 4, table
        ldw  r2, [p0 + ROW_FOR]
        add  r2, r4
        stw  [p0 + ROW_FOR], r2
        ldw  r2, [p0 + ROW_AGAINST]
        add  r2, r5
        stw  [p0 + ROW_AGAINST], r2
        cmp  r4, r5
        jeq  @drawn
        jltu @lost
        ldw  r2, [p0 + ROW_WON]
        add  r2, #1
        stw  [p0 + ROW_WON], r2
        ret
@drawn: ldw  r2, [p0 + ROW_DRAWN]
        add  r2, #1
        stw  [p0 + ROW_DRAWN], r2
        ret
@lost:  ldw  r2, [p0 + ROW_LOST]
        add  r2, #1
        stw  [p0 + ROW_LOST], r2
        ret

; Which rank has a place in `table`? In: r0 = the place. Out: r0 = 0 for the first. Changes p0 and p1.
rank_of:
        mov  r4, r0
        movp p1, #ranks
        mov  r5, #0
@next:  ldw  r0, [p1]
        cmp  r0, r4
        jeq  @done
        addp p1, #2
        add  r5, #1
        jmp  @next
@done:  mov  r0, r5
        ret

; The best scorers of a league. In: r0 = the league. Out: `scorers`. Changes everything.
SCORERS = 12
        .var scorers, (SCORERS + 1) * 4 ; the goals, and the player's number among all
find_scorers:
        mov  r12, r0
        fill_bytes 0, scorers, (SCORERS + 1) * 4
        mov  r8, #0
@club:  mov  r0, r12
        mov  r1, r8
        call club_at
        mov  r2, #CLUB_PLAYERS
        mul  p0, r0, r2
        mov  r9, r0                   ; the player
        mov  r10, #CLUB_PLAYERS
@player:
        ext  p0, r9
        addp p0, #career + CAREER_GOALS
        ldb  r4, [p0]
        ldw  r0, [scorers + (SCORERS - 1) * 4]
        cmp  r4, r0
        jleu @next
        ; Everybody with fewer goals moves down.
        movp p1, #scorers + (SCORERS - 1) * 4
@down:  cmpp p1, #scorers
        jeq  @here
        ldw  r0, [p1 - 4]
        cmp  r0, r4
        jgeu @here
        ldp  p3, [p1 - 4]
        stp  [p1], p3
        subp p1, #4
        jmp  @down
@here:  stw  [p1], r4
        stw  [p1 + 2], r9
@next:  add  r9, #1
        sub  r10, #1
        jne  @player
        add  r8, #1
        cmp  r8, #LEAGUE_CLUBS
        jne  @club
        ret

; ---- A season begins and ends

; In: r0 = the club. Its team must be the first of `teams`. Changes everything.
new_career:
        push r0
        fill_bytes 0, career, CAREER_SIZE
        mov  r4, #SEASON_MARK
        ldw  r0, [career_kind]
        test r0, r0
        jeq  @mark
        mov  r4, #MANAGER_MARK
@mark:  stw  [career + CAREER_MARK], r4
        pop  r0
        stw  [career + CAREER_CLUB], r0
        movp p6, #teams
        mov  r0, #0
        call keep_team
        movp p0, #career + CAREER_PLACES
        mov  r2, #0
@place: stb  [p0], r2
        addp p0, #1
        add  r2, #1
        cmp  r2, #CLUBS
        jne  @place
; The next season. Changes everything.
new_year:
        ldw  r0, [career + CAREER_YEAR]
        add  r0, #1
        stw  [career + CAREER_YEAR], r0
        mov  r0, #0
        stw  [career + CAREER_ROUND], r0
        fill_bytes NOT_PLAYED, career + CAREER_RESULTS, LEAGUES * LEAGUE_MATCHES
        fill_bytes 0, career + CAREER_GOALS, CLUBS * CLUB_PLAYERS
        ; Shuffle each league, for other fixtures than last time.
        movp p4, #career + CAREER_PLACES
@league:
        mov  r10, #LEAGUE_CLUBS - 1
@swap:  ldw  r0, [RANDOM]
        ext  p0, r0
        mov  r4, r10
        add  r4, #1
        mod  r2, p0, r4
        ext  p0, r2
        addp p0, p4
        ext  p1, r10
        addp p1, p4
        ldb  r4, [p0]
        ldb  r5, [p1]
        stb  [p0], r5
        stb  [p1], r4
        sub  r10, #1
        jne  @swap
        addp p4, #LEAGUE_CLUBS
        cmpp p4, #career + CAREER_PLACES + CLUBS
        jne  @league
        jmp  save_season

; The last of each upper division change places with the first of the lower one. Changes everything.
move_clubs:
        mov  r8, #0
@country:
        push r8
        mov  r0, r8
        call make_table
        ; Where the clubs that go down are.
        ldp  p5, [ranks + (LEAGUE_CLUBS - MOVES_UP) * 2]
        stp  [going_down], p5
        pop  r8
        push r8
        mov  r0, r8
        add  r0, #1
        call make_table
        pop  r8
        mov  r9, #0
@swap:  record p0, r9, 1, going_down
        ldw  r1, [p0]
        mov  r0, r8
        call @address
        movp p5, p0
        record p0, r9, 1, ranks
        ldw  r1, [p0]
        mov  r0, r8
        add  r0, #1
        call @address
        ldb  r4, [p0]
        ldb  r5, [p5]
        stb  [p0], r5
        stb  [p5], r4
        add  r9, #1
        cmp  r9, #MOVES_UP
        jne  @swap
        add  r8, #DIVISIONS
        cmp  r8, #LEAGUES
        jne  @country
        ret
@address:
        mov  r4, r1
        mov  r2, #LEAGUE_CLUBS
        mul  p0, r0, r2
        add  r0, r4
        ext  p0, r0
        addp p0, #career + CAREER_PLACES
        ret
        .var going_down, MOVES_UP * 2

; ---- The team of the pad

; Remember its formation, style and lineup. In: r0 = its number in `teams`. Changes p0 to p3 and p6.
keep_team:
        record p6, r0, 7, teams
        mov  r1, #CLUB_PLAYERS * 2
        mul  p1, r0, r1
        addp p1, #lineups
        ldw  r4, [p6 + T_FORMATION]
        stw  [career + CAREER_FORMATION], r4
        ldw  r4, [p6 + T_TACTIC]
        stw  [career + CAREER_TACTIC], r4
        movp p0, #career + CAREER_LINEUP
@next:  ldw  r4, [p1]
        stw  [p0], r4
        addp p0, #2
        addp p1, #2
        cmpp p0, #career + CAREER_LINEUP + CLUB_PLAYERS * 2
        jne  @next
        ret

; Bring it back. In: r0 = its number in `teams`. Changes p0 to p3 and p6.
recall_team:
        record p6, r0, 7, teams
        mov  r1, #CLUB_PLAYERS * 2
        mul  p1, r0, r1
        addp p1, #lineups
        ldw  r4, [career + CAREER_FORMATION]
        stw  [p6 + T_FORMATION], r4
        ldw  r4, [career + CAREER_TACTIC]
        stw  [p6 + T_TACTIC], r4
        movp p0, #career + CAREER_LINEUP
@next:  ldw  r4, [p0]
        stw  [p1], r4
        addp p0, #2
        addp p1, #2
        cmpp p0, #career + CAREER_LINEUP + CLUB_PLAYERS * 2
        jne  @next
        ret

; The two teams of the next match. Changes everything.
load_teams:
        ldw  r0, [my_league]
        ldw  r1, [home_place]
        call club_at
        movp p6, #teams
        call take_club
        ldw  r0, [my_league]
        ldw  r1, [away_place]
        call club_at
        movp p6, #teams + T_SIZE
        call take_club
        ldw  r0, [my_side]
        jmp  recall_team

; ---- The pages

; Is there a season to go on with?
season_begins:
        call load_season
        jne  choose_own
        begin_list season_lines, SEASON_LINES, 100, 116, 120
        call draw_go_on
        movp p0, #season_menu
        stp  [stage], p0
        ret
season_lines:
        line word_go_on, 0, 0
        line word_start_over, 0, 0
        line word_back, 0, 0
SEASON_LINES = 3
word_start_over: .byte "START OVER", 0
word_season:     .byte "SEASON", 0
word_new_season: .byte "NEW SEASON", 0
word_manager:    .byte "MANAGER", 0
word_new_job:    .byte "NEW JOB", 0
draw_go_on:
        call hide_sprites
        clear_page 0
        box  80, 70, 160, 104, COLOR_DEEP
        box  80, 70, 160, 2, COLOR_GOLD
        movp p0, #word_season
        ldw  r2, [career_kind]
        test r2, r2
        jeq  @head
        movp p0, #word_manager
@head:  mov  r2, #160
        mov  r3, #78
        mov  r4, #WHITE
        call draw_large_centered
        ldw  r0, [career + CAREER_CLUB]
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #160
        mov  r3, #100
        mov  r4, #GOLD
        call draw_centered
        call draw_list
        jmp  turn_page
season_menu:
        call circle_camera
        call use_list
        push r0
        test r1, r1
        jeq  @same
        call draw_go_on
@same:  pop  r0
        ldw  r1, [keys]
        test r1, #PAD_B
        jne  @back
        cmp  r0, #0
        jeq  @go_on
        cmp  r0, #1
        jeq  @new
        cmp  r0, #2
        jeq  @back
        ret
@go_on: movp p0, #hub_begins
        jmp  go_to
@new:   movp p0, #choose_own
        jmp  go_to
@back:  movp p0, #title_begins
        jmp  go_to

; A club has been chosen on the first card.
own_chosen:
        ldw  r0, [teams + T_CLUB]
        call new_career
        ldw  r0, [career_kind]
        test r0, r0
        jeq  @go_on
        ldw  r0, [career + CAREER_CLUB]
        call first_job
@go_on: movp p0, #hub_begins
        jmp  go_to

; What there is to do before the next match.
hub_begins:
        mov  r0, #1
        stw  [career_match], r0
        call use_book
        call rate_clubs
        ldw  r0, [career_kind]
        test r0, r0
        jeq  @season
        ldw  r0, [office + OFFICE_TRUST]
        test r0, r0
        jeq  sacked_begins
        call mend_lineup
        call rate_mine
@season:
        ldw  r0, [career + CAREER_ROUND]
        cmp  r0, #ROUNDS
        jgeu season_ends
        call find_mine
        call load_teams
        ; A stadium in the colors of the club at home.
        mov  r0, #0
        stw  [with_people], r0
        ldw  r0, [teams + T_CLUB]
        call club_record
        ldw  r2, [p0 + CLUB_HOME + KIT_FIRST]
        ldw  r3, [p0 + CLUB_HOME + KIT_SECOND]
        ldw  r1, [my_league]
        and  r1, #1
        xor  r1, #1
        mov  r0, #SKY_DAY
        call set_stadium
        ldw  r0, [my_league]
        stw  [page_league], r0
        call make_table
        begin_list hub_lines, HUB_LINES, 90, 117, 140
        ldw  r0, [career_kind]
        test r0, r0
        jeq  @list
        movp p0, #manager_lines       ; as many
        stp  [list_lines], p0
@list:
        call draw_hub
        movp p0, #hub
        stp  [stage], p0
        call circle_camera
        jmp  cut_camera

hub_lines:
        line word_play_it, 0, 0
        line word_leave_it, 0, 0
        line word_your_team, 0, 0
        line word_table, 0, 0
        line word_results, 0, 0
        line word_scorers, 0, 0
        line word_main_menu, 0, 0
HUB_LINES = 7
manager_lines:
        line word_play_it, 0, 0
        line word_leave_it, 0, 0
        line word_your_team, 0, 0
        line word_transfers, 0, 0
        line word_office, 0, 0
        line word_league, 0, 0
        line word_main_menu, 0, 0
word_league:    .byte "LEAGUE", 0
word_play_it:   .byte "PLAY THE MATCH", 0
word_leave_it:  .byte "ONLY SEE THE RESULT", 0
word_your_team: .byte "TEAM SHEET", 0
word_table:     .byte "TABLE", 0
word_results:   .byte "RESULTS", 0
word_scorers:   .byte "TOP SCORERS", 0
word_main_menu: .byte "MAIN MENU", 0
word_round:     .byte "ROUND ", 0
word_of:        .byte " OF ", 0
word_versus:    .byte "V", 0

        ; Text at the top of a page. In: p0 = capitals, digits and marks.
draw_head:
        pushp p0
        call hide_sprites
        clear_page 0
        box  0, 0, SCREEN_WIDTH, 24, COLOR_DEEP
        box  0, 23, SCREEN_WIDTH, 1, COLOR_GOLD
        box  0, FOOT_LINE - 3, SCREEN_WIDTH, 17, COLOR_DEEP
        popp p0
        mov  r2, #160
        mov  r3, #3
        mov  r4, #WHITE
        jmp  draw_large_centered

; "ROUND 5". In: p0 = the word, r7 = the number. Out: p0 = the text, p1 = its end. Changes p2 and p3.
word_and_number:
        movp p1, #words
        call add_text
        pushp p1
        push r7
        ext  p0, r7
        call number_text
        pop  r7
        popp p1
        call add_text
        movp p0, #words
        ret

draw_hub:
        ldw  r7, [career + CAREER_YEAR]
        movp p0, #word_season_number
        call word_and_number
        call draw_head
        box  30, 27, 260, 87, COLOR_DEEP
        ldw  r0, [my_league]
        shl  r0, #2
        ext  p0, r0
        addp p0, #league_names
        ldp  p0, [p0]
        mov  r2, #160
        mov  r3, #31
        mov  r4, #GRAY
        call draw_centered
        ldw  r7, [career + CAREER_ROUND]
        add  r7, #1
        movp p0, #word_round
        call word_and_number
        movp p0, #word_of
        call add_text
        movp p0, #word_22
        call add_text
        movp p0, #words
        mov  r2, #160
        mov  r3, #43
        mov  r4, #GOLD
        call draw_centered
        large word_versus, 160, 60, WHITE
        mov  r8, #0
@side:  record p6, r8, 7, teams
        mov  r9, #92
        ldw  r7, [home_place]
        test r8, r8
        jeq  @left
        mov  r9, #228
        ldw  r7, [away_place]
@left:  push r7
        mov  r4, #WHITE
        ldw  r0, [my_side]
        cmp  r0, r8
        jne  @name
        mov  r4, #GOLD
@name:  ldw  r0, [p6 + T_CLUB]
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, r9
        mov  r3, #87
        call draw_centered
        ; "3RD   12 POINTS"
        pop  r7
        mov  r0, r7
        call rank_of
        call ordinal
        movp p1, #words
        call add_text
        movp p0, #word_gap
        call add_text
        record p0, r7, 4, table
        ldw  r0, [p0 + ROW_KEY + 2]
        ext  p0, r0
        pushp p1
        call number_text
        popp p1
        call add_text
        movp p0, #word_points
        call add_text
        movp p0, #words
        mov  r2, r9
        mov  r3, #99
        mov  r4, #GRAY
        call draw_centered
        mov  r0, r8
        mov  r1, r9
        sub  r1, #20
        mov  r2, #42
        mov  r3, #320
        call show_crest
        add  r8, #1
        cmp  r8, #2
        jne  @side
        call draw_list
        centered word_choose, 160, FOOT_LINE, WHITE
        jmp  turn_page
word_season_number: .byte "SEASON ", 0
word_22:      .byte "22", 0
word_gap:     .byte "  ", 0
word_points:  .byte " POINTS", 0

; 1ST, 2ND and so on. In: r0 = 0 for the first. Out: p0 = the text. Changes nothing else.
ordinal:
        shl  r0, #2
        ext  p0, r0
        addp p0, #ordinals
        ldp  p0, [p0]
        ret
ordinals: .long th_1, th_2, th_3, th_4, th_5, th_6, th_7, th_8, th_9, th_10, th_11, th_12
th_1:  .byte "1ST", 0
th_2:  .byte "2ND", 0
th_3:  .byte "3RD", 0
th_4:  .byte "4TH", 0
th_5:  .byte "5TH", 0
th_6:  .byte "6TH", 0
th_7:  .byte "7TH", 0
th_8:  .byte "8TH", 0
th_9:  .byte "9TH", 0
th_10: .byte "10TH", 0
th_11: .byte "11TH", 0
th_12: .byte "12TH", 0

hub:    call circle_camera
        call use_list
        push r0
        test r1, r1
        jeq  @same
        call draw_hub
@same:  pop  r0
        cmp  r0, #NOBODY
        jeq  @done
        shl  r0, #2
        ext  p0, r0
        ldw  r2, [career_kind]
        test r2, r2
        jne  @manager
        addp p0, #hub_choices
        ldp  p0, [p0]
        jmp  go_to
@manager:
        addp p0, #manager_choices
        ldp  p0, [p0]
        jmp  go_to
@done:  ret
hub_choices: .long play_mine, see_result, see_team, see_table, see_results, see_scorers, title_begins
manager_choices: .long play_mine, see_result, see_team, market_begins, office_begins, see_table, title_begins

see_team:
        movp p0, #team_kept
        stp  [sheet_back], p0
        ldw  r0, [my_side]
        stw  [sheet_side], r0
        movp p0, #sheet_begins
        jmp  go_to
team_kept:
        ldw  r0, [my_side]
        call keep_team
        call save_season
        movp p0, #hub_begins
        jmp  go_to

; ---- Pages about a league

        .var page_draw, 4             ; what draws the page
        .var page_next, 4             ; the stage after it
        .var page_league, 2
        .var page_round, 2

        .macro league_page routine, next
        movp p0, #\routine
        stp  [page_draw], p0
        movp p0, #\next
        stp  [page_next], p0
        jmp  show_league
        .endm
see_table:
        league_page draw_table, hub_begins
see_scorers:
        league_page draw_scorers, hub_begins
see_results:
        ; The last round that was played, or the first one.
        ldw  r0, [career + CAREER_ROUND]
        test r0, r0
        jeq  @first
        sub  r0, #1
@first: stw  [page_round], r0
        league_page draw_results, hub_begins
show_league:
        movp p0, #league_stage
        stp  [stage], p0
        ldp  p0, [page_draw]
        jmp  p0

league_stage:
        call circle_camera
        ldw  r1, [keys]
        test r1, #PAD_A | PAD_B | PAD_START
        jne  @back
        test r1, #PAD_X
        jne  @other
        mov  r2, #0
        ldw  r0, [page_league]
        test r1, #PAD_L
        jeq  @right
        sub  r0, #1
        and  r0, #LEAGUES - 1
        mov  r2, #1
@right: test r1, #PAD_R
        jeq  @league
        add  r0, #1
        and  r0, #LEAGUES - 1
        mov  r2, #1
@league:
        stw  [page_league], r0
        ldp  p2, [page_draw]
        cmpp p2, #draw_results
        jne  @rounds
        ldw  r0, [page_round]
        test r1, #PAD_LEFT
        jeq  @later
        sub  r0, #1
        jges @set
        mov  r0, #ROUNDS - 1
        jmp  @set
@later: test r1, #PAD_RIGHT
        jeq  @rounds
        add  r0, #1
        cmp  r0, #ROUNDS
        jltu @set
        mov  r0, #0
@set:   stw  [page_round], r0
        mov  r2, #1
@rounds:
        test r2, r2
        jeq  @done
        effect sound_move
        ldp  p0, [page_draw]
        jmp  p0
@other: ; The next of the three pages.
        effect sound_move
        ldp  p0, [page_draw]
        movp p1, #draw_results
        cmpp p0, #draw_table
        jeq  @page
        movp p1, #draw_scorers
        cmpp p0, #draw_results
        jeq  @page
        movp p1, #draw_table
@page:  stp  [page_draw], p1
        jmp  p1
@back:  effect sound_choose
        ldp  p0, [page_next]
        jmp  go_to
@done:  ret

; The name of the league below the head of a page, and the box for the rest. In: p0 = the head.
draw_league_head:
        call draw_head
        box  12, 26, 296, 196, COLOR_DEEP
        ldw  r0, [page_league]
        shl  r0, #2
        ext  p0, r0
        addp p0, #league_names
        ldp  p0, [p0]
        mov  r2, #160
        mov  r3, #29
        mov  r4, #GOLD
        jmp  draw_centered

TABLE_TOP  = 53
TABLE_LINE = 14
        .macro column words, right
        movp p0, #\words
        mov  r2, #\right
        mov  r3, #41
        mov  r4, #GRAY
        call draw_ending
        .endm
        .macro table_number right
        call number_text
        mov  r2, #\right
        mov  r3, r9
        mov  r4, #WHITE
        call draw_ending
        .endm
draw_table:
        movp p0, #word_table
        call draw_league_head
        column word_p, 176
        column word_w, 196
        column word_d, 216
        column word_l, 236
        column word_f, 258
        column word_a, 280
        column word_pts, 304
        ldw  r0, [page_league]
        call make_table
        mov  r8, #0
        mov  r9, #TABLE_TOP
@row:   record p0, r8, 1, ranks
        ldw  r1, [p0]
        push r1
        ldw  r0, [page_league]
        call club_at
        mov  r7, r0
        push r7
        ldw  r1, [career + CAREER_CLUB]
        cmp  r0, r1
        jne  @plain
        mov  r0, #12
        mov  r1, r9
        sub  r1, #2
        mov  r2, #296
        mov  r3, #13
        mov  r4, #COLOR_LIGHT
        call draw_box
@plain: ; Who goes up, who goes down, and who wins it all.
        ldw  r0, [page_league]
        and  r0, #1
        jne  @lower
        mov  r4, #COLOR_GOLD
        cmp  r8, #0
        jeq  @stripe
        mov  r4, #COLOR_RED
        cmp  r8, #LEAGUE_CLUBS - MOVES_UP
        jgeu @stripe
        jmp  @number
@lower: mov  r4, #COLOR_GREEN
        cmp  r8, #MOVES_UP
        jgeu @number
@stripe:
        mov  r0, #12
        mov  r1, r9
        sub  r1, #2
        mov  r2, #3
        mov  r3, #13
        call draw_box
@number:
        mov  r0, r8
        add  r0, #1
        ext  p0, r0
        call number_text
        mov  r2, #33
        mov  r3, r9
        mov  r4, #GRAY
        call draw_ending
        pop  r0
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #40
        mov  r3, r9
        mov  r4, #WHITE
        call draw_text
        pop  r0
        record p7, r0, 4, table
        ldw  r0, [p7 + ROW_WON]
        ldw  r1, [p7 + ROW_DRAWN]
        add  r0, r1
        ldw  r1, [p7 + ROW_LOST]
        add  r0, r1
        ext  p0, r0
        table_number 176
        ldw  r0, [p7 + ROW_WON]
        ext  p0, r0
        table_number 196
        ldw  r0, [p7 + ROW_DRAWN]
        ext  p0, r0
        table_number 216
        ldw  r0, [p7 + ROW_LOST]
        ext  p0, r0
        table_number 236
        ldw  r0, [p7 + ROW_FOR]
        ext  p0, r0
        table_number 258
        ldw  r0, [p7 + ROW_AGAINST]
        ext  p0, r0
        table_number 280
        ldw  r0, [p7 + ROW_KEY + 2]
        ext  p0, r0
        table_number 304
        add  r9, #TABLE_LINE
        add  r8, #1
        cmp  r8, #LEAGUE_CLUBS
        jne  @row
        centered word_leagues, 160, FOOT_LINE, WHITE
        jmp  turn_page
word_p:   .byte "P", 0
word_w:   .byte "W", 0
word_d:   .byte "D", 0
word_l:   .byte "L", 0
word_f:   .byte "F", 0
word_a:   .byte "A", 0
word_pts: .byte "PTS", 0
word_leagues: .byte "L R  LEAGUE     X  MORE     B  BACK", 0
word_rounds:  .byte "< >  ROUND     L R  LEAGUE     X  MORE     B  BACK", 0

draw_results:
        ldw  r7, [page_round]
        add  r7, #1
        movp p0, #word_round
        call word_and_number
        call draw_league_head
        mov  r8, #0
        mov  r9, #60
@match: ldw  r0, [page_round]
        mov  r1, r8
        call fixture
        push r3
        mov  r1, r2
        ldw  r0, [page_league]
        call club_at
        mov  r10, r0
        pop  r1
        ldw  r0, [page_league]
        call club_at
        mov  r11, r0
        ldw  r1, [career + CAREER_CLUB]
        cmp  r10, r1
        jeq  @mine
        cmp  r11, r1
        jne  @plain
@mine:  mov  r0, #12
        mov  r1, r9
        sub  r1, #6
        mov  r2, #296
        mov  r3, #21
        mov  r4, #COLOR_LIGHT
        call draw_box
@plain: mov  r0, r10
        push r11                      ; what draws text changes it
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #138
        mov  r3, r9
        mov  r4, #WHITE
        call draw_ending
        pop  r0
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #182
        mov  r3, r9
        mov  r4, #WHITE
        call draw_text
        ldw  r0, [page_league]
        ldw  r1, [page_round]
        mov  r2, r8
        call result_at
        ldb  r7, [p0]
        cmp  r7, #NOT_PLAYED
        jeq  @open
        mov  r0, r7
        shr  r0, #4
        push r7
        ext  p0, r0
        call number_text
        mov  r2, #154
        mov  r3, r9
        mov  r4, #GOLD
        call draw_ending
        pop  r0
        and  r0, #15
        ext  p0, r0
        call number_text
        mov  r2, #167
        mov  r3, r9
        mov  r4, #GOLD
        call draw_text
@open:  movp p0, #dash
        mov  r2, #160
        mov  r3, r9
        mov  r4, #GRAY
        call draw_centered
        add  r9, #26
        add  r8, #1
        cmp  r8, #ROUND_MATCHES
        jne  @match
        centered word_rounds, 160, FOOT_LINE, WHITE
        jmp  turn_page

draw_scorers:
        movp p0, #word_scorers
        call draw_league_head
        ldw  r0, [page_league]
        call find_scorers
        mov  r8, #0
        mov  r9, #TABLE_TOP
@row:   record p7, r8, 2, scorers
        ldw  r0, [p7]
        test r0, r0
        jeq  @over
        ldw  r0, [p7 + 2]
        ext  p0, r0
        mov  r2, #CLUB_PLAYERS
        div  p0, p0, r2
        mov  r7, r0
        ldw  r1, [career + CAREER_CLUB]
        cmp  r0, r1
        jne  @plain
        push r7
        mov  r0, #12
        mov  r1, r9
        sub  r1, #2
        mov  r2, #296
        mov  r3, #13
        mov  r4, #COLOR_LIGHT
        call draw_box
        pop  r7
@plain: mov  r0, r7
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #150
        mov  r3, r9
        mov  r4, #GRAY
        call draw_text
        mov  r0, r8
        add  r0, #1
        ext  p0, r0
        call number_text
        mov  r2, #33
        mov  r3, r9
        mov  r4, #GRAY
        call draw_ending
        ldw  r0, [p7 + 2]
        ext  p0, r0
        shlp p0, #3
        ldp  p1, [players_at]
        addp p0, p1
        call player_name
        mov  r2, #40
        mov  r3, r9
        mov  r4, #WHITE
        call draw_text
        ldw  r0, [p7]
        ext  p0, r0
        call number_text
        mov  r2, #300
        mov  r3, r9
        mov  r4, #GOLD
        call draw_ending
        add  r9, #TABLE_LINE
        add  r8, #1
        cmp  r8, #SCORERS
        jne  @row
@over:  centered word_leagues, 160, FOOT_LINE, WHITE
        jmp  turn_page

; ---- The match itself

play_mine:
        ; The pad for the own side.
        movp p0, #0
        stp  [teams + T_PAD], p0
        stp  [teams + T_SIZE + T_PAD], p0
        ldw  r0, [my_side]
        record p6, r0, 7, teams
        movp p0, #PORT1
        stp  [p6 + T_PAD], p0
        movp p0, #mine_is_over
        stp  [match_back], p0
        movp p0, #hub_begins          ; left early, it still waits to be played
        stp  [match_left], p0
        ldw  r0, [RANDOM]
        ext  p0, r0
        mov  r4, #3
        mod  r2, p0, r4
        mov  r0, r2
        ldw  r1, [my_league]
        and  r1, #1
        xor  r1, #1                   ; the lower divisions have small grounds
        jmp  enter_match

mine_is_over:
        ldw  r0, [my_league]
        ldw  r1, [career + CAREER_ROUND]
        ldw  r2, [my_match]
        call result_at
        ldw  r4, [teams + T_SCORE]
        limit_word r4, 0, 14
        shl  r4, #4
        ldw  r5, [teams + T_SIZE + T_SCORE]
        limit_word r5, 0, 15
        or   r4, r5
        stb  [p0], r4
        ; Who scored.
        movp p5, #squads
        mov  r8, #0
@side:  record p0, r8, 7, teams
        ldw  r0, [p0 + T_CLUB]
        mov  r2, #CLUB_PLAYERS
        mul  p0, r0, r2
        ext  p0, r0
        addp p0, #career + CAREER_GOALS
        mov  r6, #CLUB_PLAYERS
@player:
        ldb  r4, [p5 + SQUAD_GOALS]
        ldb  r5, [p0]
        add  r5, r4
        limit_word r5, 0, 255
        stb  [p0], r5
        addp p0, #1
        addp p5, #SQUAD_SIZE
        sub  r6, #1
        jne  @player
        add  r8, #1
        cmp  r8, #2
        jne  @side
        ldw  r0, [career_kind]
        test r0, r0
        jeq  see_result
        call ban_players
see_result:
        call finish_round
        ldw  r0, [career_kind]
        test r0, r0
        jeq  @saved
        call pass_week
@saved: call save_season
        ; What the others did.
        mov  r0, #0
        stw  [with_people], r0
        ldw  r0, [my_league]
        stw  [page_league], r0
        ldw  r0, [career + CAREER_ROUND]
        sub  r0, #1
        stw  [page_round], r0
        ldw  r0, [career_kind]
        test r0, r0
        jne  @report
        league_page draw_results, hub_begins
@report:
        league_page draw_results, report_begins

; ---- The end of a season

season_ends:
        call find_mine
        mov  r0, #0
        stw  [with_people], r0
        call draw_end
        movp p0, #season_over
        stp  [stage], p0
        ret
season_over:
        call circle_camera
        ldw  r1, [keys]
        test r1, #PAD_X
        jne  @table
        test r1, #PAD_A | PAD_START
        jne  @next
        test r1, #PAD_B
        jne  @leave
        ret
@table: effect sound_choose
        ldw  r0, [my_league]
        stw  [page_league], r0
        movp p0, #see_table
        jmp  go_to
@leave: effect sound_choose
        movp p0, #title_begins
        jmp  go_to
@next:  effect sound_choose
        ldw  r0, [career_kind]
        test r0, r0
        jne  summer_begins
        call move_clubs
        call new_year
        movp p0, #hub_begins
        jmp  go_to

draw_end:
        ldw  r7, [career + CAREER_YEAR]
        movp p0, #word_season_number
        call word_and_number
        call draw_head
        box  40, 34, 240, 180, COLOR_DEEP
        ldw  r0, [career + CAREER_CLUB]
        mov  r1, #0
        call load_crest
        mov  r0, #0
        mov  r1, #148
        mov  r2, #38
        mov  r3, #256
        call show_crest
        ldw  r0, [career + CAREER_CLUB]
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #160
        mov  r3, #74
        mov  r4, #WHITE
        call draw_centered
        ldw  r0, [my_league]
        call make_table
        ldw  r0, [my_place]
        call rank_of
        mov  r8, r0
        call ordinal
        movp p1, #words
        call add_text
        movp p0, #word_in
        call add_text
        ldw  r0, [my_league]
        shl  r0, #2
        ext  p0, r0
        addp p0, #league_names
        ldp  p0, [p0]
        call add_text
        movp p0, #words
        mov  r2, #160
        mov  r3, #87
        mov  r4, #GRAY
        call draw_centered
        ; What that means.
        ldw  r1, [my_league]
        and  r1, #1
        jne  @lower
        movp p0, #word_champions
        cmp  r8, #0
        jeq  @say
        movp p0, #word_relegated
        cmp  r8, #LEAGUE_CLUBS - MOVES_UP
        jgeu @say
        jmp  @stays
@lower: movp p0, #word_promoted
        cmp  r8, #MOVES_UP
        jltu @say
@stays: movp p0, #word_stays
@say:   mov  r2, #160
        mov  r3, #102
        mov  r4, #GOLD
        call draw_large_centered
        centered word_winners, 160, 130, GRAY
        ; The champions of the four countries.
        mov  r8, #0
        mov  r9, #146
@country:
        mov  r0, r8
        shl  r0, #2
        ext  p0, r0
        addp p0, #country_names
        ldp  p0, [p0]
        mov  r2, #64
        mov  r3, r9
        mov  r4, #GRAY
        call draw_text
        push r8
        push r9
        mov  r0, r8
        shl  r0, #1
        call make_table
        pop  r9
        pop  r8
        ldw  r1, [ranks]
        mov  r0, r8
        shl  r0, #1
        call club_at
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #256
        mov  r3, r9
        mov  r4, #WHITE
        call draw_ending
        add  r9, #13
        add  r8, #1
        cmp  r8, #COUNTRIES
        jne  @country
        centered word_end_keys, 160, FOOT_LINE, WHITE
        jmp  turn_page
word_in:        .byte " IN ", 0
word_champions: .byte "CHAMPIONS!", 0
word_relegated: .byte "RELEGATED", 0
word_promoted:  .byte "PROMOTED!", 0
word_stays:     .byte "STILL HERE", 0
word_winners:   .byte "CHAMPIONS", 0
word_end_keys:  .byte "A  NEXT SEASON     X  TABLE     B  MAIN MENU", 0
