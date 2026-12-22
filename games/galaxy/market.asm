; The market: buy and sell goods a ton at a time.

MARKET_TOP    = 24                    ; the row of the first good, in pixels
MARKET_STEP   = 11

        .var market_choice, 1         ; the good the cursor is on
        .var elsewhere, 1             ; the system whose prices are shown beside, or NO_LINK

.far enter_market:
        mov  r0, #0
        st   [market_choice], r0
        mov  r0, #NO_LINK
        st   [elsewhere], r0
        call next_elsewhere
        movw w0, #@title
        call draw_shop
        mov  r0, #INK_GRAY
        st   [ink], r0
        mov  r2, #13
        mov  r3, #74
        movw w0, #@price
        call print_right
        mov  r2, #13
        mov  r3, #98
        movw w0, #@hold
        call print_right
        mov  r2, #13
        mov  r3, #126
        movw w0, #@there
        call print_right
        call draw_goods
        box  4, 93, 120, 1, COLOR_GAUGE
        call draw_market_line
        at   4, 109, INK_GRAY
        movw w0, #@help
        call print
        mov  r0, #MARKET_TOP
        call show_choice
        retf
@title: .byte "MARKET", 0
@price: .byte "Here", 0
@hold:  .byte "Hold", 0
@there: .byte "There", 0
@help:  .byte KEY_LEFT, " Sell   ", KEY_RIGHT, " Buy   ", KEY_BACK, " Leave", 0

draw_goods:
        pushw w2
        mov  r4, #0
@next:  mov  r0, r4
        call draw_good
        add  r4, #1
        cmp  r4, #GOODS
        jne  @next
        popw w2
        ret

; Print a line of the list. In: r0 = good.
draw_good:
        pushw w2
        mov  r4, r0                   ; r4 = good, r5 = row of pixels
        mov  r1, #MARKET_STEP
        mul  w0, r0, r1
        add  r0, #MARKET_TOP
        mov  r5, r0
        mov  r2, r5
        call clear_row
        mov  r0, #INK_WHITE
        st   [ink], r0
        mov  r0, #12
        mov  r2, r5
        call set_cursor
        mov  r0, r4
        call good_name
        call print
        ld   r0, [pilot + PILOT_SYSTEM]
        mov  r3, #74
        call @price
        ld   r0, [elsewhere]
        cmp  r0, #NO_LINK
        jeq  @hold
        mov  r3, #126
        call @price
@hold:  ext  w0, r4
        addw w0, #pilot + PILOT_CARGO
        ld   r0, [w0]
        mov  r1, #INK_WHITE
        test r0, r0
        jne  @ink
        mov  r1, #INK_GRAY
@ink:   st   [ink], r1
        ext  w0, r0
        mov  r2, r5
        mov  r3, #98
        call print_number_right
        popw w2
        ret
@price: push r3                       ; In: r0 = system, r3 = column it ends at
        mov  r1, r4
        call price_of
        cmpw w0, #0
        jeq  @untraded
        pushw w0
        mov  r2, r4
        call price_ink
        st   [ink], r0
        popw w0
        pop  r3
        mov  r2, r5
        jmp  print_number_right
@untraded:
        mov  r0, #INK_GRAY
        st   [ink], r0
        pop  r3
        mov  r2, r5
        movw w0, #@dash
        jmp  print_right
@dash:  .byte "-", 0

; Below the list: how full the hold is, and whose prices are beside.
draw_market_line:
        mov  r0, #0
        st   [complained], r0
        box  0, SHOP_LINE, 128, 8, 0
        at   4, SHOP_LINE, INK_WHITE
        call print_hold
        box  0, 118, 128, 9, 0
        at   4, 118, INK_GRAY
        ld   r0, [elsewhere]
        cmp  r0, #NO_LINK
        jeq  @nowhere
        movw w0, #@there
        call print
        mov  r0, #INK_WHITE
        st   [ink], r0
        ld   r0, [elsewhere]
        callf print_system_name
        ret
@nowhere:
        movw w0, #@unknown
        jmp  print
@there: .byte KEY_OK, " There: ", 0
@unknown: .byte "Visit more systems to compare", 0

; Compare with the next neighbor that the pilot has been to, if there is one.
next_elsewhere:
        pushw w2
        mov  r4, #0                   ; r4 = the first neighbor they know, plus 1
        mov  r5, #0                   ; r5 = 1 once past the one shown now
        movw w1, #system + SYSTEM_LINKS
@next:  ld   r0, [w1]
        cmp  r0, #NO_LINK
        jeq  @skip
        pushw w1
        push r0
        call has_seen
        pop  r0
        popw w1
        jeq  @skip
        test r5, r5
        jne  @found
        test r4, r4
        jne  @known
        mov  r4, r0
        add  r4, #1
