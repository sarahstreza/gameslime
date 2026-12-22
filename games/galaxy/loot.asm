; What a destroyed ship leaves behind: jars of goods, for whoever flies over them. Only the player
; bothers.

JAR_KIND      = BODY_KIND             ; its good plus 1
JAR_TONS      = 1
JAR_LIFE      = 12                    ; 16 bits: frames until it is lost
JAR_SIZE      = 14
JARS          = 4
JAR_FRAMES    = 1500
JAR_REACH     = 16                    ; pixels from the player's center to pick it up

        .var jars, JARS * JAR_SIZE
        .var next_jar, 1

; Leave a jar where a ship was, three times in four. In: w2 = ship.
drop_jar:
        ld   r0, [RANDOM]
        cmp  r0, #64
        jltu @none
        pushw w3
        ld   r0, [next_jar]           ; when all are out, the oldest is lost
        add  r0, #1
        and  r0, #JARS - 1
        st   [next_jar], r0
        mov  r1, #JAR_SIZE
        mul  w0, r0, r1
        addw w0, #jars
        movw w3, w0

        mov  r0, #GOODS
        call random_below
        ld   r1, [w2+SHIP_JOB]
        cmp  r1, #JOB_TRADE
        jeq  @kind
        ld   r1, [w2+SHIP_SIDE]       ; Skimmers mostly carry what the Accord forbids
        cmp  r1, #SIDE_SKIMMER
        jne  @kind
        ld   r1, [RANDOM]
        and  r1, #1
        jeq  @kind
        mov  r0, #GOOD_FERMENT
@kind:  add  r0, #1
        st   [w3+JAR_KIND], r0
        ld   r0, [w2+SHIP_HULL]
        call hull_row
        ld   r0, [w0+HULL_CARGO]
        shr  r0, #3
        add  r0, #1
        call random_below
        add  r0, #1
        st   [w3+JAR_TONS], r0
        ldw  w0, [w2+BODY_X]
        stw  [w3+BODY_X], w0
        ldw  w0, [w2+BODY_X + 2]      ; the third byte of X, and the first of Y
        stw  [w3+BODY_X + 2], w0
        ldw  w0, [w2+BODY_Y + 1]
        stw  [w3+BODY_Y + 1], w0
        ldw  w0, [w2+BODY_VX]         ; it drifts more slowly than the ship flew
        sarw w0, #3
        stw  [w3+BODY_VX], w0
        ldw  w0, [w2+BODY_VY]
        sarw w0, #3
        stw  [w3+BODY_VY], w0
        movw w0, #JAR_FRAMES
        stw  [w3+JAR_LIFE], w0
        popw w3
@none:  ret

; Move, draw and pick up every jar.
run_jars:
        pushw w2
        pushw w3
        movw w2, #jars
        movw w3, #sprites + sprites_jar * 8
@next:  ld   r0, [w2+JAR_KIND]
        test r0, r0
        jeq  @hide
        ldw  w0, [w2+JAR_LIFE]
        subw w0, #1
        stw  [w2+JAR_LIFE], w0
        jeq  @lost
        call move_body
        call pick_up
        jeq  @lost
        call draw_jar
        jmp  @done
@lost:  mov  r0, #0
        st   [w2+JAR_KIND], r0
@hide:  st   [w3+SPRITE_ATTR], r0
@done:  addw w3, #8
        addw w2, #JAR_SIZE
        cmpw w2, #jars + JARS * JAR_SIZE
        jne  @next
        popw w3
        popw w2
        ret

; Take a jar if the player is over it and has room. In: w2 = jar. Out: Z=1 if it is gone.
pick_up:
        ld   r0, [ships + SHIP_HULL]
        test r0, r0
        jeq  @leave
        ldw  w0, [w2+PIXEL_X]
        ldw  w1, [ships + PIXEL_X]
        subw w0, w1
        pushw w2
        ldw  w1, [w2+PIXEL_Y]
        ldw  w2, [ships + PIXEL_Y]
        subw w1, w2
        popw w2
        call distance
        cmpw w0, #JAR_REACH
        jgeu @leave

        pushw w3
        call cargo_total
        ld   r6, [own + OWN_CARGO]
        sub  r6, r0                   ; r6 = the room there is
        jeq  @full
        ld   r0, [w2+JAR_TONS]
        cmp  r0, r6
        jgeu @some
        mov  r6, r0                   ; r6 = the tons to take
@some:  ld   r7, [w2+JAR_KIND]
        sub  r7, #1
        ext  w0, r7
        addw w0, #pilot + PILOT_CARGO
        ld   r2, [w0]
        add  r2, r6
        st   [w0], r2
        call start_message
        movw w0, #@found
        call add_message
        ext  w0, r6
        call add_message_number
        movw w0, #@tons
        call add_message
        mov  r0, r7
        callf add_good_name
        mov  r0, #SOUND_JAR
        call play_sound
        popw w3
        mov  r0, #0
        test r0, r0
        ret
@full:  popw w3
        ldw  w0, [w2+JAR_LIFE]        ; say so now and then, not in every frame
        and  r0, #127
        jne  @leave
        movw w0, #@no_room
        call show_message
@leave: mov  r0, #1
        test r0, r0
        ret
@found: .byte "Found ", 0
@tons:  .byte " t of ", 0
@no_room: .byte "The hold is full", 0

; It tumbles: 4 pictures, then the same upside down. In: w2 = jar, w3 = sprite.
draw_jar:
        ldw  w0, [w2+PIXEL_X]
        ldw  w1, [camera_x]
        subw w0, w1
        subw w0, #4
        st   [w3+SPRITE_X], r0
        addw w0, #7
        cmpw w0, #135
        jgeu @hide
        ldw  w0, [w2+PIXEL_Y]
        ldw  w1, [camera_y]
        subw w0, w1
        subw w0, #4
        st   [w3+SPRITE_Y], r0
        addw w0, #7
        cmpw w0, #135
        jgeu @hide
        ldw  w0, [w2+JAR_LIFE]
        cmpw w0, #180                 ; about to be lost: it flickers
        jgeu @steady
        test r0, #4
        jeq  @hide
@steady:
        mov  r2, #SPRITE_ON | SPRITE_8X8 | SPRITE_LAYER2
        test r0, #32
        jeq  @upright
        or   r2, #SPRITE_FLIP_X | SPRITE_FLIP_Y
@upright:
        st   [w3+SPRITE_ATTR], r2
        shr  r0, #3
        and  r0, #3
        ext  w0, r0
        shlw w0, #6                   ; 64 bytes to an image
        addw w0, #JAR_IMAGES
        stw  [w3+SPRITE_IMAGE], w0
        mov  r0, #0
        st   [w3+SPRITE_COLOR], r0
        ret
@hide:  mov  r0, #0
        st   [w3+SPRITE_ATTR], r0
        ret
