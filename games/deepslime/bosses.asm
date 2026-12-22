; The three bosses. Their routines are in bank 1, with the other creatures.

SNAIL_HEALTH = 30                     ; as in `types`
EEL_HEALTH   = 32

; Start the fight when the hero is inside, and end it when no boss is left.
run_arena:
        ld   r0, [arena]
        cmp  r0, #1
        jeq  @waiting
        cmp  r0, #2
        jeq  @fighting
        ld   r0, [boss_wait]
        test r0, r0
        jeq  @done
        sub  r0, #1
        st   [boss_wait], r0
        jne  @done
        ldw  w0, [spawn_x]
        stw  [new_x], w0
        ldw  w0, [spawn_y]
        stw  [new_y], w0
        ld   r0, [room_record + ROOM_ITEMS]
        test r0, r0
        jeq  start_escape
        jmp  add_item
@done:  ret
@waiting:
        ldw  w0, [hero + BODY_X]
        cmpw w0, #24 * PIXEL
        jles @done
        ldw  w1, [room_right]
        subw w1, #24
        shlw w1, #6
        cmpw w0, w1
        jgeu @done
        ld   r0, [air_frames]
        test r0, r0
        jne  @done
        mov  r0, #2
        st   [arena], r0
        call shut_arena
        effect SOUND_BOOM
        mov  r0, #20
        st   [shake], r0
        jmp  choose_music
@fighting:
        call count_health
        test r0, r0
        jeq  @won
        ext  w0, r0
        shlw w0, #4
        ld   r2, [boss_most]
        div  w0, w0, r2
        cmp  r0, #16
        jeq  @bar
        add  r0, #1
@bar:   st   [boss_health], r0
        ret
@won:   mov  r0, #0
        st   [arena], r0
        st   [boss_health], r0
        mov  r0, #60
        st   [boss_wait], r0
        mov  r0, #3
        call start_change
        movw w0, #win_notes
        call start_jingle
        jmp  choose_music

        .var boss_most, 1             ; its health at the start

; Close the doors, and note how much health the boss has.
shut_arena:
        pushw w2
        movw w2, #cells
@block: ld   r0, [w2]
        cmp  r0, #ARENA_DOOR
        jne  @next
        mov  r0, #ARENA_SHUT
        st   [w2], r0
@next:  addw w2, #1
        cmpw w2, #cells + ROOM_BLOCKS
        jne  @block
        mov  r0, #1
        st   [redraw], r0
        call count_health
        st   [boss_most], r0
        popw w2
        ret

; Out: r0 = the health of every boss in the room, counting the parts that some will split into.
count_health:
        pushw w2
        mov  r2, #0
        movw w2, #bodies
@body:  ld   r0, [w2]
        cmp  r0, #FIRST_BOSS
        jltu @next
        ld   r1, [w2+BODY_HEALTH]
        add  r2, r1
        cmp  r0, #MISTAKE
        jne  @half
        add  r2, #2 * 18 + 4 * 6
@half:  cmp  r0, #HALF_MISTAKE
        jne  @next
        add  r2, #2 * 6
@next:  addw w2, #BODY_SIZE
        cmpw w2, #bodies + BODIES * BODY_SIZE
        jne  @body
        mov  r0, r2
        popw w2
        ret

; A boss is out of health. In: w3 = its body.
boss_dies:
        pushw w2
        effect SOUND_BOOM
        mov  r0, #16
        st   [shake], r0
        ldw  w0, [w3+BODY_X]
        ldw  w1, [w3+BODY_Y]
        call burst
        ldw  w0, [w3+BODY_X]
        ldw  w1, [w3+BODY_Y]
        subw w1, #10 * PIXEL
        call burst
        ld   r4, [w3]
        mov  r0, #0
        st   [w3], r0
        cmp  r4, #MISTAKE
        jltu @done
        cmp  r4, #MISTAKE_DROP
        jeq  @done
        add  r4, #1                   ; two of the next size
        ldw  w0, [w3+BODY_X]
        stw  [new_x], w0
        ldw  w0, [w3+BODY_Y]
        stw  [new_y], w0
        mov  r0, r4
        call add_body
        cmpw w0, #0
        jeq  @done
        movw w1, #-100
        stw  [w0+BODY_VX], w1
        movw w1, #-170
        stw  [w0+BODY_VY], w1
        mov  r0, r4
        call add_body
        cmpw w0, #0
        jeq  @done
        movw w1, #100
        stw  [w0+BODY_VX], w1
        movw w1, #-200
        stw  [w0+BODY_VY], w1
@done:  popw w2
        ret

