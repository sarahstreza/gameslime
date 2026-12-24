; Everything that moves in space: ships, shots and effects.
;
; Each is a record that starts the same way. Positions are in pixels, with 1/256ths in the first
; byte; the 16 bits after it are the whole pixels. Speeds are in 1/4096 pixels per frame.

BODY_KIND     = 0                     ; 0 if this record is free
BODY_X        = 2                     ; 3 bytes
BODY_Y        = 5
PIXEL_X       = BODY_X + 1            ; the whole pixels
PIXEL_Y       = BODY_Y + 1
BODY_VX       = 8
BODY_VY       = 10
BODY_HEADING  = 12

SHIP_HULL     = BODY_KIND
SHIP_SIDE     = 1
SHIP_CONTROLS = 13                    ; the bits of `steer`
SHIP_SHIELD   = 14
SHIP_ARMOR    = 15
SHIP_MISSILES = 16
SHIP_RELOAD   = 17                    ; frames until it can fire again
SHIP_RELOAD_2 = 18                    ; the same for missiles
SHIP_REGEN    = 19                    ; frames until the shield grows
SHIP_FLASH    = 20                    ; frames it still shows white after a hit
SHIP_HOSTILE  = 21                    ; 1 if it fights the player
SHIP_TARGET   = 22                    ; address of the ship it wants to hit, or 0
SHIP_JOB      = 24
SHIP_GOAL     = 25                    ; which place it is flying to
SHIP_EVADE    = 26                    ; frames of flying straight on after a close pass
SHIP_CLOCK    = 27                    ; counts frames, so that ships do not all think at once
SHIP_SCREEN_X = 28                    ; its center on screen, 16 bits
SHIP_SCREEN_Y = 30
SHIP_STATS    = 32                    ; a copy of its hull's
SHIP_ROLE     = 41                    ; ROLE_, in missions.asm
SHIP_SIZE     = 42
SHIPS         = 10

EFFECT_AGE    = 1
EFFECT_COLOR  = 12
EFFECT_SIZE   = 14
EFFECTS       = 40

PUFF          = 1                     ; the kinds of effects, in the order of `effect_looks`
GOO           = 2
SPARK         = 3
BLAST         = 4

        .var ships, SHIPS * SHIP_SIZE ; the player is the first
        .var effects, (EFFECTS + 1) * EFFECT_SIZE ; the last one is never shown
        .var next_effect, 2

        .var look_x, 2                ; how far the camera is ahead of the player, in 1/256 pixels
        .var look_y, 2
        .var death_timer, 1
        .var turn_way, 1              ; ease_turn's own: which way the player is turning
        .var turn_time, 1             ; and for how many frames, up to 255
TURN_EASE     = 2                     ; the turn grows by 1/256 of a circle every 4 frames

; Sprites, from back to front.
PLACE_SPRITES  = sprites_place * 8
sprites_place  = 0
sprites_effect = 8
sprites_shot   = 48
sprites_ship   = 80
sprites_jar    = 112                  ; 90 to 111 are the marks in hud.asm
sprites_sight  = 116                  ; the line, then the mark on a ship: up to 158

; ---- Starting to fly

; Take off from where the pilot landed.
.far take_off:
        pushw w2
        mov  r0, #0
        st   [port_choice], r0        ; the next port starts at the top of its menu
        st   [seats_filled], r0       ; and its bar has other people in it
        ld   r0, [pilot + PILOT_SYSTEM]
        callf load_system
        call empty_space
        call make_player
        ld   r0, [pilot + PILOT_PLACE]
        ld   r1, [system + SYSTEM_PLACE]
        sub  r0, r1
        call place_here
        movw w2, w0
        ldw  w0, [w2+HERE_X]
        stw  [ships + PIXEL_X], w0
        ldw  w0, [w2+HERE_Y]
        stw  [ships + PIXEL_Y], w0
        call reset_camera
        mov  r0, #1
        st   [leaving_port], r0
        call place_missions
        call fill_system
        mov  r1, #COURSE_NONE         ; aim for the other place here, if there is one
        ld   r0, [system + SYSTEM_PLACES]
        cmp  r0, #2
        jne  @course
        ld   r0, [pilot + PILOT_PLACE]
        ld   r1, [system + SYSTEM_PLACE]
        sub  r0, r1
        xor  r0, #1
        st   [course_to], r0
        mov  r1, #COURSE_PLACE
