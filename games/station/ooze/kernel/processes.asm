; Programs that run at the same time, by turns that the timer gives them.
;
; Each has a stack of its own. To put one aside, its registers go on that stack as in an interrupt, and
; `reti` goes on with it later. A process in the kernel keeps the CPU until it blocks or leaves, so that
; two of them never change the kernel's tables at once. What an interrupt changes too, the kernel only
; changes after `di`.

PROCESSES  = 32                         ; with the first, which runs when no other can
STACK_SIZE = 8192

P_NUMBER    = 0
P_PARENT    = 2                         ; a number, or 0
P_JOB       = 4
P_STATE     = 6                         ; 0 or a STATE from ooze.asm
P_REASON    = 8                         ; what it waits for
P_KILLED    = 10                        ; 1 if it has to end when it leaves the kernel
P_FOR       = 12                        ; which one of that, 4 bytes
P_STACK     = 16                        ; the record of its stack, 12 bytes
P_IN_KERNEL = 28
P_RESULT    = 30
P_TIME      = 32
P_BASE      = 36                        ; where its program is, 4 bytes
P_ENDING    = 40
P_NAME      = 42
P_STREAMS   = 76                        ; addresses, or 0
P_FOLDER    = P_STREAMS + 4 * STREAMS_EACH
P_SIZE      = P_FOLDER + PATH_SIZE

NAME_SHOWN   = 32
STREAMS_EACH = 16

; Reasons. A process that waits for one of the first four can end there and then.
WAIT_TIME   = 1
WAIT_KEYS   = 2
WAIT_CHILD  = 3
WAIT_PIPE   = 4
WAIT_FILES  = 5
WAIT_DEVICE = 6
LAST_TO_END = 4

ALLOWED = 16                            ; the flags with interrupts on

        .var processes, PROCESSES * P_SIZE
        .var current, 4                 ; the address of the one that runs
        .var last_number, 2
        .var in_kernel, 2               ; 1 while the one that runs is in the kernel
        .var in_interrupt, 2
        .var switch_due, 2              ; 1 if another one should have its turn
        .var ticks, 4                   ; hundredths of a second since the start

; ---- Turns

        .macro enter_interrupt
        pushp p0
        pushp p1
        pushp p2
        pushp p3
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        mov  r0, #1
        stw  [in_interrupt], r0
        .endm

; Every handler ends here.
leave_interrupt:
        mov  r0, #0
        stw  [in_interrupt], r0
        ldw  r0, [in_kernel]
        test r0, r0
        jne  go_on
        ldw  r0, [switch_due]
        test r0, r0
        jne  put_aside
go_on:  popp p7
        popp p6
        popp p5
        popp p4
        popp p3
        popp p2
        popp p1
        popp p0
        reti

; Let others have their turn. This returns when it is the caller's again, with interrupts on.
; In: interrupts are off. All registers stay.
switch:
        push r0                         ; with the address to return to, this makes an interrupt's frame
        pushp p0
        pushp p1
        pushp p2
        pushp p3
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        ldp  p1, [STACK_POINTER]
        mov  r0, #ALLOWED
        stw  [p1 + 32], r0
put_aside:
        ldp  p4, [current]
        ldp  p0, [STACK_POINTER]
        stp  [p4 + P_STACK + STACK_NOW], p0
        ldw  r0, [in_kernel]
        stw  [p4 + P_IN_KERNEL], r0
choose:                                 ; in: p4 = the last one to run
        mov  r0, #0
        stw  [switch_due], r0
        mov  r1, #PROCESSES - 1
        movp p5, p4
@next:  addp p5, #P_SIZE
        cmpp p5, #processes + PROCESSES * P_SIZE
        jltu @look
        movp p5, #processes + P_SIZE
@look:  ldw  r0, [p5 + P_STATE]
        cmp  r0, #STATE_READY
        jeq  @found
        sub  r1, #1
        jne  @next
        movp p5, #processes             ; nobody: the first one sleeps
@found: stp  [current], p5
        ldw  r0, [p5 + P_IN_KERNEL]
        stw  [in_kernel], r0
        movp p6, p5
        addp p6, #P_STACK
        ldw  r1, [p5 + P_KILLED]
        test r1, r1
        jne  @killed
@back:  stp  [STACK], p6
        jmp  go_on
@killed:
        test r0, r0
        jeq  end_current
        ldw  r1, [p5 + P_REASON]
        sub  r1, #1
        cmp  r1, #LAST_TO_END
        jgeu @back
