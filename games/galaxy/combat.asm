; Weapons, damage and targets.

SHOT_KIND     = BODY_KIND             ; its weapon plus 1
SHOT_LIFE     = 13                    ; frames left
SHOT_OWNER    = 14                    ; address of the ship that fired it, or 0 if that is gone
SHOT_TARGET   = 16                    ; address of the ship it was aimed at, or 0
SHOT_SIZE     = 18
SHOTS         = 32

AIM_HELP      = 13                    ; how far a laser bends toward its target, in 1/256 turns
MISSILE_TURN  = 4                     ; the most a missile turns in a frame

        .var shots, SHOTS * SHOT_SIZE
        .var attacker, 2              ; the ship whose shot is hitting something, or 0

; Fire whatever the ship's controls ask for, if it is ready. In: w2 = ship.
use_weapons:
        ld   r0, [w2+SHIP_RELOAD]
        test r0, r0
        jeq  @laser
        sub  r0, #1
        st   [w2+SHIP_RELOAD], r0
        jmp  @second
@laser: ld   r0, [w2+SHIP_CONTROLS]
        test r0, #STEER_LASER
        jeq  @second
        ld   r0, [w2+SHIP_STATS + STAT_LASER]
        call fire
        ld   r0, [w2+SHIP_STATS + STAT_LASER]
        call weapon_row
        ld   r0, [w0+WEAPON_RELOAD]
        cmpw w2, #ships
        jeq  @reload
        mov  r1, r0                   ; other pilots are slower on the trigger
        shr  r1, #1
        add  r0, r1
@reload:
        st   [w2+SHIP_RELOAD], r0
@second:
        ld   r0, [w2+SHIP_RELOAD_2]
        test r0, r0
        jeq  @missile
        sub  r0, #1
        st   [w2+SHIP_RELOAD_2], r0
        ret
@missile:
        ld   r0, [w2+SHIP_CONTROLS]
        test r0, #STEER_MISSILE
        jeq  @done
        mov  r0, #30                  ; also how long until it can fail again
        st   [w2+SHIP_RELOAD_2], r0
        ld   r0, [w2+SHIP_MISSILES]
        test r0, r0
        jeq  @empty
        ldw  w0, [w2+SHIP_TARGET]
        cmpw w0, #0
        jeq  @blind
        ld   r0, [w2+SHIP_MISSILES]
        sub  r0, #1
        st   [w2+SHIP_MISSILES], r0
        mov  r0, #WEAPON_MISSILE
        call fire
        mov  r0, #WEAPON_MISSILE
        call weapon_row
        ld   r0, [w0+WEAPON_RELOAD]
        st   [w2+SHIP_RELOAD_2], r0
@done:  ret
@empty: cmpw w2, #ships
        jne  @done
        announce "No missiles left"
        jmp  @no
@blind: cmpw w2, #ships
        jne  @done
        movw w0, #pick_target_text
        call show_message
@no:    mov  r0, #SOUND_NO
        jmp  play_sound

pick_target_text: .byte "Pick a target first: ", KEY_TARGET, 0

; In: w0 = a message in this bank.
show_message:
        pushw w0
        call start_message
        popw w0
        jmp  add_message

        .var fire_weapon, 1           ; fire's own
        .var fire_heading, 1

; Fire a weapon. In: w2 = ship, r0 = weapon.
fire:
        st   [fire_weapon], r0
        pushw w3
        movw w3, #shots
@find:  ld   r0, [w3]
        test r0, r0
        jeq  @found
        addw w3, #SHOT_SIZE
        cmpw w3, #shots + SHOTS * SHOT_SIZE
        jne  @find
        popw w3                       ; too many already
        ret
@found: ld   r0, [w2+BODY_HEADING]
        st   [fire_heading], r0
        cmpw w2, #ships
        jne  @other
        ld   r1, [fire_weapon]
        cmp  r1, #WEAPON_MISSILE
        jeq  @other
        call take_aim                 ; the player's lasers go where the sight says
        ld   r0, [aim_heading]
        st   [fire_heading], r0
        ldw  w0, [w2+SHIP_TARGET]
        stw  [w3+SHOT_TARGET], w0
        jmp  @aimed
