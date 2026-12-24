; A chrome slime hops among columns while a golden snake and three lamps go around it.
; Shows off the 3D unit: reflections, lamps, fog, parts that hang on each other, glows, smaller copies
; of textures and a polished floor.
; Run it with: slime run games/2/chrome.slime --frames 300 --png chrome.png
        .console 2
        .title "Chrome"
        .id    "chrome"
        .reset start
        .sticks

        .include "shared/scene.asm"

; ---- What is in video RAM ----

PICTURE   = VIDEO
; What chrome reflects: above and then below the horizon. The first half is drawn anew for every picture,
; because the lamps move. Below the floor everything is upside down, so there chrome starts with BELOW_AT.
BELOW_AT  = PICTURE + SCREEN_WIDTH * SCREEN_HEIGHT * 2
CHROME_AT = BELOW_AT + count(below_art) * 2
ABOVE_AT  = CHROME_AT + (count(above_art) + count(below_art)) * 2
MARBLE_AT = ABOVE_AT + count(above_art) * 2
STONE_AT  = MARBLE_AT + count(marble_art) * 2
GLOW_AT   = STONE_AT + count(stone_art) * 2

        .asset above_art, direct, file="chrome/above.png"
        .asset below_art, direct, file="chrome/below.png"
        .asset marble_art, direct, file="chrome/marble.png", levels=7
        .asset stone_art, direct, file="chrome/stone.png", levels=6
        .asset glow_art, direct, file="chrome/glow.png"

; ---- Models. `node scripts/draw-chrome.mjs` makes them ----

; The numbers of materials in the list below, by the names in the models.
CHROME = 0
GOLD   = 1
EYES   = 2
STONE  = 3
MARBLE = 4
SKY    = 5
LAMP1  = 6
LAMP2  = 7
LAMP3  = 8
GLOW1  = 9
GLOW2  = 10
GLOW3  = 11
ABOVE  = 12
MATERIALS = 13

JOINT0  = 0
JOINT1  = 1
JOINT2  = 2
JOINT3  = 3
JOINT4  = 4
JOINT5  = 5
JOINT6  = 6
JOINT7  = 7
JOINT8  = 8
JOINT9  = 9
JOINT10 = 10
JOINT11 = 11
JOINT12 = 12
JOINT13 = 13
JOINT14 = 14
JOINT15 = 15
SNAKE_PARTS = 16
LAMP_PARTS  = 4                       ; one for the place that they go around, and three lamps

        .asset slime, mesh, file="chrome/slime.obj"
        .asset snake, mesh, file="chrome/snake.obj", parts=1
        .asset column, mesh, file="chrome/column.obj"
        .asset ground, mesh, file="chrome/floor.obj"
        .asset sky, mesh, file="chrome/sky.obj"
        .asset lamps, mesh, file="chrome/lamps.obj", parts=1
        .asset glows, mesh, file="chrome/glows.obj", parts=1
        .asset flat, mesh, file="chrome/flat.obj"

LAMP1_COLOR = rgb(255, 190, 90)
LAMP2_COLOR = rgb(70, 230, 255)
LAMP3_COLOR = rgb(255, 80, 200)
HORIZON     = rgb(255, 140, 90)       ; the first color of the sky

        .macro texture mode, image, art, color, alpha, glow
        .word \mode, 0
        .long \image
        .word width(\art), height(\art), levels(\art), \alpha, \color, \glow
        .endm

        .macro plain mode, color, glow
        .word \mode, 0
        .long 0
        .word 0, 0, 0, 0, \color, \glow
        .endm

        .macro shiny around, color, glow
        .word MODE_DIRECT | MATERIAL_SHINY | MATERIAL_SMOOTH | MATERIAL_CLAMP, 0
        .long \around
        .word width(above_art), 2 * height(above_art), 0, 0, \color, \glow
        .endm

GLOWS = MODE_DIRECT | MATERIAL_SMOOTH | MATERIAL_CLAMP | BLEND_ADD

