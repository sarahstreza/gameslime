; Slime Breakout. A stretchy slime bounces its little one into blocks of jelly.
;
; Every frame: copy the maps to video RAM, run the current state, animate, draw the sprites.
; Text, walls and blocks are drawn by changing the maps in work RAM, at any time.
        .title "Slime Breakout"
        .id    "breakout"
        .reset start

; ---- Rules

LIVES       = 3
START_SPEED = 40                      ; the ball moves speed / 32 pixels per frame
TOP_SPEED   = 72
SPEED_FRAMES = 180                    ; frames between steps up in speed
SLIME_SPEED = 2                       ; pixels per frame
FAST_SPEED  = 4                       ; the same while B is held
MOST_COMBO  = 9                       ; blocks hit in a row score 10, 20, 30 and so on, up to 90
LIFE_BONUS  = 50                      ; tens of points for each life left at the end

; ---- The levels: 6 rows of 7 blocks
;
; A small letter is a block that bursts at one hit. A capital is one that needs two.
; r red, o orange, y yellow, g green, b blue, p purple, . nothing

BLOCK_COLUMNS = 7
BLOCK_ROWS    = 6
BLOCKS        = BLOCK_COLUMNS * BLOCK_ROWS
LEVELS        = 5

levels:
        .byte "......."
        .byte "rrrrrrr"
        .byte "ooooooo"
        .byte "yyyyyyy"
        .byte "ggggggg"
        .byte "......."

        .byte ".rr.rr."
        .byte "rrrrrrr"
        .byte "rrrRrrr"
        .byte ".rrRrr."
        .byte "..rrr.."
        .byte "...r..."

        .byte ".ggggg."
        .byte "ggggggg"
        .byte "gBgggBg"
        .byte "gBgggBg"
        .byte "gggPggg"
        .byte "ggggggg"

        .byte "B.p.p.B"
        .byte "b.P.P.b"
        .byte "b.p.p.b"
        .byte "B.p.p.B"
        .byte "b.P.P.b"
        .byte "b.p.p.b"

        .byte "ROOOOOR"
        .byte "ryyyyyr"
        .byte "ryGbGyr"
        .byte "ryGbGyr"
        .byte "ryyyyyr"
        .byte "RoooooR"

block_letters: .byte "roygbp", 0      ; the first is color 1

; A block is its color, 1-6, plus TOUGH if it still needs two hits. 0 is no block.
TOUGH       = 8

; ---- Places on the screen, in pixels

LEFT_WALL   = 8                       ; the first column of the field
RIGHT_WALL  = 120                     ; the first column past it
CEILING     = 16                      ; the first row of the field
BLOCKS_Y    = 24
BALL_SIZE   = 6
SLIME_Y     = 110                     ; its picture is 32 x 16
SLIME_TOP   = SLIME_Y + 6             ; where the ball bounces
SLIME_EDGE  = 3                       ; its body starts this far into the picture
SLIME_WIDTH = 26
SLIME_MIN   = LEFT_WALL - SLIME_EDGE
SLIME_MAX   = RIGHT_WALL - SLIME_EDGE - SLIME_WIDTH
BALL_ON_SLIME = 13                    ; the waiting ball's place on the picture

; ---- Video RAM

BLOCK_TILE  = 1                       ; tile numbers; text uses ASCII codes, 33-90
TOUGH_TILE  = 3
WALL_TILE   = 5
CEILING_TILE = 6
LIFE_TILE   = 7
BACK_TILE   = 8
LOGO_TILE   = 96
BACK_MAP    = $3000
FIELD_LAYER = $3800
TEXT_LAYER  = $4000
SLIME_IMAGE = $5000                   ; two 16x16 images for each pose
BALL_IMAGE  = $6000
WOBBLE_IMAGE = $6800

JELLY_COLORS = 128                    ; block color c uses palette entries 113 + 16c to 117 + 16c

; ---- Work RAM

        .var field_map, 16 * 64       ; walls and blocks, 32 entries to a row as in video RAM
        .var text_map, 16 * 64
        .var blocks, BLOCKS
        .var blocks_left, 1

        .var state, 1                 ; one of the STATE names
        .var timer, 1                 ; frames left in some states
        .var level, 1                 ; from 0
        .var lives, 1
        .var score, 2                 ; in tens
        .var combo, 1                 ; blocks hit since the ball last touched the slime

        .var slime_x, 1               ; left edge of its picture
        .var lean, 1                  ; which way it moves: 0, PAD_LEFT or PAD_RIGHT
        .var bounce, 1                ; frames left of its bounce

        .var ball_on, 1               ; 0 hides the ball
        .var ball_x, 2                ; left edge, in 1/256 pixels
        .var ball_y, 2                ; top edge
        .var ball_dx, 1               ; direction: signed, length 127
        .var ball_dy, 1
        .var speed, 1
        .var speed_timer, 1           ; frames until the next step up
        .var ball_pose, 1             ; BALL_ROUND, BALL_FLAT or BALL_THIN
        .var ball_timer, 1            ; frames until it is round again

        .var wobbles, WOBBLES * 4     ; blocks that wobble or burst
        .var next_wobble, 1

        .var slide, 2                 ; added to the bounce sound's pitch each frame
        .var slide_timer, 1
        .var jingle, 2                ; next note, or 0
        .var jingle_timer, 1

        .var save, 4                  ; what save RAM holds
save_best = 2                         ; its field: best score, in tens
SAVE_MARK = $4253                     ; "SB" in the first two bytes shows it is ours

; ---- Macros

; Copy work RAM to video RAM. Changes no registers.
        .macro show_map from, to
        pushw w0
        movw w0, #@record
        stw  [COPY], w0
        popw w0
        jmp  @done
@record:
        .byte MEM_RAM, MEM_VIDEO, 0, 0
        .word 0, \from, 0, 16 * 64, \to, 0, 0, 0
@done:
        .endm

; Write a line of text in the middle of a row. Changes w0 and w1.
        .macro say text, row
        movw w0, #@text
        movw w1, #text_map + \row * 64 + (16 - (@end - @text - 1)) / 2 * 2
        call print
        jmp  @end
