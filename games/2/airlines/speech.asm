; What pilots and controllers say: the words come from templates, go on the screen letter by letter, and
; chirps stand for the voice.
;
; A template is text that ends with 0. The numbers below 32 and from 128 on in it stand for what is only known at that
; moment, such as SAY_WIND.

SAY_ME      = 1                       ; the plane, by its whole name at first and by its short one later
SAY_FULL    = 2                       ; its whole name
SAY_STATION = 3                       ; who is on the frequency
SAY_RUNWAY  = 4                       ; the runway in use there
SAY_WIND    = 5
SAY_LETTER  = 6                       ; which weather report is the newest one
SAY_PLACE   = 7                       ; where the plane is
SAY_HEIGHT  = 8
SAY_PRESSURE = 9
SAY_SIDE    = 10                      ; the side of the traffic pattern
SAY_NEXT    = 11                      ; the station to go to, with its frequency
SAY_SQUAWK  = 12
SAY_TO_GOAL = 13                      ; " TO" and the airport from the map, if there is one
SAY_TIME    = 14
SAY_SKY     = 15                      ; how far one sees, and the clouds
SAY_WARMTH  = 16
SAY_AIRPORT = 17                      ; the airport's name on the radio
SAY_TAXI    = 18                      ; the way to the runway
SAY_ENTRY   = 19                      ; how to come in
SAY_CIRCUIT = 20
SAY_WITH    = 21                      ; which weather report the pilot has heard, if any
SAY_SERVICE = 22                      ; what approach control does for those who fly by sight
SAY_GOAL    = 23
SAY_SPOT    = 25                      ; where one gets onto the runway, if that is not its end
SAY_OTHER   = 26                      ; another plane that is on the frequency
SAY_KIND    = 27                      ; and what kind it is
SAY_PILOT   = 128                     ; whether the autopilot is on. There is more room from here on
SAY_STEER   = 129                     ; what it steers by
SAY_WANT_HEADING = 130                ; the heading and the height that are set
SAY_WANT_HEIGHT  = 131
SAY_NAV     = 132                     ; the beacon or the beam that is received
SAY_TURN    = 133                     ; "TURN LEFT HEADING 230"
SAY_LEVEL   = 134                     ; "CLIMB AND MAINTAIN 3000"
SAY_ILS     = 135                     ; the runway of a flight by instruments,
SAY_IFR_PORT = 136                    ; its airport,
SAY_IFR_HIGH = 137                    ; and its height on the way there
SAY_TOLD_HEIGHT = 138                 ; the last height that a controller has said
SAY_WAY_MILES = 139                   ; how far it is to that runway
SAY_ROTATE  = 140                     ; knots of this plane: to pull back at the takeoff,
SAY_CLIMB   = 141                     ; to climb,
SAY_LAND    = 142                     ; and to land
SAY_PILOT_AT = 28                     ; where these are in the table
SAY_AHEAD   = 24                      ; where the goal is, as on a clock, and how far

say_table:
        .long say_me, say_full, say_station, say_runway, say_wind, say_letter, say_place, say_height
        .long say_pressure, say_side, say_next, say_squawk, say_to_goal, say_time, say_sky, say_warmth
        .long say_airport, say_taxi, say_entry, say_circuit, say_with, say_service, say_goal, say_ahead
        .long say_spot, say_other, say_kind
        .long say_pilot_state, say_steer, say_want_heading, say_want_height, say_nav
        .long say_turn, say_level, say_ils, say_ifr_port, say_ifr_high, say_told_height, say_way_miles
        .long say_rotate, say_climb, say_land

SPEECH_SIZE = 360
        .var speech, SPEECH_SIZE
        .var speech_kept, SPEECH_SIZE ; what the controller said last, to say it again
        .var label, 64                ; for lines of the window
        .var compose_at, 4            ; where the next letter goes
        .var compose_end, 4

; ---- Putting words together ----

; In: p0 = a template. The text goes into `speech`. Changes everything.
compose:
        movp p1, #speech
        stp  [compose_at], p1
        movp p1, #speech + SPEECH_SIZE - 2
        stp  [compose_end], p1
        call add_words
end_words:
        mov  r2, #0
        ldp  p0, [compose_at]
        stb  [p0], r2
        ret

