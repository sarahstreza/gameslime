; The manager's job: a season in which the players change. The records of all of them are copied from the
; cartridge into work RAM, where they grow, age, get hurt and change clubs. A board watches over it.

MANAGER_MARK = $5EB1
MANAGER_SAVE = SAVE + 3072            ; after the settings and the season
BOOK_SIZE    = CLUBS * CLUB_PLAYERS * PLAYER_SIZE
        .var players_at, 4            ; the records that count: `players`, or the book
        .var book, BOOK_SIZE
        .var career_kind, 2           ; 0 for seasons alone, 1 for a manager
        .var career_match, 2          ; 1 while the match on the pitch is one of the career

; What is saved besides the career and the book.
OFFICE_MONEY    = 0                   ; in units of 10,000
OFFICE_TRUST    = 4                   ; of the board: 0 to 100, and 0 is the end
OFFICE_GOAL     = 6                   ; the lowest rank that it wants to see, 0 for the first
OFFICE_TRAINING = 8                   ; one of those below
OFFICE_WEEK     = 10                  ; another number every round, for the market
OFFICE_TIRED    = 12                  ; for each of the squad a byte, 0 to 100
OFFICE_SIZE     = 32
        .var office, OFFICE_SIZE

TRAIN_ALL     = 0
TRAIN_YOUNG   = 1
TRAIN_BACK    = 2                     ; with the keepers
TRAIN_MIDDLE  = 3
TRAIN_FRONT   = 4
TRAIN_FITNESS = 5

; PLAYER_FORM in the book: for how many rounds somebody is out, and BANNED if that is for a card.
OUT_ROUNDS = 15
BANNED     = 128

; ---- Saving

save_manager:
        copy_bytes career, MANAGER_SAVE, CAREER_SIZE
        copy_bytes office, MANAGER_SAVE + CAREER_SIZE, OFFICE_SIZE
        copy_bytes book, MANAGER_SAVE + CAREER_SIZE + OFFICE_SIZE, BOOK_SIZE
        ret
; Out: Z is set if there is one.
load_manager:
        copy_bytes MANAGER_SAVE, career, CAREER_SIZE
        copy_bytes MANAGER_SAVE + CAREER_SIZE, office, OFFICE_SIZE
        copy_bytes MANAGER_SAVE + CAREER_SIZE + OFFICE_SIZE, book, BOOK_SIZE
        ldw  r0, [career + CAREER_MARK]
        cmp  r0, #MANAGER_MARK
        ret

; The records that count now. Changes p0.
use_book:
        movp p0, #players
        stp  [players_at], p0
        ldw  r0, [career_kind]
        test r0, r0
        jeq  @done
        movp p0, #book
        stp  [players_at], p0
@done:  ret

; ---- The own squad

; In: r8 = the place in the squad. Out: p5 = the record. Changes p0 and p1.
own_record:
        ldw  r0, [career + CAREER_CLUB]
        mov  r2, #CLUB_PLAYERS
        mul  p0, r0, r2
        add  r0, r8
        record p5, r0, 3, book
        ret

; Does somebody start? In: r8 = the place in the squad. Out: r9 = 1 if so, else 0. Changes p0 and r2.
does_start:
        mov  r9, #1
        movp p0, #career + CAREER_LINEUP
@next:  ldw  r2, [p0]
        cmp  r2, r8
        jeq  @done
        addp p0, #2
        cmpp p0, #career + CAREER_LINEUP + SIDE * 2
        jne  @next
        mov  r9, #0
@done:  ret

; Whoever is out leaves the eleven, for the best on the bench who plays there. Changes everything.
mend_lineup:
        movp p7, #career + CAREER_LINEUP
@next:  ldw  r8, [p7]
        call own_record
        ldb  r4, [p5 + PLAYER_FORM]
        test r4, r4
        jeq  @fine
        ldb  r12, [p5 + PLAYER_KIND]
        shr  r12, #4
        and  r12, #3
        mov  r9, #0                   ; the best so far
        stw  [mend_from], r9
        mov  r0, #SIDE
        stw  [mend_at], r0
@bench: ldw  r0, [mend_at]
        record p0, r0, 1, career + CAREER_LINEUP
        ldw  r8, [p0]
        call own_record
        ldb  r4, [p5 + PLAYER_FORM]
        test r4, r4
        jne  @skip
        ldb  r4, [p5 + PLAYER_OVERALL]
        ldb  r5, [p5 + PLAYER_KIND]
        shr  r5, #4
        and  r5, #3
        cmp  r5, r12
        jne  @other
        add  r4, #200
@other: test r5, r5                   ; a keeper is the last choice elsewhere
        jne  @rate
        cmp  r12, #IS_KEEPER
        jeq  @rate
        mov  r4, #1
@rate:  cmp  r4, r9
        jleu @skip
        mov  r9, r4
        ldw  r0, [mend_at]
        stw  [mend_from], r0
@skip:  ldw  r0, [mend_at]
        add  r0, #1
        stw  [mend_at], r0
        cmp  r0, #CLUB_PLAYERS
        jne  @bench
        ldw  r0, [mend_from]
        test r0, r0
        jeq  @fine                    ; nobody is left
        record p0, r0, 1, career + CAREER_LINEUP
        ldw  r4, [p0]
        ldw  r5, [p7]
        stw  [p0], r5
        stw  [p7], r4
@fine:  addp p7, #2
        cmpp p7, #career + CAREER_LINEUP + SIDE * 2
        jne  @next
        ret
        .var mend_at, 2
        .var mend_from, 2

; How good the own eleven is, for matches that nobody sees: tired players count less. Changes everything.
rate_mine:
        mov  r12, #0
        movp p7, #career + CAREER_LINEUP
@next:  ldw  r8, [p7]
        call own_record
        ldb  r4, [p5 + PLAYER_OVERALL]
        add  r12, r4
        record p0, r8, 0, office + OFFICE_TIRED
        ldb  r4, [p0]
        shr  r4, #4
        sub  r12, r4
        addp p7, #2
        cmpp p7, #career + CAREER_LINEUP + SIDE * 2
        jne  @next
        ext  p0, r12
        mov  r4, #SIDE
        div  p0, p0, r4
        sub  r0, #1                   ; other clubs count their bench, which costs them 3, and are never tired
        sub  r0, #1
        mov  r4, r0
        ldw  r0, [career + CAREER_CLUB]
        record p1, r0, 0, club_rates
        stb  [p1], r4
        ret

; Before a match of the career: whoever is tired starts with less breath, and whoever is out is not there.
; Changes everything.
tire_squad:
        mov  r8, #0
