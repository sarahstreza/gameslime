; Slimefall. Pieces of jelly fall into a well, and full rows burst.
;
; Every frame: show the text, run the current state, animate, then play the sound.
; All jelly on screen is sprites, one for each cell, so any cell can move or change by itself.
        .title "Slimefall"
        .id    "slimfall"
        .reset start

; ---- Rules

COLUMNS      = 10
HIDDEN_ROWS  = 2                      ; above the screen, where a piece can turn as it enters
ROWS         = 18 + HIDDEN_ROWS       ; row 0 is the highest
CELLS        = COLUMNS * ROWS
PIECES       = 9
ROWS_PER_LEVEL = 10
FIRST_LEVELS = 10                     ; the player can start at level 1 to this one
MOST_LEVEL   = 50                     ; points stop growing here

LOCK_FRAMES  = 30                     ; how long a piece rests before it locks
MOST_RESETS  = 15                     ; moves and turns that restart that count, until it falls lower
REPEAT_DELAY = 11                     ; frames until a held direction repeats
REPEAT_RATE  = 2
SOFT_SPEED   = 128                    ; falling speed while Down is held, in 1/256 rows per frame
LAND_FRAMES  = 6                      ; from one piece to the next
BURST_FRAMES = 27

; Falling speed at each level, in 1/256 rows per frame. Later levels keep the last speed.
speeds: .word 5, 7, 9, 12, 16, 21, 28, 38, 52, 72, 100, 140, 200, 300, 450
SPEEDS       = 15

row_points: .word 100, 300, 500, 800  ; for 1 to 4 rows at once, times the level

; ---- The pieces
;
; A cell is a byte. In a piece: the row in its 4x4 box x 4, plus the column, plus the links.
; On the board: the piece's number, 1-9, plus the links. 0 is no cell.
; Links say which neighbors belong to the same piece, so that jelly is drawn joined up.

LINK_UP      = $10
LINK_RIGHT   = $20
LINK_DOWN    = $40
LINK_LEFT    = $80
LINKS        = $F0
SQUARE       = 2                      ; the only piece that is solid where four cells meet
STONE        = 10                     ; what the board turns into when the game ends

; Each piece, then the same after 1, 2 and 3 turns clockwise.
shapes:
        ; long
        ;   ....     ..#.     ....     .#..
        ;   ####     ..#.     ....     .#..
        ;   ....     ..#.     ####     .#..
        ;   ....     ..#.     ....     .#..
        .byte $24, $A5, $A6, $87, $42, $56, $5A, $1E, $28, $A9, $AA, $8B, $41, $55, $59, $1D
        ; square
        ;   .##.     .##.     .##.     .##.
        ;   .##.     .##.     .##.     .##.
        .byte $61, $C2, $35, $96, $61, $C2, $35, $96, $61, $C2, $35, $96, $61, $C2, $35, $96
        ; tee
        ;   .#..     .#..     ....     .#..
        ;   ###.     .##.     ###.     ##..
        ;   ....     .#..     .#..     .#..
        .byte $41, $24, $B5, $86, $41, $75, $86, $19, $24, $E5, $86, $19, $41, $24, $D5, $19
        ; right step
        ;   .##.     .#..     ....     #...
        ;   ##..     .##.     .##.     ##..
        ;   ....     ..#.     ##..     .#..
        .byte $61, $82, $24, $95, $41, $35, $C6, $1A, $65, $86, $28, $99, $40, $34, $C5, $19
        ; left step
        ;   ##..     ..#.     ....     .#..
        ;   .##.     .##.     ##..     ##..
        ;   ....     .#..     .##.     #...
        .byte $20, $C1, $35, $86, $42, $65, $96, $19, $24, $C5, $39, $8A, $41, $64, $95, $18
        ; left hook
        ;   #...     .##.     ....     .#..
        ;   ###.     .#..     ###.     .#..
        ;   ....     .#..     ..#.     ##..
        .byte $40, $34, $A5, $86, $61, $82, $55, $19, $24, $A5, $C6, $1A, $41, $55, $28, $99
        ; right hook
        ;   ..#.     .#..     ....     ##..
        ;   ###.     .#..     ###.     .#..
        ;   ....     .##.     #...     .#..
        .byte $42, $24, $A5, $96, $41, $55, $39, $8A, $64, $A5, $86, $18, $20, $C1, $55, $19
        ; short
        ;   ....     .#..     ....     .#..
        ;   ###.     .#..     ###.     .#..
        ;   ....     .#..     ....     .#..
        .byte $24, $A5, $86, $00, $41, $55, $19, $00, $24, $A5, $86, $00, $41, $55, $19, $00
        ; corner
        ;   .#..     .##.     .##.     ..#.
        ;   .##.     .#..     ..#.     .##.
        .byte $41, $35, $86, $00, $61, $82, $15, $00, $21, $C2, $16, $00, $42, $25, $96, $00

; For each piece: its box's row when it appears, then its place in a preview, in pixels.
; Pieces appear in the middle, with their highest cell in the first row on screen.
piece_places:
        .byte 1, 94, -3
        .byte 2, 94, 0
        .byte 2, 96, 0
        .byte 2, 96, 0
        .byte 2, 96, 0
        .byte 2, 96, 0
        .byte 2, 96, 0
        .byte 1, 96, -3
        .byte 2, 94, 0
FIRST_COLUMN = 3

; If a piece cannot turn where it is, it tries these moves: columns, then rows.
nudges: .byte 0, 0,  -1, 0,  1, 0,  0, -1,  -1, -1,  1, -1,  -2, 0,  2, 0
NUDGES       = 8

; ---- Places on the screen, in pixels

CELL         = 7                      ; pixels along each side of a cell
SMALL_CELL   = 5                      ; the same in previews and on the title
BOARD_X      = 5
QUEUE_Y      = 35
QUEUE_STEP   = 12
HOLD_Y       = 83
SLIME_X      = 88
SLIME_Y      = 110

; ---- Sprites

BOARD_SPRITES  = SPRITE0              ; one for each cell on screen
GHOST_SPRITES  = SPRITE180            ; where the piece would land
PIECE_SPRITES  = SPRITE184
QUEUE_SPRITES  = SPRITE188
HOLD_SPRITES   = SPRITE200
SLIME_SPRITES  = SPRITE204
JELLY_SPRITES  = 204                  ; how many show jelly
JELLY_ON       = SPRITE_ON | SPRITE_8X8 | SPRITE_LAYER2

; ---- Video RAM

BACK_TILE    = 1                      ; tile numbers; text uses ASCII codes, 33-90
WALL_TILE    = 2
FLOOR_TILE   = 3
CORNER_TILE  = 4
BOX_CORNER   = 5
BOX_TOP      = 6
BOX_SIDE     = 7
BOX_FILL     = 8
ARROW_TILE   = 9
BACK_MAP     = $2000
FRAME_LAYER  = $2800
TEXT_LAYER   = $3000
BOARD_BACK   = $3800
JELLY_IMAGES = $6000
SET_SIZE     = 20 * 64                ; 16 combinations of links, then 4 for the square's corners
FLAT_IMAGES  = JELLY_IMAGES + SET_SIZE
GHOST_IMAGES = FLAT_IMAGES + SET_SIZE
SMALL_IMAGES = GHOST_IMAGES + SET_SIZE
BURST_IMAGES = SMALL_IMAGES + SET_SIZE
SLIME_IMAGES = $7800                  ; two 16x16 images for each pose

JELLY_COLORS = 96                     ; piece p uses palette entries 81 + 16p to 85 + 16p; stone is 10
YELLOW       = 1 * COLOR_BANK         ; colors for text
GRAY         = 2 * COLOR_BANK

; ---- Work RAM

        .var text_map, 16 * 64        ; 32 entries to a row, as in video RAM
        .var board, CELLS
        .var full, ROWS               ; 1 for each row that is bursting
        .var row_drop, ROWS           ; pixels each row is still above its place
        .var burst_rows, 1            ; how many are bursting
        .var row_copy, COPY_RECORD_SIZE
        .var redraw, 1                ; 1 if the board has changed

        .var state, 1                 ; one of the STATE names
        .var timer, 1                 ; frames left in some states

        .var piece, 1                 ; the falling piece, 1-9
        .var turn, 1                  ; 0-3; must follow piece
        .var piece_x, 1               ; its box's column, which may be negative
        .var piece_y, 1               ; its box's row; must follow piece_x
        .var ghost_y, 1               ; its box's row if it dropped now
        .var fall, 2                  ; rows it has yet to fall, in 1/256
        .var lock_timer, 1
        .var resets, 1                ; how many more times the timer can restart
        .var lowest, 1                ; the lowest piece_y so far
        .var repeat_side, 1           ; the direction held: PAD_LEFT, PAD_RIGHT or 0
        .var repeat_timer, 1

        .var squash, 1                ; frames left of a landing
        .var landed, 4                ; piece, turn, column and row of the piece that landed

        .var queue, 3                 ; the next pieces
        .var bag, PIECES              ; pieces come out in random order, and all of them do
        .var bag_left, 1
        .var held, 1                  ; the held piece, or 0
        .var hold_used, 1             ; 1 until the next piece

        .var first_level, 1
        .var level, 1
        .var rows, 2                  ; burst so far
        .var rows_left, 1             ; until the next level
        .var score, DIGITS            ; decimal digits, highest first
        .var stack, 1                 ; rows from the floor to the highest cell

        .var message_timer, 1
        .var cheer, 1                 ; frames the slime still jumps for joy
        .var title_timer, 1
        .var new_rank, 1              ; 1-5 if the last game made the list, or 0

        .var draw_x, 1                ; arguments of draw_shape
        .var draw_y, 1
        .var draw_size, 1
        .var draw_images, 2
        .var draw_piece, 1            ; its own
        .var draw_count, 1
        .var draw_row, 1              ; draw_board's own
        .var draw_column, 1
        .var draw_full, 1

        .var slide, 2                 ; added to the sliding sound's pitch each frame
        .var slide_timer, 1
        .var jingle, 2                ; next note, or 0
        .var jingle_timer, 1

        .var voices, VOICES * VOICE_SIZE
        .var music_on, 1              ; 1 while a game is being played
        .var step_timer, 1            ; frames until the music's next step

        .var save, SAVE_SIZE          ; what save RAM holds
DIGITS       = 6
RANKS        = 5
save_scores  = 2                      ; its fields
save_muted   = 2 + RANKS * DIGITS
SAVE_SIZE    = save_muted + 1
SAVE_MARK    = $4653                  ; "SF" in the first two bytes shows it is ours

; ---- Macros

; Write a line of text around a column. Changes w0 and w1.
        .macro say text, row, middle=8, color=0
        movw w0, #@text
        movw w1, #text_map + \row * 64 + (\middle * 2 - (@end - @text - 1)) / 2 * 2
        pushw w2
        movw w2, #\color
        call print
        popw w2
        jmp  @end
@text:  .byte \text, 0
@end:
        .endm

; Show a message over the board for a while. Changes w0 and w1.
        .macro announce text
        call clear_message
        say  \text, 6, middle=5
        mov  r0, #60
        st   [message_timer], r0
        .endm

