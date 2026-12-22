; The slime. Its body is `hero`, in the same form as every other body.

RUN_SPEED    = 80
GROUND_PUSH  = 12                     ; change of speed per frame
AIR_PUSH     = 10
JUMP_SPEED   = 198                    ; about 3 blocks high
SECOND_JUMP  = 180
SHORT_JUMP   = 70                     ; the speed left when A is let go early
COYOTE       = 6                      ; frames after leaving the ground that still allow a jump
JUMP_BUFFER  = 6                      ; frames that a press of A waits for the ground
HERO_HEIGHT  = 11
SQUISHED_HEIGHT = 6
WALL_KICK    = 96
KICK_FRAMES  = 6                      ; without control after jumping off a wall
SAFE_FRAMES  = 70                     ; after being hurt
HAZARD_DAMAGE = 8

HERO_FREE    = 0                      ; hero_mode
HERO_SQUISHED = 1
HERO_CLINGING = 2
HERO_DANGLING = 3
HERO_GONE    = 4

        .var air_frames, 1            ; since it stood on something
        .var jump_wanted, 1
        .var jump_rising, 1           ; 1 while letting go of A would cut the jump short
        .var jumped_twice, 1
        .var no_control, 1            ; frames left
        .var hurt_timer, 1
        .var safe_x, 2                ; the last safe ground, for falls into spikes
        .var safe_y, 2
        .var old_feet, 2
        .var pose_timer, 1

        .var anchor_x, 2              ; dangling: where the slime is stuck, in pixels
        .var anchor_y, 2
        .var rope, 1                  ; its length
        .var swing_angle, 2           ; in 1/65,536 turns; 0 is straight down, right is positive
        .var swing_speed, 2
        .var let_go, 1                ; frames until it can stick again

ROPE_LENGTH  = 24
SWING_PUSH   = 24
SWING_LIMIT  = 14_000
DROP_JUMP    = 140
GRAB_REACH   = 4                      ; pixels to each side

; The hero is at a new place: in a new room, or back on safe ground.
hero_arrived:
        ldw  w0, [hero + BODY_X]
        stw  [safe_x], w0
        ldw  w0, [hero + BODY_Y]
        stw  [safe_y], w0
        mov  r0, #5
        st   [hero + BODY_HALF], r0
        ld   r0, [hero_mode]
        cmp  r0, #HERO_SQUISHED
        jeq  @low
        mov  r0, #HERO_FREE
        st   [hero_mode], r0
        mov  r0, #HERO_HEIGHT
        st   [hero + BODY_HEIGHT], r0
        ret
@low:   mov  r0, #SQUISHED_HEIGHT
        st   [hero + BODY_HEIGHT], r0
        ret

        ; Count a one-byte timer down to 0. Changes r0.
        .macro count_down timer
        ld   r0, [\timer]
        test r0, r0
        jeq  @zero
        sub  r0, #1
        st   [\timer], r0
@zero:
        .endm

run_hero:
        pushw w3
        movw w3, #hero
        count_down hurt_timer
        count_down no_control
        count_down let_go
        count_down jump_wanted
        ld   r0, [pad_pressed]
        test r0, #PAD_A
        jeq  @timers
        mov  r0, #JUMP_BUFFER
        st   [jump_wanted], r0
@timers:
        ld   r0, [hero_mode]
        cmp  r0, #HERO_DANGLING
        jne  @walk
        call swing
        jmp  @moved
@walk:  call steer
        call try_jump
        call cut_jump
        ld   r0, [hero_mode]
        cmp  r0, #HERO_CLINGING
        jeq  @hold
        call fall
@hold:  ldw  w0, [hero + BODY_Y]
        stw  [old_feet], w0
        call move_body
        call land_on_frozen
        call touch_ground
        call change_shape
        call try_cling
        call try_dangle
@moved: call hero_shoots
        call mark_visited
        call pose_hero
        call check_hazards
        ld   r0, [state]
        cmp  r0, #STATE_PLAY
        jne  @done
        call check_exits
@done:  popw w3
        ret

; ---- Walking

steer:  pushw w2
        ld   r0, [no_control]
        test r0, r0
        jne  @done
        ldw  w2, [hero + BODY_VX]
        ld   r0, [pad_held]
        and  r0, #PAD_LEFT | PAD_RIGHT
        cmp  r0, #PAD_RIGHT
        jeq  @right
        cmp  r0, #PAD_LEFT
        jeq  @left
        call slow_down
        jmp  @set
