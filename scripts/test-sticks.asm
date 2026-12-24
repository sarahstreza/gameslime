; Writes the sticks to the log in the first frame, as one digit for each direction: 4 is the
; center, and 0 and 8 are the edges. L2 adds 1 to the last digit, and R2 adds 2.
        .console 2
        .title  "Sticks test"
        .id     "sticks"
        .sticks
        .reset  start

start:  vsync
        movp p1, #PORT1_LEFT_X
        mov  r1, #4
@each:  ldw  r0, [p1]
        sar  r0, #6
        add  r0, #'4'
        stw  [LOG], r0
        addp p1, #2
        sub  r1, #1
        jne  @each
        ldw  r0, [PORT1_HELD]
        shr  r0, #12
        add  r0, #'0'
        stw  [LOG], r0
@frame: vsync
        jmp  @frame
