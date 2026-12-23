; The crowd.
;
; `grid` has a byte for each 8x8 square of the meadow: the number of a foe standing there, from 1, or 0.
; It is made afresh every frame while the foes move. The first foe in a square gets it, and any other
; there is pushed out. Shots look for foes in the grid, so they never go through the whole list. A foe
; without a square cannot be shot, but it is pushed into one of its own within a few frames.
;
; This is the busiest code in the game: a full crowd takes about a third of the frame.

FOE_X        = 0                      ; its middle, in 1/256ths of a pixel
FOE_Y        = 2
FOE_HEALTH   = 4
FOE_KIND     = 6                      ; 0 if there is nobody
FOE_FLASH    = 7                      ; frames left to look white
FOE_STUN     = 8                      ; frames left to be knocked back
FOE_IMMUNE   = 9                      ; frames until something that goes on touching it hurts it again
FOE_DYING    = 10                     ; frames left of its puff, or 0
FOE_SPEED    = 11                     ; 128 is just under a pixel per frame
FOE_REACH    = 12                     ; pixels at which it touches the slime
FOE_DAMAGE   = 13
FOE_COURSE   = 14                     ; the direction of someone who runs straight on, or 0
FOE_SIZE     = 16

; A foe's sprite keeps two more things about it, in SPRITE_USER.
LOOK_IMAGE   = SPRITE_USER            ; low byte of its first image; for a big one, the high byte
LOOK_COLOR   = SPRITE_USER + 1

ROOKIE       = 1                      ; the order of `kinds`
THIEF        = 2
FIGHTER      = 3
MAGE         = 4
KNIGHT       = 5
NINJA        = 6
LANCER       = 7
VETERAN      = 8
PALADIN      = 9
CAPTAIN      = 10
WARLORD      = 11
HERO         = 12

BIG_REACH    = 10                     ; from here on it is a big one

KIND_HEALTH  = 0                      ; times the wave's toughness, and for small ones divided by 8
KIND_SPEED   = 1
KIND_REACH   = 2
KIND_DAMAGE  = 3
KIND_VALUE   = 4                      ; of its gem
KIND_COLOR   = 5
KIND_IMAGE   = 6
KIND_SIZE    = 8

        .macro kind health, speed, reach, damage, value, color, image
        .byte \health, \speed, \reach, \damage, \value, \color * LOOK
        .word \image
        .endm

kinds:  kind 9, 42, 6, 3, 1, 1, FOE_IMAGES
        kind 7, 72, 6, 3, 1, 2, FOE_IMAGES + 128
        kind 18, 48, 6, 4, 2, 3, FOE_IMAGES + 2 * 128
        kind 15, 58, 6, 5, 2, 4, FOE_IMAGES + 3 * 128
        kind 36, 42, 6, 6, 3, 5, FOE_IMAGES + 4 * 128
        kind 20, 86, 6, 5, 3, 6, FOE_IMAGES + 5 * 128
        kind 24, 120, 6, 6, 2, 7, FOE_IMAGES + 6 * 128
        kind 28, 58, 6, 6, 3, 8, FOE_IMAGES
        kind 52, 48, 6, 8, 5, 9, FOE_IMAGES + 4 * 128
        kind 20, 48, 10, 8, 0, 10, CAPTAIN_IMAGES
        kind 44, 54, 10, 10, 0, 11, CAPTAIN_IMAGES
        kind 200, 62, 14, 12, 0, 12, HERO_IMAGES

        .var foes, FOES * FOE_SIZE
        .var grid, 32 * 32
        .var crowd, 1                 ; how many foes there are, puffs included
        .var next_foe, 2              ; where to start looking for a free place
        .var foe_sprite, 2
        .var foe_left, 1              ; what to take from a place for a sprite's position
        .var foe_top, 1
        .var foe_walk, 1              ; 0 or 16, which changes as they walk
        .var puddle_turn, 1           ; the puddle hurts a sixteenth of the foes each frame
        .var puddle_radius, 1         ; 0 without a puddle
        .var puddle_damage, 1
        .var aiming, 1                ; 1 to look for the nearest foe
        .var nearest, 2               ; it, or 0
        .var nearest_distance, 1
        .var toughness, 1             ; of those who come now, in eighths