@next:  call own_record
        ldw  r0, [my_side]
        mov  r2, #CLUB_PLAYERS
        mul  p0, r0, r2
        add  r0, r8
        record p7, r0, 3, squads
        record p0, r8, 0, office + OFFICE_TIRED
        ldb  r4, [p0]
        mov  r0, #160
        mul  p0, r4, r0
        mov  r4, #32767
        sub  r4, r0
        stw  [p7 + SQUAD_BREATH], r4
        ldb  r4, [p5 + PLAYER_FORM]
        test r4, r4
        jeq  @fit
        mov  r4, #GONE
        stb  [p7 + SQUAD_STATE], r4
@fit:   add  r8, #1
        cmp  r8, #CLUB_PLAYERS
        jne  @next
        ret

; ---- What happens to them in a round

PAPER_HURT   = 0                      ; what there is to report: who and a number
PAPER_BACK   = 1
PAPER_BETTER = 2
PAPER_BANNED = 3
PAPERS       = 9
        .var papers, PAPERS * 4       ; the kind, the place in the squad, and the number
        .var paper_count, 2
        .var paper_money, 4           ; what the round brought
        .var paper_trust, 2           ; and how much more the board trusts now

; In: r4 = the kind, r5 = the number, r8 = the place in the squad. Changes p0.
report:
        ldw  r0, [paper_count]
        cmp  r0, #PAPERS
        jgeu @done
        push r0
        add  r0, #1
        stw  [paper_count], r0
        pop  r0
        record p0, r0, 2, papers
        stb  [p0], r4
        stb  [p0 + 1], r8
        stw  [p0 + 2], r5
@done:  ret

; How likely somebody gets better in a round, of 65536, up to these ages.
growth:  .word 20, 12000, 23, 8400, 27, 3600, 30, 1400, 255, 0

; Nobody else gets hurt while so many are out, as with those banned there have to be eleven left.
MOST_OUT = 3
        .var out_count, 2

; A round has passed. Changes everything.
squad_week:
        mov  r12, #0
        mov  r8, #0
@count: call own_record
        ldb  r4, [p5 + PLAYER_FORM]
        test r4, r4
        jeq  @well
        add  r12, #1
@well:  add  r8, #1
        cmp  r8, #CLUB_PLAYERS
        jne  @count
        stw  [out_count], r12
        mov  r8, #0
@player:
        call own_record
        call does_start
        ; Is somebody out?
        ldb  r4, [p5 + PLAYER_FORM]
        mov  r5, r4
        and  r5, #OUT_ROUNDS
        jeq  @fit
        sub  r4, #1
        sub  r5, #1
        jeq  @back
        stb  [p5 + PLAYER_FORM], r4
        cmp  r4, #BANNED + 1
        jne  @rest
        mov  r4, #PAPER_BANNED
        call report
        jmp  @rest
@back:  stb  [p5 + PLAYER_FORM], r5
        mov  r4, #PAPER_BACK
        call report
@rest:  mov  r9, #0
        call @tire
        jmp  @next
@fit:   call @tire
        test r9, r9
        jeq  @grow
        ; Whoever plays can get hurt, and more so when tired.
        record p0, r8, 0, office + OFFICE_TIRED
        ldb  r4, [p0]
        mov  r0, #25
        mul  p0, r4, r0
        add  r0, #500
        ldw  r4, [RANDOM]
        cmp  r4, r0
        jgeu @grow
        ldw  r4, [out_count]
        cmp  r4, #MOST_OUT
        jgeu @grow
        add  r4, #1
        stw  [out_count], r4
        ldw  r5, [RANDOM]
        mov  r4, r5
        and  r5, #3
        add  r5, #1
        and  r4, #$70
        jne  @short
        add  r5, #5                   ; one in eight for longer
@short: stb  [p5 + PLAYER_FORM], r5
        mov  r4, #PAPER_HURT
        call report
        jmp  @next
@grow:  call @learn
@next:  add  r8, #1
        cmp  r8, #CLUB_PLAYERS
        jne  @player
        ret

; Tiredness goes down by itself, and up with every match. In: r9 = 1 for who played.
@tire:  record p0, r8, 0, office + OFFICE_TIRED
        ldb  r4, [p0]
        ldw  r5, [office + OFFICE_TRAINING]
        mov  r2, #5                   ; eighths that stay
        cmp  r5, #TRAIN_FITNESS
        jne  @usual
        mov  r2, #4
@usual: mov  r5, r4
        mov  r4, #0
@eighth:
        add  r4, r5
        sub  r2, #1
        jne  @eighth
        shr  r4, #3
        test r9, r9
        jeq  @set
        add  r4, #18
        ldb  r5, [p5 + PLAYER_AGE]
        cmp  r5, #31
        jltu @set
        add  r4, #5
@set:   stb  [p0], r4
        ret

@learn: ldb  r4, [p5 + PLAYER_OVERALL]
        ldb  r5, [p5 + PLAYER_POTENTIAL]
        cmp  r4, r5
        jgeu @done
        movp p0, #growth
        ldb  r4, [p5 + PLAYER_AGE]
@age:   ldw  r5, [p0]
        cmp  r4, r5
        jleu @here
        addp p0, #4
        jmp  @age
@here:  ldw  r7, [p0 + 2]
        ; How much of it, by what is trained. 256 is all.
        ldw  r5, [office + OFFICE_TRAINING]
        mov  r2, #256
        cmp  r5, #TRAIN_ALL
        jeq  @share
        mov  r2, #100
        cmp  r5, #TRAIN_FITNESS
        jeq  @share
        mov  r2, #150
        cmp  r5, #TRAIN_YOUNG
        jne  @position
        cmp  r4, #22
        jgtu @share
        mov  r2, #460
        jmp  @share
@position:
        ldb  r4, [p5 + PLAYER_KIND]
        shr  r4, #4
        and  r4, #3
        jne  @field
        mov  r4, #IS_DEFENDER
@field: add  r4, #TRAIN_BACK - IS_DEFENDER
        cmp  r4, r5
        jne  @share
        mov  r2, #520
@share: test r9, r9                   ; playing teaches most
        jeq  @try
        add  r2, #90
@try:   mulq r7, r7, r2
        ldw  r4, [RANDOM]
        cmp  r4, r7
        jgeu @done
        ldb  r5, [p5 + PLAYER_OVERALL]
        add  r5, #1
        stb  [p5 + PLAYER_OVERALL], r5
        mov  r4, #PAPER_BETTER
        jmp  report
@done:  ret

; Whoever was sent off misses the next match. Changes everything.
ban_players:
        mov  r8, #0
@next:  ldw  r0, [my_side]
        mov  r2, #CLUB_PLAYERS
        mul  p0, r0, r2
        add  r0, r8
        record p7, r0, 3, squads
        ldb  r4, [p7 + SQUAD_CARDS]
        cmp  r4, #2
        jne  @fine
        call own_record
        mov  r4, #BANNED + 2          ; this round, and then one more
        stb  [p5 + PLAYER_FORM], r4