@course:
        st   [course], r1
        mov  r0, #MODE_FLY
        call set_mode
        popw w2
        retf

; Remove every shot and effect, and every ship but the player's.
empty_space:
        fill_bytes 0, (SHIPS - 1) * SHIP_SIZE, to=ram(ships + SHIP_SIZE)
        fill_bytes 0, SHOTS * SHOT_SIZE, to=ram(shots)
        fill_bytes 0, EFFECTS * EFFECT_SIZE, to=ram(effects)
        fill_bytes 0, JARS * JAR_SIZE, to=ram(jars)
        movw w0, #effects
        stw  [next_effect], w0
        mov  r0, #0
        st   [warp_state], r0
        ret

; Make the player's ship from the pilot's record, with its parts.
make_player:
        pushw w2
        movw w2, #ships
        ld   r0, [pilot + PILOT_HULL]
        mov  r1, #SIDE_PLAYER
        call make_ship
        movw w1, #own
        movw w2, #ships + SHIP_STATS
@stat:  ld   r0, [w1]
        st   [w2], r0
        addw w1, #1
        addw w2, #1
        cmpw w1, #own + STATS
        jne  @stat
        ld   r0, [own + STAT_SHIELD]
        st   [ships + SHIP_SHIELD], r0
        ld   r0, [pilot + PILOT_ARMOR]
        st   [ships + SHIP_ARMOR], r0
        ld   r0, [pilot + PILOT_MISSILES]
        st   [ships + SHIP_MISSILES], r0
        popw w2
        ret

; Fill in a new ship, whole and at rest. In: w2 = ship, r0 = hull, r1 = side.
make_ship:
        pushw w3
        mov  r6, r0
        mov  r7, r1
        movw w0, w2
        mov  r2, #SHIP_SIZE
        mov  r3, #0
@clear: st   [w0], r3
        addw w0, #1
        sub  r2, #1
        jne  @clear
        st   [w2+SHIP_HULL], r6
        st   [w2+SHIP_SIDE], r7
        mov  r0, r6
        call hull_row
        movw w3, w2
        mov  r2, #STATS
@copy:  ld   r3, [w0]
        st   [w3+SHIP_STATS], r3
        addw w0, #1
        addw w3, #1
        sub  r2, #1
        jne  @copy
        ld   r0, [w2+SHIP_STATS + STAT_SHIELD]
        st   [w2+SHIP_SHIELD], r0
        ld   r0, [w2+SHIP_STATS + STAT_ARMOR]
        st   [w2+SHIP_ARMOR], r0
        ld   r0, [w2+SHIP_STATS + STAT_MISSILES]
        st   [w2+SHIP_MISSILES], r0
        popw w3
        ret

; Find room for a new ship. In: r0 = hull, r1 = side. Out: w0 = the ship, or 0 if space is full.
new_ship:
        pushw w2
        movw w2, #ships + SHIP_SIZE
@find:  ld   r2, [w2+SHIP_HULL]
        test r2, r2
        jeq  @found
        addw w2, #SHIP_SIZE
        cmpw w2, #ships + SHIPS * SHIP_SIZE
        jne  @find
        movw w0, #0
        popw w2
        ret
@found: call make_ship
        movw w0, w2
        popw w2
        ret

; ---- A frame of flight

.far enter_flight:
        call clear_sprites            ; other screens use the same ones for other images
        call clear_text
        callf redraw_hud
        ld   r0, [steer]              ; the button that closed a menu should not fire
        and  r0, #STEER_LASER | STEER_MISSILE
        st   [still_held], r0
        retf
        .var still_held, 1            ; weapons that wait until their button has been let go

