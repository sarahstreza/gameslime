; A flight over islands that the console makes up itself.
; Shows off layers: a sky, clouds and a sea that go into the distance, and a glider that banks.
; Run it with: slime run games/2/islands.slime --frames 300 --png islands.png
        .console 2
        .title "Islands"
        .id    "islands"
        .reset start
        .line  fog

        .include "shared/floor.asm"

; The land is a picture of indexed pixels that repeats in both directions. A pixel's upper 5 bits are
; how high the land is, and its lower 3 how bright.
LAND       = VIDEO
LAND_SIZE  = 512                      ; pixels on each side
WRAP       = LAND_SIZE - 1
ROUGHNESS  = 90                       ; the largest steps between points, up and down together
ISLANDS    = 64                       ; about how far apart hills and bays are
SEA        = 15 * 8                   ; what is lower is water

SKY        = LAND + LAND_SIZE * LAND_SIZE
SKY_HEIGHT = 512                      ; the horizon is in the middle
GLIDER     = SKY + SKY_HEIGHT * 2

CLOUD_PALETTE  = 1
GLIDER_PALETTE = 2

        .var sea_lines, SCREEN_HEIGHT * LINE_RECORD_SIZE
        .var cloud_lines, SCREEN_HEIGHT * LINE_RECORD_SIZE
        .var time, 2                  ; frames since takeoff
        .var fog_next, 4              ; the next entry of `fog_table`

start:  mov  r0, #4
        stw  [SEED], r0
        copy_asset land_colors, PALETTES
        copy_asset glider_colors, PALETTES + GLIDER_PALETTE * PALETTE_SIZE
        copy_asset glider, GLIDER
        call make_cloud_colors
        call make_sky

        ; Show the land while it is made.
        movp p0, #LAND
        stp  [LAYER2_IMAGE], p0
        mov  r0, #LAND_SIZE
        stw  [LAYER2_WIDTH], r0
        stw  [LAYER2_HEIGHT], r0
        mov  r0, #MODE_INDEXED | MODE_WRAP
        stw  [LAYER2_MODE], r0
        call make_land
        call light_land
        call set_layers

        movf p0, #100
        stp  [floor_x], p0
        stp  [floor_y], p0
        vsync
        call fly                      ; the fog needs its table before the first interrupt
        mov  r0, #INT_LINE
        stw  [INT_ENABLE], r0
        ei
@loop:  vsync
        call fly
        jmp  @loop

; ---- The land ----

; Point a pair at a pixel of the land.
        .macro point low, high, x, y
        mov  \low, \y
        shl  \low, #9
        or   \low, \x
        mov  \high, \y
        shr  \high, #7
        add  \high, #hi(LAND)
        .endm

; Add the height of a neighbor of r8, r9 to r12.
        .macro add_neighbor right, down
        mov  r0, r8
        add  r0, \right
        and  r0, #WRAP
        mov  r1, r9
        add  r1, \down
        and  r1, #WRAP
        point r2, r3, r0, r1
        ldb  r0, [p1]
        add  r12, r0
        .endm

; Make land from points of any height, which are far apart. Then set the points halfway between others
; to their average and a random step, and again at half the distance with smaller steps.
make_land:
        mov  r9, #0
@point_row:
        mov  r8, #0
@point: ldw  r12, [RANDOM]
        shr  r12, #8
        point r2, r3, r8, r9
        stb  [p1], r12
        add  r8, #ISLANDS
        cmp  r8, #LAND_SIZE
        jltu @point
        add  r9, #ISLANDS
        cmp  r9, #LAND_SIZE
        jltu @point_row
        mov  r10, #ISLANDS            ; between points that are done
        mov  r13, #ROUGHNESS
@size:  mov  r11, r10
        shr  r11, #1
        mov  r14, r11
        neg  r14                      ; the same distance the other way
        ; The middle of each square, from its corners.
        mov  r9, r11
@square_row:
        mov  r8, r11
@square:
        mov  r12, #0
        add_neighbor r14, r14
        add_neighbor r11, r14
        add_neighbor r14, r11
        add_neighbor r11, r11
        call set_height
        add  r8, r10
        cmp  r8, #LAND_SIZE
        jltu @square
        add  r9, r10
        cmp  r9, #LAND_SIZE
        jltu @square_row
        ; The middle of each side, from its ends and the middles beside it.
        mov  r9, #0