start_foes:
        movw w0, #foes
        stw  [next_foe], w0
        mov  r0, #0
        st   [crowd], r0
        st   [puddle_radius], r0
        st   [boss_unit], r0
        ret

; ---- Moving everyone

run_foes:
        pushw w2
        pushw w3
        fill_bytes 0, 32 * 32, to=ram(grid)
        movw w0, #0
        stw  [nearest], w0
        st   [touch_damage], r0
        mov  r0, #255
        st   [nearest_distance], r0
        ld   r0, [camera_x]
        add  r0, #4
        st   [foe_left], r0
        ld   r0, [camera_y]
        add  r0, #4
        st   [foe_top], r0
        ld   r0, [ticks]
        and  r0, #15
        st   [puddle_turn], r0
        ld   r0, [ticks]
        shl  r0, #1
        and  r0, #16
        st   [foe_walk], r0
        movw w0, #sprites + FOE_SPRITE * 8
        stw  [foe_sprite], w0
        movw w2, #foes

@foe:   ld   r0, [w2+FOE_KIND]
        test r0, r0
        jeq  @next
        ld   r0, [w2+FOE_DYING]
        test r0, r0
        jne  @puff
        ld   r0, [w2+FOE_X + 1]
        ld   r6, [slime_x + 1]
        sub  r6, r0                   ; pixels to the slime
        ld   r0, [w2+FOE_Y + 1]
        ld   r7, [slime_y + 1]
        sub  r7, r0

        ld   r1, [w2+FOE_REACH]
        mov  r2, r1
        shl  r2, #1
        mov  r0, r6
        add  r0, r1
        cmp  r0, r2
        jgtu @apart
        mov  r0, r7
        add  r0, r1
        cmp  r0, r2
        jgtu @apart
        ld   r0, [w2+FOE_DAMAGE]
        ld   r1, [touch_damage]
        add  r0, r1
        jltu @apart                   ; it carried, so there is more than enough
        st   [touch_damage], r0
@apart:
        ld   r1, [puddle_radius]
        test r1, r1
        jeq  @dry
        mov  r0, r4                   ; foes are 16 bytes apart, so this counts them
        shr  r0, #4
        ld   r2, [puddle_turn]
        cmp  r0, r2
        jne  @dry
        call in_puddle
        jeq  @dry
        movw w0, w2
        ld   r2, [puddle_damage]
        mov  r3, #0
        call hurt_foe
        ld   r0, [w2+FOE_DYING]
        test r0, r0
        jne  @puff
@dry:
        ld   r0, [aiming]
        test r0, r0
        jeq  @course
        mov  r0, r6
        test r0, r0
        jges @right
        neg  r0
@right: mov  r1, r7
        test r1, r1
        jges @below
        neg  r1
@below: cmp  r0, #66
        jgeu @course
        cmp  r1, #62
        jgeu @course
        add  r0, r1
        ld   r1, [nearest_distance]
        cmp  r0, r1
        jgeu @course
        st   [nearest_distance], r0
        stw  [nearest], w2

@course:
        ldw  w0, [w2+FOE_COURSE]
        cmpw w0, #0
        jne  @straight
        mov  r0, r6                   ; the same as `aim`, but quicker here
        add  r0, #16
        cmp  r0, #32
        jgeu @far
        mov  r0, r7
        add  r0, #16
        cmp  r0, #32
        jgeu @far
        shl  r6, #3
        shl  r7, #3
@far:   mov  r0, r7
        and  r0, #$F0
        shr  r6, #4
        or   r0, r6
        mov  r1, #0
        shlw w0, #1
        addw w0, #directions
        ldw  w3, [w0]
        jmp  @go
@straight:                            ; gone once it is well past the slime
        add  r6, #118
        cmp  r6, #236
        jgtu @remove
        add  r7, #118
        cmp  r7, #236
        jgtu @remove
        movw w3, w0

