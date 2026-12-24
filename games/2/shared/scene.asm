; Writing lists for the 3D unit, and starting them without waiting for it.
;
; A list is made of these macros, in ROM or in work RAM:
;
;       scene:  draw_picture picture
;               use_camera camera
;               use_materials materials, 2
;               draw_mesh ship, ship_places, count=1
;               .word SCENE_END
;
; The camera, lights and places usually change, so they live in variables. What they point to is read
; when the list starts.

        .macro draw_picture picture
        .word SCENE_PICTURE, 1
        .long \picture, 0
        .endm

        .macro use_camera camera
        .word SCENE_CAMERA, 1
        .long \camera, 0
        .endm

; With a count of 0, everything is fully lit.
        .macro use_lights lights, count
        .word SCENE_LIGHTS, \count
        .long \lights, 0
        .endm

        .macro use_fog fog
        .word SCENE_FOG, 1
        .long \fog, 0
        .endm

        .macro use_no_fog
        .word SCENE_FOG, 0
        .long 0, 0
        .endm

        .macro use_materials materials, count
        .word SCENE_MATERIALS, \count
        .long \materials, 0
        .endm

        .macro draw_mesh mesh, places, count=1
        .word SCENE_MESH, \count
        .long \mesh, \places
        .endm

; For finding out what a game can afford, in a test or while it is made.
        .var scene_longest, 2         ; the most lines that a list has taken, of the 320 in a frame
        .var scene_skipped, 2         ; how many lists were left out

; Start a list, unless the 3D unit still works on the last one. The game can go on either way: what it
; moves keeps its speed, and only the picture has fewer frames.
; In: p0 = the list.
; Out: Z is set if it started, and clear if it was left out.
; Changes: r0, r2.
start_scene:
        ldw  r2, [SCENE_BUSY]
        cmp  r2, #0
        jne  @busy
        stp  [SCENE], p0
        ldw  r2, [SCENE_TIME]
        ldw  r0, [scene_longest]
        cmp  r2, r0
        jleu @shorter
        stw  [scene_longest], r2
@shorter:
        cmp  r0, r0
        ret
@busy:  ldw  r2, [scene_skipped]
        add  r2, #1
        stw  [scene_skipped], r2
        ret
