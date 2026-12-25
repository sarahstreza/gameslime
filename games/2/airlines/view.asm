; What the player sees: the art in video RAM, the layers, the camera, the list for the 3D unit, and the
; signs that belong to each picture.
;
; Layer 0 is the sky, layer 1 the 3D picture, layer 2 the panel or a dark strip, and layer 3 text.

PICTURE   = VIDEO
SKY_AT    = PICTURE + SCREEN_WIDTH * SCREEN_HEIGHT * 2
SKY_WIDE  = 4
SKY_ROWS  = 1024                      ; the horizon is in the middle
LANDS_AT  = SKY_AT + SKY_WIDE * SKY_ROWS * 2
ONE_LAND  = count(land_water) * 2
STRIP_AT  = LANDS_AT + KINDS * ONE_LAND
DIGITS_AT = STRIP_AT + count(strip) * 2
STONE_AT  = DIGITS_AT + count(runway_digits) * 2
TREES_AT  = STONE_AT + count(concrete) * 2
OFFICE_AT = TREES_AT + count(trees) * 2
GLOW_AT   = OFFICE_AT + count(office) * 2
PANEL_AT  = GLOW_AT + count(glow) * 2
CARD_AT   = PANEL_AT + count(panel) * 2
LONG_AT   = CARD_AT + count(compass_card) * 2
SHORT_AT  = LONG_AT + count(long_hand) * 2
TURN_AT   = SHORT_AT + count(short_hand) * 2
WINGS_AT  = TURN_AT + count(turn_plane) * 2
NOSE_AT   = WINGS_AT + count(fixed_wings) * 2
BALL_AT   = NOSE_AT + count(fixed_plane) * 2
KNOB_AT   = BALL_AT + count(slip_ball) * 2
SHADE_AT  = KNOB_AT + count(knob) * 2
LOGO_AT   = SHADE_AT + count(shade) * 2
CROSS_AT  = LOGO_AT + count(logo) * 2
RING_AT   = CROSS_AT + count(map_cross) * 2
OFFICE_NIGHT_AT = RING_AT + count(map_ring) * 2
SUBURB_NIGHT_AT = OFFICE_NIGHT_AT + count(office_night) * 2
CITY_NIGHT_AT = SUBURB_NIGHT_AT + count(suburb_night) * 2
DOWNTOWN_NIGHT_AT = CITY_NIGHT_AT + count(city_night) * 2
CLOUDS_AT = DOWNTOWN_NIGHT_AT + count(downtown_night) * 2
SHEET_AT  = CLOUDS_AT + count(clouds) * 2
BROKEN_AT = SHEET_AT + count(cloud_sheet) * 2
SUN_AT    = BROKEN_AT + count(cloud_broken) * 2
MOON_AT   = SUN_AT + count(sun) * 2
RAIN_AT   = MOON_AT + count(moon) * 2
MARK_AT   = RAIN_AT + count(rain_drop) * 2
WAY_AT    = MARK_AT + count(goal_mark) * 2
BAR_X_AT  = WAY_AT + count(goal_way_mark) * 2
BAR_Y_AT  = BAR_X_AT + count(bar_across) * 2
COURSE_AT = BAR_Y_AT + count(bar_along) * 2
SIDE_AT   = COURSE_AT + count(course_arrow) * 2
GLIDE_AT  = SIDE_AT + count(course_middle) * 2
TAPE_AT   = GLIDE_AT + count(glide_mark) * 2
FEET_AT   = TAPE_AT + count(speed_tape) * 2
LAMPS_AT  = FEET_AT + count(height_tape) * 2 ; three pictures: up, on the way, out
ONE_LAMPS = count(wheels_up_lamps) * 2
; map.asm has 256 KB from $1A0000 on.
TILES     = VIDEO + $1F0000           ; the letters
TEXT      = TILES + $4000             ; and the map that shows them

PANEL_TOP  = SCREEN_HEIGHT - height(panel)
OUTSIDE    = 146                      ; rows of the 3D picture that show above the panel
OUTSIDE_CENTER = 66
ZOOM       = 260.0

        .var camera, CAMERA_SIZE
        ; Which way right, up and ahead are for the camera, three numbers each.
        .var camera_right, 12
        .var camera_up, 12
        .var camera_ahead, 12
        .var chase_heading, 4         ; where the camera outside looks, as an angle × 65,536
        .var look_x, 4                ; how far the player looks aside and up, from -1 to 1
        .var look_y, 4
        .var view_far, 4              ; meters to where the haze hides everything. sky.asm decides that
        .var across, 4                ; the cosine of the latitude
        .var east_meters, 4           ; meters in one step of longitude

