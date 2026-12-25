; The two teams of a match: their clubs, what their players are good at, and who plays where.

; ---- A team in a match

T_CLUB      = 0                       ; its number
T_PLAYERS   = 4                       ; the address of its 18 player records
T_KIT       = 8                       ; and of the kit that it wears
T_PAD       = 12                      ; the port of the pad that plays it, or 0 for the console
T_WAY       = 16                      ; 1.0 if it plays to the right, else -1.0
T_LINE      = 20                      ; the offside line that its opponents make, along its way
T_FORMATION = 24
T_TACTIC    = 26                      ; from -2, all behind the ball, to 2, all to the front
T_SCORE     = 28
T_SHOTS     = 30
T_ON_TARGET = 32
T_CORNERS   = 34
T_FOULS     = 36
T_YELLOWS   = 38
T_REDS      = 40
T_BALL      = 44                      ; frames with the ball
T_PASSES    = 48
T_ARRIVED   = 50                      ; those that a teammate got
T_FIRST     = 52                      ; the person who gets to the ball first, and the second one
T_SECOND    = 54
T_CONTROL   = 56                      ; the person with the pad
T_SUBS      = 58                      ; how many were replaced
T_WISH      = 60                      ; the kick that a held button asks for, and how long it was held
T_WISH_TIME = 62
T_WISH_AGE  = 64                      ; frames since it was let go
T_LEVEL     = 66                      ; 0 to 3: how well the console plays it
T_OFFSIDES  = 68
T_SWITCH    = 70                      ; frames until the pad may move to somebody else by itself
T_PENALTIES = 72                      ; goals in a shoot-out
T_STICK_X   = 76                      ; where the stick points on the pitch, and how far it is pushed: 0 to 1
T_STICK_Z   = 80
T_PUSH      = 84
T_RUSH      = 88                      ; 1 while the pad sends the keeper out
T_SIZE      = 128
        .var teams, 2 * T_SIZE

; ---- Everybody in the squad, during a match

SQUAD_GOALS  = 0
SQUAD_CARDS  = 1
SQUAD_STATE  = 2                      ; one of these
SQUAD_BREATH = 4
SQUAD_MINUTE = 6                      ; when the last goal was
SQUAD_SIZE   = 8
ON_BENCH = 0
ON_PITCH = 1
GONE     = 2                          ; replaced or sent off
        .var squads, 2 * CLUB_PLAYERS * SQUAD_SIZE

; ---- How well the console plays

EVEN_LEVEL = 2
level_speeds: .float 0.89, 0.92, 0.98, 1.02       ; how fast they run
level_aims:   .float 2.0, 1.7, 1.1, 0.8         ; how far off their shots are
level_tries:  .float 0.6, 0.7, 1.3, 1.4         ; how often they shoot
level_sees:   .word 8, 8, 4, 2                   ; how many points of a pass's path go by until they see it

        ; One of these numbers for the team of p7. `half` is the address pair, which may be \to itself.
        .macro level_number to, list, half
        push r0
        ldw  r0, [p7 + P_TEAM]
        and  r0, #1
        record \half, r0, 7, teams
        ldw  r0, [\half + T_LEVEL]
        shl  r0, #2
        ext  \half, r0
        addp \half, #\list
        ldp  \to, [\half]
        pop  r0
        .endm

; ---- A player's record, 8 bytes

PLAYER_NAME      = 0                  ; the number of the family name
PLAYER_FIRST     = 1                  ; the first letter in bits 0 to 4, the list of names in bits 5 to 7
PLAYER_LOOK      = 2                  ; the skin in bits 0 and 1, the hair in bits 2 to 4
PLAYER_AGE       = 3
PLAYER_KIND      = 4                  ; the style in bits 0 to 2, the position in bits 4 and 5
PLAYER_OVERALL   = 5
PLAYER_POTENTIAL = 6
PLAYER_FORM      = 7                  ; 0, unless a manager has to do without them: see manager.asm
PLAYER_SIZE      = 8

