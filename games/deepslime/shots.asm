; The slime's weapons. Upgrades add up: with Frost, every spit freezes.

SHOTS        = 6
SHOT_KIND    = 0                      ; the bits below; 0 is a free place
SHOT_LIFE    = 1                      ; frames left
SHOT_X       = 2
SHOT_Y       = 4
SHOT_VX      = 6
SHOT_VY      = 8
SHOT_SIZE    = 10

SHOT_SPIT    = 1                      ; also in the `hits` of blocks
SHOT_CHARGED = 2
SHOT_FROST   = 4
SHOT_BOMB    = 8
SHOT_ANY     = 15

SPIT_SPEED   = 192
SHORT_LIFE   = 9                      ; frames, about 3 blocks
LONG_LIFE    = 44                     ; across the screen
BOMB_LIFE    = 90
BOMB_SPEED   = 120
CHARGE_FRAMES = 36
SPIT_WAIT    = 7                      ; frames between shots

        .var shots, SHOTS * SHOT_SIZE
        .var weapon, 1                ; 0 spit, 1 bombs
        .var charge, 1                ; frames that B has been held
        .var shot_wait, 1

hero_shoots:
        count_down shot_wait
        ld   r0, [pad_pressed]
        test r0, #PAD_X
        jeq  @weapon
        has  ACID_BOMBS
        jeq  @weapon
        ld   r0, [bombs]
        test r0, r0
        jeq  @none
        ld   r0, [weapon]
        xor  r0, #1
        st   [weapon], r0
        effect SOUND_TICK
        jmp  @weapon
@none:  effect SOUND_CLINK
@weapon:
        ld   r0, [hero_mode]
        cmp  r0, #HERO_SQUISHED
        jeq  @lose_charge
        ld   r0, [weapon]
        test r0, r0
        jne  @bomb
        ld   r0, [pad_pressed]
        test r0, #PAD_B
        jeq  @hold
        mov  r0, #SHOT_SPIT
        jmp  fire
@hold:  ld   r0, [pad_held]
        test r0, #PAD_B
        jeq  @release
        has  CHARGE_SPIT
        jeq  @done
        ld   r0, [charge]
        cmp  r0, #CHARGE_FRAMES
        jeq  @done
        add  r0, #1
        st   [charge], r0
        cmp  r0, #CHARGE_FRAMES
        jne  @done
        effect SOUND_CHARGED
@done:  ret
@release:
        ld   r0, [charge]
        cmp  r0, #CHARGE_FRAMES
        jne  @lose_charge
        mov  r0, #SHOT_SPIT | SHOT_CHARGED
        call fire
@lose_charge:
        mov  r0, #0
        st   [charge], r0
        ret
@bomb:  ld   r0, [pad_pressed]
        test r0, #PAD_B
        jeq  @lose_charge
        mov  r0, #SHOT_BOMB
        jmp  fire

; In: r0 = kind, without SHOT_FROST.
fire:   pushw w2
        pushw w3
        mov  r7, r0
        ld   r0, [shot_wait]
        test r0, r0
        jne  @done
        movw w2, #shots
@place: ld   r0, [w2]
        test r0, r0
        jeq  @free
        addw w2, #SHOT_SIZE
        cmpw w2, #shots + SHOTS * SHOT_SIZE
        jne  @place
        jmp  @done
@free:  mov  r0, #SPIT_WAIT
        st   [shot_wait], r0
        test r7, #SHOT_BOMB
        jne  @throw

        has  FROST_SPIT
        jeq  @range
        or   r7, #SHOT_FROST
@range: mov  r6, #SHORT_LIFE
        has  LONG_SPIT
        jeq  @aim
        mov  r6, #LONG_LIFE
@aim:   effect SOUND_SPIT
        ld   r0, [pad_held]
        test r0, #PAD_UP
        jne  @up
        test r0, #PAD_DOWN
        jeq  @ahead
        ld   r0, [air_frames]
        test r0, r0
        jeq  @ahead
        movw w0, #0
        movw w1, #SPIT_SPEED
        jmp  @shoot
@up:    movw w0, #0
        movw w1, #-SPIT_SPEED
        jmp  @shoot
@ahead: movw w0, #SPIT_SPEED
        movw w1, #0
        jmp  @side

@throw: ld   r0, [bombs]
        sub  r0, #1
        st   [bombs], r0
        jne  @lobbed
        st   [weapon], r0             ; that was the last, so go back to spit
@lobbed:
        effect SOUND_SPIT
        mov  r6, #BOMB_LIFE
        ld   r0, [pad_held]
        test r0, #PAD_UP
        jne  @lob
        movw w0, #BOMB_SPEED
        movw w1, #-90
