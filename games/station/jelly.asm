; A slime of jelly on a chessboard, to show what the 3D unit of Slime Station 1 can do: 2,000 triangles at
; 640×480, 60 times a second. The slime wobbles, so the CPU moves all of its corners for every picture.
; It reflects the surroundings, which `paint_surroundings` works out once, at the start.
        .console 3
        .title "Jelly"
        .id    "jelly"
        .reset start

        .include "shared/keys.asm"
        .include "shared/frames.asm"
        .include "../2/shared/scene.asm"

; ---- What there is to draw. The triangles are 1,520 + 240 + 40 + 200

BODY_ACROSS = 40                        ; corners around
BODY_DOWN   = 20                        ; rows of triangles from top to bottom
BODY_CORNERS   = (BODY_DOWN - 1) * BODY_ACROSS + 2
BODY_TRIANGLES = (BODY_DOWN - 1) * BODY_ACROSS * 2

EYES       = 2
EYE_ACROSS = 12
EYE_DOWN   = 6
EYE_CORNERS   = (EYE_DOWN - 1) * EYE_ACROSS + 2
EYE_TRIANGLES = (EYE_DOWN - 1) * EYE_ACROSS * 2

SHADOW_ACROSS = 40

SQUARES = 10                            ; of the board, each way
SQUARE  = 1.6

UNIT       = 8192.0                     ; what 1 is in a corner's position. The body has a radius of 1
SITS       = 0.78                       ; how far its middle is above the board, where it is flat
FACING     = 50.0                       ; the length of a direction, so that the longest fits in a byte

; ---- Its waves: each runs over the body in a direction, and is as long as that is short

WAVE0_X = 3.1
WAVE0_Y = 1.2
WAVE0_Z = 0.8
WAVE1_X = -1.4
WAVE1_Y = 2.6
WAVE1_Z = 2.0
WAVE2_X = 1.0
WAVE2_Y = -2.2
WAVE2_Z = 3.4

RADIAN = 10430.378                      ; as an angle, of which 65,536 are a full turn

POKE = 2.8                              ; how much larger the waves are after one

; A point of a ball: its place, and where each wave is there.
POINT_X      = 0
POINT_Y      = 4
POINT_Z      = 8
POINT_WAVES  = 12
POINT_SIZE   = 20

; ---- Colors

HORIZON_R = 30.0                        ; of 31
HORIZON_G = 24.0
HORIZON_B = 25.0
ZENITH_R  = 9.0
ZENITH_G  = 14.0
ZENITH_B  = 25.0
HAZE      = rgb(247, 197, 206)          ; the horizon again
LIGHT     = rgb(248, 240, 224)
DARK      = rgb(112, 72, 144)

; ---- Video RAM, after what the text needs

SURROUNDINGS = FREE_VIDEO
ROUND_SIZE   = 128                      ; the sky, and the same again for the ground below it
PICTURE      = SURROUNDINGS + ROUND_SIZE * ROUND_SIZE * 2 * 2

        .var body_points, BODY_CORNERS * POINT_SIZE
        .var eye_points, EYE_CORNERS * POINT_SIZE
        .var body, MESH_SIZE + BODY_CORNERS * CORNER_SIZE + BODY_TRIANGLES * TRIANGLE_SIZE
        .var eye, MESH_SIZE + EYE_CORNERS * CORNER_SIZE + EYE_TRIANGLES * TRIANGLE_SIZE
        .var shadow, MESH_SIZE + (SHADOW_ACROSS + 1) * CORNER_SIZE + SHADOW_ACROSS * TRIANGLE_SIZE
        .var board, MESH_SIZE + (SQUARES + 1) * (SQUARES + 1) * CORNER_SIZE + SQUARES * SQUARES * 2 * TRIANGLE_SIZE

        .var camera, CAMERA_SIZE
        .var body_place, PLACE_SIZE
        .var eye_places, PLACE_SIZE * EYES
        .var board_place, PLACE_SIZE
        .var shadow_place, PLACE_SIZE

        .var heading, 2                 ; where the camera looks
        .var tilt, 2
        .var face, 2                    ; and where the slime has turned to
        .var poke, 4                    ; how much it still wobbles from the last one
        .var breath, 2                  ; angles that go around
        .var shiver, 2
        .var times, 2 * 3               ; how far each wave has run
        .var sizes, 4 * 3               ; how high it is
        .var slopes, 4 * 3              ; and how steep, at the point being worked out
        .var eye_point, POINT_SIZE

        .var frames, 2                  ; since the count was last shown
        .var pictures, 2