.far run_flight:
        callf draw_hud
        call command_player
        ld   r0, [mode]
        cmp  r0, #MODE_FLY
        jne  @done                    ; another mode takes over
        call gather_fuel
        call run_ships
        call run_shots
        call run_jars
        call run_traffic
        call run_missions
        call move_camera
        call draw_places
        call draw_ships
        call draw_sight
        call draw_shots
        call run_effects
        callf draw_marks
@done:  retf

; Fill the tank very slowly, so that nobody is ever stranded: a jump's worth in about a minute.
gather_fuel:
        ld   r0, [ships + SHIP_HULL]
        test r0, r0
        jeq  @done
        ld   r1, [FRAME]
        and  r1, #127
        jne  @done
        ld   r1, [own + OWN_FUEL]
        ld   r0, [pilot + PILOT_FUEL]
        cmp  r0, r1
        jgeu @done
        add  r0, #1
        st   [pilot + PILOT_FUEL], r0
@done:  ret

; Follow the player's orders, or count down to the end if the ship is gone.
command_player:
        ld   r0, [ships + SHIP_HULL]
        test r0, r0
        jeq  @gone
        ld   r0, [warp_state]
        test r0, r0
        jne  run_warp
        ld   r0, [steer]
        ld   r1, [still_held]
        and  r1, r0
        st   [still_held], r1
        xor  r0, r1
        st   [ships + SHIP_CONTROLS], r0
        ld   r0, [orders]
        test r0, #ORDER_TARGET
        jne  next_target
        test r0, #ORDER_LAND
        jne  land_or_choose
        test r0, #ORDER_WARP
        jne  start_warp
        test r0, #ORDER_MAP
        jne  @map
        test r0, #ORDER_PAUSE
        jne  @pause
        ret
@map:   mov  r0, #MODE_MAP
        jmp  @leave
@pause: mov  r0, #MODE_PAUSE
@leave: push r0
        mov  r0, #0
        call set_engine
        pop  r0
        jmp  set_mode
@gone:  mov  r0, #0
        call set_engine
        ld   r0, [death_timer]
        sub  r0, #1
        st   [death_timer], r0
        jne  @wait
        mov  r0, #MODE_LOST
        jmp  set_mode
@wait:  ret

run_ships:
        pushw w2
        movw w2, #ships
        ld   r0, [w2+SHIP_HULL]
        test r0, r0
        jeq  @next
        call fly_ship
        ld   r0, [ships + SHIP_CONTROLS]
        shr  r0, #2                   ; STEER_THRUST
        and  r0, #1
        call set_engine
@next:  addw w2, #SHIP_SIZE
        cmpw w2, #ships + SHIPS * SHIP_SIZE
        jeq  @done
        ld   r0, [w2+SHIP_HULL]
        test r0, r0
        jeq  @next
        call think
        ld   r0, [w2+SHIP_HULL]       ; it may have landed
        test r0, r0
        jeq  @next
        call fly_ship
        jmp  @next
@done:  popw w2
        ret

; Turn, push, shoot and move a ship as its controls say. In: w2 = ship.
fly_ship:
        ld   r0, [w2+SHIP_CONTROLS]
        ld   r1, [w2+BODY_HEADING]
        ld   r2, [w2+SHIP_STATS + STAT_TURN]
        cmpw w2, #ships
        jne  @left
        call ease_turn
@left:  test r0, #STEER_LEFT
        jeq  @right
        sub  r1, r2
@right: test r0, #STEER_RIGHT
        jeq  @turned
        add  r1, r2
@turned:
        st   [w2+BODY_HEADING], r1
        test r0, #STEER_LEFT | STEER_RIGHT
        jne  @thrust
        test r0, #STEER_REVERSE
        jeq  @thrust
        call face_backward
@thrust:
        ld   r0, [w2+SHIP_CONTROLS]
        test r0, #STEER_THRUST
        jeq  @shield
        call push_ship
