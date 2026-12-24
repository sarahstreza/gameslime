; What jobs and factions bring into space: ships to escort, ships to destroy, customs and hunters.

; SHIP_ROLE says why a ship is here, if it is not just traffic. The first two are followed by the
; number of the pilot's job that it belongs to.
ROLE_NONE     = 0
ROLE_WANTED   = 1                     ; to 3: the ship that a bounty is for
ROLE_ESCORTED = 4                     ; to 6: the ship to keep safe
ROLE_RAIDER   = 7                     ; after an escorted ship, or the player
ROLE_HUNTER   = 8                     ; after the player only

ESCORT_SPEED  = 20
FIRST_RAID    = 300                   ; frames from takeoff until the first two raiders
NEXT_RAID     = 900                   ; and between later ones
RAID_SIZE     = 2
RAID_GAP      = 300                   ; pixels from the escorted ship to where they appear
WANTED_GAP    = 450                   ; pixels from the middle of the system to the ship to destroy
HUNTER_GAP    = 400                   ; pixels from the player to hunters
SKIMMERS_HATE = -90                   ; where they send hunters. Their usual -50 is nothing personal

SCAN_START    = 140                   ; pixels at which a patrol starts to look into the hold
SCAN_END      = 220                   ; and at which it has to stop
SCAN_FRAMES   = 120

        .var escort_ship, 2           ; address of the ship to keep safe, or 0
        .var raiders_left, 1
        .var raid_timer, 2
        .var raid_warned, 1
        .var late_line, 1             ; a line of radio for a little later, its job, and its frames
        .var late_job, 1
        .var late_timer, 1
        .var scan_ship, 2             ; the patrol that is looking into the hold, or 0
        .var scan_timer, 1            ; until it has finished, or until another may begin
        .var scanned, 1               ; 1 if there will be no more of that in this system

; Bring in the ships of the pilot's jobs, on takeoff or on arrival. In: [leaving_port].
place_missions:
        pushw w2
        pushw w3
        movw w0, #0
        stw  [escort_ship], w0
        stw  [scan_ship], w0
        st   [late_timer], r0
        st   [scan_timer], r0
        st   [scanned], r0
        callf contraband              ; those with nothing to hide are often left alone
        test r0, r0
        jne  @jobs
        ld   r0, [RANDOM]
        and  r0, #1
        st   [scanned], r0
@jobs:  mov  r7, #0
@next:  mov  r0, r7
        callf find_mission
        jeq  @other
        cmp  r0, #QUEST_ESCORT
        jeq  @escort
        call place_wanted
        jmp  @other
@escort:
        call place_escorted
@other: add  r7, #1
        cmp  r7, #JOBS_MOST
        jne  @next
        popw w3
        popw w2
        ret

; The ship to destroy, and those that fly with it. In: r7 = which of the pilot's jobs.
place_wanted:
        ld   r0, [mission]
        ld   r1, [mission + 1]
        call new_ship
        cmpw w0, #0
        jeq  @done
        movw w2, w0
        mov  r0, r7
        add  r0, #ROLE_WANTED
        call make_fighter
        movw w0, #0
        movw w1, #0
        mov  r6, #WANTED_GAP / 4
        call put_around
        ld   r6, [mission + 2]        ; then its foes, close by
@next:  test r6, r6
        jeq  @told
        pushw w2
        push r6
        mov  r0, #ROLE_HUNTER
        ldw  w1, [w2+PIXEL_X]
        ldw  w2, [w2+PIXEL_Y]
        mov  r6, #10
        call new_foe
        pop  r6
        popw w2
        sub  r6, #1
        jmp  @next
@told:  mov  r0, #RADIO_BOUNTY_FOUND
        mov  r1, r7
        jmp  say_later
@done:  ret

; The ship to keep safe, beside the player. In: r7 = which of the pilot's jobs.
place_escorted:
        ld   r0, [mission]
        ld   r1, [mission + 1]
        call new_ship
        cmpw w0, #0
        jeq  @done
        movw w2, w0
        stw  [escort_ship], w2
        mov  r0, r7
        add  r0, #ROLE_ESCORTED
        st   [w2+SHIP_ROLE], r0
        ld   r0, [w2+SHIP_STATS + STAT_SHIELD]
        add  r0, r0                   ; it can wait a little for help
        jgeu @shield
        mov  r0, #255