@right: mov  r0, #0
        st   [hero + BODY_LEFT], r0
        call speed_up
        jmp  @set
@left:  mov  r0, #1
        st   [hero + BODY_LEFT], r0
        call turn_speed               ; the same as right, but backward
        call speed_up
        call turn_speed
@set:   stw  [hero + BODY_VX], w2
@done:  popw w2
        ret

; These three change w2, the hero's speed, and no other saved register.
turn_speed:
        movw w0, #0
        subw w0, w2
        movw w2, w0
        ret

speed_up:
        ld   r1, [air_frames]
        cmpw w2, #RUN_SPEED
        jgts @fast
        mov  r0, #GROUND_PUSH
        test r1, r1
        jeq  @push
        mov  r0, #AIR_PUSH
@push:  ext  w0, r0
        addw w2, w0
        cmpw w2, #RUN_SPEED
        jles @done
        movw w2, #RUN_SPEED
@done:  ret
@fast:  mov  r0, #6                   ; a swing's speed lasts in the air
        test r1, r1
        jeq  @drag
        mov  r0, #1
@drag:  ext  w0, r0
        subw w2, w0
        ret

slow_down:
        ld   r1, [air_frames]
        mov  r0, #GROUND_PUSH
        test r1, r1
        jeq  @brake
        mov  r0, #4
@brake: ext  w0, r0
        cmpw w2, #0
        jlts @backward
        subw w2, w0
        jges @done
        movw w2, #0
@done:  ret
@backward:
        addw w2, w0
        jles @done
        movw w2, #0
        ret

; ---- Jumping

try_jump:
        ld   r0, [jump_wanted]
        test r0, r0
        jeq  @done
        ld   r0, [hero_mode]
        cmp  r0, #HERO_CLINGING
        jeq  @kick
        ld   r0, [air_frames]
        cmp  r0, #COYOTE
        jgeu @again
        call stand_up                 ; if it is squished
        jne  @done                    ; no room to
        movw w0, #-JUMP_SPEED
        mov  r2, #1
        st   [jump_rising], r2
        effect SOUND_JUMP
        jmp  @go
@again: has  DOUBLE_JUMP
        jeq  @done
        ld   r0, [jumped_twice]
        test r0, r0
        jne  @done
        call stand_up
        jne  @done
        mov  r0, #1
        st   [jumped_twice], r0
        st   [jump_rising], r0
        ldw  w0, [hero + BODY_X]
        ldw  w1, [hero + BODY_Y]
        addw w1, #6 * PIXEL
        call burst
        effect SOUND_JUMP
        movw w0, #-SECOND_JUMP
@go:    stw  [hero + BODY_VY], w0
        mov  r0, #0
        st   [jump_wanted], r0
        mov  r0, #COYOTE
        st   [air_frames], r0
@done:  ret
@kick:  mov  r0, #HERO_FREE
        st   [hero_mode], r0
        mov  r0, #KICK_FRAMES
        st   [no_control], r0
        mov  r0, #1
        st   [jump_rising], r0
        effect SOUND_JUMP
        ld   r0, [hero + BODY_LEFT]
        xor  r0, #1
        st   [hero + BODY_LEFT], r0
        movw w1, #WALL_KICK
        jeq  @away                    ; it now faces right
        movw w1, #-WALL_KICK
@away:  stw  [hero + BODY_VX], w1
        movw w0, #-JUMP_SPEED
        jmp  @go

; Letting go of A early makes a jump lower.
cut_jump:
        ld   r0, [jump_rising]
        test r0, r0
        jeq  @done
        ldw  w0, [hero + BODY_VY]
        cmpw w0, #-SHORT_JUMP
        jges @end
        ld   r0, [pad_held]
        test r0, #PAD_A
        jne  @done
        movw w0, #-SHORT_JUMP
        stw  [hero + BODY_VY], w0
@end:   mov  r0, #0
        st   [jump_rising], r0
@done:  ret

touch_ground:
        ld   r0, [hero + BODY_HITS]
        test r0, #HIT_FLOOR
        jeq  @air
        ld   r0, [air_frames]
        cmp  r0, #20
        jltu @soft
        effect SOUND_LAND
