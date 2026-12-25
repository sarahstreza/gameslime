; The title, the menu that follows it, and what is kept in save RAM.

MENU_ROW   = 10                       ; each item has two rows
MENU_ITEMS = 8
VALUE_AT    = 11                      ; the column of what is chosen

        .var item, 2                  ; the one that is lit
        .var stick_before, 2          ; the stick as a cross, for its presses

; ---- The title ----

; It circles over the bay, all by itself.
TITLE_LON = -1460050273               ; 122.38 west
TITLE_LAT = 567770815                 ; 47.59 north

title_begins:
        call leave_lesson
        call hush_plane
        call clear_text
        call still_plane
        movp p0, #TITLE_LON
        stp  [lon], p0
        movp p0, #TITLE_LAT
        stp  [lat], p0
        movf p0, #640
        stp  [plane_y], p0
        mov  r0, #0
        stw  [plane_angles + 2], r0
        call pose_plane
        mov  r0, #-9000
        stw  [chase_heading + 2], r0
        mov  r0, #VIEW_AROUND
        stw  [view], r0
        mov  r0, #1
        stw  [time_rate], r0
        call measure_height
        call begin_day
        print_at credit_text, 4, 28, GREEN_TEXT
        mov  r0, #0
        stw  [numbers_shown], r0
        stw  [readout], r0
        mov  r0, #LOGO_TITLE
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
        jmp  open_menu
@done:  ret
start_text: .byte "PRESS START", 0
no_text:    .byte "           ", 0

; ---- The menu ----

open_menu:
        call clear_text
        mov  r0, #MENU_ROW * 8 - 10
        stw  [strip_from], r0
        movp p0, #menu
        stp  [stage], p0
        jmp  show_menu
; What went down in this picture? The cross and the stick both choose. Out: r4 = the buttons. Changes p1 and r5.
read_choice:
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
        ret

menu:   call fly_itself
        call read_choice
        test r4, #PAD_Y | PAD_L
        jeq  @flies
        effect sound_click
        test r4, #PAD_L
        jne  open_logbook
        jmp  first_lesson
@flies: test r4, #PAD_START | PAD_A
        jne  @fly
        test r4, #PAD_X
        jeq  @items
        effect sound_click
        mov  r0, #0
        stw  [logo_shown], r0
        jmp  open_map
@items:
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
choices: .long choose_plane, choose_port, choose_strip, choose_start, choose_time, choose_weather, choose_help, choose_stick

fly_itself:
        ldw  r0, [helped]
        push r0
        mov  r0, #1
        stw  [helped], r0
        stw  [holds_itself], r0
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
        ldp  p0, [plane]
        ldp  p0, [p0 + P_APPROACH]
        mulf p0, #1.45
        call keep_speed
        call fly_on
        pop  r0
        stw  [helped], r0
        ret

; ---- What can be chosen. In: r8 = 1 or -1 ----

        .var plane_chosen, 2
; It also flies behind the menu.
choose_plane:
        ldw  r0, [plane_chosen]
        add  r0, r8
        mov  r1, #PLANES
        call wrap
        stw  [plane_chosen], r0
        call take_plane
        call load_panel
        jmp  pose_plane
; Changes p0.
take_plane:
        ldw  r0, [plane_chosen]
        ext  p0, r0
        shlp p0, #2
        addp p0, #planes
        ldp  p0, [p0]
        stp  [plane], p0
        ret                           ; load_panel shows its panel

; Let the plane of the title fly as fast as it likes to. Changes everything.
pose_plane:
        ldw  r8, [plane_angles + 2]
        ldw  r9, [chase_heading + 2]
        push r9
        call still_plane
        movf p0, #0.5
        stp  [throttle], p0
        stp  [power], p0
        movf p0, #0
        stp  [wheels], p0
        stp  [wheel_lever], p0
        ldp  p7, [plane]
        ldp  p1, [p7 + P_APPROACH]
        mulf p1, #1.45
        sin  p0, r8
        mulf p0, p1
        stp  [speed_x], p0
        cos  p0, r8
        mulf p0, p1
        stp  [speed_z], p0
        ldp  p0, [p7 + P_TRIM]
        stp  [trim], p0
        mov  r0, r8
        mov  r1, #300
        call point_plane
        pop  r9
        stw  [chase_heading + 2], r9
        ret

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
        add  r0, r8
        mov  r1, #STARTS
        call wrap
        stw  [start_chosen], r0
        ret
