; Rooms. A room is text, one character for each 8x8 block. Loading it turns the characters into
; block numbers in `cells`, and adds the creatures that some characters stand for.
;
; Puzzles are blocks that turn into others. A block has a slot, 1 to 3, and the room gives each
; slot a flag. When the right weapon hits a block with a slot, the flag is set for good, and every
; block with that slot changes. The change sweeps across the room from left to right.

ROOM_STRIDE  = 64                     ; bytes from one row of `cells` to the next
ROOM_BLOCKS  = 64 * 48                ; rooms are up to 4 screens wide and 3 high

        .var cells, ROOM_BLOCKS

ROOM_LEFT    = 0                      ; fields of `rooms`: place and size on the map, in screens
ROOM_TOP     = 1
ROOM_WIDTH   = 2
ROOM_HEIGHT  = 3
ROOM_AREA    = 4                      ; 0 the drain, 1 the lab, 2 the core
ROOM_FLAGS   = 5                      ; for slots 1 to 3
ROOM_ITEMS   = 8                      ; what the characters 1 and 2 stand for
ROOM_KIND    = 10
ROOM_TEXT    = 11                     ; 2 bytes: the asset
ROOM_SIZE    = 13

KIND_PLAIN   = 0
KIND_SAVE    = 2                      ; shown as S on the map
KIND_BOSS    = 1                      ; slot 3 is the boss, and item 1 waits until it is beaten

; ---- What each block does

SOLID        = 1
ONE_WAY      = 2                      ; stops only what falls on it
HURTS        = 4                      ; sends the hero back to safe ground
MOSS         = 8                      ; the hero can dangle from it
JOINS        = 16                     ; walls beside it have no edge there
WALL         = 32                     ; its tile depends on its neighbors

        ; `hits` are the shots that change it, into `after`: all blocks with the same slot, or only
        ; those it hits if the slot is 0.
        .macro block tile, traits=0, hits=0, after=0, slot=0
        .byte \traits, \hits, \after, \slot
        .word \tile, 0
        .endm

BLOCK_HITS   = 1                      ; after the traits
BLOCK_AFTER  = 2
BLOCK_SLOT   = 3
BLOCK_TILE   = 4

EMPTY        = 0                      ; the order of `blocks`
STONE        = 1
PLATFORM     = 2
SPIKES_UP    = 3
SPIKES_DOWN  = 4
CHEMICAL_TOP = 5
CHEMICAL     = 6
ICE          = 7
MOSSY        = 8
CRACKED      = 9
PIPE         = 10
PIPE_MOUTH   = 11
GAP          = 12                     ; where the bridge will be
BRIDGE       = 13
BEAM         = 14                     ; the bridge before it falls
CHAIN        = 15
LATCH        = 16
LASER        = 17
TERMINAL     = 18
BROKEN       = 19
GLASS        = 20
TANK_TOP     = 21
TANK         = 22
FALLS        = 23
FROZEN_FALLS = 24
POOL_TOP     = 25
POOL         = 26
SEALED_DOOR  = 27
BOSS_GATE    = 28
ARENA_DOOR   = 29                     ; open until the fight starts
ARENA_SHUT   = 30
GRATE        = 31
ITEM_HATCH   = 32                     ; opens when the item whose flag its slot has is taken