start:  movp p0, #on_keys
        stp  [HANDLER_KEYS], p0
        call open_screen
        mov  r0, #1
        movp p1, #about
        call bar_print
        call make_meshes
        call paint_surroundings
        mov  r0, #-2300
        stw  [tilt], r0
        call move
        call shape
        ; The picture goes where the text would be.
        mov  r0, #0
        stw  [LAYER0_Y], r0
        movp p0, #PICTURE
        stp  [LAYER0_IMAGE], p0
        mov  r0, #SCREEN_WIDTH
        stw  [LAYER0_WIDTH], r0
        mov  r0, #SCREEN_HEIGHT
        stw  [LAYER0_HEIGHT], r0
        mov  r0, #MODE_DIRECT
        stw  [LAYER0_MODE], r0
        mov  r0, #INT_KEYS
        stw  [INT_ENABLE], r0
        ei
; The 3D unit reads everything when a list starts, so the next picture can be prepared right after.
@next:  vsync
        movp p0, #scene
        call start_scene
        jne  @late
        ldw  r0, [pictures]
        add  r0, #1
        stw  [pictures], r0
@late:  call count
        call listen
        call move
        call shape
        jmp  @next

about:  .byte "2,000 triangles at 640x480,    pictures a second.     Arrows: look  Space: poke", 0

; Show how many pictures the last second had.
count:  ldw  r0, [frames]
        add  r0, #1
        stw  [frames], r0
        cmp  r0, #60
        jne  @done
        ldw  r1, [pictures]
        mov  r0, #0
        stw  [frames], r0
        stw  [pictures], r0
        mov  r0, #29
        call bar_two_digits
@done:  ret

; ---- Moving

listen: call keys_ready
        test r0, r0
        jeq  @held
        call read_key
        cmp  r1, #' '
        jne  listen
        movf p0, #POKE
        stp  [poke], p0
        jmp  listen
@held:  ldw  r2, [heading]
        ldw  r3, [tilt]
        add  r2, #45                    ; it goes around by itself
        ldw  r0, [KEYS_DOWN + KEY_RIGHT / 16 * 2]
        test r0, #1 << (KEY_RIGHT & 15)
        jeq  @not_right
        sub  r2, #500
@not_right:
        ldw  r0, [KEYS_DOWN + KEY_LEFT / 16 * 2]
        test r0, #1 << (KEY_LEFT & 15)
        jeq  @not_left
        add  r2, #500
@not_left:
        test r0, #1 << (KEY_UP & 15)
        jeq  @not_up
        cmp  r3, #-9000
        jlts @not_up
        sub  r3, #150
@not_up:
        test r0, #1 << (KEY_DOWN & 15)
        jeq  @not_down
        cmp  r3, #-700
        jgts @not_down
        add  r3, #150
@not_down:
        stw  [heading], r2
        stw  [tilt], r3
        ret

