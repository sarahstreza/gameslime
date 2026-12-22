; Sound effects. Each has its own synth channel, and a new one there replaces the old one.
;
; Channels 0 to 2 are for flying: the player's shots, other shots and blasts. Channel 3 is the
; engine, channel 4 is hits, and channel 5 is messages and warping.

SOUND_LASER   = 0                     ; the order of `sounds`
SOUND_FOE     = 1
SOUND_MISSILE = 2
SOUND_BLAST   = 3
SOUND_BIG     = 4
SOUND_HIT     = 5
SOUND_HURT    = 6
SOUND_CHARGE  = 7
SOUND_WARP    = 8
SOUND_NO      = 9
SOUND_PICK    = 10
SOUND_OK      = 11
SOUND_LAND    = 12
SOUND_ALERT   = 13
SOUND_HEAVY   = 14
SOUND_JAR     = 15
SOUND_BUY     = 16
SOUND_SELL    = 17

; Channel, wave, pitch, pulse, attack, decay, sustain, release, volume, change in pitch each frame,
; and frames until it is released.
        .macro sound channel, wave, pitch, pulse, attack, decay, sustain, release, volume, slide, frames
        .byte \channel * 16, \wave
        .word \pitch
        .byte \pulse, \attack, \decay, \sustain, \release, \volume
        .word \slide
        .byte \frames, 0
        .endm
SOUND_SIZE    = 14

sounds:
        sound 0, WAVE_PULSE, NOTE_C6, 64, 0, 9, 0, 1, 70, -500, 10                ; laser
        sound 1, WAVE_SAW, NOTE_G5, 0, 0, 9, 0, 1, 50, -400, 10                   ; foe
        sound 0, WAVE_NOISE, NOTE_C5, 0, 2, 28, 0, 1, 90, -160, 30                ; missile
        sound 2, WAVE_NOISE, NOTE_C5, 0, 0, 34, 0, 1, 120, -200, 36               ; blast
        sound 2, WAVE_NOISE, NOTE_A4, 0, 0, 90, 0, 1, 180, -110, 92               ; big
        sound 4, WAVE_NOISE, NOTE_C7, 0, 0, 5, 0, 1, 50, 0, 6                     ; hit
        sound 4, WAVE_SAW, NOTE_C3, 0, 0, 10, 0, 1, 130, -180, 11                 ; hurt
        sound 5, WAVE_TRIANGLE, NOTE_C3, 0, 20, 0, 255, 6, 110, 200, 46           ; charge
        sound 5, WAVE_SAW, NOTE_C7, 0, 0, 40, 0, 1, 90, -420, 42                  ; warp
        sound 5, WAVE_PULSE, NOTE_E3, 128, 0, 8, 0, 1, 80, 0, 9                   ; no
        sound 5, WAVE_PULSE, NOTE_E5, 128, 0, 5, 0, 1, 50, 0, 6                   ; pick
        sound 5, WAVE_PULSE, NOTE_C5, 128, 0, 14, 0, 1, 70, 130, 15               ; ok
        sound 5, WAVE_TRIANGLE, NOTE_C6, 0, 0, 40, 0, 1, 130, -90, 42             ; land
        sound 5, WAVE_PULSE, NOTE_A5, 32, 0, 24, 0, 1, 60, -40, 25                ; alert
        sound 1, WAVE_PULSE, NOTE_G4, 90, 0, 14, 0, 1, 70, -330, 15               ; heavy
        sound 5, WAVE_TRIANGLE, NOTE_E5, 0, 0, 22, 0, 1, 130, 160, 23             ; jar
        sound 5, WAVE_PULSE, NOTE_G5, 64, 0, 6, 0, 1, 50, 60, 7                   ; buy
        sound 5, WAVE_PULSE, NOTE_C6, 64, 0, 8, 0, 1, 50, 90, 9                   ; sell

        .var slides, 6 * 4            ; for each channel: change in pitch, frames left, unused
        .var engine_on, 1

; Start a sound. In: r0 = its number.
play_sound:
        pushw w2
        pushw w3
        mov  r1, #SOUND_SIZE
        mul  w0, r0, r1
        movw w2, #sounds
        addw w2, w0
        ld   r0, [w2]
        ext  w3, r0
        shrw w3, #2                   ; 4 bytes for each channel
        addw w3, #slides
        ldw  w1, [w2+10]
        stw  [w3], w1
        ld   r1, [w2+12]
        st   [w3+2], r1
        ext  w3, r0
        addw w3, #SYNTH0
        ld   r0, [w2+1]
        st   [w3+SYNTH_WAVE], r0
        ldw  w0, [w2+2]
        stw  [w3+SYNTH_PITCH], w0
        ld   r0, [w2+4]
        st   [w3+SYNTH_PULSE], r0
        ldw  w0, [w2+5]
        stw  [w3+SYNTH_ATTACK], w0    ; and decay
        ldw  w0, [w2+7]
        stw  [w3+SYNTH_SUSTAIN], w0   ; and release
        ld   r0, [w2+9]
        st   [w3+SYNTH_LEFT], r0
        st   [w3+SYNTH_RIGHT], r0
        mov  r0, #1
        st   [w3+SYNTH_GATE], r0
        popw w3
        popw w2
        ret

; Move every sound on by a frame.
update_sounds:
        pushw w2
        pushw w3
        movw w2, #slides
        movw w3, #SYNTH0
@next:  ld   r0, [w2+2]
        test r0, r0
        jeq  @quiet
        sub  r0, #1
        st   [w2+2], r0
        jne  @slide
        st   [w3+SYNTH_GATE], r0
        jmp  @quiet
@slide: ldw  w0, [w3+SYNTH_PITCH]
        ldw  w1, [w2]
        addw w0, w1
        test r1, r1                   ; stay within the notes there are
        jlts @quiet
        stw  [w3+SYNTH_PITCH], w0
@quiet: addw w2, #4
        addw w3, #16
        cmpw w2, #slides + 6 * 4
        jne  @next
        popw w3
        popw w2
        ret

; Start or stop the engine's rumble. In: r0 = 1 or 0.
set_engine:
        ld   r1, [engine_on]
        cmp  r0, r1
        jeq  @done
        st   [engine_on], r0
        test r0, r0
        jeq  @gate
        mov  r1, #WAVE_NOISE
        st   [SYNTH3_WAVE], r1
        movw w1, #NOTE_C2
        stw  [SYNTH3_PITCH], w1
        mov  r1, #6
        st   [SYNTH3_ATTACK], r1
        mov  r1, #10
        st   [SYNTH3_DECAY], r1
        st   [SYNTH3_RELEASE], r1
        mov  r1, #170
        st   [SYNTH3_SUSTAIN], r1
        mov  r1, #48
        st   [SYNTH3_LEFT], r1
        st   [SYNTH3_RIGHT], r1
@gate:  st   [SYNTH3_GATE], r0
@done:  ret
