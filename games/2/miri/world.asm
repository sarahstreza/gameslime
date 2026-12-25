; The stage: blocks of 16 by 16 pixels, one byte each, and what the screen shows of them.

STAGE_STRIDE = 1024                   ; bytes from one row of `cells` to the next
STAGE_ROWS   = 64

        .var cells_above, STAGE_STRIDE ; walls, so that looking up from the first row finds one
        .var cells, STAGE_STRIDE * STAGE_ROWS
        .var cells_below, STAGE_STRIDE
        .var stage_width, 2           ; in blocks
        .var stage_height, 2
        .var nowhere, 2               ; stands for every block outside

; ---- What each block is

EMPTY      = 0                        ; the order of `blocks`
WALL       = 1
PLATFORM   = 8
GRATE      = 9
CRATE      = 14
CHECKPOINT = 15
REACHED    = 16                       ; a checkpoint she has touched
KINDS      = 17

; Traits.
SOLID      = 1                        ; a full block that stops her from all sides
SLOPED     = 2                        ; solid below a slope
ONE_WAY    = 4                        ; only stops what falls on it
HURTS      = 8                        ; takes `BLOCK_VALUE` of her slime
HEALS      = 16
FILLED     = 32                       ; walls next to it have no edge there

BLOCK_TRAITS = 0
BLOCK_ANGLE  = 2                      ; of the ground, for someone who goes to the right
BLOCK_VALUE  = 4
BLOCK_LETTER = 6                      ; in the text of a stage
BLOCK_SIZE   = 8

STEEP      = $2000                    ; 45 degrees
GENTLE     = 4836                     ; one pixel down for two across

        .macro block letter, traits=0, angle=0, value=0
        .word \traits, \angle, \value, \letter
        .endm

blocks: block '.'
        block '#', SOLID | FILLED
        block '/', SLOPED | FILLED, -STEEP
        block 'L', SLOPED | FILLED, STEEP
        block 'u', SLOPED | FILLED, -GENTLE     ; two of these make one step up
        block 'U', SLOPED | FILLED, -GENTLE
        block 'D', SLOPED | FILLED, GENTLE      ; and these one down
        block 'd', SLOPED | FILLED, GENTLE
        block '=', ONE_WAY
        block '%', SOLID | FILLED
        block '^', HURTS, value=5
        block '*', HURTS, value=2
        block '!', HURTS, value=10
        block '~', HEALS
        block 'X', SOLID
        block 'C'
        block 'c'

; How high the ground is in each column of a block.
heights:
        .fill 16, 0
        .fill 16, 16
        .byte 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16
        .byte 16, 15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1
        .byte 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8
        .byte 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14, 15, 15, 16, 16
        .byte 16, 16, 15, 15, 14, 14, 13, 13, 12, 12, 11, 11, 10, 10, 9, 9
        .byte 8, 8, 7, 7, 6, 6, 5, 5, 4, 4, 3, 3, 2, 2, 1, 1
        .fill 16, 16
        .fill 16, 16
        .fill 64, 0
        .fill 16, 16
        .fill 32, 0

; In: r0 = a kind of block. Out: r0 = its traits. Keeps the rest, apart from the flags.
traits_of:
        pushp p1
        ext  p1, r0
        shlp p1, #3
        addp p1, #blocks
        ldw  r0, [p1 + BLOCK_TRAITS]
        popp p1
        ret

; ---- Looking at the stage

; The block at a place. Beside the stage are walls, and above and below it is nothing.
; In: r0 = x, r1 = y, in pixels. Out: r0 = its kind, p1 = its address. Keeps the rest.
cell_at:
        sar  r0, #4
        sar  r1, #4
        ldw  r2, [stage_width]
        cmp  r0, r2
        jgeu @beside
        ldw  r2, [stage_height]
        cmp  r1, r2
        jgeu @outside
        ext  p1, r1
        ext  p0, r0
        shlp p1, #10
        addp p1, p0
        addp p1, #cells
        ldb  r0, [p1]
        ret
