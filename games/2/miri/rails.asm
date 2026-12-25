; Rails. One is a line of straight parts, each with a place, a direction and a length. Someone who rides
; it has a part and a distance along it, so loops need nothing special.
;
; A list of rails is laid by a pen that draws from left to right:
;
;       rail 160, 384, 0        ; start at this place, and look to the right
;       lay  4, 0, 24           ; 4 parts of 24 pixels, straight on
;       lay  32, -2048, 11      ; a loop: 32 parts, each turned by 1/32 to the left
;       rails_end

        .macro rail x, y, angle
        .word 1, \x, \y, \angle
        .endm
        .macro lay count, bend, length
        .word 2, \count, \bend, \length
        .endm
        .macro rails_end
        .word 0
        .endm

PART_X      = 0                       ; its start, floating point
PART_Y      = 4
PART_ACROSS = 8                       ; its direction: how far it goes for each pixel of its length
PART_DOWN   = 12
PART_LENGTH = 16
PART_ANGLE  = 20
PART_BEND   = 22                      ; how much it is turned
PART_PREV   = 24                      ; addresses, or 0 at the ends
PART_NEXT   = 28
PART_SIZE   = 32
MOST_PARTS  = 400
LOOP_BEND   = 1024                    ; a part that bends upward by more than this belongs to a loop

        .var parts, MOST_PARTS * PART_SIZE
        .var parts_end, 4             ; the address after the last one
        .var pen_x, 4
        .var pen_y, 4
        .var pen_angle, 2

; In: p0 = a list of rails.
lay_rails:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        movp p7, p0
        movp p6, #parts               ; where the next one goes
        movp p5, #0                   ; the one before it
@next:  ldw  r0, [p7]
        cmp  r0, #1
        jeq  @start
        jltu @end
        ldw  r8, [p7 + 2]             ; how many
@part:  ; Half of the bend comes before each part and half after it, so the ends of a curve fit.
        ldw  r9, [pen_angle]
        ldw  r0, [p7 + 4]
        sar  r0, #1
        add  r9, r0
        cmpp p6, #parts + MOST_PARTS * PART_SIZE
        jne  @room
        brk                           ; too many parts
@room:  stw  [p6 + PART_ANGLE], r9
        ldw  r0, [p7 + 4]
        stw  [p6 + PART_BEND], r0
        ldp  p0, [pen_x]
        stp  [p6 + PART_X], p0
        ldp  p1, [pen_y]
        stp  [p6 + PART_Y], p1
        ldw  r4, [p7 + 6]
        ext  p2, r4
        itof p2, p2
        stp  [p6 + PART_LENGTH], p2
        cos  p3, r9
        stp  [p6 + PART_ACROSS], p3
        mulf p3, p2
        addf p0, p3
        stp  [pen_x], p0
        sin  p3, r9
        stp  [p6 + PART_DOWN], p3
        mulf p3, p2
        addf p1, p3
        stp  [pen_y], p1
        ldw  r0, [p7 + 4]
        ldw  r1, [pen_angle]
        add  r1, r0
        stw  [pen_angle], r1
        movp p0, #0
        stp  [p6 + PART_NEXT], p0
        stp  [p6 + PART_PREV], p5
        cmpp p5, #0
        jeq  @first
        stp  [p5 + PART_NEXT], p6
@first: movp p5, p6
        addp p6, #PART_SIZE
        sub  r8, #1
        jne  @part
        jmp  @done
@start: movp p5, #0
        ldw  r2, [p7 + 2]
        ext  p0, r2
        itof p0, p0
        stp  [pen_x], p0
        ldw  r2, [p7 + 4]
        ext  p0, r2
        itof p0, p0
        stp  [pen_y], p0
        ldw  r0, [p7 + 6]
        stw  [pen_angle], r0
@done:  addp p7, #8
        jmp  @next
@end:   stp  [parts_end], p6
        popp p7
        popp p6
        popp p5
        popp p4
        ret

; ---- Getting on

        .var caught, 4                ; the part that was found
        .var caught_at, 4             ; and how far along it, floating point

; Did a step through the air cross a rail from above? Only rails that go more or less to the right are
; caught, so not the upper half of a loop.
; In: p4 and p5 = her place after the step, p6 and p7 = the step, floating point. Out: Z is 0 if so.
find_rail:
        movp p3, #parts
@next:  ldp  p0, [parts_end]
        cmpp p3, p0
        jeq  @none
        ldp  p0, [p3 + PART_X]
        negf p0
        addf p0, p4                   ; from the start of the part to her
        cmpf p0, #-4.0
        jlts @no
        cmpf p0, #40
        jgts @no
        ldp  p1, [p3 + PART_ACROSS]
        cmpf p1, #0.35
        jlts @no
        ; A loop catches nobody in the air, so she can jump past it.
        ldw  r2, [p3 + PART_BEND]
        cmp  r2, #-LOOP_BEND
        jlts @no
        ldp  p1, [p3 + PART_Y]
        negf p1
        addf p1, p5
        cmpf p1, #-40.0
        jlts @no
        cmpf p1, #40
        jgts @no
        ; How far above the part she is now.
        ldp  p2, [p3 + PART_DOWN]
        mulf p2, p0
        stp  [caught_at], p2
        ldp  p2, [p3 + PART_ACROSS]
        mulf p2, p1
        negf p2
        pushp p3
        ldp  p3, [caught_at]
        addf p2, p3
        popp p3
        cmpf p2, #0.5
        jgts @no
        ; And before the step.
        stp  [caught_at], p2
        ldp  p2, [p3 + PART_DOWN]
        mulf p2, p6
        pushp p0
        ldp  p0, [p3 + PART_ACROSS]
        mulf p0, p7
        subf p2, p0
        ldp  p0, [caught_at]
        subf p0, p2
        cmpf p0, #-0.5
        popp p0
        jlts @no
        ; Is she beside it, or past one of its ends?
        ldp  p2, [p3 + PART_ACROSS]
        mulf p0, p2
        ldp  p2, [p3 + PART_DOWN]
        mulf p1, p2
        addf p0, p1
        cmpf p0, #0
        jlts @no
        ldp  p1, [p3 + PART_LENGTH]
        cmpf p0, p1
        jgts @no
        stp  [caught_at], p0
        stp  [caught], p3
        mov  r0, #1
        test r0, r0
        ret
