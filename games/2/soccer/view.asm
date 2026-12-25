; What the player sees: the art in video RAM, the layers, the camera, the stadium and the list for the
; 3D unit.
;
; Layer 1 has the 3D picture and layer 3 the page of pages.asm, with words and boxes. Sprites lie between
; them or on top.

PICTURE    = VIDEO
TURF_AT    = PICTURE + SCREEN_WIDTH * SCREEN_HEIGHT * 2
TURF_BYTES = count(turf_00) * 2
CROWD_AT   = TURF_AT + 4 * TURF_BYTES
CROWD_BYTES = count(crowd_calm) + 1   ; so that what follows is at an even address
BOARDS_AT  = CROWD_AT + 2 * CROWD_BYTES
NET_AT     = BOARDS_AT + count(board_art) * 2
FAR_NET_AT = NET_AT + count(net_art) * 2
FACE_AT    = FAR_NET_AT + count(net_far) * 2
SHIRTS_AT  = FACE_AT + count(face_art) * 2
NUMBERS_AT = SHIRTS_AT + count(shirts)
CRESTS_AT  = NUMBERS_AT + count(numbers) ; 4 of them, of the clubs that are shown
DOTS_AT    = CRESTS_AT + 4 * CREST_BYTES ; pictures for the radar
PAGES_AT   = VIDEO + $120000          ; two pages to draw on, one of which is shown
PAGE_BYTES = SCREEN_WIDTH * SCREEN_HEIGHT

CROWD_PALETTE = 7

        .var camera, CAMERA_SIZE
        .var camera_right, 12         ; which way right, up and ahead are for the camera
        .var camera_up, 12
        .var camera_ahead, 12

; The camera looks at a point from a distance. What it should do, and what it does: seven numbers each.
LOOK_X     = 0
LOOK_Y     = 4
LOOK_Z     = 8
LOOK_FAR   = 12
LOOK_ZOOM  = 16
LOOK_PITCH = 20                       ; an angle, up
LOOK_TURN  = 22                       ; and to the right
LOOK_SIZE  = 24
        .var look, LOOK_SIZE
        .var look_want, LOOK_SIZE
        .var look_ease, 4             ; the share of the way that it goes in each frame

load_art:
        copy_asset turf_00, TURF_AT
        copy_asset turf_10, TURF_AT + TURF_BYTES
        copy_asset turf_01, TURF_AT + 2 * TURF_BYTES
        copy_asset turf_11, TURF_AT + 3 * TURF_BYTES
        copy_asset crowd_calm, CROWD_AT
        copy_asset crowd_cheer, CROWD_AT + CROWD_BYTES
        copy_asset board_art, BOARDS_AT
        copy_asset net_art, NET_AT
        copy_asset net_far, FAR_NET_AT
        copy_asset face_art, FACE_AT
        copy_asset shirts, SHIRTS_AT
        copy_asset numbers, NUMBERS_AT
        copy_asset crowd_colors, PALETTES + CROWD_PALETTE * PALETTE_SIZE
        copy_bytes first_paints, paints, PAINTS * MATERIAL_SIZE
        copy_bytes first_turf, turf_paints, 4 * MATERIAL_SIZE
        jmp  make_bodies

set_layers:
        movp p0, #PICTURE
        stp  [LAYER1_IMAGE], p0
        mov  r0, #SCREEN_WIDTH
        stw  [LAYER1_WIDTH], r0
        stw  [LAYER3_WIDTH], r0
        mov  r0, #SCREEN_HEIGHT
        stw  [LAYER1_HEIGHT], r0
        stw  [LAYER3_HEIGHT], r0
        mov  r0, #MODE_DIRECT
        stw  [LAYER1_MODE], r0
        movp p0, #PAGES_AT
        stp  [LAYER3_IMAGE], p0
        mov  r0, #MODE_INDEXED
        stw  [LAYER3_MODE], r0
        movf p0, #1
        stp  [camera + CAMERA_NEAR], p0
        mov  r0, #SCREEN_WIDTH / 2
        stw  [camera + CAMERA_CENTER_X], r0
        mov  r0, #SCREEN_HEIGHT / 2
        stw  [camera + CAMERA_CENTER_Y], r0
        ret

