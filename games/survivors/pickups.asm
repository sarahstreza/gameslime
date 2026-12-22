; What lies on the ground: gems, which are experience, and a few better things.

PICKUP_X     = 0                      ; its middle, in pixels
PICKUP_Y     = 1
PICKUP_KIND  = 2                      ; 0 if there is none
PICKUP_VALUE = 3                      ; experience in a gem
PICKUP_PULL  = 4                      ; 1 once it is on its way to the slime
PICKUP_SIZE  = 8

GEM          = 1
SNACK        = 2
MAGNET       = 3
CHEST        = 4

FIRST_XP     = 5                      ; experience for level 2. show_cards adds more for each level after
SNACK_HEALTH = 30
PULL_SPEED   = 3

        .var pickups, PICKUPS * PICKUP_SIZE
        .var next_pickup, 2           ; where to start looking for room
        .var pull_radius, 1

pull_radii: .byte 16, 24, 32, 42, 52, 66 ; for each level of Sticky

; Leave something on the ground. If there is no room, a gem is added to one that is there, and
; anything else takes a gem's place.
; In: r0 = kind, r1 = value, r2 = x, r3 = y.
drop_pickup:
        pushw w2
        pushw w3
        mov  r6, #PICKUPS
        ldw  w2, [next_pickup]
@look:  call @step
        ld   r7, [w2+PICKUP_KIND]
        test r7, r7
        jeq  @put
        sub  r6, #1
        jne  @look
@gem:   call @step
        ld   r7, [w2+PICKUP_KIND]
        cmp  r7, #GEM
        jne  @gem
        cmp  r0, #GEM
        jne  @put
        ld   r2, [w2+PICKUP_VALUE]
        add  r1, r2
        jgeu @value
        mov  r1, #255
@value: st   [w2+PICKUP_VALUE], r1
        jmp  @show
@put:   stw  [w2+PICKUP_X], w1
        st   [w2+PICKUP_KIND], r0
        st   [w2+PICKUP_VALUE], r1
        mov  r1, #0
        st   [w2+PICKUP_PULL], r1
@show:  stw  [next_pickup], w2
        call show_pickup
        popw w3
        popw w2
        ret

@step:  addw w2, #PICKUP_SIZE
        cmpw w2, #pickups + PICKUPS * PICKUP_SIZE
        jltu @inside
        movw w2, #pickups             ; also the first time, when next_pickup is 0
@inside:
        cmpw w2, #pickups
        jgeu @stepped
        movw w2, #pickups
@stepped:
        ret

; Set the image of a pickup's sprite. In: w2 = the pickup.
show_pickup:
        pushw w3
        movw w3, w2                   ; both take 8 bytes
        subw w3, #pickups
        addw w3, #sprites + PICKUP_SPRITE * 8
        mov  r2, #SPRITE_ON | SPRITE_8X8
        ld   r0, [w2+PICKUP_KIND]
        cmp  r0, #GEM
        jeq  @gem
        movw w0, #PICKUP_IMAGES + 3 * 64
        ld   r3, [w2+PICKUP_KIND]
        cmp  r3, #SNACK
        jeq  @show
        movw w0, #PICKUP_IMAGES + 4 * 64
        cmp  r3, #MAGNET
        jeq  @show
        movw w0, #CHEST_IMAGE
        mov  r2, #SPRITE_ON | SPRITE_16X16
        jmp  @show
@gem:   ld   r3, [w2+PICKUP_VALUE]
        movw w0, #PICKUP_IMAGES
        cmp  r3, #5
        jltu @show
        movw w0, #PICKUP_IMAGES + 64
        cmp  r3, #20
        jltu @show
        movw w0, #PICKUP_IMAGES + 2 * 64
@show:  stw  [w3+SPRITE_IMAGE], w0
        st   [w3+SPRITE_ATTR], r2
        popw w3
        ret

run_pickups:
        pushw w2
        pushw w3
        ld   r0, [levels + STICKY]
        ext  w0, r0
        addw w0, #pull_radii
        ld   r0, [w0]
        st   [pull_radius], r0
        movw w2, #pickups
        movw w3, #sprites + PICKUP_SPRITE * 8
