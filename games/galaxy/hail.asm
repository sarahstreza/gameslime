; Hails: someone on the radio wants credits. The flight stands still until the player answers.
; And the pages of the pause screen about jobs and factions.

HAIL_PORT     = 0                     ; a port that does not want the player, unless they pay
HAIL_CUSTOMS  = 1                     ; a patrol that has found something
HAIL_THANKS   = 2                     ; the port again, once it is paid

BRIBE_RATE    = 10                    ; credits for each point below 0
PARKING_RATE  = 4                     ; the same at Skimmers' ports, where everyone pays
BRIBE_GAIN    = 10                    ; how much a bribe mends
PARKING_GAIN  = 4
FINE_BASE     = 200
FINE_PER_TON  = 100
FINE_STANDING = -2
RUN_STANDING  = -8

HAIL_LEFT     = 6
HAIL_TOP      = 26
HAIL_WIDTH    = 116
HAIL_HEIGHT   = 70

        .var hail_kind, 1
        .var hail_choice, 1

; Ask for credits before landing, in the name of whoever rules this system.
.far hail_port:
        ld   r0, [system + SYSTEM_SIDE]
        call standing_of
        neg  r0                       ; it is below 0
        ld   r1, [system + SYSTEM_SIDE]
        mov  r2, #BRIBE_RATE
        cmp  r1, #SIDE_SKIMMER
        jne  @rate
        mov  r2, #PARKING_RATE
@rate:  add  r1, #RADIO_ACCORD_REFUSED - SIDE_ACCORD
        st   [hail_line], r1
        mul  w0, r0, r2
        stw  [hail_price], w0
        mov  r0, #HAIL_PORT
        st   [hail_kind], r0
        call open_hail
        retf

; Ask for a fine. In: r0 = tons that customs found.
.far hail_customs:
        mov  r1, #FINE_PER_TON
        mul  w0, r0, r1
        addw w0, #FINE_BASE
        stw  [hail_price], w0
        ldw  w1, [pilot + PILOT_CREDITS + 2]
        cmpw w1, #0
        jne  @rich
        ldw  w1, [pilot + PILOT_CREDITS]
        cmpw w0, w1
        jleu @rich
        stw  [hail_price], w1         ; nobody has to pay more than they have
@rich:  mov  r0, #RADIO_CUSTOMS_CAUGHT
        st   [hail_line], r0
        mov  r0, #HAIL_CUSTOMS
        st   [hail_kind], r0
        call open_hail
        retf

open_hail:
        mov  r0, #0
        call set_engine
        mov  r0, #MODE_HAIL
        jmp  set_mode
        .var hail_line, 1             ; what they say: RADIO_ and its name

.far enter_hail:
        call draw_hail
        mov  r0, #SOUND_ALERT
        call play_sound
        retf

draw_hail:
        fill_bytes 0, (SPRITES - corner_sprites) * 8, to=ram(sprites + corner_sprites * 8)
        call clear_text
        box  HAIL_LEFT - 1, HAIL_TOP - 1, HAIL_WIDTH + 2, HAIL_HEIGHT + 2, COLOR_GAUGE
        box  HAIL_LEFT, HAIL_TOP, HAIL_WIDTH, HAIL_HEIGHT, COLOR_PANEL
        ld   r0, [hail_line]
        call radio_text
        call get_speech
        pushw w0
        at   HAIL_LEFT + 4, HAIL_TOP + 4, INK_WHITE
        mov  r0, #HAIL_LEFT + HAIL_WIDTH - 4
        st   [wrap_right], r0
        popw w0
        call print_wrapped
        ld   r0, [hail_kind]
        cmp  r0, #HAIL_THANKS
        jeq  @land
        at   HAIL_LEFT + 12, HAIL_TOP + 50, INK_WHITE
        movw w0, #@pay
        call print
        ldw  w0, [hail_price]
        call print_number
        movw w0, #@unit
        call print
        at   HAIL_LEFT + 12, HAIL_TOP + 59, INK_WHITE
        ld   r0, [hail_kind]
        movw w1, #@leave
        test r0, r0
        jeq  @other
        movw w1, #@run
@other: movw w0, w1
        call print
        mov  r0, #0
        jmp  point_at_answer
@land:  at   HAIL_LEFT + 12, HAIL_TOP + 59, INK_WHITE
        movw w0, #@dock
        call print
        mov  r0, #1
        jmp  point_at_answer
