; The screens around the flying: title, pause, landing and losing.

        .var choice, 1                ; the line of the menu the cursor is on
        .var drift, 2                 ; moves the sky behind the title

; ---- The title

TITLE_CONTINUE = 0
TITLE_NEW      = 1
TITLE_ONCE     = 2
TITLE_MENU     = 3                    ; for `title_screen`
TITLE_SURE     = 4
        .var title_screen, 1
        .var has_save, 1
        .var title_place, 1

.far enter_title:
        call clear_sprites
        call clear_text
        call load_pilot
        mov  r0, #0
        jne  @saved
        mov  r0, #1
@saved: st   [has_save], r0
        test r0, r0
        jne  @kept
        call new_pilot                ; so that there is something to show
@kept:  mov  r1, #TITLE_CONTINUE
        ld   r0, [has_save]
        test r0, r0
        jne  @first
        mov  r1, #TITLE_NEW
@first: st   [choice], r1
        ld   r0, [pilot + PILOT_SYSTEM]
        callf load_system
        call draw_title
        retf

draw_title:
        mov  r0, #TITLE_MENU
        st   [title_screen], r0
        call clear_text
        draw_image logo_images, first=0, to=video(TEXT)
        draw_image logo_images, first=1, to=video(TEXT + 32)
        draw_image logo_images, first=2, to=video(TEXT + 64)
        draw_image logo_images, first=3, to=video(TEXT + 96)
        draw_image logo_images, first=4, to=video(TEXT + 32 * TEXT_WIDTH)
        draw_image logo_images, first=5, to=video(TEXT + 32 * TEXT_WIDTH + 32)
        draw_image logo_images, first=6, to=video(TEXT + 32 * TEXT_WIDTH + 64)
        draw_image logo_images, first=7, to=video(TEXT + 32 * TEXT_WIDTH + 96)
        ld   r0, [has_save]
        test r0, r0
        jeq  @new
        say  "Continue", 40, 80
@new:   say  "New pilot", 40, 91
        say  "New pilot, one life", 40, 102
        ret

.far run_title:
        ldw  w0, [drift]
        addw w0, #1
        stw  [drift], w0
        stw  [camera_x], w0
        movw w0, #0
        stw  [camera_y], w0
        ld   r0, [title_screen]
        cmp  r0, #TITLE_SURE
        jeq  @sure

        ld   r0, [menu]
        ld   r1, [choice]
        test r0, #MENU_UP
        jeq  @down
        cmp  r1, #TITLE_NEW
        jgtu @up
        cmp  r1, #TITLE_CONTINUE
        jeq  @pick
        ld   r2, [has_save]
        test r2, r2
        jeq  @pick
@up:    sub  r1, #1
        jmp  @moved
@down:  test r0, #MENU_DOWN
        jeq  @pick
        cmp  r1, #TITLE_ONCE
        jeq  @pick
        add  r1, #1
@moved: st   [choice], r1
        mov  r0, #SOUND_PICK
        call play_sound
@pick:  call draw_choice
        ld   r0, [menu]
        test r0, #MENU_OK | MENU_RESUME
        jeq  @done
        ldw  w0, [FRAME]              ; a different game each time
        stw  [SEED], w0
        ld   r0, [choice]
        cmp  r0, #TITLE_CONTINUE
        jeq  @start
        ld   r0, [has_save]
        test r0, r0
        jeq  @make
        mov  r0, #TITLE_SURE
        st   [title_screen], r0
        call clear_text
        call clear_sprites
        say_middle "Your saved pilot", 40
        say_middle "will be replaced.", 50
        movw w0, #@replace
        mov  r2, #74
        call print_middle
        movw w0, #@keep
        mov  r2, #86
        call print_middle
        mov  r0, #SOUND_ALERT
        call play_sound
@done:  retf

@sure:  ld   r0, [menu]
        test r0, #MENU_BACK
        jne  @back
        test r0, #MENU_OK
        jeq  @done
