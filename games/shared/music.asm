; Plays music on synth channels 0, 1, 2 and 5. Include it in the bank that holds the songs.
;
; The game provides `songs`. Each is a number of frames for each step, then four voices. Each voice is
; a list of patterns that repeats. A pattern is pairs of a MIDI note, or 0 for silence, and its length
; in steps. A bar has 16 steps. A length of 0 ends the pattern. For a voice that rests, use `no_drums`.
;
;       songs:  .word 8, lead, bells, bass, no_drums
;       lead:   .word lead_1, lead_1, lead_2, 0
;       lead_1: .byte 60, 8,  64, 8,  0, 0
;
; To change songs, store its number in `song`, turn the four channels off and callf start_song.
; Then callf play_music once a frame.

VOICES       = 4
VOICE_CHANNEL = 0                     ; fields of each voice in work RAM
VOICE_START   = 2                     ; its list of patterns
VOICE_NEXT    = 4                     ; place in that list
VOICE_NOTE    = 6                     ; place in the pattern
VOICE_TIMER   = 8                     ; steps until the next note
VOICE_SIZE    = 9
SONG_SIZE     = 10

        .var voices, VOICES * VOICE_SIZE
        .var step_frames, 1
        .var step_timer, 1
        .var song, 1                  ; from 1, or 0 for none

voice_channels: .word SYNTH0, SYNTH1, SYNTH2, SYNTH5

; In: r0 = song, from 1, or 0 for none.
.far start_song:
        pushw w2
        pushw w3
        test r0, r0
        jeq  @done
        sub  r0, #1
        mov  r1, #SONG_SIZE
        mul  w2, r0, r1
        addw w2, #songs
        ld   r0, [w2]
        st   [step_frames], r0
        mov  r0, #1
        st   [step_timer], r0
        movw w3, #voices
        movw w1, #voice_channels
@voice: addw w2, #2
        ldw  w0, [w1]
        addw w1, #2
        stw  [w3+VOICE_CHANNEL], w0
        ldw  w0, [w2]
        stw  [w3+VOICE_START], w0
        stw  [w3+VOICE_NEXT], w0
        movw w0, #silent_step
        stw  [w3+VOICE_NOTE], w0
        mov  r0, #1
        st   [w3+VOICE_TIMER], r0
        addw w3, #VOICE_SIZE
        cmpw w3, #voices + VOICES * VOICE_SIZE
        jne  @voice
@done:  popw w3
        popw w2
        retf

; Move the song on by a frame. A game that can turn its music off does not call this while it is off.
.far play_music:
        pushw w2
        ld   r0, [song]
        test r0, r0
        jeq  @done
        ld   r0, [step_timer]
        sub  r0, #1
        st   [step_timer], r0
        jne  @done
        ld   r0, [step_frames]
        st   [step_timer], r0
        movw w2, #voices
@voice: call step_voice
        addw w2, #VOICE_SIZE
        cmpw w2, #voices + VOICES * VOICE_SIZE
        jne  @voice
@done:  popw w2
        retf

; Move a voice on by one step. In: w2 = the voice.
step_voice:
        ld   r0, [w2+VOICE_TIMER]
        sub  r0, #1
        st   [w2+VOICE_TIMER], r0
        jeq  @next
        ret
@next:  ldw  w1, [w2+VOICE_NOTE]
@note:  ld   r0, [w1+1]
        test r0, r0
        jeq  @pattern
        st   [w2+VOICE_TIMER], r0
        ld   r1, [w1]
        addw w1, #2
        stw  [w2+VOICE_NOTE], w1
        ldw  w1, [w2+VOICE_CHANNEL]
        mov  r0, #0
        test r1, r1
        jeq  @gate
        stw  [w1+SYNTH_PITCH], w0
        mov  r0, #1
@gate:  st   [w1+SYNTH_GATE], r0
        ret
@pattern:
        ldw  w0, [w2+VOICE_NEXT]
        ldw  w1, [w0]
        cmpw w1, #0
        jne  @found
        ldw  w0, [w2+VOICE_START]
        ldw  w1, [w0]
@found: addw w0, #2
        stw  [w2+VOICE_NEXT], w0
        jmp  @note

silent_step: .byte 0, 0
rest:        .byte 0, 16, 0, 0
no_drums:    .word rest, 0