blocks: block 0
        block AREA_TILES, SOLID | JOINS | WALL
        block SPECIAL_TILES, ONE_WAY
        block SPECIAL_TILES + 1, HURTS
        block SPECIAL_TILES + 2, HURTS
        block SPECIAL_TILES + 3, HURTS, SHOT_FROST, ICE
        block SPECIAL_TILES + 4, HURTS
        block SPECIAL_TILES + 5, SOLID
        block SPECIAL_TILES + 6, MOSS | JOINS
        block SPECIAL_TILES + 7, SOLID | JOINS, SHOT_BOMB, EMPTY
        block SPECIAL_TILES + 19
        block SPECIAL_TILES + 20, SOLID | JOINS
        block 0, 0, 0, BRIDGE, 1
        block SPECIAL_TILES + 8, SOLID
        block SPECIAL_TILES + 8, SOLID, 0, EMPTY, 1
        block SPECIAL_TILES + 9, 0, 0, EMPTY, 1
        block SPECIAL_TILES + 10, SOLID, SHOT_ANY, EMPTY, 1
        block SPECIAL_TILES + 11, HURTS, 0, EMPTY, 2
        block SPECIAL_TILES + 12, SOLID, SHOT_BOMB, BROKEN, 2
        block SPECIAL_TILES + 13, SOLID
        block SPECIAL_TILES + 14, SOLID, SHOT_CHARGED, EMPTY, 1
        block SPECIAL_TILES + 3, HURTS, 0, EMPTY, 1
        block SPECIAL_TILES + 4, HURTS, 0, EMPTY, 1
        block SPECIAL_TILES + 15, HURTS, SHOT_FROST, FROZEN_FALLS, 1
        block SPECIAL_TILES + 16
        block SPECIAL_TILES + 3, HURTS, SHOT_FROST, ICE, 1
        block SPECIAL_TILES + 4, HURTS, 0, ICE, 1
        block SPECIAL_TILES + 17, SOLID, SHOT_BOMB, EMPTY, 1
        block SPECIAL_TILES + 18, SOLID, 0, EMPTY, 3
        block 0
        block SPECIAL_TILES + 18, SOLID, 0, EMPTY, 3
        block SPECIAL_TILES + 21, SOLID | JOINS, 0, EMPTY, 3
        block SPECIAL_TILES + 18, SOLID, 0, EMPTY, 2

; ---- What each character stands for: a block, or a creature with $80 added

letters_used:
        .byte '#', STONE, '=', PLATFORM, '^', SPIKES_UP, 'v', SPIKES_DOWN
        .byte '~', CHEMICAL_TOP, '%', CHEMICAL, 'm', MOSSY, 'c', CRACKED
        .byte '|', PIPE, 'o', PIPE_MOUTH
        .byte 'b', GAP, 'k', BEAM, 'i', CHAIN, 'h', LATCH, 'z', LASER, 'T', TERMINAL
        .byte 'g', GLASS, 'u', TANK_TOP, 'U', TANK, 'f', FALLS, 'q', POOL_TOP, 'Q', POOL
        .byte 'D', SEALED_DOOR, 'G', BOSS_GATE, 'A', ARENA_DOOR, 'O', GRATE, 'H', ITEM_HATCH
        .byte '1', $80 | ITEM, '2', $80 | ITEM_2, 'S', $80 | STATION, '@', $80 | START_PLACE
        .byte 'C', $80 | CRAWLER, 'B', $80 | FLITTER, 'P', $80 | SPITTER, 'J', $80 | HOPPER
        .byte 'R', $80 | DRONE, 'N', $80 | SNAIL, 'E', $80 | EEL, 'M', $80 | MISTAKE
        .byte 0

        .var letter_values, 128

        .var room_record, ROOM_SIZE   ; the current room's fields
        .var room_columns, 1
        .var room_rows, 1
        .var room_right, 2            ; its last column and row of pixels
        .var room_bottom, 2
        .var spawn_x, 2               ; the save station or start in this room, or where a boss leaves its item
        .var spawn_y, 2
        .var arena, 1                 ; 0 no fight, 1 waiting for the hero, 2 fighting
        .var boss_wait, 1             ; frames until a beaten boss's item appears

; Make the table of letters from the list above.
start_letters:
        pushw w2
        movw w1, #letters_used
@letter:
        ld   r0, [w1]
        test r0, r0
        jeq  @done
        ext  w2, r0
        addw w2, #letter_values
        ld   r0, [w1+1]
        st   [w2], r0
        addw w1, #2
        jmp  @letter
@done:  popw w2
        ret

        .var room_copy, COPY_RECORD_SIZE

; In: r0 = room.
load_room:
        pushw w2
        pushw w3
        st   [room], r0
        mov  r1, #ROOM_SIZE
        mul  w2, r0, r1
        addw w2, #rooms
        movw w3, #room_record
        mov  r2, #ROOM_SIZE