@text:  .byte \text, 0
@end:
        .endm

; Set up a synth channel whose notes fade to silence. Changes r0.
        .macro voice channel, wave, pulse, fade, volume
        mov  r0, #\wave
        st   [SYNTH0_WAVE + \channel * 16], r0
        mov  r0, #\pulse
        st   [SYNTH0_PULSE + \channel * 16], r0
        mov  r0, #\fade
        st   [SYNTH0_DECAY + \channel * 16], r0
        mov  r0, #\volume
        st   [SYNTH0_LEFT + \channel * 16], r0
        st   [SYNTH0_RIGHT + \channel * 16], r0
        .endm

; Play a bouncing sound: a note that slides and fades. Changes w0.
        .macro slide_note pitch, change, frames
        movw w0, #\pitch
        stw  [SYNTH0_PITCH], w0
        movw w0, #\change
        stw  [slide], w0
        mov  r0, #\frames
        st   [slide_timer], r0
        st   [SYNTH0_DECAY], r0
        mov  r0, #1
        st   [SYNTH0_GATE], r0
        .endm

        .macro play_jingle notes
        movw w0, #\notes
        stw  [jingle], w0
        mov  r0, #0
        st   [jingle_timer], r0
        .endm

; ---- Start

start:  copy_tiles field_tiles, to=tile(BLOCK_TILE)
        copy_tiles digits, to=tile('0')
        copy_tiles letters, to=tile('A')
        copy_tiles exclamation, to=tile('!')
        copy_tiles logo, to=tile(LOGO_TILE)
        copy_sprites slime, to=video(SLIME_IMAGE)
        copy_sprites ball, to=video(BALL_IMAGE)
        copy_sprites wobble, to=video(WOBBLE_IMAGE)
        copy_palette jelly, first=0, count=5, to=color(JELLY_COLORS + 1)
        copy_palette jelly, first=5, count=5, to=color(JELLY_COLORS + 17)
        copy_palette jelly, first=10, count=5, to=color(JELLY_COLORS + 33)
        copy_palette jelly, first=15, count=5, to=color(JELLY_COLORS + 49)
        copy_palette jelly, first=20, count=5, to=color(JELLY_COLORS + 65)
        copy_palette jelly, first=25, count=5, to=color(JELLY_COLORS + 81)
        copy_palette scene, to=color(1)

        fill_words BACK_TILE, 1024, to=video(BACK_MAP)
        movw w0, #BACK_MAP
        stw  [LAYER0_ADDRESS], w0
        movw w0, #FIELD_LAYER
        stw  [LAYER1_ADDRESS], w0
        movw w0, #TEXT_LAYER
        stw  [LAYER3_ADDRESS], w0
        mov  r0, #MODE_TILES
        st   [LAYER0_MODE], r0
        st   [LAYER1_MODE], r0
        st   [LAYER3_MODE], r0

        voice 0, WAVE_TRIANGLE, 0, 12, 200
        voice 1, WAVE_PULSE, 64, 10, 90
        voice 2, WAVE_PULSE, 128, 14, 80

        ; Load the best score. If the mark is missing, this game has never saved.
        save_read from=save(0), count=4, to=ram(save)
        ldw  w0, [save]
        cmpw w0, #SAVE_MARK
        jeq  @saved
        movw w0, #SAVE_MARK
        stw  [save], w0
        movw w0, #0
        stw  [save + save_best], w0
@saved: call show_title

@frame: vsync
        show_map field_map, FIELD_LAYER
        show_map text_map, TEXT_LAYER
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
        call move_wobbles
        call draw_ball
        call draw_slime
        call play_sounds
        jmp  @frame

; ---- States

STATE_TITLE = 0                       ; the order of `states`
STATE_SERVE = 1
STATE_PLAY  = 2
STATE_LOST  = 3
STATE_CLEAR = 4
STATE_END   = 5

states: .word title, serve, play, lost, clear, end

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

show_title:
        fill_words 0, 512, to=ram(field_map)
        fill_words 0, 512, to=ram(text_map)
        movw w0, #LOGO_TILE
        movw w1, #text_map + 2 * 64 + 3 * 2
        call @logo_row
        movw w1, #text_map + 3 * 64 + 3 * 2
        call @logo_row
        movw w1, #text_map + 4 * 64 + 3 * 2
        call @logo_row
        say  "BREAKOUT", 5
        say  "BEST", 8
        ldw  w0, [save + save_best]
        movw w1, #text_map + 9 * 64 + 5 * 2
        call print_points
        say  "PRESS A", 11
        mov  r0, #0
        st   [ball_on], r0
        st   [lean], r0
        mov  r0, #64 - 16
        st   [slime_x], r0
        mov  r0, #STATE_TITLE
        st   [state], r0
        ret

; Write 10 tiles in a row. In: w0 = first tile, w1 = place in the map. Out: w0 = next tile.
@logo_row:
        pushw w2
        movw w2, w1
        addw w2, #10 * 2
@tile:  stw  [w1], w0
        addw w0, #1
        addw w1, #2
        cmpw w1, w2
        jne  @tile
        popw w2
        ret

title:  ld   r0, [FRAME]              ; the slime bounces about once a second
        and  r0, #63
        jne  @wait
        mov  r0, #BOUNCE_FRAMES
        st   [bounce], r0
@wait:  call pressed_start
        jne  new_game
        ret

new_game:
        ldw  w0, [FRAME]              ; the player's timing makes each game different
        stw  [SEED], w0
        fill_words 0, 512, to=ram(text_map)
        movw w0, #0
        stw  [score], w0
        st   [level], r0
        mov  r0, #LIVES
        st   [lives], r0
        call draw_score
        call draw_lives
        jmp  start_level

start_level:
        call draw_walls
        call load_blocks
        jmp  start_serve

; Put the ball on the slime and wait for A.
start_serve:
        call clear_messages
        say  "LEVEL 1", 10
        ld   r0, [level]
        add  r0, #'1'
        st   [text_map + 10 * 64 + 10 * 2], r0
        say  "PRESS A", 12
        mov  r0, #START_SPEED
        st   [speed], r0
        mov  r0, #SPEED_FRAMES
        st   [speed_timer], r0
        mov  r0, #0
        st   [combo], r0
        st   [ball_pose], r0
        mov  r0, #1
        st   [ball_on], r0
        mov  r0, #STATE_SERVE
        st   [state], r0
        jmp  carry_ball

