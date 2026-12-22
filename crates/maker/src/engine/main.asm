; The engine: every game made with Slime Maker runs on it. `crates/maker/src/output.rs` writes the
; constants and tables it uses, and puts them all in one program.
;
; A number is 3 bytes: a fraction in 1/256ths, then a signed whole part. Two sets of registers hold
; numbers, and the comments call them A and B:
;
;       A = r0 (fraction) and w1 (whole)        B = r1 (fraction) and w2 (whole)
;
; Routines that scripts call may change r0-r5. They keep w3, which always points to the object
; whose script is running. All others follow the usual calling convention.

LEVEL_STRIDE = 64                     ; bytes from one row of `level_tiles` to the next
VIEW_CELLS   = 17                     ; tiles that can show at once, each way
VIEW_STRIDE  = 64                     ; bytes from one row of a layer's map to the next
TEXT_CELLS   = 16                     ; letters across and down the screen
SCREEN_SIZE  = 128

; One room in `levels`.
LEVEL_MAP     = 0                     ; asset
LEVEL_COLUMNS = 2
LEVEL_ROWS    = 3
LEVEL_COLOR   = 4                     ; behind everything
LEVEL_FOLLOW  = 5                     ; the kind of object the camera follows, or 0
LEVEL_FILL    = 6                     ; far pointer to the routine that places its objects
LEVEL_SIZE    = 9

        .var pad_held, 2
        .var pad_pressed, 2           ; went down since the last frame the game ran
        .var next_level, 1            ; the room to go to, or 0
        .var this_level, 1
        .var restart_wanted, 1
        .var frames_here, 2           ; since the room began, 0-32767
        .var level_columns, 2         ; its size in tiles
        .var level_rows, 2
        .var camera_x, 2
        .var camera_y, 2
        .var follow, 1                ; as LEVEL_FOLLOW
        .var backdrop, 3              ; red, green and blue
        .var map_changed, 1           ; 1 if `view` must be copied to video RAM
        .var text_changed, 1          ; the same for `text`
        .var seeded, 1                ; 1 once a button has seeded the random numbers
        .var copy_record, COPY_RECORD_SIZE

start:  call load_art
        movw w0, #VIDEO_VIEW
        stw  [LAYER1_ADDRESS], w0
        movw w0, #VIDEO_TEXT
        stw  [LAYER3_ADDRESS], w0

; Set every shared variable to its first value, and go to the first room.
new_game:
        movw w2, #first_shared
        movw w3, #shared + 1
@copy:  cmpw w3, #shared + 1 + SHARED_SIZE
        jeq  @copied
        ld   r0, [w2]
        st   [w3], r0
        addw w2, #1
        addw w3, #1
        jmp  @copy
@copied:
        mov  r0, #0
        st   [restart_wanted], r0
        mov  r0, #FIRST_LEVEL
        st   [next_level], r0

enter_level:
        call load_level
        jmp  finish_frame

main_loop:
        vsync
        call show_frame
        call read_pad
        call run_objects
        call run_touches
        call free_removed
        ld   r0, [restart_wanted]
        test r0, r0
        jne  new_game
        ld   r0, [next_level]
        test r0, r0
        jne  enter_level

; Everything that the next picture needs.
finish_frame:
        call move_camera
        call draw_level
        call draw_objects
        call run_sounds
        ldw  w0, [frames_here]
        addw w0, #1
        and  r1, #$7F
        stw  [frames_here], w0
        jmp  main_loop

; Runs in vertical blank, so that no picture is half changed.
show_frame:
        movw w0, #sprite_record
        stw  [COPY], w0
        ld   r0, [map_changed]
        test r0, r0
        jeq  @text
        movw w0, #view_record
        stw  [COPY], w0
        mov  r0, #0
        st   [map_changed], r0
@text:  ld   r0, [text_changed]
        test r0, r0
        jeq  @layers
        movw w0, #text_record
        stw  [COPY], w0
        mov  r0, #0
        st   [text_changed], r0
@layers:
        ldw  w0, [camera_x]
        and  r0, #7
        mov  r1, #0
        stw  [LAYER1_SCROLL_X], w0
        ldw  w0, [camera_y]
        and  r0, #7
        mov  r1, #0
        stw  [LAYER1_SCROLL_Y], w0
        mov  r0, #MODE_TILES
        st   [LAYER1_MODE], r0
        st   [LAYER3_MODE], r0
        ldw  w0, [backdrop]
        stw  [PALETTE], w0
        ld   r0, [backdrop + 2]
        st   [PALETTE + 2], r0
        ret