; Which view. SELECT changes between the first two. The title turns around the plane by itself.
VIEW_COCKPIT = 0
VIEW_CHASE   = 1
VIEW_AROUND  = 2
        .var view, 2
        .var panel_shown, 2           ; 1 if the panel is in this picture

load_art:
        copy_asset land_water, LANDS_AT + WATER * ONE_LAND
        copy_asset land_snow, LANDS_AT + SNOW * ONE_LAND
        copy_asset land_rock, LANDS_AT + ROCK * ONE_LAND
        copy_asset land_desert, LANDS_AT + DESERT * ONE_LAND
        copy_asset land_grass, LANDS_AT + GRASS * ONE_LAND
        copy_asset land_savanna, LANDS_AT + SAVANNA * ONE_LAND
        copy_asset land_farmland, LANDS_AT + FARMLAND * ONE_LAND
        copy_asset land_broadleaf, LANDS_AT + BROADLEAF * ONE_LAND
        copy_asset land_conifer, LANDS_AT + CONIFER * ONE_LAND
        copy_asset land_rainforest, LANDS_AT + RAINFOREST * ONE_LAND
        copy_asset land_swamp, LANDS_AT + SWAMP * ONE_LAND
        copy_asset land_tundra, LANDS_AT + TUNDRA * ONE_LAND
        copy_asset land_suburb, LANDS_AT + SUBURB * ONE_LAND
        copy_asset land_city, LANDS_AT + CITY * ONE_LAND
        copy_asset land_downtown, LANDS_AT + DOWNTOWN * ONE_LAND
        copy_asset land_airfield, LANDS_AT + AIRFIELD * ONE_LAND
        copy_asset strip, STRIP_AT
        copy_asset runway_digits, DIGITS_AT
        copy_asset concrete, STONE_AT
        copy_asset trees, TREES_AT
        copy_asset office, OFFICE_AT
        copy_asset glow, GLOW_AT
        copy_asset compass_card, CARD_AT
        copy_asset long_hand, LONG_AT
        copy_asset short_hand, SHORT_AT
        copy_asset turn_plane, TURN_AT
        copy_asset fixed_wings, WINGS_AT
        copy_asset fixed_plane, NOSE_AT
        copy_asset slip_ball, BALL_AT
        copy_asset knob, KNOB_AT
        copy_asset shade, SHADE_AT
        copy_asset logo, LOGO_AT
        copy_asset map_cross, CROSS_AT
        copy_asset map_ring, RING_AT
        copy_asset goal_mark, MARK_AT
        copy_asset goal_way_mark, WAY_AT
        copy_asset bar_across, BAR_X_AT
        copy_asset bar_along, BAR_Y_AT
        copy_asset course_arrow, COURSE_AT
        copy_asset course_middle, SIDE_AT
        copy_asset glide_mark, GLIDE_AT
        copy_asset speed_tape, TAPE_AT
        copy_asset height_tape, FEET_AT
        copy_asset wheels_up_lamps, LAMPS_AT
        copy_asset wheels_way_lamps, LAMPS_AT + ONE_LAMPS
        copy_asset wheels_out_lamps, LAMPS_AT + 2 * ONE_LAMPS
        copy_asset office_night, OFFICE_NIGHT_AT
        copy_asset suburb_night, SUBURB_NIGHT_AT
        copy_asset city_night, CITY_NIGHT_AT
        copy_asset downtown_night, DOWNTOWN_NIGHT_AT
        copy_asset clouds, CLOUDS_AT
        copy_asset cloud_sheet, SHEET_AT
        copy_asset cloud_broken, BROKEN_AT
        copy_asset sun, SUN_AT
        copy_asset moon, MOON_AT
        copy_asset rain_drop, RAIN_AT
        jmp  load_letters

; The panel of the plane. Changes p0 to p3.
load_panel:
        ldp  p0, [plane]
        ldw  r2, [p0 + P_FLAGS]
        test r2, #FLAG_GLASS
        jne  @glass
        copy_asset panel, PANEL_AT
        ret
@glass: copy_asset glass_panel, PANEL_AT
        ret

OTHERS_TEXT = 4 << 8                  ; ink for what is said to others
others_colors: .word rgb(168, 196, 220), rgb(32, 36, 64)

