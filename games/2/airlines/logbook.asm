; The logbook: how long and where somebody has flown, and what they did for the first time. It is there to
; make people try things, so nothing in it ever gets less, and it says nothing about crashes.

        .var air_time, 4              ; in the air, in 1/60 of a second
        .var plane_landings, 8 * 2    ; for each plane in the menu
        .var firsts, 2                ; a bit for each of the list below
        .var ports_seen, 2            ; at how many airports a landing ended

; The codes of those airports are in save RAM, behind all else.
SEEN_AT    = SAVE + 256
MOST_SEEN  = 1024

; ---- Firsts ----

FIRST_NIGHT   = 1 << 0
FIRST_RAIN    = 1 << 1
FIRST_FOG     = 1 << 2
FIRST_CLOUDS  = 1 << 3
FIRST_ACROSS  = 1 << 4
FIRST_HAND    = 1 << 5
FIRST_BOOK    = 1 << 6
FIRST_FEATHER = 1 << 7
FIRST_HIGH    = 1 << 8
FIRST_SHORT   = 1 << 9
FIRST_FAR     = 1 << 10
FIRST_GRASS   = 1 << 11
FIRSTS = 12
; These are news as well, but not for this list.
NEWS_PORT     = 1 << 12
NEWS_PLANE    = 1 << 13
NEWS_RANK     = 1 << 14
first_names:   .long night_first, rain_first, fog_first, clouds_first, across_first, hand_first
               .long book_first, feather_first, high_first, short_first, far_first, grass_first
               .long port_news, plane_news, rank_news
night_first:   .byte "AT NIGHT", 0
rain_first:    .byte "IN THE RAIN", 0
fog_first:     .byte "IN FOG", 0
clouds_first:  .byte "FROM LOW CLOUDS", 0
across_first:  .byte "WIND ACROSS", 0
hand_first:    .byte "WITHOUT HELP", 0
book_first:    .byte "BY THE BOOK", 0
feather_first: .byte "LIKE A FEATHER", 0
high_first:    .byte "5000 FEET UP", 0
short_first:   .byte "SHORT RUNWAY", 0
far_first:     .byte "100 MILES AWAY", 0
grass_first:   .byte "IN THE GRASS", 0
port_news:     .byte "A NEW AIRPORT. NUMBER", 0
plane_news:    .byte "YOUR FIRST LANDING WITH THIS ONE", 0
rank_news:     .byte "YOUR NEW RANK:", 0

ACROSS_WIND = 5.0                     ; meters a second from the side
FAR_AWAY    = 160000.0                ; meters
HIGH_PORT   = 5000                    ; feet
SOFT_TOUCH  = 100.0                   ; feet a minute

        .var flight_from, 8           ; where the flight began: longitude and latitude
        .var news, 2                  ; what the report still has to say, as the same bits
        .var news_wait, 2             ; pictures until the next one
NEWS_LAST = 80

begin_logbook:
        ldp  p0, [lon]
        stp  [flight_from], p0
        ldp  p0, [lat]
        stp  [flight_from + 4], p0
        mov  r0, #0
        stw  [news], r0
        ret

; Once for each picture that the plane flies. Changes p0 and p1.
count_time:
        ldw  r0, [wheels_down]
        test r0, r0
        jne  @done
        ldw  r0, [flown]
        ext  p0, r0
        ldp  p1, [air_time]
        addp p0, p1
        stp  [air_time], p0
@done:  ret

; The plane stands after a landing. In: `strip_found`, `worst_touch` and so on. Changes everything.
note_landing:
        call find_rank
        push r8
        mov  r9, #0                   ; what this landing was
        ldp  p0, [sun_way + 4]
        cmpf p0, #-0.05
        jgts @day
        or   r9, #FIRST_NIGHT
@day:   ldp  p0, [rain]
        cmpf p0, #0.3
        jles @dry
        or   r9, #FIRST_RAIN
@dry:   ldw  r0, [weather_now]
        cmp  r0, #FOG
        jne  @clear
        or   r9, #FIRST_FOG
@clear: cmp  r0, #LOW_CLOUDS
        jne  @sees
        or   r9, #FIRST_CLOUDS
