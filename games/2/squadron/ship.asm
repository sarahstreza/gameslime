; The ship, its shots and bombs, and what it catches.

SHIP_SPEED  = 700                     ; at the stick's edge, in 256ths of 1/256 of a pixel
POWER_MOST  = 4
SAFE_TIME   = 150                     ; frames without harm after a new start
FIRE_TIME   = 7                       ; frames between shots
SHOT_SPEED  = 9.0
BOMB_DAMAGE = 14

; The core, which is all that can be hit: how far it is from the middle of the ship, and how near the
; middle of a grain must come to it. They touch on the screen then.
CORE_X     = -7
CORE_Y     = 2
CORE_REACH = 7

        .var core_x, 2                ; where it is on the screen
        .var core_y, 2
        .var power, 2                 ; 1 to POWER_MOST
        .var reload, 2                ; frames until the next shot
        .var safe, 2                  ; frames without harm
        .var arriving, 2              ; frames in which the ship flies in by itself
        .var gone_for, 2              ; frames until the next ship comes

; A new ship flies in from the left.
launch_ship:
        fill_bytes 0, ship, OB_SIZE
        movp p6, #ship
        setp OB_X, -30 * 65536
        setp OB_Y, 110 * 65536
        set  OB_KIND, 1
        set  OB_LOOK, ship_look - looks
        set  OB_SCALE_X, 256
        stw  [p6 + OB_SCALE_Y], r0
        stw  [p6 + OB_ALPHA], r0
        mov  r0, #SAFE_TIME
        stw  [safe], r0
        mov  r0, #40
        stw  [arriving], r0
        ret

fly_ship:
        movp p7, #ship
        ldw  r0, [p7 + OB_KIND]
        test r0, r0
        jne  @flying
        ; Wait for the next one.
        stw  [flame_part + OB_KIND], r0
        ldw  r0, [gone_for]
        sub  r0, #1
        stw  [gone_for], r0
        jne  @none
        ldw  r0, [lives]
        test r0, r0
        jne  launch_ship
        movp p0, #lose_begins
        jmp  go_to
@none:  ret

@flying:
        ldw  r0, [safe]
        test r0, r0
        jeq  @steer
        sub  r0, #1
        stw  [safe], r0
        and  r0, #4
        shr  r0, #2
        stw  [p7 + OB_FLASH], r0      ; blink
@steer: ldw  r8, [PORT1_LEFT_X]
        ldw  r9, [PORT1_LEFT_Y]
        ldw  r0, [PORT1_HELD]
        and  r0, #PAD_UP | PAD_DOWN | PAD_LEFT | PAD_RIGHT
        jeq  @stick
        ; The cross, as a stick pushed to its edge.
        shl  r0, #2
        ext  p1, r0
        addp p1, #cross_places
        ldp  p4, [p1]
@stick: ldw  r0, [arriving]
        test r0, r0
        jeq  @move
        sub  r0, #1
        stw  [arriving], r0
        mov  r8, #230
        mov  r9, #0
@move:  mov  r2, #SHIP_SPEED
        muls p0, r8, r2
        ldp  p2, [p7 + OB_X]
        addp p0, p2
        ; Stay on the screen, except while flying in.
        cmpp p0, #296 * 65536
        jlts @left
        movp p0, #296 * 65536
@left:  ldw  r3, [arriving]
        test r3, r3
        jne  @across
        cmpp p0, #30 * 65536
        jges @across
        movp p0, #30 * 65536
@across:
        stp  [p7 + OB_X], p0
        muls p0, r9, r2
        ldp  p2, [p7 + OB_Y]
        addp p0, p2
        cmpp p0, #26 * 65536
        jges @low
        movp p0, #26 * 65536
@low:   cmpp p0, #208 * 65536
        jlts @down
        movp p0, #208 * 65536