; All of them, with the picture that chrome reflects.
        .macro all_materials around
        shiny \around, rgb(255, 255, 255), 215
        shiny \around, rgb(255, 200, 70), 200
        shiny \around, rgb(70, 60, 80), 200
        texture MODE_DIRECT, STONE_AT, stone_art, rgb(255, 255, 255), 0, 0
        texture MODE_DIRECT | MATERIAL_SMOOTH | BLEND_MIX, MARBLE_AT, marble_art, rgb(255, 255, 255), 176, 0
        plain 0, rgb(255, 255, 255), 256
        plain 0, rgb(255, 235, 190), 256
        plain 0, rgb(200, 255, 255), 256
        plain 0, rgb(255, 200, 245), 256
        texture GLOWS, GLOW_AT, glow_art, LAMP1_COLOR, 200, 256
        texture GLOWS, GLOW_AT, glow_art, LAMP2_COLOR, 200, 256
        texture GLOWS, GLOW_AT, glow_art, LAMP3_COLOR, 200, 256
        texture MODE_DIRECT, ABOVE_AT, above_art, rgb(255, 255, 255), 0, 256
        .endm

materials:
        all_materials CHROME_AT
mirrored_materials:
        all_materials BELOW_AT

; ---- The list ----

; First comes the picture of what is above the horizon, with the lamps in it, for chrome to reflect.
; Then things are drawn once below the floor as in a mirror, then comes the floor, which lets them shine
; through, and then they are drawn above it.
scene:  draw_picture above
        use_camera above_camera
        use_materials materials, MATERIALS
        draw_mesh flat, ahead
        draw_mesh glows, reflected_lamps
        draw_mesh glows, reflected_lamps    ; twice, to make them brighter
        draw_picture picture
        use_camera camera
        use_materials mirrored_materials, MATERIALS
        draw_mesh sky, sky_place
        use_lights mirrored_lights, LIGHTS
        use_fog haze
        draw_mesh slime, mirrored_slime
        draw_mesh snake, mirrored_snake
        draw_mesh column, mirrored_columns, count=COLUMNS
        draw_mesh lamps, mirrored_lamps
        draw_mesh glows, mirrored_glows
        use_lights lights, LIGHTS
        use_materials materials, MATERIALS
        draw_mesh ground, still
        draw_mesh slime, slime_place
        draw_mesh snake, snake_places
        draw_mesh column, columns, count=COLUMNS
        draw_mesh lamps, lamp_places
        draw_mesh glows, glow_places
        .word SCENE_END

picture:
        .long PICTURE
        .word SCREEN_WIDTH, SCREEN_HEIGHT, SCREEN_WIDTH, PICTURE_DITHER, HORIZON, 0

; The picture of what is above the horizon fits a square that is 1 ahead and goes from -1 to 1.
above:  .long CHROME_AT
        .word width(above_art), height(above_art), width(above_art), 0, 0, 0
above_camera:
        .float 0.0, 0.0, 0.0
        .word 0, 0, 0, 0
        .float 64.0, 0.25
        .word width(above_art) / 2, height(above_art) / 2
ahead:  .word 0, 0, 0, 0
        .float 0.0, 0.0, 1.0, 1.0, 1.0, 1.0

haze:   .float 9.0, 21.0
        .word HORIZON, 0

still:  .word 0, 0, 0, 0
        .float 0.0, 0.0, 0.0, 1.0, 1.0, 1.0

; Where the lamps start in the picture that chrome reflects: just before the square.
small:  .word 0, 0, 0, 0
        .float 0.0, 0.0, 0.99, 1.0, 1.0, 1.0
        .word 0, 0, 0, 0
        .float 0.0, 0.0, 0.0, 0.16, 0.16, 1.0

COLUMNS = 8

; A column at a place, turned a little so that no two are the same.
        .macro stand x, z, turn, up
        .word 0, 0, \turn, 0
        .float \x, 0.0, \z, 1.0, \up, 1.0
        .endm

columns:
        stand  8.0,  3.2, $0800, 1.0
        stand  3.2,  8.0, $1300, 1.0
        stand -3.2,  8.0, $2100, 1.0
        stand -8.0,  3.2, $0300, 1.0
        stand -8.0, -3.2, $1700, 1.0
        stand -3.2, -8.0, $0C00, 1.0
        stand  3.2, -8.0, $1D00, 1.0
        stand  8.0, -3.2, $0500, 1.0