@soft:  mov  r0, #0
        st   [air_frames], r0
        st   [jumped_twice], r0
        ; Remember this place if both edges of the slime are on blocks.
        ldw  w0, [hero + BODY_X]
        sarw w0, #6
        subw w0, #5
        call @block_below
        jeq  @done
        ldw  w0, [hero + BODY_X]
        sarw w0, #6
        addw w0, #4
        call @block_below
        jeq  @done
        ldw  w0, [hero + BODY_X]
        stw  [safe_x], w0
        ldw  w0, [hero + BODY_Y]
        stw  [safe_y], w0
@done:  ret
@air:   ld   r0, [air_frames]
        cmp  r0, #255
        jeq  @done
        add  r0, #1
        st   [air_frames], r0
        ret
@block_below:
        ldw  w1, [hero + BODY_Y]
        sarw w1, #6
        call traits_at
        test r0, #SOLID | ONE_WAY
        ret

; Creatures in ice are platforms.
land_on_frozen:
        pushw w2
        ld   r0, [hero + BODY_HITS]
        test r0, #HIT_FLOOR
        jne  @done
        ldw  w0, [hero + BODY_VY]
        cmpw w0, #0
        jlts @done
        movw w2, #bodies
@body:  ld   r0, [w2+BODY_FROZEN]
        test r0, r0
        jeq  @next
        ld   r0, [w2+BODY_HEIGHT]     ; w1 = its top
        ext  w0, r0
        shlw w0, #6
        ldw  w1, [w2+BODY_Y]
        subw w1, w0
        ldw  w0, [old_feet]
        subw w0, #2 * PIXEL
        cmpw w0, w1
        jgts @next                    ; it was already below
        ldw  w0, [hero + BODY_Y]
        cmpw w0, w1
        jlts @next
        ldw  w0, [hero + BODY_X]
        pushw w1
        ldw  w1, [w2+BODY_X]
        subw w0, w1
        popw w1
        cmpw w0, #12 * PIXEL
        jgts @next
        cmpw w0, #-12 * PIXEL
        jlts @next
        stw  [hero + BODY_Y], w1
        movw w0, #0
        stw  [hero + BODY_VY], w0
        ld   r0, [hero + BODY_HITS]
        or   r0, #HIT_FLOOR
        st   [hero + BODY_HITS], r0
        jmp  @done
@next:  addw w2, #BODY_SIZE
        cmpw w2, #bodies + BODIES * BODY_SIZE
        jne  @body
@done:  popw w2
        ret

; ---- Squishing

; Out: Z=1 if the slime is at its full height, after standing up if it had to.
stand_up:
        ld   r0, [hero_mode]
        cmp  r0, #HERO_SQUISHED
        jeq  @try
        cmp  r0, r0
        ret
@try:   ldw  w0, [hero + BODY_X]
        ldw  w1, [hero + BODY_Y]
        call box_blocked
        jne  @done
        mov  r0, #HERO_HEIGHT
        st   [hero + BODY_HEIGHT], r0
        mov  r0, #HERO_FREE
        st   [hero_mode], r0
        cmp  r0, r0
@done:  ret

; Would the slime touch a solid block at full height? In: w0 = x, w1 = y. Out: Z=0 if so.
box_blocked:
        pushw w2
        pushw w3
        movw w2, w0
        movw w3, w1
        sarw w2, #6
        sarw w3, #6
        subw w3, #1
        subw w2, #5
        call @column
        jne  @done
        addw w2, #9
        call @column
@done:  popw w3
        popw w2
        ret
@column:                              ; three points up from the feet
        movw w0, w2
        movw w1, w3
        call traits_at
        test r0, #SOLID
        jne  @found
        movw w0, w2
        movw w1, w3
        subw w1, #5
        call traits_at
        test r0, #SOLID
        jne  @found
        movw w0, w2
        movw w1, w3
        subw w1, #HERO_HEIGHT - 1
        call traits_at
        test r0, #SOLID
@found: ret

; Down squishes, or drops through a platform. Up stands again.
change_shape:
        ld   r0, [pad_pressed]
        test r0, #PAD_UP
        jne  stand_up
        test r0, #PAD_DOWN
        jeq  @done
        ld   r0, [air_frames]
        test r0, r0
        jne  @done
        ldw  w0, [hero + BODY_X]
        sarw w0, #6
        subw w0, #5
        ldw  w1, [hero + BODY_Y]
        sarw w1, #6
        call traits_at
        test r0, #SOLID
        jne  @squish
        ldw  w0, [hero + BODY_X]
        sarw w0, #6
        addw w0, #4
        ldw  w1, [hero + BODY_Y]
        sarw w1, #6
        call traits_at
        test r0, #SOLID
        jne  @squish
        ldw  w0, [hero + BODY_Y]      ; its feet are now inside the platform, so they pass it
        addw w0, #2 * PIXEL
        stw  [hero + BODY_Y], w0
        mov  r0, #COYOTE
        st   [air_frames], r0
        ret