@side:  pushw w1
        ld   r2, [hero + BODY_LEFT]
        test r2, r2
        jeq  @right
        movw w1, #0
        subw w1, w0
        movw w0, w1
@right: popw w1
        jmp  @shoot
@lob:   movw w0, #0
        movw w1, #-230
@shoot: stw  [w2+SHOT_VX], w0
        stw  [w2+SHOT_VY], w1
        st   [w2+SHOT_KIND], r7
        st   [w2+SHOT_LIFE], r6
        shlw w0, #1                   ; start 6 pixels out, but not past a thin wall
        ldw  w1, [hero + BODY_X]
        addw w0, w1
        stw  [w2+SHOT_X], w0
        ldw  w0, [hero + BODY_Y]
        subw w0, #6 * PIXEL
        stw  [w2+SHOT_Y], w0
@done:  popw w3
        popw w2
        ret

run_shots:
        pushw w2
        movw w2, #shots
@shot:  ld   r0, [w2]
        test r0, r0
        jeq  @next
        call run_shot
@next:  addw w2, #SHOT_SIZE
        cmpw w2, #shots + SHOTS * SHOT_SIZE
        jne  @shot
        popw w2
        ret

; In: w2 = the shot.
run_shot:
        ld   r0, [w2+SHOT_LIFE]
        sub  r0, #1
        st   [w2+SHOT_LIFE], r0
        jeq  @spent
        ld   r0, [w2+SHOT_KIND]
        test r0, #SHOT_BOMB
        jeq  @move
        ldw  w0, [w2+SHOT_VY]
        addw w0, #GRAVITY
        stw  [w2+SHOT_VY], w0
@move:  ldw  w0, [w2+SHOT_X]
        ldw  w1, [w2+SHOT_VX]
        addw w0, w1
        stw  [w2+SHOT_X], w0
        ldw  w0, [w2+SHOT_Y]
        ldw  w1, [w2+SHOT_VY]
        addw w0, w1
        stw  [w2+SHOT_Y], w0

        mov  r0, #3
        ld   r1, [w2+SHOT_KIND]
        test r1, #SHOT_CHARGED
        jeq  @hit
        mov  r0, #6
@hit:   call hit_bodies
        jne  @spent
        ldw  w0, [w2+SHOT_X]
        sarw w0, #6
        ldw  w1, [w2+SHOT_Y]
        sarw w1, #6
        call block_at
        ld   r0, [w2+SHOT_KIND]
        test r0, #SHOT_BOMB
        jne  @wall                    ; bombs change blocks by exploding
        call hit_block                ; keeps nothing, so find the block again
        jne  @spent
@wall:  ldw  w0, [w2+SHOT_X]
        sarw w0, #6
        ldw  w1, [w2+SHOT_Y]
        sarw w1, #6
        call traits_at
        test r0, #SOLID
        jne  @spent
        ret
@spent: ld   r0, [w2+SHOT_KIND]
        test r0, #SHOT_BOMB
        jne  explode
        mov  r0, #0
        st   [w2+SHOT_KIND], r0
        ldw  w0, [w2+SHOT_X]
        ldw  w1, [w2+SHOT_Y]
        pushw w2
        movw w2, #0
        call add_puff
        popw w2
        ret

; A bomb changes the nine blocks around it, and hurts what is near. In: w2 = the shot.
explode:
        pushw w3
        effect SOUND_BOOM
        mov  r0, #10
        st   [shake], r0
        mov  r0, #16
        call hit_bodies
        movw w3, #blast
@block: ld   r0, [w3]
        exts w0, r0
        ldw  w1, [w2+SHOT_X]
        sarw w1, #6
        addw w0, w1
        pushw w0
        ld   r0, [w3+1]
        exts w0, r0
        ldw  w1, [w2+SHOT_Y]
        sarw w1, #6
        addw w1, w0
        popw w0
        call block_at
        mov  r0, #SHOT_BOMB
        call hit_block
        addw w3, #2
        cmpw w3, #blast + 9 * 2
        jne  @block
        ldw  w0, [w2+SHOT_X]
        ldw  w1, [w2+SHOT_Y]
        addw w1, #6 * PIXEL
        call burst
        mov  r0, #0
        st   [w2+SHOT_KIND], r0
        popw w3
        ret
blast:  .byte 0, 0,  -8, 0,  8, 0,  0, -8,  0, 8,  -8, -8,  8, -8,  -8, 8,  8, 8

        .var hit_x, 2                 ; for hit_bodies, in pixels
        .var hit_y, 2
        .var hit_reach, 1
        .var hit_any, 1

