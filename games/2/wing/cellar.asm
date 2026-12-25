; Mission 5's own: the Salt Cellar, a station in the shape of a shaker. Its surface, its trench, and what
; is at the end of that.

; ---- On the surface

; Generators keep the trench closed. When its mouth opens, those that are left burn out.
mast_kind:    kind mast_mesh, move_mast, touch_foe, 36, 1000, HITTABLE | TARGET | GOAL, 34, 6.5, 13.0, 6.5
; Towers only stand in the way.
block_kind:   kind tower_mesh, stay, touch_land, 1, 0, LAND, 34, 4.2, 21.0, 4.0
; The way into the trench.
mouth_kind:   kind mouth_mesh, move_mouth, touch_shaft, 1, 0, GOAL, 0, 14.0, 9.0, 24.0

        .var mouth_open, 2            ; 1 when the trench is open

move_mast:
        ldw  r0, [mouth_open]
        test r0, r0
        jeq  @works
        ldw  r0, [RANDOM]
        and  r0, #31
        jne  @done
        effect sound_burst
        movf p0, #12
        call explode
        jmp  remove
@works: ldw  r0, [p7 + PLACE_ANGLE_Y]
        add  r0, #90
        stw  [p7 + PLACE_ANGLE_Y], r0
        mov  r3, #60
        jmp  shoot_often
@done:  ret

move_mouth:
        mov  r0, #1
        stw  [mouth_open], r0
        ret

; ---- In the trench

; The Baron again. He stays ahead of the ship, sways, and shoots back.
racer_kind:   kind baron_mesh, move_racer, touch_foe, RACER_HEALTH, 3000, FOE | BOSS, 26, 2.9, 2.2, 1.9
RACER_HEALTH = 100
RACER_FAR    = 62.0

move_racer:
        ldw  r8, [p7 + THING_AGE]
        cmp  r8, #1
        jne  @here
        mov  r0, #RACER_HEALTH
        stw  [boss_most], r0
        stw  [boss_health], r0
@here:  ; He comes from behind, over the ship, and takes his place.
        ldp  p0, [ship + PLACE_Z]
        addf p0, #RACER_FAR
        ldp  p1, [p7 + PLACE_Z]
        subf p0, p1
        mulf p0, #0.03
        ldp  p2, [pace]
        addf p0, p2
        stp  [p7 + THING_SPEED_Z], p0
        addf p1, p0
        stp  [p7 + PLACE_Z], p1
        mov  r1, #330
        mul  p0, r8, r1
        sin  p0, r0
        mulf p0, #10
        stp  [p7 + PLACE_X], p0
        mov  r1, #330
        mul  p0, r8, r1
        cos  p0, r0
        mulf p0, #5000
        ftoi p0, p0
        neg  r0
        stw  [p7 + PLACE_ANGLE_Z], r0
        mov  r1, #470
        mul  p0, r8, r1
        cos  p0, r0
        mulf p0, #5
        addf p0, #13
        ldp  p1, [p7 + PLACE_Y]
        subf p0, p1
        mulf p0, #0.05
        addf p0, p1
        stp  [p7 + PLACE_Y], p0
        ; Two grains, one after the other.
        ext  p0, r8
        mov  r3, #56
        mod  r0, p0, r3
        cmp  r0, #0
        jeq  @shoots
        cmp  r0, #8
        jeq  @shoots
        ret
@shoots:
        jmp  shoot

; The wall at the end, with the hole that the salt pours out of. The ship flies toward it. If the hole is
; still there when the ship is close, it has to pull up and fly around.
wall_kind:    kind wall_mesh, move_wall, 0, 1, 0, WANTED, 34, 0.0, 0.0, 0.0
port_kind:    kind port_mesh, move_port, 0, PORT_HEALTH, 5000, HITTABLE | TARGET | BOSS, 34, 6.0, 6.0, 2.5

PORT_HEALTH  = 120
WALL_START   = 430.0                  ; how far ahead it is at first
WALL_CLOSE   = 42.0                   ; and when it is too late
WALL_COMES   = 0.95                   ; how much closer it gets in a frame

        .var wall_far, 4

