; The ship: flying, shooting, and being hit.

        .var ship, THING_SIZE         ; a thing like the others, but in no pool
        .var ship_angles, 6           ; where it points before the roll of a dodge
        .var pace, 4                  ; how far it flies in a frame
        .var boost, 2                 ; what is left for the afterburner and the brakes, up to 96
        .var boosting, 2              ; 1 while the afterburner is on
        .var shield, 2                ; up to 96
        .var shield_wait, 2           ; frames until it fills again
        .var hull, 2                  ; up to 96
        .var safe_time, 2             ; frames in which nothing can touch the ship again
        .var rockets, 2
        .var gun_wait, 2
        .var dodge_time, 2            ; frames left of a roll that throws shots back
        .var dodge_way, 2             ; 1 to the right, -1 to the left
        .var cockpit, 2               ; 1 to see from the pilot's seat
        .var target, 4                ; the thing that the sight is on, or 0
        .var flame_place, PLACE_SIZE
        .var turning, 2               ; how fast it turns in an open mission, times 16
        .var coming_back, 2           ; 1 while it turns by itself, because it left the map

CRUISE      = 1.3
FASTEST     = 2.7
SLOWEST     = 0.7
MOST_HULL   = 96
MOST_BOOST  = 96
SHIELD_WAIT = 170
DODGE_TIME  = 26
GUN_TIME    = 7
BOLT_SPEED  = 7.5
BOLT_POWER  = 2
ROCKET_POWER = 16
SIGHT       = 220.0                   ; how far the ship can aim

; Put the ship at the start of a mission.
launch: movp p3, #ship
        movp p2, #0
        mov  r4, #THING_SIZE / 4
@clear: stp  [p3], p2
        addp p3, #4
        sub  r4, #1
        jne  @clear
        copy_bytes still, ship, PLACE_SIZE
        copy_bytes still, flame_place, PLACE_SIZE
        movf p0, #9
        stp  [ship + PLACE_Y], p0
        stp  [camera + CAMERA_Y], p0
        movp p0, #0
        stp  [camera + CAMERA_X], p0
        stp  [ship_angles], p0
        stp  [target], p0
        mov  r0, #0
        stw  [ship_angles + 4], r0
        stw  [turning], r0
        stw  [coming_back], r0
        stw  [camera + CAMERA_ANGLE_Y], r0
        stw  [dodge_time], r0
        stw  [barrel_time], r0
        stw  [mouth_open], r0
        stw  [boosting], r0
        stw  [shake], r0
        movf p0, #CRUISE
        stp  [pace], p0
        jmp  follow_ship

; A whole hull, a full shield and new missiles.
arm_ship:
        mov  r0, #MOST_HULL
        stw  [hull], r0
        stw  [shield], r0
        stw  [boost], r0
        mov  r0, #3
        stw  [rockets], r0
        mov  r0, #0
        stw  [shield_wait], r0
        stw  [safe_time], r0
        stw  [gun_wait], r0
        ret

; ---- Flying ----

fly_ship:
        ; The stick, or the cross.
        ldw  r8, [PORT1_LEFT_X]
        ldw  r9, [PORT1_LEFT_Y]
        ldw  r0, [PORT1_HELD]
        test r0, #PAD_LEFT
        jeq  @not_left
        mov  r8, #-256
@not_left:
        test r0, #PAD_RIGHT
        jeq  @not_right
        mov  r8, #256
@not_right:
        test r0, #PAD_UP
        jeq  @not_up
        mov  r9, #-256
@not_up:
        test r0, #PAD_DOWN
        jeq  @not_down
        mov  r9, #256
@not_down:
        ldw  r1, [dives]
        test r1, r1
        jne  @dives
        neg  r9
@dives:
        call update_barrel
        ; The throttle.
        movf p0, #CRUISE
        mov  r2, #0
        ldw  r3, [boost]
        ldw  r4, [PORT1_HELD]
        test r4, #PAD_R2
        jeq  @no_boost
        cmp  r3, #1
        jlts @throttle
        sub  r3, #1
        movf p0, #FASTEST
        mov  r2, #1
        ldw  r5, [boosting]
        test r5, r5
        jne  @throttle
        effect sound_boost
        jmp  @throttle
@no_boost:
        test r4, #PAD_L2
        jeq  @fill
        cmp  r3, #1
        jlts @throttle
        sub  r3, #1
        movf p0, #SLOWEST
        jmp  @throttle
@fill:  ldw  r5, [barrel_time]
        test r5, r5
        jne  @throttle                ; not during a barrel roll, which took it all
        cmp  r3, #MOST_BOOST
        jgeu @throttle
        ldw  r5, [stage_time]
        and  r5, #1
        add  r3, r5
