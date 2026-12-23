; The slime's weapons, and everything that flies.

SPIT         = 0                      ; upgrades, in the order of icon_images. Weapons first
DROPLETS     = 1
PUDDLE       = 2
SPIKES       = 3
GEYSER       = 4
WEAPONS      = 5
POWER        = 5
HASTE        = 6
WOBBLE       = 7
STICKY       = 8
HEART        = 9
UPGRADES     = 10
MOST_LEVEL   = 5

WEAPON_DAMAGE = 0
WEAPON_PAUSE  = 1                     ; frames between bursts; for droplets, until one hurts the same foe again
WEAPON_COUNT  = 2
WEAPON_EXTRA  = 3                     ; how many foes it goes through, or its radius

; Five levels of each weapon, 4 bytes each.
weapon_table:
        .byte 10, 48, 1, 0,   10, 46, 2, 0,   15, 42, 2, 0,   15, 38, 3, 0,   20, 34, 4, 1        ; spit
        .byte 6, 24, 2, 20,   7, 24, 3, 22,   10, 22, 3, 24,  12, 20, 4, 26,  14, 19, 5, 29      ; droplets
        .byte 3, 0, 0, 15,    4, 0, 0, 18,    6, 0, 0, 21,    8, 0, 0, 25,    9, 0, 0, 29         ; puddle
        .byte 8, 46, 2, 1,    9, 44, 3, 1,    13, 40, 3, 2,   14, 36, 4, 2,   18, 32, 5, 4        ; spikes
        .byte 22, 100, 1, 14, 24, 94, 2, 14,  34, 88, 2, 17,  38, 82, 3, 17,  55, 74, 4, 20       ; geyser

power_eighths:    .byte 8, 9, 10, 11, 12, 14
haste_sixteenths: .byte 16, 15, 14, 13, 12, 11

        .var weapon_timers, WEAPONS   ; frames until the next burst
        .var bursts, WEAPONS          ; shots of this burst still to come

; In: r0 = a weapon the slime has. Out: w0 = its line in weapon_table.
weapon_line:
        ext  w1, r0
        addw w1, #levels
        ld   r2, [w1]
        mov  r1, r0
        shl  r0, #2
        add  r0, r1                   ; 5 levels each
        add  r0, r2
        sub  r0, #1
        ext  w0, r0
        shlw w0, #2
        addw w0, #weapon_table
        ret

; In: r0 = damage. Out: r0 = damage with Power, up to 255.
strengthen:
        ld   r1, [levels + POWER]
        ext  w1, r1
        addw w1, #power_eighths
        ld   r1, [w1]
        mul  w0, r0, r1
        shrw w0, #3
        test r1, r1
        jeq  @done
        mov  r0, #255
@done:  ret

run_weapons:
        pushw w2
        pushw w3
        mov  r6, #SPIT
        movw w2, #fire_spit
        call run_weapon
        mov  r6, #SPIKES
        movw w2, #fire_spike
        call run_weapon
        mov  r6, #GEYSER
        movw w2, #fire_geyser
        call run_weapon
        ld   r0, [levels + DROPLETS]
        test r0, r0
        jeq  @puddle
        call run_droplets
@puddle:
        ld   r0, [levels + PUDDLE]
        test r0, r0
        jeq  @aim
        call run_puddle
@aim:   ld   r0, [ticks]              ; shots leave when ticks is a multiple of 4
        and  r0, #3
        mov  r1, #0
        cmp  r0, #3
        jne  @aiming
        mov  r1, #1
@aiming:
        st   [aiming], r1
        popw w3
        popw w2
        ret

; Count down to a weapon's next burst, and fire a shot of this one every 4 frames.
; In: r6 = the weapon, w2 = the routine that fires. It gets w0 = the weapon's line, and answers with
; Z=1 if there was nothing to fire at.
run_weapon:
        ext  w0, r6
        addw w0, #levels
        ld   r0, [w0]
        test r0, r0
        jeq  @done
        ext  w0, r6
        addw w0, #weapon_timers
        ld   r2, [w0]
        test r2, r2
        jeq  @burst
        sub  r2, #1
        st   [w0], r2
        jne  @fire
