; The bar at every place: a picture, its keeper, and up to three people in its seats. Jobs start
; here, and are paid here.
;
; The bar borrows the video memory of ships and planets, and gives it back on the way out.

BAR_IMAGE     = SHIP_IMAGES           ; 176 tiles, which `bar_map` knows by their numbers
SEAT_IMAGES   = $AD00                 ; 32x32 for each seat
FACE_IMAGES   = $B900                 ; 4 of 32x32
BAR_COLORS    = 128
SEAT_COLORS   = 192                   ; 16 for each seat
BAR_SHADES    = 64

SEAT_Y        = 47
SEAT_X        = 4                     ; of the first; the others are 44 pixels apart
SEAT_STEP     = 44
AT_KEEPER     = 3                     ; `bar_at`, after the seats
TALK_TOP      = 91                    ; the row where talk starts
TALK_LINES    = 4
CHOICE_STEP   = 9
CARD_X        = 70

BAR_LOOK      = 0                     ; looking around
BAR_TALK      = 1                     ; reading what someone says
BAR_CHOOSE    = 2                     ; answering

NEXT_LOOK     = 0                     ; what follows when they have finished talking
NEXT_CHOOSE   = 1
NEXT_REPORT   = 2

        .var bar_state, 1
        .var bar_next, 1
        .var bar_at, 1                ; who the pointer is on: a seat, or AT_KEEPER
        .var bar_choice, 1
        .var bar_choices, 1           ; how many there are
        .var bar_answers, 4           ; what each does: 0 yes, 1 and 2 the questions, 3 no
        .var bar_task, 2              ; the task being talked about
        .var talk_rest, 2             ; the part of the speech that is not on screen yet
        .var reporting, 1             ; 1 if this visit is only to hear about jobs that ended
        .var bar_record, COPY_RECORD_SIZE
        .var bar_shade, BAR_SHADES * 4
        .var pointer_x, 1

.far report_jobs:                     ; go to the bar to hear about jobs that ended
        mov  r0, #1
        st   [reporting], r0
        mov  r0, #MODE_BAR
        call set_mode
        retf

.far visit_bar:
        mov  r0, #0
        st   [reporting], r0
        mov  r0, #MODE_BAR
        call set_mode
        retf

.far enter_bar:
        movw w0, #0
        stw  [camera_x], w0
        stw  [camera_y], w0
        call clear_sprites
        call clear_text
        fill_bytes 0, BAR_SHADES * 4, to=color(BAR_COLORS)
        fill_bytes 0, 2048, to=video(NEAR_LAYER)
        copy_map bar_map, to=video(NEAR_LAYER)
        mov  r0, #BAR_COLORS
        st   [LAYER2_COLOR], r0
        mov  r0, #MODE_OFF            ; no stars between the words
        st   [LAYER0_MODE], r0
        st   [LAYER1_MODE], r0
        ld   r0, [pilot + PILOT_PLACE]
        ext  w0, r0
        shlw w0, #1
        addw w0, #bar_pectin_colors + 1 ; each has its colors, then its picture
        movw w1, #BAR_IMAGE
        movw w2, #count(bar_pectin)
        mov  r6, #MEM_VIDEO
        call load_picture
        ld   r0, [reporting]
        test r0, r0
        jeq  @look
        call next_report
        retf

@look:  ld   r0, [seats_filled]
        test r0, r0
        jne  @filled
        call fill_seats
@filled:
        mov  r4, #0
@seat:  mov  r0, r4
        call load_seat
        add  r4, #1
        cmp  r4, #SEATS
        jne  @seat
        call first_seat
        st   [bar_at], r0
        call show_bar
        call bar_row                  ; the sign over the door
        ldw  w0, [w0+BAR_NAME]
        call get_short
        pushw w0
        box  0, 0, 128, 12, COLOR_PANEL
        mov  r0, #INK_WHITE
        st   [ink], r0
        popw w0
        mov  r2, #2
        call print_middle
        retf

