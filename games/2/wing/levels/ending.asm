; The way home, after the last mission.

ending_flight:
        .long 0, 0, @script, title_song, lake_sky, lake_around, @lights
        .float 230.0, 470.0           ; where the haze starts, and where it hides everything
        .word rgb(236, 248, 240), 0
        .float -0.5, 0.5, 0.8         ; the sun
        .float 30.0, 4.0, 40.0
        .word LAND_FLAT, 0            ; water, along a rail
        .long lake_art, 0, mountains_mesh

@lights:
        .word LIGHT_BASE, rgb(92, 100, 132)
        .float 0.0, 0.0, 0.0, 0.0
        .word LIGHT_SUN, rgb(176, 164, 132)
        .float -0.7, 0.6, 0.45, 0.0
        .word LIGHT_SUN, rgb(32, 40, 60)
        .float 0.8, 0.2, -0.4, 0.0

@script:
        spawn home_kind, 24.0, 34.0, 120.0, 0.0
        after 60
        say_on_radio WHO_MAMA, @lake
        after 300
        say_on_radio WHO_PIP, @toast
        after 220
        say_on_radio WHO_DOLLOP, @late
        after 220
        say_on_radio WHO_BARON, @wait
        after 330
        say_on_radio WHO_MAMA, @home
        after 300
        win_mission

@lake:  .byte "THE LAKE IS SWEET AGAIN. YOU", 10
        .byte "DID THAT, DEARS.", 0
@toast: .byte "IS IT BREAKFAST? PLEASE SAY", 10
        .byte "IT'S BREAKFAST!", 0
@late:  .byte "IT'S FOUR IN THE AFTERNOON.", 10
        .byte "WHICH IS FINE. TOAST IS TOAST.", 0
@wait:  .byte "JAR! THIS IS NOT THE END OF", 10
        .byte "BARON TWIST! BUT... IS THERE", 10
        .byte "ENOUGH FOR ONE MORE?", 0
@home:  .byte "THERE IS ALWAYS ENOUGH. COME", 10
        .byte "IN AND CLOSE THE DOOR.", 0
