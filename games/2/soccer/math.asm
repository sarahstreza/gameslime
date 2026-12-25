; Small sums that the whole game uses. Numbers on the pitch are in meters and seconds: x goes along the
; pitch, z across it and y up. Angles are 0 along z, and grow toward x.

STEP = 1.0 / 60.0                     ; seconds in a frame

; How long the way (\x, \z) is. Changes \other.
        .macro length to, x, z, other
        movp \to, \x
        mulf \to, \to
        movp \other, \z
        mulf \other, \other
        addf \to, \other
        sqrt \to, \to
        .endm

; The same without the square root.
        .macro square to, x, z, other
        movp \to, \x
        mulf \to, \to
        movp \other, \z
        mulf \other, \other
        addf \to, \other
        .endm

; Keep a number between two others.
        .macro limit number, low, high
        cmpf \number, #\high
        jles @not_over
        movf \number, #\high
@not_over:
        cmpf \number, #\low
        jges @not_under
        movf \number, #\low
@not_under:
        .endm

; The same for whole numbers in a register.
        .macro limit_word number, low, high
        cmp  \number, #\high
        jles @not_over
        mov  \number, #\high
@not_over:
        cmp  \number, #\low
        jges @not_under
        mov  \number, #\low
@not_under:
        .endm

; A random number from 0 to 1 in a pair, whose low half is `low`.
        .macro random_part to, low
        ldw  \low, [RANDOM]
        ext  \to, \low
        itof \to, \to
        divf \to, #65536.0
        .endm

; One from -1 to 1.
        .macro random_side to, low
        ldw  \low, [RANDOM]
        exts \to, \low
        itof \to, \to
        divf \to, #32768.0
        .endm

; The address of a record: \to = \start + \number * 2^\shift.
        .macro record to, number, shift, start
        ext  \to, \number
        shlp \to, #\shift
        addp \to, #\start
        .endm

; Move a number in memory toward another one by a share of the way. Changes p0 and p1.
; In: p0 = where to.
        .macro ease place, share
        ldp  p1, [\place]
        subf p0, p1
        mulf p0, #\share
        addf p1, p0
        stp  [\place], p1
        .endm
