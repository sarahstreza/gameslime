; Warping and landing.

WARP_NONE     = 0
WARP_TURN     = 1                     ; turning toward the destination
WARP_CHARGE   = 2                     ; thrusting until the jump
CHARGE_FRAMES = 48

PLANET_ROOM   = 220                   ; pixels from every place that a jump needs
ENEMY_ROOM    = 420                   ; pixels from every enemy that a short warp needs
HOP_LEAST     = 260                   ; a place nearer than this is not worth warping to
LAND_ROOM     = 40                    ; pixels from a place's center to land
LAND_SPEED    = 5000                  ; in 1/4096 pixels per frame

        .var warp_state, 1
        .var warp_timer, 1
        .var warp_heading, 1

; Begin to warp along the course, if nothing prevents it.
start_warp:
        ld   r0, [course]
        cmp  r0, #COURSE_PLACE
        jeq  @hop
        cmp  r0, #COURSE_SYSTEM
        jeq  @jump
        movw w0, #no_course_text
        jmp  refuse

@jump:  ldw  w0, [escort_ship]
        cmpw w0, #0
        jne  wait_for_escort
        ld   r0, [pilot + PILOT_FUEL]
        cmp  r0, #FUEL_PER_JUMP
        jgeu @fuel
        movw w0, #no_fuel_text
        jmp  refuse
@fuel:  mov  r0, #0                   ; far enough from each place?
@room:  push r0
        call place_gap
        cmpw w0, #PLANET_ROOM
        pop  r0
        jltu @blocked
        add  r0, #1
        ld   r1, [system + SYSTEM_PLACES]
        cmp  r0, r1
        jne  @room
        ld   r0, [course_next]
        callf system_heading
        jmp  @begin
@blocked:
        movw w0, #too_close_text
        jmp  refuse

@hop:   call enemy_near
        jeq  @safe
        movw w0, #enemies_text
        jmp  refuse
@safe:  ld   r0, [course_to]
        call place_gap
        cmpw w0, #HOP_LEAST
        jgeu @far
        movw w0, #near_text
        jmp  refuse
@far:   ld   r0, [course_to]
        call place_direction

@begin: st   [warp_heading], r0
        mov  r0, #WARP_TURN
        st   [warp_state], r0
        ret

no_course_text: .byte "Set a course first: ", KEY_MAP, 0
no_fuel_text:   .byte "Not enough fuel to jump", 0
too_close_text: .byte "Too close to a planet to jump", 0
enemies_text:   .byte "Enemies are too close", 0
near_text:      .byte "It is close. Fly there", 0

; Say why something cannot be done. In: w0 = a message in this bank.
refuse:
        call show_message
        mov  r0, #SOUND_NO
        jmp  play_sound

; In: r0 = place here. Out: w0 = pixels right and w1 = pixels down from the player to it.
place_offset:
        pushw w2
        call place_here
        movw w2, w0
        ldw  w0, [w2+HERE_X]
        ldw  w1, [ships + PIXEL_X]
        subw w0, w1
        ldw  w1, [w2+HERE_Y]
        ldw  w2, [ships + PIXEL_Y]
        subw w1, w2
        popw w2
        ret

; In: r0 = place here. Out: w0 = pixels from the player to it.
place_gap:
        call place_offset
        jmp  distance

; In: r0 = place here. Out: r0 = the heading from the player to it.
place_direction:
        call place_offset
        jmp  heading_to

; Out: Z=0 if a ship that fights the player is near.
enemy_near:
        pushw w2
        movw w2, #ships + SHIP_SIZE
@next:  ld   r0, [w2+SHIP_HULL]
        test r0, r0
        jeq  @other
        ld   r0, [w2+SHIP_HOSTILE]
        test r0, r0
        jeq  @other
        ldw  w0, [w2+PIXEL_X]
        ldw  w1, [ships + PIXEL_X]
        subw w0, w1
        pushw w0
        ldw  w1, [w2+PIXEL_Y]
        ldw  w0, [ships + PIXEL_Y]
        subw w1, w0
        popw w0
        call distance
        cmpw w0, #ENEMY_ROOM
        jltu @near
@other: addw w2, #SHIP_SIZE
        cmpw w2, #ships + SHIPS * SHIP_SIZE
        jne  @next
        popw w2
        mov  r0, #0
        test r0, r0
        ret
@near:  popw w2
        mov  r0, #1
        test r0, r0
        ret

; One frame of warping, in place of the player's controls.
run_warp:
        pushw w2
        movw w2, #ships
        mov  r0, #0
        st   [ships + SHIP_CONTROLS], r0
        ld   r0, [warp_state]
        cmp  r0, #WARP_CHARGE
        jeq  @charge
        ld   r0, [warp_heading]
        call turn_toward
        test r0, r0
        jne  @done
        mov  r0, #WARP_CHARGE
        st   [warp_state], r0
        mov  r0, #CHARGE_FRAMES
        st   [warp_timer], r0
        mov  r0, #SOUND_CHARGE
        call play_sound
@charge:
        mov  r0, #STEER_THRUST
        st   [ships + SHIP_CONTROLS], r0
        ld   r0, [warp_timer]
        sub  r0, #1
        st   [warp_timer], r0
        jne  @done
        st   [warp_state], r0         ; 0
        mov  r0, #255
        st   [white_flash], r0
        mov  r0, #SOUND_WARP
        call play_sound
        ld   r0, [course]
        cmp  r0, #COURSE_SYSTEM
        jeq  @system
        call arrive_at_place
        popw w2
        ret
@system:
        call arrive_in_system
