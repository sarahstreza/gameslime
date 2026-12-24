; Goods, and what they cost from day to day.
;
; A price is the good's base price, times how dear the good usually is in that system, times how
; far the market is from usual. Only the last part changes, so only that is saved.

GOOD_PULP     = 0
GOOD_SALT     = 1
GOOD_GEARS    = 2
GOOD_CULTURES = 3
GOOD_FLAVOR   = 4
GOOD_FERMENT  = 5
GOODS         = 6

good_bases:                           ; credits for a ton, x 4
        .word 25 * 4, 60 * 4, 140 * 4, 280 * 4, 480 * 4, 800 * 4
good_names: .word @pulp, @salt, @gears, @cultures, @flavor, @ferment
@pulp:     .byte "Pulp", 0
@salt:     .byte "Salt", 0
@gears:    .byte "Gears", 0
@cultures: .byte "Cultures", 0
@flavor:   .byte "Flavor", 0
@ferment:  .byte "Ferment", 0

; How dear each good usually is in each system: 64 is its base price, and 0 is not traded there.
; A trip between neighbors should pay by a quarter to a half, and farther trips by more.
usual_prices:
;             Pulp Salt Gears Cult. Flav. Ferm.
        .byte 40,  72,  78,  66,  70,  60     ; Pectin: orchards
        .byte 74,  40,  54,  70,  62,  72     ; Brine: salt pans, and cranes for gears
        .byte 60,  62,  66,  52,  80,  66     ; Syneresis
        .byte 70,  66,  46,  74,  84,  0      ; Terrine. The Accord forbids ferment
        .byte 78,  58,  70,  60,  72,  0      ; Set Point
        .byte 84,  76,  60,  66,  92,  0      ; Blancmange: rich, and bored
        .byte 88,  50,  56,  80,  66,  0      ; Isinglass
        .byte 66,  60,  76,  78,  50,  84     ; Meniscus
        .byte 72,  74,  82,  68,  58,  56     ; Slack
        .byte 58,  68,  72,  84,  54,  76     ; Runnel
        .byte 64,  56,  88,  72,  44,  62     ; Undertow: flavor from the deep
        .byte 46,  80,  90,  38,  64,  90     ; Agar: it is a culture
        .byte 44,  70,  80,  44,  68,  82     ; Mycel
        .byte 52,  66,  84,  46,  60,  78     ; Petrichor
        .byte 80,  78,  86,  88,  76,  40     ; Dregs: where ferment comes from
        .byte 76,  64,  80,  82,  74,  46     ; Scumline

; In: r0 = good. Out: w0 = its name, in this bank.
good_name:
        ext  w0, r0
        shlw w0, #1
        addw w0, #good_names
        ldw  w0, [w0]
        ret

.far add_good_name:                   ; to the message. In: r0 = good
        call good_name
        call add_message
        retf

; In: r0 = system, r1 = good. Out: r0 = both as one number.
market_index:
        push r1
        mov  r1, #GOODS
        mul  w0, r0, r1
        pop  r1
        add  r0, r1
        ret

; In: r0 = system, r1 = good. Out: w0 = the price of a ton there today, or 0 if nobody trades it.
price_of:
        pushw w2
        pushw w3
        ext  w3, r1                   ; w3 = where its base is
        shlw w3, #1
        addw w3, #good_bases
        call market_index
        ext  w2, r0
        movw w0, w2
        addw w0, #usual_prices
        ld   r2, [w0]
        movw w0, #0
        test r2, r2
        jeq  @done
        ldw  w0, [w3]
        call times                    ; 4 x 64 = 256, so the bytes above the lowest are the price
        ldw  w3, [cost + 1]
        movw w1, w2
        addw w1, #pilot + PILOT_MARKET
        ld   r2, [w1]                 ; and this is in 256ths of the price
        test r2, r2
        jlts @cheap
        movw w0, w3
        call times
        ldw  w0, [cost + 1]
        addw w0, w3
        jmp  @done
@cheap: neg  r2
        movw w0, w3
        call times
        ldw  w1, [cost + 1]
        movw w0, w3
        subw w0, w1
@done:  popw w3
        popw w2
        ret

; Whether a price is good or bad. In: w0 = price, r2 = good. Out: r0 = ink.
price_ink:
        pushw w2
        ext  w1, r2
        shlw w1, #1
        addw w1, #good_bases
        ldw  w1, [w1]                 ; 4 x the base
        movw w2, w0
        shlw w0, #2
        addw w0, w2
        cmpw w0, w1                   ; 5 x price < 4 x base: more than a fifth off
        jltu @cheap
        subw w0, w2                   ; 4 x price > 5 x base: more than a quarter over
        movw w2, w1
        shrw w2, #2
        addw w1, w2
        cmpw w0, w1
        jgtu @dear
        mov  r0, #INK_WHITE
        jmp  @done
@cheap: mov  r0, #INK_LIME
        jmp  @done
@dear:  mov  r0, #INK_RED
@done:  popw w2
        ret

