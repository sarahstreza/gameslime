; The smallest useful program: writes a message to the debug log.
        .title "Hello"
        .id    "hello"
        .reset start

start:  movw w0, #message
        call print
@loop:  vsync
        jmp  @loop

; Write text to the debug log.
; In: w0 = text ending in 0.
print:
        ld   r2, [w0]
        test r2, r2
        jeq  @done
        st   [LOG], r2
        addw w0, #1
        jmp  print
@done:  ret

message: .byte "Hello, world!", 0
