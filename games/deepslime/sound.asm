; Sound effects and jingles. What plays them is in shared/sound.asm, and the music is in music.asm.

        .include "../shared/sound.asm"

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

; Pairs of a MIDI note and its length in frames. 0 ends them.
item_notes:  .byte 60, 6, 64, 6, 67, 6, 72, 6, 76, 6, 79, 10, 77, 10, 79, 30, 0
small_notes: .byte 67, 5, 72, 5, 76, 5, 79, 16, 0
save_notes:  .byte 72, 6, 79, 6, 84, 14, 0
win_notes:   .byte 55, 8, 60, 8, 64, 8, 67, 8, 72, 16, 71, 8, 72, 40, 0

start_sound:
        voice 0, WAVE_PULSE, 48, 2, 40, 50, 20, 50
        voice 1, WAVE_SINE, 0, 1, 34, 0, 0, 74
        voice 2, WAVE_TRIANGLE, 0, 1, 40, 110, 10, 120
        voice 3, WAVE_PULSE, 128, 0, 10, 0, 0, 100
        voice 4, WAVE_PULSE, 96, 0, 18, 0, 0, 80
        voice 5, WAVE_NOISE, 0, 0, 5, 0, 0, 26
        ret

; ---- Choosing the music

SONG_NONE    = 0
SONG_DRAIN   = 1                      ; the order of `songs`
SONG_LAB     = 2
SONG_CORE    = 3
SONG_BOSS    = 4
SONG_ESCAPE  = 5
SONG_END     = 6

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
        jmp  play_song

; Turn the music off or back on, and remember which.
switch_music:
        ld   r0, [save + save_muted]
        xor  r0, #1
        st   [save + save_muted], r0
        call write_save
        jmp  silence_music