carry_ball:
        mov  r0, #0
        ld   r1, [slime_x]
        add  r1, #BALL_ON_SLIME
        stw  [ball_x], w0
        mov  r1, #SLIME_TOP - BALL_SIZE
        stw  [ball_y], w0
        ret

serve:  call move_slime
        call carry_ball
        call pressed_start
        jne  @launch
        ret
@launch:
        call clear_messages
        ld   r0, [RANDOM]             ; just left or just right of straight up
        and  r0, #1
        add  r0, #3
        call aim_ball
        call bounce_slime
        mov  r0, #STATE_PLAY
        st   [state], r0
        ret

play:   call move_slime
        call speed_up
        call move_ball
        ld   r0, [blocks_left]
        test r0, r0
        jeq  start_clear
        ld   r0, [ball_y + 1]
        cmp  r0, #128
        jgeu start_lost
        ret

; The ball goes a little faster every SPEED_FRAMES.
speed_up:
        ld   r0, [speed_timer]
        sub  r0, #1
        st   [speed_timer], r0
        jne  @done
        mov  r0, #SPEED_FRAMES
        st   [speed_timer], r0
        ld   r0, [speed]
        cmp  r0, #TOP_SPEED
        jgeu @done
        add  r0, #1
        st   [speed], r0
@done:  ret

start_lost:
        slide_note NOTE_C5, -$0070, 40
        ld   r0, [lives]
        sub  r0, #1
        st   [lives], r0
        call draw_lives
        mov  r0, #0
        st   [ball_on], r0
        st   [bounce], r0
        mov  r0, #60
        st   [timer], r0
        mov  r0, #STATE_LOST
        st   [state], r0
        ret

lost:   call count_down
        jne  @wait
        ld   r0, [lives]
        test r0, r0
        jne  start_serve
        play_jingle sad_notes
        say  "GAME OVER", 10
        jmp  start_end
@wait:  ret

start_clear:
        play_jingle clear_notes
        say  "LEVEL CLEAR!", 10
        mov  r0, #0
        st   [ball_on], r0
        st   [lean], r0
        mov  r0, #BOUNCE_FRAMES
        st   [bounce], r0
        mov  r0, #100
        st   [timer], r0
        mov  r0, #STATE_CLEAR
        st   [state], r0
        ret

clear:  call count_down
        jne  @wait
        ld   r0, [level]
        add  r0, #1
        st   [level], r0
        cmp  r0, #LEVELS
        jne  start_level
        ld   r0, [lives]              ; that was the last level
        mov  r1, #LIFE_BONUS
        mul  w0, r0, r1
        call add_score
        play_jingle win_notes
        call clear_messages
        say  "YOU WIN!", 10
        jmp  start_end
@wait:  ret

; Keep the score if it is the best, then wait for A.
start_end:
        ldw  w0, [score]
        ldw  w1, [save + save_best]
        cmpw w0, w1
        jleu @not_best
        stw  [save + save_best], w0
        save_write from=ram(save), count=4, to=save(0)
        say  "NEW BEST!", 12
@not_best:
        mov  r0, #40                  ; so a late press does not skip this
        st   [timer], r0
        mov  r0, #STATE_END
        st   [state], r0
        ret

end:    call count_down
        jne  @wait
        call pressed_start
        jne  show_title
@wait:  ret

; ---- The slime

BOUNCE_FRAMES = 10

bounce_slime:
        mov  r0, #BOUNCE_FRAMES
        st   [bounce], r0
        slide_note NOTE_C4, $0090, 12
        ret

; Left and Right move it, faster while B is held.
move_slime:
        pushw w2
        ld   r0, [PORT1_HELD]
        ld   r1, [slime_x]
        mov  r2, #SLIME_SPEED
        test r0, #PAD_B
        jeq  @slow
        mov  r2, #FAST_SPEED
@slow:  mov  r3, #0
        test r0, #PAD_RIGHT
        jeq  @left
        mov  r3, #PAD_RIGHT
        add  r1, r2
        cmp  r1, #SLIME_MAX
        jleu @left
        mov  r1, #SLIME_MAX
@left:  test r0, #PAD_LEFT
        jeq  @moved
        mov  r3, #PAD_LEFT
        sub  r1, r2
        cmp  r1, #SLIME_MIN
        jgeu @moved
        mov  r1, #SLIME_MIN
@moved: st   [slime_x], r1
        st   [lean], r3
        popw w2
        ret

POSE_REST  = 0                        ; the order of the `slime` images
POSE_FLAT  = 1
POSE_TALL  = 2
POSE_LEAN  = 3
POSE_DAZED = 4

draw_slime:
        pushw w2
        pushw w3
        mov  r7, #SPRITE_ON | SPRITE_16X16 | SPRITE_LAYER2
        ld   r0, [bounce]
        mov  r5, #POSE_DAZED
        ld   r1, [state]
        cmp  r1, #STATE_LOST
        jeq  @posed
        mov  r5, #POSE_REST
        ld   r1, [lean]
        test r1, r1
        jeq  @bounce
        mov  r5, #POSE_LEAN
        cmp  r1, #PAD_RIGHT
        jeq  @bounce
        or   r7, #SPRITE_FLIP_X
@bounce:
        test r0, r0
        jeq  @posed
        sub  r0, #1
        st   [bounce], r0
        mov  r5, #POSE_TALL
        cmp  r0, #BOUNCE_FRAMES / 2
        jltu @posed
        mov  r5, #POSE_FLAT
@posed: shl  r5, #1
        mov  r4, #0                   ; w2 = pose x 512
        addw w2, #SLIME_IMAGE
        movw w1, w2                   ; w1 = the right half
        addw w1, #256
        test r7, #SPRITE_FLIP_X
        jeq  @halves
        movw w0, w1                   ; the halves swap when flipped
        movw w1, w2
        movw w2, w0