@fine:  add  r8, #1
        cmp  r8, #CLUB_PLAYERS
        jne  @next
        ret

; Everything that a round does to a manager. Changes everything.
pass_week:
        mov  r0, #0
        stw  [paper_count], r0
        call board_week
        call squad_week
        ldw  r0, [RANDOM]
        stw  [office + OFFICE_WEEK], r0
        ret

; ---- The board and the money

; All money goes with what a player as good as the club is worth, or small clubs would buy a new team every year.
GATE       = 24                       ; a match at home brings that part of it, and a little more
GATE_MORE  = 3
WIN        = 60                       ; and so does a win
WIN_MORE   = 2
PRIZE      = 16                       ; and every rank above the last at the end of a season
PRIZE_MORE = 2
FIRST_TRUST = 60

; A part of what a player as good as the own club is worth. In: r4 = the part, r5 = what comes on top.
; Out: p0. Changes p1.
club_money:
        ldw  r0, [career + CAREER_CLUB]
        record p1, r0, 0, club_rates
        ldb  r0, [p1]
        call worth_of
        div  p0, p0, r4
        ext  p1, r5
        addp p0, p1
        ret

; What the board thinks of the round. The result is known. Changes everything.
board_week:
        movp p0, #0
        stp  [paper_money], p0
        ldw  r0, [my_league]
        ldw  r1, [career + CAREER_ROUND]
        sub  r1, #1                   ; it is over
        ldw  r2, [my_match]
        call result_at
        ldb  r4, [p0]
        mov  r5, r4
        shr  r4, #4
        and  r5, #15
        ; The gate at home.
        ldw  r0, [my_side]
        test r0, r0
        jne  @away
        push r4
        push r5
        mov  r4, #GATE
        mov  r5, #GATE_MORE
        call club_money
        stp  [paper_money], p0
        pop  r5
        pop  r4
        jmp  @judge
@away:  mov  r0, r4
        mov  r4, r5
        mov  r5, r0
@judge: ; r4 = the own goals, r5 = theirs. How much better are the others?
        push r4
        push r5
        ldw  r0, [my_league]
        ldw  r1, [home_place]
        ldw  r2, [my_side]
        test r2, r2
        jne  @theirs
        ldw  r1, [away_place]
@theirs:
        call club_at
        record p1, r0, 0, club_rates
        ldb  r6, [p1]
        ldw  r0, [career + CAREER_CLUB]
        record p1, r0, 0, club_rates
        ldb  r0, [p1]
        sub  r6, r0
        pop  r5
        pop  r4
        mov  r7, #0
        cmp  r6, #3
        jles @even
        mov  r7, #3                   ; a win is worth more, and the rest is no shame
@even:  cmp  r4, r5
        jeq  @drawn
        jltu @lost
        add  r7, #5
        mov  r4, #WIN
        mov  r5, #WIN_MORE
        call club_money
        ldp  p1, [paper_money]
        addp p0, p1
        stp  [paper_money], p0
        jmp  @trust
@drawn: sub  r7, #1
        jmp  @trust
@lost:  sub  r7, #6
@trust: stw  [paper_trust], r7
        ldp  p0, [office + OFFICE_MONEY]
        ldp  p1, [paper_money]
        addp p0, p1
        stp  [office + OFFICE_MONEY], p0
; In: r7 = how much more the board trusts. Changes r0.
change_trust:
        ldw  r0, [office + OFFICE_TRUST]
        add  r0, r7
        limit_word r0, 0, 100
        stw  [office + OFFICE_TRUST], r0
        ret

; What the board wants from this season: about what the club is good for. Needs `find_mine` and
; `rate_clubs`. Changes everything.
set_goal:
        ldw  r0, [career + CAREER_CLUB]
        record p1, r0, 0, club_rates
        ldb  r9, [p1]
        mov  r8, #0
        mov  r10, #0                  ; how many are better
@next:  ldw  r0, [my_league]
        mov  r1, r8
        call club_at
        record p1, r0, 0, club_rates
        ldb  r4, [p1]
        cmp  r4, r9
        jleu @worse
        add  r10, #1
@worse: add  r8, #1
        cmp  r8, #LEAGUE_CLUBS
        jne  @next
        add  r10, #2
        cmp  r10, #3
        jgtu @not_first
        mov  r10, #1
@not_first:
        limit_word r10, 1, LEAGUE_CLUBS - MOVES_UP - 1
        stw  [office + OFFICE_GOAL], r10
        ret

; At the end of a season: money by the rank, and what the board thinks of it. Needs `find_mine`.
; Changes everything.
board_year:
        ldw  r0, [my_league]
        call make_table
        ldw  r0, [my_place]
        call rank_of
        mov  r8, r0
        mov  r4, #PRIZE
        mov  r5, #PRIZE_MORE
        call club_money
        mov  r4, #LEAGUE_CLUBS - 1
        sub  r4, r8
        mul  p1, r0, r4
        ldp  p0, [office + OFFICE_MONEY]
        addp p0, p1
        stp  [office + OFFICE_MONEY], p0
        mov  r7, #25
        ldw  r0, [office + OFFICE_GOAL]
        cmp  r8, r0
        jleu change_trust
        mov  r7, #-30
        jmp  change_trust

; ---- A job begins

; In: r0 = the club. Its records are in the book. Changes everything.
take_job:
        stw  [career + CAREER_CLUB], r0
        movp p6, #teams
        call take_club
        mov  r0, #0
        call keep_team
        fill_bytes 0, office, OFFICE_SIZE
        mov  r0, #FIRST_TRUST
        stw  [office + OFFICE_TRUST], r0
        ldw  r0, [RANDOM]
        stw  [office + OFFICE_WEEK], r0
        call rate_clubs
        call find_mine
        call set_goal
        ; Money for one good player.
        ldw  r0, [career + CAREER_CLUB]
        record p1, r0, 0, club_rates
        ldb  r0, [p1]
        add  r0, #3
        call worth_of
        movp p1, p0
        shrp p1, #1
        addp p0, p1
        stp  [office + OFFICE_MONEY], p0
        ret

; The first job. In: r0 = the club. Changes everything.
first_job:
        push r0
        copy_bytes players, book, BOOK_SIZE
        call use_book
        pop  r0
        call take_job
        jmp  save_season

; ---- What players are worth

