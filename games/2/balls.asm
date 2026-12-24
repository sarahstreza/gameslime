; Balls of three sizes fall into a room, bounce off its sides and knock each other about.
; Shows off 3D physics in floating point.
; Run it with: slime run games/2/balls.slime --frames 500
;
; The middle of the room is 0, 0, 0. It is 4 across; x goes right, y goes up and z goes away from the
; eye. A second has 60 steps, one for each frame.
        .console 2
        .title "Balls"
        .id    "balls"
        .reset start
        .vblank next_step

BALLS      = 20
WALL       = 2.0                      ; distance of each wall from the middle
GRAVITY    = 5.0 / 60 / 60            ; speeds are per step
BOUNCE     = 0.85                     ; the part of its speed that a bounce leaves
PICTURES   = 10
STEPS_PER_PICTURE = 30
DISTANCE   = 6.0                      ; from the eye to the middle
ZOOM       = 60.0                     ; the front of the room is then 60 columns wide

; Each ball is a record of floating-point numbers.
X        = 0
Y        = 4
Z        = 8
SPEED    = 12                         ; along x, then y and z
RADIUS   = 24
LIGHTNESS = 28                        ; 1 / weight
BALL_SIZE = 32

        .var balls, BALLS * BALL_SIZE
        .var steps, 2                 ; since the last picture
        .var bumps, 4                 ; times that two balls met
        .var normal, 12               ; the direction from one ball to another
        ; For drawing.
        .var first_column, 4
        .var middle_x, 4
        .var middle_y, 4
        .var size, 4                  ; in columns

start:  mov  r0, #2024
        stw  [SEED], r0
        call place_balls
        mov  r0, #INT_VBLANK
        stw  [INT_ENABLE], r0
        mov  r8, #0
@picture:
        ; Drawing takes several frames. Physics goes on in the interrupt, so hold it off meanwhile:
        ; a picture must show one moment.
        call clear_canvas
        call draw_room
        call draw_balls
        call print_canvas
        ei
@wait:  wait
        ldw  r0, [steps]
        cmp  r0, #STEPS_PER_PICTURE
        jltu @wait
        di
        mov  r0, #0
        stw  [steps], r0
        add  r8, #1
        cmp  r8, #PICTURES
        jne  @picture

        ldp  p0, [bumps]
        call print_number
        movp p0, #bumps_text
        call print
@done:  vsync
        jmp  @done

bumps_text: .byte " bumps between balls\n", 0

; Every register that a routine may change has to survive an interrupt.
next_step:
        pushp p0
        pushp p1
        pushp p2
        pushp p3
        call move_balls
        call bump_balls
        ldw  r0, [steps]
        add  r0, #1
        stw  [steps], r0
        popp p3
        popp p2
        popp p1
        popp p0
        reti

; Give every ball a size, a random place in the upper half and a random speed.
place_balls:
        pushp p4
        push r10
        movp p4, #balls
        mov  r10, #0
@next:  ext  p0, r10
        mov  r2, #3
        mod  r0, p0, r2
        ext  p1, r0
        shlp p1, #3
        addp p1, #sizes
        ldp  p0, [p1]
        stp  [p4+RADIUS], p0
        ldp  p0, [p1+4]
        stp  [p4+LIGHTNESS], p0
        movf p2, #1.2
        call random
        stp  [p4+X], p0
        call random
        absf p0
        stp  [p4+Y], p0
        call random
        stp  [p4+Z], p0
        movf p2, #0.06
        call random
        stp  [p4+SPEED+X], p0
        call random
        stp  [p4+SPEED+Y], p0
        call random
        stp  [p4+SPEED+Z], p0
        addp p4, #BALL_SIZE
        add  r10, #1
        cmp  r10, #BALLS
        jne  @next
        pop  r10
        popp p4
        ret

; Radius, then 1 / weight. The weight of a ball of radius 0.5 is 1.
sizes:  .float 0.7,  0.125 / (0.7 * 0.7 * 0.7)
        .float 0.5,  0.125 / (0.5 * 0.5 * 0.5)
        .float 0.35, 0.125 / (0.35 * 0.35 * 0.35)

; In: p2 = limit. Out: p0 = a random number from -p2 to p2. Keeps p2.
random:
        ldw  r0, [RANDOM]
        exts p0, r0
        itof p0, p0
        divf p0, #32768
        mulf p0, p2
        ret

; Let every ball fall and fly for one step, and bounce it off the walls.
move_balls:
        pushp p4
        push r10
        movp p4, #balls
        mov  r10, #BALLS
@next:  ldp  p0, [p4+SPEED+Y]
        subf p0, #GRAVITY
        stp  [p4+SPEED+Y], p0
        movp p0, p4
        ldp  p3, [p4+RADIUS]
        call move_axis                ; x, y and z are alike
        addp p0, #4
        call move_axis
        addp p0, #4
        call move_axis
        addp p4, #BALL_SIZE
        sub  r10, #1
        jne  @next
        pop  r10
        popp p4
        ret