@go:    ld   r2, [w2+FOE_SPEED]
        ld   r0, [w2+FOE_STUN]
        test r0, r0
        jeq  @step
        sub  r0, #1
        st   [w2+FOE_STUN], r0
        mov  r2, #-90
@step:  muls w0, r6, r2
        muls w1, r7, r2
        sarw w0, #5
        sarw w1, #5
        ldw  w3, [w2]
        addw w3, w0
        stw  [w2], w3
        ldw  w0, [w2+FOE_Y]
        addw w0, w1
        stw  [w2+FOE_Y], w0

        ld   r0, [w2+FOE_IMMUNE]
        test r0, r0
        jeq  @open
        sub  r0, #1
        st   [w2+FOE_IMMUNE], r0
@open:  ld   r0, [w2+FOE_REACH]
        cmp  r0, #BIG_REACH
        jltu @small
        call run_big
        jmp  @next

@small: and  r1, #$F8                 ; r1 is still the row, and r7 the column
        shr  r7, #3
        mov  r0, r1
        mov  r1, #0
        shlw w0, #2
        or   r0, r7
        addw w0, #grid
        ld   r3, [w0]
        test r3, r3
        jne  @push
        call foe_number
        st   [w0], r2
        jmp  @draw

        ; Someone else has the square, so give way by half a pixel each way.
@push:  sub  r3, #1
        ext  w3, r3
        shlw w3, #4
        addw w3, #foes
        ld   r0, [w3+FOE_X + 1]
        ld   r1, [w2+FOE_X + 1]
        sub  r1, r0
        test r1, r1
        ldw  w0, [w2]
        jlts @west
        addw w0, #128
        jmp  @east
@west:  subw w0, #128
@east:  stw  [w2], w0
        ld   r0, [w3+FOE_Y + 1]
        ld   r1, [w2+FOE_Y + 1]
        sub  r1, r0
        test r1, r1
        ldw  w0, [w2+FOE_Y]
        jlts @north
        addw w0, #128
        jmp  @south
@north: subw w0, #128
@south: stw  [w2+FOE_Y], w0

@draw:  ldw  w3, [foe_sprite]
        ld   r0, [w2+FOE_X + 1]
        ld   r1, [foe_left]
        sub  r0, r1
        st   [w3], r0
        mov  r1, #SPRITE_ON | SPRITE_8X8
        cmp  r0, #MIDDLE - 4
        jlts @faces
        or   r1, #SPRITE_FLIP_X
@faces: st   [w3+SPRITE_ATTR], r1
        ld   r0, [w2+FOE_Y + 1]
        ld   r1, [foe_top]
        sub  r0, r1
        st   [w3+SPRITE_Y], r0
        ld   r1, [foe_walk]
        xor  r1, r4                   ; neighbors in the list are out of step
        and  r1, #16
        shl  r1, #2
        ld   r0, [w3+LOOK_IMAGE]
        or   r0, r1
        st   [w3+SPRITE_IMAGE], r0
        ld   r0, [w2+FOE_FLASH]
        test r0, r0
        jeq  @plain
        sub  r0, #1
        st   [w2+FOE_FLASH], r0
        mov  r0, #WHITE_LOOK
        jmp  @color
@plain: ld   r0, [w3+LOOK_COLOR]
@color: st   [w3+SPRITE_COLOR], r0

@next:  ldw  w0, [foe_sprite]
        addw w0, #8
        stw  [foe_sprite], w0
        addw w2, #FOE_SIZE
        cmpw w2, #foes + FOES * FOE_SIZE
        jne  @foe
        popw w3
        popw w2
        ret

@puff:  sub  r0, #1
        st   [w2+FOE_DYING], r0
        jeq  @remove
        call draw_puff
        jmp  @next
@remove:
        ldw  w3, [foe_sprite]
        mov  r0, #0
        st   [w2+FOE_KIND], r0
        st   [w3+SPRITE_ATTR], r0
        ld   r0, [crowd]
        sub  r0, #1
        st   [crowd], r0
        jmp  @next

