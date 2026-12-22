; The player.

FULL_HEALTH  = 100
SLIME_BASE   = 10                     ; from the top of its picture to its middle

        .var slime_x, 2               ; its middle, in 1/256ths of a pixel
        .var slime_y, 2
        .var facing, 2                ; the direction it last moved in
        .var moving, 1
        .var touch_damage, 1          ; from everyone who touches it this frame
        .var hurt_timer, 1            ; frames until touching hurts again
        .var red_timer, 1             ; frames left to look hurt

; In 1/256ths of a pixel per frame, for each level of Wobble: straight, and along each axis of a diagonal.
slime_speeds: .word 176, 124,  196, 139,  216, 153,  236, 167,  256, 181,  280, 198

; Directions for up, middle and down, each with left, middle and right.
facings:
        .byte -45, -45, 0, -63, 45, -45
        .byte -63, 0, 63, 0, 63, 0
        .byte -45, 45, 0, 63, 45, 45

start_slime:
        movw w0, #128 * 256 + 128
        stw  [slime_x], w0
        stw  [slime_y], w0
        movw w0, #63                  ; to the right
        stw  [facing], w0
        mov  r0, #FULL_HEALTH
        st   [health], r0
        st   [most_health], r0
        mov  r0, #0
        st   [red_timer], r0
        st   [hurt_timer], r0

; Keep the slime in the middle of the screen.
move_camera:
        ld   r0, [slime_x + 1]
        sub  r0, #MIDDLE
        st   [camera_x], r0
        ld   r0, [slime_y + 1]
        sub  r0, #MIDDLE
        st   [camera_y], r0
        ret

run_slime:
        pushw w2
        pushw w3
        ld   r0, [pad_held]
        mov  r6, #1                   ; 0 left, 1 middle, 2 right
        mov  r7, #1                   ; 0 up, 1 middle, 2 down
        test r0, #PAD_LEFT
        jeq  @right
        sub  r6, #1
@right: test r0, #PAD_RIGHT
        jeq  @up
        add  r6, #1
@up:    test r0, #PAD_UP
        jeq  @down
        sub  r7, #1
@down:  test r0, #PAD_DOWN
        jeq  @read
        add  r7, #1
@read:  mov  r0, #0
        st   [moving], r0
        cmp  r6, #1
        jne  @move
        cmp  r7, #1
        jeq  @done
@move:  mov  r0, #1
        st   [moving], r0
        mov  r0, r7                   ; facings has 6 bytes for each row
        shl  r0, #1
        add  r0, r7
        add  r0, r6
        shl  r0, #1
        ext  w0, r0
        addw w0, #facings
        ldw  w0, [w0]
        stw  [facing], w0

        ld   r0, [levels + WOBBLE]
        ext  w2, r0
        shlw w2, #2
        addw w2, #slime_speeds
        cmp  r6, #1
        jeq  @straight
        cmp  r7, #1
        jeq  @straight
        addw w2, #2                   ; a diagonal
@straight:
        ldw  w2, [w2]
        ldw  w0, [slime_x]
        cmp  r6, #1
        jeq  @across
        jltu @left
        addw w0, w2
        jmp  @across
@left:  subw w0, w2
@across:
        stw  [slime_x], w0
        ldw  w0, [slime_y]
        cmp  r7, #1
        jeq  @along
        jltu @higher
        addw w0, w2
        jmp  @along
@higher:
        subw w0, w2
@along: stw  [slime_y], w0
@done:  call move_camera
        popw w3
        popw w2
        ret

; A big heart mends by itself: 1 health every 5 seconds, or every second at level 5.
; Runs once a second.
mend:   ld   r2, [levels + HEART]
        test r2, r2
        jeq  @done
        mov  r1, #6
        sub  r1, r2
        mov  r2, r1
        ldw  w0, [seconds]
        mod  r0, w0, r2
        test r0, r0
        jne  @done
        mov  r0, #1
        jmp  heal
@done:  ret

; In: r0 = health to add.
heal:   ld   r1, [health]
        ld   r2, [most_health]
        add  r0, r1
        jltu @full                    ; it carried
        cmp  r0, r2
        jleu @store
@full:  mov  r0, r2
@store: st   [health], r0
        ret

MOST_TOUCH   = 12                     ; so that a crowd hurts, but not all at once
TOUCH_FRAMES = 12

; Hurt the slime for everyone who touches it.
take_damage:
        ld   r0, [red_timer]
        test r0, r0
        jeq  @touch
        sub  r0, #1
        st   [red_timer], r0
@touch: ld   r0, [hurt_timer]
        test r0, r0
        jeq  @ready
        sub  r0, #1
        st   [hurt_timer], r0
        ret
@ready: ld   r0, [touch_damage]
        test r0, r0
        jeq  @done
        mov  r1, #TOUCH_FRAMES
        st   [hurt_timer], r1
        cmp  r0, #MOST_TOUCH
        jleu hurt_slime
        mov  r0, #MOST_TOUCH
        jmp  hurt_slime
@done:  ret

; In: r0 = damage.
hurt_slime:
        ld   r1, [state]
        cmp  r1, #STATE_PLAY
        jne  @done
        mov  r1, #6
        st   [red_timer], r1
        ld   r1, [health]
        sub  r1, r0
        jgtu @lives
        mov  r0, #0
        st   [health], r0
        effect SOUND_SPLAT
        mov  r0, #20
        st   [shake], r0
        mov  r0, #0
        jmp  end_run