@side_row:
        mov  r8, #0
        test r9, r11
        jne  @side
        mov  r8, r11
@side:  mov  r12, #0
        add_neighbor r14, #0
        add_neighbor r11, #0
        add_neighbor #0, r14
        add_neighbor #0, r11
        call set_height
        add  r8, r10
        cmp  r8, #LAND_SIZE
        jltu @side
        add  r9, r11
        cmp  r9, #LAND_SIZE
        jltu @side_row
        ; Halve the distance, and take 0.6 of the roughness.
        mov  r0, #$9A
        mulq r13, r13, r0
        mov  r10, r11
        cmp  r10, #1
        jne  @size
        ret

; Set the height of the pixel r8, r9 from the sum of four others in r12.
set_height:
        shr  r12, #2
        ldw  r0, [RANDOM]
        muls p0, r0, r13              ; r1 is now -r13 / 2 to r13 / 2
        add  r12, r1
        jges @above
        mov  r12, #0
@above: cmp  r12, #255
        jles @below
        mov  r12, #255
@below: point r2, r3, r8, r9
        stb  [p1], r12
        ret

; Light the land from the top left: slopes that face it are bright, and water is flat.
light_land:
        movp p4, #LAND
@pixel: ldb  r0, [p4]
        mov  r1, #5
        cmp  r0, #SEA
        jltu @store
        ; Compare with the pixel below and to the right. The rows after the last start at the first.
        movp p1, p4
        addp p1, #LAND_SIZE + 1
        and  r3, #hi(LAND) | WRAP >> 7
        ldb  r1, [p1]
        sub  r1, r0
        sar  r1, #1
        add  r1, #4
        jges @dark
        mov  r1, #0
@dark:  cmp  r1, #7
        jles @store
        mov  r1, #7
@store: and  r0, #$F8
        or   r0, r1
        stb  [p4], r0
        addp p4, #1
        cmpp p4, #LAND + LAND_SIZE * LAND_SIZE
        jne  @pixel
        ret

; ---- The sky ----

; Clouds are the land in other colors. The highest is white, and the lower half is clear.
make_cloud_colors:
        movp p1, #PALETTES + CLOUD_PALETTE * PALETTE_SIZE + 17 * 8 * 2
        mov  r0, #17 * 8
@color: mov  r1, r0
        sub  r1, #17 * 8
        shr  r1, #1
        cmp  r1, #22
        jleu @gray
        mov  r1, #22
@gray:  mov  r4, r1                   ; the same red, green and blue
        shl  r4, #5
        or   r4, r1
        shl  r4, #5
        or   r4, r1
        or   r4, #COLOR_SOLID
        stw  [p1], r4
        addp p1, #2
        add  r0, #1
        cmp  r0, #256
        jne  @color
        ret

; One column of colors, from dark blue down to the haze at the horizon, and haze below that.
make_sky:
        movp p4, #SKY
        mov  r10, #SKY_HEIGHT / 2     ; how far above the horizon
@row:   mov  r11, #0
        movp p1, #sky_colors
        mov  r12, #3
@channel:
        ; The haze and a part of the difference: r10 / 256 of it at first, so that it bends.
        ldb  r0, [p1]
        ldbs r1, [p1+3]
        muls p2, r1, r10
        sarp p2, #7
        add  r0, r4
        jges @more
        mov  r0, #0
@more:  shl  r11, #5
        or   r11, r0
        addp p1, #1
        sub  r12, #1
        jne  @channel
        or   r11, #COLOR_SOLID
        stw  [p4], r11
        addp p4, #2
        sub  r10, #1
        jges @row
        mov  r10, #0
        cmpp p4, #SKY + SKY_HEIGHT * 2
        jne  @row
        ret

; Blue, green and red: at the horizon, and how much they change over 128 rows.
sky_colors:
        .byte 31, 29, 26
        .byte -4, -14, -24

; ---- The flight ----