; In: w2 = a foe, which it keeps. Out: r2 = its number in the grid. Keeps w0.
foe_number:
        pushw w2
        subw w2, #foes
        shrw w2, #4
        mov  r2, r4
        add  r2, #1
        popw w2
        ret

; Whether something is in the puddle. In: r6, r7 = pixels to the slime, signed. Out: Z=1 if not.
in_puddle:
        ld   r2, [puddle_radius]

; Whether a place is within a distance. In: r2 = the distance, r6, r7 = pixels to the place, signed.
; Out: Z=1 if not.
within:
        mov  r0, r6                   ; squares of up to 64 add up to a 16-bit number
        add  r0, #64
        cmp  r0, #128
        jgeu @no
        mov  r0, r7
        add  r0, #64
        cmp  r0, #128
        jgeu @no
        mul  w1, r2, r2
        muls w0, r6, r6
        subw w1, w0
        jltu @no
        muls w0, r7, r7
        subw w1, w0
        jltu @no
        mov  r0, #1
        test r0, r0
        ret
@no:    mov  r0, #0
        test r0, r0
        ret

; In: r0 = x, r1 = y, in pixels. Out: w0 = the address of that square of the grid.
square_of:
        and  r1, #$F8
        shr  r0, #3
        mov  r2, r0
        mov  r0, r1
        mov  r1, #0
        shlw w0, #2
        or   r0, r2
        addw w0, #grid
        ret

; ---- Being hit

PUFF_FRAMES  = 12
BIG_FLASH    = 9                      ; a big one is white for the first 3 of these frames
BIG_FRAMES   = 50                     ; a big one blinks before it is gone

; Hurt a foe. Does nothing to one that is already a puff.
; In: w0 = the foe, r2 = damage, r3 = frames to knock it back.
hurt_foe:
        pushw w2
        movw w2, w0
        ld   r0, [w2+FOE_DYING]
        test r0, r0
        jne  @done
        ld   r0, [w2+FOE_REACH]
        cmp  r0, #BIG_REACH
        jgeu @flicker
        mov  r0, #4
        st   [w2+FOE_FLASH], r0
        test r3, r3
        jeq  @firm
        st   [w2+FOE_STUN], r3
@firm:  mov  r3, #0
        ldw  w0, [w2+FOE_HEALTH]
        subw w0, w1
        jleu @beaten
        stw  [w2+FOE_HEALTH], w0
        effect SOUND_HIT
@done:  popw w2
        ret
@flicker:                             ; it is hit all the time, and should not be white all the time
        ld   r0, [w2+FOE_FLASH]
        test r0, r0
        jne  @firm
        mov  r0, #BIG_FLASH
        st   [w2+FOE_FLASH], r0
        jmp  @firm

@beaten:
        ldw  w0, [kills]
        addw w0, #1
        cmpw w0, #60000               ; before it wraps
        jeq  @counted
        stw  [kills], w0
@counted:
        mov  r0, #PUFF_FRAMES
        st   [w2+FOE_DYING], r0
        ld   r0, [w2+FOE_KIND]
        cmp  r0, #CAPTAIN
        jgeu @big
        call drop_gem
        effect SOUND_POOF
        popw w2
        ret
@big:   mov  r1, #BIG_FRAMES
        st   [w2+FOE_DYING], r1
        effect SOUND_FALL
        cmp  r0, #HERO
        jeq  @hero
        mov  r0, #CHEST
        mov  r1, #0
        ld   r2, [w2+FOE_X + 1]
        ld   r3, [w2+FOE_Y + 1]
        call drop_pickup
        popw w2
        ret
@hero:  popw w2
        movw w0, #0
        stw  [boss_health], w0
        call disperse
        mov  r0, #40
        st   [shake], r0
        mov  r0, #1
        jmp  end_run

