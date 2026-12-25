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

; ---- A flight through space: Em Em C D Em G Am B, and higher up C D Em Em Am C B B

        ; A bass that pushes, with its octave between the beats.
        .macro push_bass root
        .byte \root, 2, \root, 2, \root + 12, 1, \root, 1, \root, 2
        .byte \root + 7, 2, \root, 2, \root + 12, 2, \root + 10, 2
        .endm

belt_song:
        .word 7, 7
        .long belt_drums, drum_kit
        voice soft_lead, 122, 104, 110, 14, belt_lead
        voice brass_lead, 48, 84, 80, 10, belt_second
        voice slap_bass, 120, 120, 0, 0, belt_bass
        voice chip_pluck, 50, 88, 100, 0, belt_ripple
        voice strings, 72, 42, 90, 0, belt_low
        voice strings, 56, 56, 90, 0, belt_middle
        voice strings, 42, 72, 90, 0, belt_high

belt_drums:
        .long beat_in, beat_in, beat_in, fill
belt_drums_2:
        .long half_crash, half, half, half, half, half, half, fill
        .long beat_crash, beat, beat, beat_open, beat, beat, beat, fill
        .long beat_crash, beat, beat, beat, beat, beat, beat_open, roll
        .long 0, belt_drums_2
belt_lead:     .long bar_rest, bar_rest, bar_rest, bar_rest
belt_lead_2:   .long drift, drift, burn, 0, belt_lead_2
belt_second:   .long bar_rest, bar_rest, bar_rest, bar_rest
belt_second_2: .long ride_rest, drift_second, burn_second, 0, belt_second_2
belt_bass:     .long drift_bass_in
belt_bass_2:   .long drift_bass, drift_bass, burn_bass, 0, belt_bass_2
belt_ripple:   .long drift_ripple_in
belt_ripple_2: .long drift_ripple, drift_ripple, burn_ripple, 0, belt_ripple_2
belt_low:      .long bar_rest, bar_rest, bar_rest, bar_rest
belt_low_2:    .long drift_low, drift_low, burn_low, 0, belt_low_2
belt_middle:   .long bar_rest, bar_rest, bar_rest, bar_rest
belt_middle_2: .long drift_middle, drift_middle, burn_middle, 0, belt_middle_2
belt_high:     .long bar_rest, bar_rest, bar_rest, bar_rest
belt_high_2:   .long drift_high, drift_high, burn_high, 0, belt_high_2

drift:
        .byte E5, 6, G5, 2, B5, 8
        .byte A5, 4, G5, 4, FS5, 4, D5, 4
        .byte E5, 6, G5, 2, C6, 8
        .byte B5, 4, A5, 4, FS5, 4, A5, 4
        .byte G5, 6, FS5, 2, E5, 8
        .byte D5, 4, G5, 4, B5, 8
        .byte C6, 6, B5, 2, A5, 4, E5, 4
        .byte B5, 4, DS5, 4, FS5, 4, B5, 4
        .byte 0, 0
drift_second:
        .byte B4, 6, E5, 2, G5, 8
        .byte FS5, 4, E5, 4, D5, 4, B4, 4
        .byte C5, 6, E5, 2, G5, 8
        .byte FS5, 4, FS5, 4, D5, 4, FS5, 4
        .byte E5, 6, D5, 2, B4, 8
        .byte B4, 4, D5, 4, G5, 8
        .byte E5, 6, E5, 2, C5, 4, C5, 4
        .byte FS5, 4, B4, 4, DS5, 4, FS5, 4
        .byte 0, 0
burn:
        .byte E6, 8, D6, 4, C6, 4
        .byte D6, 8, A5, 8
        .byte B5, 12, G5, 4
        .byte E5, 4, G5, 4, B5, 4, E6, 4
        .byte C6, 8, A5, 4, C6, 4
        .byte G5, 8, E5, 8
        .byte FS5, 16
        .byte FS5, 4, A5, 4, B5, 4, DS6, 4
        .byte 0, 0
