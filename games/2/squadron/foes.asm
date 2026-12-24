; The fleet of the salt: pretzels, chips, crackers, shakers and crystals.

; What each kind is like.
FOE_LOOK   = 0
FOE_ACROSS = 2                        ; how near a shot must come to its middle, in pixels
FOE_DOWN   = 4
FOE_HEALTH = 6
FOE_POINTS = 8                        ; tens
FOE_BITS   = 10                       ; the look of its pieces
FOE_BLAST  = 12                       ; and the size of its end
FOE_SCALE  = 14
FOE_SPIN   = 16
FOE_VX     = 18
FOE_UPDATE = 22                       ; what it does in each frame
FOE_SIZE   = 26

        .macro foe look, across, down, health, points, bits, blast, scale, spin, vx, update
        .word \look - looks, \across, \down, \health, \points, \bits - looks, \blast, \scale, \spin
        .long \vx, \update
        .endm

foe_types:
        .fill FOE_SIZE                ; 0 is no foe
foe_pretzel: foe pretzel_look, 17, 16, 2, 10, crumb_bit, 240, 256, $0300, -105_000, wave_pretzel
foe_chip:    foe chip_look, 19, 12, 2, 15, crumb_bit, 240, 256, 0, -220_000, swoop_chip
foe_cracker: foe cracker_look, 17, 17, 8, 30, crumb_bit, 330, 256, 0, -150_000, aim_cracker
foe_shaker:  foe shaker_look, 20, 28, 26, 100, salt_bit, 520, 256, 0, -40_000, tilt_shaker
foe_crystal: foe crystal_look, 22, 22, 9, 20, salt_bit, 360, 360, $0120, -70_000, drift
foe_shard:   foe crystal_look_2, 12, 12, 2, 10, salt_bit, 180, 190, $0260, -110_000, drift
foe_mill:    foe mill_look, 38, 58, 0, 2000, salt_bit, 900, 256, 0, -65536, run_mill
foe_crank:   foe crank_look, 0, 0, 0, 0, salt_bit, 0, 256, 0, 0, turn_crank

; A foe comes in from the right. In: r8 = its kind, r9 = its height. Out: p6 = the foe, and Z is set if
; there is no room.
new_foe:
        movp p7, #ship
        pushp p4                      ; r8 and r9
        movp p4, #foe_pool
        call claim
        popp p4
        jeq  @done
        stw  [p6 + OB_KIND], r8
        ext  p0, r8
        addp p0, #foe_types
        movp p2, p0
        mov  r0, #0
        mov  r1, #SCREEN_WIDTH + 30
        stp  [p6 + OB_X], p0
        mov  r1, r9
        stp  [p6 + OB_Y], p0
        stw  [p6 + OB_BASE], r9
        ldw  r0, [p2 + FOE_LOOK]
        stw  [p6 + OB_LOOK], r0
        ldw  r0, [p2 + FOE_SCALE]
        stw  [p6 + OB_SCALE_X], r0
        stw  [p6 + OB_SCALE_Y], r0
        ldw  r0, [p2 + FOE_SPIN]
        stw  [p6 + OB_SPIN], r0
        ldp  p0, [p2 + FOE_VX]
        stp  [p6 + OB_VX], p0
        ; A quarter more health in each round after the first.
        ldw  r0, [p2 + FOE_HEALTH]
        ldw  r1, [round]
        mul  p1, r0, r1
        shr  r2, #2
        add  r0, r2
        stw  [p6 + OB_HEALTH], r0
        mov  r0, #1
        test r0, r0
@done:  ret

update_foes:
        movp p7, #foes
@next:  ldw  r0, [p7 + OB_KIND]
        test r0, r0
        jeq  @done
        ext  p2, r0
        addp p2, #foe_types
        ldp  p2, [p2 + FOE_UPDATE]
        call p2
@done:  addp p7, #OB_SIZE
        cmpp p7, #flame_part
        jne  @next