@squish:
        has  SQUISH
        jeq  @done
        ld   r0, [hero_mode]
        cmp  r0, #HERO_FREE
        jne  @done
        mov  r0, #HERO_SQUISHED
        st   [hero_mode], r0
        mov  r0, #SQUISHED_HEIGHT
        st   [hero + BODY_HEIGHT], r0
        effect SOUND_SQUISH
@done:  ret

; ---- Clinging

; Hold on to a wall while pushing against it, but only when falling.
try_cling:
        has  CLING
        jeq  @done
        ld   r0, [hero_mode]
        cmp  r0, #HERO_CLINGING
        jeq  @check
        cmp  r0, #HERO_FREE
        jne  @done
        ldw  w0, [hero + BODY_VY]
        cmpw w0, #0
        jlts @done
@check: ld   r0, [air_frames]
        test r0, r0
        jeq  @free
        ld   r0, [no_control]
        test r0, r0
        jne  @free
        ld   r0, [pad_held]
        and  r0, #PAD_LEFT | PAD_RIGHT | PAD_DOWN
        ldw  w1, [hero + BODY_X]
        sarw w1, #6
        cmp  r0, #PAD_LEFT
        jeq  @left
        cmp  r0, #PAD_RIGHT
        jne  @free
        addw w1, #5
        jmp  @wall
@left:  subw w1, #6
@wall:  movw w0, w1
        pushw w0
        ldw  w1, [hero + BODY_Y]
        sarw w1, #6
        subw w1, #6
        call traits_at
        popw w1
        test r0, #SOLID
        jeq  @free
        movw w0, w1
        ldw  w1, [hero + BODY_Y]
        sarw w1, #6
        subw w1, #HERO_HEIGHT - 1
        call traits_at
        test r0, #SOLID
        jeq  @free
        ld   r0, [hero_mode]
        cmp  r0, #HERO_CLINGING
        jeq  @done
        mov  r0, #HERO_CLINGING
        st   [hero_mode], r0
        effect SOUND_SQUISH
        movw w0, #0
        stw  [hero + BODY_VX], w0
        stw  [hero + BODY_VY], w0
        st   [jumped_twice], r0
@done:  ret
@free:  ld   r0, [hero_mode]
        cmp  r0, #HERO_CLINGING
        jne  @done
        mov  r0, #HERO_FREE
        st   [hero_mode], r0
        ret

; ---- Dangling

; Stick to moss just above the slime while Up is held.
try_dangle:
        ld   r0, [pad_held]
        test r0, #PAD_UP
        jeq  @done
        ld   r0, [let_go]
        test r0, r0
        jne  @done
        ld   r0, [air_frames]
        test r0, r0
        jeq  @done
        ld   r0, [hero_mode]
        cmp  r0, #HERO_FREE
        jne  @done
        has  DANGLE
        jeq  @done
        ldw  w0, [hero + BODY_X]
        sarw w0, #6
        stw  [anchor_x], w0
        ldw  w1, [hero + BODY_Y]
        sarw w1, #6
        subw w1, #HERO_HEIGHT + 3
        stw  [anchor_y], w1
        call traits_at
        test r0, #MOSS
        jne  @stick
        ldw  w0, [anchor_x]           ; reach a little to each side
        addw w0, #GRAB_REACH
        stw  [anchor_x], w0
        ldw  w1, [anchor_y]
        call traits_at
        test r0, #MOSS
        jne  @stick
        ldw  w0, [anchor_x]
        subw w0, #2 * GRAB_REACH
        stw  [anchor_x], w0
        ldw  w1, [anchor_y]
        call traits_at
        test r0, #MOSS
        jeq  @done
@stick: ldw  w0, [anchor_y]
        or   r0, #7
        addw w0, #1
        stw  [anchor_y], w0
        mov  r0, #HERO_DANGLING
        st   [hero_mode], r0
        mov  r0, #HERO_HEIGHT
        st   [rope], r0
        ldw  w0, [hero + BODY_VX]     ; keep the speed: the angle is speed / length
        movw w1, w0
        shlw w0, #3
        subw w0, w1
        stw  [swing_speed], w0
        movw w0, #0
        stw  [swing_angle], w0
        st   [jumped_twice], r0
        st   [jump_rising], r0
        effect SOUND_SQUISH