mirrored_columns:
        stand  8.0,  3.2, $0800, -1.0
        stand  3.2,  8.0, $1300, -1.0
        stand -3.2,  8.0, $2100, -1.0
        stand -8.0,  3.2, $0300, -1.0
        stand -8.0, -3.2, $1700, -1.0
        stand -3.2, -8.0, $0C00, -1.0
        stand  3.2, -8.0, $1D00, -1.0
        stand  8.0, -3.2, $0500, -1.0

; ---- What moves ----

LIGHTS = 5                            ; a base, the setting sun and three lamps

; What does not change of the lights.
first_lights:
        .word LIGHT_BASE, rgb(70, 52, 88)
        .float 0.0, 0.0, 0.0, 0.0
        .word LIGHT_SUN, rgb(120, 70, 60)
        .float -0.6, 0.5, 1.0, 0.0
        .word LIGHT_LAMP, LAMP1_COLOR
        .float 0.0, 0.0, 0.0, LAMP_REACH
        .word LIGHT_LAMP, LAMP2_COLOR
        .float 0.0, 0.0, 0.0, LAMP_REACH
        .word LIGHT_LAMP, LAMP3_COLOR
        .float 0.0, 0.0, 0.0, LAMP_REACH
LAMP_REACH = 7.5

        .var lights, LIGHTS * LIGHT_SIZE
        .var mirrored_lights, LIGHTS * LIGHT_SIZE
        .var camera, CAMERA_SIZE
        .var sky_place, PLACE_SIZE
        .var slime_place, PLACE_SIZE
        .var mirrored_slime, PLACE_SIZE
        .var snake_places, SNAKE_PARTS * PLACE_SIZE
        .var mirrored_snake, SNAKE_PARTS * PLACE_SIZE
        .var lamp_places, LAMP_PARTS * PLACE_SIZE
        .var mirrored_lamps, LAMP_PARTS * PLACE_SIZE
        .var glow_places, LAMP_PARTS * PLACE_SIZE
        .var reflected_lamps, LAMP_PARTS * PLACE_SIZE
        .var mirrored_glows, LAMP_PARTS * PLACE_SIZE

        .var time, 2                  ; frames
        .var heading, 2               ; where the camera looks
        .var tilt, 2                  ; how far down
        .var rest, 2                  ; frames until the next hop
        .var height, 4                ; of the slime
        .var speed, 4
        .var stretch, 4               ; how much taller it is than at rest
        .var stretch_speed, 4

start:  copy_asset above_art, ABOVE_AT
        copy_asset below_art, BELOW_AT
        copy_asset below_art, BELOW_AT + (count(below_art) + count(above_art)) * 2
        copy_asset marble_art, MARBLE_AT
        copy_asset stone_art, STONE_AT
        copy_asset glow_art, GLOW_AT
        copy_bytes first_lights, lights, LIGHTS * LIGHT_SIZE
        copy_bytes first_lights, mirrored_lights, LIGHTS * LIGHT_SIZE
        copy_bytes still, sky_place, PLACE_SIZE
        copy_bytes still, slime_place, PLACE_SIZE
        copy_bytes still, lamp_places, PLACE_SIZE
        copy_bytes still, glow_places, PLACE_SIZE
        copy_rows still, lamp_places + PLACE_SIZE, PLACE_SIZE, LAMP_PARTS - 1, 0, PLACE_SIZE
        copy_rows still, glow_places + PLACE_SIZE, PLACE_SIZE, LAMP_PARTS - 1, 0, PLACE_SIZE
        copy_bytes small, reflected_lamps, PLACE_SIZE
        copy_rows small + PLACE_SIZE, reflected_lamps + PLACE_SIZE, PLACE_SIZE, LAMP_PARTS - 1, 0, PLACE_SIZE
        copy_rows still, snake_places, PLACE_SIZE, SNAKE_PARTS, 0, PLACE_SIZE
        call hang_snake

        movp p0, #PICTURE
        stp  [LAYER0_IMAGE], p0
        mov  r0, #SCREEN_WIDTH
        stw  [LAYER0_WIDTH], r0
        mov  r0, #SCREEN_HEIGHT
        stw  [LAYER0_HEIGHT], r0
        mov  r0, #MODE_DIRECT
        stw  [LAYER0_MODE], r0
        mov  r0, #$0A00
        stw  [tilt], r0
        mov  r0, #60
        stw  [rest], r0
        movf p0, #240
        stp  [camera + CAMERA_ZOOM], p0
        movf p0, #0.25
        stp  [camera + CAMERA_NEAR], p0
        mov  r0, #SCREEN_WIDTH / 2
        stw  [camera + CAMERA_CENTER_X], r0
        mov  r0, #SCREEN_HEIGHT / 2
        stw  [camera + CAMERA_CENTER_Y], r0