drift:  ret                           ; crystals only move

; Up and down along a wave.
wave_pretzel:
        ldw  r0, [p7 + OB_AGE]
        mov  r1, #$0240
        mul  p0, r0, r1
        sin  p1, r0
        mulf p1, #38 * 65536
        ftoi p1, p1
        mov  r0, #0
        ldw  r1, [p7 + OB_BASE]
        addp p0, p1
        stp  [p7 + OB_Y], p0
        ret

; Fast, and it turns toward the ship until it has passed it.
swoop_chip:
        ldw  r0, [p7 + OB_X + 2]
        ldw  r1, [ship + OB_X + 2]
        add  r1, #30
        ldp  p2, [p7 + OB_VY]
        cmp  r0, r1
        jlts @lean
        ldw  r0, [p7 + OB_Y + 2]
        ldw  r1, [ship + OB_Y + 2]
        cmp  r0, r1
        jeq  @lean
        jgts @up
        cmpp p2, #130_000
        jges @lean
        addp p2, #4800
        jmp  @lean
@up:    cmpp p2, #-130_000
        jles @lean
        subp p2, #4800
@lean:  stp  [p7 + OB_VY], p2
        sarp p2, #5
        neg  r4
        stw  [p7 + OB_ANGLE], r4
        ret

; It stops on the right, shoots at the ship a few times, and leaves.
aim_cracker:
        ldw  r0, [p7 + OB_AGE]
        shl  r0, #9
        sin  p0, r0
        mulf p0, #1800
        ftoi p0, p0
        stw  [p7 + OB_ANGLE], r0
        ldw  r8, [p7 + OB_STATE]
        test r8, r8
        jne  @stay
        ; Slow down until it stands.
        ldp  p0, [p7 + OB_VX]
        addp p0, #1500
        stp  [p7 + OB_VX], p0
        jlts @done
        movp p0, #0
        stp  [p7 + OB_VX], p0
@stay:  add  r8, #1
        stw  [p7 + OB_STATE], r8
        cmp  r8, #190
        jgtu @leave
        ext  p0, r8
        mov  r2, #45
        mod  r0, p0, r2
        cmp  r0, #20
        jne  @done
        call aim
        mov  r1, #420
        jmp  spit
@leave: ldp  p0, [p7 + OB_VX]
        subp p0, #4000
        stp  [p7 + OB_VX], p0
@done:  ret

; Slow and strong. Again and again it bows to the ship and pours out a fan of salt.
tilt_shaker:
        ldw  r8, [p7 + OB_CLOCK]
        add  r8, #1
        cmp  r8, #130
        jne  @clock
        mov  r8, #0
@clock: stw  [p7 + OB_CLOCK], r8
        ; Upright until 50, over at 80, and back from 100 on.
        mov  r0, r8
        sub  r0, #50
        jges @bow
        mov  r0, #0
@bow:   cmp  r0, #30
        jles @bowed
        mov  r1, #80
        sub  r1, r0
        mov  r0, r1
        cmp  r0, #30
        jles @bowed
        mov  r0, #30
@bowed: mov  r1, #-420
        muls p0, r0, r1
        stw  [p7 + OB_ANGLE], r0
        ldw  r0, [p7 + OB_AGE]
        shl  r0, #9
        cos  p0, r0
        mulf p0, #20_000
        ftoi p0, p0
        stp  [p7 + OB_VY], p0
        cmp  r8, #82
        jeq  @pour
        cmp  r8, #94
        jne  @done
@pour:  ; From the holes in its cap.
        mov  r0, #-26
        stw  [mouth_x], r0
        mov  r0, #8
        stw  [mouth_y], r0
        call aim
        mov  r1, #380
        mov  r2, #5
        mov  r3, #$0800
        jmp  spit_fan
@done:  ret

