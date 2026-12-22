; Everything in a room besides the hero: creatures, what they shoot and drop, items and save stations.
        .bank 1

; Each type has a routine that moves it once per frame. In: w3 = its body, in all of them.
movers: .word move_nothing, move_crawler, move_flitter, move_spitter, move_hopper, move_drone
        .word move_glob, move_bolt, move_drop, move_drop, move_item, move_station
        .word move_snail, move_eel, move_mistake, move_mistake, move_mistake

.far run_entities:
        pushw w2
        pushw w3
        call run_arena
        movw w3, #bodies
@body:  ld   r0, [w3]
        test r0, r0
        jeq  @next
        ld   r0, [w3+BODY_FLASH]
        test r0, r0
        jeq  @ice
        sub  r0, #1
        st   [w3+BODY_FLASH], r0
@ice:   ld   r0, [w3+BODY_FROZEN]
        test r0, r0
        jeq  @move
        sub  r0, #1
        st   [w3+BODY_FROZEN], r0
        jmp  @next
@move:  ld   r0, [w3]
        ext  w2, r0
        shlw w2, #1
        addw w2, #movers
        ldw  w2, [w2]
        call w2
        ld   r0, [w3]
        test r0, r0
        jeq  @next
        call touch_hero
@next:  addw w3, #BODY_SIZE
        cmpw w3, #bodies + BODIES * BODY_SIZE
        jne  @body
        popw w3
        popw w2
        retf

move_nothing:
        ret

; Hurt the hero if it touches this body and the type does damage.
touch_hero:
        ld   r0, [w3]
        call type_entry
        ld   r0, [w0+TYPE_DAMAGE]
        test r0, r0
        jeq  @done
        push r0
        call near_hero
        pop  r0
        jne  @done
        ldw  w1, [w3+BODY_X]
        call hurt_hero
        ld   r0, [w3]                 ; what was shot is used up
        cmp  r0, #GLOB
        jeq  @gone
        cmp  r0, #BOLT
        jne  @done
@gone:  mov  r0, #0
        st   [w3], r0
@done:  ret

; Out: Z=1 if this body and the hero overlap.
near_hero:
        ldw  w0, [w3+BODY_X]
        ldw  w1, [hero + BODY_X]
        subw w0, w1
        jges @right
        movw w1, #0
        subw w1, w0
        movw w0, w1
@right: sarw w0, #6
        ld   r2, [w3+BODY_HALF]
        add  r2, #4                   ; the hero's half, less one to be kind
        ext  w1, r2
        cmpw w0, w1
        jges @no
        ldw  w0, [w3+BODY_Y]          ; its bottom must be below the hero's top
        ldw  w1, [hero + BODY_Y]
        subw w0, w1
        sarw w0, #6
        ld   r2, [hero + BODY_HEIGHT]
        ext  w1, r2
        addw w1, w0
        jles @no
        ld   r2, [w3+BODY_HEIGHT]     ; and its top above the hero's bottom
        ext  w1, r2
        subw w0, w1
        jges @no
        cmp  r0, r0
        ret
@no:    mov  r0, #1
        test r0, r0
        ret

; Out: w0 = the hero's x less this body's, in pixels.
hero_offset:
        ldw  w0, [hero + BODY_X]
        ldw  w1, [w3+BODY_X]
        subw w0, w1
        sarw w0, #6
        ret

; Turn to the hero.
face_hero:
        call hero_offset
        mov  r2, #0
        cmpw w0, #0
        jges @set
        mov  r2, #1
@set:   st   [w3+BODY_LEFT], r2
        ret

; Out: w0, negated if this body faces left.
ahead:  ld   r2, [w3+BODY_LEFT]
        test r2, r2
        jeq  @done
        movw w1, #0
        subw w1, w0
        movw w0, w1
@done:  ret

; Count BODY_TIMER up. Out: r0 = the timer, with flags for zero.
count_up:
        ld   r0, [w3+BODY_TIMER]
        add  r0, #1
        st   [w3+BODY_TIMER], r0
        ret