@done:  ret

        .var swing_x, 2               ; where the swing would take it
        .var swing_y, 2

swing:  pushw w2
        ld   r0, [rope]
        cmp  r0, #ROPE_LENGTH
        jeq  @full
        add  r0, #1
        st   [rope], r0
        call swing_place
        call box_blocked
        jeq  @full
        ld   r0, [rope]               ; no room to stretch
        sub  r0, #1
        st   [rope], r0
@full:  ldw  w2, [swing_speed]
        ld   r0, [swing_angle + 1]    ; gravity pulls it back to the middle
        call sine_of
        subw w2, w0
        movw w0, w2                   ; and it slowly comes to rest
        sarw w0, #7
        subw w2, w0
        ld   r0, [pad_held]
        test r0, #PAD_RIGHT
        jeq  @left
        addw w2, #SWING_PUSH
@left:  ld   r0, [pad_held]
        test r0, #PAD_LEFT
        jeq  @turn
        subw w2, #SWING_PUSH
@turn:  ldw  w0, [swing_angle]
        pushw w0
        addw w0, w2
        cmpw w0, #SWING_LIMIT
        jgts @bump
        cmpw w0, #-SWING_LIMIT
        jlts @bump
        stw  [swing_angle], w0
        call swing_place
        call box_blocked
        jne  @bump
        popw w0
        jmp  @place
@bump:  popw w0
        stw  [swing_angle], w0
        movw w0, #0                   ; bounce back at half the speed
        subw w0, w2
        sarw w0, #1
        movw w2, w0
        call swing_place
@place: stw  [swing_speed], w2
        ldw  w0, [swing_x]
        stw  [hero + BODY_X], w0
        ldw  w0, [swing_y]
        stw  [hero + BODY_Y], w0
        mov  r0, #COYOTE
        st   [air_frames], r0
        cmpw w2, #100                 ; face the way it moves
        jlts @back
        mov  r0, #0
        st   [hero + BODY_LEFT], r0
@back:  cmpw w2, #-100
        jgts @end
        mov  r0, #1
        st   [hero + BODY_LEFT], r0

@end:   ld   r0, [jump_wanted]
        test r0, r0
        jne  @jump
        ld   r0, [pad_pressed]
        test r0, #PAD_DOWN
        jeq  @done
        call release
        jmp  @done
@jump:  call release
        subw w0, #DROP_JUMP
        stw  [hero + BODY_VY], w0
        effect SOUND_JUMP
@done:  popw w2
        ret

; Let go, keeping the speed of the swing. Out: w0 = speed down.
release:
        pushw w2
        mov  r0, #HERO_FREE
        st   [hero_mode], r0
        st   [jump_wanted], r0
        mov  r0, #16
        st   [let_go], r0
        ldw  w0, [swing_speed]        ; along the arc, in half units, and a little more than it was
        movw w2, w0
        sarw w0, #4
        sarw w2, #6
        addw w0, w2
        mov  r4, r0
        ld   r0, [swing_angle + 1]
        add  r0, #64
        call sine_of
        muls w0, r0, r4
        sarw w0, #6
        stw  [hero + BODY_VX], w0
        ld   r0, [swing_angle + 1]
        call sine_of
        neg  r0
        muls w0, r0, r4
        sarw w0, #6
        stw  [hero + BODY_VY], w0
        popw w2
        ret

; Where the slime is for swing_angle and rope. Out: w0 and swing_x, w1 and swing_y.
swing_place:
        pushw w2
        ld   r4, [rope]
        ld   r0, [swing_angle + 1]
        call sine_of
        muls w0, r0, r4
        sarw w0, #1
        ldw  w1, [anchor_x]
        shlw w1, #6
        addw w0, w1
        stw  [swing_x], w0
        ld   r0, [swing_angle + 1]
        add  r0, #64
        call sine_of
        muls w0, r0, r4
        sarw w0, #1
        ldw  w1, [anchor_y]
        shlw w1, #6
        addw w1, w0
        stw  [swing_y], w1
        ldw  w0, [swing_x]
        popw w2
        ret

