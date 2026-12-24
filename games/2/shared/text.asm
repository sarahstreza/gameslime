; Text for the debug log, which is all that a program can draw on so far.

; Write text.
; In: p0 = text ending in 0.
print:
        ldb  r2, [p0]
        test r2, r2
        jeq  @done
        stw  [LOG], r2
        addp p0, #1
        jmp  print
@done:  ret

; Write a whole number in decimal.
; In: p0 = the number, unsigned.
print_number:
        mov  r4, #0                   ; digits on the stack
        mov  r5, #10
@digit: mod  r6, p0, r5
        push r6
        add  r4, #1
        div  p0, p0, r5
        cmpp p0, #0
        jne  @digit
@write: pop  r6
        add  r6, #'0'
        stw  [LOG], r6
        sub  r4, #1
        jne  @write
        ret

; A picture made of characters, which knows how near each one is. Characters are about twice as tall
; as they are wide, so it looks square.
COLUMNS = 64
ROWS    = 32

        .var canvas, COLUMNS * ROWS
        .var depths, COLUMNS * ROWS * 4 ; 1 / distance of each character, or 0 where there is none

; Remove everything from the canvas.
clear_canvas:
        movp p0, #canvas
        movp p1, #depths
        movf p2, #0
        mov  r6, #COLUMNS * ROWS
@next:  mov  r7, #' '
        stb  [p0], r7
        stp  [p1], p2
        addp p0, #1
        addp p1, #4
        sub  r6, #1
        jne  @next
        ret

; Put a character on the canvas, unless something nearer is there.
; In: r0 = character, p1 = row * COLUMNS + column, p2 = 1 / distance.
plot:
        pushp p4
        movp p3, p1
        shlp p3, #2
        addp p3, #depths
        ldp  p4, [p3]
        cmpf p2, p4
        jles @hidden
        stp  [p3], p2
        addp p1, #canvas
        stb  [p1], r0
@hidden:
        popp p4
        ret

; Write the canvas, one line for each row.
print_canvas:
        movp p0, #canvas
        mov  r2, #ROWS
@row:   mov  r3, #COLUMNS
@next:  ldb  r4, [p0]
        stw  [LOG], r4
        addp p0, #1
        sub  r3, #1
        jne  @next
        mov  r4, #'\n'
        stw  [LOG], r4
        sub  r2, #1
        jne  @row
        ret