@halves:
        stw  [SPRITE1_IMAGE], w2
        stw  [SPRITE2_IMAGE], w1
        ld   r0, [slime_x]
        st   [SPRITE1_X], r0
        add  r0, #16
        st   [SPRITE2_X], r0
        mov  r0, #SLIME_Y
        st   [SPRITE1_Y], r0
        st   [SPRITE2_Y], r0
        st   [SPRITE1_ATTR], r7
        st   [SPRITE2_ATTR], r7
        popw w3
        popw w2
        ret

; ---- The ball

BALL_ROUND = 0                        ; the order of the `ball` images
BALL_FLAT  = 1
BALL_THIN  = 2

; Directions for where the ball lands on the slime, left to right.
; 127 x the sine and cosine of -60, -43, -26, -9, 9, 26, 43 and 60 degrees.
aim_x:  .byte -110, -87, -56, -20, 20, 56, 87, 110
aim_y:  .byte -64, -93, -114, -125, -125, -114, -93, -64

; In: r0 = part of the slime, 0-7.
aim_ball:
        ext  w1, r0
        movw w0, w1
        addw w0, #aim_x
        ld   r0, [w0]
        st   [ball_dx], r0
        addw w1, #aim_y
        ld   r0, [w1]
        st   [ball_dy], r0
        ret

; In: r0 = a direction. Out: w0 = how far to move this frame, in 1/256 pixels.
ball_step:
        ld   r1, [speed]
        muls w0, r0, r1
        sarw w0, #4
        ret

; Squash the ball for a moment. In: r0 = pose.
squash_ball:
        st   [ball_pose], r0
        mov  r0, #4
        st   [ball_timer], r0
        ret

; Move sideways, then up or down. Whatever it hits, it stays where it was and turns around.
move_ball:
        pushw w2
        pushw w3

        ld   r0, [ball_dx]
        call ball_step
        ldw  w2, [ball_x]
        addw w2, w0                   ; w2 = where it would be, r5 in whole pixels
        mov  r6, r5                   ; r6 = the column in front
        ld   r0, [ball_dx]
        test r0, r0
        jlts @side
        add  r6, #BALL_SIZE - 1
@side:  cmp  r6, #LEFT_WALL
        jltu @wall
        cmp  r6, #RIGHT_WALL
        jgeu @wall
        ld   r7, [ball_y + 1]         ; try the middle, then the corners
        mov  r0, r6
        mov  r1, r7
        add  r1, #BALL_SIZE / 2
        call hit_block
        jne  @turn_x
        mov  r0, r6
        mov  r1, r7
        call hit_block
        jne  @turn_x
        mov  r0, r6
        mov  r1, r7
        add  r1, #BALL_SIZE - 1
        call hit_block
        jne  @turn_x
        stw  [ball_x], w2
        jmp  @up_down
@wall:  call wall_sound
@turn_x:
        ld   r0, [ball_dx]
        neg  r0
        st   [ball_dx], r0
        mov  r0, #BALL_THIN
        call squash_ball

@up_down:
        ld   r0, [ball_dy]
        call ball_step
        ldw  w2, [ball_y]
        addw w2, w0
        mov  r6, r5                   ; r6 = the row in front
        ld   r0, [ball_dy]
        test r0, r0
        jlts @edge
        add  r6, #BALL_SIZE - 1
@edge:  cmp  r6, #CEILING
        jltu @ceiling
        ld   r7, [ball_x + 1]
        mov  r0, r7
        add  r0, #BALL_SIZE / 2
        mov  r1, r6
        call hit_block
        jne  @turn_y
        mov  r0, r7
        mov  r1, r6
        call hit_block
        jne  @turn_y
        mov  r0, r7
        add  r0, #BALL_SIZE - 1
        mov  r1, r6
        call hit_block
        jne  @turn_y
        call hit_slime
        jne  @done
        stw  [ball_y], w2
        jmp  @done
@ceiling:
        call wall_sound
@turn_y:
        ld   r0, [ball_dy]
        neg  r0
        st   [ball_dy], r0
        mov  r0, #BALL_FLAT
        call squash_ball
@done:  popw w3
        popw w2
        ret

wall_sound:
        slide_note NOTE_G4, 0, 6
        ret

; Bounce off the slime. Where the ball lands sets its new direction.
; In: r6 = the ball's bottom row, r7 = its left column. Out: Z=0 if it bounced.
hit_slime:
        ld   r0, [ball_dy]
        test r0, r0
        jlts @miss
        cmp  r6, #SLIME_TOP
        jltu @miss
        cmp  r6, #SLIME_TOP + 6       ; too low to save
        jgeu @miss
        ld   r1, [slime_x]            ; r0 = how far the ball's right edge is past the slime's left
        mov  r0, r7
        add  r0, #BALL_SIZE - SLIME_EDGE
        sub  r0, r1
        jleu @miss                    ; it is to the left
        cmp  r0, #SLIME_WIDTH + BALL_SIZE
        jgeu @miss                    ; it is to the right
        shr  r0, #2                   ; 1-31 becomes 0-7
        call aim_ball
        mov  r0, #0
        st   [combo], r0
        mov  r0, #BALL_FLAT
        call squash_ball
        call bounce_slime
        mov  r0, #1
        test r0, r0
        ret
@miss:  mov  r0, #0
        test r0, r0
        ret

draw_ball:
        ld   r0, [ball_on]
        test r0, r0
        jne  @show
        st   [SPRITE0_ATTR], r0       ; off
        ret
@show:  ld   r0, [ball_timer]
        test r0, r0
        jeq  @round
        sub  r0, #1
        st   [ball_timer], r0
        jmp  @image
@round: st   [ball_pose], r0
@image: ld   r0, [ball_pose]
        mov  r1, #64
        mul  w0, r0, r1
        addw w0, #BALL_IMAGE
        stw  [SPRITE0_IMAGE], w0
        ld   r0, [ball_x + 1]
        sub  r0, #1                   ; the picture has a 1-pixel border
        st   [SPRITE0_X], r0
        ld   r0, [ball_y + 1]
        sub  r0, #1
        st   [SPRITE0_Y], r0
        mov  r0, #SPRITE_ON | SPRITE_8X8 | SPRITE_LAYER2
        st   [SPRITE0_ATTR], r0
        ret