@other: ldw  w0, [w2+SHIP_TARGET]
        stw  [w3+SHOT_TARGET], w0
        cmpw w0, #0
        jeq  @aimed
        ld   r1, [fire_weapon]
        cmp  r1, #WEAPON_MISSILE
        jeq  @aimed
        pushw w3                      ; bend a laser toward its target, if it nearly points there
        ldw  w3, [w2+SHIP_TARGET]
        call lead_target
        popw w3
        ld   r1, [w2+BODY_HEADING]
        mov  r2, r0
        sub  r2, r1
        add  r2, #AIM_HELP
        cmp  r2, #AIM_HELP * 2 + 1
        jgeu @aimed
        st   [fire_heading], r0
@aimed: ld   r0, [fire_weapon]
        add  r0, #1
        st   [w3+SHOT_KIND], r0
        ld   r0, [fire_heading]
        st   [w3+BODY_HEADING], r0
        stw  [w3+SHOT_OWNER], w2
        ldw  w0, [w2+BODY_X]          ; start where the ship is
        stw  [w3+BODY_X], w0
        ldw  w0, [w2+BODY_X + 2]
        stw  [w3+BODY_X + 2], w0
        ldw  w0, [w2+BODY_X + 4]
        stw  [w3+BODY_X + 4], w0
        ld   r0, [fire_heading]       ; and move to its nose
        ld   r1, [w2+SHIP_STATS + STAT_RADIUS]
        call step_along
        call nudge_effect
        ld   r0, [fire_weapon]
        call weapon_row
        ld   r2, [w0+WEAPON_LIFE]
        st   [w3+SHOT_LIFE], r2
        ld   r1, [w0+WEAPON_SPEED]
        ld   r0, [fire_heading]
        call step_along
        pushw w1
        ldw  w1, [w2+BODY_VX]
        addw w0, w1
        stw  [w3+BODY_VX], w0
        popw w0
        ldw  w1, [w2+BODY_VY]
        addw w0, w1
        stw  [w3+BODY_VY], w0
        popw w3

        call is_near
        jeq  @quiet
        ld   r0, [fire_weapon]
        ext  w0, r0
        addw w0, #fire_sounds
        ld   r0, [w0]
        test r0, r0
        jne  @sound
        cmpw w2, #ships
        jeq  @sound                   ; SOUND_LASER is 0
        mov  r0, #SOUND_FOE
@sound: jmp  play_sound
@quiet: ret
fire_sounds: .byte SOUND_LASER, SOUND_HEAVY, SOUND_MISSILE

; Is a body near enough to hear? In: w2 = body. Out: Z=0 if so.
is_near:
        ldw  w0, [w2+PIXEL_X]
        ldw  w1, [camera_x]
        subw w0, w1
        addw w0, #48
        cmpw w0, #224
        jgeu @no
        ldw  w0, [w2+PIXEL_Y]
        ldw  w1, [camera_y]
        subw w0, w1
        addw w0, #48
        cmpw w0, #224
        jgeu @no
        mov  r0, #1
        test r0, r0
        ret
@no:    mov  r0, #0
        test r0, r0
        ret

; ---- The player's aim

SIGHT_DOTS    = 38                    ; in the line ahead of the ship
SIGHT_GAP     = 3                     ; pixels between them
SIGHT_MARK    = 5                     ; sprites in the mark on a ship

        .var aim_ship, 2              ; the ship that a laser would hit if fired now, or 0
        .var aim_heading, 1           ; the way that laser would go
        .var aim_length, 1            ; and how far, in pixels
        .var aim_off, 1               ; take_aim's own: how far the best one is from dead ahead
        .var aim_reach, 1