; In: p0 = address of a coordinate, with its speed 12 bytes later; p3 = radius. Keeps p0 and p3.
move_axis:
        pushp p4
        ldp  p1, [p0]                 ; p1 = place, p2 = speed
        ldp  p2, [p0+SPEED]
        addf p1, p2
        movf p4, #WALL                ; the farthest that the ball's middle can go
        subf p4, p3
        cmpf p1, p4
        jles @not_high
        movp p1, p4
        absf p2
        negf p2
        mulf p2, #BOUNCE
@not_high:
        negf p4
        cmpf p1, p4
        jges @not_low
        movp p1, p4
        absf p2
        mulf p2, #BOUNCE
@not_low:
        stp  [p0], p1
        stp  [p0+SPEED], p2
        popp p4
        ret

; Look at every two balls once.
bump_balls:
        pushp p4
        pushp p5
        movp p4, #balls
@first: movp p5, p4
@second:
        addp p5, #BALL_SIZE
        cmpp p5, #balls + BALLS * BALL_SIZE
        jeq  @last
        call bump
        jmp  @second
@last:  addp p4, #BALL_SIZE
        cmpp p4, #balls + (BALLS - 1) * BALL_SIZE
        jne  @first
        popp p5
        popp p4
        ret

; If two balls touch, push them apart and make them bounce.
; In: p4, p5 = the balls.
bump:
        ldp  p0, [p5+X]               ; normal = second place - first place
        ldp  p1, [p4+X]
        subf p0, p1
        stp  [normal+X], p0
        mulf p0, p0
        ldp  p2, [p5+Y]
        ldp  p1, [p4+Y]
        subf p2, p1
        stp  [normal+Y], p2
        mulf p2, p2
        addf p0, p2
        ldp  p2, [p5+Z]
        ldp  p1, [p4+Z]
        subf p2, p1
        stp  [normal+Z], p2
        mulf p2, p2
        addf p0, p2                   ; p0 = distance squared
        ldp  p1, [p4+RADIUS]
        ldp  p2, [p5+RADIUS]
        addf p1, p2                   ; p1 = distance at which they touch
        movp p2, p1
        mulf p2, p2
        cmpf p0, p2
        jges @apart
        cmpf p0, #0.0001
        jles @apart                   ; in the same place, so there is no direction

        pushp p6
        pushp p7
        sqrt p0, p0
        movf p2, #1                   ; make the normal 1 long
        divf p2, p0
        subf p1, p0                   ; p1 = how deep they overlap
        movp p0, #normal
        call scale

        ; Lighter balls move more.
        ldp  p6, [p4+LIGHTNESS]
        ldp  p7, [p5+LIGHTNESS]
        movp p3, p6
        addf p3, p7
        movf p2, #1
        divf p2, p3                   ; p2 = 1 / both together
        mulf p6, p2
        mulf p7, p2
        movp p2, p1
        mulf p2, p7
        movp p0, p5
        call add_normal
        movp p2, p1
        mulf p2, p6
        negf p2
        movp p0, p4
        call add_normal

        ; How fast they come together, along the normal.
        movf p1, #0
        movp p3, #0
@axis:  movp p0, p5
        addp p0, p3
        ldp  p2, [p0+SPEED]
        movp p0, p4
        addp p0, p3
        ldp  p0, [p0+SPEED]
        subf p2, p0
        movp p0, p3
        addp p0, #normal
        ldp  p0, [p0]
        mulf p2, p0
        addf p1, p2
        addp p3, #4
        cmpp p3, #12
        jne  @axis
        cmpf p1, #0
        jges @leaving                 ; they already move apart

        mulf p1, #-1 - BOUNCE
        movp p2, p1
        mulf p2, p7
        movp p0, p5
        addp p0, #SPEED
        call add_normal
        movp p2, p1
        mulf p2, p6
        negf p2
        movp p0, p4
        addp p0, #SPEED
        call add_normal
        ldp  p0, [bumps]
        addp p0, #1
        stp  [bumps], p0
@leaving:
        popp p7
        popp p6
@apart: ret

; Multiply three numbers.
; In: p0 = their address, p2 = what to multiply by. Keeps p1 and p2.
scale:
        mov  r7, #3
        pushp p4
@next:  ldp  p4, [p0]
        mulf p4, p2
        stp  [p0], p4
        addp p0, #4
        sub  r7, #1
        jne  @next
        popp p4
        ret

; Add a multiple of the normal to three numbers.
; In: p0 = their address, p2 = how many normals. Keeps p1 and p2.
add_normal:
        pushp p4
        pushp p5
        pushp p6
        movp p5, #normal
        mov  r7, #3
@next:  ldp  p4, [p5]
        mulf p4, p2
        ldp  p6, [p0]
        addf p4, p6
        stp  [p0], p4
        addp p0, #4
        addp p5, #4
        sub  r7, #1
        jne  @next
        popp p6
        popp p5
        popp p4
        ret

; Draw the edges of the room as dotted lines.
draw_room:
        pushp p4
        push r10
        movp p4, #edges
