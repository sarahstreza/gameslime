; The cards: three upgrades to choose from, for each new level and each chest.
        .bank 1

MOST_KINDS   = 4                      ; of weapons, and of the others, that a slime can have at once
CARDS        = 3
FIRST_ROW    = 3                      ; of text; each card has 3 rows and a gap
LOCK_FRAMES  = 18                     ; so that a press meant for something else does not choose

        .var cards, CARDS             ; an upgrade each, or UPGRADES for a snack
        .var chosen_card, 1
        .var lock_timer, 1
        .var opening_chest, 1

names:  .word name_spit, name_droplets, name_puddle, name_spikes, name_geyser
        .word name_power, name_haste, name_wobble, name_sticky, name_heart, name_snack
name_spit:     .byte "SPIT", 0
name_droplets: .byte "DROPLETS", 0
name_puddle:   .byte "ACID PUDDLE", 0
name_spikes:   .byte "SPIKES", 0
name_geyser:   .byte "GEYSER", 0
name_power:    .byte "POWER", 0
name_haste:    .byte "HASTE", 0
name_wobble:   .byte "WOBBLE", 0
name_sticky:   .byte "STICKY", 0
name_heart:    .byte "BIG HEART", 0
name_snack:    .byte "SNACK", 0

; What each level adds, from 1 to 5. Up to 13 letters. These follow weapon_table and the lists that
; the others use.
abouts: .word spit_1, one_more, stronger, one_more, spit_5
        .word droplets_1, one_more, stronger, one_more, one_more
        .word puddle_1, wider, stronger, wider, stronger
        .word spikes_1, one_more, spikes_3, one_more, one_more
        .word geyser_1, one_more, wider, one_more, one_more
        .word stronger, stronger, stronger, stronger, stronger
        .word haste_1, haste_1, haste_1, haste_1, haste_1
        .word wobble_1, wobble_1, wobble_1, wobble_1, wobble_1
        .word sticky_1, wider, wider, wider, wider
        .word heart_1, heart_2, heart_2, heart_2, heart_2
one_more:   .byte "+1 AND FASTER", 0
stronger:   .byte "HURTS MORE", 0
wider:      .byte "REACHES MORE", 0
spit_1:     .byte "HITS NEAREST", 0
spit_5:     .byte "+1 AND PIERCE", 0
droplets_1: .byte "CIRCLE YOU", 0
puddle_1:   .byte "BURNS CLOSE", 0
spikes_1:   .byte "FLY FORWARD", 0
spikes_3:   .byte "PIERCE MORE", 0
geyser_1:   .byte "ERUPTS AFAR", 0
haste_1:    .byte "ATTACK FASTER", 0
wobble_1:   .byte "MOVE FASTER", 0
sticky_1:   .byte "PULLS GEMS", 0
heart_1:    .byte "+20 AND MENDS", 0
heart_2:    .byte "+20 AND MORE", 0
snack_about: .byte "HEALS 30", 0

level_up_text: .byte "LEVEL UP!", 0
treasure_text: .byte "TREASURE!", 0

; Deal three cards. A chest comes before a level.
.far show_cards:
        pushw w2
        ld   r0, [treasures]
        st   [opening_chest], r0
        test r0, r0
        jeq  @level
        sub  r0, #1
        st   [treasures], r0
        movw w0, #treasure_text_notes
        jmp  @deal
@level: ldw  w0, [xp]
        ldw  w1, [xp_needed]
        subw w0, w1
        stw  [xp], w0
        ld   r0, [level]              ; ever steeper, so that the last upgrades come near the end
        mov  r4, #5
        cmp  r0, #10
        jltu @steep
        mov  r4, #16
        cmp  r0, #20
        jltu @steep
        mov  r4, #45
@steep: mov  r5, #0
        addw w1, w2
        stw  [xp_needed], w1
        add  r0, #1
        cmp  r0, #100                 ; the status line has room for two digits
        jeq  @most
        st   [level], r0
@most:  movw w0, #level_up_notes
@deal:  ldw  w0, [w0]
        call start_jingle
        call deal_cards
        mov  r0, #0
        st   [chosen_card], r0
        mov  r0, #LOCK_FRAMES
        st   [lock_timer], r0
        mov  r0, #FULL_PANEL
        st   [panel], r0
        mov  r0, #STATE_CARDS
        st   [state], r0
        call draw_cards
        popw w2
        retf
