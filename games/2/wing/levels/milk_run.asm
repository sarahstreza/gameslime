; Mission 4: Milk Run. An open map in space, where four tankers fly in a circle. The last fight is a duel.

milk_run:
        .long @name, @brief, @script, milk_song, milky_sky, milky_around, @lights
        .float 280.0, 470.0           ; where the haze starts, and where it hides everything
        .word rgb(40, 56, 108), 0
        .float 0.7, 0.5, 1.0          ; the sun
        .float 900.0, -90.0, 150.0    ; how far the map goes, and how low and high the ship can fly
        .word LAND_NONE, 1            ; space, and free flight
        .long lake_art, 0, space_mesh

@name:  .byte "MILK RUN", 0
@brief: .byte "THE SALT STEALS THE MILKY WAY,", 10
        .byte "ONE TANKER AT A TIME. BREAK", 10
        .byte "ALL FOUR.", 0

@lights:
        .word LIGHT_BASE, rgb(84, 96, 132)
        .float 0.0, 0.0, 0.0, 0.0
        .word LIGHT_SUN, rgb(180, 176, 164)
        .float -0.6, 0.65, 0.4, 0.0
        .word LIGHT_SUN, rgb(28, 48, 88)
        .float 0.8, -0.4, -0.3, 0.0

@script:
        place carrier_kind, 0.0, 44.0, -120.0
        place tanker_kind, -0.0, 30.0, 347.7, 0.25
        place tanker_kind, 238.0, 20.0, 253.5, 0.37
        place tanker_kind, 347.0, 45.0, 21.8, 0.49
        place tanker_kind, 267.9, 10.0, -221.6, 0.61
        place boulder_kind, -90.0, 20.0, 190.0
        place cookie_kind, 130.0, 50.0, 230.0
        place boulder_kind, 210.0, -10.0, -160.0
        place cookie_kind, -230.0, 30.0, -60.0
        place boulder_kind, -150.0, 60.0, -330.0
        place cookie_kind, 60.0, -30.0, -420.0
        place boulder_kind, 470.0, 40.0, 120.0
        place cookie_kind, -520.0, 10.0, 250.0
        place boulder_kind, 60.0, 70.0, 560.0
        place cookie_kind, -60.0, -40.0, 90.0
        say_on_radio WHO_MAMA, @hello
        after 330
        say_on_radio WHO_PIP, @sky
        place hunter_kind, -140.0, 40.0, 430.0, 1.2
        place hunter_kind, 140.0, 30.0, 430.0, 1.2
        goals_left 3
        after 60
        say_on_radio WHO_PIP, @spill
        after 200
        say_on_radio WHO_DOLLOP, @crying
        place hunter_kind, 0.0, 60.0, 0.0, 1.3
        place hunter_kind, 50.0, 40.0, 0.0, 1.3
        place ace_kind, -50.0, 60.0, 0.0, 1.15
        goals_left 2
        after 90
        say_on_radio WHO_MAMA, @half
        place hunter_kind, 300.0, 40.0, 0.0, 1.3
        place hunter_kind, -300.0, 20.0, 0.0, 1.3
        place ace_kind, 0.0, 50.0, 300.0, 1.2
        place ace_kind, 0.0, 20.0, -300.0, 1.2
        goals_left 1
        after 60
        say_on_radio WHO_DOLLOP, @one
        place hunter_kind, 0.0, 60.0, 0.0, 1.35
        place ace_kind, 200.0, 40.0, -200.0, 1.25
        place ace_kind, -200.0, 50.0, 200.0, 1.25
        goals_left 0
        after 60
        say_on_radio WHO_PIP, @all
        clear
        after 120
        play_song mill_song
        say_on_radio WHO_BARON, @baron
        after 200
        place baron_kind, 0.0, 50.0, 0.0, 1.4
        after 60
        say_on_radio WHO_MAMA, @duel
        clear
        after 60
        say_on_radio WHO_BARON, @lost
        after 220
        say_on_radio WHO_MAMA, @won
        after 200
        win_mission

@hello: .byte "FOUR TANKERS, DEARS, AND THEY", 10
        .byte "FLY IN A CIRCLE. FOLLOW THE", 10
        .byte "GOLD MARK.", 0
@sky:   .byte "THERE'S NO GROUND! THERE'S NO", 10
        .byte "GROUND ANYWHERE!", 0
@spill: .byte "IT'S GOING EVERYWHERE!", 0
@crying:.byte "NO USE CRYING OVER IT.", 0
@half:  .byte "HALF OF THEM. THE PANTRY IS", 10
        .byte "WHERE YOU LEFT IT, IF YOU NEED", 10
        .byte "MISSILES.", 0
@one:   .byte "ONE LEFT. AND EVERY FIGHTER", 10
        .byte "THEY HAVE, BY THE LOOK OF IT.", 0
@all:   .byte "THAT'S ALL OF THEM! THE STARS", 10
        .byte "ARE A BIT BRIGHTER ALREADY!", 0
@baron: .byte "SO! YOU ARE THE JAR. I AM THE", 10
        .byte "BARON VON BREZEL. NOBODY TWISTS", 10
        .byte "LIKE I DO.", 0
@duel:  .byte "HE ROLLS AWAY WHEN YOU AIM TOO", 10
        .byte "LONG. AND IF HE IS BEHIND YOU,", 10
        .byte "YOU KNOW THE TRICK.", 0
@lost:  .byte "A JAR! BEATEN BY A JAR! I WILL", 10
        .byte "REMEMBER THIS, JELLY!", 0
@won:   .byte "THERE. COME HOME, DEARS. THE", 10
        .byte "COCOA IS WARM.", 0