; In: r0 = angle in 1/256 turns. Out: w0 = 127 times its sine.
sine_of:
        ext  w0, r0
        addw w0, #sines
        ld   r0, [w0]
        exts w0, r0
        ret
sines:
        .byte 0, 3, 6, 9, 12, 16, 19, 22, 25, 28, 31, 34, 37, 40, 43, 46
        .byte 49, 51, 54, 57, 60, 63, 65, 68, 71, 73, 76, 78, 81, 83, 85, 88
        .byte 90, 92, 94, 96, 98, 100, 102, 104, 106, 107, 109, 111, 112, 113, 115, 116
        .byte 117, 118, 120, 121, 122, 122, 123, 124, 125, 125, 126, 126, 126, 127, 127, 127
        .byte 127, 127, 127, 127, 126, 126, 126, 125, 125, 124, 123, 122, 122, 121, 120, 118
        .byte 117, 116, 115, 113, 112, 111, 109, 107, 106, 104, 102, 100, 98, 96, 94, 92
        .byte 90, 88, 85, 83, 81, 78, 76, 73, 71, 68, 65, 63, 60, 57, 54, 51
        .byte 49, 46, 43, 40, 37, 34, 31, 28, 25, 22, 19, 16, 12, 9, 6, 3
        .byte 0, -3, -6, -9, -12, -16, -19, -22, -25, -28, -31, -34, -37, -40, -43, -46
        .byte -49, -51, -54, -57, -60, -63, -65, -68, -71, -73, -76, -78, -81, -83, -85, -88
        .byte -90, -92, -94, -96, -98, -100, -102, -104, -106, -107, -109, -111, -112, -113, -115, -116
        .byte -117, -118, -120, -121, -122, -122, -123, -124, -125, -125, -126, -126, -126, -127, -127, -127
        .byte -127, -127, -127, -127, -126, -126, -126, -125, -125, -124, -123, -122, -122, -121, -120, -118
        .byte -117, -116, -115, -113, -112, -111, -109, -107, -106, -104, -102, -100, -98, -96, -94, -92
        .byte -90, -88, -85, -83, -81, -78, -76, -73, -71, -68, -65, -63, -60, -57, -54, -51
        .byte -49, -46, -43, -40, -37, -34, -31, -28, -25, -22, -19, -16, -12, -9, -6, -3

; ---- Getting hurt

; Spikes and chemicals cost energy and send the slime back to safe ground.
check_hazards:
        ldw  w0, [hero + BODY_X]
        sarw w0, #6
        subw w0, #3
        call @touching
        jne  @hurt
        ldw  w0, [hero + BODY_X]
        sarw w0, #6
        addw w0, #2
        call @touching
        jeq  @done
@hurt:  effect SOUND_HURT
        mov  r0, #SAFE_FRAMES
        st   [hurt_timer], r0
        ldw  w0, [hero + BODY_X]
        ldw  w1, [hero + BODY_Y]
        call burst
        mov  r0, #HAZARD_DAMAGE
        call lose_energy
        jeq  @done                    ; none left
        movw w0, #0
        stw  [hero + BODY_VX], w0
        stw  [hero + BODY_VY], w0
        ldw  w0, [safe_x]
        stw  [next_x], w0
        ldw  w0, [safe_y]
        stw  [next_y], w0
        mov  r0, #SAME_ROOM
        st   [next_room], r0
        call start_leaving
@done:  ret
@touching:                            ; at the feet or the head. In: w0 = x
        pushw w0
        ldw  w1, [hero + BODY_Y]
        sarw w1, #6
        subw w1, #2
        call traits_at
        popw w1
        test r0, #HURTS
        jne  @found
        movw w0, w1
        pushw w0
        ld   r0, [hero + BODY_HEIGHT]
        ext  w0, r0
        ldw  w1, [hero + BODY_Y]
        sarw w1, #6
        subw w1, w0
        addw w1, #2
        popw w0
        call traits_at
        test r0, #HURTS
@found: ret

; In: r0 = how much. Out: Z=1 if that was the last of it.
lose_energy:
        ld   r1, [energy]
        sub  r1, r0
        jleu @gone
        st   [energy], r1
        ret
@gone:  call start_death
        cmp  r0, r0
        ret