treasure_text_notes: .word treasure_notes
level_up_notes:      .word level_notes

.far cards_screen:
        pushw w2
        ld   r0, [lock_timer]
        test r0, r0
        jeq  @read
        sub  r0, #1
        st   [lock_timer], r0
        jmp  @done
@read:  ld   r0, [pad_pressed]
        ld   r4, [chosen_card]
        test r0, #PAD_A
        jne  @take
        test r0, #PAD_UP
        jeq  @down
        test r4, r4
        jeq  @done
        sub  r4, #1
        jmp  @moved
@down:  test r0, #PAD_DOWN
        jeq  @done
        cmp  r4, #CARDS - 1
        jeq  @done
        add  r4, #1
@moved: st   [chosen_card], r4
        effect SOUND_TICK
        call draw_cards
        jmp  @done
@take:  ext  w0, r4
        addw w0, #cards
        ld   r0, [w0]
        call take_upgrade
        effect SOUND_SNACK
        mov  r0, #STATUS_PANEL
        st   [panel], r0
        mov  r0, #0
        st   [sprites + ICON_SPRITE * 8 + SPRITE_ATTR], r0
        st   [sprites + ICON_SPRITE * 8 + 8 + SPRITE_ATTR], r0
        st   [sprites + ICON_SPRITE * 8 + 16 + SPRITE_ATTR], r0
        call clear_text
        call draw_status
        mov  r0, #STATE_PLAY          ; which opens the next cards, if there are more to come
        st   [state], r0
@done:  popw w2
        retf

; In: r0 = the upgrade, or UPGRADES for a snack.
take_upgrade:
        cmp  r0, #UPGRADES
        jeq  @snack
        ext  w1, r0
        addw w1, #levels
        ld   r0, [w1]
        add  r0, #1
        st   [w1], r0
        cmpw w1, #levels + HEART
        jne  @done
        ld   r0, [most_health]
        add  r0, #20
        st   [most_health], r0
        mov  r0, #20
        jmp  heal
@done:  ret
@snack: mov  r0, #SNACK_HEALTH
        jmp  heal

; Pick different upgrades at random from those the slime could take. If there are not enough, the rest
; are snacks.
deal_cards:
        pushw w2
        mov  r0, #UPGRADES
        st   [cards], r0
        st   [cards + 1], r0
        st   [cards + 2], r0
        movw w2, #cards
@card:  mov  r0, #0                   ; count what could go here
        mov  r1, #255
        call find_upgrade
        test r0, r0
        jeq  @done
        mov  r2, r0
        ld   r0, [RANDOM]
        ext  w0, r0
        mod  r1, w0, r2
        call find_upgrade
        st   [w2], r1
        addw w2, #1
        cmpw w2, #cards + CARDS
        jne  @card
@done:  popw w2
        ret

; Go through the upgrades that the slime could take and that are not on a card yet.
; In: r1 = which of them to find, from 0. Out: r1 = that upgrade, r0 = how many there were up to it.
find_upgrade:
        pushw w2
        pushw w3
        mov  r7, r1
        mov  r6, #0                   ; found
        mov  r4, #0                   ; upgrade
@next:  ext  w0, r4
        addw w0, #levels
        ld   r0, [w0]
        cmp  r0, #MOST_LEVEL
        jeq  @no
        test r0, r0
        jne  @cards
        movw w0, #levels              ; a new one needs a free place among its kind
        cmp  r4, #WEAPONS
        jltu @count
        movw w0, #levels + WEAPONS
@count: mov  r2, #WEAPONS             ; there are 5 of the others too
        mov  r3, #0
@one:   ld   r5, [w0]
        test r5, r5
        jeq  @none
        add  r3, #1
@none:  addw w0, #1
        sub  r2, #1
        jne  @one
        cmp  r3, #MOST_KINDS
        jgeu @no
@cards: ld   r0, [cards]
        cmp  r0, r4
        jeq  @no
        ld   r0, [cards + 1]
        cmp  r0, r4
        jeq  @no
        ld   r0, [cards + 2]
        cmp  r0, r4
        jeq  @no
        cmp  r6, r7
        jeq  @done
        add  r6, #1
@no:    add  r4, #1
        cmp  r4, #UPGRADES
        jne  @next
@done:  mov  r0, r6
        mov  r1, r4
        popw w3
        popw w2
        ret