@field: ld   r0, [w2]
        st   [w3], r0
        addw w2, #1
        addw w3, #1
        sub  r2, #1
        jne  @field

        fill_bytes 0, BODIES * BODY_SIZE, to=ram(bodies)
        fill_bytes 0, PUFFS * PUFF_SIZE, to=ram(puffs)
        fill_bytes 0, SHOTS * SHOT_SIZE, to=ram(shots)
        fill_bytes EMPTY, ROOM_BLOCKS, to=ram(cells)
        mov  r0, #0
        st   [arena], r0
        st   [boss_health], r0
        st   [boss_wait], r0
        st   [sweep_slot], r0
        st   [beam_left], r0

        ; The text, one row at a time.
        ld   r0, [room_record + ROOM_WIDTH]
        shl  r0, #4
        st   [room_columns], r0
        ext  w1, r0
        stw  [room_copy + COPY_COUNT], w1
        stw  [room_copy + COPY_FROM_STRIDE], w1
        shlw w1, #3
        subw w1, #1
        stw  [room_right], w1
        subw w1, #127
        stw  [camera_right], w1
        ld   r0, [room_record + ROOM_HEIGHT]
        shl  r0, #4
        st   [room_rows], r0
        ext  w1, r0
        stw  [room_copy + COPY_ROWS], w1
        shlw w1, #3
        subw w1, #1
        stw  [room_bottom], w1
        subw w1, #127
        stw  [camera_bottom], w1
        movw w0, #ROOM_STRIDE
        stw  [room_copy + COPY_TO_STRIDE], w0
        movw w0, #cells
        stw  [room_copy + COPY_TO], w0
        mov  r0, #MEM_ASSET
        mov  r1, #MEM_RAM
        stw  [room_copy + COPY_SOURCE], w0
        mov  r0, #COPY_RECTANGLE
        st   [room_copy + COPY_MODE], r0
        ldw  w0, [room_record + ROOM_TEXT]
        stw  [room_copy + COPY_ID], w0
        movw w0, #room_copy
        stw  [COPY], w0

        ; Letters to blocks and creatures.
        movw w2, #cells               ; the block
        movw w3, #0                   ; r6 = column, r7 = row
@block: ld   r0, [w2]
        ext  w0, r0
        addw w0, #letter_values
        ld   r0, [w0]
        test r0, #$80
        jeq  @set
        and  r0, #$7F
        call add_creature
        mov  r0, #EMPTY
@set:   st   [w2], r0
        addw w2, #1
        add  r6, #1
        ld   r0, [room_columns]
        cmp  r6, r0
        jne  @block
        mov  r0, #ROOM_STRIDE         ; to the start of the next row
        sub  r0, r6
        ext  w0, r0
        addw w2, w0
        mov  r6, #0
        add  r7, #1
        ld   r0, [room_rows]
        cmp  r7, r0
        jne  @block

        ; Changes made on earlier visits.
        mov  r4, #1
@slot:  mov  r0, r4
        call slot_flag
        ld   r0, [w0]
        test r0, r0
        jeq  @next
        mov  r0, r4
        call change_all
@next:  add  r4, #1
        cmp  r4, #4
        jne  @slot

        call load_colors
        call choose_music
        popw w3
        popw w2
        ret

; In: r0 = slot, 1-3. Out: w0 = the address of its flag. Slots without a flag use flag 0, which stays 0.
slot_flag:
        ext  w0, r0
        addw w0, #room_record + ROOM_FLAGS - 1
        ld   r0, [w0]
        ext  w0, r0
        addw w0, #save + save_flags
        ret

; Add what a letter stands for. In: r0 = type, r6 = column, r7 = row.
add_creature:
        pushw w2
        mov  r4, r0
        ext  w0, r6
        shlw w0, #3
        addw w0, #4
        shlw w0, #6
        stw  [new_x], w0
        ext  w0, r7
        addw w0, #1
        shlw w0, #9
        stw  [new_y], w0

        cmp  r4, #ITEM
        jeq  @item_1
        cmp  r4, #ITEM_2
        jeq  @item_2
        cmp  r4, #STATION
        jeq  @start
        cmp  r4, #START_PLACE
        jeq  @start
        cmp  r4, #FIRST_BOSS
        jltu @add
        ld   r1, [room_record + ROOM_FLAGS + 2]
        ext  w0, r1
        addw w0, #save + save_flags
        ld   r0, [w0]
        test r0, r0
        jne  @done                    ; beaten already
        mov  r0, #1
        st   [arena], r0
        jmp  @add
