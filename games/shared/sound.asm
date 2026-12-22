; Plays sound effects and jingles, and chooses the music. Include it in bank 0, with shared/music.asm
; in the bank that holds the songs.
;
; Channels 0, 1, 2 and 5 play music. Channel 3 plays effects with a pitch, and channel 4 plays noise and jingles.
;
; The game provides `effects`, a list of `sound` lines. An effect's number is its place there, from 1. It
; also sets up channels 0, 1, 2 and 5 once with `voice`. Then:
;
;       effect SOUND_JUMP       ; ask for an effect
;       call play_sounds        ; once a frame, to play what was asked for

EFFECT_CHANNEL = 0                    ; 3 or 4
EFFECT_WAVE    = 1
EFFECT_PITCH   = 2
EFFECT_SLIDE   = 4                    ; change of pitch per frame
EFFECT_LENGTH  = 6                    ; frames
EFFECT_VOLUME  = 7

        .macro sound channel, wave, pitch, slide, length, volume
        .byte \channel, \wave
        .word \pitch, \slide
        .byte \length, \volume
        .endm

        ; Ask for a sound effect. Changes nothing but the flags.
        .macro effect sound
        push r0
        mov  r0, #\sound
        call want_sound
        pop  r0
        .endm

        .var wanted_effect, 1
        .var tone_timer, 1
        .var tone_slide, 2
        .var noise_timer, 1
        .var noise_slide, 2
        .var jingle, 2                ; the next note, or 0
        .var jingle_timer, 1

; If two effects are asked for in one frame, the later in the list wins.
want_sound:                           ; only for the macro `effect`
        push r1
        ld   r1, [wanted_effect]
        cmp  r0, r1
        jleu @done
        st   [wanted_effect], r0
@done:  pop  r1
        ret

; A jingle is pairs of a MIDI note and its length in frames. A note of 0 ends it.
; In: w0 = notes.
start_jingle:
        stw  [jingle], w0
        mov  r0, #0
        st   [jingle_timer], r0
        st   [noise_timer], r0
        mov  r0, #WAVE_PULSE
        st   [SYNTH4_WAVE], r0
        mov  r0, #18
        st   [SYNTH4_DECAY], r0
        mov  r0, #80
        st   [SYNTH4_LEFT], r0
        st   [SYNTH4_RIGHT], r0
        ret

        .macro voice channel, wave, pulse, attack, decay, sustain, release, volume
        mov  r0, #\wave
        st   [SYNTH0_WAVE + \channel * 16], r0
        mov  r0, #\pulse
        st   [SYNTH0_PULSE + \channel * 16], r0
        mov  r0, #\attack
        st   [SYNTH0_ATTACK + \channel * 16], r0
        mov  r0, #\decay
        st   [SYNTH0_DECAY + \channel * 16], r0
        mov  r0, #\sustain
        st   [SYNTH0_SUSTAIN + \channel * 16], r0
        mov  r0, #\release
        st   [SYNTH0_RELEASE + \channel * 16], r0
        mov  r0, #\volume
        st   [SYNTH0_LEFT + \channel * 16], r0
        st   [SYNTH0_RIGHT + \channel * 16], r0
        .endm

play_sounds:
        pushw w2
        ld   r0, [wanted_effect]
        test r0, r0
        jeq  @slide
        sub  r0, #1
        ext  w2, r0
        shlw w2, #3
        addw w2, #effects
        mov  r0, #0
        st   [wanted_effect], r0
        ld   r0, [w2+EFFECT_CHANNEL]
        cmp  r0, #4
        jeq  @noise
        ldw  w0, [w2+EFFECT_SLIDE]
        stw  [tone_slide], w0
        ld   r0, [w2+EFFECT_LENGTH]
        st   [tone_timer], r0
        movw w1, #SYNTH3
        jmp  @start
@noise: ldw  w0, [jingle]             ; a jingle keeps the channel
        cmpw w0, #0
        jne  @slide
        ldw  w0, [w2+EFFECT_SLIDE]
        stw  [noise_slide], w0
        ld   r0, [w2+EFFECT_LENGTH]
        st   [noise_timer], r0
        movw w1, #SYNTH4
@start: ld   r0, [w2+EFFECT_LENGTH]
        st   [w1+SYNTH_DECAY], r0
        ld   r0, [w2+EFFECT_WAVE]
        st   [w1+SYNTH_WAVE], r0
        ld   r0, [w2+EFFECT_VOLUME]
        st   [w1+SYNTH_LEFT], r0
        st   [w1+SYNTH_RIGHT], r0
        ldw  w0, [w2+EFFECT_PITCH]
        stw  [w1+SYNTH_PITCH], w0
        mov  r0, #1
        st   [w1+SYNTH_GATE], r0

@slide: ld   r0, [tone_timer]
        test r0, r0
        jeq  @noise_slide
        sub  r0, #1
        st   [tone_timer], r0
        ldw  w0, [SYNTH3_PITCH]
        ldw  w1, [tone_slide]
        call slide_pitch
        stw  [SYNTH3_PITCH], w0
@noise_slide:
        ld   r0, [noise_timer]
        test r0, r0
        jeq  @jingle
        sub  r0, #1
        st   [noise_timer], r0
        ldw  w0, [SYNTH4_PITCH]
        ldw  w1, [noise_slide]
        call slide_pitch
        stw  [SYNTH4_PITCH], w0

@jingle:
        ldw  w1, [jingle]
        cmpw w1, #0
        jeq  @done
        ld   r0, [jingle_timer]
        test r0, r0
        jne  @wait
        ld   r1, [w1]
        test r1, r1
        jeq  @end
        mov  r0, #0
        stw  [SYNTH4_PITCH], w0
        mov  r0, #1
        st   [SYNTH4_GATE], r0
        ld   r0, [w1+1]
        addw w1, #2
        stw  [jingle], w1
@wait:  sub  r0, #1
        st   [jingle_timer], r0
@done:  popw w2
        ret
@end:   movw w1, #0
        stw  [jingle], w1
        popw w2
        ret

; In: w0 = pitch, w1 = change. Out: w0 = the new pitch, kept within what a channel accepts.
slide_pitch:
        addw w0, w1
        cmpw w0, #0
        jges @done                    ; notes 0 to 127 are 0 to $7FFF
        movw w0, #$7FFF
        cmpw w1, #0
        jges @done
        movw w0, #0
@done:  ret

; ---- Choosing the music

; Start a song, unless it is already playing. In: r0 = song.
play_song:
        ld   r1, [song]
        cmp  r0, r1
        jeq  @done
        st   [song], r0
        call silence_music
        ld   r0, [song]
        callf start_song
@done:  ret

silence_music:
        mov  r0, #0
        st   [SYNTH0_GATE], r0
        st   [SYNTH1_GATE], r0
        st   [SYNTH2_GATE], r0
        st   [SYNTH5_GATE], r0
        ret
