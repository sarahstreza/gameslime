; The frigate of Captain Saltine. The ship flies over its deck from the engines to the bow. Three vents
; lead to its reactor. If any are left when the bow is behind the ship, it dives, overtakes and rises
; again.

VENT_HEALTH    = 32
FRIGATE_HEALTH = 3 * VENT_HEALTH
FRIGATE_START  = 440.0                ; how far ahead its middle is when it rises
FRIGATE_AGAIN  = 320.0                ; and when it comes back
FRIGATE_ENDS   = -185.0               ; and when it dives
FRIGATE_SLOWER = 0.75                 ; how much slower than the ship it flies
DECK_HIGH      = -3.0
DECK_HIDDEN    = -110.0

        .var frigate_far, 4           ; how far its middle is ahead of the ship

frigate_kind: kind frigate_mesh, move_frigate, 0, 1, 0, WANTED, 0, 0.0, 0.0, 0.0
; What stands on the deck. FROM is the frigate, and the value is how far ahead of its middle it stands.
turret_kind:  kind shaker_mesh, move_turret, touch_foe, 8, 250, HITTABLE | TARGET, 26, 1.7, 5.0, 1.7
tower_kind:   kind tower_mesh, move_on_deck, touch_land, 1, 0, LAND, 34, 4.2, 21.0, 4.0
vent_kind:    kind vent_mesh, move_on_deck, touch_foe, VENT_HEALTH, 1000, HITTABLE | TARGET | BOSS, 26, 4.6, 5.0, 4.6

        .macro on_deck what, x, z
        .long \what
        .float \x, \z
        .endm
deck_list:
        on_deck turret_kind, -12.0, -132.0
        on_deck turret_kind, 12.0, -132.0
        on_deck vent_kind, 0.0, -98.0
        on_deck tower_kind, -13.0, -70.0
        on_deck turret_kind, 10.0, -62.0
        on_deck tower_kind, 11.0, -34.0
        on_deck turret_kind, -14.0, -20.0
        on_deck vent_kind, -11.0, 8.0
        on_deck tower_kind, 3.0, 34.0
        on_deck turret_kind, 14.0, 46.0
        on_deck turret_kind, -12.0, 58.0
        on_deck vent_kind, 11.0, 80.0
        on_deck tower_kind, -9.0, 104.0
        on_deck tower_kind, 9.0, 104.0
        on_deck turret_kind, 0.0, 128.0
        .long 0

move_frigate:
        ldw  r8, [p7 + THING_AGE]
        cmp  r8, #1
        jne  @here
        mov  r0, #FRIGATE_HEALTH
        stw  [boss_most], r0
        stw  [boss_health], r0
        movf p0, #FRIGATE_START
        stp  [frigate_far], p0
        movf p0, #DECK_HIDDEN
        stp  [p7 + PLACE_Y], p0
        movp p5, #deck_list
@next:  ldp  p0, [p5]
        cmpp p0, #0
        jeq  @here
        pushp p5
        call new_foe
        popp p5
        stp  [p6 + THING_FROM], p7
        ldp  p0, [p5 + 4]
        stp  [p6 + PLACE_X], p0
        ldp  p0, [p5 + 8]
        stp  [p6 + THING_VALUE], p0
        ldw  r0, [RANDOM]
        and  r0, #63
        stw  [p6 + THING_WAIT], r0
        addp p5, #12
        jmp  @next

@here:  ldp  p0, [frigate_far]
        subf p0, #FRIGATE_SLOWER
        cmpf p0, #FRIGATE_ENDS
        jges @above
        movf p1, #DECK_HIDDEN
        stp  [p7 + PLACE_Y], p1
        movp p0, #around_text
        mov  r2, #WHO_SALTINE
        call radio
        movf p0, #FRIGATE_AGAIN
@above: stp  [frigate_far], p0
        ldp  p1, [ship + PLACE_Z]
        addf p0, p1
        stp  [p7 + PLACE_Z], p0
        ldp  p1, [pace]
        subf p1, #FRIGATE_SLOWER
        stp  [p7 + THING_SPEED_Z], p1
        ldw  r0, [boss_health]
        test r0, r0
        jeq  @dying
        ; It rises, slower the closer it is.
        movf p0, #DECK_HIGH
        ldp  p1, [p7 + PLACE_Y]
        subf p0, p1
        mulf p0, #0.022
        addf p1, p0
        stp  [p7 + PLACE_Y], p1
        ret

