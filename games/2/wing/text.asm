; Letters, the score, and what is kept in save RAM.

        .include "../shared/letters.asm"

MESSAGE    = TEXT + 12 * 64 * 4       ; the row for messages

        .var score, 4

; Show a message in the middle of the screen. In: p0 = the text, r4 = its ink.
say:    fill_bytes 0, MESSAGE, 64 * 4
        movp p1, #MESSAGE + 20 * 4
        movp p3, p0
@count: ldb  r5, [p3]
        test r5, r5
        jeq  print
        addp p3, #2
        subp p1, #4
        ; Two letters move it one place to the left, unless the text ends between them.
        ldb  r5, [p3 - 1]
        test r5, r5
        jne  @count
        jmp  print

show_pause:
        test r0, r0
        jeq  hush
        movp p0, #pause_text
        mov  r4, #WHITE_TEXT
        jmp  say
pause_text: .byte "PAUSE", 0
hush:   fill_bytes 0, MESSAGE, 64 * 4
        ret

; Seven digits. In: p0 = the number, p1 = where the first one goes.
print_score:
        mov  r8, #7
; The same with r8 digits.
print_number:
        ext  p3, r8
        shlp p3, #2
        addp p1, p3
        subp p1, #4
        mov  r9, #10
        mov  r7, #WHITE_TEXT
@digit: mod  r6, p0, r9
        div  p0, p0, r9
        add  r6, #'0'
        stp  [p1], p3
        subp p1, #4
        sub  r8, #1
        jne  @digit
        ret

; Add to the score. In: r0 = points. Changes p0 and p1.
add_points:
        ext  p0, r0
        ldp  p1, [score]
        addp p0, p1
        stp  [score], p0
        ret

; ---- What is kept ----

; Save RAM starts with this, or it holds nothing of ours yet.
KEEP_MARK = $51A6

        .var kept, 8
        .var best, 4                  ; the best score
        .var dives, 2                 ; 1 if up on the stick dives

load_save:
        copy_bytes SAVE, kept, 8
        ldw  r0, [kept]
        cmp  r0, #KEEP_MARK
        jne  @done
        ldw  r0, [kept + 2]
        stw  [dives], r0
        ldp  p0, [kept + 4]
        stp  [best], p0
@done:  ret

save_all:
        mov  r0, #KEEP_MARK
        stw  [kept], r0
        ldw  r0, [dives]
        stw  [kept + 2], r0
        ldp  p0, [best]
        stp  [kept + 4], p0
        copy_bytes kept, SAVE, 8
        ret
