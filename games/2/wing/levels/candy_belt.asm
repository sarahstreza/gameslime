; Mission 3: the candy belt. A flight along a line through space, over the deck of a frigate at the end.

candy_belt:
        .long @name, @brief, @script, belt_song, belt_sky, belt_around, @lights
        .float 260.0, 450.0           ; where the haze starts, and where it hides everything
        .word rgb(72, 30, 88), 0
        .float 0.7, 0.5, 1.0          ; the sun
        .float 24.0, 2.0, 30.0        ; how far the ship can go to the sides, down and up
        .word LAND_NONE, 0            ; space, and a rail
        .long lake_art, 0, space_mesh

@name:  .byte "CANDY BELT", 0
@brief: .byte "THEIR FLEET HIDES BEHIND A", 10
        .byte "BELT OF ROCK CANDY. BREAK", 10
        .byte "THROUGH, AND BREAK SOME OF IT.", 0

@lights:
        .word LIGHT_BASE, rgb(84, 72, 128)
        .float 0.0, 0.0, 0.0, 0.0
        .word LIGHT_SUN, rgb(180, 164, 140)
        .float 0.7, 0.6, -0.4, 0.0
        .word LIGHT_SUN, rgb(72, 28, 84)
        .float -0.8, -0.4, 0.3, 0.0

@script:
        say_on_radio WHO_PIP, @hello
        spawn candy_kind, 22.1, 14.0, 394.6, 0.0
        spawn boulder_kind, 15.8, 14.3, 350.5, -0.04
        spawn cookie_kind, -10.2, 3.5, 406.3, 0.0

        at 130.0
        spawn boulder_kind, -2.4, 21.7, 398.5, 0.08
        spawn cookie_kind, -22.7, 2.0, 396.0, -0.04
        spawn candy_kind, -9.0, 17.5, 355.7, 0.04
        spawn cookie_kind, 25.9, 28.9, 407.9, 0.04

        at 260.0
        say_on_radio WHO_DOLLOP, @rocks
        spawn candy_kind, 13.4, 15.4, 391.9, 0.0
        spawn candy_kind, -5.2, 24.7, 435.4, -0.08
        spawn cookie_kind, -26.0, 6.9, 381.7, -0.08
        spawn boulder_kind, -5.3, 3.0, 415.6, 0.04
        spawn ring_kind, -6.0, 12.0, 390.0, 0.0

        at 400.0
        spawn twist_kind, -8.0, 10.0, 300.0, 10.0
        spawn twist_kind, 0.0, 16.0, 320.0, 10.0
        spawn twist_kind, 8.0, 10.0, 340.0, 10.0
        spawn cookie_kind, -25.2, 12.5, 344.8, -0.08
        spawn cookie_kind, -20.7, 2.7, 349.5, 0.08

        at 560.0
        say_on_radio WHO_PIP, @donuts
        spawn donut_kind, 0.0, 16.0, 340.0, 0.0
        spawn ring_kind, 0.0, 16.0, 340.0, 0.0
        spawn cookie_kind, -16.2, 15.2, 414.6, -0.04
        spawn candy_kind, 7.5, 4.3, 353.4, 0.04

        at 690.0
        spawn donut_kind, -6.0, 14.0, 330.0, 0.0
        spawn ring_kind, -6.0, 14.0, 330.0, 0.0
        spawn candy_kind, -6.0, 14.0, 400.0, 0.0

        at 820.0
        spawn donut_kind, 7.0, 17.0, 330.0, 0.0
        spawn crate_kind, 7.0, 17.0, 330.0, 0.0
        spawn twist_kind, 7.0, 17.0, 390.0, 4.0

        at 980.0
        spawn chip_kind, -60.0, 18.0, 220.0, 0.55
        spawn chip_kind, -72.0, 20.0, 235.0, 0.55
        spawn chip_kind, -84.0, 22.0, 250.0, 0.55
        spawn boulder_kind, 18.9, 28.3, 439.8, 0.0
        spawn cookie_kind, -15.0, 12.0, 400.6, 0.0
        spawn candy_kind, -23.8, 5.1, 331.1, 0.08

        at 1120.0
        spawn chip_kind, 60.0, 12.0, 220.0, -0.55
        spawn chip_kind, 72.0, 14.0, 235.0, -0.55
        spawn chip_kind, 84.0, 16.0, 250.0, -0.55
        spawn candy_kind, -8.9, 9.3, 339.9, 0.08
        spawn candy_kind, 7.1, 1.4, 398.4, 0.0
        spawn boulder_kind, 23.9, 14.5, 425.3, 0.0

        at 1280.0
        say_on_radio WHO_MAMA, @thick
        spawn boulder_kind, -14.1, 18.1, 347.4, -0.08
        spawn cookie_kind, 22.9, 6.5, 427.0, 0.08
        spawn candy_kind, -21.9, 2.3, 386.4, 0.04
        spawn candy_kind, -13.6, 20.7, 420.6, 0.08
        spawn candy_kind, 22.3, 28.4, 382.7, -0.08
        spawn candy_kind, 18.3, 18.2, 430.9, 0.0
        spawn ring_kind, 0.0, 14.0, 400.0, 0.0

        at 1400.0
        spawn candy_kind, 12.9, 2.9, 357.4, 0.0
        spawn boulder_kind, -16.8, 11.3, 344.5, 0.04
        spawn candy_kind, -18.8, 13.6, 410.6, 0.08
        spawn candy_kind, 4.4, 4.9, 332.0, 0.04
        spawn candy_kind, 10.5, 28.0, 400.0, -0.04
        spawn candy_kind, -22.5, 9.7, 338.0, -0.04
        spawn ring_kind, 8.0, 18.0, 400.0, 0.0

        at 1520.0
        spawn cookie_kind, 2.4, 21.6, 411.1, -0.08
        spawn candy_kind, -19.3, 28.0, 339.3, -0.04
        spawn candy_kind, 20.8, 25.4, 417.0, -0.04
        spawn candy_kind, 3.8, 18.5, 394.1, 0.08
        spawn candy_kind, -22.2, 3.5, 358.3, -0.04
        spawn boulder_kind, 11.9, 11.9, 393.9, -0.04
        spawn ring_kind, -8.0, 9.0, 400.0, 0.0
        spawn cracker_kind, -8.0, 9.0, 420.0, 0.5

        at 1650.0
        spawn candy_kind, -9.9, 3.5, 435.3, 0.0
        spawn candy_kind, 21.9, 8.2, 363.1, -0.08
        spawn cookie_kind, 13.2, 10.6, 384.8, 0.0
        spawn cookie_kind, -15.7, 13.1, 430.6, 0.0
        spawn candy_kind, -9.5, 4.8, 422.1, 0.0
        spawn cracker_kind, -10.0, 18.0, 330.0, 0.6
        spawn cracker_kind, 10.0, 18.0, 350.0, 0.6

        at 1820.0
        say_on_radio WHO_DOLLOP, @guards
        spawn guard_kind, -10.0, 14.0, 240.0, 9.0
        spawn guard_kind, 10.0, 18.0, 260.0, 9.0
        spawn guard_kind, 0.0, 24.0, 280.0, 12.0
        clear
        after 40
        spawn crate_kind, 0.0, 12.0, 300.0, 0.0
        spawn ring_kind, 9.0, 18.0, 330.0, 0.0
        after 60
        spawn candy_kind, 11.0, 27.6, 348.6, -0.04
        spawn cookie_kind, -1.5, 26.9, 372.1, 0.08
        spawn candy_kind, 17.6, 28.5, 338.2, 0.0
        spawn boulder_kind, -11.5, 18.0, 360.9, 0.04
        after 90
        spawn donut_kind, 0.0, 15.0, 340.0, 0.0
        spawn cracker_kind, 0.0, 15.0, 370.0, 0.7
        spawn cracker_kind, 0.0, 15.0, 400.0, 0.7
        spawn candy_kind, -9.9, 23.2, 344.9, -0.04
        spawn candy_kind, -16.1, 22.5, 415.7, 0.0
        after 100
        spawn donut_kind, 9.0, 18.0, 340.0, 0.0
        spawn candy_kind, 9.0, 18.0, 360.0, 0.0
        spawn ring_kind, 9.0, 18.0, 380.0, 0.0
        after 100
        spawn donut_kind, -9.0, 12.0, 340.0, 0.0
        spawn candy_kind, -9.0, 12.0, 360.0, 0.0
        spawn crate_kind, -9.0, 12.0, 380.0, 0.0
        after 120
        spawn twist_kind, -12.0, 10.0, 300.0, 7.0
        spawn twist_kind, 12.0, 10.0, 312.0, 7.0
        spawn twist_kind, -6.0, 20.0, 324.0, 7.0
        spawn twist_kind, 6.0, 20.0, 336.0, 7.0
        spawn candy_kind, 25.2, 4.2, 388.9, -0.08
        spawn boulder_kind, 16.0, 27.8, 351.9, -0.04
        spawn boulder_kind, -12.7, 21.0, 388.8, 0.0
        clear
        after 40
        spawn ring_kind, 0.0, 14.0, 300.0, 0.0
        spawn crate_kind, 8.0, 10.0, 320.0, 0.0
        spawn crate_kind, -8.0, 18.0, 350.0, 0.0
        after 160
        wingmates 0
        say_on_radio WHO_DOLLOP, @boss
        play_song mill_song
        after 170
        say_on_radio WHO_SALTINE, @threat
        spawn frigate_kind, 0.0, -110.0, 440.0
        after 240
        say_on_radio WHO_MAMA, @vents
        clear
        after 60
        wingmates 1
        say_on_radio WHO_PIP, @won
        after 170
        win_mission