@dying: ldw  r0, [p7 + THING_FROM]    ; frames since its end began
        add  r0, #1
        stw  [p7 + THING_FROM], r0
        cmp  r0, #1
        jne  @sinks
        effect sound_blast
        movp p0, #end_text
        mov  r2, #WHO_SALTINE
        jmp  radio
@sinks: cmp  r0, #190
        jgeu @gone
        ext  p0, r0
        itof p0, p0
        mulf p0, #-0.0022
        ldp  p1, [p7 + PLACE_Y]
        addf p1, p0
        stp  [p7 + PLACE_Y], p1
        ldw  r1, [p7 + PLACE_ANGLE_Z]
        add  r1, #14
        stw  [p7 + PLACE_ANGLE_Z], r1
        mov  r2, r0
        and  r0, #7
        jne  @done
        test r2, #31
        jeq  @loud
        effect sound_burst
        jmp  @blast
@loud:  effect sound_break
        mov  r0, #12
        stw  [shake], r0
@blast: ; A blast somewhere on the deck ahead.
        movp p0, #flash_kind
        call new_bit
        jeq  @done
        call any_way
        mulf p0, #22
        stp  [p6 + PLACE_X], p0
        ldp  p0, [p7 + PLACE_Y]
        addf p0, #3
        stp  [p6 + PLACE_Y], p0
        call any_way
        mulf p0, #50
        addf p0, #105
        ldp  p1, [ship + PLACE_Z]
        addf p0, p1
        stp  [p6 + PLACE_Z], p0
        ldp  p0, [p7 + THING_SPEED_Z]
        stp  [p6 + THING_SPEED_Z], p0
        movf p0, #4
        stp  [p6 + THING_VALUE], p0
@done:  ret
@gone:  mov  r0, #0
        stw  [boss_most], r0
        mov  r0, #60
        stw  [shake], r0
        mov  r0, #8
        stw  [flash_time], r0
        effect sound_blast
        ; Its middle may be far behind by now, so it ends where the player sees it.
        ldp  p0, [ship + PLACE_Z]
        addf p0, #110
        stp  [p7 + PLACE_Z], p0
        movf p0, #20
        call explode
        movf p0, #13
        call explode
        jmp  remove

around_text: .byte "FULL SPEED! WE GO AROUND, AND", 10, "THEN WE CRUSH THAT JAR!", 0
end_text:   .byte "NOT THE REACTOR! MY BEAUTIFUL", 10, "SHIP IS CRUMBLING!", 0

; Stay where it stands on the deck. In: p7 = the thing. Out: Z is set if the frigate is gone, along with
; this. Changes p0 and p6.
move_on_deck:
        ldp  p6, [p7 + THING_FROM]
        ldp  p0, [p6 + THING_KIND]
        cmpp p0, #frigate_kind
        jne  @gone
        ldp  p0, [p6 + PLACE_Y]
        stp  [p7 + PLACE_Y], p0
        ldp  p0, [p6 + THING_SPEED_Z]
        stp  [p7 + THING_SPEED_Z], p0
        ldp  p0, [p6 + PLACE_Z]
        ldp  p6, [p7 + THING_VALUE]
        addf p0, p6
        stp  [p7 + PLACE_Z], p0
        movp p0, #1
        cmpp p0, #0
        ret
@gone:  call remove
        cmpp p0, #0
        ret

move_turret:
        call move_on_deck
        jeq  @done
        ldw  r0, [p7 + PLACE_ANGLE_Y]
        add  r0, #$0100
        stw  [p7 + PLACE_ANGLE_Y], r0
        ldp  p0, [p7 + PLACE_Y]
        cmpf p0, #-12
        jlts @done                    ; not while it is far below
        ldw  r0, [boss_health]
        test r0, r0
        jeq  @done
        mov  r3, #36
        jmp  shoot_often
@done:  ret
