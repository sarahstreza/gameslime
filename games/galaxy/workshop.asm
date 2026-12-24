; The workshop: fit parts to the ship, and take them off again for half their price.

WORKSHOP_TOP  = 15                    ; the row of the first part, in pixels
WORKSHOP_STEP = 8

        .var part_choice, 1           ; the part the cursor is on

part_names: .word @laser, @shield, @armor, @thrust, @gyro, @pod, @tank, @rack, @scanner, @hidden
@laser:   .byte "Heavy laser", 0
@shield:  .byte "Shield gel", 0
@armor:   .byte "Armor plate", 0
@thrust:  .byte "Thrusters", 0
@gyro:    .byte "Gyro", 0
@pod:     .byte "Cargo pod", 0
@tank:    .byte "Fuel tank", 0
@rack:    .byte "Missile rack", 0
@scanner: .byte "Scanner", 0
@hidden:  .byte "Hidden hold", 0

part_uses: .word @laser, @shield, @armor, @thrust, @gyro, @pod, @tank, @rack, @scanner, @hidden
@laser:   .byte "Hits twice as hard", 0
@shield:  .byte "Shield +25", 0
@armor:   .byte "Armor +30", 0
@thrust:  .byte "Faster, and quicker off", 0
@gyro:    .byte "Turns faster", 0
@pod:     .byte "Holds 8 more tons", 0
@tank:    .byte "One more jump of fuel", 0
@rack:    .byte "4 more missiles", 0
@scanner: .byte "Radar sees twice as far", 0
@hidden:  .byte "3 tons customs may miss", 0

; In: r0 = part. Out: w0 = its name, in this bank.
part_name:
        ext  w0, r0
        shlw w0, #1
        addw w0, #part_names
        ldw  w0, [w0]
        ret

.far enter_workshop:
        mov  r0, #0
        st   [part_choice], r0
        movw w0, #@title
        call draw_shop
        call draw_parts
        box  4, 97, 120, 1, COLOR_GAUGE
        call draw_part_lines
        at   4, 119, INK_GRAY
        movw w0, #@help
        call print
        mov  r0, #WORKSHOP_TOP
        call show_choice
        retf
@title: .byte "WORKSHOP", 0
@help:  .byte KEY_LEFT, " Sell   ", KEY_RIGHT, " Buy   ", KEY_BACK, " Leave", 0

draw_parts:
        pushw w2
        mov  r4, #0
@next:  mov  r0, r4
        call draw_part
        add  r4, #1
        cmp  r4, #PARTS
        jne  @next
        popw w2
        ret

; Print a line of the list. A part that is not sold here is gray, and shows what it sells for.
; In: r0 = part.
draw_part:
        pushw w2
        mov  r4, r0                   ; r4 = part, r5 = row of pixels
        mov  r1, #WORKSHOP_STEP
        mul  w0, r0, r1
        add  r0, #WORKSHOP_TOP
        mov  r5, r0
        mov  r2, r5
        call clear_row
        mov  r0, r4
        call part_sold
        mov  r1, #INK_WHITE
        jne  @ink
        mov  r1, #INK_GRAY
@ink:   st   [ink], r1
        mov  r0, #12
        mov  r2, r5
        call set_cursor
        mov  r0, r4
        call part_name
        call print
        mov  r0, r4
        call part_sold
        jeq  @have
        mov  r0, r4
        call part_price
        mov  r2, r5
        mov  r3, #126
        call print_number_right
@have:  ext  w0, r4
        addw w0, #pilot + PILOT_PARTS
        ld   r0, [w0]
        test r0, r0
        jeq  @done
        mov  r1, #INK_LIME
        st   [ink], r1
        ext  w0, r0
        mov  r2, r5
        mov  r3, #92
        call print_number_right
@done:  popw w2
        ret

; In: r0 = part. Out: Z=0 if this port sells it.
part_sold:
        push r0
        call parts_here
        pop  r2
        shrw w0, r2
        test r0, #1
        ret

; In: r0 = part. Out: w0 = its price.
part_price:
        call part_row
        ld   r0, [w0+PART_PRICE]
        mov  r1, #100
        mul  w0, r0, r1
        ret

; Below the list: what the chosen part does, and what room it needs.
draw_part_lines:
        mov  r0, #0
        st   [complained], r0
        box  0, SHOP_LINE, 128, 18, 0
        at   4, SHOP_LINE, INK_WHITE
        ld   r0, [part_choice]
        ext  w0, r0
        shlw w0, #1
        addw w0, #part_uses
        ldw  w0, [w0]
        call print
        at   4, SHOP_LINE + 9, INK_GRAY
        movw w0, #@needs
        call print
        ld   r0, [part_choice]
        call part_row
        ld   r0, [w0+PART_SPACE]
        ext  w0, r0
        call print_number
        movw w0, #@left
        call print
        ld   r0, [own + OWN_SPACE]
        ext  w0, r0
        jmp  print_number
@needs: .byte "Needs ", 0
@left:  .byte " space. Left: ", 0