; In: p0 = a template for one line. Out: p0 = its text. Changes everything.
compose_label:
        movp p1, #label
        stp  [compose_at], p1
        movp p1, #label + 62
        stp  [compose_end], p1
        call add_words
        call end_words
        movp p0, #label
        ret

; In: p0 = a template or a text. Changes everything.
add_words:
        ldb  r2, [p0]
        addp p0, #1
        test r2, r2
        jeq  @done
        cmp  r2, #32
        jltu @token
        cmp  r2, #128
        jgeu @token
        call add_letter
        jmp  add_words
@token: pushp p0
        cmp  r2, #128
        jltu @first
        sub  r2, #128 - SAY_PILOT_AT
@first: ext  p1, r2
        shlp p1, #2
        addp p1, #say_table - 4
        ldp  p0, [p1]
        call p0
        popp p0
        jmp  add_words
@done:  ret

; In: r2 = a letter. Changes p2.
add_letter:
        ldp  p2, [compose_at]
        stb  [p2], r2
        addp p2, #1
        stp  [compose_at], p2
        ldp  p2, [compose_end]
        subp p2, #1
        pushp p0
        ldp  p0, [compose_at]
        cmpp p0, p2
        jltu @fits
        stp  [compose_at], p2
@fits:  popp p0
        ret

        .macro add_text text
        movp p0, #\text
        call add_words
        .endm

; In: p0 = a whole number that is not below 0, r8 = how many digits at least. Changes p0, p1, p2, r8, r9 and r10.
add_number:
        mov  r9, #0
@digit: mov  r10, #10
        mod  r2, p0, r10
        div  p0, p0, r10
        add  r2, #'0'
        push r2
        add  r9, #1
        sub  r8, #1
        cmpp p0, #0
        jne  @digit
        cmp  r8, #0
        jgts @digit
@out:   pop  r2
        call add_letter
        sub  r9, #1
        jne  @out
        ret

; In: r0 = a frequency in steps of 5 kHz, r8 = how many digits after the point at least. Changes p0 to p2 and p4 to p6.
add_tune:
        ext  p0, r0
        mov  r2, #200
        mod  r12, p0, r2
        div  p0, p0, r2
        push r8
        mov  r8, #3
        call add_number
        mov  r2, #'.'
        call add_letter
        mov  r2, #5
        mul  p6, r12, r2
        pop  r11
        mov  r13, #100
@digit: ext  p0, r12
        div  p1, p0, r13
        mod  r12, p0, r13
        add  r2, #'0'
        call add_letter
        ext  p0, r13
        mov  r2, #10
        div  p0, p0, r2
        mov  r13, r0
        sub  r11, #1
        jgts @more
        test r12, r12
        jeq  @done
@more:  test r13, r13
        jne  @digit
@done:  ret

; ---- Saying it ----

        .var speech_on, 2             ; one of these:
SPEECH_NONE  = 0
SPEECH_TALKS = 1
SPEECH_STAYS = 2                      ; it is said, and can still be read
        .var speech_at, 2             ; the next letter
        .var speech_line, 2
        .var speech_column, 2
        .var speech_fits, 2           ; whether the word that has begun fits into its line
        .var speech_part, 2           ; thirds of a letter
        .var speech_wait, 2           ; pictures
        .var speech_ink, 2
        .var speech_real, 2           ; 1 if somebody says it, 0 for a note
        .var voice_rate, 2            ; how high the voice is: 256 is as it was made
        .var voice_wait, 2            ; pictures until the next syllable
        .var voice_before, 2          ; the letter before
        .var next_say, 4              ; what happens after that,
        .var next_wait, 2             ; and in how many pictures of silence, or 0
SPEECH_WIDE  = 38
SPEECH_LINES = 3
PILOT_VOICE  = 262

        ; The voices are in the order of the vowels, and what comes before them: b, s or m.
        .asset v_b_ah, pcm, file="sounds/b_ah.wav"
        .asset v_s_ah, pcm, file="sounds/s_ah.wav"
        .asset v_m_ah, pcm, file="sounds/m_ah.wav"
        .asset v_b_eh, pcm, file="sounds/b_eh.wav"
        .asset v_s_eh, pcm, file="sounds/s_eh.wav"
        .asset v_m_eh, pcm, file="sounds/m_eh.wav"
        .asset v_b_ee, pcm, file="sounds/b_ee.wav"
        .asset v_s_ee, pcm, file="sounds/s_ee.wav"
        .asset v_m_ee, pcm, file="sounds/m_ee.wav"
        .asset v_b_oh, pcm, file="sounds/b_oh.wav"
        .asset v_s_oh, pcm, file="sounds/s_oh.wav"
        .asset v_m_oh, pcm, file="sounds/m_oh.wav"
        .asset v_b_oo, pcm, file="sounds/b_oo.wav"
        .asset v_s_oo, pcm, file="sounds/s_oo.wav"
        .asset v_m_oo, pcm, file="sounds/m_oo.wav"
        .asset radio_hiss, pcm, file="sounds/hiss.wav"
        .asset radio_click, pcm, file="sounds/click.wav"
        .macro syllable sound
        .long \sound, count(\sound)
        .endm
