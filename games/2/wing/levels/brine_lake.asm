; Mission 2: Brine Lake. An open map, where five pumps drink a lake. The last part is a tunnel below it.

brine_lake:
        .long @name, @brief, @script, flight_song, lake_sky, lake_around, @lights
        .float 230.0, 470.0           ; where the haze starts, and where it hides everything
        .word rgb(236, 248, 240), 0
        .float -0.5, 0.5, 0.8         ; the sun
        .float 900.0, 2.5, 130.0      ; how far the map goes, and how low and high the ship can fly
        .word LAND_FLAT, 1            ; water, and free flight
        .long lake_art, lake_land, mountains_mesh

@name:  .byte "BRINE LAKE", 0
@brief: .byte "THE SALT IS DRINKING A WHOLE", 10
        .byte "LAKE. SHOOT ITS PUMPS, IN ANY", 10
        .byte "ORDER YOU LIKE.", 0

@lights:
        .word LIGHT_BASE, rgb(92, 100, 132)
        .float 0.0, 0.0, 0.0, 0.0
        .word LIGHT_SUN, rgb(176, 164, 132)
        .float -0.7, 0.6, 0.45, 0.0
        .word LIGHT_SUN, rgb(32, 40, 60)
        .float 0.8, 0.2, -0.4, 0.0

@script:
        place carrier_kind, 0.0, 44.0, -120.0
        place pump_kind, -256.0, 13.0, 448.0
        place shaker_kind, -290.0, 0.0, 414.0
        place shaker_kind, -218.0, 0.0, 456.0
        place pump_kind, 384.0, 13.0, 576.0
        place shaker_kind, 350.0, 0.0, 542.0
        place shaker_kind, 422.0, 0.0, 584.0
        place pump_kind, 640.0, 13.0, -64.0
        place shaker_kind, 606.0, 0.0, -98.0
        place shaker_kind, 678.0, 0.0, -56.0
        place pump_kind, -576.0, 13.0, -128.0
        place shaker_kind, -610.0, 0.0, -162.0
        place shaker_kind, -538.0, 0.0, -120.0
        place pump_kind, 128.0, 13.0, -576.0
        place shaker_kind, 94.0, 0.0, -610.0
        place shaker_kind, 166.0, 0.0, -568.0
        place crystal_kind, 130.0, 20.0, 220.0, 1.6
        place crystal_kind, -70.0, 14.0, 250.0, 1.2
        say_on_radio WHO_MAMA, @hello
        after 300
        say_on_radio WHO_PIP, @free
        place hunter_kind, -120.0, 40.0, 420.0, 1.2
        place hunter_kind, 60.0, 50.0, 460.0, 1.2
        goals_left 4
        after 60
        say_on_radio WHO_MAMA, @one
        after 240
        place hunter_kind, 0.0, 60.0, 0.0, 1.3
        place hunter_kind, 40.0, 60.0, 0.0, 1.3
        goals_left 3
        after 90
        say_on_radio WHO_DOLLOP, @two
        place hunter_kind, 300.0, 60.0, 0.0, 1.3
        place ace_kind, -300.0, 60.0, 0.0, 1.15
        place hunter_kind, 0.0, 60.0, 300.0, 1.3
        after 420
        say_on_radio WHO_DOLLOP, @tail
        goals_left 1
        after 60
        say_on_radio WHO_DOLLOP, @last
        place ace_kind, 0.0, 70.0, 0.0, 1.25
        place ace_kind, 200.0, 70.0, -200.0, 1.25
        place hunter_kind, -200.0, 70.0, 200.0, 1.35
        goals_left 0
        after 60
        place shaft_kind, -576.0, 0.0, 576.0
        say_on_radio WHO_MAMA, @shaft
        after 400
        say_on_radio WHO_PIP, @fits
        enter lake_tunnel

@hello: .byte "THERE IT IS, HALF EMPTY. FIVE", 10
        .byte "PUMPS, DEARS. FOLLOW THE GOLD", 10
        .byte "MARK TO THE CLOSEST ONE.", 0
@free:  .byte "NO MORE STRAIGHT LINES! WE", 10
        .byte "CAN GO WHEREVER WE LIKE!", 0
@one:   .byte "ONE PUMP LESS. IF YOU NEED", 10
        .byte "REPAIRS, FLY THROUGH THE LIGHT", 10
        .byte "BELOW THE PANTRY.", 0
@two:   .byte "COMPANY. L2 BRAKES, AND MAKES", 10
        .byte "YOUR TURNS TIGHTER.", 0