@loop:  vsync
        ldw  r0, [time]
        add  r0, #1
        stw  [time], r0
        call move_camera
        call move_slime
        call move_snake
        call move_lamps
        call reflect_lamps
        call mirror
        movp p0, #scene
        call start_scene
        jmp  @loop

; ---- The camera ----

DISTANCE = 7.4                        ; from the point that it looks at, just above the slime's middle
LOOK_AT  = 1.1
LOWEST   = $0180
HIGHEST  = $2C00

; Turn slowly around the slime. The left stick or the cross moves the camera too.
move_camera:
        ldw  r8, [PORT1_LEFT_X]
        ldw  r9, [PORT1_LEFT_Y]
        ldw  r0, [PORT1_HELD]
        test r0, #PAD_LEFT
        jeq  @not_left
        mov  r8, #-256
@not_left:
        test r0, #PAD_RIGHT
        jeq  @not_right
        mov  r8, #256
@not_right:
        test r0, #PAD_UP
        jeq  @not_up
        mov  r9, #-256
@not_up:
        test r0, #PAD_DOWN
        jeq  @not_down
        mov  r9, #256
@not_down:
        ldw  r0, [heading]
        sub  r0, r8
        add  r0, #40
        stw  [heading], r0
        sar  r9, #1
        ldw  r1, [tilt]
        sub  r1, r9
        cmp  r1, #LOWEST
        jges @high_enough
        mov  r1, #LOWEST
@high_enough:
        cmp  r1, #HIGHEST
        jles @low_enough
        mov  r1, #HIGHEST
@low_enough:
        stw  [tilt], r1
        stw  [camera + CAMERA_ANGLE_Y], r0
        neg  r1
        stw  [camera + CAMERA_ANGLE_X], r1

        ; Go back from the point that it looks at.
        ldw  r1, [tilt]
        cos  p2, r1
        mulf p2, #-DISTANCE           ; along the floor
        sin  p3, r0
        mulf p3, p2
        stp  [camera + CAMERA_X], p3
        stp  [sky_place + PLACE_X], p3
        cos  p3, r0
        mulf p3, p2
        stp  [camera + CAMERA_Z], p3
        stp  [sky_place + PLACE_Z], p3
        sin  p3, r1
        mulf p3, #DISTANCE
        addf p3, #LOOK_AT
        stp  [camera + CAMERA_Y], p3
        stp  [sky_place + PLACE_Y], p3
        ret

; ---- The slime ----

FALL       = 0.008                    ; how much faster it falls with each frame
HOP        = 0.17
STIFF      = 0.09                     ; how fast it gets back to its own shape
SOFT       = 0.9                      ; how much of its wobble is left after each frame

move_slime:
        ldp  p2, [height]
        ldp  p3, [speed]
        ldp  p4, [stretch_speed]
        cmpf p2, #0
        jgts @in_the_air
        ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_A
        jne  @hop
        ldw  r0, [rest]
        sub  r0, #1
        stw  [rest], r0
        cmp  r0, #14
        jgts @done
        ; It ducks before it hops.
        subf p4, #0.012
        cmp  r0, #0
        jne  @done
@hop:   mov  r0, #110
        stw  [rest], r0
        movf p3, #HOP
        movf p4, #0.1
@in_the_air:
        addf p2, p3
        subf p3, #FALL
        cmpf p2, #0
        jgts @done
        ; Landing pushes it flat.
        movp p5, p3
        mulf p5, #0.8
        addf p4, p5
        movf p2, #0
        movf p3, #0