IS_KEEPER   = 0
IS_DEFENDER = 1
IS_MIDDLE   = 2
IS_FORWARD  = 3
position_names: .long name_keeper, name_defender, name_middle, name_forward
name_keeper:   .byte "GK", 0
name_defender: .byte "DF", 0
name_middle:   .byte "MF", 0
name_forward:  .byte "FW", 0

STATS = 6
stat_names: .long stat_pace, stat_shoot, stat_pass, stat_dribble, stat_defend, stat_strength
stat_pace:     .byte "PACE", 0
stat_shoot:    .byte "SHOOT", 0
stat_pass:     .byte "PASS", 0
stat_dribble:  .byte "DRIBBLE", 0
stat_defend:   .byte "DEFEND", 0
stat_strength: .byte "STRENGTH", 0

; What a player is good at is their overall number and these: by position, then by style.
position_stats:
        .word -25, -50, -20, -35, -40, 0
        .word -4, -28, -9, -13, 4, 4
        .word 0, -8, 4, 2, -8, -4
        .word 4, 4, -8, 4, -38, -2
style_stats:
        .word 0, 0, 0, 0, 0, 0
        .word 10, -2, -3, 3, -3, -5   ; fast
        .word 0, 8, -4, 0, -4, 0      ; a finisher
        .word -5, 1, 8, 1, -2, -3     ; a passer
        .word 4, 0, 0, 8, -6, -6      ; a dribbler
        .word -3, -6, 0, -4, 6, 4     ; a tackler
        .word -6, 2, -3, -5, 3, 10    ; strong
        .word 2, -1, 2, 0, 2, 2       ; never tired

        .var stats, STATS * 2

; Work out the six numbers of a player. In: p0 = their record. Out: `stats`. Changes p0 to p3.
find_stats:
        ldb  r4, [p0 + PLAYER_KIND]
        ldb  r5, [p0 + PLAYER_OVERALL]
        mov  r6, r4
        and  r6, #7
        mov  r7, #STATS * 2
        mul  p0, r6, r7
        addp p0, #style_stats
        shr  r4, #4
        and  r4, #3
        mul  p1, r4, r7
        addp p1, #position_stats
        movp p3, #stats
@next:  ldw  r4, [p0]
        push r0
        ldw  r0, [p1]
        add  r4, r0
        pop  r0
        add  r4, r5
        limit_word r4, 5, 99
        stw  [p3], r4
        addp p0, #2
        addp p1, #2
        addp p3, #2
        cmpp p3, #stats + STATS * 2
        jne  @next
        ret

; The address of a player's record. In: p6 = the team, r0 = the place in the squad. Out: p0. Changes p1.
        .macro player_record
        ext  p0, r0
        shlp p0, #3
        ldp  p1, [p6 + T_PLAYERS]
        addp p0, p1
        .endm

; ---- Formations

ROLE_KEEPER  = 0
ROLE_BACK    = 1                      ; in the middle of the defense
ROLE_FLANK   = 2                      ; at its side
ROLE_MIDDLE  = 3
ROLE_WIDE    = 4                      ; a midfielder or forward at the side
ROLE_STRIKER = 5

FORMATIONS = 6
formation_names: .long formation_442, formation_433, formation_4231, formation_352, formation_451, formation_532
formation_442:  .byte "4-4-2", 0
formation_433:  .byte "4-3-3", 0
formation_4231: .byte "4-2-3-1", 0
formation_352:  .byte "3-5-2", 0
formation_451:  .byte "4-5-1", 0
formation_532:  .byte "5-3-2", 0

; How many defenders, midfielders and forwards each needs.
formation_counts:
        .word 4, 4, 2, 4, 3, 3, 4, 4, 2, 3, 5, 2, 4, 5, 1, 5, 3, 2

