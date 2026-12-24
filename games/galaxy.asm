; Galaxy of Slime. Fly, fight and warp between the systems of a galaxy that is mostly jelly.
;
; The design is in galaxy/DESIGN.md, and the pictures come from scripts/draw-galaxy.mjs.
;
; Every frame has two halves. In vertical blank, show_frame puts on screen what the last frame
; worked out, and the gauges are drawn. The rest of the frame works out the next picture in
; `sprites`, so nothing changes while the screen is being drawn.
        .title "Galaxy of Slime"
        .id    "galaxy"
        .reset start

; ---- Video RAM: all 64 KB are in use

SKY_TILES     = $0000                 ; up to 152 tiles
SMALL_IMAGES  = $2600                 ; 4x4
JAR_IMAGES    = $2700                 ; 4 of 8x8
CLOUD_LAYER   = $2800
FAR_LAYER     = $3000
NEAR_LAYER    = $3800
;               $4000                 ; TEXT, in text.asm
SHIP_IMAGES   = $8000                 ; 9 for each hull but the Tureen
TUREEN_IMAGES = $AD00
POINTED_IMAGES = $D100                ; 9 for each kind
BLAST_IMAGES  = $DA00
PLACE_IMAGES  = $E000                 ; 4 for each of 2 places

; ---- The palette

SCENE_COLORS  = 0                     ; 32
PLACE_COLORS  = 32                    ; 16 for each of 2 places
LIVERY_COLORS = 64                    ; 8 for each side
CLOUD_COLORS  = 16                    ; 4 within SCENE_COLORS

; ---- The program

        .include "galaxy/controls.asm"
        .include "galaxy/math.asm"
        .include "galaxy/text.asm"
        .include "galaxy/sound.asm"
        .include "galaxy/hulls.asm"
        .include "galaxy/pilot.asm"
        .include "galaxy/standing.asm"

SPRITES       = 160                   ; how many the game uses
        .var sprites, SPRITES * 8     ; what the sprite table will hold in the next picture
        .var camera_x, 2              ; the pixel of space at the top left of the screen
        .var camera_y, 2

        .var mode, 1
        .var entering, 1              ; 1 if the mode has just changed
        .var frame_start, 2
        .var late_frames, 2           ; how often a frame took too long
        .var white_flash, 1           ; how bright a flash behind everything is, 0-255

; ---- The system the player is in

SYSTEM_NAME   = 0                     ; address in bank 3
SYSTEM_X      = 2                     ; on the map, in pixels
SYSTEM_Y      = 3
SYSTEM_SIDE   = 4                     ; who rules it
SYSTEM_PLACE  = 5                     ; the number of its first place
SYSTEM_PLACES = 6                     ; how many it has
SYSTEM_TRADERS = 7                    ; of 256 new ships, how many are traders
SYSTEM_PATROLS = 8                    ; that plus the patrols; the rest are Skimmers
SYSTEM_CLOUD  = 9                     ; the color of its clouds
SYSTEM_LINKS  = 10                    ; 5 systems it links to, or NO_LINK
SYSTEM_SIZE   = 16
LINKS         = 5
NO_LINK       = 255
SYSTEMS       = 16

HERE_X        = 0                     ; the center of a place in this system
HERE_Y        = 2
HERE_SIZE     = 4
PLACES_HERE   = 2                     ; the most in one system

        .var galaxy, SYSTEMS * SYSTEM_SIZE ; every system, copied from bank 3 for all to read
        .var system, SYSTEM_SIZE      ; the one the player is in
        .var here, PLACES_HERE * HERE_SIZE

COURSE_NONE   = 0
COURSE_PLACE  = 1
COURSE_SYSTEM = 2
        .var course, 1
        .var course_to, 1             ; which place here, or which system
        .var course_jumps, 1          ; how many jumps away that system is
        .var course_next, 1           ; the first system on the way