; Creatures far off the screen wait. Out: Z=1 if this one is close enough to move.
in_view:
        call hero_offset
        addw w0, #112
        cmpw w0, #224
        jgtu @no
        ldw  w0, [hero + BODY_Y]
        ldw  w1, [w3+BODY_Y]
        subw w0, w1
        sarw w0, #6
        addw w0, #112
        cmpw w0, #224
        jgtu @no
        cmp  r0, r0
        ret
@no:    mov  r0, #1
        test r0, r0
        ret

; ---- Creatures

; Walks along the ground, and turns at walls and edges.
move_crawler:
        call in_view
        jne  @done
        movw w0, #26
        call ahead
        stw  [w3+BODY_VX], w0
        call fall
        call move_body
        ld   r0, [w3+BODY_HITS]
        test r0, #HIT_LEFT | HIT_RIGHT
        jne  @turn
        test r0, #HIT_FLOOR
        jeq  @done
        movw w0, #7
        call ahead
        ldw  w1, [w3+BODY_X]
        sarw w1, #6
        addw w0, w1
        ldw  w1, [w3+BODY_Y]
        sarw w1, #6
        call traits_at
        test r0, #SOLID | ONE_WAY
        jne  @done
@turn:  ld   r0, [w3+BODY_LEFT]
        xor  r0, #1
        st   [w3+BODY_LEFT], r0
@done:  ret

; Hovers, dives at a hero below it, and flies back up.
FLITTER_HOVER = 0
FLITTER_DIVE  = 1
FLITTER_RISE  = 2
move_flitter:
        call in_view
        jne  @done
        call count_up
        ld   r0, [w3+BODY_STATE]
        cmp  r0, #FLITTER_DIVE
        jeq  @dive
        cmp  r0, #FLITTER_RISE
        jeq  @rise
        call face_hero
        ld   r0, [w3+BODY_TIMER]
        shl  r0, #2
        call sine_of
        sarw w0, #3
        stw  [w3+BODY_VY], w0
        movw w0, #0
        stw  [w3+BODY_VX], w0
        ld   r0, [w3+BODY_TIMER]
        cmp  r0, #50
        jltu @fly
        call hero_offset
        addw w0, #44
        cmpw w0, #88
        jgtu @fly
        ldw  w0, [hero + BODY_Y]
        ldw  w1, [w3+BODY_Y]
        cmpw w0, w1
        jles @fly
        movw w0, #64
        call ahead
        stw  [w3+BODY_VX], w0
        movw w0, #110
        stw  [w3+BODY_VY], w0
        mov  r0, #FLITTER_DIVE
        jmp  @state
@dive:  ld   r0, [w3+BODY_HITS]
        test r0, #HIT_FLOOR
        jne  @up
        ld   r0, [w3+BODY_TIMER]
        cmp  r0, #45
        jltu @fly
@up:    movw w0, #-60
        stw  [w3+BODY_VY], w0
        mov  r0, #FLITTER_RISE
        jmp  @state
@rise:  ldw  w0, [w3+BODY_Y]
        ldw  w1, [w3+BODY_HOME_Y]
        cmpw w0, w1
        jles @home
        ld   r0, [w3+BODY_HITS]
        test r0, #HIT_CEILING
        jeq  @fly
@home:  mov  r0, #FLITTER_HOVER
@state: st   [w3+BODY_STATE], r0
        mov  r0, #0
        st   [w3+BODY_TIMER], r0
@fly:   call move_body
@done:  ret

; Stays in one place and lobs globs at the hero.
move_spitter:
        call fall
        call move_body
        call in_view
        jne  @done
        call face_hero
        call count_up
        cmp  r0, #100
        jne  @done
        mov  r0, #0
        st   [w3+BODY_TIMER], r0
        call hero_offset              ; far enough to land on the hero
        cmpw w0, #90
        jles @near
        movw w0, #90
@near:  cmpw w0, #-90
        jges @throw
        movw w0, #-90
@throw: movw w1, #-170
        jmp  shoot_glob
@done:  ret