; Ten players each: how far to the front, how far to the left, both in hundredths, and the role. -100 is the
; line of the defense and 100 that of the strikers.
FORMATION_BYTES = 10 * 6
formations:
        .word -85, -88, ROLE_FLANK, -100, -30, ROLE_BACK, -100, 30, ROLE_BACK, -85, 88, ROLE_FLANK
        .word 5, -88, ROLE_WIDE, -28, -26, ROLE_MIDDLE, -12, 26, ROLE_MIDDLE, 5, 88, ROLE_WIDE
        .word 80, -22, ROLE_STRIKER, 95, 24, ROLE_STRIKER

        .word -82, -88, ROLE_FLANK, -100, -30, ROLE_BACK, -100, 30, ROLE_BACK, -82, 88, ROLE_FLANK
        .word -10, -45, ROLE_MIDDLE, -42, 0, ROLE_MIDDLE, -2, 45, ROLE_MIDDLE
        .word 74, -84, ROLE_WIDE, 96, 0, ROLE_STRIKER, 74, 84, ROLE_WIDE

        .word -85, -88, ROLE_FLANK, -100, -30, ROLE_BACK, -100, 30, ROLE_BACK, -85, 88, ROLE_FLANK
        .word -42, -26, ROLE_MIDDLE, -42, 26, ROLE_MIDDLE, 38, -84, ROLE_WIDE, 38, 84, ROLE_WIDE
        .word 42, 0, ROLE_MIDDLE, 95, 0, ROLE_STRIKER

        .word -96, -52, ROLE_BACK, -100, 0, ROLE_BACK, -96, 52, ROLE_BACK
        .word -8, -94, ROLE_WIDE, -20, -36, ROLE_MIDDLE, -45, 0, ROLE_MIDDLE, -20, 36, ROLE_MIDDLE, -8, 94, ROLE_WIDE
        .word 82, -24, ROLE_STRIKER, 95, 24, ROLE_STRIKER

        .word -88, -88, ROLE_FLANK, -100, -30, ROLE_BACK, -100, 30, ROLE_BACK, -88, 88, ROLE_FLANK
        .word 8, -88, ROLE_WIDE, -25, -42, ROLE_MIDDLE, -48, 0, ROLE_MIDDLE, -5, 42, ROLE_MIDDLE, 8, 88, ROLE_WIDE
        .word 92, 0, ROLE_STRIKER

        .word -72, -94, ROLE_FLANK, -98, -46, ROLE_BACK, -102, 0, ROLE_BACK, -98, 46, ROLE_BACK, -72, 94, ROLE_FLANK
        .word -14, -46, ROLE_MIDDLE, -40, 0, ROLE_MIDDLE, -14, 46, ROLE_MIDDLE
        .word 80, -22, ROLE_STRIKER, 95, 24, ROLE_STRIKER

; ---- Before a match

        .var chosen, CLUB_PLAYERS     ; who is in the team already, a byte each

; The best player of a position who is not chosen yet, or of any position if there is none.
; In: p6 = the team, r8 = the position. Out: r0 = the place in the squad, which counts as chosen now.
choose_best:
        mov  r9, #0                   ; the best number, and whose it is
        mov  r10, #0
        mov  r11, #0
@next:  ext  p1, r11
        addp p1, #chosen
        ldb  r2, [p1]
        test r2, r2
        jne  @skip
        mov  r0, r11
        player_record
        ldb  r2, [p0 + PLAYER_FORM]
        test r2, r2
        jne  @skip                    ; hurt or banned
        ldb  r2, [p0 + PLAYER_KIND]
        shr  r2, #4
        and  r2, #3
        ldb  r3, [p0 + PLAYER_OVERALL]
        add  r3, #1
        cmp  r2, r8
        jne  @other
        add  r3, #100
        jmp  @rate
@other: ; Nobody but a keeper is any good in the goal, or a keeper anywhere else.
        cmp  r2, #IS_KEEPER
        jeq  @worse
        cmp  r8, #IS_KEEPER
        jne  @rate
@worse: mov  r3, #1
@rate:  cmp  r3, r9
        jleu @skip
        mov  r9, r3
        mov  r10, r11
@skip:  add  r11, #1
        cmp  r11, #CLUB_PLAYERS
        jne  @next
        ext  p0, r10
        addp p0, #chosen
        mov  r2, #1
        stb  [p0], r2
        mov  r0, r10
        ret

        .var lineups, 2 * CLUB_PLAYERS * 2 ; for each place in the team, then on the bench: the place in the squad