; By how good somebody is, from 30 on.
worths:
        .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
        .word 1, 2, 2, 2, 3, 3, 4, 5, 6, 7
        .word 8, 10, 12, 14, 17, 20, 24, 29, 35, 42
        .word 50, 60, 72, 86, 102, 122, 147, 175, 210, 251
        .word 300, 359, 429, 514, 614, 735, 879, 1052, 1258, 1505
        .word 1800, 2153, 2576, 3081, 3686, 4409, 5274, 6309, 7547, 9028
        .word 10800, 12919, 15454, 18487, 22115, 26454, 31646, 37856, 45284, 54170

; In: r0 = how good. Out: p0 = the worth, in units of 10,000. Changes nothing else.
worth_of:
        limit_word r0, 30, 99
        sub  r0, #30
        shl  r0, #1
        ext  p0, r0
        addp p0, #worths
        ldw  r0, [p0]
        ext  p0, r0
        ret

; What somebody costs. In: p5 = the record. Out: p0 = the worth. Changes p1 and p2.
price_of:
        ldb  r4, [p5 + PLAYER_AGE]
        ldb  r0, [p5 + PLAYER_OVERALL]
        cmp  r4, #24
        jgeu @grown
        ; The young ones for what they can become.
        ldb  r5, [p5 + PLAYER_POTENTIAL]
        sub  r5, r0
        jles @grown
        shr  r5, #1
        add  r0, r5
@grown: call worth_of
        mov  r2, #256
        cmp  r4, #30
        jltu @share
        mov  r2, #170
        cmp  r4, #32
        jltu @share
        mov  r2, #100
        cmp  r4, #34
        jltu @share
        mov  r2, #45
@share: mul  p0, r0, r2
        shrp p0, #8
        cmpp p0, #1
        jgeu @done
        movp p0, #1
@done:  ret

; Money as a text, such as "12.3 M" or "450 K". In: p0 = units of 10,000, which may be less than 0.
; Out: p0 = the text. Changes p1 to p3.
money_text:
        movp p1, #money_words
        cmpp p0, #0
        jges @positive
        negp p0
        mov  r4, #'-'
        stb  [p1], r4
        addp p1, #1
@positive:
        cmpp p0, #100
        jltu @small
        mov  r4, #10
        div  p0, p0, r4
        mov  r4, #10
        mod  r5, p0, r4
        push r5
        div  p0, p0, r4
        pushp p1
        call number_text
        popp p1
        call add_text
        mov  r4, #'.'
        stb  [p1], r4
        pop  r5
        add  r5, #'0'
        stb  [p1 + 1], r5
        addp p1, #2
        movp p0, #word_million
        jmp  @unit
@small: mov  r4, #10
        mov  r5, r0
        mul  p0, r5, r4
        pushp p1
        call number_text
        popp p1
        call add_text
        movp p0, #word_thousand
@unit:  call add_text
        movp p0, #money_words
        ret
        .var money_words, 24
word_million:  .byte " M", 0
word_thousand: .byte " K", 0

; ---- Between two seasons

        .var summer_club, 2           ; the next club whose players get older

summer_begins:
        call find_mine
        call board_year
        call move_clubs
        mov  r0, #0
        stw  [summer_club], r0
        movp p0, #summer
        stp  [stage], p0
        ret

; The players of half a league in each frame, as all at once would take too long.
summer: call circle_camera
        ldw  r0, [summer_club]
        mov  r2, #CLUB_PLAYERS
        mul  p0, r0, r2
        record p5, r0, 3, book
        mov  r12, #LEAGUE_CLUBS / 2 * CLUB_PLAYERS
@next:  call get_older
        addp p5, #PLAYER_SIZE
        sub  r12, #1
        jne  @next
        ldw  r0, [summer_club]
        add  r0, #LEAGUE_CLUBS / 2
        stw  [summer_club], r0
        cmp  r0, #CLUBS
        jne  @done
        fill_bytes 0, office + OFFICE_TIRED, CLUB_PLAYERS
        call find_mine                ; perhaps in another league
        call rate_clubs
        call set_goal
        call new_year
        ldw  r0, [office + OFFICE_TRUST]
        cmp  r0, #OFFER_TRUST
        jltu @hub
        movp p0, #offers_begin
        jmp  go_to
@hub:   movp p0, #hub_begins
        jmp  go_to
@done:  ret

; A year for one player. In: p5 = the record. Changes p0 to p3 and r8, r9.
get_older:
        mov  r4, #0
        stb  [p5 + PLAYER_FORM], r4
        ldb  r8, [p5 + PLAYER_AGE]
        add  r8, #1
        stb  [p5 + PLAYER_AGE], r8
        ldb  r9, [p5 + PLAYER_OVERALL]
        ldb  r4, [p5 + PLAYER_KIND]
        and  r4, #$30
        jne  @field
        sub  r8, #3                   ; keepers last longer
@field: cmp  r8, #36
        jgeu @retire
        cmp  r8, #31
        jgeu @worse
        ; Better, if they have it in them.
        mov  r2, #3
        cmp  r8, #22
        jltu @learn
        mov  r2, #1
        cmp  r8, #28
        jgeu @done
@learn: ldw  r4, [RANDOM]
        and  r4, r2
        add  r9, r4
        ldb  r5, [p5 + PLAYER_POTENTIAL]
        cmp  r9, r5
        jleu @set
        ldb  r9, [p5 + PLAYER_OVERALL]
        jmp  @set
@worse: ldw  r4, [RANDOM]
        and  r4, #1
        sub  r9, r4
        cmp  r8, #33
        jltu @set
        sub  r9, #2
@set:   limit_word r9, 30, 99
        stb  [p5 + PLAYER_OVERALL], r9
@done:  ret
@retire:
        ; Somebody of 17 or 18 comes for them, from the same list of names.
        ldw  r4, [RANDOM]
        and  r4, #63
        stb  [p5 + PLAYER_NAME], r4
        ldw  r4, [RANDOM]
        and  r4, #15
        ldb  r5, [p5 + PLAYER_FIRST]
        and  r5, #$E0
        or   r5, r4
        stb  [p5 + PLAYER_FIRST], r5
        ldw  r4, [RANDOM]
        and  r4, #1
        add  r4, #17
        stb  [p5 + PLAYER_AGE], r4
        ldb  r5, [p5 + PLAYER_KIND]
        and  r5, #$30
        ldw  r4, [RANDOM]
        and  r4, #7
        or   r5, r4
        stb  [p5 + PLAYER_KIND], r5
        ; Clubs find players about as good as they always had, or as good as whoever leaves, so that all of
        ; soccer gets neither better nor worse over the years.
        movp p0, p5
        subp p0, #book
        addp p0, #players
        ldb  r4, [p0 + PLAYER_OVERALL]
        cmp  r9, r4
        jgeu @base
        mov  r9, r4
