; Sound effects. They take turns on the last two synth channels, and leave the rest for music.

; One sound in `sounds`.
SOUND_WAVE    = 0
SOUND_PULSE   = 1
SOUND_PITCH   = 2                     ; word, as in SYNTH_PITCH
SOUND_SLIDE   = 4                     ; word: added to the pitch each frame
SOUND_ATTACK  = 6
SOUND_DECAY   = 7
SOUND_SUSTAIN = 8
SOUND_RELEASE = 9
SOUND_LENGTH  = 10                    ; frames until the release starts
SOUND_VOLUME  = 11
SOUND_SIZE    = 12

; One channel in `effects`.
EFFECT_LEFT   = 0                     ; frames until the release starts
EFFECT_SLIDE  = 1                     ; word
EFFECT_SIZE   = 3

HIGHEST_PITCH = NOTE_G9 + 255

        .var effects, 2 * EFFECT_SIZE
        .var last_effect, 1           ; the channel used last, 0 or 1

; `play`. In: r0 = sound. For scripts.
play_sound:
        pushw w3
        sub  r0, #1
        mov  r1, #SOUND_SIZE
        mul  w2, r0, r1
        addw w2, #sounds
        ; Use the other channel, unless it is busy and this one is not.
        ld   r3, [last_effect]
        xor  r3, #1
        call @channel
        ld   r0, [w3+SYNTH_LEVEL]
        test r0, r0
        jeq  @chosen
        xor  r3, #1
        call @channel
        ld   r0, [w3+SYNTH_LEVEL]
        test r0, r0
        jeq  @chosen
        xor  r3, #1
        call @channel
@chosen:
        st   [last_effect], r3
        ld   r0, [w2+SOUND_WAVE]
        st   [w3+SYNTH_WAVE], r0
        ld   r0, [w2+SOUND_PULSE]
        st   [w3+SYNTH_PULSE], r0
        ldw  w0, [w2+SOUND_PITCH]
        stw  [w3+SYNTH_PITCH], w0
        ldw  w0, [w2+SOUND_ATTACK]
        stw  [w3+SYNTH_ATTACK], w0    ; and decay
        ldw  w0, [w2+SOUND_SUSTAIN]
        stw  [w3+SYNTH_SUSTAIN], w0   ; and release
        ld   r0, [w2+SOUND_VOLUME]
        st   [w3+SYNTH_LEFT], r0
        st   [w3+SYNTH_RIGHT], r0
        mov  r0, #1
        st   [w3+SYNTH_GATE], r0
        mov  r0, #EFFECT_SIZE
        mul  w3, r3, r0
        addw w3, #effects
        ld   r0, [w2+SOUND_LENGTH]
        st   [w3+EFFECT_LEFT], r0
        ldw  w0, [w2+SOUND_SLIDE]
        stw  [w3+EFFECT_SLIDE], w0
        popw w3
        ret

; In: r3 = 0 or 1. Out: w3 = its synth channel.
@channel:
        ext  w3, r3
        shlw w3, #4
        addw w3, #SYNTH4
        ret

; A frame of each effect: slide its pitch, and release it in time.
run_sounds:
        pushw w2
        pushw w3
        movw w2, #effects
        movw w3, #SYNTH4
@next:  ld   r0, [w3+SYNTH_LEVEL]
        test r0, r0
        jeq  @time
        ldw  w0, [w3+SYNTH_PITCH]
        ldw  w1, [w2+EFFECT_SLIDE]
        addw w0, w1
        cmpw w0, #0
        jges @in_range                ; both ends of the range look negative when passed
        test r3, r3
        movw w0, #HIGHEST_PITCH
        jges @in_range
        movw w0, #0
@in_range:
        stw  [w3+SYNTH_PITCH], w0
@time:  ld   r0, [w2+EFFECT_LEFT]
        test r0, r0
        jeq  @skip
        sub  r0, #1
        st   [w2+EFFECT_LEFT], r0
        jne  @skip
        st   [w3+SYNTH_GATE], r0
@skip:  addw w2, #EFFECT_SIZE
        addw w3, #16
        cmpw w3, #SYNTH4 + 32
        jne  @next
        popw w3
        popw w2
        ret