; ---- Drawing them

        .var fill_record, COPY_RECORD_SIZE

; Fill rows of the panel. In: r0 = first row, r1 = rows, r2 = tile.
fill_panel:
        ext  w1, r2
        stw  [fill_record + COPY_ID], w1
        mov  r2, r1
        mov  r3, #0
        stw  [fill_record + COPY_ROWS], w1
        ext  w0, r0
        shlw w0, #6
        addw w0, #PANEL_MAP
        stw  [fill_record + COPY_TO], w0
        mov  r0, #MEM_FILL_WORD
        st   [fill_record + COPY_SOURCE], r0
        mov  r0, #MEM_VIDEO
        st   [fill_record + COPY_DEST], r0
        mov  r0, #COPY_RECTANGLE
        st   [fill_record + COPY_MODE], r0
        movw w0, #32
        stw  [fill_record + COPY_COUNT], w0
        movw w0, #64
        stw  [fill_record + COPY_TO_STRIDE], w0
        movw w0, #fill_record
        stw  [COPY], w0
        ret

draw_cards:
        pushw w2
        pushw w3
        call clear_text
        mov  r0, #0
        mov  r1, #16
        mov  r2, #PANEL_BACK
        call fill_panel
        movw w0, #level_up_text
        ld   r2, [opening_chest]
        test r2, r2
        jeq  @title
        movw w0, #treasure_text
@title: at_text w1, 1, 0
        movw w2, #YELLOW
        call print_centered

        mov  r7, #0                   ; card
@card:  mov  r6, r7
        shl  r6, #2
        add  r6, #FIRST_ROW           ; its first row
        mov  r0, r6
        mov  r1, #3
        ld   r2, [chosen_card]
        cmp  r2, r7
        mov  r2, #CARD_BACK
        jne  @back
        mov  r2, #CHOSEN_BACK
@back:  call fill_panel
        ext  w0, r7
        addw w0, #cards
        ld   r5, [w0]                 ; what is on it

        ext  w0, r7                   ; its picture
        shlw w0, #3
        addw w0, #sprites + ICON_SPRITE * 8
        mov  r2, #4
        st   [w0+SPRITE_X], r2
        mov  r2, r6
        shl  r2, #3
        add  r2, #4
        st   [w0+SPRITE_Y], r2
        mov  r2, #0
        mov  r3, r5
        addw w1, #ICON_IMAGES         ; 256 bytes each
        stw  [w0+SPRITE_IMAGE], w1
        mov  r2, #SPRITE_ON | SPRITE_16X16 | SPRITE_LAYER3
        st   [w0+SPRITE_ATTR], r2

        ext  w0, r6                   ; its text starts at column 3
        shlw w0, #6
        addw w0, #text_map + 3 * 2
        push r7
        movw w3, w0
        push r5
        ext  w0, r5
        shlw w0, #1
        addw w0, #names
        ldw  w0, [w0]
        movw w1, w3
        movw w2, #YELLOW
        call print
        pop  r5
        call print_about
        pop  r7
        add  r7, #1
        cmp  r7, #CARDS
        jne  @card
        popw w3
        popw w2
        ret

; The other two rows of a card: a pip for each level, and what the next one does.
; In: r5 = the upgrade, w3 = place of its first letter.
print_about:
        pushw w2
        movw w1, w3
        addw w1, #2 * 64
        cmp  r5, #UPGRADES
        jne  @upgrade
        movw w0, #snack_about
        movw w2, #0
        call print
        popw w2
        ret
@upgrade:
        ext  w0, r5
        addw w0, #levels
        ld   r4, [w0]                 ; the level it has
        push r4
        mov  r0, r5
        shl  r0, #2
        add  r0, r5
        add  r0, r4
        ext  w0, r0
        shlw w0, #1
        addw w0, #abouts
        ldw  w0, [w0]
        movw w2, #0
        call print
        pop  r4
        movw w1, w3
        addw w1, #64
        mov  r5, #0
@pip:   mov  r0, #PIP_TILES
        cmp  r5, r4
        jltu @show
        add  r0, #1
        cmp  r5, r4
        jeq  @show
        add  r0, #1
@show:  st   [w1], r0
        addw w1, #2
        add  r5, #1
        cmp  r5, #MOST_LEVEL
        jne  @pip
        popw w2
        ret