; ---- The camera

; Move the camera toward what it should do. Changes p0 to p3.
move_camera:
        .macro ease_look field
        ldp  p0, [look_want + \field]
        ldp  p1, [look + \field]
        subf p0, p1
        ldp  p2, [look_ease]
        mulf p0, p2
        addf p1, p0
        stp  [look + \field], p1
        .endm
        .macro ease_angle field
        ldw  r0, [look_want + \field]
        ldw  r2, [look + \field]
        sub  r0, r2
        exts p0, r0
        itof p0, p0
        ldp  p2, [look_ease]
        mulf p0, p2
        ftoi p0, p0
        add  r2, r0
        stw  [look + \field], r2
        .endm
        ease_look LOOK_X
        ease_look LOOK_Y
        ease_look LOOK_Z
        ease_look LOOK_FAR
        ease_look LOOK_ZOOM
        ease_angle LOOK_PITCH
        ease_angle LOOK_TURN
        ret

; Be there at once.
cut_camera:
        copy_bytes look_want, look, LOOK_SIZE
        ret

; Work out where the camera is, and its directions. Changes everything but p7.
aim_camera:
        ldw  r0, [look + LOOK_PITCH]
        stw  [camera + CAMERA_ANGLE_X], r0
        ldw  r1, [look + LOOK_TURN]
        stw  [camera + CAMERA_ANGLE_Y], r1
        sin  p1, r0                   ; the pitch
        cos  p2, r0
        sin  p3, r1                   ; the turn
        cos  p4, r1
        ; Right is (cos turn, 0, -sin turn).
        stp  [camera_right], p4
        movf p0, #0
        stp  [camera_right + 4], p0
        movp p0, p3
        negf p0
        stp  [camera_right + 8], p0
        ; Up is (-sin pitch * sin turn, cos pitch, -sin pitch * cos turn).
        movp p5, p1
        negf p5
        movp p0, p5
        mulf p0, p3
        stp  [camera_up], p0
        stp  [camera_up + 4], p2
        mulf p5, p4
        stp  [camera_up + 8], p5
        ; Ahead is (cos pitch * sin turn, sin pitch, cos pitch * cos turn).
        ldp  p6, [look + LOOK_FAR]
        .macro step_back amount, axis, from, to
        stp  [camera_ahead + \axis], \amount
        mulf \amount, p6
        ldp  p0, [look + \from]
        subf p0, \amount
        stp  [camera + \to], p0
        .endm
        mulf p3, p2
        step_back p3, 0, LOOK_X, CAMERA_X
        step_back p1, 4, LOOK_Y, CAMERA_Y
        mulf p4, p2
        step_back p4, 8, LOOK_Z, CAMERA_Z
        ; Never below the grass.
        ldp  p0, [camera + CAMERA_Y]
        cmpf p0, #0.3
        jges @above
        movf p0, #0.3
        stp  [camera + CAMERA_Y], p0
@above: ldp  p0, [look + LOOK_ZOOM]
        stp  [camera + CAMERA_ZOOM], p0
        ret

