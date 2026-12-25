; The music. shared/music.asm explains how songs are written. A bar has 16 steps.

KICK  = 1
SNARE = 2
HAT   = 4
OPEN  = 8
CRASH = 16

        .asset kick_sound, pcm, file="../shared/sounds/kick.wav"
        .asset snare_sound, pcm, file="../shared/sounds/snare.wav"
        .asset hat_sound, pcm, file="../shared/sounds/hat.wav"
        .asset open_hat_sound, pcm, file="../shared/sounds/open_hat.wav"
        .asset crash_sound, pcm, file="../shared/sounds/crash.wav"

lounge_kit:
        drum kick_sound, 0, 130, 130, 0
        drum snare_sound, 1, 62, 74, 60
        drum hat_sound, 2, 40, 54, 0
        drum open_hat_sound, 2, 34, 48, 20
        drum crash_sound, 3, 50, 50, 40

; ---- Above the clouds: F maj7, Em7 A7, Dm7, Cm7 F7, Bb maj7, Am7 D7, Gm7, C7, and a second half on Bb

title_song:
        .word 7, 8
        .long title_drums, lounge_kit
        voice soft_lead, 122, 104, 110, 12, title_lead
        voice slap_bass, 128, 128, 0, 0, title_bass
        voice electric_piano, 74, 50, 90, 0, title_low
        voice electric_piano, 62, 62, 90, 0, title_middle
        voice electric_piano, 50, 74, 90, 0, title_high
        voice strings, 34, 22, 110, 0, title_low
        voice strings, 22, 34, 110, 0, title_high
        voice chip_pluck, 26, 44, 130, 0, title_ripple

title_drums:
        .long lounge_crash, lounge, lounge, lounge, lounge, lounge, lounge, lounge_fill
        .long lounge_crash, lounge, lounge, lounge, lounge, lounge, lounge, lounge_fill
        .long 0, title_drums
title_lead:   .long glide, glide_on, lift_off, lift_on, 0, title_lead
title_bass:   .long glide_bass, glide_bass, lift_bass, 0, title_bass
title_low:    .long glide_low, glide_low, lift_low, 0, title_low
title_middle: .long glide_middle, glide_middle, lift_middle, 0, title_middle
title_high:   .long glide_high, glide_high, lift_high, 0, title_high
title_ripple: .long glide_ripple, glide_ripple, lift_ripple, 0, title_ripple

lounge_crash:
        .byte KICK | CRASH, 2, HAT, 1, HAT, 1, SNARE | HAT, 2, HAT, 1, KICK, 1
        .byte HAT, 2, KICK | HAT, 2, SNARE | HAT, 2, OPEN, 2, 0, 0
lounge: .byte KICK | HAT, 2, HAT, 1, HAT, 1, SNARE | HAT, 2, HAT, 1, KICK, 1
        .byte HAT, 2, KICK | HAT, 2, SNARE | HAT, 2, OPEN, 2, 0, 0
lounge_fill:
        .byte KICK | HAT, 2, HAT, 2, SNARE | HAT, 2, HAT, 1, KICK, 1
        .byte HAT, 1, SNARE, 1, KICK | HAT, 2, SNARE, 1, SNARE, 1, SNARE | OPEN, 2, 0, 0

; The melody leans over the bars.
glide:  .byte REST, 2, C5, 2, F5, 2, A5, 4, G5, 2, F5, 4
        .byte G5, 6, E5, 2, CS5, 4, E5, 4
        .byte F5, 6, D5, 2, A4, 6, REST, 2
        .byte REST, 2, C5, 2, DS5, 2, G5, 4, F5, 2, DS5, 4
        .byte D5, 6, F5, 2, A5, 6, AS5, 2
        .byte C6, 4, A5, 4, FS5, 4, A5, 4
        .byte AS5, 6, G5, 2, D5, 4, F5, 4
        .byte E5, 12, REST, 4
        .byte 0, 0
