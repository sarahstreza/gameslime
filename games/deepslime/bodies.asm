; How things move and collide, and the sprites, puffs and camera that show them.

; ---- Bodies. The hero and everything in `bodies` have these fields.

BODY_TYPE    = 0                      ; 0 is a free place
BODY_STATE   = 1
BODY_X       = 2                      ; the middle
BODY_Y       = 4                      ; the bottom edge
BODY_VX      = 6
BODY_VY      = 8
BODY_HALF    = 10                     ; half the width, in pixels
BODY_HEIGHT  = 11
BODY_HITS    = 12                     ; what it ran into on its last move
BODY_TIMER   = 13
BODY_HEALTH  = 14
BODY_FLASH   = 15                     ; frames left to show it white
BODY_FROZEN  = 16                     ; frames left in ice
BODY_LEFT    = 17                     ; 1 if it faces left
BODY_COUNT   = 18
BODY_ITEM    = 19                     ; the item's flag
BODY_HOME_X  = 20
BODY_HOME_Y  = 22
BODY_ARMOR   = 24                     ; 1 while shots bounce off
BODY_SIZE    = 26

BODIES       = 24

HIT_LEFT     = 1
HIT_RIGHT    = 2
HIT_FLOOR    = 4
HIT_CEILING  = 8

        .var bodies, BODIES * BODY_SIZE
        .var foot_y, 2                ; for floor_at
        .var floor_traits, 1

; Move a body by its speed and stop it at blocks. Sets BODY_HITS. In: w3 = the body.
move_body:
        pushw w2
        mov  r0, #0
        st   [w3+BODY_HITS], r0

        ldw  w0, [w3+BODY_VX]
        cmpw w0, #0
        jeq  @down
        jlts @left
        ldw  w1, [w3+BODY_X]
        addw w1, w0
        stw  [w3+BODY_X], w1
        movw w2, w1
        sarw w2, #6
        ld   r0, [w3+BODY_HALF]
        ext  w0, r0
        addw w2, w0
        subw w2, #1                   ; w2 = its rightmost column of pixels
        movw w0, w2
        call wall_at
        jeq  @down
        and  r4, #$F8                 ; back to just left of the block
        ld   r0, [w3+BODY_HALF]
        ext  w0, r0
        subw w2, w0
        mov  r0, #HIT_RIGHT
        jmp  @stop
@left:  ldw  w1, [w3+BODY_X]
        addw w1, w0
        stw  [w3+BODY_X], w1
        movw w2, w1
        sarw w2, #6
        ld   r0, [w3+BODY_HALF]
        ext  w0, r0
        subw w2, w0
        movw w0, w2
        call wall_at
        jeq  @down
        or   r4, #7
        ld   r0, [w3+BODY_HALF]
        ext  w0, r0
        addw w2, w0
        addw w2, #1
        mov  r0, #HIT_LEFT
@stop:  st   [w3+BODY_HITS], r0
        shlw w2, #6
        stw  [w3+BODY_X], w2
        movw w0, #0
        stw  [w3+BODY_VX], w0

@down:  ldw  w0, [w3+BODY_VY]
        ldw  w1, [w3+BODY_Y]
        movw w2, w1
        sarw w2, #6                   ; w2 = where its feet were
        addw w1, w0
        stw  [w3+BODY_Y], w1
        sarw w1, #6
        cmpw w0, #0
        jlts @up
        stw  [foot_y], w1
        and  r2, #$F8                 ; the top of the block its feet are in
        mov  r0, #SOLID
        cmpw w2, w1
        jgts @fall
        mov  r0, #SOLID | ONE_WAY     ; its feet were above that, so platforms count
@fall:  st   [floor_traits], r0
        movw w2, w1
        call floor_under
        jeq  @done
        shlw w2, #6
        stw  [w3+BODY_Y], w2
        mov  r1, #HIT_FLOOR
        jmp  @land
@up:    movw w2, w1
        ld   r0, [w3+BODY_HEIGHT]
        ext  w0, r0
        subw w2, w0
        stw  [foot_y], w2             ; really its head
        mov  r0, #SOLID
        st   [floor_traits], r0
        call floor_under
        jeq  @done
        or   r4, #7
        ld   r0, [w3+BODY_HEIGHT]
        ext  w0, r0
        addw w2, w0
        addw w2, #1
        shlw w2, #6
        stw  [w3+BODY_Y], w2
        mov  r1, #HIT_CEILING
