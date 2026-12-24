; The Mandelbrot set, drawn as text. Shows off floating-point math.
; Run it with: slime run games/2/mandelbrot.slime
        .console 2
        .title "Mandelbrot"
        .id    "mandel"
        .reset start

LEFT   = -2.1
RIGHT  = 0.7
TOP    = 1.2
BOTTOM = -1.2
COLUMN_STEP = 0.04                    ; characters are about twice as tall as they are wide
ROW_STEP    = 0.08
MOST_STEPS  = 200                     ; a point that stays this long is in the set

start:  movf p5, #TOP                 ; p5 = y of the row
@row:   movf p4, #LEFT                ; p4 = x of the column
@column:
        call count_steps
        call shade
        stw  [LOG], r0
        addf p4, #COLUMN_STEP
        cmpf p4, #RIGHT
        jlts @column
        mov  r0, #'\n'
        stw  [LOG], r0
        subf p5, #ROW_STEP
        cmpf p5, #BOTTOM
        jgts @row

        ldw  r0, [FRAME]
        ext  p0, r0
        call print_number
        movp p0, #frames_text
        call print
@done:  vsync
        jmp  @done

; Square and add until the point leaves a circle of radius 2.
; In: p4 = x, p5 = y. Out: r0 = steps taken, up to MOST_STEPS.
count_steps:
        pushp p6
        pushp p7
        movf p0, #0                   ; p0, p1 = the moving point
        movf p1, #0
        movf p2, #0                   ; p2, p3 = their squares
        movf p3, #0
        mov  r12, #0                  ; steps
@step:  mulf p1, p0                   ; y = 2xy + the start's y
        addf p1, p1
        addf p1, p5
        movp p0, p2                   ; x = x*x - y*y + the start's x
        subf p0, p3
        addf p0, p4
        movp p2, p0
        mulf p2, p2
        movp p3, p1
        mulf p3, p3
        movp p7, p2
        addf p7, p3
        cmpf p7, #4
        jgts @out
        add  r12, #1
        cmp  r12, #MOST_STEPS
        jne  @step
@out:   mov  r0, r12
        popp p7
        popp p6
        ret

; In: r0 = steps. Out: r0 = a character that is darker for more steps.
shade:
        cmp  r0, #MOST_STEPS
        jeq  @inside
        cmp  r0, #shades_end - shades - 1
        jltu @ready
        mov  r0, #shades_end - shades - 1
@ready: ext  p1, r0
        addp p1, #shades
        ldb  r0, [p1]
        ret
@inside:
        mov  r0, #'@'
        ret

shades: .byte "  ...,,,:::;;;+++===***xxx%%%##"
shades_end: .byte 0
frames_text: .byte " frames at 60 per second\n", 0

        .include "shared/text.asm"