@done:  popw w2
        ret

; Come out of a short warp near the place, gliding toward it.
arrive_at_place:
        pushw w2
        ld   r0, [course_to]
        call place_here
        movw w2, w0
        ld   r0, [warp_heading]
        mov  r1, #100
        call step_along
        sarw w0, #7
        sarw w1, #7
        pushw w2
        ldw  w2, [w2+HERE_X]
        subw w2, w0
        stw  [ships + PIXEL_X], w2
        popw w2
        ldw  w2, [w2+HERE_Y]
        subw w2, w1
        stw  [ships + PIXEL_Y], w2
        mov  r0, #26                  ; slow enough to land on arrival
        call set_glide
        popw w2
        jmp  reset_camera

; Move the player along the warp's heading. In: r0 = speed in 1/32 pixels per frame.
set_glide:
        mov  r1, r0
        ld   r0, [warp_heading]
        call step_along
        stw  [ships + BODY_VX], w0
        stw  [ships + BODY_VY], w1
        ret

; Come out of a jump at the edge of the next system.
arrive_in_system:
        ld   r0, [pilot + PILOT_FUEL]
        sub  r0, #FUEL_PER_JUMP
        st   [pilot + PILOT_FUEL], r0
        ldw  w0, [pilot + PILOT_DAY]
        addw w0, #1
        stw  [pilot + PILOT_DAY], w0
        callf pass_day
        ld   r0, [course_next]
        st   [pilot + PILOT_SYSTEM], r0
        callf load_system
        call empty_space
        movw w0, #0
        stw  [ships + SHIP_TARGET], w0
        ld   r0, [warp_heading]
        add  r0, #128
        mov  r1, #127
        call step_along
        sarw w0, #5                   ; about 500 pixels out
        sarw w1, #5
        stw  [ships + PIXEL_X], w0
        stw  [ships + PIXEL_Y], w1
        ld   r0, [ships + SHIP_STATS + STAT_SPEED]
        call set_glide
        call reset_camera
        mov  r0, #0
        st   [leaving_port], r0
        call place_missions
        call place_hunters
        call fill_system
        call start_message
        ld   r0, [pilot + PILOT_SYSTEM]
        callf add_system_name
        movw w0, #comma_text
        call add_message
        ld   r0, [system + SYSTEM_SIDE]
        call side_name
        call add_message
; Aim for the next system on the way, or for the first place in this one.
        ld   r0, [pilot + PILOT_SYSTEM]
        ld   r1, [course_to]
        cmp  r0, r1
        jeq  @there
        callf plan_route
        ret
@there: mov  r0, #COURSE_PLACE
        st   [course], r0
        mov  r0, #0
        st   [course_to], r0
        ret
comma_text: .byte ": ", 0

; ---- Landing

; Land if the player is over a place, and otherwise set a course for the next place here.
land_or_choose:
        pushw w2
        mov  r4, #0
@next:  mov  r0, r4
        call place_gap
        cmpw w0, #LAND_ROOM
        jltu land_here
        add  r4, #1
        ld   r0, [system + SYSTEM_PLACES]
        cmp  r4, r0
        jne  @next

        mov  r4, #0
        ld   r0, [course]
        cmp  r0, #COURSE_PLACE
        jne  @set
        ld   r4, [course_to]
        add  r4, #1
        ld   r0, [system + SYSTEM_PLACES]
        cmp  r4, r0
        jltu @set
        mov  r4, #0
@set:   st   [course_to], r4
        mov  r0, #COURSE_PLACE
        st   [course], r0
        call start_message
        movw w0, #course_text
        call add_message
        ld   r0, [system + SYSTEM_PLACE]
        add  r0, r4
        callf add_place_name
        popw w2
        mov  r0, #SOUND_PICK
        jmp  play_sound
course_text: .byte "Course: ", 0

; The rest of land_or_choose, over a place: land there if the player may. In: r4 = which place here,
; and the caller's w2 is on the stack.
land_here:
        ldw  w0, [ships + BODY_VX]
        ldw  w1, [ships + BODY_VY]
        call distance
        cmpw w0, #LAND_SPEED
        jltu @land
        popw w2
        movw w0, #slow_text
        jmp  refuse
@land:  ld   r0, [system + SYSTEM_PLACE]
        add  r0, r4
        st   [pilot + PILOT_PLACE], r0
        popw w2
        ldw  w0, [escort_ship]
        cmpw w0, #0
        jne  wait_for_escort
        ld   r0, [system + SYSTEM_SIDE]
        call hates_player
        jgts land
        callf hail_port
        ret

; Someone still needs the player here.
wait_for_escort:
        mov  r0, #RADIO_ESCORT_WAIT
        callf say_radio
        ret

.far land_now:                        ; for whoever has just paid to be let in
        call land
        retf

land:   mov  r0, #0
        call set_engine
        mov  r0, #SOUND_LAND
        call play_sound
; The dock patches the worst of the armor for free, so that nobody is stuck with a wreck.
        ld   r0, [ships + SHIP_MISSILES]
        st   [pilot + PILOT_MISSILES], r0
        ld   r0, [ships + SHIP_ARMOR]
        ld   r1, [own + STAT_ARMOR]
        shr  r1, #1
        cmp  r0, r1
        jgeu @sound_enough
        mov  r0, r1
@sound_enough:
        st   [pilot + PILOT_ARMOR], r0
        call save_pilot
        mov  r0, #MODE_LANDED
        jmp  set_mode
slow_text:   .byte "Too fast to land. Brake with ", KEY_REVERSE, " then ", KEY_THRUST, 0
