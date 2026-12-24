; How the other ships fly. Each frame, `think` sets a ship's heading and controls, and then it
; flies by the same rules as the player.

JOB_TRADE     = 1                     ; fly to a place and land
JOB_PATROL    = 2                     ; fly between places and fight enemies
JOB_LEAVE     = 3                     ; fly away and warp out

SIGHT         = 420                   ; pixels at which a patrol notices an enemy
LOSE_SIGHT    = 800

        .var match_x, 2               ; steer_to: the speed to arrive with
        .var match_y, 2
        .var aim_x, 2                 ; steer_to's own
        .var aim_y, 2
        .var target_gap, 2            ; pixels to the target
        .var nearest, 2               ; find_enemy's own
        .var nearest_ship, 2

; In: w2 = ship.
think:
        mov  r0, #0
        st   [w2+SHIP_CONTROLS], r0
        ld   r0, [w2+SHIP_CLOCK]
        add  r0, #1
        st   [w2+SHIP_CLOCK], r0
        movw w0, #0
        stw  [match_x], w0
        stw  [match_y], w0
        ld   r0, [w2+SHIP_JOB]
        cmp  r0, #JOB_LEAVE
        jeq  think_leave
        cmp  r0, #JOB_TRADE
        jeq  @trade

        ld   r0, [w2+SHIP_ROLE]       ; a patrol that is nearly beaten runs, but not one with a grudge
        test r0, r0
        jne  @fight
        ld   r0, [w2+SHIP_ARMOR]
        ld   r1, [w2+SHIP_STATS + STAT_ARMOR]
        shr  r1, #2
        cmp  r0, r1
        jltu @run
@fight: ldw  w0, [w2+SHIP_TARGET]
        cmpw w0, #0
        jne  attack
        ld   r0, [w2+SHIP_CLOCK]
        and  r0, #31
        jne  fly_to_goal
        call find_enemy
        jmp  fly_to_goal

@trade: ldw  w0, [w2+SHIP_TARGET]     ; a trader's target is whoever has shot at it
        cmpw w0, #0
        jeq  fly_to_goal
        ld   r0, [w2+SHIP_ROLE]       ; an escorted ship keeps to its course
        test r0, r0
        jne  fly_to_goal
@run:   mov  r0, #JOB_LEAVE
        st   [w2+SHIP_JOB], r0
        movw w0, #0
        stw  [w2+SHIP_TARGET], w0
        jmp  think_leave

; Fly straight out of the system. In: w2 = ship.
think_leave:
        ldw  w0, [w2+PIXEL_X]
        ldw  w1, [w2+PIXEL_Y]
        call distance
        cmpw w0, #1100
        jltu @fly
        mov  r0, #PUFF
        mov  r1, #4
        mov  r2, #60
        call burst
        mov  r0, #1
        call ship_gone
        call forget_ship
        mov  r0, #0
        st   [w2+SHIP_HULL], r0
        ret
@fly:   ldw  w0, [w2+PIXEL_X]
        ldw  w1, [w2+PIXEL_Y]
        call heading_to
        call turn_toward
        cmp  r0, #24
        jgeu @done
        mov  r0, #STEER_THRUST
        st   [w2+SHIP_CONTROLS], r0
@done:  ret

; Fly to a place. A trader lands there, and a patrol goes on to another. In: w2 = ship.
fly_to_goal:
        pushw w3
        ld   r0, [w2+SHIP_GOAL]
        call place_here
        movw w3, w0
        ldw  w0, [w3+HERE_X]
        ldw  w1, [w2+PIXEL_X]
        subw w0, w1
        pushw w0
        ldw  w1, [w3+HERE_Y]
        ldw  w0, [w2+PIXEL_Y]
        subw w1, w0
        popw w0
        pushw w0
        pushw w1
        call distance
        ld   r2, [w2+SHIP_JOB]
        cmp  r2, #JOB_TRADE
        jne  @patrol
        cmpw w0, #24
        jgtu @on
        popw w1                       ; it lands
        popw w0
        mov  r0, #1
        call ship_gone
        call forget_ship
        mov  r0, #0
        st   [w2+SHIP_HULL], r0
        popw w3
        ret
@patrol:
        cmpw w0, #90
        jgtu @on
        call pick_goal
@on:    popw w1
        popw w0
        popw w3
        jmp  steer_to

