; The music. shared/music.asm explains how songs are written. A bar has 16 steps.

KICK      = 1
SNARE     = 2
HAT       = 4
OPEN      = 8
CRASH     = 16
TOM       = 32
HIGH_TOM  = 64

        .asset kick_sound, pcm, file="../shared/sounds/kick.wav"
        .asset snare_sound, pcm, file="../shared/sounds/snare.wav"
        .asset hat_sound, pcm, file="../shared/sounds/hat.wav"
        .asset open_hat_sound, pcm, file="../shared/sounds/open_hat.wav"
        .asset crash_sound, pcm, file="../shared/sounds/crash.wav"
        .asset tom_sound, pcm, file="../shared/sounds/tom.wav"
        .asset high_tom_sound, pcm, file="../shared/sounds/high_tom.wav"

drum_kit:
        drum kick_sound, 0, 150, 150, 0
        drum snare_sound, 1, 104, 116, 40
        drum hat_sound, 2, 42, 58, 0
        drum open_hat_sound, 2, 40, 56, 20
        drum crash_sound, 3, 70, 70, 30
        drum tom_sound, 3, 90, 130, 40
        drum high_tom_sound, 3, 130, 90, 40

; ---- Bars that differ only in their notes

        ; A bass that drives on in eighths.
        .macro drive root
        .byte \root, 2, \root, 2, \root + 12, 2, \root, 2
        .byte \root, 2, \root + 12, 2, \root, 2, \root + 7, 2
        .endm
        ; Four notes of a chord, one for each step.
        .macro ripple a, b, c, d
        .byte \a, 1, \b, 1, \c, 1, \d, 1, \b, 1, \c, 1, \d, 1, \c, 1
        .byte \a, 1, \b, 1, \c, 1, \d, 1, \b, 1, \c, 1, \d, 1, \c, 1
        .endm
        ; The same in eighths, for slow songs.
        .macro stroll a, b, c, d
        .byte \a, 2, \b, 2, \c, 2, \d, 2, \c, 2, \b, 2, \c, 2, \b, 2
        .endm
        ; A long note with a breath before the next.
        .macro held note
        .byte \note, 15, REST, 1
        .endm
        .macro stab note
        .byte \note, 2, REST, 4, \note, 2, REST, 8
        .endm

; ---- By day and by night: F G Em Am, and higher up F G Am C

stage_song:
        .word 6, 7
        .long stage_drums, drum_kit
        voice brass_lead, 125, 109, 90, 14, stage_lead
        voice soft_lead, 54, 97, 70, 10, stage_second
        voice slap_bass, 104, 104, 0, 0, stage_bass
        voice chip_pluck, 84, 46, 60, 0, stage_ripple
        voice strings, 70, 42, 60, 0, stage_low
        voice strings, 54, 54, 60, 0, stage_middle
        voice strings, 42, 70, 60, 0, stage_high

stage_drums:  .long beat_in, beat_in, beat_in, fill
stage_drums_2:
              .long beat_crash, beat, beat, beat, beat, beat, beat, fill
              .long beat_crash, beat, beat, beat, beat, beat, beat, fill
              .long beat_crash, beat, beat, beat_open, beat, beat, beat, fill
              .long half_crash, half, half, half, half, half, half, roll
              .long beat_crash, beat, beat, beat_open, beat, beat, beat, fill
              .long 0, stage_drums_2
stage_lead:   .long bar_rest, bar_rest, bar_rest, bar_rest
stage_lead_2: .long ride, ride, soar, ride_rest, soar, 0, stage_lead_2
stage_second: .long bar_rest, bar_rest, bar_rest, bar_rest
stage_second_2:
              .long ride_rest, ride_second, soar_second, night_bells, soar_second, 0, stage_second_2
stage_bass:   .long bass_in
stage_bass_2: .long ride_bass, ride_bass, soar_bass, night_bass, soar_bass, 0, stage_bass_2
stage_ripple: .long ripple_in
stage_ripple_2:
              .long ride_ripple, ride_ripple, soar_ripple, night_ripple, soar_ripple, 0, stage_ripple_2
stage_low:    .long low_in
stage_low_2:  .long ride_low, ride_low, soar_low, night_low, soar_low, 0, stage_low_2
stage_middle: .long middle_in
stage_middle_2:
              .long ride_middle, ride_middle, soar_middle, night_middle, soar_middle, 0, stage_middle_2