; Set up a synth channel. Changes r0.
        .macro voice channel, wave, pulse, fade, sustain, volume
        mov  r0, #\wave
        st   [SYNTH0_WAVE + \channel * 16], r0
        mov  r0, #\pulse
        st   [SYNTH0_PULSE + \channel * 16], r0
        mov  r0, #\fade
        st   [SYNTH0_DECAY + \channel * 16], r0
        mov  r0, #\sustain
        st   [SYNTH0_SUSTAIN + \channel * 16], r0
        mov  r0, #6
        st   [SYNTH0_RELEASE + \channel * 16], r0
        mov  r0, #\volume
        st   [SYNTH0_LEFT + \channel * 16], r0
        st   [SYNTH0_RIGHT + \channel * 16], r0
        .endm

; Play a note that slides and fades. Changes w0.
        .macro slide_note pitch, change, frames, volume=110
        movw w0, #\pitch
        stw  [SYNTH3_PITCH], w0
        movw w0, #\change
        stw  [slide], w0
        mov  r0, #\volume
        st   [SYNTH3_LEFT], r0
        st   [SYNTH3_RIGHT], r0
        mov  r0, #\frames
        st   [slide_timer], r0
        st   [SYNTH3_DECAY], r0
        mov  r0, #1
        st   [SYNTH3_GATE], r0
        .endm

        .macro play_jingle notes
        movw w0, #\notes
        stw  [jingle], w0
        mov  r0, #0
        st   [jingle_timer], r0
        .endm

; ---- Start

start:  copy_tiles frame_tiles, to=tile(BACK_TILE)
        copy_tiles digits, to=tile('0')
        copy_tiles letters, to=tile('A')
        copy_tiles exclamation, to=tile('!')
        copy_sprites jelly, to=video(JELLY_IMAGES)
        copy_sprites burst, to=video(BURST_IMAGES)
        copy_sprites slime, to=video(SLIME_IMAGES)
        copy_palette scene, to=color(1)
        copy_palette text_colors, first=0, count=2, to=color(31)
        copy_palette text_colors, first=2, count=2, to=color(47)
        movw w0, #jelly_color_record
        stw  [COPY], w0

        fill_words BACK_TILE, 1024, to=video(BACK_MAP)
        copy_map frame_map, to=video(FRAME_LAYER)
        movw w0, #board_back_record
        stw  [COPY], w0
        movw w0, #BACK_MAP
        stw  [LAYER0_ADDRESS], w0
        movw w0, #FRAME_LAYER
        stw  [LAYER1_ADDRESS], w0
        movw w0, #BOARD_BACK
        stw  [LAYER2_ADDRESS], w0
        movw w0, #-BOARD_X
        stw  [LAYER2_SCROLL_X], w0
        mov  r0, #COLUMNS * CELL
        st   [LAYER2_WIDTH], r0
        mov  r0, #(ROWS - HIDDEN_ROWS) * CELL
        st   [LAYER2_HEIGHT], r0
        movw w0, #TEXT_LAYER
        stw  [LAYER3_ADDRESS], w0
        mov  r0, #MODE_TILES
        st   [LAYER0_MODE], r0
        st   [LAYER3_MODE], r0

        voice 0, WAVE_PULSE, 64, 26, 70, 62
        voice 1, WAVE_PULSE, 128, 12, 0, 26
        voice 2, WAVE_TRIANGLE, 0, 30, 120, 130
        voice 3, WAVE_PULSE, 128, 12, 0, 110
        voice 4, WAVE_PULSE, 96, 16, 0, 90
        voice 5, WAVE_NOISE, 0, 4, 0, 26

        ; Load the best scores. If the mark is missing, this game has never saved.
        save_read from=save(0), count=SAVE_SIZE, to=ram(save)
        ldw  w0, [save]
        cmpw w0, #SAVE_MARK
        jeq  @saved
        fill_bytes 0, SAVE_SIZE, to=ram(save)
        movw w0, #SAVE_MARK
        stw  [save], w0
@saved: mov  r0, #1
        st   [first_level], r0
        call show_title

@frame: vsync
        movw w0, #text_record
        stw  [COPY], w0
        ldw  w0, [FRAME]
        shrw w0, #2
        stw  [LAYER0_SCROLL_X], w0
        stw  [LAYER0_SCROLL_Y], w0

        ld   r0, [state]
        ext  w2, r0
        shlw w2, #1
        addw w2, #states
        ldw  w2, [w2]
        call w2
        call draw_board
        call draw_slime
        call end_message
        call play_sounds
        call play_music
        jmp  @frame

text_record:                          ; the text to video RAM
        .byte MEM_RAM, MEM_VIDEO, 0, 0
        .word 0, text_map, 0, 16 * 64, TEXT_LAYER, 0, 0, 0

board_back_record:                    ; the same row of pixels for the whole board
        .byte MEM_ASSET, MEM_VIDEO, COPY_RECTANGLE, 0
        .word board_row, 0, 0, COLUMNS * CELL, BOARD_BACK, (ROWS - HIDDEN_ROWS) * CELL, 0, COLUMNS * CELL

jelly_color_record:                   ; 5 colors for each piece and for stone, 16 entries apart
        .byte MEM_ASSET, MEM_RAM, COPY_RECTANGLE, 0
        .word jelly_colors, 0, 0, 5 * 4, PALETTE + (JELLY_COLORS + 1) * 4, STONE, 5 * 4, 16 * 4

; ---- States

STATE_TITLE  = 0                      ; the order of `states`
STATE_SCORES = 1
STATE_PLAY   = 2
STATE_LAND   = 3
STATE_BURST  = 4
STATE_PAUSE  = 5
STATE_OVER   = 6

states: .word run_title, run_scores, run_play, run_land, run_burst, run_pause, run_over

; Out: Z=0 if A or Start has just been pressed.
pressed_start:
        ld   r0, [PORT1_PRESSED]
        and  r0, #PAD_A
        ld   r1, [PORT1_PRESSED_HI]
        and  r1, #PAD_HI_START
        or   r0, r1
        ret

; Count the timer down. Out: Z=1 once it is 0.
count_down:
        ld   r0, [timer]
        test r0, r0
        jeq  @done
        sub  r0, #1
        st   [timer], r0
@done:  ret

; Empty the screen and show or hide the board. In: r0 = MODE_TILES to show it, or MODE_OFF.
clear_screen:
        st   [LAYER1_MODE], r0
        shl  r0, #1                   ; MODE_PIXELS or MODE_OFF
        st   [LAYER2_MODE], r0
        fill_bytes 0, 256 * 8, to=ram(SPRITE0)
        fill_words 0, 16 * 32, to=ram(text_map)
        ret

; ---- The title

LOGO_COLUMNS = 19
LOGO_CELLS   = LOGO_COLUMNS * 11
LOGO_X       = 16
LOGO_Y       = 8

; Each digit is a cell of that piece's jelly. Equal neighbors are joined.
        .byte "..................."
logo:   .byte "111.2...3.4...4.555"
        .byte "1...2...3.44444.5.."
        .byte "111.2...3.4.4.4.55."
        .byte "..1.2...3.4...4.5.."
        .byte "111.222.3.4...4.555"
        .byte "..................."
        .byte "..666.777.8...9...."
        .byte "..6...7.7.8...9...."
        .byte "..66..777.8...9...."
        .byte "..6...7.7.8...9...."
        .byte "..6...7.7.888.999.."
        .byte "..................."

show_title:
        mov  r0, #MODE_OFF
        call clear_screen
        call draw_logo
        say  "BEST", 9, middle=5, color=GRAY
        movw w0, #save + save_scores
        movw w1, #text_map + 9 * 64 + 8 * 2
        call print_digits
        say  "LEVEL", 11, middle=6, color=GRAY
        movw w0, #ARROW_TILE | FLIP_X
        stw  [text_map + 11 * 64 + 9 * 2], w0
        movw w0, #ARROW_TILE
        stw  [text_map + 11 * 64 + 13 * 2], w0
        call draw_first_level
        say  "PRESS A", 13
        say  "B FOR SCORES", 15, color=GRAY
        mov  r0, #0
        st   [title_timer], r0
        mov  r0, #STATE_TITLE
        st   [state], r0
        ret

draw_first_level:
        fill_words 0, 2, to=ram(text_map + 11 * 64 + 10 * 2)
        ld   r0, [first_level]
        ext  w0, r0
        movw w1, #text_map + 11 * 64 + 11 * 2
        jmp  print_number

run_title:
        call drop_logo
        ld   r0, [PORT1_PRESSED]
        ld   r1, [first_level]
        test r0, #PAD_LEFT
        jeq  @right
        cmp  r1, #1
        jeq  @right
        sub  r1, #1
        jmp  @level
@right: test r0, #PAD_RIGHT
        jeq  @buttons
        cmp  r1, #FIRST_LEVELS
        jeq  @buttons
        add  r1, #1
@level: st   [first_level], r1
        call draw_first_level
        jmp  turn_sound
@buttons:
        test r0, #PAD_B
        jne  @scores
        call pressed_start
        jne  new_game
        ret
@scores:
        mov  r0, #0
        st   [new_rank], r0
        jmp  show_scores

; Give each cell of the logo a sprite. SPRITE_USER keeps its row on screen, then its column.
draw_logo:
        pushw w2
        pushw w3
        movw w2, #logo
        movw w3, #SPRITE0
        mov  r0, #0
        st   [draw_column], r0
        mov  r0, #LOGO_Y
        st   [draw_y], r0
@cell:  ld   r0, [w2]
        cmp  r0, #'.'
        jeq  @next
        call link_letter
        movw w1, #SMALL_IMAGES
        call put_jelly
        ld   r0, [draw_column]
        ld   r1, [draw_y]
        st   [w3+SPRITE_USER], r1
        st   [w3+SPRITE_USER + 1], r0
        mov  r1, #SMALL_CELL
        mul  w0, r0, r1
        add  r0, #LOGO_X
        st   [w3+SPRITE_X], r0
        mov  r0, #-20                 ; above the screen
        st   [w3+SPRITE_Y], r0
        mov  r0, #JELLY_ON
        st   [w3+SPRITE_ATTR], r0
        addw w3, #8
@next:  addw w2, #1
        ld   r0, [draw_column]
        add  r0, #1
        st   [draw_column], r0
        cmp  r0, #LOGO_COLUMNS
        jne  @cell
        mov  r0, #0
        st   [draw_column], r0
        ld   r0, [draw_y]
        add  r0, #SMALL_CELL
        st   [draw_y], r0
        cmpw w2, #logo + LOGO_CELLS
        jne  @cell
        popw w3
        popw w2
        ret

; Work out a logo cell's links. In: r0 = its digit, w2 = its address. Out: r0 = the cell.
link_letter:
        pushw w2
        movw w1, w2
        subw w1, #LOGO_COLUMNS
        mov  r4, r0
        and  r4, #15                  ; r4 = the cell so far
        ld   r5, [w1]
        cmp  r5, r0
        jne  @right
        or   r4, #LINK_UP
@right: ld   r5, [w1+LOGO_COLUMNS + 1]
        cmp  r5, r0
        jne  @below
        or   r4, #LINK_RIGHT
@below: ld   r5, [w1+LOGO_COLUMNS * 2]
        cmp  r5, r0
        jne  @left
        or   r4, #LINK_DOWN
@left:  ld   r5, [w1+LOGO_COLUMNS - 1]
        cmp  r5, r0
        jne  @done
        or   r4, #LINK_LEFT
@done:  mov  r0, r4
        popw w2
        ret

; How far each column of the logo is from its place as it floats, over 32 steps.
wave:   .byte 0, 0, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 1, 1, 1, 0
        .byte 0, 0, -1, -1, -1, -2, -2, -2, -2, -2, -2, -2, -1, -1, -1, 0