set_layers:
        copy_bytes others_colors, PALETTES + 4 * PALETTE_SIZE + 30, 4
        movp p0, #SKY_AT
        stp  [LAYER0_IMAGE], p0
        mov  r0, #SKY_WIDE
        stw  [LAYER0_WIDTH], r0
        mov  r0, #SKY_ROWS
        stw  [LAYER0_HEIGHT], r0
        mov  r0, #SCREEN_WIDTH / 2
        stw  [LAYER0_CENTER_X], r0
        mov  r0, #256
        stw  [LAYER0_SCALE_X], r0
        stw  [LAYER0_SCALE_Y], r0
        mov  r0, #MODE_DIRECT | MODE_WRAP | MODE_TRANSFORM
        stw  [LAYER0_MODE], r0
        movp p0, #PICTURE
        stp  [LAYER1_IMAGE], p0
        mov  r0, #SCREEN_WIDTH
        stw  [LAYER1_WIDTH], r0
        mov  r0, #SCREEN_HEIGHT
        stw  [LAYER1_HEIGHT], r0
        mov  r0, #MODE_DIRECT
        stw  [LAYER1_MODE], r0
        movp p0, #TILES
        stp  [LAYER3_IMAGE], p0
        movp p0, #TEXT
        stp  [LAYER3_MAP], p0
        mov  r0, #64
        stw  [LAYER3_WIDTH], r0
        stw  [LAYER3_HEIGHT], r0
        mov  r0, #MODE_TILES
        stw  [LAYER3_MODE], r0
        mov  r0, #STRIP_ALPHA
        stw  [LAYER2_ALPHA], r0
        movf p0, #ZOOM
        stp  [camera + CAMERA_ZOOM], p0
        mov  r0, #SCREEN_WIDTH / 2
        stw  [camera + CAMERA_CENTER_X], r0
        ret
STRIP_ALPHA = 150

; ---- Paints ----

; The numbers of the materials, which the models name.
FLAT_PAINT      = 0
SOFT_PAINT      = 1
DISC_PAINT      = 2
SHADOW_PAINT    = 3
STRIP_PAINT     = 4
CLOUD_PAINT     = 5
DIGIT_PAINT     = 6
CONCRETE_PAINT  = 7
SUN_PAINT       = 8
TREE_PAINT      = 9
OFFICE_PAINT    = 10
LAMP_PAINT      = 11
MOON_PAINT      = 12
STAR_PAINT      = 13
SHEET_PAINT     = 14
LAND_PAINT      = 16                  ; and one for each kind of land
PAINTS          = LAND_PAINT + KINDS

        .macro plain mode, alpha, glow
        .word \mode, 0
        .long 0
        .word 0, 0, 0, \alpha, $FFFF, \glow
        .endm
        .macro texture mode, image, asset
        .word MODE_DIRECT | \mode, 0
        .long \image
        .word width(\asset), height(\asset), levels(\asset), 0, $FFFF, 0
        .endm
        .macro shining mode, image, asset
        .word MODE_DIRECT | \mode, 0
        .long \image
        .word width(\asset), height(\asset), levels(\asset), 0, $FFFF, 256
        .endm
        .macro ground kind
        texture MATERIAL_SMOOTH, LANDS_AT + \kind * ONE_LAND, land_water
        .endm

; This is how they are by day. `light_day` makes those of now from them.
paints: plain MATERIAL_FLAT, 0, 0
        plain 0, 0, 0
        plain BLEND_MIX | MATERIAL_BOTH_SIDES, 60, 128
        plain BLEND_MIX | MATERIAL_BOTH_SIDES, 120, 0
        texture MATERIAL_SMOOTH, STRIP_AT, strip
        shining 0, CLOUDS_AT, clouds
        texture 0, DIGITS_AT, runway_digits
        texture MATERIAL_SMOOTH, STONE_AT, concrete
        shining 0, SUN_AT, sun
        texture MATERIAL_BOTH_SIDES, TREES_AT, trees
        texture MATERIAL_FLAT, OFFICE_AT, office
        plain 0, 0, 256
        shining 0, MOON_AT, moon
        plain 0, 0, 256
        shining MATERIAL_SMOOTH | MATERIAL_BOTH_SIDES, SHEET_AT, cloud_sheet
        plain 0, 0, 0
        ground 0
        ground 1
        ground 2
        ground 3
        ground 4
        ground 5
        ground 6
        ground 7
        ground 8
        ground 9
        ground 10
        ground 11
        ground 12
        ground 13
        ground 14
        ground 15

