; Other planes at the airport that the radio belongs to: they taxi, take off and land, and one can hear them
; on the frequency of the tower. They keep out of the player's way, and nobody can hit them.
;
; All of them are measured from the middle of the runway in use, in the direction of a landing.

T_WAY    = 0                          ; what it does:
WAY_NONE   = 0
WAY_LANDS  = 1
WAY_LEAVES = 2
T_STEP   = 2                          ; how far it has come with that
T_NAME   = 4                          ; its line in `traffic_names`
T_JET    = 6                          ; 0 for a small plane, 4 for an airliner
T_AHEAD  = 8                          ; meters ahead of the middle of the runway,
T_ASIDE  = 12                         ; to its right,
T_HIGH   = 16                         ; and from the wheels to the ground
T_SPEED  = 20                         ; meters a second
T_EXIT   = 24                         ; how far ahead it leaves the runway
T_TURN   = 28                         ; its heading, from that of the runway
T_NOSE   = 30                         ; and how far its nose is up, or how long it has stood on the ramp
T_SIZE   = 32
MOST_TRAFFIC = 2
        .var traffic, MOST_TRAFFIC * T_SIZE
        .var traffic_strip, 4         ; the runway that they use, or 0
        .var traffic_end, 2
        .var traffic_wait, 2          ; pictures until the next one comes
        .var traffic_dice, 2
        .var traffic_long, 4          ; from the middle of the runway to its end
        .var traffic_wide, 4          ; from its middle to where planes wait beside it
        .var picture_step, 4          ; how many seconds this picture takes
        .var traffic_pause, 2         ; 1 for tests: nobody new comes
        .var ramp_ahead, 4            ; where they park
        .var ramp_aside, 4
        .var way_aside, 4             ; and the taxiway to there
        .var way_side, 4              ; 1 or -1: the side of the runway where that is

        ; What the player does, for the others.
        .var player_on, 2             ; 1 if it is on the runway or about to be
        .var player_comes, 2          ; 1 if it is on the final leg
        .var busy_reach, 4            ; how many meters before the runway somebody is in the way of others
        .macro busy_within reach
        movf p0, #-\reach
        stp  [busy_reach], p0
        call runway_busy
        .endm

        .macro of_class which
        ext  p0, r0
        addp p0, #\which
        ldp  p0, [p0]
        .endm
; For small planes, and for airliners.
taxi_speeds:   .float 9.0, 15.0
final_speeds:  .float 34.0, 68.0
leave_speeds:  .float 29.0, 72.0
climb_speeds:  .float 38.0, 85.0
gather_speeds: .float 2.0, 2.4        ; how much faster each second
climb_rates:   .float 3.8, 12.0
traffic_meshes: .long parked, airliner

; Out: r0 = dice. Changes p0.
throw:  ldw  r0, [traffic_dice]
        mov  r1, #25173
        mul  p0, r0, r1
        add  r0, #13849
        stw  [traffic_dice], r0
        shr  r0, #4
        ret

; ---- Beginning ----

; Nobody is there. Changes r0 and p0.
clear_traffic:
        mov  r0, #WAY_NONE
        stw  [traffic + T_WAY], r0
        stw  [traffic + T_SIZE + T_WAY], r0
        movp p0, #0
        stp  [traffic_strip], p0
        mov  r0, #1200
        stw  [traffic_wait], r0
        ret

; Once at the start of a flight, after the runway in use is known: somebody was there before. Changes everything.
begin_traffic:
        ldw  r0, [FRAME]
        stw  [traffic_dice], r0
        call throw
        mov  r0, #0
        stw  [player_on], r0
        stw  [player_comes], r0
        call clear_traffic
        call measure_traffic
        ldw  r0, [traffic_pause]
        test r0, r0
        jeq  @some
        ret
@some:  ldw  r0, [start_chosen]
        cmp  r0, #START_FINAL
        jeq  @before
        cmp  r0, #START_PARKED
        jeq  @comes
        ; It has just taken off.
        movp p7, #traffic
        call new_plane
        mov  r0, #WAY_LEAVES
        stw  [p7 + T_WAY], r0
        mov  r0, #LEAVE_CLIMB
        stw  [p7 + T_STEP], r0
        ldp  p0, [traffic_long]
        mulf p0, #0.8
        stp  [p7 + T_AHEAD], p0
        movf p0, #70
        stp  [p7 + T_HIGH], p0
        ldw  r0, [p7 + T_JET]
        of_class climb_speeds
        stp  [p7 + T_SPEED], p0
        ret
