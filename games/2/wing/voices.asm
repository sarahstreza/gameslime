; The voices on the radio. Nobody says real words: every vowel of the text becomes a sung one, so what
; they say has the rhythm of what is written. They have synth channel 7, which no song here uses.
;
; What makes a vowel are the two frequencies that a mouth lets through best. FM can do that: a sine wave
; at a multiple of the voice's pitch, moved by one at the pitch itself, is loudest around the multiple.

VOICE = SYNTH0 + 7 * SYNTH_SIZE
VOWEL_LONG = 6                       ; frames that a vowel lasts
VOWEL_NEXT  = 4                       ; frames from one to the next at least

        .var voice_left, 2            ; frames until this vowel ends, or 0
        .var voice_pitch, 2

; One vowel: the multiples of its two frequencies, how sharp it is, and how fast it opens.
        .macro vowel first, second, sharp, opens
        instrument 4, \sharp / 48
        operator WAVE_SINE, 0, 256, 0, \sharp, \opens, 0, 255, 0, 60
        operator WAVE_SINE, 0, \first * 256, 0, 244, 12, 0, 255, 0, 70
        operator WAVE_SINE, 0, 256, 6, \sharp, \opens, 0, 255, 0, 60
        operator WAVE_SINE, 0, \second * 256, 6, 226, 12, 0, 255, 0, 70
        .endm

; Who talks: the pitch in the middle, how far it goes up and down, and the volume. Then A, E, I, O, U.
SPEAKER_PITCH  = 0
SPEAKER_RANGE  = 2                    ; a power of 2, less 1
SPEAKER_VOLUME = 4
SPEAKER_VOWELS = 6

speakers: .long mama_voice, pip_voice, dollop_voice, grinder_voice, drain_voice, saltine_voice, baron_voice, sodium_voice

mama_voice:
        .word 55 * 256, $03FF, 150    ; warm and calm
        vowel 4, 6, 188, 40
        vowel 3, 9, 184, 40
        vowel 2, 12, 180, 40
        vowel 2, 4, 186, 40
        vowel 2, 3, 180, 40
pip_voice:
        .word 69 * 256, $07FF, 120    ; high, and never still
        vowel 2, 3, 186, 20
        vowel 1, 5, 186, 20
        vowel 1, 6, 186, 20
        vowel 1, 2, 188, 20
        vowel 1, 2, 176, 20
dollop_voice:
        .word 45 * 256, $01FF, 170    ; low, and in no hurry
        vowel 7, 11, 190, 70
        vowel 5, 16, 186, 70
        vowel 3, 16, 184, 70
        vowel 4, 8, 190, 70
        vowel 3, 6, 184, 70
grinder_voice:
        .word 35 * 256, $01FF, 170    ; gravel
        vowel 9, 15, 208, 10
        vowel 7, 16, 208, 10
        vowel 5, 16, 208, 10
        vowel 6, 11, 210, 10
        vowel 5, 9, 208, 10
drain_voice:
        .word 38 * 256, $07FF, 170    ; it bubbles
        vowel 8, 12, 200, 90
        vowel 6, 15, 200, 90
        vowel 4, 16, 200, 90
        vowel 5, 9, 202, 90
        vowel 4, 7, 200, 90
saltine_voice:
        .word 50 * 256, $03FF, 170    ; crisp, and used to giving orders
        vowel 5, 8, 202, 6
        vowel 4, 13, 200, 6
        vowel 2, 16, 200, 6
        vowel 3, 6, 204, 6
        vowel 2, 5, 200, 6
baron_voice:
        .word 47 * 256, $07FF, 176    ; proud, and he rolls up and down
        vowel 4, 7, 206, 8
        vowel 3, 11, 204, 8
        vowel 2, 14, 200, 8
        vowel 3, 5, 206, 8
        vowel 2, 4, 204, 8
sodium_voice:
        .word 31 * 256, $01FF, 200    ; the lowest of all, and never in a hurry
        vowel 6, 11, 208, 16
        vowel 5, 15, 206, 16
        vowel 3, 16, 204, 16
        vowel 5, 8, 208, 16
        vowel 3, 7, 206, 16

vowels: .byte "AEIOUY"

; Say a letter, if it is a vowel. In: r4 = the letter. Changes p0 to p5.
say_letter:
        ldw  r0, [voice_left]
        cmp  r0, #VOWEL_LONG - VOWEL_NEXT + 1
        jges @done                    ; still busy with the last one
        mov  r2, #0
        movp p0, #vowels
@next:  ldb  r5, [p0]
        cmp  r5, r4
        jeq  @found
        addp p0, #1
        add  r2, #1
        cmp  r2, #6
        jne  @next
        ret
@found: cmp  r2, #5
        jne  @sung
        mov  r2, #2                   ; a Y sounds like an I
@sung:  ldw  r3, [radio_who]
        shl  r3, #2
        ext  p0, r3
        addp p0, #speakers
        ldp  p5, [p0]
        mov  r3, #INSTRUMENT_SIZE
        mul  p0, r2, r3
        addp p0, p5
        addp p0, #SPEAKER_VOWELS
        stp  [VOICE + SYNTH_INSTRUMENT], p0
        ldw  r0, [p5 + SPEAKER_VOLUME]
        stw  [VOICE + SYNTH_LEFT], r0
        stw  [VOICE + SYNTH_RIGHT], r0
        mov  r0, #12
        stw  [VOICE + SYNTH_ECHO], r0
        ; Another pitch for each, around the middle one.
        ldw  r0, [RANDOM]
        ldw  r1, [p5 + SPEAKER_RANGE]
        and  r0, r1
        shr  r1, #1
        sub  r0, r1
        ldw  r1, [p5 + SPEAKER_PITCH]
        add  r0, r1
        stw  [voice_pitch], r0
        stw  [VOICE + SYNTH_PITCH], r0
        mov  r0, #1
        stw  [VOICE + SYNTH_GATE], r0
        mov  r0, #VOWEL_LONG 
        stw  [voice_left], r0
@done:  ret

; Once a frame: the pitch falls a little, and vowels end. Changes r0 and r1.
update_voice:
        ldw  r0, [voice_left]
        test r0, r0
        jeq  hush_voice
        sub  r0, #1
        stw  [voice_left], r0
        jeq  hush_voice
        ldw  r1, [voice_pitch]
        sub  r1, #40
        stw  [voice_pitch], r1
        stw  [VOICE + SYNTH_PITCH], r1
        ret
hush_voice:
        mov  r0, #0
        stw  [voice_left], r0
        stw  [VOICE + SYNTH_GATE], r0
        ret