burn_second:
        .byte G5, 8, G5, 4, E5, 4
        .byte FS5, 8, FS5, 8
        .byte G5, 12, E5, 4
        .byte B4, 4, E5, 4, G5, 4, G5, 4
        .byte E5, 8, E5, 4, A5, 4
        .byte E5, 8, C5, 8
        .byte DS5, 16
        .byte DS5, 4, FS5, 4, FS5, 4, FS5, 4
        .byte 0, 0
drift_bass_in:
        push_bass E2
        push_bass E2
        push_bass E2
        push_bass E2
        .byte 0, 0
drift_bass:
        push_bass E2
        push_bass E2
        push_bass C2
        push_bass D2
        push_bass E2
        push_bass G2
        push_bass A1
        push_bass B1
        .byte 0, 0
burn_bass:
        push_bass C2
        push_bass D2
        push_bass E2
        push_bass E2
        push_bass A1
        push_bass C2
        push_bass B1
        push_bass B1
        .byte 0, 0
drift_ripple_in:
        ripple E4, G4, B4, E5
        ripple E4, G4, B4, E5
        ripple E4, G4, B4, E5
        ripple E4, G4, B4, E5
        .byte 0, 0
drift_ripple:
        ripple E4, G4, B4, E5
        ripple E4, G4, B4, E5
        ripple E4, G4, C5, E5
        ripple D4, FS4, A4, D5
        ripple E4, G4, B4, E5
        ripple D4, G4, B4, D5
        ripple E4, A4, C5, E5
        ripple DS4, FS4, B4, DS5
        .byte 0, 0
burn_ripple:
        ripple E4, G4, C5, E5
        ripple D4, FS4, A4, D5
        ripple E4, G4, B4, E5
        ripple E4, G4, B4, E5
        ripple E4, A4, C5, E5
        ripple E4, G4, C5, E5
        ripple DS4, FS4, B4, DS5
        ripple DS4, FS4, B4, DS5
        .byte 0, 0
drift_low:
        held B3
        held B3
        held C4
        held A3
        held B3
        held B3
        held C4
        held B3
        .byte 0, 0
burn_low:
        held C4
        held A3
        held B3
        held B3
        held C4
        held C4
        held B3
        held B3
        .byte 0, 0
drift_middle:
        held E4
        held E4
        held E4
        held D4
        held E4
        held D4
        held E4
        held DS4
        .byte 0, 0
burn_middle:
        held E4
        held D4
        held E4
        held E4
        held E4
        held E4
        held DS4
        held DS4
        .byte 0, 0
drift_high:
        held G4
        held G4
        held G4
        held FS4
        held G4
        held G4
        held A4
        held FS4
        .byte 0, 0
burn_high:
        held G4
        held FS4
        held G4
        held G4
        held A4
        held G4
        held FS4
        held FS4
        .byte 0, 0

; ---- Free flight through space: Dm C Bb C Dm C Gm A, and higher up F C Gm Dm Bb F C A

        ; A bass that jumps up and down an octave.
        .macro bounce root
        .byte \root, 2, \root + 12, 2, \root, 2, \root + 12, 2
        .byte \root, 2, \root + 12, 2, \root + 7, 2, \root + 12, 2
        .endm

milk_song:
        .word 7, 7
        .long milk_drums, drum_kit
        voice brass_lead, 122, 92, 110, 14, milk_lead
        voice soft_lead, 48, 84, 80, 10, milk_second
        voice slap_bass, 120, 120, 0, 0, milk_bass
        voice chip_pluck, 50, 84, 100, 0, milk_ripple
        voice strings, 72, 42, 90, 0, milk_low
        voice strings, 56, 56, 90, 0, milk_middle
        voice strings, 42, 72, 90, 0, milk_high

milk_drums:
        .long beat_in, beat_in, beat_in, fill
milk_drums_2:
        .long beat_crash, beat, beat, beat, beat, beat, beat_open, fill
        .long half_crash, half, half, half, half, half, half, fill
        .long beat_crash, beat, beat, beat_open, beat, beat, beat, roll
        .long 0, milk_drums_2