; ---- Blocks

draw_walls:
        fill_words 0, 512, to=ram(field_map)
        fill_words CEILING_TILE, 16, to=ram(field_map + 64)
        pushw w2
        movw w2, #field_map + 2 * 64
@row:   movw w0, #WALL_TILE
        stw  [w2], w0
        movw w0, #WALL_TILE | FLIP_X
        stw  [w2+30], w0
        addw w2, #64
        cmpw w2, #field_map + 16 * 64
        jne  @row
        popw w2
        ret

; Read the level's letters into `blocks` and draw them.
load_blocks:
        pushw w2
        pushw w3
        ld   r0, [level]
        mov  r1, #BLOCKS
        mul  w3, r0, r1
        addw w3, #levels              ; w3 = the next letter
        mov  r4, #0                   ; r4 = block number, r5 = blocks so far
        mov  r5, #0
@block: ld   r0, [w3]
        call read_letter
        ext  w1, r4
        addw w1, #blocks
        st   [w1], r0
        test r0, r0
        jeq  @draw
        add  r5, #1
@draw:  mov  r0, r4
        call draw_block
        addw w3, #1
        add  r4, #1
        cmp  r4, #BLOCKS
        jne  @block
        st   [blocks_left], r5
        popw w3
        popw w2
        ret

; In: r0 = a letter from a level. Out: r0 = the block.
read_letter:
        pushw w2
        mov  r1, r0
        or   r1, #$20                 ; r1 = the small letter
        movw w1, #block_letters
        mov  r4, #1
@color: ld   r5, [w1]
        cmp  r5, r1
        jeq  @found
        test r5, r5
        jeq  @none
        addw w1, #1
        add  r4, #1
        jmp  @color
@none:  mov  r0, #0
        popw w2
        ret
@found: cmp  r0, r1
        mov  r0, r4
        jeq  @small
        or   r0, #TOUGH
@small: popw w2
        ret

; Draw a block as it is now. In: r0 = block number.
draw_block:
        ext  w1, r0
        addw w1, #blocks
        ld   r1, [w1]
        jmp  draw_as

; In: r0 = block number, r1 = what to draw there.
draw_as:
        pushw w2
        pushw w3
        mov  r6, r1
        ext  w1, r0
        mov  r4, #BLOCK_COLUMNS
        mod  r5, w1, r4               ; column
        div  w1, w1, r4               ; row, in r2
        mov  r3, #64
        mul  w1, r2, r3
        ext  w0, r5
        shlw w0, #2                   ; two tiles, 4 bytes
        addw w1, w0
        addw w1, #field_map + BLOCKS_Y / 8 * 64 + 2
        movw w2, #0
        test r6, r6
        jeq  @left                    ; empty: tile 0 twice
        mov  r4, #BLOCK_TILE
        test r6, #TOUGH
        jeq  @color
        mov  r4, #TOUGH_TILE
@color: mov  r5, r6
        and  r5, #7
        add  r5, #JELLY_COLORS / 16 - 1
        shl  r5, #4                   ; the color bank is the top 4 bits of the entry
@left:  stw  [w1], w2
        test r6, r6
        jeq  @right
        add  r4, #1
@right: stw  [w1+2], w2
        popw w3
        popw w2
        ret

; Hit the block at a point, if there is one.
; In: r0 = column, r1 = row, in pixels. Out: Z=0 if there was one.
hit_block:
        sub  r0, #LEFT_WALL
        cmp  r0, #BLOCK_COLUMNS * 16
        jgeu @none
        sub  r1, #BLOCKS_Y
        cmp  r1, #BLOCK_ROWS * 8
        jgeu @none
        shr  r0, #4
        shr  r1, #3
        mov  r2, #BLOCK_COLUMNS
        mul  w1, r1, r2
        add  r0, r2                   ; block number
        ext  w1, r0
        addw w1, #blocks
        ld   r1, [w1]
        test r1, r1
        jne  @hit
@none:  mov  r0, #0
        test r0, r0
        ret

@hit:   pushw w2
        pushw w3
        mov  r6, r0                   ; r6 = block number, r7 = its color
        mov  r7, r1
        and  r7, #7
        ld   r4, [combo]
        cmp  r4, #MOST_COMBO
        jgeu @counted
        add  r4, #1
        st   [combo], r4
@counted:
        mov  r5, #60                  ; r5 = the note, r4 = the first wobble picture
        test r1, #TOUGH
        jne  @wobble
        ld   r0, [blocks_left]
        sub  r0, #1
        st   [blocks_left], r0
        mov  r0, #0
        st   [w1], r0
        mov  r5, r4                   ; higher for each block in a row
        shl  r5, #1
        add  r5, #70
        mov  r4, #BURST_IMAGE
        jmp  @animate
@wobble:
        st   [w1], r7                 ; no longer tough
        mov  r4, #0
@animate:
        mov  r0, #0
        mov  r1, r5
        stw  [SYNTH1_PITCH], w0
        mov  r0, #1
        st   [SYNTH1_GATE], r0
        mov  r0, r6
        mov  r1, r7
        mov  r2, r4
        call start_wobble
        ld   r0, [combo]
        ext  w0, r0
        call add_score
        popw w3
        popw w2
        mov  r0, #1
        test r0, r0
        ret

; ---- Blocks that wobble or burst
;
; Each is 4 bytes: frames left (0 if unused), block number, color and first picture.
; The block's tiles are hidden until it ends, and then drawn as the block is by then.

WOBBLES       = 8
WOBBLE_FRAMES = 12
WOBBLE_SPRITE = 8                     ; the first of their sprites
BURST_IMAGE   = 3                     ; pictures 0-2 wobble, 3-5 burst