; ---- What foes shoot ----

        .var mouth_x, 2               ; where the next grains come from, seen from the middle of the foe
        .var mouth_y, 2
        .var spit_angle, 2
        .var spit_speed, 2
        .var spit_step, 2
        .var spit_left, 2

; Out: r0 = the angle from the foe p7 to the ship.
aim:    ldw  r0, [ship + OB_Y + 2]
        ldw  r1, [p7 + OB_Y + 2]
        sub  r0, r1
        ldw  r1, [mouth_y]
        sub  r0, r1
        exts p1, r0
        itof p1, p1
        ldw  r0, [ship + OB_X + 2]
        ldw  r1, [p7 + OB_X + 2]
        sub  r0, r1
        ldw  r1, [mouth_x]
        sub  r0, r1
        exts p2, r0
        itof p2, p2
        atan2 r0, p1, p2
        ret

; One grain. In: r0 = its angle, r1 = its speed in 8.8 fixed point.
spit:   mov  r2, #1
        mov  r3, #0

; Several, side by side. In: r2 = how many, r3 = the angle between two.
spit_fan:
        effect_here sound_spit
        stw  [spit_step], r3
        stw  [spit_left], r2
        ; The first is half of the fan to one side.
        sub  r2, #1
        mul  p2, r2, r3
        shr  r4, #1
        sub  r0, r4
        stw  [spit_angle], r0
        ; An eighth faster in each round after the first.
        ldw  r0, [round]
        mul  p1, r0, r1
        shr  r2, #3
        add  r1, r2
        stw  [spit_speed], r1
@next:  movp p4, #grain_pool
        call claim
        jeq  @done
        set  OB_LOOK, grain_look - looks
        ldw  r0, [p6 + OB_X + 2]
        ldw  r1, [mouth_x]
        add  r0, r1
        stw  [p6 + OB_X + 2], r0
        ldw  r0, [p6 + OB_Y + 2]
        ldw  r1, [mouth_y]
        add  r0, r1
        stw  [p6 + OB_Y + 2], r0
        ldw  r8, [spit_angle]
        ldw  r0, [spit_speed]
        ext  p2, r0
        itof p2, p2
        mulf p2, #256
        cos  p0, r8
        mulf p0, p2
        ftoi p0, p0
        stp  [p6 + OB_VX], p0
        sin  p0, r8
        mulf p0, p2
        ftoi p0, p0
        stp  [p6 + OB_VY], p0
        ldw  r0, [spit_step]
        add  r8, r0
        stw  [spit_angle], r8
        ldw  r0, [spit_left]
        sub  r0, #1
        stw  [spit_left], r0
        jne  @next
@done:  mov  r0, #0
        stw  [mouth_x], r0
        stw  [mouth_y], r0
        ret

; ---- Harm ----

        .var kills, 2                 ; every so often a foe leaves a prize

GOO_EVERY  = 11                       ; foes
BOMB_EVERY = 27

; Check every foe against the shots and the ship.
hit_foes:
        movp p7, #foes
@foe:   ldw  r0, [p7 + OB_KIND]
        test r0, r0
        jeq  @next
        ldw  r8, [p7 + OB_X + 2]
        cmp  r8, #SCREEN_WIDTH + 8
        jges @next                    ; not here yet
        ext  p2, r0
        addp p2, #foe_types
        ldw  r6, [p2 + FOE_ACROSS]
        test r6, r6
        jeq  @next                    ; nothing can touch it
        ldw  r7, [p2 + FOE_DOWN]
        ldw  r9, [p7 + OB_Y + 2]
        ; Then `|distance| <= reach` is `distance + reach <= 2 * reach`, without a sign.
        sub  r8, r6
        sub  r9, r7
        mov  r4, r6
        shl  r4, #1
        mov  r5, r7
        shl  r5, #1
        movp p6, #shots