stage_high:   .long high_in
stage_high_2: .long ride_high, ride_high, soar_high, night_high, soar_high, 0, stage_high_2

bar_rest:  .byte REST, 16, 0, 0
ride_rest: .byte REST, 128, 0, 0

; F G Em Am F G C E
ride:   .byte A4, 3, C5, 3, E5, 6, D5, 2, C5, 2
        .byte D5, 6, B4, 2, G4, 4, B4, 2, D5, 2
        .byte E5, 3, D5, 3, B4, 6, G4, 4
        .byte A4, 8, E4, 2, A4, 2, B4, 2, C5, 2
        .byte A4, 3, C5, 3, F5, 6, E5, 2, D5, 2
        .byte D5, 3, E5, 3, G5, 6, F5, 2, E5, 2
        .byte E5, 6, C5, 2, G4, 4, C5, 2, D5, 2
        .byte B4, 4, D5, 4, E5, 4, GS5, 4, 0, 0
ride_second:
        .byte F4, 3, A4, 3, C5, 6, B4, 2, A4, 2
        .byte B4, 6, G4, 2, D4, 4, G4, 2, B4, 2
        .byte B4, 3, B4, 3, G4, 6, E4, 4
        .byte E4, 8, C4, 2, E4, 2, G4, 2, A4, 2
        .byte F4, 3, A4, 3, C5, 6, C5, 2, A4, 2
        .byte B4, 3, B4, 3, D5, 6, D5, 2, B4, 2
        .byte C5, 6, G4, 2, E4, 4, G4, 2, B4, 2
        .byte GS4, 4, B4, 4, B4, 4, D5, 4, 0, 0
ride_bass:
        drive F2
        drive G2
        drive E2
        drive A2
        drive F2
        drive G2
        drive C2
        drive E2
        .byte 0, 0
ride_ripple:
        ripple F4, A4, C5, E5
        ripple G4, B4, D5, G5
        ripple E4, G4, B4, E5
        ripple A4, C5, E5, A5
        ripple F4, A4, C5, F5
        ripple G4, B4, D5, G5
        ripple G4, C5, E5, G5
        ripple E4, GS4, B4, E5
        .byte 0, 0
ride_low:
        held A3
        held B3
        held B3
        held A3
        held A3
        held B3
        held G3
        held GS3
        .byte 0, 0
ride_middle:
        held C4
        held D4
        held E4
        held C4
        held C4
        held D4
        held C4
        held B3
        .byte 0, 0
ride_high:
        held F4
        held G4
        held G4
        held E4
        held F4
        held G4
        held E4
        held E4
        .byte 0, 0

; F G Am C F G Am Am
soar:   .byte A5, 6, G5, 2, F5, 3, G5, 3, A5, 2
        .byte B5, 6, A5, 2, G5, 4, D5, 4
        .byte C6, 6, B5, 2, A5, 4, E5, 4
        .byte G5, 6, E5, 2, C5, 4, D5, 2, E5, 2
        .byte F5, 3, E5, 3, F5, 3, G5, 3, A5, 4
        .byte G5, 3, F5, 3, G5, 3, A5, 3, B5, 4
        .byte C6, 4, B5, 2, A5, 6, E5, 4
        .byte A5, 12, REST, 4, 0, 0
soar_second:
        .byte F5, 6, E5, 2, C5, 3, E5, 3, F5, 2
        .byte G5, 6, F5, 2, D5, 4, B4, 4
        .byte A5, 6, G5, 2, E5, 4, C5, 4
        .byte E5, 6, C5, 2, G4, 4, B4, 2, C5, 2
        .byte C5, 3, C5, 3, C5, 3, E5, 3, F5, 4
        .byte D5, 3, D5, 3, D5, 3, F5, 3, G5, 4
        .byte A5, 4, G5, 2, E5, 6, C5, 4
        .byte E5, 12, REST, 4, 0, 0
soar_bass:
        drive F2
        drive G2
        drive A2
        drive C2
        drive F2
        drive G2
        drive A2
        drive A2
        .byte 0, 0