@burst: mov  r0, r6
        call weapon_line
        ld   r2, [w0+WEAPON_COUNT]
        ld   r3, [w0+WEAPON_PAUSE]
        ext  w0, r6
        addw w0, #bursts
        st   [w0], r2
        ld   r0, [levels + HASTE]
        ext  w0, r0
        addw w0, #haste_sixteenths
        ld   r0, [w0]
        mul  w0, r0, r3
        shrw w0, #4
        mov  r2, r0
        ext  w0, r6
        addw w0, #weapon_timers
        st   [w0], r2
@fire:  ld   r0, [ticks]
        test r0, #3
        jne  @done
        ext  w0, r6
        addw w0, #bursts
        ld   r2, [w0]
        test r2, r2
        jeq  @done
        mov  r0, r6
        call weapon_line
        call w2
        jeq  @done
        ext  w0, r6
        addw w0, #bursts
        ld   r2, [w0]
        sub  r2, #1
        st   [w0], r2
@done:  ret

; ---- Things that fly

SHOT_X       = 0                      ; its middle, in 1/256ths of a pixel
SHOT_Y       = 2
SHOT_SPEED_X = 4
SHOT_SPEED_Y = 6
SHOT_KIND    = 8                      ; 0 if there is none
SHOT_LIFE    = 9                      ; frames left
SHOT_DAMAGE  = 10
SHOT_EXTRA   = 11                     ; foes it can still go through, or a radius
SHOT_SIZE    = 16

FLYING       = 1                      ; hurts foes
WAVE         = 2                      ; from the Hero, hurts the slime
ERUPTING     = 3

MOST_DROPLETS = 5                     ; they use the last sprites of the shots
FLIERS       = SHOTS - MOST_DROPLETS

        .var shots, FLIERS * SHOT_SIZE

; Find room for a shot, and put it at the slime. Its sprite is still off.
; In: r0 = kind, r1 = life. Out: w0 = the shot, or 0 if there is no room.
add_shot:
        pushw w2
        pushw w3
        movw w2, #shots
        movw w3, #sprites + SHOT_SPRITE * 8
@look:  ld   r3, [w2+SHOT_KIND]
        test r3, r3
        jeq  @free
        addw w2, #SHOT_SIZE
        addw w3, #8
        cmpw w2, #shots + FLIERS * SHOT_SIZE
        jne  @look
        movw w2, #0
        jmp  @done
@free:  stw  [w2+SHOT_KIND], w0       ; and its life
        mov  r0, #0
        st   [w3+SPRITE_ATTR], r0
        ldw  w0, [slime_x]
        stw  [w2+SHOT_X], w0
        ldw  w0, [slime_y]
        stw  [w2+SHOT_Y], w0
@done:  movw w0, w2
        popw w3
        popw w2
        ret

; The sprite of a shot. In: w0 = the shot. Out: w0 = the address of its sprite.
shot_sprite:
        subw w0, #shots
        shrw w0, #1
        addw w0, #sprites + SHOT_SPRITE * 8
        ret

; Send a shot off. In: w0 = the shot, r2, r3 = its direction. It moves about 2 pixels per frame.
send_shot:
        pushw w2
        pushw w3
        movw w2, w0
        exts w0, r2
        shlw w0, #3
        stw  [w2+SHOT_SPEED_X], w0
        exts w0, r3
        shlw w0, #3
        stw  [w2+SHOT_SPEED_Y], w0
        popw w3
        popw w2
        ret

SHOT_LIFE_FRAMES = 42

; Spit at the nearest foe. In: w0 = the weapon's line. Out: Z=1 if there is nobody.
fire_spit:
        pushw w2
        pushw w3
        ldw  w1, [nearest]
        cmpw w1, #0
        jeq  @done
        movw w2, w0
        mov  r0, #FLYING
        mov  r1, #SHOT_LIFE_FRAMES
        call add_shot
        cmpw w0, #0
        jeq  @done
        movw w3, w0
        call load_shot
        ldw  w2, [nearest]
        ld   r0, [w2+FOE_X + 1]
        ld   r1, [slime_x + 1]
        sub  r0, r1
        ld   r1, [w2+FOE_Y + 1]
        ld   r2, [slime_y + 1]
        sub  r1, r2
        call aim
        movw w1, w0
        movw w0, w3
        call send_shot
        movw w0, w3
        call shot_sprite
        movw w1, #SHOT_IMAGES
        stw  [w0+SPRITE_IMAGE], w1
        mov  r2, #SPRITE_ON | SPRITE_8X8
        st   [w0+SPRITE_ATTR], r2
        effect SOUND_SPIT
        cmpw w3, #0                   ; Z=0
