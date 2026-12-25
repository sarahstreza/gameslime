; Mission 5: The Salt Cellar. An open battle over the surface of a station, then its trench, and the way out.

salt_cellar:
        .long @name, @brief, @script, cellar_song, cellar_sky, cellar_around, @lights
        .float 210.0, 440.0           ; where the haze starts, and where it hides everything
        .word rgb(84, 48, 92), 0
        .float 0.6, 0.5, 0.9          ; the sun
        .float 800.0, 2.5, 130.0      ; how far the map goes, and how low and high the ship can fly
        .word LAND_FLAT, 1            ; plates of metal, and free flight
        .long hull_art, 0, night_mesh

@name:  .byte "THE SALT CELLAR", 0
@brief: .byte "THIS IS WHERE ALL OF IT COMES", 10
        .byte "FROM. BREAK ITS GENERATORS TO", 10
        .byte "OPEN THE TRENCH.", 0

@lights:
        .word LIGHT_BASE, rgb(92, 80, 124)
        .float 0.0, 0.0, 0.0, 0.0
        .word LIGHT_SUN, rgb(184, 160, 148)
        .float 0.6, 0.65, 0.35, 0.0
        .word LIGHT_SUN, rgb(60, 28, 80)
        .float -0.8, 0.1, -0.5, 0.0

@script:
        place carrier_kind, 0.0, 60.0, -140.0
        place mast_kind, -60.0, 13.0, 330.0
        place shaker_kind, -90.0, 0.0, 304.0
        place block_kind, -36.0, 0.0, 296.0
        place block_kind, -86.0, 0.0, 360.0
        place mast_kind, 300.0, 13.0, 220.0
        place shaker_kind, 270.0, 0.0, 194.0
        place shaker_kind, 332.0, 0.0, 230.0
        place block_kind, 326.0, 0.0, 186.0
        place mast_kind, 430.0, 13.0, -120.0
        place shaker_kind, 400.0, 0.0, -146.0
        place block_kind, 458.0, 0.0, -154.0
        place mast_kind, 170.0, 13.0, -400.0
        place shaker_kind, 140.0, 0.0, -426.0
        place shaker_kind, 202.0, 0.0, -390.0
        place block_kind, 200.0, 0.0, -434.0
        place block_kind, 144.0, 0.0, -370.0
        place mast_kind, -230.0, 13.0, -380.0
        place shaker_kind, -260.0, 0.0, -406.0
        place block_kind, -198.0, 0.0, -414.0
        place mast_kind, -460.0, 13.0, -40.0
        place shaker_kind, -490.0, 0.0, -66.0
        place shaker_kind, -428.0, 0.0, -30.0
        place block_kind, -426.0, 0.0, -74.0
        place mast_kind, -330.0, 13.0, 280.0
        place shaker_kind, -360.0, 0.0, 254.0
        place block_kind, -294.0, 0.0, 246.0
        place block_kind, -356.0, 0.0, 310.0
        say_on_radio WHO_MAMA, @hello
        after 340
        say_on_radio WHO_SODIUM, @who
        place hunter_kind, -140.0, 50.0, 430.0, 1.25
        place hunter_kind, 140.0, 50.0, 430.0, 1.25
        goals_left 6
        after 100
        say_on_radio WHO_PIP, @one
        place hunter_kind, 0.0, 70.0, 0.0, 1.3
        place ace_kind, 80.0, 60.0, 0.0, 1.2
        goals_left 5
        after 100
        place hunter_kind, 300.0, 60.0, 0.0, 1.35
        place hunter_kind, -300.0, 60.0, 0.0, 1.35
        goals_left 4
        after 100
        say_on_radio WHO_DOLLOP, @close
        place ace_kind, 0.0, 70.0, 300.0, 1.25
        place ace_kind, 0.0, 70.0, -300.0, 1.25
        goals_left 3
        after 80
        place mouth_kind, 0.0, 0.0, 0.0
        say_on_radio WHO_MAMA, @open
        after 420
        say_on_radio WHO_MAMA, @low
        enter cellar_trench