@beside:
        movp p1, #nowhere
        mov  r0, #WALL
        ret
@outside:
        movp p1, #nowhere
        mov  r0, #EMPTY
        ret

; What is solid at a place, if anything. Platforms are not.
; In: r0 = x, r1 = y, in pixels. Out: r0 = the kind of block, or 0, and the flags for it. p1 = its address.
solid_at:
        pushp p4
        mov  r8, r0
        mov  r9, r1
        call cell_at
        mov  r4, r0
        call traits_of
        test r0, #SOLID
        jne  @yes
        test r0, #SLOPED
        jeq  @no
        ; Below the slope, or in the air above it?
        ext  p3, r4
        shlp p3, #4
        and  r8, #15
        ext  p0, r8
        addp p3, p0
        addp p3, #heights
        ldb  r0, [p3]
        and  r9, #15
        neg  r9
        add  r9, #15
        cmp  r9, r0
        jltu @yes
@no:    mov  r4, #0
@yes:   popp p4
        mov  r0, r4
        test r0, r0
        ret

; Look for ground near a place. What it finds is in these:
        .var ground_y, 4              ; floating point
        .var ground_angle, 2
        .var ground_kind, 2
        .var ground_cell, 4           ; the address of the block

; In: p0 = x, p1 = y, floating point; r4 = how far to look up, r5 = and down, in pixels.
; Out: Z is 0 if there is some.
find_ground:
        pushp p4
        pushp p5
        pushp p6
        floor p0, p0
        floor p1, p1
        mov  r8, r0                   ; the column
        mov  r9, r2
        mov  r10, r2
        sub  r9, r4                   ; the highest place that counts
        add  r10, r5                  ; and the lowest
        mov  r11, r9
        and  r11, #$FFF0              ; the top of the block to look at
@next:  mov  r0, r8
        mov  r1, r11
        call cell_at
        mov  r12, r0
        ext  p2, r0
        shlp p2, #4
        mov  r6, r8
        and  r6, #15
        ext  p3, r6
        addp p2, p3
        addp p2, #heights
        ldb  r4, [p2]
        test r4, r4
        jeq  @lower
        mov  r5, r11
        add  r5, #16
        sub  r5, r4                   ; where its ground is
        cmp  r5, r10
        jgts @none
        cmp  r5, r9
        jges @found
        ; It is too high. A platform there does not matter, but this is the inside of a wall.
        cmp  r12, #PLATFORM
        jne  @none
@lower: add  r11, #16
        cmp  r11, r10
        jles @next
@none:  mov  r0, #0
        jmp  @done
@found: stp  [ground_cell], p1
        stw  [ground_kind], r12
        exts p0, r5
        itof p0, p0
        stp  [ground_y], p0
        ext  p0, r12
        shlp p0, #3
        addp p0, #blocks
        ldw  r0, [p0 + BLOCK_ANGLE]
        stw  [ground_angle], r0
        mov  r0, #1
@done:  popp p6
        popp p5
        popp p4
        test r0, r0
        ret

; ---- Changing it

; Put another block at an address in `cells`, and on the screen. In: p1 = the address, r0 = its kind.
change_cell:
        cmpp p1, #nowhere
        jeq  @done
        stb  [p1], r0
        subp p1, #cells
        movp p0, p1
        shrp p0, #10
        mov  r1, r0                   ; the row
        mov  r0, r2
        and  r0, #STAGE_STRIDE - 1
        jmp  draw_block
@done:  ret

; Read a piece of a stage: rows of text, `PIECE_WIDTH` blocks across.
; In: p0 = the text, r2 = its first column, r3 = its rows.
PIECE_WIDTH = 64
load_piece:
        pushp p4
        pushp p5
        ext  p4, r2
        addp p4, #cells
        mov  r11, r3
@row:   mov  r10, #PIECE_WIDTH
@cell:  ldb  r4, [p0]
        addp p0, #1
        ; Find the letter.
        movp p1, #blocks
        mov  r5, #0