end_current:                            ; in: p5 = `current`, p6 = its stack's record
        ldp  p0, [p6 + STACK_HIGH]
        stp  [p6 + STACK_NOW], p0
        stp  [STACK], p6
        mov  r0, #1
        stw  [in_kernel], r0
        ei
        mov  r0, #RESULT_STOPPED
        jmp  do_exit

; Wait until something happens. The caller looks whether it already has, after `di`.
; In: interrupts are off, r0 = reason, p1 = which one. Out: interrupts are on. r0, p1, p2 and p3 change.
block:  ldp  p2, [current]
        stw  [p2 + P_REASON], r0
        stp  [p2 + P_FOR], p1
        mov  r0, #STATE_WAITING
        stw  [p2 + P_STATE], r0
        jmp  switch

; Go on with those that wait for something. Handlers of interrupts use this too.
; In: r0 = reason, p1 = which one. Changes r1, p2 and p3.
wake:   movp p3, #processes
        mov  r1, #PROCESSES
@next:  ldw  r4, [p3 + P_STATE]
        cmp  r4, #STATE_WAITING
        jne  @other
        ldw  r4, [p3 + P_REASON]
        cmp  r4, r0
        jne  @other
        ldp  p2, [p3 + P_FOR]
        cmpp p2, p1
        jne  @other
        call make_ready
@other: addp p3, #P_SIZE
        sub  r1, #1
        jne  @next
        ret

; In: p3 = a process that waits. Changes r4.
make_ready:
        mov  r4, #0
        stw  [p3 + P_REASON], r4
        mov  r4, #STATE_READY
        stw  [p3 + P_STATE], r4
        mov  r4, #1
        stw  [switch_due], r4
        ret

; Every call begins and ends with these. In between, nobody else runs unless the process blocks.
enter_kernel:
        push r0
        mov  r0, #1
        stw  [in_kernel], r0
        pop  r0
        ret
leave_kernel:                           ; the results are in r0 to r3
        di
        ldp  p2, [current]
        ldw  r6, [p2 + P_KILLED]
        test r6, r6
        jne  @end
        mov  r6, #0
        stw  [in_kernel], r6
        ldw  r6, [switch_due]
        test r6, r6
        jne  @switch
        ei
        ret
@switch:
        call switch
        ret
@end:   movp p5, p2
        movp p6, p2
        addp p6, #P_STACK
        jmp  end_current

on_timer:
        enter_interrupt
        ldp  p0, [ticks]
        addp p0, #1
        stp  [ticks], p0
        ldp  p3, [current]
        ldp  p1, [p3 + P_TIME]
        addp p1, #1
        stp  [p3 + P_TIME], p1
        movp p3, #processes
        mov  r8, #PROCESSES
@next:  ldw  r4, [p3 + P_STATE]
        cmp  r4, #STATE_WAITING
        jne  @other
        ldw  r4, [p3 + P_REASON]
        cmp  r4, #WAIT_TIME
        jne  @other
        ldp  p2, [p3 + P_FOR]
        cmpp p0, p2
        jltu @other
        call make_ready
@other: addp p3, #P_SIZE
        sub  r8, #1
        jne  @next
        mov  r0, #1
        stw  [switch_due], r0
        jmp  leave_interrupt

; ---- Starting

; The process that sleeps while no other can run, and the kernel's own, which starts the system.
start_processes:
        movp p4, #processes
        movp p0, #idle_stack
        stp  [p4 + P_STACK + STACK_LOW], p0
        addp p0, #IDLE_STACK_SIZE
        stp  [p4 + P_STACK + STACK_NOW], p0
        stp  [p4 + P_STACK + STACK_HIGH], p0
        stp  [current], p4
        call new_process
        movp p4, p0
        movp p0, #STACK_SIZE
        ldw  r2, [p4 + P_NUMBER]
        call allocate
        movp p1, #0
        movp p2, #first_process
        call prepare_stack
        movp p0, #@name
        movp p1, p4
        addp p1, #P_NAME
        movp p2, #5
        call copy_memory
        mov  r0, #STATE_READY
        stw  [p4 + P_STATE], r0
        ret
@name:  .byte "ooze", 0

; Find a place for a process. It has a number then, but does not run.
; Out: p0 = its address, or 0 if there are too many.
new_process:
        pushp p4
        movp p4, #processes + P_SIZE
