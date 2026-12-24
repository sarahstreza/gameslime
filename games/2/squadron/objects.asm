; Everything that flies: the ship, foes, shots and the pieces of what they hit.
;
; An object is a record of OB_SIZE bytes. Each kind of object has a pool of them, and each object has
; a sprite of its own. The pools are in the order of the sprites, so a later one is in front.
;
; Routines that work on an object take it in p7, and may change every register but p5 and p7. A new
; object is in p6.

OB_X       = 0                        ; the middle, in 16.16 fixed point
OB_Y       = 4
OB_VX      = 8                        ; how far it moves in each frame, the same way
OB_VY      = 12
OB_KIND    = 16                       ; 0 if there is nothing here. For a foe, its place in `foe_types`
OB_AGE     = 18                       ; frames
OB_ANGLE   = 20                       ; from here to OB_ALPHA as in a sprite
OB_SCALE_X = 22
OB_SCALE_Y = 24
OB_SHEAR   = 26
OB_ALPHA   = 28
OB_SPIN    = 30                       ; how far it turns in each frame
OB_LOOK    = 32                       ; its place in `looks`
OB_FLASH   = 34                       ; for how many frames it is white
OB_HEALTH  = 36
OB_BASE    = 38                       ; for the foe's own use
OB_STATE   = 40
OB_CLOCK   = 42
OB_GROW    = 44                       ; for effects: added to the scale and to the alpha
OB_FADE    = 46
OB_SIZE    = 48

; How many of each, from back to front.
STARS      = 48                       ; these are only sprites
PRIZES     = 4
SHOTS      = 48
FOES       = 24
SHIP_PARTS = 2
EFFECTS    = 160
GRAINS     = 128
OBJECTS    = PRIZES + SHOTS + FOES + SHIP_PARTS + EFFECTS + GRAINS
FIRST_SIGN = STARS + OBJECTS          ; the first sprite of the signs on the screen
SIGNS      = 14
SPRITES_USED = FIRST_SIGN + SIGNS

        .var objects, OBJECTS * OB_SIZE
prizes     = objects
shots      = prizes + PRIZES * OB_SIZE
foes       = shots + SHOTS * OB_SIZE
flame_part = foes + FOES * OB_SIZE
ship       = flame_part + OB_SIZE
effects    = ship + OB_SIZE
grains     = effects + EFFECTS * OB_SIZE
objects_end = grains + GRAINS * OB_SIZE

; The sprites of the next picture. They go to the sprite table all at once, between two pictures.
        .var table, SPRITES_USED * SPRITE_SIZE

; A pool: its first object, the end, and where to look for a free one.
POOL_END   = 4
POOL_NEXT  = 8
POOL_SIZE  = 12
        .var prize_pool, POOL_SIZE
        .var shot_pool, POOL_SIZE
        .var foe_pool, POOL_SIZE
        .var effect_pool, POOL_SIZE
        .var grain_pool, POOL_SIZE

pools:  .long prizes, shots, prizes
        .long shots, foes, shots
        .long foes, flame_part, foes
        .long effects, grains, effects
        .long grains, objects_end, grains

; Free every object.
clear_objects:
        copy_bytes pools, prize_pool, 5 * POOL_SIZE
        fill_bytes 0, objects, OBJECTS * OB_SIZE
        ret

; Set a field of the new object.
        .macro set field, value
        mov  r0, #\value
        stw  [p6 + \field], r0
        .endm
        .macro setp field, value
        movp p0, #\value
        stp  [p6 + \field], p0
        .endm

; Take the effect that is next in turn, even if the oldest ends early for it. There is always one, and
; a crowd of them takes no time to look through. In: p7 = where. Out: p6 = the effect.
claim_effect:
        movp p4, #effect_pool
        ldp  p6, [p4 + POOL_NEXT]
        ldp  p2, [p4 + POOL_END]
        jmp  take

; Take a free object from a pool. It starts where p7 is, and stands still.
; In: p4 = the pool, p7 = an object.
; Out: p6 = the new one, and Z is set if there is none.
claim:  ldp  p6, [p4 + POOL_NEXT]
        movp p3, p6
        ldp  p2, [p4 + POOL_END]