@before:
        ; It has just landed, and is on the way to the ramp.
        movp p7, #traffic
        call new_plane
        mov  r0, #WAY_LANDS
        stw  [p7 + T_WAY], r0
        mov  r0, #LAND_TO_RAMP
        stw  [p7 + T_STEP], r0
        ldp  p0, [traffic_long]
        mulf p0, #0.3
        stp  [p7 + T_AHEAD], p0
        ldp  p0, [way_aside]
        stp  [p7 + T_ASIDE], p0
        ret
@comes: movp p7, #traffic
        jmp  land_one

; Everything that follows from the runway. Changes everything.
measure_traffic:
        ldp  p7, [use_strip]
        stp  [traffic_strip], p7
        ldw  r0, [use_end]
        stw  [traffic_end], r0
        ldp  p0, [p7 + STRIP_LONG]
        stp  [traffic_long], p0
        ldp  p0, [p7 + STRIP_WIDE]
        addf p0, #30
        stp  [traffic_wide], p0
        ; The ramp is measured from the first runway. First to where it is from the plane.
        ldp  p6, [use_port]
        call find_ramp
        stp  [ramp_ahead], p3
        ; Traffic stands closer to the taxiway than the player, or it would be in the way.
        subf p4, p5
        mulf p4, #0.55
        addf p4, p5
        stp  [ramp_aside], p4
        stp  [way_aside], p5
        ldp  p7, [p6 + AIRPORT_STRIP]
        ldp  p0, [ports]
        addp p7, p0
        call from_plane
        movp p5, p0
        movp p6, p1
        ldw  r8, [p7 + STRIP_HEADING]
        push r8
        ldp  p7, [use_strip]
        call from_plane
        subf p5, p0
        subf p6, p1                   ; from the middle of the one runway to that of the other
        pop  r8
        ldw  r9, [p7 + STRIP_HEADING]
        ldw  r0, [use_end]
        test r0, r0
        jeq  @first
        add  r9, #$8000
@first: ldp  p0, [ramp_ahead]
        ldp  p1, [way_aside]
        call @turn
        stp  [way_aside], p1
        ldp  p0, [ramp_ahead]
        ldp  p1, [ramp_aside]
        call @turn
        addf p0, #75                  ; the player begins at its left, and should have room
        stp  [ramp_ahead], p0
        stp  [ramp_aside], p1
        movf p0, #1
        cmpf p1, #0
        jges @right
        negf p0
@right: stp  [way_side], p0
        ret
; From one runway's directions to those of another. In: p0 and p1 = ahead and aside, r8 and r9 = the headings,
; p5 and p6 = from the one middle to the other, to the east and north. Out: p0 and p1. Changes p2 and p3, p7.
@turn:  sin  p2, r8
        cos  p3, r8
        movp p7, p0
        mulf p7, p2
        mulf p0, p3
        mulf p3, p1
        addf p3, p7
        addf p3, p5                   ; east
        mulf p1, p2
        subf p0, p1
        addf p0, p6                   ; north
        sin  p1, r9
        cos  p2, r9
        movp p7, p0
        mulf p7, p2
        mulf p0, p1
        mulf p1, p3
        mulf p2, p3
        addf p7, p1
        subf p2, p0
        movp p0, p7
        movp p1, p2
        ret

; A name, and what kind of plane that is. In: p7 = its place. Changes p0 to p2.
new_plane:
        movp p0, #0
        stp  [p7 + T_ASIDE], p0
        stp  [p7 + T_HIGH], p0
        stp  [p7 + T_TURN], p0
        stp  [p7 + T_SPEED], p0
        ; Small planes come everywhere, and airliners to where there are terminals.
        ldp  p2, [use_port]
        ldw  r4, [p2 + AIRPORT_CLASS]
        call throw
        mov  r2, #0
        test r4, r4
        jeq  @small
        cmp  r4, #2
        jeq  @most
        test r0, #1
        jeq  @small
@most:  test r0, #$70
        jeq  @small
        mov  r2, #4
@small: stw  [p7 + T_JET], r2
        shr  r0, #7
        ; No two at once have the same name.
        and  r0, #6
        cmpp p7, #traffic
        jeq  @even
        add  r0, #1
@even:  test r2, r2
        jeq  @named
        add  r0, #8
        ; Other companies fly elsewhere.
        ldp  p2, [use_port]
        ldw  r4, [p2 + AIRPORT_RADIO]
        test r4, #AMERICAN
        jne  @named
        add  r0, #8
@named: stw  [p7 + T_NAME], r0
        ret