@sees:  ldw  r0, [helped]
        test r0, r0
        jne  @help
        or   r9, #FIRST_HAND
@help:  ldp  p0, [worst_touch]
        cmpf p0, #SOFT_TOUCH
        jges @hard
        or   r9, #FIRST_FEATHER
@hard:  push r9
        movp p7, #flight_from
        call from_plane
        pop  r9
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        cmpf p0, #FAR_AWAY * FAR_AWAY
        jles @close
        or   r9, #FIRST_FAR
@close: ldp  p7, [strip_found]
        cmpp p7, #0
        jne  @runway
        or   r9, #FIRST_GRASS
        jmp  @first
@runway:
        ldw  r0, [by_book]
        ldw  r1, [good_calls]
        test r0, r0
        jeq  @alone
        test r1, r1
        jeq  @alone
        or   r9, #FIRST_BOOK
@alone: ; The wind across it.
        ldw  r8, [p7 + STRIP_HEADING]
        cos  p0, r8
        ldp  p1, [wind_x]
        mulf p0, p1
        sin  p1, r8
        ldp  p2, [wind_z]
        mulf p1, p2
        subf p0, p1
        absf p0
        cmpf p0, #ACROSS_WIND
        jlts @calm
        or   r9, #FIRST_ACROSS
@calm:  ldp  p1, [p7 + STRIP_LONG]
        ldp  p0, [plane]
        ldp  p0, [p0 + P_NEEDS]
        mulf p0, #0.3
        cmpf p1, p0
        jges @long
        or   r9, #FIRST_SHORT
@long:  ldp  p7, [strip_port]
        ldw  r0, [p7 + AIRPORT_FEET]
        cmp  r0, #HIGH_PORT
        jlts @low
        or   r9, #FIRST_HIGH
@low:   ; Only a runway counts for the rest.
        ldw  r0, [plane_chosen]
        shl  r0, #1
        ext  p0, r0
        addp p0, #plane_landings
        ldw  r2, [p0]
        add  r2, #1
        stw  [p0], r2
        cmp  r2, #1
        jne  @known
        or   r9, #NEWS_PLANE
@known: call is_seen
        jne  @first
        ldw  r0, [ports_seen]
        cmp  r0, #MOST_SEEN
        jeq  @first
        add  r0, #1
        stw  [ports_seen], r0
        ldp  p0, [p7 + AIRPORT_CODE]
        stp  [p6], p0
        or   r9, #NEWS_PORT
@first: ; Only what is new.
        ldw  r0, [firsts]
        not  r0
        and  r9, r0
        not  r0
        mov  r1, r9
        and  r1, #(1 << FIRSTS) - 1
        or   r0, r1
        stw  [firsts], r0
        push r9
        call find_rank
        pop  r9
        pop  r0
        cmp  r8, r0
        jeq  @news
        or   r9, #NEWS_RANK
@news:  stw  [news], r9
        ; The report stays for as long as it takes.
        mov  r0, r9
        call count_bits
        mov  r2, #NEWS_LAST
        mul  p1, r1, r2
        ldw  r0, [report_time]
        add  r0, r2
        stw  [report_time], r0
        mov  r0, #150
        stw  [news_wait], r0
        ret

; Has a landing ended there before? In: p7 = the airport. Out: r0 = 1 if so, and the flags for that. Otherwise p6 is
; where its code goes. Changes p0 to p2.
is_seen:
        ldp  p1, [p7 + AIRPORT_CODE]
        movp p6, #SEEN_AT
        ldw  r4, [ports_seen]
        test r4, r4
        jeq  @no
@next:  ldp  p0, [p6]
        cmpp p0, p1
        jeq  @yes
        addp p6, #4
        sub  r4, #1
        jne  @next
@no:    mov  r0, #0
        test r0, r0
        ret
@yes:   mov  r0, #1
        test r0, r0
        ret

; In: r0 = a word. Out: r1 = how many of its bits are set. Changes r0 and r2.
count_bits:
        mov  r1, #0
@next:  mov  r2, r0
        and  r2, #1
        add  r1, r2
        shr  r0, #1
        jne  @next
        ret