; Copy a picture or its colors. In: w0 = asset, w1 = where to, w2 = how much, r6 = MEM_ kind.
load_picture:
        stw  [bar_record + COPY_ID], w0
        stw  [bar_record + COPY_TO], w1
        stw  [bar_record + COPY_COUNT], w2
        mov  r0, #MEM_ASSET
        st   [bar_record + COPY_SOURCE], r0
        st   [bar_record + COPY_DEST], r6
        movw w0, #bar_record
        stw  [COPY], w0
        ret

; Show the bar's colors. In: r0 = 1 for dark, while someone is talking, or 0.
shade_bar:
        pushw w2
        pushw w3
        push r0
        ld   r0, [pilot + PILOT_PLACE]
        ext  w0, r0
        shlw w0, #1
        addw w0, #bar_pectin_colors
        movw w1, #bar_shade
        movw w2, #BAR_SHADES
        mov  r6, #MEM_RAM
        call load_picture
        pop  r0
        test r0, r0
        jeq  @show
        movw w1, #bar_shade
@next:  ld   r0, [w1]
        mov  r4, r0
        shr  r0, #2
        shr  r4, #4
        add  r0, r4
        st   [w1], r0
        addw w1, #1
        cmpw w1, #bar_shade + BAR_SHADES * 4
        jne  @next
@show:  movw w0, #@record
        stw  [COPY], w0
        popw w3
        popw w2
        ret
@record:
        .byte MEM_RAM, MEM_RAM, 0, 0
        .word 0, bar_shade, 0, BAR_SHADES * 4, PALETTE + BAR_COLORS * 4, 0, 0, 0

; In: r0 = person. Out: w0 = the asset with their colors. Their face and their seated picture follow.
face_asset:
        call person_row
        ld   r0, [w0+PERSON_FACE]
        mov  r1, #3
        mul  w0, r0, r1
        addw w0, #marmalade_colors
        ret

; Load whoever sits in a seat. In: r0 = seat.
load_seat:
        pushw w2
        pushw w3
        mov  r7, r0
        call seat_row
        ld   r0, [w0+SEAT_PERSON]
        cmp  r0, #NOBODY
        jeq  @empty
        call face_asset
        pushw w0
        addw w0, #2
        mov  r3, r7
        shl  r3, #2                   ; 1,024 bytes to an image
        add  r3, #SEAT_IMAGES >> 8
        mov  r2, #0
        movw w2, #1
        mov  r6, #MEM_VIDEO
        call load_picture
        popw w0
        mov  r2, r7
        call load_face_colors
@empty: popw w3
        popw w2
        ret

; In: w0 = asset of someone's colors, r2 = the seat whose place in the palette they get.
load_face_colors:
        pushw w0
        ext  w0, r2
        shlw w0, #6
        addw w0, #PALETTE + SEAT_COLORS * 4
        movw w1, w0
        popw w0
        movw w2, #16
        mov  r6, #MEM_RAM
        jmp  load_picture

; Show someone's face at the left, large. In: r0 = person, r1 = the seat whose colors to use.
show_face:
        pushw w2
        pushw w3
        push r1
        call face_asset
        pop  r2
        push r2
        pushw w0
        call load_face_colors
        popw w0
        addw w0, #1
        movw w1, #FACE_IMAGES
        movw w2, #4
        mov  r6, #MEM_VIDEO
        call load_picture
        pop  r7
        shl  r7, #4
        add  r7, #SEAT_COLORS
        movw w2, #sprites
        mov  r6, #0
@next:  mov  r0, #4                   ; a quarter each, in reading order
        test r6, #1
        jeq  @left
        mov  r0, #36
@left:  st   [w2+SPRITE_X], r0
        mov  r0, #24
        test r6, #2
        jeq  @top
        mov  r0, #56