@shield:
        ld   r0, [w2+SHIP_SHIELD]
        ld   r1, [w2+SHIP_STATS + STAT_SHIELD]
        cmp  r0, r1
        jgeu @flash
        ld   r1, [w2+SHIP_REGEN]
        test r1, r1
        jeq  @grow
        sub  r1, #1
        st   [w2+SHIP_REGEN], r1
        jmp  @flash
@grow:  add  r0, #1
        st   [w2+SHIP_SHIELD], r0
        ld   r1, [w2+SHIP_STATS + STAT_REGEN]
        st   [w2+SHIP_REGEN], r1
@flash: ld   r0, [w2+SHIP_FLASH]
        test r0, r0
        jeq  @shoot
        sub  r0, #1
        st   [w2+SHIP_FLASH], r0
@shoot: call use_weapons
; Continue into move_body.

; Move by one frame. In: w2 = a ship, shot or effect.
move_body:
        pushw w3
        ldw  w0, [w2+BODY_VX]
        sarw w0, #4                   ; to 1/256 pixels
        mov  r2, r1
        sar  r2, #7                   ; its sign, for the third byte
        ldw  w3, [w2+BODY_X]
        addw w3, w0
        stw  [w2+BODY_X], w3
        ld   r0, [w2+BODY_X + 2]
        adc  r0, r2                   ; loads and stores have kept the carry
        st   [w2+BODY_X + 2], r0
        ldw  w0, [w2+BODY_VY]
        sarw w0, #4
        mov  r2, r1
        sar  r2, #7
        ldw  w3, [w2+BODY_Y]
        addw w3, w0
        stw  [w2+BODY_Y], w3
        ld   r0, [w2+BODY_Y + 2]
        adc  r0, r2
        st   [w2+BODY_Y + 2], r0
        popw w3
        ret

;
; The player's ship starts to turn slowly, so that a tap moves its nose only a little and it can be
; aimed. In: r0 = controls, r2 = the ship's full turn. Out: r2 = how far to turn. Changes r3 only.
ease_turn:
        push r0
        and  r0, #STEER_LEFT | STEER_RIGHT
        ld   r3, [turn_way]
        st   [turn_way], r0
        cmp  r0, r3
        jeq  @on
        mov  r3, #0                   ; it has just started, or changed its mind
        jmp  @turn
@on:    ld   r3, [turn_time]
        add  r3, #1
        jne  @turn
        mov  r3, #255
@turn:  st   [turn_time], r3
        shr  r3, #TURN_EASE
        add  r3, #1
        cmp  r3, r2
        jgeu @full
        mov  r2, r3
@full:  pop  r0
        ret

; Turn toward the way back along the ship's path. In: w2 = ship.
face_backward:
        ldw  w0, [w2+BODY_VX]
        ldw  w1, [w2+BODY_VY]
        call distance
        cmpw w0, #200
        jltu @done                    ; as good as standing still
        ldw  w0, [w2+BODY_VX]
        negate r0, r1, w0
        ldw  w1, [w2+BODY_VY]
        negate r2, r3, w1
        call heading_to
        jmp  turn_toward
@done:  ret

; Turn by at most one frame's worth. In: w2 = ship, r0 = heading. Out: r0 = how far is left, 0-128.
turn_toward:
        ld   r1, [w2+BODY_HEADING]
        ld   r2, [w2+SHIP_STATS + STAT_TURN]
        mov  r3, r0
        sub  r0, r1                   ; wraps, so its sign gives the shorter way
        test r0, r0
        jlts @left
        sub  r0, r2
        jltu @there
        add  r1, r2
        st   [w2+BODY_HEADING], r1
        ret
@left:  neg  r0
        sub  r0, r2
        jltu @there
        sub  r1, r2
        st   [w2+BODY_HEADING], r1
        ret
@there: st   [w2+BODY_HEADING], r3
        mov  r0, #0
        ret