@try:   ldw  r0, [p6 + OB_KIND]
        test r0, r0
        jeq  @found
        addp p6, #OB_SIZE
        cmpp p6, p2
        jne  @more
        ldp  p6, [p4]
@more:  cmpp p6, p3
        jne  @try
        ret
@found:
; Use the object p6 of the pool p4, which ends at p2. The next in turn is the one after it.
take:   movp p0, p6
        addp p0, #OB_SIZE
        cmpp p0, p2
        jne  @keep
        ldp  p0, [p4]
@keep:  stp  [p4 + POOL_NEXT], p0
        ldp  p0, [p7 + OB_X]
        stp  [p6 + OB_X], p0
        ldp  p0, [p7 + OB_Y]
        stp  [p6 + OB_Y], p0
        movp p0, #0
        stp  [p6 + OB_VX], p0
        stp  [p6 + OB_VY], p0
        stp  [p6 + OB_ALPHA], p0      ; and the spin
        stp  [p6 + OB_LOOK], p0       ; and the flash
        stp  [p6 + OB_HEALTH], p0
        stp  [p6 + OB_STATE], p0
        stp  [p6 + OB_GROW], p0
        mov  r1, #256
        stp  [p6 + OB_ANGLE], p0      ; 0, and actual size
        stw  [p6 + OB_SCALE_Y], r1
        stw  [p6 + OB_SHEAR], r0
        stw  [p6 + OB_ALPHA], r1
        stw  [p6 + OB_AGE], r0
        mov  r0, #1
        stw  [p6 + OB_KIND], r0
        test r0, r0                   ; Z is 0
        ret

; Move everything, and free what is far from the screen.
move_objects:
        movp p7, #objects
@next:  ldw  r0, [p7 + OB_KIND]
        test r0, r0
        jeq  @done
        ldw  r0, [p7 + OB_AGE]
        add  r0, #1
        stw  [p7 + OB_AGE], r0
        ldw  r0, [p7 + OB_ANGLE]
        ldw  r1, [p7 + OB_SPIN]
        add  r0, r1
        stw  [p7 + OB_ANGLE], r0
        ldp  p0, [p7 + OB_X]
        ldp  p1, [p7 + OB_VX]
        addp p0, p1
        stp  [p7 + OB_X], p0
        add  r1, #100
        cmp  r1, #SCREEN_WIDTH + 200
        jgtu @gone
        ldp  p0, [p7 + OB_Y]
        ldp  p1, [p7 + OB_VY]
        addp p0, p1
        stp  [p7 + OB_Y], p0
        add  r1, #100
        cmp  r1, #SCREEN_HEIGHT + 200
        jleu @done
@gone:  mov  r0, #0
        stw  [p7 + OB_KIND], r0
@done:  addp p7, #OB_SIZE
        cmpp p7, #objects_end
        jne  @next
        ret

; ---- Drawing ----

LOOK_IMAGE   = 0
LOOK_WIDTH   = 4                      ; and the height
LOOK_MODE    = 8
LOOK_PALETTE = 10

; Make the sprite of every object.
draw_objects:
        movp p7, #objects
        movp p6, #table + STARS * SPRITE_SIZE
@next:  ldw  r0, [p7 + OB_KIND]
        test r0, r0
        jne  @draw
        stw  [p6 + SPRITE_MODE], r0
@done:  addp p6, #SPRITE_SIZE
        addp p7, #OB_SIZE
        cmpp p7, #objects_end
        jne  @next
        ret
@draw:  ldw  r0, [p7 + OB_LOOK]
        ext  p2, r0
        addp p2, #looks
        ldp  p0, [p2 + LOOK_IMAGE]
        stp  [p6 + SPRITE_IMAGE], p0
        ldp  p0, [p2 + LOOK_WIDTH]
        stp  [p6 + SPRITE_WIDTH], p0
        ; From the middle to the top left.
        shr  r0, #1
        ldw  r3, [p7 + OB_X + 2]
        sub  r3, r0
        stw  [p6 + SPRITE_X], r3
        shr  r1, #1
        ldw  r3, [p7 + OB_Y + 2]
        sub  r3, r1
        stw  [p6 + SPRITE_Y], r3
        ldp  p0, [p2 + LOOK_MODE]
        ldw  r3, [p7 + OB_FLASH]
        test r3, r3
        jeq  @color
        sub  r3, #1
        stw  [p7 + OB_FLASH], r3
        mov  r1, #FLASH_PALETTE << 8
