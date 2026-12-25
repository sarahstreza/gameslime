; Small things that fly: drops of slime, sparks and pieces of crates. Nothing touches them.

BIT_X    = 0                          ; floating point
BIT_Y    = 4
BIT_VX   = 8
BIT_VY   = 12
BIT_LEFT = 16                         ; frames that it has left, or 0 if there is none
BIT_KIND = 18                         ; its image
BIT_SIZE = 20

DROP     = 0                          ; three sizes
SPARK    = 3
SPLINTER = 4
BLADE    = 6                          ; 5 is what bars are made of

        .var bits, BITS * BIT_SIZE
        .var next_bit, 2              ; the one to use next, so that the oldest goes first

; Out: r0 = a random number below 256, signed: -128 to 127.
random: ldw  r0, [RANDOM]
        shr  r0, #8
        sub  r0, #128
        ret

        .var throw_x, 4               ; where the next ones start, floating point
        .var throw_y, 4

; Throw one from there. In: r4 = its kind, r5 = its frames, r6 = how wild it is, in 1/128 pixels per
; frame. It goes up more than down. Changes r0 to r3.
throw_bit:
        pushp p4
        ldw  r8, [next_bit]
        add  r8, #1
        cmp  r8, #BITS
        jltu @more
        mov  r8, #0
@more:  stw  [next_bit], r8
        mov  r9, #BIT_SIZE
        mul  p4, r8, r9
        addp p4, #bits
        ldp  p0, [throw_x]
        stp  [p4 + BIT_X], p0
        ldp  p0, [throw_y]
        stp  [p4 + BIT_Y], p0
        stw  [p4 + BIT_KIND], r4
        stw  [p4 + BIT_LEFT], r5
        call random
        muls p0, r0, r6
        itof p0, p0
        mulf p0, #1 / 16384.0
        stp  [p4 + BIT_VX], p0
        call random
        sub  r0, #90
        muls p0, r0, r6
        itof p0, p0
        mulf p0, #1 / 16384.0
        stp  [p4 + BIT_VY], p0
        popp p4
        ret

; Slime splashes off her. In: r0 = how many drops.
splash: push r8
        mov  r8, r0
        call here
@next:  mov  r4, r8
@size:  cmp  r4, #3
        jltu @sized
        sub  r4, #3
        jmp  @size
@sized: mov  r5, #26
        mov  r6, #420
        call throw_bit
        sub  r8, #1
        jne  @next
        pop  r8
        ret
here:   ldp  p0, [hero_x]
        stp  [throw_x], p0
        ldp  p0, [hero_y]
        subf p0, #18
        stp  [throw_y], p0
        ret

; Something good happens to her.
sparkle:
        push r8
        mov  r8, #3
        ldp  p0, [hero_x]
        stp  [throw_x], p0
        ldp  p0, [hero_y]
        subf p0, #14
        stp  [throw_y], p0
@next:  mov  r4, #SPARK
        mov  r5, #20
        mov  r6, #260
        call throw_bit
        sub  r8, #1
        jne  @next
        pop  r8
        ret

; Her blades fly off, one after the other.
throw_blades:
        call here
        ldw  r0, [flourish]
        test r0, r0
        jeq  @feet
        ldp  p0, [throw_y]            ; her feet are up in the air
        subf p0, #28
        stp  [throw_y], p0
@feet:  mov  r4, #BLADE
        mov  r5, #50
        mov  r6, #360
        call throw_bit
        mov  r4, #BLADE
        mov  r5, #50
        mov  r6, #460
        jmp  throw_bit

; Sparks from her wheels.
spark:  ldp  p0, [hero_x]
        stp  [throw_x], p0
        ldp  p0, [hero_y]
        stp  [throw_y], p0
        mov  r4, #SPARK
        mov  r5, #12
        mov  r6, #260
        jmp  throw_bit

; In: p1 = the address in `cells` where the crate was.
scatter_crate:
        push r8
        subp p1, #cells
        movp p0, p1
        shrp p0, #10
        shl  r0, #4
        add  r0, #8
        ext  p0, r0
        itof p0, p0
        stp  [throw_y], p0
        and  r2, #STAGE_STRIDE - 1
        shl  r2, #4
        add  r2, #8
        ext  p0, r2
        itof p0, p0
        stp  [throw_x], p0
        mov  r8, #8
@next:  mov  r4, #SPLINTER
        mov  r5, #32
        mov  r6, #420
        call throw_bit
        sub  r8, #1
        jne  @next
        pop  r8
        ret

; Move and draw all of them.
run_bits:
        pushp p4
        pushp p5
        pushp p6
        movp p4, #bits
        movp p5, #table + BIT_SPRITES * SPRITE_SIZE
        mov  r12, #BITS
@next:  mov  r1, #0
        ldw  r0, [p4 + BIT_LEFT]
        test r0, r0
        jeq  @off
        sub  r0, #1
        stw  [p4 + BIT_LEFT], r0
        ldp  p0, [p4 + BIT_VY]
        addf p0, #0.18
        stp  [p4 + BIT_VY], p0
        ldp  p1, [p4 + BIT_Y]
        addf p0, p1
        stp  [p4 + BIT_Y], p0
        floor p0, p0
        ldw  r1, [view_y]
        sub  r0, r1
        sub  r0, #4
        stw  [p5 + SPRITE_Y], r0
        ldp  p0, [p4 + BIT_VX]
        ldp  p1, [p4 + BIT_X]
        addf p0, p1
        stp  [p4 + BIT_X], p0
        floor p0, p0
        ldw  r1, [view_x]
        sub  r0, r1
        sub  r0, #4
        stw  [p5 + SPRITE_X], r0
        ldw  r0, [p4 + BIT_KIND]
        ext  p0, r0
        shlp p0, #6
        addp p0, #BIT_IMAGES
        stp  [p5 + SPRITE_IMAGE], p0
        mov  r0, #8
        stw  [p5 + SPRITE_WIDTH], r0
        stw  [p5 + SPRITE_HEIGHT], r0
        mov  r0, #0
        stw  [p5 + SPRITE_PALETTE], r0
        mov  r1, #MODE_INDEXED | SPRITE_LAYER1
@off:   stw  [p5 + SPRITE_MODE], r1
        addp p4, #BIT_SIZE
        addp p5, #SPRITE_SIZE
        sub  r12, #1
        jne  @next
        popp p6
        popp p5
        popp p4
        ret
