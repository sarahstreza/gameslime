; The shipyard: trade the ship in for another.

        .var hull_choice, 1           ; the hull on show
        .var sure, 1                  ; 1 once they have asked to buy it
        .var yard_turn, 1             ; the heading of the hull on show, which turns slowly

.far enter_shipyard:
        movw w0, #@title
        call draw_shop
        mov  r0, #0
        st   [hull_choice], r0
        mov  r1, #1
        call next_hull
        call draw_hull
        retf
@title: .byte "SHIPYARD", 0

; Show the next hull for sale here. In: r1 = 1, or -1 for the one before.
next_hull:
        push r1
        call hulls_here
        pop  r1
        mov  r3, r0                   ; r3 = a bit for each
        ld   r0, [hull_choice]
@next:  add  r0, r1
        and  r0, #7                   ; there is no hull 0 or 7, so those bits are never set
        mov  r2, r3
        shr  r2, r0
        test r2, #1
        jeq  @next
        st   [hull_choice], r0
        ret

; Draw everything about the hull on show.
draw_hull:
        pushw w2
        mov  r0, #0
        st   [sure], r0
        box  0, 12, 128, 116, 0
        at   46, 18, INK_LIME
        ld   r0, [hull_choice]
        call hull_name
        call print
        at   46, 28, INK_WHITE
        call hull_cost
        movw w0, #cost
        call print_long
        movw w0, #@credits
        call print

        movw w2, #yard_stats          ; the stats, in pairs
@stat:  call draw_stat
        addw w2, #YARD_STAT_SIZE
        cmpw w2, #yard_stats + 8 * YARD_STAT_SIZE
        jne  @stat
        box  4, 88, 120, 1, COLOR_GAUGE

        ld   r0, [hull_choice]
        ld   r1, [pilot + PILOT_HULL]
        cmp  r0, r1
        jeq  @same
        at   4, 91, INK_GRAY
        movw w0, #@trade
        call print
        call trade_value
        mov  r2, #91
        mov  r3, #126
        movw w0, #cost
        call print_long_right
        jmp  @help
@same:  at   4, 91, INK_GRAY
        movw w0, #@yours
        call print
@help:  call draw_yard_help
        popw w2
        ret
@credits: .byte " cr", 0
@trade: .byte "Trade-in for yours", 0
@yours: .byte "You fly one of these.", 0

draw_yard_help:
        box  0, 117, 128, 10, 0
        at   4, 118, INK_GRAY
        ld   r2, [sure]
        movw w0, #@help
        test r2, r2
        jeq  @print
        movw w0, #@sure
@print: jmp  print
@help:  .byte KEY_LEFT, KEY_RIGHT, " More  ", KEY_OK, " Buy  ", KEY_BACK, " Leave", 0
@sure:  .byte KEY_OK, " Yes, trade  ", KEY_BACK, " No", 0

; Name, column and row of pixels, and offset in the hull's row.
YARD_STAT_SIZE = 5
yard_stats:
        .word @shield
        .byte 4, 50, STAT_SHIELD
        .word @armor
        .byte 68, 50, STAT_ARMOR
        .word @speed
        .byte 4, 59, STAT_SPEED
        .word @turning
        .byte 68, 59, STAT_TURN
        .word @cargo
        .byte 4, 68, HULL_CARGO
        .word @space
        .byte 68, 68, HULL_SPACE
        .word @jumps
        .byte 4, 77, HULL_FUEL
        .word @missiles
        .byte 68, 77, STAT_MISSILES
@shield: .byte "Shield", 0
@armor: .byte "Armor", 0
@speed: .byte "Speed", 0
@turning: .byte "Turning", 0
@cargo: .byte "Cargo", 0
@space: .byte "Space", 0
@jumps: .byte "Jumps", 0
@missiles: .byte "Missiles", 0

; Print a stat of the hull on show: lime if it beats the pilot's own hull, red if it is worse.
; In: w2 = its row in `yard_stats`.
draw_stat:
        pushw w3
        mov  r0, #INK_GRAY
        st   [ink], r0
        ld   r0, [w2+2]
        ld   r2, [w2+3]
        call set_cursor
        ldw  w0, [w2]
        call print
        ld   r0, [hull_choice]
        call @value
        mov  r6, r0
        ld   r0, [pilot + PILOT_HULL]
        call @value
        mov  r1, #INK_WHITE
        cmp  r6, r0
        jeq  @ink
        mov  r1, #INK_LIME
        jgtu @ink
        mov  r1, #INK_RED
@ink:   st   [ink], r1
        ext  w0, r6
        ld   r3, [w2+2]
        add  r3, #55
        ld   r2, [w2+3]
        call print_number_right
        popw w3
        ret
@value: call hull_row                 ; In: r0 = hull. Out: r0 = the stat
        ld   r2, [w2+4]
        ext  w1, r2
        addw w0, w1
        ld   r0, [w0]
        ret