; Drop the logo in from the left, then let it float.
drop_logo:
        pushw w2
        pushw w3
        ld   r7, [title_timer]
        cmp  r7, #100
        jeq  @timed
        add  r7, #1
        st   [title_timer], r7
@timed: movw w2, #SPRITE0
@each:  ld   r3, [w2+SPRITE_USER + 1]
        mov  r0, r3                   ; r0 = pixels still to fall, 3 per frame
        shl  r0, #1
        add  r0, #40
        sub  r0, r7
        jgtu @falling
        mov  r0, #0
@falling:
        cmp  r0, #40
        jltu @near
        mov  r0, #40
@near:  mov  r1, #3
        mul  w0, r0, r1
        ld   r6, [w2+SPRITE_USER]
        sub  r6, r0
        ldw  w0, [FRAME]
        shrw w0, #1
        add  r0, r3
        and  r0, #31
        ext  w0, r0
        addw w0, #wave
        ld   r0, [w0]
        add  r6, r0
        st   [w2+SPRITE_Y], r6
        addw w2, #8
        ld   r0, [w2+SPRITE_ATTR]
        test r0, r0
        jne  @each
        popw w3
        popw w2
        ret

; ---- The best scores

show_scores:
        pushw w2
        pushw w3
        mov  r0, #MODE_OFF
        call clear_screen
        say  "BEST SCORES", 1
        movw w3, #save + save_scores
        movw w2, #text_map + 3 * 64
        mov  r0, #1
        st   [draw_count], r0
@rank:  ld   r0, [draw_count]
        ext  w0, r0
        movw w1, w2
        addw w1, #4 * 2
        call print_number
        movw w0, w3
        movw w1, w2
        addw w1, #6 * 2
        call print_digits
        addw w3, #DIGITS
        addw w2, #2 * 64
        ld   r0, [draw_count]
        add  r0, #1
        st   [draw_count], r0
        cmp  r0, #RANKS + 1
        jne  @rank
        mov  r0, #0                   ; the slime is calm again
        st   [stack], r0
        mov  r0, #40                  ; so a late press does not skip this
        st   [timer], r0
        mov  r0, #STATE_SCORES
        st   [state], r0
        popw w3
        popw w2
        ret

run_scores:
        ld   r0, [new_rank]
        test r0, r0
        jeq  @timer
        call color_new_rank
        mov  r0, #2                   ; the slime jumps for as long as this shows
        st   [cheer], r0
@timer: call count_down
        jne  @wait
        ld   r0, [PORT1_PRESSED]
        and  r0, #PAD_A | PAD_B
        ld   r1, [PORT1_PRESSED_HI]
        and  r1, #PAD_HI_START
        or   r0, r1
        jne  show_title
@wait:  ret

; Flash the player's new score. In: r0 = its rank, 1-5.
color_new_rank:
        pushw w2
        mov  r1, #128                 ; two rows of text apart
        mul  w0, r0, r1
        addw w0, #text_map + 1 * 64 + 4 * 2 + 1
        mov  r2, #0
        ld   r3, [FRAME]
        test r3, #16
        jne  @color
        mov  r2, #hi(YELLOW)
@color: mov  r3, #DIGITS + 2
@tile:  st   [w0], r2                 ; the high byte of a tile entry holds its color
        addw w0, #2
        sub  r3, #1
        jne  @tile
        popw w2
        ret

; Put the score in the list if it belongs there, and set new_rank.
keep_score:
        pushw w2
        pushw w3
        mov  r4, #1                   ; r4 = rank
        movw w3, #save + save_scores
@rank:  movw w0, #score
        movw w1, w3
        call compare_digits
        jgtu @found
        addw w3, #DIGITS
        add  r4, #1
        cmp  r4, #RANKS + 1
        jne  @rank
        mov  r4, #0
        jmp  @done
@found: movw w0, #save + save_scores + RANKS * DIGITS - DIGITS
@move:  cmpw w0, w3                   ; move the lower scores down, from the end
        jeq  @write
        subw w0, #1
        ld   r2, [w0]
        st   [w0+DIGITS], r2
        jmp  @move
@write: movw w1, #score
        mov  r5, #DIGITS
@digit: ld   r0, [w1]
        st   [w3], r0
        addw w1, #1
        addw w3, #1
        sub  r5, #1
        jne  @digit
        save_write from=ram(save), count=SAVE_SIZE, to=save(0)
@done:  st   [new_rank], r4
        popw w3
        popw w2
        ret

; Compare two scores. In: w0 and w1 = their digits. Out: flags, as for cmp.
compare_digits:
        pushw w2
        pushw w3
        mov  r6, #DIGITS
@digit: ld   r4, [w0]
        ld   r5, [w1]
        cmp  r4, r5
        jne  @done
        addw w0, #1
        addw w1, #1
        sub  r6, #1
        jne  @digit
@done:  popw w3
        popw w2
        ret

; ---- A new game

new_game:
        ldw  w0, [FRAME]              ; the player's timing makes each game different
        stw  [SEED], w0
        mov  r0, #MODE_TILES
        call clear_screen
        fill_bytes 0, CELLS, to=ram(board)
        fill_bytes 0, ROWS, to=ram(full)
        fill_bytes 0, ROWS, to=ram(row_drop)
        fill_bytes 0, DIGITS, to=ram(score)
        mov  r0, #0
        st   [bag_left], r0
        st   [held], r0
        st   [hold_used], r0
        st   [stack], r0
        st   [squash], r0
        st   [cheer], r0
        st   [message_timer], r0
        st   [repeat_side], r0
        movw w0, #0
        stw  [rows], w0
        ld   r0, [first_level]
        st   [level], r0
        mov  r0, #ROWS_PER_LEVEL
        st   [rows_left], r0
        call draw_from_bag
        st   [queue], r0
        call draw_from_bag
        st   [queue + 1], r0
        call draw_from_bag
        st   [queue + 2], r0
        say  "LV", 1, middle=11, color=GRAY
        say  "ROW", 2, middle=12, color=GRAY
        say  "NEXT", 3, middle=12, color=GRAY
        say  "HOLD", 9, middle=12, color=GRAY
        call draw_score
        call draw_level
        call draw_rows
        call place_board
        call start_music
        mov  r0, #LAND_FRAMES         ; the first piece comes after a moment, as every piece does
        st   [timer], r0
        mov  r0, #STATE_LAND
        st   [state], r0
        ret

; Give the board's sprites their columns.
place_board:
        movw w0, #BOARD_SPRITES
        mov  r2, #BOARD_X
@cell:  st   [w0+SPRITE_X], r2
        add  r2, #CELL
        cmp  r2, #BOARD_X + COLUMNS * CELL
        jne  @next
        mov  r2, #BOARD_X
@next:  addw w0, #8
        cmpw w0, #GHOST_SPRITES
        jne  @cell
        mov  r0, #1
        st   [redraw], r0
        ret

; Out: r0 = a piece. All of them come out before any comes again.
draw_from_bag:
        pushw w2
        ld   r4, [bag_left]
        test r4, r4
        jne  @pick
        mov  r4, #PIECES
        movw w0, #bag
        mov  r2, #1
@fill:  st   [w0], r2
        addw w0, #1
        add  r2, #1
        cmp  r2, #PIECES + 1
        jne  @fill
@pick:  ld   r0, [RANDOM]
        ext  w0, r0
        mod  r0, w0, r4
        ext  w0, r0
        addw w0, #bag                 ; w0 = the one that comes out
        sub  r4, #1
        st   [bag_left], r4
        ext  w1, r4
        addw w1, #bag                 ; the last one takes its place
        ld   r5, [w1]
        ld   r4, [w0]
        st   [w0], r5
        mov  r0, r4
        popw w2
        ret

; ---- The falling piece

next_piece:
        ld   r0, [queue]
        st   [piece], r0
        ld   r0, [queue + 1]
        st   [queue], r0
        ld   r0, [queue + 2]
        st   [queue + 1], r0
        call draw_from_bag
        st   [queue + 2], r0
        mov  r0, #0
        st   [hold_used], r0
        jmp  enter_piece

; Put the piece at the top. The game ends if there is no room.
enter_piece:
        pushw w2
        call draw_queue
        ld   r0, [piece]
        call find_places
        ld   r5, [w0]                 ; r5 = row
        mov  r0, #0
        st   [turn], r0
        mov  r0, #FIRST_COLUMN
        st   [piece_x], r0
@try:   mov  r0, #FIRST_COLUMN
        mov  r1, r5
        mov  r2, #0
        call fits
        jne  @enter
        sub  r5, #1                   ; it may still fit above the screen
        jges @try
        popw w2
        jmp  start_over
@enter: st   [piece_y], r5
        st   [lowest], r5
        popw w2
        movw w0, #0
        stw  [fall], w0
        mov  r0, #MOST_RESETS
        st   [resets], r0
        mov  r0, #LOCK_FRAMES
        st   [lock_timer], r0
        mov  r0, #STATE_PLAY
        st   [state], r0
        call find_ghost
        jmp  draw_falling

; In: r0 = piece. Out: w0 = its entry in piece_places. Leaves w1 alone.
find_places:
        mov  r1, #3
        mul  w0, r0, r1
        addw w0, #piece_places - 3
        ret

; In: r0 = piece, r1 = turn. Out: w0 = its 4 cells.
find_shape:
        sub  r0, #1
        shl  r0, #2
        add  r0, r1
        ext  w0, r0
        shlw w0, #2
        addw w0, #shapes
        ret

; Does the falling piece fit somewhere? In: r0 = column, r1 = row, r2 = turn. Out: Z=0 if it does.
fits:
        pushw w2
        pushw w3
        movw w3, w0                   ; r6 = column, r7 = row
        ld   r0, [piece]
        mov  r1, r2
        call find_shape
        movw w2, w0
        mov  r3, #4
@cell:  ld   r0, [w2]
        test r0, r0
        jeq  @next                    ; a piece of 3
        mov  r1, r0
        and  r0, #3
        add  r0, r6
        cmp  r0, #COLUMNS             ; past the left edge is a large number too
        jgeu @no
        shr  r1, #2
        and  r1, #3
        add  r1, r7
        cmp  r1, #ROWS
        jgeu @no
        shl  r1, #1                   ; row x 10 = row x 2 + row x 8
        add  r0, r1
        shl  r1, #2
        add  r0, r1
        ext  w0, r0
        addw w0, #board
        ld   r1, [w0]
        test r1, r1
        jne  @no
@next:  addw w2, #1
        sub  r3, #1
        jne  @cell
        mov  r0, #1
        jmp  @done
@no:    mov  r0, #0
@done:  popw w3
        popw w2
        test r0, r0
        ret

run_play:
        ld   r0, [PORT1_PRESSED_HI]
        test r0, #PAD_HI_START
        jne  start_pause
        test r0, #PAD_HI_SELECT
        jeq  @hold
        call switch_music
@hold:  ld   r0, [PORT1_PRESSED_HI]
        test r0, #PAD_HI_L | PAD_HI_R
        jeq  @turn
        ld   r0, [hold_used]
        test r0, r0
        jeq  hold_piece
@turn:  call move_sideways
        ld   r0, [PORT1_PRESSED]
        test r0, #PAD_X               ; first, because a thumb between X and A presses both
        jne  drop_piece
        mov  r1, #1
        test r0, #PAD_A
        jne  @turned
        mov  r1, #3
        test r0, #PAD_B
        jeq  @fall
@turned:
        mov  r0, r1
        call turn_piece
@fall:  call fall_piece
        jne  land_piece
        jmp  draw_falling