@pickup:
        ld   r0, [w2+PICKUP_KIND]
        test r0, r0
        jeq  @next
        ld   r0, [slime_x + 1]
        ld   r2, [w2+PICKUP_X]
        sub  r0, r2                   ; pixels to the slime
        ld   r1, [slime_y + 1]
        ld   r2, [w2+PICKUP_Y]
        sub  r1, r2
        ld   r2, [w2+PICKUP_PULL]
        test r2, r2
        jne  @pull
        ld   r2, [w2+PICKUP_KIND]
        cmp  r2, #GEM
        mov  r2, #12                  ; only gems are pulled from further away
        jne  @near
        ld   r2, [pull_radius]
@near:  mov  r3, r2
        shl  r3, #1
        add  r0, r2
        cmp  r0, r3
        jgtu @show
        add  r1, r2
        cmp  r1, r3
        jgtu @show
        mov  r0, #1
        st   [w2+PICKUP_PULL], r0
        jmp  @show

@pull:  mov  r2, r0
        add  r2, #6
        cmp  r2, #12
        jgtu @fly
        mov  r2, r1
        add  r2, #6
        cmp  r2, #12
        jgtu @fly
        call take_pickup
        jmp  @next
@fly:   call clamp_step
        ld   r2, [w2+PICKUP_X]
        add  r2, r0
        st   [w2+PICKUP_X], r2
        mov  r0, r1
        call clamp_step
        ld   r2, [w2+PICKUP_Y]
        add  r2, r0
        st   [w2+PICKUP_Y], r2

@show:  mov  r3, #4                   ; half its size
        ld   r0, [w2+PICKUP_KIND]
        cmp  r0, #CHEST
        jne  @place
        mov  r3, #8
@place: ld   r0, [w2+PICKUP_X]
        ld   r1, [camera_x]
        sub  r0, r1
        sub  r0, r3
        st   [w3+SPRITE_X], r0
        ld   r0, [w2+PICKUP_Y]
        ld   r1, [camera_y]
        sub  r0, r1
        sub  r0, r3
        st   [w3+SPRITE_Y], r0
@next:  addw w2, #PICKUP_SIZE
        addw w3, #8
        cmpw w2, #pickups + PICKUPS * PICKUP_SIZE
        jne  @pickup
        popw w3
        popw w2
        ret

; In: r0 = pixels to go, signed. Out: r0 = pixels to go now. Keeps r1.
clamp_step:
        cmp  r0, #PULL_SPEED
        jles @low
        mov  r0, #PULL_SPEED
        ret
@low:   cmp  r0, #-PULL_SPEED
        jges @done
        mov  r0, #-PULL_SPEED
@done:  ret

; In: w2 = a pickup that has reached the slime, w3 = its sprite.
take_pickup:
        ld   r1, [w2+PICKUP_KIND]
        mov  r0, #0
        st   [w2+PICKUP_KIND], r0
        st   [w3+SPRITE_ATTR], r0
        cmp  r1, #SNACK
        jeq  @snack
        cmp  r1, #MAGNET
        jeq  @magnet
        cmp  r1, #CHEST
        jeq  @chest
        ld   r2, [w2+PICKUP_VALUE]
        ext  w1, r2
        ldw  w0, [xp]
        addw w0, w1
        stw  [xp], w0
        effect SOUND_GEM
        ret
@snack: effect SOUND_SNACK
        mov  r0, #SNACK_HEALTH
        jmp  heal
@chest: ld   r0, [treasures]
        add  r0, #1
        st   [treasures], r0
        ret
@magnet:
        effect SOUND_SNACK
        movw w0, #pickups
        mov  r3, #1
@gem:   ld   r2, [w0+PICKUP_KIND]
        cmp  r2, #GEM
        jne  @other
        st   [w0+PICKUP_PULL], r3
@other: addw w0, #PICKUP_SIZE
        cmpw w0, #pickups + PICKUPS * PICKUP_SIZE
        jne  @gem
        ret
