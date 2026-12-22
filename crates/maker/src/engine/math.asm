; Arithmetic on numbers. All of it is for scripts, so it may change r0-r5.

        .var left_part, 3             ; the size of A, without its sign
        .var right_part, 3            ; the size of B
        .var bits_left, 1

; Put the sizes of A and B in `left_part` and `right_part`.
split_numbers:
        test r3, r3
        jges @left
        call negate
@left:  st   [left_part], r0
        stw  [left_part + 1], w1
        mov  r0, r1
        movw w1, w2
        test r3, r3
        jges @right
        call negate
@right: st   [right_part], r0
        stw  [right_part + 1], w1
        ret

; A = A x B, dropping what is smaller than 1/256.
multiply:
        pushw w3
        mov  r6, r3
        xor  r6, r5
        push r6                       ; its top bit is the sign of the result
        call split_numbers
        ; The result builds up in w2 and r6. Each step multiplies one byte of each number.
        ld   r2, [left_part]
        ld   r3, [right_part]
        mul  w0, r2, r3
        mov  r4, r1
        mov  r5, #0
        mov  r6, #0
        ld   r3, [right_part + 1]
        mul  w0, r2, r3
        addw w2, w0
        adc  r6, #0
        ld   r3, [right_part + 2]
        mul  w0, r2, r3
        add  r5, r0
        adc  r6, r1
        ld   r2, [left_part + 1]
        ld   r3, [right_part]
        mul  w0, r2, r3
        addw w2, w0
        adc  r6, #0
        ld   r3, [right_part + 1]
        mul  w0, r2, r3
        add  r5, r0
        adc  r6, r1
        ld   r3, [right_part + 2]
        mul  w0, r2, r3
        add  r6, r0
        ld   r2, [left_part + 2]
        ld   r3, [right_part]
        mul  w0, r2, r3
        add  r5, r0
        adc  r6, r1
        ld   r3, [right_part + 1]
        mul  w0, r2, r3
        add  r6, r0
        mov  r0, r4
        mov  r2, r5
        mov  r3, r6
        pop  r6
        test r6, r6
        popw w3
        jlts negate
        ret

; A = A / B, dropping what is smaller than 1/256.
; Out: r4 = 1, or 0 if B is 0. The script then divides by r4, which stops the machine on its line.
divide:
        pushw w3
        mov  r6, r3
        xor  r6, r5
        push r6
        call split_numbers
        ld   r0, [right_part]
        ldw  w1, [right_part + 1]
        test r0, r0
        jne  @long
        test r3, r3
        jne  @long
        test r2, r2
        jeq  @zero

        ; B is a whole number up to 255, so divide a byte at a time.
        mov  r4, r2
        ld   r0, [left_part + 2]
        mov  r1, #0
        div  w1, w0, r4
        mov  r6, r2                   ; the top byte of the result
        mod  r1, w0, r4
        ld   r0, [left_part + 1]
        div  w1, w0, r4
        mov  r5, r2
        mod  r1, w0, r4
        ld   r0, [left_part]
        div  w1, w0, r4
        mov  r0, r2
        mov  r2, r5
        mov  r3, r6
        jmp  @sign

@long:  mov  r0, #32
        call long_divide
        mov  r3, r2
        mov  r2, r1
@sign:  pop  r6
        test r6, r6
        popw w3
        mov  r4, #1
        jges @done
        jmp  negate
@done:  ret

@zero:  pop  r6
        popw w3
        mov  r4, #0
        ret

; A = the remainder of A / B, from 0 up to the size of B. Out: r4, as for `divide`.
modulo:
        pushw w3
        push r3
        call split_numbers
        ld   r0, [right_part]
        ldw  w1, [right_part + 1]
        or   r0, r2
        or   r0, r3
        jeq  @zero
        ; With small whole numbers, one instruction does it.
        ld   r0, [left_part]
        ld   r1, [right_part]
        or   r0, r1
        or   r0, r3
        jne  @long
        mov  r5, r2
        ldw  w0, [left_part + 1]
        mod  r4, w0, r5
        mov  r5, #0
        mov  r6, #0
        mov  r0, #0
        mov  r2, r4
        mov  r3, #0
        jmp  @sign

