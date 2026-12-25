; The terminal: letters on the screen, with the escape codes that UNIX terminals have, and keys for the
; programs that read it. docs/station/OOZE.md lists the codes.

ESCAPE_VALUES = 8                       ; numbers in one code

; A paper has a palette of its own, from this one on, with the 16 inks on it.
PAPER_PALETTES = 8
NO_PAPER       = 8

        .var terminal_stream, 4         ; the stream that the first process has three times
        .var terminal_mode, 2
        .var mode_owner, 2              ; the process that asked for it
        .var foreground, 2              ; the job that may read the terminal, and that Control-C ends
        .var terminal_owner, 2          ; the process that chose it, which Control-C does not end
        .var terminal_reader, 2         ; the process that a line is being typed for, or 0
        .var cursor_hidden, 2

        .var escape_state, 2            ; 0, 1 after the escape character, 2 after `[`
        .var escape_count, 2
        .var escape_private, 2          ; 1 after `?`
        .var escape_values, ESCAPE_VALUES * 2
        .var letter_ink, 2              ; 0 to 15
        .var letter_paper, 2            ; 0 to 7, or NO_PAPER
        .var letter_inverse, 2

start_terminal:
        mov  r0, #WHITE_INK
        stw  [letter_ink], r0
        mov  r0, #NO_PAPER
        stw  [letter_paper], r0
        call choose_ink
        movp p2, #PALETTES + PAPER_PALETTES * 512
        mov  r6, #0                     ; paper
@paper: ext  p0, r6
        shlp p0, #2
        addp p0, #text_colors + 4       ; the ink of each has its color after its paper
        ldw  r7, [p0]
        test r6, r6
        jne  @inks
        mov  r7, #rgb(0, 0, 0)
@inks:  movp p0, #text_colors + 4
        addp p2, #2
        mov  r2, #16
@ink:   ldw  r3, [p0]
        stw  [p2], r7
        stw  [p2 + 2], r3
        addp p0, #4
        addp p2, #4
        sub  r2, #1
        jne  @ink
        addp p2, #512 - 16 * 4 - 2
        add  r6, #1
        cmp  r6, #8
        jne  @paper
        call new_stream
        stp  [terminal_stream], p0
        mov  r2, #A_TERMINAL
        stw  [p0 + S_KIND], r2
        mov  r2, #CAN_READ + CAN_WRITE
        stw  [p0 + S_MODE], r2
        ret

; Work out `ink` from the colors that were asked for.
choose_ink:
        ldw  r0, [letter_ink]
        ldw  r1, [letter_paper]
        ldw  r2, [letter_inverse]
        test r2, r2
        jeq  @plain
        mov  r2, r0
        and  r2, #7
        mov  r0, r1
        cmp  r1, #NO_PAPER
        jne  @swap
        mov  r0, #BLACK_INK
@swap:  mov  r1, r2
@plain: cmp  r1, #NO_PAPER
        jeq  @done
        add  r1, #PAPER_PALETTES
        shl  r1, #7
        add  r0, r1
@done:  stw  [ink], r0
        ret

; In: p0 = stream, p1 = text, p2 = how many bytes. Out: p0 = how many.
write_terminal:
        pushp p4
        pushp p5
        movp p4, p1
        movp p5, p2
        pushp p2
@next:  cmpp p5, #0
        jeq  @done
        ldb  r0, [p4]
        call show_byte
        addp p4, #1
        subp p5, #1
        jmp  @next
@done:  popp p0
        popp p5
        popp p4
        ret

; In: p0 = text ending in 0.
show_text:
        pushp p4
        movp p4, p0
@next:  ldb  r0, [p4]
        test r0, r0
        jeq  @done
        call show_byte
        addp p4, #1
        jmp  @next
@done:  popp p4
        ret

; Write one byte: a letter, or a part of a code.
; In: r0 = byte.
show_byte:
        ldw  r1, [escape_state]
        test r1, r1
        jne  @escape
        cmp  r0, #32
        jltu @control
        cmp  r0, #$80
        jltu @letter
        cmp  r0, #$C0
        jltu @nothing                   ; not the first byte of its character
        mov  r0, #127                   ; the font has no more letters: a box