; In: r0 = block number, r1 = color, r2 = first picture.
start_wobble:
        pushw w2
        pushw w3
        movw w3, w0                   ; r6 = block number, r7 = color
        push r2
        ld   r0, [next_wobble]        ; take turns; the oldest makes way
        mov  r1, r0
        add  r1, #1
        and  r1, #WOBBLES - 1
        st   [next_wobble], r1
        ext  w2, r0
        shlw w2, #2
        addw w2, #wobbles
        ld   r0, [w2]
        test r0, r0
        jeq  @free
        ld   r0, [w2+1]
        call draw_block
@free:  mov  r0, #WOBBLE_FRAMES
        st   [w2], r0
        stw  [w2+1], w3
        pop  r0
        st   [w2+3], r0
        mov  r0, r6
        mov  r1, #0
        call draw_as
        popw w3
        popw w2
        ret

; Animate them all, and draw their sprites.
move_wobbles:
        pushw w2
        pushw w3
        movw w2, #wobbles
        movw w3, #SPRITE0 + WOBBLE_SPRITE * 8
@each:  ld   r0, [w2]
        test r0, r0
        jeq  @off
        sub  r0, #1
        st   [w2], r0
        jne  @show
        ld   r0, [w2+1]
        call draw_block
@off:   mov  r0, #0
        st   [w3+SPRITE_ATTR], r0
        jmp  @next
@show:  mov  r1, #WOBBLE_FRAMES - 1
        sub  r1, r0
        shr  r1, #2                   ; a new picture every 4 frames
        ld   r0, [w2+3]
        add  r1, r0
        mov  r0, #0                   ; w0 = picture x 256
        addw w0, #WOBBLE_IMAGE
        stw  [w3+SPRITE_IMAGE], w0
        ld   r0, [w2+1]
        call block_place
        st   [w3+SPRITE_X], r0
        sub  r1, #4                   ; the picture is 8 rows taller than a block
        st   [w3+SPRITE_Y], r1
        ld   r0, [w2+2]
        shl  r0, #4
        add  r0, #JELLY_COLORS - 16
        st   [w3+SPRITE_COLOR], r0
        mov  r0, #SPRITE_ON | SPRITE_16X16 | SPRITE_LAYER1
        st   [w3+SPRITE_ATTR], r0
@next:  addw w3, #8
        addw w2, #4
        cmpw w2, #wobbles + WOBBLES * 4
        jne  @each
        popw w3
        popw w2
        ret

; In: r0 = block number. Out: r0 = its left column, r1 = its top row, in pixels.
block_place:
        pushw w2
        ext  w1, r0
        mov  r4, #BLOCK_COLUMNS
        mod  r0, w1, r4
        div  w1, w1, r4
        shl  r0, #4
        add  r0, #LEFT_WALL
        mov  r1, r2
        shl  r1, #3
        add  r1, #BLOCKS_Y
        popw w2
        ret

; ---- Text

; In: w0 = text ending in 0, w1 = place in the map.
print:  pushw w2
        mov  r5, #0
@next:  ld   r4, [w0]
        test r4, r4
        jeq  @done
        stw  [w1], w2                 ; a tile number is the letter's ASCII code
        addw w0, #1
        addw w1, #2
        jmp  @next
@done:  popw w2
        ret

; Write 6 digits. In: w0 = points in tens, w1 = place in the map.
print_points:
        pushw w2
        pushw w3
        movw w2, w1
        mov  r7, #0
        mov  r6, #'0'
        stw  [w2+10], w3              ; the last digit is always 0
        addw w2, #8
        mov  r2, #10
        mov  r3, #5
@digit: mod  r6, w0, r2
        div  w0, w0, r2
        add  r6, #'0'
        stw  [w2], w3
        subw w2, #2
        sub  r3, #1
        jne  @digit
        popw w3
        popw w2
        ret

clear_messages:
        fill_words 0, 4 * 32, to=ram(text_map + 10 * 64)
        ret

; In: w0 = tens of points.
add_score:
        ldw  w1, [score]
        addw w0, w1
        stw  [score], w0
        jmp  draw_score

draw_score:
        ldw  w0, [score]
        movw w1, #text_map + 2
        jmp  print_points

; One small slime for each life, from the right.
draw_lives:
        fill_words 0, LIVES, to=ram(text_map + (15 - LIVES) * 2)
        ld   r0, [lives]
        movw w1, #text_map + 14 * 2
        pushw w2
        movw w2, #LIFE_TILE
@life:  test r0, r0
        jeq  @done
        stw  [w1], w2
        subw w1, #2
        sub  r0, #1
        jmp  @life
@done:  popw w2
        ret

; ---- Sound
;
; Channel 0 bounces, channel 1 pops blocks and channel 2 plays jingles.

; Pairs of a MIDI note and its length in frames. 0 ends them.
clear_notes: .byte 72, 6, 76, 6, 79, 6, 84, 14, 0
win_notes:   .byte 72, 8, 72, 8, 76, 8, 79, 12, 76, 8, 79, 8, 84, 12, 88, 24, 0
sad_notes:   .byte 67, 12, 64, 12, 60, 12, 55, 24, 0

play_sounds:
        ld   r0, [slide_timer]
        test r0, r0
        jeq  @jingle
        sub  r0, #1
        st   [slide_timer], r0
        ldw  w0, [SYNTH0_PITCH]
        ldw  w1, [slide]
        addw w0, w1
        stw  [SYNTH0_PITCH], w0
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
        stw  [SYNTH2_PITCH], w0
        mov  r0, #1
        st   [SYNTH2_GATE], r0
        ld   r0, [w1+1]
        addw w1, #2
        stw  [jingle], w1
@wait:  sub  r0, #1
        st   [jingle_timer], r0
@done:  ret
@end:   movw w1, #0
        stw  [jingle], w1
        ret

; ---- Colors and pictures

; Five for each color of jelly: shine, body, shade, edge and the core of a tough block.
        .asset jelly, palette
        .byte 255, 200, 200, 0, 240, 80, 90, 0, 200, 50, 75, 0, 130, 25, 60, 0, 255, 235, 235, 0
        .byte 255, 225, 180, 0, 250, 150, 60, 0, 215, 110, 40, 0, 145, 65, 30, 0, 255, 245, 225, 0
        .byte 255, 250, 200, 0, 245, 215, 70, 0, 210, 170, 40, 0, 140, 105, 25, 0, 255, 255, 235, 0
        .byte 215, 255, 200, 0, 105, 210, 90, 0, 65, 165, 75, 0, 30, 100, 60, 0, 240, 255, 235, 0
        .byte 200, 235, 255, 0, 80, 160, 245, 0, 55, 115, 205, 0, 35, 65, 135, 0, 235, 248, 255, 0
        .byte 240, 210, 255, 0, 180, 110, 235, 0, 135, 75, 190, 0, 80, 40, 125, 0, 250, 240, 255, 0
        .endasset