@down:  stp  [p7 + OB_Y], p0
        ; Lean into it, an eighth of the way in each frame.
        mov  r0, r9
        shl  r0, #3
        ldw  r1, [p7 + OB_ANGLE]
        sub  r0, r1
        sar  r0, #3
        add  r0, r1
        stw  [p7 + OB_ANGLE], r0
        call find_core
        call draw_flame

        ; Fire while the button is down.
        ldw  r0, [reload]
        test r0, r0
        jeq  @ready
        sub  r0, #1
        stw  [reload], r0
        jmp  @bomb
@ready: ldw  r0, [PORT1_HELD]
        test r0, #PAD_A | PAD_R2
        jeq  @bomb
        mov  r0, #FIRE_TIME
        stw  [reload], r0
        call shoot
@bomb:  ldw  r0, [PORT1_PRESSED]
        test r0, #PAD_B | PAD_L2
        jeq  @done
        ldw  r0, [bombs]
        test r0, r0
        jeq  @done
        sub  r0, #1
        stw  [bombs], r0
        jmp  drop_bomb
@done:  ret

; The core turns with the ship. The ship only leans a little, so the sine of its angle is the angle.
find_core:
        ldw  r0, [p7 + OB_ANGLE]
        mov  r1, #CORE_X * 6283 / 1000
        muls p0, r0, r1
        ldw  r0, [p7 + OB_Y + 2]
        add  r0, r1
        add  r0, #CORE_Y
        stw  [core_y], r0
        ldw  r0, [p7 + OB_X + 2]
        add  r0, #CORE_X
        stw  [core_x], r0
        ret

; Where a stick would be for each sum of PAD_UP, PAD_DOWN, PAD_LEFT and PAD_RIGHT.
cross_places:
        .word    0, 0,     0, -256,     0, 256,     0, 0
        .word -256, 0,  -181, -181,  -181, 181,  -256, 0
        .word  256, 0,   181, -181,   181, 181,   256, 0
        .word    0, 0,     0, -256,     0, 256,     0, 0

; The flame is behind the ship, however it leans. It flickers.
draw_flame:
        movp p6, #flame_part
        ldw  r0, [FRAME]
        shr  r0, #1
        ext  p1, r0
        mov  r4, #3
        mod  r0, p1, r4
        mov  r1, #flame_look_2 - flame_look
        mul  p0, r0, r1
        add  r0, #flame_look - looks
        stw  [p6 + OB_LOOK], r0
        ldw  r8, [p7 + OB_ANGLE]
        stw  [p6 + OB_ANGLE], r8
        cos  p0, r8
        mulf p0, #-37 * 65536
        ftoi p0, p0
        ldp  p1, [p7 + OB_X]
        addp p0, p1
        stp  [p6 + OB_X], p0
        sin  p0, r8
        mulf p0, #-37 * 65536
        ftoi p0, p0
        ldp  p1, [p7 + OB_Y]
        addp p0, p1
        stp  [p6 + OB_Y], p0
        set  OB_SCALE_X, 256
        stw  [p6 + OB_SCALE_Y], r0
        stw  [p6 + OB_ALPHA], r0
        set  OB_KIND, 1
        ret

; ---- Shots ----

; For each power: how many shots, then the angle of each and how far below the ship's middle it is.
VOLLEY_SIZE = 22
volleys:
        .word 1,  0, 4,  0, 0,  0, 0,  0, 0,  0, 0
        .word 2,  0, -2,  0, 9,  0, 0,  0, 0,  0, 0
        .word 3,  0, 4,  -$0500, 0,  $0500, 8,  0, 0,  0, 0
        .word 5,  0, -1,  0, 8,  -$0500, -3,  $0500, 11,  -$0B00, 0

        .var volley, 4                ; the next shot
        .var volley_left, 2

shoot:  effect_here sound_shot
        ldw  r0, [power]
        sub  r0, #1
        mov  r1, #VOLLEY_SIZE
        mul  p0, r0, r1
        addp p0, #volleys
        ldw  r2, [p0]
        stw  [volley_left], r2
        addp p0, #2
        stp  [volley], p0
