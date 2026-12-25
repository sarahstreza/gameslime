; Everything that flies, stands or bursts, but for the ship and its wingmates.
;
; Each thing starts with its place, which the 3D unit reads as it is. What it is comes from its kind, a
; record in ROM. Routines that work on one thing get it in p7, and keep p7.

THING_KIND    = PLACE_SIZE            ; the address of its kind, or 0 if this one is free
THING_MESH    = THING_KIND + 4
THING_SPEED_X = THING_MESH + 4
THING_SPEED_Y = THING_SPEED_X + 4
THING_SPEED_Z = THING_SPEED_Y + 4
THING_VALUE   = THING_SPEED_Z + 4     ; a number that each kind uses in its own way
THING_FROM    = THING_VALUE + 4       ; another thing, or a number
THING_HEALTH  = THING_FROM + 4
THING_AGE     = THING_HEALTH + 2      ; frames
THING_HIT     = THING_AGE + 2         ; frames that it still shines from a hit
THING_WAIT    = THING_HIT + 2         ; frames until it does something
THING_SIZE    = THING_WAIT + 2

KIND_MESH     = 0                     ; or 0 if it cannot be seen
KIND_MOVE     = 4                     ; the routine for each frame
KIND_TOUCH    = 8                     ; the routine for when the ship touches it, or 0
KIND_HEALTH   = 12
KIND_POINTS   = 14
KIND_FLAGS    = 16
KIND_HARM     = 18                    ; what touching it costs
KIND_WIDE     = 20                    ; how far its box reaches from its place, three numbers
KIND_TALL     = 24
KIND_DEEP     = 28

HITTABLE = 1                          ; shots stop at it
TARGET   = 2                          ; missiles and the sight look for it
CLEAR    = 4                          ; it is drawn last, since light goes through it
FACING   = 8                          ; it always turns to the camera
HARD     = 16                         ; shots do nothing to it
BOSS     = 32                         ; what it loses counts for the boss
WANTED   = 64                         ; the script waits until these are gone

        .macro kind mesh, move, touch, health, points, flags, harm, wide, tall, deep
        .long \mesh, \move, \touch
        .word \health, \points, \flags, \harm
        .float \wide, \tall, \deep
        .endm

; Four pools, one after the other, so that shots cannot take the places of foes.
FOES   = 48                           ; foes, what they own, the land and prizes
SHOTS  = 20
GRAINS = 28
BITS   = 40                           ; light and pieces
THINGS = FOES + SHOTS + GRAINS + BITS

        .var foes, FOES * THING_SIZE
        .var shots, SHOTS * THING_SIZE
        .var grains, GRAINS * THING_SIZE
        .var bits, BITS * THING_SIZE

clear_things:
        fill_bytes 0, foes, THINGS * THING_SIZE
        movp p0, #0
        stp  [target], p0
        mov  r0, #0
        stw  [boss_most], r0
        ret

; ---- New things ----

; Make a thing. It starts at 0, without speed.
; In: p0 = its kind. Out: p6 = the new thing, and Z is set if there is no room. Changes p1 to p3.
new_foe:
        movp p6, #foes
        mov  r3, #FOES
        jmp  new_thing
new_shot:
        movp p6, #shots
        mov  r3, #SHOTS
        jmp  new_thing
new_grain:
        movp p6, #grains
        mov  r3, #GRAINS
        jmp  new_thing
new_bit:
        movp p6, #bits
        mov  r3, #BITS
new_thing:
        ldp  p2, [p6 + THING_KIND]
        cmpp p2, #0
        jeq  @free
        addp p6, #THING_SIZE
        sub  r3, #1
        jne  new_thing
        ret                           ; with Z set
@free:  ; Clear all of it.
        movp p3, p6
        mov  r3, #THING_SIZE / 4
@clear: stp  [p3], p2
        addp p3, #4
        sub  r3, #1
        jne  @clear
        movf p2, #1
        stp  [p6 + PLACE_SCALE_X], p2
        stp  [p6 + PLACE_SCALE_Y], p2
        stp  [p6 + PLACE_SCALE_Z], p2
        stp  [p6 + THING_KIND], p0
        ldp  p2, [p0 + KIND_MESH]
        stp  [p6 + THING_MESH], p2
        ldw  r2, [p0 + KIND_HEALTH]
        stw  [p6 + THING_HEALTH], r2
        cmpp p0, #0                   ; never, so Z is clear
        ret

