; The camera, the room's tiles, and the sprites.

; One image in `images`.
IMAGE_ADDRESS = 0                     ; word: its first picture in video RAM
IMAGE_FRAMES  = 2
IMAGE_SPEED   = 3                     ; frames that each picture shows, or 0 to stay on one
IMAGE_BITS    = 4                     ; its size, as in a sprite's ATTR
IMAGE_SHIFT   = 5                     ; a picture has 1 << IMAGE_SHIFT bytes
IMAGE_SIZE    = 6

VIEW_MIDDLE   = SCREEN_SIZE / 2

        .var level_tiles, LEVEL_STRIDE * LEVEL_STRIDE ; a byte for each cell of the room
        .var view, VIEW_CELLS * VIEW_STRIDE ; the tiles on the screen, as the layer's map
        .var drawn_column, 2          ; the camera's cell when `view` was last made
        .var drawn_row, 2
        .var sprites, MAX_OBJECTS * 8 ; copied to the sprite table in vertical blank

; Keep the camera on the first object of the kind that the room follows.
move_camera:
        ld   r0, [follow]
        test r0, r0
        jeq  @limit
        pushw w3
        pushw w2
        call first_object
        movw w3, w2
        popw w2
        ld   r0, [w3+OBJECT_STATE]
        test r0, r0
        jeq  @gone
        call measure_self
        ldw  w0, [box + BOX_LEFT]
        ldw  w1, [box + BOX_RIGHT]
        addw w0, w1
        sarw w0, #1
        subw w0, #VIEW_MIDDLE - 1
        stw  [camera_x], w0
        ldw  w0, [box + BOX_TOP]
        ldw  w1, [box + BOX_BOTTOM]
        addw w0, w1
        sarw w0, #1
        subw w0, #VIEW_MIDDLE - 1
        stw  [camera_y], w0
@gone:  popw w3
@limit: ldw  w0, [camera_x]
        ldw  w1, [level_columns]
        call @inside
        stw  [camera_x], w0
        ldw  w0, [camera_y]
        ldw  w1, [level_rows]
        call @inside
        stw  [camera_y], w0
        ret

; In: w0 = one edge of the camera, w1 = the room's size in tiles. Out: w0 = the edge, in the room.
@inside:
        cmpw w0, #0
        jges @not_before
        movw w0, #0
@not_before:
        shlw w1, #3
        subw w1, #SCREEN_SIZE
        cmpw w0, w1
        jles @not_after
        movw w0, w1
@not_after:
        ret

; Make `view` again if the camera has reached other tiles or a tile has changed.
draw_level:
        ldw  w0, [camera_x]
        shrw w0, #3
        ldw  w1, [camera_y]
        shrw w1, #3
        pushw w2
        ldw  w2, [drawn_column]
        cmpw w2, w0
        jne  @draw
        ldw  w2, [drawn_row]
        cmpw w2, w1
        jeq  @same
@draw:  stw  [drawn_column], w0
        stw  [drawn_row], w1
        pushw w3
        movw w2, w1
        shlw w2, #6
        addw w2, w0
        addw w2, #level_tiles
        movw w3, #view
        mov  r2, #VIEW_CELLS
@row:   mov  r1, #VIEW_CELLS
@cell:  ld   r0, [w2]
        st   [w3], r0                 ; a tile is an entry whose high byte is always 0
        addw w2, #1
        addw w3, #2
        sub  r1, #1
        jne  @cell
        addw w2, #LEVEL_STRIDE - VIEW_CELLS
        addw w3, #VIEW_STRIDE - VIEW_CELLS * 2
        sub  r2, #1
        jne  @row
        mov  r0, #1
        st   [map_changed], r0
        popw w3
@same:  popw w2
        ret

; Make a sprite for each object.
draw_objects:
        pushw w2
        pushw w3
        movw w3, #objects
        movw w2, #sprites
@next:  mov  r0, #0
        st   [w2+SPRITE_ATTR], r0     ; hidden, unless @draw says otherwise
        ldw  w0, [objects_end]
        cmpw w3, w0
        jgeu @skip
        ld   r0, [w3+OBJECT_STATE]
        test r0, r0
        jeq  @skip
        ld   r0, [w3+OBJECT_VISIBLE]
        test r0, r0
        jeq  @skip
        ld   r0, [w3+OBJECT_IMAGE]
        test r0, r0
        jeq  @skip
        call draw_object
@skip:  addw w3, #OBJECT_SIZE
        addw w2, #8
        cmpw w2, #sprites + MAX_OBJECTS * 8
        jne  @next
        popw w3
        popw w2
        ret

; In: w3 = object, w2 = its place in `sprites`.
draw_object:
        ldw  w0, [w3+OBJECT_X + 1]
        ldw  w1, [camera_x]
        subw w0, w1
        movw w1, w0
        addw w1, #32
        cmpw w1, #SCREEN_SIZE + 32
        jgeu @hidden
        st   [w2+SPRITE_X], r0
        ldw  w0, [w3+OBJECT_Y + 1]
        ldw  w1, [camera_y]
        subw w0, w1
        movw w1, w0
        addw w1, #32
        cmpw w1, #SCREEN_SIZE + 32
        jgeu @hidden
        st   [w2+SPRITE_Y], r0

        ld   r0, [w3+OBJECT_IMAGE]
        call find_image
        pushw w2
        movw w2, w0
        ld   r0, [w3+OBJECT_FRAME]
        ld   r1, [w2+IMAGE_FRAMES]
        cmp  r0, r1
        jltu @has_frame
        mov  r0, #0
@has_frame:
        ext  w0, r0
        ld   r2, [w2+IMAGE_SHIFT]
        shlw w0, r2
        ldw  w1, [w2+IMAGE_ADDRESS]
        addw w0, w1
        ld   r2, [w2+IMAGE_BITS]
        popw w2
        stw  [w2+SPRITE_IMAGE], w0
        ldw  w0, [w3+OBJECT_KIND]
        ld   r0, [w0+KIND_LAYER]
        or   r2, r0
        ld   r0, [w3+OBJECT_FLIP]
        test r0, r0
        jeq  @not_flipped
        or   r2, #SPRITE_FLIP_X
@not_flipped:
        or   r2, #SPRITE_ON
        st   [w2+SPRITE_ATTR], r2
@hidden:
        ret