move_wall:
        ldw  r0, [p7 + THING_AGE]
        cmp  r0, #1
        jne  @here
        mov  r0, #PORT_HEALTH
        stw  [boss_most], r0
        stw  [boss_health], r0
        movf p0, #WALL_START
        stp  [wall_far], p0
        movp p0, #port_kind
        call new_foe
        stp  [p6 + THING_FROM], p7
@here:  ldw  r0, [boss_health]
        test r0, r0
        jeq  @breaks
        ldp  p0, [wall_far]
        subf p0, #WALL_COMES
        cmpf p0, #WALL_CLOSE
        jges @comes
        ; Up, around, and into the trench again.
        mov  r0, #10
        stw  [flash_time], r0
        mov  r0, #24
        stw  [shake], r0
        mov  r0, #18
        call hurt_ship
        movp p0, #@around
        mov  r2, #WHO_DOLLOP
        call radio
        movf p0, #WALL_START
@comes: stp  [wall_far], p0
@place: ldp  p1, [ship + PLACE_Z]
        addf p0, p1
        stp  [p7 + PLACE_Z], p0
        ldp  p1, [pace]
        subf p1, #WALL_COMES
        stp  [p7 + THING_SPEED_Z], p1
@done:  ret

@breaks:
        ldw  r0, [p7 + THING_FROM]    ; frames since it broke
        add  r0, #1
        stw  [p7 + THING_FROM], r0
        cmp  r0, #1
        jne  @burns
        effect sound_blast
        movp p0, #@no
        mov  r2, #WHO_SODIUM
        call radio
        mov  r0, #40
        stw  [shake], r0
@burns: ldw  r0, [p7 + THING_FROM]
        cmp  r0, #170
        jgeu @out
        ; The ship stops coming closer.
        mov  r2, r0
        and  r2, #7
        jne  @stays
        effect sound_burst
        movp p0, #flash_kind
        call new_bit
        jeq  @stays
        call any_way
        mulf p0, #12
        stp  [p6 + PLACE_X], p0
        call any_way
        mulf p0, #10
        addf p0, #13
        stp  [p6 + PLACE_Y], p0
        ldp  p0, [p7 + PLACE_Z]
        subf p0, #4
        stp  [p6 + PLACE_Z], p0
        ldp  p0, [pace]
        stp  [p6 + THING_SPEED_Z], p0
        movf p0, #5
        stp  [p6 + THING_VALUE], p0
@stays: ldp  p0, [wall_far]
        jmp  @place
@out:   ; The way out leads into the next part of the mission.
        mov  r0, #0
        stw  [boss_most], r0
        mov  r0, #1
        stw  [entered], r0
        ret

@around: .byte "TOO CLOSE! PULL UP, GO", 10
        .byte "AROUND, AND TRY AGAIN!", 0
@no:    .byte "NO! NOT MY CELLAR! DO YOU", 10
        .byte "KNOW HOW LONG IT TOOK TO", 10
        .byte "FILL?", 0

; It turns in the hole, and shoots.
move_port:
        ldp  p6, [p7 + THING_FROM]
        ldp  p0, [p6 + THING_KIND]
        cmpp p0, #wall_kind
        jne  remove
        movf p0, #13
        stp  [p7 + PLACE_Y], p0
        ldp  p0, [p6 + PLACE_Z]
        stp  [p7 + PLACE_Z], p0
        ldp  p0, [p6 + THING_SPEED_Z]
        stp  [p7 + THING_SPEED_Z], p0
        ldw  r0, [p7 + PLACE_ANGLE_Z]
        add  r0, #300
        stw  [p7 + PLACE_ANGLE_Z], r0
        mov  r3, #20
        jmp  shoot_often

; ---- From outside

CELLAR_FAR  = 300.0
CELLAR_ENDS = 330                     ; frames until it bursts
cellar_kind:  kind cellar_mesh, move_cellar, 0, 1, 0, WANTED, 0, 0.0, 0.0, 0.0

