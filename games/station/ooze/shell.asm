; The shell of Ooze: it reads commands and starts programs. docs/station/OOZE.md says what can be typed.
        .console 3
        .title "shell"
        .id    "shell"
        .system "ooze"
        .reset start

        .include "../shared/tool.asm"

LINE_MOST  = 256
TOKENS     = 64
STAGES     = 8                          ; programs with `|` between them
TEXT_MOST  = 1024

; What a line is made of: addresses of words, and these.
THE_END    = 0
A_PIPE     = 1
TAKE_FROM  = 2
WRITE_TO   = 3
ADD_TO     = 4
BEHIND     = 5                          ; `&`
AND_THEN   = 6                          ; `;`

        .var line, LINE_MOST
        .var line_bytes, 2              ; how many were read
        .var words, LINE_MOST + TOKENS  ; the words, each ending in 0
        .var tokens, TOKENS * 4 + 4
        .var token, 4                   ; the next one to look at

        .var record, RUN_SIZE
        .var command, 4                 ; the first word of a program, or 0
        .var texts, TEXT_MOST           ; its arguments
        .var texts_end, 4
        .var next_input, 2              ; the pipe that the next program reads, or NO_STREAM
        .var job, 2                     ; of the programs between `;`
        .var started, STAGES * 2        ; their numbers
        .var started_count, 2
        .var folder, PATH_SIZE
        .var program_path, PATH_SIZE * 2

start:  mov  r0, #0
        call ooze_foreground
@next:  call report_ended
        call prompt
        mov  r0, #INPUT
        movp p1, #line
        movp p2, #LINE_MOST - 1
        call ooze_read
        cmpp p0, #0
        jles succeed                    ; the input has ended
        addp p0, #line
        mov  r2, #0
        stb  [p0], r2
        call split_line
        test r0, r0
        jne  @next
        movp p0, #tokens
        stp  [token], p0
@command:
        call run_command
        ldp  p0, [token]
        ldp  p0, [p0]
        cmpp p0, #THE_END
        jne  @command
        jmp  @next

prompt: movp p0, #folder
        call ooze_get_folder
        movp p0, #@before
        call print
        movp p0, #folder
        call print
        movp p0, #@after
        call print
        jmp  flush
@before:
        .byte 11, 27, "[m", 27, "[32m", 0
@after: .byte "> ", 27, "[m", 0

; Say which programs in the background have ended.
report_ended:
        mov  r0, #0
        mov  r1, #1
        call ooze_wait
        cmpp p0, #0
        jles @done
        pushp p0
        movp p0, #@before
        call print
        popp p0
        call print_number
        movp p0, #@after
        call print
        jmp  report_ended
@done:  ret
@before:
        .byte 11, 27, "[90m[", 0
@after: .byte "] has ended", 27, "[m\n", 0

; ---- Reading a line

; Split `line` into `tokens`.
; Out: r0 = 0, or 1 if it makes no sense, which this has said.
split_line:
        pushp p4
        pushp p5
        pushp p6
        movp p4, #line
        movp p5, #words
        movp p6, #tokens
@next:  ldb  r0, [p4]
        cmpp p6, #tokens + TOKENS * 4
        jeq  @too_long
        addp p4, #1
        test r0, r0
        jeq  @end
        cmp  r0, #' '
        jleu @next
        cmp  r0, #'#'                   ; the rest is a comment
        jeq  @end
        movp p1, #0
        mov  r2, #A_PIPE
        cmp  r0, #'|'
        jeq  @sign
        mov  r2, #TAKE_FROM
        cmp  r0, #'<'
        jeq  @sign
        mov  r2, #BEHIND
        cmp  r0, #'&'
        jeq  @sign
        mov  r2, #AND_THEN
        cmp  r0, #';'
        jeq  @sign
        cmp  r0, #'>'
        jne  @word
        mov  r2, #WRITE_TO
        ldb  r0, [p4]
        cmp  r0, #'>'
        jne  @sign
        mov  r2, #ADD_TO
        addp p4, #1
@sign:  stp  [p6], p1
        addp p6, #4
        jmp  @next

@word:  stp  [p6], p5
        addp p6, #4
        subp p4, #1
        mov  r3, #0                     ; the quote that it is in, or 0
@letter:
        ldb  r0, [p4]
        test r0, r0
        jeq  @word_ends
        test r3, r3
        jne  @quoted
        cmp  r0, #' '
        jleu @word_ends
        movp p0, #@signs
@is_sign:
        ldb  r5, [p0]
        ldb  r4, [p4]
        cmp  r5, r4
        jeq  @word_ends
        addp p0, #1
        test r5, r5
        jne  @is_sign
        mov  r0, r4
        cmp  r0, #'\''
        jeq  @quote
        cmp  r0, #'"'
        jeq  @quote
@take:  stb  [p5], r0
        addp p5, #1
@skip:  addp p4, #1
        jmp  @letter
@quote: mov  r3, r0
        jmp  @skip
