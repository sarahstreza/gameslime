; Sound effects. Channel 8 is for what she does, 9 for what happens to her, 10 for what is good and 11
; for the ground. Channel 7 is the hiss of her wheels.

        .include "../shared/sound.asm"

        .asset blast_sound, pcm, file="../shared/sounds/blast.wav"

goo_voice:
        instrument 4, 3
        operator WAVE_SINE, 0, 512, 0, 205, 0, 200, 0, 0, 60
        operator WAVE_SINE, 0, 256, 0, 250, 1, 340, 0, 0, 60
        operator WAVE_SINE, 0, 256, 0, 190, 0, 90, 0, 0, 60
        operator WAVE_SINE, 0, 512, 0, 230, 1, 180, 0, 0, 60
chime_voice:
        instrument 4, 0
        operator WAVE_SINE, 0, 1024, 0, 184, 0, 300, 0, 0, 80
        operator WAVE_SINE, 0, 256, 0, 248, 1, 2000, 0, 0, 500
        operator WAVE_SINE, 0, 512, 0, 170, 0, 300, 0, 0, 80
        operator WAVE_PULSE, 64, 256, 8, 220, 1, 1200, 0, 0, 400
metal_voice:
        instrument 4, 5
        operator WAVE_SINE, 0, 904, 0, 214, 0, 200, 60, 0, 80
        operator WAVE_SINE, 0, 256, 0, 240, 0, 400, 60, 0, 100
        operator WAVE_SINE, 0, 1690, 0, 200, 0, 120, 0, 0, 60
        operator WAVE_SINE, 0, 512, 0, 232, 0, 300, 0, 0, 80
air_voice:
        instrument 7, 0
        operator WAVE_NOISE, 0, 1024, 0, 236, 12, 260, 0, 0, 60
        operator WAVE_TRIANGLE, 0, 256, 0, 222, 4, 200, 0, 0, 60
        no_operator
        no_operator
wheel_voice:
        instrument 7, 0
        operator WAVE_NOISE, 0, 512, 0, 226, 20, 0, 255, 0, 60
        operator WAVE_NOISE, 0, 1792, 0, 206, 20, 0, 255, 0, 60
        no_operator
        no_operator

sound_jump:       tone 8, goo_voice, 60 * 256, $00E0, 9, 150, 40
sound_push:       tone 8, air_voice, 62 * 256, $0120, 12, 170, 40
sound_trick:      tone 8, air_voice, 72 * 256, $0100, 10, 130, 50
sound_melt:       tone 8, goo_voice, 66 * 256, -$0140, 10, 140, 60
sound_hurt:       tone 9, goo_voice, 70 * 256, -$01A0, 16, 200, 60
sound_splat:      tone 9, goo_voice, 55 * 256, -$0100, 18, 220, 60
sound_stumble:    tone 9, goo_voice, 62 * 256, -$0060, 8, 150, 40
sound_gone:       tone 9, goo_voice, 76 * 256, -$0080, 60, 220, 120
sound_pay:        tone 10, chime_voice, 76 * 256, $0100, 8, 150, 110
sound_flow:       tone 10, chime_voice, 64 * 256, $00C0, 20, 150, 140
sound_heal:       tone 10, chime_voice, 84 * 256, $0040, 5, 100, 120
sound_checkpoint: tone 10, chime_voice, 67 * 256, $00C0, 26, 190, 160
sound_rail:       tone 11, metal_voice, 66 * 256, 0, 6, 150, 60
sound_land:       tone 11, goo_voice, 45 * 256, -$0080, 5, 110, 10
sound_break:      recorded blast_sound, 300, 180, 40

WHEELS = SYNTH0 + 7 * SYNTH_SIZE

set_sound:
        mov  r0, #180
        stw  [ECHO_DELAY], r0
        mov  r0, #80
        stw  [ECHO_FEEDBACK], r0
        mov  r0, #110
        stw  [ECHO_DAMP], r0
        mov  r0, #130
        stw  [ECHO_LEFT], r0
        stw  [ECHO_RIGHT], r0
        movp p0, #wheel_voice
        stp  [WHEELS + SYNTH_INSTRUMENT], p0
        ret

; The hiss of her wheels, higher and louder the faster they turn. Once a frame, and with r0 = 0 for
; silence. In: r0 = whether they touch something, p1 = her speed, not below 0.
hiss:   test r0, r0
        jne  @on
        stw  [WHEELS + SYNTH_GATE], r0
        ret
@on:    push r8
        mov  r8, r0
        movp p0, p1
        mulf p0, #600
        ftoi p0, p0
        add  r0, #52 * 256
        cmp  r8, #2                   ; a rail sounds higher
        jne  @pitch
        add  r0, #14 * 256
@pitch: stw  [WHEELS + SYNTH_PITCH], r0
        mulf p1, #11
        ftoi p1, p1
        stw  [WHEELS + SYNTH_LEFT], r2
        stw  [WHEELS + SYNTH_RIGHT], r2
        ldw  r0, [WHEELS + SYNTH_GATE]
        test r0, r0
        jne  @done
        mov  r0, #1
        stw  [WHEELS + SYNTH_GATE], r0
@done:  pop  r8
        ret