; Swap the piece with the held one.
hold_piece:
        slide_note NOTE_E5, $0040, 8, volume=70
        ld   r0, [held]
        ld   r1, [piece]
        st   [held], r1
        st   [piece], r0
        test r0, r0
        jne  @swapped
        call next_piece
        jmp  @used
@swapped:
        call enter_piece
@used:  mov  r0, #1
        st   [hold_used], r0
        ret

; Left and Right move the piece, once and then again and again while held.
move_sideways:
        ld   r0, [PORT1_HELD]
        and  r0, #PAD_LEFT | PAD_RIGHT
        cmp  r0, #PAD_LEFT | PAD_RIGHT
        jne  @side
        mov  r0, #0                   ; both at once count as neither
@side:  ld   r1, [repeat_side]
        cmp  r0, r1
        jeq  @same
        st   [repeat_side], r0
        mov  r1, #REPEAT_DELAY
        jmp  @move
@same:  ld   r1, [repeat_timer]
        sub  r1, #1
        jeq  @again
        st   [repeat_timer], r1
        ret
@again: mov  r1, #REPEAT_RATE
@move:  st   [repeat_timer], r1
        test r0, r0
        jeq  @done
        mov  r1, #1
        test r0, #PAD_RIGHT
        jne  @step
        mov  r1, #-1
@step:  ld   r0, [piece_x]
        add  r0, r1
        push r0
        ld   r1, [piece_y]
        ld   r2, [turn]
        call fits
        pop  r0
        jeq  @done
        st   [piece_x], r0
        slide_note NOTE_C5, 0, 3, volume=36
        jmp  piece_moved
@done:  ret

; In: r0 = 1 to turn clockwise, 3 to turn the other way.
turn_piece:
        pushw w2
        pushw w3
        ld   r4, [turn]
        add  r4, r0
        and  r4, #3
        movw w3, #nudges
@try:   ld   r0, [piece_x]
        ld   r1, [w3]
        add  r0, r1
        ld   r1, [piece_y]
        ld   r2, [w3+1]
        add  r1, r2
        mov  r2, r4
        call fits
        jne  @found
        addw w3, #2
        cmpw w3, #nudges + NUDGES * 2
        jne  @try
        jmp  @done
@found: st   [turn], r4
        ld   r0, [piece_x]
        ld   r1, [w3]
        add  r0, r1
        st   [piece_x], r0
        ld   r0, [piece_y]
        ld   r1, [w3+1]
        add  r0, r1
        st   [piece_y], r0
        call turn_sound
        call piece_moved
@done:  popw w3
        popw w2
        ret

turn_sound:
        slide_note NOTE_G4, $0060, 7, volume=60
        ret

; After a move or a turn: restart the lock timer, if it may, and find where the piece would land.
piece_moved:
        ld   r0, [resets]
        test r0, r0
        jeq  find_ghost
        sub  r0, #1
        st   [resets], r0
        mov  r0, #LOCK_FRAMES
        st   [lock_timer], r0
        jmp  find_ghost

find_ghost:
        pushw w2
        ld   r4, [piece_y]
@down:  ld   r0, [piece_x]
        mov  r1, r4
        add  r1, #1
        ld   r2, [turn]
        call fits
        jeq  @floor
        add  r4, #1
        jmp  @down
@floor: st   [ghost_y], r4
        popw w2
        ret

; Out: w0 = the level's falling speed.
level_speed:
        ld   r0, [level]
        cmp  r0, #SPEEDS
        jleu @known
        mov  r0, #SPEEDS
@known: ext  w0, r0
        shlw w0, #1
        addw w0, #speeds - 2
        ldw  w0, [w0]
        ret

; Fall, or rest and count down. Out: Z=0 if it is time to lock.
fall_piece:
        pushw w2
        pushw w3
        ld   r4, [piece_y]
        ld   r5, [ghost_y]
        cmp  r4, r5
        jeq  @resting
        call level_speed
        mov  r6, #0                   ; r6 = points for each row
        ld   r2, [PORT1_HELD]
        test r2, #PAD_DOWN
        jeq  @speed
        mov  r6, #1
        cmpw w0, #SOFT_SPEED
        jgeu @speed
        movw w0, #SOFT_SPEED
@speed: ldw  w1, [fall]
        addw w0, w1                   ; r1 = whole rows
@row:   test r1, r1
        jeq  @fell
        sub  r1, #1
        add  r4, #1
        add  r7, r6
        cmp  r4, r5
        jne  @row
        movw w0, #0
@fell:  stw  [fall], w0
        ld   r0, [piece_y]
        st   [piece_y], r4
        mov  r1, r4                   ; points = rows fallen x r6
        sub  r1, r0
        mul  w0, r1, r6
        cmpw w0, #0
        jeq  @lower
        call add_score
@lower: ld   r0, [lowest]
        cmp  r4, r0
        jleu @no
        st   [lowest], r4
        mov  r0, #MOST_RESETS
        st   [resets], r0
        mov  r0, #LOCK_FRAMES
        st   [lock_timer], r0
        jmp  @no
@resting:
        ld   r0, [lock_timer]
        sub  r0, #1
        st   [lock_timer], r0
        jne  @no
        mov  r0, #1
        jmp  @done
@no:    mov  r0, #0
@done:  popw w3
        popw w2
        test r0, r0
        ret

; Fall all the way at once, for 2 points a row.
drop_piece:
        ld   r0, [ghost_y]
        ld   r1, [piece_y]
        st   [piece_y], r0
        sub  r0, r1
        shl  r0, #1
        ext  w0, r0
        call add_score
        jmp  land_piece

; ---- Landing and bursting

; Make the piece part of the board.
land_piece:
        pushw w2
        pushw w3
        slide_note NOTE_C3, -$0080, 9, volume=150
        ld   r0, [piece]
        ld   r1, [turn]
        stw  [landed], w0
        call find_shape
        movw w2, w0
        ldw  w0, [piece_x]            ; and piece_y
        stw  [landed + 2], w0
        mov  r7, #0                   ; r7 = 1 if any of it is on the screen
        mov  r6, #4
@cell:  ld   r2, [w2]
        test r2, r2
        jeq  @next
        mov  r0, r2
        and  r0, #3
        ld   r1, [piece_x]
        add  r0, r1
        mov  r1, r2
        shr  r1, #2
        and  r1, #3
        ld   r3, [piece_y]
        add  r1, r3
        cmp  r1, #HIDDEN_ROWS
        jltu @hidden
        mov  r7, #1
@hidden:
        call find_cell
        and  r2, #LINKS
        ld   r3, [piece]
        or   r2, r3
        st   [w0], r2
@next:  addw w2, #1
        sub  r6, #1
        jne  @cell
        fill_bytes 0, 8 * 8, to=ram(GHOST_SPRITES) ; and the piece's
        mov  r0, #1
        st   [redraw], r0
        test r7, r7
        popw w3
        popw w2
        jeq  start_over
        call find_full_rows
        test r0, r0
        jne  start_burst
        call measure_stack
        mov  r0, #SQUASH_FRAMES
        st   [squash], r0
        mov  r0, #LAND_FRAMES
        st   [timer], r0
        mov  r0, #STATE_LAND
        st   [state], r0
        ret

; In: r0 = column, r1 = row. Out: w0 = that cell of the board. Leaves w1 alone.
find_cell:
        shl  r1, #1                   ; row x 10 = row x 2 + row x 8
        add  r0, r1
        shl  r1, #2
        add  r0, r1
        ext  w0, r0
        addw w0, #board
        ret

run_land:
        call count_down
        jeq  next_piece
        ret

; Mark the full rows and cut the links to their neighbors. Out: r0 = how many there are.
find_full_rows:
        pushw w2
        pushw w3
        mov  r0, #0
        st   [burst_rows], r0
        movw w2, #board
        movw w3, #full
@row:   movw w0, w2
        mov  r3, #COLUMNS
@cell:  ld   r2, [w0]
        test r2, r2
        jeq  @next
        addw w0, #1
        sub  r3, #1
        jne  @cell
        mov  r0, #1
        st   [w3], r0
        ld   r0, [burst_rows]
        add  r0, #1
        st   [burst_rows], r0
        cmpw w2, #board
        jeq  @below
        movw w0, w2
        subw w0, #COLUMNS
        mov  r2, #~LINK_DOWN
        call cut_links
@below: cmpw w2, #board + CELLS - COLUMNS
        jeq  @next
        movw w0, w2
        addw w0, #COLUMNS
        mov  r2, #~LINK_UP
        call cut_links
@next:  addw w3, #1
        addw w2, #COLUMNS
        cmpw w2, #board + CELLS
        jne  @row
        ld   r0, [burst_rows]
        popw w3
        popw w2
        ret

; In: w0 = first cell of a row, r2 = the bits to keep in each.
cut_links:
        pushw w2
        mov  r4, #COLUMNS
@cell:  ld   r3, [w0]
        and  r3, r2
        st   [w0], r3
        addw w0, #1
        sub  r4, #1
        jne  @cell
        popw w2
        ret

burst_jingles: .word one_row, two_rows, three_rows, four_rows

; Give points for the rows that burst, and count them towards the next level.
start_burst:
        pushw w2
        mov  r0, #BURST_FRAMES
        st   [timer], r0
        mov  r0, #STATE_BURST
        st   [state], r0
        mov  r0, #40
        st   [cheer], r0

        ld   r0, [burst_rows]
        ext  w2, r0
        shlw w2, #1
        movw w0, w2
        addw w0, #burst_jingles - 2
        ldw  w0, [w0]
        stw  [jingle], w0
        mov  r0, #0
        st   [jingle_timer], r0

        addw w2, #row_points - 2
        ldw  w1, [w2]                 ; points = w1 x level: the low half, then the high
        ld   r4, [level]
        cmp  r4, #MOST_LEVEL
        jleu @points
        mov  r4, #MOST_LEVEL
@points:
        mul  w0, r2, r4
        mul  w1, r3, r4
        add  r1, r2
        call add_score

        ld   r0, [burst_rows]
        ext  w0, r0
        ldw  w1, [rows]
        addw w0, w1
        stw  [rows], w0
        call draw_rows
        ld   r0, [burst_rows]
        cmp  r0, #4
        jne  @level
        announce "SUPER!"
@level: ld   r1, [rows_left]
        ld   r0, [burst_rows]
        sub  r1, r0
        jgtu @same_level
        add  r1, #ROWS_PER_LEVEL
        ld   r0, [level]
        cmp  r0, #99
        jeq  @same_level
        add  r0, #1
        st   [level], r0
        push r1
        call draw_level
        announce "LEVEL UP"
        pop  r1
@same_level:
        st   [rows_left], r1
        popw w2
        ret

run_burst:
        mov  r0, #1
        st   [redraw], r0
        call count_down
        jeq  @end
        ret
@end:   call remove_rows
        call measure_stack
        jmp  next_piece

; Take out the full rows. Those above move down, and row_drop lets them fall there on screen.
remove_rows:
        pushw w2
        pushw w3
        mov  r0, #MEM_RAM
        st   [row_copy + COPY_SOURCE], r0
        st   [row_copy + COPY_DEST], r0
        movw w0, #COLUMNS
        stw  [row_copy + COPY_COUNT], w0
        mov  r0, #0
        st   [burst_rows], r0         ; full rows so far, from the floor up
        movw w2, #board + CELLS - COLUMNS
        movw w3, #full + ROWS - 1