; Work out where the player's laser would go now. It bends toward a ship that is nearly dead ahead,
; if it can reach it. Everything that shows or uses the player's aim starts here.
take_aim:
        pushw w2
        pushw w3
        ld   r0, [ships + BODY_HEADING]
        st   [aim_heading], r0
        movw w0, #0
        stw  [aim_ship], w0
        mov  r0, #AIM_HELP + 1
        st   [aim_off], r0
        ld   r0, [ships + SHIP_STATS + STAT_LASER]
        call weapon_row
        ld   r2, [w0+WEAPON_SPEED]
        ld   r3, [w0+WEAPON_LIFE]
        mul  w0, r2, r3
        shrw w0, #5
        st   [aim_reach], r0
        st   [aim_length], r0
        movw w2, #ships
        movw w3, #ships + SHIP_SIZE
@ship:  ld   r0, [w3+SHIP_HULL]
        test r0, r0
        jeq  @next
        ld   r0, [w3+SHIP_HOSTILE]    ; shots pass through anyone else
        test r0, r0
        jne  @fair
        ldw  w0, [ships + SHIP_TARGET]
        cmpw w0, w3
        jne  @next
@fair:  call lead_target
        call lead_again
        push r0
        ld   r1, [ships + BODY_HEADING]
        sub  r0, r1
        test r0, r0
        jges @off
        neg  r0
@off:   ld   r1, [aim_off]
        cmp  r0, r1
        jgeu @worse
        push r0
        ldw  w0, [lead_x]
        ldw  w1, [lead_y]
        call distance
        ld   r2, [aim_reach]
        mov  r3, #0
        cmpw w0, w1
        jgtu @far
        st   [aim_length], r0
        pop  r0
        st   [aim_off], r0
        stw  [aim_ship], w3
        pop  r0
        st   [aim_heading], r0
        jmp  @next
@far:   pop  r0
@worse: pop  r0
@next:  addw w3, #SHIP_SIZE
        cmpw w3, #ships + SHIPS * SHIP_SIZE
        jne  @ship
        popw w3
        popw w2
        ret

        .var sight_x, 2               ; draw_sight's own: 128ths of pixels from the ship to a dot
        .var sight_y, 2
        .var sight_step_x, 2
        .var sight_step_y, 2
        .var sight_length, 1
        .var sight_color, 1

; Draw a line where the player's laser would go, and mark the ship it would hit.
draw_sight:
        pushw w2
        pushw w3
        movw w3, #sprites + sprites_sight * 8
        ld   r0, [ships + SHIP_HULL]
        test r0, r0
        jeq  @hide
        ld   r0, [warp_state]
        test r0, r0
        jne  @hide
        call take_aim
        ld   r0, [aim_heading]
        ld   r1, [ships + SHIP_STATS + STAT_RADIUS]
        add  r1, #4                   ; a little ahead of its nose
        st   [sight_length], r1
        call step_along
        stw  [sight_x], w0
        stw  [sight_y], w1
        ld   r0, [aim_heading]
        mov  r1, #SIGHT_GAP
        call step_along
        stw  [sight_step_x], w0
        stw  [sight_step_y], w1
        mov  r0, #MARK_GRAY
        ldw  w1, [aim_ship]
        cmpw w1, #0
        jeq  @color
        mov  r0, #MARK_RED
@color: st   [sight_color], r0
@dot:   ld   r0, [sight_length]
        ld   r1, [aim_length]
        cmp  r0, r1
        jgtu @mark
        add  r0, #SIGHT_GAP
        st   [sight_length], r0
        ldw  w0, [sight_x]
        ldw  w1, [sight_step_x]
        addw w1, w0
        stw  [sight_x], w1
        sarw w0, #7
        ldw  w1, [ships + SHIP_SCREEN_X]
        add  r0, r2
        st   [w3+SPRITE_X], r0        ; past 127 it wraps to where nobody sees it
        ldw  w0, [sight_y]
        ldw  w1, [sight_step_y]
        addw w1, w0
        stw  [sight_y], w1
        sarw w0, #7
        ldw  w1, [ships + SHIP_SCREEN_Y]
        add  r0, r2
        st   [w3+SPRITE_Y], r0
        movw w0, #MARK_DOT
        ld   r2, [sight_color]
        call @show
        cmpw w3, #sprites + (sprites_sight + SIGHT_DOTS) * 8
        jne  @dot