glide_on:
        .byte REST, 2, C5, 2, F5, 2, A5, 4, C6, 2, A5, 4
        .byte B5, 6, G5, 2, E5, 4, CS5, 4
        .byte D5, 6, F5, 2, A5, 6, REST, 2
        .byte REST, 2, G5, 2, AS5, 2, C6, 4, AS5, 2, A5, 4
        .byte F5, 6, A5, 2, D6, 6, C6, 2
        .byte C6, 4, A5, 4, FS5, 4, D5, 4
        .byte G5, 4, AS5, 4, D6, 4, C6, 4
        .byte E5, 4, G5, 4, F5, 8
        .byte 0, 0
lift_off:
        .byte D6, 10, C6, 2, AS5, 4
        .byte C6, 6, G5, 10
        .byte C6, 10, B5, 2, A5, 4
        .byte A5, 6, D5, 6, REST, 4
        .byte 0, 0
lift_on:
        .byte AS5, 4, A5, 2, G5, 6, AS5, 4
        .byte C6, 4, AS5, 2, A5, 6, F5, 4
        .byte G5, 6, A5, 2, AS5, 4, D6, 4
        .byte C6, 8, G5, 4, C5, 4
        .byte 0, 0

        ; A bass that is played with the thumb, and answers itself an octave higher.
        .macro slap root, fifth
        .byte \root, 3, \root, 1, REST, 2, \root + 12, 2, \root, 2, \fifth, 2, \root + 12, 2, \fifth, 2
        .endm
        .macro slap_two first, second
        .byte \first, 3, \first, 1, \first + 12, 2, \first, 2, \second, 3, \second, 1, \second + 12, 2, \second, 2
        .endm
glide_bass:
        slap F2, C3
        slap_two E2, A2
        slap D2, A2
        slap_two C2, F2
        slap AS1, F2
        slap_two A1, D2
        slap G1, D2
        slap_two C2, C2
        .byte 0, 0
lift_bass:
        slap AS1, F2
        slap C2, G2
        slap A1, E2
        slap D2, A2
        slap G1, D2
        slap F2, C3
        slap G1, D2
        slap_two C2, C2
        .byte 0, 0

        ; Chords that breathe.
        .macro comp note
        .byte \note, 3, REST, 3, \note, 6, REST, 4
        .endm
        .macro comp_two first, second
        .byte \first, 3, REST, 3, \first, 2, \second, 3, REST, 1, \second, 4
        .endm
glide_low:
        comp A3
        comp_two G3, G3
        comp F3
        comp_two AS3, A3
        comp F3
        comp_two G3, FS3
        comp F3
        comp AS3
        .byte 0, 0
glide_middle:
        comp C4
        comp_two B3, CS4
        comp C4
        comp_two DS4, C4
        comp A3
        comp_two C4, C4
        comp AS3
        comp D4
        .byte 0, 0
glide_high:
        comp E4
        comp_two D4, E4
        comp F4
        comp_two G4, DS4
        comp D4
        comp_two E4, D4
        comp D4
        comp F4
        .byte 0, 0
lift_low:
        comp F3
        comp G3
        comp G3
        comp F3
        comp F3
        comp A3
        comp F3
        comp AS3
        .byte 0, 0
lift_middle:
        comp A3
        comp AS3
        comp C4
        comp A3
        comp AS3
        comp C4
        comp AS3
        comp D4
        .byte 0, 0
lift_high:
        comp D4
        comp E4
        comp E4
        comp D4
        comp D4
        comp E4
        comp D4
        comp F4
        .byte 0, 0

        .macro sparkle a, b, c
        .byte REST, 2, \a, 1, \b, 1, \c, 2, \b, 2, \a, 1, \b, 1, \c, 2, \b, 2, \a, 2
        .endm
glide_ripple:
        sparkle A4, C5, E5
        sparkle G4, B4, D5
        sparkle F4, A4, C5
        sparkle G4, AS4, DS5
        sparkle F4, A4, D5
        sparkle FS4, A4, C5
        sparkle F4, AS4, D5
        sparkle G4, AS4, E5
        .byte 0, 0
lift_ripple:
        sparkle F4, A4, D5
        sparkle G4, C5, E5
        sparkle G4, C5, E5
        sparkle F4, A4, D5
        sparkle F4, AS4, D5
        sparkle F4, A4, C5
        sparkle F4, AS4, D5
        sparkle G4, AS4, E5
        .byte 0, 0