@land:  ld   r0, [w3+BODY_HITS]
        or   r0, r1
        st   [w3+BODY_HITS], r0
        movw w0, #0
        stw  [w3+BODY_VY], w0
@done:  popw w2
        ret

; Is any block at foot_y, across the body's width, one of floor_traits?
; In: w3 = the body. Out: Z=0 if so.
floor_under:
        pushw w2
        ldw  w2, [w3+BODY_X]
        sarw w2, #6
        movw w0, w2
        call floor_at
        jne  @done
        ld   r0, [w3+BODY_HALF]
        ext  w0, r0
        subw w2, w0
        movw w0, w2
        call floor_at
        jne  @done
        ld   r0, [w3+BODY_HALF]
        shl  r0, #1
        sub  r0, #1
        ext  w0, r0
        addw w0, w2
        call floor_at
@done:  popw w2
        ret

; In: w0 = x in pixels. Out: Z=0 if the block there at foot_y is one of floor_traits.
floor_at:
        ldw  w1, [foot_y]
        call traits_at
        ld   r1, [floor_traits]
        test r0, r1
        ret

; Is there a solid block beside a body? In: w3 = the body, w0 = x in pixels. Out: Z=0 if so.
wall_at:
        pushw w2
        movw w2, w0
        ldw  w1, [w3+BODY_Y]
        sarw w1, #6
        subw w1, #1
        call traits_at
        test r0, #SOLID
        jne  @done
        ldw  w1, [w3+BODY_Y]
        sarw w1, #6
        ld   r0, [w3+BODY_HEIGHT]
        shr  r0, #1
        ext  w0, r0
        subw w1, w0
        movw w0, w2
        call traits_at
        test r0, #SOLID
        jne  @done
        ldw  w1, [w3+BODY_Y]
        sarw w1, #6
        ld   r0, [w3+BODY_HEIGHT]
        ext  w0, r0
        subw w1, w0
        movw w0, w2
        call traits_at
        test r0, #SOLID
@done:  popw w2
        ret

; Pull a body down. In: w3 = the body.
fall:   ldw  w0, [w3+BODY_VY]
        addw w0, #GRAVITY
        cmpw w0, #FALL_SPEED
        jles @set
        movw w0, #FALL_SPEED
@set:   stw  [w3+BODY_VY], w0
        ret

        .var new_x, 2                 ; for add_body and add_puff
        .var new_y, 2

; Put a new body at new_x and new_y. In: r0 = its type. Out: w0 = the body, or 0 if there is no room.
add_body:
        pushw w2
        pushw w3
        mov  r6, r0
        movw w2, #bodies
@place: ld   r0, [w2]
        test r0, r0
        jeq  @free
        addw w2, #BODY_SIZE
        cmpw w2, #bodies + BODIES * BODY_SIZE
        jne  @place
        movw w0, #0
        jmp  @done
@free:  movw w0, w2
        mov  r2, #0
        mov  r3, #BODY_SIZE
@clear: st   [w0], r2
        addw w0, #1
        sub  r3, #1
        jne  @clear
        st   [w2+BODY_TYPE], r6
        ldw  w0, [new_x]
        stw  [w2+BODY_X], w0
        stw  [w2+BODY_HOME_X], w0
        ldw  w0, [new_y]
        stw  [w2+BODY_Y], w0
        stw  [w2+BODY_HOME_Y], w0
        mov  r0, r6
        call type_entry
        ld   r2, [w0+TYPE_HALF]
        st   [w2+BODY_HALF], r2
        ld   r2, [w0+TYPE_HEIGHT]
        st   [w2+BODY_HEIGHT], r2
        ld   r2, [w0+TYPE_HEALTH]
        st   [w2+BODY_HEALTH], r2
        movw w0, w2
@done:  popw w3
        popw w2
        ret

; ---- Types of body

CRAWLER      = 1                      ; the order of `types`
FLITTER      = 2
SPITTER      = 3
HOPPER       = 4
DRONE        = 5
GLOB         = 6                      ; what the others shoot
BOLT         = 7
MORE_ENERGY  = 8                      ; what they leave behind
MORE_BOMBS   = 9
ITEM         = 10
STATION      = 11
SNAIL        = 12
EEL          = 13
MISTAKE      = 14
HALF_MISTAKE = 15
MISTAKE_DROP = 16
FIRST_BOSS   = SNAIL
ITEM_2       = 17                     ; these two are only in a room's text
START_PLACE  = 18

TARGET       = 1                      ; traits: shots hit it
FREEZES      = 2