; The next one of the news, in the line of the verdict. Changes everything.
show_news:
        ldw  r9, [news]
        test r9, r9
        jeq  @done
        ldw  r0, [news_wait]
        sub  r0, #1
        stw  [news_wait], r0
        jne  @done
        mov  r0, #NEWS_LAST
        stw  [news_wait], r0
        ; Which bit is the lowest?
        mov  r8, #0
        mov  r1, #1
@find:  test r9, r1
        jne  @this
        shl  r1, #1
        add  r8, #1
        jmp  @find
@this:  xor  r9, r1
        stw  [news], r9
        fill_bytes 0, TEXT + 15 * 64 * 4, 64 * 4
        movp p1, #TEXT + (15 * 64 + 7) * 4
        cmp  r8, #FIRSTS
        jgeu @text
        movp p0, #first_word
        mov  r4, #GOLD_TEXT
        call print
        addp p1, #4
@text:  ext  p0, r8
        shlp p0, #2
        addp p0, #first_names
        ldp  p0, [p0]
        mov  r4, #GOLD_TEXT
        call print
        effect sound_choose
        cmp  r8, #FIRSTS + 2
        jeq  @rank
        cmp  r8, #FIRSTS
        jne  @done
        ldw  r0, [ports_seen]
        ext  p0, r0
        movp p1, #TEXT + (15 * 64 + 28) * 4
        mov  r8, #4
        jmp  print_value
@rank:  call find_rank
        movp p1, #TEXT + (15 * 64 + 22) * 4
        mov  r4, #GOLD_TEXT
        jmp  print
@done:  ret
first_word: .byte "FIRST TIME:", 0

; ---- Ranks ----

; Different things count, and not how often. Out: r8 = the number of the rank, p0 = its name. Changes everything else.
find_rank:
        ldw  r8, [ports_seen]
        ldw  r0, [firsts]
        call count_bits
        shl  r1, #1
        add  r8, r1
        ldw  r0, [lessons_done]
        call count_bits
        add  r8, r1
        ldw  r0, [bonuses_done]
        call count_bits
        add  r8, r1
        movp p1, #plane_landings
        mov  r4, #PLANES
@plane: ldw  r0, [p1]
        test r0, r0
        jeq  @other
        add  r8, #2
@other: addp p1, #2
        sub  r4, #1
        jne  @plane
        ; The last one that takes no more than that.
        mov  r9, r8
        mov  r8, #0
        movp p1, #ranks
@next:  ldw  r0, [p1 + 8]
        cmp  r9, r0
        jltu @this
        add  r8, #1
        addp p1, #8
        jmp  @next
@this:  ldp  p0, [p1 + 4]
        ret
        .macro rank points, name
        .word \points, 0
        .long \name
        .endm
ranks:  rank 0, rank_0
        rank 4, rank_1
        rank 12, rank_2
        rank 24, rank_3
        rank 40, rank_4
        rank 60, rank_5
        rank 90, rank_6
        rank $FFFF, rank_6
rank_0: .byte "STUDENT", 0
rank_1: .byte "PILOT", 0
rank_2: .byte "BUSH PILOT", 0
rank_3: .byte "FIRST OFFICER", 0
rank_4: .byte "CAPTAIN", 0
rank_5: .byte "CHIEF PILOT", 0
rank_6: .byte "LEGEND", 0

; ---- Its page ----

