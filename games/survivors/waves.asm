; Who comes, and when. The run is cut into waves of 30 seconds.

WAVE_SECONDS = 30
HERO_SECONDS = 600                    ; the Hero comes after 10 minutes

WAVE_KINDS   = 0                      ; two kinds, equally likely
WAVE_LEAST   = 2                      ; if there are fewer foes than this, more come quickly
WAVE_PAUSE   = 3                      ; frames between newcomers otherwise
WAVE_TOUGH   = 4                      ; health, in eighths of a kind's own
WAVE_EVENT   = 5                      ; what the wave starts with
WAVE_SIZE    = 6

NOTHING      = 0                      ; the order of `events`
SURROUND     = 1                      ; a circle closes in
CHARGE       = 2                      ; lancers run across the screen
ONE_CAPTAIN  = 3                      ; big ones carry chests
ONE_WARLORD  = 4

waves:  .byte ROOKIE, ROOKIE, 20, 36, 8, NOTHING                 ; 0:00
        .byte ROOKIE, THIEF, 40, 30, 8, NOTHING
        .byte ROOKIE, THIEF, 60, 26, 9, ONE_CAPTAIN              ; 1:00
        .byte ROOKIE, FIGHTER, 75, 24, 10, SURROUND
        .byte THIEF, FIGHTER, 90, 22, 11, ONE_CAPTAIN            ; 2:00
        .byte ROOKIE, MAGE, 105, 18, 13, CHARGE
        .byte FIGHTER, MAGE, 110, 16, 15, ONE_CAPTAIN            ; 3:00
        .byte THIEF, THIEF, 125, 10, 18, SURROUND
        .byte KNIGHT, FIGHTER, 115, 14, 20, ONE_CAPTAIN          ; 4:00
        .byte MAGE, KNIGHT, 120, 14, 23, CHARGE
        .byte VETERAN, VETERAN, 125, 12, 27, ONE_WARLORD         ; 5:00
        .byte NINJA, THIEF, 130, 10, 31, SURROUND
        .byte KNIGHT, VETERAN, 130, 10, 36, ONE_CAPTAIN          ; 6:00
        .byte NINJA, MAGE, 135, 8, 41, CHARGE
        .byte VETERAN, NINJA, 135, 8, 46, ONE_WARLORD            ; 7:00
        .byte KNIGHT, KNIGHT, 140, 8, 52, SURROUND
        .byte PALADIN, NINJA, 140, 6, 58, ONE_CAPTAIN            ; 8:00
        .byte VETERAN, PALADIN, 145, 6, 65, CHARGE
        .byte PALADIN, NINJA, 145, 5, 72, ONE_WARLORD            ; 9:00
        .byte PALADIN, VETERAN, 150, 4, 80, SURROUND
hero_wave:
        .byte KNIGHT, NINJA, 14, 50, 36, NOTHING

events: .word no_event, surround, charge, one_captain, one_warlord

        .var wave, 2                  ; its line above
        .var second_frames, 1         ; frames left of this second
        .var wave_seconds, 1          ; seconds left of this wave
        .var newcomer_timer, 1

start_waves:
        movw w0, #waves
        stw  [wave], w0
        mov  r0, #8
        st   [toughness], r0
        mov  r0, #60
        st   [second_frames], r0
        mov  r0, #WAVE_SECONDS
        st   [wave_seconds], r0
        mov  r0, #1
        st   [newcomer_timer], r0
        ret

run_waves:
        pushw w2
        ld   r0, [second_frames]
        sub  r0, #1
        st   [second_frames], r0
        jne  @come
        mov  r0, #60
        st   [second_frames], r0
        ldw  w0, [seconds]
        cmpw w0, #5999                ; 99:59
        jeq  @come
        addw w0, #1
        stw  [seconds], w0
        call mend
        ldw  w0, [seconds]
        cmpw w0, #HERO_SECONDS
        jeq  @hero
        jgtu @come                    ; no more waves
        ld   r0, [wave_seconds]
        sub  r0, #1
        st   [wave_seconds], r0
        jne  @come
        mov  r0, #WAVE_SECONDS
        st   [wave_seconds], r0
        ldw  w2, [wave]
        addw w2, #WAVE_SIZE
        stw  [wave], w2
        ld   r0, [w2+WAVE_TOUGH]
        st   [toughness], r0
        ld   r0, [w2+WAVE_EVENT]
        ext  w2, r0
        shlw w2, #1
        addw w2, #events
        ldw  w2, [w2]
        call w2
        jmp  @come
@hero:  call hero_comes