STARTS = 3
; The sky behind the menu shows both of these.
choose_time:
        ldw  r0, [time_chosen]
        add  r0, r8
        mov  r1, #HOURS
        call wrap
        stw  [time_chosen], r0
        jmp  begin_day
choose_weather:
        ldw  r0, [weather_chosen]
        add  r0, r8
        mov  r1, #WEATHERS
        call wrap
        stw  [weather_chosen], r0
        jmp  begin_day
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
        mov  r0, #LOGO_MENU
        stw  [logo_shown], r0
        fill_bytes 0, TEXT + MENU_ROW * 64 * 4, 18 * 64 * 4
        print_at plane_word, 3, MENU_ROW, GREEN_TEXT
        print_at from_word, 3, MENU_ROW + 2, GREEN_TEXT
        print_at strip_word, 3, MENU_ROW + 4, GREEN_TEXT
        print_at start_word, 3, MENU_ROW + 6, GREEN_TEXT
        print_at time_word, 3, MENU_ROW + 8, GREEN_TEXT
        print_at weather_word, 3, MENU_ROW + 10, GREEN_TEXT
        print_at help_word, 3, MENU_ROW + 12, GREEN_TEXT
        print_at stick_word, 3, MENU_ROW + 14, GREEN_TEXT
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
        movp p1, #TEXT + ((MENU_ROW + 2) * 64 + VALUE_AT) * 4
        mov  r4, #WHITE_TEXT
        call print
        ; As much of the name as fits.
        movp p0, p6
        addp p0, #AIRPORT_NAME
        movp p1, #TEXT + ((MENU_ROW + 2) * 64 + VALUE_AT + 5) * 4
        mov  r4, #23
        call print_name
        movp p0, p7
        addp p0, #STRIP_NAMES
        ldw  r4, [strip_chosen]
        test r4, #1
        jeq  @end
        addp p0, #4
@end:   movp p1, #TEXT + ((MENU_ROW + 4) * 64 + VALUE_AT) * 4
        mov  r4, #WHITE_TEXT
        call print
        call @long
        call show_choices
        print_at fly_text, 3, MENU_ROW + 16, GOLD_TEXT
        ; Who has not landed yet may like to know how.
        ldw  r0, [landings]
        ldw  r1, [lessons_done]
        or   r0, r1
        mov  r4, #WHITE_TEXT
        jne  @known
        mov  r4, #GOLD_TEXT
@known: movp p0, #pages_text
        movp p1, #TEXT + ((MENU_ROW + 18) * 64 + 3) * 4
        jmp  print

; How long is that runway? In: p7 = it. Changes everything.
@long:  ldp  p0, [p7 + STRIP_LONG]
        pushp p0
        mulf p0, #2 / FOOT
        ftoi p0, p0
        movp p1, #TEXT + ((MENU_ROW + 4) * 64 + VALUE_AT + 4) * 4
        mov  r8, #5
        call print_value
        print_at feet_word, VALUE_AT + 10, MENU_ROW + 4, WHITE_TEXT
        popp p1
        ; One may try anyway.
        ldp  p0, [plane]
        ldp  p0, [p0 + P_NEEDS]
        mulf p0, #0.3
        cmpf p1, p0
        jges @enough
        print_at short_word, VALUE_AT + 13, MENU_ROW + 4, GOLD_TEXT
@enough:
        ret
feet_word:  .byte "FT", 0
short_word: .byte "SHORT FOR IT", 0