; Push a ship along its heading, up to its top speed, and leave a puff. In: w2 = ship.
push_ship:
        pushw w3
        ld   r0, [w2+BODY_HEADING]
        ld   r1, [w2+SHIP_STATS + STAT_ACCEL]
        call step_along
        sarw w0, #6
        sarw w1, #6
        ldw  w3, [w2+BODY_VX]
        addw w3, w0
        stw  [w2+BODY_VX], w3
        ldw  w3, [w2+BODY_VY]
        addw w3, w1
        stw  [w2+BODY_VY], w3

; Compare squares, in 1/32 pixels per frame.
        ldw  w0, [w2+BODY_VX]
        call square_speed
        movw w3, w0
        ldw  w0, [w2+BODY_VY]
        call square_speed
        addw w3, w0
        jltu @over
        ld   r0, [w2+SHIP_STATS + STAT_SPEED]
        mul  w0, r0, r0
        cmpw w3, w0
        jleu @puff
@over:  ldw  w0, [w2+BODY_VX]
        movw w1, w0
        sarw w1, #5
        subw w0, w1
        stw  [w2+BODY_VX], w0
        ldw  w0, [w2+BODY_VY]
        movw w1, w0
        sarw w1, #5
        subw w0, w1
        stw  [w2+BODY_VY], w0
@puff:  ld   r0, [FRAME]
        and  r0, #3
        jne  @done
        mov  r0, #PUFF
        movw w1, w2
        call add_effect
        movw w3, w0
        ld   r0, [w2+BODY_HEADING]    ; from the back, and falling behind
        add  r0, #128
        ld   r1, [w2+SHIP_STATS + STAT_RADIUS]
        call step_along
        call nudge_effect
        ld   r0, [RANDOM]
        and  r0, #15
        sub  r0, #8
        ld   r1, [w2+BODY_HEADING]
        add  r0, r1
        add  r0, #128
        mov  r1, #26
        call step_along
        call push_effect
@done:  popw w3
        ret

; In: w0 = speed along one axis. Out: w0 = its square, in 1/32 pixels per frame.
square_speed:
        test r1, r1
        jges @plus
        negate r0, r1, w0
@plus:  shrw w0, #7
        cmpw w0, #181                 ; two squares of this still fit in 16 bits
        jltu @fits
        mov  r0, #181
@fits:  mov  r1, r0
        mul  w0, r0, r1
        ret

; ---- Effects: puffs, goo, sparks and blasts. They only look nice, and when there are too many
; the oldest goes.

effect_looks:                         ; first image, bytes in each, frames each shows, images, size, half its width
        .word SMALL_IMAGES
        .byte 16, 4, 4, SPRITE_ON | SPRITE_4X4 | SPRITE_LAYER2, 2, 0
        .word SMALL_IMAGES + 64
        .byte 16, 9, 4, SPRITE_ON | SPRITE_4X4 | SPRITE_LAYER2, 2, 0
        .word SMALL_IMAGES + 128
        .byte 16, 4, 4, SPRITE_ON | SPRITE_4X4 | SPRITE_LAYER2, 2, 0
        .word BLAST_IMAGES
        .byte 0, 5, 6, SPRITE_ON | SPRITE_16X16 | SPRITE_LAYER2, 8, 0 ; 0 stands for 256

; Add an effect that moves along with a body. In: r0 = kind, w1 = body. Out: w0 = the effect,
; or a spare record that is never shown if this would be off screen.
add_effect:
        pushw w2
        pushw w3
        movw w3, w1
        mov  r4, r0
        ldw  w0, [w3+PIXEL_X]
        ldw  w1, [camera_x]
        subw w0, w1
        addw w0, #24
        cmpw w0, #176
        jgeu @hidden
        ldw  w0, [w3+PIXEL_Y]
        ldw  w1, [camera_y]
        subw w0, w1
        addw w0, #24
        cmpw w0, #176
        jgeu @hidden
        ldw  w0, [next_effect]
        movw w1, w0
        addw w1, #EFFECT_SIZE
        cmpw w1, #effects + EFFECTS * EFFECT_SIZE
        jne  @room
        movw w1, #effects
