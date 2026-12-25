; Mission 1: the salt flats. A flight along a line over dry land, with the Grinder at the end.

salt_flats:
        .long @name, @brief, @script, flight_song, flats_sky, flats_around, @lights
        .float 170.0, 330.0           ; where the fog starts, and where it hides everything
        .word rgb(255, 222, 180), 0
        .float 0.45, 0.42, 1.0        ; the sun
        .float 21.0, 2.0, 24.0        ; how far the ship can go to the sides, down and up
        .word LAND_FLAT, 0            ; ground, and a rail
        .long ground_art, 0           ; without hills
        .long mountains_mesh          ; far away

@name:  .byte "SALT FLATS", 0
@brief: .byte "THE SALT DRIES OUT THIS WORLD.", 10
        .byte "FLY IN LOW, AND STOP THE", 10
        .byte "GRINDER THAT LEADS THEM.", 0

@lights:
        .word LIGHT_BASE, rgb(120, 104, 136)
        .float 0.0, 0.0, 0.0, 0.0
        .word LIGHT_SUN, rgb(150, 136, 104)
        .float 0.5, 0.8, -0.35, 0.0
        .word LIGHT_SUN, rgb(48, 36, 40)
        .float -0.8, -0.3, 0.4, 0.0

@script:
        say_on_radio WHO_PIP, @hello
        spawn pillar_kind, -34.0, 0.0, 150.0, 0.0
        spawn pillar_kind, 38.0, 0.0, 210.0, 0.2
        spawn refinery_kind, 60.0, 0.0, 280.0

        at 120.0
        spawn twist_kind, -8.0, 9.0, 300.0, 10.0
        spawn twist_kind, 0.0, 13.0, 320.0, 10.0
        spawn twist_kind, 8.0, 9.0, 340.0, 10.0

        at 330.0
        say_on_radio WHO_DOLLOP, @pretzels
        spawn pillar_kind, -15.0, 0.0, 300.0, 0.4
        spawn pillar_kind, 30.0, 0.0, 330.0, 0.1
        spawn ring_kind, 4.0, 10.0, 320.0, 0.0

        at 480.0
        spawn chip_kind, -60.0, 16.0, 220.0, 0.55
        spawn chip_kind, -72.0, 18.0, 235.0, 0.55
        spawn chip_kind, -84.0, 20.0, 250.0, 0.55

        at 620.0
        spawn chip_kind, 60.0, 14.0, 220.0, -0.55
        spawn chip_kind, 72.0, 16.0, 235.0, -0.55
        spawn chip_kind, 84.0, 18.0, 250.0, -0.55
        spawn pillar_kind, -28.0, 0.0, 330.0, 0.7

        at 760.0
        say_on_radio WHO_PIP, @arches
        spawn arch_kind, 0.0, 0.0, 320.0, 0.0
        spawn ring_kind, 0.0, 10.0, 320.0, 0.0
        spawn crystal_kind, -9.0, 6.0, 260.0, 1.0
        spawn crystal_kind, 10.0, 12.0, 280.0, 1.2

        at 900.0
        spawn arch_kind, -6.0, 0.0, 320.0, 0.0
        spawn ring_kind, -6.0, 10.0, 320.0, 0.0
        spawn twist_kind, -6.0, 9.0, 350.0, 3.0

        at 1040.0
        spawn arch_kind, 7.0, 0.0, 320.0, 0.0
        spawn crate_kind, 7.0, 8.0, 320.0, 0.0
        spawn twist_kind, 7.0, 12.0, 350.0, 3.0

        at 1200.0
        say_on_radio WHO_DOLLOP, @shakers
        spawn shaker_kind, -14.0, 0.0, 300.0, 0.0
        spawn shaker_kind, 14.0, 0.0, 330.0, 0.0
        spawn pillar_kind, 0.0, 0.0, 380.0, 0.3

        at 1360.0
        spawn shaker_kind, 0.0, 0.0, 300.0, 0.0
        spawn cracker_kind, -10.0, 14.0, 300.0, 0.5
        spawn cracker_kind, 10.0, 14.0, 320.0, 0.5

        at 1520.0
        spawn shaker_kind, -18.0, 0.0, 300.0, 0.0
        spawn shaker_kind, 18.0, 0.0, 300.0, 0.0
        spawn refinery_kind, -42.0, 0.0, 320.0, 0.0
        spawn refinery_kind, 44.0, 0.0, 340.0, 0.0
        spawn ring_kind, 0.0, 16.0, 300.0, 0.0

        at 1700.0
        say_on_radio WHO_PIP, @guards
        spawn guard_kind, -9.0, 12.0, 240.0, 9.0
        spawn guard_kind, 9.0, 16.0, 260.0, 9.0
        clear
        after 40
        say_on_radio WHO_MAMA, @middle
        spawn crate_kind, 0.0, 9.0, 260.0
        spawn ring_kind, -10.0, 12.0, 300.0
        at 2300.0
        spawn pillar_kind, -14.0, 0.0, 300.0, 0.0
        spawn pillar_kind, 12.0, 0.0, 334.0, 0.13
        spawn crystal_kind, -12.0, 8.0, 344.0, 1.0
        spawn pillar_kind, -4.0, 0.0, 368.0, 0.26
        spawn ring_kind, 5.0, 9.0, 368.0, 0.0
        spawn pillar_kind, 16.0, 0.0, 402.0, 0.39
        spawn pillar_kind, -17.0, 0.0, 436.0, 0.52
        spawn crystal_kind, 17.0, 8.0, 446.0, 1.0
        spawn pillar_kind, 5.0, 0.0, 470.0, 0.65
        spawn ring_kind, -4.0, 9.0, 470.0, 0.0
        spawn pillar_kind, -10.0, 0.0, 504.0, 0.78
        spawn pillar_kind, 18.0, 0.0, 538.0, 0.91
        spawn crystal_kind, -18.0, 8.0, 548.0, 1.0
        spawn pillar_kind, 0.0, 0.0, 572.0, 1.04
        spawn ring_kind, -9.0, 9.0, 572.0, 0.0
        say_on_radio WHO_PIP, @forest

        at 2480.0
        spawn twist_kind, -10.0, 14.0, 300.0, 6.0
        spawn twist_kind, 10.0, 10.0, 310.0, 6.0

        at 2620.0
        spawn cracker_kind, 0.0, 10.0, 320.0, 0.7
        spawn cracker_kind, -14.0, 10.0, 340.0, 0.7
        spawn cracker_kind, 14.0, 10.0, 340.0, 0.7

        at 2760.0
        spawn arch_kind, 0.0, 0.0, 320.0, 0.0
        spawn shaker_kind, -6.0, 0.0, 350.0, 0.0
        spawn shaker_kind, 6.0, 0.0, 350.0, 0.0
        spawn ring_kind, 0.0, 14.0, 322.0, 0.0

        at 2900.0
        spawn chip_kind, -60.0, 14.0, 210.0, 0.6
        spawn chip_kind, 60.0, 16.0, 220.0, -0.6
        spawn chip_kind, -75.0, 12.0, 240.0, 0.6
        spawn chip_kind, 75.0, 18.0, 250.0, -0.6

        at 3040.0
        spawn refinery_kind, -24.0, 0.0, 310.0, 0.0
        spawn refinery_kind, 24.0, 0.0, 310.0, 0.0
        spawn shaker_kind, 0.0, 0.0, 320.0, 0.0
        spawn crate_kind, 0.0, 16.0, 320.0, 0.0

        at 3200.0
        say_on_radio WHO_DOLLOP, @more
        spawn guard_kind, 0.0, 18.0, 240.0, 14.0
        spawn guard_kind, -10.0, 10.0, 250.0, 8.0
        spawn guard_kind, 10.0, 10.0, 250.0, 8.0
        clear
        after 30
        spawn ring_kind, 0.0, 10.0, 280.0, 0.0
        spawn ring_kind, 8.0, 13.0, 320.0, 0.0
        spawn ring_kind, -8.0, 8.0, 360.0, 0.0
        spawn crate_kind, 0.0, 12.0, 400.0, 0.0
        after 200
        wingmates 0
        say_on_radio WHO_MAMA, @boss
        play_song mill_song
        after 150
        say_on_radio WHO_GRINDER, @threat
        spawn mill_kind, 0.0, 70.0, 62.0
        after 60
        clear
        after 60
        wingmates 1
        say_on_radio WHO_PIP, @won
        after 150
        win_mission

