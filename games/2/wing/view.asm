; What the player sees: the art in video RAM, the layers, the camera and the list for the 3D unit.
;
; The 3D picture fills the screen, sky and all. Text and signs lie on it.

PICTURE   = VIDEO
GROUND_AT = PICTURE + SCREEN_WIDTH * SCREEN_HEIGHT * 2
LAND_AT   = GROUND_AT + count(ground_art) * 2
AROUND_AT = LAND_AT + count(land_art) * 2
GLOW_AT   = AROUND_AT + count(flats_around) * 2
SKY_AT    = GLOW_AT + count(glow_art) * 2
SUN_AT    = SKY_AT + count(flats_sky) * 2
LOGO_AT   = SUN_AT + count(sun_art) * 2
FACES_AT  = LOGO_AT + count(logo_art) * 2
FACE_SIZE = count(mama_face_0) * 2
SHIELD_AT = FACES_AT + 16 * FACE_SIZE
STRIP_SIZE = count(shield_strip) * 2
HULL_AT   = SHIELD_AT + STRIP_SIZE
LOW_AT    = HULL_AT + STRIP_SIZE
BOOST_AT  = LOW_AT + STRIP_SIZE
FRAME_AT  = BOOST_AT + STRIP_SIZE
NEAR_AT   = FRAME_AT + count(frame_strip) * 2
FAR_AT    = NEAR_AT + count(near_sight) * 2
LOCK_AT   = FAR_AT + count(far_sight) * 2
MARK_AT   = LOCK_AT + count(lock_sight) * 2
ROCKET_AT = MARK_AT + count(mark_sight) * 2
SIGNS_AT  = ROCKET_AT + count(missile_sign) * 2
SIGN_AREA = count(shield_sign) * 2
DOT_AT    = SIGNS_AT + 3 * SIGN_AREA
NIGHT_AT  = DOT_AT + count(red_dot) * 2
RADAR_AT  = NIGHT_AT + count(night_dot) * 2
WAY_AT    = RADAR_AT + count(radar_art) * 2
DOTS_AT   = WAY_AT + count(way_sign) * 2
DOT_SIZE  = count(goal_dot) * 2
COCKPIT_AT = DOTS_AT + 3 * DOT_SIZE
TILES     = VIDEO + $180000           ; the letters
TEXT      = TILES + $4000             ; and the map that shows them

ZOOM      = 260.0

        .var camera, CAMERA_SIZE
        ; Which way right, up and ahead are for the camera, three numbers each.
        .var camera_right, 12
        .var camera_up, 12
        .var camera_ahead, 12
        .var shake, 2                 ; frames that the camera still shakes

load_art:
        copy_bytes still, ground_place, PLACE_SIZE
        copy_bytes still, peaks_place, PLACE_SIZE
        copy_bytes still, sky_spot, PLACE_SIZE
        copy_bytes still, sun_place, PLACE_SIZE
        copy_rows still, tunnel_places, PLACE_SIZE, TUNNEL_PIECES, 0, PLACE_SIZE
        copy_bytes still, land_place, PLACE_SIZE
        copy_rows still, dust_places, PLACE_SIZE, DUST, 0, PLACE_SIZE
        copy_asset land_art, LAND_AT
        copy_asset glow_art, GLOW_AT
        copy_asset sun_art, SUN_AT
        copy_asset logo_art, LOGO_AT
        copy_asset mama_face_0, FACES_AT
        copy_asset mama_face_1, FACES_AT + FACE_SIZE
        copy_asset pip_face_0, FACES_AT + 2 * FACE_SIZE
        copy_asset pip_face_1, FACES_AT + 3 * FACE_SIZE
        copy_asset dollop_face_0, FACES_AT + 4 * FACE_SIZE
        copy_asset dollop_face_1, FACES_AT + 5 * FACE_SIZE
        copy_asset grinder_face_0, FACES_AT + 6 * FACE_SIZE
        copy_asset grinder_face_1, FACES_AT + 7 * FACE_SIZE
        copy_asset drain_face_0, FACES_AT + 8 * FACE_SIZE
        copy_asset drain_face_1, FACES_AT + 9 * FACE_SIZE
        copy_asset saltine_face_0, FACES_AT + 10 * FACE_SIZE
        copy_asset saltine_face_1, FACES_AT + 11 * FACE_SIZE
        copy_asset baron_face_0, FACES_AT + 12 * FACE_SIZE
        copy_asset baron_face_1, FACES_AT + 13 * FACE_SIZE
        copy_asset sodium_face_0, FACES_AT + 14 * FACE_SIZE
        copy_asset sodium_face_1, FACES_AT + 15 * FACE_SIZE
        copy_asset shield_strip, SHIELD_AT
        copy_asset hull_strip, HULL_AT
        copy_asset low_strip, LOW_AT
        copy_asset boost_strip, BOOST_AT
        copy_asset frame_strip, FRAME_AT
        copy_asset near_sight, NEAR_AT
        copy_asset far_sight, FAR_AT
        copy_asset lock_sight, LOCK_AT
        copy_asset mark_sight, MARK_AT
        copy_asset missile_sign, ROCKET_AT
        copy_asset shield_sign, SIGNS_AT
        copy_asset hull_sign, SIGNS_AT + SIGN_AREA
        copy_asset boost_sign, SIGNS_AT + 2 * SIGN_AREA
        copy_asset red_dot, DOT_AT
        copy_asset night_dot, NIGHT_AT
        copy_asset radar_art, RADAR_AT
        copy_asset way_sign, WAY_AT
        copy_asset goal_dot, DOTS_AT
        copy_asset foe_dot, DOTS_AT + DOT_SIZE
        copy_asset home_dot, DOTS_AT + 2 * DOT_SIZE
        copy_asset cockpit_art, COCKPIT_AT
        jmp  load_letters

