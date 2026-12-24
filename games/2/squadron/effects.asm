; Fire, rings, crumbs and sparks. None of them can touch anything.

; Give a new object a random direction. In: p6 = the object, r8 = the most it moves in a frame, in
; 8.8 fixed point. It moves at least a quarter of that.
scatter:
        ldw  r9, [RANDOM]
        ldw  r0, [RANDOM]
        shr  r0, #8
        cmp  r0, #64
        jgeu @fast
        add  r0, #64
@fast:  mul  p0, r0, r8               ; the speed in 65,536ths
        itof p2, p0
        cos  p0, r9
        mulf p0, p2
        ftoi p0, p0
        stp  [p6 + OB_VX], p0
        sin  p0, r9
        mulf p0, p2
        ftoi p0, p0
        stp  [p6 + OB_VY], p0
        ret

        .var burst_left, 2

; A cloud of small pieces. In: p7 = where, r0 = their look, r1 = how many, r2 = the most speed.
        .var bit_look, 2
        .var bit_speed, 2
throw_bits:
        stw  [bit_look], r0
        stw  [burst_left], r1
        stw  [bit_speed], r2
@next:  call claim_effect
        ldw  r0, [bit_look]
        stw  [p6 + OB_LOOK], r0
        ldw  r8, [bit_speed]
        call scatter
        ldw  r0, [RANDOM]
        mov  r1, r0
        and  r1, #15
        add  r1, #26
        stw  [p6 + OB_CLOCK], r1
        sar  r0, #4
        stw  [p6 + OB_SPIN], r0
        set  OB_BASE, 4000            ; they fall
        set  OB_GROW, -5
        ldw  r0, [burst_left]
        sub  r0, #1
        stw  [burst_left], r0
        jne  @next
        ret

; A light that grows and fades. In: p7 = where, r0 = its look, r1 = its size, r2 = how fast it grows,
; r3 = how fast it fades.
light_up:
        pushp p0
        pushp p1
        call claim_effect
        popp p1
        popp p0
        stw  [p6 + OB_LOOK], r0
        stw  [p6 + OB_SCALE_X], r1
        stw  [p6 + OB_SCALE_Y], r1
        stw  [p6 + OB_GROW], r2
        neg  r3
        stw  [p6 + OB_FADE], r3
        ret

; Something bursts. In: p7 = what, r0 = the size of the blast, r1 = the look of its pieces.
burst:  pushp p5
        movp p5, p0
        effect_here sound_burst
        cmp  r0, #500
        jltu @small
        effect_here sound_blast
@small:
        mov  r1, r10
        mov  r0, #fire_glow - looks
        mov  r2, #7
        mov  r3, #13
        call light_up
        mov  r1, r10
        shr  r1, #1
        mov  r2, r10
        shr  r2, #4
        mov  r0, #fire_ring - looks
        mov  r3, #15
        call light_up
        ; More pieces from a larger one.
        mov  r0, r11
        mov  r1, r10
        shr  r1, #5
        mov  r2, #3 * 256
        call throw_bits
        popp p5
        ret

update_effects:
        movp p7, #effects
@next:  ldw  r0, [p7 + OB_KIND]
        test r0, r0
        jeq  @done
        ldw  r0, [p7 + OB_SCALE_X]
        ldw  r1, [p7 + OB_GROW]
        add  r0, r1
        jles @gone
        stw  [p7 + OB_SCALE_X], r0
        stw  [p7 + OB_SCALE_Y], r0
        ldw  r0, [p7 + OB_ALPHA]
        ldw  r1, [p7 + OB_FADE]
        add  r0, r1
        jles @gone
        stw  [p7 + OB_ALPHA], r0
        ldw  r0, [p7 + OB_BASE]
        exts p0, r0
        ldp  p1, [p7 + OB_VY]
        addp p1, p0
        stp  [p7 + OB_VY], p1
        ldw  r0, [p7 + OB_CLOCK]
        test r0, r0
        jeq  @done                    ; it ends when it has faded
        ldw  r1, [p7 + OB_AGE]
        cmp  r1, r0
        jltu @done
@gone:  mov  r0, #0
        stw  [p7 + OB_KIND], r0
@done:  addp p7, #OB_SIZE
        cmpp p7, #grains
        jne  @next
        ret