@done:  popw w3
        popw w2
        ret

; Give a shot its weapon's damage and extra. In: w3 = the shot, w2 = the weapon's line.
load_shot:
        ld   r0, [w2+WEAPON_DAMAGE]
        call strengthen
        st   [w3+SHOT_DAMAGE], r0
        ld   r0, [w2+WEAPON_EXTRA]
        st   [w3+SHOT_EXTRA], r0
        ret

; Throw a spike the way the slime faces. In: w0 = the weapon's line. Out: Z=1 if there is no room.
fire_spike:
        pushw w2
        pushw w3
        movw w2, w0
        mov  r0, #FLYING
        mov  r1, #SHOT_LIFE_FRAMES
        call add_shot
        cmpw w0, #0
        jeq  @done
        movw w3, w0
        call load_shot
        ldw  w1, [facing]
        movw w0, w3
        call send_shot
        ld   r2, [RANDOM]             ; not all along the same line
        and  r2, #15
        sub  r2, #7
        ld   r0, [facing]
        test r0, r0
        jeq  @upright
        ld   r1, [w3+SHOT_Y + 1]
        add  r1, r2
        st   [w3+SHOT_Y + 1], r1
        jmp  @picture
@upright:
        ld   r1, [w3+SHOT_X + 1]
        add  r1, r2
        st   [w3+SHOT_X + 1], r1

        ; The pictures point right, up, and up and left.
@picture:
        movw w0, w3
        call shot_sprite
        movw w2, w0
        ldw  w0, [facing]
        mov  r2, #SPRITE_ON | SPRITE_8X8
        test r1, r1
        jeq  @level
        jlts @upward
        or   r2, #SPRITE_FLIP_Y
@upward:
        test r0, r0
        jeq  @up
        jlts @slanted
        or   r2, #SPRITE_FLIP_X
@slanted:
        movw w0, #SHOT_IMAGES + 3 * 64
        jmp  @show
@up:    movw w0, #SHOT_IMAGES + 2 * 64
        jmp  @show
@level: test r0, r0
        jges @along
        or   r2, #SPRITE_FLIP_X
@along: movw w0, #SHOT_IMAGES + 64
@show:  stw  [w2+SPRITE_IMAGE], w0
        st   [w2+SPRITE_ATTR], r2
        effect SOUND_SPIKE
        cmpw w3, #0                   ; Z=0
@done:  popw w3
        popw w2
        ret

GEYSER_FRAMES = 26
GEYSER_BURST  = 19                    ; the frame that hurts

; Open a geyser under someone on the screen. In: w0 = the weapon's line. Out: Z=1 if nobody was found.
fire_geyser:
        pushw w2
        pushw w3
        movw w2, w0
        mov  r7, #10                  ; a few guesses are enough in a crowd
@guess: ld   r0, [RANDOM]
        ext  w0, r0
        mov  r2, #FOES
        mod  r0, w0, r2
        ext  w0, r0
        shlw w0, #4
        addw w0, #foes
        ld   r2, [w0+FOE_KIND]
        test r2, r2
        jeq  @again
        ld   r2, [w0+FOE_DYING]
        test r2, r2
        jne  @again
        ld   r2, [w0+FOE_X + 1]
        ld   r3, [camera_x]
        sub  r2, r3
        test r2, r2
        jlts @again
        ld   r2, [w0+FOE_Y + 1]
        ld   r3, [camera_y]
        sub  r2, r3
        test r2, r2
        jges @found
@again: sub  r7, #1
        jne  @guess
        jmp  @done                    ; Z=1
@found: pushw w0
        mov  r0, #ERUPTING
        mov  r1, #GEYSER_FRAMES
        call add_shot
        popw w1
        cmpw w0, #0
        jeq  @done
        movw w3, w0
        ldw  w0, [w1+FOE_X]
        stw  [w3+SHOT_X], w0
        ldw  w0, [w1+FOE_Y]
        stw  [w3+SHOT_Y], w0
        call load_shot
        cmpw w3, #0                   ; Z=0