; Work out where everything is in the next picture.
move:   pushp p4
        pushp p5
        pushp p6
        ; The camera looks at the slime from a distance of 4.4.
        ldw  r8, [heading]
        ldw  r9, [tilt]
        stw  [camera + CAMERA_ANGLE_Y], r8
        stw  [camera + CAMERA_ANGLE_X], r9
        cos  p5, r9
        mulf p5, #-4.4
        sin  p0, r8
        mulf p0, p5
        stp  [camera + CAMERA_X], p0
        cos  p0, r8
        mulf p0, p5
        stp  [camera + CAMERA_Z], p0
        sin  p0, r9
        mulf p0, #-4.4
        addf p0, #0.7
        stp  [camera + CAMERA_Y], p0

        ; The slime turns to it, but takes its time.
        ldw  r1, [face]
        sub  r8, r1
        sar  r8, #5
        add  r1, r8
        stw  [face], r1

        ; The waves run on, and get smaller again.
        ldw  r0, [times]
        add  r0, #700
        stw  [times], r0
        ldw  r0, [times + 2]
        sub  r0, #530
        stw  [times + 2], r0
        ldw  r0, [times + 4]
        add  r0, #910
        stw  [times + 4], r0
        ldp  p4, [poke]
        mulf p4, #0.965
        stp  [poke], p4
        movp p5, p4
        addf p5, #1
        movp p0, p5
        mulf p0, #0.034
        stp  [sizes], p0
        movp p0, p5
        mulf p0, #0.03
        stp  [sizes + 4], p0
        mulf p5, #0.024
        stp  [sizes + 8], p5

        ; It breathes, and shivers after a poke: p5 is how much taller it is.
        ldw  r0, [breath]
        add  r0, #420
        stw  [breath], r0
        sin  p5, r0
        mulf p5, #0.045
        ldw  r0, [shiver]
        add  r0, #3300
        stw  [shiver], r0
        sin  p0, r0
        mulf p0, p4
        mulf p0, #0.07
        addf p5, p0
        movf p6, #1                     ; p6 = its width: it keeps its volume, more or less
        movp p0, p5
        mulf p0, #0.5
        subf p6, p0
        addf p5, #1                     ; p5 = its height
        stp  [body_place + PLACE_SCALE_X], p6
        stp  [body_place + PLACE_SCALE_Y], p5
        stp  [body_place + PLACE_SCALE_Z], p6
        movp p0, p5
        mulf p0, #SITS
        stp  [body_place + PLACE_Y], p0

        movp p4, #eye_places
        ldw  r0, [face]
        sub  r0, #3700
        call place_eye
        addp p4, #PLACE_SIZE
        ldw  r0, [face]
        add  r0, #3700
        call place_eye
        popp p6
        popp p5
        popp p4
        ret

; Put an eye where the surface is.
; In: r0 = the way it looks from behind, p4 = its place, p5, p6 = the body's height and width.
place_eye:
        stw  [p4 + PLACE_ANGLE_Y], r0
        sin  p1, r0
        mulf p1, #-0.93
        stp  [eye_point + POINT_X], p1
        cos  p1, r0
        mulf p1, #-0.93
        stp  [eye_point + POINT_Z], p1
        movf p1, #0.32
        stp  [eye_point + POINT_Y], p1
        movp p0, #eye_point
        call find_waves
        movp p0, #eye_point
        call find_height
        mulf p0, #0.985                 ; a little inside
        ldp  p1, [eye_point + POINT_X]
        mulf p1, p0
        mulf p1, p6
        stp  [p4 + PLACE_X], p1
        ldp  p1, [eye_point + POINT_Z]
        mulf p1, p0
        mulf p1, p6
        stp  [p4 + PLACE_Z], p1
        ldp  p1, [eye_point + POINT_Y]
        mulf p1, p0
        addf p1, #SITS
        mulf p1, p5
        stp  [p4 + PLACE_Y], p1
        ret

shape:  movp p0, #body_points
        movp p1, #body + MESH_SIZE
        mov  r4, #BODY_CORNERS
        jmp  place_corners

; ---- Waves

; Work out where each wave is at a point.
; In: p0 = the point. Changes p1, p2, p3.
        .macro find_wave number, x, y, z
        ldp  p1, [p0 + POINT_X]
        mulf p1, #\x * RADIAN
        ldp  p2, [p0 + POINT_Y]
        mulf p2, #\y * RADIAN
        addf p1, p2
        ldp  p2, [p0 + POINT_Z]
        mulf p2, #\z * RADIAN
        addf p1, p2
        ftoi p1, p1                     ; its low half is an angle
        stw  [p0 + POINT_WAVES + \number * 2], r2
        .endm

find_waves:
        find_wave 0, WAVE0_X, WAVE0_Y, WAVE0_Z
        find_wave 1, WAVE1_X, WAVE1_Y, WAVE1_Z
        find_wave 2, WAVE2_X, WAVE2_Y, WAVE2_Z
        ret

; Add a wave to p0, and note its slope. Changes p1, p2, r6. The point is at p3's place in p7.
        .macro add_wave number
        ldw  r6, [p7 + POINT_WAVES + \number * 2]
        ldw  r2, [times + \number * 2]
        add  r6, r2
        ldp  p2, [sizes + \number * 4]
        sin  p1, r6
        mulf p1, p2
        addf p0, p1
        cos  p1, r6
        mulf p1, p2
        stp  [slopes + \number * 4], p1
        .endm