; Leave a gem where a foe fell, or now and then something better. In: w2 = the foe, which it keeps.
drop_gem:
        ld   r0, [w2+FOE_KIND]
        mov  r1, #KIND_SIZE
        mul  w0, r0, r1
        addw w0, #kinds - KIND_SIZE
        ld   r1, [w0+KIND_VALUE]
        mov  r0, #GEM
        ld   r2, [RANDOM]
        test r2, r2
        jne  @drop
        ld   r2, [RANDOM]
        mov  r0, #SNACK
        cmp  r2, #64
        jgeu @drop
        mov  r0, #MAGNET
@drop:  ld   r2, [w2+FOE_X + 1]
        ld   r3, [w2+FOE_Y + 1]
        jmp  drop_pickup

; Turn every foe but the big ones into a puff.
disperse:
        movw w0, #foes
@foe:   ld   r2, [w0+FOE_KIND]
        test r2, r2
        jeq  @next
        cmp  r2, #CAPTAIN
        jgeu @next
        ld   r2, [w0+FOE_DYING]
        test r2, r2
        jne  @next
        ld   r2, [RANDOM]             ; not all at once
        and  r2, #15
        add  r2, #PUFF_FRAMES
        st   [w0+FOE_DYING], r2
@next:  addw w0, #FOE_SIZE
        cmpw w0, #foes + FOES * FOE_SIZE
        jne  @foe
        ret

; In: w2 = a foe that is dying.
draw_puff:
        pushw w3
        ld   r0, [w2+FOE_REACH]
        cmp  r0, #BIG_REACH
        jltu @small
        call draw_big
        ldw  w3, [foe_sprite]
        ld   r0, [w2+FOE_DYING]
        test r0, #2
        jeq  @done
        mov  r0, #0
        st   [w3+SPRITE_ATTR], r0
        jmp  @done
@small: ldw  w3, [foe_sprite]
        ld   r0, [w2+FOE_X + 1]
        ld   r1, [foe_left]
        sub  r0, r1
        st   [w3+SPRITE_X], r0
        ld   r0, [w2+FOE_Y + 1]
        ld   r1, [foe_top]
        sub  r0, r1
        st   [w3+SPRITE_Y], r0
        ld   r0, [w2+FOE_DYING]
        cmp  r0, #PUFF_FRAMES
        jgeu @done                    ; dispersed, and still waiting for its puff
        movw w1, #PUFF_IMAGES
        cmp  r0, #8
        jgeu @image
        movw w1, #PUFF_IMAGES + 64
        cmp  r0, #4
        jgeu @image
        movw w1, #PUFF_IMAGES + 128
@image: stw  [w3+SPRITE_IMAGE], w1
        mov  r0, #0
        st   [w3+SPRITE_COLOR], r0
@done:  popw w3
        ret

; ---- Someone new

        .var new_kind, 1
        .var new_x, 1
        .var new_y, 1

; In: r0 = kind, r2 = x, r3 = y, in pixels. Out: w0 = the foe, or 0 if the meadow is full.
add_foe:
        pushw w2
        pushw w3
        st   [new_kind], r0
        st   [new_x], r2
        st   [new_y], r3
        ldw  w2, [next_foe]
        mov  r6, #FOES
@look:  addw w2, #FOE_SIZE
        cmpw w2, #foes + FOES * FOE_SIZE
        jne  @here
        movw w2, #foes
@here:  ld   r0, [w2+FOE_KIND]
        test r0, r0
        jeq  @free
        sub  r6, #1
        jne  @look
        movw w0, #0
        jmp  @done

