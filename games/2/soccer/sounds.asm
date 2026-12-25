; The sounds of a match, and which music plays when.

        .include "../shared/sound.asm"
        .include "../shared/instruments.asm"
        .include "../shared/music.asm"

thump_voice:
        instrument 4, 3
        operator WAVE_SINE, 0, 256, 0, 216, 0, 60, 0, 0, 40
        operator WAVE_SINE, 0, 256, 0, 252, 0, 120, 0, 0, 40
        operator WAVE_NOISE, 0, 512, 0, 220, 0, 30, 0, 0, 30
        operator WAVE_TRIANGLE, 0, 512, 0, 236, 0, 60, 0, 0, 30
whistle_voice:
        instrument 4, 2
        operator WAVE_SINE, 0, 6, 0, 214, 0, 0, 255, 0, 60
        operator WAVE_SINE, 0, 256, 0, 236, 6, 0, 255, 0, 40
        operator WAVE_NOISE, 0, 1024, 0, 190, 0, 0, 255, 0, 40
        operator WAVE_SINE, 0, 256, 24, 230, 6, 0, 255, 0, 40
clang_voice:
        instrument 4, 0
        operator WAVE_SINE, 0, 896, 0, 214, 0, 400, 0, 0, 200
        operator WAVE_SINE, 0, 256, 0, 250, 0, 700, 0, 0, 300
        operator WAVE_SINE, 0, 1411, 0, 204, 0, 300, 0, 0, 200
        operator WAVE_SINE, 0, 512, 5, 236, 0, 500, 0, 0, 300
swish_voice:
        instrument 7, 0
        operator WAVE_NOISE, 0, 512, 0, 224, 4, 260, 0, 0, 100
        no_operator
        no_operator
        no_operator

sound_pass:    tone 8, thump_voice, 50 * 256, -$0100, 5, 110, 10
sound_shot:    tone 8, thump_voice, 46 * 256, -$0140, 7, 210, 30
sound_touch:   tone 8, thump_voice, 54 * 256, -$0100, 4, 70, 10
sound_bounce:  tone 8, thump_voice, 52 * 256, -$0100, 4, 60, 10
sound_tackle:  tone 9, thump_voice, 44 * 256, -$0080, 7, 150, 20
sound_slide:   tone 9, swish_voice, 60 * 256, -$0060, 20, 80, 20
sound_glove:   tone 9, thump_voice, 57 * 256, -$0180, 5, 170, 20
sound_net:     tone 9, swish_voice, 72 * 256, -$0100, 16, 150, 30
sound_post:    tone 9, clang_voice, 74 * 256, 0, 20, 200, 80
sound_whistle: tone 10, whistle_voice, 98 * 256, 0, 26, 90, 40
sound_long_whistle: tone 10, whistle_voice, 98 * 256, 0, 80, 100, 50
sound_choose:  tone 11, chip_pluck, 76 * 256, 0, 5, 120, 30
sound_move:    tone 11, chip_pluck, 69 * 256, 0, 3, 80, 20

; The sounds of what the ball hits. Changes r0.
ball_noises:
        ldw  r0, [ball_hit]
        test r0, #HIT_POST
        jeq  @net
        effect sound_post
        mov  r0, #1
        stw  [excited], r0
        ldw  r0, [ball_hit]
@net:   test r0, #HIT_NET
        jeq  @grass
        effect sound_net
        ldw  r0, [ball_hit]
@grass: test r0, #HIT_GRASS
        jeq  @done
        effect sound_bounce
@done:  ret

; ---- The crowd, on two of the channels that play the drums of the menus

        .asset crowd_sound, pcm, file="sounds/crowd.wav", loop=0
        .asset song_sound, pcm, file="sounds/song.wav", loop=0
        .asset cheer_sound, pcm, file="sounds/cheer.wav"
        .asset ooh_sound, pcm, file="sounds/ooh.wav"
sound_cheer:       recorded cheer_sound, 256, 230, 60
sound_away_cheer:  recorded cheer_sound, 270, 110, 60
sound_ooh:         recorded ooh_sound, 256, 190, 60

CROWD_CHANNEL = SAMPLE0
SONG_CHANNEL  = SAMPLE0 + SAMPLE_SIZE
        .var crowd_volume, 2          ; in 16ths
        .var song_volume, 2
        .var song_time, 2             ; frames until they start to sing, or stop
        .var singing, 2
        .var ground_large, 2
SONG_PAUSE  = 1800
SONG_LENGTH = 1530                    ; the frames of the recording, three times

        .macro start_loop channel, asset
        movp p0, #\asset
        stp  [\channel + SAMPLE_START], p0
        movp p0, #count(\asset)
        stp  [\channel + SAMPLE_LENGTH], p0
        movp p0, #loop(\asset)
        stp  [\channel + SAMPLE_LOOP], p0
        mov  r0, #rate(\asset)
        stw  [\channel + SAMPLE_RATE], r0
        mov  r0, #format(\asset)
        stw  [\channel + SAMPLE_FORMAT], r0
        mov  r0, #0
        stw  [\channel + SAMPLE_LEFT], r0
        stw  [\channel + SAMPLE_RIGHT], r0
        stw  [\channel + SAMPLE_ECHO], r0
        mov  r0, #1
        stw  [\channel + SAMPLE_PLAY], r0
        .endm