; In: r0 = which place in this system. Out: w0 = its row in `here`.
place_here:
        shl  r0, #2
        ext  w0, r0
        addw w0, #here
        ret

; In: r0 = system. Out: w0 = its row in `galaxy`.
system_row:
        ext  w0, r0
        shlw w0, #4
        addw w0, #galaxy
        ret

; In: r0 = place. Out: r0 = its system.
place_system:
        movw w1, #galaxy
        push r4
        push r5
        mov  r4, #0
@next:  ld   r5, [w1+SYSTEM_PLACE]
        cmp  r0, r5
        jltu @other
        push r0
        sub  r0, r5
        ld   r5, [w1+SYSTEM_PLACES]
        cmp  r0, r5
        pop  r0
        jltu @found
@other: addw w1, #SYSTEM_SIZE
        add  r4, #1
        cmp  r4, #SYSTEMS - 1         ; it is somewhere
        jne  @next
@found: mov  r0, r4
        pop  r5
        pop  r4
        ret

; ---- Modes

MODE_TITLE    = 0                     ; the order of `modes`
MODE_FLY      = 1
MODE_MAP      = 2
MODE_PAUSE    = 3
MODE_LANDED   = 4
MODE_LOST     = 5
MODE_MARKET   = 6
MODE_WORKSHOP = 7
MODE_SHIPYARD = 8
MODE_BAR      = 9
MODE_HAIL     = 10

        .macro far_entry name
        .word faraddr(\name)
        .byte bank(\name), 0
        .endm

modes:                                ; what to do on entering a mode, then every frame
        far_entry enter_title
        far_entry run_title
        far_entry enter_flight
        far_entry run_flight
        far_entry enter_map
        far_entry run_map
        far_entry enter_pause
        far_entry run_pause
        far_entry enter_landed
        far_entry run_landed
        far_entry enter_lost
        far_entry run_lost
        far_entry enter_market
        far_entry run_market
        far_entry enter_workshop
        far_entry run_workshop
        far_entry enter_shipyard
        far_entry run_shipyard
        far_entry enter_bar
        far_entry run_bar
        far_entry enter_hail
        far_entry run_hail

start:  copy_palette scene_colors, to=color(SCENE_COLORS)
        copy_palette livery_colors, to=color(LIVERY_COLORS)
        copy_tiles sky_tiles, to=video(SKY_TILES)
        copy_sprites small_images, to=video(SMALL_IMAGES)
        copy_sprites jar_images, to=video(JAR_IMAGES)
        copy_sprites pointed_images, to=video(POINTED_IMAGES)
        copy_sprites blast_images, to=video(BLAST_IMAGES)
        copy_map cloud_map, to=video(CLOUD_LAYER)
        copy_map far_map, to=video(FAR_LAYER)
        call load_flight_images
        movw w0, #CLOUD_LAYER
        stw  [LAYER0_ADDRESS], w0
        movw w0, #FAR_LAYER
        stw  [LAYER1_ADDRESS], w0
        movw w0, #NEAR_LAYER
        stw  [LAYER2_ADDRESS], w0
        movw w0, #TEXT
        stw  [LAYER3_ADDRESS], w0
        mov  r0, #TEXT_WIDTH
        st   [LAYER3_WIDTH], r0
        st   [LAYER3_HEIGHT], r0
        mov  r0, #MODE_TILES
        st   [LAYER0_MODE], r0
        st   [LAYER1_MODE], r0
        st   [LAYER2_MODE], r0
        mov  r0, #MODE_PIXELS
        st   [LAYER3_MODE], r0
        call start_text
        callf start_atlas
        callf start_speech
        mov  r0, #MODE_TITLE
        call set_mode

@frame: vsync
        ldw  w0, [FRAME]
        stw  [frame_start], w0
        call show_frame
        call read_controls
        ld   r0, [entering]
        test r0, r0
        jeq  @run
        mov  r0, #0
        st   [entering], r0
        call run_mode
        ld   r0, [entering]           ; it may have gone straight on to another
        test r0, r0
        jne  @skip