; Put the new thing where another one is. In: p6 = the new one, p7 = the other. Changes p2.
        .macro start_at_other
        ldp  p2, [p7 + PLACE_X]
        stp  [p6 + PLACE_X], p2
        ldp  p2, [p7 + PLACE_Y]
        stp  [p6 + PLACE_Y], p2
        ldp  p2, [p7 + PLACE_Z]
        stp  [p6 + PLACE_Z], p2
        .endm

; Take a thing away. Changes p0.
remove: movp p0, #0
        stp  [p7 + THING_KIND], p0
        ret

; ---- Every frame ----

update_things:
        movp p7, #foes
        mov  r0, #THINGS
@next:  push r0
        ldp  p0, [p7 + THING_KIND]
        cmpp p0, #0
        jeq  @free
        ldw  r2, [p7 + THING_AGE]
        add  r2, #1
        stw  [p7 + THING_AGE], r2
        ldw  r2, [p7 + THING_HIT]
        test r2, r2
        jeq  @calm
        sub  r2, #1
        stw  [p7 + THING_HIT], r2
@calm:  ldp  p1, [p0 + KIND_MOVE]
        call p1
@free:  pop  r0
        addp p7, #THING_SIZE
        sub  r0, #1
        jne  @next
        ret

; Go on by its speed, and end behind the camera. Changes p0 and p1.
move_on:
        ldp  p0, [p7 + PLACE_X]
        ldp  p1, [p7 + THING_SPEED_X]
        addf p0, p1
        stp  [p7 + PLACE_X], p0
        ldp  p0, [p7 + PLACE_Y]
        ldp  p1, [p7 + THING_SPEED_Y]
        addf p0, p1
        stp  [p7 + PLACE_Y], p0
        ldp  p0, [p7 + PLACE_Z]
        ldp  p1, [p7 + THING_SPEED_Z]
        addf p0, p1
        stp  [p7 + PLACE_Z], p0
; For things that stand still.
stay:   ldp  p0, [p7 + PLACE_Z]
        ldp  p1, [camera + CAMERA_Z]
        subf p0, p1
        cmpf p0, #-12
        jlts remove
        ret

; ---- Drawing ----

; Draw a mesh. In: p0 = the mesh, p1 = its places. Changes p2 and p3.
draw:   add_command SCENE_MESH, 1, p0, p1
        ret

draw_things:
        mov  r8, #0                   ; first the solid things
        call @pass
        mov  r8, #CLEAR
@pass:  movp p7, #foes
        mov  r9, #THINGS
@next:  ldp  p5, [p7 + THING_KIND]
        cmpp p5, #0
        jeq  @skip
        ldw  r0, [p5 + KIND_FLAGS]
        mov  r2, r0
        and  r2, #CLEAR
        cmp  r2, r8
        jne  @skip
        test r0, #FACING
        jeq  @turned
        ldp  p1, [camera + CAMERA_ANGLE_X]
        stp  [p7 + PLACE_ANGLE_X], p1
@turned:
        ldp  p0, [p7 + THING_MESH]
        cmpp p0, #0
        jeq  @skip
        movp p1, p7
        ldw  r4, [p7 + THING_HIT]
        test r4, r4
        jne  @hit
        call draw
@skip:  addp p7, #THING_SIZE
        sub  r9, #1
        jne  @next
        ret
@hit:   ; It is all white.
        add_command SCENE_MATERIALS, PAINTS, #hit_paints, #0
        call draw
        add_command SCENE_MATERIALS, PAINTS, #paints, #0
        jmp  @skip

; ---- Hits ----

SHOT_WIDE = 1.1                       ; shots are a little larger than they look
SHOT_DEEP = 4.5                       ; and they go this far in half a frame

; Leave if the distance between two things is more than their boxes along one direction.
        .macro near_enough offset, reach, extra, else
        ldp  p0, [p6 + \offset]
        ldp  p1, [p7 + \offset]
        subf p0, p1
        absf p0
        ldp  p1, [p5 + \reach]
        addf p1, #\extra
        cmpf p0, p1
        jgts \else
        .endm

        .var hard_one, 4