@come:  ldw  w2, [wave]
        ld   r0, [newcomer_timer]
        sub  r0, #1
        st   [newcomer_timer], r0
        jne  @few
        ld   r0, [w2+WAVE_PAUSE]
        st   [newcomer_timer], r0
        jmp  @one
@few:   ld   r0, [ticks]
        test r0, #3
        jne  @done
        ld   r0, [crowd]
        ld   r1, [w2+WAVE_LEAST]
        cmp  r0, r1
        jgeu @done
@one:   ld   r0, [RANDOM]
        test r0, #1
        ld   r0, [w2+WAVE_KINDS]
        jeq  @kind
        ld   r0, [w2+WAVE_KINDS + 1]
@kind:  call add_at_edge
@done:  popw w2
        ret

; Bring someone in from just outside the screen. In: r0 = kind. Out: w0 = the foe, or 0.
add_at_edge:
        pushw w2
        mov  r4, r0
        ld   r0, [RANDOM]             ; -80 to 79 along the edge
        mov  r2, #160
        ext  w0, r0
        mod  r0, w0, r2
        sub  r0, #80
        ld   r1, [RANDOM]             ; how far out
        and  r1, #15
        add  r1, #70
        ld   r2, [RANDOM]             ; which edge
        test r2, #1
        jeq  @near
        neg  r1
@near:  test r2, #2
        jeq  @side
        mov  r5, r0
        mov  r0, r1
        mov  r1, r5
@side:  ld   r2, [slime_x + 1]
        add  r2, r0
        ld   r3, [slime_y + 1]
        add  r3, r1
        mov  r0, r4
        popw w2
        jmp  add_foe

; ---- What a wave starts with

no_event:
        ret

SURROUNDERS  = 21

surround:
        pushw w2
        mov  r4, #0
@next:  mov  r0, r4
        mov  r1, #70
        call circle_place
        ld   r2, [slime_x + 1]
        add  r2, r0
        ld   r3, [slime_y + 1]
        add  r3, r1
        ldw  w0, [wave]
        ld   r0, [w0+WAVE_KINDS]
        call add_foe
        add  r4, #3
        cmp  r4, #SURROUNDERS * 3
        jltu @next
        movw w0, #surround_text
        call say
        popw w2
        ret
surround_text: .byte "SURROUNDED!", 0

charge: pushw w2
        pushw w3
        mov  r4, #63                  ; from the left, running right
        mov  r6, #-90
        ld   r0, [RANDOM]
        test r0, #1
        jeq  @side
        mov  r4, #-63
        mov  r6, #90
@side:  mov  r7, #-60
@next:  ld   r2, [slime_x + 1]
        add  r2, r6
        ld   r0, [RANDOM]
        and  r0, #15
        add  r2, r0
        ld   r3, [slime_y + 1]
        add  r3, r7
        mov  r0, #LANCER
        call add_foe
        cmpw w0, #0
        jeq  @full
        mov  r5, #0
        stw  [w0+FOE_COURSE], w2
@full:  add  r7, #9
        test r7, r7
        jlts @next
        cmp  r7, #60
        jltu @next
        movw w0, #charge_text
        call say
        popw w3
        popw w2
        ret
charge_text: .byte "CHARGE!", 0

one_captain:
        movw w0, #captain_text
        call say
        mov  r0, #CAPTAIN
        jmp  add_at_edge
captain_text: .byte "A CAPTAIN!", 0

one_warlord:
        movw w0, #warlord_text
        call say
        mov  r0, #WARLORD
        jmp  add_at_edge
warlord_text: .byte "A WARLORD!", 0

; Everyone stands aside for the Hero, and only a few come back.
hero_comes:
        call disperse
        movw w0, #hero_wave
        stw  [wave], w0
        ld   r0, [w0+WAVE_TOUGH]
        st   [toughness], r0
        mov  r0, #180
        st   [newcomer_timer], r0
@again: mov  r0, #HERO                ; there may be no room until the crowd is gone
        call add_at_edge
        cmpw w0, #0
        jne  @here
        mov  r0, #0
        st   [foes + FOE_KIND], r0
        ld   r0, [crowd]
        sub  r0, #1
        st   [crowd], r0
        jmp  @again
@here:  ldw  w1, [w0+FOE_HEALTH]
        stw  [boss_health], w1
        shrw w1, #5
        st   [boss_unit], r2
        mov  r1, #0
        mov  r0, #HERO_CHASE
        st   [hero_mode], r0
        mov  r0, #150
        st   [hero_timer], r0
        movw w0, #hero_text
        call say
        mov  r0, #SONG_HERO
        jmp  play_song
hero_text: .byte "THE HERO!", 0