set_layers:
        movp p0, #PICTURE
        stp  [LAYER1_IMAGE], p0
        mov  r0, #SCREEN_WIDTH
        stw  [LAYER1_WIDTH], r0
        mov  r0, #SCREEN_HEIGHT
        stw  [LAYER1_HEIGHT], r0
        mov  r0, #MODE_DIRECT
        stw  [LAYER1_MODE], r0
        movp p0, #COCKPIT_AT
        stp  [LAYER2_IMAGE], p0
        mov  r0, #SCREEN_WIDTH
        stw  [LAYER2_WIDTH], r0
        mov  r0, #SCREEN_HEIGHT
        stw  [LAYER2_HEIGHT], r0
        movp p0, #TILES
        stp  [LAYER3_IMAGE], p0
        movp p0, #TEXT
        stp  [LAYER3_MAP], p0
        mov  r0, #64
        stw  [LAYER3_WIDTH], r0
        stw  [LAYER3_HEIGHT], r0
        mov  r0, #MODE_TILES
        stw  [LAYER3_MODE], r0

        movf p0, #ZOOM
        stp  [camera + CAMERA_ZOOM], p0
        movf p0, #0.5
        stp  [camera + CAMERA_NEAR], p0
        mov  r0, #SCREEN_WIDTH / 2
        stw  [camera + CAMERA_CENTER_X], r0
        mov  r0, #SCREEN_HEIGHT / 2
        stw  [camera + CAMERA_CENTER_Y], r0
        ret

; ---- Turning ----

; Turn two numbers by an angle: a × cosine + b × sine, and b × cosine − a × sine.
; p4 = the sine and p5 = the cosine. Changes p6 and p7.
        .macro turn_two a, b
        movp p6, \a
        mulf p6, p4
        mulf \a, p5
        movp p7, \b
        mulf p7, p4
        addf \a, p7
        mulf \b, p5
        subf \b, p6
        .endm

; Turn a direction as the 3D unit turns a model.
; In: p0, p1, p2 = the direction, p3 = the address of three angles.
; Out: p0, p1, p2. Changes p4 to p6.
turn:   pushp p7
        pushp p3
        ldw  r7, [p3 + 4]
        sin  p4, r7
        cos  p5, r7
        turn_two p0, p1
        popp p3
        pushp p3
        ldw  r7, [p3]
        sin  p4, r7
        cos  p5, r7
        turn_two p1, p2
        popp p3
        pushp p3
        ldw  r7, [p3 + 2]
        sin  p4, r7
        cos  p5, r7
        turn_two p0, p2
        popp p3
        popp p7
        ret

