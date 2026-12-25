; The setup: which port starts, the date and time, and how older games look. Everything takes effect at
; once, and is kept in the settings.

        .var in_setup, 2
        .var selected, 2                ; the line that the keys change
        .var once, 2                    ; the port to start without changing the order

LINE_DATE   = 4                         ; the lines before it are the order of the ports
LINE_OLDER  = 9
LINE_START  = 10
LINE_LEAVE  = 11
SETUP_LINES = 12
SETUP_COLUMN = 24

; Let a person change the settings until they leave. It may start a port instead, and never come back.
setup:  mov  r0, #1
        stw  [in_setup], r0
        mov  r0, #0
        stw  [selected], r0
        call find_order
        ldb  r0, [order]
        stw  [once], r0
@draw:  call draw_setup
@key:   call read_key
        cmp  r1, #27
        jeq  @leave
        cmp  r1, #10
        jeq  @enter
        ldw  r2, [selected]
        cmp  r0, #KEY_UP
        jeq  @up
        cmp  r0, #KEY_DOWN
        jeq  @down
        mov  r1, #1
        cmp  r0, #KEY_RIGHT
        jeq  @change
        mov  r1, #-1
        cmp  r0, #KEY_LEFT
        jne  @key
@change:
        call change_line
        jmp  @draw
@up:    sub  r2, #1
        jgeu @select
        mov  r2, #SETUP_LINES - 1
        jmp  @select
@down:  add  r2, #1
        cmp  r2, #SETUP_LINES
        jltu @select
        mov  r2, #0
@select:
        stw  [selected], r2
        jmp  @draw
@enter: ldw  r0, [selected]
        cmp  r0, #LINE_LEAVE
        jeq  @leave
        cmp  r0, #LINE_START
        jne  @key
        call @close
        ldw  r0, [once]
        call start_port
        jmp  new_row
@leave:
@close: mov  r0, #0
        stw  [in_setup], r0
        mov  r0, #DIM_INK
        stw  [ink], r0
        jmp  clear_screen

; In: r1 = 1 or -1.
change_line:
        ldw  r0, [selected]
        cmp  r0, #LINE_DATE
        jltu change_order
        cmp  r0, #LINE_OLDER
        jltu change_date
        jeq  @older
        cmp  r0, #LINE_START
        jne  @done
        ldw  r0, [once]
        add  r0, r1
        and  r0, #PORTS - 1
        stw  [once], r0
@done:  ret
@older: ldb  r0, [SETTINGS_OLDER]
        xor  r0, #1
        stb  [SETTINGS_OLDER], r0
        ret

; Put the next or last port in a place of the order. The one that was there takes its place.
; In: r0 = place, r1 = 1 or -1.
change_order:
        ext  p2, r0
        addp p2, #order
        ldb  r0, [p2]
        add  r1, r0
        and  r1, #PORTS - 1
        movp p3, #order
@find:  ldb  r2, [p3]
        cmp  r2, r1
        jeq  @found
        addp p3, #1
        jmp  @find
@found: stb  [p3], r0
        stb  [p2], r1
        movp p3, #order
        movp p2, #SETTINGS_ORDER
@keep:  ldb  r0, [p3]
        add  r0, #1
        stb  [p2], r0
        addp p2, #1
        addp p3, #1
        cmpp p3, #order + PORTS
        jne  @keep
        ret

; Move the clock, one step of the year, month, day, hour or minute. Each goes around in a circle.
; In: r0 = line, r1 = 1 or -1.
change_date:
        pushp p4
        pushp p5
        push r12
        ext  p4, r0
        subp p4, #LINE_DATE
        shlp p4, #1
        movp p5, p4
        addp p4, #year                  ; the number to change
        addp p5, #@first                ; its limits
        mov  r12, r1
        ldp  p0, [CLOCK]
        pushp p0
        call work_out_date
        call days_in_month              ; the last day
        mov  r1, r2
        cmpp p4, #day
        jeq  @limits
        ldw  r1, [p5 + 10]              ; @last
@limits:
        ldw  r0, [p5]
        ldw  r2, [p4]
        add  r2, r12
        sub  r0, #1
        cmp  r2, r0
        jne  @not_before
        mov  r2, r1
        jmp  @set