; Entries 1 to 6: two for the background, then the wall from light to dark.
        .asset scene, palette
        .byte 26, 20, 46, 0, 36, 29, 62, 0
        .byte 150, 140, 190, 0, 100, 90, 145, 0, 66, 58, 104, 0, 14, 10, 28, 0
        .endasset

; A block, a tough block, the wall, the ceiling, a life and the background.
        .asset field_tiles, tiles
        .art ".=0 1=1 2=2 3=3 4=4 5=5"
        ".44444444444444..44444444444444."
        "42111222222222344211122222222234"
        "42122222222222344212225555222234"
        "42222222222222344222251555522234"
        "42222222222222344222255555522234"
        "42222222222222344222225555222234"
        "43333333333333344333333333333334"
        ".44444444444444..44444444444444."
        .art ".=0 b=1 a=2 s=3 m=4 d=5 e=6 g=77 l=157 k=16 D=28"
        "smmmmmdessssssss........bbbbbbbb"
        "smmmmmdemmmmmmmm........bbbbbbbb"
        "smmmmmdemmmmmmmm..gggg..bbbaabbb"
        "smmmmmdemmmmmmmm.glgggg.bbabbabb"
        "smmmmmdemmmmmmmm.ggkgkg.bbabbabb"
        "smmmmmdemmmmmmmmggggggggbbbaabbb"
        "smmmmmdeddddddddDDDDDDDDbbbbbbbb"
        "smmmmmdeeeeeeeee........bbbbbbbb"
        .endasset

        .asset digits, tiles
        .art ".=0 w=15 s=16"
        "..www......ww....wwww....wwww....ww.ww...wwwww....www....wwwww....www.....www..."
        ".wwsww....wwws....ssww....ssww...wwswws..wwssss..wwsss....sswws..wwsww...wwsww.."
        ".wwswws....wws......wws.....wws..wwswws..wwww....wwww.......wws..wwswws..wwswws."
        ".wwswws....wws....wwwss...wwwss..wwwwws...ssww...wwsww.....wwss...wwwss...wwwws."
        ".wwswws....wws...wwsss.....sww....sswws.....wws..wwswws....wws...wwsww.....swws."
        ".wwswws....wws...wws........wws.....wws..ww.wws..wwswws...wwss...wwswws.....wws."
        "..wwwss...wwww...wwwww...wwwwss.....wws...wwwss...wwwss...wws.....wwwss...wwwss."
        "...sss.....ssss...sssss...ssss.......ss....sss.....sss.....ss......sss.....sss.."
        .endasset

        .asset letters, tiles
        .art ".=0 w=15 s=16"
        "..www....wwww.....wwww...wwww....wwwww...wwwww....wwww...ww.ww....wwww......ww...ww.ww...ww......w...w.."
        ".wwsww...wwsww...wwssss..wwsww...wwssss..wwssss..wwssss..wwswws....wwss.....wws..wwswws..wws.....ww.wws."
        ".wwswws..wwswws..wws.....wwswws..wws.....wws.....wws.....wwswws....wws......wws..wwwwss..wws.....wwwwws."
        ".wwwwws..wwwwss..wws.....wwswws..wwww....wwww....wwsww...wwwwws....wws......wws..wwwss...wws.....wwwwws."
        ".wwswws..wwsww...wws.....wwswws..wwsss...wwsss...wwswws..wwswws....wws......wws..wwww....wws.....wwswws."
        ".wwswws..wwswws..wws.....wwswws..wws.....wws.....wwswws..wwswws....wws...ww.wws..wwsww...wws.....wwswws."
        ".wwswws..wwwwss...wwww...wwwwss..wwwww...wws......wwwws..wwswws...wwww....wwwss..wwswws..wwwww...wwswws."
        "..ss.ss...ssss.....ssss...ssss....sssss...ss.......ssss...ss.ss....ssss....sss....ss.ss...sssss...ss.ss."
        .art ".=0 w=15 s=16"
        ".w..ww....www....wwww.....www....wwww.....wwww...wwwww...ww.ww...ww.ww...ww.ww...ww.ww...ww.ww...wwwww.."
        ".ww.wws..wwsww...wwsww...wwsww...wwsww...wwssss...swwss..wwswws..wwswws..wwswws..wwswws..wwswws...sswws."
        ".wwwwws..wwswws..wwswws..wwswws..wwswws..wws.......wws...wwswws..wwswws..wwswws...wwwss..wwswws....wwss."
        ".wwwwws..wwswws..wwwwss..wwswws..wwwwss...www......wws...wwswws..wwswws..wwwwws....wss....wwwss...wwss.."
        ".wwwwws..wwswws..wwsss...wwswws..wwwws.....sww.....wws...wwswws..wwswws..wwwwws...www......wws...wwss..."
        ".wwswws..wwswws..wws.....wwwwss..wwsww......wws....wws...wwswws...wwwss..wwswws..wwsww.....wws...wws...."
        ".wws.ws...wwwss..wws......wwww...wwswws..wwwwss....wws....wwwss....wss...wss.ws..wwswws....wws...wwwww.."
        "..ss..s....sss....ss.......ssss...ss.ss...ssss......ss.....sss......s.....s...s...ss.ss.....ss....sssss."
        .endasset

        .asset exclamation, tiles
        .art ".=0 w=15 s=16"
        "..ww...."
        "..wws..."
        "..wws..."
        "..wws..."
        "..wws..."
        "...ss..."
        "..ww...."
        "...ss..."
        .endasset

        .asset logo, tiles
        .art ".=0 l=157 g=77 d=71 e=22"
        "................................................................................"
        "....eeeeeeeeee...eeeeee...........eeeeeeeeee...eeee....eeee...eeeeeeeeeeee......"
        "....elllllllle...elllle...........elllllllle...elle....elle...elllllllllle......"
        "..eeeggdddddde...egggge...........eddggggdde...eggeeeeeegge...eggggdddddde......"
        "..ellggeeeeeee...egggge...........eeeggggeee...egglleellgge...eggggeeeeeee......"
        "..egggge.........egggge.............egggge.....eggggeegggge...egggge............"
        "..egggge.........egggge.............egggge.....eggggllgggge...egggge............"
        "..eddggeeeee.....egggge.............egggge.....egggggggggge...eggggeeeee........"
        "..eeegglllle.....egggge.............egggge.....egggggggggge...egggglllle........"
        "....eddddggeee...egggge.............egggge.....eggggddgggge...eggggdddde........"
        "....eeeeegglle...egggge.............egggge.....eggggeegggge...eggggeeeee........"
        "........egggge...egggge.............egggge.....eggggeegggge...egggge............"
        "........egggge...egggge.............egggge.....eggggeegggge...egggge............"
        "..eeeeeeeggdge...eggggeeeeeee.....eeeggggeee...eggggeegggge...eggggeeeeeee......"
        "..ellllllggede...egggglllllle.....ellgggglle...eggggeegggge...egggglllllle......"
        "..eddggddddeee...eggddddggdde.....edggggddde...edgggeedddde...edggddddggde......"
        "..eeeggeeeee.....eggeeeeggeee.....eeggggeeee...eedggeeeeeee...eeggeeeeggee......"
        "....egge.........edde..egge........eddgge.......eegge..........egge..edde......."
        "....edde.........eeee..egge........eeegge........egde..........egge..eeee......."
        "....eeee...............egge..........edde........edee..........egge............."
        ".......................edde..........eeee........eee...........edde............."
        ".......................eeee....................................eeee............."
        "................................................................................"
        "................................................................................"
        .endasset