; The Mistake is gone, and the laboratory is coming down.
start_escape:
        ld   r0, [save + save_ended]
        test r0, r0
        jne  @done
        mov  r0, #ESCAPE_SECONDS
        st   [escape_seconds], r0
        mov  r0, #ESCAPE_ROOM
        st   [save + save_room], r0
        call write_save
        call choose_music
        mov  r0, #NOTICE_ESCAPE
        callf show_notice
@done:  ret

; ---- The snail. Its shell stops everything; it can be hurt while it looks out.

SNAIL_CRAWL  = 0
SNAIL_PEEK   = 1
SNAIL_ROLL   = 2

move_snail:
        ld   r0, [arena]
        cmp  r0, #2
        jne  @done
        call fall
        call count_up
        ld   r0, [w3+BODY_STATE]
        cmp  r0, #SNAIL_PEEK
        jeq  @peek
        cmp  r0, #SNAIL_ROLL
        jeq  @roll
        mov  r0, #1
        st   [w3+BODY_ARMOR], r0
        movw w0, #36
        call ahead
        stw  [w3+BODY_VX], w0
        call move_body
        ldw  w0, [w3+BODY_X]          ; it leaves a gap at each side, so it cannot pin the hero there
        ld   r2, [w3+BODY_LEFT]
        test r2, r2
        jeq  @right
        cmpw w0, #40 * PIXEL
        jgts @tired
        jmp  @around
@right: cmpw w0, #88 * PIXEL
        jlts @tired
@around:
        call @turn
@tired: ld   r0, [w3+BODY_TIMER]
        cmp  r0, #90
        jltu @done
        call face_hero
        mov  r0, #SNAIL_PEEK
        jmp  @state

@peek:  mov  r0, #0
        st   [w3+BODY_ARMOR], r0
        movw w0, #0
        stw  [w3+BODY_VX], w0
        call move_body
        ld   r0, [w3+BODY_TIMER]
        cmp  r0, #35
        jeq  @spit
        cmp  r0, #65
        jeq  @spit
        cmp  r0, #95
        jeq  @spit
        cmp  r0, #125
        jltu @done
        ld   r0, [w3+BODY_HEALTH]     ; it rolls once half beaten
        cmp  r0, #SNAIL_HEALTH / 2 + 3
        jgtu @calm
        call face_hero
        mov  r0, #3
        st   [w3+BODY_COUNT], r0
        mov  r0, #SNAIL_ROLL
        jmp  @state
@calm:  mov  r0, #SNAIL_CRAWL
@state: st   [w3+BODY_STATE], r0
        mov  r0, #0
        st   [w3+BODY_TIMER], r0
@done:  ret
@spit:  call hero_offset              ; toward the hero, a little short of it
        cmpw w0, #100
        jles @near
        movw w0, #100
@near:  cmpw w0, #-100
        jges @lob
        movw w0, #-100
@lob:   movw w1, #-160
        jmp  shoot_glob

@roll:  mov  r0, #1
        st   [w3+BODY_ARMOR], r0
        ld   r0, [w3+BODY_TIMER]      ; it shakes before it goes
        cmp  r0, #30
        jltu @done
        movw w0, #125
        call ahead
        stw  [w3+BODY_VX], w0
        call move_body
        ld   r0, [w3+BODY_HITS]
        test r0, #HIT_LEFT | HIT_RIGHT
        jeq  @done
        mov  r0, #8
        st   [shake], r0
        effect SOUND_BOOM
        call @turn
        ld   r0, [w3+BODY_COUNT]
        sub  r0, #1
        st   [w3+BODY_COUNT], r0
        jne  @done
        mov  r0, #SNAIL_CRAWL
        jmp  @state
@turn:  ld   r0, [w3+BODY_LEFT]
        xor  r0, #1
        st   [w3+BODY_LEFT], r0
        ret

draw_snail:
        mov  r1, #0
        ld   r0, [w3+BODY_STATE]
        cmp  r0, #SNAIL_PEEK
        jne  @roll
        mov  r1, #1
        ld   r0, [FRAME]
        test r0, #16
        jeq  @draw
        mov  r1, #2
        jmp  @draw
@roll:  cmp  r0, #SNAIL_ROLL
        jne  @draw
        mov  r1, #3
        ld   r0, [FRAME]
        test r0, #4
        jeq  @draw
        mov  r1, #4
@draw:  ext  w2, r1
        shlw w2, #8
        shlw w2, #2
        addw w2, #SNAIL_IMAGES
; Draw a 32x32 body. In: w2 = image, w3 = the body.
draw_32x32:
        pushw w3
        ldw  w0, [w3+BODY_X]
        sarw w0, #6
        subw w0, #16
        ldw  w1, [w3+BODY_Y]
        sarw w1, #6
        subw w1, #32
        pushw w0
        pushw w1
        mov  r0, #SPRITE_32X32
        call body_look
        popw w1
        popw w0
        call put_sprite
        popw w3
        ret

