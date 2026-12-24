; The music. shared/music.asm explains how songs are written. The title, the ends and the mill have the
; songs of Slime Squadron, whose cast this game shares.

        .include "../squadron/songs.asm"

        ; A bass that gallops.
        .macro gallop root
        .byte \root, 2, \root, 1, \root, 1, \root + 12, 2, \root, 1, \root, 1
        .byte \root, 2, \root, 1, \root, 1, \root + 12, 2, \root + 10, 2
        .endm

; ---- A flight over land: Dm Dm Bb C Dm F Gm A, and higher up Bb C Am Dm Bb C D D

flight_song:
        .word 6, 7
        .long flight_drums, drum_kit
        voice brass_lead, 125, 109, 90, 14, flight_lead
        voice soft_lead, 58, 97, 70, 10, flight_second
        voice slap_bass, 116, 116, 0, 0, flight_bass
        voice chip_pluck, 84, 46, 70, 0, flight_ripple
        voice strings, 70, 42, 70, 0, flight_low
        voice strings, 54, 54, 70, 0, flight_middle
        voice strings, 42, 70, 70, 0, flight_high

flight_drums:
        .long beat_in, beat_in, beat_in, fill
flight_drums_2:
        .long beat_crash, beat, beat, beat, beat, beat, beat, fill
        .long beat_crash, beat, beat, beat_open, beat, beat, beat, fill
        .long half_crash, half, half, half, half, half, half, roll
        .long 0, flight_drums_2
flight_lead:     .long bar_rest, bar_rest, bar_rest, bar_rest
flight_lead_2:   .long climb, climb, soar_on, 0, flight_lead_2
flight_second:   .long bar_rest, bar_rest, bar_rest, bar_rest
flight_second_2: .long ride_rest, climb_second, soar_on_second, 0, flight_second_2
flight_bass:     .long climb_bass_in
flight_bass_2:   .long climb_bass, climb_bass, soar_on_bass, 0, flight_bass_2
flight_ripple:   .long climb_ripple_in
flight_ripple_2: .long climb_ripple, climb_ripple, soar_on_ripple, 0, flight_ripple_2
flight_low:      .long bar_rest, bar_rest, bar_rest, bar_rest
flight_low_2:    .long climb_low, climb_low, soar_on_low, 0, flight_low_2
flight_middle:   .long bar_rest, bar_rest, bar_rest, bar_rest
flight_middle_2: .long climb_middle, climb_middle, soar_on_middle, 0, flight_middle_2
flight_high:     .long bar_rest, bar_rest, bar_rest, bar_rest
flight_high_2:   .long climb_high, climb_high, soar_on_high, 0, flight_high_2

climb:
        .byte D5, 4, A4, 2, D5, 2, F5, 6, E5, 2
        .byte D5, 4, E5, 2, F5, 2, A5, 8
        .byte F5, 4, D5, 2, F5, 2, AS5, 6, A5, 2
        .byte G5, 4, E5, 2, G5, 2, C6, 6, AS5, 2
        .byte A5, 8, F5, 4, D5, 4
        .byte C5, 4, F5, 4, A5, 6, G5, 2
        .byte G5, 4, AS5, 4, D6, 6, C6, 2
        .byte CS6, 4, A5, 4, E5, 4, A5, 4
        .byte 0, 0
climb_second:
        .byte A4, 4, F4, 2, A4, 2, D5, 6, C5, 2
        .byte A4, 4, C5, 2, D5, 2, F5, 8
        .byte D5, 4, AS4, 2, D5, 2, F5, 6, F5, 2
        .byte E5, 4, C5, 2, E5, 2, G5, 6, G5, 2
        .byte F5, 8, D5, 4, A4, 4
        .byte A4, 4, C5, 4, F5, 6, E5, 2
        .byte D5, 4, G5, 4, AS5, 6, A5, 2
        .byte A5, 4, E5, 4, CS5, 4, E5, 4
        .byte 0, 0
soar_on:
        .byte D6, 12, C6, 2, AS5, 2
        .byte C6, 8, G5, 8
        .byte A5, 6, C6, 2, E6, 4, D6, 4
        .byte D6, 12, A5, 4
        .byte AS5, 6, D6, 2, F6, 8
        .byte E6, 8, C6, 8
        .byte D6, 16
        .byte FS5, 4, A5, 4, D6, 4, A5, 4
        .byte 0, 0