@next:  ldw  r0, [p4 + P_STATE]
        test r0, r0
        jeq  @found
        addp p4, #P_SIZE
        cmpp p4, #processes + PROCESSES * P_SIZE
        jne  @next
        movp p0, #0
        jmp  @done
@found: movp p0, p4
        movp p1, #P_SIZE
        call clear_memory
@again: ldw  r0, [last_number]
        add  r0, #1
        cmp  r0, #30000
        jltu @fits
        mov  r0, #2                     ; 1 is the kernel's own
@fits:  stw  [last_number], r0
        call find_process
        jne  @again                     ; an old one still has it
        ldw  r0, [last_number]
        stw  [p4 + P_NUMBER], r0
        stw  [p4 + P_JOB], r0
        movp p0, p4
@done:  popp p4
        ret

; Out: p3 = the process with the number in r0, and Z is set if there is none. Changes r1 and p2.
find_process:
        movp p3, #processes + P_SIZE
@next:  ldw  r1, [p3 + P_STATE]
        test r1, r1
        jeq  @other
        ldw  r1, [p3 + P_NUMBER]
        cmp  r1, r0
        jeq  @found
@other: addp p3, #P_SIZE
        cmpp p3, #processes + PROCESSES * P_SIZE
        jne  @next
        ret
@found: mov  r1, #1
        test r1, r1
        ret

; Make a stack from which `go_on` starts a program. If it returns, it ends with the result in r0.
; In: p4 = process, p0 = lowest address of the stack, p1 = what the program finds in p1, p2 = where it
; starts, r6 = what it finds in r0.
prepare_stack:
        stp  [p4 + P_STACK + STACK_LOW], p0
        addp p0, #STACK_SIZE
        stp  [p4 + P_STACK + STACK_HIGH], p0
        pushp p4
        movp p4, #ooze_exit
        stp  [p0 - 4], p4
        stp  [p0 - 8], p2
        mov  r8, #ALLOWED
        stw  [p0 - 10], r8
        ext  p4, r6
        stp  [p0 - 14], p4
        stp  [p0 - 18], p1
        popp p4
        subp p0, #10 + 8 * 4
        stp  [p4 + P_STACK + STACK_NOW], p0
        ret

; ---- Calls

; End the process that runs.
; In: r0 = result. It never comes back.
do_exit:
        ldp  p4, [current]
        stw  [p4 + P_RESULT], r0
        mov  r0, #1
        stw  [p4 + P_ENDING], r0
        mov  r0, #0
        stw  [p4 + P_KILLED], r0
        call leave_files                ; if it failed in there
        call leave_terminal
        movp p5, p4
        mov  r12, #STREAMS_EACH
@stream:
        ldp  p0, [p5 + P_STREAMS]
        cmpp p0, #0
        jeq  @closed
        call close_stream
@closed:
        addp p5, #4
        sub  r12, #1
        jne  @stream
        ldw  r2, [p4 + P_NUMBER]
        call free_all                   ; with its stack, which nobody else gets before `choose`

        ldw  r2, [p4 + P_NUMBER]        ; its children lose their parent
        movp p3, #processes + P_SIZE
@child: ldw  r0, [p3 + P_PARENT]
        cmp  r0, r2
        jne  @other
        mov  r0, #0
        stw  [p3 + P_PARENT], r0
        ldw  r1, [p3 + P_STATE]
        cmp  r1, #STATE_ENDED
        jne  @other
        stw  [p3 + P_STATE], r0
@other: addp p3, #P_SIZE
        cmpp p3, #processes + PROCESSES * P_SIZE
        jne  @child

        di
        mov  r1, #0
        ldw  r0, [p4 + P_PARENT]
        test r0, r0
        jeq  @gone
        mov  r1, #STATE_ENDED
@gone:  stw  [p4 + P_STATE], r1
        ext  p1, r0
        mov  r0, #WAIT_CHILD
        call wake
        jmp  choose

; Wait for a child to end.
; In: r0 = its number, or 0 for any, r1 = 1 to only look. Out: p0 = its number, or 0 if it still runs,
; r2 = its result.
do_wait:
        push r8
        push r9
        pushp p5
        mov  r8, r0
        mov  r9, r1
@again: ldp  p5, [current]
        ldw  r10, [p5 + P_NUMBER]
        di
        mov  r1, #0                     ; children that it could be
        movp p3, #processes + P_SIZE