soar_ripple:
        ripple F4, A4, C5, F5
        ripple G4, B4, D5, G5
        ripple A4, C5, E5, A5
        ripple G4, C5, E5, G5
        ripple F4, A4, C5, F5
        ripple G4, B4, D5, G5
        ripple A4, C5, E5, A5
        ripple A4, C5, E5, G5
        .byte 0, 0
soar_low:
        held A3
        held B3
        held C4
        held C4
        held C4
        held D4
        held C4
        held C4
        .byte 0, 0
soar_middle:
        held C4
        held D4
        held E4
        held E4
        held F4
        held G4
        held E4
        held E4
        .byte 0, 0
soar_high:
        held F4
        held G4
        held A4
        held G4
        held A4
        held B4
        held A4
        held A4
        .byte 0, 0

; Dm Am Bb F Dm Am E E, with half the beat.
night_bells:
        .byte D5, 6, F5, 2, A5, 8
        .byte E5, 6, C5, 2, E5, 8
        .byte D5, 6, F5, 2, AS5, 8
        .byte A5, 6, G5, 2, F5, 8
        .byte F5, 4, E5, 4, D5, 4, F5, 4
        .byte E5, 4, D5, 4, C5, 4, E5, 4
        .byte GS4, 4, B4, 4, D5, 4, E5, 4
        .byte E5, 3, GS5, 3, B5, 10, 0, 0
night_bass:
        .byte D2, 6, D2, 2, A2, 4, D3, 4
        .byte A2, 6, A2, 2, E2, 4, A2, 4
        .byte AS2, 6, AS2, 2, F2, 4, AS2, 4
        .byte F2, 6, F2, 2, C3, 4, F2, 4
        .byte D2, 6, D2, 2, A2, 4, D3, 4
        .byte A2, 6, A2, 2, E2, 4, A2, 4
        .byte E2, 6, E2, 2, B2, 4, E3, 4
        drive E2
        .byte 0, 0
night_ripple:
        stroll D4, F4, A4, D5
        stroll C4, E4, A4, C5
        stroll D4, F4, AS4, D5
        stroll C4, F4, A4, C5
        stroll D4, F4, A4, D5
        stroll C4, E4, A4, C5
        stroll B3, E4, GS4, B4
        ripple E4, GS4, B4, D5
        .byte 0, 0
night_low:
        held A3
        held A3
        held AS3
        held A3
        held A3
        held A3
        held GS3
        held GS3
        .byte 0, 0
night_middle:
        held D4
        held C4
        held D4
        held C4
        held D4
        held C4
        held B3
        held D4
        .byte 0, 0
night_high:
        held F4
        held E4
        held F4
        held F4
        held F4
        held E4
        held E4
        held E4
        .byte 0, 0

; Four bars before the first melody.
bass_in:
        drive F2
        drive G2
        drive A2
        drive A2
        .byte 0, 0
ripple_in:
        ripple F4, A4, C5, F5
        ripple G4, B4, D5, G5
        ripple A4, C5, E5, A5
        ripple E4, A4, C5, E5
        .byte 0, 0
low_in: held A3
        held B3
        held C4
        held C4
        .byte 0, 0
middle_in:
        held C4
        held D4
        held E4
        held E4
        .byte 0, 0
high_in:
        held F4
        held G4
        held A4
        held A4
        .byte 0, 0

beat_in:
        .byte KICK, 4, KICK | HAT, 4, KICK, 4, KICK | HAT, 4, 0, 0
beat:   .byte KICK | HAT, 2, HAT, 2, SNARE | HAT, 2, HAT, 1, KICK, 1
        .byte HAT, 2, KICK | HAT, 2, SNARE | HAT, 2, HAT, 2, 0, 0
beat_open:
        .byte KICK | HAT, 2, HAT, 2, SNARE | HAT, 2, HAT, 1, KICK, 1
        .byte HAT, 2, KICK | HAT, 2, SNARE | HAT, 2, OPEN, 2, 0, 0
beat_crash:
        .byte KICK | CRASH, 2, HAT, 2, SNARE | HAT, 2, HAT, 1, KICK, 1
        .byte HAT, 2, KICK | HAT, 2, SNARE | HAT, 2, HAT, 2, 0, 0