@next:  movp p4, #shot_pool
        call claim
        jeq  @done
        set  OB_LOOK, glob_look - looks
        ldp  p4, [volley]
        ldw  r0, [p4 + 2]
        ldw  r1, [p6 + OB_Y + 2]
        add  r1, r0
        stw  [p6 + OB_Y + 2], r1
        ldw  r1, [p6 + OB_X + 2]
        add  r1, #28
        stw  [p6 + OB_X + 2], r1
        ldw  r8, [p4]
        ldw  r0, [p7 + OB_ANGLE]
        add  r8, r0                   ; it also goes where the ship points
        stw  [p6 + OB_ANGLE], r8
        cos  p0, r8
        mulf p0, #SHOT_SPEED * 65536
        ftoi p0, p0
        stp  [p6 + OB_VX], p0
        sin  p0, r8
        mulf p0, #SHOT_SPEED * 65536
        ftoi p0, p0
        stp  [p6 + OB_VY], p0
        ldp  p4, [volley]
        addp p4, #4
        stp  [volley], p4
        ldw  r0, [volley_left]
        sub  r0, #1
        stw  [volley_left], r0
        jne  @next
@done:  ret

; A wave of goo hurts every foe and dissolves every grain of salt.
drop_bomb:
        effect_here sound_wave
        effect_here sound_blast
        mov  r0, #goo_ring - looks
        mov  r1, #64
        mov  r2, #72
        mov  r3, #7
        call light_up
        mov  r0, #goo_glow - looks
        mov  r1, #1200
        mov  r2, #0
        mov  r3, #8
        call light_up
        mov  r0, #goo_bit - looks
        mov  r1, #40
        mov  r2, #7 * 256
        call throw_bits
        mov  r0, #72
        stw  [flash], r0
        call dissolve_grains
        movp p7, #foes
@foe:   ldw  r0, [p7 + OB_KIND]
        test r0, r0
        jeq  @next
        mov  r0, #BOMB_DAMAGE
        call hurt_foe
@next:  addp p7, #OB_SIZE
        cmpp p7, #flame_part
        jne  @foe
        movp p7, #ship
        ret

; Turn every grain into a spark, for 10 points each.
dissolve_grains:
        pushp p7
        movp p7, #grains
@grain: ldw  r0, [p7 + OB_KIND]
        test r0, r0
        jeq  @next
        mov  r0, #0
        stw  [p7 + OB_KIND], r0
        mov  r0, #1
        call add_points
        mov  r0, #spark_bit - looks
        mov  r1, #1
        mov  r2, #256
        call throw_bits
@next:  addp p7, #OB_SIZE
        cmpp p7, #objects_end
        jne  @grain
        popp p7
        ret

; ---- Harm and help ----

; Check the ship against grains and prizes. `hit_foes` does it for foes.
hit_ship:
        movp p7, #ship
        ldw  r0, [p7 + OB_KIND]
        test r0, r0
        jeq  @done
        ldw  r0, [safe]
        test r0, r0
        jne  @prizes
        ; A grain touches the core if it is within the circle around it. Look at the square first.
        ldw  r8, [core_x]
        ldw  r9, [core_y]
        movp p6, #grains
@grain: ldw  r0, [p6 + OB_KIND]
        test r0, r0
        jeq  @next
        ldw  r0, [p6 + OB_X + 2]
        sub  r0, r8
        mov  r4, r0
        add  r0, #CORE_REACH
        cmp  r0, #CORE_REACH * 2
        jgtu @next
        ldw  r0, [p6 + OB_Y + 2]
        sub  r0, r9
        mov  r5, r0
        add  r0, #CORE_REACH
        cmp  r0, #CORE_REACH * 2
        jgtu @next
        muls p0, r4, r4
        muls p1, r5, r5
        add  r0, r2
        cmp  r0, #CORE_REACH * CORE_REACH
        jgtu @next
        mov  r0, #0
        stw  [p6 + OB_KIND], r0
        call break_ship
        jmp  @done
