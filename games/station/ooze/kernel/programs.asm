; Loading a program and starting it. Its file is loaded whole, and the addresses in it are adjusted to
; where it is. Its memory then looks like this:
;
;   the program, its variables, its stack, a table with the addresses of its arguments, the arguments

PROGRAM = $1010000                      ; where the addresses in a program's file count from

HEAD_START     = 0
HEAD_MAGIC     = 8
HEAD_LENGTH    = 12                     ; the upper 3 bytes. The lowest is the console
HEAD_LIMIT     = 20
HEAD_ADDRESSES = $44
HEAD_COUNT     = $48
HEAD_SYSTEM    = $4C
HEAD_SIZE      = 128

ARGUMENTS_MOST = 32768                  ; bytes

        .var run, RUN_SIZE              ; what the caller asked for
        .var run_stream, 4
        .var run_head, HEAD_SIZE
        .var run_text, 4                ; bytes of the arguments
        .var run_stack, 4               ; from the start of its memory to its stack

; Start a program.
; In: p0 = address of a RUN record. Out: p0 = the number of its process, or an error.
do_run: pushp p4
        pushp p5
        pushp p6
        pushp p7
        movp p1, p0
        movp p2, #RUN_SIZE
        call check_memory
        movp p0, #BAD_ARGUMENT
        jne  @out
        call lock_files
        movp p0, p1
        movp p1, #run
        call copy_memory
        movp p7, #0                     ; the address of its memory
        ldp  p0, [run + RUN_PATH]
        mov  r2, #OPEN_READ
        call open_stream
        cmpp p0, #0
        jlts @end
        stp  [run_stream], p0
        ldw  r2, [p0 + S_KIND]
        movp p5, #IS_A_FOLDER
        cmp  r2, #A_FILE
        jne  @close

        movp p5, #NOT_A_PROGRAM
        movp p1, #run_head
        movp p2, #HEAD_SIZE
        call read_file
        cmpp p0, #HEAD_SIZE
        jne  @close
        ldp  p0, [run_head + HEAD_MAGIC]
        cmpp p0, #$4D494C53             ; "SLIM"
        jne  @close
        ldp  p0, [run_head + HEAD_SYSTEM]
        cmpp p0, #$657A6F6F             ; "ooze"
        jne  @close
        ldp  p0, [run_head + HEAD_SYSTEM + 4]
        cmpp p0, #0
        jne  @close
        ldp  p0, [run_head + HEAD_LENGTH]
        shrp p0, #8
        ldp  p1, [run_stream]
        ldp  p1, [p1 + S_BYTES]
        cmpp p0, p1
        jne  @close

        movp p5, #BAD_ARGUMENT          ; measure its arguments
        ldp  p0, [run + RUN_ARGUMENTS]
        ldw  r7, [run + RUN_COUNT]
        movp p1, p0
@argument:
        test r7, r7
        jeq  @measured
@letter:
        ldb  r6, [p1]
        addp p1, #1
        test r6, r6
        jne  @letter
        sub  r7, #1
        jmp  @argument
@measured:
        subp p1, p0
        addp p1, #1
        and  r2, #$FFFE
        cmpp p1, #ARGUMENTS_MOST
        jgtu @close
        stp  [run_text], p1

        ldp  p0, [run_head + HEAD_LIMIT]
        subp p0, #PROGRAM
        ldp  p1, [run_stream]           ; its list of addresses can be longer than its variables
        ldp  p1, [p1 + S_BYTES]
        cmpp p0, p1
        jgeu @larger
        movp p0, p1
@larger:
        addp p0, #15
        and  r0, #$FFF0
        stp  [run_stack], p0
        movp p5, #TOO_MANY
        call new_process
        cmpp p0, #0
        jeq  @close
        movp p4, p0
        movp p5, #NO_MEMORY
        ldp  p0, [run_stack]
        addp p0, #STACK_SIZE
        ldp  p1, [run_text]
        addp p0, p1
        ldw  r2, [run + RUN_COUNT]
        ext  p1, r2
        shlp p1, #2
        addp p0, p1
        ldw  r2, [p4 + P_NUMBER]
        call allocate
        cmpp p0, #0
        jeq  @close
        movp p7, p0
        stp  [p4 + P_BASE], p7

        ldp  p0, [run_stream]           ; the whole file
        movp p1, #0
        stp  [p0 + S_POSITION], p1
        ldp  p2, [p0 + S_BYTES]
        movp p1, p7
        call read_file
        call @adjust
        movp p5, #NOT_A_PROGRAM
        jne  @close

        ldp  p0, [run + RUN_ARGUMENTS]  ; the arguments, and a table of them
        ldp  p5, [run_stack]
        addp p5, #STACK_SIZE
        addp p5, p7                     ; the table
        ldw  r7, [run + RUN_COUNT]
        ext  p1, r7
        shlp p1, #2
        addp p1, p5
        movp p6, p5