milk_lead:     .long bar_rest, bar_rest, bar_rest, bar_rest
milk_lead_2:   .long convoy, ride_rest, chase, 0, milk_lead_2
milk_second:   .long bar_rest, bar_rest, bar_rest, bar_rest
milk_second_2: .long convoy_second, convoy, chase_second, 0, milk_second_2
milk_bass:     .long convoy_bass_in
milk_bass_2:   .long convoy_bass, convoy_bass, chase_bass, 0, milk_bass_2
milk_ripple:   .long convoy_ripple_in
milk_ripple_2: .long convoy_ripple, convoy_ripple, chase_ripple, 0, milk_ripple_2
milk_low:      .long bar_rest, bar_rest, bar_rest, bar_rest
milk_low_2:    .long convoy_low, convoy_low, chase_low, 0, milk_low_2
milk_middle:   .long bar_rest, bar_rest, bar_rest, bar_rest
milk_middle_2: .long convoy_middle, convoy_middle, chase_middle, 0, milk_middle_2
milk_high:     .long bar_rest, bar_rest, bar_rest, bar_rest
milk_high_2:   .long convoy_high, convoy_high, chase_high, 0, milk_high_2

convoy:
        .byte A4, 4, D5, 4, F5, 6, E5, 2
        .byte E5, 4, C5, 4, G4, 8
        .byte D5, 4, F5, 4, AS5, 6, A5, 2
        .byte G5, 4, E5, 4, C5, 4, E5, 4
        .byte F5, 6, E5, 2, D5, 8
        .byte E5, 4, G5, 4, C6, 8
        .byte AS5, 6, A5, 2, G5, 4, D5, 4
        .byte E5, 4, CS5, 4, E5, 4, A5, 4
        .byte 0, 0
convoy_second:
        .byte F4, 4, A4, 4, D5, 6, C5, 2
        .byte C5, 4, G4, 4, E4, 8
        .byte AS4, 4, D5, 4, F5, 6, F5, 2
        .byte E5, 4, C5, 4, G4, 4, C5, 4
        .byte D5, 6, C5, 2, A4, 8
        .byte C5, 4, E5, 4, G5, 8
        .byte G5, 6, F5, 2, D5, 4, AS4, 4
        .byte CS5, 4, A4, 4, CS5, 4, E5, 4
        .byte 0, 0
chase:
        .byte C6, 8, A5, 4, F5, 4
        .byte G5, 12, E5, 4
        .byte AS5, 8, G5, 4, D5, 4
        .byte F5, 12, A5, 4
        .byte D6, 8, AS5, 4, F5, 4
        .byte C6, 8, A5, 8
        .byte G5, 4, A5, 4, AS5, 4, G5, 4
        .byte A5, 12, CS5, 4
        .byte 0, 0
chase_second:
        .byte A5, 8, F5, 4, C5, 4
        .byte E5, 12, C5, 4
        .byte G5, 8, D5, 4, AS4, 4
        .byte D5, 12, F5, 4
        .byte AS5, 8, F5, 4, D5, 4
        .byte A5, 8, F5, 8
        .byte E5, 4, F5, 4, G5, 4, E5, 4
        .byte E5, 12, A4, 4
        .byte 0, 0
convoy_bass_in:
        bounce D2
        bounce D2
        bounce D2
        bounce D2
        .byte 0, 0
convoy_bass:
        bounce D2
        bounce C2
        bounce AS1
        bounce C2
        bounce D2
        bounce C2
        bounce G1
        bounce A1
        .byte 0, 0
chase_bass:
        bounce F2
        bounce C2
        bounce G1
        bounce D2
        bounce AS1
        bounce F2
        bounce C2
        bounce A1
        .byte 0, 0
convoy_ripple_in:
        ripple D4, F4, A4, D5
        ripple D4, F4, A4, D5
        ripple D4, F4, A4, D5
        ripple D4, F4, A4, D5
        .byte 0, 0