fill:   .byte KICK | HAT, 2, HAT, 2, SNARE | HAT, 2, KICK | HAT, 2, SNARE, 1, SNARE, 1
        .byte HIGH_TOM, 1, HIGH_TOM, 1, TOM, 1, TOM, 1, KICK | SNARE, 1, SNARE, 1, 0, 0
half:   .byte KICK | HAT, 2, HAT, 2, HAT, 2, HAT, 2, SNARE | HAT, 2, HAT, 2, HAT, 2, KICK | HAT, 2, 0, 0
half_crash:
        .byte KICK | CRASH, 2, HAT, 2, HAT, 2, HAT, 2, SNARE | HAT, 2, HAT, 2, HAT, 2, KICK | HAT, 2, 0, 0
roll:   .byte KICK | SNARE, 2, SNARE, 2, SNARE, 2, SNARE, 2, SNARE, 1, SNARE, 1, SNARE, 1, SNARE, 1
        .byte KICK | SNARE, 1, SNARE, 1, KICK | SNARE, 1, SNARE | OPEN, 1, 0, 0

; ---- The salt mill: D minor, and faster

mill_song:
        .word 5, 7
        .long mill_drums, drum_kit
        voice brass_lead, 120, 120, 80, 18, mill_lead
        voice chip_pluck, 40, 89, 70, 0, mill_ripple
        voice slap_bass, 111, 111, 0, 0, mill_bass
        voice soft_lead, 89, 46, 80, 10, mill_second
        voice strings, 80, 48, 40, 0, mill_low
        voice strings, 64, 64, 40, 0, mill_middle
        voice strings, 48, 80, 40, 0, mill_high

mill_drums:   .long rush_crash, rush, rush, fill, 0, mill_drums
mill_lead:    .long ride_rest, storm, storm_2, 0, mill_lead
mill_second:  .long ride_rest, ride_rest, storm_second, 0, mill_second
mill_bass:    .long grind, grind, storm_bass, storm_bass, 0, mill_bass
mill_ripple:  .long bar_rest, bar_rest, bar_rest, bar_rest, spin, storm_ripple, storm_ripple, 0, mill_ripple
mill_low:     .long stab_low, stab_low, storm_low, storm_low, 0, mill_low
mill_middle:  .long stab_middle, stab_middle, storm_middle, storm_middle, 0, mill_middle
mill_high:    .long stab_high, stab_high, storm_high, storm_high, 0, mill_high

rush:   .byte KICK | HAT, 2, KICK | HAT, 2, SNARE | HAT, 2, KICK | HAT, 1, KICK, 1
        .byte KICK | HAT, 2, KICK | HAT, 2, SNARE | HAT, 2, KICK | OPEN, 2, 0, 0
rush_crash:
        .byte KICK | CRASH, 2, KICK | HAT, 2, SNARE | HAT, 2, KICK | HAT, 1, KICK, 1
        .byte KICK | HAT, 2, KICK | HAT, 2, SNARE | HAT, 2, KICK | OPEN, 2, 0, 0
grind:  .byte D2, 2, D2, 2, D3, 2, D2, 2, DS2, 2, D2, 2, F2, 2, DS2, 2
        .byte D2, 2, D2, 2, D3, 2, D2, 2, GS2, 2, G2, 2, F2, 2, DS2, 2
        .byte D2, 2, D2, 2, D3, 2, D2, 2, DS2, 2, D2, 2, F2, 2, DS2, 2
        .byte DS2, 2, DS2, 2, DS3, 2, DS2, 2, DS2, 2, F2, 2, DS2, 2, CS2, 2, 0, 0
spin:   ripple D4, F4, GS4, D5
        ripple D4, F4, A4, D5
        ripple D4, F4, GS4, D5
        ripple DS4, G4, AS4, DS5
        .byte 0, 0
stab_low:
        stab A3
        stab A3
        stab A3
        stab AS3
        .byte 0, 0
stab_middle:
        stab D4
        stab D4
        stab D4
        stab DS4
        .byte 0, 0
stab_high:
        stab F4
        stab F4
        stab F4
        stab G4
        .byte 0, 0