@done:  stp  [height], p2
        stp  [speed], p3
        stp  [slime_place + PLACE_Y], p2

        ; Its shape is a spring. What it gets taller it gets thinner.
        ldp  p5, [stretch]
        addf p5, p4
        stp  [stretch], p5
        movp p6, p5
        mulf p6, #STIFF
        subf p4, p6
        mulf p4, #SOFT
        stp  [stretch_speed], p4
        movp p6, p5
        addf p6, #1
        stp  [slime_place + PLACE_SCALE_Y], p6
        mulf p5, #-0.5
        addf p5, #1
        stp  [slime_place + PLACE_SCALE_X], p5
        stp  [slime_place + PLACE_SCALE_Z], p5

        ; It looks at the camera, and a little to both sides.
        ldw  r0, [time]
        shl  r0, #6
        sin  p2, r0
        mulf p2, #$1000
        ftoi p2, p2
        ldw  r0, [heading]
        add  r4, r0
        stw  [slime_place + PLACE_ANGLE_Y], r4
        ret

; ---- The snake ----

GAP       = 0.52                      ; between its joints
SNAKE_WAY = 2.9                       ; how far it stays from the slime
; The angle from one part to the next, so that they go around in a circle.
BEND      = 1870                      ; GAP / SNAKE_WAY / 2π × 65,536

; Hang each part behind the one before it.
hang_snake:
        movp p1, #snake_places + PLACE_SIZE
        mov  r0, #0
        movf p2, #-GAP
@part:  stw  [p1 + PLACE_PARENT], r0
        stp  [p1 + PLACE_Z], p2
        addp p1, #PLACE_SIZE
        add  r0, #1
        cmp  r0, #SNAKE_PARTS - 1
        jne  @part
        ret

; The head goes around the slime. Behind it, waves run down to the tail.
move_snake:
        ldw  r8, [time]
        mov  r0, #110
        mul  p5, r8, r0               ; r10 = how far around it is
        neg  r10
        cos  p2, r10
        mulf p2, #SNAKE_WAY
        stp  [snake_places + PLACE_X], p2
        sin  p2, r10
        mulf p2, #SNAKE_WAY
        stp  [snake_places + PLACE_Z], p2
        neg  r10                      ; ahead is a quarter turn from there
        add  r10, #$8000
        stw  [snake_places + PLACE_ANGLE_Y], r10
        ; It rises and dives.
        mov  r9, r8
        mov  r0, #300
        mul  p4, r8, r0               ; r8 = the wave at the head
        sin  p2, r8
        mulf p2, #0.35
        addf p2, #0.8
        stp  [snake_places + PLACE_Y], p2
        cos  p2, r8
        mulf p2, #$0780
        ftoi p2, p2
        stw  [snake_places + PLACE_ANGLE_X], r4
        movp p6, #snake_places + PLACE_SIZE
        mov  r11, #SNAKE_PARTS - 1
@part:  sub  r8, #$1100
        ; Each part turns by how much the slope changes along the wave.
        sin  p2, r8
        mulf p2, #$0300
        ftoi p2, p2
        stw  [p6 + PLACE_ANGLE_X], r4
        cos  p2, r8
        mulf p2, #$0280
        addf p2, #BEND
        ftoi p2, p2
        neg  r4
        neg  r4
        stw  [p6 + PLACE_ANGLE_Y], r4
        addp p6, #PLACE_SIZE
        sub  r11, #1
        jne  @part
        ret

; ---- The lamps ----

LAMP_WAY = 4.0

move_lamps:
        movp p5, #lights + 2 * LIGHT_SIZE
        movp p6, #lamp_places + PLACE_SIZE
        movp p7, #glow_places + PLACE_SIZE
        ldw  r8, [time]
        mov  r0, #70
        mul  p4, r8, r0               ; r8 = where the first lamp is
        ldw  r9, [time]
        shl  r9, #8                   ; r9 = how it rises and falls
        mov  r1, #3
