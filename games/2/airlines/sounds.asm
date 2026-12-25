; The sounds of the flight, and the music of the title.
; Channel 8 is for effects, 9 for the horn that warns of a stall, 10 for the wind and 11 for the engine.
; The radio has sample channels 2 and 3, see speech.asm.

        .include "../shared/sound.asm"
        .include "../shared/instruments.asm"
        .include "../shared/music.asm"
        .include "songs.asm"

        .asset blast_sound, pcm, file="../shared/sounds/blast.wav"
        .asset big_blast_sound, pcm, file="../shared/sounds/big_blast.wav"

; A low drone, as one hears it through a cabin and a headset. It never stops, so it must not tire anyone:
; no noise, no saw, and little above 600 Hz. The two halves are slightly out of tune, which makes it throb.
; A phone plays nothing of the lowest part, but does play the second one, an octave higher.
engine_voice:
        instrument 4, 2
        operator WAVE_SINE, 0, 256, 0, 194, 0, 0, 255, 0, 200
        operator WAVE_SINE, 0, 256, 0, 240, 60, 0, 255, 0, 400
        operator WAVE_SINE, 0, 256, 3, 184, 0, 0, 255, 0, 200
        operator WAVE_SINE, 0, 512, 3, 226, 60, 0, 255, 0, 400
; Two of them, a little apart, so that they beat slowly against each other.
twin_voice:
        instrument 4, 2
        operator WAVE_SINE, 0, 256, 0, 196, 0, 0, 255, 0, 200
        operator WAVE_SINE, 0, 256, 0, 240, 60, 0, 255, 0, 400
        operator WAVE_SINE, 0, 512, 5, 188, 0, 0, 255, 0, 200
        operator WAVE_SINE, 0, 512, 5, 222, 60, 0, 255, 0, 400
; A jet from inside: mostly air, a hum below it, and far away a fine whistle that rises with the power.
jet_voice:
        instrument 7, 0
        operator WAVE_NOISE, 0, 384, 0, 236, 200, 0, 255, 0, 600
        operator WAVE_SINE, 0, 256, 0, 240, 200, 0, 255, 0, 600
        operator WAVE_SINE, 0, 3072, 2, 190, 200, 0, 255, 0, 600
        operator WAVE_SINE, 0, 512, 3, 224, 200, 0, 255, 0, 600
wind_voice:
        instrument 7, 0
        operator WAVE_NOISE, 0, 512, 0, 228, 100, 0, 255, 0, 300
        operator WAVE_NOISE, 0, 300, 0, 230, 100, 0, 255, 0, 300
        no_operator
        no_operator
horn_voice:
        instrument 7, 0
        operator WAVE_PULSE, 60, 256, 0, 226, 10, 0, 255, 0, 40
        operator WAVE_PULSE, 90, 256, 30, 218, 10, 0, 255, 0, 40
        no_operator
        no_operator
squeal_voice:
        instrument 4, 6
        operator WAVE_NOISE, 0, 512, 0, 214, 0, 0, 255, 0, 80
        operator WAVE_SAW, 0, 256, 0, 236, 2, 260, 0, 0, 100
        operator WAVE_NOISE, 0, 2048, 0, 200, 0, 0, 255, 0, 80
        operator WAVE_SINE, 0, 384, 0, 226, 2, 200, 0, 0, 100
click_voice:
        instrument 7, 0
        operator WAVE_NOISE, 0, 1536, 0, 230, 0, 60, 0, 0, 30
        operator WAVE_TRIANGLE, 0, 512, 0, 232, 0, 90, 0, 0, 30
        no_operator
        no_operator

sound_click:   tone 8, click_voice, 70 * 256, 0, 3, 130, 20
sound_choose:  tone 8, bell, 76 * 256, 0, 5, 120, 110
sound_good:    tone 8, bell, 72 * 256, 0, 20, 150, 130
sound_on:      tone 8, bell, 79 * 256, 0, 6, 110, 110
sound_off:     tone 8, bell, 67 * 256, 0, 14, 150, 110
sound_wheels:  tone 8, squeal_voice, 34 * 256, $0010, 50, 60, 30
sound_squeal:  tone 8, squeal_voice, 80 * 256, -$0060, 12, 120, 40
sound_crash:   recorded big_blast_sound, 230, 256, 110
sound_bump:    recorded blast_sound, 130, 120, 40

ENGINE = SYNTH11
WIND   = SYNTH10
HORN   = SYNTH9

ECHO_TIME = 230