@known: push r1
        ld   r1, [elsewhere]
        cmp  r0, r1
        pop  r1
        jne  @skip
        mov  r5, #1
@skip:  addw w1, #1
        cmpw w1, #system + SYSTEM_LINKS + LINKS
        jne  @next
        mov  r0, r4                   ; around to the first, or NO_LINK if there is none
        sub  r0, #1
@found: st   [elsewhere], r0
        popw w2
        ret

; In: r0 = system. Out: Z=0 if the pilot has been there.
has_seen:
        movw w1, #1
        shlw w1, r0
        ldw  w0, [pilot + PILOT_SEEN]
        and  r0, r2
        and  r1, r3
        or   r0, r1
        ret

.far run_market:
        ld   r0, [menu]
        test r0, #MENU_BACK
        jne  @leave
        test r0, #MENU_OK
        jne  @compare
        ld   r0, [menu_repeat]
        test r0, #MENU_LEFT
        jne  @sell
        test r0, #MENU_RIGHT
        jne  @buy
        ld   r1, [market_choice]
        test r0, #MENU_UP
        jeq  @down
        sub  r1, #1
        jgeu @moved
        mov  r1, #GOODS - 1
        jmp  @moved
@down:  test r0, #MENU_DOWN
        jeq  @done
        add  r1, #1
        cmp  r1, #GOODS
        jltu @moved
        mov  r1, #0
@moved: st   [market_choice], r1
        mov  r0, #MARKET_STEP
        mul  w0, r0, r1
        add  r0, #MARKET_TOP
        call show_choice
        mov  r0, #SOUND_PICK
        call play_sound
        ld   r0, [complained]
        test r0, r0
        jeq  @done
        call draw_market_line
@done:  retf
@leave: call leave_shop
        retf
@compare:
        call next_elsewhere
        call draw_goods
        call draw_market_line
        mov  r0, #SOUND_PICK
        call play_sound
        retf
@buy:   call buy_good
        retf
@sell:  call sell_good
        retf

; Buy a ton of the chosen good. The price rises as more are bought.
buy_good:
        ld   r0, [pilot + PILOT_SYSTEM]
        ld   r1, [market_choice]
        call price_of
        cmpw w0, #0
        jeq  not_traded
        pushw w0
        call cargo_total
        popw w1
        ld   r1, [own + OWN_CARGO]
        cmp  r0, r1
        jgeu @full
        movw w0, w1
        call pay
        jltu @poor
        mov  r2, #1
        call change_good
        mov  r0, #SOUND_BUY
        jmp  play_sound
@full:  movw w0, #@full_text
        jmp  complain
@poor:  movw w0, #no_credits_text
        jmp  complain
@full_text: .byte "The hold is full", 0

not_traded:
        movw w0, #@text
        jmp  complain
@text:  .byte "Nobody here trades that", 0

; Sell a ton. The price falls first, so that buying and selling again gains nothing.
sell_good:
        ld   r0, [pilot + PILOT_SYSTEM]
        ld   r1, [market_choice]
        call price_of
        cmpw w0, #0
        jeq  not_traded
        ld   r0, [market_choice]
        ext  w0, r0
        addw w0, #pilot + PILOT_CARGO
        ld   r2, [w0]
        test r2, r2
        jeq  @none
        mov  r2, #-1
        call change_good
        ld   r0, [pilot + PILOT_SYSTEM]
        ld   r1, [market_choice]
        call price_of
        call add_credits
        call update_credits
        mov  r0, #SOUND_SELL
        jmp  play_sound
@none:  movw w0, #@none_text
        jmp  complain
@none_text: .byte "You have none to sell", 0

; Add a ton of the chosen good or take one away, and show it. In: r2 = 1 or -1.
;
; Every fourth ton in the hold moves the price by a step. Counting in the hold means that the ton
; that raised it when bought is the one that lowers it when sold, so nobody gains by going around.
change_good:
        ld   r0, [market_choice]
        ext  w0, r0
        addw w0, #pilot + PILOT_CARGO
        ld   r3, [w0]
        push r3
        add  r3, r2
        st   [w0], r3
        pop  r0
        cmp  r3, r0
        jltu @fewer                   ; r0 = the lower of the two counts
        jmp  @count
@fewer: mov  r0, r3
@count: and  r0, #3
        jne  @show
        ld   r0, [pilot + PILOT_SYSTEM]
        ld   r1, [market_choice]
        call nudge_price
@show:  ld   r0, [market_choice]
        call draw_good
        call draw_market_line
        jmp  update_credits