@lives: st   [health], r1
        effect SOUND_HURT
@done:  ret

slime_steps: .byte 0, 1, 0, 2         ; pictures while it hops along

draw_slime:
        ld   r0, [health]
        test r0, r0
        jeq  @gone
        ldw  w0, [ticks]
        ld   r2, [moving]
        test r2, r2
        jeq  @rest
        shrw w0, #3
        and  r0, #3
        ext  w0, r0
        addw w0, #slime_steps
        ld   r0, [w0]
        jmp  @image
@rest:  and  r0, #127                 ; it breathes, and blinks every 2 seconds
        cmp  r0, #6
        jltu @blink
        shr  r0, #5
        and  r0, #1
        jmp  @image
@blink: mov  r0, #3
@image: add  r0, #hi(SLIME_IMAGES)
        st   [sprites + SLIME_SPRITE * 8 + SPRITE_IMAGE + 1], r0
        mov  r0, #MIDDLE - 8
        st   [sprites + SLIME_SPRITE * 8 + SPRITE_X], r0
        mov  r0, #MIDDLE - SLIME_BASE
        st   [sprites + SLIME_SPRITE * 8 + SPRITE_Y], r0
        mov  r0, #SPRITE_ON | SPRITE_16X16
        ld   r1, [facing]
        test r1, r1
        jges @attr
        or   r0, #SPRITE_FLIP_X
@attr:  st   [sprites + SLIME_SPRITE * 8 + SPRITE_ATTR], r0
        mov  r0, #0
        ld   r1, [red_timer]
        test r1, r1
        jeq  @color
        mov  r0, #RED_LOOK
@color: st   [sprites + SLIME_SPRITE * 8 + SPRITE_COLOR], r0

        ; The bar under it: 16 pixels in two halves.
        ld   r0, [health]
        ld   r1, [most_health]
        mov  r2, r1
        mov  r3, #16
        mul  w0, r0, r3
        div  w0, w0, r2
        test r0, r0
        jne  @some
        mov  r0, #1
@some:  mov  r1, #0
        cmp  r0, #8
        jleu @halves
        mov  r1, r0
        sub  r1, #8
        mov  r0, #8
@halves:
        mov  r2, r1
        call @half
        stw  [sprites + HEALTH_SPRITE * 8 + SPRITE_IMAGE], w0
        mov  r0, r2
        call @half
        stw  [sprites + HEALTH_SPRITE * 8 + 8 + SPRITE_IMAGE], w0
        mov  r0, #MIDDLE - 8
        st   [sprites + HEALTH_SPRITE * 8 + SPRITE_X], r0
        mov  r0, #MIDDLE
        st   [sprites + HEALTH_SPRITE * 8 + 8 + SPRITE_X], r0
        mov  r0, #MIDDLE + 8
        st   [sprites + HEALTH_SPRITE * 8 + SPRITE_Y], r0
        st   [sprites + HEALTH_SPRITE * 8 + 8 + SPRITE_Y], r0
        mov  r0, #SPRITE_ON | SPRITE_8X8
        st   [sprites + HEALTH_SPRITE * 8 + SPRITE_ATTR], r0
        st   [sprites + HEALTH_SPRITE * 8 + 8 + SPRITE_ATTR], r0
        ret

; In: r0 = pixels full, 0 to 8. Out: w0 = the picture.
@half:  ext  w0, r0
        shlw w0, #6
        addw w0, #HEALTH_IMAGES
        ret

; Only a splash is left of it.
@gone:  mov  r0, #0
        st   [sprites + HEALTH_SPRITE * 8 + SPRITE_ATTR], r0
        st   [sprites + HEALTH_SPRITE * 8 + 8 + SPRITE_ATTR], r0
        fill_bytes 0, 4 * 8, to=ram(sprites + PUDDLE_SPRITE * 8)
        fill_bytes 0, MOST_DROPLETS * 8, to=ram(sprites + FIRST_DROPLET * 8)
        ld   r0, [end_timer]
        mov  r1, #GEYSER_IMAGES + 2 * 1024 >> 8
        cmp  r0, #END_FRAMES - 12
        jltu @splash
        mov  r1, #GEYSER_IMAGES + 1024 >> 8
@splash:
        cmp  r0, #END_FRAMES - 40
        jgeu @splashing
        mov  r0, #0
        st   [sprites + SLIME_SPRITE * 8 + SPRITE_ATTR], r0
        ret
@splashing:
        st   [sprites + SLIME_SPRITE * 8 + SPRITE_IMAGE + 1], r1
        mov  r0, #MIDDLE - 16
        st   [sprites + SLIME_SPRITE * 8 + SPRITE_X], r0
        mov  r0, #MIDDLE - 22
        st   [sprites + SLIME_SPRITE * 8 + SPRITE_Y], r0
        mov  r0, #SPRITE_ON | SPRITE_32X32
        st   [sprites + SLIME_SPRITE * 8 + SPRITE_ATTR], r0
        mov  r0, #0
        st   [sprites + SLIME_SPRITE * 8 + SPRITE_COLOR], r0
        ret
