; The shell of Ooze: it reads commands and starts programs. docs/station/OOZE.md says what can be typed.
; With an argument, it reads them from that file.
        .console 3
        .title "shell"
        .id    "shell"
        .system "ooze"
        .reset start

        .include "../shared/tool.asm"

LINE_MOST  = 256
TOKENS     = 64
STAGES     = 8                          ; programs with `|` between them
TEXT_MOST  = 16384

; What a line is made of: addresses of words, and these.
THE_END    = 0
A_PIPE     = 1
TAKE_FROM  = 2
WRITE_TO   = 3
ADD_TO     = 4
BEHIND     = 5                          ; `&`
AND_THEN   = 6                          ; `;`

; A `*` or `?` that is not in quotes becomes one of these in a word.
ANY_TEXT   = 1
ANY_LETTER = 2

        .var line, LINE_MOST
        .var source, 2                  ; the stream with the commands
        .var from_file, 2               ; 1 if that is a file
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

start:  call take_arguments
        call next_argument
        jeq  @person
        movp p4, p0
        mov  r2, #OPEN_READ
        call ooze_open
        cmpp p0, #0
        jges @file
        movp p1, p0
        movp p0, p4
        call complain
        jmp  fail
@file:  stw  [source], r0
        mov  r0, #1
        stw  [from_file], r0
        jmp  @next
@person:
        mov  r0, #0
        call ooze_foreground
@next:  ldw  r0, [from_file]
        test r0, r0
        jne  @read
        call report_ended
        call prompt
@read:  call read_line
        jne  succeed                    ; the input has ended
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

; Read `line` from `source`. What does not fit is lost.
; Out: Z is set, or there is no more.
read_line:
        pushp p4
        movp p4, #line
@next:  ldw  r0, [source]
        movp p1, p4
        movp p2, #1
        call ooze_read
        cmpp p0, #0
        jles @end
        ldb  r0, [p4]
        cmp  r0, #10
        jeq  @have
        cmpp p4, #line + LINE_MOST - 2
        jeq  @next
        addp p4, #1
        jmp  @next
@end:   cmpp p4, #line                  ; the last line may have no end
        jne  @have
        popp p4
        mov  r0, #1
        test r0, r0
        ret
@have:  mov  r0, #10
        stb  [p4], r0
        mov  r0, #0
        stb  [p4 + 1], r0
        popp p4
        cmp  r0, r0
        ret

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
        cmp  r0, #'*'
        jne  @letter_wanted
        mov  r0, #ANY_TEXT
        jmp  @take
@letter_wanted:
        cmp  r0, #'?'
        jne  @take
        mov  r0, #ANY_LETTER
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
        ldw  r1, [from_file]
        test r1, r1
        jeq  @job
        mov  r0, #0                     ; all that a file starts is one job, with this shell
@job:   stw  [job], r0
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
        ldw  r0, [from_file]
        test r0, r0
        jne  @in_front
        ldw  r0, [job]
        call ooze_foreground
@in_front:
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
        ldw  r0, [from_file]
        test r0, r0
        jne  @done
        mov  r0, #0
        call ooze_foreground
        jmp  @done
@behind:
        ldw  r0, [from_file]
        test r0, r0
        jne  @done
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
        stw  [too_long], r0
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
        ldw  r0, [too_long]
        or   r11, r0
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
        push r2
        call take_signs
        pop  r2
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
        call take_signs
        stp  [command], p0
        ret
@argument:
        movp p1, p0
@look:  ldb  r4, [p1]
        addp p1, #1
        cmp  r4, #ANY_LETTER
        jgtu @look
        test r4, r4
        jne  find_names
add_argument:                           ; in: p0 = text
        ldp  p1, [texts_end]
        cmpp p1, #texts + TEXT_MOST - PATH_SIZE - NAME_SIZE
        jgtu @full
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
@done:  ret
@full:  ldw  r2, [too_long]
        test r2, r2
        jne  @done
        mov  r2, #1
        stw  [too_long], r2
        movp p0, #@too_long
        jmp  say
@too_long:
        .byte "That is too much for one command.\n", 0

; Turn the signs in a word back into `*` and `?`.
; In: p0 = word. Out: p0 stays.
take_signs:
        movp p1, p0
@next:  ldb  r4, [p1]
        mov  r5, #'*'
        cmp  r4, #ANY_TEXT
        jeq  @sign
        mov  r5, #'?'
        cmp  r4, #ANY_LETTER
        jne  @other