; Something hits the hero. In: r0 = damage, w1 = its place, to be pushed away from.
hurt_hero:
        ld   r1, [hurt_timer]
        test r1, r1
        jne  @done
        mov  r1, #SAFE_FRAMES
        st   [hurt_timer], r1
        effect SOUND_HURT
        pushw w1
        call lose_energy
        popw w1
        jeq  @done
        mov  r0, #8
        st   [shake], r0
        ld   r0, [hero_mode]
        cmp  r0, #HERO_SQUISHED
        jeq  @push
        mov  r0, #HERO_FREE
        st   [hero_mode], r0
@push:  mov  r0, #14
        st   [no_control], r0
        ldw  w0, [hero + BODY_X]
        cmpw w0, w1
        movw w0, #110
        jges @away
        movw w0, #-110
@away:  stw  [hero + BODY_VX], w0
        movw w0, #-110
        stw  [hero + BODY_VY], w0
        mov  r0, #COYOTE
        st   [air_frames], r0
        mov  r0, #0
        st   [jump_rising], r0
@done:  ret

; ---- Getting around the map

; Out: r0 = screen across and r1 = screen down, on the whole map.
hero_screen:
        pushw w2
        ldw  w0, [hero + BODY_X]
        sarw w0, #6
        sarw w0, #7
        ld   r4, [room_record + ROOM_LEFT]
        add  r4, r0
        ldw  w0, [hero + BODY_Y]
        sarw w0, #6
        subw w0, #1
        sarw w0, #7
        ld   r5, [room_record + ROOM_TOP]
        add  r5, r0
        movw w0, w2
        popw w2
        ret

mark_visited:
        call hero_screen
        cmp  r0, #MAP_COLUMNS
        jgeu @done
        cmp  r1, #MAP_ROWS
        jgeu @done
        shl  r1, #4
        add  r0, r1
        ext  w0, r0
        addw w0, #save + save_visited
        mov  r2, #1
        st   [w0], r2
@done:  ret

check_exits:
        pushw w2
        call hero_screen
        movw w2, w0
        ldw  w0, [hero + BODY_X]
        cmpw w0, #PIXEL
        jles @left
        ldw  w1, [room_right]
        shlw w1, #6
        cmpw w0, w1
        jgeu @right
        ldw  w0, [hero + BODY_Y]
        cmpw w0, #4 * PIXEL
        jles @up
        ldw  w1, [room_bottom]
        addw w1, #11
        shlw w1, #6
        cmpw w0, w1
        jges @down
        popw w2
        ret

@left:  ld   r4, [room_record + ROOM_LEFT]
        sub  r4, #1
        movw w0, w2
        call find_room
        jne  @stay
        ld   r2, [w0+ROOM_WIDTH]
        shl  r2, #4                   ; in blocks
        ext  w1, r2
        shlw w1, #9
        subw w1, #5 * PIXEL
        jmp  @beside
@right: ld   r4, [room_record + ROOM_LEFT]
        ld   r0, [room_record + ROOM_WIDTH]
        add  r4, r0
        movw w0, w2
        call find_room
        jne  @stay
        movw w1, #4 * PIXEL
@beside:
        stw  [next_x], w1
        ld   r1, [w0+ROOM_TOP]        ; the same height on the map
        ld   r0, [room_record + ROOM_TOP]
        sub  r0, r1
        exts w0, r0
        shlw w0, #13
        ldw  w1, [hero + BODY_Y]
        addw w0, w1
        stw  [next_y], w0
        jmp  @go

@up:    ld   r5, [room_record + ROOM_TOP]
        sub  r5, #1
        movw w0, w2
        call find_room
        jne  @out
        ld   r2, [w0+ROOM_HEIGHT]
        shl  r2, #4
        ext  w1, r2
        shlw w1, #9
        addw w1, #2 * PIXEL
        stw  [next_y], w1
        movw w1, #-230                ; enough to get out of the floor
        stw  [hero + BODY_VY], w1
        jmp  @below
@down:  ld   r5, [room_record + ROOM_TOP]
        ld   r0, [room_record + ROOM_HEIGHT]
        add  r5, r0
        movw w0, w2
        call find_room
        jne  @stay
        movw w1, #12 * PIXEL
        stw  [next_y], w1
@below: ld   r1, [w0+ROOM_LEFT]
        ld   r0, [room_record + ROOM_LEFT]
        sub  r0, r1
        exts w0, r0
        shlw w0, #13
        ldw  w1, [hero + BODY_X]
        addw w0, w1
        stw  [next_x], w0
@go:    popw w2
        jmp  start_leaving