@free:  stw  [next_foe], w2
        ld   r0, [crowd]
        add  r0, #1
        st   [crowd], r0
        ld   r0, [new_kind]
        st   [w2+FOE_KIND], r0
        mov  r1, #KIND_SIZE
        mul  w3, r0, r1
        addw w3, #kinds - KIND_SIZE
        mov  r0, #0
        st   [w2+FOE_FLASH], r0
        st   [w2+FOE_STUN], r0
        st   [w2+FOE_IMMUNE], r0
        st   [w2+FOE_DYING], r0
        ld   r1, [new_x]
        stw  [w2+FOE_X], w0
        ld   r1, [new_y]
        stw  [w2+FOE_Y], w0
        movw w0, #0
        stw  [w2+FOE_COURSE], w0
        ld   r0, [RANDOM]             ; no two quite as fast, or they would line up
        and  r0, #7
        ld   r1, [w3+KIND_SPEED]
        add  r0, r1
        st   [w2+FOE_SPEED], r0
        ld   r0, [w3+KIND_DAMAGE]
        st   [w2+FOE_DAMAGE], r0
        ld   r2, [w3+KIND_REACH]
        st   [w2+FOE_REACH], r2
        ld   r0, [w3+KIND_HEALTH]
        ld   r1, [toughness]
        mul  w0, r0, r1
        cmp  r2, #BIG_REACH
        jgeu @health
        shrw w0, #3
@health:
        stw  [w2+FOE_HEALTH], w0

        movw w1, w2                   ; its sprite; sprites are half as long as foes
        subw w1, #foes
        shrw w1, #1
        addw w1, #sprites + FOE_SPRITE * 8
        ld   r0, [w3+KIND_COLOR]
        st   [w1+LOOK_COLOR], r0
        ldw  w0, [w3+KIND_IMAGE]
        stw  [w1+SPRITE_IMAGE], w0
        st   [w1+LOOK_IMAGE], r0
        ld   r6, [w2+FOE_REACH]
        cmp  r6, #BIG_REACH
        jltu @known
        st   [w1+LOOK_IMAGE], r1
@known: movw w0, w2
@done:  popw w3
        popw w2
        ret

; ---- Big ones: the captains and the Hero

HERO_CHASE   = 0                      ; the order of hero_frames
HERO_WINDUP  = 1
HERO_DASH    = 2
HERO_REST    = 3
HERO_SPEED   = 62
hero_frames: .byte 150, 40, 40, 50

        .var boss_health, 2
        .var boss_unit, 1             ; the health in a thirty-second of its bar, or 0 without a Hero
        .var hero_mode, 1
        .var hero_timer, 1
        .var hero_dash, 2             ; the direction it dashes in
        .var ring_turn, 1

; In: w2 = a big foe that has just moved.
run_big:
        pushw w3
        ld   r0, [w2+FOE_KIND]
        cmp  r0, #HERO
        jne  @stamp
        call run_hero

        ; Take every square under it, whoever has them.
@stamp: mov  r6, #-4
        ld   r0, [w2+FOE_REACH]
        cmp  r0, #BIG_REACH
        jeq  @rows
        mov  r6, #-12
@rows:  mov  r7, r6
@row:   mov  r3, r6
@column:
        push r3
        ld   r0, [w2+FOE_X + 1]
        add  r0, r3
        ld   r1, [w2+FOE_Y + 1]
        add  r1, r7
        call square_of
        call foe_number
        st   [w0], r2
        pop  r3
        add  r3, #8
        mov  r0, r3
        add  r0, r6
        test r0, r0                   ; the last is as far right as the first was left
        jles @column
        add  r7, #8
        mov  r0, r7
        add  r0, r6
        test r0, r0
        jles @row
        popw w3

; In: w2 = a big foe. Shows it where it is.
draw_big:
        pushw w3
        ldw  w3, [foe_sprite]
        mov  r2, #8                   ; half its size
        mov  r3, #1                   ; pages from one image to the next
        ld   r0, [w2+FOE_REACH]
        cmp  r0, #BIG_REACH
        mov  r1, #SPRITE_ON | SPRITE_16X16
        jeq  @size
        mov  r2, #16
        mov  r3, #4
        mov  r1, #SPRITE_ON | SPRITE_32X32
@size:  st   [w3+SPRITE_ATTR], r1
        ld   r0, [w2+FOE_Y + 1]
        ld   r1, [camera_y]
        sub  r0, r1
        sub  r0, r2
        st   [w3+SPRITE_Y], r0
        ld   r0, [w2+FOE_X + 1]
        ld   r1, [camera_x]
        sub  r0, r1
        cmp  r0, #MIDDLE
        jlts @faces
        ld   r1, [w3+SPRITE_ATTR]
        or   r1, #SPRITE_FLIP_X
        st   [w3+SPRITE_ATTR], r1