@letter:
        ldw  r1, [column]
        cmp  r1, #COLUMNS
        jltu put_char
        push r0
        call next_row
        pop  r0
        jmp  put_char
@nothing:
        ret

@control:
        cmp  r0, #10
        jeq  next_row
        cmp  r0, #27
        jeq  @start
        ldw  r1, [column]
        cmp  r0, #13
        jeq  @first
        cmp  r0, #11
        jeq  @fresh
        cmp  r0, #8
        jeq  @back
        cmp  r0, #9
        jeq  @tab
        cmp  r0, #7
        jeq  ring
        ret
@start: mov  r0, #1
        stw  [escape_state], r0
        ret
@fresh: test r1, r1
        jne  next_row
        ret
@first: mov  r1, #0
        jmp  @column
@back:  sub  r1, #1
        jges @column
        ret
@tab:   add  r1, #8
        and  r1, #$FFF8
        cmp  r1, #COLUMNS
        jltu @column
        mov  r1, #COLUMNS - 1
@column:
        stw  [column], r1
        ret

@escape:
        cmp  r1, #2
        jeq  @inside
        mov  r1, #0
        cmp  r0, #'['
        jne  @state
        stw  [escape_count], r1
        stw  [escape_private], r1
        stw  [escape_values], r1
        stw  [escape_values + 2], r1
        mov  r1, #2
@state: stw  [escape_state], r1
        ret
@inside:
        cmp  r0, #'?'
        jeq  @private
        cmp  r0, #';'
        jeq  @value
        cmp  r0, #'0'
        jltu @nothing
        cmp  r0, #'9'
        jgtu @end
        sub  r0, #'0'
        ldw  r1, [escape_count]
        shl  r1, #1
        ext  p1, r1
        addp p1, #escape_values
        ldw  r4, [p1]
        cmp  r4, #1000
        jgeu @nothing
        mov  r5, r4
        shl  r4, #3
        add  r4, r5
        add  r4, r5
        add  r4, r0
        stw  [p1], r4
        ret
@private:
        mov  r0, #1
        stw  [escape_private], r0
        ret
@value: ldw  r1, [escape_count]
        cmp  r1, #ESCAPE_VALUES - 1
        jeq  @nothing
        add  r1, #1
        stw  [escape_count], r1
        shl  r1, #1
        ext  p1, r1
        addp p1, #escape_values
        mov  r0, #0
        stw  [p1], r0
        ret
@end:   mov  r1, #0
        stw  [escape_state], r1
        movp p1, #@codes
@find:  ldw  r4, [p1]
        cmp  r4, r0
        jeq  @found
        addp p1, #6
        test r4, r4
        jne  @find
        ret                             ; one that this does not know
@found: ldp  p1, [p1 + 2]
        ldw  r0, [escape_values]
        jmp  p1

@codes: .word 'm'
        .long set_colors
        .word 'H'
        .long set_place
        .word 'f'
        .long set_place
        .word 'J'
        .long erase_screen
        .word 'K'
        .long erase_row
        .word 'A'
        .long go_up
        .word 'B'
        .long go_down
        .word 'C'
        .long go_right
        .word 'D'
        .long go_left
        .word 'h'
        .long show_cursor
        .word 'l'
        .long do_not_show_cursor
        .word 0

; ---- What the codes do. In: r0 = the first number, or 0

set_colors:
        pushp p4
        push r10
        ldw  r10, [escape_count]
        movp p4, #escape_values
@next:  ldw  r0, [p4]
        call @color
        addp p4, #2
        sub  r10, #1
        jges @next
        pop  r10
        popp p4
        jmp  choose_ink

@color: mov  r1, #0
        cmp  r0, #0
        jeq  @plain
        cmp  r0, #1
        jeq  @bright
        cmp  r0, #7
        jeq  @inverse
        cmp  r0, #27
        jeq  @not_inverse
        cmp  r0, #39
        jeq  @no_ink
        cmp  r0, #49
        jeq  @no_paper
        cmp  r0, #90
        jgeu @brighter
        sub  r0, #30
        cmp  r0, #8
        jltu @ink
        sub  r0, #10
        cmp  r0, #8
        jgeu @done