@next:  ldw  r0, [p3 + P_STATE]
        test r0, r0
        jeq  @other
        ldw  r0, [p3 + P_PARENT]
        cmp  r0, r10
        jne  @other
        test r8, r8
        jeq  @this
        ldw  r0, [p3 + P_NUMBER]
        cmp  r0, r8
        jne  @other
@this:  add  r1, #1
        ldw  r0, [p3 + P_STATE]
        cmp  r0, #STATE_ENDED
        jeq  @ended
@other: addp p3, #P_SIZE
        cmpp p3, #processes + PROCESSES * P_SIZE
        jne  @next
        test r1, r1
        jeq  @none
        test r9, r9
        jne  @runs
        mov  r0, #WAIT_CHILD
        ext  p1, r10
        call block
        jmp  @again
@ended: mov  r0, #0
        stw  [p3 + P_STATE], r0
        ldw  r2, [p3 + P_RESULT]
        ldw  r0, [p3 + P_NUMBER]
        mov  r1, #0
        jmp  @done
@runs:  movp p0, #0
        jmp  @done
@none:  movp p0, #NO_SUCH_PROCESS
@done:  ei
        popp p5
        pop  r9
        pop  r8
        ret

; In: r0 = number. Out: p0 = 0 or an error.
do_kill:
        cmp  r0, #1                     ; the kernel's own
        jleu @none
        call find_process
        jeq  @none
        ldw  r0, [p3 + P_STATE]
        cmp  r0, #STATE_ENDED
        jeq  @none
        di
        call kill
        ei
        movp p0, #0
        ret
@none:  movp p0, #NO_SUCH_PROCESS
        ret

; Make a process end as soon as it can: when it has its next turn, or when it has finished with a disk.
; In: p3 = process, and interrupts are off. Changes r4.
kill:   ldw  r4, [p3 + P_ENDING]
        test r4, r4
        jne  @done
        mov  r4, #1
        stw  [p3 + P_KILLED], r4
        ldw  r4, [p3 + P_STATE]
        cmp  r4, #STATE_WAITING
        jne  @done
        ldw  r4, [p3 + P_REASON]
        cmp  r4, #LAST_TO_END
        jgtu @done
        mov  r4, #STATE_READY           ; the reason stays, so that `choose` can see it
        stw  [p3 + P_STATE], r4
        mov  r4, #1
        stw  [switch_due], r4
@done:  ret

; In: p0 = hundredths of a second. 0 lets others go first.
do_sleep:
        cmpp p0, #0
        jeq  @turn
        ldp  p1, [ticks]
        addp p1, p0
        di
        mov  r0, #WAIT_TIME
        call block
        movp p0, #0
        ret
@turn:  mov  r2, #1
        stw  [switch_due], r2
        ret

do_time:
        ldp  p0, [ticks]
        ret

; Describe a process.
; In: r0 = which one, from 0, p1 = where the record goes. Out: p0 = 1, or 0 after the last.
do_processes:
        pushp p4
        pushp p5
        pushp p6
        movp p5, p1
        mov  r12, r0
        movp p2, #PROCESS_SIZE
        call check_memory
        jne  @wrong
        movp p4, #processes
@next:  addp p4, #P_SIZE
        cmpp p4, #processes + PROCESSES * P_SIZE
        jeq  @none
        ldw  r1, [p4 + P_STATE]
        test r1, r1
        jeq  @next
        sub  r12, #1
        jgeu @next                      ; it was not 0 yet
        ldw  r0, [p4 + P_NUMBER]
        stw  [p5 + PROCESS_NUMBER], r0
        ldw  r0, [p4 + P_PARENT]
        stw  [p5 + PROCESS_PARENT], r0
        ldw  r0, [p4 + P_JOB]
        stw  [p5 + PROCESS_JOB], r0
        ldw  r0, [p4 + P_STATE]
        stw  [p5 + PROCESS_STATE], r0
        ldp  p0, [p4 + P_TIME]
        stp  [p5 + PROCESS_TIME], p0
        ldw  r2, [p4 + P_NUMBER]
        call memory_of
        stp  [p5 + PROCESS_MEMORY], p0
        movp p0, p4
        addp p0, #P_NAME
        movp p1, p5
        addp p1, #PROCESS_NAME
        movp p2, #NAME_SHOWN
        call copy_memory
        movp p0, #1
        jmp  @done
@none:  movp p0, #0
        jmp  @done
@wrong: movp p0, #BAD_ARGUMENT
@done:  popp p6
        popp p5
        popp p4
        ret