set_layers:
        ; The sky, one pixel wide.
        movp p0, #SKY
        stp  [LAYER0_IMAGE], p0
        mov  r0, #1
        stw  [LAYER0_WIDTH], r0
        mov  r0, #SKY_HEIGHT
        stw  [LAYER0_HEIGHT], r0
        mov  r0, #MODE_DIRECT | MODE_WRAP
        stw  [LAYER0_MODE], r0
        ; The clouds.
        movp p0, #LAND
        stp  [LAYER1_IMAGE], p0
        mov  r0, #LAND_SIZE
        stw  [LAYER1_WIDTH], r0
        stw  [LAYER1_HEIGHT], r0
        mov  r0, #CLOUD_PALETTE << 8
        stw  [LAYER1_PALETTE], r0
        movp p0, #cloud_lines
        stp  [LAYER1_LINES], p0
        mov  r0, #256
        stw  [LAYER1_ALPHA], r0
        ; The sea and its islands, which the fog mixes with the sky.
        movp p0, #sea_lines
        stp  [LAYER2_LINES], p0
        ; The glider.
        movp p0, #GLIDER
        stp  [LAYER3_IMAGE], p0
        mov  r0, #GLIDER_PALETTE << 8
        stw  [LAYER3_PALETTE], r0
        mov  r0, #width(glider)
        stw  [LAYER3_WIDTH], r0
        shr  r0, #1
        stw  [LAYER3_X], r0
        mov  r0, #height(glider)
        stw  [LAYER3_HEIGHT], r0
        shr  r0, #1
        stw  [LAYER3_Y], r0
        mov  r0, #SCREEN_WIDTH / 2
        stw  [LAYER3_CENTER_X], r0
        mov  r0, #$180                ; one and a half times its size
        stw  [LAYER3_SCALE_X], r0
        stw  [LAYER3_SCALE_Y], r0
        ret

SPEED        = 1.6                    ; pixels per frame
VIEW         = 1800.0                 ; how far one sees
CLOUD_HEIGHT = 160.0                  ; above the sea

; Move, and draw everything from there. All of this is done before the picture starts.
fly:    ldw  r8, [time]
        add  r8, #1
        stw  [time], r8

        ; Turn to both sides in long curves. r9 is where in the curve we are.
        mov  r9, r8
        shl  r9, #6                   ; 1,024 frames for all of it
        sin  p0, r9
        mulf p0, #$3000
        ftoi p0, p0
        mov  r1, r8
        shl  r1, #3                   ; and slowly around
        add  r0, r1
        stw  [floor_heading], r0
        ; Bank into the curve.
        cos  p0, r9
        mulf p0, #$1000
        ftoi p0, p0
        stw  [LAYER3_ANGLE], r0

        ; Fly on.
        ldw  r0, [floor_heading]
        sin  p1, r0
        mulf p1, #SPEED
        ldp  p2, [floor_x]
        addf p2, p1
        stp  [floor_x], p2
        cos  p1, r0
        mulf p1, #SPEED
        ldp  p2, [floor_y]
        subf p2, p1
        stp  [floor_y], p2

        ; Rise and fall, and look down more from higher up.
        mov  r0, r8
        shl  r0, #7
        sin  p1, r0
        movp p2, p1
        mulf p2, #22
        addf p2, #60
        stp  [floor_height], p2
        movp p2, p1
        mulf p2, #$0180
        addf p2, #$0680
        ftoi p2, p2
        stw  [floor_tilt], r4
        ; The glider rises on the screen too.
        mulf p1, #-10
        addf p1, #165
        ftoi p1, p1
        stw  [LAYER3_CENTER_Y], r2
        mov  r0, #MODE_INDEXED | MODE_TRANSFORM
        stw  [LAYER3_MODE], r0

        ; The sea.
        movf p0, #VIEW
        stp  [floor_far], p0
        movp p0, #sea_lines
        call fill_floor
        stw  [LAYER2_CUT_TOP], r0
        mov  r2, #MODE_INDEXED | MODE_WRAP | MODE_LINES | BLEND_MIX
        stw  [LAYER2_MODE], r2
        ; Move the sky so that its horizon is there.
        mov  r2, #SKY_HEIGHT / 2
        sub  r2, r0
        stw  [LAYER0_Y], r2
        ; The fog starts one line above it.
        sub  r0, #1
        stw  [LINE_TARGET], r0
        mov  r0, #0
        stw  [LAYER2_ALPHA], r0
        movp p0, #fog_table
        stp  [fog_next], p0

        ; The clouds, as a floor above the camera.
        ldp  p0, [floor_height]
        subf p0, #CLOUD_HEIGHT
        stp  [floor_height], p0
        movp p0, #cloud_lines
        call fill_floor
        mov  r2, #SCREEN_HEIGHT
        sub  r2, r1
        stw  [LAYER1_CUT_BOTTOM], r2
        mov  r2, #MODE_INDEXED | MODE_WRAP | MODE_LINES | BLEND_ADD
        stw  [LAYER1_MODE], r2
        ret