@paper: stw  [letter_paper], r0
@done:  ret
@ink:   ldw  r1, [letter_ink]           ; stays bright if it was
        and  r1, #8
        or   r0, r1
        stw  [letter_ink], r0
        ret
@brighter:
        sub  r0, #90 - 8
        cmp  r0, #16
        jgeu @done
        stw  [letter_ink], r0
        ret
@bright:
        ldw  r1, [letter_ink]
        or   r1, #8
        stw  [letter_ink], r1
        ret
@inverse:
        mov  r1, #1
@not_inverse:
        stw  [letter_inverse], r1
        ret
@plain: stw  [letter_inverse], r1
        call @no_paper
@no_ink:
        mov  r1, #WHITE_INK
        stw  [letter_ink], r1
        ret
@no_paper:
        mov  r1, #NO_PAPER
        stw  [letter_paper], r1
        ret

; Out: r0 = the row on the screen where the next letter goes, from 0, r1 = `first_row`.
screen_row:
        ldw  r1, [first_row]
        ldw  r0, [row]
        sub  r0, r1
        and  r0, #MAP_ROWS - 1
        ret

; Go to the start of the next row. Only below the last one that was used is it a new one.
next_row:
        call screen_row
        add  r0, #1
        ldw  r1, [used_rows]
        cmp  r0, r1
        jgeu new_row
        mov  r0, #0
        stw  [column], r0
        ldw  r0, [row]
        add  r0, #1
        and  r0, #MAP_ROWS - 1
        stw  [row], r0
        ret

set_place:                              ; row and column, from 1
        ldw  r2, [escape_values + 2]
        sub  r2, #1
        jges @column
        mov  r2, #0
@column:
        cmp  r2, #COLUMNS
        jltu @fits
        mov  r2, #COLUMNS - 1
@fits:  stw  [column], r2
        sub  r0, #1
        jges set_row
        mov  r0, #0
set_row:                                ; in: r0 = row on the screen, from 0
        cmp  r0, #ROWS
        jltu @fits
        mov  r0, #ROWS - 1
@fits:  ldw  r1, [used_rows]
        cmp  r0, r1
        jltu @used
        mov  r1, r0
        add  r1, #1
        stw  [used_rows], r1
@used:  mov  r2, r0
        call screen_row
        add  r2, r1
        and  r2, #MAP_ROWS - 1
        stw  [row], r2
        ret

go_up:  call count_of_code
        call screen_row
        sub  r0, r4
        jges set_row
        mov  r0, #0
        jmp  set_row
go_down:
        call count_of_code
        call screen_row
        add  r0, r4
        jmp  set_row
go_right:
        call count_of_code
        ldw  r0, [column]
        add  r0, r4
        cmp  r0, #COLUMNS
        jltu set_column
        mov  r0, #COLUMNS - 1
        jmp  set_column
go_left:
        call count_of_code
        ldw  r0, [column]
        sub  r0, r4
        jges set_column
        mov  r0, #0
set_column:
        stw  [column], r0
        ret

count_of_code:                          ; out: r4 = its number, where 0 stands for 1
        ldw  r4, [escape_values]
        test r4, r4
        jne  @done
        mov  r4, #1
@done:  ret

show_cursor:
        mov  r0, #0
        jmp  set_cursor
do_not_show_cursor:
        mov  r0, #1
set_cursor:
        ldw  r1, [escape_private]
        test r1, r1
        jeq  @done
        ldw  r1, [escape_values]
        cmp  r1, #25
        jne  @done
        stw  [cursor_hidden], r0
@done:  ret

; 0 erases from the cursor on, and 2 all.
erase_screen:
        cmp  r0, #2
        jeq  clear_screen
        call erase_row
        push r8
        push r9
        call screen_row
        mov  r8, r0
        ldw  r9, [row]
@next:  add  r8, #1
        ldw  r0, [used_rows]
        cmp  r8, r0
        jgeu @done
        add  r9, #1
        and  r9, #MAP_ROWS - 1
        mov  r0, r9
        mov  r1, #0
        call erase_from
        jmp  @next
@done:  pop  r9
        pop  r8
        ret

; Erase the rest of the row.
erase_row:
        ldw  r0, [row]
        ldw  r1, [column]
