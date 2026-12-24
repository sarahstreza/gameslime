; Instruments for any game. They need shared/sound.asm.
;
; An operator is: wave, pulse, multiple, detune, level, attack, decay, sustain, fade, release.
; Halving how far one moves the next takes 16 levels, so a `level` of 191 bends a wave by a quarter of
; a cycle and 207 by half of one.

; A bright brass for melodies. One operator moves three, which are a little out of tune.
brass_lead:
        instrument 5, 4
        operator WAVE_SINE, 0, 256, 0, 202, 0, 260, 238, 0, 40
        operator WAVE_SINE, 0, 256, -7, 240, 5, 500, 245, 0, 25
        operator WAVE_SINE, 0, 256, 8, 228, 5, 500, 245, 0, 25
        operator WAVE_SINE, 0, 512, 0, 222, 5, 300, 238, 0, 25

; Softer, for a second voice below it.
soft_lead:
        instrument 4, 3
        operator WAVE_SINE, 0, 256, 0, 188, 0, 400, 238, 0, 40
        operator WAVE_SINE, 0, 256, 0, 244, 8, 500, 245, 0, 25
        operator WAVE_SINE, 0, 512, 0, 170, 0, 200, 225, 0, 40
        operator WAVE_SINE, 0, 256, 9, 226, 8, 500, 245, 0, 25

; A plucked electric bass that growls. The speakers of a phone play nothing of its lowest notes, only the
; harmonics that operators 1 and 3 add. More of those make it louder there.
slap_bass:
        instrument 4, 5
        operator WAVE_SINE, 0, 256, 0, 226, 0, 360, 224, 0, 30
        operator WAVE_SINE, 0, 256, 0, 249, 2, 600, 232, 0, 18
        operator WAVE_SINE, 0, 512, 0, 210, 0, 260, 214, 0, 30
        operator WAVE_TRIANGLE, 0, 256, 0, 240, 2, 600, 232, 0, 18

; Two pulse waves and a high sine, short enough for fast chords.
chip_pluck:
        instrument 7, 0
        operator WAVE_PULSE, 64, 256, 0, 226, 1, 160, 200, 500, 25
        operator WAVE_PULSE, 128, 256, 11, 214, 1, 120, 185, 400, 25
        operator WAVE_SINE, 0, 1024, 0, 206, 1, 90, 170, 300, 25
        no_operator

; Four saws, each out of tune by its own amount.
strings:
        instrument 7, 0
        operator WAVE_SAW, 0, 256, -15, 216, 70, 0, 255, 0, 110
        operator WAVE_SAW, 0, 256, -4, 216, 70, 0, 255, 0, 110
        operator WAVE_SAW, 0, 256, 6, 216, 70, 0, 255, 0, 110
        operator WAVE_SAW, 0, 256, 14, 216, 70, 0, 255, 0, 110

; A bell: multiples that are not whole numbers ring.
bell:
        instrument 4, 0
        operator WAVE_SINE, 0, 896, 0, 194, 0, 700, 0, 0, 500
        operator WAVE_SINE, 0, 256, 0, 246, 1, 3600, 0, 0, 900
        operator WAVE_SINE, 0, 2565, 0, 170, 0, 160, 0, 0, 200
        operator WAVE_SINE, 0, 512, 3, 218, 1, 1800, 0, 0, 600

; An electric piano, as in so many games of the time.
electric_piano:
        instrument 4, 2
        operator WAVE_SINE, 0, 256, 0, 192, 0, 900, 190, 0, 200
        operator WAVE_SINE, 0, 256, -3, 244, 2, 1200, 215, 4000, 140
        operator WAVE_SINE, 0, 3584, 0, 176, 0, 120, 0, 0, 100
        operator WAVE_SINE, 0, 256, 4, 236, 2, 1200, 215, 4000, 140
