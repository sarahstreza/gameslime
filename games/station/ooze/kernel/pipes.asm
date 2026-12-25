; Pipes: what one process writes, another reads. The two streams of a pipe share its record, which is a
; block of the kernel's memory.

PIPE_IN      = 0                        ; bytes ever written, and read, both counted in 16 bits
PIPE_OUT     = 2
PIPE_READS   = 4                        ; 1 as long as somebody can read
PIPE_WRITES  = 6
PIPE_BYTES   = 8
PIPE_ROOM    = 4096                     ; a power of 2

; Out: r0 = number of the stream to read from, r1 = of the one to write to, or p0 = an error.
do_pipe:
        pushp p4
        pushp p5
        pushp p6
        movp p0, #PIPE_BYTES + PIPE_ROOM
        mov  r2, #KERNEL
        call allocate
        cmpp p0, #0
        jeq  @memory
        movp p4, p0
        mov  r0, #1
        stw  [p4 + PIPE_READS], r0
        stw  [p4 + PIPE_WRITES], r0
        mov  r0, #CAN_READ
        call @end_of
        jlts @none
        movp p5, p0
        mov  r12, r2
        mov  r0, #CAN_WRITE
        call @end_of
        jlts @one
        mov  r0, r12
        mov  r1, r2
        jmp  @done
@one:   movp p6, p0
        mov  r0, #0
        stw  [p5 + S_KIND], r0
        ldp  p1, [current]
        addp p1, #P_STREAMS
@find:  ldp  p2, [p1]
        addp p1, #4
        cmpp p2, p5
        jne  @find
        movp p2, #0
        stp  [p1 - 4], p2
        movp p0, p6
@none:  movp p5, p0
        movp p0, p4
        mov  r2, #KERNEL
        call free
        movp p0, p5
        jmp  @done
@memory:
        movp p0, #NO_MEMORY
@done:  popp p6
        popp p5
        popp p4
        ret

; In: r0 = mode, p4 = pipe. Out: p0 = a stream, r2 = its number, and N is clear, or p0 = an error.
@end_of:
        push r0
        call new_stream
        pop  r6
        cmpp p0, #0
        jlts @no
        mov  r4, #A_PIPE
        stw  [p0 + S_KIND], r4
        stw  [p0 + S_MODE], r6
        stp  [p0 + S_PIPE], p4
        pushp p0
        call number_stream
        movp p1, p0
        popp p0
        cmpp p1, #0
        jges @no
        mov  r4, #0
        stw  [p0 + S_KIND], r4
        movp p0, p1
        cmpp p0, #0
@no:    ret

; In: p0 = stream, p1 = where to, p2 = how many bytes. Out: p0 = how many it was, 0 if nobody writes any
; more.
read_pipe:
        pushp p4
        pushp p5
        ldp  p4, [p0 + S_PIPE]
        cmpp p2, #0
        jeq  @end
@again: ldw  r0, [p4 + PIPE_IN]
        ldw  r6, [p4 + PIPE_OUT]
        sub  r0, r6
        jne  @some
        ldw  r0, [p4 + PIPE_WRITES]
        test r0, r0
        jeq  @end
        call wait_for_pipe
        jmp  @again
@some:  ext  p5, r0                     ; at most what is there, up to where it starts again
        cmpp p5, p2
        jleu @fits
        movp p5, p2
@fits:  and  r6, #PIPE_ROOM - 1
        ext  p3, r6
        movp p0, #PIPE_ROOM
        subp p0, p3
        cmpp p5, p0
        jleu @copy
        movp p5, p0
@copy:  movp p0, p4
        addp p0, p3
        addp p0, #PIPE_BYTES
        movp p2, p5
        call copy_memory
        ldw  r0, [p4 + PIPE_OUT]
        add  r0, r10
        stw  [p4 + PIPE_OUT], r0
        call wake_pipe
        movp p0, p5
        jmp  @done
@end:   movp p0, #0
@done:  popp p5
        popp p4
        ret

; In: p0 = stream, p1 = from where, p2 = how many bytes. Out: p0 = the same number. If nobody reads any
; more, the process ends.
write_pipe:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        ldp  p4, [p0 + S_PIPE]
        movp p5, p1
        movp p6, p2
        pushp p2
@next:  cmpp p6, #0
        jeq  @done
        ldw  r0, [p4 + PIPE_READS]
        test r0, r0
        jeq  @nobody
        ldw  r1, [p4 + PIPE_IN]
        ldw  r0, [p4 + PIPE_OUT]
        add  r0, #PIPE_ROOM
        sub  r0, r1
        jne  @some
        call wait_for_pipe
        jmp  @next
@some:  ext  p7, r0                     ; at most the room, up to where it starts again
        and  r1, #PIPE_ROOM - 1
        ext  p1, r1
        movp p0, #PIPE_ROOM
        subp p0, p1
        cmpp p7, p0
        jleu @fits
        movp p7, p0
@fits:  cmpp p7, p6
        jleu @copy
        movp p7, p6
@copy:  addp p1, p4
        addp p1, #PIPE_BYTES
        movp p0, p5
        movp p2, p7
        call copy_memory
        addp p5, p7
        subp p6, p7
        ldw  r0, [p4 + PIPE_IN]
        add  r0, r14
        stw  [p4 + PIPE_IN], r0
        call wake_pipe
        jmp  @next
@nobody:
        mov  r0, #RESULT_STOPPED
        jmp  do_exit
@done:  popp p0
        popp p7
        popp p6
        popp p5
        popp p4
        ret

; In: p4 = pipe. Changes nothing but r0.
wait_for_pipe:
        pushp p1
        pushp p2
        pushp p3
        di
        mov  r0, #WAIT_PIPE
        movp p1, p4
        call block
        popp p3
        popp p2
        popp p1
        ret

wake_pipe:                              ; in: p4 = pipe
        mov  r0, #WAIT_PIPE
        movp p1, p4
        jmp  wake

; Nobody has this end any more.
; In: p0 = stream.
close_pipe:
        pushp p4
        ldp  p4, [p0 + S_PIPE]
        mov  r2, #0
        ldw  r1, [p0 + S_MODE]
        cmp  r1, #CAN_READ
        jne  @writes
        stw  [p4 + PIPE_READS], r2
        jmp  @look
@writes:
        stw  [p4 + PIPE_WRITES], r2
@look:  call wake_pipe
        ldw  r0, [p4 + PIPE_READS]
        ldw  r1, [p4 + PIPE_WRITES]
        or   r0, r1
        jne  @done
        movp p0, p4
        mov  r2, #KERNEL
        call free
@done:  popp p4
        ret