; Dm Dm Bb C Dm Dm Eb A
storm:  .byte D5, 3, F5, 3, A5, 4, G5, 2, F5, 2, E5, 2
        .byte D5, 6, CS5, 2, D5, 4, F5, 4
        .byte AS5, 6, A5, 2, G5, 4, F5, 4
        .byte G5, 6, E5, 2, C5, 4, E5, 4
        .byte F5, 3, E5, 3, F5, 3, G5, 3, A5, 4
        .byte D6, 8, C6, 4, A5, 4
        .byte AS5, 6, G5, 2, DS5, 4, G5, 4
        .byte A5, 4, G5, 4, E5, 4, CS5, 4, 0, 0
storm_2:
        .byte A5, 3, D5, 3, A5, 4, G5, 2, F5, 2, E5, 2
        .byte F5, 6, E5, 2, D5, 4, A4, 4
        .byte D6, 6, AS5, 2, F5, 4, AS5, 4
        .byte E6, 6, C6, 2, G5, 4, C6, 4
        .byte D6, 3, C6, 3, AS5, 3, A5, 3, G5, 4
        .byte F5, 8, E5, 4, D5, 4
        .byte DS5, 6, F5, 2, G5, 4, AS5, 4
        .byte A5, 12, CS5, 4, 0, 0
storm_second:
        .byte F5, 3, A4, 3, F5, 4, E5, 2, D5, 2, C5, 2
        .byte D5, 6, C5, 2, A4, 4, F4, 4
        .byte AS5, 6, F5, 2, D5, 4, F5, 4
        .byte C6, 6, G5, 2, E5, 4, G5, 4
        .byte A5, 3, A5, 3, F5, 3, F5, 3, D5, 4
        .byte D5, 8, C5, 4, A4, 4
        .byte AS4, 6, D5, 2, DS5, 4, G5, 4
        .byte E5, 12, G4, 4, 0, 0
storm_bass:
        drive D2
        drive D2
        drive AS1
        drive C2
        drive D2
        drive D2
        drive DS2
        drive A1
        .byte 0, 0
storm_ripple:
        ripple D4, F4, A4, D5
        ripple D4, F4, A4, D5
        ripple D4, F4, AS4, D5
        ripple E4, G4, C5, E5
        ripple D4, F4, A4, D5
        ripple D4, F4, A4, D5
        ripple DS4, G4, AS4, DS5
        ripple CS4, E4, G4, A4
        .byte 0, 0
storm_low:
        held A3
        held A3
        held AS3
        held G3
        held A3
        held A3
        held AS3
        held A3
        .byte 0, 0
storm_middle:
        held D4
        held D4
        held D4
        held C4
        held D4
        held D4
        held DS4
        held CS4
        .byte 0, 0
storm_high:
        held F4
        held F4
        held F4
        held E4
        held F4
        held F4
        held G4
        held G4
        .byte 0, 0

; ---- The title: the stage's melody, slowly

title_song:
        .word 7, 7
        .long 0, 0
        voice bell, 96, 115, 120, 0, title_lead
        voice electric_piano, 88, 59, 90, 0, title_ripple
        voice slap_bass, 69, 69, 20, 0, title_bass
        voice soft_lead, 40, 54, 120, 12, title_second
        voice strings, 70, 38, 90, 0, title_low
        voice strings, 54, 54, 90, 0, title_middle
        voice strings, 38, 70, 90, 0, title_high

title_lead:   .long ride, night_bells, 0, title_lead
title_second: .long ride_rest, ride_rest, ride_second, ride_rest, 0, title_second
title_ripple: .long ride_stroll, night_ripple, 0, title_ripple
title_bass:   .long ride_roots, night_bass, 0, title_bass
title_low:    .long ride_low, night_low, 0, title_low
title_middle: .long ride_middle, night_middle, 0, title_middle
title_high:   .long ride_high, night_high, 0, title_high

ride_stroll:
        stroll F4, A4, C5, E5
        stroll G4, B4, D5, G5
        stroll E4, G4, B4, E5
        stroll E4, A4, C5, E5
        stroll F4, A4, C5, F5
        stroll G4, B4, D5, G5
        stroll G4, C5, E5, G5
        stroll E4, GS4, B4, E5
        .byte 0, 0
ride_roots:
        .byte F2, 12, C3, 4
        .byte G2, 12, D3, 4
        .byte E2, 12, B2, 4
        .byte A2, 12, E2, 4
        .byte F2, 12, C3, 4
        .byte G2, 12, D3, 4
        .byte C2, 12, G2, 4
        .byte E2, 12, B2, 4, 0, 0