soar_on_second:
        .byte AS5, 12, A5, 2, F5, 2
        .byte G5, 8, E5, 8
        .byte E5, 6, A5, 2, C6, 4, A5, 4
        .byte F5, 12, F5, 4
        .byte F5, 6, AS5, 2, D6, 8
        .byte C6, 8, G5, 8
        .byte FS5, 16
        .byte D5, 4, FS5, 4, A5, 4, FS5, 4
        .byte 0, 0
climb_bass_in:
        gallop D2
        gallop D2
        gallop D2
        gallop D2
        .byte 0, 0
climb_bass:
        gallop D2
        gallop D2
        gallop AS1
        gallop C2
        gallop D2
        gallop F2
        gallop G2
        gallop A1
        .byte 0, 0
soar_on_bass:
        gallop AS1
        gallop C2
        gallop A1
        gallop D2
        gallop AS1
        gallop C2
        gallop D2
        gallop D2
        .byte 0, 0
climb_ripple_in:
        ripple D4, F4, A4, D5
        ripple D4, F4, A4, D5
        ripple D4, F4, A4, D5
        ripple D4, F4, A4, D5
        .byte 0, 0
climb_ripple:
        ripple D4, F4, A4, D5
        ripple D4, F4, A4, D5
        ripple D4, F4, AS4, D5
        ripple E4, G4, C5, E5
        ripple D4, F4, A4, D5
        ripple C4, F4, A4, C5
        ripple D4, G4, AS4, D5
        ripple CS4, E4, A4, CS5
        .byte 0, 0
soar_on_ripple:
        ripple D4, F4, AS4, D5
        ripple E4, G4, C5, E5
        ripple C4, E4, A4, C5
        ripple D4, F4, A4, D5
        ripple D4, F4, AS4, D5
        ripple E4, G4, C5, E5
        ripple D4, FS4, A4, D5
        ripple D4, FS4, A4, D5
        .byte 0, 0
climb_low:
        held A3
        held A3
        held AS3
        held G3
        held A3
        held A3
        held AS3
        held A3
        .byte 0, 0
soar_on_low:
        held AS3
        held G3
        held A3
        held A3
        held AS3
        held G3
        held A3
        held A3
        .byte 0, 0
climb_middle:
        held D4
        held D4
        held D4
        held C4
        held D4
        held C4
        held D4
        held CS4
        .byte 0, 0
soar_on_middle:
        held D4
        held C4
        held C4
        held D4
        held D4
        held C4
        held D4
        held D4
        .byte 0, 0
climb_high:
        held F4
        held F4
        held F4
        held E4
        held F4
        held F4
        held G4
        held E4
        .byte 0, 0
soar_on_high:
        held F4
        held E4
        held E4
        held F4
        held F4
        held E4
        held FS4
        held FS4
        .byte 0, 0

; ---- Before a mission: a clock that ticks

brief_song:
        .word 8, 5
        .long brief_drums, drum_kit
        voice electric_piano, 80, 60, 100, 0, brief_ripple
        voice slap_bass, 96, 96, 20, 0, brief_bass
        voice strings, 60, 36, 90, 0, brief_low
        voice strings, 48, 48, 90, 0, brief_middle
        voice strings, 36, 60, 90, 0, brief_high
brief_drums:  .long brief_beat, 0, brief_drums
brief_ripple: .long brief_strolls, 0, brief_ripple
brief_bass:   .long brief_roots, 0, brief_bass
brief_low:    .long brief_chords_1, 0, brief_low
brief_middle: .long brief_chords_2, 0, brief_middle
brief_high:   .long brief_chords_3, 0, brief_high
brief_beat:   .byte KICK, 4, HAT, 4, HAT, 4, HAT, 2, HAT, 2, 0, 0
brief_strolls:
        stroll D4, F4, A4, D5
        stroll D4, F4, AS4, D5
        stroll D4, G4, AS4, D5
        stroll CS4, E4, A4, CS5
        .byte 0, 0
brief_roots:
        .byte D2, 6, D2, 2, A2, 4, D2, 4
        .byte AS1, 6, AS1, 2, F2, 4, AS1, 4
        .byte G2, 6, G2, 2, D2, 4, G2, 4
        .byte A1, 6, A1, 2, E2, 4, G2, 4, 0, 0
brief_chords_1:
        held A3
        held AS3
        held AS3
        held A3
        .byte 0, 0
brief_chords_2:
        held D4
        held D4
        held D4
        held CS4
        .byte 0, 0
brief_chords_3:
        held F4
        held F4
        held G4
        held E4
        .byte 0, 0