move_cellar:
        ldp  p0, [ship + PLACE_Z]
        addf p0, #CELLAR_FAR
        stp  [p7 + PLACE_Z], p0
        ldw  r0, [p7 + PLACE_ANGLE_Y]
        add  r0, #24
        stw  [p7 + PLACE_ANGLE_Y], r0
        ldw  r8, [p7 + THING_AGE]
        cmp  r8, #CELLAR_ENDS
        jgeu @bursts
        cmp  r8, #110
        jltu @done
        ; More and more fires.
        mov  r0, #15
        cmp  r8, #230
        jltu @often
        mov  r0, #5
@often: ext  p1, r8
        mov  r3, r0
        mod  r1, p1, r3
        test r1, r1
        jne  @done
        effect sound_burst
        movf p0, #9
@fire:  ; A blast of size p0 somewhere on it.
        pushp p0
        movp p0, #flash_kind
        call new_bit
        popp p5
        jeq  @done
        call any_way
        mulf p0, #45
        ldp  p1, [p7 + PLACE_X]
        addf p0, p1
        stp  [p6 + PLACE_X], p0
        call any_way
        mulf p0, #55
        ldp  p1, [p7 + PLACE_Y]
        addf p0, p1
        stp  [p6 + PLACE_Y], p0
        ldp  p0, [p7 + PLACE_Z]
        subf p0, #56
        stp  [p6 + PLACE_Z], p0
        ldp  p0, [pace]
        stp  [p6 + THING_SPEED_Z], p0
        stp  [p6 + THING_VALUE], p5
@done:  ret

@bursts:
        mov  r0, #16
        stw  [flash_time], r0
        mov  r0, #90
        stw  [shake], r0
        effect sound_blast
        effect sound_break
        ; What was in it stays in the air.
        movp p0, #snow_maker_kind
        call new_foe
        mov  r9, #5
@more:  push r9
        movf p0, #24
        call @fire
        pop  r9
        sub  r9, #1
        jne  @more
        movf p0, #40
        call explode
        jmp  remove

; It snows salt, a new grain every few frames, ahead of the ship and falling slowly.
SNOW_TIME = 150
snow_maker_kind: kind 0, move_snow_maker, 0, 1, 0, 0, 0, 0.0, 0.0, 0.0
snow_kind:       kind snow_mesh, move_snow, 0, 1, 0, 0, 0, 0.0, 0.0, 0.0

move_snow_maker:
        ldw  r0, [p7 + THING_AGE]
        and  r0, #3
        jne  @done
        movp p0, #snow_kind
        call new_bit
        jeq  @done
        call any_way
        mulf p0, #34
        stp  [p6 + PLACE_X], p0
        call any_way
        mulf p0, #9
        addf p0, #30
        stp  [p6 + PLACE_Y], p0
        call any_way
        mulf p0, #22
        addf p0, #44
        ldp  p1, [ship + PLACE_Z]
        addf p0, p1
        stp  [p6 + PLACE_Z], p0
        movf p0, #-0.22
        stp  [p6 + THING_SPEED_Y], p0
        ldp  p0, [pace]
        mulf p0, #0.96
        stp  [p6 + THING_SPEED_Z], p0
@done:  ret

move_snow:
        ldw  r2, [p7 + THING_AGE]
        cmp  r2, #SNOW_TIME
        jgeu remove
        ldw  r0, [p7 + PLACE_ANGLE_Y]
        add  r0, #$0280
        stw  [p7 + PLACE_ANGLE_Y], r0
        stw  [p7 + PLACE_ANGLE_X], r0
        jmp  move_on

; ---- After the last mission

; The carrier flies ahead of the ship, home.
home_kind:    kind carrier_mesh, move_home, 0, 1, 0, 0, 0, 0.0, 0.0, 0.0
HOME_FAR = 120.0

move_home:
        ldw  r0, [p7 + THING_AGE]
        mov  r1, #120
        mul  p0, r0, r1
        sin  p0, r0
        mulf p0, #2
        addf p0, #34
        stp  [p7 + PLACE_Y], p0
        ldp  p0, [ship + PLACE_Z]
        addf p0, #HOME_FAR
        stp  [p7 + PLACE_Z], p0
        ret