; Pick the best eleven for the formation of a team, and the bench. In: r0 = the team's number.
pick_team:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        record p6, r0, 7, teams
        mov  r1, #CLUB_PLAYERS * 2
        mul  p7, r0, r1
        addp p7, #lineups
        fill_bytes 0, chosen, CLUB_PLAYERS
        mov  r8, #IS_KEEPER
        call choose_best
        stw  [p7], r0
        addp p7, #2
        ldw  r0, [p6 + T_FORMATION]
        mov  r1, #6
        mul  p1, r0, r1
        addp p1, #formation_counts
@position:
        add  r8, #1
        ldw  r4, [p1]
@another:
        push r4
        pushp p1
        call choose_best
        popp p1
        pop  r4
        stw  [p7], r0
        addp p7, #2
        sub  r4, #1
        jne  @another
        addp p1, #2
        cmp  r8, #IS_FORWARD
        jne  @position
        ; Everybody else, in order.
        movp p1, #chosen
@rest:  ldb  r0, [p1]
        test r0, r0
        jne  @taken
        movp p0, p1
        subp p0, #chosen
        stw  [p7], r0
        addp p7, #2
@taken: addp p1, #1
        cmpp p1, #chosen + CLUB_PLAYERS
        jne  @rest
        popp p7
        popp p6
        popp p5
        popp p4
        ret

SLOWEST = 7.0                         ; the top speed of somebody with a pace of 0, and what 99 adds
FASTER  = 2.5

; Send a player onto the pitch. In: p7 = the person, whose team and slot are set, r0 = the place in the
; squad. Changes everything but p7.
send_player:
        stw  [p7 + P_SQUAD], r0
        ldw  r1, [p7 + P_TEAM]
        record p6, r1, 7, teams
        push r0
        player_record
        movp p5, p0
        call find_stats
        copy_bytes stats, stat_copy, STATS * 2
        ldp  p0, [stat_copy]
        stp  [p7 + P_PACE], p0
        ldp  p1, [stat_copy + 4]
        stp  [p7 + P_PASS], p1
        ldp  p1, [stat_copy + 8]
        stp  [p7 + P_DEFEND], p1
        ext  p0, r0
        itof p0, p0
        mulf p0, #FASTER / 99.0
        addf p0, #SLOWEST
        level_number p1, level_speeds, p1
        mulf p0, p1
        stp  [p7 + P_TOP], p0
        pop  r0
        mov  r1, r0
        add  r1, #1
        stw  [p7 + P_SHIRT], r1
        call squad_entry
        ldw  r2, [p0 + SQUAD_BREATH]
        stw  [p7 + P_BREATH], r2
        mov  r2, #ON_PITCH
        stb  [p0 + SQUAD_STATE], r2
        ldb  r2, [p0 + SQUAD_CARDS]
        stw  [p7 + P_CARDS], r2
        mov  r2, #0
        stw  [p7 + P_FLAGS], r2
        stw  [p7 + P_KICK], r2
        stw  [p7 + P_WAIT], r2
        stw  [p7 + P_RUN], r2
        ; One in four has a better left foot.
        ldb  r2, [p5 + PLAYER_NAME]
        and  r2, #3
        jne  @right
        mov  r2, #FLAG_LEFT
        stw  [p7 + P_FLAGS], r2
@right: ; The look: skin and hair, and shoes by the name.
        ldb  r1, [p5 + PLAYER_NAME]
        ldb  r11, [p5 + PLAYER_LOOK]
        and  r11, #31
        shl  r1, #5
        and  r1, #$E0
        or   r11, r1
        ldw  r1, [p7 + P_SLOT]
        test r1, r1
        jeq  @keeper
        ldp  p4, [p6 + T_KIT]
        ldw  r10, [p7 + P_TEAM]
        add  r10, #SHIRT_PALETTE
        mov  r12, #0
        jmp  dress
@keeper:
        ldw  r10, [p7 + P_TEAM]
        mov  r0, #KIT_SIZE
        mul  p4, r10, r0
        addp p4, #keeper_kits
        add  r10, #SHIRT_PALETTE + 2
        mov  r12, #1
        jmp  dress
        .var stat_copy, STATS * 2
        .var keeper_kits, 2 * KIT_SIZE