@sign:  stb  [p1], r5
@other: addp p1, #1
        test r4, r4
        jne  @next
        ret

        .var too_long, 2                ; 1 once the arguments do not fit
        .var pattern, 4                 ; the last name of a path with signs
        .var pattern_folder, PATH_SIZE + NAME_SIZE      ; what is before it, with its `/`
        .var pattern_end, 4             ; and where that ends
        .var last_found, NAME_SIZE      ; the name that was added last
        .var next_found, NAME_SIZE      ; the first one after it so far
        .var entry, ENTRY_SIZE

; Add the names that a word with signs fits, in their order. If there are none, the word stays as it is.
; In: p0 = word.
find_names:
        pushp p4
        push r10
        push r11
        movp p4, p0
        movp p1, p0                     ; split it at its last `/`
        movp p2, p0
@split: ldb  r0, [p1]
        addp p1, #1
        cmp  r0, #'/'
        jne  @not_yet
        movp p2, p1
@not_yet:
        test r0, r0
        jne  @split
        stp  [pattern], p2
        movp p0, p4
        movp p1, #pattern_folder
@copy:  cmpp p0, p2
        jeq  @copied
        ldb  r6, [p0]
        cmp  r6, #ANY_LETTER            ; signs only work in the last name
        jleu @none
        stb  [p1], r6
        addp p0, #1
        addp p1, #1
        jmp  @copy
@copied:
        stp  [pattern_end], p1
        mov  r0, #0
        stb  [p1], r0
        stb  [last_found], r0
        mov  r10, #0                    ; 1 once there was one
@again: movp p0, #pattern_folder
        ldb  r2, [p0]
        test r2, r2
        jne  @open
        movp p0, #@here
@open:  mov  r2, #OPEN_READ
        call ooze_open
        cmpp p0, #0
        jlts @none
        mov  r11, r0
        mov  r0, #0
        stb  [next_found], r0
@entry: mov  r0, r11
        movp p1, #entry
        call ooze_next
        cmpp p0, #0
        jles @first
        ldp  p0, [pattern]
        movp p1, #entry + ENTRY_NAME
        call fits
        jne  @entry
        movp p0, #entry + ENTRY_NAME    ; after the last one, and before the best so far
        movp p1, #last_found
        call same_text
        jleu @entry
        ldb  r2, [next_found]
        test r2, r2
        jeq  @better
        movp p0, #entry + ENTRY_NAME
        movp p1, #next_found
        call same_text
        jgeu @entry
@better:
        movp p0, #entry + ENTRY_NAME
        movp p1, #next_found
        call copy_text
        jmp  @entry
@first: mov  r0, r11
        call ooze_close
        ldb  r2, [next_found]
        test r2, r2
        jeq  @end
        mov  r10, #1
        movp p0, #next_found
        movp p1, #last_found
        call copy_text
        movp p0, #next_found
        ldp  p1, [pattern_end]
        call copy_text
        movp p0, #pattern_folder
        call add_argument
        ldp  p1, [pattern_end]
        mov  r0, #0
        stb  [p1], r0
        jmp  @again
@end:   test r10, r10
        jne  @done
@none:  movp p0, p4
        call take_signs
        call add_argument
@done:  pop  r11
        pop  r10
        popp p4
        ret
@here:  .byte ".", 0

; In: p0 = text, p1 = where to.
copy_text:
        ldb  r4, [p0]
        stb  [p1], r4
        addp p0, #1
        addp p1, #1
        test r4, r4
        jne  copy_text
        ret

; Whether a name fits a pattern.
; In: p0 = pattern, p1 = name. Out: Z is set if so.
fits:   movp p2, #0                     ; after the last ANY_TEXT, or 0
@next:  ldb  r6, [p0]
        cmp  r6, #ANY_TEXT
        jne  @letter
        addp p0, #1
        movp p2, p0
        movp p3, p1
        stp  [@from], p3
        jmp  @next
@letter:
        ldb  r7, [p1]
        test r7, r7
        jeq  @end
        cmp  r6, #ANY_LETTER
        jeq  @same
        cmp  r6, r7
        jeq  @same
        cmpp p2, #0
        jeq  @no
        movp p0, p2                     ; let ANY_TEXT take one more
        ldp  p1, [@from]
        addp p1, #1
        stp  [@from], p1
        jmp  @next
@same:  addp p0, #1
        addp p1, #1
        jmp  @next
@end:   test r6, r6
        ret
@no:    cmpp p1, #0
        ret
        .var @from, 4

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
        ldp  p0, [command]              ; a path, or a name in one of three folders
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
        call @start
        cmpp p0, #NOT_FOUND
        jne  @started
        movp p0, #@system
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
@system:
        .byte "/system/", 0             ; the shell itself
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