@run:   mov  r0, #4
        call run_mode
@skip:  call update_sounds
        call check_time
        jmp  @frame

; Load what the bar replaces in video RAM while it is open.
load_flight_images:
        copy_sprites ship_images, to=video(SHIP_IMAGES)
        copy_sprites tureen_images, to=video(TUREEN_IMAGES)
        copy_map near_map, to=video(NEAR_LAYER)
        ret

; Run part of the current mode. In: r0 = 0 for entering it, or 4 for one frame of it.
run_mode:
        pushw w2
        pushw w3
        ld   r1, [mode]
        shl  r1, #3
        add  r0, r1
        ext  w3, r0
        addw w3, #modes
        ldw  w2, [w3]
        ld   r6, [w3+2]
        callf r6, w2
        popw w3
        popw w2
        ret

; Change to another mode from the next frame. In: r0 = mode.
set_mode:
        st   [mode], r0
        mov  r0, #1
        st   [entering], r0
        ret

; Put the finished picture on screen.
show_frame:
        movw w0, #sprite_record
        stw  [COPY], w0
        ldw  w0, [camera_x]
        sarw w0, #1
        stw  [LAYER2_SCROLL_X], w0
        sarw w0, #1
        stw  [LAYER1_SCROLL_X], w0
        sarw w0, #1
        stw  [LAYER0_SCROLL_X], w0
        ldw  w0, [camera_y]
        sarw w0, #1
        stw  [LAYER2_SCROLL_Y], w0
        sarw w0, #1
        stw  [LAYER1_SCROLL_Y], w0
        sarw w0, #1
        stw  [LAYER0_SCROLL_Y], w0
; The flash fades, over the color that space has without it.
        ld   r0, [white_flash]
        mov  r1, r0
        shr  r1, #3
        sub  r0, r1
        cmp  r0, #8
        jgtu @lit
        mov  r0, #0
@lit:   st   [white_flash], r0
        mov  r1, r0
        add  r0, #4
        jltu @full
        st   [PALETTE], r0
        st   [PALETTE + 1], r0
        add  r0, #6
        jltu @full
        st   [PALETTE + 2], r0
@full:  ret

sprite_record:
        .byte MEM_RAM, MEM_RAM, 0, 0
        .word 0, sprites, 0, SPRITES * 8, SPRITE0, 0, 0, 0

; Hide everything drawn with sprites from the next picture on.
clear_sprites:
        fill_bytes 0, SPRITES * 8, to=ram(sprites)
        ret

; Count a frame that is not finished when the next vertical blank starts.
check_time:
        ldw  w0, [FRAME]
        ldw  w1, [frame_start]
        subw w0, w1
        jeq  @done                    ; still in the blank that this frame began with
        cmpw w0, #1
        jne  @late
        ld   r0, [LINE]
        cmp  r0, #128
        jltu @done
@late:  ldw  w0, [late_frames]
        addw w0, #1
        stw  [late_frames], w0
@done:  ret

        .bank 1
        .include "galaxy/space.asm"
        .include "galaxy/combat.asm"
        .include "galaxy/minds.asm"
        .include "galaxy/warp.asm"
        .include "galaxy/loot.asm"
        .include "galaxy/missions.asm"
        .bank 2
        .include "galaxy/hud.asm"
        .include "galaxy/map.asm"
        .include "galaxy/screens.asm"
        .bank 3
        .include "galaxy/atlas.asm"
        .bank 4
        .include "galaxy/goods.asm"
        .include "galaxy/port.asm"
        .include "galaxy/market.asm"
        .include "galaxy/workshop.asm"
        .include "galaxy/shipyard.asm"
        .bank 5
        .include "galaxy/speech.asm"
        .include "galaxy/jobs.asm"
        .include "galaxy/bar.asm"
        .include "galaxy/hail.asm"
        .include "galaxy/quests.yaml"
        .bank 0
        .include "galaxy/art.asm"