convoy_ripple:
        ripple D4, F4, A4, D5
        ripple E4, G4, C5, E5
        ripple D4, F4, AS4, D5
        ripple E4, G4, C5, E5
        ripple D4, F4, A4, D5
        ripple E4, G4, C5, E5
        ripple D4, G4, AS4, D5
        ripple E4, A4, CS5, E5
        .byte 0, 0
chase_ripple:
        ripple F4, A4, C5, F5
        ripple E4, G4, C5, E5
        ripple D4, G4, AS4, D5
        ripple D4, F4, A4, D5
        ripple D4, F4, AS4, D5
        ripple F4, A4, C5, F5
        ripple E4, G4, C5, E5
        ripple E4, A4, CS5, E5
        .byte 0, 0
convoy_low:
        held A3
        held G3
        held AS3
        held G3
        held A3
        held G3
        held AS3
        held A3
        .byte 0, 0
chase_low:
        held A3
        held G3
        held AS3
        held A3
        held AS3
        held A3
        held G3
        held A3
        .byte 0, 0
convoy_middle:
        held D4
        held C4
        held D4
        held C4
        held D4
        held C4
        held D4
        held CS4
        .byte 0, 0
chase_middle:
        held C4
        held C4
        held D4
        held D4
        held D4
        held C4
        held C4
        held CS4
        .byte 0, 0
convoy_high:
        held F4
        held E4
        held F4
        held E4
        held F4
        held E4
        held G4
        held E4
        .byte 0, 0
chase_high:
        held F4
        held E4
        held G4
        held F4
        held F4
        held F4
        held E4
        held E4
        .byte 0, 0

; ---- The last battle: Em F Em D C D Em B, and higher up C D Em G Am B Em B

cellar_song:
        .word 6, 7
        .long cellar_drums, drum_kit
        voice brass_lead, 122, 92, 110, 14, cellar_lead
        voice soft_lead, 48, 84, 80, 10, cellar_second
        voice slap_bass, 122, 120, 0, 0, cellar_bass
        voice chip_pluck, 46, 88, 100, 0, cellar_ripple
        voice strings, 72, 42, 90, 0, cellar_low
        voice strings, 56, 56, 90, 0, cellar_middle
        voice strings, 42, 72, 90, 0, cellar_high

cellar_drums:
        .long half, half, half, fill
cellar_drums_2:
        .long beat_crash, beat, beat, beat, beat, beat, beat_open, fill
        .long beat_crash, beat, beat, beat_open, beat, beat, beat, fill
        .long beat_crash, beat, beat_crash, beat, beat, beat, beat_open, roll
        .long 0, cellar_drums_2
cellar_lead:     .long bar_rest, bar_rest, bar_rest, bar_rest
cellar_lead_2:   .long siege, siege, surge, 0, cellar_lead_2
cellar_second:   .long bar_rest, bar_rest, bar_rest, bar_rest
cellar_second_2: .long ride_rest, siege_second, surge_second, 0, cellar_second_2
cellar_bass:     .long siege_bass_in
cellar_bass_2:   .long siege_bass, siege_bass, surge_bass, 0, cellar_bass_2
cellar_ripple:   .long siege_ripple_in
cellar_ripple_2: .long siege_ripple, siege_ripple, surge_ripple, 0, cellar_ripple_2
cellar_low:      .long bar_rest, bar_rest, bar_rest, bar_rest
cellar_low_2:    .long siege_low, siege_low, surge_low, 0, cellar_low_2
cellar_middle:   .long bar_rest, bar_rest, bar_rest, bar_rest
cellar_middle_2: .long siege_middle, siege_middle, surge_middle, 0, cellar_middle_2
cellar_high:     .long bar_rest, bar_rest, bar_rest, bar_rest
cellar_high_2:   .long siege_high, siege_high, surge_high, 0, cellar_high_2