@row:   ld   r0, [w3]
        test r0, r0
        jeq  @keep
        mov  r0, #0
        st   [w3], r0
        ld   r0, [burst_rows]
        add  r0, #1
        st   [burst_rows], r0
        jmp  @next
@keep:  ld   r0, [burst_rows]
        test r0, r0
        jeq  @next
        stw  [row_copy + COPY_FIRST], w2
        mov  r1, #COLUMNS
        mul  w1, r0, r1
        addw w1, w2
        stw  [row_copy + COPY_TO], w1
        movw w1, #row_copy
        stw  [COPY], w1
        mov  r1, #CELL
        mul  w1, r0, r1               ; r2 = pixels to fall
        ext  w0, r0
        addw w0, w3
        st   [w0+row_drop - full], r2
@next:  subw w3, #1
        subw w2, #COLUMNS
        cmpw w2, #board - COLUMNS
        jne  @row
        ld   r0, [burst_rows]         ; as many rows are now empty at the top
        mov  r1, #COLUMNS
        mul  w0, r0, r1
        movw w2, #board
        mov  r1, #0
@clear: st   [w2], r1
        addw w2, #1
        sub  r0, #1
        jne  @clear
        popw w3
        popw w2
        ret

; Find how high the jelly reaches.
measure_stack:
        pushw w2
        movw w2, #board
        mov  r0, #ROWS
@row:   mov  r1, #COLUMNS
@cell:  ld   r2, [w2]
        test r2, r2
        jne  @found
        addw w2, #1
        sub  r1, #1
        jne  @cell
        sub  r0, #1
        jne  @row
@found: st   [stack], r0
        popw w2
        ret

; ---- Pausing and ending

; Hide the jelly, so that a pause is no time to plan.
start_pause:
        fill_bytes 0, JELLY_SPRITES * 8, to=ram(SPRITE0)
        call silence_music
        call clear_message
        say  "PAUSED", 6, middle=5
        mov  r0, #0
        st   [message_timer], r0
        mov  r0, #STATE_PAUSE
        st   [state], r0
        ret

run_pause:
        ld   r0, [PORT1_PRESSED_HI]
        test r0, #PAD_HI_START
        jne  @resume
        ret
@resume:
        call clear_message
        call place_board
        call draw_queue
        mov  r0, #STATE_PLAY
        st   [state], r0
        jmp  draw_falling

STONE_FRAMES = ROWS * 2               ; how long the board takes to turn to stone
END_FRAMES   = 100                    ; and how long it stays

start_over:
        call silence_music
        mov  r0, #0
        st   [music_on], r0
        play_jingle sad_notes
        mov  r0, #STONE_FRAMES + END_FRAMES
        st   [timer], r0
        mov  r0, #STATE_OVER
        st   [state], r0
        ret

run_over:
        call count_down
        jeq  @end
        ld   r0, [timer]
        cmp  r0, #END_FRAMES
        jeq  @say
        jltu @wait
        sub  r0, #END_FRAMES          ; two frames for each row, from the floor up
        shr  r0, #1
        jmp  turn_to_stone
@say:   call clear_message
        say  "GAME", 6, middle=5
        say  "OVER", 7, middle=5
        mov  r0, #0
        st   [message_timer], r0
        ret
@wait:  cmp  r0, #END_FRAMES - 30
        jgeu @done
        call pressed_start
        jne  @end
@done:  ret
@end:   call keep_score
        call show_scores
        ld   r0, [new_rank]
        test r0, r0
        jeq  @done
        play_jingle best_notes
        ret

; In: r0 = row.
turn_to_stone:
        cmp  r0, #ROWS
        jgeu @done
        mov  r1, r0
        mov  r0, #0
        call find_cell
        mov  r2, #COLUMNS
@cell:  ld   r3, [w0]
        test r3, r3
        jeq  @next
        and  r3, #LINKS
        or   r3, #STONE
        st   [w0], r3
@next:  addw w0, #1
        sub  r2, #1
        jne  @cell
        mov  r0, #1
        st   [redraw], r0
@done:  ret

; ---- Drawing jelly

; The square is solid where its cells meet, so its corners have pictures of their own.
square_images: .byte 0, 1, 2, 16, 4, 5, 17, 7, 8, 19, 10, 11, 18, 13, 14, 15

; Choose a sprite's picture and color.
; In: r0 = a cell of the board, w1 = first image of the set, w3 = the sprite.
put_jelly:
        pushw w2
        mov  r4, r0
        and  r4, #15
        mov  r5, r4
        shl  r5, #4
        add  r5, #JELLY_COLORS - 16
        st   [w3+SPRITE_COLOR], r5
        shr  r0, #4
        cmp  r4, #SQUARE
        jne  @image
        ext  w2, r0
        addw w2, #square_images
        ld   r0, [w2]
@image: mov  r4, #64
        mul  w0, r0, r4
        addw w0, w1
        stw  [w3+SPRITE_IMAGE], w0
        popw w2
        ret

; Draw the 4 cells of a piece, or 3 and an empty sprite.
; In: r0 = piece, r1 = turn, w1 = its first sprite. In work RAM: draw_x and draw_y, where its
; box is, in pixels; draw_size, pixels from one cell to the next; draw_images, a set of images.
draw_shape:
        pushw w2
        pushw w3
        movw w3, w1
        st   [draw_piece], r0
        call find_shape
        movw w2, w0
        mov  r0, #4
        st   [draw_count], r0
@cell:  ld   r0, [w2]
        test r0, r0
        jeq  @set
        mov  r1, r0
        and  r1, #3
        ld   r2, [draw_size]
        mul  w1, r1, r2
        ld   r1, [draw_x]
        add  r2, r1
        st   [w3+SPRITE_X], r2
        mov  r1, r0
        shr  r1, #2
        and  r1, #3
        ld   r2, [draw_size]
        mul  w1, r1, r2
        ld   r1, [draw_y]
        add  r2, r1
        st   [w3+SPRITE_Y], r2
        and  r0, #LINKS
        ld   r1, [draw_piece]
        or   r0, r1
        ldw  w1, [draw_images]
        call put_jelly
        mov  r0, #JELLY_ON
@set:   st   [w3+SPRITE_ATTR], r0
        addw w2, #1
        addw w3, #8
        ld   r0, [draw_count]
        sub  r0, #1
        st   [draw_count], r0
        jne  @cell
        popw w3
        popw w2
        ret

; Draw the falling piece, and where it would land.
draw_falling:
        ld   r0, [piece_x]
        mov  r1, #CELL
        mul  w0, r0, r1
        add  r0, #BOARD_X
        st   [draw_x], r0
        mov  r0, #CELL
        st   [draw_size], r0

        movw w0, #GHOST_IMAGES
        stw  [draw_images], w0
        ld   r0, [ghost_y]
        movw w1, #GHOST_SPRITES
        call @draw
        movw w0, #JELLY_IMAGES
        stw  [draw_images], w0
        ld   r0, [piece_y]
        movw w1, #PIECE_SPRITES
@draw:  sub  r0, #HIDDEN_ROWS         ; r0 = its row
        push r2
        mov  r2, #CELL
        mul  w0, r0, r2
        pop  r2
        st   [draw_y], r0
        ld   r0, [piece]
        ld   r1, [turn]
        jmp  draw_shape

; Draw the next pieces and the held one.
draw_queue:
        pushw w2
        mov  r0, #SMALL_CELL
        st   [draw_size], r0
        movw w0, #SMALL_IMAGES
        stw  [draw_images], w0
        ld   r0, [queue]
        mov  r1, #QUEUE_Y
        movw w1, #QUEUE_SPRITES
        call @draw
        ld   r0, [queue + 1]
        mov  r1, #QUEUE_Y + QUEUE_STEP
        movw w1, #QUEUE_SPRITES + 4 * 8
        call @draw
        ld   r0, [queue + 2]
        mov  r1, #QUEUE_Y + 2 * QUEUE_STEP
        movw w1, #QUEUE_SPRITES + 8 * 8
        call @draw
        ld   r0, [held]
        test r0, r0
        jeq  @done
        mov  r1, #HOLD_Y
        movw w1, #HOLD_SPRITES
        call @draw
@done:  popw w2
        ret

; In: r0 = piece, r1 = top of its place, w1 = its first sprite.
@draw:  pushw w2
        movw w2, w0                   ; r4 = piece, r5 = top
        call find_places
        push r3
        ld   r3, [w0+1]
        st   [draw_x], r3
        ld   r3, [w0+2]
        add  r5, r3
        st   [draw_y], r5
        pop  r3
        mov  r0, r4
        mov  r1, #0
        popw w2
        jmp  draw_shape

SQUASH_FRAMES = 8

; Draw the board if it has changed, then squash the piece that has just landed.
draw_board:
        ld   r0, [state]
        cmp  r0, #STATE_PLAY
        jltu @hidden
        cmp  r0, #STATE_PAUSE
        jeq  @hidden
        ld   r0, [redraw]
        test r0, r0
        jeq  squash_landed
        mov  r0, #0
        st   [redraw], r0
        pushw w2
        pushw w3
        movw w2, #board + HIDDEN_ROWS * COLUMNS
        movw w3, #BOARD_SPRITES
        mov  r0, #HIDDEN_ROWS
        st   [draw_row], r0

@row:   ext  w1, r0
        movw w0, w1
        addw w0, #full
        ld   r0, [w0]
        st   [draw_full], r0
        addw w1, #row_drop
        ld   r0, [w1]
        test r0, r0
        jeq  @landed
        sub  r0, #2                   ; still falling
        jgeu @falling
        mov  r0, #0
@falling:
        st   [w1], r0
        mov  r1, #1
        st   [redraw], r1
@landed:
        mov  r2, r0
        ld   r0, [draw_row]
        sub  r0, #HIDDEN_ROWS
        mov  r1, #CELL
        mul  w0, r0, r1
        sub  r0, r2
        st   [draw_y], r0
        mov  r0, #0
        st   [draw_column], r0

@cell:  ld   r0, [w2]
        test r0, r0
        jeq  @set
        ld   r1, [draw_y]
        st   [w3+SPRITE_Y], r1
        movw w1, #JELLY_IMAGES
        call put_jelly
        ld   r0, [draw_full]
        test r0, r0
        jne  @burst
@on:    mov  r0, #JELLY_ON
@set:   st   [w3+SPRITE_ATTR], r0
        addw w3, #8
        addw w2, #1
        ld   r0, [draw_column]
        add  r0, #1
        st   [draw_column], r0
        cmp  r0, #COLUMNS
        jne  @cell
        ld   r0, [draw_row]
        add  r0, #1
        st   [draw_row], r0
        cmp  r0, #ROWS
        jne  @row
        popw w3
        popw w2
        jmp  squash_landed
@hidden:
        ret

; Each column of a full row starts to burst a frame after the one to its left.
@burst: mov  r0, #BURST_FRAMES
        ld   r1, [timer]
        sub  r0, r1
        ld   r1, [draw_column]
        sub  r0, r1
        jltu @on                      ; not yet
        shr  r0, #2                   ; a new picture every 4 frames
        cmp  r0, #count(burst)
        jgeu @gone
        mov  r1, #64
        mul  w0, r0, r1
        addw w0, #BURST_IMAGES
        stw  [w3+SPRITE_IMAGE], w0
        jmp  @on
@gone:  mov  r0, #0
        jmp  @set

; For a moment, flatten the piece that has just landed: a flat top, and higher cells sit lower.
squash_landed:
        ld   r0, [squash]
        test r0, r0
        jne  @squash
        ret
