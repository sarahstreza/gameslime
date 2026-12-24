; Landed: the port's menu, and the dock that repairs and refuels.

PORT_TAKE_OFF = 0                     ; the lines of the menu
PORT_BAR      = 1
PORT_MARKET   = 2
PORT_SERVICE  = 3
PORT_WORKSHOP = 4
PORT_SHIPYARD = 5
PORT_LINES    = 6
PORT_TOP      = 21                    ; the row of the first one, in pixels
PORT_STEP     = 8

FUEL_PRICE    = 1                     ; for 1/32 of a jump
ARMOR_PRICE   = 3                     ; for a point
MISSILE_PRICE = 30

        .var port_choice, 1           ; kept while visiting the shops

.far enter_landed:
        call clear_sprites
        call clear_text
        movw w0, #0
        stw  [camera_x], w0
        stw  [camera_y], w0
        ld   r0, [pilot + PILOT_SYSTEM]
        callf load_system
        callf deliver_jobs
        jeq  @menu
        callf report_jobs             ; someone in the bar wants a word first
        retf
@menu:  call show_landed_place
        at   4, 4, INK_LIME
        ld   r0, [pilot + PILOT_PLACE]
        callf print_place_name
        at   4, 13, INK_GRAY
        ld   r0, [system + SYSTEM_SIDE]
        call side_name
        call print
        at   4, 70, INK_WHITE
        mov  r0, #126
        st   [wrap_right], r0
        ld   r0, [pilot + PILOT_PLACE]
        callf print_place_about
        pushw w2
        mov  r4, #0
@line:  mov  r0, r4
        call draw_port_line
        add  r4, #1
        cmp  r4, #PORT_LINES
        jne  @line
        popw w2
        call show_port_choice
        call show_credits_here
        retf

show_credits_here:
        box  72, 56, 56, 8, 0
        mov  r2, #56
        jmp  show_credits

; Print the pilot's credits at the right. In: r2 = row of pixels.
show_credits:
        push r2
        mov  r0, #INK_WHITE
        st   [ink], r0
        movw w0, #@unit
        mov  r3, #126
        call print_right
        pop  r2
        mov  r3, #115
        movw w0, #pilot + PILOT_CREDITS
        jmp  print_long_right
@unit:  .byte "cr", 0

; In: r0 = line. Out: r2 = its row of pixels.
port_row:
        mov  r1, #PORT_STEP
        mul  w1, r0, r1
        add  r2, #PORT_TOP
        ret

; In: r0 = line. A line that this port does not offer is gray.
draw_port_line:
        push r0
        call port_offers
        mov  r1, #INK_WHITE
        jne  @ink
        mov  r1, #INK_GRAY
@ink:   st   [ink], r1
        pop  r0
        push r0
        call port_row
        mov  r0, #12
        call set_cursor
        pop  r0
        ext  w0, r0
        shlw w0, #1
        addw w0, #@names
        ldw  w0, [w0]
        jmp  print
@names: .word @take_off, @bar, @market, @service, @workshop, @shipyard
@take_off: .byte "Take off", 0
@bar:      .byte "Bar", 0
@market:   .byte "Market", 0
@service:  .byte "Service", 0
@workshop: .byte "Workshop", 0
@shipyard: .byte "Shipyard", 0

; In: r0 = line. Out: Z=1 if this port does not have it.
port_offers:
        cmp  r0, #PORT_WORKSHOP
        jeq  @workshop
        cmp  r0, #PORT_SHIPYARD
        jeq  @shipyard
        cmp  r0, #PORT_BAR
        jeq  @bar
        cmp  r0, #255                 ; the rest are everywhere
        ret
@bar:   callf has_bar
        ret
@workshop:
        call parts_here
        cmpw w0, #0
        ret
@shipyard:
        call hulls_here
        test r0, r0
        ret

; Point at the chosen line, and say something about it below.
show_port_choice:
        ld   r0, [port_choice]
        call port_row
        mov  r0, r2
        call show_choice
        box  0, 111, 128, 17, 0
        at   4, 111, INK_GRAY
        ld   r0, [port_choice]
        cmp  r0, #PORT_MARKET
        jeq  @market
        cmp  r0, #PORT_SERVICE
        jeq  @service
        cmp  r0, #PORT_WORKSHOP
        jeq  @workshop
        cmp  r0, #PORT_SHIPYARD
        jeq  @shipyard
        cmp  r0, #PORT_BAR
        jne  print_news
        callf print_bar_line
        ret