@faces: sub  r0, r2
        st   [w3+SPRITE_X], r0
        ld   r0, [w3+LOOK_IMAGE]
        ld   r1, [ticks]
        test r1, #16
        jeq  @image
        add  r0, r3
@image: st   [w3+SPRITE_IMAGE + 1], r0
        ld   r0, [w2+FOE_FLASH]
        test r0, r0
        jeq  @plain
        sub  r0, #1
        st   [w2+FOE_FLASH], r0
        cmp  r0, #BIG_FLASH - 3
        jltu @plain
        mov  r0, #WHITE_LOOK
        jmp  @color
@plain: ld   r0, [w3+LOOK_COLOR]
@color: st   [w3+SPRITE_COLOR], r0
        popw w3
        ret

; The Hero chases, stops to wind up, dashes at where the slime was, and sends out a ring of waves.
; In: w2 = the Hero.
run_hero:
        pushw w3
        ldw  w0, [w2+FOE_HEALTH]
        stw  [boss_health], w0
        ld   r0, [hero_timer]
        sub  r0, #1
        st   [hero_timer], r0
        jne  @act
        ld   r0, [hero_mode]
        add  r0, #1
        and  r0, #3
        st   [hero_mode], r0
        ext  w1, r0
        addw w1, #hero_frames
        ld   r1, [w1]
        st   [hero_timer], r1
        mov  r1, #HERO_SPEED
        cmp  r0, #HERO_CHASE
        jeq  @speed
        mov  r1, #0
@speed: st   [w2+FOE_SPEED], r1
        cmp  r0, #HERO_WINDUP
        jeq  @windup
        cmp  r0, #HERO_DASH
        jeq  @aim
        cmp  r0, #HERO_REST
        jne  @act
        call send_ring
        jmp  @act
@windup:
        effect SOUND_WINDUP
        jmp  @act
@aim:   ld   r0, [slime_x + 1]
        ld   r1, [w2+FOE_X + 1]
        sub  r0, r1
        ld   r1, [slime_y + 1]
        ld   r2, [w2+FOE_Y + 1]
        sub  r1, r2
        call aim
        stw  [hero_dash], w0
        effect SOUND_DASH

@act:   ld   r0, [hero_mode]
        cmp  r0, #HERO_WINDUP
        jne  @dash
        ld   r0, [hero_timer]
        test r0, #4
        jeq  @done
        mov  r0, #BIG_FLASH
        st   [w2+FOE_FLASH], r0
        jmp  @done
@dash:  cmp  r0, #HERO_DASH
        jne  @done
        ldw  w1, [hero_dash]
        exts w0, r2
        shlw w0, #3                   ; about 2 pixels per frame
        ldw  w3, [w2+FOE_X]
        addw w3, w0
        stw  [w2+FOE_X], w3
        exts w0, r3
        shlw w0, #3
        ldw  w3, [w2+FOE_Y]
        addw w3, w0
        stw  [w2+FOE_Y], w3
@done:  popw w3
        ret

; Eight waves, or sixteen once the Hero is at half health. In: w2 = the Hero.
send_ring:
        pushw w3
        ld   r0, [ring_turn]          ; every other ring starts between the last one's gaps
        xor  r0, #4
        st   [ring_turn], r0
        mov  r6, r0
        mov  r7, #8
        ld   r0, [boss_unit]
        mov  r1, #16
        mul  w0, r0, r1
        ldw  w1, [boss_health]
        cmpw w1, w0
        jgtu @wave
        mov  r7, #4
@wave:  mov  r0, r6
        mov  r1, #63
        call circle_place
        ld   r2, [w2+FOE_X + 1]
        ld   r3, [w2+FOE_Y + 1]
        call add_wave
        add  r6, r7
        cmp  r6, #64
        jltu @wave
        effect SOUND_RING
        popw w3
        ret