@make:  ld   r0, [choice]
        sub  r0, #TITLE_NEW
        call new_pilot
        call refill
        call save_pilot
@start: mov  r0, #SOUND_OK
        call play_sound
        mov  r0, #MODE_LANDED
        call set_mode
        retf
@back:  call draw_title
        retf
@replace: .byte KEY_OK, " Replace", 0
@keep:  .byte KEY_BACK, " Keep", 0

; Point at the chosen line with a small ship.
draw_choice:
        ld   r0, [choice]
        mov  r1, #11
        mul  w0, r0, r1
        add  r0, #76
        st   [sprites + SPRITE_Y], r0
        mov  r0, #20
        st   [sprites + SPRITE_X], r0
        movw w0, #SHIP_IMAGES + 8 * 256 ; a Droplet facing right
        stw  [sprites + SPRITE_IMAGE], w0
        mov  r0, #LIVERY_COLORS + SIDE_PLAYER * 8
        st   [sprites + SPRITE_COLOR], r0
        mov  r0, #SPRITE_ON | SPRITE_16X16 | SPRITE_LAYER3
        st   [sprites + SPRITE_ATTR], r0
        ret

; ---- Pause: the ship on one page, and the controls on the other

        .var page, 1

.far enter_pause:
        call clear_sprites
        mov  r0, #0
        st   [page], r0
        call draw_status
        retf

.far run_pause:
        ld   r0, [menu]
        test r0, #MENU_LEFT | MENU_RIGHT
        jeq  @leave
        mov  r0, #SOUND_PICK
        call play_sound
        ld   r0, [page]
        xor  r0, #1
        st   [page], r0
        jeq  @status
        call draw_help
        retf
@status:
        call draw_status
        retf
@leave: test r0, #MENU_OK | MENU_BACK | MENU_RESUME
        jeq  @done
        mov  r0, #SOUND_PICK
        call play_sound
        mov  r0, #MODE_FLY
        call set_mode
@done:  retf

draw_status:
        call clear_text
        say_middle "PAUSED", 3, ink=INK_LIME
        say  "Ship", 6, 18, ink=INK_GRAY
        at   60, 18
        ld   r0, [pilot + PILOT_HULL]
        call hull_name
        call print
        say  "Shield", 6, 28, ink=INK_GRAY
        at   60, 28
        ld   r0, [ships + SHIP_SHIELD]
        ld   r1, [ships + SHIP_STATS + STAT_SHIELD]
        call print_part
        say  "Armor", 6, 38, ink=INK_GRAY
        at   60, 38
        ld   r0, [ships + SHIP_ARMOR]
        ld   r1, [ships + SHIP_STATS + STAT_ARMOR]
        call print_part
        say  "Missiles", 6, 48, ink=INK_GRAY
        at   60, 48
        ld   r0, [ships + SHIP_MISSILES]
        ld   r1, [ships + SHIP_STATS + STAT_MISSILES]
        call print_part
        say  "Credits", 6, 62, ink=INK_GRAY
        at   60, 62
        movw w0, #pilot + PILOT_CREDITS
        call print_long
        say  "Destroyed", 6, 72, ink=INK_GRAY
        at   60, 72
        ldw  w0, [pilot + PILOT_KILLS]
        call print_number
        say  "Day", 6, 82, ink=INK_GRAY
        at   60, 82
        ldw  w0, [pilot + PILOT_DAY]
        call print_number
        say  "System", 6, 92, ink=INK_GRAY
        at   60, 92
        ld   r0, [pilot + PILOT_SYSTEM]
        callf print_system_name
        movw w0, #@help
        mov  r2, #114
        call print_middle
        ret
@help:  .byte KEY_LEFT, " ", KEY_RIGHT, " Controls   ", KEY_PAUSE, " Resume", 0

; Print "r0 of r1".
print_part:
        push r1
        ext  w0, r0
        call print_number
        movw w0, #@of
        call print
        pop  r1
        ext  w0, r1
        jmp  print_number
@of:    .byte " of ", 0

