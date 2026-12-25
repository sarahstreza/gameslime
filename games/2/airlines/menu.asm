; The title, the menu that follows it, and what is kept in save RAM.

MENU_ROW   = 12                       ; each item has two rows
MENU_ITEMS = 5
ITEM_FROM   = 0
ITEM_RUNWAY = 1
ITEM_START  = 2
ITEM_HELP   = 3
ITEM_STICK  = 4
VALUE_AT    = 11                      ; the column of what is chosen

        .var item, 2                  ; the one that is lit
        .var stick_before, 2          ; the stick as a cross, for its presses

; ---- The title ----

; It circles over the bay, all by itself.
TITLE_LON = -1460050273               ; 122.38 west
TITLE_LAT = 567770815                 ; 47.59 north

title_begins:
        call hush_plane
        call clear_text
        call still_plane
        movp p0, #TITLE_LON
        stp  [lon], p0
        movp p0, #TITLE_LAT
        stp  [lat], p0
        movf p0, #640
        stp  [plane_y], p0
        movf p0, #0.72
        stp  [throttle], p0
        stp  [power], p0
        movf p0, #50
        stp  [speed_z], p0
        mov  r0, #0
        mov  r1, #300
        call point_plane
        mov  r0, #-9000
        stw  [chase_heading + 2], r0
        mov  r0, #VIEW_AROUND
        stw  [view], r0
        mov  r0, #0
        stw  [numbers_shown], r0
        stw  [readout], r0
        mov  r0, #1
        stw  [logo_shown], r0
        mov  r0, #SCREEN_HEIGHT
        stw  [strip_from], r0
        movp p0, #title_song
        call play_tune
        movp p0, #title
        stp  [stage], p0
        ret

title:  call fly_itself
        ; The invitation comes and goes.
        ldw  r8, [stage_time]
        and  r8, #15
        jne  @wait
        ldw  r8, [stage_time]
        movp p0, #start_text
        test r8, #16
        jeq  @say
        movp p0, #no_text
@say:   movp p1, #TEXT + (25 * 64 + 14) * 4
        mov  r4, #WHITE_TEXT
        call print
@wait:  ldw  r0, [pressed]
        test r0, #PAD_START | PAD_A
        jeq  @done
        effect sound_choose
        call clear_text
        mov  r0, #MENU_ROW * 8 - 10
        stw  [strip_from], r0
        movp p0, #menu
        stp  [stage], p0
        jmp  show_menu
@done:  ret
start_text: .byte "PRESS START", 0
no_text:    .byte "           ", 0

; ---- The menu ----

menu:   call fly_itself
        ; The cross and the stick both choose.
        ldw  r4, [pressed]
        ldw  r5, [PORT1_LEFT_X]
        mov  r2, #0
        cmp  r5, #128
        jles @left
        or   r2, #PAD_RIGHT
@left:  cmp  r5, #-128
        jges @down
        or   r2, #PAD_LEFT
@down:  ldw  r5, [PORT1_LEFT_Y]
        cmp  r5, #128
        jles @up
        or   r2, #PAD_DOWN
@up:    cmp  r5, #-128
        jges @new
        or   r2, #PAD_UP
@new:   ldw  r3, [stick_before]
        stw  [stick_before], r2
        not  r3
        and  r2, r3
        or   r4, r2
        test r4, #PAD_START | PAD_A
        jne  @fly
        ldw  r0, [item]
        test r4, #PAD_DOWN
        jeq  @above
        add  r0, #1
        cmp  r0, #MENU_ITEMS
        jne  @move
        mov  r0, #0
@move:  stw  [item], r0
        effect sound_click
        jmp  show_menu
@above: test r4, #PAD_UP
        jeq  @change
        sub  r0, #1
        jges @move
        mov  r0, #MENU_ITEMS - 1
        jmp  @move
@change:
        mov  r8, #1
        test r4, #PAD_RIGHT
        jne  @choose
        mov  r8, #-1
        test r4, #PAD_LEFT
        jeq  @done
@choose:
        effect sound_click
        ext  p0, r0
        shlp p0, #2
        addp p0, #choices
        ldp  p0, [p0]
        call p0
        jmp  show_menu
@fly:   effect sound_choose
        call save_all
        movp p0, #play_begins
        jmp  go_to
@done:  ret
choices: .long choose_port, choose_strip, choose_start, choose_help, choose_stick

fly_itself:
        ldw  r0, [helped]
        push r0
        mov  r0, #1
        stw  [helped], r0
        movf p0, #0
        stp  [want_pitch], p0
        stp  [want_roll], p0
        stp  [want_yaw], p0
        movf p0, #-0.13
        stp  [hold_roll], p0
        ; Back to its height if it drifts.
        movf p0, #640
        ldp  p1, [plane_y]
        subf p0, p1
        mulf p0, #0.0008
        addf p0, #0.012
        limit p0, -0.06, 0.08
        stp  [hold_pitch], p0
        call fly_on
        pop  r0
        stw  [helped], r0
        ret