set_sound:
        mov  r0, #ECHO_TIME
        stw  [ECHO_DELAY], r0
        mov  r0, #90
        stw  [ECHO_FEEDBACK], r0
        mov  r0, #100
        stw  [ECHO_DAMP], r0
        mov  r0, #150
        stw  [ECHO_LEFT], r0
        stw  [ECHO_RIGHT], r0
        movp p0, #wind_voice
        stp  [WIND + SYNTH_INSTRUMENT], p0
        movp p0, #horn_voice
        stp  [HORN + SYNTH_INSTRUMENT], p0
        mov  r0, #81 * 256
        stw  [HORN + SYNTH_PITCH], r0
        mov  r0, #60
        stw  [HORN + SYNTH_LEFT], r0
        stw  [HORN + SYNTH_RIGHT], r0
        ret

        .var tune, 4                  ; the song that plays, or 0

; In: p0 = the song, or 0. Nothing happens if it is playing already.
play_tune:
        ldp  p1, [tune]
        cmpp p0, p1
        jeq  @done
        stp  [tune], p0
        di                            ; the interrupt plays the music
        call start_song
        ei
@done:  ret

; Everything is quieter in a pause. In: r0 = whether the game is paused.
set_volume:
        mov  r1, #256
        test r0, r0
        jeq  @loud
        mov  r1, #70
@loud:  stw  [MASTER_LEFT], r1
        stw  [MASTER_RIGHT], r1
        ret

        .var voice_known, 4           ; the instrument of the engine
        .var rpm_known, 4             ; the turns of the engine that the ear has got used to

; Set the sounds that never stop, once for each picture. Changes p0 to p3.
hear_plane:
        ldp  p0, [broken]
        cmpp p0, #0
        jne  hush_plane
        ; Another plane has another engine, which starts from silence.
        ldp  p1, [plane]
        ldp  p1, [p1 + P_VOICE]
        ldp  p0, [voice_known]
        cmpp p0, p1
        jeq  @runs
        stp  [voice_known], p1
        call hush_plane
        ldp  p1, [voice_known]
        stp  [ENGINE + SYNTH_INSTRUMENT], p1
        ret
@runs:  ; The engine: a little higher and louder with its turns.
        ldp  p0, [rpm]
        movp p2, p0
        mulf p0, #1.05
        ftoi p0, p0
        add  r0, #30 * 256
        stw  [ENGINE + SYNTH_PITCH], r0
        ; What does not change, one stops hearing. So it is loud while its turns change, and then steps back.
        ldp  p1, [rpm_known]
        movp p3, p2
        subf p3, p1
        movp p0, p3
        mulf p0, #0.012
        addf p1, p0
        stp  [rpm_known], p1
        absf p3
        mulf p3, #0.001
        limit p3, 0.0, 0.5
        addf p3, #0.5
        ldp  p0, [power]
        mulf p0, #44
        addf p0, #34
        mulf p0, p3
        ldw  r2, [view]
        test r2, r2
        jeq  @inside
        mulf p0, #0.8
@inside:
        ftoi p0, p0
        stw  [ENGINE + SYNTH_LEFT], r0
        stw  [ENGINE + SYNTH_RIGHT], r0
        ; The wind.
        ldp  p0, [air_speed]
        limit p0, 0.0, 110.0
        movp p1, p0
        mulf p1, p0
        mulf p1, #0.008
        ldp  p3, [rain_heard]
        mulf p3, #1.0
        addf p1, p3
        ftoi p1, p1
        stw  [WIND + SYNTH_LEFT], r2
        stw  [WIND + SYNTH_RIGHT], r2
        mulf p0, #60
        ftoi p0, p0
        add  r0, #50 * 256
        stw  [WIND + SYNTH_PITCH], r0
        mov  r2, #1
        stw  [ENGINE + SYNTH_GATE], r2
        stw  [WIND + SYNTH_GATE], r2
        ; The horn sounds a little before the stall.
        mov  r4, #0
        ldw  r3, [wheels_down]
        test r3, r3
        jne  @horn
        ldp  p0, [plane]
        ldp  p0, [p0 + P_STALL]
        subf p0, #0.05
        ldp  p1, [air_angle]
        cmpf p1, p0
        jles @horn
        mov  r4, #1
@horn:  stw  [HORN + SYNTH_GATE], r4
        ret

hush_plane:
        mov  r0, #0
        stw  [ENGINE + SYNTH_GATE], r0
        stw  [WIND + SYNTH_GATE], r0
        stw  [HORN + SYNTH_GATE], r0
        ret