@hello: .byte "THERE IT IS, DEARS. BREAK", 10
        .byte "ENOUGH OF THE GENERATORS, AND", 10
        .byte "THE REST BURN OUT.", 0
@who:   .byte "WHO SPILLED JELLY ON MY", 10
        .byte "STATION? I AM LORD SODIUM. BE", 10
        .byte "A GOOD JAR, AND SHATTER.", 0
@one:   .byte "THAT'S ONE! HOW MANY ARE THERE?", 10
        .byte "NEVER MIND, I CAN'T COUNT NOW!", 0
@close: .byte "HE'S SENDING EVERYTHING HE HAS.", 10
        .byte "HE'S WORRIED. GOOD.", 0
@open:  .byte "THE TRENCH IS OPEN! IT IS IN", 10
        .byte "THE MIDDLE OF THE MAP.", 0
@low:   .byte "FLY IN LOW, DEAR. ALMOST ON", 10
        .byte "THE GROUND.", 0

; ---- The trench

cellar_trench:
        .long 0, 0, @script, flight_song, cellar_sky, cellar_around, @lights
        .float 170.0, 360.0
        .word rgb(84, 48, 92), 0
        .float 0.6, 0.5, 0.9
        .float 12.0, 3.0, 22.0
        .word LAND_TRENCH, 0
        .long hull_art, 0, night_mesh

@lights:
        .word LIGHT_BASE, rgb(88, 76, 120)
        .float 0.0, 0.0, 0.0, 0.0
        .word LIGHT_SUN, rgb(176, 152, 140)
        .float 0.35, 0.85, -0.4, 0.0
        .word LIGHT_SUN, rgb(72, 32, 72)
        .float -0.8, 0.1, -0.5, 0.0

@script:
        wingmates 0
        after 30
        say_on_radio WHO_PIP, @go
        at 60.0
        spawn slab_kind, 0.0, 5.0, 300.0, 0.0
        at 150.0
        spawn shaker_kind, -8.0, 0.0, 300.0, 0.0
        spawn shaker_kind, 8.0, 0.0, 300.0, 0.0
        spawn ring_kind, 0.0, 14.0, 300.0, 0.0
        at 250.0
        spawn slab_kind, 0.0, 20.0, 300.0, 0.0
        at 340.0
        spawn post_kind, -9.0, 12.0, 300.0, 0.0
        spawn ring_kind, 6.0, 12.0, 300.0, 0.0
        at 420.0
        spawn post_kind, 9.0, 12.0, 300.0, 0.0
        spawn ring_kind, -6.0, 12.0, 300.0, 0.0
        at 500.0
        spawn post_kind, -9.0, 12.0, 300.0, 0.0
        spawn crate_kind, 6.0, 9.0, 300.0, 0.0
        at 590.0
        spawn chip_kind, -50.0, 18.0, 220.0, 0.5
        spawn chip_kind, -62.0, 20.0, 235.0, 0.5
        spawn chip_kind, 50.0, 14.0, 220.0, -0.5
        spawn chip_kind, 62.0, 12.0, 235.0, -0.5
        at 700.0
        spawn slab_kind, 0.0, 13.0, 300.0, 7.0
        at 800.0
        spawn slab_kind, 0.0, 4.0, 300.0, 0.0
        spawn slab_kind, 0.0, 23.0, 300.0, 0.0
        spawn ring_kind, 0.0, 13.5, 300.0, 0.0
        at 890.0
        spawn shaker_kind, 0.0, 0.0, 300.0, 0.0
        spawn cracker_kind, -7.0, 15.0, 320.0, 0.5
        spawn cracker_kind, 7.0, 15.0, 320.0, 0.5
        at 1010.0
        spawn post_kind, 0.0, 12.0, 300.0, 9.0
        spawn crate_kind, 0.0, 18.0, 340.0, 0.0
        at 1110.0
        spawn post_kind, -11.0, 12.0, 300.0, 0.0
        spawn post_kind, 11.0, 12.0, 300.0, 0.0
        spawn slab_kind, 0.0, 4.0, 330.0, 0.0
        spawn ring_kind, 0.0, 14.0, 300.0, 0.0
        at 1220.0
        spawn slab_kind, 0.0, 13.0, 300.0, 8.0
        spawn shaker_kind, -10.0, 0.0, 340.0, 0.0
        spawn shaker_kind, 10.0, 0.0, 340.0, 0.0
        at 1330.0
        spawn twist_kind, -6.0, 16.0, 300.0, 3.0
        spawn twist_kind, 6.0, 10.0, 300.0, 3.0
        spawn ring_kind, 0.0, 12.0, 320.0, 0.0
        at 1440.0
        spawn ring_kind, 0.0, 12.0, 300.0, 0.0
        clear
        after 60
        say_on_radio WHO_BARON, @again
        play_song mill_song
        after 40
        spawn racer_kind, 0.0, 26.0, -30.0
        after 30
        clear
        after 40
        say_on_radio WHO_BARON, @lost
        spawn crate_kind, -5.0, 12.0, 300.0, 0.0
        spawn crate_kind, 5.0, 12.0, 320.0, 0.0
        spawn ring_kind, 0.0, 14.0, 340.0, 0.0
        after 200
        play_song cellar_song
        say_on_radio WHO_MAMA, @end
        spawn crate_kind, 0.0, 12.0, 260.0, 0.0
        after 150
        spawn wall_kind, 0.0, 0.0, 430.0
        after 5
        enter cellar_end