@room:  stw  [next_effect], w1
        st   [w0], r4
        mov  r4, #0
        st   [w0+EFFECT_AGE], r4
        st   [w0+EFFECT_COLOR], r4
        ldw  w1, [w3+2]
        stw  [w0+2], w1
        ldw  w1, [w3+4]
        stw  [w0+4], w1
        ldw  w1, [w3+6]
        stw  [w0+6], w1
        ldw  w1, [w3+8]
        stw  [w0+8], w1
        ldw  w1, [w3+10]
        stw  [w0+10], w1
        popw w3
        popw w2
        ret
@hidden:
        movw w0, #effects + EFFECTS * EFFECT_SIZE
        popw w3
        popw w2
        ret

; Move an effect. In: w3 = effect, w0 and w1 = 128ths of pixels right and down.
nudge_effect:
        sarw w0, #7
        sarw w1, #7
        pushw w2
        ldw  w2, [w3+PIXEL_X]
        addw w2, w0
        stw  [w3+PIXEL_X], w2
        ldw  w2, [w3+PIXEL_Y]
        addw w2, w1
        stw  [w3+PIXEL_Y], w2
        popw w2
        ret

; Change an effect's speed. In: w3 = effect, w0 and w1 = what to add.
push_effect:
        pushw w2
        ldw  w2, [w3+BODY_VX]
        addw w2, w0
        stw  [w3+BODY_VX], w2
        ldw  w2, [w3+BODY_VY]
        addw w2, w1
        stw  [w3+BODY_VY], w2
        popw w2
        ret

; Throw out effects in every direction. In: w2 = the body they come from, r0 = kind, r1 = how
; many, r2 = top speed in 1/32 pixels per frame.
        .var burst_kind, 1
        .var burst_speed, 1
burst:
        pushw w2
        pushw w3
        push r1
        st   [burst_kind], r0
        st   [burst_speed], r2
@next:  ld   r0, [burst_kind]
        movw w1, w2
        call add_effect
        movw w3, w0
        ld   r0, [burst_speed]
        call random_below
        mov  r1, r0
        ld   r0, [RANDOM]
        call step_along
        call push_effect
        ld   r0, [RANDOM]             ; some start older, so they do not vanish together
        and  r0, #7
        st   [w3+EFFECT_AGE], r0
        pop  r1
        sub  r1, #1
        push r1
        jne  @next
        pop  r1
        popw w3
        popw w2
        ret

; Move and draw every effect.
run_effects:
        pushw w2
        pushw w3
        movw w2, #effects
        movw w3, #sprites + sprites_effect * 8
@next:  ld   r0, [w2]
        test r0, r0
        jeq  @hide
        call move_body
        call show_effect
        jmp  @done
@hide:  st   [w3+SPRITE_ATTR], r0
@done:  addw w3, #8
        addw w2, #EFFECT_SIZE
        cmpw w2, #effects + EFFECTS * EFFECT_SIZE
        jne  @next
        popw w3
        popw w2
        ret

        .var effect_look, 2           ; show_effect's own

; In: w2 = effect, w3 = its sprite.
show_effect:
        ld   r0, [w2]
        ext  w0, r0
        shlw w0, #3
        addw w0, #effect_looks - 8
        stw  [effect_look], w0
        movw w1, w0
        ld   r0, [w2+EFFECT_AGE]
        add  r0, #1
        st   [w2+EFFECT_AGE], r0
        ext  w0, r0
        ld   r2, [w1+3]
        div  w0, w0, r2
        ldw  w1, [effect_look]
        ld   r3, [w1+4]
        cmp  r0, r3
        jgeu @gone
        ldw  w1, [effect_look]
        ld   r2, [w1+2]
        test r2, r2
        jeq  @large
        mul  w0, r0, r2
        jmp  @image
@large: mov  r1, r0
        mov  r0, #0