; Shoot a glob. In: w0 = sideways speed, w1 = speed down.
shoot_glob:
        pushw w2
        pushw w0
        pushw w1
        call muzzle
        mov  r0, #GLOB
        call add_body
        jmp  aim_new
; The same with a bolt, which flies straight.
shoot_bolt:
        pushw w2
        pushw w0
        pushw w1
        call muzzle
        mov  r0, #BOLT
        call add_body
aim_new:                              ; what both have in common. In: w0 = the new body
        movw w2, w0
        popw w1
        popw w0
        cmpw w2, #0
        jeq  @done
        stw  [w2+BODY_VX], w0
        stw  [w2+BODY_VY], w1
        effect SOUND_SPIT
@done:  popw w2
        ret

; Set new_x and new_y to the upper part of this body.
muzzle: ldw  w0, [w3+BODY_X]
        stw  [new_x], w0
        ld   r0, [w3+BODY_HEIGHT]
        shr  r0, #1
        ext  w0, r0
        shlw w0, #6
        ldw  w1, [w3+BODY_Y]
        subw w1, w0
        stw  [new_y], w1
        ret

; Rests, then leaps at the hero.
move_hopper:
        call in_view
        jne  @done
        call fall
        call move_body
        ld   r0, [w3+BODY_HITS]
        test r0, #HIT_FLOOR
        jeq  @done
        movw w0, #0
        stw  [w3+BODY_VX], w0
        call face_hero
        call count_up
        cmp  r0, #45
        jltu @done
        mov  r0, #0
        st   [w3+BODY_TIMER], r0
        movw w0, #75
        call ahead
        stw  [w3+BODY_VX], w0
        movw w0, #-190
        stw  [w3+BODY_VY], w0
@done:  ret

; Flies back and forth at one height, and shoots straight ahead when the hero is there.
move_drone:
        call in_view
        jne  @done
        call count_up
        shl  r0, #2
        call sine_of
        sarw w0, #4
        stw  [w3+BODY_VY], w0
        movw w0, #34
        call ahead
        stw  [w3+BODY_VX], w0
        call move_body
        ld   r0, [w3+BODY_HITS]
        test r0, #HIT_LEFT | HIT_RIGHT
        jne  @turn
        ldw  w0, [w3+BODY_X]          ; no more than 5 blocks from home
        ldw  w1, [w3+BODY_HOME_X]
        subw w0, w1
        call ahead
        cmpw w0, #40 * PIXEL
        jles @shoot
@turn:  ld   r0, [w3+BODY_LEFT]
        xor  r0, #1
        st   [w3+BODY_LEFT], r0
@shoot: ld   r0, [w3+BODY_COUNT]
        add  r0, #1
        st   [w3+BODY_COUNT], r0
        cmp  r0, #80
        jltu @done
        ldw  w0, [hero + BODY_Y]
        ldw  w1, [w3+BODY_Y]
        subw w0, w1
        sarw w0, #6
        addw w0, #14
        cmpw w0, #28
        jgtu @done
        mov  r0, #0
        st   [w3+BODY_COUNT], r0
        call face_hero
        movw w0, #110
        call ahead
        movw w1, #0
        jmp  shoot_bolt
@done:  ret

; ---- What they shoot

move_glob:
        call fall
        call move_body
        ld   r0, [w3+BODY_HITS]
        test r0, r0
        jne  pop_body
        ret

move_bolt:
        call move_body
        ld   r0, [w3+BODY_HITS]
        test r0, r0
        jne  pop_body
        call count_up
        cmp  r0, #120
        jeq  pop_body
        ret

; Remove this body with a puff.
pop_body:
        pushw w2
        mov  r0, #0
        st   [w3], r0
        ldw  w0, [w3+BODY_X]
        ldw  w1, [w3+BODY_Y]
        movw w2, #0
        call add_puff
        popw w2
        ret

; ---- What they leave behind