show_choices:
        ldp  p0, [plane]
        ldp  p0, [p0 + PLANE_NAME]
        movp p1, #TEXT + (MENU_ROW * 64 + VALUE_AT) * 4
        mov  r4, #WHITE_TEXT
        call print
        call @start
        call @time
        call @weather
        call @help
        one_of up_climbs, pull_text, push_text, 7
        ret
@time:  ldw  r0, [time_chosen]
        movp p1, #TEXT + ((MENU_ROW + 8) * 64 + VALUE_AT) * 4
        movp p2, #time_names
        jmp  @name
@weather:
        ldw  r0, [weather_chosen]
        movp p1, #TEXT + ((MENU_ROW + 10) * 64 + VALUE_AT) * 4
        movp p2, #weather_names
@name:  ext  p0, r0
        shlp p0, #2
        addp p0, p2
        ldp  p0, [p0]
        mov  r4, #WHITE_TEXT
        jmp  print
@start: ldw  r0, [start_chosen]
        movp p1, #TEXT + ((MENU_ROW + 6) * 64 + VALUE_AT) * 4
        movp p2, #start_names
        jmp  @name
@help:  one_of helped, alone_text, help_text, 6
        ret
plane_word:   .byte "PLANE", 0
from_word:    .byte "FROM", 0
strip_word:   .byte "RUNWAY", 0
start_word:   .byte "START", 0
time_word:    .byte "TIME", 0
weather_word: .byte "WEATHER", 0
help_word:    .byte "HELP", 0
stick_word:   .byte "STICK", 0
ready_text:   .byte "READY TO TAKE OFF", 0
final_text:   .byte "IN THE AIR, ABOUT TO LAND", 0
parked_start: .byte "PARKED, BEFORE TAXIING", 0
start_names:  .long ready_text, final_text, parked_start
alone_text:   .byte "OFF: ALL BY HAND", 0
help_text:    .byte "ON: IT HOLDS ITSELF", 0
pull_text:    .byte "PULL BACK TO CLIMB", 0
push_text:    .byte "PUSH UP TO CLIMB", 0
time_names:   .long afternoon_text, sunset_text, night_text, sunrise_text, morning_text, noon_text
afternoon_text: .byte "AFTERNOON", 0
sunset_text:  .byte "SUNSET", 0
night_text:   .byte "NIGHT", 0
sunrise_text:    .byte "SUNRISE", 0
morning_text: .byte "MORNING", 0
noon_text:    .byte "NOON", 0
weather_names: .long few_text, no_clouds_text, gray_text, rain_text, fog_text, low_text, changing_text
few_text:     .byte "A FEW CLOUDS", 0
no_clouds_text:  .byte "CLEAR", 0
gray_text:    .byte "OVERCAST", 0
rain_text:    .byte "RAIN", 0
fog_text:     .byte "FOG", 0
low_text:     .byte "LOW CLOUDS", 0
changing_text: .byte "CHANGING", 0
fly_text:     .byte "A: FLY   X: MAP", 0
credit_text:  .byte "LAND: ESA WORLDCOVER, CC BY 4.0", 0 ; its license asks for this
pages_text:   .byte "Y: SHORT LESSONS   L: LOGBOOK", 0

; ---- What is kept ----

; Save RAM starts with this, or it holds nothing of ours yet.
KEEP_MARK = $5A1A
KEPT_SIZE = 56

        .var kept, KEPT_SIZE
KEPT_STICK    = 2
KEPT_HELP     = 4
KEPT_START    = 6
KEPT_LANDINGS = 8
KEPT_BEST     = 10
KEPT_CODE     = 12                    ; of the airport, because its number can change with the packs
KEPT_STRIP    = 16
KEPT_TIME     = 18
KEPT_WEATHER  = 20
KEPT_BOOK     = 22
KEPT_PLANE    = 24
KEPT_LESSONS  = 26
KEPT_BONUSES  = 28
KEPT_FIRSTS   = 30
KEPT_AIR      = 32
KEPT_PLANES   = 36                    ; 8 words
KEPT_PORTS    = 52                    ; how many codes follow at SEEN_AT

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
        cmp  r0, #STARTS
        jgeu @start
        stw  [start_chosen], r0