; Every second line below the horizon, show more of the sea and less of the sky behind it.
fog:    pushp p0
        pushp p1
        ldp  p1, [fog_next]
        ldw  r0, [p1]
        stw  [LAYER2_ALPHA], r0
        addp p1, #2
        stp  [fog_next], p1
        cmp  r0, #256
        jeq  @done                    ; the rest is clear
        ldw  r0, [LINE]
        add  r0, #2
        stw  [LINE_TARGET], r0
@done:  popp p1
        popp p0
        reti

; How much of the sea shows, 2 * n lines below the horizon.
        .macro clearness n
        .word 256 * \n * \n / (\n * \n + 36)
        .endm

fog_table:
        clearness 1
        clearness 2
        clearness 3
        clearness 4
        clearness 5
        clearness 6
        clearness 7
        clearness 8
        clearness 9
        clearness 10
        clearness 12
        clearness 14
        clearness 16
        clearness 18
        clearness 20
        clearness 23
        clearness 26
        clearness 30
        clearness 35
        clearness 42
        clearness 60
        .word 256

; ---- Pictures ----

; Eight brightnesses of one color.
        .macro shades r, g, b
        .word rgb(\r *  9 / 16, \g *  9 / 16, \b *  9 / 16), rgb(\r * 10 / 16, \g * 10 / 16, \b * 10 / 16)
        .word rgb(\r * 11 / 16, \g * 11 / 16, \b * 11 / 16), rgb(\r * 12 / 16, \g * 12 / 16, \b * 12 / 16)
        .word rgb(\r * 13 / 16, \g * 13 / 16, \b * 13 / 16), rgb(\r * 14 / 16, \g * 14 / 16, \b * 14 / 16)
        .word rgb(\r * 15 / 16, \g * 15 / 16, \b * 15 / 16), rgb(\r, \g, \b)
        .endm

; From the lowest to the highest.
        .asset land_colors, palette
        ; Water, from the deepest.
        shades 8, 30, 100
        shades 10, 37, 106
        shades 11, 44, 112
        shades 13, 51, 118
        shades 15, 58, 125
        shades 16, 65, 131
        shades 18, 72, 137
        shades 20, 78, 143
        shades 22, 85, 149
        shades 23, 92, 155
        shades 25, 99, 162
        shades 27, 106, 168
        shades 28, 113, 174
        shades 30, 120, 180
        shades 80, 190, 210
        ; Beaches.
        shades 245, 225, 160
        ; Meadows.
        shades 140, 205, 85
        shades 118, 188, 77
        shades 97, 172, 68
        shades 75, 155, 60
        ; Woods.
        shades 55, 130, 55
        shades 48, 118, 53
        shades 42, 107, 52
        shades 35, 95, 50
        ; Rock.
        shades 130, 115, 95
        shades 142, 130, 115
        shades 155, 145, 135
        ; Snow.
        shades 225, 230, 240
        shades 232, 236, 244
        shades 240, 242, 248
        shades 248, 249, 251
        shades 255, 255, 255
        .endasset

        .asset glider, indexed
        .art ".=0 k=1 w=2 d=3 r=4"
        "......................kkkk......................"
        "......................krrk......................"
        "......................krrk......................"
        "......................krrk......................"
        "................kkkkkkkrrkkkkkkk................"
        "................kddddddrrddddddk................"
        "................kkkkkkkrrkkkkkkk................"
        ".....................kwrrwk....................."
        "kk...................kwwwwk...................kk"
        "krkkkkkk............kwwwwwwk............kkkkkkrk"
        "krwwwwwwkkkkkkkkkkkkkwwwwwwkkkkkkkkkkkkkwwwwwwrk"
        ".kddwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwddk."
        "..kkkkkddddddddddddwwwwwwwwwwddddddddddddkkkkk.."
        ".......kkkkkkkkkkkkkdwwwwwwdkkkkkkkkkkkkk......."
        "....................kddwwddk...................."
        ".....................kkkkkk....................."
        .endasset

        .asset glider_colors, palette
        .word 0, rgb(40, 35, 60), rgb(250, 245, 235), rgb(190, 185, 200), rgb(230, 70, 60)
        .endasset