; ---- The eel. It swims from one side to the other, out of six pipes. Only its head can be hurt.

EEL_HIDE     = 0
EEL_SWIM     = 1
EEL_PARTS    = 6                      ; behind the head
EEL_GAP      = 5                      ; frames from one part to the next
EEL_END      = 104                    ; frames until its tail is gone

eel_heights: .byte 40, 72, 106, 72    ; bottoms of the pipes, in pixels

move_eel:
        ld   r0, [arena]
        cmp  r0, #2
        jne  @done
        call count_up
        ld   r0, [w3+BODY_STATE]
        cmp  r0, #EEL_SWIM
        jeq  @swim
        mov  r0, #1
        st   [w3+BODY_ARMOR], r0
        ld   r0, [w3+BODY_TIMER]
        cmp  r0, #1
        jne  @warn
        ld   r0, [RANDOM]             ; which pipe
        mov  r1, r0
        and  r1, #1
        st   [w3+BODY_LEFT], r1
        shr  r0, #3
        and  r0, #3
        ext  w0, r0
        addw w0, #eel_heights
        ld   r0, [w0]
        ext  w0, r0
        shlw w0, #6
        stw  [w3+BODY_HOME_Y], w0
        jmp  @place
@warn:  test r0, #7                   ; bubbles show where it will come from
        jne  @wait
        call bubble
@wait:  ld   r0, [w3+BODY_TIMER]
        cmp  r0, #56
        jltu @place
        mov  r0, #EEL_SWIM
        st   [w3+BODY_STATE], r0
        mov  r0, #0
        st   [w3+BODY_TIMER], r0
@place: mov  r0, #0
        jmp  eel_place

@swim:  mov  r0, #0
        st   [w3+BODY_ARMOR], r0
        ld   r0, [w3+BODY_HEALTH]     ; faster once half beaten
        cmp  r0, #EEL_HEALTH / 2
        jgtu @calm
        ld   r0, [FRAME]
        and  r0, #1
        jeq  @calm
        call count_up
@calm:  ld   r0, [w3+BODY_TIMER]
        cmp  r0, #EEL_END
        jltu @parts
        mov  r0, #EEL_HIDE
        st   [w3+BODY_STATE], r0
        mov  r0, #0
        st   [w3+BODY_TIMER], r0
@done:  ret
@parts: mov  r2, r0
        and  r2, #31                  ; it drips
        cmp  r2, #20
        jne  @touch
        call eel_place
        ld   r0, [w3+BODY_HEALTH]
        cmp  r0, #EEL_HEALTH / 2
        jgtu @touch
        movw w0, #0
        movw w1, #-60
        call shoot_glob
@touch: pushw w2
        mov  r4, #EEL_PARTS
@part:  call eel_part
        jltu @next                    ; still in the pipe
        call touch_hero
@next:  sub  r4, #1
        jne  @part
        call eel_part                 ; the head last, so that the body is left there
        popw w2
        ret

; Move the body to where a part of the eel is. In: r4 = the part, 0 for the head.
; Out: C=1 if it has not come out yet.
eel_part:
        mov  r0, r4
        mov  r1, #EEL_GAP
        mul  w1, r0, r1
        ld   r0, [w3+BODY_TIMER]
        sub  r0, r2
        jltu @done
        call eel_place
        cmp  r0, r0
@done:  ret

; Move the body to where the eel's head is after some time. In: r0 = frames.
eel_place:
        pushw w2
        mov  r4, r0
        ext  w0, r4                   ; 2 pixels a frame, from 8 pixels outside
        shlw w0, #7
        ld   r2, [w3+BODY_LEFT]
        test r2, r2
        jeq  @right
        movw w1, #136 * PIXEL
        subw w1, w0
        jmp  @set
@right: movw w1, w0
        subw w1, #8 * PIXEL
@set:   stw  [w3+BODY_X], w1
        mov  r0, r4
        mov  r1, r4
        shl  r0, #1
        add  r0, r1
        call sine_of
        shlw w0, #2                   ; up to 8 pixels up and down
        ldw  w1, [w3+BODY_HOME_Y]
        addw w1, w0
        stw  [w3+BODY_Y], w1
        popw w2
        ret

; A bubble at the pipe that the eel will come from.
bubble: pushw w2
        movw w0, #18 * PIXEL
        mov  r4, #30
        ld   r2, [w3+BODY_LEFT]
        test r2, r2
        jeq  @side
        movw w0, #110 * PIXEL
        mov  r4, #-30