@image: ldw  w1, [effect_look]
        ldw  w1, [w1]
        addw w0, w1
        stw  [w3+SPRITE_IMAGE], w0
        ld   r0, [w2+EFFECT_COLOR]
        st   [w3+SPRITE_COLOR], r0
        ldw  w0, [effect_look]
        ld   r0, [w0+6]
        ext  w1, r0
        pushw w1
        ldw  w0, [w2+PIXEL_X]
        subw w0, w1
        ldw  w1, [camera_x]
        subw w0, w1
        st   [w3+SPRITE_X], r0
        addw w0, #16
        popw w1
        cmpw w0, #144
        jgeu @off
        ldw  w0, [w2+PIXEL_Y]
        subw w0, w1
        ldw  w1, [camera_y]
        subw w0, w1
        st   [w3+SPRITE_Y], r0
        addw w0, #16
        cmpw w0, #144
        jgeu @off
        ldw  w0, [effect_look]
        ld   r0, [w0+5]
        st   [w3+SPRITE_ATTR], r0
        ret
@gone:  mov  r0, #0
        st   [w2], r0
@off:   mov  r0, #0
        st   [w3+SPRITE_ATTR], r0
        ret

; ---- The camera leads the player a little, to show more of what is ahead

move_camera:
        ldw  w0, [ships + BODY_VX]
        ldw  w1, [look_x]
        call ease_look
        stw  [look_x], w0
        ldw  w0, [ships + BODY_VY]
        ldw  w1, [look_y]
        call ease_look
        stw  [look_y], w0
; Continue into place_camera.

place_camera:
        ldw  w0, [look_x]
        sarw w0, #8
        ldw  w1, [ships + PIXEL_X]
        addw w0, w1
        subw w0, #64
        stw  [camera_x], w0
        ldw  w0, [look_y]
        sarw w0, #8
        ldw  w1, [ships + PIXEL_Y]
        addw w0, w1
        subw w0, #64
        stw  [camera_y], w0
        ret

reset_camera:
        movw w0, #0
        stw  [look_x], w0
        stw  [look_y], w0
        jmp  place_camera

; In: w0 = speed, w1 = how far the camera leads now. Out: w0 = how far it leads next.
ease_look:
        pushw w2
        sarw w0, #1                   ; 3/4 of the speed is 12 frames of it, in 1/256 pixels
        movw w2, w0
        sarw w2, #1
        addw w0, w2
        subw w0, w1
        sarw w0, #5
        addw w0, w1
        popw w2
        ret

; ---- Drawing

; Draw the places of this system, each with 4 sprites.
draw_places:
        pushw w2
        pushw w3
        movw w2, #here
        movw w3, #sprites + PLACE_SPRITES
        mov  r0, #0
@next:  push r0
        ld   r1, [system + SYSTEM_PLACES]
        cmp  r0, r1
        jltu @some
        mov  r0, #0
        st   [w3+SPRITE_ATTR], r0
        st   [w3+SPRITE_ATTR + 8], r0
        st   [w3+SPRITE_ATTR + 16], r0
        st   [w3+SPRITE_ATTR + 24], r0
        jmp  @done
@some:  mov  r1, #0                   ; the quarter: bit 0 is right, bit 1 is down
@quarter:
        push r1
        call draw_quarter
        addw w3, #8
        pop  r1
        add  r1, #1
        cmp  r1, #4
        jne  @quarter
        subw w3, #32
@done:  addw w3, #32
        addw w2, #HERE_SIZE
        pop  r0
        add  r0, #1
        cmp  r0, #PLACES_HERE
        jne  @next
        popw w3
        popw w2
        ret

; In: w2 = place, r0 = which of the places here, r1 = quarter, w3 = sprite.
draw_quarter:
        push r0
        push r1
        mov  r2, r0
        shl  r2, #2
        add  r2, r1
        shl  r2, #2                   ; 1,024 bytes to an image
        add  r2, #PLACE_IMAGES >> 8
        st   [w3+SPRITE_IMAGE + 1], r2
        shl  r0, #4
        add  r0, #PLACE_COLORS
        st   [w3+SPRITE_COLOR], r0
        ldw  w0, [w2+HERE_X]
        ldw  w1, [camera_x]
        subw w0, w1
        pop  r2
        push r2
        test r2, #1
        jne  @right
        subw w0, #32