@dock:  .byte "Land", 0
@pay:   .byte "Pay ", 0
@unit:  .byte " cr", 0
@leave: .byte "Leave", 0
@run:   .byte "Run for it", 0

; In: r0 = 0 to pay, or 1.
point_at_answer:
        st   [hail_choice], r0
        push r0
        box  HAIL_LEFT + 3, HAIL_TOP + 50, 8, 17, COLOR_PANEL
        pop  r0
        mov  r1, #9
        mul  w1, r0, r1
        add  r2, #HAIL_TOP + 50
        mov  r0, #HAIL_LEFT + 4
        call set_cursor
        mov  r0, #INK_LIME
        st   [ink], r0
        mov  r0, #ARROW_RIGHT
        jmp  print_char

.far run_hail:
        ld   r0, [menu]
        ld   r1, [hail_kind]
        cmp  r1, #HAIL_THANKS
        jne  @ask
        test r0, #MENU_OK | MENU_BACK
        jeq  @done
        callf land_now
        retf
@ask:
        test r0, #MENU_UP | MENU_DOWN
        jeq  @other
        ld   r0, [hail_choice]
        xor  r0, #1
        call point_at_answer
        mov  r0, #SOUND_PICK
        call play_sound
        retf
@other: test r0, #MENU_BACK
        jne  @refuse
        test r0, #MENU_OK
        jeq  @done
        ld   r0, [hail_choice]
        test r0, r0
        jne  @refuse
        ldw  w0, [hail_price]
        call pay
        jltu @poor
        ld   r0, [hail_kind]
        test r0, r0
        jne  @fined
        call pay_port
@done:  retf
@fined: call pay_fine
        retf
@poor:  mov  r0, #SOUND_NO
        call play_sound
        retf
@refuse:
        mov  r0, #MODE_FLY
        call set_mode
        ld   r0, [hail_kind]
        test r0, r0
        jeq  @done
        mov  r0, #SIDE_ACCORD
        mov  r1, #RUN_STANDING
        call change_standing
        callf anger_accord
        mov  r0, #RADIO_CUSTOMS_RAN
        callf say_radio
        retf

; The port has been paid, so it changes its tone.
pay_port:
        ld   r0, [system + SYSTEM_SIDE]
        mov  r1, #BRIBE_GAIN
        cmp  r0, #SIDE_SKIMMER
        jne  @mend
        mov  r1, #PARKING_GAIN
@mend:  call change_standing
        ld   r0, [system + SYSTEM_SIDE]
        add  r0, #RADIO_ACCORD_BRIBED - SIDE_ACCORD
        st   [hail_line], r0
        mov  r0, #HAIL_THANKS
        st   [hail_kind], r0
        call draw_hail
        mov  r0, #SOUND_BUY
        jmp  play_sound

; Customs have been paid, so hand it all over.
pay_fine:
        mov  r0, #0
        st   [pilot + PILOT_CARGO + GOOD_FERMENT], r0
        mov  r0, #QUEST_SMUGGLING
        mov  r1, #STATE_FAILED
        callf end_jobs_of_kind
        mov  r0, #SIDE_ACCORD
        mov  r1, #FINE_STANDING
        call change_standing
        mov  r0, #MODE_FLY
        call set_mode
        mov  r0, #RADIO_CUSTOMS_FINED
        callf say_radio
        ret

; ---- The page of the pause screen with the pilot's jobs

JOB_ROWS      = 32                    ; pixels from one job to the next
        .var jobs_line, 1             ; which job the cursor is on
        .var jobs_sure, 1             ; 1 while asking whether to give it up

.far draw_jobs:
        mov  r0, #0
        st   [jobs_line], r0
        call draw_job_list
        retf

draw_job_list:
        pushw w2
        pushw w3
        mov  r0, #0
        st   [jobs_sure], r0
        call clear_text
        say_middle "JOBS", 3, ink=INK_LIME
        movw w2, #pilot + PILOT_JOBS
        mov  r7, #16                  ; the row of this one
        mov  r6, #0                   ; how many there are
@next:  ld   r0, [w2+HELD_STATE]
        test r0, r0
        jeq  @other
        call draw_job
        add  r6, #1