@not_before:
        add  r1, #1
        cmp  r2, r1
        jne  @set
        mov  r2, r0
        add  r2, #1
@set:   stw  [p4], r2
        call days_in_month              ; the 31st may not exist any more
        ldw  r0, [day]
        cmp  r0, r2
        jleu @exists
        stw  [day], r2
@exists:
        call date_to_seconds
        popp p1
        subp p0, p1
        ldp  p1, [SETTINGS_AHEAD]
        addp p0, p1
        stp  [SETTINGS_AHEAD], p0
        pop  r12
        popp p5
        popp p4
        ret
@first: .word FIRST_YEAR, 1, 1, 0, 0
@last:  .word LAST_YEAR, 12, 0, 23, 59

draw_setup:
        push r8
        call clear_screen
        mov  r0, #GREEN_INK
        stw  [ink], r0
        movp p0, #@title
        call print
        ldp  p0, [CLOCK]
        call work_out_date
        mov  r8, #0
@next:  mov  r0, #WHITE_INK
        ldw  r1, [selected]
        cmp  r8, r1
        jne  @ink
        mov  r0, #YELLOW_INK
@ink:   stw  [ink], r0
        mov  r0, #LABEL_COLUMN
        stw  [column], r0
        mov  r0, #' '
        ldw  r1, [selected]
        cmp  r8, r1
        jne  @mark
        mov  r0, #'>'
@mark:  call put_char
        mov  r0, #' '
        call put_char
        ext  p1, r8
        shlp p1, #2
        addp p1, #@labels
        ldp  p0, [p1]
        call print
        mov  r0, #SETUP_COLUMN
        stw  [column], r0
        cmp  r8, #LINE_DATE
        jltu @order
        cmp  r8, #LINE_START
        jeq  @once
        jgtu @drawn
        cmp  r8, #LINE_OLDER
        jeq  @older
        ext  p1, r8
        shlp p1, #1
        addp p1, #year - LINE_DATE * 2
        ldw  r0, [p1]
        ext  p0, r0
        call print_number
        jmp  @drawn
@older: movp p0, #@sharp
        ldb  r0, [SETTINGS_OLDER]
        test r0, r0
        jeq  @how
        movp p0, #@enlarged
@how:   call print
        jmp  @drawn
@order: ext  p1, r8
        addp p1, #order
        ldb  r0, [p1]
        jmp  @port
@once:  ldw  r0, [once]
@port:  push r0
        movp p0, #port
        call print
        pop  r0
        push r0
        ext  p0, r0
        addp p0, #1
        call print_number
        movp p0, #@colon
        call print
        pop  r0
        call describe_device
@drawn: call new_row
        cmp  r8, #LINE_DATE - 1         ; a gap after each group
        jeq  @gap
        cmp  r8, #LINE_OLDER - 1
        jeq  @gap
        cmp  r8, #LINE_OLDER
        jne  @close
@gap:   call new_row
@close: add  r8, #1
        cmp  r8, #SETUP_LINES
        jne  @next
        mov  r0, #DIM_INK
        stw  [ink], r0
        movp p0, #@help
        call print
        pop  r8
        ret

@labels:
        .long @first, @then, @then, @then, @year, @month, @day, @hour, @minute, @games, @start, @leave
@title: .byte "\n  Setup\n\n", 0
@colon: .byte ": ", 0
@first: .byte "Start from", 0
@then:  .byte "or else from", 0
@year:  .byte "Year", 0
@month: .byte "Month", 0
@day:   .byte "Day", 0
@hour:  .byte "Hour", 0
@minute:
        .byte "Minute", 0
@games: .byte "Older games", 0
@sharp: .byte "Drawn for this screen", 0
@enlarged:
        .byte "As on their console, enlarged", 0
@start: .byte "Start now, once", 0
@leave: .byte "Leave the setup", 0
@help:  .byte "\n    Up and down choose a line. Left and right change it, and the computer keeps\n"
        .byte "    it. Enter does what the last two lines say, and Escape leaves the setup.\n", 0
