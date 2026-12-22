; Sound effects and jingles. The music is in music.asm.
;
; Channels 0, 1, 2 and 5 play music. Channel 3 plays effects with a pitch, and channel 4 plays noise and jingles.

SOUND_TICK   = 1                      ; the order of `effects`. If two start together, the later one here wins
SOUND_LAND   = 2
SOUND_SPIT   = 3
SOUND_SQUISH = 4
SOUND_JUMP   = 5
SOUND_CLINK  = 6
SOUND_HIT    = 7
SOUND_FREEZE = 8
SOUND_CHARGED = 9
SOUND_PICK   = 10
SOUND_BREAK  = 11
SOUND_HURT   = 12
SOUND_CHANGE = 13
SOUND_BOOM   = 14
SOUND_DEATH  = 15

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

effects:
        sound 3, WAVE_PULSE, NOTE_C6, 0, 3, 40
        sound 4, WAVE_NOISE, NOTE_C5, -512, 5, 40
        sound 3, WAVE_PULSE, NOTE_G5, -384, 8, 60
        sound 3, WAVE_SINE, NOTE_C4, 200, 10, 130
        sound 3, WAVE_SINE, NOTE_G4, 160, 12, 130
        sound 3, WAVE_PULSE, NOTE_E7, 0, 6, 50
        sound 3, WAVE_SAW, NOTE_A4, -700, 7, 80
        sound 3, WAVE_TRIANGLE, NOTE_C7, -90, 22, 140
        sound 3, WAVE_SINE, NOTE_C5, 300, 14, 100
        sound 3, WAVE_PULSE, NOTE_E6, 256, 9, 70
        sound 4, WAVE_NOISE, NOTE_C7, -300, 18, 110
        sound 3, WAVE_SAW, NOTE_E4, -300, 20, 130
        sound 4, WAVE_NOISE, NOTE_C4, 60, 50, 110
        sound 4, WAVE_NOISE, NOTE_C5, -160, 34, 190
        sound 3, WAVE_SAW, NOTE_A4, -120, 60, 150

        .var wanted_effect, 1
        .var tone_timer, 1
        .var tone_slide, 2
        .var noise_timer, 1
        .var noise_slide, 2
        .var jingle, 2                ; the next note, or 0
        .var jingle_timer, 1

want_sound:                           ; only for the macro `effect`
        push r1
        ld   r1, [wanted_effect]
        cmp  r0, r1
        jleu @done
        st   [wanted_effect], r0
@done:  pop  r1
        ret

; Pairs of a MIDI note and its length in frames. 0 ends them.
item_notes:  .byte 60, 6, 64, 6, 67, 6, 72, 6, 76, 6, 79, 10, 77, 10, 79, 30, 0
small_notes: .byte 67, 5, 72, 5, 76, 5, 79, 16, 0
save_notes:  .byte 72, 6, 79, 6, 84, 14, 0
win_notes:   .byte 55, 8, 60, 8, 64, 8, 67, 8, 72, 16, 71, 8, 72, 40, 0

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

start_sound:
        voice 0, WAVE_PULSE, 48, 2, 40, 50, 20, 50
        voice 1, WAVE_SINE, 0, 1, 34, 0, 0, 74
        voice 2, WAVE_TRIANGLE, 0, 1, 40, 110, 10, 120
        voice 3, WAVE_PULSE, 128, 0, 10, 0, 0, 100
        voice 4, WAVE_PULSE, 96, 0, 18, 0, 0, 80
        voice 5, WAVE_NOISE, 0, 0, 5, 0, 0, 26
        ret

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

SONG_NONE    = 0
SONG_DRAIN   = 1                      ; the order of `songs`
SONG_LAB     = 2
SONG_CORE    = 3
SONG_BOSS    = 4
SONG_ESCAPE  = 5
SONG_END     = 6

        .var song, 1

; The right music for the room and what is happening in it.
choose_music:
        mov  r0, #SONG_ESCAPE
        ld   r1, [escape_seconds]
        test r1, r1
        jne  play_song
        mov  r0, #SONG_BOSS
        ld   r1, [arena]
        cmp  r1, #2
        jeq  play_song
        mov  r0, #SONG_NONE
        cmp  r1, #1
        jeq  play_song                ; quiet before a fight
        ld   r0, [room_record + ROOM_AREA]
        add  r0, #SONG_DRAIN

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

; Turn the music off or back on, and remember which.
switch_music:
        ld   r0, [save + save_muted]
        xor  r0, #1
        st   [save + save_muted], r0
        call write_save
        jmp  silence_music