; In: p0 = a point with its waves. Out: p0 = how far the surface is from the middle there.
find_height:
        pushp p7
        movp p7, p0
        movf p0, #1
        add_wave 0
        add_wave 1
        add_wave 2
        popp p7
        ret

; Write one number of a corner's place, and of the way that it faces.
; p5 is the height of the surface, p6 the corner and p7 the point.
        .macro place_axis from, to, facing, wave0, wave1, wave2
        ldp  p0, [p7 + \from]
        movp p1, p0
        mulf p1, p5
        mulf p1, #UNIT
        ftoi p1, p1
        stw  [p6 + \to], r2
        ldp  p1, [slopes]
        mulf p1, #\wave0
        subf p0, p1
        ldp  p1, [slopes + 4]
        mulf p1, #\wave1
        subf p0, p1
        ldp  p1, [slopes + 8]
        mulf p1, #\wave2
        subf p0, p1
        mulf p0, #FACING
        ftoi p0, p0
        stb  [p6 + CORNER_NORMAL + \facing], r0
        .endm

; Move the corners of a mesh to where the waves take its points.
; In: p0 = the points, p1 = the corners, r4 = how many.
place_corners:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        movp p7, p0
        movp p6, p1
        mov  r8, r4
@next:  movf p0, #1
        add_wave 0
        add_wave 1
        add_wave 2
        movp p5, p0
        place_axis POINT_X, CORNER_X, 0, WAVE0_X, WAVE1_X, WAVE2_X
        place_axis POINT_Y, CORNER_Y, 1, WAVE0_Y, WAVE1_Y, WAVE2_Y
        place_axis POINT_Z, CORNER_Z, 2, WAVE0_Z, WAVE1_Z, WAVE2_Z
        ldw  r0, [p6 + CORNER_Y]        ; the board is in the way
        cmp  r0, #-6389                 ; -SITS * UNIT
        jges @above
        mov  r0, #-6389
        stw  [p6 + CORNER_Y], r0
@above: addp p7, #POINT_SIZE
        addp p6, #CORNER_SIZE
        sub  r8, #1
        jne  @next
        popp p7
        popp p6
        popp p5
        popp p4
        ret

; ---- Making the meshes, once

; Write a triangle at p7 and go on to the next place.
        .macro put_triangle a, b, c, material
        stw  [p7], \a
        stw  [p7 + 2], \b
        stw  [p7 + 4], \c
        stw  [p7 + 6], \material
        addp p7, #TRIANGLE_SIZE
        .endm

make_meshes:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        movp p0, #body_header
        movp p1, #body
        call start_mesh
        movp p0, #body_points
        movp p1, #body + MESH_SIZE + BODY_CORNERS * CORNER_SIZE
        mov  r4, #BODY_ACROSS
        mov  r5, #BODY_DOWN
        mov  r6, #BODY_MATERIAL
        call make_ball

        movp p0, #eye_header
        movp p1, #eye
        call start_mesh
        movp p0, #eye_points
        movp p1, #eye + MESH_SIZE + EYE_CORNERS * CORNER_SIZE
        mov  r4, #EYE_ACROSS
        mov  r5, #EYE_DOWN
        mov  r6, #EYE_MATERIAL
        call make_ball
        movp p0, #eye_points            ; no wave has a size yet, so this is a ball
        movp p1, #eye + MESH_SIZE
        mov  r4, #EYE_CORNERS
        call place_corners

        ; The shadow is a disk. Corner 0 is its middle.
        movp p0, #shadow_header
        movp p1, #shadow
        call start_mesh
        movp p6, #shadow + MESH_SIZE + CORNER_SIZE
        movp p7, #shadow + MESH_SIZE + (SHADOW_ACROSS + 1) * CORNER_SIZE
        mov  r8, #1
@shadow:
        mov  r1, #65536 / SHADOW_ACROSS
        mul  p2, r8, r1
        sin  p0, r4
        mulf p0, #UNIT
        ftoi p0, p0
        stw  [p6 + CORNER_X], r0
        cos  p0, r4
        mulf p0, #UNIT
        ftoi p0, p0
        stw  [p6 + CORNER_Z], r0
        mov  r9, r8                     ; clockwise from above
        add  r9, #1
        cmp  r8, #SHADOW_ACROSS
        jne  @open
        mov  r9, #1