@top:   st   [w2+SPRITE_Y], r0
        mov  r0, r6
        shl  r0, #2
        add  r0, #FACE_IMAGES >> 8
        st   [w2+SPRITE_IMAGE + 1], r0
        st   [w2+SPRITE_COLOR], r7
        mov  r0, #SPRITE_ON | SPRITE_32X32 | SPRITE_LAYER2
        st   [w2+SPRITE_ATTR], r0
        addw w2, #8
        add  r6, #1
        cmp  r6, #4
        jne  @next
        popw w3
        popw w2
        ret

; ---- Looking around

; Out: r0 = the first seat with a job to offer, or else with someone in it, or else the keeper.
first_seat:
        mov  r0, #0
        movw w1, #seats
@job:   pushw w1
        ldw  w1, [w1+SEAT_JOB]
        cmpw w1, #0
        popw w1
        jne  @done
        addw w1, #SEAT_SIZE
        add  r0, #1
        cmp  r0, #SEATS
        jne  @job
        movw w1, #seats
        mov  r0, #0
@any:   push r4
        ld   r4, [w1]
        cmp  r4, #NOBODY
        pop  r4
        jne  @done
        addw w1, #SEAT_SIZE
        add  r0, #1
        cmp  r0, #SEATS
        jne  @any
@done:  ret                           ; SEATS is AT_KEEPER

; Draw the whole bar with everyone in it.
show_bar:
        pushw w2
        mov  r0, #BAR_LOOK
        st   [bar_state], r0
        call clear_sprites
        call clear_text
        mov  r0, #0
        call shade_bar
        movw w2, #sprites
        movw w1, #seats
        mov  r0, #0
@next:  push r0
        pushw w1
        push r0
        ld   r0, [w1+SEAT_PERSON]
        cmp  r0, #NOBODY
        pop  r0
        jeq  @empty
        push r0
        mov  r1, #SEAT_STEP
        mul  w0, r0, r1
        add  r0, #SEAT_X
        st   [w2+SPRITE_X], r0
        mov  r0, #SEAT_Y
        st   [w2+SPRITE_Y], r0
        pop  r0
        mov  r1, r0
        shl  r0, #2
        add  r0, #SEAT_IMAGES >> 8
        st   [w2+SPRITE_IMAGE + 1], r0
        shl  r1, #4
        add  r1, #SEAT_COLORS
        st   [w2+SPRITE_COLOR], r1
        mov  r0, #SPRITE_ON | SPRITE_32X32 | SPRITE_LAYER2
        st   [w2+SPRITE_ATTR], r0
@empty: popw w1
        addw w1, #SEAT_SIZE
        addw w2, #8
        pop  r0
        add  r0, #1
        cmp  r0, #SEATS
        jne  @next
        popw w2
; Continue into show_who.

; Say who the pointer is on.
show_who:
        box  0, 90, 128, 38, 0
        at   4, TALK_TOP, INK_LIME
        call who_is_there             ; w0 = name, w1 = a line about them
        pushw w1
        call get_short
        call print
        movw w0, #TEXT + (TALK_TOP + 9) * TEXT_WIDTH + 4
        stw  [cursor], w0
        mov  r0, #INK_GRAY
        st   [ink], r0
        popw w0
        call get_short
        call print
        ld   r0, [bar_at]
        cmp  r0, #AT_KEEPER
        jeq  @help
        call seat_row
        ldw  w0, [w0+SEAT_JOB]
        cmpw w0, #0
        jeq  @help
        at   4, TALK_TOP + 18, INK_WHITE
        movw w0, #@work
        call print
@help:  at   4, 119, INK_GRAY
        movw w0, #@keys
        jmp  print
@work:  .byte "Has a job for someone", 0
@keys:  .byte KEY_OK, " Talk   ", KEY_BACK, " Leave", 0

; Out: w0 and w1 = offsets of the name of who the pointer is on, and of a line about them.
who_is_there:
        ld   r0, [bar_at]
        cmp  r0, #AT_KEEPER
        jeq  @keeper
        call seat_row
        ld   r0, [w0+SEAT_PERSON]
        jmp  name_person
