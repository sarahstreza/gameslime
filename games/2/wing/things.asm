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
GOAL     = 128                        ; the mission is about destroying these
HOME     = 256                        ; the carrier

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
; For things that stand still. In open missions nothing is ever behind.
stay:   ldw  r0, [open]
        test r0, r0
        jne  @here
        ldp  p0, [p7 + PLACE_Z]
        ldp  p1, [camera + CAMERA_Z]
        subf p0, p1
        cmpf p0, #-12
        jlts remove
@here:  ret

; ---- Drawing ----

; Draw a mesh. In: p0 = the mesh, p1 = its places. Changes p2 and p3.
draw:   add_command SCENE_MESH, 1, p0, p1
        ret

; Leave out what cannot be seen in an open mission, where most things are behind or in the haze.
; In: p7 = the thing. Out: the signed flags, where `jlts` goes if it is out of view. Changes p0 to p2.
SEEN = 470.0

; Compare how far the camera is from a thing with how far that reaches. In: p5 = the kind.
        .macro around place, eye, reach
        ldp  p0, [p7 + \place]
        ldp  p1, [camera + \eye]
        subf p0, p1
        absf p0
        ldp  p1, [p5 + \reach]
        addf p1, #2.5
        cmpf p0, p1
        .endm

in_view:
        ; Nothing that the camera is about to enter: that would hide everything, and faces so close are slow.
        ldp  p5, [p7 + THING_KIND]
        around PLACE_X, CAMERA_X, KIND_WIDE
        jges @clear
        around PLACE_Y, CAMERA_Y, KIND_WIDE + 4
        jges @clear
        around PLACE_Z, CAMERA_Z, KIND_DEEP
        jlts @done
@clear:
        ldw  r0, [open]
        test r0, r0
        jeq  @done
        ldp  p0, [p7 + PLACE_X]
        ldp  p1, [camera + CAMERA_X]
        subf p0, p1
        ldp  p1, [camera_ahead]
        mulf p0, p1
        ldp  p1, [p7 + PLACE_Y]
        ldp  p2, [camera + CAMERA_Y]
        subf p1, p2
        ldp  p2, [camera_ahead + 4]
        mulf p1, p2
        addf p0, p1
        ldp  p1, [p7 + PLACE_Z]
        ldp  p2, [camera + CAMERA_Z]
        subf p1, p2
        ldp  p2, [camera_ahead + 8]
        mulf p1, p2
        addf p0, p1
        ; Between -40 and the end of the haze.
        subf p0, #SEEN / 2 - 20
        absf p0
        negf p0
        cmpf p0, #-SEEN / 2 - 20
@done:  ret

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
        push r0
        call in_view
        pop  r0
        jlts @skip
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
SHOT_FAR  = 7.0                       ; no shot goes farther than this in half a frame, along x or z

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

; Leave if a coordinate of the way from a foe to the path of a shot is more than its box.
; p7 = the shot, p5 = the kind of the foe, p4 = what part of the shot's step brings it closest.
        .macro path_near way, speed, reach, else
        ldp  p0, [p7 + \speed]
        mulf p0, p4
        subf \way, p0
        absf \way
        ldp  p0, [p5 + \reach]
        addf p0, #SHOT_WIDE
        cmpf \way, p0
        jgts \else
        .endm

; Shots that hit something. A shot goes farther in a frame than most foes are deep, so its whole path of
; this frame counts. p7 = the shot and p6 = what may be hit.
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
        near_enough PLACE_Z, KIND_DEEP, SHOT_FAR, @next_foe
        near_enough PLACE_X, KIND_WIDE, SHOT_FAR, @next_foe
        push r8
        push r9
        call path_hits
        pop  r9
        pop  r8
        jgts @next_foe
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

; Add to p4 the way to the foe times the speed, and to p5 the speed squared.
        .macro add_step way, speed
        ldp  p0, [p7 + \speed]
        pushp p0
        mulf p0, \way
        addf p4, p0
        popp p0
        mulf p0, p0
        addf p5, p0
        .endm

; Does the path of a shot touch a foe? In: p7 = the shot, p6 = the foe, p5 = its kind.
; Out: the signed flags, where `jgts` goes if not. Changes p0 to p4.
path_hits:
        ; From the shot to the foe, and the place on the path that is closest to it.
        ldp  p1, [p6 + PLACE_X]
        ldp  p0, [p7 + PLACE_X]
        subf p1, p0
        ldp  p2, [p6 + PLACE_Y]
        ldp  p0, [p7 + PLACE_Y]
        subf p2, p0
        ldp  p3, [p6 + PLACE_Z]
        ldp  p0, [p7 + PLACE_Z]
        subf p3, p0
        pushp p5
        movf p4, #0
        movf p5, #0.01
        add_step p1, THING_SPEED_X
        add_step p2, THING_SPEED_Y
        add_step p3, THING_SPEED_Z
        divf p4, p5
        popp p5
        limit p4, 0.5
        path_near p1, THING_SPEED_X, KIND_WIDE, @far
        path_near p2, THING_SPEED_Y, KIND_TALL, @far
        path_near p3, THING_SPEED_Z, KIND_DEEP, @far
@far:   ret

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
        ; In open missions goals leave missiles behind, and every third of the others a ring.
        ldw  r0, [open]
        test r0, r0
        jeq  remove
        ldp  p5, [p7 + THING_KIND]
        movp p0, #crate_kind
        ldw  r5, [p5 + KIND_FLAGS]
        test r5, #GOAL
        jne  @leave
        ldw  r5, [downed]
        ext  p1, r5
        mov  r5, #3
        mod  r5, p1, r5
        test r5, r5
        jne  remove
        movp p0, #ring_kind
@leave: call new_foe
        jeq  remove
        start_at_other
        ldp  p0, [p6 + PLACE_Y]
        addf p0, #5
        stp  [p6 + PLACE_Y], p0
        jmp  remove

        .var downed, 2                ; how many foes are destroyed

        .var goals, 2                 ; how many goals are left

; Count the goals. Changes p0 to p2.
count_goals:
        mov  r4, #GOAL
        call count_flag
        stw  [goals], r5
        ret
; Is anything left that the script waits for? Out: Z is set if not. Changes p0 to p2.
any_wanted:
        mov  r4, #WANTED
        call count_flag
        test r5, r5
        ret

; In: r4 = a flag. Out: r5 = how many foes have it. Changes p0 and p1.
count_flag:
        push r6
        push r7
        movp p0, #foes
        mov  r5, #0
        mov  r6, #FOES
@next:  ldp  p1, [p0 + THING_KIND]
        cmpp p1, #0
        jeq  @no
        ldw  r7, [p1 + KIND_FLAGS]
        test r7, r4
        jeq  @no
        add  r5, #1
@no:    addp p0, #THING_SIZE
        sub  r6, #1
        jne  @next
        pop  r7
        pop  r6
        ret