@tail:  .byte "ONE ON YOUR TAIL? WITH A FULL", 10
        .byte "AFTERBURNER, PRESS L1 AND R1.", 10
        .byte "OLDEST TRICK IN THE JAR.", 0
@last:  .byte "LAST ONE. EVERYBODY WILL", 10
        .byte "WANT TO SAVE IT.", 0
@shaft: .byte "THE WATER WENT DOWN A SHAFT,", 10
        .byte "IN THAT CRATER. SOMETHING BIG", 10
        .byte "IS DRINKING IT.", 0
@fits:  .byte "YOU'RE THE ONLY ONE WHO FITS.", 10
        .byte "WE'LL WAIT UP HERE.", 0

; ---- The tunnel

lake_tunnel:
        .long 0, 0, @script, mill_song, lake_sky, lake_around, @lights
        .float 60.0, 330.0
        .word rgb(20, 14, 44), 0
        .float 0.0, 1.0, 0.0
        .float 12.0, 3.5, 25.0
        .word LAND_TUNNEL, 0
        .long lake_art, 0, mountains_mesh

@lights:
        .word LIGHT_BASE, rgb(100, 92, 136)
        .float 0.0, 0.0, 0.0, 0.0
        .word LIGHT_SUN, rgb(120, 104, 96)
        .float 0.3, 0.8, -0.6, 0.0
        .word LIGHT_SUN, rgb(80, 36, 48)
        .float -0.5, -0.8, 0.2, 0.0

@script:
        wingmates 0
        after 40
        say_on_radio WHO_PIP, @under
        at 60.0
        spawn slab_kind, 0.0, 3.0, 300.0, 0.0
        at 160.0
        spawn slab_kind, 0.0, 24.0, 300.0, 0.0
        at 270.0
        spawn post_kind, -9.0, 14.0, 300.0, 0.0
        spawn ring_kind, 7.0, 14.0, 300.0, 0.0
        at 370.0
        spawn post_kind, 8.0, 14.0, 300.0, 0.0
        spawn crystal_kind, -6.0, 9.0, 300.0, 1.0
        at 480.0
        spawn post_kind, 0.0, 14.0, 300.0, 0.0
        spawn ring_kind, -9.0, 10.0, 300.0, 0.0
        at 590.0
        spawn slab_kind, 0.0, 14.0, 300.0, 8.0
        at 710.0
        spawn shaker_kind, -7.0, 0.0, 300.0, 0.0
        spawn shaker_kind, 7.0, 0.0, 300.0, 0.0
        spawn ring_kind, 0.0, 18.0, 300.0, 0.0
        at 840.0
        spawn post_kind, 0.0, 14.0, 300.0, 9.0
        at 950.0
        spawn slab_kind, 0.0, 3.0, 300.0, 0.0
        spawn slab_kind, 0.0, 25.0, 300.0, 0.0
        spawn crate_kind, 0.0, 14.0, 300.0, 0.0
        at 1060.0
        spawn twist_kind, -6.0, 16.0, 300.0, 3.0
        spawn twist_kind, 6.0, 10.0, 300.0, 3.0
        at 1180.0
        spawn post_kind, -10.0, 14.0, 300.0, 4.0
        spawn post_kind, 10.0, 14.0, 300.0, 4.0
        spawn ring_kind, 0.0, 14.0, 300.0, 0.0
        at 1290.0
        spawn slab_kind, 0.0, 14.0, 300.0, 9.0
        at 1390.0
        spawn post_kind, 0.0, 14.0, 300.0, 9.0
        at 1500.0
        spawn cracker_kind, 0.0, 14.0, 300.0, 0.5
        spawn cracker_kind, -7.0, 10.0, 300.0, 0.5
        spawn cracker_kind, 7.0, 18.0, 300.0, 0.5
        at 1640.0
        spawn slab_kind, 0.0, 3.0, 300.0, 0.0
        spawn post_kind, 9.0, 14.0, 300.0, 0.0
        spawn crate_kind, -7.0, 16.0, 300.0, 0.0
        at 1760.0
        spawn ring_kind, 0.0, 14.0, 300.0, 0.0
        clear
        after 200
        say_on_radio WHO_DRAIN, @drain
        spawn drain_kind, 0.0, 14.0, 260.0
        after 60
        clear
        after 40
        say_on_radio WHO_PIP, @won
        after 170
        win_mission

@under: .byte "BE CAREFUL DOWN THERE!", 0
@drain: .byte "ALL THAT LOVELY WATER, AND", 10
        .byte "WE KEEP ONLY THE SALT.", 10
        .byte "NOW IT IS YOUR TURN.", 0
@won:   .byte "THE LAKE IS RISING! GET", 10
        .byte "OUT OF THERE!", 0