.far run_workshop:
        ld   r0, [menu]
        test r0, #MENU_BACK
        jne  @leave
        test r0, #MENU_LEFT           ; one at a time: parts are dear
        jne  @sell
        test r0, #MENU_RIGHT
        jne  @buy
        ld   r0, [menu_repeat]
        ld   r1, [part_choice]
        test r0, #MENU_UP
        jeq  @down
        sub  r1, #1
        jgeu @moved
        mov  r1, #PARTS - 1
        jmp  @moved
@down:  test r0, #MENU_DOWN
        jeq  @done
        add  r1, #1
        cmp  r1, #PARTS
        jltu @moved
        mov  r1, #0
@moved: st   [part_choice], r1
        mov  r0, #WORKSHOP_STEP
        mul  w0, r0, r1
        add  r0, #WORKSHOP_TOP
        call show_choice
        call draw_part_lines
        mov  r0, #SOUND_PICK
        call play_sound
@done:  retf
@leave: call leave_shop
        retf
@buy:   call buy_part
        retf
@sell:  call sell_part
        retf

buy_part:
        pushw w2
        ld   r0, [part_choice]
        call part_sold
        movw w0, #@unsold
        jeq  @no
        ld   r0, [part_choice]
        call part_row
        movw w2, w0                   ; w2 = its row
        ld   r0, [part_choice]
        cmp  r0, #PART_LASER
        jne  @count
        ld   r0, [own + STAT_LASER]   ; from the hull, or bought before
        cmp  r0, #WEAPON_LASER
        movw w0, #@heavy
        jne  @no
@count: call part_count
        ld   r1, [w2+PART_MOST]
        cmp  r0, r1
        movw w0, #@most
        jgeu @no
        ld   r0, [own + OWN_SPACE]
        ld   r1, [w2+PART_SPACE]
        cmp  r0, r1
        movw w0, #@space
        jltu @no
        ld   r0, [part_choice]
        call part_price
        call pay
        movw w0, #no_credits_text
        jltu @no
        mov  r2, #1
        call change_part
        popw w2
        mov  r0, #SOUND_BUY
        jmp  play_sound
@no:    popw w2
        jmp  complain
@unsold: .byte "Not sold here", 0
@heavy:  .byte "This ship has one", 0
@most:   .byte "No more will fit", 0
@space:  .byte "Not enough space", 0

sell_part:
        call part_count
        test r0, r0
        movw w0, #@none
        jeq  complain
        ld   r0, [part_choice]
        call part_row
        ld   r1, [w0+PART_STAT]
        cmp  r1, #OWN_CARGO
        jne  @sell
        ld   r0, [w0+PART_ADDS]       ; what is in there must fit elsewhere
        ld   r1, [own + OWN_CARGO]
        sub  r1, r0
        push r1
        call cargo_total
        pop  r1
        cmp  r1, r0
        movw w0, #@cargo
        jltu complain
@sell:  mov  r2, #-1
        call change_part
        ld   r0, [part_choice]
        call part_price
        shrw w0, #1
        call add_credits
        call update_credits
        mov  r0, #SOUND_SELL
        jmp  play_sound
@none:  .byte "You have none to sell", 0
@cargo: .byte "There is cargo in it", 0

; Out: r0 = how many of the chosen part the ship has.
part_count:
        ld   r0, [part_choice]
        ext  w0, r0
        addw w0, #pilot + PILOT_PARTS
        ld   r0, [w0]
        ret

; Fit one of the chosen part or take one off, and show it. A sound hull stays sound with a new
; plate, but tanks and racks come empty. In: r2 = 1 or -1.
change_part:
        pushw w2
        ld   r0, [part_choice]
        ext  w0, r0
        addw w0, #pilot + PILOT_PARTS
        ld   r3, [w0]
        add  r3, r2
        st   [w0], r3
        ld   r4, [own + STAT_ARMOR]
        ld   r5, [pilot + PILOT_ARMOR]
        call work_out_ship
        cmp  r4, r5
        jne  @worn
        ld   r5, [own + STAT_ARMOR]
        st   [pilot + PILOT_ARMOR], r5
@worn:  call fit_ship
        ld   r0, [part_choice]
        call draw_part
        call draw_part_lines
        call update_credits
        popw w2
        ret

; Leave behind any fuel, armor and missiles that the ship can no longer hold.
fit_ship:
        ld   r0, [own + OWN_FUEL]
        ld   r1, [pilot + PILOT_FUEL]
        cmp  r1, r0
        jleu @armor
        st   [pilot + PILOT_FUEL], r0
@armor: ld   r0, [own + STAT_ARMOR]
        ld   r1, [pilot + PILOT_ARMOR]
        cmp  r1, r0
        jleu @missiles
        st   [pilot + PILOT_ARMOR], r0
@missiles:
        ld   r0, [own + STAT_MISSILES]
        ld   r1, [pilot + PILOT_MISSILES]
        cmp  r1, r0
        jleu @done
        st   [pilot + PILOT_MISSILES], r0
@done:  ret