@shot:  ldw  r0, [p6 + OB_KIND]
        test r0, r0
        jeq  @miss
        ldw  r0, [p6 + OB_X + 2]
        sub  r0, r8
        cmp  r0, r4
        jgtu @miss
        ldw  r0, [p6 + OB_Y + 2]
        sub  r0, r9
        cmp  r0, r5
        jgtu @miss
        mov  r0, #0
        stw  [p6 + OB_KIND], r0
        ; A splash where it hit.
        pushp p2
        pushp p4
        pushp p6
        pushp p7
        movp p7, p6
        mov  r0, #goo_glow - looks
        mov  r1, #70
        mov  r2, #8
        mov  r3, #30
        call light_up
        popp p7
        mov  r0, #1
        call hurt_foe
        popp p6
        popp p4
        popp p2
        ldw  r0, [p7 + OB_KIND]
        test r0, r0
        jeq  @next                    ; that was the last it could take
@miss:  addp p6, #OB_SIZE
        cmpp p6, #foes
        jne  @shot

        ; The core's own size is on top of the foe's.
        ldw  r0, [safe]
        test r0, r0
        jne  @next
        ldw  r0, [ship + OB_KIND]
        test r0, r0
        jeq  @next
        ldw  r0, [core_x]
        sub  r0, r8
        add  r0, #3
        add  r4, #6
        cmp  r0, r4
        jgtu @next
        ldw  r0, [core_y]
        sub  r0, r9
        add  r0, #3
        add  r5, #6
        cmp  r0, r5
        jgtu @next
        mov  r0, #8
        call hurt_foe
        pushp p7
        movp p7, #ship
        call break_ship
        popp p7
@next:  addp p7, #OB_SIZE
        cmpp p7, #flame_part
        jne  @foe
        ret

; In: p7 = the foe, r0 = the damage.
hurt_foe:
        ldw  r1, [p7 + OB_HEALTH]
        test r1, r1
        jles @done                    ; the mill falls apart, and the crank cannot be hurt
        sub  r1, r0
        stw  [p7 + OB_HEALTH], r1
        ldw  r0, [p7 + OB_KIND]
        mov  r2, #3
        cmp  r0, #foe_mill - foe_types
        jne  @blink
        ; The mill is large and hit all the time, so it blinks only twice in a second.
        ldw  r2, [FRAME]
        and  r2, #31
        jne  @left
        mov  r2, #3
@blink: stw  [p7 + OB_FLASH], r2
@left:  effect_here sound_hit
        test r1, r1
        jgts @done
        cmp  r0, #foe_mill - foe_types
        jeq  break_mill
        pushp p5
        ext  p5, r0
        addp p5, #foe_types
        mov  r0, #0
        stw  [p7 + OB_KIND], r0
        ldw  r0, [p5 + FOE_POINTS]
        call add_points
        ldw  r0, [p5 + FOE_BLAST]
        ldw  r1, [p5 + FOE_BITS]
        call burst
        cmpp p5, #foe_crystal
        jne  @prize
        ; A crystal breaks in two.
        ldw  r9, [p7 + OB_Y + 2]
        movp p0, #-60_000
        call split
        movp p0, #60_000
        call split
@prize: popp p5
        ldw  r0, [kills]
        add  r0, #1
        stw  [kills], r0
        ext  p1, r0
        mov  r4, #GOO_EVERY
        mod  r0, p1, r4
        mov  r8, #PRIZE_GOO
        jeq  leave_prize
        mov  r4, #BOMB_EVERY
        mod  r0, p1, r4
        mov  r8, #PRIZE_BOMB
        jeq  leave_prize
@done:  ret

; A shard where the crystal p7 was. In: p0 = how fast it moves down.
split:  pushp p7
        pushp p0
        mov  r8, #foe_shard - foe_types
        ldw  r9, [p7 + OB_Y + 2]
        call new_foe
        popp p0
        popp p7
        jeq  @done
        stp  [p6 + OB_VY], p0
        ldp  p0, [p7 + OB_X]
        stp  [p6 + OB_X], p0
@done:  ret