@mark:  ldw  w2, [aim_ship]
        cmpw w2, #0
        jeq  @hide
        ldw  w0, [w2+SHIP_SCREEN_X]
        cmpw w0, #128
        jgeu @hide
        ldw  w0, [w2+SHIP_SCREEN_Y]
        cmpw w0, #128
        jgeu @hide
        movw w1, #@glow               ; red around a white middle, to show up on any hull
@part:  ld   r0, [w1]
        ld   r1, [w2+SHIP_SCREEN_X]
        add  r0, r1
        st   [w3+SPRITE_X], r0
        ld   r0, [w1+1]
        ld   r1, [w2+SHIP_SCREEN_Y]
        add  r0, r1
        st   [w3+SPRITE_Y], r0
        pushw w1
        ld   r2, [w1+2]
        movw w0, #MARK_SQUARE
        call @show
        popw w1
        addw w1, #3
        cmpw w1, #@glow + SIGHT_MARK * 3
        jne  @part
@hide:  mov  r0, #0
@rest:  cmpw w3, #sprites + (sprites_sight + SIGHT_DOTS + SIGHT_MARK) * 8
        jeq  @done
        st   [w3+SPRITE_ATTR], r0
        addw w3, #8
        jmp  @rest
@done:  popw w3
        popw w2
        ret
@glow:  .byte -1, -3, MARK_RED        ; from the ship's center to each part, and its color
        .byte -3, -1, MARK_RED
        .byte 1, -1, MARK_RED
        .byte -1, 1, MARK_RED
        .byte -1, -1, MARK_WHITE
; In: w0 = image, r2 = color, w3 = sprite, which moves on to the next.
@show:  stw  [w3+SPRITE_IMAGE], w0
        st   [w3+SPRITE_COLOR], r2
        mov  r0, #SPRITE_ON | SPRITE_4X4 | SPRITE_LAYER2
        st   [w3+SPRITE_ATTR], r0
        addw w3, #8
        ret

        .var gap_x, 2                 ; lead_target's own: how far its target is now
        .var gap_y, 2
        .var lead_x, 2
        .var lead_y, 2                ; when done, the point it chose, in pixels from the ship

; Where to aim a laser so that it meets a moving ship. In: w2 = ship, w3 = its target.
; Out: r0 = heading.
lead_target:
        ldw  w0, [w3+PIXEL_X]
        ldw  w1, [w2+PIXEL_X]
        subw w0, w1
        stw  [gap_x], w0
        stw  [lead_x], w0
        ldw  w0, [w3+PIXEL_Y]
        ldw  w1, [w2+PIXEL_Y]
        subw w0, w1
        stw  [gap_y], w0
        stw  [lead_y], w0

; Do it again from the point the last try chose, which is nearer the truth when that is much
; closer or further than the target is now. The player's aim needs this. Others can do without.
lead_again:
        ldw  w0, [lead_x]
        ldw  w1, [lead_y]
        call distance
        shrw w0, #1                   ; shots cover about 7/2 pixels a frame: x 9/32 is close
        movw w1, w0
        shrw w1, #3
        addw w0, w1
        shrw w0, #1
        cmpw w0, #60
        jltu @near
        movw w0, #60
