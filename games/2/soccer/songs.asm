; The music of the menus. shared/music.asm explains how songs are written. A bar has 16 steps.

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

        ; A bass that jumps an octave and walks back down. `seventh` is 10 over a minor chord and 9 over a
        ; major one.
        .macro funk root, seventh
        .byte \root, 3, \root, 1, REST, 2, \root + 12, 1, REST, 1
        .byte \root, 2, \root + 7, 1, \root + \seventh, 1, \root + 12, 2, \root + \seventh, 1, \root + 7, 1
        .endm
        ; One that pushes, for the second part.
        .macro push_on root
        .byte \root, 2, \root, 1, \root + 12, 1, \root, 2, \root + 12, 2
        .byte \root, 2, \root, 1, \root + 12, 1, \root + 7, 2, \root + 12, 2
        .endm
        ; Chords between the beats.
        .macro chop note
        .byte REST, 2, \note, 1, REST, 3, \note, 2, REST, 4, \note, 2, REST, 2
        .endm
        .macro held note
        .byte \note, 15, REST, 1
        .endm
        .macro ripple a, b, c, d
        .byte \a, 1, \b, 1, \c, 1, \d, 1, \b, 1, \c, 1, \d, 1, \c, 1
        .byte \a, 1, \b, 1, \c, 1, \d, 1, \b, 1, \c, 1, \d, 1, \c, 1
        .endm

; First Em G Am C, Em G Am D, twice, and then C D Em Em, C D Bm D
title_song:
        .word 8, 8
        .long title_drums, drum_kit
        voice brass_lead, 126, 112, 90, 14, title_lead
        voice slap_bass, 128, 128, 0, 0, title_bass
        voice electric_piano, 92, 56, 70, 0, title_low
        voice electric_piano, 74, 74, 70, 0, title_middle
        voice electric_piano, 56, 92, 70, 0, title_high
        voice soft_lead, 50, 88, 90, 10, title_second
        voice chip_pluck, 70, 40, 90, 0, title_ripple
        voice strings, 52, 52, 80, 0, title_strings

title_drums:  .long crash_bar, groove, groove, groove_fill
title_drums_2:
        .long crash_bar, groove, groove, groove_open, groove, groove, groove, groove_fill
        .long crash_bar, groove, groove, groove_open, groove, groove, groove, groove_fill
        .long crash_bar, groove, groove, groove_open, groove, groove, groove, groove_roll
        .long 0, title_drums_2
title_lead:   .long bar_rest, bar_rest, bar_rest, bar_rest
title_lead_2: .long hook, hook, rise, 0, title_lead_2
title_second: .long bar_rest, bar_rest, bar_rest, bar_rest
title_second_2:
        .long eight_rest, answer, below, 0, title_second_2
title_bass:   .long bass_e, bass_e, bass_e, bass_e
title_bass_2: .long bass_first, bass_first, bass_second, 0, title_bass_2
title_low:    .long chop_e, chop_e, chop_e, chop_e
title_low_2:  .long low_first, low_first, low_second, 0, title_low_2
title_middle: .long chop_g, chop_g, chop_g, chop_g
title_middle_2:
        .long middle_first, middle_first, middle_second, 0, title_middle_2
title_high:   .long chop_b, chop_b, chop_b, chop_b
title_high_2: .long high_first, high_first, high_second, 0, title_high_2
title_ripple: .long bar_rest, bar_rest, bar_rest, bar_rest
title_ripple_2:
        .long eight_rest, eight_rest, ripple_second, 0, title_ripple_2
title_strings:
        .long bar_rest, bar_rest, bar_rest, bar_rest
title_strings_2:
        .long eight_rest, strings_first, strings_second, 0, title_strings_2

groove: .byte KICK + HAT, 2, HAT, 1, KICK, 1, SNARE + HAT, 2, HAT, 1, SNARE, 1
        .byte HAT, 1, KICK, 1, KICK + HAT, 2, SNARE + HAT, 2, HAT, 2, 0, 0
crash_bar:
        .byte KICK + CRASH, 2, HAT, 1, KICK, 1, SNARE + HAT, 2, HAT, 1, SNARE, 1
        .byte HAT, 1, KICK, 1, KICK + HAT, 2, SNARE + HAT, 2, HAT, 2, 0, 0
groove_open:
        .byte KICK + HAT, 2, HAT, 1, KICK, 1, SNARE + HAT, 2, HAT, 1, SNARE, 1
        .byte HAT, 1, KICK, 1, KICK + HAT, 2, SNARE + HAT, 2, OPEN, 2, 0, 0
groove_fill:
        .byte KICK + HAT, 2, HAT, 1, KICK, 1, SNARE + HAT, 2, HAT, 1, SNARE, 1
        .byte KICK, 1, SNARE, 1, HIGH_TOM, 1, HIGH_TOM, 1, SNARE + TOM, 1, TOM, 1, SNARE, 2, 0, 0
