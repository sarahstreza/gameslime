; The sound effects, and which music plays when.
; Channel 7 is for the voices on the radio, 8 for the ship, 9 for the foes, 10 for what the ship catches and 11 for the rest.

        .include "../shared/sound.asm"
        .include "../shared/instruments.asm"
        .include "../shared/music.asm"
        .include "songs.asm"

        .asset blast_sound, pcm, file="../shared/sounds/blast.wav"
        .asset big_blast_sound, pcm, file="../shared/sounds/big_blast.wav"
        .asset glass_sound, pcm, file="../shared/sounds/glass.wav"

; ---- Instruments

; The lasers: a bright note that falls at once.
laser_voice:
        instrument 4, 4
        operator WAVE_SINE, 0, 768, 0, 214, 0, 160, 0, 0, 60
        operator WAVE_SINE, 0, 256, 0, 246, 0, 210, 0, 0, 60
        operator WAVE_SINE, 0, 256, 0, 196, 0, 120, 0, 0, 60
        operator WAVE_SAW, 0, 512, 6, 214, 0, 150, 0, 0, 60
; Something hard that is hit.
tick_voice:
        instrument 7, 0
        operator WAVE_NOISE, 0, 1536, 0, 236, 0, 120, 0, 0, 60
        operator WAVE_TRIANGLE, 0, 1024, 0, 236, 0, 260, 0, 0, 60
        no_operator
        no_operator
spit_voice:
        instrument 4, 6
        operator WAVE_SINE, 0, 384, 0, 218, 0, 500, 0, 0, 60
        operator WAVE_SINE, 0, 256, 0, 250, 2, 600, 0, 0, 80
        no_operator
        no_operator
; Something good.
chime_voice:
        instrument 4, 0
        operator WAVE_SINE, 0, 1024, 0, 184, 0, 300, 0, 0, 80
        operator WAVE_SINE, 0, 256, 0, 248, 1, 2000, 0, 0, 500
        operator WAVE_SINE, 0, 512, 0, 170, 0, 300, 0, 0, 80
        operator WAVE_PULSE, 64, 256, 8, 220, 1, 1200, 0, 0, 400
; Air and engines.
rush_voice:
        instrument 2, 6
        operator WAVE_NOISE, 0, 128, 0, 206, 0, 0, 255, 0, 300
        operator WAVE_SINE, 0, 256, 40, 196, 0, 0, 255, 0, 300
        operator WAVE_SINE, 0, 384, 0, 200, 0, 700, 150, 0, 300
        operator WAVE_SAW, 0, 256, 0, 236, 30, 0, 255, 0, 400

; ---- Effects

sound_laser:   tone 8, laser_voice, 84 * 256, -$02C0, 6, 60, 20
sound_rocket:  tone 11, rush_voice, 58 * 256, $00C0, 26, 130, 60
sound_tick:    tone 9, tick_voice, 76 * 256, -$0100, 3, 90, 20
sound_spit:    tone 9, spit_voice, 62 * 256, $0140, 10, 70, 50
sound_catch:   tone 10, chime_voice, 72 * 256, $0180, 9, 170, 130
sound_choose:  tone 10, chime_voice, 79 * 256, $0100, 6, 160, 120
sound_warn:    tone 10, chime_voice, 60 * 256, -$0080, 14, 150, 60
sound_roll:    tone 11, rush_voice, 66 * 256, -$00A0, 22, 130, 60
sound_barrel:  tone 11, rush_voice, 52 * 256, $0060, 60, 150, 60
sound_boost:   tone 11, rush_voice, 50 * 256, $0050, 40, 150, 60
sound_lock:    tone 10, chime_voice, 86 * 256, $0080, 3, 80, 40
sound_burst:   recorded blast_sound, 256, 190, 60
sound_break:   recorded blast_sound, 170, 256, 70
sound_blast:   recorded big_blast_sound, 256, 256, 90
sound_glass:   recorded glass_sound, 240, 230, 90

; ---- Music

        .var tune, 4                  ; what plays, or would without `no_music`
        .var no_music, 2

ECHO_TIME = 200

set_sound:
        mov  r0, #ECHO_TIME
        stw  [ECHO_DELAY], r0
        mov  r0, #96
        stw  [ECHO_FEEDBACK], r0
        mov  r0, #110
        stw  [ECHO_DAMP], r0
        mov  r0, #150
        stw  [ECHO_LEFT], r0
        stw  [ECHO_RIGHT], r0
        ret

; In: p0 = the song. Nothing happens if it is playing already.
play_tune:
        ldp  p1, [tune]
        cmpp p0, p1
        jeq  @done
        stp  [tune], p0
        ldw  r2, [no_music]
        test r2, r2
        jeq  start_song
@done:  ret

; Turn the music off, or on again from its start.
switch_music:
        ldw  r2, [no_music]
        xor  r2, #1
        stw  [no_music], r2
        movp p0, #0
        jne  start_song
        ldp  p0, [tune]
        jmp  start_song

; Everything is quieter in a pause. In: r0 = whether the game is paused.
set_volume:
        mov  r1, #256
        test r0, r0
        jeq  @loud
        mov  r1, #80
@loud:  stw  [MASTER_LEFT], r1
        stw  [MASTER_RIGHT], r1
        ret