; ---- Each picture ----

; Changes everything.
run_traffic:
        ldp  p0, [use_strip]
        cmpp p0, #0
        jeq  clear_traffic
        ldp  p1, [traffic_strip]
        cmpp p0, p1
        jne  @other
        ldw  r0, [use_end]
        ldw  r1, [traffic_end]
        cmp  r0, r1
        jeq  @same
@other: call clear_traffic
        jmp  measure_traffic
@same:  ldw  r0, [steps]
        ext  p0, r0
        itof p0, p0
        mulf p0, #1.0 / 60
        stp  [picture_step], p0
        ldw  r0, [stage_time]
        and  r0, #7
        cmp  r0, #4
        jne  @move
        call watch_player
@move:  mov  r0, #0
@next:  push r0
        mov  r1, #T_SIZE
        mul  p7, r0, r1
        addp p7, #traffic
        ldw  r1, [p7 + T_WAY]
        test r1, r1
        jeq  @moved
        call move_other
@moved: pop  r0
        add  r0, #1
        cmp  r0, #MOST_TRAFFIC
        jne  @next
        ; Does another one come?
        ldw  r0, [traffic_pause]
        test r0, r0
        jne  @done
        ldw  r0, [traffic_wait]
        sub  r0, #1
        stw  [traffic_wait], r0
        jne  @done
        call throw
        and  r0, #1023
        add  r0, #900
        ldp  p2, [use_port]
        ldw  r4, [p2 + AIRPORT_CLASS]
        test r4, r4
        jne  @busy
        shl  r0, #1
@busy:  stw  [traffic_wait], r0
        call player_away
        cmpf p0, #16000
        jgts @done
        ; Never two that do the same.
        movp p7, #traffic
        ldw  r0, [traffic + T_WAY]
        ldw  r1, [traffic + T_SIZE + T_WAY]
        test r0, r0
        jeq  @found
        movp p7, #traffic + T_SIZE
        test r1, r1
        jne  @done
@found: add  r0, r1
        cmp  r0, #WAY_LANDS
        jeq  leave_one
        cmp  r0, #WAY_LEAVES
        jeq  land_one
        call throw
        test r0, #1
        jeq  leave_one
        jmp  land_one
@done:  ret

; Out: p0 = meters from the player to the middle of the runway. Changes p1 and p2, p7.
player_away:
        ldp  p7, [traffic_strip]
        call from_plane
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p0, p0
        ret

; Where is the player, for the others? Changes everything.
watch_player:
        ldw  r0, [pattern_side]
        push r0
        call find_leg
        pop  r0
        stw  [pattern_side], r0
        mov  r8, #0
        mov  r9, #0
        ldw  r0, [atc]
        cmp  r0, #ATC_TAKEOFF
        jne  @ground
        ldp  p0, [above_ground]
        cmpf p0, #100
        jgts @ground
        mov  r8, #1
@ground:
        ldp  p0, [above_ground]
        cmpf p0, #15
        jgts @air
        ldp  p0, [leg_aside]
        absf p0
        ldp  p1, [traffic_wide]
        subf p1, #12
        cmpf p0, p1
        jgts @air
        ldp  p0, [leg_ahead]
        absf p0
        ldp  p1, [traffic_long]
        cmpf p0, p1
        jgts @air
        mov  r8, #1
@air:   ldw  r0, [pattern_leg]
        cmp  r0, #LEG_FINAL
        jne  @known
        ldp  p0, [leg_before]
        cmpf p0, #6000
        jgts @known
        mov  r9, #1
@known: stw  [player_on], r8
        stw  [player_comes], r9
        ret

; Is somebody on the runway, or about to land on it? Out: r0 = 0 if not, 1 for somebody who comes, 2 for somebody
; who is there, and p7 = who. Changes p0 to p2.
runway_busy:
        movp p7, #traffic
        call @look
        jne  @done
        addp p7, #T_SIZE
        call @look
@done:  ret
@look:  ldw  r1, [p7 + T_WAY]
        mov  r0, #0
        test r1, r1
        jeq  @said
        ldp  p1, [p7 + T_ASIDE]
        absf p1
        ldp  p2, [traffic_wide]
        subf p2, #14
        cmpf p1, p2
        jgts @free
        ldp  p1, [p7 + T_AHEAD]
        ldp  p2, [traffic_long]
        cmpf p1, p2
        jgts @free                    ; it is on its way
        addf p1, p2
        ldp  p2, [p7 + T_HIGH]
        cmpf p2, #20
        jgts @comes
        mov  r0, #2
        jmp  @said