@no:    addp p3, #PART_SIZE
        jmp  @next
@none:  mov  r0, #0
        test r0, r0
        ret

; Did a step on the ground pass the end of a rail that starts there? That is how loops begin.
; In: p4 and p5 = her place after the step, p6 = the step across. Out: Z is 0 if so.
find_rail_end:
        movp p3, #parts
@next:  ldp  p0, [parts_end]
        cmpp p3, p0
        jeq  @none
        cmpf p6, #0
        jlts @back
        ; Going right, a rail starts with a part that has none before it.
        ldp  p0, [p3 + PART_PREV]
        cmpp p0, #0
        jne  @no
        ldp  p0, [p3 + PART_X]
        ldp  p1, [p3 + PART_Y]
        movp p2, #0
        jmp  @near
@back:  ldp  p0, [p3 + PART_NEXT]
        cmpp p0, #0
        jne  @no
        call @far_end
@near:  stp  [caught_at], p2
        subf p1, p5
        absf p1
        cmpf p1, #5
        jgts @no
        ; Is the end between where she was and where she is?
        negf p0
        addf p0, p4                   ; how far past it she is
        movp p1, p6
        cmpf p1, #0
        jges @right
        negf p0
        negf p1
@right: cmpf p0, #0
        jlts @no
        cmpf p0, p1
        jgts @no
        stp  [caught], p3
        mov  r0, #1
        test r0, r0
        ret
@no:    addp p3, #PART_SIZE
        jmp  @next
@none:  mov  r0, #0
        test r0, r0
        ret

; In: p3 = a part. Out: p0 and p1 = its end, p2 = its length.
@far_end:
        ldp  p2, [p3 + PART_LENGTH]
        ldp  p0, [p3 + PART_ACROSS]
        mulf p0, p2
        ldp  p1, [p3 + PART_X]
        addf p0, p1
        pushp p0
        ldp  p1, [p3 + PART_DOWN]
        mulf p1, p2
        ldp  p0, [p3 + PART_Y]
        addf p1, p0
        popp p0
        ret

; ---- Drawing: each part is a sprite, turned and as long as it has to be

draw_rails:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        ldw  r14, [view_x]
        ldw  r15, [view_y]
        movp p5, #table + RAIL_SPRITES * SPRITE_SIZE
        movp p6, #parts
@next:  ldp  p0, [parts_end]
        cmpp p6, p0
        jeq  @rest
        ldp  p0, [p6 + PART_X]
        floor p0, p0
        sub  r0, r14
        cmp  r0, #-32
        jlts @skip
        cmp  r0, #SCREEN_WIDTH + 32
        jgts @skip
        cmpp p5, #table + (RAIL_SPRITES + RAILS_SHOWN) * SPRITE_SIZE
        jeq  @done
        ; Its middle.
        ldp  p3, [p6 + PART_LENGTH]
        mulf p3, #0.5
        ldp  p0, [p6 + PART_ACROSS]
        mulf p0, p3
        ldp  p1, [p6 + PART_X]
        addf p0, p1
        floor p0, p0
        sub  r0, r14
        sub  r0, #8
        stw  [p5 + SPRITE_X], r0
        ldp  p0, [p6 + PART_DOWN]
        mulf p0, p3
        ldp  p1, [p6 + PART_Y]
        addf p0, p1
        floor p0, p0
        sub  r0, r15
        sub  r0, #1
        stw  [p5 + SPRITE_Y], r0
        ldw  r0, [p6 + PART_ANGLE]
        stw  [p5 + SPRITE_ANGLE], r0
        ; A little longer than it is, so that no gap shows in a bend.
        addf p3, #1
        mulf p3, #2.0 * 256 / 16
        ftoi p3, p3
        stw  [p5 + SPRITE_SCALE_X], r6
        mov  r0, #256
        stw  [p5 + SPRITE_SCALE_Y], r0
        mov  r0, #0
        stw  [p5 + SPRITE_SHEAR], r0
        stw  [p5 + SPRITE_ALPHA], r0
        stw  [p5 + SPRITE_PALETTE], r0
        movp p0, #RAIL_IMAGE
        stp  [p5 + SPRITE_IMAGE], p0
        mov  r0, #16
        stw  [p5 + SPRITE_WIDTH], r0
        mov  r0, #6
        stw  [p5 + SPRITE_HEIGHT], r0
        mov  r0, #MODE_INDEXED | MODE_TRANSFORM | SPRITE_LAYER1
        stw  [p5 + SPRITE_MODE], r0
        addp p5, #SPRITE_SIZE
@skip:  addp p6, #PART_SIZE
        jmp  @next
@rest:  ; The other sprites are off.
        cmpp p5, #table + (RAIL_SPRITES + RAILS_SHOWN) * SPRITE_SIZE
        jeq  @done
        mov  r0, #0
        stw  [p5 + SPRITE_MODE], r0
        addp p5, #SPRITE_SIZE
        jmp  @rest
@done:  popp p7
        popp p6
        popp p5
        popp p4
        ret