; ---- The list for the 3D unit ----

MOST_COMMANDS = 420
MOST_PLACES   = 1100
        .var list, (MOST_COMMANDS + 1) * COMMAND_SIZE
        .var list_end, 4
        .var places, (MOST_PLACES + 1) * PLACE_SIZE ; the last one is for all that comes when there are no more
        .var next_place, 4
        .var picture_record, PICTURE_SIZE

        .var haze, FOG_SIZE

; Take a place, which is not turned and has its size at 1. Out: p5 = the place. Changes p0.
new_place:
        ldp  p5, [next_place]
        cmpp p5, #places + MOST_PLACES * PLACE_SIZE
        jeq  @last
        movp p0, p5
        addp p0, #PLACE_SIZE
        stp  [next_place], p0
@last:  movp p0, #0
        stp  [p5], p0
        stp  [p5 + 4], p0
        movf p0, #1
        stp  [p5 + PLACE_SCALE_X], p0
        stp  [p5 + PLACE_SCALE_Y], p0
        stp  [p5 + PLACE_SCALE_Z], p0
        ret

; Draw a mesh. In: p0 = the mesh, p5 = its place, or the first one of its parts. Changes p1 and p2.
add_mesh:
        movp p1, #SCENE_MESH | 1 << 16
; Add any command. In: p1 = its code and its count, p0 = its record, p5 = its places.
add_command:
        ldp  p2, [list_end]
        cmpp p2, #list + MOST_COMMANDS * COMMAND_SIZE
        jeq  @full
        stp  [p2], p1
        stp  [p2 + 4], p0
        stp  [p2 + 8], p5
        addp p2, #COMMAND_SIZE
        stp  [list_end], p2
@full:  ret

        .macro command code, count, record
        movp p1, #\code | \count << 16
        movp p0, #\record
        movp p5, #0
        call add_command
        .endm

; Make the list for the next picture, and everything that goes with it.
make_picture:
        call find_packs
        call measure_place
        call aim_camera
        call find_airports
        call make_day
        movp p0, #list
        stp  [list_end], p0
        movp p0, #places
        stp  [next_place], p0
        ; The picture, which is lower with the panel below it.
        movp p0, #PICTURE
        stp  [picture_record + PICTURE_IMAGE], p0
        mov  r0, #SCREEN_WIDTH
        stw  [picture_record + PICTURE_WIDTH], r0
        stw  [picture_record + PICTURE_STRIDE], r0
        mov  r0, #PICTURE_DITHER
        stw  [picture_record + PICTURE_MODE], r0
        mov  r0, #0                   ; clear, so that the sky shows
        stw  [picture_record + PICTURE_COLOR], r0
        mov  r0, #SCREEN_HEIGHT
        mov  r1, #SCREEN_HEIGHT / 2
        ldw  r2, [panel_shown]
        test r2, r2
        jeq  @high
        mov  r0, #OUTSIDE
        mov  r1, #OUTSIDE_CENTER
@high:  stw  [picture_record + PICTURE_HEIGHT], r0
        stw  [camera + CAMERA_CENTER_Y], r1
        command SCENE_PICTURE, 1, picture_record
        command SCENE_CAMERA, 1, camera
        command SCENE_LIGHTS, 2, day_lights
        command SCENE_MATERIALS, PAINTS, day_paints
        call draw_heaven
        ldp  p0, [view_far]
        stp  [haze + FOG_FULL], p0
        mulf p0, #0.12
        stp  [haze + FOG_START], p0
        ldw  r0, [haze_color]
        stw  [haze + FOG_COLOR], r0
        command SCENE_FOG, 1, haze
        call spare_time
        call draw_land
        mov  r0, #FEW_CHUNKS
        stw  [chunks_most], r0
        call draw_airports
        call draw_traffic
        call draw_landmarks
        call draw_scenery
        call draw_clouds
        call draw_plane
        call draw_horizon
        ldp  p2, [list_end]
        mov  r6, #SCENE_END
        stw  [p2], r6
        call draw_rain
        jmp  make_signs

; A sprite, at the size of its image.
        .macro sign image, x, y, wide, high, mode
        .word \x, \y
        .long \image
        .word \wide, \high, \mode, 0, 0, 256, 256, 0, 256, 0, 0, 0
        .endm