syllables:
        syllable v_b_ah
        syllable v_s_ah
        syllable v_m_ah
        syllable v_b_eh
        syllable v_s_eh
        syllable v_m_eh
        syllable v_b_ee
        syllable v_s_ee
        syllable v_m_ee
        syllable v_b_oh
        syllable v_s_oh
        syllable v_m_oh
        syllable v_b_oo
        syllable v_s_oo
        syllable v_m_oo
; The vowel of each letter from 0 to Z, from 1 on: ah, eh, ee, oh, oo. Digits have that of their names.
vowels: .byte 4, 1, 5, 3, 4, 1, 3, 2, 2, 1, 0, 0, 0, 0, 0, 0, 0
        .byte 1, 0, 0, 0, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 5, 0, 0, 0, 3, 0
; And what each is like in front of a vowel: 0 for b, 1 for s, 2 for m.
begins: .byte 1, 2, 0, 1, 1, 1, 1, 1, 0, 2, 0, 0, 0, 0, 0, 0, 0
        .byte 0, 0, 1, 0, 0, 1, 0, 1, 0, 0, 0, 2, 2, 2, 2, 0, 0, 2, 1, 1, 2, 2, 2, 1, 2, 1

VOICE = SAMPLE2
HISS  = SAMPLE3

; Say something on the radio. In: p0 = a template. Changes everything.
say_pilot:
        mov  r4, #GREEN_TEXT
        mov  r5, #PILOT_VOICE
        jmp  say_this
; The controller has a voice that goes with the frequency.
say_controller:
        pushp p0
        call station_voice
        popp p0
        mov  r4, #WHITE_TEXT
        ldw  r2, [station_kind]
        cmp  r2, #ATIS
        jne  @say
        mov  r4, #GOLD_TEXT
@say:   call say_this
        copy_bytes speech, speech_kept, SPEECH_SIZE
        ret
; Out: r5. Changes p0 and p1.
station_voice:
        ldw  r0, [tuned]
        mov  r1, #40503
        mul  p1, r0, r1
        shr  r2, #9                   ; 0 to 127
        add  r2, #196
        mov  r5, r2
        ret
say_this:
        mov  r6, #1
; In: r4 = the ink, r5 = the voice, r6 = 0 if nobody says it.
say_it: stw  [speech_ink], r4
        stw  [voice_rate], r5
        stw  [speech_real], r6
        call compose
begin_speech:
        call clear_speech
        mov  r0, #0
        stw  [speech_at], r0
        stw  [speech_line], r0
        stw  [speech_column], r0
        stw  [speech_fits], r0
        stw  [speech_part], r0
        stw  [speech_wait], r0
        stw  [voice_wait], r0
        stw  [voice_before], r0
        stw  [overheard], r0
        mov  r0, #SPEECH_TALKS
        stw  [speech_on], r0
        ret
; A note that nobody says. In: p0 = its text.
say_note:
        mov  r4, #GOLD_TEXT
        mov  r5, #256
        mov  r6, #0
        jmp  say_it

; In: p0 = a routine that runs when the frequency has been silent for r2 pictures. Changes nothing.
speak_later:
        stp  [next_say], p0
        stw  [next_wait], r2
        ret

        .var prompt_row, 2            ; where it says what X does, or 0
; Take the text off the screen. Changes p0.
clear_speech:
        movp p0, #0
        stp  [tip], p0
        fill_bytes 0, TEXT + 64 * 4, 5 * 64 * 4
        ldw  r0, [prompt_row]
        cmp  r0, #7
        jne  @low
        fill_bytes 0, TEXT + 7 * 64 * 4, 64 * 4
