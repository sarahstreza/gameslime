; The sounds of the flight, and the music of the title.
; Channel 8 is for effects, 9 for the horn that warns of a stall, 10 for the wind and 11 for the engine.
; The radio of later stages gets a sample channel.

        .include "../shared/sound.asm"
        .include "../shared/instruments.asm"
        .include "../shared/music.asm"
        .include "songs.asm"

        .asset blast_sound, pcm, file="../shared/sounds/blast.wav"
        .asset big_blast_sound, pcm, file="../shared/sounds/big_blast.wav"

; Four cylinders. A phone plays nothing of the lowest part, so the operators that move others add plenty
; above it.
engine_voice:
        instrument 4, 6
        operator WAVE_SINE, 0, 128, 0, 222, 0, 0, 255, 0, 200
        operator WAVE_SAW, 0, 256, 0, 236, 60, 0, 255, 0, 400
        operator WAVE_NOISE, 0, 1024, 0, 188, 0, 0, 255, 0, 200
        operator WAVE_TRIANGLE, 0, 512, 5, 240, 60, 0, 255, 0, 400
wind_voice:
        instrument 7, 0
        operator WAVE_NOISE, 0, 1024, 0, 232, 100, 0, 255, 0, 300
        operator WAVE_NOISE, 0, 700, 0, 226, 100, 0, 255, 0, 300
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
        movp p0, #engine_voice
        stp  [ENGINE + SYNTH_INSTRUMENT], p0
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

; Set the sounds that never stop, once for each picture. Changes p0 to p3.
hear_plane:
        ldp  p0, [broken]
        cmpp p0, #0
        jne  hush_plane
        ; The engine: higher and louder with its turns, and with more of a growl under power.
        ldp  p0, [rpm]
        mulf p0, #2.1
        ftoi p0, p0
        add  r0, #30 * 256
        stw  [ENGINE + SYNTH_PITCH], r0
        ldp  p0, [power]
        mulf p0, #58
        addf p0, #44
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
        mulf p1, #0.011
        ftoi p1, p1
        stw  [WIND + SYNTH_LEFT], r2
        stw  [WIND + SYNTH_RIGHT], r2
        mulf p0, #60
        ftoi p0, p0
        add  r0, #56 * 256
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
