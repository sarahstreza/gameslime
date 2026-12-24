; Plays songs with up to 8 voices on synth channels 0 to 7, and drums on sample channels 0 to 3. It
; needs shared/sound.asm.
;
;       song:   .word 6, 2              ; frames for each step, and how many voices
;               .long drums, kit        ; patterns of drums and what they are played on, or 0, 0
;               voice lead, 110, 90, 60, 12, melody
;               voice bass, 120, 120, 0, 0, bass_line
;
; `voice` is an instrument, its volume on the left and the right, how much of it echoes, how much it
; trembles in 256ths of a semitone, and its patterns. Those are a list of addresses. After a 0 comes
; where to go on, which is the start for a song that repeats, or `silence`:
;
;       melody: .long melody_1, melody_1, melody_2, 0, melody
;
; A pattern is pairs of a note and its length in steps. 0, or REST, is a silence, and a length of 0 ends
; the pattern:
;
;       melody_1: .byte A4, 4, C5, 4, E5, 6, REST, 2, 0, 0
;
; A pattern of drums has a sum of drums in place of the note: 1, 2, 4 and so on for the first, second
; and third `drum` line of the kit. There are 8, and 0 is none:
;
;       kit:    drum kick, 0, 130, 130, 0
;
; Then `movp p0, #song` and `call start_song`, or 0 in p0 to stop, and `call play_music` once a frame.

REST    = 0
VOICES  = 8
DRUMS   = 8

SONG_STEP   = 0
SONG_VOICES = 2
SONG_DRUMS  = 4
SONG_KIT    = 8
SONG_HEADER = 12

PART_INSTRUMENT = 0
PART_LEFT       = 4                   ; and right
PART_ECHO       = 8
PART_TREMBLE    = 10
PART_PATTERNS   = 12
PART_SIZE       = 16

        .macro voice instrument, left, right, echo, tremble, patterns
        .long \instrument
        .word \left, \right, \echo, \tremble
        .long \patterns
        .endm

DRUM_START   = 0
DRUM_COUNT   = 4
DRUM_LEFT    = 8                      ; and right
DRUM_ECHO    = 12
DRUM_RATE    = 14
DRUM_FORMAT  = 16
DRUM_CHANNEL = 18                     ; how far it is from SAMPLE0
DRUM_SIZE    = 20

        ; Drums on the same channel cut each other off, as an open hi-hat ends when it closes.
        .macro drum asset, channel, left, right, echo
        .long \asset, count(\asset)
        .word \left, \right, \echo, rate(\asset), format(\asset), \channel * SAMPLE_SIZE
        .endm

; What each voice is doing. The last one is the drums.
VOICE_NEXT    = 0                     ; its place in its list, or 0 if it has none
VOICE_PLACE   = 4                     ; its place in its pattern
VOICE_TIMER   = 8                     ; steps until the next note
VOICE_AGE     = 10                    ; frames since the last one
VOICE_PITCH   = 12                    ; or 0 while it is silent
VOICE_TREMBLE = 14
VOICE_SIZE    = 16
        .var voices, (VOICES + 1) * VOICE_SIZE

        .var song, 4                  ; what plays now, or 0
        .var step_frames, 2
        .var step_timer, 2

TREMBLE_AFTER = 14                    ; frames until a long note trembles
NO_NOTE       = $FFFF

silence: .long one_rest, 0, silence
one_rest: .byte REST, 16, 0, 0
no_pattern: .byte 0, 0

; In: p0 = the song, or 0 to stop the music.
start_song:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        stp  [song], p0
        fill_bytes 0, voices, (VOICES + 1) * VOICE_SIZE
        movp p5, p0
        mov  r0, #0
        movp p6, #SYNTH0
@quiet: stw  [p6 + SYNTH_GATE], r0
        addp p6, #SYNTH_SIZE
        cmpp p6, #SYNTH0 + VOICES * SYNTH_SIZE
        jne  @quiet
        cmpp p5, #0
        jeq  @done
        ldw  r0, [p5 + SONG_STEP]
        stw  [step_frames], r0
        mov  r0, #1
        stw  [step_timer], r0
        ldp  p0, [p5 + SONG_DRUMS]
        movp p7, #voices + VOICES * VOICE_SIZE
        call start_voice
        ldw  r8, [p5 + SONG_VOICES]
        addp p5, #SONG_HEADER
        movp p6, #SYNTH0
        movp p7, #voices
@voice: ldp  p0, [p5 + PART_INSTRUMENT]
        stp  [p6 + SYNTH_INSTRUMENT], p0
        ldp  p0, [p5 + PART_LEFT]
        stp  [p6 + SYNTH_LEFT], p0
        ldw  r0, [p5 + PART_ECHO]
        stw  [p6 + SYNTH_ECHO], r0
        ldw  r0, [p5 + PART_TREMBLE]
        stw  [p7 + VOICE_TREMBLE], r0
        ldp  p0, [p5 + PART_PATTERNS]
        call start_voice
        addp p5, #PART_SIZE
        addp p6, #SYNTH_SIZE
        addp p7, #VOICE_SIZE
        sub  r8, #1
        jne  @voice
@done:  popp p7
        popp p6
        popp p5
        popp p4
        ret

; In: p7 = the voice, p0 = its patterns.
start_voice:
        stp  [p7 + VOICE_NEXT], p0
        movp p0, #no_pattern
        stp  [p7 + VOICE_PLACE], p0
        mov  r0, #1
        stw  [p7 + VOICE_TIMER], r0
        ret