; Shots that hit something. p7 = the shot and p6 = what may be hit.
hit_things:
        movp p7, #shots
        mov  r8, #SHOTS
@shot:  ldp  p0, [p7 + THING_KIND]
        cmpp p0, #0
        jeq  @next_shot
        movp p6, #0
        stp  [hard_one], p6
        movp p6, #foes
        mov  r9, #FOES
@foe:   ldp  p5, [p6 + THING_KIND]
        cmpp p5, #0
        jeq  @next_foe
        ldw  r0, [p5 + KIND_FLAGS]
        test r0, #HITTABLE
        jeq  @next_foe
        near_enough PLACE_Z, KIND_DEEP, SHOT_DEEP, @next_foe
        near_enough PLACE_X, KIND_WIDE, SHOT_WIDE, @next_foe
        near_enough PLACE_Y, KIND_TALL, SHOT_WIDE, @next_foe
        ldw  r0, [p5 + KIND_FLAGS]
        test r0, #HARD
        jeq  @hits
        stp  [hard_one], p6
@next_foe:
        addp p6, #THING_SIZE
        sub  r9, #1
        jne  @foe
        ; Something hard stops a shot only if nothing else is there.
        ldp  p6, [hard_one]
        cmpp p6, #0
        jeq  @next_shot
        ldp  p5, [p6 + THING_KIND]
@hits:  push r8
        call hit_one
        pop  r8
@next_shot:
        addp p7, #THING_SIZE
        sub  r8, #1
        jne  @shot
        ret

; In: p7 = the shot, p6 = what it hits, p5 = the kind of that. Keeps p7.
hit_one:
        ldw  r8, [p7 + THING_HEALTH]  ; how strong the shot is
        pushp p7
        pushp p6
        pushp p5
        movf p0, #1.1
        call spark
        popp p5
        popp p7
        popp p6
        ; Now p7 = what is hit and p6 = the shot.
        movp p0, #0
        stp  [p6 + THING_KIND], p0
        pushp p6
        ldw  r0, [p5 + KIND_FLAGS]
        test r0, #HARD
        jne  @hard
        call hurt_thing
        popp p7
        ret
@hard:  effect sound_tick
        popp p7
        ret

; Take health from a thing, which may end it. In: p7 = the thing, p5 = its kind, r8 = how much.
hurt_thing:
        ldw  r0, [p5 + KIND_FLAGS]
        ldw  r2, [p7 + THING_HEALTH]
        test r0, #BOSS
        jeq  @no_boss
        ; No more than it has counts for the boss.
        mov  r3, r8
        cmp  r3, r2
        jleu @counts
        mov  r3, r2
@counts:
        ldw  r4, [boss_health]
        sub  r4, r3
        stw  [boss_health], r4
@no_boss:
        sub  r2, r8
        stw  [p7 + THING_HEALTH], r2
        jles end_thing
        mov  r0, #4
        stw  [p7 + THING_HIT], r0
        effect sound_tick
        ret

; Something is destroyed. In: p7 = the thing.
end_thing:
        ldp  p5, [p7 + THING_KIND]
        ldw  r0, [p5 + KIND_POINTS]
        call add_points
        ldw  r0, [downed]
        add  r0, #1
        stw  [downed], r0
        ; The larger it is, the larger the blast.
        ldp  p0, [p5 + KIND_WIDE]
        mulf p0, #1.4
        addf p0, #1
        call explode
        effect sound_burst
        jmp  remove

        .var downed, 2                ; how many foes are destroyed

; Is anything left that the script waits for? Out: Z is set if not. Changes p0 to p2.
any_wanted:
        movp p0, #foes
        mov  r5, #FOES
@next:  ldp  p1, [p0 + THING_KIND]
        cmpp p1, #0
        jeq  @no
        ldw  r4, [p1 + KIND_FLAGS]
        test r4, #WANTED
        jne  @done
@no:    addp p0, #THING_SIZE
        sub  r5, #1
        jne  @next
@done:  ret