@comes: cmpf p1, #0
        jgts @free                    ; it has taken off
        ldp  p2, [busy_reach]
        cmpf p1, p2
        jlts @free
        mov  r0, #1
        jmp  @said
@free:  mov  r0, #0
@said:  test r0, r0
        ret

; ---- Coming in ----

LAND_FINAL    = 0
LAND_ROLL     = 1
LAND_OFF      = 2
LAND_TO_RAMP  = 3
LAND_PARK     = 4
LAND_STANDS   = 5
FINAL_BEGINS  = 5600.0

; In: p7 = a free place. Changes everything but p7.
land_one:
        ; Not if the player is about to be there.
        ldw  r0, [player_on]
        ldw  r1, [player_comes]
        or   r0, r1
        jne  @no
        ldw  r0, [atc]
        cmp  r0, #ATC_LAND
        jeq  @no
        cmp  r0, #ATC_HOLD
        jeq  @no
        call new_plane
        mov  r0, #WAY_LANDS
        stw  [p7 + T_WAY], r0
        mov  r0, #LAND_FINAL
        stw  [p7 + T_STEP], r0
        ldp  p0, [traffic_long]
        addf p0, #FINAL_BEGINS
        negf p0
        stp  [p7 + T_AHEAD], p0
        ldw  r0, [p7 + T_JET]
        of_class final_speeds
        stp  [p7 + T_SPEED], p0
        call final_height
        movp p0, #air_final
        movp p1, #air_land
        ldp  p2, [use_port]
        ldw  r8, [p2 + AIRPORT_RADIO]
        test r8, #HAS_TOWER
        jne  overhear
        movp p0, #lone_final
        movp p1, #0
        jmp  overhear
@no:    ret

; On the line that its lamps show. Changes p0.
final_height:
        ldp  p0, [p7 + T_AHEAD]
        negf p0
        ldp  p1, [traffic_long]
        subf p0, p1
        addf p0, #300
        mulf p0, #0.0524
        limit p0, 0.0, 1000.0
        stp  [p7 + T_HIGH], p0
        ret

; In: p7 = a plane. Changes everything but p7.
move_other:
        ldw  r0, [p7 + T_WAY]
        ldw  r1, [p7 + T_STEP]
        cmp  r0, #WAY_LEAVES
        jeq  move_leaving
        cmp  r1, #LAND_FINAL
        jeq  @final
        cmp  r1, #LAND_ROLL
        jeq  @roll
        cmp  r1, #LAND_OFF
        jeq  @off
        cmp  r1, #LAND_TO_RAMP
        jeq  @ramp
        cmp  r1, #LAND_PARK
        jeq  @park
        ; It goes away when nobody looks, or leaves again after a while.
        ldw  r1, [p7 + T_NOSE]
        add  r1, #1
        cmp  r1, #1800
        jeq  @leaves
        stw  [p7 + T_NOSE], r1
        jmp  vanish
@leaves:
        mov  r1, #0
        stw  [p7 + T_NOSE], r1
        stw  [p7 + T_STEP], r1        ; LEAVE_RAMP
        mov  r1, #WAY_LEAVES
        stw  [p7 + T_WAY], r1
        ret
@final: call go_ahead
        call final_height
        mov  r4, #0
        ldp  p1, [p7 + T_HIGH]
        cmpf p1, #12
        jgts @flies
        mov  r4, #900                 ; the nose comes up
@flies: stw  [p7 + T_NOSE], r4
        cmpf p1, #0
        jeq  @down
        ; Is the player in the way?
        ldw  r0, [player_on]
        test r0, r0
        jeq  @go_on
        cmpf p1, #45
        jgts @go_on
        mov  r0, #WAY_LEAVES
        stw  [p7 + T_WAY], r0
        mov  r0, #LEAVE_CLIMB
        stw  [p7 + T_STEP], r0
        movp p0, #air_around
        movp p1, #air_goes
        jmp  overhear
@go_on: ret
@down:  mov  r0, #LAND_ROLL
@step:  stw  [p7 + T_STEP], r0
        ret
@roll:  call go_ahead
        ldw  r0, [p7 + T_NOSE]
        sub  r0, #30
        jges @nose
        mov  r0, #0
@nose:  stw  [p7 + T_NOSE], r0
        ; The end of the runway must not come first.
        ldp  p0, [picture_step]
        mulf p0, #-2.2
        ldp  p1, [p7 + T_SPEED]
        addf p1, p0
        cmpf p1, #9
        jles @slow
        stp  [p7 + T_SPEED], p1
        ret