@shield:
        st   [w2+SHIP_STATS + STAT_SHIELD], r0
        st   [w2+SHIP_SHIELD], r0
        mov  r0, #ESCORT_SPEED
        st   [w2+SHIP_STATS + STAT_SPEED], r0
        ldw  w0, [ships + PIXEL_X]
        addw w0, #24
        stw  [w2+PIXEL_X], w0
        ldw  w0, [ships + PIXEL_Y]
        stw  [w2+PIXEL_Y], w0
        mov  r0, #JOB_LEAVE           ; it goes to the other place here, or out of the system
        ld   r1, [system + SYSTEM_PLACES]
        cmp  r1, #2
        jne  @job
        ld   r0, [pilot + PILOT_PLACE]
        ld   r1, [system + SYSTEM_PLACE]
        sub  r0, r1
        xor  r0, #1
        st   [w2+SHIP_GOAL], r0
        mov  r0, #JOB_TRADE
@job:   st   [w2+SHIP_JOB], r0
        ld   r0, [mission + 2]
        st   [raiders_left], r0
        mov  r0, #0
        st   [raid_warned], r0
        movw w0, #FIRST_RAID
        stw  [raid_timer], w0
@done:  ret

; Make a ship that fights the player. In: w2 = ship, r0 = role.
make_fighter:
        st   [w2+SHIP_ROLE], r0
        mov  r0, #1
        st   [w2+SHIP_HOSTILE], r0
        mov  r0, #JOB_PATROL
        st   [w2+SHIP_JOB], r0
        ld   r0, [RANDOM]
        st   [w2+SHIP_CLOCK], r0
        jmp  pick_goal

; Put a ship near a point, in any direction. In: w2 = ship, w0 and w1 = the point, r6 = how far, in
; steps of 4 pixels.
put_around:
        pushw w1
        pushw w0
        ld   r0, [RANDOM]
        mov  r1, r6
        call step_along
        sarw w0, #5
        sarw w1, #5
        stw  [w2+PIXEL_X], w0
        stw  [w2+PIXEL_Y], w1
        popw w0
        ldw  w1, [w2+PIXEL_X]
        addw w0, w1
        stw  [w2+PIXEL_X], w0
        popw w0
        ldw  w1, [w2+PIXEL_Y]
        addw w0, w1
        stw  [w2+PIXEL_Y], w0
        ret

; Bring in one of a job's foes, if there is room. In: r0 = role, w1 and w2 = a point, r6 = how far
; from it, in steps of 4 pixels, [mission + 3] = its side. Out: w0 = the ship, or 0.
new_foe:
        pushw w3
        mov  r7, r0
        pushw w2
        pushw w1
        ld   r0, [mission + 3]
        shl  r0, #2
        ext  w2, r0
        mov  r0, #3                   ; not the last of a side's four hulls, which may be a Tureen
        call random_below
        ext  w0, r0
        addw w0, w2
        addw w0, #patrol_hulls
        ld   r0, [w0]
        ld   r1, [mission + 3]
        call new_ship
        movw w2, w0
        cmpw w2, #0
        jeq  @full
        mov  r0, r7
        call make_fighter
        popw w0
        popw w1
        call put_around
        movw w0, w2
        popw w3
        ret
@full:  popw w1
        popw w1
        popw w3
        ret

; ---- Every frame

run_missions:
        ld   r0, [ships + SHIP_HULL]
        test r0, r0
        jeq  @done
        ld   r0, [late_timer]
        test r0, r0
        jeq  @raid
        sub  r0, #1
        st   [late_timer], r0
        jne  @raid
        ld   r0, [late_line]
        ld   r1, [late_job]
        callf say_job_radio
@raid:  call run_raid
        jmp  run_customs
@done:  ret

; Say a line of radio in two seconds. In: r0 = RADIO_ and its name, r1 = which of the pilot's jobs
; it is about.
say_later:
        st   [late_line], r0
        st   [late_job], r1
        mov  r0, #120
        st   [late_timer], r0
        ret

; Send raiders after the escorted ship, two at a time.
run_raid:
        ldw  w0, [escort_ship]
        cmpw w0, #0
        jeq  @done
        ldw  w0, [raid_timer]
        subw w0, #1
        stw  [raid_timer], w0
        jne  @done
        movw w0, #NEXT_RAID
        stw  [raid_timer], w0
        pushw w2
        pushw w3
        ldw  w3, [escort_ship]        ; the first goes for it, and the second for the player
