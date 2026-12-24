; The salt mill, which ends each round.

MILL_HEALTH = 640
MILL_X      = 256                     ; where it stays

        .var mill_health, 2           ; at first

; It comes in from the right. There must be no other foe, so that its parts are the first two.
send_mill:
        movp p0, #foes
        stp  [foe_pool + POOL_NEXT], p0
        mov  r8, #foe_mill - foe_types
        mov  r9, #112
        call new_foe
        mov  r1, #SCREEN_WIDTH + 60
        stw  [p6 + OB_X + 2], r1
        ldw  r1, [round]
        mov  r2, #MILL_HEALTH / 3
        mul  p0, r1, r2
        add  r0, #MILL_HEALTH
        stw  [p6 + OB_HEALTH], r0
        stw  [mill_health], r0
        mov  r8, #foe_crank - foe_types
        mov  r9, #60
        jmp  new_foe

; The crank stays on top of the mill. Seen from the side, a turning arm grows shorter and longer.
turn_crank:
        ldp  p0, [foes + OB_X]
        stp  [p7 + OB_X], p0
        ldp  p0, [foes + OB_Y]
        subp p0, #58 * 65536
        stp  [p7 + OB_Y], p0
        ldw  r0, [foes + OB_BASE]
        ldw  r1, [p7 + OB_BASE]
        add  r1, r0
        stw  [p7 + OB_BASE], r1
        cos  p1, r1
        mulf p1, #256
        ftoi p1, p1
        stw  [p7 + OB_SCALE_X], r2
        ret

; The mill's own fields: OB_BASE is how fast the crank turns, OB_STATE the frame of its plan.
run_mill:
        ldw  r0, [p7 + OB_HEALTH]
        test r0, r0
        jles @falling
        mov  r0, #$0300
        stw  [p7 + OB_BASE], r0
        ldw  r8, [p7 + OB_STATE]
        test r8, r8
        jne  @there
        ldw  r0, [p7 + OB_X + 2]
        cmp  r0, #MILL_X
        jgts @done
        movp p0, #0
        stp  [p7 + OB_VX], p0
@there: add  r8, #1
        cmp  r8, #841
        jne  @plan
        mov  r8, #1
@plan:  stw  [p7 + OB_STATE], r8
        ; Up and down, a third of the way to the top and the bottom.
        mov  r0, r8
        mov  r1, #65536 / 420
        mul  p0, r0, r1
        cos  p1, r0
        mulf p1, #0.7 * 65536
        ftoi p1, p1
        stp  [p7 + OB_VY], p1
        ; From its mouth.
        mov  r0, #-20
        stw  [mouth_x], r0
        mov  r0, #28
        stw  [mouth_y], r0
        cmp  r8, #280
        jltu @spiral
        cmp  r8, #560
        jltu @fans
        ; It throws crystals, and shoots straight in between.
        ext  p0, r8
        mov  r2, #56
        mod  r0, p0, r2
        jeq  @crystal
        cmp  r0, #28
        jne  @done
        call aim
        mov  r1, #560
        jmp  spit
@crystal:
        ldw  r0, [RANDOM]
        mov  r1, #150
        mul  p0, r0, r1
        mov  r9, r1
        add  r9, #30
        pushp p7
        mov  r8, #foe_shard - foe_types
        call new_foe
        popp p7
        ret

; While the crank spins fast, salt flies out in two arms. When half the mill is gone, in three.
@spiral:
        mov  r0, #$0900
        stw  [p7 + OB_BASE], r0
        cmp  r8, #30
        jltu @done
        cmp  r8, #240
        jgtu @done
        ext  p0, r8
        mov  r2, #6
        mod  r0, p0, r2
        jne  @done
        mov  r0, r8
        mov  r1, #$01F0
        mul  p0, r0, r1
        mov  r2, #2
        mov  r3, #$8000
        ldw  r4, [p7 + OB_HEALTH]
        shl  r4, #1
        ldw  r5, [mill_health]
        cmp  r4, r5
        jgtu @arms
        mov  r2, #3
        mov  r3, #65536 / 3
@arms:  mov  r1, #330
        jmp  spit_fan

@fans:  ext  p0, r8
        mov  r2, #40
        mod  r0, p0, r2
        jne  @done
        call aim
        mov  r1, #400
        mov  r2, #7
        mov  r3, #$0600
        jmp  spit_fan
@done:  ret

; It falls apart. OB_CLOCK counts the frames that are left.
@falling:
        ldw  r8, [p7 + OB_CLOCK]
        sub  r8, #1
        stw  [p7 + OB_CLOCK], r8
        jeq  @end
        mov  r0, r8
        shl  r0, #12
        sin  p0, r0
        mulf p0, #700
        ftoi p0, p0
        stw  [p7 + OB_ANGLE], r0
        test r8, #7
        jne  @done
        ; A blast somewhere on it.
        pushp p7
        call claim_effect
        set  OB_KIND, 0               ; it only marks the place
        ldw  r0, [RANDOM]
        and  r0, #63
        ldw  r1, [p6 + OB_X + 2]
        add  r1, r0
        sub  r1, #32
        stw  [p6 + OB_X + 2], r1
        ldw  r0, [RANDOM]
        and  r0, #127
        ldw  r1, [p6 + OB_Y + 2]
        add  r1, r0
        sub  r1, #64
        stw  [p6 + OB_Y + 2], r1
        movp p7, p6
        mov  r0, #300
        mov  r1, #salt_bit - looks
        call burst
        popp p7
        ret
@end:   mov  r0, #0
        stw  [p7 + OB_KIND], r0
        stw  [foes + OB_SIZE + OB_KIND], r0
        effect_here sound_break
        mov  r0, #160
        stw  [flash], r0
        mov  r0, #1000
        mov  r1, #salt_bit - looks
        call burst
        mov  r0, #salt_ring - looks
        mov  r1, #100
        mov  r2, #40
        mov  r3, #5
        call light_up
        mov  r0, #crumb_bit - looks
        mov  r1, #40
        mov  r2, #6 * 256
        call throw_bits
        mov  r0, #2000
        call add_points
        mov  r8, #PRIZE_LIFE
        call leave_prize
        movp p0, #won_text
        call say
        movp p0, #won_song
        call play_tune
        jmp  end_round
won_text:   .byte "SWEPT AWAY!", 0

; The last hit. In: p7 = the mill.
break_mill:
        mov  r0, #0
        stw  [p7 + OB_HEALTH], r0
        mov  r0, #150
        stw  [p7 + OB_CLOCK], r0
        movp p0, #0
        stp  [p7 + OB_VX], p0
        movp p0, #12_000
        stp  [p7 + OB_VY], p0
        effect_here sound_blast
        jmp  dissolve_grains