@long:  mov  r0, #24
        call long_divide
        mov  r0, r4
        mov  r2, r5
        mov  r3, r6
@sign:  pop  r6
        test r6, r6
        jges @done
        ; A was below 0, so count back from the size of B.
        mov  r1, r0
        or   r1, r2
        or   r1, r3
        jeq  @done
        call negate
        ld   r1, [right_part]
        ldw  w2, [right_part + 1]
        add  r0, r1
        adc  r2, r4
        adc  r3, r5
@done:  mov  r4, #1
        popw w3
        ret

@zero:  pop  r6
        popw w3
        mov  r4, #0
        ret

; Divide `left_part` x 256 by `right_part`, one bit at a time.
; In: r0 = how many bits: 32 for the result, or 24 for the remainder of `left_part` alone.
; Out: r0-r3 = result, r4-r6 = remainder. Changes w3.
long_divide:
        st   [bits_left], r0
        mov  r0, #0
        ld   r1, [left_part]
        ldw  w1, [left_part + 1]
        movw w2, #0
        mov  r6, #0
@bit:   add  r0, r0
        adc  r1, r1
        adc  r2, r2
        adc  r3, r3
        adc  r4, r4
        adc  r5, r5
        adc  r6, r6
        ; Take B away if it fits. r7 holds each byte of it in turn.
        ld   r7, [right_part]
        sub  r4, r7
        ld   r7, [right_part + 1]
        sbc  r5, r7
        ld   r7, [right_part + 2]
        sbc  r6, r7
        jltu @too_big
        add  r0, #1
@next:  ld   r7, [bits_left]
        sub  r7, #1
        st   [bits_left], r7
        jne  @bit
        ret
@too_big:
        ld   r7, [right_part]
        add  r4, r7
        ld   r7, [right_part + 1]
        adc  r5, r7
        ld   r7, [right_part + 2]
        adc  r6, r7
        jmp  @next

; `abs`. A = A without its sign.
absolute:
        test r3, r3
        jlts negate
        ret

; `min`. A = the smaller of A and B.
smaller:
        call compare
        jlts @done
        mov  r0, r1
        movw w1, w2
@done:  ret

; `max`. A = the larger of A and B.
larger:
        call compare
        jges @done
        mov  r0, r1
        movw w1, w2
@done:  ret

; Set the flags for `jlts` and `jges`, as for A - B. Changes nothing else.
compare:
        push r2
        push r3
        push r0
        sub  r0, r1
        sbc  r2, r4
        sbc  r3, r5
        pop  r0
        pop  r3
        pop  r2
        ret

; `sign`. A = -1, 0 or 1.
sign_of:
        test r3, r3
        jlts @negative
        or   r0, r2
        or   r0, r3
        mov  r0, #0
        movw w1, #0
        jeq  @done
        movw w1, #1
@done:  ret
@negative:
        mov  r0, #0
        movw w1, #-1
        ret

; `random`. A = a whole number from 0 up to, but not including, A.
random_below:
        mov  r0, #0
        cmpw w1, #1
        jles @zero
        movw w2, w1
        mov  r1, #0
        ld   r2, [RANDOM]
        ld   r3, [RANDOM]
        and  r3, #$7F
        jmp  modulo
@zero:  movw w1, #0
        ret

; `every`. A = 1 once every A frames, or 0.
every_frames:
        mov  r1, r0
        movw w2, w1
        mov  r0, #0
        ldw  w1, [frames_here]
        call modulo
        or   r0, r2
        or   r0, r3
        mov  r0, #0
        movw w1, #0
        jne  @done
        movw w1, #1
@done:  ret