@next:  ld   r0, [raiders_left]
        test r0, r0
        jeq  @end
        sub  r0, #1
        st   [raiders_left], r0
        mov  r0, #ROLE_RAIDER
        pushw w3
        ldw  w3, [escort_ship]
        ldw  w1, [w3+PIXEL_X]
        ldw  w2, [w3+PIXEL_Y]
        mov  r6, #RAID_GAP / 4
        call new_foe
        popw w3
        cmpw w0, #0
        jeq  @end
        stw  [w0+SHIP_TARGET], w3
        ld   r0, [raid_warned]
        test r0, r0
        jne  @told
        mov  r0, #1
        st   [raid_warned], r0
        mov  r0, #RADIO_ESCORT_ATTACK
        callf say_radio
@told:  cmpw w3, #ships
        movw w3, #ships
        jne  @next
@end:   popw w3
        popw w2
@done:  ret

; A ship of the pilot's jobs is about to go. In: w2 = ship, r0 = 1 if it got where it wanted, or 0 if
; it was destroyed.
ship_gone:
        ld   r1, [w2+SHIP_ROLE]
        cmp  r1, #ROLE_RAIDER
        jgeu @done
        cmp  r1, #ROLE_ESCORTED
        jgeu @escorted
        test r1, r1
        jeq  @done
        test r0, r0
        jne  @done
        mov  r0, r1                   ; the wanted ship
        sub  r0, #ROLE_WANTED
        mov  r1, #STATE_DONE
        callf end_held_job
        ret
@escorted:
        movw w1, #0
        stw  [escort_ship], w1
        push r0
        mov  r2, #RADIO_ESCORT_SAFE
        test r0, r0
        jne  @say
        mov  r2, #RADIO_ESCORT_LOST
@say:   push r1
        mov  r0, r2
        callf say_radio
        pop  r0
        sub  r0, #ROLE_ESCORTED
        pop  r2
        mov  r1, #STATE_DONE
        test r2, r2
        jne  @end
        mov  r1, #STATE_FAILED
@end:   callf end_held_job
@done:  ret

; The pilot gives a job up, so its ships go their own way. In: r0 = which job.
.far release_ships:
        pushw w2
        pushw w3
        mov  r6, r0
        add  r6, #ROLE_WANTED
        mov  r7, r0
        add  r7, #ROLE_ESCORTED
        movw w2, #ships + SHIP_SIZE
@next:  ld   r0, [w2+SHIP_ROLE]
        cmp  r0, r6
        jne  @escorted
        mov  r0, #ROLE_HUNTER
        jmp  @set
@escorted:
        cmp  r0, r7
        jne  @other
        movw w0, #0
        stw  [escort_ship], w0
@set:   st   [w2+SHIP_ROLE], r0
@other: addw w2, #SHIP_SIZE
        cmpw w2, #ships + SHIPS * SHIP_SIZE
        jne  @next
        popw w3
        popw w2
        retf

; ---- Hunters

; A faction that hates the player sometimes has ships waiting.
place_hunters:
        mov  r0, #6
        call random_below
        test r0, r0
        jne  @done
        pushw w2
        pushw w3
        mov  r7, #SIDE_ACCORD
@side:  mov  r0, r7
        call standing_of
        mov  r1, #HATED
        cmp  r7, #SIDE_SKIMMER
        jne  @limit
        mov  r1, #SKIMMERS_HATE
@limit: cmp  r0, r1
        jles @come
        add  r7, #1
        cmp  r7, #SIDE_SKIMMER + 1
        jne  @side
        jmp  @end
@come:  st   [mission + 3], r7
        mov  r6, #2
@next:  push r6
        ldw  w1, [ships + PIXEL_X]
        ldw  w2, [ships + PIXEL_Y]
        mov  r6, #HUNTER_GAP / 4
        mov  r0, #ROLE_HUNTER
        call new_foe
        pop  r6
        cmpw w0, #0
        jeq  @end
        movw w1, #ships
        stw  [w0+SHIP_TARGET], w1
        sub  r6, #1
        jne  @next
        mov  r0, r7
        add  r0, #RADIO_ACCORD_HUNTERS - SIDE_ACCORD
        mov  r1, #0
        call say_later
@end:   popw w3
        popw w2
@done:  ret

; ---- Customs

