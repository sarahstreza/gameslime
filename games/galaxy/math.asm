; Directions, distances and random numbers.
;
; A heading is a byte: 0 is up, 64 right, 128 down and 192 left. Y grows downward.

        .macro negate low, high, pair ; pair = 0 - pair, where low and high are its registers
        not  \low
        not  \high
        addw \pair, #1
        .endm

; In: r0 = heading. Out: r0 = how far right a step that way goes, from -127 to 127.
; For how far down it goes, ask about the heading less 64.
sine:
        ext  w0, r0
        addw w0, #sine_table
        ld   r0, [w0]
        ret

sine_table:                           ; 127 x sin(2 pi x i / 256)
        .byte 0, 3, 6, 9, 12, 16, 19, 22, 25, 28, 31, 34, 37, 40, 43, 46
        .byte 49, 51, 54, 57, 60, 63, 65, 68, 71, 73, 76, 78, 81, 83, 85, 88
        .byte 90, 92, 94, 96, 98, 100, 102, 104, 106, 107, 109, 111, 112, 113, 115, 116
        .byte 117, 118, 120, 121, 122, 122, 123, 124, 125, 125, 126, 126, 126, 127, 127, 127
        .byte 127, 127, 127, 127, 126, 126, 126, 125, 125, 124, 123, 122, 122, 121, 120, 118
        .byte 117, 116, 115, 113, 112, 111, 109, 107, 106, 104, 102, 100, 98, 96, 94, 92
        .byte 90, 88, 85, 83, 81, 78, 76, 73, 71, 68, 65, 63, 60, 57, 54, 51
        .byte 49, 46, 43, 40, 37, 34, 31, 28, 25, 22, 19, 16, 12, 9, 6, 3
        .byte 0, -3, -6, -9, -12, -16, -19, -22, -25, -28, -31, -34, -37, -40, -43, -46
        .byte -49, -51, -54, -57, -60, -63, -65, -68, -71, -73, -76, -78, -81, -83, -85, -88
        .byte -90, -92, -94, -96, -98, -100, -102, -104, -106, -107, -109, -111, -112, -113, -115, -116
        .byte -117, -118, -120, -121, -122, -122, -123, -124, -125, -125, -126, -126, -126, -127, -127, -127
        .byte -127, -127, -127, -127, -126, -126, -126, -125, -125, -124, -123, -122, -122, -121, -120, -118
        .byte -117, -116, -115, -113, -112, -111, -109, -107, -106, -104, -102, -100, -98, -96, -94, -92
        .byte -90, -88, -85, -83, -81, -78, -76, -73, -71, -68, -65, -63, -60, -57, -54, -51
        .byte -49, -46, -43, -40, -37, -34, -31, -28, -25, -22, -19, -16, -12, -9, -6, -3

; A step along a heading. In: r0 = heading, r1 = length, up to 127.
; Out: w0 = right and w1 = down, both 127 times too long.
step_along:
        pushw w2
        pushw w3
        mov  r6, r0
        mov  r7, r1
        sub  r0, #64
        call sine
        muls w2, r0, r7
        mov  r0, r6
        call sine
        muls w0, r0, r7
        movw w1, w2
        popw w3
        popw w2
        ret

; The heading toward a point. In: w0 = how far right it is, w1 = how far down. Out: r0 = heading.
heading_to:
        pushw w2
        mov  r4, #0
        test r1, r1
        jges @right
        negate r0, r1, w0
        mov  r4, #1                   ; bit 0: left
@right: test r3, r3
        jlts @shrink_up
        or   r4, #2                   ; bit 1: down
        jmp  @shrink
@shrink_up:
        negate r2, r3, w1
@shrink:                              ; halve both until each fits in a byte
        mov  r5, r1
        or   r5, r3
        jeq  @small
        shrw w0, #1
        shrw w1, #1
        jmp  @shrink
@small: cmp  r0, r2
        jgtu @wide
        test r2, r2
        jeq  @done                    ; the point is here, so any heading will do
        mov  r5, r2
        call @angle
        jmp  @flip
@wide:  mov  r5, r0
        mov  r0, r2
        call @angle
        sub  r0, #64
        neg  r0
@flip:  test r4, #2
        jeq  @side
        sub  r0, #128
        neg  r0
@side:  test r4, #1
        jeq  @done
        neg  r0
@done:  popw w2
        ret
@angle: ext  w0, r0                   ; r0 / r5, at most 1, to an angle of at most 32
        shlw w0, #5
        div  w0, w0, r5
        addw w0, #angles
        ld   r0, [w0]
        ret

angles:                               ; the heading whose slope is i / 32
        .byte 0, 1, 3, 4, 5, 6, 8, 9, 10, 11, 12, 13, 15, 16, 17, 18
        .byte 19, 20, 21, 22, 23, 24, 25, 25, 26, 27, 28, 29, 29, 30, 31, 31
        .byte 32

; Roughly how far a point is: the longer side plus 3/8 of the shorter.
; In: w0 = how far right it is, w1 = how far down. Out: w0 = distance, up to 7% off.
distance:
        test r1, r1
        jges @x
        negate r0, r1, w0
@x:     test r3, r3
        jges @y
        negate r2, r3, w1
@y:     cmpw w0, w1
        jgeu @sorted
        pushw w0
        movw w0, w1
        popw w1
@sorted:
        shrw w1, #2
        addw w0, w1
        shrw w1, #1
        addw w0, w1
        ret

; In: r0 = a limit, 1-255. Out: r0 = a random number below it.
random_below:
        ld   r1, [RANDOM]
        mul  w0, r0, r1
        mov  r0, r1
        ret

; Which picture shows a heading. In: r0 = heading. Out: r0 = its number, r1 = flips for SPRITE_ATTR.
heading_look:
        add  r0, #4
        shr  r0, #3
        ext  w0, r0
        addw w0, #heading_looks
        ld   r0, [w0]
        mov  r1, r0
        and  r0, #15
        shr  r1, #2
        and  r1, #SPRITE_FLIP_X | SPRITE_FLIP_Y
        ret

; Which picture shows each 32nd of a turn: its number, plus 4 x the flips for SPRITE_ATTR.
heading_looks:
        .byte 0, 1, 2, 3, 4, 5, 6, 7, 8, 71, 70, 69, 68, 67, 66, 65
        .byte 64, 97, 98, 99, 100, 101, 102, 103, 40, 39, 38, 37, 36, 35, 34, 33