; ---- What can be chosen. In: r8 = 1 or -1 ----

; The next one of the well-known airports.
choose_port:
        ldp  p7, [ports]
        ldp  p6, [p7 + PORT_NUMBERS]
        addp p6, p7
        ldw  r1, [p7 + PORT_KNOWN]
        ldw  r2, [port_chosen]
        ; Where in their list is it now? If it is none of them, the first one is next.
        mov  r0, #0
@next:  ldw  r3, [p6]
        cmp  r3, r2
        jeq  @found
        addp p6, #2
        add  r0, #1
        cmp  r0, r1
        jne  @next
        mov  r0, #0
        jmp  @take
@found: add  r0, r8
        call wrap
@take:  ext  p0, r0
        shlp p0, #1
        ldp  p6, [p7 + PORT_NUMBERS]
        addp p6, p7
        addp p0, p6
        ldw  r0, [p0]
        stw  [port_chosen], r0
        mov  r0, #0
        stw  [strip_chosen], r0
        ret

choose_strip:
        call chosen_strip
        ldw  r1, [p6 + AIRPORT_STRIPS]
        shl  r1, #1
        ldw  r0, [strip_chosen]
        add  r0, r8
        call wrap
        stw  [strip_chosen], r0
        ret

; In: r0 = a number, r1 = how many there are. Out: r0 = the same, or the first or the last if it is outside.
wrap:   cmp  r0, #-1
        jne  @most
        mov  r0, r1
        sub  r0, #1
@most:  cmp  r0, r1
        jne  @done
        mov  r0, #0
@done:  ret

choose_start:
        ldw  r0, [start_chosen]
        xor  r0, #1
        stw  [start_chosen], r0
        ret
choose_help:
        ldw  r0, [helped]
        xor  r0, #1
        stw  [helped], r0
        ret
choose_stick:
        ldw  r0, [up_climbs]
        xor  r0, #1
        stw  [up_climbs], r0
        ret

; ---- Showing it ----

        .macro one_of variable, first, second, row
        movp p0, #\first
        ldw  r4, [\variable]
        test r4, r4
        jeq  @show
        movp p0, #\second
@show:  movp p1, #TEXT + ((MENU_ROW + \row * 2) * 64 + VALUE_AT) * 4
        mov  r4, #WHITE_TEXT
        call print
        .endm

show_menu:
        fill_bytes 0, TEXT + MENU_ROW * 64 * 4, 18 * 64 * 4
        print_at from_word, 3, MENU_ROW, GREEN_TEXT
        print_at strip_word, 3, MENU_ROW + 2, GREEN_TEXT
        print_at start_word, 3, MENU_ROW + 4, GREEN_TEXT
        print_at help_word, 3, MENU_ROW + 6, GREEN_TEXT
        print_at stick_word, 3, MENU_ROW + 8, GREEN_TEXT
        ; The arrow.
        ldw  r0, [item]
        ext  p1, r0
        shlp p1, #9
        addp p1, #TEXT + (MENU_ROW * 64 + 1) * 4
        mov  r6, #'>'
        mov  r7, #GOLD_TEXT
        stp  [p1], p3
        call chosen_strip
        movp p0, p6
        addp p0, #AIRPORT_CODE
        movp p1, #TEXT + (MENU_ROW * 64 + VALUE_AT) * 4
        mov  r4, #WHITE_TEXT
        call print
        ; As much of the name as fits.
        movp p0, p6
        addp p0, #AIRPORT_NAME
        movp p1, #TEXT + (MENU_ROW * 64 + VALUE_AT + 5) * 4
        mov  r7, #WHITE_TEXT
        mov  r4, #23
@name:  ldb  r6, [p0]
        test r6, r6
        jeq  @named
        stp  [p1], p3
        addp p0, #1
        addp p1, #4
        sub  r4, #1
        jne  @name
@named: movp p0, p7
        addp p0, #STRIP_NAMES
        ldw  r4, [strip_chosen]
        test r4, #1
        jeq  @end
        addp p0, #4