@near:  pushw w3
        push r0
        ldw  w0, [w3+BODY_VX]         ; how far it gets in that time, seen from the ship
        ldw  w1, [w2+BODY_VX]
        subw w0, w1
        mov  r2, r1                   ; in 1/16 pixels per frame
        pop  r3
        push r3
        muls w0, r2, r3
        sarw w0, #4
        ldw  w1, [gap_x]
        addw w0, w1
        stw  [lead_x], w0
        ldw  w0, [w3+BODY_VY]
        ldw  w1, [w2+BODY_VY]
        subw w0, w1
        mov  r2, r1
        pop  r3
        muls w0, r2, r3
        sarw w0, #4
        ldw  w1, [gap_y]
        addw w1, w0
        stw  [lead_y], w1
        popw w3
        ldw  w0, [lead_x]
        jmp  heading_to

; Move every shot, and see what it hits.
run_shots:
        pushw w2
        movw w2, #shots
@next:  ld   r0, [w2+SHOT_KIND]
        test r0, r0
        jeq  @done
        call run_shot
@done:  addw w2, #SHOT_SIZE
        cmpw w2, #shots + SHOTS * SHOT_SIZE
        jne  @next
        popw w2
        ret

; In: w2 = shot.
run_shot:
        ld   r0, [w2+SHOT_LIFE]
        sub  r0, #1
        st   [w2+SHOT_LIFE], r0
        jne  @alive
        ld   r0, [w2+SHOT_KIND]
        cmp  r0, #WEAPON_MISSILE + 1
        jne  @end
        mov  r0, #PUFF
        movw w1, w2
        call add_effect
@end:   mov  r0, #0
        st   [w2+SHOT_KIND], r0
        ret
@alive: ld   r0, [w2+SHOT_KIND]
        cmp  r0, #WEAPON_MISSILE + 1
        jne  @move
        call home_in
@move:  call move_body
        pushw w3
        ldw  w0, [w2+SHOT_OWNER]
        cmpw w0, #ships
        jeq  @search
        ldw  w3, [w2+SHOT_TARGET]     ; other ships only hit what they aimed at
        cmpw w3, #0
        jeq  @miss
        call touches
        jne  @hit
        jmp  @miss
@search:                              ; the player hits foes, and the target whoever it is
        movw w3, #ships + SHIP_SIZE
@ship:  ld   r0, [w3+SHIP_HULL]
        test r0, r0
        jeq  @other
        ld   r0, [w3+SHIP_HOSTILE]
        test r0, r0
        jne  @fair
        ldw  w0, [w2+SHOT_TARGET]
        cmpw w0, w3
        jne  @other
@fair:  call touches
        jne  @hit
@other: addw w3, #SHIP_SIZE
        cmpw w3, #ships + SHIPS * SHIP_SIZE
        jne  @ship
@miss:  popw w3
        ret
@hit:   ldw  w0, [w2+SHOT_OWNER]
        stw  [attacker], w0
        mov  r0, #SPARK
        mov  r1, #3
        mov  r2, #30
        call burst
        ld   r0, [w2+SHOT_KIND]
        sub  r0, #1
        cmp  r0, #WEAPON_MISSILE
        jne  @hurt
        mov  r0, #BLAST
        movw w1, w2
        call add_effect
        mov  r0, #WEAPON_MISSILE
@hurt:  call weapon_row
        ld   r0, [w0+WEAPON_DAMAGE]
        push r0
        mov  r0, #0
        st   [w2+SHOT_KIND], r0
        pop  r0
        pushw w2
        movw w2, w3
        call hurt_ship
        popw w2
        popw w3
        ret

; Does a shot touch a ship? In: w2 = shot, w3 = ship. Out: Z=0 if so.
touches:
        ldw  w0, [w3+PIXEL_X]
        ldw  w1, [w2+PIXEL_X]
        subw w0, w1
        ld   r2, [w3+SHIP_STATS + STAT_RADIUS]
        mov  r3, #0
        addw w0, w1
        shlw w1, #1
        cmpw w0, w1
        jgtu @no
        ldw  w0, [w3+PIXEL_Y]
        ldw  w1, [w2+PIXEL_Y]
        subw w0, w1
        ld   r2, [w3+SHIP_STATS + STAT_RADIUS]
        mov  r3, #0
        addw w0, w1
        shlw w1, #1
        cmpw w0, w1
        jgtu @no
        test r2, r2                   ; twice the radius, so not 0
        ret
