; A spinning donut with a light on it, drawn as text. Shows off sines, 3D math and a depth buffer.
; Run it with: slime run games/2/donut.slime --frames 200
;
; The donut is a circle, the tube, carried around a larger circle, the ring. Everything about a point
; is a sum of the tube's sine and cosine times numbers that change only with the ring or the picture.
        .console 2
        .title "Donut"
        .id    "donut"
        .reset start

PICTURES   = 8
RING_STEP  = 65536 / 160              ; a full turn is 65,536
TUBE_STEP  = 65536 / 64
TILT_STEP  = 2600                     ; between pictures
SPIN_STEP  = 1700
RING_SIZE  = 2.0
DISTANCE   = 5.0                      ; from the eye to the middle; the tube's radius is 1
ZOOM       = 40.0                     ; the donut's edge is then 30 columns from the middle

        .var tilt, 2                  ; the two angles of the donut
        .var spin, 2
        .var pictures, 2

        ; The same for a whole picture. The names say what each is multiplied by.
        .var tilt_sin, 4
        .var tilt_cos, 4
        .var spin_sin, 4
        .var spin_cos, 4
        .var height_to_x, 4
        .var height_to_y, 4
        .var height_to_light, 4
        ; The same for one step around the ring.
        .var ring_sin, 4
        .var ring_cos, 4
        .var out_to_x, 4
        .var out_to_y, 4
        .var out_to_z, 4
        .var out_to_light, 4

start:  mov  r0, #5000
        stw  [tilt], r0
@picture:
        call clear_canvas
        call draw_donut
        call print_canvas
        ldw  r0, [tilt]
        add  r0, #TILT_STEP
        stw  [tilt], r0
        ldw  r0, [spin]
        add  r0, #SPIN_STEP
        stw  [spin], r0
        ldw  r0, [pictures]
        add  r0, #1
        stw  [pictures], r0
        cmp  r0, #PICTURES
        jne  @picture

        ext  p0, r0
        call print_number
        movp p0, #pictures_text
        call print
        ldw  r0, [FRAME]
        ext  p0, r0
        call print_number
        movp p0, #frames_text
        call print
@done:  vsync
        jmp  @done

pictures_text: .byte " pictures in ", 0
frames_text:   .byte " frames at 60 per second\n", 0

draw_donut:
        push r8
        ldw  r0, [tilt]
        ldw  r1, [spin]
        sin  p1, r0                   ; p1, p2 = sine and cosine of the tilt
        cos  p2, r0
        sin  p3, r1                   ; p3, p0 = of the spin
        cos  p0, r1
        stp  [tilt_sin], p1
        stp  [tilt_cos], p2
        stp  [spin_sin], p3
        stp  [spin_cos], p0
        mulf p3, p2
        negf p3
        stp  [height_to_x], p3        ; -cos(tilt) sin(spin)
        mulf p0, p2
        stp  [height_to_y], p0        ; cos(tilt) cos(spin)
        subf p0, p1
        stp  [height_to_light], p0    ; that, minus sin(tilt)
        mov  r8, #0                   ; the angle around the ring
@next:  mov  r0, r8
        call prepare_ring
        call draw_tube
        add  r8, #RING_STEP
        jgeu @next                    ; until it goes past a full turn
        pop  r8
        ret

; In: r0 = angle around the ring.
prepare_ring:
        pushp p4
        pushp p5
        sin  p1, r0                   ; p1, p2 = sine and cosine of the angle
        cos  p2, r0
        ldp  p3, [tilt_sin]
        mulf p3, p1                   ; p3 = sin(tilt) sin(ring)
        ldp  p4, [spin_sin]
        ldp  p5, [spin_cos]

        movp p0, p5                   ; x = cos(spin) cos(ring) + sin(spin) p3
        mulf p0, p2
        movp p6, p4
        mulf p6, p3
        addf p0, p6
        stp  [out_to_x], p0

        mulf p4, p2                   ; y = sin(spin) cos(ring) - cos(spin) p3
        mulf p5, p3
        subf p4, p5
        stp  [out_to_y], p4

        ldp  p0, [tilt_cos]           ; z = cos(tilt) sin(ring)
        mulf p0, p1
        stp  [out_to_z], p0
        subf p4, p0                   ; the light is above and behind the eye
        stp  [out_to_light], p4
        popp p5
        popp p4
        ret

; Draw one slice of the donut.
draw_tube:
        push r8
        pushp p5
        pushp p6
        pushp p7
        mov  r8, #0                   ; the angle around the tube
@next:  sin  p6, r8                   ; p6 = height of the point over the ring
        cos  p7, r8
        ldp  p5, [out_to_light]       ; p5 = how much the surface faces the light
        mulf p5, p7
        ldp  p0, [height_to_light]
        mulf p0, p6
        addf p5, p0
        addf p7, #RING_SIZE           ; p7 = distance of the point from the middle

        ldp  p2, [out_to_z]           ; p2 = 1 / distance from the eye
        mulf p2, p7
        ldp  p0, [tilt_sin]
        mulf p0, p6
        addf p2, p0
        addf p2, #DISTANCE
        movf p0, #1
        divf p0, p2
        movp p2, p0

        ldp  p1, [out_to_y]           ; p1 = row, counted down from the top
        mulf p1, p7
        ldp  p0, [height_to_y]
        mulf p0, p6
        addf p1, p0
        mulf p1, p2
        mulf p1, #-ZOOM / 2
        addf p1, #ROWS / 2
        ftoi p1, p1

        ldp  p0, [out_to_x]           ; p0 = column
        mulf p0, p7
        ldp  p3, [height_to_x]
        mulf p3, p6
        addf p0, p3
        mulf p0, p2
        mulf p0, #ZOOM
        addf p0, #COLUMNS / 2
        ftoi p0, p0

        shlp p1, #6                   ; 64 columns
        addp p1, p0                   ; p1 = number of the character
        mulf p5, #8                   ; the brightness, 0 to 11
        ftoi p5, p5
        cmpp p5, #0
        jges @lit
        movp p5, #0
@lit:   addp p5, #shades
        ldb  r0, [p5]
        call plot
        add  r8, #TUBE_STEP
        jgeu @next
        popp p7
        popp p6
        popp p5
        pop  r8
        ret

shades: .byte ".,-~:;=!*#$@"

        .include "shared/text.asm"