; In the Accord's systems, a patrol that comes near may look into the hold.
run_customs:
        ld   r0, [scanned]
        test r0, r0
        jne  @done
        ld   r0, [system + SYSTEM_SIDE]
        cmp  r0, #SIDE_ACCORD
        jne  @done
        ld   r0, [warp_state]
        test r0, r0
        jne  @done
        ld   r0, [scan_timer]
        test r0, r0
        jeq  @ready
        sub  r0, #1
        st   [scan_timer], r0
@ready: pushw w2
        ldw  w2, [scan_ship]
        cmpw w2, #0
        jne  @busy
        ld   r0, [scan_timer]
        test r0, r0
        jne  @end
        ld   r0, [FRAME]
        and  r0, #15
        jne  @end
        call find_customs
        jmp  @end

@busy:  ld   r0, [w2+SHIP_HULL]       ; is it still there, and still friendly?
        test r0, r0
        jeq  @stop
        ld   r0, [w2+SHIP_HOSTILE]
        test r0, r0
        jne  @stop
        call ship_gap
        cmpw w0, #SCAN_END
        jgtu @lost
        ld   r0, [scan_timer]
        test r0, r0
        jne  @end
        movw w0, #0
        stw  [scan_ship], w0
        mov  r0, #1
        st   [scanned], r0
        popw w2
        jmp  judge_hold
@lost:  mov  r0, #RADIO_CUSTOMS_LOST
        callf say_radio
@stop:  movw w0, #0
        stw  [scan_ship], w0
        mov  r0, #255                 ; a few seconds before anyone tries again
        st   [scan_timer], r0
@end:   popw w2
@done:  ret

; In: w2 = ship. Out: w0 = pixels from the player to it.
ship_gap:
        ldw  w0, [w2+PIXEL_X]
        ldw  w1, [ships + PIXEL_X]
        subw w0, w1
        pushw w0
        ldw  w1, [w2+PIXEL_Y]
        ldw  w0, [ships + PIXEL_Y]
        subw w1, w0
        popw w0
        jmp  distance

; Start looking, if a patrol is near that has nothing better to do and is no friend.
find_customs:
        call cargo_total
        test r0, r0
        jeq  @done
        mov  r0, #SIDE_ACCORD
        call standing_of
        cmp  r0, #ADORED
        jges @done
        movw w2, #ships + SHIP_SIZE
@next:  ld   r0, [w2+SHIP_HULL]
        test r0, r0
        jeq  @other
        ld   r0, [w2+SHIP_SIDE]
        cmp  r0, #SIDE_ACCORD
        jne  @other
        ld   r0, [w2+SHIP_JOB]
        cmp  r0, #JOB_PATROL
        jne  @other
        ld   r0, [w2+SHIP_HOSTILE]
        test r0, r0
        jne  @other
        ldw  w0, [w2+SHIP_TARGET]
        cmpw w0, #0
        jne  @other
        call ship_gap
        cmpw w0, #SCAN_START
        jltu @found
@other: addw w2, #SHIP_SIZE
        cmpw w2, #ships + SHIPS * SHIP_SIZE
        jne  @next
@done:  ret
@found: stw  [scan_ship], w2
        mov  r0, #SCAN_FRAMES
        st   [scan_timer], r0
        mov  r0, #RADIO_CUSTOMS_SCANNING
        callf say_radio
        ret

; They have seen the hold. A hidden one fools them four times out of five, if everything fits in it.
judge_hold:
        callf contraband
        test r0, r0
        jeq  @clear
        ld   r1, [own + OWN_HIDDEN]
        cmp  r0, r1
        jgtu @caught
        push r0
        mov  r0, #5
        call random_below
        mov  r1, r0
        pop  r0
        test r1, r1
        jeq  @caught
@clear: mov  r0, #RADIO_CUSTOMS_CLEAR
        callf say_radio
        ret
@caught:
        callf hail_customs
        ret

; The player runs from customs.
.far anger_accord:
        pushw w2
        movw w2, #ships + SHIP_SIZE
@next:  ld   r0, [w2+SHIP_SIDE]
        cmp  r0, #SIDE_ACCORD
        jne  @other
        ld   r0, [w2+SHIP_JOB]
        cmp  r0, #JOB_PATROL
        jne  @other
        mov  r0, #1
        st   [w2+SHIP_HOSTILE], r0
        movw w0, #ships
        stw  [w2+SHIP_TARGET], w0
@other: addw w2, #SHIP_SIZE
        cmpw w2, #ships + SHIPS * SHIP_SIZE
        jne  @next
        popw w2
        retf