; Hurt what a shot touches: one body, or all of them for a bomb.
; In: w2 = the shot, r0 = its reach in pixels. Out: Z=0 if it hit something.
hit_bodies:
        pushw w3
        st   [hit_reach], r0
        mov  r0, #0
        st   [hit_any], r0
        ldw  w0, [w2+SHOT_X]
        sarw w0, #6
        stw  [hit_x], w0
        ldw  w0, [w2+SHOT_Y]
        sarw w0, #6
        stw  [hit_y], w0
        movw w3, #bodies
@body:  ld   r0, [w3]
        test r0, r0
        jeq  @next
        call type_entry
        ld   r1, [w0+TYPE_TRAITS]
        test r1, #TARGET
        jeq  @next
        ldw  w0, [w3+BODY_X]          ; sideways: |x - x| < half + reach
        sarw w0, #6
        ldw  w1, [hit_x]
        subw w0, w1
        ld   r2, [w3+BODY_HALF]
        ld   r3, [hit_reach]
        add  r2, r3
        ext  w1, r2
        addw w0, w1
        shlw w1, #1
        cmpw w0, w1                   ; unsigned, so this checks both ends
        jgtu @next
        ldw  w0, [w3+BODY_Y]          ; up and down: -reach < bottom - y < height + reach
        sarw w0, #6
        ldw  w1, [hit_y]
        subw w0, w1
        ld   r2, [hit_reach]
        ext  w1, r2
        addw w0, w1
        ld   r2, [hit_reach]
        shl  r2, #1
        ld   r3, [w3+BODY_HEIGHT]
        add  r2, r3
        ext  w1, r2
        cmpw w0, w1
        jgtu @next
        mov  r0, #1
        st   [hit_any], r0
        ld   r1, [w2+SHOT_KIND]
        test r1, #SHOT_BOMB
        jne  @bomb
        test r1, #SHOT_CHARGED
        jeq  @hurt
        mov  r0, #4
@hurt:  call hurt_body
        jmp  @done
@bomb:  mov  r0, #3                   ; twice for a direct hit: once as it lands, once as it bursts
        call hurt_body
@next:  addw w3, #BODY_SIZE
        cmpw w3, #bodies + BODIES * BODY_SIZE
        jne  @body
@done:  ld   r0, [hit_any]
        test r0, r0
        popw w3
        ret

FROZEN_FRAMES = 250

; In: w3 = the body, r0 = damage, r1 = kind of shot.
hurt_body:
        pushw w2
        movw w2, w0
        ld   r0, [w3+BODY_ARMOR]
        test r0, r0
        jne  @clink
        ld   r0, [w3+BODY_TYPE]
        cmp  r0, #FIRST_BOSS
        jltu @hurt
        ld   r0, [arena]
        cmp  r0, #2
        jne  @clink
@hurt:  ld   r0, [w3+BODY_HEALTH]
        sub  r0, r4
        jleu @dead
        st   [w3+BODY_HEALTH], r0
        effect SOUND_HIT
        mov  r0, #6
        st   [w3+BODY_FLASH], r0
        test r5, #SHOT_FROST
        jeq  @done
        ld   r0, [w3+BODY_TYPE]
        call type_entry
        ld   r1, [w0+TYPE_TRAITS]
        test r1, #FREEZES
        jeq  @done
        mov  r0, #FROZEN_FRAMES
        st   [w3+BODY_FROZEN], r0
        effect SOUND_FREEZE
@done:  popw w2
        ret
@dead:  callf body_dies
        popw w2
        ret
@clink: effect SOUND_CLINK
        popw w2
        ret

draw_shots:
        pushw w2
        pushw w3
        movw w3, #shots
@shot:  ld   r0, [w3]
        test r0, r0
        jeq  @next
        mov  r1, #4                   ; its image
        test r0, #SHOT_BOMB
        jne  @image
        mov  r1, #0
        test r0, #SHOT_FROST
        jeq  @charged
        add  r1, #1
@charged:
        test r0, #SHOT_CHARGED
        jeq  @image
        add  r1, #2
@image: ext  w2, r1
        shlw w2, #6
        addw w2, #SMALL_IMAGES
        ldw  w0, [w3+SHOT_X]
        sarw w0, #6
        subw w0, #4
        ldw  w1, [w3+SHOT_Y]
        sarw w1, #6
        subw w1, #4
        pushw w3
        movw w3, #SPRITE_8X8
        call put_sprite
        popw w3
@next:  addw w3, #SHOT_SIZE
        cmpw w3, #shots + SHOTS * SHOT_SIZE
        jne  @shot
        popw w3
        popw w2
        ret