@base:  ldw  r4, [RANDOM]
        and  r4, #15
        sub  r4, #4
        add  r9, r4
        limit_word r9, 40, 97
        stb  [p5 + PLAYER_POTENTIAL], r9
        ldw  r4, [RANDOM]
        and  r4, #7
        add  r4, #8
        sub  r9, r4
        stb  [p5 + PLAYER_OVERALL], r9
        ret

; ---- The pages

; What the round did. The page after the results.
report_begins:
        call draw_report
        movp p0, #report_page
        stp  [stage], p0
        ret
report_page:
        call circle_camera
        ldw  r0, [keys]
        test r0, #PAD_A | PAD_B | PAD_START
        jeq  @done
        effect sound_choose
        movp p0, #hub_begins
        jmp  go_to
@done:  ret

draw_report:
        movp p0, #word_report
        call draw_head
        box  30, 30, 260, 186, COLOR_DEEP
        text word_income, 44, 38, GRAY
        ldp  p0, [paper_money]
        call money_text
        mov  r2, #276
        mov  r3, #38
        mov  r4, #WHITE
        call draw_ending
        text word_trust, 44, 52, GRAY
        mov  r9, #52
        call draw_trust
        ldw  r8, [paper_count]
        test r8, r8
        jeq  @quiet
        mov  r8, #0
        mov  r9, #76
@next:  stw  [report_at], r8
        record p7, r8, 2, papers
        ldb  r8, [p7 + 1]
        call own_record
        movp p0, p5
        call player_name
        mov  r2, #44
        mov  r3, r9
        mov  r4, #WHITE
        call draw_text
        ; "HURT, OUT FOR 3", "IS BACK", "NOW 78", "BANNED"
        ldb  r0, [p7]
        push r0
        shl  r0, #2
        ext  p0, r0
        addp p0, #paper_words
        ldp  p0, [p0]
        movp p1, #words
        call add_text
        pop  r4
        cmp  r4, #PAPER_BACK
        jeq  @said
        cmp  r4, #PAPER_BANNED
        jeq  @said
        ldw  r0, [p7 + 2]
        ext  p0, r0
        pushp p1
        call number_text
        popp p1
        call add_text
@said:  ldb  r0, [p7]
        mov  r4, #GOLD
        cmp  r0, #PAPER_BETTER
        jeq  @ink
        mov  r4, #WHITE
        cmp  r0, #PAPER_BACK
        jeq  @ink
        mov  r4, #GRAY
@ink:   movp p0, #words
        mov  r2, #276
        mov  r3, r9
        call draw_ending
        add  r9, #15
        ldw  r8, [report_at]
        add  r8, #1
        ldw  r0, [paper_count]
        cmp  r8, r0
        jne  @next
        jmp  @foot
@quiet: centered word_quiet, 160, 116, GRAY
@foot:  centered word_go, 160, FOOT_LINE, WHITE
        jmp  turn_page
        .var report_at, 2
paper_words: .long word_hurt, word_fit, word_better, word_banned
word_report: .byte "REPORT", 0
word_income: .byte "INCOME", 0
word_trust:  .byte "THE BOARD'S TRUST", 0
word_hurt:   .byte "HURT, ROUNDS OUT: ", 0
word_fit:    .byte "BACK AGAIN", 0
word_better: .byte "BETTER, NOW ", 0
word_banned: .byte "BANNED FOR A ROUND", 0
word_quiet:  .byte "NOTHING NEW ABOUT THE PLAYERS", 0

; A bar for the trust of the board, that ends at column 276. In: r9 = the line. Changes p0 to p3.
draw_trust:
        mov  r0, #176
        mov  r1, r9
        add  r1, #1
        mov  r2, #100
        mov  r3, #6
        mov  r4, #COLOR_PANEL
        call draw_box
        ldw  r2, [office + OFFICE_TRUST]
        test r2, r2
        jeq  @done
        mov  r4, #COLOR_GREEN
        cmp  r2, #30
        jgeu @color
        mov  r4, #COLOR_RED
@color: mov  r0, #176
        mov  r1, r9
        add  r1, #1
        mov  r3, #6
        call draw_box
@done:  ret

; ---- The office: what the board wants, the money and the training

office_begins:
        begin_list office_lines, OFFICE_LINES, 50, 150, 220
        call draw_office
        movp p0, #office_page
        stp  [stage], p0
        ret
office_lines:
        line word_training, office + OFFICE_TRAINING, values_training
        line word_back, 0, 0
OFFICE_LINES = 2
values_training: .word 6, 0
        .long word_everybody, word_the_young, word_the_back, word_the_middle, word_the_front, word_fitness
word_office:     .byte "OFFICE", 0
word_training:   .byte "TRAINING", 0
word_everybody:  .byte "EVERYBODY", 0
word_the_young:  .byte "THE YOUNG", 0
word_the_back:   .byte "DEFENSE", 0
word_the_middle: .byte "MIDFIELD", 0
word_the_front:  .byte "ATTACK", 0
word_fitness:    .byte "FITNESS", 0
word_wants:      .byte "THE BOARD WANTS YOU TO", 0
word_promotion:  .byte "WIN PROMOTION", 0
word_stay_up:    .byte "STAY IN THE LEAGUE", 0
word_be:         .byte "BE ", 0
word_or_better:  .byte " OR BETTER", 0
word_money:      .byte "FOR TRANSFERS", 0

; What the board wants, as a text. Out: p0. Changes p1 and p2.
goal_text:
        ldw  r0, [office + OFFICE_GOAL]
        ldw  r1, [my_league]
        test r1, #1
        jeq  @upper
        cmp  r0, #MOVES_UP - 1
        jne  @rank
        movp p0, #word_promotion
        ret
@upper: cmp  r0, #LEAGUE_CLUBS - MOVES_UP - 1
        jne  @rank
        movp p0, #word_stay_up
        ret
@rank:  push r0
        movp p0, #word_be
        movp p1, #words
        call add_text
        pop  r0
        call ordinal
        call add_text
        movp p0, #word_or_better
        call add_text
        movp p0, #words
        ret

draw_office:
        movp p0, #word_office
        call draw_head
        box  40, 40, 240, 146, COLOR_DEEP
        centered word_wants, 160, 50, GRAY
        call goal_text
        mov  r2, #160
        mov  r3, #64
        mov  r4, #GOLD
        call draw_centered
        text word_trust, 52, 88, GRAY
        mov  r9, #88
        call draw_trust
        text word_money, 52, 106, GRAY
        ldp  p0, [office + OFFICE_MONEY]
        call money_text
        mov  r2, #276
        mov  r3, #106
        mov  r4, #WHITE
        call draw_ending
        call draw_list
        centered word_change, 160, FOOT_LINE, WHITE
        jmp  turn_page