@throttle:
        stw  [boost], r3
        stw  [boosting], r2
        ldw  r4, [barrel_time]
        test r4, r4
        jeq  @no_barrel
        movf p0, #BARREL_PACE
@no_barrel:
        ldp  p1, [pace]
        subf p0, p1
        mulf p0, #0.09
        addf p1, p0
        stp  [pace], p1
        ; A roll to one side throws shots back.
        test r4, r4
        jne  @view
        ldw  r0, [dodge_time]
        test r0, r0
        jne  @rolling
        ldw  r4, [PORT1_PRESSED]
        mov  r1, #1
        test r4, #PAD_R
        jne  @roll
        mov  r1, #-1
        test r4, #PAD_L
        jeq  @view
@roll:  stw  [dodge_way], r1
        mov  r0, #DODGE_TIME + 1
        effect sound_roll
@rolling:
        sub  r0, #1
        stw  [dodge_time], r0
@view:  ldw  r4, [PORT1_PRESSED]
        test r4, #PAD_X
        jeq  @no_view
        ldw  r0, [cockpit]
        xor  r0, #1
        stw  [cockpit], r0
@no_view:
        ; The shield fills again when nothing has hit the ship for a while.
        ldw  r0, [shield_wait]
        test r0, r0
        jeq  @fills
        sub  r0, #1
        stw  [shield_wait], r0
        jmp  @shielded
@fills: ldw  r0, [shield]
        cmp  r0, #96
        jgeu @shielded
        add  r0, #1
        stw  [shield], r0
@shielded:
        ldw  r0, [safe_time]
        test r0, r0
        jeq  @vulnerable
        sub  r0, #1
        stw  [safe_time], r0
@vulnerable:
        ldw  r0, [open]
        test r0, r0
        jeq  steer
        call stay_on_map

; Turn and move the ship.
; In: r8 and r9 = how far to go right and up, from -256 to 256.
steer:  ldw  r0, [open]
        test r0, r0
        jne  steer_free
        ; Along a rail.
        movp p7, #ship_angles
        ; Point up or down, right or left, and lean into the turn.
        mov  r0, r9
        shl  r0, #4
        call ease_angle
        addp p7, #2
        mov  r0, r8
        shl  r0, #4
        call ease_angle
        addp p7, #2
        mov  r0, r8
        shl  r0, #5
        call ease_angle

        call roll_ship

        ; Where it points is where it goes, but it goes ahead at its own pace.
        ldp  p5, [level]
        ldw  r0, [ship_angles + 2]
        sin  p0, r0
        mulf p0, #1.6
        ; A dodge pushes it to the side.
        ldw  r2, [dodge_time]
        test r2, r2
        jeq  @no_push
        movf p1, #0.35
        ldw  r4, [dodge_way]
        cmp  r4, #0
        jges @push
        negf p1
@push:  addf p0, p1
@no_push:
        stp  [ship + THING_SPEED_X], p0
        ldp  p1, [ship + PLACE_X]
        addf p0, p1
        ldp  p1, [p5 + LEVEL_WIDE]
        cmpf p0, p1
        jles @not_right
        movp p0, p1
@not_right:
        negf p1
        cmpf p0, p1
        jges @not_left
        movp p0, p1
@not_left:
        stp  [ship + PLACE_X], p0
        ldw  r0, [ship_angles]
        sin  p0, r0
        mulf p0, #1.45
        stp  [ship + THING_SPEED_Y], p0
        ldp  p1, [ship + PLACE_Y]
        addf p0, p1
        ldp  p1, [p5 + LEVEL_HIGH]
        cmpf p0, p1
        jles @not_high
        movp p0, p1
@not_high:
        ldp  p1, [p5 + LEVEL_LOW]
        cmpf p0, p1
        jges @not_low
        movp p0, p1
@not_low:
        stp  [ship + PLACE_Y], p0
        ldp  p0, [ship + PLACE_Z]
        ldp  p1, [pace]
        stp  [ship + THING_SPEED_Z], p1
        addf p0, p1
        stp  [ship + PLACE_Z], p0
        ret

; The ship points where its angles say, and a dodge turns it once around.
roll_ship:
        ldw  r0, [barrel_time]
        test r0, r0
        jne  @barrel
        ldp  p0, [ship_angles]
        stp  [ship + PLACE_ANGLE_X], p0
        ldw  r0, [dodge_time]
        ext  p1, r0
        shlp p1, #16
        mov  r5, #DODGE_TIME
        div  p1, p1, r5
        neg  r2
        ldw  r1, [dodge_way]
        cmp  r1, #0
        jges @right
        neg  r2