siege:
        .byte E5, 4, E5, 2, G5, 2, FS5, 4, E5, 4
        .byte F5, 4, F5, 2, A5, 2, G5, 4, F5, 4
        .byte E5, 4, B5, 4, G5, 8
        .byte A5, 4, FS5, 4, D5, 8
        .byte C5, 4, E5, 4, G5, 6, E5, 2
        .byte D5, 4, FS5, 4, A5, 6, FS5, 2
        .byte B5, 12, G5, 4
        .byte FS5, 8, DS5, 4, B4, 4
        .byte 0, 0
siege_second:
        .byte B4, 4, B4, 2, E5, 2, D5, 4, B4, 4
        .byte C5, 4, C5, 2, F5, 2, E5, 4, C5, 4
        .byte B4, 4, E5, 4, B4, 8
        .byte FS5, 4, D5, 4, A4, 8
        .byte G4, 4, C5, 4, E5, 6, C5, 2
        .byte A4, 4, D5, 4, FS5, 6, D5, 2
        .byte G5, 12, E5, 4
        .byte DS5, 8, B4, 4, FS4, 4
        .byte 0, 0
surge:
        .byte E6, 8, C6, 4, G5, 4
        .byte D6, 8, A5, 4, FS5, 4
        .byte B5, 8, E6, 8
        .byte D6, 12, B5, 4
        .byte C6, 8, B5, 4, A5, 4
        .byte B5, 8, DS6, 8
        .byte E6, 16
        .byte DS6, 4, B5, 4, FS5, 4, DS5, 4
        .byte 0, 0
surge_second:
        .byte G5, 8, G5, 4, E5, 4
        .byte FS5, 8, FS5, 4, D5, 4
        .byte G5, 8, B5, 8
        .byte B5, 12, G5, 4
        .byte E5, 8, E5, 4, E5, 4
        .byte FS5, 8, B5, 8
        .byte B5, 16
        .byte FS5, 4, FS5, 4, DS5, 4, B4, 4
        .byte 0, 0
siege_bass_in:
        gallop E2
        gallop E2
        gallop E2
        gallop E2
        .byte 0, 0
siege_bass:
        gallop E2
        gallop F2
        gallop E2
        gallop D2
        gallop C2
        gallop D2
        gallop E2
        gallop B1
        .byte 0, 0
surge_bass:
        gallop C2
        gallop D2
        gallop E2
        gallop G2
        gallop A1
        gallop B1
        gallop E2
        gallop B1
        .byte 0, 0
siege_ripple_in:
        ripple E4, G4, B4, E5
        ripple E4, G4, B4, E5
        ripple E4, G4, B4, E5
        ripple E4, G4, B4, E5
        .byte 0, 0
siege_ripple:
        ripple E4, G4, B4, E5
        ripple F4, A4, C5, F5
        ripple E4, G4, B4, E5
        ripple D4, FS4, A4, D5
        ripple E4, G4, C5, E5
        ripple D4, FS4, A4, D5
        ripple E4, G4, B4, E5
        ripple DS4, FS4, B4, DS5
        .byte 0, 0
surge_ripple:
        ripple E4, G4, C5, E5
        ripple D4, FS4, A4, D5
        ripple E4, G4, B4, E5
        ripple D4, G4, B4, D5
        ripple E4, A4, C5, E5
        ripple DS4, FS4, B4, DS5
        ripple E4, G4, B4, E5
        ripple DS4, FS4, B4, DS5
        .byte 0, 0
siege_low:
        held B3
        held A3
        held B3
        held A3
        held C4
        held A3
        held B3
        held B3
        .byte 0, 0
surge_low:
        held C4
        held A3
        held B3
        held B3
        held C4
        held B3
        held B3
        held B3
        .byte 0, 0
siege_middle:
        held E4
        held C4
        held E4
        held D4
        held E4
        held D4
        held E4
        held DS4
        .byte 0, 0
surge_middle:
        held E4
        held D4
        held E4
        held D4
        held E4
        held DS4
        held E4
        held DS4
        .byte 0, 0
siege_high:
        held G4
        held F4
        held G4
        held FS4
        held G4
        held FS4
        held G4
        held FS4
        .byte 0, 0
surge_high:
        held G4
        held FS4
        held G4
        held G4
        held A4
        held FS4
        held G4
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
