; The smallest useful program: writes a message to the debug log.
        .console 2
        .title "Hello"
        .id    "hello"
        .reset start

start:  movp p0, #message
        call print
@loop:  vsync
        jmp  @loop

; Write text to the debug log.
; In: p0 = text ending in 0.
print:
        ldb  r2, [p0]
        test r2, r2
        jeq  @done
        stw  [LOG], r2
        addp p0, #1
        jmp  print
@done:  ret

message: .byte "Hello from Game Slime 2!", 0