; Each pose is a left and a right half: resting, flat, tall, leaning right and dazed.
        .asset slime, sprites, size=16
        .art ".=0 l=157 g=77 e=71 d=28 k=16"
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
        "......egggggggggggggggggge......"
        ".....egggggkggggggggkggggge....."
        ".....egggggkggggggggkggggge....."
        ".....egggggkgggkkgggkggggge....."
        ".....egggggggggggggggggggge....."
        ".....egggggggggggggggggggge....."
        ".....egggggggggggggggggggge....."
        "....egggggggggggggggggggggge...."
        "....dddddddddddddddddddddddd...."
        ".....dddddddddddddddddddddd....."
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        ".............eeeeeeeeeeeeeee...."
        "..........eeegggggggggggggggee.."
        "........eeggllgggggggggggggggge."
        ".......egggllggggggggggggggggge."
        "......eggggggkggggggggkggggggge."
        ".....egggggggkggggggggkggggggge."
        "....eggggggggkgggkkgggkggggggge."
        "....egggggggggggggggggggggggge.."
        "...ddddddddddddddddddddddddddd.."
        "...dddddddddddddddddddddddddd..."
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        "................................"
        ".......eeeeeeeeeeeeeeeeee......."
        ".....eeggggggggggggggggggee....."
        "...eegggllgggggggggggggggggee..."
        "..eggggllgkkggggggggkkggggggge.."
        "..egggggggggggggggggggggggggge.."
        "..eggggggggggggkkgggggggggggge.."
        ".dddddddddddddddddddddddddddddd."
        "..dddddddddddddddddddddddddddd.."
        .endasset

; The little slime: round, flat and thin.
        .asset ball, sprites, size=8
        .art ".=0 w=231 l=229 g=227 k=16 d=178"
        "..................llll.."
        "..llll............lwgl.."
        ".lwwggl..llllll...lwgl.."
        ".lwgggl.lwwggggl..lkkl.."
        ".lgkgkl.lwkggkgl..lggl.."
        ".lggggl.lggggggl..lggl.."
        "..dddd...dddddd...lggl.."
        "..................dddd.."
        .endasset

; Three pictures of a block that wobbles, then three of one that bursts.
        .asset wobble, sprites, size=16
        .art ".=0 1=1 2=2 3=3 4=4"
        "................"
        "................"
        "..444444444444.."
        ".42111222222234."
        ".42122222222234."
        ".42222222222234."
        ".42222222222234."
        ".42222222222234."
        ".42222222222234."
        ".42222222222234."
        ".42222222222234."
        ".43333333333334."
        "..444444444444.."
        "................"
        "................"
        "................"
        "................"
        "................"
        "................"
        "................"
        "................"
        ".44444444444444."
        "4211122222222234"
        "4122222222222234"
        "4222222222222234"
        "4222222222222234"
        "4333333333333334"
        ".44444444444444."
        "................"
        "................"
        "................"
        "................"
        "................"
        "................"
        "................"
        "................"
        ".44444444444444."
        "4211122222222234"
        "4212222222222234"
        "4222222222222234"
        "4222222222222234"
        "4222222222222234"
        "4333333333333334"
        ".44444444444444."
        "................"
        "................"
        "................"
        "................"
        "................"
        "................"
        "................"
        "...4444444444..."
        "..111222222224.."
        ".41222222222224."
        "4222222222222234"
        "4222222222222234"
        "4222222222222234"
        "4222222222222234"
        "4222222222222234"
        ".42222222222224."
        "..433333333334.."
        "...4444444444..."
        "................"
        "................"
        "................"
        "................"
        "...........12..."
        "..12......2222.."
        ".2222.....2222.."
        ".2222......33..."
        "..33............"
        ".......12......."
        "......2222......"
        "......2222......"
        ".1.....33....1.."
        "222.........222."
        ".3...........3.."
        "................"
        "................"
        "................"
        ".............12."
        "12...........33."
        "33.............."
        "................"
        "................"
        ".......12......."
        ".......33......."
        "................"
        "................"
        "................"
        "................"
        ".......12......."
        ".......33......."
        ".12.........12.."
        ".33.........33.."
        "................"
        .endasset