office_page:
        call circle_camera
        call use_list
        push r0
        test r1, r1
        jeq  @same
        call draw_office
@same:  pop  r0
        cmp  r0, #1
        jeq  @back
        ldw  r1, [keys]
        test r1, #PAD_B
        jeq  @done
@back:  effect sound_choose
        call save_season
        movp p0, #hub_begins
        jmp  go_to
@done:  ret

; ---- Transfers. Clubs only exchange players of the same position, so that every squad stays whole, and
; the difference is paid.

OFFERS = 12
        .var market_position, 2
        .var market_row, 2
        .var market_count, 2
        .var market, OFFERS * 2       ; players by their number among all
        .var market_seed, 2
        .var leaver_count, 2          ; the own players of that position,
        .var leaver_row, 2
        .var leavers, CLUB_PLAYERS * 2 ; by their places in the squad

; A number that follows from the seed. Out: r0. Changes r1.
market_random:
        ldw  r0, [market_seed]
        mov  r1, r0
        shr  r0, #1
        test r1, #1
        jeq  @even
        xor  r0, #$B400
@even:  stw  [market_seed], r0
        ret

; Who can be had this week: the same ones however often somebody looks. Changes everything.
find_market:
        ldw  r0, [office + OFFICE_WEEK]
        ldw  r1, [market_position]
        shl  r1, #9
        xor  r0, r1
        or   r0, #2
        stw  [market_seed], r0
        mov  r0, #0
        stw  [market_count], r0
        ldw  r0, [career + CAREER_CLUB]
        record p1, r0, 0, club_rates
        ldb  r12, [p1]
        mov  r8, #900                 ; tries
@again: sub  r8, #1
        jeq  @done
        call market_random
        ext  p0, r0
        mov  r4, #CLUBS * CLUB_PLAYERS
        mod  r9, p0, r4
        record p7, r9, 3, book
        ldb  r4, [p7 + PLAYER_KIND]
        shr  r4, #4
        and  r4, #3
        ldw  r0, [market_position]
        cmp  r4, r0
        jne  @again
        ; Neither far worse than the own squad nor far better.
        ldb  r4, [p7 + PLAYER_OVERALL]
        sub  r4, r12
        cmp  r4, #-5
        jlts @again
        cmp  r4, #12
        jgts @again
        ; Not one of the own ones, and nobody twice.
        ext  p0, r9
        mov  r4, #CLUB_PLAYERS
        div  p0, p0, r4
        ldw  r4, [career + CAREER_CLUB]
        cmp  r0, r4
        jeq  @again
        movp p1, #market
        ldw  r6, [market_count]
@twice: test r6, r6
        jeq  @new
        ldw  r0, [p1]
        cmp  r0, r9
        jeq  @again
        addp p1, #2
        sub  r6, #1
        jmp  @twice
@new:   stw  [p1], r9
        ldw  r0, [market_count]
        add  r0, #1
        stw  [market_count], r0
        cmp  r0, #OFFERS
        jne  @again
@done:  ret

; The own players who could go for one of them. Changes everything.
find_leavers:
        mov  r0, #0
        stw  [leaver_count], r0
        mov  r8, #0
@next:  call own_record
        ldb  r4, [p5 + PLAYER_KIND]
        shr  r4, #4
        and  r4, #3
        ldw  r0, [market_position]
        cmp  r4, r0
        jne  @skip
        ldw  r0, [leaver_count]
        record p1, r0, 1, leavers
        stw  [p1], r8
        add  r0, #1
        stw  [leaver_count], r0
@skip:  add  r8, #1
        cmp  r8, #CLUB_PLAYERS
        jne  @next
        ret

market_begins:
        mov  r0, #0
        stw  [market_row], r0
        call find_market
        call draw_market
        movp p0, #market_page
        stp  [stage], p0
        ret

        ; The heads of the columns, and one number of a row.
        .macro row_number right, ink
        call number_text
        mov  r2, #\right
        mov  r3, r9
        mov  r4, #\ink
        call draw_ending
        .endm

; The name, the age and how good somebody is and can become. In: p5 = the record, r9 = the line.
; Changes p0 to p3.
draw_player:
        movp p0, p5
        call player_name
        mov  r2, #18
        mov  r3, r9
        mov  r4, #WHITE
        call draw_text
        ldb  r0, [p5 + PLAYER_AGE]
        ext  p0, r0
        row_number 124, GRAY
        ldb  r0, [p5 + PLAYER_OVERALL]
        ext  p0, r0
        row_number 146, GOLD
        ldb  r0, [p5 + PLAYER_POTENTIAL]
        ldb  r1, [p5 + PLAYER_OVERALL]
        cmp  r0, r1
        jgeu @more
        mov  r0, r1
@more:  ext  p0, r0
        row_number 168, GRAY
        ret

; The line behind the chosen row. In: r9 = the line.
draw_row_box:
        mov  r0, #12
        mov  r1, r9
        sub  r1, #2
        mov  r2, #296
        mov  r3, #13
        mov  r4, #COLOR_LIGHT
        jmp  draw_box

draw_market:
        movp p0, #word_transfers
        call draw_head
        box  12, 26, 296, 196, COLOR_DEEP
        ldw  r0, [market_position]
        shl  r0, #2
        ext  p0, r0
        addp p0, #market_names
        ldp  p0, [p0]
        mov  r2, #160
        mov  r3, #29
        mov  r4, #GOLD
        call draw_centered
        ldp  p0, [office + OFFICE_MONEY]
        call money_text
        mov  r2, #302
        mov  r3, #29
        mov  r4, #WHITE
        call draw_ending
        column word_age, 124
        column word_now, 146
        column word_can, 168
        column word_price, 302
        mov  r8, #0
        mov  r9, #TABLE_TOP
@row:   ldw  r0, [market_count]
        cmp  r8, r0
        jeq  @foot
        ldw  r0, [market_row]
        cmp  r8, r0
        jne  @plain
        call draw_row_box
@plain: record p7, r8, 1, market
        ldw  r0, [p7]
        record p5, r0, 3, book
        call draw_player
        ldw  r0, [p7]
        ext  p0, r0
        mov  r2, #CLUB_PLAYERS
        div  p0, p0, r2
        call club_record
        ldw  r4, [p0 + CLUB_SHORT]
        stw  [words], r4
        ldw  r4, [p0 + CLUB_SHORT + 2]
        stw  [words + 2], r4
        movp p0, #words
        mov  r2, #190
        mov  r3, r9
        mov  r4, #GRAY
        call draw_text
        call price_of
        call asked_for
        call money_text
        mov  r2, #302
        mov  r3, r9
        mov  r4, #WHITE
        call draw_ending
        add  r9, #TABLE_LINE
        add  r8, #1
        jmp  @row