; Which way something with these angles points.
; In: p3 = the address of three angles. Out: p0, p1, p2. Changes p4 to p6.
find_ahead:
        movf p0, #0
        movf p1, #0
        movf p2, #1
        jmp  turn

        .macro keep_axis place
        stp  [\place], p0
        stp  [\place + 4], p1
        stp  [\place + 8], p2
        .endm

; Work out the camera's directions.
aim_camera:
        movp p3, #camera + CAMERA_ANGLE_X
        movf p0, #1
        movf p1, #0
        movf p2, #0
        call turn
        keep_axis camera_right
        movf p0, #0
        movf p1, #1
        movf p2, #0
        call turn
        keep_axis camera_up
        call find_ahead
        keep_axis camera_ahead
        ret

; Add up a direction times (p0, p1, p2). Changes p7.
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

; Keep a number between -most and most.
        .macro limit number, most
        cmpf \number, #\most
        jles @not_over
        movf \number, #\most
@not_over:
        cmpf \number, #-\most
        jges @not_under
        movf \number, #-\most
@not_under:
        .endm

; Where a point of the world is on the screen.
; In: p0, p1, p2 = the point.
; Out: r0 and r2 = its column and line, p3 = how far ahead it is. The signed flags compare that with 1:
; `jlts` goes if it cannot be seen. Changes p4 to p6.
find_on_screen:
        ldp  p3, [camera + CAMERA_X]
        subf p0, p3
        ldp  p3, [camera + CAMERA_Y]
        subf p1, p3
        ldp  p3, [camera + CAMERA_Z]
        subf p2, p3
; The same for a direction, for things that are very far away.
find_direction:
        pushp p7
        along p3, camera_ahead
        cmpf p3, #1
        jlts @behind
        along p4, camera_right
        along p5, camera_up
        popp p7
        divf p4, p3
        divf p5, p3
        mulf p4, #ZOOM
        mulf p5, #-ZOOM
        ; Far outside is good enough at a column that a sprite can have.
        limit p4, 2000.0
        limit p5, 2000.0
        ftoi p0, p4
        add  r0, #SCREEN_WIDTH / 2
        ftoi p1, p5
        add  r2, #SCREEN_HEIGHT / 2
        cmpf p3, #1
        ret
@behind:
        popp p7
        cmpf p3, #1
        ret

; ---- The list for the 3D unit ----

MOST_COMMANDS = 300
SUN_SIZE = 190.0
        .var list, MOST_COMMANDS * COMMAND_SIZE
        .var list_end, 4
        .var ground_place, PLACE_SIZE
TUNNEL_PIECES = 6
        .var tunnel_places, TUNNEL_PIECES * PLACE_SIZE
        .var peaks_place, PLACE_SIZE
        .var sky_spot, PLACE_SIZE
        .var sun_place, PLACE_SIZE

still:  .word 0, 0, 0, 0
        .float 0.0, 0.0, 0.0, 1.0, 1.0, 1.0

view:   .long PICTURE
        .word SCREEN_WIDTH, SCREEN_HEIGHT, SCREEN_WIDTH, PICTURE_DITHER, 0, 0

; Add a command. Changes p2 and p3.
        .macro add_command code, count, record, places
        ldp  p2, [list_end]
        mov  r6, #\code
        mov  r7, #\count
        stp  [p2], p3
        movp p3, \record
        stp  [p2 + 4], p3
        movp p3, \places
        stp  [p2 + 8], p3
        addp p2, #COMMAND_SIZE
        stp  [list_end], p2
        .endm

        ; One coordinate of the sun.
        .macro put_sun way, from, to
        ldp  p0, [p5 + \way]
        mulf p0, #950
        ldp  p1, [camera + \from]
        addf p0, p1
        stp  [sun_place + \to], p0
        .endm