@hello:    .byte "I'M RIGHT BESIDE YOU!", 10, "THIS IS SO EXCITING!", 0
@pretzels: .byte "PRETZELS AHEAD. HOLD A TO", 10, "FIRE, AND LET THEM COME.", 0
@arches:   .byte "WE CAN FLY THROUGH THOSE!", 10, "THE RINGS FILL YOUR SHIELD.", 0
@shakers:  .byte "SHAKERS ON THE GROUND.", 10, "ROLL WITH L OR R TO BAT", 10, "THEIR GRAINS BACK.", 0
@guards:   .byte "THESE TWO WON'T LET GO!", 10, "B FOR A MISSILE!", 0
@middle:   .byte "GOOD FLYING, DEARS. THE", 10, "GRINDER IS NOT FAR NOW.", 10, "CATCH THOSE MISSILES.", 0
@forest:   .byte "WATCH OUT FOR THE PILLARS!", 0
@more:     .byte "THREE MORE. I'M TOO OLD", 10, "FOR THIS.", 0
@boss:     .byte "SOMETHING LARGE IS COMING.", 10, "PIP, DOLLOP, KEEP BACK!", 0
@threat:   .byte "A PINCH OF SLIME? HA!", 10, "I GRIND FINER THINGS.", 0
@won:      .byte "YOU DID IT! IT'S ONLY", 10, "PEPPER NOW!", 0