@right: ldw  r0, [ship_angles + 4]
        add  r0, r2
        stw  [ship + PLACE_ANGLE_Z], r0
        ret

; And a barrel roll turns it around on the way around its circle.
@barrel:
        ldp  p0, [ship_angles]
        stp  [ship + PLACE_ANGLE_X], p0
        push r8
        push r9
        call barrel_angle
        pop  r9
        pop  r8
        ldp  p0, [barrel_way]
        cmpf p0, #0
        jgts @clockwise
        neg  r6
@clockwise:
        ldw  r0, [ship_angles + 4]
        add  r0, r6
        stw  [ship + PLACE_ANGLE_Z], r0
        ret

; ---- Flying in an open mission ----

; The stick turns the ship for as long as it is held to a side, and points it up or down. Without it,
; the ship is level again. In: r8 and r9 as for `steer`.
steer_free:
        ; It keeps its way through a barrel roll.
        ldw  r0, [barrel_time]
        test r0, r0
        jeq  @steered
        mov  r8, #0
        mov  r9, #0
@steered:
        movp p7, #ship_angles
        ; Up to 40 degrees up or down.
        mov  r1, #28
        mul  p0, r9, r1
        call ease_angle
        ; Up to 1.2 degrees in a frame, and half as much again with the brakes on.
        mov  r1, #14
        ldw  r2, [PORT1_HELD]
        test r2, #PAD_L2
        jeq  @fast
        mov  r1, #21
@fast:  mul  p0, r8, r1
        ldw  r1, [turning]
        sub  r0, r1
        sar  r0, #3
        add  r0, r1
        stw  [turning], r0
        sar  r0, #4
        ldw  r1, [ship_angles + 2]
        add  r1, r0
        stw  [ship_angles + 2], r1
        movp p7, #ship_angles + 4
        mov  r0, r8
        shl  r0, #5
        call ease_angle
        call roll_ship

        movp p3, #ship_angles
        call find_ahead
        ldp  p3, [pace]
        mulf p0, p3
        mulf p1, p3
        mulf p2, p3
        ; A dodge pushes it to the side.
        ldw  r6, [dodge_time]
        test r6, r6
        jeq  @no_push
        movf p5, #0.7
        ldw  r6, [dodge_way]
        cmp  r6, #0
        jges @push
        negf p5
@push:  ldw  r6, [ship_angles + 2]
        cos  p4, r6
        mulf p4, p5
        addf p0, p4
        ldw  r6, [ship_angles + 2]
        sin  p4, r6
        mulf p4, p5
        subf p2, p4
@no_push:
        call swing_ship
        stp  [ship + THING_SPEED_X], p0
        stp  [ship + THING_SPEED_Y], p1
        stp  [ship + THING_SPEED_Z], p2
        ldp  p3, [ship + PLACE_X]
        addf p0, p3
        stp  [ship + PLACE_X], p0
        ldp  p3, [ship + PLACE_Z]
        addf p2, p3
        stp  [ship + PLACE_Z], p2
        ldp  p3, [ship + PLACE_Y]
        addf p1, p3
        ldp  p5, [level]
        ldp  p3, [p5 + LEVEL_HIGH]
        cmpf p1, p3
        jles @not_high
        movp p1, p3
@not_high:
        stp  [ship + PLACE_Y], p1
        ; It glides over the ground, however steep that is.
        ldp  p0, [ship + PLACE_X]
        call ground_height
        cmpf p0, #0
        jges @ground
        movf p0, #0                   ; in space the limit is a height of its own
@ground:
        ldp  p5, [level]
        ldp  p3, [p5 + LEVEL_LOW]
        addf p0, p3
        ldp  p1, [ship + PLACE_Y]
        cmpf p1, p0
        jges @not_low
        stp  [ship + PLACE_Y], p0
@not_low:
        ret

; Outside of the map the ship turns back by itself, until it is well inside again.
; In and out: r8 = how far to the right the stick is.
stay_on_map:
        ldp  p0, [ship + PLACE_X]
        ldp  p2, [ship + PLACE_Z]
        movp p1, p0
        mulf p1, p1
        movp p3, p2
        mulf p3, p3
        addf p1, p3
        sqrt p1, p1
        ldp  p5, [level]
        ldp  p3, [p5 + LEVEL_WIDE]
        ldw  r10, [coming_back]
        test r10, r10
        jne  @back
        cmpf p1, p3
        jles @done
        mov  r10, #1
        stw  [coming_back], r10
        movp p0, #@text
        mov  r2, #WHO_MAMA
        call radio
        ret
