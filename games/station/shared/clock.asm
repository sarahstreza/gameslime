; The date and time, from the seconds since 1995 began that `CLOCK` counts.
;
;       ldp  p0, [CLOCK]
;       call work_out_date      ; `year` to `second`
;       call write_date         ; `date_text`, such as 1995-12-25 09:30:00

FIRST_YEAR = 1995
LAST_YEAR  = 2130

        .var year, 2                    ; these stay in this order
        .var month, 2                   ; from 1
        .var day, 2                     ; from 1
        .var hour, 2
        .var minute, 2
        .var second, 2
        .var date_text, 20

; In: p0 = seconds since 1995 began. Out: `year` to `second`.
work_out_date:
        mov  r4, #60
        mod  r5, p0, r4
        stw  [second], r5
        div  p0, p0, r4
        mod  r5, p0, r4
        stw  [minute], r5
        div  p0, p0, r4
        mov  r4, #24
        mod  r5, p0, r4
        stw  [hour], r5
        div  p0, p0, r4                 ; days, which fit in r0
        mov  r6, #FIRST_YEAR
@year:  stw  [year], r6
        call days_in_year
        cmp  r0, r2
        jltu @month
        sub  r0, r2
        add  r6, #1
        jmp  @year
@month: mov  r6, #1
@next:  stw  [month], r6
        call days_in_month
        cmp  r0, r2
        jltu @day
        sub  r0, r2
        add  r6, #1
        jmp  @next
@day:   add  r0, #1
        stw  [day], r0
        ret

; The other way round.
; In: `year` to `second`. Out: p0 = seconds since 1995 began.
date_to_seconds:
        ldw  r0, [day]
        sub  r0, #1
        ldw  r7, [month]
        mov  r6, #1
@month: cmp  r6, r7
        jeq  @years
        stw  [month], r6
        call days_in_month
        add  r0, r2
        add  r6, #1
        jmp  @month
@years: stw  [month], r7
        ldw  r7, [year]
        mov  r6, #FIRST_YEAR
@year:  cmp  r6, r7
        jeq  @days
        stw  [year], r6
        call days_in_year
        add  r0, r2
        add  r6, #1
        jmp  @year
@days:  stw  [year], r7
        mov  r2, #24
        mul  p0, r0, r2
        ldw  r2, [hour]
        ext  p1, r2
        addp p0, p1
        call @times_60
        ldw  r2, [minute]
        ext  p1, r2
        addp p0, p1
        call @times_60
        ldw  r2, [second]
        ext  p1, r2
        addp p0, p1
        ret

@times_60:
        shlp p0, #2
        movp p1, p0
        shlp p0, #4
        subp p0, p1
        ret

; In: `year`. Out: r2 = 365 or 366.
days_in_year:
        mov  r2, #365
        ldw  r3, [year]
        test r3, #3
        jne  @done
        cmp  r3, #2100                  ; the only fourth year without a leap day
        jeq  @done
        add  r2, #1
@done:  ret

; In: `year` and `month`. Out: r2 = days.
days_in_month:
        ldw  r2, [month]
        cmp  r2, #2
        jeq  @february
        ext  p1, r2
        addp p1, #@days
        ldb  r2, [p1 - 1]
        ret
@february:
        call days_in_year
        sub  r2, #365 - 28
        ret
@days:  .byte 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31

; Write `year` to `second` as text. Out: `date_text`, ending in 0.
write_date:
        ldw  r0, [year]
        ext  p1, r0
        mov  r4, #100
        mod  r5, p1, r4
        push r5
        div  p0, p1, r4
        movp p1, #date_text
        call write_two
        pop  r0
        call write_two
        pushp p4
        movp p4, #month
        movp p3, #@between
@next:  ldb  r0, [p3]
        addp p3, #1
        stb  [p1], r0
        addp p1, #1
        test r0, r0
        jeq  @done
        ldw  r0, [p4]
        addp p4, #2
        call write_two
        jmp  @next
@done:  popp p4
        ret
@between:
        .byte "-- ::", 0

; Write two digits.
; In: r0 = number, 0-99, p1 = where to. Out: p1 = after them. Changes r4 and r5.
write_two:
        pushp p3
        ext  p3, r0
        mov  r4, #10
        mod  r5, p3, r4
        div  p3, p3, r4
        mov  r4, r6
        popp p3
        add  r4, #'0'
        stb  [p1], r4
        add  r5, #'0'
        stb  [p1 + 1], r5
        addp p1, #2
        ret