@low:   mov  r0, #0
        stw  [prompt_row], r0
        stw  [speech_on], r0
        ret

; Once for each picture. Changes everything.
run_speech:
        ldw  r0, [speech_on]
        cmp  r0, #SPEECH_TALKS
        jeq  @talks
        test r0, r0
        jeq  @silent
        ldw  r1, [speech_wait]
        sub  r1, #1
        stw  [speech_wait], r1
        jne  @silent
        movp p0, #0                   ; nobody waits forever for an answer
        stp  [due], p0
        call clear_speech
@silent:
        ldw  r0, [next_wait]
        test r0, r0
        jeq  @done
        sub  r0, #1
        stw  [next_wait], r0
        jne  @done
        ldp  p0, [next_say]
        jmp  p0
@talks: ldw  r0, [voice_wait]
        test r0, r0
        jeq  @ready
        sub  r0, #1
        stw  [voice_wait], r0
@ready: ldw  r0, [speech_wait]
        test r0, r0
        jeq  @type
        ; The next page.
        sub  r0, #1
        stw  [speech_wait], r0
        jne  @done
        fill_bytes 0, TEXT + 64 * 4, 5 * 64 * 4
        ret
@type:  ldw  r0, [speech_real]
        test r0, r0
        jeq  @quiet
        ldw  r0, [HISS + SAMPLE_PLAY]
        test r0, r0
        jne  @quiet
        call start_hiss
@quiet: ldw  r0, [speech_part]
        add  r0, #2
@next:  cmp  r0, #3
        jltu @keep
        sub  r0, #3
        push r0
        call type_letter
        pop  r0
        ldw  r1, [speech_on]
        cmp  r1, #SPEECH_TALKS
        jne  @keep
        ldw  r1, [speech_wait]
        test r1, r1
        jeq  @next
@keep:  stw  [speech_part], r0
@done:  ret

type_letter:
        ldw  r8, [speech_at]
        ext  p0, r8
        addp p0, #speech
        ldb  r6, [p0]
        test r6, r6
        jeq  end_speech
        cmp  r6, #' '
        jeq  @space
        ldw  r9, [speech_fits]
        test r9, r9
        jne  @draw
        ; A word begins. Is there room for it?
        mov  r4, #0
        movp p1, p0
@count: ldb  r5, [p1]
        test r5, r5
        jeq  @counted
        cmp  r5, #' '
        jeq  @counted
        add  r4, #1
        addp p1, #1
        jmp  @count
@counted:
        ldw  r5, [speech_column]
        add  r5, r4
        cmp  r5, #SPEECH_WIDE
        jleu @fits
        mov  r4, #0
        stw  [speech_column], r4
        ldw  r5, [speech_line]
        add  r5, #1
        cmp  r5, #SPEECH_LINES
        jeq  @page
        stw  [speech_line], r5
@fits:  mov  r9, #1
        stw  [speech_fits], r9
@draw:  ldw  r4, [speech_line]
        shl  r4, #7
        add  r4, #64 + 1
        ldw  r5, [speech_column]
        add  r4, r5
        add  r5, #1
        stw  [speech_column], r5
        ext  p1, r4
        shlp p1, #2
        addp p1, #TEXT
        ldw  r7, [speech_ink]
        stp  [p1], p3
        add  r8, #1
        stw  [speech_at], r8
        ldw  r4, [speech_real]
        test r4, r4
        jne  chirp
        ret
@space: add  r8, #1
        stw  [speech_at], r8
        ldw  r5, [speech_column]
        add  r5, #1
        stw  [speech_column], r5
        mov  r5, #0
        stw  [speech_fits], r5
        stw  [voice_before], r5
        ret
@page:  stw  [speech_line], r4
        mov  r4, #30
        stw  [speech_wait], r4
        ret

; In: r6 = the letter that has just come. Changes p0 to p4.
chirp:  ldw  r3, [voice_before]
        stw  [voice_before], r6
        sub  r6, #'0'
        cmp  r6, #'Z' - '0'
        jgtu @done
        ldw  r0, [voice_wait]
        test r0, r0
        jne  @done
        ext  p0, r6
        addp p0, #vowels
        ldb  r8, [p0]
        test r8, r8
        jeq  @done
        sub  r8, #1
        cmp  r6, #10
        jltu @begin                   ; a digit is a word of its own
        mov  r6, r3
        sub  r6, #'0'