@end:   movp p1, #TEXT + ((MENU_ROW + 2) * 64 + VALUE_AT) * 4
        mov  r4, #WHITE_TEXT
        call print
        call show_choices
        print_at fly_text, 3, MENU_ROW + 11, GOLD_TEXT
        print_at levers_text, 12, MENU_ROW + 11, WHITE_TEXT
        print_at credit_text, 3, MENU_ROW + 16, GREEN_TEXT
        ; The logbook, once there is something in it.
        ldw  r0, [landings]
        test r0, r0
        jeq  @done
        print_at logbook_text, 3, MENU_ROW + 14, WHITE_TEXT
        ldw  r0, [landings]
        ext  p0, r0
        movp p1, #TEXT + ((MENU_ROW + 14) * 64 + 13) * 4
        mov  r8, #4
        call print_value
        ldw  r0, [best_touch]
        ext  p0, r0
        movp p1, #TEXT + ((MENU_ROW + 14) * 64 + 24) * 4
        mov  r8, #4
        jmp  print_value
@done:  ret

show_choices:
        call @start
        call @help
        one_of up_climbs, pull_text, push_text, 4
        ret
@start: one_of start_chosen, ready_text, final_text, 2
        ret
@help:  one_of helped, alone_text, help_text, 3
        ret
from_word:    .byte "FROM", 0
strip_word:   .byte "RUNWAY", 0
start_word:   .byte "START", 0
help_word:    .byte "HELP", 0
stick_word:   .byte "STICK", 0
ready_text:   .byte "READY TO TAKE OFF", 0
final_text:   .byte "IN THE AIR, ABOUT TO LAND", 0
alone_text:   .byte "OFF: ALL BY HAND", 0
help_text:    .byte "ON: IT HOLDS ITSELF", 0
pull_text:    .byte "PULL BACK TO CLIMB", 0
push_text:    .byte "PUSH UP TO CLIMB", 0
fly_text:     .byte "A: FLY", 0
levers_text:  .byte "B + STICK: FLAPS AND TRIM", 0
credit_text:  .byte "LAND: ESA WORLDCOVER, CC BY 4.0", 0 ; its license asks for this
logbook_text: .byte "LANDINGS          BEST      FT/MIN", 0

; ---- What is kept ----

; Save RAM starts with this, or it holds nothing of ours yet.
KEEP_MARK = $5A1A
KEPT_SIZE = 20

        .var kept, KEPT_SIZE
KEPT_STICK    = 2
KEPT_HELP     = 4
KEPT_START    = 6
KEPT_LANDINGS = 8
KEPT_BEST     = 10
KEPT_CODE     = 12                    ; of the airport, because its number can change with the packs
KEPT_STRIP    = 16

load_save:
        movp p4, #home_code
        copy_bytes SAVE, kept, KEPT_SIZE
        ldw  r0, [kept]
        cmp  r0, #KEEP_MARK
        jne  @port
        ldw  r0, [kept + KEPT_STICK]
        stw  [up_climbs], r0
        ldw  r0, [kept + KEPT_HELP]
        stw  [helped], r0
        ldw  r0, [kept + KEPT_START]
        stw  [start_chosen], r0
        ldw  r0, [kept + KEPT_LANDINGS]
        stw  [landings], r0
        ldw  r0, [kept + KEPT_BEST]
        stw  [best_touch], r0
        movp p4, #kept + KEPT_CODE
@port:  movp p0, #sessile_172
        stp  [plane], p0
        ; The airport with that code.
        ldp  p5, [p4]
        mov  r8, #0
@next:  mov  r0, r8
        call airport_at
        ldp  p1, [p0 + AIRPORT_CODE]
        cmpp p1, p5
        jeq  @found
        add  r8, #1
        ldp  p0, [ports]
        ldw  r0, [p0 + PORT_COUNT]
        cmp  r8, r0
        jne  @next
        mov  r8, #0
        stw  [port_chosen], r8
        ret
@found: stw  [port_chosen], r8
        ldw  r4, [kept]
        cmp  r4, #KEEP_MARK
        jne  @done
        ; Its runway, if it still has that many.
        ldw  r1, [p0 + AIRPORT_STRIPS]
        shl  r1, #1
        ldw  r0, [kept + KEPT_STRIP]
        cmp  r0, r1
        jgeu @done
        stw  [strip_chosen], r0
@done:  ret
home_code: .byte "KBFI"

save_all:
        mov  r0, #KEEP_MARK
        stw  [kept], r0
        ldw  r0, [up_climbs]
        stw  [kept + KEPT_STICK], r0
        ldw  r0, [helped]
        stw  [kept + KEPT_HELP], r0
        ldw  r0, [start_chosen]
        stw  [kept + KEPT_START], r0
        ldw  r0, [landings]
        stw  [kept + KEPT_LANDINGS], r0
        ldw  r0, [best_touch]
        stw  [kept + KEPT_BEST], r0
        ldw  r0, [port_chosen]
        call airport_at
        ldp  p1, [p0 + AIRPORT_CODE]
        stp  [kept + KEPT_CODE], p1
        ldw  r0, [strip_chosen]
        stw  [kept + KEPT_STRIP], r0
        copy_bytes kept, SAVE, KEPT_SIZE
        ret