@slow:  ldp  p0, [p7 + T_AHEAD]
        addf p0, #25
        stp  [p7 + T_EXIT], p0
        mov  r0, #LAND_OFF
        jmp  @step
@off:   ldp  p0, [p7 + T_EXIT]
        ldp  p1, [way_aside]
        call taxi_to
        jne  @go_on
        mov  r0, #LAND_TO_RAMP
        jmp  @step
@ramp:  ldp  p0, [ramp_ahead]
        ldp  p1, [way_aside]
        call taxi_to
        jne  @go_on
        mov  r0, #LAND_PARK
        jmp  @step
@park:  ldp  p0, [ramp_ahead]
        ldp  p1, [ramp_aside]
        call taxi_to
        jne  @go_on
        mov  r0, #LAND_STANDS
        jmp  @step

; Straight on, with its speed. Changes p0 and p1.
go_ahead:
        ldp  p0, [p7 + T_SPEED]
        ldp  p1, [picture_step]
        mulf p0, p1
        ldp  p1, [p7 + T_AHEAD]
        addf p0, p1
        stp  [p7 + T_AHEAD], p0
        ret

; Over the ground toward a point. In: p0 and p1 = where that is, ahead and aside. Out: the flag Z is set once it is
; there. Changes everything but p7.
taxi_to:
        ldp  p2, [p7 + T_AHEAD]
        subf p0, p2
        ldp  p2, [p7 + T_ASIDE]
        subf p1, p2
        atan2 r8, p1, p0
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p6, p0
        ; The nose turns to there, and it goes slower in a turn.
        ldw  r9, [p7 + T_TURN]
        sub  r8, r9
        mov  r10, r8
        jges @side
        neg  r10
@side:  ldw  r0, [p7 + T_JET]
        of_class taxi_speeds
        cmp  r10, #3000
        jltu @fast
        mulf p0, #0.45
@fast:  movp p5, p0                   ; its speed: r10 is not needed any more
        cmp  r8, #240
        jles @not_right
        mov  r8, #240
@not_right:
        cmp  r8, #-240
        jges @not_left
        mov  r8, #-240
@not_left:
        add  r9, r8
        stw  [p7 + T_TURN], r9
        ; It waits for the player.
        call @blocked
        jne  @moves
        movf p5, #0
@moves: stp  [p7 + T_SPEED], p5
        ldw  r9, [p7 + T_TURN]
        ldp  p0, [picture_step]
        mulf p5, p0
        cos  p0, r9
        mulf p0, p5
        ldp  p1, [p7 + T_AHEAD]
        addf p0, p1
        stp  [p7 + T_AHEAD], p0
        sin  p0, r9
        mulf p0, p5
        ldp  p1, [p7 + T_ASIDE]
        addf p0, p1
        stp  [p7 + T_ASIDE], p0
        mov  r0, #0
        cmpf p6, #9
        jles @there
        mov  r0, #1
@there: test r0, r0
        ret
; Out: the flag Z is set if the player is right ahead of it. Changes p0 to p3.
@blocked:
        ldp  p0, [above_ground]
        cmpf p0, #20
        jgts @clear
        ldp  p0, [leg_ahead]
        ldp  p1, [p7 + T_AHEAD]
        subf p0, p1
        ldp  p1, [leg_aside]
        ldp  p2, [p7 + T_ASIDE]
        subf p1, p2
        ldw  r9, [p7 + T_TURN]
        sin  p2, r9
        cos  p3, r9
        mulf p2, p1
        mulf p3, p0
        addf p2, p3                   ; how far ahead of it that is
        cmpf p2, #0
        jlts @clear
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        cmpf p0, #45 * 45
        jgts @clear
        mov  r0, #0
        test r0, r0
        ret
@clear: mov  r0, #1
        test r0, r0
        ret

; Take it away if nobody sees that. Changes p0 to p5.
vanish: call traffic_place
        movp p2, p0
        mulf p2, p2
        movp p3, p1
        mulf p3, p3
        addf p2, p3
        cmpf p2, #3000.0 * 3000.0
        jgts @gone
        ldw  r8, [plane_angles + 2]
        sin  p2, r8
        mulf p2, p0
        cos  p3, r8
        mulf p3, p1
        addf p2, p3
        cmpf p2, #-60
        jges @stays
@gone:  mov  r0, #WAY_NONE
        stw  [p7 + T_WAY], r0
@stays: ret

; ---- Taking off ----