@foot:  centered word_market, 160, FOOT_LINE, WHITE
        jmp  turn_page
market_names: .long word_keepers, word_defenders, word_midfielders, word_forwards
word_transfers:   .byte "TRANSFERS", 0
word_keepers:     .byte "KEEPERS", 0
word_defenders:   .byte "DEFENDERS", 0
word_midfielders: .byte "MIDFIELDERS", 0
word_forwards:    .byte "FORWARDS", 0
word_age:         .byte "AGE", 0
word_now:         .byte "NOW", 0
word_can:         .byte "MAX", 0
word_price:       .byte "PRICE", 0
word_market:      .byte "< >  POSITION     A  CHOOSE     B  BACK", 0

; A club asks for a tenth more than somebody is worth. In and out: p0. Changes p1 and r4.
asked_for:
        movp p1, p0
        mov  r4, #10
        div  p1, p1, r4
        addp p0, p1
        ret

market_page:
        call circle_camera
        ldw  r1, [keys]
        test r1, #PAD_B | PAD_START
        jne  @back
        test r1, #PAD_LEFT | PAD_RIGHT
        jne  @position
        ldw  r0, [market_count]
        test r0, r0
        jeq  @done
        test r1, #PAD_A
        jne  @choose
        ldw  r2, [market_row]
        call @move
        jeq  @done
        stw  [market_row], r2
        effect sound_move
        jmp  draw_market
@position:
        ldw  r0, [market_position]
        add  r0, #1
        test r1, #PAD_LEFT
        jeq  @set
        sub  r0, #2
@set:   and  r0, #3
        stw  [market_position], r0
        effect sound_move
        jmp  market_begins
@choose:
        effect sound_choose
        movp p0, #exchange_begins
        jmp  go_to
@back:  effect sound_choose
        movp p0, #hub_begins
        jmp  go_to
@done:  ret
; Up or down in a list. In: r1 = the keys, r2 = the row, r0 = how many. Out: Z is clear if it moved.
@move:  test r1, #PAD_UP
        jeq  @down
        sub  r2, #1
        jges @moved
        mov  r2, r0
        sub  r2, #1
        jmp  @moved
@down:  test r1, #PAD_DOWN
        jeq  @still
        add  r2, #1
        cmp  r2, r0
        jltu @moved
        mov  r2, #0
@moved: test r1, r1
        ret
@still: cmp  r0, r0
        ret

; Who goes for whom.
exchange_begins:
        mov  r0, #0
        stw  [leaver_row], r0
        stw  [too_dear], r0
        call find_leavers
        call draw_exchange
        movp p0, #exchange
        stp  [stage], p0
        ret
        .var too_dear, 2              ; 1 after a try without enough money

; The record of whoever is wanted. Out: p7. Changes p0.
wanted_record:
        ldw  r0, [market_row]
        record p0, r0, 1, market
        ldw  r0, [p0]
        record p7, r0, 3, book
        ret

; What an exchange costs. In: p5 = the record of who goes, p7 = of who comes. Out: p0, less than 0 if it
; brings money. Changes p1 and p2.
exchange_cost:
        call price_of
        ; A tenth less than they are worth.
        movp p1, p0
        mov  r4, #10
        div  p1, p1, r4
        subp p0, p1
        pushp p5
        pushp p0
        movp p5, p7
        call price_of
        call asked_for
        popp p1
        popp p5
        subp p0, p1
        ret

draw_exchange:
        movp p0, #word_exchange
        call draw_head
        box  12, 26, 296, 196, COLOR_DEEP
        text word_comes, 18, 31, GRAY
        ldp  p0, [office + OFFICE_MONEY]
        call money_text
        mov  r2, #302
        mov  r3, #31
        mov  r4, #WHITE
        call draw_ending
        column word_age, 124
        column word_now, 146
        column word_can, 168
        call wanted_record
        movp p5, p7
        mov  r9, #TABLE_TOP
        call draw_player
        text word_goes, 18, 78, GRAY
        movp p0, #word_costs
        mov  r2, #302
        mov  r3, #78
        mov  r4, #GRAY
        call draw_ending
        mov  r8, #0
        mov  r9, #92
@row:   stw  [report_at], r8
        ldw  r0, [leaver_count]
        cmp  r8, r0
        jeq  @foot
        ldw  r0, [leaver_row]
        cmp  r8, r0
        jne  @plain
        call draw_row_box
@plain: record p0, r8, 1, leavers
        ldw  r8, [p0]
        call own_record
        call draw_player
        call wanted_record
        call exchange_cost
        call money_text
        mov  r2, #302
        mov  r3, r9
        mov  r4, #WHITE
        call draw_ending
        add  r9, #TABLE_LINE
        ldw  r8, [report_at]
        add  r8, #1
        jmp  @row
@foot:  ldw  r0, [too_dear]
        test r0, r0
        jne  @dear
        centered word_exchanges, 160, FOOT_LINE, WHITE
        jmp  turn_page
@dear:  centered word_too_dear, 160, FOOT_LINE, GOLD
        jmp  turn_page
word_exchange:  .byte "EXCHANGE", 0
word_comes:     .byte "WHO COMES", 0
word_goes:      .byte "WHO GOES FOR THEM?", 0
word_costs:     .byte "YOU PAY", 0
word_exchanges: .byte "A  EXCHANGE     B  BACK", 0
word_too_dear:  .byte "THERE IS NOT ENOUGH MONEY FOR THAT", 0

exchange:
        call circle_camera
        ldw  r1, [keys]
        test r1, #PAD_B | PAD_START
        jne  @back
        test r1, #PAD_A
        jne  @do_it
        ldw  r0, [leaver_count]
        ldw  r2, [leaver_row]
        test r1, #PAD_UP
        jeq  @down
        sub  r2, #1
        jges @moved
        mov  r2, r0
        sub  r2, #1
        jmp  @moved
@down:  test r1, #PAD_DOWN
        jeq  @done
        add  r2, #1
        cmp  r2, r0
        jltu @moved
        mov  r2, #0
@moved: stw  [leaver_row], r2
        mov  r0, #0
        stw  [too_dear], r0
        effect sound_move
        jmp  draw_exchange
@back:  effect sound_choose
        call draw_market
        movp p0, #market_page
        stp  [stage], p0
        ret
@do_it: ldw  r0, [leaver_row]
        record p0, r0, 1, leavers
        ldw  r8, [p0]
        call own_record
        call wanted_record
        call exchange_cost
        ldp  p1, [office + OFFICE_MONEY]
        subp p1, p0
        cmpp p1, #0
        jges @paid
        cmpp p0, #0
        jles @paid                    ; it brings money
        mov  r0, #1
        stw  [too_dear], r0
        effect sound_move
        jmp  draw_exchange