; Where a point of the world is on the screen.
; In: p0, p1, p2 = the point.
; Out: r0 and r1 = its column and line, p3 = how far ahead it is. The signed flags compare that with 1:
; `jlts` goes if it cannot be seen. Changes p2.
find_on_screen:
        pushp p4
        pushp p5
        ldp  p3, [camera + CAMERA_X]
        subf p0, p3
        ldp  p3, [camera + CAMERA_Y]
        subf p1, p3
        ldp  p3, [camera + CAMERA_Z]
        subf p2, p3
        .macro add_axis sum, axis
        ldp  p4, [\axis + 4]
        mulf p4, p1
        addf \sum, p4
        ldp  p4, [\axis + 8]
        mulf p4, p2
        addf \sum, p4
        .endm
        ldp  p3, [camera_ahead]
        mulf p3, p0
        add_axis p3, camera_ahead
        cmpf p3, #1
        jlts @behind
        ldp  p5, [camera_up]
        mulf p5, p0
        add_axis p5, camera_up
        ldp  p4, [camera_right]       ; its middle number is 0
        mulf p0, p4
        ldp  p4, [camera_right + 8]
        mulf p4, p2
        addf p0, p4
        ldp  p4, [camera + CAMERA_ZOOM]
        divf p4, p3
        mulf p0, p4
        mulf p5, p4
        limit p0, -4000.0, 4000.0
        limit p5, -4000.0, 4000.0
        floor p1, p5
        floor p0, p0
        add  r0, #SCREEN_WIDTH / 2
        mov  r1, #SCREEN_HEIGHT / 2
        sub  r1, r2
        cmpf p3, #1
@behind:
        popp p5
        popp p4
        ret

; ---- The list for the 3D unit

MOST_COMMANDS = 120
        .var list, MOST_COMMANDS * COMMAND_SIZE
        .var list_end, 4
        .var paints, PAINTS * MATERIAL_SIZE
        .var turf_paints, 4 * MATERIAL_SIZE

picture:
        .long PICTURE
        .word SCREEN_WIDTH, SCREEN_HEIGHT, SCREEN_WIDTH, PICTURE_DITHER, 0, 0
        .var picture_now, PICTURE_SIZE

        .macro add_command code, count, address
        ldp  p2, [list_end]
        mov  r6, #\code
        mov  r7, #\count
        stp  [p2], p3
        movp p3, #\address
        stp  [p2 + 4], p3
        movp p3, #0
        stp  [p2 + 8], p3
        addp p2, #COMMAND_SIZE
        stp  [list_end], p2
        .endm

; In: p0 = the materials, r5 = how many. Changes p2 and p3.
add_materials:
        mov  r7, r5
        mov  r6, #SCENE_MATERIALS
        ldp  p2, [list_end]
        stp  [p2], p3
        stp  [p2 + 4], p0
        movp p3, #0
        stp  [p2 + 8], p3
        addp p2, #COMMAND_SIZE
        stp  [list_end], p2
        ret

; In: p0 = the mesh, p1 = its places, r5 = how many of them. Changes p2 and p3.
add_mesh:
        mov  r7, r5
        mov  r6, #SCENE_MESH
        ldp  p2, [list_end]
        stp  [p2], p3
        stp  [p2 + 4], p0
        stp  [p2 + 8], p1
        addp p2, #COMMAND_SIZE
        stp  [list_end], p2
        ret

        .macro draw_one mesh, place
        movp p0, #\mesh
        movp p1, #\place
        mov  r5, #1
        call add_mesh
        .endm

        .var with_people, 2           ; 0 for a picture without anybody in it

; Make the list for the next picture.
make_picture:
        call aim_camera
        movp p0, #list
        stp  [list_end], p0
        add_command SCENE_PICTURE, 1, picture_now
        add_command SCENE_CAMERA, 1, camera
        add_command SCENE_LIGHTS, 2, lights
        call draw_stadium
        ldw  r0, [with_people]
        test r0, r0
        jeq  @nobody
        call sort_people
        call draw_shadows
        call draw_ball
        call draw_people
@nobody:
        call draw_goals
        ldp  p2, [list_end]
        mov  r6, #SCENE_END
        stw  [p2], r6
        ret

show_picture:
        movp p0, #list
        jmp  start_scene

; ---- The stadium

still:  .word 0, 0, 0, 0
        .float 0.0, 0.0, 0.0, 1.0, 1.0, 1.0
        ; The far side, the right end, the near side and the left end.
stands: .word 0, 0, 0, 0
        .float 0.0, 0.0, 50.0, 1.0, 1.0, 1.0
        .word 0, 0, $8000, 0
        .float 0.0, 0.0, -50.0, 1.0, 1.0, 1.0
