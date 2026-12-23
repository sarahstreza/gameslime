; Sound effects, jingles and the choice of music. What plays them is in shared/sound.asm.

SOUND_HIT    = 1                      ; the order of `effects`. If two start together, the later one here wins
SOUND_SPIT   = 2
SOUND_SPIKE  = 3
SOUND_POOF   = 4
SOUND_GEM    = 5
SOUND_GEYSER = 6
SOUND_HURT   = 7
SOUND_TICK   = 8
SOUND_SNACK  = 9
SOUND_WINDUP = 10
SOUND_DASH   = 11
SOUND_RING   = 12
SOUND_FALL   = 13
SOUND_SPLAT  = 14

effects:
        sound 4, WAVE_NOISE, NOTE_C7, -200, 4, 22
        sound 3, WAVE_SINE, NOTE_G5, -300, 6, 50
        sound 3, WAVE_TRIANGLE, NOTE_E6, -350, 6, 50
        sound 4, WAVE_NOISE, NOTE_G6, -500, 9, 46
        sound 3, WAVE_PULSE, NOTE_C7, 200, 5, 26
        sound 4, WAVE_NOISE, NOTE_C5, 250, 20, 80
        sound 3, WAVE_SAW, NOTE_E4, -300, 12, 110
        sound 3, WAVE_PULSE, NOTE_C6, 0, 4, 50
        sound 3, WAVE_SINE, NOTE_C5, 260, 16, 120
        sound 3, WAVE_SAW, NOTE_C4, 60, 38, 80
        sound 4, WAVE_NOISE, NOTE_C6, -140, 30, 120
        sound 3, WAVE_PULSE, NOTE_G6, -260, 24, 80
        sound 4, WAVE_NOISE, NOTE_C5, -120, 40, 150
        sound 3, WAVE_SINE, NOTE_C5, -160, 50, 200

; Pairs of a MIDI note and its length in frames. 0 ends them.
level_notes:    .byte 72, 5, 76, 5, 79, 5, 84, 14, 0
treasure_notes: .byte 67, 5, 71, 5, 74, 5, 79, 5, 83, 5, 86, 20, 0
lose_notes:     .byte 67, 12, 63, 12, 60, 12, 55, 30, 0
win_notes:      .byte 60, 8, 64, 8, 67, 8, 72, 14, 69, 8, 72, 8, 76, 14, 74, 8, 76, 8, 79, 40, 0

start_sound:
        voice 0, WAVE_PULSE, 64, 1, 30, 70, 12, 46
        voice 1, WAVE_PULSE, 32, 1, 16, 0, 0, 24
        voice 2, WAVE_TRIANGLE, 0, 0, 24, 100, 6, 120
        voice 3, WAVE_PULSE, 128, 0, 10, 0, 0, 100
        voice 4, WAVE_PULSE, 96, 0, 18, 0, 0, 80
        voice 5, WAVE_NOISE, 0, 0, 5, 0, 0, 24
        ret

SONG_NONE    = 0
SONG_TITLE   = 1                      ; the order of `songs`
SONG_FIELD   = 2
SONG_HERO    = 3

; Turn the music off or back on, and remember which.
switch_music:
        ld   r0, [save + save_muted]
        xor  r0, #1
        st   [save + save_muted], r0
        call write_save
        jmp  silence_music