LEAVE_RAMP    = 0
LEAVE_TAXI    = 1
LEAVE_SHORT   = 2
LEAVE_WAITS   = 3
LEAVE_LINE_UP = 4
LEAVE_ROLL    = 5
LEAVE_CLIMB   = 6

; In: p7 = a free place. Changes everything but p7.
leave_one:
        call new_plane
        mov  r0, #WAY_LEAVES
        stw  [p7 + T_WAY], r0
        ; Its nose is toward the runway.
        mov  r0, #$C000
        ldp  p1, [way_side]
        cmpf p1, #0
        jges @right
        mov  r0, #$4000
@right: stw  [p7 + T_TURN], r0
        ; It must not appear in front of the player.
        ldp  p0, [leg_ahead]
        ldp  p1, [ramp_ahead]
        subf p0, p1
        mulf p0, p0
        ldp  p1, [leg_aside]
        ldp  p2, [ramp_aside]
        subf p1, p2
        mulf p1, p1
        addf p0, p1
        cmpf p0, #250 * 250
        jlts @far
        mov  r0, #LEAVE_RAMP
        stw  [p7 + T_STEP], r0
        ldp  p0, [ramp_ahead]
        stp  [p7 + T_AHEAD], p0
        ldp  p0, [ramp_aside]
        stp  [p7 + T_ASIDE], p0
        ret
@far:   ; It comes along the taxiway from farther up.
        mov  r0, #LEAVE_TAXI
        stw  [p7 + T_STEP], r0
        ldp  p0, [ramp_ahead]
        addf p0, #450
        stp  [p7 + T_AHEAD], p0
        ldp  p0, [way_aside]
        stp  [p7 + T_ASIDE], p0
        mov  r0, #$8000
        stw  [p7 + T_TURN], r0
        ret

; Where it gets onto the runway. Out: p0 = that, meters ahead. Changes p1.
leave_ahead:
        ldp  p0, [traffic_long]
        cmpf p0, #ENOUGH_RUNWAY
        jlts @end
        ldw  r2, [p7 + T_JET]
        test r2, r2
        jne  @end
        movf p0, #0
        ret
@end:   subf p0, #15
        negf p0
        ret

move_leaving:
        ldw  r0, [p7 + T_JET]
        cmp  r1, #LEAVE_CLIMB
        jeq  @climb
        cmp  r1, #LEAVE_ROLL
        jeq  @roll
        cmp  r1, #LEAVE_LINE_UP
        jeq  @line_up
        cmp  r1, #LEAVE_WAITS
        jeq  @waits
        cmp  r1, #LEAVE_SHORT
        jeq  @short
        cmp  r1, #LEAVE_TAXI
        jeq  @taxi
        ldp  p0, [ramp_ahead]
        ldp  p1, [way_aside]
        jmp  @goes
@taxi:  call leave_ahead
        ldp  p1, [way_aside]
        jmp  @goes
@short: call leave_ahead
        ldp  p1, [traffic_wide]
        ldp  p2, [way_side]
        mulf p1, p2
@goes:  call taxi_to
        jeq  @step
        ret
@step:  ldw  r0, [p7 + T_STEP]
        add  r0, #1
        stw  [p7 + T_STEP], r0
@done:  ret
; Everybody else goes first.
@waits: ldw  r0, [player_on]
        ldw  r1, [player_comes]
        or   r0, r1
        jne  @done
        ldw  r0, [atc]
        cmp  r0, #ATC_TAKEOFF
        jeq  @done
        cmp  r0, #ATC_LAND
        jeq  @done
        cmp  r0, #ATC_HOLD
        jeq  @done
        pushp p7
        busy_within 2500
        popp p7
        jne  @done
        call @step
        movp p0, #air_leave
        movp p1, #air_leaves
        ldp  p2, [use_port]
        ldw  r8, [p2 + AIRPORT_RADIO]
        test r8, #HAS_TOWER
        jne  overhear
        movp p0, #lone_leave
        movp p1, #0
        jmp  overhear
@line_up:
        call leave_ahead
        addf p0, #30
        movf p1, #0
        jmp  @goes
; Faster, with the nose along the runway.
@roll:  ldw  r1, [p7 + T_TURN]
        mov  r2, r1
        sar  r2, #3
        sub  r1, r2
        stw  [p7 + T_TURN], r1
        ldp  p1, [p7 + T_ASIDE]
        mulf p1, #0.96
        stp  [p7 + T_ASIDE], p1
        call @gather
        call go_ahead
        ldw  r0, [p7 + T_JET]
        of_class leave_speeds
        ldp  p1, [p7 + T_SPEED]
        cmpf p1, p0
        jges @step
        ret