@keeper:
        call bar_row
        ldw  w1, [w0+BAR_NAME]
        ldw  w0, [w0+BAR_KEEPER]
        ret

; In: r0 = person. Out: the same.
name_person:
        call person_row
        ldw  w1, [w0+PERSON_ABOUT]
        ldw  w0, [w0+PERSON_NAME]
        ret

; An arrow bobs over whoever the pointer is on.
draw_bar_pointer:
        ld   r0, [bar_at]
        call bar_place                ; r0 = middle, r2 = top
        sub  r0, #4
        st   [sprites + 4 * 8 + SPRITE_X], r0
        ld   r0, [FRAME]
        shr  r0, #4
        and  r0, #1
        sub  r2, #9
        add  r0, r2
        st   [sprites + 4 * 8 + SPRITE_Y], r0
        mov  r0, #128                 ; down
        call heading_look
        or   r1, #SPRITE_ON | SPRITE_8X8 | SPRITE_LAYER3
        st   [sprites + 4 * 8 + SPRITE_ATTR], r1
        ext  w0, r0
        shlw w0, #6
        addw w0, #POINTER
        stw  [sprites + 4 * 8 + SPRITE_IMAGE], w0
        mov  r0, #MARK_LIME
        st   [sprites + 4 * 8 + SPRITE_COLOR], r0
        ret

; In: r0 = a seat or AT_KEEPER. Out: r0 = the middle of who is there, r2 = the top.
bar_place:
        cmp  r0, #AT_KEEPER
        jeq  @keeper
        mov  r1, #SEAT_STEP
        mul  w0, r0, r1
        add  r0, #SEAT_X + 16
        mov  r2, #SEAT_Y
        ret
@keeper:
        ld   r0, [pilot + PILOT_PLACE]
        ext  w0, r0
        shlw w0, #1
        addw w0, #bar_keepers
        ld   r2, [w0+1]
        ld   r0, [w0]
        ret

; Move the pointer to the next person that way, if there is one. In: r0 = bits of `menu`.
move_bar_pointer:
        pushw w2
        pushw w3
        mov  r7, r0
        ld   r0, [bar_at]
        call bar_place
        mov  r6, r0                   ; r6 = where it is
        mov  r5, #255                 ; r5 = the least distance so far
        mov  r4, #0
@next:  mov  r0, r4
        cmp  r0, #AT_KEEPER
        jeq  @some
        call seat_row
        ld   r0, [w0+SEAT_PERSON]
        cmp  r0, #NOBODY
        jeq  @other
@some:  mov  r0, r4
        call bar_place
        sub  r0, r6
        test r7, #MENU_RIGHT
        jne  @way
        neg  r0
@way:   test r0, r0
        jles @other
        cmp  r0, r5
        jgeu @other
        mov  r5, r0
        st   [bar_at], r4
@other: add  r4, #1
        cmp  r4, #AT_KEEPER + 1
        jne  @next
        popw w3
        popw w2
        box  0, 0, 128, 12, 0         ; the sign has been read
        mov  r0, #SOUND_PICK
        call play_sound
        jmp  show_who

; ---- A frame of it

.far run_bar:
        ld   r0, [bar_state]
        cmp  r0, #BAR_TALK
        jeq  @talk
        cmp  r0, #BAR_CHOOSE
        jeq  @choose
        call draw_bar_pointer
        ld   r0, [menu]
        test r0, #MENU_LEFT | MENU_RIGHT
        jne  @move
        test r0, #MENU_OK
        jne  @start
        test r0, #MENU_BACK
        jeq  @done
        call leave_bar
        retf
@move:  call move_bar_pointer
        retf
@start: mov  r0, #SOUND_OK
        call play_sound
        call start_talk
        retf