@squash:
        sub  r0, #1
        st   [squash], r0
        jne  @flat
        mov  r0, #1                   ; back to normal
        st   [redraw], r0
        ret
@flat:  pushw w2
        pushw w3
        ldw  w0, [landed]
        call find_shape
        movw w2, w0
        mov  r0, #0                   ; find the lowest row of the piece
        mov  r3, #4
@low:   ld   r1, [w2]
        shr  r1, #2
        and  r1, #3
        cmp  r1, r0
        jleu @not_lower
        mov  r0, r1
@not_lower:
        addw w2, #1
        sub  r3, #1
        jne  @low
        st   [draw_row], r0
        subw w2, #4
        mov  r0, #4
        st   [draw_count], r0
@cell:  ld   r2, [w2]
        test r2, r2
        jeq  @next
        mov  r0, r2
        and  r0, #3
        ld   r1, [landed + 2]
        add  r0, r1
        shr  r2, #2
        and  r2, #3
        ld   r1, [landed + 3]
        add  r1, r2
        sub  r1, #HIDDEN_ROWS
        jltu @next                    ; above the screen
        call find_cell
        subw w0, #board               ; w0 = which sprite
        shlw w0, #3
        addw w0, #BOARD_SPRITES
        movw w3, w0
        ld   r0, [draw_row]           ; one pixel lower for each row above the lowest
        sub  r0, r2
        ld   r1, [landed + 3]
        add  r2, r1
        sub  r2, #HIDDEN_ROWS
        mov  r1, #CELL
        mul  w1, r2, r1
        add  r2, r0
        st   [w3+SPRITE_Y], r2
        ld   r0, [w2]
        and  r0, #LINKS
        ld   r1, [landed]
        or   r0, r1
        movw w1, #FLAT_IMAGES
        call put_jelly
@next:  addw w2, #1
        ld   r0, [draw_count]
        sub  r0, #1
        st   [draw_count], r0
        jne  @cell
        popw w3
        popw w2
        ret

; ---- The slime that watches

POSE_CALM   = 0                       ; the order of the `slime` images
POSE_BLINK  = 1
POSE_FLAT   = 2
POSE_TALL   = 3
POSE_WORRY  = 4
POSE_PANIC  = 5
POSE_DAZED  = 6
WORRY_ROWS  = 9                       ; how high the stack is when it worries
PANIC_ROWS  = 13                      ; and when it panics, and the music hurries

; Pixels off the ground during a jump.
jump:   .byte 0, 0, 3, 6, 8, 10, 11, 12, 12, 11, 10, 8, 6, 3, 0, 0

draw_slime:
        ld   r0, [state]
        test r0, r0
        jne  @show
        ret                           ; it is not on the title
@show:  pushw w2
        pushw w3
        mov  r6, #SLIME_X
        mov  r7, #SLIME_Y
        cmp  r0, #STATE_SCORES
        jne  @side
        mov  r6, #64 - 16
@side:  mov  r5, #POSE_DAZED
        cmp  r0, #STATE_OVER
        jeq  @posed
        mov  r5, #POSE_BLINK          ; asleep
        cmp  r0, #STATE_PAUSE
        jeq  @posed

        ld   r0, [cheer]
        test r0, r0
        jeq  @watch
        sub  r0, #1
        st   [cheer], r0
        ld   r0, [FRAME]
        shr  r0, #1
        and  r0, #15
        ext  w0, r0
        addw w0, #jump
        ld   r0, [w0]
        sub  r7, r0
        mov  r5, #POSE_FLAT
        test r0, r0
        jeq  @posed
        mov  r5, #POSE_TALL
        jmp  @posed

@watch: ld   r0, [stack]
        cmp  r0, #PANIC_ROWS
        jltu @worry
        mov  r5, #POSE_PANIC
        ld   r0, [FRAME]              ; it trembles
        shr  r0, #2
        and  r0, #1
        add  r6, r0
        jmp  @posed
@worry: mov  r5, #POSE_WORRY
        cmp  r0, #WORRY_ROWS
        jgeu @posed
        mov  r5, #POSE_FLAT           ; it feels each piece land
        ld   r0, [squash]
        cmp  r0, #3
        jgtu @posed
        mov  r5, #POSE_BLINK
        ld   r0, [FRAME]
        and  r0, #127
        cmp  r0, #6
        jltu @posed
        mov  r5, #POSE_CALM

@posed: shl  r5, #1
        mov  r4, #0                   ; w2 = pose x 512
        addw w2, #SLIME_IMAGES
        stw  [SLIME_SPRITES + SPRITE_IMAGE], w2
        addw w2, #256
        stw  [SLIME_SPRITES + 8 + SPRITE_IMAGE], w2
        st   [SLIME_SPRITES + SPRITE_X], r6
        add  r6, #16
        st   [SLIME_SPRITES + 8 + SPRITE_X], r6
        st   [SLIME_SPRITES + SPRITE_Y], r7
        st   [SLIME_SPRITES + 8 + SPRITE_Y], r7
        mov  r0, #SPRITE_ON | SPRITE_16X16 | SPRITE_LAYER2
        st   [SLIME_SPRITES + SPRITE_ATTR], r0
        st   [SLIME_SPRITES + 8 + SPRITE_ATTR], r0
        popw w3
        popw w2
        ret

; ---- Text

; In: w0 = text ending in 0, w1 = place in the map, w2 = color.
print:  pushw w2
@next:  ld   r4, [w0]                 ; a tile number is the letter's ASCII code
        test r4, r4
        jeq  @done
        cmp  r4, #' '
        jeq  @space
        stw  [w1], w2
@space: addw w0, #1
        addw w1, #2
        jmp  @next
@done:  popw w2
        ret

; Write a number without leading zeros. In: w0 = number, w1 = place in the map of its last digit.
print_number:
        pushw w2
        pushw w3
        movw w2, w1
        mov  r3, #10
        mov  r7, #0
@digit: mod  r6, w0, r3
        div  w0, w0, r3
        add  r6, #'0'
        stw  [w2], w3
        subw w2, #2
        cmpw w0, #0
        jne  @digit
        popw w3
        popw w2
        ret

; Write a score. In: w0 = its digits, w1 = place in the map.
print_digits:
        pushw w2
        pushw w3
        mov  r5, #0
        mov  r6, #DIGITS
@digit: ld   r4, [w0]
        add  r4, #'0'
        stw  [w1], w2
        addw w0, #1
        addw w1, #2
        sub  r6, #1
        jne  @digit
        popw w3
        popw w2
        ret

draw_score:
        movw w0, #score
        movw w1, #text_map + 10 * 2
        jmp  print_digits

draw_level:
        ld   r0, [level]
        ext  w0, r0
        movw w1, #text_map + 1 * 64 + 15 * 2
        jmp  print_number

draw_rows:
        ldw  w0, [rows]
        movw w1, #text_map + 2 * 64 + 15 * 2
        jmp  print_number

; In: w0 = points, up to 65,000.
add_score:
        pushw w2
        pushw w3
        movw w2, w0                   ; w2 = points still to add, counted in this digit's units
        movw w3, #score + DIGITS - 1
        mov  r2, #10
        mov  r3, #DIGITS
@digit: ld   r0, [w3]
        ext  w0, r0
        addw w2, w0
        mod  r0, w2, r2
        st   [w3], r0
        div  w2, w2, r2
        subw w3, #1
        sub  r3, #1
        jne  @digit
        cmpw w2, #0
        jeq  @done
        fill_bytes 9, DIGITS, to=ram(score) ; as high as it goes
@done:  popw w3
        popw w2
        jmp  draw_score

clear_message:
        fill_words 0, 8, to=ram(text_map + 6 * 64 + 1 * 2)
        fill_words 0, 8, to=ram(text_map + 7 * 64 + 1 * 2)
        ret

end_message:
        ld   r0, [message_timer]
        test r0, r0
        jeq  @done
        sub  r0, #1
        st   [message_timer], r0
        jeq  clear_message
@done:  ret

; ---- Sound effects
;
; Channel 3 slides for moves and landings, and channel 4 plays jingles.

; Pairs of a MIDI note and its length in frames. 0 ends them.
one_row:    .byte 72, 4, 79, 10, 0
two_rows:   .byte 72, 4, 76, 4, 79, 10, 0
three_rows: .byte 72, 4, 76, 4, 79, 4, 84, 12, 0
four_rows:  .byte 72, 4, 76, 4, 79, 4, 84, 6, 79, 4, 84, 4, 88, 4, 91, 20, 0
best_notes: .byte 72, 7, 72, 7, 77, 7, 81, 14, 77, 7, 81, 7, 84, 28, 0
sad_notes:  .byte 67, 10, 66, 10, 65, 10, 64, 10, 63, 30, 0

play_sounds:
        ld   r0, [slide_timer]
        test r0, r0
        jeq  @jingle
        sub  r0, #1
        st   [slide_timer], r0
        ldw  w0, [SYNTH3_PITCH]
        ldw  w1, [slide]
        addw w0, w1
        stw  [SYNTH3_PITCH], w0
@jingle:
        ldw  w1, [jingle]
        cmpw w1, #0
        jeq  @done
        ld   r0, [jingle_timer]
        test r0, r0
        jne  @wait
        ld   r1, [w1]
        test r1, r1
        jeq  @end
        mov  r0, #0
        stw  [SYNTH4_PITCH], w0
        mov  r0, #1
        st   [SYNTH4_GATE], r0
        ld   r0, [w1+1]
        addw w1, #2
        stw  [jingle], w1
@wait:  sub  r0, #1
        st   [jingle_timer], r0
@done:  ret
@end:   movw w1, #0
        stw  [jingle], w1
        ret

; ---- Music
;
; Each voice plays a list of patterns and then starts over. A pattern is pairs of a MIDI note, or
; 0 for silence, and its length in steps, of which a bar has 16. A length of 0 ends the pattern.

STEP_FRAMES  = 7
QUICK_STEP   = 5                      ; when the stack is high
VOICES       = 4

VOICE_CHANNEL = 0                     ; fields of each voice in work RAM
VOICE_START   = 2                     ; its list of patterns
VOICE_NEXT    = 4                     ; place in that list
VOICE_NOTE    = 6                     ; place in the pattern
VOICE_TIMER   = 8                     ; steps until the next note
VOICE_SIZE    = 9

voice_table:
        .word SYNTH0, melody
        .word SYNTH1, chords
        .word SYNTH2, bass
        .word SYNTH5, drums

start_music:
        pushw w2
        movw w0, #voice_table
        movw w1, #voices
@voice: ldw  w2, [w0]
        stw  [w1+VOICE_CHANNEL], w2
        ldw  w2, [w0+2]
        stw  [w1+VOICE_START], w2
        stw  [w1+VOICE_NEXT], w2
        movw w2, #silent_step
        stw  [w1+VOICE_NOTE], w2
        mov  r4, #1
        st   [w1+VOICE_TIMER], r4
        addw w0, #4
        addw w1, #VOICE_SIZE
        cmpw w1, #voices + VOICES * VOICE_SIZE
        jne  @voice
        mov  r0, #1
        st   [step_timer], r0
        st   [music_on], r0
        popw w2
        ret

silence_music:
        mov  r0, #0
        st   [SYNTH0_GATE], r0
        st   [SYNTH1_GATE], r0
        st   [SYNTH2_GATE], r0
        st   [SYNTH5_GATE], r0
        ret