@hello:    .byte "LOOK AT ALL THE STARS!", 10, "ARE THOSE SPRINKLES?", 0
@rocks:    .byte "ROCK CANDY. THE PINK ONES", 10, "BREAK. THE GREY ONES DON'T.", 10, "ASK MY LAST JAR.", 0
@donuts:   .byte "GIANT DOUGHNUTS! THROUGH THE", 10, "MIDDLE! THROUGH THE MIDDLE!", 0
@thick:    .byte "THE BELT IS THICK HERE, DEARS.", 10, "L2 GIVES YOU TIME TO THINK.", 0
@guards:   .byte "THEY WERE WAITING FOR US.", 10, "OF COURSE THEY WERE.", 0
@boss:     .byte "THAT'S NO COOKIE. THAT'S A", 10, "FRIGATE! PIP, GET BEHIND ME!", 0
@threat:   .byte "CAPTAIN SALTINE HERE. YOU ARE", 10, "CRUMBS ON MY RADAR, JELLY!", 0
@vents:    .byte "FLY LOW OVER ITS DECK. THE", 10, "RED VENTS LEAD TO ITS REACTOR.", 10, "MIND THE TOWERS.", 0
@won:      .byte "WE BEAT A WHOLE FRIGATE!", 10, "IT SNAPPED IN HALF!", 0