TYPE_HALF    = 0
TYPE_HEIGHT  = 1
TYPE_HEALTH  = 2
TYPE_DAMAGE  = 3
TYPE_TRAITS  = 4
TYPE_IMAGE   = 6

        .macro type half, height, health, damage, traits, image
        .byte \half, \height, \health, \damage, \traits, 0
        .word \image
        .endm

types:  type 0, 0, 0, 0, 0, 0
        type 6, 7, 3, 8, TARGET | FREEZES, ENEMY_IMAGES
        type 5, 10, 2, 8, TARGET | FREEZES, ENEMY_IMAGES + 2 * 256
        type 6, 13, 5, 10, TARGET | FREEZES, ENEMY_IMAGES + 4 * 256
        type 6, 10, 6, 12, TARGET | FREEZES, ENEMY_IMAGES + 6 * 256
        type 6, 11, 6, 10, TARGET | FREEZES, ENEMY_IMAGES + 8 * 256
        type 2, 5, 1, 8, 0, SMALL_IMAGES + 5 * 64
        type 3, 4, 1, 10, 0, SMALL_IMAGES + 6 * 64
        type 4, 8, 1, 0, 0, SMALL_IMAGES + 7 * 64
        type 4, 8, 1, 0, 0, SMALL_IMAGES + 8 * 64
        type 7, 15, 1, 0, 0, ITEM_IMAGES
        type 6, 16, 1, 0, 0, STATION_IMAGES
        type 12, 24, 30, 12, TARGET, SNAIL_IMAGES
        type 7, 14, 32, 14, TARGET, EEL_IMAGES
        type 13, 25, 48, 16, TARGET, MISTAKE_IMAGES
        type 8, 16, 18, 14, TARGET, MISTAKE_IMAGES + 2 * 1024
        type 5, 10, 6, 10, TARGET, DROP_IMAGES

; In: r0 = type. Out: w0 = its entry in `types`.
type_entry:
        ext  w0, r0
        shlw w0, #3
        addw w0, #types
        ret

; ---- Sprites. They are listed here, and copied to the sprite table in vertical blank.

SPRITES      = 112
        .var sprites, SPRITES * 8
        .var next_sprite, 2
        .var sprite_layer, 1          ; SPRITE_LAYER2 except for what is behind the walls

clear_sprites:
        fill_bytes 0, SPRITES * 8, to=ram(sprites)
        movw w0, #sprites
        stw  [next_sprite], w0
        mov  r0, #SPRITE_LAYER2
        st   [sprite_layer], r0
        ret

; Earlier sprites are drawn underneath. The attributes say only the size and flips.
; In: w0 = x and w1 = y of the top left in pixels, w2 = image, r6 = attributes, r7 = color offset.
put_sprite:
        pushw w2
        ldw  w2, [camera_x]
        subw w0, w2
        cmpw w0, #128
        jges @done
        cmpw w0, #-32
        jles @done
        ldw  w2, [camera_y]
        subw w1, w2
        cmpw w1, #128
        jges @done
        cmpw w1, #-32
        jles @done
        ldw  w2, [next_sprite]
        cmpw w2, #sprites + SPRITES * 8
        jeq  @done
        st   [w2+SPRITE_X], r0
        st   [w2+SPRITE_Y], r2
        mov  r0, r6
        or   r0, #SPRITE_ON
        ld   r1, [sprite_layer]
        or   r0, r1
        st   [w2+SPRITE_ATTR], r0
        st   [w2+SPRITE_COLOR], r7
        popw w0                       ; the image
        stw  [w2+SPRITE_IMAGE], w0
        pushw w0
        addw w2, #8
        stw  [next_sprite], w2
@done:  popw w2
        ret

; ---- Puffs of smoke, which only show that something happened

PUFFS        = 20
PUFF_LIFE    = 0                      ; 0 is a free place
PUFF_X       = 1
PUFF_Y       = 3
PUFF_VX      = 5                      ; 1 byte each
PUFF_VY      = 6
PUFF_SIZE    = 7

        .var puffs, PUFFS * PUFF_SIZE
        .var last_puff, 1

; In: w0 = x, w1 = y, r4 = sideways speed, r5 = speed down.
add_puff:
        pushw w3
        pushw w0
        ld   r0, [last_puff]
        add  r0, #1
        cmp  r0, #PUFFS
        jltu @place
        mov  r0, #0