@market:
        jmp  print_hold
@service:
        call service_cost
        cmpw w0, #0
        jeq  @whole
        pushw w0
        movw w0, #@repairs
        call print
        movw w0, #TEXT + 119 * TEXT_WIDTH + 4
        stw  [cursor], w0
        popw w0
        call print_number
        movw w0, #@credits
        jmp  print
@whole: movw w0, #@nothing
        jmp  print
@workshop:
        call parts_here
        cmpw w0, #0
        jeq  @no_workshop
        movw w0, #@space
        call print
        ld   r0, [own + OWN_SPACE]
        ext  w0, r0
        jmp  print_number
@no_workshop:
        movw w0, #@none
        jmp  print
@shipyard:
        call hulls_here
        test r0, r0
        jeq  @no_shipyard
        movw w0, #@ships
        jmp  print
@no_shipyard:
        movw w0, #@none
        jmp  print
@repairs: .byte "Repairs, fuel and missiles:", 0
@credits: .byte " cr", 0
@nothing: .byte "Your ship needs nothing.", 0
@space:   .byte "Space left for parts: ", 0
@ships:   .byte "Ships for sale", 0
@none:    .byte "Not at this port", 0

; Print the news, or the day if there is none.
print_news:
        ld   r0, [pilot + PILOT_NEWS_DAYS]
        test r0, r0
        jeq  @quiet
        call start_message
        ld   r0, [pilot + PILOT_NEWS_SYSTEM]
        callf add_system_name
        ld   r2, [pilot + PILOT_NEWS_UP]
        movw w0, #@cheap
        test r2, r2
        jeq  @way
        movw w0, #@dear
@way:   call add_message
        ld   r0, [pilot + PILOT_NEWS_GOOD]
        call good_name
        call add_message
        mov  r0, #126
        st   [wrap_right], r0
        movw w0, #message
        call print_wrapped
        jmp  clear_message
@quiet: movw w0, #@day
        call print
        ldw  w0, [pilot + PILOT_DAY]
        jmp  print_number
@cheap: .byte " has too much ", 0
@dear:  .byte " pays well for ", 0
@day:   .byte "No news. Day ", 0

.far run_landed:
        ld   r0, [menu_repeat]
        ld   r1, [port_choice]
        test r0, #MENU_UP
        jeq  @down
        sub  r1, #1
        jgeu @moved
        mov  r1, #PORT_LINES - 1
        jmp  @moved
@down:  test r0, #MENU_DOWN
        jeq  @choose
        add  r1, #1
        cmp  r1, #PORT_LINES
        jltu @moved
        mov  r1, #0
@moved: st   [port_choice], r1
        mov  r0, #SOUND_PICK
        call play_sound
        call show_port_choice
        retf
@choose:
        test r0, #MENU_OK
        jeq  @done
        ld   r0, [port_choice]
        call port_offers
        jeq  @no
        ld   r0, [port_choice]
        cmp  r0, #PORT_SERVICE
        jeq  @service
        mov  r0, #SOUND_OK
        call play_sound
        ld   r0, [port_choice]
        cmp  r0, #PORT_TAKE_OFF
        jeq  @take_off
        cmp  r0, #PORT_BAR
        jeq  @bar
        ext  w0, r0
        addw w0, #@modes
        ld   r0, [w0]
        call set_mode
@done:  retf
@bar:   callf visit_bar
        retf
@modes: .byte 0, 0, MODE_MARKET, 0, MODE_WORKSHOP, MODE_SHIPYARD ; those that have a screen
@take_off:
        call save_pilot
        callf take_off
        retf
@service:
        call service_cost
        cmpw w0, #0
        jeq  @no
        call buy_service
        call show_port_choice
        call show_credits_here
        retf
@no:    mov  r0, #SOUND_NO
        call play_sound
        retf

; ---- The dock