; What depends on where the plane is on the Earth.
measure_place:
        ldw  r0, [lat + 2]
        cos  p0, r0
        stp  [across], p0
        movp p1, p0
        mulf p0, #STEP_METERS
        stp  [east_meters], p0
        ; Chunks get narrow in the north, so there would be too many of them.
        mulf p1, #0.85
        addf p1, #0.4
        limit p1, 0.0, 1.0
        stp  [land_narrow], p1
        jmp  measure_height
        .var land_narrow, 4           ; how much closer than usual a chunk has to be before it is split
        .var ground_below, 4          ; meters above the sea, below the plane
        .var above_ground, 4          ; how high the middle of the plane is over it

; ---- The camera ----

; East and north are meters from the plane, and up is meters above the sea.
aim_camera:
        call read_look
        mov  r0, #0
        stw  [panel_shown], r0
        ldw  r0, [view]
        cmp  r0, #VIEW_COCKPIT
        jeq  @inside
        ; Outside, the camera turns with the plane, but takes its time.
        cmp  r0, #VIEW_AROUND
        jeq  @around
        ldw  r0, [plane_angles + 2]
        ldw  r1, [chase_heading + 2]
        sub  r0, r1
        mov  r1, r0
        mov  r0, #0
        sarp p0, #4
        ldp  p1, [chase_heading]
        addp p0, p1
        stp  [chase_heading], p0
        jmp  @look
@around:
        ldp  p0, [chase_heading]
        addp p0, #50 << 16
        stp  [chase_heading], p0
@look:  ldp  p0, [look_x]
        mulf p0, #28000
        ftoi p0, p0
        ldw  r1, [chase_heading + 2]
        add  r0, r1
        mov  r8, r0
        ldp  p0, [look_y]
        mulf p0, #9000
        ftoi p0, p0
        sub  r0, #2100                ; a little down
        mov  r1, r0
        mov  r0, r8
        movp p4, #camera_right
        call set_axes
        movp p4, #camera_right
        movp p5, #camera + CAMERA_ANGLE_X
        call find_angles
        ; Behind the plane, and a little above it.
        ldp  p7, [plane]
        ldp  p4, [p7 + P_CAMERA]
        negf p4
        ldp  p0, [camera_ahead]
        mulf p0, p4
        stp  [camera + CAMERA_X], p0
        ldp  p0, [camera_ahead + 8]
        mulf p0, p4
        stp  [camera + CAMERA_Z], p0
        ldp  p0, [camera_ahead + 4]
        mulf p0, p4
        ldp  p1, [plane_y]
        addf p0, p1
        mulf p4, #-0.16
        addf p0, p4
        ; But not in the ground.
        ldp  p1, [ground_below]
        addf p1, #1
        cmpf p0, p1
        jges @above
        movp p0, p1
@above: stp  [camera + CAMERA_Y], p0
        movf p0, #1
        stp  [camera + CAMERA_NEAR], p0
        ret

@inside:
        ; The panel is there while the player looks about straight ahead.
        ldp  p0, [look_x]
        absf p0
        ldp  p1, [look_y]
        absf p1
        addf p0, p1
        cmpf p0, #0.16
        jgts @aside
        mov  r0, #1
        stw  [panel_shown], r0
        copy_bytes body_right, camera_right, 36
        jmp  @seat
@aside: ; Turn to the side first, and then up or down.
        ldp  p0, [look_x]
        mulf p0, #24000
        ftoi p0, p0
        mov  r8, r0
        ldp  p0, [look_y]
        mulf p0, #11000
        ftoi p0, p0
        mov  r9, r0
        movp p0, #body_ahead
        movp p1, #body_right
        movp p2, #camera_ahead
        movp p3, #camera_right
        call turn_axes
        mov  r8, r9
        movp p0, #camera_ahead
        movp p1, #body_up
        movp p2, #camera_ahead
        movp p3, #camera_up
        call turn_axes
@seat:  movp p4, #camera_right
        movp p5, #camera + CAMERA_ANGLE_X
        call find_angles
        ; Where the pilot's eyes are.
        ldp  p7, [plane]
        movp p6, #camera + CAMERA_X
        movp p5, #body_right
        mov  r9, #3
@axis:  ldp  p0, [p5]
        ldp  p1, [p7 + PLANE_EYES]
        mulf p0, p1
        ldp  p1, [p5 + 12]
        ldp  p2, [p7 + PLANE_EYES + 4]
        mulf p1, p2
        addf p0, p1
        ldp  p1, [p5 + 24]
        ldp  p2, [p7 + PLANE_EYES + 8]
        mulf p1, p2
        addf p0, p1
        stp  [p6], p0
        addp p5, #4
        addp p6, #4
        sub  r9, #1
        jne  @axis
        ldp  p0, [camera + CAMERA_Y]
        ldp  p1, [plane_y]
        addf p0, p1
        stp  [camera + CAMERA_Y], p0
        movf p0, #0.25
        stp  [camera + CAMERA_NEAR], p0
        ret