ends:   .word 0, 0, $4000, 0
        .float 70.0, 0.0, 0.0, 1.0, 1.0, 1.0
        .word 0, 0, $C000, 0
        .float -70.0, 0.0, 0.0, 1.0, 1.0, 1.0
goals:  .word 0, 0, 0, 0
        .float 52.56, 0.0, 0.0, 1.0, 1.0, 1.0
        .word 0, 0, $8000, 0
        .float -52.56, 0.0, 0.0, 1.0, 1.0, 1.0

        .var side_mesh, 4             ; the stands of this stadium
        .var end_mesh, 4
        .var shadow_mesh, 4
        .var lights, 2 * LIGHT_SIZE

draw_stadium:
        movp p0, #turf_paints
        mov  r5, #4
        call add_materials
        draw_one grass_00_mesh, still
        draw_one grass_10_mesh, still
        draw_one grass_01_mesh, still
        draw_one grass_11_mesh, still
        movp p0, #paints
        mov  r5, #PAINTS
        call add_materials
        draw_one around_mesh, still
        draw_one boards_mesh, still
        ; Not the stand that the camera is in or behind.
        mov  r5, #2
        ldp  p0, [camera + CAMERA_Z]
        cmpf p0, #-49
        jgts @sides
        mov  r5, #1
@sides: ldp  p0, [side_mesh]
        movp p1, #stands
        call add_mesh
        mov  r5, #2
        movp p1, #ends
        ldp  p0, [camera + CAMERA_X]
        cmpf p0, #-69
        jlts @one
        cmpf p0, #69
        jles @ends
        addp p1, #PLACE_SIZE
@one:   mov  r5, #1
@ends:  ldp  p0, [end_mesh]
        jmp  add_mesh

THIN_FROM = 26.0                      ; how large the ropes of a net are at least, in pixels for a meter

draw_goals:
        movp p0, #FAR_NET_AT
        ldp  p1, [camera + CAMERA_ZOOM]
        ldp  p2, [look + LOOK_FAR]
        mulf p2, #THIN_FROM
        cmpf p1, p2
        jlts @far
        movp p0, #NET_AT
@far:   stp  [paints + PAINT_NET * MATERIAL_SIZE + MATERIAL_IMAGE], p0
        movp p0, #paints
        mov  r5, #PAINTS
        call add_materials
        movp p0, #goal_mesh
        movp p1, #goals
        mov  r5, #2
        call add_mesh
        movp p0, #net_mesh
        movp p1, #goals
        mov  r5, #2
        jmp  add_mesh

; The paints of things, in the order of PAINT_.
first_paints:
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(250, 250, 252), 60
        .word MODE_DIRECT | BLEND_MIX | MATERIAL_BOTH_SIDES, 0
        .long NET_AT
        .word 32, 32, 0, 150, $FFFF, 256
        .word MODE_DIRECT | MATERIAL_SMOOTH, 0
        .long BOARDS_AT
        .word width(board_art), height(board_art), levels(board_art), 0, $FFFF, 256
        .word MODE_INDEXED, CROWD_PALETTE * 256
        .long CROWD_AT
        .word width(crowd_calm), height(crowd_calm), levels(crowd_calm), 0, $FFFF, 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(120, 124, 140), 256
        .word MATERIAL_BOTH_SIDES, 0, 0, 0, 0, 0, 0, 0, rgb(188, 194, 210), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 40
        .word BLEND_MIX, 0, 0, 0, 0, 0, 0, 96, rgb(8, 20, 16), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(150, 78, 60), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(56, 60, 84), 256

        .macro turf_paint number, name
        .word MODE_DIRECT | MATERIAL_SMOOTH | MATERIAL_CLAMP, 0
        .long TURF_AT + \number * TURF_BYTES
        .word 256, 256, levels(\name), 0, $FFFF, 256
        .endm