; Choose one of the places here. In: w2 = ship.
pick_goal:
        ld   r0, [system + SYSTEM_PLACES]
        call random_below
        st   [w2+SHIP_GOAL], r0
        ret

; Steer so as to arrive somewhere at the speed in `match_x` and `match_y`.
; In: w2 = ship, w0 = pixels right, w1 = pixels down.
steer_to:
        stw  [aim_y], w1
        call wanted_speed
        ldw  w1, [match_x]
        addw w0, w1
        ldw  w1, [w2+BODY_VX]
        subw w0, w1
        stw  [aim_x], w0
        ldw  w0, [aim_y]
        call wanted_speed
        ldw  w1, [match_y]
        addw w0, w1
        ldw  w1, [w2+BODY_VY]
        subw w0, w1
        stw  [aim_y], w0
        movw w1, w0
        ldw  w0, [aim_x]
        call distance
        cmpw w0, #500
        jltu @coast                   ; near enough to the speed it wants
        ldw  w0, [aim_x]
        ldw  w1, [aim_y]
        call heading_to
        call turn_toward
        cmp  r0, #20
        jgeu @coast
        ld   r0, [w2+SHIP_CONTROLS]
        or   r0, #STEER_THRUST
        st   [w2+SHIP_CONTROLS], r0
@coast: ret

; In: w0 = pixels to go along one axis, w2 = ship. Out: w0 = the speed to do it at.
wanted_speed:
        ld   r2, [w2+SHIP_STATS + STAT_SPEED]
        mov  r3, #0
        shlw w1, #2                   ; the distance at which it wants its top speed
        cmpw w0, w1
        jles @low
        movw w0, w1
@low:   negate r2, r3, w1
        cmpw w0, w1
        jges @high
        movw w0, w1
@high:  shlw w0, #5
        ret

; Chase and shoot the target. In: w2 = ship.
attack:
        pushw w3
        ldw  w3, [w2+SHIP_TARGET]
        ldw  w0, [w3+PIXEL_X]
        ldw  w1, [w2+PIXEL_X]
        subw w0, w1
        pushw w0
        ldw  w1, [w3+PIXEL_Y]
        ldw  w0, [w2+PIXEL_Y]
        subw w1, w0
        popw w0
        pushw w0
        pushw w1
        call distance
        stw  [target_gap], w0
        cmpw w0, #LOSE_SIGHT
        jgtu @lost
        ld   r2, [w2+SHIP_EVADE]
        test r2, r2
        jne  @evade
        cmpw w0, #34
        jltu @close
        cmpw w0, #105
        jgtu @chase

        call lead_target              ; in range: point at it and shoot
        call turn_toward
        mov  r1, #0
        cmp  r0, #8
        jgeu @aimed
        or   r1, #STEER_LASER
        ld   r2, [RANDOM]             ; about once in 4 seconds
        test r2, r2
        jne  @aimed
        or   r1, #STEER_MISSILE
@aimed: st   [w2+SHIP_CONTROLS], r1
        cmp  r0, #30
        jgeu @set
        ldw  w0, [target_gap]
        cmpw w0, #60
        jleu @set                     ; near enough
        ld   r0, [w2+SHIP_CONTROLS]
        or   r0, #STEER_THRUST
        st   [w2+SHIP_CONTROLS], r0
@set:   popw w1
        popw w0
        popw w3
        ret

@close: mov  r0, #45                  ; fly past, then come around
        st   [w2+SHIP_EVADE], r0
        jmp  @straight
@evade: sub  r2, #1
        st   [w2+SHIP_EVADE], r2
@straight:
        mov  r0, #STEER_THRUST
        st   [w2+SHIP_CONTROLS], r0
        popw w1
        popw w0
        popw w3
        ret
@chase: ldw  w0, [w3+BODY_VX]
        stw  [match_x], w0
        ldw  w0, [w3+BODY_VY]
        stw  [match_y], w0
        popw w1
        popw w0
        popw w3
        jmp  steer_to
@lost:  movw w0, #0
        stw  [w2+SHIP_TARGET], w0
        popw w1
        popw w0
        popw w3
        ret

; Make the nearest enemy in sight the target. In: w2 = ship.
find_enemy:
        pushw w3
        movw w0, #SIGHT
        stw  [nearest], w0
        movw w0, #0
        stw  [nearest_ship], w0
        movw w3, #ships