@next:  test r7, r7
        jeq  @filled
        stp  [p6], p1
        addp p6, #4
@copy:  ldb  r4, [p0]
        stb  [p1], r4
        addp p0, #1
        addp p1, #1
        test r4, r4
        jne  @copy
        sub  r7, #1
        jmp  @next
@filled:
        ldp  p2, [p7 + HEAD_START]
        ldp  p0, [run_stack]
        addp p0, p7
        movp p1, p5
        ldw  r6, [run + RUN_COUNT]
        call prepare_stack

        ldp  p5, [current]
        ldw  r0, [p5 + P_NUMBER]
        stw  [p4 + P_PARENT], r0
        ldw  r0, [run + RUN_JOB]
        cmp  r0, #NEW_JOB
        jeq  @folder                    ; it has its own number as its job already
        test r0, r0
        jne  @job
        ldw  r0, [p5 + P_JOB]
@job:   stw  [p4 + P_JOB], r0
@folder:
        movp p0, p5
        addp p0, #P_FOLDER
        movp p1, p4
        addp p1, #P_FOLDER
        movp p2, #PATH_SIZE
        call copy_memory
        ldp  p0, [last_name]
        movp p1, p4
        addp p1, #P_NAME
        mov  r7, #NAME_SHOWN - 1
@name:  ldb  r6, [p0]
        stb  [p1], r6
        addp p0, #1
        addp p1, #1
        test r6, r6
        jeq  @named
        sub  r7, #1
        jne  @name
@named: movp p6, #0
@stream:                                ; its three streams are the caller's
        movp p0, #run + RUN_INPUT
        addp p0, p6
        ldw  r0, [p0]
        cmp  r0, #NO_STREAM
        jeq  @without
        call stream_of
        jlts @bad_stream
        ldw  r2, [p0 + S_USERS]
        add  r2, #1
        stw  [p0 + S_USERS], r2
        movp p1, p6
        addp p1, p6
        addp p1, p4
        stp  [p1 + P_STREAMS], p0
@without:
        addp p6, #2
        cmpp p6, #6
        jne  @stream
        mov  r0, #STATE_READY
        stw  [p4 + P_STATE], r0
        ldw  r5, [p4 + P_NUMBER]
        ext  p5, r5
        movp p7, #0
        jmp  @close

@bad_stream:                            ; let go of those before it
        movp p6, #0
@let_go:
        movp p1, p6
        addp p1, p4
        ldp  p0, [p1 + P_STREAMS]
        cmpp p0, #0
        jeq  @none
        ldw  r2, [p0 + S_USERS]
        sub  r2, #1
        stw  [p0 + S_USERS], r2
@none:  addp p6, #4
        cmpp p6, #12
        jne  @let_go
        movp p5, #NO_SUCH_STREAM
@close:                                 ; p5 = the result, p7 = memory that nobody needs, or 0
        ldp  p0, [run_stream]
        mov  r2, #0
        stw  [p0 + S_KIND], r2          ; it was only read
        cmpp p7, #0
        jeq  @kept
        movp p0, p7
        ldw  r2, [p4 + P_NUMBER]
        call free
@kept:  movp p0, p5
@end:   call unlock_files
@out:   popp p7
        popp p6
        popp p5
        popp p4
        ret

; Adjust the addresses in a program, and make the list of them zeros, as its variables are there.
; In: p7 = its memory. Out: Z is set if the list makes sense.
@adjust:
        pushp p4
        pushp p5
        movp p4, p7
        subp p4, #PROGRAM               ; how much further on it is
        ldp  p5, [p7 + HEAD_ADDRESSES]
        ldp  p3, [p7 + HEAD_COUNT]
        ldp  p1, [run_stream]
        ldp  p1, [p1 + S_BYTES]         ; the list is the end of the file
        movp p2, p3
        shlp p2, #2
        addp p2, p5
        cmpp p1, p2
        jne  @adjusted
        cmpp p5, p1
        jgtu @adjusted
        movp p2, p5
        addp p2, p7                     ; the list
@one:   cmpp p3, #0
        jeq  @clear
        ldp  p0, [p2]
        addp p2, #4
        subp p3, #1
        cmpp p0, p5
        jgeu @wrong
        addp p0, p7
        ldp  p1, [p0]
        addp p1, p4
        stp  [p0], p1
        jmp  @one
@clear: movp p0, p5
        addp p0, p7
        ldp  p1, [run_stream]
        ldp  p1, [p1 + S_BYTES]
        subp p1, p5
        call clear_memory
        cmp  r0, r0
        jmp  @adjusted
@wrong: mov  r0, #1
        test r0, r0
@adjusted:
        popp p5
        popp p4
        ret