@done:  popw w3
        popw w2
        ret

; A wave from the Hero. In: r0, r1 = its direction, r2, r3 = where it starts, in pixels.
add_wave:
        pushw w2
        pushw w3
        movw w2, w0
        movw w3, w1
        mov  r0, #WAVE
        mov  r1, #100
        call add_shot
        cmpw w0, #0
        jeq  @done
        movw w1, w0
        mov  r0, #0
        mov  r1, r6
        stw  [w1+SHOT_X], w0
        mov  r1, r7
        stw  [w1+SHOT_Y], w0
        exts w0, r4
        shlw w0, #2
        stw  [w1+SHOT_SPEED_X], w0
        exts w0, r5
        shlw w0, #2
        stw  [w1+SHOT_SPEED_Y], w0
        movw w0, w1
        call shot_sprite
        movw w1, #SHOT_IMAGES + 5 * 64
        stw  [w0+SPRITE_IMAGE], w1
        mov  r2, #SPRITE_ON | SPRITE_8X8
        st   [w0+SPRITE_ATTR], r2
@done:  popw w3
        popw w2
        ret

; ---- Moving them

WAVE_DAMAGE  = 12

run_shots:
        pushw w2
        pushw w3
        movw w2, #shots
        movw w3, #sprites + SHOT_SPRITE * 8
@shot:  ld   r0, [w2+SHOT_KIND]
        test r0, r0
        jeq  @next
        ld   r1, [w2+SHOT_LIFE]
        sub  r1, #1
        st   [w2+SHOT_LIFE], r1
        jeq  @remove
        cmp  r0, #ERUPTING
        jeq  @geyser
        ldw  w0, [w2+SHOT_X]
        ldw  w1, [w2+SHOT_SPEED_X]
        addw w0, w1
        stw  [w2+SHOT_X], w0
        ldw  w0, [w2+SHOT_Y]
        ldw  w1, [w2+SHOT_SPEED_Y]
        addw w0, w1
        stw  [w2+SHOT_Y], w0
        call place_shot
        ld   r0, [w2+SHOT_KIND]
        cmp  r0, #WAVE
        jeq  @wave

        ld   r0, [w2+SHOT_X + 1]
        ld   r1, [w2+SHOT_Y + 1]
        call foe_at
        cmpw w0, #0
        jeq  @next
        ld   r3, [w2+SHOT_EXTRA]
        test r3, r3
        jeq  @last
        ld   r2, [w0+FOE_IMMUNE]      ; it is still going through this one
        test r2, r2
        jne  @next
        sub  r3, #1
        st   [w2+SHOT_EXTRA], r3
        mov  r2, #10
        st   [w0+FOE_IMMUNE], r2
        ld   r2, [w2+SHOT_DAMAGE]
        mov  r3, #4
        call hurt_foe
        jmp  @next
@last:  ld   r2, [w2+SHOT_DAMAGE]
        mov  r3, #6
        call hurt_foe
@remove:
        mov  r0, #0
        st   [w2+SHOT_KIND], r0
        st   [w3+SPRITE_ATTR], r0

@next:  addw w2, #SHOT_SIZE
        addw w3, #8
        cmpw w2, #shots + FLIERS * SHOT_SIZE
        jne  @shot
        popw w3
        popw w2
        ret

@wave:  ld   r0, [w2+SHOT_X + 1]
        ld   r1, [slime_x + 1]
        sub  r0, r1
        add  r0, #6
        cmp  r0, #12
        jgtu @next
        ld   r0, [w2+SHOT_Y + 1]
        ld   r1, [slime_y + 1]
        sub  r0, r1
        add  r0, #6
        cmp  r0, #12
        jgtu @next
        ld   r0, [touch_damage]       ; as if it were a foe, so that a whole ring at once is not the end
        add  r0, #WAVE_DAMAGE
        jltu @remove                  ; it carried, so there is more than enough
        st   [touch_damage], r0
        jmp  @remove

@geyser:
        cmp  r1, #GEYSER_BURST
        jne  @erupt
        call hurt_around
        effect SOUND_GEYSER
