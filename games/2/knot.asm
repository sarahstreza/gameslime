; A knot of 1,000 points turns in 3D. Measures how long the CPU takes to turn them all and find where
; they are on the screen, which is what a 3D game does with the corners of its shapes.
; Run it with: slime run games/2/knot.slime --frames 120
        .console 2
        .title "Knot"
        .id    "knot"
        .reset start

POINTS   = 1000
PICTURES = 6
DISTANCE = 8.0                        ; from the eye to the middle; the knot reaches 3 from it
ZOOM     = 72.0
SHADES   = 10

        .var points, POINTS * 12      ; x, y, z
        .var placed, POINTS * 8       ; the number of a character, and 1 / distance
        .var matrix, 36               ; three rows: x, y and z of the turned point
        .var turn, 2                  ; the two angles
        .var tip, 2
        .var lines, 2                 ; time taken

start:  call make_knot
        mov  r8, #PICTURES
@picture:
        call make_matrix
        vsync                         ; start at a known time, line 240
        call place_points
        ldw  r0, [LINE]
        sub  r0, #240
        jgeu @same_frame
        add  r0, #320
@same_frame:
        stw  [lines], r0

        call clear_canvas
        call draw_points
        call print_canvas
        ldw  r0, [turn]
        add  r0, #3000
        stw  [turn], r0
        ldw  r0, [tip]
        add  r0, #1300
        stw  [tip], r0
        sub  r8, #1
        jne  @picture

        movp p0, #POINTS
        call print_number
        movp p0, #points_text
        call print
        ldw  r0, [lines]
        ext  p0, r0
        call print_number
        movp p0, #lines_text
        call print
@done:  vsync
        jmp  @done

points_text: .byte " points turned and placed in ", 0
lines_text:  .byte " lines, of the 320 in a frame\n", 0

; The points of a trefoil knot, which goes twice around the middle while it winds 3 times.
make_knot:
        pushp p4
        push r12
        movp p4, #points
        mov  r12, #0
@next:  mov  r1, #65536 / POINTS + 1  ; the last points lie on top of the first
        mul  p0, r12, r1
        mov  r6, r0
        add  r6, r6                   ; r6 = twice the angle
        mov  r7, r6
        add  r7, r0                   ; r7 = three times
        cos  p2, r7
        addf p2, #2
        cos  p0, r6
        mulf p0, p2
        stp  [p4], p0
        sin  p0, r6
        mulf p0, p2
        stp  [p4+4], p0
        sin  p0, r7
        stp  [p4+8], p0
        addp p4, #12
        add  r12, #1
        cmp  r12, #POINTS
        jne  @next
        pop  r12
        popp p4
        ret

; Turn around y, then tip around x. The first two rows include the zoom.
make_matrix:
        pushp p4
        pushp p5
        ldw  r0, [turn]
        ldw  r1, [tip]
        sin  p2, r0                   ; p2, p3 = sine and cosine of the turn
        cos  p3, r0
        sin  p4, r1                   ; p4, p5 = of the tip
        cos  p5, r1

        movp p0, p3                   ; cos, 0, sin
        mulf p0, #ZOOM
        stp  [matrix], p0
        movf p0, #0
        stp  [matrix + 4], p0
        movp p0, p2
        mulf p0, #ZOOM
        stp  [matrix + 8], p0

        movp p0, p2                   ; sin(tip) sin, cos(tip), -sin(tip) cos
        mulf p0, p4
        mulf p0, #-ZOOM / 2           ; rows count down, and are twice as tall
        stp  [matrix + 12], p0
        movp p0, p5
        mulf p0, #-ZOOM / 2
        stp  [matrix + 16], p0
        movp p0, p3
        mulf p0, p4
        mulf p0, #ZOOM / 2
        stp  [matrix + 20], p0

        mulf p2, p5                   ; -cos(tip) sin, sin(tip), cos(tip) cos
        negf p2
        stp  [matrix + 24], p2
        stp  [matrix + 28], p4
        mulf p3, p5
        stp  [matrix + 32], p3
        popp p5
        popp p4
        ret

        ; p3 = a row of the matrix times the point in p0, p1, p2. Changes p4.
        .macro times_row row
        ldp  p3, [matrix + \row * 12]
        mulf p3, p0
        ldp  p4, [matrix + \row * 12 + 4]
        mulf p4, p1
        addf p3, p4
        ldp  p4, [matrix + \row * 12 + 8]
        mulf p4, p2
        addf p3, p4
        .endm

; The part that is measured.
place_points:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        movp p6, #points
        movp p7, #placed
@next:  ldp  p0, [p6]
        ldp  p1, [p6+4]
        ldp  p2, [p6+8]
        times_row 2
        addf p3, #DISTANCE
        movf p5, #1
        divf p5, p3                   ; p5 = 1 / distance
        times_row 0
        mulf p3, p5
        addf p3, #COLUMNS / 2
        pushp p3
        times_row 1
        mulf p3, p5
        addf p3, #ROWS / 2
        ftoi p3, p3
        shlp p3, #6                   ; 64 columns
        popp p4
        ftoi p4, p4
        addp p3, p4
        stp  [p7], p3
        stp  [p7+4], p5
        addp p6, #12
        addp p7, #8
        cmpp p6, #points + POINTS * 12
        jne  @next
        popp p7
        popp p6
        popp p5
        popp p4
        ret

draw_points:
        pushp p4
        movp p4, #placed
@next:  ldp  p2, [p4+4]
        movp p0, p2                   ; nearer points are brighter
        subf p0, #1 / 11.0
        mulf p0, #SHADES
        divf p0, #1 / 5.0 - 1 / 11.0
        ftoi p0, p0
        addp p0, #shades
        ldb  r0, [p0]
        ldp  p1, [p4]
        call plot
        addp p4, #8
        cmpp p4, #placed + POINTS * 8
        jne  @next
        popp p4
        ret

shades: .byte ".:-=+*o#%@@"

        .include "shared/text.asm"