@back:  mulf p3, #0.85
        cmpf p1, p3
        jles @inside
        negf p0
        negf p2
        atan2 r0, p0, p2
        ldw  r1, [ship_angles + 2]
        sub  r0, r1
        sar  r0, #4
        mov  r8, r0
        cmp  r8, #256
        jles @not_right
        mov  r8, #256
@not_right:
        cmp  r8, #-256
        jges @done
        mov  r8, #-256
@done:  ret
@inside:
        mov  r10, #0
        stw  [coming_back], r10
        ret
@text:  .byte "THERE IS NOTHING OUT THERE,", 10, "DEAR. TURN BACK.", 0

; Bring an angle an eighth of the way to another. In: p7 = its address, r0 = where it goes.
ease_angle:
        ldw  r1, [p7]
        sub  r0, r1
        sar  r0, #3
        add  r0, r1
        stw  [p7], r0
        ret

; ---- The camera ----

BEHIND = 17.0

        ; Bring a number of the camera closer to p0, by a part of the way.
        .macro follow place, part
        ldp  p1, [\place]
        subf p0, p1
        mulf p0, #\part
        addf p0, p1
        stp  [\place], p0
        .endm

        ; Take back half of how far a barrel roll moves the ship. Changes p0 and p1.
        .macro half_back part, place
        ldp  p0, [camera + \place]
        ldp  p1, [barrel_off + \part]
        mulf p1, #0.5
        subf p0, p1
        stp  [camera + \place], p0
        .endm

        .var camera_flat, 6           ; the camera's angles without its roll

follow_ship:
        ldw  r0, [cockpit]
        test r0, r0
        jeq  @behind
        ; From the pilot's seat.
        movp p3, #ship + PLACE_ANGLE_X
        call find_ahead
        ldp  p3, [ship + PLACE_X]
        addf p0, p3
        stp  [camera + CAMERA_X], p0
        ldp  p3, [ship + PLACE_Y]
        addf p1, p3
        addf p1, #0.4
        stp  [camera + CAMERA_Y], p1
        ldp  p3, [ship + PLACE_Z]
        addf p2, p3
        stp  [camera + CAMERA_Z], p2
        ldp  p0, [ship + PLACE_ANGLE_X]
        stp  [camera + CAMERA_ANGLE_X], p0
        ldw  r0, [ship + PLACE_ANGLE_Z]
        stw  [camera + CAMERA_ANGLE_Z], r0
        jmp  @shake
@behind:
        ldw  r0, [open]
        test r0, r0
        jne  @free
        ldp  p0, [ship + PLACE_X]
        mulf p0, #0.8
        follow camera + CAMERA_X, 0.16
        ldp  p0, [ship + PLACE_Y]
        mulf p0, #0.8
        addf p0, #5.6
        follow camera + CAMERA_Y, 0.16
        ; The faster the ship, the farther behind the camera is.
        ldp  p0, [ship + PLACE_Z]
        ldp  p1, [pace]
        subf p1, #CRUISE
        mulf p1, #2.2
        subf p0, p1
        subf p0, #BEHIND
        stp  [camera + CAMERA_Z], p0
        ldw  r0, [ship_angles]
        sar  r0, #2
        sub  r0, #$0380
        stw  [camera + CAMERA_ANGLE_X], r0
        ldw  r0, [ship_angles + 2]
        sar  r0, #2
        stw  [camera + CAMERA_ANGLE_Y], r0
        ldw  r0, [ship_angles + 4]
        sar  r0, #3
        stw  [camera + CAMERA_ANGLE_Z], r0
        jmp  @shake
@free:  ; In an open mission the camera turns after the ship.
        ldw  r0, [ship_angles]
        sar  r0, #1
        sub  r0, #$0380
        movp p7, #camera + CAMERA_ANGLE_X
        call ease_angle
        ldw  r0, [ship_angles + 2]
        movp p7, #camera + CAMERA_ANGLE_Y
        call ease_angle
        ldw  r0, [ship_angles + 4]
        sar  r0, #2
        stw  [camera + CAMERA_ANGLE_Z], r0
        copy_bytes camera + CAMERA_ANGLE_X, camera_flat, 4
        mov  r0, #0
        stw  [camera_flat + 4], r0
        movp p3, #camera_flat
        call find_ahead
        ldp  p3, [pace]
        subf p3, #CRUISE
        mulf p3, #2.2
        addf p3, #BEHIND
        mulf p0, p3
        mulf p1, p3
        mulf p2, p3
        ldp  p3, [ship + PLACE_X]
        subf p3, p0
        stp  [camera + CAMERA_X], p3
        ldp  p3, [ship + PLACE_Z]
        subf p3, p2
        stp  [camera + CAMERA_Z], p3
        ldp  p3, [ship + PLACE_Y]
        subf p3, p1
        addf p3, #2.6
        stp  [camera + CAMERA_Y], p3
        ; It goes only halfway along with a barrel roll, to see the ship fly around.
        ldw  r0, [barrel_time]
        test r0, r0
        jeq  @no_barrel
        half_back 0, CAMERA_X
        half_back 4, CAMERA_Y
        half_back 8, CAMERA_Z