@find:  ldw  r6, [p1 + BLOCK_LETTER]
        cmp  r6, r4
        jeq  @found
        addp p1, #BLOCK_SIZE
        add  r5, #1
        cmp  r5, #KINDS
        jne  @find
        brk                           ; no block has this letter
@found: stb  [p4], r5
        addp p4, #1
        sub  r10, #1
        jne  @cell
        addp p4, #STAGE_STRIDE - PIECE_WIDTH
        sub  r11, #1
        jne  @row
        popp p5
        popp p4
        ret

; ---- The camera

        .var camera_x, 4              ; the top left of the screen, floating point
        .var camera_y, 4
        .var lead, 4                  ; how far ahead of her it looks
        .var view_x, 2                ; the same in whole pixels, for everything that is drawn
        .var view_y, 2
        .var drawn_left, 2            ; the first column and row of blocks that the map has now
        .var drawn_top, 2

LEAD        = 53.0                    ; she is a third of the way from the edge behind her
FEET_ON_SCREEN = 160                  ; where her soles are when she stands
HIGHEST     = 72.0                    ; in the air she can go this far up and down before it follows
LOWEST      = 176.0

; Show the picture that was made for this frame.
scroll: ldw  r0, [view_x]
        ldw  r1, [view_y]
        stw  [LAYER1_X], r0
        stw  [LAYER1_Y], r1
        shr  r0, #1
        shr  r1, #1
        stw  [LAYER0_X], r0
        stw  [LAYER0_Y], r1
        ret

move_camera:
        ldw  r0, [hero_state]
        cmp  r0, #GONE
        jeq  @done
        ; The faster she goes, the further it looks ahead.
        call pace_across
        mulf p0, #14
        movf p1, #LEAD
        cmpf p0, p1
        jgts @most
        negf p1
        cmpf p0, p1
        jgts @lead
@most:  movp p0, p1
@lead:  ldp  p1, [lead]
        subf p0, p1
        mulf p0, #0.05
        addf p0, p1
        stp  [lead], p0
        ldp  p1, [hero_x]
        addf p0, p1
        subf p0, #SCREEN_WIDTH / 2
        ldw  r2, [stage_width]
        mov  r3, #SCREEN_WIDTH
        call @keep_inside
        stp  [camera_x], p0
        floor p0, p0
        stw  [view_x], r0

        ; It follows her up and down where she stands, but not every jump.
        ldp  p0, [hero_y]
        ldp  p1, [camera_y]
        ldw  r4, [hero_state]
        cmp  r4, #IN_AIR
        jeq  @air
        subf p0, #FEET_ON_SCREEN
        subf p0, p1
        mulf p0, #0.14
        addf p0, p1
        jmp  @down
@air:   movp p2, p0
        subf p2, p1                   ; where she is on the screen
        movp p0, p1
        movf p3, #HIGHEST
        cmpf p2, p3
        jlts @pull
        movf p3, #LOWEST
        cmpf p2, p3
        jles @down
@pull:  subf p2, p3
        addf p0, p2
@down:  ldw  r2, [stage_height]
        mov  r3, #SCREEN_HEIGHT
        call @keep_inside
        stp  [camera_y], p0
        floor p0, p0
        stw  [view_y], r0
@done:  ret

; Keep the camera in the stage. In: p0 = its place, r2 = blocks of the stage, r3 = pixels of the screen.
@keep_inside:
        cmpf p0, #0
        jges @low
        movf p0, #0
@low:   shl  r2, #4
        sub  r2, r3
        ext  p1, r2
        itof p1, p1
        cmpf p0, p1
        jles @inside
        movp p0, p1
@inside:
        ret

; Look at her at once. The map gets all of its blocks again.
place_camera:
        setf lead, 0
        ldp  p0, [hero_y]
        subf p0, #FEET_ON_SCREEN
        stp  [camera_y], p0
        call move_camera
        call window
        stw  [drawn_left], r0
        stw  [drawn_top], r1
        push r8
        mov  r8, #0
@next:  ldw  r0, [drawn_left]
        add  r0, r8
        call draw_column
        add  r8, #1
        cmp  r8, #SHOWN_ACROSS
        jne  @next
        pop  r8
        ret