; Turn the music off or back on, and remember which.
switch_music:
        ld   r0, [save + save_muted]
        xor  r0, #1
        st   [save + save_muted], r0
        push r0
        save_write from=ram(save), count=SAVE_SIZE, to=save(0)
        call silence_music
        pop  r0
        test r0, r0
        jne  @muted
        announce "MUSIC"
        ret
@muted: announce "MUTED"
        ret

play_music:
        ld   r0, [state]
        cmp  r0, #STATE_PAUSE
        jeq  @done
        ld   r0, [music_on]
        test r0, r0
        jeq  @done
        ld   r0, [save + save_muted]
        test r0, r0
        jne  @done
        ld   r0, [step_timer]
        sub  r0, #1
        st   [step_timer], r0
        jne  @done
        mov  r0, #STEP_FRAMES
        ld   r1, [stack]
        cmp  r1, #PANIC_ROWS
        jltu @tempo
        mov  r0, #QUICK_STEP
@tempo: st   [step_timer], r0
        pushw w2
        movw w2, #voices
@voice: call step_voice
        addw w2, #VOICE_SIZE
        cmpw w2, #voices + VOICES * VOICE_SIZE
        jne  @voice
        popw w2
@done:  ret

; Move a voice on by one step. In: w2 = the voice.
step_voice:
        ld   r0, [w2+VOICE_TIMER]
        sub  r0, #1
        st   [w2+VOICE_TIMER], r0
        jeq  @next
        ret
@next:  ldw  w1, [w2+VOICE_NOTE]
@note:  ld   r0, [w1+1]
        test r0, r0
        jeq  @pattern
        st   [w2+VOICE_TIMER], r0
        ld   r1, [w1]
        addw w1, #2
        stw  [w2+VOICE_NOTE], w1
        ldw  w1, [w2+VOICE_CHANNEL]
        mov  r0, #0
        test r1, r1
        jeq  @gate
        stw  [w1+SYNTH_PITCH], w0
        mov  r0, #1
@gate:  st   [w1+SYNTH_GATE], r0
        ret
@pattern:
        ldw  w0, [w2+VOICE_NEXT]
        ldw  w1, [w0]
        cmpw w1, #0
        jne  @found
        ldw  w0, [w2+VOICE_START]
        ldw  w1, [w0]
@found: addw w0, #2
        stw  [w2+VOICE_NEXT], w0
        jmp  @note

; The tune is 16 bars in G minor.
melody:     .word tune_1, tune_2, tune_3, tune_4, tune_1, tune_5, tune_6, tune_7
            .word tune_8, tune_9, tune_10, tune_11, tune_12, tune_13, tune_14, tune_15, 0
chords:     .word chord_gm, chord_f, chord_eb, chord_d, chord_gm, chord_f, chord_cm, chord_gm
            .word chord_bb, chord_f, chord_gm, chord_eb, chord_cm, chord_gm, chord_d, chord_gm, 0
bass:       .word bass_gm, bass_f, bass_eb, bass_d, bass_gm, bass_f, bass_cm, bass_gm
            .word bass_bb, bass_f, bass_gm, bass_eb, bass_cm, bass_gm, bass_d, bass_gm, 0
drums:      .word drum_bar, 0

silent_step:.byte 0, 0

tune_1:     .byte 67, 3,  70, 3,  74, 2,  72, 2,  70, 2,  69, 2,  67, 2,  0, 0
tune_2:     .byte 69, 3,  72, 3,  77, 2,  75, 2,  72, 2,  69, 4,  0, 0
tune_3:     .byte 70, 3,  67, 3,  70, 2,  75, 3,  74, 3,  72, 2,  0, 0
tune_4:     .byte 74, 4,  0, 2,  66, 2,  69, 2,  72, 2,  70, 2,  69, 2,  0, 0
tune_5:     .byte 69, 3,  72, 3,  77, 2,  79, 2,  77, 2,  72, 4,  0, 0
tune_6:     .byte 75, 3,  74, 3,  72, 2,  70, 3,  72, 3,  74, 2,  0, 0
tune_7:     .byte 69, 2,  66, 2,  67, 8,  0, 4,  0, 0
tune_8:     .byte 74, 3,  70, 1,  77, 4,  74, 2,  77, 2,  74, 4,  0, 0
tune_9:     .byte 72, 3,  69, 1,  77, 4,  72, 2,  74, 2,  75, 4,  0, 0
tune_10:    .byte 74, 3,  67, 1,  70, 4,  67, 2,  70, 2,  74, 4,  0, 0
tune_11:    .byte 75, 3,  74, 3,  70, 2,  67, 8,  0, 0
tune_12:    .byte 72, 3,  75, 3,  79, 2,  77, 2,  75, 2,  74, 4,  0, 0
tune_13:    .byte 70, 3,  74, 3,  79, 2,  74, 2,  70, 2,  67, 4,  0, 0
tune_14:    .byte 69, 2,  72, 2,  75, 2,  72, 2,  74, 2,  72, 2,  69, 2,  66, 2,  0, 0
tune_15:    .byte 67, 6,  0, 2,  74, 2,  75, 2,  76, 2,  78, 2,  0, 0

chord_gm:   .byte 55, 2,  58, 2,  62, 2,  58, 2,  55, 2,  58, 2,  62, 2,  58, 2,  0, 0
chord_f:    .byte 53, 2,  57, 2,  60, 2,  57, 2,  53, 2,  57, 2,  60, 2,  57, 2,  0, 0
chord_eb:   .byte 55, 2,  58, 2,  63, 2,  58, 2,  55, 2,  58, 2,  63, 2,  58, 2,  0, 0
chord_d:    .byte 54, 2,  57, 2,  60, 2,  57, 2,  54, 2,  57, 2,  60, 2,  57, 2,  0, 0
chord_bb:   .byte 53, 2,  58, 2,  62, 2,  58, 2,  53, 2,  58, 2,  62, 2,  58, 2,  0, 0
chord_cm:   .byte 55, 2,  60, 2,  63, 2,  60, 2,  55, 2,  60, 2,  63, 2,  60, 2,  0, 0

bass_gm:    .byte 43, 3,  43, 1,  55, 2,  43, 2,  43, 2,  55, 2,  43, 2,  55, 2,  0, 0
bass_f:     .byte 41, 3,  41, 1,  53, 2,  41, 2,  41, 2,  53, 2,  41, 2,  53, 2,  0, 0
bass_eb:    .byte 39, 3,  39, 1,  51, 2,  39, 2,  39, 2,  51, 2,  39, 2,  51, 2,  0, 0
bass_d:     .byte 38, 3,  38, 1,  50, 2,  38, 2,  38, 2,  50, 2,  38, 2,  50, 2,  0, 0
bass_bb:    .byte 34, 3,  34, 1,  46, 2,  34, 2,  34, 2,  46, 2,  34, 2,  46, 2,  0, 0
bass_cm:    .byte 36, 3,  36, 1,  48, 2,  36, 2,  36, 2,  48, 2,  36, 2,  48, 2,  0, 0

drum_bar:   .byte 120, 2,  124, 2,  92, 2,  124, 2,  120, 2,  124, 1,  124, 1,  92, 2,  124, 2,  0, 0

; ---- Colors and pictures

; Five for each piece: shine, body, shade, edge and the line around where it would land.
        .asset jelly_colors, palette
        .byte 203, 241, 237, 0, 70, 205, 190, 0, 56, 150, 154, 0, 36, 81, 100, 0, 48, 120, 122, 0 ; long
        .byte 230, 213, 249, 0, 165, 105, 235, 0, 124, 78, 186, 0, 72, 43, 117, 0, 100, 65, 147, 0 ; square
        .byte 254, 214, 233, 0, 250, 110, 175, 0, 186, 82, 143, 0, 104, 45, 94, 0, 146, 68, 114, 0 ; tee
        .byte 206, 224, 254, 0, 80, 145, 250, 0, 63, 107, 197, 0, 40, 58, 123, 0, 53, 87, 156, 0 ; right step
        .byte 252, 242, 203, 0, 245, 210, 70, 0, 182, 154, 67, 0, 102, 83, 54, 0, 144, 123, 56, 0 ; left step
        .byte 210, 240, 207, 0, 95, 200, 85, 0, 74, 147, 78, 0, 45, 79, 60, 0, 61, 117, 65, 0 ; left hook
        .byte 251, 206, 207, 0, 240, 80, 85, 0, 178, 60, 78, 0, 100, 34, 60, 0, 141, 51, 65, 0 ; right hook
        .byte 231, 244, 254, 0, 170, 215, 250, 0, 128, 158, 197, 0, 74, 85, 123, 0, 102, 125, 156, 0 ; short
        .byte 254, 226, 200, 0, 250, 150, 60, 0, 186, 111, 60, 0, 104, 60, 51, 0, 146, 90, 51, 0 ; corner
        .byte 217, 217, 223, 0, 120, 118, 140, 0, 92, 88, 118, 0, 55, 48, 81, 0, 75, 72, 95, 0 ; stone
        .endasset

; Entries 1 to 13: two for the background; the wall, from light to dark; the board's two columns;
; boxes; then the slime's shine, body, edge and shade, and its sweat.
        .asset scene, palette
        .byte 22, 26, 44, 0, 30, 36, 58, 0
        .byte 150, 190, 160, 0, 92, 138, 112, 0, 48, 84, 72, 0
        .byte 14, 14, 28, 0, 20, 20, 38, 0
        .byte 16, 20, 34, 0
        .byte 190, 245, 160, 0, 105, 210, 95, 0, 50, 150, 75, 0, 35, 110, 65, 0, 120, 200, 255, 0
        .endasset

; Yellow and gray text, each with its shadow.
        .asset text_colors, palette
        .byte 255, 225, 90, 0, 60, 30, 20, 0
        .byte 150, 165, 190, 0, 10, 12, 24, 0
        .endasset

; The background, the wall, the floor, their corner, a box's corner, top, side and middle, and an arrow.
        .asset frame_tiles, tiles
        .art ".=0 1=1 2=2 3=3 4=4 5=5 8=8 w=15 s=16"
        "1111111134445...........34445.....444444444444444888888888888888..w....."
        "1112111134445...........34445....4888888888888884888888888888888..ww...."
        "1122211134445...........34445...48888888888888884888888888888888..wwws.."
        "1222221134445...........34445...48888888888888884888888888888888..wwwws."
        "1122211134445...........34445...48888888888888884888888888888888..wwwss."
        "1112111134445...........34445...48888888888888884888888888888888..wwss.."
        "1111111134445...333333333444333348888888888888884888888888888888..wss..."
        "1111111134445...555555554555555548888888888888884888888888888888...s...."
        .endasset