; In: r0 = row of the map, r1 = the first column.
erase_from:
        ext  p3, r0
        shlp p3, #10                    ; MAP_ROW
        ext  p2, r1
        shlp p2, #2
        addp p3, p2
        addp p3, #TEXT_MAP
        push r1
        mov  r0, #' '
        ldw  r1, [ink]
        call letter_entry               ; keeps p2 and p3
        pop  r4
@next:  cmp  r4, #COLUMNS
        jgeu @done
        stp  [p3], p1
        addp p1, #1
        stp  [p3 + ACROSS * 4], p1
        subp p1, #1
        addp p3, #4
        add  r4, #1
        jmp  @next
@done:  ret

ring:   mov  r0, #81 * 256              ; A5
        stw  [SYNTH11_PITCH], r0
        movp p0, #bell
        stp  [SYNTH11_INSTRUMENT], p0
        mov  r0, #140
        stw  [SYNTH11_LEFT], r0
        stw  [SYNTH11_RIGHT], r0
        mov  r0, #1
        stw  [SYNTH11_GATE], r0
        ret

; ---- Reading

        .var ready, 4                   ; what was typed and not read yet
        .var ready_bytes, 2

; In: p0 = stream, p1 = where to, p2 = how many bytes. Out: p0 = how many it was.
read_terminal:
        pushp p4
        pushp p5
        movp p4, p1
        movp p5, p2
        cmpp p5, #0
        jeq  @none
@again: ldp  p2, [current]              ; others wait until it is their turn
        ldw  r1, [foreground]
        test r1, r1
        jeq  @mine
        ldw  r0, [p2 + P_JOB]
        cmp  r1, r0
        jne  @later
@mine:  ldw  r1, [terminal_reader]
        test r1, r1
        jne  @later
        ldw  r0, [ready_bytes]
        test r0, r0
        jne  @take
        ldp  p2, [current]
        ldw  r1, [p2 + P_NUMBER]
        stw  [terminal_reader], r1
        ldw  r0, [terminal_mode]
        test r0, r0
        jne  @key
        call read_line
        jmp  @typed
@key:   call read_code
@typed: push r0
        call stop_reading
        pop  r0
        test r0, r0
        jne  @again
@none:  movp p0, #0
        jmp  @done
@later: di
        mov  r0, #WAIT_KEYS
        movp p1, #0
        call block
        jmp  @again
@take:  ext  p2, r0
        cmpp p2, p5
        jleu @fits
        movp p2, p5
@fits:  sub  r0, r4
        stw  [ready_bytes], r0
        movp p5, p2
        ldp  p0, [ready]
        addp p2, p0
        stp  [ready], p2
        movp p1, p4
        movp p2, p5
        call copy_memory
        movp p0, p5
@done:  popp p5
        popp p4
        ret

; Let the next one read.
stop_reading:
        mov  r0, #0
        stw  [terminal_reader], r0
wake_readers:
        mov  r0, #WAIT_KEYS
        movp p1, #0
        jmp  wake

wait_for_key:
        di
        ldw  r0, [keys_in]
        ldw  r1, [keys_out]
        cmp  r0, r1
        jne  @done
        mov  r0, #WAIT_KEYS
        movp p1, #0
        jmp  block
@done:  ei
        ret

        .var code_text, 4

; Wait for one key and make bytes of it: its character, or a code.
; Out: r0 = 1, and `ready`.
read_code:
        call read_key
        movp p2, #key_codes
@find:  ldw  r2, [p2]
        cmp  r2, r0
        jeq  @found
        addp p2, #6
        test r2, r2
        jne  @find
@character:
        movp p2, #code_text
        test r1, r1
        jeq  read_code                  ; a key that types nothing
        cmp  r1, #$80
        jgeu @two
        stb  [p2], r1
        mov  r0, #1
        jmp  @have
@two:   mov  r0, r1
        and  r0, #$3F
        or   r0, #$80
        shr  r1, #6
        cmp  r1, #$20
        jgeu @three
        or   r1, #$C0
        stb  [p2], r1
        stb  [p2 + 1], r0
        mov  r0, #2
        jmp  @have
@three: stb  [p2 + 2], r0
        mov  r0, r1
        and  r0, #$3F
        or   r0, #$80
        stb  [p2 + 1], r0
        shr  r1, #6
        or   r1, #$E0
        stb  [p2], r1
        mov  r0, #3