; Turn two directions around the third one.
; In: r8 = the angle, p0 and p1 = the addresses of the one in front and the one to turn it to, p2 and p3 =
; where the new ones go, which can be the same. Changes p0 to p3 and p6 and p7.
turn_axes:
        pushp p5
        mov  r10, #12
@next:  cos  p6, r8
        ldp  p7, [p0]
        mulf p6, p7
        pushp p2
        pushp p3
        sin  p2, r8
        ldp  p3, [p1]
        mulf p3, p2
        addf p6, p3                   ; the new front
        cos  p3, r8
        pushp p1
        ldp  p1, [p1]
        mulf p3, p1
        popp p1
        mulf p7, p2
        subf p3, p7
        movp p7, p3                   ; and the new side
        popp p3
        popp p2
        stp  [p2], p6
        stp  [p3], p7
        addp p0, #4
        addp p1, #4
        addp p2, #4
        addp p3, #4
        sub  r10, #4
        jne  @next
        popp p5
        ret

; The right stick looks around, and comes back by itself.
read_look:
        ldw  r0, [PORT1_RIGHT_X]
        exts p0, r0
        itof p0, p0
        divf p0, #256
        ease look_x, 0.25
        ldw  r0, [PORT1_RIGHT_Y]
        exts p0, r0
        itof p0, p0
        divf p0, #-256
        ease look_y, 0.25
        ret

; ---- The plane ----

        .var plane_places, JOINTS * PLACE_SIZE

draw_plane:
        ldp  p7, [plane]
        ; Where it moves: each part on its joint.
        mov  r9, #0
        movp p5, #plane_places
        ldp  p4, [p7 + PLANE_JOINTS]
@part:  movp p0, #0
        stp  [p5], p0
        stp  [p5 + 4], p0
        ldp  p0, [p4]
        stp  [p5 + PLACE_X], p0
        ldp  p0, [p4 + 4]
        stp  [p5 + PLACE_Y], p0
        ldp  p0, [p4 + 8]
        stp  [p5 + PLACE_Z], p0
        ldp  p0, [p4 + 12]
        mulf p0, #1 / RADIANS
        ftoi p0, p0
        stw  [p5 + PLACE_ANGLE_Y], r0
        movf p0, #1
        stp  [p5 + PLACE_SCALE_X], p0
        stp  [p5 + PLACE_SCALE_Y], p0
        stp  [p5 + PLACE_SCALE_Z], p0
        addp p4, #16
        addp p5, #PLACE_SIZE
        cmpp p5, #plane_places + JOINTS * PLACE_SIZE
        jne  @part
        ldp  p0, [plane_angles]
        stp  [plane_places + PLACE_ANGLE_X], p0
        ldw  r0, [plane_angles + 4]
        stw  [plane_places + PLACE_ANGLE_Z], r0
        ldp  p0, [plane_y]
        stp  [plane_places + PLACE_Y], p0
        ; The parts that move. A trailing edge goes down with a positive angle.
        ldp  p0, [flaps]
        mulf p0, #5461                ; 30 degrees
        ftoi p0, p0
        stw  [plane_places + LEFT_FLAP_PART * PLACE_SIZE + PLACE_ANGLE_X], r0
        stw  [plane_places + RIGHT_FLAP_PART * PLACE_SIZE + PLACE_ANGLE_X], r0
        ldp  p0, [aileron]
        mulf p0, #3600
        ftoi p0, p0
        stw  [plane_places + LEFT_AILERON_PART * PLACE_SIZE + PLACE_ANGLE_X], r0
        neg  r0
        stw  [plane_places + RIGHT_AILERON_PART * PLACE_SIZE + PLACE_ANGLE_X], r0
        ldp  p0, [elevator]
        mulf p0, #-4500
        ldw  r2, [p7 + P_FLAGS]
        test r2, #FLAG_JET
        jeq  @tail
        mulf p0, #0.4                 ; the whole tailplane moves