@side:  mov  r5, #-20
        ldw  w1, [w3+BODY_HOME_Y]
        subw w1, #7 * PIXEL
        call add_puff
        effect SOUND_TICK
        popw w2
        ret

draw_eel:
        ld   r0, [w3+BODY_STATE]
        cmp  r0, #EEL_SWIM
        jne  @done
        mov  r0, #SPRITE_LAYER0       ; behind the walls
        st   [sprite_layer], r0
        mov  r4, #EEL_PARTS
@part:  call eel_part
        jltu @next
        pushw w2
        mov  r0, r4
        movw w2, #EEL_IMAGES + 3 * 256 ; the tail is thinner
        cmp  r0, #EEL_PARTS - 1
        jgeu @draw
        movw w2, #EEL_IMAGES + 2 * 256
        test r0, r0
        jne  @draw
        movw w2, #EEL_IMAGES
        ld   r0, [FRAME]
        test r0, #16
        jeq  @draw
        movw w2, #EEL_IMAGES + 256    ; its mouth opens and shuts
@draw:  ldw  w0, [w3+BODY_X]
        sarw w0, #6
        subw w0, #8
        ldw  w1, [w3+BODY_Y]
        sarw w1, #6
        subw w1, #15
        call draw_16x16
        popw w2
@next:  sub  r4, #1
        jges @part
        mov  r0, #SPRITE_LAYER2
        st   [sprite_layer], r0
@done:  ret

; ---- The Mistake. Whole, halved or in drops, it leaps at the hero.

move_mistake:
        ld   r0, [arena]
        cmp  r0, #2
        jne  @done
        ld   r0, [w3+BODY_HITS]
        push r0
        call fall
        call move_body
        pop  r1
        ld   r0, [w3+BODY_HITS]
        test r0, #HIT_LEFT | HIT_RIGHT ; bounce off walls
        jeq  @floor
        movw w0, #60
        ld   r2, [w3+BODY_HITS]
        test r2, #HIT_LEFT
        jne  @bounce
        movw w0, #-60
@bounce:
        stw  [w3+BODY_VX], w0
        ld   r0, [w3+BODY_HITS]
@floor: test r0, #HIT_FLOOR
        jeq  @done
        test r1, #HIT_FLOOR
        jne  @rest
        call @slam
@rest:  movw w0, #0
        stw  [w3+BODY_VX], w0
        call face_hero
        call count_up
        ld   r1, [w3]                 ; the smaller, the quicker
        cmp  r1, #MISTAKE
        jeq  @large
        cmp  r0, #34
        jltu @done
        jmp  @leap
@large: cmp  r0, #48
        jltu @done
@leap:  mov  r0, #0
        st   [w3+BODY_TIMER], r0
        ld   r0, [w3+BODY_COUNT]      ; every third leap is a high one
        add  r0, #1
        cmp  r0, #3
        jltu @count
        mov  r0, #0
@count: st   [w3+BODY_COUNT], r0
        test r0, r0
        movw w1, #-180
        jne  @go
        movw w1, #-255
@go:    stw  [w3+BODY_VY], w1
        call hero_offset              ; to land near the hero
        movw w1, w0
        shlw w1, #1
        cmpw w1, #110
        jles @most
        movw w1, #110
@most:  cmpw w1, #-110
        jges @speed
        movw w1, #-110
@speed: stw  [w3+BODY_VX], w1
@done:  ret

@slam:  ld   r0, [w3]                 ; only the whole one shakes the room
        cmp  r0, #MISTAKE
        jne  @done
        mov  r0, #12
        st   [shake], r0
        effect SOUND_BOOM
        ld   r0, [w3+BODY_COUNT]
        test r0, r0
        jne  @done
        movw w0, #-90
        movw w1, #-130
        call shoot_glob
        movw w0, #90
        movw w1, #-130
        jmp  shoot_glob

draw_mistake:
        ld   r0, [w3]
        cmp  r0, #MISTAKE_DROP
        jeq  @drop
        movw w2, #MISTAKE_IMAGES
        cmp  r0, #MISTAKE
        jeq  @pose
        movw w2, #MISTAKE_IMAGES + 2 * 1024
@pose:  ld   r0, [w3+BODY_HITS]
        test r0, #HIT_FLOOR
        jne  draw_32x32
        addw w2, #1024
        jmp  draw_32x32
@drop:  movw w2, #DROP_IMAGES
        ld   r0, [w3+BODY_HITS]
        test r0, #HIT_FLOOR
        jne  @draw
        addw w2, #256
@draw:  ldw  w0, [w3+BODY_X]
        sarw w0, #6
        subw w0, #8
        ldw  w1, [w3+BODY_Y]
        sarw w1, #6
        subw w1, #16
        jmp  draw_16x16