; Out: w0 = credits for everything the ship lacks.
service_cost:
        pushw w2
        ld   r0, [own + OWN_FUEL]
        ld   r1, [pilot + PILOT_FUEL]
        mov  r2, #FUEL_PRICE
        call @lack
        movw w2, w0
        ld   r0, [own + STAT_ARMOR]
        ld   r1, [pilot + PILOT_ARMOR]
        mov  r2, #ARMOR_PRICE
        call @lack
        addw w2, w0
        ld   r0, [own + STAT_MISSILES]
        ld   r1, [pilot + PILOT_MISSILES]
        mov  r2, #MISSILE_PRICE
        call @lack
        addw w0, w2
        popw w2
        ret
@lack:  sub  r0, r1                   ; (r0 - r1) x r2, or 0 if there is enough
        jgeu @some
        mov  r0, #0
@some:  mul  w0, r0, r2
        ret

; Buy fuel, then armor, then missiles, until nothing is missing or the credits run out.
buy_service:
        pushw w2
        pushw w3
        movw w2, #pilot + PILOT_FUEL
        ld   r6, [own + OWN_FUEL]
        mov  r7, #FUEL_PRICE
        call @fill
        movw w2, #pilot + PILOT_ARMOR
        ld   r6, [own + STAT_ARMOR]
        mov  r7, #ARMOR_PRICE
        call @fill
        movw w2, #pilot + PILOT_MISSILES
        ld   r6, [own + STAT_MISSILES]
        mov  r7, #MISSILE_PRICE
        call @fill
        call save_pilot
        popw w3
        popw w2
        mov  r0, #SOUND_BUY
        jmp  play_sound
@fill:  ld   r0, [w2]
        cmp  r0, r6
        jgeu @enough
        ext  w0, r7
        call pay
        jltu @enough
        ld   r0, [w2]
        add  r0, #1
        st   [w2], r0
        jmp  @fill
@enough:
        ret

; The place's picture, at the top right.
show_landed_place:
        pushw w2
        movw w2, #sprites
        ld   r0, [pilot + PILOT_PLACE]
        ld   r1, [system + SYSTEM_PLACE]
        sub  r0, r1
        push r0
        shl  r0, #4
        add  r0, #PLACE_IMAGES >> 8
        mov  r1, #0
@next:  st   [w2+SPRITE_IMAGE + 1], r0
        push r0
        mov  r2, #72
        test r1, #1
        jeq  @left
        mov  r2, #104
@left:  st   [w2+SPRITE_X], r2
        mov  r2, #-12
        test r1, #2
        jeq  @top
        mov  r2, #20
@top:   st   [w2+SPRITE_Y], r2
        mov  r0, #SPRITE_ON | SPRITE_32X32 | SPRITE_LAYER2
        st   [w2+SPRITE_ATTR], r0
        pop  r0
        add  r0, #4
        addw w2, #8
        add  r1, #1
        cmp  r1, #4
        jne  @next
        pop  r0
        shl  r0, #4
        add  r0, #PLACE_COLORS
        st   [sprites + SPRITE_COLOR], r0
        st   [sprites + SPRITE_COLOR + 8], r0
        st   [sprites + SPRITE_COLOR + 16], r0
        st   [sprites + SPRITE_COLOR + 24], r0
        popw w2
        ret


; ---- What each port sells

LASER         = 1 << PART_LASER
SHIELD        = 1 << PART_SHIELD
ARMOR         = 1 << PART_ARMOR
THRUST        = 1 << PART_THRUST
GYRO          = 1 << PART_GYRO
POD           = 1 << PART_POD
TANK          = 1 << PART_TANK
RACK          = 1 << PART_RACK
SCAN          = 1 << PART_SCANNER
HIDDEN        = 1 << PART_HIDDEN

DROPLET       = 1 << HULL_DROPLET
DART          = 1 << HULL_DART
DUMPLING      = 1 << HULL_DUMPLING
LADLE         = 1 << HULL_LADLE
CLEAVER       = 1 << HULL_CLEAVER
TUREEN        = 1 << HULL_TUREEN