@have:  stp  [ready], p2
        stw  [ready_bytes], r0
        mov  r0, #1
        ret
@found: test r0, r0
        jeq  @character
        ldp  p2, [p2 + 2]
        ldb  r0, [p2]
        addp p2, #1
        jmp  @have

key_codes:                              ; how many bytes, and the bytes
        .word KEY_UP
        .long @up
        .word KEY_DOWN
        .long @down
        .word KEY_RIGHT
        .long @right
        .word KEY_LEFT
        .long @left
        .word KEY_HOME
        .long @home
        .word KEY_END
        .long @end
        .word KEY_DELETE
        .long @delete
        .word KEY_PAGE_UP
        .long @page_up
        .word KEY_PAGE_DOWN
        .long @page_down
        .word 0
        .long 0
@up:        .byte 3, 27, "[A"
@down:      .byte 3, 27, "[B"
@right:     .byte 3, 27, "[C"
@left:      .byte 3, 27, "[D"
@home:      .byte 3, 27, "[H"
@end:       .byte 3, 27, "[F"
@delete:    .byte 4, 27, "[3~"
@page_up:   .byte 4, 27, "[5~"
@page_down: .byte 4, 27, "[6~"

on_key_events:
        enter_interrupt
        call take_keys
        ldw  r0, [keys_break]
        test r0, r0
        jeq  @wake
        mov  r0, #0
        stw  [keys_break], r0
        ldw  r0, [terminal_mode]
        test r0, r0
        jne  @wake                      ; the program reads it like any other
        ldw  r8, [foreground]
        test r8, r8
        jeq  @wake
        ldw  r9, [terminal_owner]
        movp p3, #processes + P_SIZE
@next:  ldw  r0, [p3 + P_STATE]
        test r0, r0
        jeq  @other
        ldw  r0, [p3 + P_JOB]
        cmp  r0, r8
        jne  @other
        ldw  r0, [p3 + P_NUMBER]
        cmp  r0, r9
        jeq  @other
        call kill
        ldw  r0, [keys_in]              ; and what was typed before is not for the next one
        stw  [keys_out], r0
@other: addp p3, #P_SIZE
        cmpp p3, #processes + PROCESSES * P_SIZE
        jne  @next
@wake:  call wake_readers
        jmp  leave_interrupt

on_vblank:
        enter_interrupt
        ldw  r0, [cursor_hidden]
        test r0, r0
        jeq  @cursor
        call hide_cursor
        jmp  @time
@cursor:
        call update_cursor
@time:  ldp  p0, [CLOCK]
        call bar_time
        jmp  leave_interrupt

; ---- Calls

; Choose what reading the terminal gives. It goes back to lines when the process ends.
; In: r0 = TERMINAL_LINES or TERMINAL_KEYS. Out: p0 = what it was, or an error.
do_terminal:
        cmp  r0, #TERMINAL_KEYS
        jgtu @wrong
        ldw  r2, [terminal_mode]
        stw  [terminal_mode], r0
        ldp  p2, [current]
        ldw  r0, [p2 + P_NUMBER]
        stw  [mode_owner], r0
        ext  p0, r2
        ret
@wrong: movp p0, #BAD_ARGUMENT
        ret

; Choose the job that may read the terminal, and that Control-C ends, except for the caller.
; In: r0 = job, or 0 for the caller's own.
do_foreground:
        ldp  p2, [current]
        test r0, r0
        jne  @job
        ldw  r0, [p2 + P_JOB]
@job:   stw  [foreground], r0
        ldw  r0, [p2 + P_NUMBER]
        stw  [terminal_owner], r0
        call wake_readers
        movp p0, #0
        ret

; The process that runs is about to end.
leave_terminal:
        ldp  p2, [current]
        ldw  r1, [p2 + P_NUMBER]
        mov  r0, #0
        ldw  r2, [mode_owner]
        cmp  r2, r1
        jne  @mode
        stw  [terminal_mode], r0
        stw  [mode_owner], r0
        stw  [cursor_hidden], r0
@mode:  ldw  r2, [terminal_reader]
        cmp  r2, r1
        jeq  stop_reading
        ret