@quoted:
        cmp  r0, r3
        jne  @quoted_letter
        mov  r3, #0
        jmp  @skip
@quoted_letter:
        cmp  r0, #10                    ; the line ends first
        jeq  @no_quote
        jmp  @take
@word_ends:
        mov  r0, #0
        stb  [p5], r0
        addp p5, #1
        jmp  @next
@end:   movp p0, #THE_END
        stp  [p6], p0
        mov  r0, #0
        jmp  @done
@too_long:
        movp p0, #@too_long_text
        jmp  @say
@no_quote:
        movp p0, #@no_quote_text
@say:   call say
        mov  r0, #1
@done:  popp p6
        popp p5
        popp p4
        ret
@signs: .byte "|<>&;", 0
@too_long_text:
        .byte "That line has too many words.\n", 0
@no_quote_text:
        .byte "A quote has no end.\n", 0

; Say something in color.
; In: p0 = text.
say:    pushp p0
        movp p0, #@before
        call print
        popp p0
        call print
        movp p0, #@after
        call print
        jmp  flush
@before:
        .byte 27, "[31m", 0
@after: .byte 27, "[m", 0

; ---- Carrying it out

; Run what is up to the next `;`, `&` or the end.
; In: `token`. Out: `token`, after it.
run_command:
        push r8
        push r9
        mov  r0, #0
        stw  [started_count], r0
        mov  r0, #NEW_JOB
        stw  [job], r0
        mov  r0, #INPUT
        stw  [next_input], r0
@stage: call run_stage
        mov  r9, r0                     ; what came after it
        cmp  r9, #A_PIPE
        jeq  @stage
        ldw  r0, [next_input]
        call close_own
        ldw  r8, [started_count]
        test r8, r8
        jeq  @done
        cmp  r9, #BEHIND
        jeq  @behind
        ldw  r0, [job]
        call ooze_foreground
        mov  r8, #0
@wait:  mov  r0, r8
        shl  r0, #1
        ext  p0, r0
        addp p0, #started
        ldw  r0, [p0]
        mov  r1, #0
        call ooze_wait
        add  r8, #1
        ldw  r0, [started_count]
        cmp  r8, r0
        jne  @wait
        mov  r0, #0
        call ooze_foreground
        jmp  @done
@behind:
        movp p0, #@before
        call print
        ldw  r0, [job]
        ext  p0, r0
        call print_number
        movp p0, #@after
        call print
        call flush
@done:  pop  r9
        pop  r8
        ret
@before:
        .byte 27, "[90m[", 0
@after: .byte "]", 27, "[m\n", 0

; Close a stream that the shell opened for a program. Its own three stay.
; In: r0 = stream, or NO_STREAM.
close_own:
        cmp  r0, #ERRORS
        jleu @done
        cmp  r0, #NO_STREAM
        jne  ooze_close
@done:  ret

; Run one program: up to the next `|`, `;`, `&` or the end. After a mistake it is only skipped.
; Out: r0 = the sign after it, or 0 if there is none.
run_stage:
        pushp p4
        push r10
        push r11
        ldp  p4, [token]
        movp p0, #0
        stp  [command], p0
        movp p0, #texts
        stp  [texts_end], p0
        stp  [record + RUN_ARGUMENTS], p0
        mov  r0, #0
        stw  [record + RUN_COUNT], r0
        mov  r11, #0                    ; 1 after a mistake
        ldw  r0, [next_input]
        stw  [record + RUN_INPUT], r0
        mov  r0, #OUTPUT
        stw  [record + RUN_OUTPUT], r0
        mov  r0, #ERRORS
        stw  [record + RUN_ERRORS], r0
        mov  r0, #NO_STREAM
        stw  [next_input], r0
@next:  ldp  p0, [p4]
        cmpp p0, #THE_END
        jeq  @end
        addp p4, #4
        cmpp p0, #AND_THEN
        jgtu @word
        cmp  r0, #TAKE_FROM
        jeq  @open
        cmp  r0, #WRITE_TO
        jeq  @open
        cmp  r0, #ADD_TO
        jeq  @open
@end:   mov  r10, r0
        stp  [token], p4
        cmp  r10, #A_PIPE
        jne  @run
        call ooze_pipe
        cmpp p0, #0
        jlts @no_pipe
        stw  [next_input], r0
        ldw  r2, [record + RUN_OUTPUT]
        cmp  r2, #OUTPUT
        jne  @other_output
        stw  [record + RUN_OUTPUT], r1
        jmp  @run
@other_output:
        mov  r0, r1                     ; `>` comes before `|`, so nobody writes to the pipe
        call close_own
@run:   test r11, r11
        jne  @close
        call start_program
@close: ldw  r0, [record + RUN_INPUT]
        call close_own
        ldw  r0, [record + RUN_OUTPUT]
        call close_own
        mov  r0, r10
        pop  r11
        pop  r10
        popp p4
        ret
@no_pipe:
        movp p1, p0
        movp p0, #@pipe
        call complain
        mov  r11, #1
        jmp  @close

@word:  call take_word
        jmp  @next