@open:  mov  r0, #0
        mov  r1, #SHADOW_MATERIAL
        put_triangle r0, r8, r9, r1
        addp p6, #CORNER_SIZE
        add  r8, #1
        cmp  r8, #SHADOW_ACROSS + 1
        jne  @shadow

        ; The board, from the left and near. r8 and r9 count across and away.
        movp p0, #board_header
        movp p1, #board
        call start_mesh
        movp p6, #board + MESH_SIZE
        movp p7, #board + MESH_SIZE + (SQUARES + 1) * (SQUARES + 1) * CORNER_SIZE
        mov  r9, #0
        mov  r2, #0                     ; the number of the corner
@row:   mov  r8, #0
@across:
        mov  r0, r8
        sub  r0, #SQUARES / 2
        stw  [p6 + CORNER_X], r0
        mov  r0, r9
        sub  r0, #SQUARES / 2
        stw  [p6 + CORNER_Z], r0
        cmp  r8, #SQUARES
        jeq  @edge
        cmp  r9, #SQUARES
        jeq  @edge
        mov  r3, r2                     ; r3, r4, r5 = the others: right, away, and both
        add  r3, #1
        mov  r4, r2
        add  r4, #SQUARES + 1
        mov  r5, r4
        add  r5, #1
        mov  r6, r8
        add  r6, r9
        and  r6, #1                     ; the materials take turns
        put_triangle r4, r5, r3, r6
        put_triangle r4, r3, r2, r6
@edge:  addp p6, #CORNER_SIZE
        add  r2, #1
        add  r8, #1
        cmp  r8, #SQUARES + 1
        jne  @across
        add  r9, #1
        cmp  r9, #SQUARES + 1
        jne  @row

        ; Places. Everything else in them is 0.
        movf p0, #1
        stp  [board_place + PLACE_SCALE_X], p0
        stp  [board_place + PLACE_SCALE_Y], p0
        stp  [board_place + PLACE_SCALE_Z], p0
        stp  [shadow_place + PLACE_SCALE_X], p0
        stp  [shadow_place + PLACE_SCALE_Y], p0
        stp  [shadow_place + PLACE_SCALE_Z], p0
        movf p0, #0.01                  ; a little above the board, and away from the sun
        stp  [shadow_place + PLACE_Y], p0
        movf p0, #0.4
        stp  [shadow_place + PLACE_X], p0
        movf p0, #0.12
        stp  [shadow_place + PLACE_Z], p0
        movf p0, #0.13
        stp  [eye_places + PLACE_SCALE_X], p0
        stp  [eye_places + PLACE_SCALE_Z], p0
        stp  [eye_places + PLACE_SIZE + PLACE_SCALE_X], p0
        stp  [eye_places + PLACE_SIZE + PLACE_SCALE_Z], p0
        movf p0, #0.21
        stp  [eye_places + PLACE_SCALE_Y], p0
        stp  [eye_places + PLACE_SIZE + PLACE_SCALE_Y], p0
        movf p0, #560
        stp  [camera + CAMERA_ZOOM], p0
        movf p0, #0.1
        stp  [camera + CAMERA_NEAR], p0
        mov  r0, #SCREEN_WIDTH / 2
        stw  [camera + CAMERA_CENTER_X], r0
        mov  r0, #SCREEN_HEIGHT / 2 - 20
        stw  [camera + CAMERA_CENTER_Y], r0
        popp p7
        popp p6
        popp p5
        popp p4
        ret

; Copy the header of a mesh, and make all of its corners white and facing up.
; In: p0 = the header, p1 = the mesh.
start_mesh:
        ldw  r4, [p0 + MESH_CORNERS]
        mov  r5, #MESH_SIZE / 2
@header:
        ldw  r6, [p0]
        stw  [p1], r6
        addp p0, #2
        addp p1, #2
        sub  r5, #1
        jne  @header
        mov  r6, #$FFFF
        mov  r5, #100
@corner:
        stw  [p1 + CORNER_COLOR], r6
        stb  [p1 + CORNER_NORMAL + 1], r5
        addp p1, #CORNER_SIZE
        sub  r4, #1
        jne  @corner
        ret