@talk:  ld   r0, [menu]
        test r0, #MENU_OK | MENU_BACK | MENU_RESUME
        jeq  @done
        mov  r0, #SOUND_PICK
        call play_sound
        call read_on
@done:  retf
@choose:
        call run_choices
        retf

; Give back what the bar has borrowed, save, and go on to the port's menu.
leave_bar:
        call clear_text
        call clear_sprites
        mov  r0, #0
        st   [LAYER2_COLOR], r0
        mov  r0, #MODE_TILES
        st   [LAYER0_MODE], r0
        st   [LAYER1_MODE], r0
        call load_flight_images
        call save_pilot
        mov  r0, #SOUND_PICK
        call play_sound
        mov  r0, #MODE_LANDED
        jmp  set_mode

; ---- Talking

; Say something, page by page. In: w0 = text in this bank or work RAM, r2 = what comes next.
say_this:
        st   [bar_next], r2
        stw  [talk_rest], w0
        mov  r0, #BAR_TALK
        st   [bar_state], r0
; Continue into show_talk.

show_talk:
        box  0, 90, 128, 38, 0
        at   4, TALK_TOP, INK_WHITE
        mov  r0, #119
        st   [wrap_right], r0
        ldw  w0, [talk_rest]
        mov  r2, #TALK_LINES
        call print_page
        stw  [talk_rest], w0
        at   120, TALK_TOP + 24, INK_LIME
        mov  r0, #ARROW_RIGHT
        jmp  print_char

read_on:
        ldw  w0, [talk_rest]
        ld   r0, [w0]
        test r0, r0
        jne  show_talk
        ld   r0, [bar_next]
        cmp  r0, #NEXT_CHOOSE
        jeq  start_choices
        cmp  r0, #NEXT_REPORT
        jeq  next_report
        jmp  show_bar

; Talk to whoever the pointer is on.
start_talk:
        pushw w2
        pushw w3
        call clear_sprites
        call clear_text
        call who_is_there
        call show_speaker
        ld   r0, [bar_at]
        cmp  r0, #AT_KEEPER
        jeq  @keeper
        mov  r0, #1
        call shade_bar
        ld   r0, [bar_at]
        call seat_row
        movw w2, w0
        ld   r0, [w2+SEAT_PERSON]
        ld   r1, [bar_at]
        call show_face
        ldw  w0, [w2+SEAT_JOB]
        cmpw w0, #0
        jeq  @idle
        call find_task
        stw  [bar_task], w0
        movw w3, w0
        addw w2, #SEAT_JOB
        stw  [about_job], w2
        call show_card
        mov  r0, #0
        st   [bar_choice], r0
        ldw  w0, [w3+TASK_OFFER]
        call get_speech
        mov  r2, #NEXT_CHOOSE
        jmp  @say
@idle:  ld   r0, [w2+SEAT_PERSON]
        call person_row
        ldw  w0, [w0+PERSON_SAYS]
        jmp  @any
@keeper:
        call show_sprites_of_bar
        call bar_row
        movw w2, w0
        ld   r0, [system + SYSTEM_SIDE]
        call standing_of
        ldw  w1, [w2+BAR_FRIENDS]
        cmp  r0, #TRUSTED
        jges @special
        ldw  w1, [w2+BAR_ENEMIES]
        cmp  r0, #WATCHED
        jles @special
        movw w1, #0
@special:
        movw w0, w1
        cmpw w0, #0
        jne  @any
        ldw  w0, [w2+BAR_SAYS]
@any:   call todays_text
        call get_speech
        mov  r2, #NEXT_LOOK
@say:   popw w3
        popw w2
        jmp  say_this

; Everyone stays in sight while the keeper talks.
show_sprites_of_bar:
        call show_bar
        call who_is_there
        jmp  show_speaker