@item_1:
        ld   r5, [room_record + ROOM_ITEMS]
        ld   r0, [room_record + ROOM_KIND]
        cmp  r0, #KIND_BOSS
        jne  @item
        ld   r0, [room_record + ROOM_FLAGS + 2]
        ext  w0, r0
        addw w0, #save + save_flags
        ld   r0, [w0]
        test r0, r0
        jne  @item
        ldw  w0, [new_x]              ; it appears here later
        stw  [spawn_x], w0
        ldw  w0, [new_y]
        stw  [spawn_y], w0
        jmp  @done
@item_2:
        ld   r5, [room_record + ROOM_ITEMS + 1]
@item:  mov  r0, r5
        call add_item
        jmp  @done
@start: ldw  w0, [new_x]
        stw  [spawn_x], w0
        ldw  w0, [new_y]
        stw  [spawn_y], w0
        cmp  r4, #STATION
        jne  @done
@add:   mov  r0, r4
        call add_body
@done:  popw w2
        ret

; Put an item at new_x and new_y, unless the hero has it. In: r0 = its flag.
add_item:
        pushw w2
        mov  r4, r0
        ext  w0, r0
        addw w0, #save + save_flags
        ld   r0, [w0]
        test r0, r0
        jne  @done
        mov  r0, #ITEM
        call add_body
        cmpw w0, #0
        jeq  @done
        st   [w0+BODY_ITEM], r4
@done:  popw w2
        ret

; ---- Finding blocks

; In: w0 = x, w1 = y, in pixels. Out: r0 = the block there, w1 = its address in `cells`.
; Places outside the room count as the nearest place inside.
block_at:
        pushw w2
        cmpw w0, #0
        jges @right
        movw w0, #0
@right: ldw  w2, [room_right]
        cmpw w0, w2
        jles @top
        movw w0, w2
@top:   cmpw w1, #0
        jges @bottom
        movw w1, #0
@bottom:
        ldw  w2, [room_bottom]
        cmpw w1, w2
        jles @find
        movw w1, w2
@find:  shrw w0, #3
        and  r2, #$F8
        shlw w1, #3
        addw w1, w0
        addw w1, #cells
        ld   r0, [w1]
        popw w2
        ret

; In: w0 = x, w1 = y, in pixels. Out: r0 = the traits of the block there, w1 = its address.
traits_at:
        call block_at
        ext  w0, r0
        shlw w0, #3
        addw w0, #blocks
        ld   r0, [w0]
        ret

; In: r0 = block. Out: w0 = its entry in `blocks`.
block_entry:
        ext  w0, r0
        shlw w0, #3
        addw w0, #blocks
        ret

; ---- Changing blocks

        .var sweep_slot, 1            ; the slot being changed, or 0
        .var sweep_column, 1
        .var redraw, 1                ; 1 if blocks have changed since they were drawn
        .var beam_left, 1             ; while the beam falls: its first column, width, and place
        .var beam_width, 1
        .var beam_y, 2
        .var beam_speed, 2
        .var beam_end, 2

; Change every block of a slot at once. In: r0 = slot.
change_all:
        pushw w2
        mov  r4, r0
        ld   r5, [room_columns]
@column:
        sub  r5, #1
        jltu @done
        mov  r0, r5
        mov  r1, r4
        call change_column
        jmp  @column
@done:  popw w2
        ret

; Change a column's blocks of a slot. In: r0 = column, r1 = slot. Out: r0 = 1 if any changed.
change_column:
        pushw w2
        pushw w3
        mov  r7, r1
        ext  w2, r0
        addw w2, #cells
        ld   r6, [room_rows]
        mov  r3, #0
@block: ld   r0, [w2]
        test r0, r0
        jeq  @next
        call block_entry
        ld   r2, [w0+BLOCK_SLOT]
        cmp  r2, r7
        jne  @next
        ld   r2, [w0+BLOCK_AFTER]
        st   [w2], r2
        mov  r3, #1