@start:
        ldw  r0, [kept + KEPT_LANDINGS]
        stw  [landings], r0
        ldw  r0, [kept + KEPT_BEST]
        stw  [best_touch], r0
        ; Older ones have zeros here, which are the first of each.
        ldw  r0, [kept + KEPT_BOOK]
        stw  [book_landings], r0
        ldw  r0, [kept + KEPT_LESSONS]
        stw  [lessons_done], r0
        ldw  r0, [kept + KEPT_BONUSES]
        stw  [bonuses_done], r0
        ldw  r0, [kept + KEPT_FIRSTS]
        stw  [firsts], r0
        ldp  p0, [kept + KEPT_AIR]
        stp  [air_time], p0
        copy_bytes kept + KEPT_PLANES, plane_landings, 16
        ldw  r0, [kept + KEPT_PORTS]
        cmp  r0, #MOST_SEEN + 1
        jgeu @when
        stw  [ports_seen], r0
@when:  ldw  r0, [kept + KEPT_TIME]
        cmp  r0, #HOURS
        jgeu @sky
        stw  [time_chosen], r0
@sky:   ldw  r0, [kept + KEPT_WEATHER]
        cmp  r0, #WEATHERS
        jgeu @place
        call swap_weather
        stw  [weather_chosen], r0
@place: movp p4, #kept + KEPT_CODE
        ldw  r0, [kept + KEPT_PLANE]
        cmp  r0, #PLANES
        jgeu @port
        stw  [plane_chosen], r0
@port:  call take_plane
        ; The airport with that code.
        ldp  p5, [p4]
        call find_code
        stw  [port_chosen], r8
        cmpp p0, #0
        jeq  @done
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

; In: p5 = the code of an airport. Out: r8 = its number, and p0 = its record, or 0 if there is none. Changes p1.
find_code:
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
        movp p0, #0
@found: ret

; The changing weather was number 5 before there were low clouds, and in what is kept it still is.
swap_weather:
        cmp  r0, #CHANGING
        jeq  @low
        cmp  r0, #LOW_CLOUDS
        jne  @done
        mov  r0, #CHANGING
        ret
@low:   mov  r0, #LOW_CLOUDS
@done:  ret

; Changes p0 to p3 and p5 to p7.
save_all:
        ldw  r0, [lesson]
        test r0, r0
        jeq  @own
        ; What a lesson has set is not what somebody chose.
        call swap_choices
        call @own
        jmp  swap_choices
@own:   mov  r0, #KEEP_MARK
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
        ldw  r0, [time_chosen]
        stw  [kept + KEPT_TIME], r0
        ldw  r0, [weather_chosen]
        call swap_weather
        stw  [kept + KEPT_WEATHER], r0
        ldw  r0, [book_landings]
        stw  [kept + KEPT_BOOK], r0
        ldw  r0, [port_chosen]
        call airport_at
        ldp  p1, [p0 + AIRPORT_CODE]
        stp  [kept + KEPT_CODE], p1
        ldw  r0, [strip_chosen]
        stw  [kept + KEPT_STRIP], r0
        ldw  r0, [plane_chosen]
        stw  [kept + KEPT_PLANE], r0
        ldw  r0, [lessons_done]
        stw  [kept + KEPT_LESSONS], r0
        ldw  r0, [bonuses_done]
        stw  [kept + KEPT_BONUSES], r0
        ldw  r0, [firsts]
        stw  [kept + KEPT_FIRSTS], r0
        ldp  p0, [air_time]
        stp  [kept + KEPT_AIR], p0
        copy_bytes plane_landings, kept + KEPT_PLANES, 16
        ldw  r0, [ports_seen]
        stw  [kept + KEPT_PORTS], r0
        copy_bytes kept, SAVE, KEPT_SIZE
        ret