@begin: mov  r4, #0
        cmp  r6, #'Z' - '0'
        jgtu @known
        ext  p0, r6
        addp p0, #begins
        ldb  r4, [p0]
@known: mov  r0, r8
        shl  r0, #1
        add  r0, r8
        add  r0, r4
        ext  p0, r0
        shlp p0, #3
        addp p0, #syllables
        mov  r2, #0
        stw  [VOICE + SAMPLE_PLAY], r2
        ldp  p1, [p0]
        stp  [VOICE + SAMPLE_START], p1
        ldp  p1, [p0 + 4]
        stp  [VOICE + SAMPLE_LENGTH], p1
        movp p1, #LOOP_NONE
        stp  [VOICE + SAMPLE_LOOP], p1
        mov  r2, #format(v_b_ah)
        stw  [VOICE + SAMPLE_FORMAT], r2
        ; No two syllables have the same pitch.
        ldw  r2, [voice_rate]
        mov  r3, #rate(v_b_ah)
        mul  p1, r2, r3
        shrp p1, #8
        ldw  r4, [speech_at]
        mov  r5, #40503
        mul  p2, r4, r5
        shr  r4, #5                   ; 0 to 2047
        add  r2, r4
        sub  r2, #1300
        stw  [VOICE + SAMPLE_RATE], r2
        mov  r2, #VOICE_LOUD
        stw  [VOICE + SAMPLE_LEFT], r2
        stw  [VOICE + SAMPLE_RIGHT], r2
        mov  r2, #1
        stw  [VOICE + SAMPLE_PLAY], r2
        mov  r2, #4
        stw  [voice_wait], r2
@done:  ret
VOICE_LOUD = 105
HISS_LOUD  = 20

start_hiss:
        movp p0, #radio_hiss
        stp  [HISS + SAMPLE_START], p0
        movp p0, #count(radio_hiss)
        stp  [HISS + SAMPLE_LENGTH], p0
        movp p0, #0
        stp  [HISS + SAMPLE_LOOP], p0
        jmp  play_noise
; It clicks when somebody lets go of the button.
end_hiss:
        mov  r0, #0
        stw  [HISS + SAMPLE_PLAY], r0
        movp p0, #radio_click
        stp  [HISS + SAMPLE_START], p0
        movp p0, #count(radio_click)
        stp  [HISS + SAMPLE_LENGTH], p0
        movp p0, #LOOP_NONE
        stp  [HISS + SAMPLE_LOOP], p0
        call play_noise
        mov  r0, #70
        stw  [HISS + SAMPLE_LEFT], r0
        stw  [HISS + SAMPLE_RIGHT], r0
        ret
play_noise:
        mov  r0, #format(radio_hiss)
        stw  [HISS + SAMPLE_FORMAT], r0
        mov  r0, #rate(radio_hiss)
        stw  [HISS + SAMPLE_RATE], r0
        mov  r0, #HISS_LOUD
        stw  [HISS + SAMPLE_LEFT], r0
        stw  [HISS + SAMPLE_RIGHT], r0
        mov  r0, #1
        stw  [HISS + SAMPLE_PLAY], r0
        ret
; For a pause.
hush_radio:
        mov  r0, #0
        stw  [HISS + SAMPLE_PLAY], r0
        stw  [VOICE + SAMPLE_PLAY], r0
        ret

; Everything is said.
end_speech:
        ldw  r0, [speech_real]
        test r0, r0
        jeq  @note
        call end_hiss
@note:  mov  r0, #SPEECH_STAYS
        stw  [speech_on], r0
        mov  r0, #110
        ldp  p1, [due]
        cmpp p1, #0
        jeq  @stays
        ldw  r2, [speech_ink]
        cmp  r2, #WHITE_TEXT
        jne  @stays
        ; The controller waits until the pilot says it back.
        ldw  r1, [radio_open]
        test r1, r1
        jne  @long
        ldw  r2, [speech_line]
        shl  r2, #1
        add  r2, #3
        stw  [prompt_row], r2
        shl  r2, #6
        add  r2, #1
        ext  p1, r2
        shlp p1, #2
        addp p1, #TEXT
        movp p0, #read_back_text
        mov  r4, #GREEN_TEXT
        call print
@long:  mov  r0, #600
@stays: stw  [speech_wait], r0
        ret
read_back_text: .byte "X: SAY IT BACK", 0