@out:   has  MISTAKE_BEATEN           ; up the drain, and out
        jeq  @stay
        popw w2
        callf show_ending
        ret
@stay:  popw w2
        ret

; ---- Showing the slime

POSE_WALK    = 2                      ; the order of hero_images
POSE_RISE    = 4
POSE_FALL    = 5
POSE_SQUISH  = 6
POSE_CLING   = 8
POSE_DANGLE  = 9
POSE_HURT    = 10
POSE_UP      = 11

        .var pose, 1

pose_hero:
        ld   r0, [pose_timer]
        add  r0, #1
        st   [pose_timer], r0
        ld   r1, [hero_mode]
        cmp  r1, #HERO_DANGLING
        jeq  @dangle
        cmp  r1, #HERO_CLINGING
        jeq  @cling
        cmp  r1, #HERO_SQUISHED
        jeq  @squished
        ld   r1, [no_control]
        cmp  r1, #6
        jgtu @hurt
        ld   r1, [air_frames]
        cmp  r1, #3
        jgtu @air
        ld   r1, [pad_held]
        test r1, #PAD_LEFT | PAD_RIGHT
        jne  @walk
        test r1, #PAD_UP
        jne  @up
        shr  r0, #5
        and  r0, #1
        jmp  @set
@walk:  shr  r0, #3
        and  r0, #1
        add  r0, #POSE_WALK
        jmp  @set
@up:    mov  r0, #POSE_UP
        jmp  @set
@air:   ldw  w0, [hero + BODY_VY]
        cmpw w0, #0
        mov  r0, #POSE_RISE
        jlts @set
        mov  r0, #POSE_FALL
        jmp  @set
@squished:
        ld   r1, [pad_held]
        and  r1, #PAD_LEFT | PAD_RIGHT
        jeq  @flat
        shr  r0, #3
        and  r0, #1
        add  r0, #POSE_SQUISH
        jmp  @set
@flat:  mov  r0, #POSE_SQUISH
        jmp  @set
@cling: mov  r0, #POSE_CLING
        jmp  @set
@dangle:
        mov  r0, #POSE_DANGLE
        jmp  @set
@hurt:  mov  r0, #POSE_HURT
@set:   st   [pose], r0
        ret

draw_hero:
        pushw w2
        pushw w3
        ld   r0, [hero_mode]
        cmp  r0, #HERO_GONE
        jeq  @done
        cmp  r0, #HERO_DANGLING
        jne  @body
        call draw_rope
@body:  ld   r0, [hurt_timer]         ; it flickers while it cannot be hurt again
        and  r0, #4
        jne  @done
        mov  r7, #0
        ld   r0, [charge]
        cmp  r0, #CHARGE_FRAMES
        jltu @color
        ld   r0, [pose_timer]
        and  r0, #4
        jeq  @color
        mov  r7, #WHITE_COLOR
@color: mov  r6, #SPRITE_16X16
        ld   r0, [hero + BODY_LEFT]
        test r0, r0
        jeq  @image
        or   r6, #SPRITE_FLIP_X
@image: ld   r0, [pose]
        ext  w2, r0
        shlw w2, #8
        addw w2, #HERO_IMAGES
        ldw  w0, [hero + BODY_X]
        sarw w0, #6
        subw w0, #8
        ldw  w1, [hero + BODY_Y]
        sarw w1, #6
        subw w1, #16
        call put_sprite
@done:  popw w3
        popw w2
        ret

; Four drops between the moss and the slime.
draw_rope:
        pushw w2
        pushw w3
        mov  r7, #4                   ; quarters of the way down
@drop:  sub  r7, #1
        ldw  w0, [hero + BODY_X]
        sarw w0, #6
        ldw  w1, [anchor_x]
        subw w0, w1
        muls w0, r0, r7
        sarw w0, #2
        addw w0, w1
        subw w0, #4
        movw w2, w0
        ldw  w0, [hero + BODY_Y]
        sarw w0, #6
        subw w0, #8
        ldw  w1, [anchor_y]
        subw w0, w1
        muls w0, r0, r7
        sarw w0, #2
        addw w1, w0
        subw w1, #3
        movw w0, w2
        push r7
        movw w2, #SMALL_IMAGES + 9 * 64
        movw w3, #SPRITE_8X8
        call put_sprite
        pop  r7
        test r7, r7
        jne  @drop
        popw w3
        popw w2
        ret