@next:  ld   r0, [w3+SHIP_HULL]
        test r0, r0
        jeq  @other
        cmpw w3, w2
        jeq  @other
        call is_enemy
        jeq  @other
        ldw  w0, [w3+PIXEL_X]
        ldw  w1, [w2+PIXEL_X]
        subw w0, w1
        pushw w0
        ldw  w1, [w3+PIXEL_Y]
        ldw  w0, [w2+PIXEL_Y]
        subw w1, w0
        popw w0
        call distance
        ldw  w1, [nearest]
        cmpw w0, w1
        jgeu @other
        stw  [nearest], w0
        stw  [nearest_ship], w3
@other: addw w3, #SHIP_SIZE
        cmpw w3, #ships + SHIPS * SHIP_SIZE
        jne  @next
        ldw  w0, [nearest_ship]
        stw  [w2+SHIP_TARGET], w0
        cmpw w0, #ships
        jne  @done
        mov  r0, #SOUND_ALERT         ; someone has noticed the player
        call play_sound
@done:  popw w3
        ret

; Would a ship attack another? In: w2 = ship, w3 = the other. Out: Z=0 if so.
is_enemy:
        cmpw w3, #ships
        jeq  @player
        cmpw w2, #ships
        jeq  @by_player
        ldw  w0, [escort_ship]
        cmpw w0, w3
        ld   r0, [w2+SHIP_ROLE]
        jne  @grudge
        cmp  r0, #ROLE_RAIDER
        jeq  @yes
@grudge:                              ; the wanted and hunters care only about the player, and nobody
        call is_private               ; else takes that on
        jeq  @no
        ld   r0, [w3+SHIP_ROLE]
        call is_private
        jeq  @no
        ld   r0, [w2+SHIP_SIDE]
        ext  w0, r0
        addw w0, #enemies
        ld   r0, [w0]
        ld   r1, [w3+SHIP_SIDE]
        shr  r0, r1
        and  r0, #1
        ret
@yes:   test r0, r0                   ; not 0
        ret
@no:    mov  r0, #0
        test r0, r0
        ret
@player:
        ld   r0, [w2+SHIP_HOSTILE]
        test r0, r0
        ret
@by_player:
        ld   r0, [w3+SHIP_HOSTILE]
        test r0, r0
        ret

; In: r0 = role. Out: Z=1 if such a ship is only between the player and a client.
is_private:
        cmp  r0, #ROLE_HUNTER
        jeq  @done
        test r0, r0
        jeq  @other
        cmp  r0, #ROLE_ESCORTED
        jgeu @other
        cmp  r0, r0
@done:  ret
@other: cmp  r0, #ROLE_HUNTER         ; it is not, so Z=0
        ret

; Whom each side attacks on sight, with a bit for each side. The player is decided by SHIP_HOSTILE.
enemies:
        .byte 1 << SIDE_SKIMMER
        .byte 1 << SIDE_UNSET | 1 << SIDE_SKIMMER
        .byte 1 << SIDE_ACCORD | 1 << SIDE_SKIMMER
        .byte 1 << SIDE_SKIMMER
        .byte 1 << SIDE_CIVIL | 1 << SIDE_ACCORD | 1 << SIDE_UNSET | 1 << SIDE_BLOOM

; ---- Traffic: who else is in the system

MOST_TRAFFIC  = 7                     ; ships besides the player

        .var traffic_timer, 2

; Ships that are already here when the player arrives.
fill_system:
        pushw w2
        pushw w3
        movw w0, #300
        stw  [traffic_timer], w0
        mov  r6, #4
        ldw  w0, [escort_ship]
        cmpw w0, #0
        jeq  @next
        mov  r6, #2                   ; a job has enough trouble of its own
@next:  call new_traffic
        cmpw w0, #0
        jeq  @done
        movw w2, w0                   ; somewhere within 512 pixels of the middle
        ld   r0, [RANDOM]
        call spread
        stw  [w2+PIXEL_X], w0
        ld   r0, [RANDOM]
        call spread
        stw  [w2+PIXEL_Y], w0
        sub  r6, #1
        jne  @next
@done:  popw w3
        popw w2
        ret

; In: r0 = a random byte. Out: w0 = a number from -512 to 508.
spread:
        ext  w0, r0
        shlw w0, #2
        subw w0, #512
        ret