@next:  addw w2, #ROOM_STRIDE
        sub  r6, #1
        jne  @block
        mov  r0, r3
        popw w3
        popw w2
        ret

; A shot hits a block. In: r0 = kind of shot, w1 = the block's address in `cells`.
; Out: Z=0 if that changed something.
hit_block:
        pushw w2
        pushw w3
        movw w2, w1
        mov  r6, r0
        ld   r0, [w2]
        mov  r7, r0
        call block_entry
        ld   r1, [w0+BLOCK_HITS]
        test r1, r6
        jeq  @done
        ld   r0, [w2]
        call block_entry
        ld   r2, [w0+BLOCK_AFTER]
        ld   r3, [w0+BLOCK_SLOT]
        test r3, r3
        jne  @slot
        st   [w2], r2
        cmp  r2, #ICE
        jne  @changed
        ld   r0, [w2+1]               ; ice covers three blocks of the surface
        cmp  r0, r7
        jne  @other
        st   [w2+1], r2
@other: subw w2, #1
        ld   r0, [w2]
        cmp  r0, r7
        jne  @ice
        st   [w2], r2
@ice:   effect SOUND_FREEZE
        jmp  @changed_quietly
@changed:
        effect SOUND_BREAK
@changed_quietly:
        mov  r0, #1
        st   [redraw], r0
        test r0, r0
        jmp  @done
@slot:  mov  r0, r3
        call start_change
        mov  r0, #1
        test r0, r0
@done:  popw w3
        popw w2
        ret

; Set a slot's flag, save, and start changing its blocks. In: r0 = slot.
start_change:
        pushw w2
        mov  r4, r0
        call slot_flag
        mov  r2, #1
        st   [w0], r2
        call write_save
        mov  r0, r4
        st   [sweep_slot], r0
        mov  r0, #0
        st   [sweep_column], r0
        mov  r0, #20
        st   [shake], r0
        effect SOUND_CHANGE
        call find_beam
        popw w2
        ret

; If the change includes a beam, let it fall first.
find_beam:
        pushw w2
        pushw w3
        movw w2, #cells
        mov  r6, #0                   ; blocks of beam so far
@block: ld   r0, [w2]
        cmp  r0, #BEAM
        jne  @next
        test r6, r6
        jne  @more
        movw w0, w2
        subw w0, #cells
        movw w1, w0
        and  r0, #ROOM_STRIDE - 1
        st   [beam_left], r0
        shrw w1, #6
        shlw w1, #9
        stw  [beam_y], w1
@more:  add  r6, #1
        mov  r0, #EMPTY
        st   [w2], r0
@next:  cmp  r0, #GAP
        jne  @skip
        movw w0, w2
        subw w0, #cells
        shrw w0, #6
        shlw w0, #9
        stw  [beam_end], w0
@skip:  addw w2, #1
        cmpw w2, #cells + ROOM_BLOCKS
        jne  @block
        st   [beam_width], r6
        movw w0, #0
        stw  [beam_speed], w0
        call draw_window
        popw w3
        popw w2
        ret

; Move a falling beam, or change the next column. Runs once per frame.
run_sweep:
        ld   r0, [redraw]
        test r0, r0
        jeq  @sweep
        mov  r0, #0
        st   [redraw], r0
        call draw_window
@sweep: ld   r0, [sweep_slot]
        test r0, r0
        jeq  @done
        ld   r1, [beam_left]
        test r1, r1
        jeq  @column
        ldw  w0, [beam_speed]
        addw w0, #GRAVITY
        stw  [beam_speed], w0
        ldw  w1, [beam_y]
        addw w1, w0
        stw  [beam_y], w1
        ldw  w0, [beam_end]
        cmpw w1, w0
        jltu @done
        mov  r0, #0
        st   [beam_left], r0
        ld   r0, [sweep_slot]
        call change_all
        mov  r0, #0
        st   [sweep_slot], r0
        mov  r0, #30
        st   [shake], r0
        effect SOUND_BOOM
        jmp  draw_window