@no_barrel:
        ; Never in the ground.
        ldp  p0, [camera + CAMERA_X]
        ldp  p2, [camera + CAMERA_Z]
        call ground_height
        addf p0, #3
        ldp  p3, [camera + CAMERA_Y]
        cmpf p3, p0
        jges @shake
        stp  [camera + CAMERA_Y], p0
@shake: ldw  r0, [shake]
        test r0, r0
        jeq  @done
        sub  r0, #1
        stw  [shake], r0
        shl  r0, #6
        ldw  r1, [RANDOM]
        mulq r2, r0, r1
        sar  r2, #7
        ldw  r1, [camera + CAMERA_ANGLE_X]
        add  r1, r2
        stw  [camera + CAMERA_ANGLE_X], r1
        ldw  r1, [RANDOM]
        mulq r2, r0, r1
        sar  r2, #7
        ldw  r1, [camera + CAMERA_ANGLE_Y]
        add  r1, r2
        stw  [camera + CAMERA_ANGLE_Y], r1
@done:  ret

; ---- Drawing ----

        .var shadow_place, PLACE_SIZE

draw_ship:
        ldw  r0, [hull]
        cmp  r0, #0
        jgts @whole
        ldp  p0, [stage]
        cmpp p0, #lose
        jeq  @gone
@whole: ldw  r0, [cockpit]
        test r0, r0
        jne  @gone
        ; It blinks while nothing can touch it.
        ldw  r0, [safe_time]
        test r0, #4
        jne  @gone
        movp p0, #ship_mesh
        movp p1, #ship
        call draw
        ; The flame flickers, and is longer with the afterburner.
        movp p3, #ship + PLACE_ANGLE_X
        movp p2, p3
        call find_ahead
        mulf p0, #-2.05
        mulf p1, #-2.05
        mulf p2, #-2.05
        ldp  p3, [ship + PLACE_X]
        addf p0, p3
        stp  [flame_place + PLACE_X], p0
        ldp  p3, [ship + PLACE_Y]
        addf p1, p3
        stp  [flame_place + PLACE_Y], p1
        ldp  p3, [ship + PLACE_Z]
        addf p2, p3
        stp  [flame_place + PLACE_Z], p2
        ldp  p0, [ship + PLACE_ANGLE_X]
        stp  [flame_place + PLACE_ANGLE_X], p0
        call any_way
        mulf p0, #0.18
        ldp  p1, [pace]
        mulf p1, #0.75
        addf p0, p1
        subf p0, #0.2
        stp  [flame_place + PLACE_SCALE_Z], p0
        movp p0, #flame_mesh
        movp p1, #flame_place
        call draw
@gone:  ret

; What light goes through, after everything solid.
draw_ship_glass:
        ldp  p0, [stage]
        cmpp p0, #lose
        jeq  @gone
        ldw  r0, [cockpit]
        test r0, r0
        jne  @gone
        ldw  r0, [safe_time]
        test r0, #4
        jne  @gone
        ; A shadow, if there is ground.
        ldp  p5, [level]
        ldw  r0, [p5 + LEVEL_LAND]
        cmp  r0, #LAND_FLAT
        jne  @no_shadow
        copy_bytes ship, shadow_place, PLACE_SIZE
        movp p0, #0
        stw  [shadow_place + PLACE_ANGLE_X], r0
        stw  [shadow_place + PLACE_ANGLE_Z], r0
        ldp  p0, [ship + PLACE_X]
        ldp  p2, [ship + PLACE_Z]
        call ground_height
        addf p0, #0.3
        stp  [shadow_place + PLACE_Y], p0
        movp p0, #ship_shadow_mesh
        movp p1, #shadow_place
        call draw
@no_shadow:
        movp p0, #ship_glass_mesh
        movp p1, #ship
        call draw
@gone:  ret

; ---- Aiming and shooting ----

; Give a thing a speed where the ship points. Changes p0.
        .macro keep_way thing, speed
        ldp  p0, [ahead]
        mulf p0, #\speed
        stp  [\thing + THING_SPEED_X], p0
        ldp  p0, [ahead + 4]
        mulf p0, #\speed
        stp  [\thing + THING_SPEED_Y], p0
        ldp  p0, [ahead + 8]
        mulf p0, #\speed
        stp  [\thing + THING_SPEED_Z], p0
        .endm