draw_help:
        call clear_text
        say_middle "CONTROLS", 3, ink=INK_LIME
        pushw w2
        movw w2, #help_lines
        movw w0, #TEXT + 16 * TEXT_WIDTH + 6
        stw  [cursor], w0
        mov  r0, #INK_WHITE
        st   [ink], r0
@next:  ldw  w0, [cursor]
        pushw w0
        ld   r0, [w2]
        call print_any
        popw w0
        pushw w0
        addw w0, #34
        stw  [cursor], w0
        ldw  w0, [w2+1]
        call print
        popw w0
        addw w0, #TEXT_WIDTH * 9
        stw  [cursor], w0
        addw w2, #3
        cmpw w2, #help_lines + 11 * 3
        jne  @next
        popw w2
        ret

        .macro help key, text
        .byte \key
        .word \text
        .endm
help_lines:
        help KEY_LEFT, @left
        help KEY_RIGHT, @right
        help KEY_THRUST, @thrust
        help KEY_REVERSE, @reverse
        help KEY_LASER, @laser
        help KEY_MISSILE, @missile
        help KEY_TARGET, @target
        help KEY_LAND, @land
        help KEY_MAP, @map
        help KEY_WARP, @warp
        help KEY_PAUSE, @pause
@left:    .byte "Turn left", 0
@right:   .byte "Turn right", 0
@thrust:  .byte "Thrust", 0
@reverse: .byte "Face backward", 0
@laser:   .byte "Laser", 0
@missile: .byte "Missile", 0
@target:  .byte "Next target", 0
@land:    .byte "Land, or next place", 0
@map:     .byte "Galaxy map", 0
@warp:    .byte "Warp along course", 0
@pause:   .byte "Pause", 0

; ---- Landed

.far enter_landed:
        call clear_sprites
        call clear_text
        movw w0, #0
        stw  [camera_x], w0
        stw  [camera_y], w0
        ld   r0, [pilot + PILOT_SYSTEM]
        callf load_system
        call show_landed_place
        at   4, 4, INK_LIME
        ld   r0, [pilot + PILOT_PLACE]
        callf print_place_name
        at   4, 14, INK_GRAY
        ld   r0, [system + SYSTEM_SIDE]
        call side_name
        call print
        at   4, 26, INK_GRAY
        ld   r0, [pilot + PILOT_SYSTEM]
        callf print_system_name
        movw w0, #@system
        call print
        at   4, 52, INK_WHITE
        mov  r0, #126
        st   [wrap_right], r0
        ld   r0, [pilot + PILOT_PLACE]
        callf print_place_about
        box  4, 98, 120, 1, COLOR_GAUGE
        say  "Repaired, refueled and saved.", 4, 102, ink=INK_GRAY
        at   4, 114, INK_WHITE
        movw w0, #@help
        call print
        retf
@system: .byte " system", 0
@help:  .byte KEY_OK, " Take off", 0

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

.far run_landed:
        ld   r0, [menu]
        test r0, #MENU_OK
        jeq  @done
        mov  r0, #SOUND_OK
        call play_sound
        callf take_off
@done:  retf

; ---- Lost

.far enter_lost:
        call clear_sprites
        call clear_text
        say_middle "Your ship was lost.", 44, ink=INK_RED
        ld   r0, [pilot + PILOT_ONCE]
        test r0, r0
        jne  @once
        say_middle "You wake up in a jar,", 60
        say_middle "back where you last landed.", 70
        jmp  @help
@once:  call erase_pilot
        say_middle "That was your one life.", 60
@help:  movw w0, #@continue
        mov  r2, #94
        call print_middle
        retf
@continue: .byte KEY_OK, " Continue", 0

.far run_lost:
        ld   r0, [menu]
        test r0, #MENU_OK
        jeq  @done
        call load_pilot
        mov  r0, #MODE_LANDED
        jeq  @go
        mov  r0, #MODE_TITLE          ; nothing is saved any more
@go:    call set_mode
@done:  retf