@lamp:  cos  p2, r8
        mulf p2, #LAMP_WAY
        sin  p3, r8
        mulf p3, #LAMP_WAY
        stp  [p5 + LIGHT_X], p2
        stp  [p5 + LIGHT_Z], p3
        stp  [p6 + PLACE_X], p2
        stp  [p6 + PLACE_Z], p3
        stp  [p7 + PLACE_X], p2
        stp  [p7 + PLACE_Z], p3
        sin  p2, r9
        mulf p2, #0.7
        addf p2, #1.9
        stp  [p5 + LIGHT_Y], p2
        stp  [p6 + PLACE_Y], p2
        stp  [p7 + PLACE_Y], p2
        ; The glow looks at the camera.
        ldw  r0, [camera + CAMERA_ANGLE_X]
        stw  [p7 + PLACE_ANGLE_X], r0
        ldw  r0, [camera + CAMERA_ANGLE_Y]
        stw  [p7 + PLACE_ANGLE_Y], r0
        addp p5, #LIGHT_SIZE
        addp p6, #PLACE_SIZE
        addp p7, #PLACE_SIZE
        add  r8, #65536 / 3
        add  r9, #$4800
        sub  r1, #1
        jne  @lamp
        ret

; Find where chrome reflects each lamp, as if all of the slime was at its middle. The spec tells where a
; direction is in a picture of the surroundings.
MIDDLE  = 0.9                         ; how high the slime's middle is
HORIZON_AT = 0.75                     ; how far the horizon is from the middle of the picture

reflect_lamps:
        movp p5, #lamp_places + PLACE_SIZE
        movp p6, #reflected_lamps + PLACE_SIZE
        mov  r8, #3
@lamp:  ldp  p0, [p5 + PLACE_X]
        ldp  p1, [p5 + PLACE_Z]
        ldp  p2, [p5 + PLACE_Y]
        subf p2, #MIDDLE
        ldp  p3, [height]
        subf p2, p3
        ; The distance plus the height, for a direction's 1 plus its height.
        movp p3, p0
        mulf p3, p0
        movp p7, p1
        mulf p7, p1
        addf p3, p7
        movp p7, p2
        mulf p7, p2
        addf p3, p7
        sqrt p3, p3
        addf p3, p2
        divf p0, p3
        divf p1, p3
        mulf p0, #HORIZON_AT
        mulf p1, #HORIZON_AT
        stp  [p6 + PLACE_X], p0
        stp  [p6 + PLACE_Y], p1
        addp p5, #PLACE_SIZE
        addp p6, #PLACE_SIZE
        sub  r8, #1
        jne  @lamp
        ret

; ---- The mirror ----

; Make copies of everything that moves, upside down below the floor.
mirror: copy_bytes slime_place, mirrored_slime, PLACE_SIZE
        copy_bytes snake_places, mirrored_snake, SNAKE_PARTS * PLACE_SIZE
        copy_bytes lamp_places, mirrored_lamps, LAMP_PARTS * PLACE_SIZE
        copy_bytes glow_places, mirrored_glows, LAMP_PARTS * PLACE_SIZE
        copy_bytes lights, mirrored_lights, LIGHTS * LIGHT_SIZE
        movp p1, #mirrored_slime
        call flip
        movp p1, #mirrored_snake
        call flip
        movp p1, #mirrored_lamps
        call flip
        movp p1, #mirrored_glows
        call flip
        movp p1, #mirrored_lights
        mov  r4, #LIGHTS
@light: ldp  p0, [p1 + LIGHT_Y]
        negf p0
        stp  [p1 + LIGHT_Y], p0
        addp p1, #LIGHT_SIZE
        sub  r4, #1
        jne  @light
        ret

; Turn a place upside down. What hangs on it follows by itself.
; In: p1 = the place.
; Changes: p0.
flip:   ldp  p0, [p1 + PLACE_Y]
        negf p0
        stp  [p1 + PLACE_Y], p0
        ldp  p0, [p1 + PLACE_SCALE_Y]
        negf p0
        stp  [p1 + PLACE_SCALE_Y], p0
        ldw  r0, [p1 + PLACE_ANGLE_X]
        neg  r0
        stw  [p1 + PLACE_ANGLE_X], r0
        ldw  r0, [p1 + PLACE_ANGLE_Z]
        neg  r0
        stw  [p1 + PLACE_ANGLE_Z], r0
        ret