; Choose from a list of texts: another one each day. In: w0 = list. Out: w0 = a text's offset.
todays_text:
        pushw w2
        movw w2, w0
        ldw  w0, [pilot + PILOT_DAY]
        ld   r2, [w2]
        mod  r0, w0, r2
        ext  w0, r0
        shlw w0, #1
        addw w0, w2
        ldw  w0, [w0+2]
        popw w2
        ret

; Print who is talking at the top. In: w0 and w1 = offsets of a name and a line about them.
show_speaker:
        pushw w1
        pushw w0
        box  0, 0, 128, 21, COLOR_PANEL
        at   4, 2, INK_LIME
        popw w0
        call get_short
        call print
        at   4, 11, INK_GRAY
        popw w0
        call get_short
        jmp  print

; What the job is, at the right. In: [bar_task], [about_job].
show_card:
        pushw w2
        pushw w3
        ldw  w2, [about_job]
        ldw  w3, [bar_task]
        mov  r0, #127
        st   [wrap_right], r0
        at   CARD_X, 23, INK_WHITE
        ldw  w0, [w3+TASK_TITLE]
        call get_short
        call print_wrapped
        at   CARD_X, 47, INK_LIME
        ld   r0, [w2+HELD_KIND]
        cmp  r0, #QUEST_ESCORT
        jeq  @escort
        cmp  r0, #QUEST_BOUNTY
        jeq  @bounty
        ld   r0, [w2+HELD_PLACE]
        callf wrap_place_name
        movw w0, #TEXT + 63 * TEXT_WIDTH + CARD_X
        stw  [cursor], w0
        mov  r0, #INK_GRAY
        st   [ink], r0
        ld   r0, [w3+TASK_TONS]
        ext  w0, r0
        call print_number
        movw w0, #@tons
        call print
        jmp  @way
@bounty:
        ld   r0, [w2+HELD_PLACE]
        call place_system
        callf print_system_name
@way:   movw w0, #TEXT + 71 * TEXT_WIDTH + CARD_X
        stw  [cursor], w0
        mov  r0, #INK_GRAY
        st   [ink], r0
        ld   r0, [w2+HELD_PLACE]
        call place_system
        call jumps_to
        test r0, r0
        jeq  @here
        callf print_jump_count
        jmp  @pay
@here:  movw w0, #@this
        call print
        jmp  @pay
@escort:
        movw w0, #@leaving
        call print_wrapped
@pay:   at   CARD_X, 79, INK_WHITE
        call print_pay
        popw w3
        popw w2
        ret
@tons:  .byte " tons", 0
@this:  .byte "This system", 0
@leaving: .byte "Leaves when you do", 0

print_pay:                            ; of [about_job], at the cursor
        ldw  w0, [about_job]
        ldw  w0, [w0+HELD_PAY]
        call print_number
        movw w0, #@unit
        jmp  print
@unit:  .byte " cr", 0

; ---- Answering

start_choices:
        pushw w2
        pushw w3
        mov  r0, #BAR_CHOOSE
        st   [bar_state], r0
        mov  r0, #0
        st   [bar_choices], r0
        mov  r0, #NO_ROW
        st   [chosen_row], r0
        box  0, 90, 128, 38, 0
        ldw  w3, [bar_task]
        ldw  w0, [w3+TASK_YES]
        movw w1, #@yes
        mov  r4, #0
        call add_choice
        ldw  w0, [w3+TASK_ASK]
        cmpw w0, #0
        jeq  @no
        mov  r4, #1
        call add_choice
        ldw  w0, [w3+TASK_ASK + 4]
        cmpw w0, #0
        jeq  @no
        mov  r4, #2
        call add_choice
@no:    ldw  w0, [w3+TASK_NO]
        movw w1, #@never
        mov  r4, #3
        call add_choice
        ld   r0, [bar_choice]         ; still where it was, if this follows a reply
        call point_at_choice
        popw w3
        popw w2
        ret
@yes:   .byte "I'll do it.", 0
@never: .byte "Not today.", 0