@open:  mov  r2, #OPEN_READ             ; the next word is a file
        cmp  r0, #TAKE_FROM
        jeq  @mode
        mov  r2, #OPEN_REPLACE
        cmp  r0, #WRITE_TO
        jeq  @mode
        mov  r2, #OPEN_APPEND
@mode:  push r0
        ldp  p0, [p4]
        cmpp p0, #AND_THEN
        jleu @no_name
        addp p4, #4
        pushp p0
        call ooze_open
        popp p1
        pop  r4
        cmpp p0, #0
        jlts @not_open
        cmp  r4, #TAKE_FROM
        jeq  @input
        push r0
        ldw  r0, [record + RUN_OUTPUT]
        call close_own
        pop  r0
        stw  [record + RUN_OUTPUT], r0
        jmp  @next
@input: push r0
        ldw  r0, [record + RUN_INPUT]
        call close_own
        pop  r0
        stw  [record + RUN_INPUT], r0
        jmp  @next
@no_name:
        pop  r0
        movp p0, #@no_name_text
        call say
        mov  r11, #1
        jmp  @next
@not_open:
        movp p2, p0
        movp p0, p1
        movp p1, p2
        call complain
        mov  r11, #1
        jmp  @next
@pipe:  .byte "|", 0
@no_name_text:
        .byte "After < and > comes the name of a file.\n", 0

; Add a word to the program: its name, or an argument.
; In: p0 = word.
take_word:
        ldp  p1, [command]
        cmpp p1, #0
        jne  @argument
        stp  [command], p0
        ret
@argument:
        ldw  r2, [record + RUN_COUNT]
        add  r2, #1
        stw  [record + RUN_COUNT], r2
        ldp  p1, [texts_end]
@copy:  ldb  r4, [p0]
        stb  [p1], r4
        addp p0, #1
        addp p1, #1
        test r4, r4
        jne  @copy
        stp  [texts_end], p1
        ret

; Start `command`, or do it here if it is one of the shell's own.
; In: `record`.
start_program:
        ldp  p0, [command]
        cmpp p0, #0
        jeq  @done
        movp p1, #@cd
        call same_text
        jeq  change_folder
        ldp  p0, [command]
        movp p1, #@exit
        call same_text
        jeq  succeed
        ldw  r0, [job]
        stw  [record + RUN_JOB], r0
        ldp  p0, [command]              ; a path, or a name in one of two folders
        movp p1, p0
@look:  ldb  r4, [p1]
        cmp  r4, #'/'
        jeq  @run
        addp p1, #1
        test r4, r4
        jne  @look
        movp p0, #@own_programs
        call join_path
        call @start
        cmpp p0, #NOT_FOUND
        jne  @started
        movp p0, #@system_programs
        call join_path
@run:   call @start
@started:
        cmpp p0, #0
        jlts @wrong
        ldw  r1, [started_count]
        test r1, r1
        jne  @joined
        stw  [job], r0
@joined:
        ext  p1, r1
        shlp p1, #1
        addp p1, #started
        stw  [p1], r0
        ldw  r1, [started_count]
        cmp  r1, #STAGES - 1
        jeq  @done                      ; the shell does not wait for more
        add  r1, #1
        stw  [started_count], r1
@done:  ret
@wrong: cmpp p0, #NOT_FOUND
        jne  @other
        ldp  p0, [command]
        call print
        movp p0, #@unknown
        jmp  say
@other: movp p1, p0
        ldp  p0, [command]
        jmp  complain
@start: stp  [record + RUN_PATH], p0
        movp p0, #record
        jmp  ooze_run
@cd:    .byte "cd", 0
@exit:  .byte "exit", 0
@own_programs:
        .byte "/programs/", 0
@system_programs:
        .byte "/system/programs/", 0
@unknown:
        .byte " is not a program. Type help to see some.\n", 0

; In: p0 = a folder with `/` at its end. Out: p0 = the path of `command` in it.
join_path:
        movp p1, #program_path
        call @copy
        ldp  p0, [command]
        call @copy
        movp p0, #program_path
        ret
@copy:  ldb  r4, [p0]
        stb  [p1], r4
        test r4, r4
        jeq  @copied
        addp p0, #1
        addp p1, #1
        cmpp p1, #program_path + PATH_SIZE * 2 - 1
        jne  @copy
@copied:
        ret

; In: p0 and p1 = texts. Out: Z is set if they are the same.
same_text:
        ldb  r4, [p0]
        ldb  r5, [p1]
        cmp  r4, r5
        jne  @done
        addp p0, #1
        addp p1, #1
        test r4, r4
        jne  same_text
@done:  ret

change_folder:
        movp p0, #@outermost
        ldw  r2, [record + RUN_COUNT]
        test r2, r2
        jeq  @go
        movp p0, #texts
@go:    call ooze_set_folder
        cmpp p0, #0
        jeq  @done
        movp p1, p0
        movp p0, #texts
        jmp  complain
@done:  ret
@outermost:
        .byte "/", 0