@column:
        ld   r1, [sweep_slot]
        ld   r0, [sweep_column]
        ld   r2, [room_columns]
        cmp  r0, r2
        jeq  @end
        mov  r2, r0
        add  r2, #1
        st   [sweep_column], r2
        call change_column
        test r0, r0
        jeq  @column                  ; nothing here, so try the next at once
        effect SOUND_TICK
        ld   r0, [sweep_column]       ; draw it, and those beside it that may have joined up with it
        sub  r0, #2
        jgeu @beside
        mov  r0, #0
@beside:
        ld   r1, [drawn_x]
        mov  r2, r0
        sub  r2, r1
        add  r2, #2
        cmp  r2, #WINDOW + 2
        jgeu @done                    ; out of sight
        ld   r1, [drawn_y]
        mov  r2, #3
        mov  r3, #WINDOW
        jmp  draw_blocks
@end:   mov  r0, #0
        st   [sweep_slot], r0
@done:  ret

; ---- Drawing blocks into a copy of the layer's map

BLOCK_MAP_SIZE = 2048
        .var block_map, BLOCK_MAP_SIZE
        .var drawn_x, 1               ; the block at the top left of what is drawn
        .var drawn_y, 1
        .var area_tile, 2             ; the first tile of this area's walls
        .var draw_columns, 1

WINDOW       = 17                     ; blocks that can be seen at once, each way

draw_window:
        pushw w2
        ldw  w0, [camera_x]
        shrw w0, #3
        mov  r4, r0
        st   [drawn_x], r0
        ldw  w0, [camera_y]
        shrw w0, #3
        mov  r1, r0
        st   [drawn_y], r0
        mov  r0, r4
        mov  r2, #WINDOW
        mov  r3, #WINDOW
        call draw_blocks
        popw w2
        ret

; Draw the row and column that the camera has just uncovered.
draw_edges:
        pushw w2
        ldw  w0, [camera_x]
        shrw w0, #3
        mov  r4, r0
        ldw  w0, [camera_y]
        shrw w0, #3
        mov  r5, r0
        ld   r2, [drawn_x]
        st   [drawn_x], r4
        cmp  r4, r2
        jeq  @row
        mov  r0, r4                   ; moved left: the first column
        jltu @column
        add  r0, #WINDOW - 1          ; moved right: the last
@column:
        mov  r1, r5
        mov  r2, #1
        mov  r3, #WINDOW
        call draw_blocks
@row:   ld   r2, [drawn_y]
        st   [drawn_y], r5
        cmp  r5, r2
        jeq  @done
        mov  r1, r5
        jltu @draw
        add  r1, #WINDOW - 1
@draw:  mov  r0, r4
        mov  r2, #WINDOW
        mov  r3, #1
        call draw_blocks
@done:  popw w2
        ret

        .var draw_x, 1
        .var draw_y, 1
        .var draw_left, 1
        .var draw_rows, 1

; In: r0 = first column, r1 = first row, r2 = columns, r3 = rows.
draw_blocks:
        pushw w2
        pushw w3
        st   [draw_left], r0
        st   [draw_y], r1
        st   [draw_columns], r2
        st   [draw_rows], r3
@row:   ld   r7, [draw_columns]
        ld   r0, [draw_left]
        st   [draw_x], r0
        ld   r2, [draw_y]             ; w2 = cells + row * 64 + column
        ld   r1, [room_rows]
        cmp  r2, r1
        jgeu @done
        ext  w2, r2
        shlw w2, #6
        ext  w0, r0
        addw w2, w0
        addw w2, #cells
@block: ld   r0, [w2]
        test r0, r0
        jeq  @empty
        ext  w0, r0
        shlw w0, #3
        addw w0, #blocks
        ldw  w1, [w0+BLOCK_TILE]
        ld   r0, [w0]
        test r0, #WALL
        jeq  @put
        call wall_tile
        jmp  @put
@empty: movw w1, #0
@put:   ld   r0, [draw_y]             ; its place in the map is row * 64 + column * 2, wrapping at 32
        and  r0, #31
        ext  w0, r0
        shlw w0, #6
        ld   r6, [draw_x]
        and  r6, #31
        shl  r6, #1
        or   r0, r6
        addw w0, #block_map
        stw  [w0], w1
        addw w2, #1
        ld   r0, [draw_x]
        add  r0, #1
        st   [draw_x], r0
        sub  r7, #1
        jne  @block
        ld   r0, [draw_y]
        add  r0, #1
        st   [draw_y], r0
        ld   r0, [draw_rows]
        sub  r0, #1
        st   [draw_rows], r0
        jne  @row
