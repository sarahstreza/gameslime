; What most programs of Ooze need: their arguments, writing text and numbers, and saying what went wrong.
;
;       start:  call take_arguments
;       @next:  call next_argument
;               jeq  succeed            ; there are no more
;               call print              ; p0 is the argument
;               call new_line
;               jmp  @next
;
; What is written is kept until there is much of it. `flush` writes it now, and `succeed` and `fail` do that
; before they end the program.

        .include "ooze.asm"

WRITTEN_MOST = 1024

        .var written, WRITTEN_MOST
        .var written_bytes, 2
        .var arguments_left, 2
        .var arguments_at, 4

; Call this first.
; In: r0 = how many there are, p1 = the addresses of them.
take_arguments:
        stw  [arguments_left], r0
        stp  [arguments_at], p1
        ret

; Out: p0 = the next argument, or Z is set if there are no more.
next_argument:
        ldw  r2, [arguments_left]
        test r2, r2
        jeq  @done
        sub  r2, #1
        stw  [arguments_left], r2
        ldp  p1, [arguments_at]
        ldp  p0, [p1]
        addp p1, #4
        stp  [arguments_at], p1
@done:  ret

; End the program: it did what it should, or it did not.
succeed:
        mov  r0, #0
        jmp  finish
fail:   mov  r0, #1
finish: push r0
        call flush
        pop  r0
        jmp  ooze_exit

; Write what has been kept.
flush:  ldw  r4, [written_bytes]
        test r4, r4
        jeq  @done
        mov  r0, #0
        stw  [written_bytes], r0
        ext  p2, r4
        mov  r0, #OUTPUT
        movp p1, #written
        call ooze_write
        cmpp p0, #0
        jlts @wrong
@done:  ret
@wrong: movp p1, p0
        movp p0, #@output
        call complain
        mov  r0, #1
        jmp  ooze_exit
@output:
        .byte "The output", 0

; In: r0 = character. p1, p2 and p3 stay.
put_char:
        pushp p1
        ldw  r2, [written_bytes]
        cmp  r2, #WRITTEN_MOST
        jne  @fits
        push r0
        pushp p2
        pushp p3
        call flush
        popp p3
        popp p2
        pop  r0
        mov  r2, #0
@fits:  add  r2, #1
        stw  [written_bytes], r2
        ext  p1, r2
        addp p1, #written - 1
        stb  [p1], r0
        popp p1
        ret

new_line:
        mov  r0, #10
        jmp  put_char

; In: p0 = text ending in 0.
print:  movp p1, p0
@next:  ldb  r0, [p1]
        test r0, r0
        jeq  @done
        call put_char
        addp p1, #1
        jmp  @next
@done:  ret

; Write text and then spaces.
; In: p0 = text, r2 = how many characters it is at least.
print_wide:
        push r8
        mov  r8, r2
        movp p1, p0
@next:  ldb  r0, [p1]
        test r0, r0
        jeq  @space
        call put_char
        addp p1, #1
        sub  r8, #1
        jmp  @next
@space: cmp  r8, #0
        jles @done
        mov  r0, #' '
        call put_char
        sub  r8, #1
        jmp  @space
@done:  pop  r8
        ret

; Write a whole number in decimal.
; In: p0 = the number, unsigned.
print_number:
        mov  r2, #1
; The same with spaces before it. In: r2 = how many characters it is at least.
print_number_wide:
        push r8
        push r9
        mov  r8, #0                     ; digits on the stack
        mov  r9, r2
@digit: mov  r4, #10
        mod  r5, p0, r4
        push r5
        add  r8, #1
        div  p0, p0, r4
        cmpp p0, #0
        jne  @digit
@space: cmp  r8, r9
        jges @write
        mov  r0, #' '
        call put_char
        sub  r9, #1
        jmp  @space
@write: pop  r0
        add  r0, #'0'
        call put_char
        sub  r8, #1
        jne  @write
        pop  r9
        pop  r8
        ret

; Write what went wrong with something, and not to the output: `name: There is no such file or folder`.
; In: p0 = its name, p1 = the error.
complain:
        pushp p4
        pushp p5
        movp p4, p0
        movp p5, p1
        call flush
        movp p0, p4
        call @write
        movp p0, #@between
        call @write
        movp p0, p5
        call ooze_error_text
        call @write
        movp p0, #@after
        call @write
        popp p5
        popp p4
        ret
@write: movp p1, p0
        call length
        movp p2, p0
        mov  r0, #ERRORS
        jmp  ooze_write
@between:
        .byte ": ", 0
@after: .byte 10, 0

; In: p1 = text ending in 0. Out: p0 = its length.
length: movp p0, p1
@next:  ldb  r4, [p0]
        test r4, r4
        jeq  @done
        addp p0, #1
        jmp  @next
@done:  subp p0, p1
        ret

; Read a whole number.
; In: p0 = text. Out: p0 = the number, and Z is set if that is all the text has.
parse_number:
        movp p2, p0
        movp p0, #0
        ldb  r2, [p2]
        test r2, r2
        jeq  @wrong
@next:  sub  r2, #'0'
        cmp  r2, #10
        jgeu @wrong
        movp p3, p0                     ; times 10
        shlp p0, #2
        addp p0, p3
        shlp p0, #1
        ext  p3, r2
        addp p0, p3
        addp p2, #1
        ldb  r2, [p2]
        test r2, r2
        jne  @next
        ret
@wrong: mov  r2, #1
        test r2, r2
        ret

; Say how to use the program, and end it.
; In: p0 = text.
usage:  movp p1, p0
        call length
        movp p2, p0
        mov  r0, #ERRORS
        call ooze_write
        jmp  fail