; In: p7 = the person. Out: p0 = their entry in `squads`.
squad_entry:
        ldw  r0, [p7 + P_TEAM]
        mov  r1, #CLUB_PLAYERS
        mul  p0, r0, r1
        ldw  r1, [p7 + P_SQUAD]
        add  r0, r1
        ext  p0, r0
        shlp p0, #3
        addp p0, #squads
        ret

; Give everybody of a team their place in the formation. In: r0 = the team's number. Changes p0 to p3.
take_places:
        pushp p7
        pushp p6
        record p6, r0, 7, teams
        mov  r1, #SIDE
        mul  p1, r0, r1
        add  r2, #1
        record p7, r2, 7, people      ; the one after the keeper
        ldw  r0, [p6 + T_FORMATION]
        mov  r1, #FORMATION_BYTES
        mul  p3, r0, r1
        addp p3, #formations
        mov  r4, #10
@next:
        .macro read_place from, to
        ldw  r0, [p3 + \from]
        exts p0, r0
        itof p0, p0
        divf p0, #100
        stp  [p7 + \to], p0
        .endm
        read_place 0, P_HOME_X
        read_place 2, P_HOME_Z
        ldw  r0, [p3 + 4]
        stw  [p7 + P_ROLE], r0
        addp p3, #6
        addp p7, #PERSON_SIZE
        sub  r4, #1
        jne  @next
        popp p6
        popp p7
        ret

; ---- Kits

; How different two colors are. In: r0 and r1. Out: r0 = 0 to 93. Changes r1 to r5.
color_distance:
        mov  r4, #0
        mov  r5, #3
@next:  mov  r2, r0
        and  r2, #31
        mov  r3, r1
        and  r3, #31
        sub  r2, r3
        jges @more
        neg  r2
@more:  add  r4, r2
        shr  r0, #5
        shr  r1, #5
        sub  r5, #1
        jne  @next
        mov  r0, r4
        ret

; What the guests, the keepers and the referees wear, so that nobody looks like anybody else.
ENOUGH = 24                           ; so different two colors have to be
choose_kits:
        pushp p4
        pushp p5
        pushp p6
        ldw  r0, [teams + T_CLUB]
        mov  r1, #CLUB_SIZE
        mul  p5, r0, r1
        addp p5, #clubs + CLUB_HOME
        stp  [teams + T_KIT], p5
        ldw  r0, [teams + T_SIZE + T_CLUB]
        mov  r1, #CLUB_SIZE
        mul  p6, r0, r1
        addp p6, #clubs + CLUB_HOME
        ldw  r0, [p5 + KIT_FIRST]
        ldw  r1, [p6 + KIT_FIRST]
        call color_distance
        cmp  r0, #ENOUGH
        jgeu @apart
        ; The away kit, if that is any better.
        mov  r8, r0
        ldw  r0, [p5 + KIT_FIRST]
        ldw  r1, [p6 + CLUB_AWAY - CLUB_HOME + KIT_FIRST]
        call color_distance
        cmp  r0, r8
        jleu @apart
        addp p6, #CLUB_AWAY - CLUB_HOME
@apart: stp  [teams + T_SIZE + T_KIT], p6
        ; Each keeper gets the first of some colors that is unlike both shirts and the other keeper's.
        movp p4, #keeper_kits
@keeper:
        movp p3, #keeper_colors
@color: ldw  r0, [p3]
        stw  [kit_color], r0
        ldw  r1, [p5 + KIT_FIRST]
        call @unlike
        ldw  r1, [p6 + KIT_FIRST]
        call @unlike
        cmpp p4, #keeper_kits
        jeq  @take
        ldw  r1, [keeper_kits + KIT_FIRST]
        call @unlike