@right: st   [w3+SPRITE_X], r0
        addw w0, #31
        cmpw w0, #159
        jgeu @hide
        ldw  w0, [w2+HERE_Y]
        ldw  w1, [camera_y]
        subw w0, w1
        pop  r2
        push r2
        test r2, #2
        jne  @down
        subw w0, #32
@down:  st   [w3+SPRITE_Y], r0
        addw w0, #31
        cmpw w0, #159
        jgeu @hide
        mov  r0, #SPRITE_ON | SPRITE_32X32 | SPRITE_LAYER2
        jmp  @show
@hide:  mov  r0, #0
@show:  st   [w3+SPRITE_ATTR], r0
        pop  r1
        pop  r0
        ret

draw_ships:
        pushw w2
        pushw w3
        movw w2, #ships
        movw w3, #sprites + sprites_ship * 8
@next:  ld   r0, [w2+SHIP_HULL]
        test r0, r0
        jeq  @hide
        call draw_ship
        jmp  @done
@hide:  st   [w3+SPRITE_ATTR], r0
@done:  addw w3, #8
        addw w2, #SHIP_SIZE
        cmpw w2, #ships + SHIPS * SHIP_SIZE
        jne  @next
        popw w3
        popw w2
        ret

; In: w2 = ship, w3 = sprite.
draw_ship:
        ldw  w0, [w2+PIXEL_X]
        ldw  w1, [camera_x]
        subw w0, w1
        stw  [w2+SHIP_SCREEN_X], w0
        movw w1, w0
        addw w1, #16
        cmpw w1, #160
        jgeu @far
        st   [w3+SPRITE_X], r0
        ldw  w0, [w2+PIXEL_Y]
        ldw  w1, [camera_y]
        subw w0, w1
        stw  [w2+SHIP_SCREEN_Y], w0
        movw w1, w0
        addw w1, #16
        cmpw w1, #160
        jgeu @hide
        st   [w3+SPRITE_Y], r0

        ld   r0, [w2+SHIP_SIDE]
        ld   r1, [w2+SHIP_FLASH]
        test r1, r1
        jeq  @color
        mov  r0, #SIDE_FLASH
@color: shl  r0, #3
        add  r0, #LIVERY_COLORS
        st   [w3+SPRITE_COLOR], r0
        ld   r0, [w2+BODY_HEADING]
        call heading_look
        ld   r2, [w2+SHIP_HULL]
        push r1
        mov  r1, r0
        mov  r0, r2
        call hull_image
        st   [w3+SPRITE_IMAGE + 1], r0
        jeq  @tureen
        mov  r2, #8
        call @center
        pop  r1
        or   r1, #SPRITE_ON | SPRITE_16X16 | SPRITE_LAYER2
        st   [w3+SPRITE_ATTR], r1
        ret
@tureen:
        mov  r2, #16
        call @center
        pop  r1
        or   r1, #SPRITE_ON | SPRITE_32X32 | SPRITE_LAYER2
        st   [w3+SPRITE_ATTR], r1
        ret
@far:   ldw  w0, [w2+PIXEL_Y]         ; the pointers at the edge of the screen need both
        ldw  w1, [camera_y]
        subw w0, w1
        stw  [w2+SHIP_SCREEN_Y], w0
@hide:  mov  r0, #0
        st   [w3+SPRITE_ATTR], r0
        ret
; Move the sprite up and left. In: r2 = half its width. A sprite cannot start past pixel 127,
; and one that would is out of sight.
@center:
        ld   r0, [w3+SPRITE_X]
        sub  r0, r2
        st   [w3+SPRITE_X], r0
        ld   r0, [w3+SPRITE_Y]
        sub  r0, r2
        st   [w3+SPRITE_Y], r0
        ret