first_turf:
        turf_paint 0, turf_00
        turf_paint 1, turf_10
        turf_paint 2, turf_01
        turf_paint 3, turf_11

; The light of a match: the sky, the color of the grass, of the light everywhere and of the sun, where that
; is, and the shadows with how dark they are.
SKY_COLOR  = 0
SKY_GRASS  = 2
SKY_BASE   = 4
SKY_SUN    = 6
SKY_SEATS  = 8
SKY_DARK   = 10
SKY_WAY    = 12
SKY_SHADOW = 24
SKY_SIZE   = 28
SKIES      = 3
SKY_DAY     = 0                       ; the first one
SKY_EVENING = 1
skies:  .word rgb(112, 176, 236), rgb(255, 255, 255), rgb(150, 156, 176), rgb(180, 172, 150), rgb(240, 240, 240), 100
        .float -0.75, 1.1, -0.6
        .long shadow_day_mesh
        .word rgb(248, 156, 104), rgb(255, 226, 180), rgb(140, 120, 136), rgb(200, 150, 100), rgb(216, 180, 170), 90
        .float -1.2, 0.8, -0.6
        .long shadow_day_mesh
        .word rgb(16, 20, 48), rgb(206, 226, 255), rgb(136, 142, 168), rgb(150, 156, 170), rgb(120, 126, 168), 58
        .float 0.0, 1.0, -0.5
        .long shadow_night_mesh

; Prepare a stadium. In: r0 = the sky, r1 = 0 for a small one, r2 and r3 = two colors for the crowd's shirts.
set_stadium:
        pushp p6
        stp  [PALETTES + CROWD_PALETTE * PALETTE_SIZE + 2], p1
        stw  [PALETTES + CROWD_PALETTE * PALETTE_SIZE + 6], r2
        stw  [PALETTES + CROWD_PALETTE * PALETTE_SIZE + 8], r2
        movp p2, #stand_large_mesh
        movp p3, #end_large_mesh
        test r1, r1
        jne  @large
        movp p2, #stand_small_mesh
        movp p3, #end_small_mesh
@large: stp  [side_mesh], p2
        stp  [end_mesh], p3
        mov  r1, #SKY_SIZE
        mul  p6, r0, r1
        addp p6, #skies
        copy_bytes picture, picture_now, PICTURE_SIZE
        ldw  r0, [p6 + SKY_COLOR]
        stw  [picture_now + PICTURE_COLOR], r0
        ldw  r0, [p6 + SKY_GRASS]
        stw  [turf_paints + MATERIAL_COLOR], r0
        stw  [turf_paints + MATERIAL_SIZE + MATERIAL_COLOR], r0
        stw  [turf_paints + 2 * MATERIAL_SIZE + MATERIAL_COLOR], r0
        stw  [turf_paints + 3 * MATERIAL_SIZE + MATERIAL_COLOR], r0
        ldw  r0, [p6 + SKY_SEATS]
        stw  [paints + PAINT_CROWD * MATERIAL_SIZE + MATERIAL_COLOR], r0
        ldw  r0, [p6 + SKY_DARK]
        stw  [paints + PAINT_SHADOW * MATERIAL_SIZE + MATERIAL_ALPHA], r0
        mov  r0, #LIGHT_BASE
        ldw  r1, [p6 + SKY_BASE]
        stp  [lights], p0
        mov  r0, #LIGHT_SUN
        ldw  r1, [p6 + SKY_SUN]
        stp  [lights + LIGHT_SIZE], p0
        ldp  p0, [p6 + SKY_WAY]
        stp  [lights + LIGHT_SIZE + LIGHT_X], p0
        ldp  p0, [p6 + SKY_WAY + 4]
        stp  [lights + LIGHT_SIZE + LIGHT_Y], p0
        ldp  p0, [p6 + SKY_WAY + 8]
        stp  [lights + LIGHT_SIZE + LIGHT_Z], p0
        ldp  p0, [p6 + SKY_SHADOW]
        stp  [shadow_mesh], p0
        popp p6
        ret