@place: st   [last_puff], r0
        mov  r1, #PUFF_SIZE
        mul  w3, r0, r1
        addw w3, #puffs
        popw w0
        stw  [w3+PUFF_X], w0
        stw  [w3+PUFF_Y], w1
        st   [w3+PUFF_VX], r4
        st   [w3+PUFF_VY], r5
        mov  r0, #18
        st   [w3+PUFF_LIFE], r0
        popw w3
        ret

; Six puffs flying apart. In: w0 = x, w1 = y of the bottom edge.
burst:  pushw w2
        pushw w3
        subw w1, #6 * PIXEL
        stw  [new_x], w0
        stw  [new_y], w1
        movw w3, #burst_speeds
@puff:  ldw  w2, [w3]
        ldw  w0, [new_x]
        ldw  w1, [new_y]
        call add_puff
        addw w3, #2
        cmpw w3, #burst_speeds + 6 * 2
        jne  @puff
        popw w3
        popw w2
        ret
burst_speeds: .byte -70, -30,  70, -30,  -40, -80,  40, -80,  -45, 30,  45, 30

run_puffs:
        pushw w3
        movw w3, #puffs
@puff:  ld   r0, [w3+PUFF_LIFE]
        test r0, r0
        jeq  @next
        sub  r0, #1
        st   [w3+PUFF_LIFE], r0
        ld   r0, [w3+PUFF_VX]
        exts w0, r0
        ldw  w1, [w3+PUFF_X]
        addw w0, w1
        stw  [w3+PUFF_X], w0
        ld   r0, [w3+PUFF_VY]
        exts w0, r0
        ldw  w1, [w3+PUFF_Y]
        addw w0, w1
        stw  [w3+PUFF_Y], w0
@next:  addw w3, #PUFF_SIZE
        cmpw w3, #puffs + PUFFS * PUFF_SIZE
        jne  @puff
        popw w3
        ret

draw_puffs:
        pushw w2
        pushw w3
        movw w3, #puffs
@puff:  ld   r0, [w3+PUFF_LIFE]
        test r0, r0
        jeq  @next
        movw w2, #SMALL_IMAGES + 10 * 64
        cmp  r0, #12
        jgeu @draw
        addw w2, #64
        cmp  r0, #6
        jgeu @draw
        addw w2, #64
@draw:  ldw  w0, [w3+PUFF_X]
        sarw w0, #6
        subw w0, #4
        ldw  w1, [w3+PUFF_Y]
        sarw w1, #6
        subw w1, #4
        pushw w3
        movw w3, #SPRITE_8X8
        call put_sprite
        popw w3
@next:  addw w3, #PUFF_SIZE
        cmpw w3, #puffs + PUFFS * PUFF_SIZE
        jne  @puff
        popw w3
        popw w2
        ret

; ---- Camera

        .var camera_x, 2              ; in pixels
        .var camera_y, 2
        .var camera_right, 2          ; as far as it can go
        .var camera_bottom, 2

CAMERA_SPEED = 4

; Out: w0 = x and w1 = y that the camera wants.
aim_camera:
        pushw w2
        ldw  w0, [hero + BODY_X]
        sarw w0, #6
        subw w0, #64
        jges @right
        movw w0, #0
@right: ldw  w2, [camera_right]
        cmpw w0, w2
        jles @down
        movw w0, w2
@down:  ldw  w1, [hero + BODY_Y]
        sarw w1, #6
        subw w1, #76
        jges @bottom
        movw w1, #0
@bottom:
        ldw  w2, [camera_bottom]
        cmpw w1, w2
        jles @done
        movw w1, w2
@done:  popw w2
        ret

; Go straight to the hero, for a new room.
center_camera:
        call aim_camera
        stw  [camera_x], w0
        stw  [camera_y], w1
        jmp  draw_window

move_camera:
        pushw w2
        call aim_camera
        ldw  w2, [camera_x]
        call approach
        stw  [camera_x], w2
        movw w0, w1
        ldw  w2, [camera_y]
        call approach
        stw  [camera_y], w2
        popw w2
        jmp  draw_edges

; Move w2 toward w0 by up to CAMERA_SPEED. Changes only w2, on purpose.
approach:
        pushw w0
        subw w0, w2
        cmpw w0, #CAMERA_SPEED
        jles @low
        movw w0, #CAMERA_SPEED
@low:   cmpw w0, #-CAMERA_SPEED
        jges @add
        movw w0, #-CAMERA_SPEED
@add:   addw w2, w0
        popw w0
        ret