port_parts:                           ; for each place. A port with none has no workshop
        .word POD | TANK | ARMOR                         ; Pectin
        .word RACK | POD | GYRO | SCAN                   ; Curd Station
        .word POD | TANK | SCAN                          ; Brine
        .word POD | SHIELD                               ; Salt Exchange
        .word HIDDEN                                     ; Weep. Its people know about leaks
        .word SCAN | TANK | SHIELD                       ; Whey Point
        .word SHIELD | ARMOR | LASER                     ; Terrine
        .word ARMOR | RACK                               ; The Mold
        .word SCAN | GYRO                                ; Isinglass
        .word 0                                          ; Blancmange
        .word LASER | SHIELD | ARMOR | THRUST | RACK     ; Skin Yard
        .word ARMOR | TANK                               ; Set Point
        .word TANK | POD | THRUST                        ; Meniscus
        .word LASER | THRUST | GYRO | RACK               ; Surface Tension
        .word POD | TANK | HIDDEN                        ; Slack
        .word THRUST | GYRO                              ; Runnel
        .word ARMOR | POD | RACK | HIDDEN                ; Loose Ends
        .word TANK | SCAN                                ; Undertow
        .word SHIELD | POD                               ; Agar
        .word SHIELD | GYRO | SCAN                       ; The Dish
        .word TANK | POD                                 ; Mycel
        .word SHIELD | TANK                              ; Petrichor
        .word LASER | RACK | THRUST                      ; The Dregs
        .word RACK | TANK | HIDDEN                       ; Scumline

port_hulls:                           ; for each place. A port with none has no shipyard
        .byte 0                                          ; Pectin
        .byte DROPLET | DART | DUMPLING                  ; Curd Station
        .byte 0                                          ; Brine
        .byte DUMPLING | LADLE                           ; Salt Exchange
        .byte 0, 0                                       ; Weep, Whey Point
        .byte 0                                          ; Terrine
        .byte DROPLET | DUMPLING                         ; The Mold
        .byte 0, 0                                       ; Isinglass, Blancmange
        .byte CLEAVER | TUREEN                           ; Skin Yard
        .byte 0, 0                                       ; Set Point, Meniscus
        .byte DART | CLEAVER                             ; Surface Tension
        .byte 0                                          ; Slack
        .byte DART                                       ; Runnel
        .byte DROPLET | LADLE                            ; Loose Ends
        .byte 0, 0                                       ; Undertow, Agar
        .byte DUMPLING | LADLE | TUREEN                  ; The Dish
        .byte 0, 0                                       ; Mycel, Petrichor
        .byte DART | CLEAVER                             ; The Dregs
        .byte 0                                          ; Scumline

; Out: w0 = a bit for each part sold where the pilot landed.
parts_here:
        ld   r0, [pilot + PILOT_PLACE]
        ext  w0, r0
        shlw w0, #1
        addw w0, #port_parts
        ldw  w0, [w0]
        ret

; Out: r0 = a bit for each hull sold where the pilot landed.
hulls_here:
        ld   r0, [pilot + PILOT_PLACE]
        ext  w0, r0
        addw w0, #port_hulls
        ld   r0, [w0]
        ret

; ---- For every shop

; Say why something cannot be done, on a row above the help. In: w0 = a text in this bank.
        .var complained, 1            ; 1 while it is on screen
SHOP_LINE     = 99                    ; its row
complain:
        pushw w0
        box  0, SHOP_LINE, 128, 8, 0
        at   4, SHOP_LINE, INK_RED
        popw w0
        call print
        mov  r0, #1
        st   [complained], r0
        mov  r0, #SOUND_NO
        jmp  play_sound

no_credits_text: .byte "Not enough credits", 0

; Draw what all shops have. In: w0 = the shop's name in this bank.
draw_shop:
        pushw w0
        call clear_sprites
        call clear_text
        at   4, 3, INK_LIME
        popw w0
        call print
        mov  r2, #3
        jmp  show_credits

; Draw the credits again, after they change.
update_credits:
        box  64, 3, 64, 8, 0
        mov  r2, #3
        jmp  show_credits

; Save, and go back to the port's menu.
leave_shop:
        call save_pilot
        mov  r0, #SOUND_PICK
        call play_sound
        mov  r0, #MODE_LANDED
        jmp  set_mode