bolt_kind:   kind bolts_mesh, move_shot, 0, BOLT_POWER, 0, 0, 0, 0.0, 0.0, 0.0
rocket_kind: kind missile_mesh, move_rocket, 0, ROCKET_POWER, 0, 0, 0, 0.0, 0.0, 0.0

        .var ahead, 12                ; which way the ship points
        .var best_angle, 4

; Add how far a target flies in p3 frames, which its last frame tells. Changes p0 and p1.
        .macro meet place, aim, before
        ldp  p0, [p7 + \place]
        ldp  p1, [\before]
        subf p0, p1
        mulf p0, p3
        ldp  p1, [\aim]
        addf p0, p1
        stp  [\aim], p0
        .endm
; Take off how far the ship itself flies in that time.
        .macro without speed, aim
        ldp  p0, [ship + \speed]
        mulf p0, p3
        ldp  p1, [\aim]
        subf p1, p0
        stp  [\aim], p1
        .endm

LOCK_ANGLE  = 0.016                   ; the lock's cone, 7 degrees to each side, as the tangent squared
LOCK_SLIDE  = 5                       ; frames that the sight needs to get to a target
        .var lock, 4                  ; the target that bolts fly at, or 0
        .var lock_time, 2             ; frames since then, up to 60
        .var lock_quiet, 2            ; frames until the sound may come again
        .var lock_place, 12           ; where it was in the last frame
        .var aim, 12                  ; which way bolts have to fly to meet it

; Find the target that is closest to where the ship points, and lock the guns on it if it is close.
find_target:
        movp p3, #ship_angles
        call find_ahead
        keep_axis ahead
        movp p0, #0
        stp  [target], p0
        movf p0, #0.05
        stp  [best_angle], p0
        movp p7, #foes
        mov  r9, #FOES
@next:  ldp  p5, [p7 + THING_KIND]
        cmpp p5, #0
        jeq  @no
        ldw  r0, [p5 + KIND_FLAGS]
        test r0, #TARGET
        jeq  @no
        ldp  p0, [p7 + PLACE_X]
        ldp  p3, [ship + PLACE_X]
        subf p0, p3
        ldp  p1, [p7 + PLACE_Y]
        ldp  p3, [ship + PLACE_Y]
        subf p1, p3
        ldp  p2, [p7 + PLACE_Z]
        ldp  p3, [ship + PLACE_Z]
        subf p2, p3
        ; How far ahead it is, and how far beside the line on which bolts fly.
        push r9
        pushp p7
        along p5, ahead
        popp p7
        cmpf p5, #8
        jlts @behind
        cmpf p5, #SIGHT
        jgts @behind
        mulf p0, p0
        mulf p1, p1
        mulf p2, p2
        addf p0, p1
        addf p0, p2
        movp p1, p5
        mulf p1, p1
        subf p0, p1
        divf p0, p1
        ; It is harder to lose a lock than to get it.
        ldp  p1, [lock]
        cmpp p1, p7
        jne  @other
        mulf p0, #0.4
@other: ldp  p1, [best_angle]
        cmpf p0, p1
        jges @behind
        stp  [best_angle], p0
        stp  [target], p7
@behind:
        pop  r9
@no:    addp p7, #THING_SIZE
        sub  r9, #1
        jne  @next

        ldw  r0, [lock_quiet]
        test r0, r0
        jeq  @sound
        sub  r0, #1
        stw  [lock_quiet], r0
@sound: ldp  p7, [target]
        cmpp p7, #0
        jeq  @no_lock
        ldp  p0, [best_angle]
        cmpf p0, #LOCK_ANGLE
        jges @no_lock
        ; The way to it, and to where it will be when a bolt gets there.
        ldp  p0, [p7 + PLACE_X]
        ldp  p2, [p7 + PLACE_Z]
        call ground_height
        addf p0, #2                   ; not at the feet of what stands on the ground
        ldp  p1, [p7 + PLACE_Y]
        cmpf p1, p0
        jges @flies
        movp p1, p0
@flies: ldp  p3, [ship + PLACE_Y]
        subf p1, p3
        ldp  p0, [p7 + PLACE_X]
        ldp  p3, [ship + PLACE_X]
        subf p0, p3
        ldp  p2, [p7 + PLACE_Z]
        ldp  p3, [ship + PLACE_Z]
        subf p2, p3
        stp  [aim], p0
        stp  [aim + 4], p1
        stp  [aim + 8], p2
        ldp  p5, [lock]
        cmpp p5, p7
        jne  @new
        ldw  r0, [lock_time]
        cmp  r0, #60
        jgeu @meet
        add  r0, #1
        stw  [lock_time], r0