@color: stp  [p6 + SPRITE_MODE], p0
        ldp  p0, [p7 + OB_ANGLE]
        stp  [p6 + SPRITE_ANGLE], p0
        ldp  p0, [p7 + OB_SCALE_Y]
        stp  [p6 + SPRITE_SCALE_Y], p0
        ldw  r0, [p7 + OB_ALPHA]
        stw  [p6 + SPRITE_ALPHA], r0
        jmp  @done

; ---- Looks ----

; The art is in video RAM in the same order as in the cartridge, from the ship on.
        .macro look image, number, wide, tall, mode, palette
        .long VIDEO + \image - ship_art + \number * \wide * \tall
        .word \wide, \tall, \mode, \palette << 8
        .endm

SOLID = MODE_INDEXED | MODE_TRANSFORM | SPRITE_LAYER2
LIGHT = SOLID | BLEND_ADD

looks:
ship_look:      look ship_art, 0, 56, 34, SOLID, ACTOR_PALETTE
flame_look:     look flame_art, 0, 28, 14, SOLID, ACTOR_PALETTE
flame_look_2:   look flame_art, 1, 28, 14, SOLID, ACTOR_PALETTE
flame_look_3:   look flame_art, 2, 28, 14, SOLID, ACTOR_PALETTE
glob_look:      look glob_art, 0, 18, 10, SOLID, ACTOR_PALETTE
grain_look:     look grain_art, 0, 12, 12, SOLID, ACTOR_PALETTE
pretzel_look:   look pretzel_art, 0, 36, 36, SOLID, ACTOR_PALETTE
cracker_look:   look cracker_art, 0, 36, 36, SOLID, ACTOR_PALETTE
chip_look:      look chip_art, 0, 40, 28, SOLID, ACTOR_PALETTE
shaker_look:    look shaker_art, 0, 44, 64, SOLID, ACTOR_PALETTE
crystal_look:   look crystal_art, 0, 36, 36, SOLID, ACTOR_PALETTE
crystal_look_2: look crystal_art, 1, 36, 36, SOLID, ACTOR_PALETTE
crystal_look_3: look crystal_art, 2, 36, 36, SOLID, ACTOR_PALETTE
mill_look:      look mill_art, 0, 96, 128, SOLID, ACTOR_PALETTE
crank_look:     look crank_art, 0, 112, 24, SOLID, ACTOR_PALETTE
goo_prize:      look prize_art, 0, 24, 24, SOLID, ACTOR_PALETTE
bomb_prize:     look prize_art, 1, 24, 24, SOLID, ACTOR_PALETTE
life_prize:     look prize_art, 2, 24, 24, SOLID, ACTOR_PALETTE
salt_bit:       look bits_art, 0, 10, 10, SOLID, ACTOR_PALETTE
crumb_bit:      look bits_art, 1, 10, 10, SOLID, ACTOR_PALETTE
goo_bit:        look bits_art, 2, 10, 10, SOLID, ACTOR_PALETTE
spark_bit:      look bits_art, 3, 10, 10, LIGHT, ACTOR_PALETTE
fire_glow:      look glow_art, 0, 64, 64, LIGHT, FIRE_PALETTE
goo_glow:       look glow_art, 0, 64, 64, LIGHT, GOO_PALETTE
salt_glow:      look glow_art, 0, 64, 64, LIGHT, SALT_PALETTE
fire_ring:      look ring_art, 0, 64, 64, LIGHT, FIRE_PALETTE
goo_ring:       look ring_art, 0, 64, 64, LIGHT, GOO_PALETTE
salt_ring:      look ring_art, 0, 64, 64, LIGHT, SALT_PALETTE