@next:  addp p6, #OB_SIZE
        cmpp p6, #objects_end
        jne  @grain

@prizes:
        ; The whole ship catches them.
        ldw  r8, [ship + OB_X + 2]
        ldw  r9, [ship + OB_Y + 2]
        movp p7, #prizes
@prize: ldw  r0, [p7 + OB_KIND]
        test r0, r0
        jeq  @skip
        ; Bob up and down.
        ldw  r0, [p7 + OB_AGE]
        shl  r0, #10
        cos  p0, r0
        mulf p0, #0.8 * 65536
        ftoi p0, p0
        stp  [p7 + OB_VY], p0
        ldw  r0, [p7 + OB_X + 2]
        sub  r0, r8
        add  r0, #34
        cmp  r0, #68
        jgtu @skip
        ldw  r0, [p7 + OB_Y + 2]
        sub  r0, r9
        add  r0, #26
        cmp  r0, #52
        jgtu @skip
        pushp p4
        call catch_prize
        popp p4
@skip:  addp p7, #OB_SIZE
        cmpp p7, #shots
        jne  @prize
@done:  ret

; In: p7 = the prize.
catch_prize:
        effect_here sound_catch
        mov  r0, #0
        ldw  r8, [p7 + OB_KIND]
        stw  [p7 + OB_KIND], r0
        push r8
        mov  r0, #salt_ring - looks
        mov  r1, #100
        mov  r2, #14
        mov  r3, #12
        call light_up
        mov  r0, #spark_bit - looks
        mov  r1, #10
        mov  r2, #3 * 256
        call throw_bits
        mov  r0, #50
        call add_points
        pop  r8
        cmp  r8, #PRIZE_GOO
        jne  @bomb
        ldw  r0, [power]
        cmp  r0, #POWER_MOST
        jeq  @enough
        add  r0, #1
        stw  [power], r0
        ret
@bomb:  cmp  r8, #PRIZE_BOMB
        jne  add_life
        ldw  r0, [bombs]
        cmp  r0, #MOST
        jeq  @enough
        add  r0, #1
        stw  [bombs], r0
        ret
@enough:
        mov  r0, #100                 ; points in place of what does not fit
        jmp  add_points

; Kinds of prizes.
PRIZE_GOO  = 1
PRIZE_BOMB = 2
PRIZE_LIFE = 3

; Leave a prize. In: p7 = where, r8 = its kind.
leave_prize:
        push r8
        movp p4, #prize_pool
        call claim
        pop  r8
        jeq  @done
        stw  [p6 + OB_KIND], r8
        mov  r0, r8
        sub  r0, #1
        mov  r1, #bomb_prize - goo_prize
        mul  p0, r0, r1
        add  r0, #goo_prize - looks
        stw  [p6 + OB_LOOK], r0
        setp OB_VX, -52_000
@done:  ret

; The jar breaks. In: p7 = the ship.
break_ship:
        effect_here sound_glass
        effect_here sound_break
        effect_here sound_fall
        mov  r0, #0
        stw  [p7 + OB_KIND], r0
        stw  [flame_part + OB_KIND], r0
        mov  r0, #70
        stw  [gone_for], r0
        ldw  r0, [lives]
        sub  r0, #1
        stw  [lives], r0
        ldw  r0, [power]
        cmp  r0, #1
        jeq  @weak
        sub  r0, #1
        stw  [power], r0
@weak:  mov  r0, #48
        stw  [flash], r0
        mov  r0, #goo_glow - looks
        mov  r1, #300
        mov  r2, #12
        mov  r3, #6
        call light_up
        mov  r0, #goo_ring - looks
        mov  r1, #60
        mov  r2, #24
        mov  r3, #8
        call light_up
        mov  r0, #salt_bit - looks    ; glass
        mov  r1, #12
        mov  r2, #5 * 256
        call throw_bits
        mov  r0, #goo_bit - looks
        mov  r1, #26
        mov  r2, #4 * 256
        jmp  throw_bits