; What the pilot's ship is worth: 3/4 of its hull's price, and half of its parts'. Out: [cost].
trade_value:
        pushw w2
        pushw w3
        ld   r0, [pilot + PILOT_HULL]
        call hull_row
        ld   r0, [w0+HULL_PRICE]
        mov  r1, #15                  ; count in 50s: 3/4 of 1,000 is 15 of them
        mul  w3, r0, r1
        mov  r4, #0
@part:  mov  r0, r4
        call part_row
        ld   r5, [w0+PART_PRICE]      ; half of 100 is 1
        ext  w0, r4
        addw w0, #pilot + PILOT_PARTS
        ld   r0, [w0]
        mul  w0, r0, r5
        addw w3, w0
        add  r4, #1
        cmp  r4, #PARTS
        jne  @part
        movw w0, w3
        mov  r2, #50
        call times
        popw w3
        popw w2
        ret

.far run_shipyard:
        call show_hull
        ld   r0, [menu]
        ld   r1, [sure]
        test r1, r1
        jne  @sure
        test r0, #MENU_BACK
        jne  @leave
        mov  r1, #-1
        test r0, #MENU_LEFT
        jne  @other
        mov  r1, #1
        test r0, #MENU_RIGHT
        jne  @other
        test r0, #MENU_OK
        jeq  @done
        call can_trade
        jltu @done
        mov  r0, #1
@ask:   st   [sure], r0
        call draw_yard_help
        mov  r0, #SOUND_PICK
        call play_sound
@done:  retf
@sure:  test r0, #MENU_OK
        jne  @buy
        test r0, #MENU_BACK
        jeq  @done
        mov  r0, #0
        jmp  @ask
@other: call next_hull
        call draw_hull
        mov  r0, #SOUND_PICK
        call play_sound
        retf
@buy:   call trade_ship
        retf
@leave: call leave_shop
        retf

; Check that the pilot can have the hull on show, and complain if not. Out: C=1 if not.
can_trade:
        ld   r0, [hull_choice]
        ld   r1, [pilot + PILOT_HULL]
        cmp  r0, r1
        movw w0, #@same
        jeq  @no
        call cargo_total
        push r0
        ld   r0, [hull_choice]
        call hull_row
        ld   r1, [w0+HULL_CARGO]
        pop  r0
        cmp  r0, r1
        movw w0, #@cargo
        jgtu @no
        call trade_value              ; try it with the money, and put the money back
        call earn_cost
        call hull_cost
        call pay_cost
        jltu @poor
        call earn_cost
        call trade_value
        call pay_cost
        cmp  r0, #0                   ; C=0
        ret
@poor:  call trade_value
        call pay_cost
        movw w0, #no_credits_text
@no:    call complain
        mov  r0, #0                   ; C=1
        cmp  r0, #1
        ret
@same:  .byte "You have this ship", 0
@cargo: .byte "Your cargo will not fit", 0

; Out: [cost] = the price of the hull on show.
hull_cost:
        ld   r0, [hull_choice]
        call hull_row
        ld   r0, [w0+HULL_PRICE]
        mov  r1, #250                 ; 1,000 is 250 x 4
        mul  w0, r0, r1
        mov  r2, #4
        jmp  times

; Swap ships. can_trade has checked that it is possible. The new one comes full and whole.
trade_ship:
        call trade_value
        call earn_cost
        call hull_cost
        call pay_cost
        ld   r0, [hull_choice]
        st   [pilot + PILOT_HULL], r0
        fill_bytes 0, PARTS, to=ram(pilot + PILOT_PARTS)
        call work_out_ship
        call refill
        call save_pilot
        call draw_hull
        call update_credits
        mov  r0, #SOUND_LAND
        jmp  play_sound

; Turn the hull on show, at the top left.
show_hull:
        ld   r0, [FRAME]
        and  r0, #3
        jne  @still
        ld   r0, [yard_turn]
        add  r0, #1
        st   [yard_turn], r0
@still: ld   r0, [yard_turn]
        call heading_look
        push r1
        mov  r1, r0
        ld   r0, [hull_choice]
        call hull_image
        st   [sprites + SPRITE_IMAGE + 1], r0
        pop  r0
        mov  r1, #SPRITE_ON | SPRITE_32X32 | SPRITE_LAYER3
        mov  r2, #8
        jeq  @size
        mov  r1, #SPRITE_ON | SPRITE_16X16 | SPRITE_LAYER3
        mov  r2, #16
@size:  or   r0, r1
        st   [sprites + SPRITE_ATTR], r0
        st   [sprites + SPRITE_X], r2
        add  r2, #6
        st   [sprites + SPRITE_Y], r2
        mov  r0, #LIVERY_COLORS + SIDE_PLAYER * 8
        st   [sprites + SPRITE_COLOR], r0
        ret