open_logbook:
        call open_page
        print_at logbook_title, 1, 1, GREEN_TEXT
        print_at logbook_keys, 32, 1, GREEN_TEXT
        call find_rank
        movp p1, #TEXT + (64 + 12) * 4
        mov  r4, #GOLD_TEXT
        call print
        print_at air_word, 1, 3, GREEN_TEXT
        print_at landings_word, 1, 5, GREEN_TEXT
        print_at ports_word, 1, 7, GREEN_TEXT
        print_at best_word, 21, 5, GREEN_TEXT
        print_at lessons_word, 21, 7, GREEN_TEXT
        ; Hours and minutes.
        ldp  p0, [air_time]
        mov  r2, #3600
        div  p0, p0, r2
        mov  r2, #60
        mod  r4, p0, r2
        push r4
        div  p0, p0, r2
        movp p1, #TEXT + (3 * 64 + 12) * 4
        mov  r8, #5
        call print_value
        pop  r4
        ext  p0, r4
        movp p1, #TEXT + (3 * 64 + 20) * 4
        mov  r8, #3
        call print_value
        print_at hours_word, 18, 3, WHITE_TEXT
        print_at minutes_word, 24, 3, WHITE_TEXT
        ldw  r0, [landings]
        movp p1, #TEXT + (5 * 64 + 12) * 4
        call @number
        ldw  r0, [ports_seen]
        movp p1, #TEXT + (7 * 64 + 12) * 4
        call @number
        ldw  r0, [best_touch]
        movp p1, #TEXT + (5 * 64 + 34) * 4
        call @number
        ldw  r0, [lessons_done]
        call count_bits
        mov  r0, r1
        movp p1, #TEXT + (7 * 64 + 34) * 4
        call @number
        ; The planes, without what the menu says after a comma, in two columns.
        mov  r9, #0
        movp p5, #TEXT + (10 * 64 + 1) * 4
@plane: ext  p0, r9
        shlp p0, #2
        addp p0, #planes
        ldp  p0, [p0]
        ldp  p0, [p0 + PLANE_NAME]
        movp p1, p5
        mov  r7, #WHITE_TEXT
@letter:
        ldb  r6, [p0]
        test r6, r6
        jeq  @named
        cmp  r6, #','
        jeq  @named
        stp  [p1], p3
        addp p0, #1
        addp p1, #4
        jmp  @letter
@named: mov  r0, r9
        shl  r0, #1
        ext  p0, r0
        addp p0, #plane_landings
        ldw  r0, [p0]
        movp p1, p5
        addp p1, #14 * 4
        push r9
        pushp p5
        mov  r8, #3
        ext  p0, r0
        call print_value
        popp p5
        pop  r9
        addp p5, #20 * 4
        test r9, #1
        jeq  @plane_column
        addp p5, #(2 * 64 - 40) * 4
@plane_column:
        add  r9, #1
        cmp  r9, #PLANES
        jne  @plane
        ; What was done, and what is left to try.
        print_at firsts_word, 1, 16, GREEN_TEXT
        mov  r9, #0
@first: ldw  r0, [firsts]
        mov  r4, r9
        jmp  @test
@shift: shr  r0, #1
        sub  r4, #1
@test:  test r4, r4
        jne  @shift
        push r0                       ; its bit is the lowest one now
        mov  r0, r9
        shr  r0, #1
        shl  r0, #7
        ext  p1, r0
        test r9, #1
        jeq  @first_column
        addp p1, #19
@first_column:
        addp p1, #18 * 64 + 1
        shlp p1, #2
        addp p1, #TEXT
        mov  r4, #OTHERS_TEXT
        pop  r0
        test r0, #1
        jeq  @not_yet
        mov  r4, #GOLD_TEXT
        mov  r6, #'+'
        mov  r7, r4
        stp  [p1], p3
@not_yet:
        addp p1, #2 * 4
        ext  p0, r9
        shlp p0, #2
        addp p0, #first_names
        ldp  p0, [p0]
        call print
        add  r9, #1
        cmp  r9, #FIRSTS
        jne  @first
        movp p0, #logbook_page
        stp  [stage], p0
        ret
@number:
        ext  p0, r0
        mov  r8, #5
        jmp  print_value
logbook_title: .byte "LOGBOOK", 0
air_word:      .byte "IN THE AIR", 0
landings_word: .byte "LANDINGS", 0
ports_word:    .byte "AIRPORTS", 0
best_word:     .byte "SOFTEST", 0
lessons_word:  .byte "LESSONS", 0
hours_word:    .byte "H", 0
minutes_word:  .byte "MIN", 0
firsts_word:   .byte "LANDINGS OF EVERY KIND:", 0
logbook_keys:  .byte "B: BACK", 0

logbook_page:
        call fly_itself
        call read_choice
        test r4, #PAD_A | PAD_B | PAD_START | PAD_L
        jeq  @done
        effect sound_click
        jmp  open_menu
@done:  ret