@take:  ldw  r0, [kit_color]
        stw  [p4 + KIT_FIRST], r0
        stw  [p4 + KIT_SECOND], r0
        stw  [p4 + KIT_SHORTS], r0
        stw  [p4 + KIT_SOCKS], r0
        stw  [p4 + KIT_SLEEVE], r0
        mov  r0, #PATTERN_PLAIN
        stw  [p4 + KIT_PATTERN], r0
        ldw  r0, [p3 + 2]
        stw  [p4 + KIT_INK], r0
        addp p4, #KIT_SIZE
        cmpp p4, #keeper_kits + 2 * KIT_SIZE
        jne  @keeper
        ; Then the palettes.
        movp p4, p5
        mov  r0, #SHIRT_PALETTE
        call set_shirt_colors
        movp p4, p6
        mov  r0, #SHIRT_PALETTE + 1
        call set_shirt_colors
        movp p4, #keeper_kits
        mov  r0, #SHIRT_PALETTE + 2
        call set_shirt_colors
        movp p4, #keeper_kits + KIT_SIZE
        mov  r0, #SHIRT_PALETTE + 3
        call set_shirt_colors
        ; Referees are in black, or in yellow against somebody dark.
        movp p4, #referee_kits
        mov  r0, #rgb(24, 24, 32)
        ldw  r1, [p5 + KIT_FIRST]
        call color_distance
        cmp  r0, #ENOUGH
        jltu @yellow
        mov  r0, #rgb(24, 24, 32)
        ldw  r1, [p6 + KIT_FIRST]
        call color_distance
        cmp  r0, #ENOUGH
        jgeu @black
@yellow:
        movp p4, #referee_kits + KIT_SIZE
@black: stp  [referee_kit], p4
        mov  r0, #SHIRT_PALETTE + 4
        call set_shirt_colors
        popp p6
        popp p5
        popp p4
        ret
; Go on to the next color if this one is like r1.
@unlike:
        ldw  r0, [kit_color]
        push r4
        pushp p3
        call color_distance
        popp p3
        pop  r4
        cmp  r0, #ENOUGH
        jgeu @fine
        ldp  p0, [p3 + 4]             ; is there another one?
        test r0, r0
        jeq  @fine
        addp p3, #4
        popp p0                       ; not back to where it came from
        jmp  @color
@fine:  ret
        .var referee_kit, 4
        .var kit_color, 2
keeper_colors:
        .word rgb(64, 200, 88), rgb(24, 24, 40), rgb(248, 152, 40), rgb(24, 24, 40), rgb(176, 96, 216), rgb(248, 248, 248)
        .word rgb(64, 208, 224), rgb(24, 24, 40), rgb(244, 224, 56), rgb(24, 24, 40), rgb(150, 154, 164), rgb(24, 24, 40), 0, 0
referee_kits:
        .word rgb(24, 24, 32), rgb(24, 24, 32), PATTERN_PLAIN, rgb(24, 24, 32), rgb(24, 24, 32), rgb(24, 24, 32), rgb(240, 240, 240)
        .word rgb(236, 224, 48), rgb(236, 224, 48), PATTERN_PLAIN, rgb(24, 24, 32), rgb(24, 24, 32), rgb(236, 224, 48), rgb(24, 24, 32)

; ---- Names

; Write a player's name to `name_text`: the first letter, a dot and the family name.
; In: p0 = their record. Out: p0 = the text, p1 = the family name in it. Changes p2 and p3.
player_name:
        ldb  r6, [p0 + PLAYER_FIRST]
        ldb  r4, [p0 + PLAYER_NAME]
        mov  r5, r6
        shr  r5, #5                   ; the list
        shl  r5, #6
        add  r4, r5
        ext  p1, r4
        shlp p1, #2
        addp p1, #family_names
        ldp  p1, [p1]
        and  r6, #31
        add  r6, #'A'
        stb  [name_text], r6
        mov  r6, #'.'
        stb  [name_text + 1], r6
        mov  r6, #' '
        stb  [name_text + 2], r6
        movp p2, #name_text + 3
@next:  ldb  r6, [p1]
        stb  [p2], r6
        addp p1, #1
        addp p2, #1
        test r6, r6
        jne  @next
        movp p0, #name_text
        movp p1, #name_text + 3
        ret
        .var name_text, 32

; The same for a person on the pitch. In: p7 = the person. Changes p2 and p3.
person_name:
        pushp p6
        ldw  r0, [p7 + P_TEAM]
        record p6, r0, 7, teams
        ldw  r0, [p7 + P_SQUAD]
        player_record
        popp p6
        jmp  player_name