@tail:  ftoi p0, p0
        stw  [plane_places + ELEVATOR_PART * PLACE_SIZE + PLACE_ANGLE_X], r0
        ldp  p0, [rudder]
        mulf p0, #-3600
        ftoi p0, p0
        stw  [plane_places + RUDDER_PART * PLACE_SIZE + PLACE_ANGLE_Y], r0
        ldw  r0, [propeller]
        stw  [plane_places + PROPELLER_PART * PLACE_SIZE + PLACE_ANGLE_Z], r0
        stw  [plane_places + PROPELLER_2_PART * PLACE_SIZE + PLACE_ANGLE_Z], r0
        ; The wheels go up into the hull, and are gone there.
        ldp  p0, [wheels]
        cmpf p0, #1
        jeq  @out
        movp p1, p0
        negf p1
        addf p1, #1
        ldp  p2, [p7 + P_LEGS]
        ldp  p2, [p2 + LEG_PLACE + 4]
        mulf p1, p2
        mulf p1, #-0.7
        stp  [plane_places + WHEELS_PART * PLACE_SIZE + PLACE_Y], p1
        cmpf p0, #0.02
        jges @out
        movf p0, #0.001
        stp  [plane_places + WHEELS_PART * PLACE_SIZE + PLACE_SCALE_X], p0
        stp  [plane_places + WHEELS_PART * PLACE_SIZE + PLACE_SCALE_Y], p0
        stp  [plane_places + WHEELS_PART * PLACE_SIZE + PLACE_SCALE_Z], p0
@out:
        ; From the inside its disc would cover the sky, which is on a layer behind this picture.
        ldw  r0, [view]
        test r0, r0
        jne  @shadow
        movf p0, #0.001
        stp  [plane_places + PROPELLER_PART * PLACE_SIZE + PLACE_SCALE_X], p0
        stp  [plane_places + PROPELLER_PART * PLACE_SIZE + PLACE_SCALE_Y], p0
        stp  [plane_places + PROPELLER_2_PART * PLACE_SIZE + PLACE_SCALE_X], p0
        stp  [plane_places + PROPELLER_2_PART * PLACE_SIZE + PLACE_SCALE_Y], p0
@shadow:

        ; Its shadow lies on the ground, as if the sun were right above.
        ldp  p0, [above_ground]
        cmpf p0, #400
        jgts @hull
        call new_place
        ldp  p0, [ground_below]
        ldp  p1, [lift]
        mulf p1, #1.6
        addf p0, p1
        stp  [p5 + PLACE_Y], p0
        ldw  r0, [plane_angles + 2]
        stw  [p5 + PLACE_ANGLE_Y], r0
        ldp  p7, [plane]
        ldp  p0, [p7 + P_SHADOW]
        stp  [p5 + PLACE_SCALE_X], p0
        stp  [p5 + PLACE_SCALE_Z], p0
        movp p0, #shadow
        call add_mesh
@hull:  ldp  p7, [plane]
        ldp  p0, [p7 + PLANE_MODEL]
        movp p5, #plane_places
        jmp  add_mesh

; The parts of a plane's model.
HULL_PART          = 0
LEFT_FLAP_PART     = 1
RIGHT_FLAP_PART    = 2
LEFT_AILERON_PART  = 3
RIGHT_AILERON_PART = 4
ELEVATOR_PART      = 5
RUDDER_PART        = 6
PROPELLER_PART     = 7
PROPELLER_2_PART   = 8
WHEELS_PART        = 9

; ---- The ball in the panel ----

; It is a picture of its own, right behind the hole in the panel.
BALL_X    = 79                        ; the middle of the hole
BALL_Y    = PANEL_TOP + 28
BALL_HALF = 22
horizon_picture:
        .long PICTURE + ((BALL_Y - BALL_HALF) * SCREEN_WIDTH + BALL_X - BALL_HALF) * 2
        .word BALL_HALF * 2, BALL_HALF * 2, SCREEN_WIDTH, 0, rgb(0, 0, 0), 0
horizon_camera:
        .float 0.0, 0.0, 0.0
        .word 0, 0, 0, 0
        .float 200.0, 1.0
        .word BALL_HALF, BALL_HALF
no_haze: .float 1000.0, 2000.0
        .word 0, 0