@climb: call @gather
        call go_ahead
        ldw  r1, [p7 + T_NOSE]
        add  r1, #30
        cmp  r1, #1500
        jles @nose
        mov  r1, #1500
@nose:  stw  [p7 + T_NOSE], r1
        ldw  r0, [p7 + T_JET]
        of_class climb_rates
        ldp  p1, [picture_step]
        mulf p0, p1
        ldw  r1, [p7 + T_NOSE]
        ext  p1, r1
        itof p1, p1
        mulf p1, #1.0 / 1500
        mulf p0, p1
        ldp  p1, [p7 + T_HIGH]
        addf p0, p1
        stp  [p7 + T_HIGH], p0
        ldp  p0, [p7 + T_AHEAD]
        ldp  p1, [traffic_long]
        subf p0, p1
        cmpf p0, #11000
        jlts @done
        mov  r0, #WAY_NONE
        stw  [p7 + T_WAY], r0
        ret
; Up to the speed of its climb. In: r0 = its class.
@gather:
        push r0
        of_class gather_speeds
        ldp  p1, [picture_step]
        mulf p0, p1
        ldp  p3, [p7 + T_SPEED]
        addf p3, p0
        pop  r0
        of_class climb_speeds
        cmpf p3, p0
        jles @speed
        movp p3, p0
@speed: stp  [p7 + T_SPEED], p3
        ret

; ---- What one hears of them ----

        .var heard_name, 2            ; who that is about
        .var heard_next, 4            ; what comes after it, or 0
        .var overheard, 2             ; 1 while it is not about the player

; Somebody else talks on this frequency, if the player listens to it and nobody else does. In: p0 = a template
; for a pilot, p1 = one for the tower after that, or 0, and p7 = the plane. Changes everything but p7.
overhear:
        ldw  r8, [radio_open]
        test r8, r8
        jne  @no
        ldw  r8, [speech_on]
        cmp  r8, #SPEECH_TALKS
        jeq  @no
        ldw  r8, [next_wait]
        test r8, r8
        jne  @no
        ldp  p4, [due]
        cmpp p4, #0
        jne  @no
        ldp  p4, [station_port]
        ldp  p5, [use_port]
        cmpp p4, p5
        jne  @no
        ldw  r8, [station_kind]
        cmp  r8, #TOWER
        jne  @no
        ldw  r8, [p7 + T_NAME]
        stw  [heard_name], r8
        pushp p7
        stp  [heard_next], p1
        call other_says
        ldp  p0, [heard_next]
        cmpp p0, #0
        jeq  @alone
        movp p0, #answer_other
        mov  r2, #25
        call speak_later
@alone: popp p7
@no:    ret
; In: p0 = a template. The voice goes with the name.
other_says:
        ldw  r5, [heard_name]
        shl  r5, #4
        and  r5, #127
        add  r5, #200
        jmp  say_to_others
answer_other:
        ldp  p0, [heard_next]
        pushp p0
        call station_voice
        popp p0
say_to_others:
        mov  r4, #OTHERS_TEXT
        mov  r6, #1
        call say_it
        mov  r0, #1
        stw  [overheard], r0
        ret

say_other:
        ldw  r0, [heard_name]
        ext  p0, r0
        shlp p0, #2
        addp p0, #traffic_names
        ldp  p0, [p0]
        jmp  add_words
; What kind of plane it is.
say_kind:
        ldw  r4, [heard_name]
        movp p0, #small_kind
        cmp  r4, #8
        jltu add_words
        movp p0, #jet_kind
        jmp  add_words
small_kind: .byte "SESSILE", 0
jet_kind:   .byte "BORING", 0

; Eight small planes, then eight airlines of America and eight of elsewhere.
traffic_names:
        .long n_0, n_1, n_2, n_3, n_4, n_5, n_6, n_7, a_0, a_1, a_2, a_3, a_4, a_5, a_6, a_7
        .long e_0, e_1, e_2, e_3, e_4, e_5, e_6, e_7