@erupt: movw w1, #GEYSER_IMAGES
        ld   r0, [w2+SHOT_LIFE]
        cmp  r0, #GEYSER_BURST
        jgtu @image
        movw w1, #GEYSER_IMAGES + 1024
        cmp  r0, #8
        jgtu @image
        movw w1, #GEYSER_IMAGES + 2 * 1024
@image: stw  [w3+SPRITE_IMAGE], w1
        ld   r0, [w2+SHOT_X + 1]
        ld   r1, [camera_x]
        sub  r0, r1
        sub  r0, #16
        st   [w3+SPRITE_X], r0
        ld   r0, [w2+SHOT_Y + 1]
        ld   r1, [camera_y]
        sub  r0, r1
        sub  r0, #22
        st   [w3+SPRITE_Y], r0
        mov  r0, #SPRITE_ON | SPRITE_32X32
        st   [w3+SPRITE_ATTR], r0
        jmp  @next

; Put a small shot's sprite where the shot is. In: w2 = the shot, w3 = its sprite.
place_shot:
        ld   r0, [w2+SHOT_X + 1]
        ld   r1, [camera_x]
        sub  r0, r1
        sub  r0, #4
        st   [w3+SPRITE_X], r0
        ld   r0, [w2+SHOT_Y + 1]
        ld   r1, [camera_y]
        sub  r0, r1
        sub  r0, #4
        st   [w3+SPRITE_Y], r0
        ret

; Who stands in one of the four squares nearest to a place. In: r0 = x, r1 = y, in pixels.
; Out: w0 = the foe, or 0.
foe_at: pushw w2
        mov  r4, r0
        mov  r5, r1
        sub  r4, #4
        sub  r5, #4
        call @look
        add  r4, #8
        call @look
        add  r5, #8
        call @look
        sub  r4, #8
        call @look
        movw w0, #0
        popw w2
        ret
        ; Goes back to foe_at's caller if someone is there.
@look:  mov  r0, r4
        mov  r1, r5
        call square_of
        ld   r2, [w0]
        test r2, r2
        jne  @found
        ret
@found: popw w0
        popw w2
        sub  r2, #1
        ext  w0, r2
        shlw w0, #4
        addw w0, #foes
        ld   r2, [w0+FOE_DYING]
        test r2, r2
        jeq  @done
        movw w0, #0
@done:  ret

        .var around_x, 1
        .var around_y, 1
        .var around_radius, 1
        .var around_damage, 1

; Hurt every foe near a shot. In: w2 = the shot. SHOT_EXTRA is the radius.
hurt_around:
        pushw w2
        pushw w3
        ld   r0, [w2+SHOT_X + 1]
        st   [around_x], r0
        ld   r0, [w2+SHOT_Y + 1]
        st   [around_y], r0
        ldw  w0, [w2+SHOT_DAMAGE]     ; and the radius
        st   [around_damage], r0
        st   [around_radius], r1
        movw w2, #foes
@foe:   ld   r0, [w2+FOE_KIND]
        test r0, r0
        jeq  @next
        ld   r6, [w2+FOE_X + 1]
        ld   r0, [around_x]
        sub  r6, r0
        ld   r7, [w2+FOE_Y + 1]
        ld   r0, [around_y]
        sub  r7, r0
        ld   r2, [around_radius]
        mov  r0, r6                   ; most are too far away, and this finds out quickly
        add  r0, #32
        cmp  r0, #64
        jgtu @next
        ld   r0, [w2+FOE_REACH]
        cmp  r0, #BIG_REACH
        jltu @reach
        add  r2, #8
@reach: call within
        jeq  @next
        movw w0, w2
        ld   r2, [around_damage]
        mov  r3, #8
        call hurt_foe
@next:  addw w2, #FOE_SIZE
        cmpw w2, #foes + FOES * FOE_SIZE
        jne  @foe
        popw w3
        popw w2
        ret

; ---- Droplets, which circle the slime

FIRST_DROPLET = SHOT_SPRITE + FLIERS

        .var droplet_turn, 1

run_droplets:
        pushw w2
        pushw w3
        mov  r0, #DROPLETS
        call weapon_line
        movw w3, w0
        ld   r0, [droplet_turn]
        add  r0, #1
        st   [droplet_turn], r0
        mov  r4, r0                   ; angle
        mov  r5, #0