draw_horizon:
        ldw  r0, [panel_shown]
        test r0, r0
        jeq  @done
        command SCENE_PICTURE, 1, horizon_picture
        command SCENE_CAMERA, 1, horizon_camera
        command SCENE_LIGHTS, 0, day_lights
        command SCENE_FOG, 0, no_haze
        call new_place
        ldw  r8, [plane_angles + 4]
        neg  r8
        stw  [p5 + PLACE_ANGLE_Z], r8
        ; A degree is 0.05 high, so an angle of 65,536 is 18.
        ldw  r0, [plane_angles]
        exts p0, r0
        itof p0, p0
        mulf p0, #-18.0 / 65536
        limit p0, -2.6, 2.6
        sin  p1, r8
        mulf p1, p0
        stp  [p5 + PLACE_X], p1
        cos  p1, r8
        mulf p1, p0
        stp  [p5 + PLACE_Y], p1
        movf p0, #10
        stp  [p5 + PLACE_Z], p0
        movp p0, #horizon
        jmp  add_mesh
@done:  ret

; ---- Showing a picture ----

; What the layers and the sprites show with a picture. It waits until the 3D unit has drawn that picture.
SHOW_SKY_Y   = 0
SHOW_ANGLE   = 4
SHOW_CENTER  = 6
SHOW_FRONT   = 8                      ; what layer 2 shows
SHOW_SIGNS   = 12
SIGNS        = 24
SHOW_SIZE    = SHOW_SIGNS + SIGNS * SPRITE_SIZE
FRONT_NONE   = 0
FRONT_PANEL  = 1
FRONT_STRIP  = 2
        .var show, SHOW_SIZE          ; for the list that is made now
        .var show_later, SHOW_SIZE    ; for the one that the 3D unit has
        .var show_waits, 2            ; 1 until that one is on the screen
        .var picture_time, 2          ; the frame in which the last list started
        .var pictures, 2              ; how many

; Start the list that is ready.
start_picture:
        ldw  r0, [FRAME]
        stw  [picture_time], r0
        ldw  r0, [map_open]
        test r0, r0
        jeq  @scene
        ret
@scene: movp p0, #list
        stp  [SCENE], p0
        ldw  r2, [SCENE_TIME]
        ldw  r0, [longest_list]
        cmp  r2, r0
        jleu @shorter
        stw  [longest_list], r2
@shorter:
        copy_bytes show, show_later, SHOW_SIZE
        mov  r0, #1
        stw  [show_waits], r0
        ldw  r0, [pictures]
        add  r0, #1
        stw  [pictures], r0
        ret
        .var longest_list, 2          ; in lines, of which a frame has 320

; In each vertical blank: if the picture has come, show what belongs to it. Changes p0.
show_picture:
        ldw  r0, [show_waits]
        test r0, r0
        jeq  @done
        ldw  r0, [SCENE_BUSY]
        test r0, r0
        jne  @done
        stw  [show_waits], r0
        copy_bytes show_later + SHOW_SIGNS, SPRITES, SIGNS * SPRITE_SIZE
        ldp  p0, [show_later + SHOW_SKY_Y]
        stp  [LAYER0_Y_FINE], p0
        ldw  r0, [show_later + SHOW_ANGLE]
        stw  [LAYER0_ANGLE], r0
        ldw  r0, [show_later + SHOW_CENTER]
        stw  [LAYER0_CENTER_Y], r0
        ldw  r0, [show_later + SHOW_FRONT]
        cmp  r0, #FRONT_PANEL
        jeq  @panel
        cmp  r0, #FRONT_STRIP
        jeq  @strip
        mov  r0, #0
        stw  [LAYER2_MODE], r0
        ret
@panel: movp p0, #PANEL_AT
        stp  [LAYER2_IMAGE], p0
        mov  r0, #SCREEN_WIDTH
        stw  [LAYER2_WIDTH], r0
        mov  r0, #height(panel)
        stw  [LAYER2_HEIGHT], r0
        mov  r0, #-PANEL_TOP
        stw  [LAYER2_Y], r0
        mov  r0, #0
        stw  [LAYER2_CUT_TOP], r0
        mov  r0, #MODE_DIRECT
        stw  [LAYER2_MODE], r0
@done:  ret
@strip: movp p0, #SHADE_AT
        stp  [LAYER2_IMAGE], p0
        mov  r0, #width(shade)
        stw  [LAYER2_WIDTH], r0
        stw  [LAYER2_HEIGHT], r0
        mov  r0, #0
        stw  [LAYER2_Y], r0
        ldw  r0, [strip_from]
        stw  [LAYER2_CUT_TOP], r0
        mov  r0, #MODE_DIRECT | MODE_WRAP | BLEND_MIX
        stw  [LAYER2_MODE], r0
        ret
STRIP_TOP = 204                       ; below the numbers of the outside view
        .var strip_from, 2            ; the line where the dark strip begins