; Move a price by one step, as buying or selling a ton does. In: r0 = system, r1 = good,
; r2 = 1 or -1.
nudge_price:
        push r2
        call market_index
        ext  w0, r0
        addw w0, #pilot + PILOT_MARKET
        pop  r2
        ld   r3, [w0]
        add  r3, r2
        cmp  r3, #128                 ; -128 is one step past either end
        jeq  @end
        st   [w0], r3
@end:   ret

; ---- A day passes with each jump between systems

NEWS_DAYS     = 6
NEWS_SWING    = 110                   ; how far news moves a price, in 256ths

.far pass_day:
        pushw w2
        movw w2, #pilot + PILOT_MARKET
@next:  mov  r0, #25                  ; a random step, and an eighth of the way back to usual
        call random_below
        sub  r0, #12
        ld   r1, [w2]
        add  r0, r1
        sar  r1, #3
        sub  r0, r1
        st   [w2], r0
        addw w2, #1
        cmpw w2, #pilot + PILOT_MARKET + MARKET_SIZE
        jne  @next

        ld   r0, [pilot + PILOT_NEWS_DAYS]
        test r0, r0
        jeq  @chance
        sub  r0, #1
        st   [pilot + PILOT_NEWS_DAYS], r0
@chance:
        ld   r0, [RANDOM]
        cmp  r0, #90                  ; about one day in three
        jgeu @done
        ld   r0, [RANDOM]
        and  r0, #SYSTEMS - 1
        push r0
        mov  r0, #GOODS
        call random_below
        mov  r1, r0
        pop  r0
        push r0
        push r1
        call price_of
        cmpw w0, #0
        pop  r1
        pop  r0
        jeq  @done                    ; nobody trades it there, so it is no news
        st   [pilot + PILOT_NEWS_SYSTEM], r0
        st   [pilot + PILOT_NEWS_GOOD], r1
        call market_index
        ext  w2, r0
        addw w2, #pilot + PILOT_MARKET
        mov  r1, #NEWS_SWING
        ld   r0, [RANDOM]
        and  r0, #1
        st   [pilot + PILOT_NEWS_UP], r0
        jne  @set
        neg  r1
@set:   st   [w2], r1
        mov  r0, #NEWS_DAYS
        st   [pilot + PILOT_NEWS_DAYS], r0
@done:  popw w2
        retf

; ---- The page of the pause screen that shows the hold

.far draw_hold:
        pushw w2
        call clear_text
        say_middle "HOLD", 3, ink=INK_LIME
        mov  r4, #0
@good:  ext  w0, r4                   ; every good at the left
        addw w0, #pilot + PILOT_CARGO
        ld   r0, [w0]
        mov  r1, #INK_WHITE
        test r0, r0
        jne  @ink
        mov  r1, #INK_GRAY
@ink:   st   [ink], r1
        push r0
        mov  r0, r4
        call hold_row
        mov  r3, #18
        pop  r0
        ext  w0, r0
        call print_number_right
        mov  r0, r4
        call hold_row
        mov  r0, #22
        call set_cursor
        mov  r0, r4
        call good_name
        call print
        add  r4, #1
        cmp  r4, #GOODS
        jne  @good

        mov  r4, #0                   ; and the ship's parts at the right, on as many rows as it has
        mov  r5, #0                   ; r4 = part, r5 = lines used
@part:  ext  w0, r4
        addw w0, #pilot + PILOT_PARTS
        ld   r0, [w0]
        test r0, r0
        jeq  @none
        push r0
        mov  r0, #INK_WHITE
        st   [ink], r0
        mov  r0, r5
        call hold_row
        mov  r0, #66
        call set_cursor
        pop  r0
        ext  w0, r0
        call print_number
        movw w0, #@space
        call print
        mov  r0, r4
        call part_name
        call print
        add  r5, #1
@none:  add  r4, #1
        cmp  r4, #PARTS
        jne  @part
        test r5, r5
        jne  @total
        say  "No parts", 66, 16, ink=INK_GRAY
@total: at   6, 100, INK_GRAY
        call print_hold
        call job_tons
        test r0, r0
        jeq  @done
        push r0
        at   6, 109
        movw w0, #@jobs
        call print
        pop  r0
        ext  w0, r0
        call print_number
        movw w0, #@tons
        call print
@done:  popw w2
        retf
@jobs:  .byte "For jobs: ", 0
@tons:  .byte " tons", 0
@space: .byte " ", 0

hold_row:                             ; In: r0 = line. Out: r2 = its row of pixels
        mov  r1, #9
        mul  w1, r0, r1
        add  r2, #16
        ret

; Print how full the hold is, at the cursor.
print_hold:
        movw w0, #@hold
        call print
        call cargo_total
        ext  w0, r0
        call print_number
        movw w0, #@of
        call print
        ld   r0, [own + OWN_CARGO]
        ext  w0, r0
        call print_number
        movw w0, #@tons
        jmp  print
@hold:  .byte "Hold: ", 0
@of:    .byte " of ", 0
@tons:  .byte " tons", 0