@next:  mov  r0, r4
        ld   r1, [w3+WEAPON_EXTRA]
        call circle_place
        pushw w0
        ext  w1, r5
        shlw w1, #3
        addw w1, #sprites + FIRST_DROPLET * 8
        add  r0, #MIDDLE - 4
        st   [w1+SPRITE_X], r0
        add  r1, #MIDDLE - 4
        st   [w1+SPRITE_Y], r1
        movw w0, #SHOT_IMAGES + 4 * 64
        stw  [w1+SPRITE_IMAGE], w0
        mov  r0, #SPRITE_ON | SPRITE_8X8
        st   [w1+SPRITE_ATTR], r0
        popw w0
        ld   r2, [slime_x + 1]
        add  r0, r2
        ld   r2, [slime_y + 1]
        add  r1, r2
        call foe_at
        cmpw w0, #0
        jeq  @missed
        ld   r2, [w0+FOE_IMMUNE]
        test r2, r2
        jne  @missed
        ld   r2, [w3+WEAPON_PAUSE]
        st   [w0+FOE_IMMUNE], r2
        pushw w0
        ld   r0, [w3+WEAPON_DAMAGE]
        call strengthen
        mov  r2, r0
        mov  r3, #4                   ; just a nudge, or the ring is a wall that nobody gets through
        popw w0
        call hurt_foe
@missed:
        ld   r2, [w3+WEAPON_COUNT]    ; spread evenly around the circle
        movw w0, #64
        div  w0, w0, r2
        add  r4, r0
        add  r5, #1
        cmp  r5, r2
        jne  @next
        popw w3
        popw w2
        ret

; ---- The puddle. run_foes hurts those who stand in it.

run_puddle:
        pushw w2
        mov  r0, #PUDDLE
        call weapon_line
        ld   r2, [w0+WEAPON_EXTRA]
        st   [puddle_radius], r2
        ld   r0, [w0+WEAPON_DAMAGE]
        call strengthen
        st   [puddle_damage], r0

        ld   r0, [levels + PUDDLE]    ; the picture is a quarter, so turn it over for the others
        sub  r0, #1
        shl  r0, #2
        add  r0, #hi(PUDDLE_IMAGES)
        st   [sprites + PUDDLE_SPRITE * 8 + SPRITE_IMAGE + 1], r0
        st   [sprites + PUDDLE_SPRITE * 8 + 8 + SPRITE_IMAGE + 1], r0
        st   [sprites + PUDDLE_SPRITE * 8 + 16 + SPRITE_IMAGE + 1], r0
        st   [sprites + PUDDLE_SPRITE * 8 + 24 + SPRITE_IMAGE + 1], r0
        movw w0, #MIDDLE * 256 + MIDDLE
        stw  [sprites + PUDDLE_SPRITE * 8], w0
        movw w0, #MIDDLE * 256 + MIDDLE - 32
        stw  [sprites + PUDDLE_SPRITE * 8 + 8], w0
        movw w0, #(MIDDLE - 32) * 256 + MIDDLE
        stw  [sprites + PUDDLE_SPRITE * 8 + 16], w0
        movw w0, #(MIDDLE - 32) * 256 + MIDDLE - 32
        stw  [sprites + PUDDLE_SPRITE * 8 + 24], w0
        mov  r0, #SPRITE_ON | SPRITE_32X32
        st   [sprites + PUDDLE_SPRITE * 8 + SPRITE_ATTR], r0
        mov  r0, #SPRITE_ON | SPRITE_32X32 | SPRITE_FLIP_X
        st   [sprites + PUDDLE_SPRITE * 8 + 8 + SPRITE_ATTR], r0
        mov  r0, #SPRITE_ON | SPRITE_32X32 | SPRITE_FLIP_Y
        st   [sprites + PUDDLE_SPRITE * 8 + 16 + SPRITE_ATTR], r0
        mov  r0, #SPRITE_ON | SPRITE_32X32 | SPRITE_FLIP_X | SPRITE_FLIP_Y
        st   [sprites + PUDDLE_SPRITE * 8 + 24 + SPRITE_ATTR], r0
        popw w2
        ret