@meet:  ldp  p0, [aim]
        call to_length
        divf p3, #BOLT_SPEED          ; how many frames that takes
        meet PLACE_X, aim, lock_place
        meet PLACE_Y, aim + 4, lock_place + 4
        meet PLACE_Z, aim + 8, lock_place + 8
        ; Bolts have the ship's speed too.
        ldw  r0, [open]
        test r0, r0
        jne  @free
        ldp  p0, [pace]
        mulf p0, p3
        ldp  p1, [aim + 8]
        subf p1, p0
        stp  [aim + 8], p1
        jmp  @aimed
@free:  without THING_SPEED_X, aim
        without THING_SPEED_Y, aim + 4
        without THING_SPEED_Z, aim + 8
        jmp  @aimed
@new:   stp  [lock], p7
        mov  r0, #0
        stw  [lock_time], r0
        ldw  r0, [lock_quiet]
        test r0, r0
        jne  @aimed
        mov  r0, #24
        stw  [lock_quiet], r0
        effect sound_lock
@aimed: ldp  p0, [p7 + PLACE_X]
        stp  [lock_place], p0
        ldp  p0, [p7 + PLACE_Y]
        stp  [lock_place + 4], p0
        ldp  p0, [p7 + PLACE_Z]
        stp  [lock_place + 8], p0
        ldp  p0, [aim]
        ldp  p1, [aim + 4]
        ldp  p2, [aim + 8]
        call to_length
        stp  [aim], p0
        stp  [aim + 4], p1
        stp  [aim + 8], p2
        ret
@no_lock:
        movp p0, #0
        stp  [lock], p0
        ret

fire_guns:
        ldw  r0, [gun_wait]
        test r0, r0
        jeq  @ready
        sub  r0, #1
        stw  [gun_wait], r0
        jmp  @rocket
@ready: ldw  r0, [PORT1_HELD]
        test r0, #PAD_A
        jeq  @rocket
        mov  r0, #GUN_TIME
        stw  [gun_wait], r0
        movp p7, #ship
        movp p0, #bolt_kind
        call new_shot
        jeq  @rocket
        call start_shot
        effect sound_laser
@rocket:
        ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_B
        jeq  @done
        ldw  r0, [rockets]
        test r0, r0
        jeq  @done
        movp p7, #ship
        movp p0, #rocket_kind
        call new_shot
        jeq  @done
        ldw  r0, [rockets]
        sub  r0, #1
        stw  [rockets], r0
        call start_shot
        ldp  p0, [target]
        stp  [p6 + THING_FROM], p0
        effect sound_rocket
@done:  ret

; A shot leaves the ship. It flies the way the ship points, or at the target that the guns are locked on.
; In: p6 = the shot, p7 = the ship.
start_shot:
        start_at_other
        ldp  p0, [p7 + PLACE_ANGLE_X]
        stp  [p6 + PLACE_ANGLE_X], p0
        ldw  r0, [ship_angles + 4]
        stw  [p6 + PLACE_ANGLE_Z], r0
        ldp  p5, [lock]
        cmpp p5, #0
        jeq  @ahead
        ldp  p0, [aim]
        ldp  p1, [aim + 4]
        ldp  p2, [aim + 8]
        jmp  @go
@ahead: ldp  p0, [ahead]
        ldp  p1, [ahead + 4]
        ldp  p2, [ahead + 8]
@go:    mulf p0, #BOLT_SPEED
        mulf p1, #BOLT_SPEED
        mulf p2, #BOLT_SPEED
        ; The ship's own speed comes on top.
        ldw  r6, [open]
        test r6, r6
        jne  @free
        ldp  p3, [pace]
        addf p2, p3
@keep:  stp  [p6 + THING_SPEED_X], p0
        stp  [p6 + THING_SPEED_Y], p1
        stp  [p6 + THING_SPEED_Z], p2
        ret
@free:  ldp  p3, [ship + THING_SPEED_X]
        addf p0, p3
        ldp  p3, [ship + THING_SPEED_Y]
        addf p1, p3
        ldp  p3, [ship + THING_SPEED_Z]
        addf p2, p3
        jmp  @keep

; Make a direction 1 long. In and out: p0, p1, p2. Out: p3 = how long it was. Changes p4.
to_length:
        movp p3, p0
        mulf p3, p3
        movp p4, p1
        mulf p4, p4
        addf p3, p4
        movp p4, p2
        mulf p4, p4
        addf p3, p4
        addf p3, #0.0001
        sqrt p3, p3
        divf p0, p3
        divf p1, p3
        divf p2, p3
        ret

move_shot:
        ldw  r2, [p7 + THING_AGE]
        cmp  r2, #42
        jgeu remove
        ; Bolts do not go through the ground.
        call in_ground
        jlts remove
        jmp  move_on