; Move the song on by a frame.
play_music:
        ldp  p0, [song]
        cmpp p0, #0
        jeq  @none
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        movp p6, #SYNTH0
        movp p7, #voices
        ldw  r0, [step_timer]
        sub  r0, #1
        stw  [step_timer], r0
        jeq  @step
        mov  r9, r0
@frame: call shape_note
        addp p6, #SYNTH_SIZE
        addp p7, #VOICE_SIZE
        cmpp p7, #voices + VOICES * VOICE_SIZE
        jne  @frame
        jmp  @done

@step:  ldw  r0, [step_frames]
        stw  [step_timer], r0
@voice: ldp  p0, [p7 + VOICE_NEXT]
        cmpp p0, #0
        jeq  @skip
        call next_note
        cmp  r0, #NO_NOTE
        jeq  @long
        mov  r1, #0
        stw  [p7 + VOICE_AGE], r1
        shl  r0, #8
        stw  [p7 + VOICE_PITCH], r0
        jeq  @gate
        stw  [p6 + SYNTH_PITCH], r0
        mov  r1, #1
@gate:  stw  [p6 + SYNTH_GATE], r1
        jmp  @skip
@long:  mov  r9, #0
        call shape_note
@skip:  addp p6, #SYNTH_SIZE
        addp p7, #VOICE_SIZE
        cmpp p7, #voices + VOICES * VOICE_SIZE
        jne  @voice

        ; The drums.
        ldp  p0, [p7 + VOICE_NEXT]
        cmpp p0, #0
        jeq  @done
        call next_note
        cmp  r0, #NO_NOTE
        jeq  @done
        mov  r8, r0
        ldp  p5, [song]
        ldp  p5, [p5 + SONG_KIT]
@drum:  shr  r8, #1
        jgeu @other                   ; the bit that came out is not set
        call play_drum
@other: addp p5, #DRUM_SIZE
        test r8, r8
        jne  @drum
@done:  popp p7
        popp p6
        popp p5
        popp p4
@none:  ret

; Move a voice on by a step. In: p7 = the voice.
; Out: r0 = its new note or drums, or NO_NOTE while the last one goes on.
next_note:
        ldw  r0, [p7 + VOICE_TIMER]
        sub  r0, #1
        stw  [p7 + VOICE_TIMER], r0
        jeq  @next
        mov  r0, #NO_NOTE
        ret
@next:  ldp  p1, [p7 + VOICE_PLACE]
@note:  ldb  r0, [p1 + 1]
        test r0, r0
        jeq  @pattern
        stw  [p7 + VOICE_TIMER], r0
        ldb  r0, [p1]
        addp p1, #2
        stp  [p7 + VOICE_PLACE], p1
        ret
@pattern:
        ldp  p2, [p7 + VOICE_NEXT]
        ldp  p1, [p2]
        cmpp p1, #0
        jne  @found
        ldp  p2, [p2 + 4]
        ldp  p1, [p2]
@found: addp p2, #4
        stp  [p7 + VOICE_NEXT], p2
        jmp  @note

; What a note does while it lasts. In: p6 = the channel, p7 = the voice, r9 = frames until the next step.
shape_note:
        ; In its last frame it is let go, so that the next one does not cut it off with a click.
        cmp  r9, #1
        jne  @hold
        ldw  r0, [p7 + VOICE_TIMER]
        cmp  r0, #1
        jne  @hold
        mov  r0, #0
        stw  [p6 + SYNTH_GATE], r0
@hold:  ldw  r2, [p7 + VOICE_TREMBLE]
        test r2, r2
        jeq  @done
        ldw  r3, [p7 + VOICE_PITCH]
        test r3, r3
        jeq  @done
        ldw  r0, [p7 + VOICE_AGE]
        add  r0, #1
        stw  [p7 + VOICE_AGE], r0
        sub  r0, #TREMBLE_AFTER
        jles @done
        mov  r1, #6200                ; an angle: 5.7 times in a second
        mul  p2, r0, r1
        sin  p0, r4
        ext  p2, r2
        itof p2, p2
        mulf p0, p2
        ftoi p0, p0
        add  r0, r3
        stw  [p6 + SYNTH_PITCH], r0
@done:  ret

; In: p5 = the drum. Changes r0 to r3.
play_drum:
        ldw  r0, [p5 + DRUM_CHANNEL]
        ext  p1, r0
        addp p1, #SAMPLE0
        ldp  p0, [p5 + DRUM_START]
        stp  [p1 + SAMPLE_START], p0
        ldp  p0, [p5 + DRUM_COUNT]
        stp  [p1 + SAMPLE_LENGTH], p0
        movp p0, #LOOP_NONE
        stp  [p1 + SAMPLE_LOOP], p0
        ldp  p0, [p5 + DRUM_LEFT]
        stp  [p1 + SAMPLE_LEFT], p0
        ldw  r0, [p5 + DRUM_ECHO]
        stw  [p1 + SAMPLE_ECHO], r0
        ldw  r0, [p5 + DRUM_RATE]
        stw  [p1 + SAMPLE_RATE], r0
        ldw  r0, [p5 + DRUM_FORMAT]
        stw  [p1 + SAMPLE_FORMAT], r0
        mov  r0, #1
        stw  [p1 + SAMPLE_PLAY], r0
        ret