@paid:  stp  [office + OFFICE_MONEY], p1
        call swap_records
        call save_season
        effect sound_choose
        movp p0, #market_begins
        jmp  go_to
@done:  ret

; Two players change places in the book. In: p5 and p7 = their records, r8 = the place in the own squad.
; Changes p0 to p3.
swap_records:
        mov  r4, #0
        stb  [p5 + PLAYER_FORM], r4
        stb  [p7 + PLAYER_FORM], r4
        record p0, r8, 0, office + OFFICE_TIRED
        stb  [p0], r4
        ldp  p0, [p5]
        ldp  p1, [p7]
        stp  [p5], p1
        stp  [p7], p0
        ldp  p0, [p5 + 4]
        ldp  p1, [p7 + 4]
        stp  [p5 + 4], p1
        stp  [p7 + 4], p0
        ; Their goals of this season go with them.
        movp p0, p5
        subp p0, #book
        shrp p0, #3
        addp p0, #career + CAREER_GOALS
        movp p1, p7
        subp p1, #book
        shrp p1, #3
        addp p1, #career + CAREER_GOALS
        ldb  r4, [p0]
        ldb  r5, [p1]
        stb  [p0], r5
        stb  [p1], r4
        ret

; ---- Other jobs: after being sacked, or because others have noticed

OFFER_TRUST = 85
JOBS = 3
        .var jobs, JOBS * 2
        .var jobs_wanted, 2           ; 1 if the old job is still there
        .var job_names, 12            ; the texts of the list
        .var job_lines, (JOBS + 1) * LINE_SIZE

sacked_begins:
        mov  r0, #0
        stw  [jobs_wanted], r0
        mov  r10, #-16                ; how much better the clubs are, at least and at most
        mov  r11, #-2
        jmp  jobs_begin
offers_begin:
        mov  r0, #1
        stw  [jobs_wanted], r0
        mov  r10, #2
        mov  r11, #14
; In: r10 and r11. Changes everything.
jobs_begin:
        ldw  r0, [career + CAREER_CLUB]
        record p1, r0, 0, club_rates
        ldb  r12, [p1]
        mov  r8, #0
        mov  r7, #1000                ; tries, after which any club will do
@next:  sub  r7, #1
        jne  @try
        ldw  r0, [jobs_wanted]        ; for the best clubs there is nobody better
        test r0, r0
        jne  @none
        mov  r10, #-100
        mov  r11, #100
        mov  r7, #1000
@try:   ldw  r0, [RANDOM]
        ext  p0, r0
        mov  r4, #CLUBS
        mod  r9, p0, r4
        ldw  r0, [career + CAREER_CLUB]
        cmp  r9, r0
        jeq  @next
        record p1, r9, 0, club_rates
        ldb  r4, [p1]
        sub  r4, r12
        cmp  r4, r10
        jlts @next
        cmp  r4, r11
        jgts @next
        movp p1, #jobs
        mov  r6, r8
@twice: test r6, r6
        jeq  @new
        ldw  r0, [p1]
        cmp  r0, r9
        jeq  @next
        addp p1, #2
        sub  r6, #1
        jmp  @twice
@new:   stw  [p1], r9
        ; Its line in the list.
        mov  r0, r9
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        pushp p0
        mov  r2, #LINE_SIZE
        mul  p1, r8, r2
        addp p1, #job_lines
        popp p0
        stp  [p1 + LINE_TEXT], p0
        movp p0, #0
        stp  [p1 + LINE_VALUE], p0
        stp  [p1 + LINE_VALUES], p0
        add  r8, #1
        cmp  r8, #JOBS
        jne  @next
        ; The last line: to stay, or to think about it.
        ldw  r0, [jobs_wanted]
        test r0, r0
        jeq  @out
        movp p0, #word_stay_here
        jmp  @last
@out:   movp p0, #word_main_menu
@last:  stp  [job_lines + JOBS * LINE_SIZE + LINE_TEXT], p0
        movp p0, #0
        stp  [job_lines + JOBS * LINE_SIZE + LINE_VALUE], p0
        stp  [job_lines + JOBS * LINE_SIZE + LINE_VALUES], p0
        begin_list job_lines, JOBS + 1, 70, 120, 180
        mov  r0, #0
        stw  [with_people], r0
        call draw_jobs
        movp p0, #jobs_page
        stp  [stage], p0
        ret
@none:  movp p0, #hub_begins
        jmp  go_to
draw_jobs:
        ldw  r0, [jobs_wanted]
        test r0, r0
        jeq  @sacked
        movp p0, #word_offers
        jmp  @head
@sacked:
        movp p0, #word_sacked
@head:  call draw_head
        box  50, 50, 220, 140, COLOR_DEEP
        ldw  r0, [jobs_wanted]
        test r0, r0
        jne  @noticed
        centered word_lost_trust, 160, 62, GRAY
        jmp  @ask
@noticed:
        centered word_noticed, 160, 62, GRAY
@ask:   centered word_want_you, 160, 98, GOLD
        ldw  r0, [career + CAREER_CLUB]
        call club_record
        ldp  p0, [p0 + CLUB_NAME]
        mov  r2, #160
        mov  r3, #76
        mov  r4, #WHITE
        call draw_centered
        call draw_list
        centered word_choose, 160, FOOT_LINE, WHITE
        jmp  turn_page
word_sacked:     .byte "SACKED", 0
word_offers:     .byte "OFFERS", 0
word_lost_trust: .byte "THE BOARD HAS LOST ITS TRUST IN YOU", 0
word_noticed:    .byte "OTHERS HAVE SEEN YOUR WORK AT", 0
word_want_you:   .byte "THESE CLUBS WANT YOU", 0
word_stay_here:  .byte "STAY", 0

jobs_page:
        call circle_camera
        call use_list
        push r0
        test r1, r1
        jeq  @same
        call draw_jobs
@same:  pop  r0
        cmp  r0, #NOBODY
        jeq  @done
        cmp  r0, #JOBS
        jeq  @last
        record p0, r0, 1, jobs
        ldw  r0, [p0]
        push r0
        ; Whoever was out at the old club is fit again: nobody else would count the rounds.
        mov  r8, #0
@heal:  call own_record
        mov  r4, #0
        stb  [p5 + PLAYER_FORM], r4
        add  r8, #1
        cmp  r8, #CLUB_PLAYERS
        jne  @heal
        pop  r0
        call take_job
        call save_season
@hub:   movp p0, #hub_begins
        jmp  go_to
@last:  ldw  r0, [jobs_wanted]
        test r0, r0
        jne  @hub
        movp p0, #title_begins
        jmp  go_to
@done:  ret