@edge:  mov  r10, #0
@dot:   ; The place is the edge's corner, plus the dot's number times the edge's direction.
        ext  p3, r10
        itof p3, p3
        ldp  p0, [p4]
        ldp  p1, [p4+12]
        mulf p1, p3
        addf p0, p1
        ldp  p1, [p4+4]
        ldp  p2, [p4+16]
        mulf p2, p3
        addf p1, p2
        ldp  p2, [p4+8]
        pushp p4
        ldp  p4, [p4+20]
        mulf p4, p3
        addf p2, p4
        popp p4
        call project
        ftoi p0, p0
        ftoi p1, p1
        shlp p1, #6                   ; 64 columns
        addp p1, p0
        mov  r0, #'.'
        call plot
        add  r10, #1
        cmp  r10, #DOTS + 1
        jne  @dot
        addp p4, #24
        cmpp p4, #edges_end
        jne  @edge
        pop  r10
        popp p4
        ret

DOTS = 30
STEP = 2 * WALL / DOTS

; A corner, and the way to the next dot.
edges:  .float -WALL, -WALL, -WALL, STEP, 0, 0
        .float -WALL, -WALL,  WALL, STEP, 0, 0
        .float -WALL,  WALL, -WALL, STEP, 0, 0
        .float -WALL,  WALL,  WALL, STEP, 0, 0
        .float -WALL, -WALL, -WALL, 0, STEP, 0
        .float -WALL, -WALL,  WALL, 0, STEP, 0
        .float  WALL, -WALL, -WALL, 0, STEP, 0
        .float  WALL, -WALL,  WALL, 0, STEP, 0
        .float -WALL, -WALL, -WALL, 0, 0, STEP
        .float -WALL,  WALL, -WALL, 0, 0, STEP
        .float  WALL, -WALL, -WALL, 0, 0, STEP
        .float  WALL,  WALL, -WALL, 0, 0, STEP
edges_end:

; Find where a point is on the canvas.
; In: p0, p1, p2 = x, y, z. Out: p0 = column, p1 = row, p2 = 1 / distance. Keeps p3.
project:
        pushp p3
        addf p2, #DISTANCE
        movf p3, #1
        divf p3, p2
        movp p2, p3
        mulf p0, #ZOOM
        mulf p0, p2
        addf p0, #COLUMNS / 2
        mulf p1, #-ZOOM / 2
        mulf p1, p2
        addf p1, #ROWS / 2
        popp p3
        ret

draw_balls:
        pushp p4
        movp p4, #balls
@next:  call draw_ball
        addp p4, #BALL_SIZE
        cmpp p4, #balls + BALLS * BALL_SIZE
        jne  @next
        popp p4
        ret

; In: p4 = a ball. Go through the characters of the square around it, and shade those inside.
draw_ball:
        pushp p5
        pushp p6
        pushp p7
        ldp  p0, [p4+X]
        ldp  p1, [p4+Y]
        ldp  p2, [p4+Z]
        call project
        stp  [middle_x], p0
        stp  [middle_y], p1
        ldp  p3, [p4+RADIUS]
        mulf p3, p2
        mulf p3, #ZOOM
        stp  [size], p3
        subf p0, p3
        floor p0, p0
        stp  [first_column], p0
        divf p3, #2
        subf p1, p3
        floor p7, p1                  ; p7 = row
@row:   ldp  p6, [first_column]       ; p6 = column
@column:
        itof p0, p6                   ; p0, p1 = right and up from the middle; the edge is at 1
        addf p0, #0.5
        ldp  p2, [middle_x]
        subf p0, p2
        ldp  p3, [size]
        divf p0, p3
        ldp  p1, [middle_y]
        itof p2, p7
        addf p2, #0.5
        subf p1, p2
        addf p1, p1
        divf p1, p3
        movp p2, p0                   ; p2 = toward the eye, so that the three are 1 long
        mulf p2, p2
        movp p3, p1
        mulf p3, p3
        addf p2, p3
        negf p2
        addf p2, #1
        jlts @outside
        sqrt p2, p2

        mulf p0, #-0.4                ; the light comes from the upper left, behind the eye
        mulf p1, #0.7
        addf p0, p1
        movp p1, p2
        mulf p1, #0.6
        addf p0, p1
        mulf p0, #11.9
        ftoi p5, p0
        cmpp p5, #0
        jges @lit
        movp p5, #0
@lit:   addp p5, #shades

        ldp  p0, [p4+RADIUS]          ; the surface is nearer than the middle
        mulf p0, p2
        ldp  p1, [p4+Z]
        subf p1, p0
        addf p1, #DISTANCE
        movf p2, #1
        divf p2, p1
        movp p1, p7
        shlp p1, #6
        addp p1, p6
        ldb  r0, [p5]
        call plot
@outside:
        addp p6, #1
        itof p0, p6
        ldp  p1, [middle_x]
        subf p0, p1
        ldp  p1, [size]
        cmpf p0, p1
        jlts @column
        addp p7, #1
        itof p0, p7
        ldp  p1, [middle_y]
        subf p0, p1
        addf p0, p0
        ldp  p1, [size]
        cmpf p0, p1
        jlts @row
        popp p7
        popp p6
        popp p5
        ret

shades: .byte ".,-~:;=!*#$@"

        .include "shared/text.asm"