; A creature is out of health. In: w3 = its body.
.far body_dies:
        ld   r0, [w3]
        cmp  r0, #FIRST_BOSS
        jgeu @boss
        effect SOUND_BREAK
        ldw  w0, [w3+BODY_X]
        ldw  w1, [w3+BODY_Y]
        call burst
        ldw  w0, [w3+BODY_X]
        stw  [new_x], w0
        ldw  w0, [w3+BODY_Y]
        subw w0, #3 * PIXEL
        stw  [new_y], w0
        mov  r0, #0
        st   [w3], r0
        call choose_drop
        test r0, r0
        jeq  @done
        call add_body
@done:  retf
@boss:  call boss_dies
        retf

; Out: r0 = the type of drop, or 0. What the hero needs is more likely.
choose_drop:
        call most_bombs
        ld   r1, [bombs]
        cmp  r1, r0
        jgeu @energy
        ld   r0, [RANDOM]
        cmp  r0, #90
        jgeu @energy
        mov  r0, #MORE_BOMBS
        ret
@energy:
        call most_energy
        ld   r1, [energy]
        cmp  r1, r0
        jeq  @none
        ld   r0, [RANDOM]
        cmp  r0, #150
        jgeu @none
        mov  r0, #MORE_ENERGY
        ret
@none:  mov  r0, #0
        ret

move_drop:
        call fall
        call move_body
        call count_up
        jeq  pop_body                 ; after 256 frames
        call near_hero
        jne  @done
        effect SOUND_PICK
        ld   r0, [w3]
        cmp  r0, #MORE_BOMBS
        jeq  @bombs
        call most_energy
        ld   r1, [energy]
        add  r1, #15
        cmp  r1, r0
        jleu @energy
        mov  r1, r0
@energy:
        st   [energy], r1
        jmp  @gone
@bombs: call most_bombs
        ld   r1, [bombs]
        add  r1, #2
        cmp  r1, r0
        jleu @carry
        mov  r1, r0
@carry: st   [bombs], r1
@gone:  mov  r0, #0
        st   [w3], r0
@done:  ret

; ---- Items and save stations

move_item:
        ld   r0, [FRAME]              ; bob up and down
        shl  r0, #2
        call sine_of
        ldw  w1, [w3+BODY_HOME_Y]
        subw w1, #2 * PIXEL
        addw w1, w0
        stw  [w3+BODY_Y], w1
        call near_hero
        jne  @done
        pushw w2
        ld   r4, [w3+BODY_ITEM]
        ext  w0, r4
        addw w0, #save + save_flags
        mov  r2, #1
        st   [w0], r2
        mov  r0, #0
        st   [w3], r0
        call write_save
        call refill                   ; also makes a new tank or pack count at once
        ld   r0, [room_record + ROOM_FLAGS + 1]
        cmp  r0, r4
        jne  @noted
        mov  r0, #2                   ; a hatch here waits for this item
        call start_change
        ld   r4, [w3+BODY_ITEM]
@noted:
        movw w0, #item_notes
        cmp  r4, #FIRST_TANK
        jltu @play
        movw w0, #small_notes
@play:  call start_jingle
        mov  r0, r4
        callf show_notice
        popw w2
@done:  ret

; Saves and heals once each time the hero comes to it.
move_station:
        call near_hero
        jne  @away
        ld   r0, [w3+BODY_STATE]
        test r0, r0
        jne  @done
        mov  r0, #1
        st   [w3+BODY_STATE], r0
        ld   r0, [room]
        st   [save + save_room], r0
        call refill
        call write_save
        movw w0, #save_notes
        call start_jingle
        ldw  w0, [w3+BODY_X]
        ldw  w1, [w3+BODY_Y]
        call burst
        movw w0, #saved_text
        jmp  say
@away:  mov  r0, #0
        st   [w3+BODY_STATE], r0
@done:  ret

; ---- Drawing

.far draw_entities:
        pushw w2
        pushw w3
        call draw_beam
        movw w3, #bodies
@body:  ld   r0, [w3]
        test r0, r0
        jeq  @next
        call draw_body
@next:  addw w3, #BODY_SIZE
        cmpw w3, #bodies + BODIES * BODY_SIZE
        jne  @body
        popw w3
        popw w2
        retf