; The walls and floor, and boxes for the next pieces and the held one.
        .asset frame_map, tilemap, width=16, height=16
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word 0, 0, 0, 0, 0, 0
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word 0, 0, 0, 0, 0, 0
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word 0, 0, 0, 0, 0, 0
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word 0, 0, 0, 0, 0, 0
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word BOX_CORNER, BOX_TOP, BOX_TOP, BOX_TOP, BOX_TOP, BOX_CORNER | FLIP_X
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word BOX_SIDE, BOX_FILL, BOX_FILL, BOX_FILL, BOX_FILL, BOX_SIDE | FLIP_X
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word BOX_SIDE, BOX_FILL, BOX_FILL, BOX_FILL, BOX_FILL, BOX_SIDE | FLIP_X
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word BOX_SIDE, BOX_FILL, BOX_FILL, BOX_FILL, BOX_FILL, BOX_SIDE | FLIP_X
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word BOX_CORNER | FLIP_Y, BOX_TOP | FLIP_Y, BOX_TOP | FLIP_Y, BOX_TOP | FLIP_Y, BOX_TOP | FLIP_Y, BOX_CORNER | FLIP_X | FLIP_Y
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word 0, 0, 0, 0, 0, 0
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word BOX_CORNER, BOX_TOP, BOX_TOP, BOX_TOP, BOX_TOP, BOX_CORNER | FLIP_X
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word BOX_CORNER | FLIP_Y, BOX_TOP | FLIP_Y, BOX_TOP | FLIP_Y, BOX_TOP | FLIP_Y, BOX_TOP | FLIP_Y, BOX_CORNER | FLIP_X | FLIP_Y
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word 0, 0, 0, 0, 0, 0
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word 0, 0, 0, 0, 0, 0
        .word WALL_TILE, 0, 0, 0, 0, 0, 0, 0, 0, WALL_TILE | FLIP_X
        .word 0, 0, 0, 0, 0, 0
        .word CORNER_TILE, FLOOR_TILE, FLOOR_TILE, FLOOR_TILE, FLOOR_TILE, FLOOR_TILE, FLOOR_TILE, FLOOR_TILE, FLOOR_TILE, CORNER_TILE | FLIP_X
        .word 0, 0, 0, 0, 0, 0
        .endasset

; One row of pixels behind the board, with every second column lighter.
        .asset board_row, data
        .byte 6, 6, 6, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7, 7
        .byte 6, 6, 6, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7, 7
        .byte 6, 6, 6, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7, 7
        .byte 6, 6, 6, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7, 7
        .byte 6, 6, 6, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7, 7
        .endasset

; A cell of jelly for each combination of links, in the order of their bits, then the 4 corners of
; a square. Four sets: normal, flat, only the outline, and small.
        .asset jelly, sprites, size=8
        .art ".=0 1=1 2=2 3=3 4=4 5=5"
        ".44444..4222224..444444.4222224..44444..4222224..444444.4222224.444444..4222224."
        "4112224.4222224.4112222.4222222.4112224.4222224.4112222.4222222.2222224.2222224."
        "4122224.4222224.4122222.4222222.4122224.4222224.4122222.4222222.2222224.2222224."
        "4222224.4222224.4222222.4222222.4222224.4222224.4222222.4222222.2222224.2222224."
        "4222224.4222224.4222222.4222222.4222224.4222224.4222222.4222222.2222224.2222224."
        "4333334.4333334.4333333.4333333.4222224.4222224.4222222.4222222.3333334.3333334."
        ".44444...44444...444444..444444.4222224.4222224.4222224.4222224.444444..444444.."
        "................................................................................"
        "4444444.4222224.444444..4222224.4444444.4222224.4222222..444444.444444..2222224."
        "2222222.2222222.2222224.2222224.2222222.2222222.4222222.4112222.2222224.2222224."
        "2222222.2222222.2222224.2222224.2222222.2222222.4222222.4122222.2222224.2222224."
        "2222222.2222222.2222224.2222224.2222222.2222222.4222222.4222222.2222224.2222224."
        "2222222.2222222.2222224.2222224.2222222.2222222.4222222.4222222.2222224.2222224."
        "3333333.3333333.2222224.2222224.2222222.2222222.4333333.4222222.2222224.3333334."
        "4444444.4444444.4222224.4222224.4222224.4222224..444444.4222222.2222224.444444.."
        "................................................................................"
        "........4222224.........4222224.........4222224.........4222224.........4222224."
        "........4222224.........4222222.........4222224.........4222222.........2222224."
        ".44444..4222224..444444.4222222..44444..4222224..444444.4222222.444444..2222224."
        "4112224.4222224.4112222.4222222.4112224.4222224.4112222.4222222.2222224.2222224."
        "4122224.4222224.4122222.4222222.4122224.4222224.4122222.4222222.2222224.2222224."
        "4333334.4333334.4333333.4333333.4222224.4222224.4222222.4222222.3333334.3333334."
        ".44444...44444...444444..444444.4222224.4222224.4222224.4222224.444444..444444.."
        "................................................................................"
        "........4222224.........4222224.........4222224.4222222.................2222224."
        "........2222222.........2222224.........2222222.4222222.................2222224."
        "4444444.2222222.444444..2222224.4444444.2222222.4222222..444444.444444..2222224."
        "2222222.2222222.2222224.2222224.2222222.2222222.4222222.4112222.2222224.2222224."
        "2222222.2222222.2222224.2222224.2222222.2222222.4222222.4122222.2222224.2222224."
        "3333333.3333333.2222224.2222224.2222222.2222222.4333333.4222222.2222224.3333334."
        "4444444.4444444.4222224.4222224.4222224.4222224..444444.4222222.2222224.444444.."
        "................................................................................"
        ".55555..5.....5..555555.5.....5..55555..5.....5..555555.5.....5.555555..5.....5."
        "5.....5.5.....5.5.......5.......5.....5.5.....5.5.......5.............5.......5."
        "5.....5.5.....5.5.......5.......5.....5.5.....5.5.......5.............5.......5."
        "5.....5.5.....5.5.......5.......5.....5.5.....5.5.......5.............5.......5."
        "5.....5.5.....5.5.......5.......5.....5.5.....5.5.......5.............5.......5."
        "5.....5.5.....5.5.......5.......5.....5.5.....5.5.......5.............5.......5."
        ".55555...55555...555555..555555.5.....5.5.....5.5.....5.5.....5.555555..555555.."
        "................................................................................"
        "5555555.5.....5.555555..5.....5.5555555.5.....5.5........555555.555555........5."
        "......................5.......5.................5.......5.............5.......5."
        "......................5.......5.................5.......5.............5.......5."
        "......................5.......5.................5.......5.............5.......5."
        "......................5.......5.................5.......5.............5.......5."
        "......................5.......5.................5.......5.............5.......5."
        "5555555.5555555.5.....5.5.....5.5.....5.5.....5..555555.5.............5.555555.."
        "................................................................................"
        ".444....42224....4444...42224....444....42224....4444...42224...4444....42224..."
        "41224...42224...41222...42222...41224...42224...41222...42222...22224...22224..."
        "42224...42224...42222...42222...42224...42224...42222...42222...22224...22224..."
        "43334...43334...43333...43333...42224...42224...42222...42222...33334...33334..."
        ".444.....444.....4444....4444...42224...42224...42224...42224...4444....4444...."
        "................................................................................"
        "................................................................................"
        "................................................................................"
        "44444...42224...4444....42224...44444...42224...42222....4444...4444....22224..."
        "22222...22222...22224...22224...22222...22222...42222...41222...22224...22224..."
        "22222...22222...22224...22224...22222...22222...42222...42222...22224...22224..."
        "33333...33333...22224...22224...22222...22222...43333...42222...22224...33334..."
        "44444...44444...42224...42224...42224...42224....4444...42222...22224...4444...."
        "................................................................................"
        "................................................................................"
        "................................................................................"
        .endasset

; Four pictures of a cell that bursts.
        .asset burst, sprites, size=8
        .art ".=0 1=1 2=2"
        "..1111..1..11..12..1...21......1"
        ".111111..122221................."
        "11111111.222222...122..........."
        "11111111122222211.222..1...1...."
        "11111111.222222...22............"
        ".111111..222222.......1........."
        "..1111..1..22..1.1.....21.....2."
        "................2..2............"
        .endasset

; Each pose is a left and a right half: calm, asleep, flat, tall, worried, in a panic and dazed.
        .asset slime, sprites, size=16
        .art ".=0 l=9 g=10 e=11 d=12 b=13 w=15 k=16"
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        ".........eeeeeeeeeeeeee........."
        ".......eeggggggggggggggee......."
        ".....eegllgggggggggggggggee....."
        ".....egllggggggggggggggggge....."
        "....eggggggkggggggggkgggggge...."
        "...egggggggkggggggggkggggggge..."
        "...egggggggkgggkkgggkggggggge..."
        "...egggggggggggggggggggggggge..."
        "...egggggggggggggggggggggggge..."
        "...dddddddddddddddddddddddddd..."
        "....dddddddddddddddddddddddd...."
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        ".........eeeeeeeeeeeeee........."
        ".......eeggggggggggggggee......."
        ".....eegllgggggggggggggggee....."
        ".....egllggggggggggggggggge....."
        "....egggggggggggggggggggggge...."
        "...egggggggggggggggggggggggge..."
        "...eggggggkkkggkkggkkkgggggge..."
        "...egggggggggggggggggggggggge..."
        "...egggggggggggggggggggggggge..."
        "...dddddddddddddddddddddddddd..."
        "....dddddddddddddddddddddddd...."
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        ".....eeeeeeeeeeeeeeeeeeeeee....."
        "...eeggggggggggggggggggggggee..."
        ".eeggggllggggggggggggggggggggee."
        "egggggllgggkggggggggkgggggggggge"
        "eggggggggggkgggkkgggkgggggggggge"
        "dddddddddddddddddddddddddddddddd"
        ".dddddddddddddddddddddddddddddd."
        "................................"
        "................................"
        "..........eeeeeeeeeeee.........."
        "........eeggggggggggggee........"
        ".......egllggggggggggggge......."
        ".......ellgggggggggggggge......."
        "......egggggkggggggkggggge......"
        ".....egggggkgkggggkgkggggge....."
        ".....egggggggggggggggggggge....."
        ".....eggggggggkkkkgggggggge....."
        ".....egggggggggkkggggggggge....."
        ".....egggggggggggggggggggge....."
        ".....egggggggggggggggggggge....."
        "....egggggggggggggggggggggge...."
        "....dddddddddddddddddddddddd...."
        ".....dddddddddddddddddddddd....."
        "................................"
        "................................"
        "................................"
        "................................"
        ".........................b......"
        ".........eeeeeeeeeeeeee.bbb....."
        ".......eeggggggggggggggebbb....."
        ".....eegllgggggggggggggggee....."
        ".....egllggggggggggggggggge....."
        "....egggggwwwggggggwwwggggge...."
        "...eggggggwkwggggggwkwgggggge..."
        "...eggggggwwwggggggwwwgggggge..."
        "...eggggggggggkkkkgggggggggge..."
        "...egggggggggggggggggggggggge..."
        "...dddddddddddddddddddddddddd..."
        "....dddddddddddddddddddddddd...."
        "................................"
        "................................"
        "................................"
        ".....b....................b....."
        "....bbb..................bbb...."
        "....bbb..eeeeeeeeeeeeee..bbb...."
        ".......eeggggggggggggggee......."
        ".....eegllgggggggggggggggee....."
        ".....egggwwwwggggggwwwwggge....."
        "....egggwwwwwwggggwwwwwwggge...."
        "...eggggwwkkwwggggwwkkwwgggge..."
        "...eggggwwkkwwggggwwkkwwgggge..."
        "...egggggwwwwggkkggwwwwggggge..."
        "...eggggggggggkkkkgggggggggge..."
        "...dddddddddddddddddddddddddd..."
        "....dddddddddddddddddddddddd...."
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        ".......eeeeeeeeeeeeeeeeee......."
        ".....eeggggggggggggggggggee....."
        "...eegggkgkggggggggkgkgggggee..."
        "..eggggggkggggggggggkgggggggge.."
        "..egggggkgkggggggggkgkggggggge.."
        "..eggggggggggggkkgggggggggggge.."
        "..egggggggggggkggkggggggggggge.."
        ".dddddddddddddddddddddddddddddd."
        "..dddddddddddddddddddddddddddd.."
        .endasset

        .include "shared/font.asm"