; Out: r1 = nearer to r0 by at most r2. Changes r3.
go_toward:
        mov  r3, r0
        sub  r3, r1
        jges @up
        neg  r3
        cmp  r3, r2
        jleu @there
        sub  r1, r2
        ret
@up:    cmp  r3, r2
        jleu @there
        add  r1, r2
        ret
@there: mov  r1, r0
        ret

begin_crowd:
        start_loop CROWD_CHANNEL, crowd_sound
        mov  r0, #0
        stw  [crowd_volume], r0
        stw  [song_volume], r0
        stw  [singing], r0
        mov  r0, #600
        stw  [song_time], r0
        ret

end_crowd:
        mov  r0, #0
        stw  [CROWD_CHANNEL + SAMPLE_PLAY], r0
        stw  [SONG_CHANNEL + SAMPLE_PLAY], r0
        ret

; Once a frame of a match: louder near the goals, and now and then they sing. Changes everything.
crowd_frame:
        ldw  r0, [excited]
        test r0, r0
        jeq  @calm
        effect sound_ooh
        mov  r0, #0
        stw  [excited], r0
@calm:  ldw  r0, [phase]
        cmp  r0, #PHASE_GOAL
        jne  @bed
        ldw  r0, [phase_time]
        cmp  r0, #2
        jne  @bed
        ; Most of them are here for the first team.
        ldw  r0, [goal_side]
        test r0, r0
        jne  @away
        effect sound_cheer
        jmp  @bed
@away:  effect sound_away_cheer
@bed:   ldp  p0, [ball_x]
        absf p0
        mulf p0, #1.0 / LONG_HALF
        mulf p0, p0
        mulf p0, #90 * 16
        addf p0, #70 * 16
        ftoi p0, p0
        ldw  r1, [phase]
        cmp  r1, #PHASE_REPLAY
        jgeu @quiet
        cmp  r1, #PHASE_GOAL
        jne  @ground
        mov  r0, #200 * 16
        jmp  @ground
@quiet: mov  r0, #60 * 16
@ground:
        ldw  r1, [ground_large]
        test r1, r1
        jne  @move
        mov  r1, #150                 ; fewer people
        mulq r0, r0, r1
@move:  ldw  r1, [crowd_volume]
        mov  r2, #12
        call go_toward
        stw  [crowd_volume], r1
        shr  r1, #4
        stw  [CROWD_CHANNEL + SAMPLE_LEFT], r1
        stw  [CROWD_CHANNEL + SAMPLE_RIGHT], r1
        ; The song.
        ldw  r0, [song_time]
        sub  r0, #1
        stw  [song_time], r0
        jne  @fade
        ldw  r0, [singing]
        xor  r0, #1
        stw  [singing], r0
        jeq  @stop
        start_loop SONG_CHANNEL, song_sound
        mov  r0, #SONG_LENGTH
        stw  [song_time], r0
        jmp  @fade
@stop:  ldw  r0, [RANDOM]
        and  r0, #1023
        add  r0, #SONG_PAUSE
        stw  [song_time], r0
@fade:  mov  r0, #0
        ldw  r1, [singing]
        test r1, r1
        jeq  @song
        ldw  r1, [phase]
        cmp  r1, #PHASE_GOAL
        jgeu @song
        mov  r0, #96 * 16
@song:  ldw  r1, [song_volume]
        mov  r2, #10
        call go_toward
        stw  [song_volume], r1
        shr  r1, #4
        stw  [SONG_CHANNEL + SAMPLE_LEFT], r1
        stw  [SONG_CHANNEL + SAMPLE_RIGHT], r1
        ret

; The ball went out behind the line. A shot that was close?
miss_noise:
        ldp  p0, [ball_z]
        absf p0
        cmpf p0, #11
        jgts @done
        ldp  p0, [ball_speed_x]
        absf p0
        cmpf p0, #9
        jlts @done
        mov  r0, #1
        stw  [excited], r0
@done:  ret

; ---- Music

        .var tune, 4                  ; what plays, or would if the music were on
        .var tune_on, 2

set_sound:
        mov  r0, #200
        stw  [ECHO_DELAY], r0
        mov  r0, #96
        stw  [ECHO_FEEDBACK], r0
        mov  r0, #110
        stw  [ECHO_DAMP], r0
        mov  r0, #150
        stw  [ECHO_LEFT], r0
        stw  [ECHO_RIGHT], r0
        ret

; In: p0 = the song, or 0. Nothing happens if it is playing already.
play_tune:
        ldp  p1, [tune]
        cmpp p0, p1
        jeq  @done
        stp  [tune], p0
        ldw  r2, [set_music]
        stw  [tune_on], r2
        test r2, r2
        jne  start_song
        movp p0, #0
        jmp  start_song
@done:  ret

; After a change of the settings.
set_volumes:
        ldw  r0, [set_music]
        ldw  r1, [tune_on]
        cmp  r0, r1
        jeq  @done
        stw  [tune_on], r0
        movp p2, #0
        test r0, r0
        jeq  @set
        ldp  p2, [tune]
@set:   movp p0, p2
        jmp  start_song
@done:  ret

        .include "songs.asm"