; Add a line to choose. In: w0 = its offset, or 0 for the text in w1, r4 = what it does.
add_choice:
        pushw w1
        pushw w0
        ld   r0, [bar_choices]
        ext  w1, r0
        addw w1, #bar_answers
        st   [w1], r4
        call choice_row
        mov  r0, #12
        call set_cursor
        mov  r0, #INK_WHITE
        st   [ink], r0
        ld   r0, [bar_choices]
        add  r0, #1
        st   [bar_choices], r0
        popw w0
        popw w1
        cmpw w0, #0
        jeq  @usual
        call get_short
        jmp  print
@usual: movw w0, w1
        jmp  print

; In: r0 = line. Out: r2 = its row of pixels.
choice_row:
        mov  r1, #CHOICE_STEP
        mul  w1, r0, r1
        add  r2, #TALK_TOP
        ret

; In: r0 = line.
point_at_choice:
        st   [bar_choice], r0
        call choice_row
        mov  r0, r2
        jmp  show_choice

run_choices:
        ld   r0, [menu]
        ld   r1, [bar_choice]
        ld   r2, [bar_choices]
        test r0, #MENU_UP
        jeq  @down
        sub  r1, #1
        jgeu @moved
        mov  r1, r2
        sub  r1, #1
        jmp  @moved
@down:  test r0, #MENU_DOWN
        jeq  @other
        add  r1, #1
        cmp  r1, r2
        jltu @moved
        mov  r1, #0
@moved: mov  r0, r1
        call point_at_choice
        mov  r0, #SOUND_PICK
        jmp  play_sound
@other: test r0, #MENU_BACK
        jne  @never
        test r0, #MENU_OK
        jeq  @done
        ext  w0, r1
        addw w0, #bar_answers
        ld   r0, [w0]
        test r0, r0
        jeq  accept_job
        cmp  r0, #3
        jeq  @never
        shl  r0, #2                   ; the reply comes 2 bytes after what is said
        ext  w0, r0
        ldw  w1, [bar_task]
        addw w0, w1
        ldw  w0, [w0+TASK_ASK - 2]
        call get_speech
        pushw w0
        mov  r0, #SOUND_PICK
        call play_sound
        popw w0
        mov  r2, #NEXT_CHOOSE
        jmp  say_this
@never: mov  r0, #SOUND_PICK
        call play_sound
        jmp  show_bar
@done:  ret

accept_job:
        pushw w2
        ld   r0, [bar_at]
        call seat_row
        movw w2, w0
        call take_job
        popw w2
        cmpw w0, #0
        jne  @cannot
        mov  r0, #SOUND_BUY
        call play_sound
        ldw  w1, [bar_task]
        ldw  w0, [w1+TASK_TAKEN]
        cmpw w0, #0
        jeq  @plain
        call get_speech
        mov  r2, #NEXT_LOOK
        jmp  say_this
@plain: movw w0, #@luck
        mov  r2, #NEXT_LOOK
        jmp  say_this
@cannot:
        pushw w0
        mov  r0, #SOUND_NO
        call play_sound
        popw w0
        mov  r2, #NEXT_CHOOSE
        jmp  say_this
@luck:  .byte "Good luck out there.", 0

; ---- Hearing about a job that has ended

; Let the client of the next such job speak, or go on to the port if there is none.
next_report:
        pushw w2
        pushw w3
        movw w2, #pilot + PILOT_JOBS
@next:  ld   r0, [w2+HELD_STATE]
        cmp  r0, #STATE_DONE
        jgeu @found
        addw w2, #HELD_SIZE
        cmpw w2, #pilot + PILOT_JOBS + JOBS_MOST * HELD_SIZE
        jne  @next
        popw w3
        popw w2
        jmp  leave_bar