; Make the list for the next picture, and everything that goes with it.
make_picture:
        call aim_camera
        movf p0, #SUN_SIZE
        stp  [sun_place + PLACE_SCALE_X], p0
        stp  [sun_place + PLACE_SCALE_Y], p0
        movp p2, #list
        stp  [list_end], p2
        add_command SCENE_PICTURE, 1, #view, #0
        add_command SCENE_CAMERA, 1, #camera, #0
        ldp  p5, [level]
        ldp  p0, [p5 + LEVEL_LIGHTS]
        add_command SCENE_LIGHTS, 3, p0, #0
        add_command SCENE_MATERIALS, PAINTS, #paints, #0
        ldw  r0, [p5 + LEVEL_LAND]
        cmp  r0, #LAND_TUNNEL
        jeq  @tunnel
        ; The sky is always around the camera, and the sun far away in front of it.
        copy_bytes camera + CAMERA_X, sky_spot + PLACE_X, 12
        add_command SCENE_MESH, 1, #sky_mesh, #sky_spot
        ldp  p5, [level]
        put_sun LEVEL_SUN, CAMERA_X, PLACE_X
        put_sun LEVEL_SUN + 4, CAMERA_Y, PLACE_Y
        put_sun LEVEL_SUN + 8, CAMERA_Z, PLACE_Z
        copy_bytes camera + CAMERA_ANGLE_X, sun_place + PLACE_ANGLE_X, 4
        add_command SCENE_MESH, 1, #sun_mesh, #sun_place
        ; The mountains or stars stay as far away as they are, and the ground moves on by whole cells.
        ldp  p0, [camera + CAMERA_X]
        stp  [peaks_place + PLACE_X], p0
        call whole_cells
        stp  [ground_place + PLACE_X], p0
        ldp  p0, [camera + CAMERA_Z]
        stp  [peaks_place + PLACE_Z], p0
        call whole_cells
        stp  [ground_place + PLACE_Z], p0
        ; Mountains stand on the ground, but stars are around the camera.
        movp p0, #0
        ldp  p5, [level]
        ldw  r2, [p5 + LEVEL_LAND]
        test r2, r2
        jne  @stands
        ldp  p0, [camera + CAMERA_Y]
@stands:
        stp  [peaks_place + PLACE_Y], p0
        ldp  p0, [p5 + LEVEL_BACK]
        add_command SCENE_MESH, 1, p0, #peaks_place
        ldp  p5, [level]
        movp p0, p5
        addp p0, #LEVEL_FOG
        add_command SCENE_FOG, 1, p0, #0
        ldw  r0, [p5 + LEVEL_LAND]
        test r0, r0
        jeq  @space
        cmp  r0, #LAND_TRENCH
        jeq  @trench
        add_command SCENE_MESH, 1, #ground_mesh, #ground_place
@no_ground:
        call draw_land
        call draw_ship
        call draw_wingmates
        call draw_things
        call draw_ship_glass
        ldp  p2, [list_end]
        mov  r6, #SCENE_END
        stw  [p2], r6
        jmp  place_signs

@space: call draw_dust
        jmp  @no_ground

@tunnel:
        movp p0, p5
        addp p0, #LEVEL_FOG
        add_command SCENE_FOG, 1, p0, #0
        call @pieces
        add_command SCENE_MESH, TUNNEL_PIECES, #tunnel_mesh, #tunnel_places
        jmp  @no_ground
@trench:
        call @pieces
        add_command SCENE_MESH, TUNNEL_PIECES, #trench_mesh, #tunnel_places
        jmp  @no_ground

@pieces: ; Places for pieces of a tunnel or trench, from the one with the camera on.
        movp p7, #tunnel_places
        ldp  p0, [camera + CAMERA_Z]
        subf p0, #CELL / 2
        call whole_cells
        mov  r8, #TUNNEL_PIECES
@piece: stp  [p7 + PLACE_Z], p0
        addf p0, #CELL
        addp p7, #PLACE_SIZE
        sub  r8, #1
        jne  @piece
        ret

; In: p0 = a coordinate. Out: p0 = that of the nearest cell of the ground. Changes p1.
CELL = 64.0
whole_cells:
        divf p0, #CELL
        addf p0, #0.5
        floor p0, p0
        itof p0, p0
        mulf p0, #CELL
        ret

; The frame of the cockpit is there while the camera is in it.
show_cockpit:
        mov  r1, #0
        ldw  r0, [cockpit]
        test r0, r0
        jeq  @show
        mov  r1, #MODE_DIRECT
@show:  stw  [LAYER2_MODE], r1
        ret

; Start the list, and show what belongs to the picture that is ready now. If the 3D unit is not ready,
; the last picture stays for another frame.
show_picture:
        movp p0, #list
        call start_scene
        jne  @done
        copy_bytes signs_shown, SPRITES, SIGNS * SPRITE_SIZE
        copy_bytes signs, signs_shown, SIGNS * SPRITE_SIZE
@done:  ret