@no:    mov  r0, #0
        test r0, r0
        ret

; Steer a missile toward its target. In: w2 = missile.
home_in:
        pushw w3
        ldw  w3, [w2+SHOT_TARGET]
        cmpw w3, #0
        jeq  @fly
        ldw  w0, [w3+PIXEL_X]
        ldw  w1, [w2+PIXEL_X]
        subw w0, w1
        pushw w0
        ldw  w1, [w3+PIXEL_Y]
        ldw  w0, [w2+PIXEL_Y]
        subw w1, w0
        popw w0
        call heading_to
        ld   r1, [w2+BODY_HEADING]
        sub  r0, r1                   ; wraps, so its sign gives the shorter way
        test r0, r0
        jlts @left
        cmp  r0, #MISSILE_TURN
        jleu @turn
        mov  r0, #MISSILE_TURN
        jmp  @turn
@left:  cmp  r0, #-MISSILE_TURN
        jgeu @turn
        mov  r0, #-MISSILE_TURN
@turn:  add  r1, r0
        st   [w2+BODY_HEADING], r1
@fly:   mov  r0, #WEAPON_MISSILE
        call weapon_row
        ld   r1, [w0+WEAPON_SPEED]
        ld   r0, [w2+BODY_HEADING]
        call step_along
        stw  [w2+BODY_VX], w0
        stw  [w2+BODY_VY], w1
        ld   r0, [w2+SHOT_LIFE]
        and  r0, #3
        jne  @done
        mov  r0, #PUFF
        movw w1, w2
        call add_effect
        movw w3, w0
        movw w0, #0
        stw  [w3+BODY_VX], w0
        stw  [w3+BODY_VY], w0
@done:  popw w3
        ret

; ---- Damage

; In: w2 = the ship that is hit, r0 = damage, [attacker] = who fired, or 0.
hurt_ship:
        ld   r1, [w2+SHIP_HULL]
        test r1, r1
        jeq  @done
        mov  r1, #4
        st   [w2+SHIP_FLASH], r1
        ld   r1, [w2+SHIP_SHIELD]
        cmp  r1, r0
        jltu @pierce
        sub  r1, r0
        st   [w2+SHIP_SHIELD], r1
        jmp  @live
@pierce:
        sub  r0, r1                   ; what the shield could not stop
        mov  r1, #0
        st   [w2+SHIP_SHIELD], r1
        ld   r1, [w2+SHIP_ARMOR]
        cmp  r1, r0
        jleu destroy_ship
        sub  r1, r0
        st   [w2+SHIP_ARMOR], r1
@live:  call take_offense
        mov  r0, #SOUND_HURT
        cmpw w2, #ships
        jeq  play_sound
        call is_near
        jeq  @done
        mov  r0, #SOUND_HIT
        jmp  play_sound
@done:  ret

; A ship that is hit remembers who did it. In: w2 = ship, [attacker].
take_offense:
        ldw  w0, [attacker]
        cmpw w0, #0
        jeq  @done
        cmpw w0, #ships
        jne  @target
        ld   r1, [w2+SHIP_HOSTILE]
        test r1, r1
        jne  @target
        call anger_side
        ldw  w0, [attacker]
@target:
        ldw  w1, [w2+SHIP_TARGET]
        cmpw w1, #0
        jne  @done
        stw  [w2+SHIP_TARGET], w0
@done:  ret

; The player hit someone who was not hostile. They are now, and so are their side's patrols.
; In: w2 = the ship.
anger_side:
        mov  r0, #1
        st   [w2+SHIP_HOSTILE], r0
        ld   r0, [w2+SHIP_SIDE]
        mov  r1, #FIRST_SHOT
        test r0, r0
        jne  @blame
        mov  r0, #SIDE_ACCORD         ; the Accord speaks for those who have nobody
        mov  r1, #FIRST_SHOT_CIVIL
