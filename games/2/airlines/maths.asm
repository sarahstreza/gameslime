; Vectors: three floating-point numbers, for east, up and north.

RADIANS = 0.0000958737992             ; in one step of an angle, of which 65,536 are a full turn

; Add up a direction times (p0, p1, p2). In: `axis`, the address of three numbers. Changes p7.
        .macro along sum, axis
        ldp  \sum, [\axis]
        mulf \sum, p0
        ldp  p7, [\axis + 4]
        mulf p7, p1
        addf \sum, p7
        ldp  p7, [\axis + 8]
        mulf p7, p2
        addf \sum, p7
        .endm

        .macro load_vector place
        ldp  p0, [\place]
        ldp  p1, [\place + 4]
        ldp  p2, [\place + 8]
        .endm

        .macro keep_vector place
        stp  [\place], p0
        stp  [\place + 4], p1
        stp  [\place + 8], p2
        .endm

; Keep a number between two others.
        .macro limit number, least, most
        cmpf \number, #\most
        jles @not_over
        movf \number, #\most
@not_over:
        cmpf \number, #\least
        jges @not_under
        movf \number, #\least
@not_under:
        .endm

; Move the number at an address toward another one. In: p0 = where to, `step` is a share from 0 to 1.
; Out: p0 = the new number. Changes p1.
        .macro ease place, step
        ldp  p1, [\place]
        subf p0, p1
        mulf p0, #\step
        addf p0, p1
        stp  [\place], p0
        .endm

; The angles that the 3D unit needs for something that points somewhere.
; In: p4 = three vectors after each other: right, up and ahead. p5 = where the three angles go.
; Changes p0 to p3.
find_angles:
        ldp  p0, [p4 + 24]
        ldp  p1, [p4 + 32]
        atan2 r7, p0, p1
        stw  [p5 + 2], r7
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p1, p0
        ldp  p0, [p4 + 28]
        atan2 r7, p0, p1
        stw  [p5], r7
        ldp  p0, [p4 + 4]
        negf p0
        ldp  p1, [p4 + 16]
        atan2 r7, p0, p1
        stw  [p5 + 4], r7
        ret

; Vectors for a heading and how far up it points, without a roll.
; In: r0 = the heading, r1 = the angle up, p4 = where the three vectors go. Changes p0 to p3 and p5 to p7.
set_axes:
        mov  r14, r0
        mov  r15, r1
        sin  p0, r14                  ; the heading
        cos  p1, r14
        sin  p2, r15
        cos  p3, r15
        stp  [p4], p1                 ; right
        movf p5, #0
        stp  [p4 + 4], p5
        movp p5, p0
        negf p5
        stp  [p4 + 8], p5
        movp p5, p2                   ; up
        negf p5
        movp p6, p5
        mulf p5, p0
        stp  [p4 + 12], p5
        stp  [p4 + 16], p3
        mulf p6, p1
        stp  [p4 + 20], p6
        mulf p0, p3                   ; ahead
        stp  [p4 + 24], p0
        stp  [p4 + 28], p2
        mulf p1, p3
        stp  [p4 + 32], p1
        ret