groove_roll:
        .byte KICK + SNARE, 1, SNARE, 1, HIGH_TOM, 1, SNARE, 1, KICK + SNARE, 1, SNARE, 1, HIGH_TOM, 1, SNARE, 1
        .byte KICK + TOM, 1, SNARE, 1, TOM, 1, SNARE, 1, KICK + SNARE, 2, SNARE + OPEN, 2, 0, 0

bar_rest:   .byte REST, 16, 0, 0
eight_rest: .byte REST, 128, 0, 0

hook:   .byte E5, 3, G5, 3, A5, 2, B5, 4, A5, 2, G5, 2
        .byte D6, 3, B5, 3, A5, 2, G5, 6, REST, 2
        .byte A5, 3, B5, 3, C6, 2, E6, 4, D6, 2, C6, 2
        .byte B5, 3, A5, 3, B5, 2, G5, 6, REST, 2
        .byte E5, 3, G5, 3, A5, 2, B5, 4, A5, 2, G5, 2
        .byte D6, 3, E6, 3, D6, 2, B5, 6, REST, 2
        .byte C6, 3, B5, 3, A5, 2, C6, 4, B5, 2, A5, 2
        .byte A5, 3, FS5, 3, G5, 2, A5, 7, REST, 1, 0, 0
rise:   .byte E6, 6, D6, 2, C6, 7, REST, 1
        .byte D6, 6, C6, 2, A5, 7, REST, 1
        .byte B5, 4, G5, 4, B5, 4, E6, 4
        .byte D6, 3, B5, 3, G5, 2, B5, 7, REST, 1
        .byte E6, 6, D6, 2, C6, 4, E6, 4
        .byte FS6, 6, E6, 2, D6, 7, REST, 1
        .byte D6, 4, B5, 4, FS5, 4, B5, 4
        .byte A5, 4, D6, 4, FS6, 7, REST, 1, 0, 0
answer: .byte REST, 10, E5, 2, G5, 2, E5, 2
        .byte REST, 10, B4, 2, D5, 2, G5, 2
        .byte REST, 10, A4, 2, C5, 2, E5, 2
        .byte REST, 10, G4, 2, C5, 2, E5, 2
        .byte REST, 10, E5, 2, G5, 2, E5, 2
        .byte REST, 10, B4, 2, D5, 2, G5, 2
        .byte REST, 10, A4, 2, C5, 2, E5, 2
        .byte REST, 8, A4, 2, D5, 2, FS5, 2, A5, 2, 0, 0
below:  .byte G5, 6, G5, 2, E5, 7, REST, 1
        .byte FS5, 6, FS5, 2, D5, 7, REST, 1
        .byte G5, 4, E5, 4, G5, 4, B5, 4
        .byte B5, 3, G5, 3, E5, 2, G5, 7, REST, 1
        .byte G5, 6, G5, 2, E5, 4, G5, 4
        .byte A5, 6, G5, 2, FS5, 7, REST, 1
        .byte FS5, 4, FS5, 4, D5, 4, FS5, 4
        .byte FS5, 4, A5, 4, A5, 7, REST, 1, 0, 0

bass_e: funk E2, 10
        .byte 0, 0
bass_first:
        funk E2, 10
        funk G2, 9
        funk A2, 10
        funk C2, 9
        funk E2, 10
        funk G2, 9
        funk A2, 10
        funk D2, 10
        .byte 0, 0
bass_second:
        push_on C2
        push_on D2
        push_on E2
        push_on E2
        push_on C2
        push_on D2
        push_on B1
        push_on D2
        .byte 0, 0

chop_e: chop E4
        .byte 0, 0
chop_g: chop G4
        .byte 0, 0
chop_b: chop D5
        .byte 0, 0
low_first:
        chop E4
        chop D4
        chop E4
        chop E4
        chop E4
        chop D4
        chop E4
        chop D4
        .byte 0, 0
middle_first:
        chop G4
        chop G4
        chop G4
        chop G4
        chop G4
        chop G4
        chop G4
        chop FS4
        .byte 0, 0
high_first:
        chop D5
        chop B4
        chop C5
        chop C5
        chop D5
        chop B4
        chop C5
        chop A4
        .byte 0, 0
low_second:
        held E4
        held D4
        held E4
        held E4
        held E4
        held D4
        held D4
        held D4
        .byte 0, 0
middle_second:
        held G4
        held FS4
        held G4
        held G4
        held G4
        held FS4
        held FS4
        held FS4
        .byte 0, 0
high_second:
        held C5
        held A4
        held B4
        held B4
        held C5
        held A4
        held B4
        held A4
        .byte 0, 0
ripple_second:
        ripple C5, E5, G5, C6
        ripple D5, FS5, A5, D6
        ripple E5, G5, B5, E6
        ripple E5, G5, B5, E6
        ripple C5, E5, G5, C6
        ripple D5, FS5, A5, D6
        ripple B4, D5, FS5, B5
        ripple D5, FS5, A5, D6
        .byte 0, 0
strings_first:
        held B4
        held B4
        held C5
        held C5
        held B4
        held B4
        held C5
        held A4
        .byte 0, 0
strings_second:
        held G4
        held A4
        held B4
        held B4
        held G4
        held A4
        held FS4
        held A4
        .byte 0, 0