@blame: call change_standing
        ld   r0, [w2+SHIP_SIDE]
        movw w1, #ships + SHIP_SIZE
        pushw w2
@next:  ld   r4, [w1+SHIP_SIDE]
        cmp  r4, r0
        jne  @other
        ld   r4, [w1+SHIP_JOB]
        cmp  r4, #JOB_PATROL
        jne  @other
        mov  r4, #1
        st   [w1+SHIP_HOSTILE], r4
@other: addw w1, #SHIP_SIZE
        cmpw w1, #ships + SHIPS * SHIP_SIZE
        jne  @next
        popw w2
        ret

; In: w2 = ship, [attacker].
destroy_ship:
        pushw w3
        mov  r0, #GOO
        mov  r1, #9
        mov  r2, #36
        call burst
        mov  r0, #SPARK
        mov  r1, #6
        mov  r2, #60
        call burst
        mov  r0, #BLAST
        mov  r1, #1
        ld   r3, [w2+SHIP_HULL]
        cmp  r3, #HULL_TUREEN
        jne  @blast
        mov  r1, #6
@blast: mov  r2, #24
        call burst
        call is_near
        jeq  @quiet
        mov  r0, #SOUND_BLAST
        ld   r1, [w2+SHIP_HULL]
        cmp  r1, #HULL_TUREEN
        jne  @sound
        mov  r0, #SOUND_BIG
@sound: call play_sound
@quiet: call forget_ship
        cmpw w2, #ships
        jeq  @player
        ldw  w0, [attacker]
        cmpw w0, #ships
        jne  @gone
        call reward_player
@gone:  cmpw w2, #ships
        jeq  @empty
        mov  r0, #0
        call ship_gone
        call drop_jar
@empty: mov  r0, #0
        st   [w2+SHIP_HULL], r0
        popw w3
        ret
@player:
        mov  r0, #SOUND_BIG
        call play_sound
        mov  r0, #150
        st   [death_timer], r0
        mov  r0, #140
        st   [white_flash], r0
        jmp  @gone

; Nobody can aim at a ship that is gone. In: w2 = ship.
forget_ship:
        pushw w3
        movw w0, #0
        movw w3, #ships
@ship:  ldw  w1, [w3+SHIP_TARGET]
        cmpw w1, w2
        jne  @next
        stw  [w3+SHIP_TARGET], w0
@next:  addw w3, #SHIP_SIZE
        cmpw w3, #ships + SHIPS * SHIP_SIZE
        jne  @ship
        movw w3, #shots
@shot:  ldw  w1, [w3+SHOT_TARGET]
        cmpw w1, w2
        jne  @owner
        stw  [w3+SHOT_TARGET], w0
@owner: ldw  w1, [w3+SHOT_OWNER]
        cmpw w1, w2
        jne  @other
        stw  [w3+SHOT_OWNER], w0
@other: addw w3, #SHOT_SIZE
        cmpw w3, #shots + SHOTS * SHOT_SIZE
        jne  @shot
        popw w3
        ret

; The player destroyed a ship. Skimmers are worth a bounty. In: w2 = ship.
reward_player:
        pushw w3
        ldw  w0, [pilot + PILOT_KILLS]
        addw w0, #1
        stw  [pilot + PILOT_KILLS], w0
        call start_message
        ld   r0, [w2+SHIP_ROLE]
        sub  r0, #ROLE_WANTED
        cmp  r0, #JOBS_MOST
        jltu @wanted
        ld   r0, [w2+SHIP_SIDE]
        call judge_kill
        ld   r0, [w2+SHIP_HULL]
        call hull_name
        call add_message
        movw w0, #destroyed_text
        call add_message
        ld   r0, [w2+SHIP_SIDE]
        cmp  r0, #SIDE_SKIMMER
        jne  @done
        ld   r0, [w2+SHIP_HULL]
        call hull_row
        ld   r2, [w0+HULL_BOUNTY]
        mov  r3, #10
        mul  w3, r2, r3
        movw w0, w3
        call add_credits
        movw w0, #bounty_text
        call add_message
        movw w0, w3
        call add_message_number
        movw w0, #credits_text
        call add_message