@found: stw  [about_job], w2
        ldw  w0, [w2+HELD_KEY]
        call find_task
        stw  [bar_task], w0
        movw w3, w0
        call clear_sprites
        call clear_text
        mov  r0, #1
        call shade_bar
        ld   r0, [w3+TASK_FROM]
        call name_person
        call show_speaker
        ld   r0, [w3+TASK_FROM]
        mov  r1, #0
        call show_face
        call show_result
        ldw  w1, [w3+TASK_DONE]
        ld   r0, [w2+HELD_STATE]
        cmp  r0, #STATE_DONE
        mov  r0, #SOUND_SELL
        jeq  @say
        ldw  w1, [w3+TASK_FAILED]
        mov  r0, #SOUND_NO
@say:   pushw w1
        call play_sound
        popw w0
        call get_speech
        call settle_job
        popw w3
        popw w2
        movw w0, #speech
        mov  r2, #NEXT_REPORT
        jmp  say_this

; How a job ended, at the right: its title, pay, and who liked it. In: w2 = held job, w3 = task.
show_result:
        pushw w3
        mov  r0, #127
        st   [wrap_right], r0
        at   CARD_X, 23, INK_WHITE
        ldw  w0, [w3+TASK_TITLE]
        call get_short
        call print_wrapped
        ld   r0, [w2+HELD_STATE]
        cmp  r0, #STATE_DONE
        jne  @failed
        at   CARD_X, 47, INK_LIME
        call print_pay
        jmp  @sides
@failed:
        at   CARD_X, 47, INK_RED
        movw w0, #@lost
        call print
@sides: mov  r0, #0
        mov  r2, #47
@side:  st   [result_side], r0
        push r2
        ld   r1, [w3+TASK_STANDING]
        ld   r0, [w2+HELD_STATE]
        cmp  r0, #STATE_DONE
        jeq  @sign
        test r1, r1                   ; only what it would have earned is lost
        jles @same
        neg  r1
@sign:  test r1, r1
        jeq  @same
        mov  r0, #INK_LIME
        jgts @ink
        mov  r0, #INK_RED
@ink:   st   [ink], r0
        pop  r2
        add  r2, #8
        push r2
        mov  r0, #CARD_X
        call set_cursor
        mov  r0, #'+'
        ld   r1, [ink]
        cmp  r1, #INK_LIME
        jeq  @plus
        mov  r0, #'-'
@plus:  call print_char
        mov  r0, #' '
        call print_char
        ld   r0, [result_side]
        ext  w0, r0
        shlw w0, #1
        addw w0, #@names
        ldw  w0, [w0]
        call print
@same:  pop  r2
        addw w3, #1
        ld   r0, [result_side]
        add  r0, #1
        cmp  r0, #4
        jne  @side
        popw w3
        ret
@lost:  .byte "Failed", 0
@names: .word @accord, @unset, @bloom, @skimmers
@accord: .byte "Accord", 0
@unset: .byte "Unset", 0
@bloom: .byte "Bloom", 0
@skimmers: .byte "Skimmers", 0
        .var result_side, 1

; For the port's menu: how many jobs the pilot has.
.far print_bar_line:
        call bar_row
        cmpw w0, #0
        jeq  @none
        ldw  w0, [w0+BAR_NAME]
        call get_short
        call print
        movw w0, #TEXT + 119 * TEXT_WIDTH + 4
        stw  [cursor], w0
        mov  r0, #0
        movw w1, #pilot + PILOT_JOBS
@next:  push r4
        ld   r4, [w1+HELD_STATE]
        test r4, r4
        pop  r4
        jeq  @free
        add  r0, #1
@free:  addw w1, #HELD_SIZE
        cmpw w1, #pilot + PILOT_JOBS + JOBS_MOST * HELD_SIZE
        jne  @next
        push r0
        movw w0, #@jobs
        call print
        pop  r0
        ext  w0, r0
        call print_number
        movw w0, #@of
        call print
        retf
@none:  movw w0, #@closed
        call print
        retf
@jobs:  .byte "Your jobs: ", 0
@of:    .byte " of 3", 0
@closed: .byte "Not at this port", 0