n_0: .byte "SESSILE 72F", 0
n_1: .byte "PIPPER 3TA", 0
n_2: .byte "SESSILE 9KW", 0
n_3: .byte "BEECHNUT 81R", 0
n_4: .byte "PIPPER 6EL", 0
n_5: .byte "SESSILE 2DB", 0
n_6: .byte "MOONIE 14V", 0
n_7: .byte "SERIOUS 5SR", 0
a_0: .byte "ALASKAN'T 214", 0
a_1: .byte "DELTOID 88", 0
a_2: .byte "UNTIED 512", 0
a_3: .byte "SOUTHWEST-ISH 1440", 0
a_4: .byte "SLIME AIR 27", 0
a_5: .byte "JETBLOB 603", 0
a_6: .byte "SPEARMINT 319", 0
a_7: .byte "HAWAIIAN SHIRT 11", 0
e_0: .byte "SLIMEHANSA 441", 0
e_1: .byte "BRITISH HAIRWAYS 9", 0
e_2: .byte "AIR FRANTIC 62", 0
e_3: .byte "QUANTUMS 12", 0
e_4: .byte "SLINGAPORE 305", 0
e_5: .byte "K-L-UM 1007", 0
e_6: .byte "EMULATES 77", 0
e_7: .byte "SLIME AIR 270", 0

air_final:  .byte SAY_STATION, ", ", SAY_OTHER, ", 3 MILE FINAL ", SAY_RUNWAY, ".", 0
air_land:   .byte SAY_OTHER, ", ", SAY_WIND, ", ", SAY_RUNWAY, ", CLEARED TO LAND.", 0
air_leave:  .byte SAY_STATION, ", ", SAY_OTHER, ", READY FOR DEPARTURE.", 0
air_leaves: .byte SAY_OTHER, ", ", SAY_WIND, ", ", SAY_RUNWAY, ", CLEARED FOR TAKEOFF.", 0
air_around: .byte SAY_OTHER, ", GOING AROUND.", 0
air_goes:   .byte SAY_OTHER, ", ROGER, CLIMB STRAIGHT AHEAD.", 0
lone_final: .byte SAY_STATION, ", ", SAY_OTHER, ", 3 MILE FINAL ", SAY_RUNWAY, ", ", SAY_AIRPORT, ".", 0
lone_leave: .byte SAY_STATION, ", ", SAY_OTHER, ", TAKING OFF ", SAY_RUNWAY, ", ", SAY_AIRPORT, ".", 0

; ---- Pictures of them ----

; In: p7 = one of them. Out: p0 and p1 = meters to the east and north of the player, r9 = its heading. Changes p2 to p5.
traffic_place:
        pushp p7
        ldp  p7, [traffic_strip]
        call from_plane
        ldw  r9, [p7 + STRIP_HEADING]
        ldw  r8, [traffic_end]
        test r8, r8
        jeq  @first
        add  r9, #$8000
@first: popp p7
        sin  p2, r9
        cos  p3, r9
        ldp  p5, [p7 + T_AHEAD]
        push r9
        movp p4, p5
        mulf p4, p2
        mulf p5, p3
        addf p0, p4
        addf p1, p5
        ldp  p5, [p7 + T_ASIDE]
        movp p4, p5
        mulf p4, p3
        mulf p5, p2
        addf p0, p4
        subf p1, p5
        pop  r9
        ldw  r8, [p7 + T_TURN]
        add  r9, r8
        ret

; Changes everything.
draw_traffic:
        ldp  p0, [traffic_strip]
        cmpp p0, #0
        jeq  @done
        movp p7, #traffic
        call @one
        movp p7, #traffic + T_SIZE
@one:   ldw  r0, [p7 + T_WAY]
        test r0, r0
        jeq  @done
        call traffic_place
        movp p3, p0
        mulf p3, p3
        movp p2, p1
        mulf p2, p2
        addf p3, p2
        cmpf p3, #9000.0 * 9000.0
        jgts @done
        pushp p3
        pushp p0
        call new_place
        popp p0
        stp  [p5 + PLACE_X], p0
        stp  [p5 + PLACE_Z], p1
        stw  [p5 + PLACE_ANGLE_Y], r9
        ldp  p0, [p7 + T_SPEED]
        cmpf p0, #20
        ldw  r0, [p7 + T_NOSE]
        jgts @flies
        mov  r0, #0                   ; it stands
@flies: stw  [p5 + PLACE_ANGLE_X], r0
        ldp  p2, [use_port]
        ldw  r0, [p2 + AIRPORT_FEET]
        exts p0, r0
        itof p0, p0
        mulf p0, #FOOT
        ldp  p2, [p7 + T_HIGH]
        addf p0, p2
        stp  [p5 + PLACE_Y], p0
        ldw  r0, [p7 + T_JET]
        of_class traffic_meshes
        popp p1
        sqrt p1, p1
        call plain_from_far
        jmp  add_mesh
@done:  ret