@go:    .byte "WE'LL KEEP THEM OFF YOU UP", 10
        .byte "HERE. GO, GO, GO!", 0
@again: .byte "DID YOU THINK A BARON GIVES UP?", 10
        .byte "I KNOW THIS TRENCH LIKE MY OWN", 10
        .byte "TWISTS!", 0
@lost:  .byte "AGAIN! BY A JAR! ONE DAY YOU", 10
        .byte "WILL TELL ME HOW YOU DO IT.", 0
@end:   .byte "THE POURING HOLE IS AT THE END.", 10
        .byte "EVERYTHING YOU HAVE LEFT, DEAR.", 10
        .byte "RIGHT DOWN THE MIDDLE.", 0

; ---- The way out

cellar_end:
        .long 0, 0, @script, belt_song, cellar_sky, cellar_around, @lights
        .float 420.0, 900.0
        .word rgb(84, 48, 92), 0
        .float 0.6, 0.5, 0.9
        .float 20.0, 4.0, 26.0
        .word LAND_NONE, 0
        .long hull_art, 0, space_mesh

@lights:
        .word LIGHT_BASE, rgb(92, 80, 124)
        .float 0.0, 0.0, 0.0, 0.0
        .word LIGHT_SUN, rgb(192, 176, 160)
        .float 0.6, 0.6, -0.5, 0.0
        .word LIGHT_SUN, rgb(60, 28, 80)
        .float -0.8, 0.1, -0.5, 0.0

@script:
        wingmates 1
        spawn cellar_kind, 0.0, 30.0, 300.0
        after 20
        say_on_radio WHO_DOLLOP, @out
        after 40
        clear
        after 60
        say_on_radio WHO_PIP, @won
        after 200
        say_on_radio WHO_DOLLOP, @age
        after 200
        say_on_radio WHO_MAMA, @home
        after 240
        win_mission

@out:   .byte "YOU'RE OUT! DON'T LOOK BACK.", 10
        .byte "ALL RIGHT. LOOK BACK.", 0
@won:   .byte "IT'S SNOWING SALT! WE DID IT!", 10
        .byte "WE REALLY DID IT!", 0
@age:   .byte "I'M TOO OLD FOR THIS. SAME TIME", 10
        .byte "TOMORROW?", 0
@home:  .byte "WELL FLOWN, ALL OF YOU. COME", 10
        .byte "HOME, DEARS. THERE IS TOAST.", 0
