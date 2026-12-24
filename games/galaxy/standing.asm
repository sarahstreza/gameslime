; What each faction thinks of the player, from -100 to 100. Everyone sees it in words only.

STANDING_MOST    = 100
HATED            = -60                ; from here down, a faction sends hunters
UNWELCOME        = -30                ; its patrols attack, and its ports refuse the player
WATCHED          = -10
KNOWN            = 10
TRUSTED          = 30
ADORED           = 60
SKIMMERS_START   = -50
SKIMMERS_MOST    = 0                  ; they may stop shooting, but like nobody
FIRST_SHOT       = -3                 ; at someone who was not fighting
FIRST_SHOT_CIVIL = -1
KILLS_MOST       = 20                 ; as far as shooting someone's enemies can please them

; In: r0 = side. Out: r0 = what they think of the player. Independents have no opinion: 0.
standing_of:
        ext  w0, r0
        addw w0, #pilot + PILOT_STANDING
        ld   r0, [w0]
        ret

; In: r0 = side. Out: "less or equal, signed" if they fight the player on sight.
hates_player:
        call standing_of
        cmp  r0, #UNWELCOME
        ret

; Change what a side thinks. In: r0 = side, r1 = by how much.
change_standing:
        test r0, r0
        jeq  @done
        pushw w2
        mov  r4, r0
        mov  r5, r1
        ext  w0, r0
        addw w0, #pilot + PILOT_STANDING
        movw w1, w0
        exts w0, r5
        ld   r5, [w1]
        pushw w1
        exts w1, r5
        addw w0, w1                   ; the sum may not fit in 8 bits
        popw w1
        mov  r5, #STANDING_MOST
        cmp  r4, #SIDE_SKIMMER
        jne  @most
        mov  r5, #SKIMMERS_MOST
@most:  test r1, r1
        jlts @low
        cmp  r0, r5
        jleu @set
        mov  r0, r5
        jmp  @set
@low:   cmpw w0, #-STANDING_MOST
        jges @set
        mov  r0, #-STANDING_MOST
@set:   st   [w1], r0
        popw w2
@done:  ret

; For each side that loses a ship to the player: how that changes the opinions of the Accord, the
; Unset, the Bloom and the Skimmers.
kill_changes:
        .byte -3, 0, 0, 0             ; independent
        .byte -8, 2, 0, 1             ; Accord
        .byte 2, -8, 0, 0             ; Unset
        .byte 0, 0, -8, 0             ; Bloom
        .byte 1, 1, 1, -2             ; Skimmers

; The player destroyed a ship. In: r0 = its side.
judge_kill:
        pushw w2
        pushw w3
        ext  w2, r0
        shlw w2, #2
        addw w2, #kill_changes
        mov  r6, #SIDE_ACCORD
@next:  ld   r7, [w2]
        test r7, r7
        jeq  @same
        jlts @change
        mov  r0, r6
        call standing_of
        cmp  r0, #KILLS_MOST
        jges @same
@change:
        mov  r0, r6
        mov  r1, r7
        call change_standing
@same:  addw w2, #1
        add  r6, #1
        cmp  r6, #SIDE_SKIMMER + 1
        jne  @next
        popw w3
        popw w2
        ret