@done:  popw w3
        ret
@wanted:                              ; whoever offered the job settles the rest
        push r0
        call raise_message
        pop  r0
        callf job_ship_name
        call add_message
        movw w0, #paid_text
        call add_message
        popw w3
        ret
paid_text:      .byte " destroyed. Land anywhere to be paid", 0
destroyed_text: .byte " destroyed", 0
bounty_text:    .byte ": bounty ", 0
credits_text:   .byte " cr", 0

; ---- Choosing a target

; Pick the nearest foe if there is no target, and otherwise the next ship.
next_target:
        pushw w2
        mov  r0, #SOUND_PICK
        call play_sound
        ldw  w2, [ships + SHIP_TARGET]
        cmpw w2, #0
        jne  @cycle
        movw w2, #ships
        call find_enemy
        ldw  w0, [ships + SHIP_TARGET]
        cmpw w0, #0
        jne  @done
        movw w2, #ships
@cycle: mov  r0, #SHIPS
@next:  addw w2, #SHIP_SIZE
        cmpw w2, #ships + SHIPS * SHIP_SIZE
        jne  @look
        movw w2, #ships
@look:  sub  r0, #1
        jeq  @done                    ; nobody else is here
        cmpw w2, #ships
        jeq  @next
        ld   r1, [w2+SHIP_HULL]
        test r1, r1
        jeq  @next
        ldw  w1, [escort_ship]        ; not the one to keep safe
        cmpw w1, w2
        jeq  @next
        stw  [ships + SHIP_TARGET], w2
@done:  popw w2
        ret

draw_shots:
        pushw w2
        pushw w3
        movw w2, #shots
        movw w3, #sprites + sprites_shot * 8
@next:  ld   r0, [w2+SHOT_KIND]
        test r0, r0
        jeq  @hide
        call draw_shot
        jmp  @done
@hide:  st   [w3+SPRITE_ATTR], r0
@done:  addw w3, #8
        addw w2, #SHOT_SIZE
        cmpw w2, #shots + SHOTS * SHOT_SIZE
        jne  @next
        popw w3
        popw w2
        ret

; In: w2 = shot, w3 = sprite.
draw_shot:
        ldw  w0, [w2+PIXEL_X]
        ldw  w1, [camera_x]
        subw w0, w1
        subw w0, #4
        st   [w3+SPRITE_X], r0
        addw w0, #7
        cmpw w0, #135
        jgeu @hide
        ldw  w0, [w2+PIXEL_Y]
        ldw  w1, [camera_y]
        subw w0, w1
        subw w0, #4
        st   [w3+SPRITE_Y], r0
        addw w0, #7
        cmpw w0, #135
        jgeu @hide
        ld   r0, [w2+BODY_HEADING]
        call heading_look
        or   r1, #SPRITE_ON | SPRITE_8X8 | SPRITE_LAYER2
        st   [w3+SPRITE_ATTR], r1
        mov  r1, #2                   ; pointed images: bolt, foe's bolt, missile
        ld   r2, [w2+SHOT_KIND]
        cmp  r2, #WEAPON_MISSILE + 1
        jeq  @kind
        mov  r1, #0
        ldw  w1, [w2+SHOT_OWNER]
        cmpw w1, #ships
        jeq  @kind
        mov  r1, #1
@kind:  mov  r2, #9
        mul  w1, r1, r2
        add  r0, r2
        ext  w0, r0
        shlw w0, #6
        addw w0, #POINTED_IMAGES
        stw  [w3+SPRITE_IMAGE], w0
        ret
@hide:  mov  r0, #0
        st   [w3+SPRITE_ATTR], r0
        ret