ROCKET_SPEED = 5.0
        .macro lean_to speed, way
        mulf \way, #ROCKET_SPEED
        ldp  p3, [p7 + \speed]
        subf \way, p3
        mulf \way, #0.16
        addf \way, p3
        stp  [p7 + \speed], \way
        .endm

; Missiles turn to their target for as long as it is there.
move_rocket:
        ldw  r2, [p7 + THING_AGE]
        cmp  r2, #110
        jgeu @end
        ldp  p5, [p7 + THING_FROM]
        cmpp p5, #0
        jeq  @straight
        ldp  p0, [p5 + THING_KIND]
        cmpp p0, #0
        jeq  @lost
        ldp  p0, [p5 + PLACE_X]
        ldp  p3, [p7 + PLACE_X]
        subf p0, p3
        ldp  p1, [p5 + PLACE_Y]
        ldp  p3, [p7 + PLACE_Y]
        subf p1, p3
        ldp  p2, [p5 + PLACE_Z]
        ldp  p3, [p7 + PLACE_Z]
        subf p2, p3
        call to_length
        ; The speed gets closer to that direction.
        lean_to THING_SPEED_X, p0
        lean_to THING_SPEED_Y, p1
        lean_to THING_SPEED_Z, p2
        jmp  @straight
@lost:  movp p0, #0
        stp  [p7 + THING_FROM], p0
@straight:
        call face_speed
        ; Smoke of goo.
        ldw  r2, [p7 + THING_AGE]
        test r2, #1
        jne  move_on
        movf p0, #0.8
        call spark
        jmp  move_on
@end:   movf p0, #2
        call explode
        jmp  remove

; Turn a thing to where it flies. In: p7 = the thing. Changes p0 to p5.
face_speed:
        ldp  p0, [p7 + THING_SPEED_X]
        ldp  p2, [p7 + THING_SPEED_Z]
        atan2 r6, p0, p2
        stw  [p7 + PLACE_ANGLE_Y], r6
        mulf p0, p0
        mulf p2, p2
        addf p0, p2
        sqrt p0, p0
        ldp  p1, [p7 + THING_SPEED_Y]
        atan2 r6, p1, p0
        stw  [p7 + PLACE_ANGLE_X], r6
        ret

; ---- Being hit ----

; Take a hit. In: r0 = how hard. The shield takes it first, and then the hull.
hurt_ship:
        mov  r1, #SHIELD_WAIT
        stw  [shield_wait], r1
        mov  r1, #10
        stw  [flash_time], r1
        mov  r1, #14
        stw  [shake], r1
        ldw  r1, [shield]
        cmp  r1, r0
        jgeu @held
        sub  r0, r1
        mov  r1, #0
        stw  [shield], r1
        ldw  r1, [hull]
        sub  r1, r0
        stw  [hull], r1
        effect sound_glass
        ret
@held:  sub  r1, r0
        stw  [shield], r1
        effect sound_break
        ret

SHIP_WIDE = 1.7
SHIP_TALL = 0.7
SHIP_DEEP = 1.8

; Does the ship touch something?
hit_ship:
        ldw  r0, [hull]
        cmp  r0, #0
        jles @done
        movp p7, #ship
        movp p6, #foes
        mov  r9, #FOES
@next:  ldp  p5, [p6 + THING_KIND]
        cmpp p5, #0
        jeq  @no
        ldp  p0, [p5 + KIND_TOUCH]
        cmpp p0, #0
        jeq  @no
        near_enough PLACE_Z, KIND_DEEP, SHIP_DEEP, @no
        near_enough PLACE_X, KIND_WIDE, SHIP_WIDE, @no
        near_enough PLACE_Y, KIND_TALL, SHIP_TALL, @no
        push r9
        pushp p6
        movp p7, p6
        ldp  p0, [p5 + KIND_TOUCH]
        call p0
        popp p6
        pop  r9
        movp p7, #ship
@no:    addp p6, #THING_SIZE
        sub  r9, #1
        jne  @next
@done:  ret

; Touching a foe breaks it. In: p7 = it, p5 = its kind.
touch_foe:
        call crash
        ldp  p5, [p7 + THING_KIND]
        mov  r8, #8
        jmp  hurt_thing
; Touching the land breaks nothing but the ship.
touch_land:
crash:  ldw  r0, [safe_time]
        ldw  r1, [barrel_time]
        or   r0, r1
        test r0, r0
        jne  @done
        mov  r0, #45
        stw  [safe_time], r0
        ldw  r0, [p5 + KIND_HARM]
        call hurt_ship
@done:  ret