; Now and then, another ship warps in.
run_traffic:
        ldw  w0, [traffic_timer]
        subw w0, #1
        stw  [traffic_timer], w0
        jne  @done
        ld   r0, [RANDOM]
        ext  w0, r0
        shlw w0, #1
        addw w0, #300                 ; 5 to 13 seconds
        stw  [traffic_timer], w0
        ldw  w0, [escort_ship]
        cmpw w0, #0
        jne  @done
        call count_ships
        cmp  r0, #MOST_TRAFFIC
        jgeu @done
        call new_traffic
        cmpw w0, #0
        jeq  @done
        pushw w2
        movw w2, w0
        ld   r0, [RANDOM]             ; it comes from the edge, flying in
        st   [w2+BODY_HEADING], r0
        mov  r1, #127
        call step_along
        pushw w1
        movw w1, w0
        sarw w0, #4                   ; about 1,000 pixels out
        stw  [w2+PIXEL_X], w0
        movw w0, #0
        subw w0, w1
        sarw w0, #1
        stw  [w2+BODY_VX], w0
        popw w1
        movw w0, w1
        sarw w0, #4
        stw  [w2+PIXEL_Y], w0
        movw w0, #0
        subw w0, w1
        sarw w0, #1
        stw  [w2+BODY_VY], w0
        ld   r0, [w2+BODY_HEADING]
        add  r0, #128
        st   [w2+BODY_HEADING], r0
        popw w2
@done:  ret

; Out: r0 = how many ships there are besides the player.
count_ships:
        movw w1, #ships + SHIP_SIZE
        push r4
        mov  r0, #0
@next:  ld   r4, [w1+SHIP_HULL]
        test r4, r4
        jeq  @none
        add  r0, #1
@none:  addw w1, #SHIP_SIZE
        cmpw w1, #ships + SHIPS * SHIP_SIZE
        jne  @next
        pop  r4
        ret

; Make a ship that belongs in this system. Out: w0 = the ship, or 0 if space is full.
new_traffic:
        pushw w2
        pushw w3
        mov  r6, #SIDE_CIVIL          ; r6 = side, r7 = job
        mov  r7, #JOB_TRADE
        movw w2, #trader_hulls
        ld   r0, [RANDOM]
        ld   r1, [system + SYSTEM_TRADERS]
        cmp  r0, r1
        jltu @chosen
        mov  r7, #JOB_PATROL
        ld   r1, [system + SYSTEM_PATROLS]
        cmp  r0, r1
        jltu @patrol
        mov  r6, #SIDE_SKIMMER
        jmp  @hulls
@patrol:
        ld   r6, [system + SYSTEM_SIDE]
@hulls: movw w2, #patrol_hulls        ; 4 for each side
        mov  r0, r6
        shl  r0, #2
        ext  w0, r0
        addw w2, w0
@chosen:
        mov  r0, #4
        call random_below
        ext  w0, r0
        addw w2, w0
        ld   r0, [w2]
        mov  r1, r6
        call new_ship
        movw w2, w0
        cmpw w2, #0
        jeq  @done
        st   [w2+SHIP_JOB], r7
        ld   r0, [RANDOM]
        st   [w2+SHIP_CLOCK], r0
        call pick_goal
        cmp  r7, #JOB_PATROL
        jne  @done
        mov  r0, r6
        call hates_player
        jgts @done
        mov  r0, #1
        st   [w2+SHIP_HOSTILE], r0
@done:  movw w0, w2
        popw w3
        popw w2
        ret

trader_hulls: .byte HULL_DROPLET, HULL_DUMPLING, HULL_DUMPLING, HULL_LADLE
patrol_hulls:
        .byte HULL_DART, HULL_DART, HULL_DROPLET, HULL_CLEAVER       ; independent
        .byte HULL_CLEAVER, HULL_DART, HULL_CLEAVER, HULL_TUREEN     ; Accord
        .byte HULL_DART, HULL_DART, HULL_CLEAVER, HULL_CLEAVER       ; Unset
        .byte HULL_DUMPLING, HULL_CLEAVER, HULL_LADLE, HULL_TUREEN   ; Bloom
        .byte HULL_DART, HULL_DART, HULL_DROPLET, HULL_CLEAVER       ; Skimmers