@done:  popw w3
        popw w2
        ret

        ; Add `bit` to r3 if the block at `address` joins up with walls. Changes w0.
        .macro join address, bit
        ld   r0, \address
        test r0, r0
        jeq  @open
        ext  w0, r0
        shlw w0, #3
        addw w0, #blocks
        ld   r0, [w0]
        test r0, #JOINS
        jeq  @open
        or   r3, #\bit
@open:
        .endm

; The tile for a wall. In: w2 = its address in `cells`, draw_x and draw_y. Out: w1 = tile.
wall_tile:
        mov  r3, #0
        ld   r0, [draw_y]
        test r0, r0
        jne  @up
        or   r3, #1                   ; everything outside the room is wall
        jmp  @right
@up:    subw w2, #ROOM_STRIDE
        join [w2], 1
        addw w2, #ROOM_STRIDE
@right: ld   r0, [draw_x]
        ld   r1, [room_columns]
        sub  r1, #1
        cmp  r0, r1
        jne  @inside
        or   r3, #2
        jmp  @down
@inside:
        join [w2+1], 2
@down:  ld   r0, [draw_y]
        ld   r1, [room_rows]
        sub  r1, #1
        cmp  r0, r1
        jne  @below
        or   r3, #4
        jmp  @left
@below: join [w2+ROOM_STRIDE], 4
@left:  ld   r0, [draw_x]
        test r0, r0
        jne  @beside
        or   r3, #8
        jmp  @fill
@beside:
        subw w2, #1
        join [w2], 8
        addw w2, #1
@fill:  cmp  r3, #15
        jne  @done
        ld   r0, [draw_x]             ; inside a wall, a few blocks look different
        ld   r1, [draw_y]
        shl  r0, #1
        xor  r0, r1
        add  r0, r1
        add  r0, r1
        and  r0, #15
        cmp  r0, #3
        jgeu @done
        and  r0, #1
        add  r3, #1
        add  r3, r0
@done:  ext  w0, r3
        ldw  w1, [area_tile]
        addw w1, w0
        ret

; ---- Colors and background of the room's area

        .macro four_times map         ; the background repeats every 16 tiles
        copy_map \map, to=video(BACK_LAYER)
        copy_map \map, to=video(BACK_LAYER), col=16
        copy_map \map, to=video(BACK_LAYER), row=16
        copy_map \map, to=video(BACK_LAYER), col=16, row=16
        .endm

load_colors:
        ld   r0, [room_record + ROOM_AREA]
        ld   r1, [color_area]
        add  r0, #1
        cmp  r0, r1
        jeq  @done
        st   [color_area], r0
        cmp  r0, #2
        jltu @drain
        jeq  @lab
        copy_data core_colors, to=ram(full_colors + 17 * 4)
        copy_data core_wall_colors, to=ram(full_colors + WALL_COLORS * 4)
        copy_tiles core_back_tiles, to=tile(BACK_TILES)
        four_times core_back_map
        movw w0, #AREA_TILES + 2 * AREA_TILE_COUNT
        jmp  @tile
@lab:   copy_data lab_colors, to=ram(full_colors + 17 * 4)
        copy_data lab_wall_colors, to=ram(full_colors + WALL_COLORS * 4)
        copy_tiles lab_back_tiles, to=tile(BACK_TILES)
        four_times lab_back_map
        movw w0, #AREA_TILES + AREA_TILE_COUNT
        jmp  @tile
@drain: copy_data drain_colors, to=ram(full_colors + 17 * 4)
        copy_data drain_wall_colors, to=ram(full_colors + WALL_COLORS * 4)
        copy_tiles drain_back_tiles, to=tile(BACK_TILES)
        four_times drain_back_map
        movw w0, #AREA_TILES
@tile:  stw  [area_tile], w0
@done:  ret