; Find the points and the triangles of a ball. Its rows go from the top to the bottom, which are points of
; their own, and each goes around from the near side to the right.
; In: p0 = the points, p1 = the triangles, r4 = points around it, r5 = rows of triangles, r6 = material.
        .var ball_across, 2
        .var ball_down, 2
        .var ball_material, 2

make_ball:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        stw  [ball_across], r4
        stw  [ball_down], r5
        stw  [ball_material], r6
        movp p6, p0
        movp p7, p1
        mov  r8, #0                     ; r8 = row of points, r9 = point in it, r10 = the point's number
        mov  r10, #0
@row:   mov  r9, #0
@point: ext  p1, r8                     ; down from the top: half a turn
        shlp p1, #15
        ldw  r4, [ball_down]
        div  p1, p1, r4
        mov  r11, r2
        mov  r2, #0                     ; around
        mov  r3, r9
        ldw  r4, [ball_across]
        div  p1, p1, r4
        cos  p0, r11
        stp  [p6 + POINT_Y], p0
        sin  p2, r11
        sin  p0, r2
        mulf p0, p2
        stp  [p6 + POINT_X], p0
        cos  p0, r2
        mulf p0, p2
        negf p0
        stp  [p6 + POINT_Z], p0
        movp p0, p6
        call find_waves
        addp p6, #POINT_SIZE
        test r8, r8
        jeq  @pole
        ldw  r0, [ball_down]
        cmp  r8, r0
        jeq  @pole
        call @join
        add  r10, #1
        add  r9, #1
        ldw  r0, [ball_across]
        cmp  r9, r0
        jne  @point
        jmp  @below
@pole:  add  r10, #1
@below: add  r8, #1
        ldw  r0, [ball_down]
        cmp  r8, r0
        jleu @row
        popp p7
        popp p6
        popp p5
        popp p4
        ret

; The triangles between a point, the one to its right, and what is above them. In the last row, also what
; is below.
@join:  mov  r0, r10                    ; r0 = this point, r1 = the one to its right
        mov  r1, r10
        add  r1, #1
        ldw  r4, [ball_across]
        mov  r5, r9
        add  r5, #1
        cmp  r5, r4
        jne  @same_row
        sub  r1, r4
@same_row:
        ldw  r6, [ball_material]
        cmp  r8, #1
        jeq  @top
        mov  r2, r0                     ; r2, r3 = the ones above
        sub  r2, r4
        mov  r3, r1
        sub  r3, r4
        put_triangle r2, r3, r1, r6
        put_triangle r2, r1, r0, r6
        jmp  @bottom
@top:   mov  r2, #0
        put_triangle r2, r1, r0, r6
@bottom:
        ldw  r5, [ball_down]
        sub  r5, #1
        cmp  r8, r5
        jne  @joined
        mul  p1, r5, r4                 ; the last point of all
        add  r2, #1
        put_triangle r0, r1, r2, r6
@joined:
        ret

; ---- The surroundings, as docs/2/SPEC.md wants them for a shiny material

; Mix a channel from the horizon's to the zenith's by p7, into the bits of a color in r12.
        .macro mix_channel from, to, shift
        movp p0, p7
        mulf p0, #\to - \from
        addf p0, #\from + 0.5
        ftoi p0, p0
        shl  r0, #\shift
        or   r12, r0
        .endm

        .var sky, 2                     ; 1 while the upper half is painted

paint_surroundings:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        movp p6, #SURROUNDINGS          ; r12 and r13 are p6, so it is pushed while a color is made
        mov  r0, #1
        stw  [sky], r0
@half:  mov  r9, #0
@row:   mov  r8, #0
@pixel: pushp p6
        ext  p0, r8                     ; p2, p3 = right and away, where 1 is the horizon
        itof p2, p0
        subf p2, #ROUND_SIZE / 2 - 0.5
        divf p2, #ROUND_SIZE * 0.375
        ext  p0, r9
        itof p3, p0
        subf p3, #ROUND_SIZE / 2 - 0.5
        divf p3, #ROUND_SIZE * -0.375
        movp p0, p2                     ; p0 = the square of the distance from the middle
        mulf p0, p2
        movp p1, p3
        mulf p1, p3
        addf p0, p1
        movf p7, #1                     ; p7 = up
        subf p7, p0
        addf p0, #1
        divf p7, p0
        addf p2, p2
        divf p2, p0
        addf p3, p3
        divf p3, p0
        ldw  r0, [sky]
        test r0, r0
        jne  @up
        negf p7