; The color offset for a body that was just hit or is in ice. In: w3 = the body. Out: r0 = offset.
body_color:
        ld   r0, [w3+BODY_FLASH]
        test r0, #2
        jne  @white
        ld   r0, [w3+BODY_FROZEN]
        test r0, r0
        jeq  @done                    ; 0
        cmp  r0, #50                  ; it shakes before it thaws
        jgeu @ice
        test r0, #4
        jne  @ice
        mov  r0, #0
@done:  ret
@ice:   mov  r0, #FROZEN_COLOR
        ret
@white: mov  r0, #WHITE_COLOR
        ret

; How to draw a body: which way it faces and its color. In: w3 = the body, r0 = size.
; Out: w3 = attributes and color for put_sprite, so push it first.
body_look:
        ld   r1, [w3+BODY_LEFT]
        test r1, r1
        jeq  @color
        or   r0, #SPRITE_FLIP_X
@color: push r0
        call body_color
        mov  r7, r0
        pop  r6
        ret

draw_body:
        ld   r0, [w3]
        cmp  r0, #SNAIL
        jeq  draw_snail
        cmp  r0, #EEL
        jeq  draw_eel
        cmp  r0, #MISTAKE
        jgeu draw_mistake
        cmp  r0, #ITEM
        jeq  @item
        cmp  r0, #GLOB
        jltu @creature
        cmp  r0, #STATION
        jeq  @creature
        ; 8x8, in the middle of the body
        call type_entry
        ldw  w2, [w0+TYPE_IMAGE]
        ld   r0, [w3]
        cmp  r0, #MORE_ENERGY
        jltu @small
        ld   r0, [w3+BODY_TIMER]      ; drops blink before they go
        cmp  r0, #190
        jltu @small
        test r0, #4
        jne  @hide
@small: ldw  w0, [w3+BODY_X]
        sarw w0, #6
        subw w0, #4
        ldw  w1, [w3+BODY_Y]
        sarw w1, #6
        subw w1, #7
        pushw w3
        movw w3, #SPRITE_8X8
        call put_sprite
        popw w3
@hide:  ret
@item:  ld   r0, [w3+BODY_ITEM]
        mov  r1, #UPGRADES            ; the image for tanks
        cmp  r0, #FIRST_TANK
        jltu @upgrade
        cmp  r0, #FIRST_PACK
        jltu @picture
        add  r1, #1
        jmp  @picture
@upgrade:
        mov  r1, r0
        sub  r1, #1
@picture:
        ext  w2, r1
        shlw w2, #8
        addw w2, #ITEM_IMAGES
        jmp  @large
@creature:
        call type_entry
        ldw  w2, [w0+TYPE_IMAGE]
        ld   r0, [w3+BODY_FROZEN]
        test r0, r0
        jne  @large
        ld   r0, [FRAME]
        test r0, #8
        jeq  @large
        addw w2, #256
@large: ldw  w0, [w3+BODY_X]
        sarw w0, #6
        subw w0, #8
        ldw  w1, [w3+BODY_Y]
        sarw w1, #6
        subw w1, #16

; Draw a body's 16x16 sprite. In: w0 = x, w1 = y, w2 = image, w3 = the body.
draw_16x16:
        pushw w3
        pushw w0
        pushw w1
        mov  r0, #SPRITE_16X16
        call body_look
        popw w1
        popw w0
        call put_sprite
        popw w3
        ret

; The bridge while it falls.
draw_beam:
        pushw w2
        pushw w3
        ld   r0, [beam_left]
        test r0, r0
        jeq  @done
        ld   r4, [beam_width]
        mov  r5, r0
@part:  pushw w2
        ext  w0, r5
        shlw w0, #3
        ldw  w1, [beam_y]
        sarw w1, #6
        movw w2, #SMALL_IMAGES + 13 * 64
        movw w3, #SPRITE_8X8
        call put_sprite
        popw w2
        add  r5, #1
        sub  r4, #1
        jne  @part
@done:  popw w3
        popw w2
        ret