; ---- The mill is gone, and the end of a game. Neither repeats.

won_song:
        .word 4, 6
        .long won_drums, drum_kit
        voice brass_lead, 130, 130, 100, 14, won_lead
        voice soft_lead, 81, 94, 90, 10, won_second
        voice slap_bass, 104, 104, 0, 0, won_bass
        voice strings, 80, 48, 80, 0, won_low
        voice strings, 64, 64, 80, 0, won_middle
        voice strings, 48, 80, 80, 0, won_high

won_drums:  .long won_beat, 0, silence
won_lead:   .long won_melody, 0, silence
won_second: .long won_below, 0, silence
won_bass:   .long won_roots, 0, silence
won_low:    .long won_chords_1, 0, silence
won_middle: .long won_chords_2, 0, silence
won_high:   .long won_chords_3, 0, silence

won_beat:   .byte KICK | CRASH, 4, SNARE, 4, KICK, 4, SNARE, 4, KICK, 4, SNARE, 4, KICK, 4, SNARE, 4
            .byte KICK, 4, SNARE, 4, KICK, 2, SNARE, 2, SNARE, 1, SNARE, 1, HIGH_TOM, 1, TOM, 1
            .byte KICK | CRASH, 16, 0, 0
won_melody: .byte G4, 2, C5, 2, E5, 2, G5, 6, E5, 2, G5, 2
            .byte A5, 6, F5, 2, A5, 4, C6, 4
            .byte B5, 4, G5, 4, B5, 4, D6, 4
            .byte C6, 30, REST, 2, 0, 0
won_below:  .byte E4, 2, G4, 2, C5, 2, E5, 6, C5, 2, E5, 2
            .byte F5, 6, C5, 2, F5, 4, A5, 4
            .byte G5, 4, D5, 4, G5, 4, B5, 4
            .byte E5, 30, REST, 2, 0, 0
won_roots:  drive C2
            drive F2
            drive G2
            .byte C3, 2, C2, 28, REST, 2, 0, 0
won_chords_1:
            held G3
            held A3
            held B3
            .byte G3, 28, REST, 4, 0, 0
won_chords_2:
            held C4
            held C4
            held D4
            .byte C4, 28, REST, 4, 0, 0
won_chords_3:
            held E4
            held F4
            held G4
            .byte E4, 28, REST, 4, 0, 0

lost_song:
        .word 8, 6
        .long 0, 0
        voice electric_piano, 94, 94, 120, 0, lost_lead
        voice bell, 72, 96, 120, 0, lost_bell
        voice slap_bass, 80, 80, 30, 0, lost_bass
        voice strings, 80, 48, 90, 0, lost_low
        voice strings, 64, 64, 90, 0, lost_middle
        voice strings, 48, 80, 90, 0, lost_high

lost_lead:   .long lost_melody, 0, silence
lost_bell:   .long bar_rest, bar_rest, lost_ring, 0, silence
lost_bass:   .long lost_roots, 0, silence
lost_low:    .long lost_chords_1, 0, silence
lost_middle: .long lost_chords_2, 0, silence
lost_high:   .long lost_chords_3, 0, silence

lost_melody: .byte E5, 4, C5, 4, D5, 4, B4, 4, C5, 4, A4, 4, B4, 4, GS4, 4, A4, 16, 0, 0
lost_ring:   .byte REST, 4, E5, 4, A5, 8, 0, 0
lost_roots:  .byte A2, 8, G2, 8, F2, 8, E2, 8, A1, 16, 0, 0
lost_chords_1:
             .byte A3, 7, REST, 1, B3, 7, REST, 1, A3, 7, REST, 1, GS3, 7, REST, 1, A3, 15, REST, 1, 0, 0
lost_chords_2:
             .byte C4, 7, REST, 1, D4, 7, REST, 1, C4, 7, REST, 1, B3, 7, REST, 1, C4, 15, REST, 1, 0, 0
lost_chords_3:
             .byte E4, 7, REST, 1, G4, 7, REST, 1, F4, 7, REST, 1, E4, 7, REST, 1, E4, 15, REST, 1, 0, 0