sprite_record:
        .byte MEM_RAM, MEM_RAM, 0, 0
        .word 0, sprites, 0, MAX_OBJECTS * 8, SPRITE0, 0, 0, 0
view_record:
        .byte MEM_RAM, MEM_VIDEO, 0, 0
        .word 0, view, 0, VIEW_CELLS * VIEW_STRIDE, VIDEO_VIEW, 0, 0, 0
text_record:
        .byte MEM_RAM, MEM_VIDEO, 0, 0
        .word 0, text, 0, TEXT_CELLS * VIEW_STRIDE, VIDEO_TEXT, 0, 0, 0

; A press counts even if it came during a frame that the game was too busy to run.
read_pad:
        ldw  w0, [PORT1_HELD]
        ldw  w1, [pad_held]
        stw  [pad_held], w0
        not  r2
        not  r3
        and  r2, r0
        and  r3, r1
        stw  [pad_pressed], w1
        or   r2, r3
        jeq  @done
        ld   r0, [seeded]
        test r0, r0
        jne  @done
        mov  r0, #1
        st   [seeded], r0
        ldw  w0, [FRAME]
        stw  [SEED], w0
@done:  ret

; Set up the room `next_level`, and start its objects.
load_level:
        pushw w2
        pushw w3
        fill_bytes 0, count=MAX_OBJECTS * OBJECT_SIZE, to=ram(objects)
        fill_bytes 0, count=MAX_OBJECTS * TOUCH_ROW, to=ram(touching)
        fill_bytes 0, count=LEVEL_STRIDE * LEVEL_STRIDE, to=ram(level_tiles)
        call clear_text
        movw w0, #objects
        stw  [objects_end], w0
        mov  r0, #0
        st   [solids], r0
        movw w0, #0
        stw  [frames_here], w0
        stw  [camera_x], w0
        stw  [camera_y], w0
        movw w0, #$FFFF               ; matches no camera, so the room is drawn
        stw  [drawn_column], w0

        ld   r0, [next_level]
        st   [this_level], r0
        mov  r1, #0
        st   [next_level], r1
        sub  r0, #1
        mov  r1, #LEVEL_SIZE
        mul  w2, r0, r1
        addw w2, #levels
        ld   r0, [w2+LEVEL_FOLLOW]
        st   [follow], r0

        ld   r0, [w2+LEVEL_COLOR]
        ext  w0, r0
        shlw w0, #2
        addw w0, #PALETTE
        ldw  w1, [w0]
        stw  [backdrop], w1
        ld   r2, [w0+2]
        st   [backdrop + 2], r2

        movw w0, #0
        stw  [copy_record + COPY_FIRST], w0
        stw  [copy_record + COPY_FIRST + 2], w0
        movw w0, #MEM_RAM * 256 | MEM_ASSET
        stw  [copy_record + COPY_SOURCE], w0
        movw w0, #COPY_RECTANGLE
        stw  [copy_record + COPY_MODE], w0
        ldw  w0, [w2+LEVEL_MAP]
        stw  [copy_record + COPY_ID], w0
        movw w0, #level_tiles
        stw  [copy_record + COPY_TO], w0
        movw w0, #LEVEL_STRIDE
        stw  [copy_record + COPY_TO_STRIDE], w0
        ld   r0, [w2+LEVEL_COLUMNS]
        ext  w0, r0
        stw  [level_columns], w0
        stw  [copy_record + COPY_COUNT], w0
        stw  [copy_record + COPY_FROM_STRIDE], w0
        ld   r0, [w2+LEVEL_ROWS]
        ext  w0, r0
        stw  [level_rows], w0
        stw  [copy_record + COPY_ROWS], w0
        movw w0, #copy_record
        stw  [COPY], w0

        ld   r0, [w2+LEVEL_FILL]
        ldw  w2, [w2+LEVEL_FILL + 1]
        callf r0, w2

        ; Every object is in place before the first one starts. Those that a script adds
        ; meanwhile go after `w2`, and have been started already.
        ldw  w2, [objects_end]
        movw w3, #objects
@start: cmpw w3, w2
        jgeu @done
        call start_object
        addw w3, #OBJECT_SIZE
        jmp  @start
@done:  popw w3
        popw w2
        ret