; ---- Tiles. The map is 32 blocks each way and repeats. It always has this many around the screen, so
; when the camera moves on by a block, one more column or row is drawn where nobody sees it.

SHOWN_ACROSS = 26
SHOWN_DOWN   = 21

; Out: r0 = the first column of blocks that the map should have, r1 = the first row. They can be
; outside of the stage.
window: ldw  r0, [view_x]
        sar  r0, #4
        sub  r0, #2
        ldw  r1, [view_y]
        sar  r1, #4
        sub  r1, #2
        ret

; Draw what came into view.
draw_stage:
@right: call window
        ldw  r2, [drawn_left]
        cmp  r0, r2
        jeq  @rows
        jlts @left
        add  r2, #1
        stw  [drawn_left], r2
        mov  r0, r2
        add  r0, #SHOWN_ACROSS - 1
        call draw_column
        jmp  @right
@left:  sub  r2, #1
        stw  [drawn_left], r2
        mov  r0, r2
        call draw_column
        jmp  @right
@rows:  call window
        ldw  r2, [drawn_top]
        cmp  r1, r2
        jeq  @done
        jlts @up
        add  r2, #1
        stw  [drawn_top], r2
        mov  r1, r2
        add  r1, #SHOWN_DOWN - 1
        call draw_row
        jmp  @rows
@up:    sub  r2, #1
        stw  [drawn_top], r2
        mov  r1, r2
        call draw_row
        jmp  @rows
@done:  ret

; In: r0 = the column.
draw_column:
        pushp p4
        mov  r8, r0
        ldw  r9, [drawn_top]
@next:  mov  r0, r8
        mov  r1, r9
        call draw_block
        add  r9, #1
        ldw  r0, [drawn_top]
        add  r0, #SHOWN_DOWN
        cmp  r9, r0
        jne  @next
        popp p4
        ret

; In: r1 = the row.
draw_row:
        pushp p4
        mov  r9, r1
        ldw  r8, [drawn_left]
@next:  mov  r0, r8
        mov  r1, r9
        call draw_block
        add  r8, #1
        ldw  r0, [drawn_left]
        add  r0, #SHOWN_ACROSS
        cmp  r8, r0
        jne  @next
        popp p4
        ret

; Draw one block, as four tiles. In: r0 = its column, r1 = its row.
draw_block:
        pushp p4
        pushp p5
        mov  r8, r0
        mov  r9, r1
        shl  r0, #4
        shl  r1, #4
        call cell_at
        movp p5, p1
        ; The images are in the order of the kinds, but walls have 16.
        mov  r4, r0
        test r4, r4
        jeq  @image
        add  r4, #15
        cmp  r0, #WALL
        jne  @image
        mov  r4, #1
        cmpp p5, #nowhere
        jeq  @image
        ldb  r0, [p5 - STAGE_STRIDE]
        call traits_of
        test r0, #FILLED
        jne  @right
        add  r4, #1
@right: ldb  r0, [p5 + 1]
        call traits_of
        test r0, #FILLED
        jne  @below
        add  r4, #2
@below: ldb  r0, [p5 + STAGE_STRIDE]
        call traits_of
        test r0, #FILLED
        jne  @left
        add  r4, #4
@left:  ldb  r0, [p5 - 1]
        call traits_of
        test r0, #FILLED
        jne  @image
        add  r4, #8

@image: and  r8, #31
        and  r9, #31
        ext  p0, r9
        shlp p0, #9                   ; two rows of 64 entries of 4 bytes
        ext  p1, r8
        shlp p1, #3
        addp p0, p1
        addp p0, #BLOCK_MAP
        shl  r4, #1
        mov  r5, #0
        stp  [p0], p2
        add  r4, #1
        stp  [p0 + 4], p2
        add  r4, #63                  ; the lower half of all images comes after the upper half
        stp  [p0 + 64 * 4], p2
        add  r4, #1
        stp  [p0 + 64 * 4 + 4], p2
        popp p5
        popp p4
        ret