@up:    cmpf p7, #0.02
        jles @ground

        ; The sun is high on the left.
        movp p0, p2
        mulf p0, #-0.72
        movp p1, p3
        mulf p1, #-0.2
        addf p0, p1
        movp p1, p7
        mulf p1, #0.665
        addf p0, p1
        mov  r12, #$FFFF
        cmpf p0, #0.975
        jgts @store
@haze:  mov  r12, #COLOR_SOLID
        mix_channel HORIZON_R, ZENITH_R, 0
        mix_channel HORIZON_G, ZENITH_G, 5
        mix_channel HORIZON_B, ZENITH_B, 10
        jmp  @store

        ; The board, as the slime's middle sees it. In the distance it is lost in haze.
@ground:
        mov  r12, #HAZE
        cmpf p7, #-0.1
        jgts @store
        divf p2, p7
        mulf p2, #-SITS / SQUARE
        divf p3, p7
        mulf p3, #-SITS / SQUARE
        floor p0, p2
        floor p1, p3
        add  r0, r2
        mov  r12, #LIGHT
        test r0, #1
        jeq  @store
        mov  r12, #DARK
@store: mov  r0, r12
        popp p6
        stw  [p6], r0
        addp p6, #2
        add  r8, #1
        cmp  r8, #ROUND_SIZE
        jne  @pixel
        add  r9, #1
        cmp  r9, #ROUND_SIZE
        jne  @row
        ldw  r0, [sky]
        sub  r0, #1
        stw  [sky], r0
        jeq  @half
        popp p7
        popp p6
        popp p5
        popp p4
        ret

; ---- The list for the 3D unit

scene:  draw_picture picture
        use_camera camera
        use_lights lights, 2
        use_fog fog
        use_materials materials, 5
        draw_mesh board, board_place
        draw_mesh shadow, shadow_place
        draw_mesh eye, eye_places, EYES
        draw_mesh body, body_place      ; it is see-through, so it comes last
        .word SCENE_END

picture:
        .long PICTURE
        .word SCREEN_WIDTH, SCREEN_HEIGHT, SCREEN_WIDTH, PICTURE_DITHER, HAZE, 0

lights: .word LIGHT_BASE, rgb(150, 150, 170)
        .float 0, 0, 0, 0
        .word LIGHT_SUN, rgb(255, 240, 220)
        .float -0.72, 0.665, -0.2, 0

fog:    .float 5, 11
        .word HAZE, 0

BOARD_MATERIAL  = 0                     ; and 1 for the dark squares
SHADOW_MATERIAL = 2
EYE_MATERIAL    = 3
BODY_MATERIAL   = 4

materials:
        .word 0, 0, 0, 0, 0, 0, 0, 0, LIGHT, 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, DARK, 256
        .word BLEND_MIX, 0, 0, 0, 0, 0, 0, 110, rgb(24, 8, 56), 256
        .word MODE_DIRECT | MATERIAL_SHINY | MATERIAL_SMOOTH | MATERIAL_CLAMP, 0
        .long SURROUNDINGS
        .word ROUND_SIZE, ROUND_SIZE * 2, 0, 0, rgb(72, 64, 104), 128
        .word MODE_DIRECT | MATERIAL_SHINY | MATERIAL_SMOOTH | MATERIAL_CLAMP | BLEND_MIX, 0
        .long SURROUNDINGS
        .word ROUND_SIZE, ROUND_SIZE * 2, 0, 216, rgb(120, 255, 104), 40

body_header:
        .word BODY_CORNERS, BODY_TRIANGLES, 1, 0
        .float 1 / UNIT, 0
eye_header:
        .word EYE_CORNERS, EYE_TRIANGLES, 1, 0
        .float 1 / UNIT, 0
shadow_header:
        .word SHADOW_ACROSS + 1, SHADOW_ACROSS, 1, 0
        .float 0.95 / UNIT, 0
board_header:
        .word (SQUARES + 1) * (SQUARES + 1), SQUARES * SQUARES * 2, 1, 0
        .float SQUARE, 0