@other: add  r7, #JOB_ROWS
        addw w2, #HELD_SIZE
        cmpw w2, #pilot + PILOT_JOBS + JOBS_MOST * HELD_SIZE
        jne  @next
        test r6, r6
        jeq  @none
        call point_at_job
        movw w0, #@keys
        jmp  @help
@none:  say_middle "None. Ask in a bar.", 50, ink=INK_GRAY
        movw w0, #@more
@help:  mov  r2, #INK_GRAY
        st   [ink], r2
        mov  r2, #117
        call print_middle
        popw w3
        popw w2
        ret
@keys:  .byte KEY_OK, " Give up   ", KEY_BACK, " Resume", 0
@more:  .byte KEY_LEFT, " ", KEY_RIGHT, " More   ", KEY_BACK, " Resume", 0

; In: w2 = held job, r7 = row of pixels.
draw_job:
        pushw w3
        mov  r0, #12
        mov  r2, r7
        call set_cursor
        mov  r0, #INK_WHITE
        st   [ink], r0
        ldw  w0, [w2+HELD_KEY]
        call find_task
        movw w3, w0
        ldw  w0, [w3+TASK_TITLE]
        call get_short
        call print
        popw w3
        mov  r0, #12
        mov  r2, r7
        add  r2, #9
        call set_cursor
        mov  r0, #INK_LIME
        st   [ink], r0
        ld   r0, [w2+HELD_STATE]
        movw w1, #@done
        cmp  r0, #STATE_DONE
        jeq  @ended
        movw w1, #@failed
        jgtu @ended
        ld   r0, [w2+HELD_KIND]
        movw w1, #@escort
        cmp  r0, #QUEST_ESCORT
        jeq  @ended
        cmp  r0, #QUEST_BOUNTY
        jeq  @hunt
        ld   r0, [w2+HELD_PLACE]
        callf print_where
        jmp  @pay
@hunt:  pushw w3
        ldw  w0, [w2+HELD_KEY]
        call find_task
        ldw  w0, [w0+TASK_SHIP]
        call get_short
        call print
        popw w3
        movw w0, #@in
        call print
        ld   r0, [w2+HELD_PLACE]
        call place_system
        callf print_system_name
        jmp  @pay
@ended: movw w0, w1
        call print
@pay:   mov  r0, #12
        mov  r2, r7
        add  r2, #18
        call set_cursor
        mov  r0, #INK_GRAY
        st   [ink], r0
        ldw  w0, [w2+HELD_PAY]
        call print_number
        movw w0, #@unit
        call print
        ld   r0, [w2+HELD_TONS]
        test r0, r0
        jeq  @light
        push r0
        movw w0, #@comma
        call print
        pop  r0
        ext  w0, r0
        call print_number
        movw w0, #@tons
        call print
@light: ret
@done:  .byte "Done. Land to be paid", 0
@failed: .byte "Failed", 0
@escort: .byte "Escort it from this port", 0
@comma: .byte ", ", 0
@in:    .byte " in ", 0
@unit:  .byte " cr", 0
@tons:  .byte " tons", 0

; Point at the job under the cursor, or the next one there is.
point_at_job:
        ld   r0, [jobs_line]
        push r0
        call held_job
        ld   r1, [w0+HELD_STATE]
        pop  r0
        test r1, r1
        jne  @here
        add  r0, #1
        cmp  r0, #JOBS_MOST
        jltu @set
        mov  r0, #0
@set:   st   [jobs_line], r0
        jmp  point_at_job             ; there is one, or nobody would ask
@here:  shl  r0, #5                   ; JOB_ROWS
        add  r0, #16
        jmp  show_choice

; A frame of that page. Out: Z=1 if it has used what was pressed.
.far run_jobs:
        ld   r0, [pilot + PILOT_JOBS + HELD_STATE]
        ld   r1, [pilot + PILOT_JOBS + HELD_SIZE + HELD_STATE]
        or   r0, r1
        ld   r1, [pilot + PILOT_JOBS + HELD_SIZE * 2 + HELD_STATE]
        or   r0, r1
        jeq  @unused
        ld   r0, [menu]
        ld   r1, [jobs_sure]
        test r1, r1
        jne  @sure
        test r0, #MENU_OK
        jne  @ask
        test r0, #MENU_UP | MENU_DOWN
        jeq  @unused
        ld   r1, [jobs_line]
        test r0, #MENU_DOWN
        jne  @down
        call last_job
        jmp  @moved
@down:  add  r1, #1
        cmp  r1, #JOBS_MOST
        jltu @moved
        mov  r1, #0
@moved: st   [jobs_line], r1
        call point_at_job
        mov  r0, #SOUND_PICK
        call play_sound
        jmp  @used
@ask:   ld   r0, [jobs_line]
        call held_job
        ld   r0, [w0+HELD_STATE]
        cmp  r0, #STATE_GOING
        jne  @used                    ; it has ended already
        mov  r0, #1
        st   [jobs_sure], r0
        box  0, 112, 128, 16, 0
        movw w0, #@question
        mov  r2, #INK_RED
        st   [ink], r2
        mov  r2, #117
        call print_middle
        mov  r0, #SOUND_ALERT
        call play_sound
        jmp  @used
@sure:  test r0, #MENU_OK
        jne  @drop
        test r0, r0
        jeq  @used
        call draw_job_list
        jmp  @used
@drop:  ld   r0, [jobs_line]
        callf release_ships
        ld   r0, [jobs_line]
        mov  r1, #STATE_FAILED
        callf end_held_job
        call draw_job_list
        mov  r0, #SOUND_NO
        call play_sound
@used:  cmp  r0, r0
        retf
@unused:
        mov  r0, #1
        test r0, r0
        retf
@question: .byte "Really?  ", KEY_OK, " Give up  ", KEY_BACK, " Keep", 0

; The job before a line, going around. In: r1 = line. Out: r1.
last_job:
        sub  r1, #1
        jgeu @look
        mov  r1, #JOBS_MOST - 1
@look:  push r1
        mov  r0, r1
        call held_job
        ld   r0, [w0+HELD_STATE]
        pop  r1
        test r0, r0
        jeq  last_job
        ret

; ---- And the one with what the factions think

.far draw_standing:
        pushw w2
        call clear_text
        say_middle "STANDING", 3, ink=INK_LIME
        mov  r4, #SIDE_ACCORD
@next:  mov  r0, #INK_GRAY
        st   [ink], r0
        mov  r0, r4
        call standing_row
        mov  r0, #10
        call set_cursor
        mov  r0, r4
        call side_name
        call print
        mov  r0, r4
        call standing_of
        mov  r5, r0
        mov  r1, #INK_LIME
        cmp  r0, #KNOWN
        jges @ink
        mov  r1, #INK_WHITE
        cmp  r0, #WATCHED
        jgts @ink
        mov  r1, #INK_RED
@ink:   st   [ink], r1
        mov  r0, r4
        call standing_row
        add  r2, #9
        mov  r0, #20
        call set_cursor
        mov  r0, r5
        call standing_word
        call print
        add  r4, #1
        cmp  r4, #SIDE_SKIMMER + 1
        jne  @next
        movw w0, #@help
        mov  r2, #INK_GRAY
        st   [ink], r2
        mov  r2, #117
        call print_middle
        popw w2
        retf
@help:  .byte KEY_LEFT, " ", KEY_RIGHT, " More   ", KEY_BACK, " Resume", 0

standing_row:                         ; In: r0 = side. Out: r2 = its row of pixels
        mov  r1, #24
        mul  w1, r0, r1
        sub  r2, #5
        ret

; In: r0 = standing. Out: w0 = it in words.
standing_word:
        movw w1, #@levels
@next:  push r4
        ld   r4, [w1]
        cmp  r0, r4
        pop  r4
        jles @found
        addw w1, #3
        jmp  @next
@found: ldw  w0, [w1+1]
        ret
@levels:                              ; up to this much, and the word for it
        .byte HATED
        .word @hated
        .byte UNWELCOME
        .word @unwelcome
        .byte WATCHED
        .word @watched
        .byte KNOWN - 1
        .word @unknown
        .byte TRUSTED - 1
        .word @known
        .byte ADORED - 1
        .word @trusted
        .byte STANDING_MOST
        .word @adored
@hated:   .byte "Wanted, in several pieces", 0
@unwelcome: .byte "Shot at on sight", 0
@watched: .byte "Watched closely", 0
@unknown: .byte "Nobody special", 0
@known:   .byte "Welcome", 0
@trusted: .byte "Trusted", 0
@adored:  .byte "Adored", 0
