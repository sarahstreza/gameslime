; The kernel of Ooze, the operating system of Slime Station 1. On a disk it is `system/start`, which the
; BIOS starts. docs/station/OOZE.md says what it does for programs.
;
;   processes.asm   programs that take turns, how they start waiting and how they end
;   programs.asm    loading a program from its file
;   memory.asm      which memory belongs to whom
;   disk.asm        clusters, the table of a disk, and the lock for all of that
;   files.asm       paths, folders and files
;   pipes.asm       pipes
;   network.asm     channels, for messages to other computers
;   terminal.asm    the screen and the keyboard
;   line.asm        typing a line
;   calls.asm       the table of calls
        .console 3
        .title "Ooze"
        .id    "ooze"
        .reset start

WORK_RAM         = $1000000
TICKS_PER_SECOND = 100
FAULT_STACK_SIZE = 4096
IDLE_STACK_SIZE  = 1024

        .include "../../shared/ooze.asm"
        .include "../../shared/keys.asm"
        .include "../../shared/machine.asm"
        .include "../../../2/shared/sound.asm"
        .include "../../../2/shared/instruments.asm"
        .include "calls.asm"
        .include "processes.asm"
        .include "programs.asm"
        .include "memory.asm"
        .include "disk.asm"
        .include "files.asm"
        .include "pipes.asm"
        .include "network.asm"
        .include "terminal.asm"
        .include "line.asm"

        .var idle_stack, IDLE_STACK_SIZE
        .var fault_stack, FAULT_STACK_SIZE
        .var fault_text, 160
        .var started_from, 2            ; the port, from 1

idle_stack_record:
        .long idle_stack + IDLE_STACK_SIZE, idle_stack, idle_stack + IDLE_STACK_SIZE
fault_stack_record:
        .long fault_stack + FAULT_STACK_SIZE, fault_stack, fault_stack + FAULT_STACK_SIZE

start:  stw  [started_from], r0         ; the BIOS says so
        movp p0, #idle_stack_record
        stp  [STACK], p0
        movp p0, #fault_stack_record
        stp  [FAULT_STACK], p0
        movp p0, #on_fault
        stp  [HANDLER_FAULT], p0
        movp p0, #on_vblank
        stp  [HANDLER_VBLANK], p0
        movp p0, #on_timer
        stp  [HANDLER_TIMER], p0
        movp p0, #on_key_events
        stp  [HANDLER_KEYS], p0
        movp p0, #on_device
        stp  [HANDLER_DEVICES], p0
        call open_screen
        call load_logo
        mov  r0, #1
        movp p1, #bar_title
        call bar_print
        call start_memory
        call start_calls
        call start_terminal
        call start_network
        call start_processes
        mov  r0, #LINES_PER_SECOND / TICKS_PER_SECOND
        stw  [TIMER], r0
        mov  r0, #INT_VBLANK + INT_TIMER + INT_KEYS + INT_DEVICES
        stw  [INT_ENABLE], r0
        ei
@sleep: wait                            ; while no process can run
        jmp  @sleep

; The kernel's own process: it finds the disks, runs `/first` if there is one, and then the
; shell again and again.
first_process:
        call enter_kernel
        movp p0, #version
        call show_machine
        call choose_ink
        ldp  p4, [current]
        ldp  p0, [terminal_stream]
        stp  [p4 + P_STREAMS], p0
        stp  [p4 + P_STREAMS + 4], p0
        stp  [p4 + P_STREAMS + 8], p0
        mov  r2, #3
        stw  [p0 + S_USERS], r2
        ldw  r0, [started_from]
        call lock_files
        call find_disks
        call unlock_files
        di                              ; what came before there were interrupts
        call drive_adapter
        ei
        call leave_kernel
        movp p0, #own_first_program     ; most disks have none
        call ooze_run
        cmpp p0, #0
        jlts @again
        mov  r1, #0
        call ooze_wait
@again: movp p0, #first_program
        call ooze_run
        cmpp p0, #0
        jlts @cannot
        mov  r1, #0
        call ooze_wait
        jmp  @again
@cannot:
        call ooze_error_text
        pushp p0
        movp p0, #cannot_start
        call show_text
        popp p0
        call show_text
        movp p0, #200
        call ooze_sleep
        movp p0, #new_line
        call show_text
        jmp  @again

first_program:
        .long first_path, 0
        .word 0, NEW_JOB, INPUT, OUTPUT, ERRORS
own_first_program:
        .long own_first_path, 0
        .word 0, NEW_JOB, INPUT, OUTPUT, ERRORS

; ---- Mistakes

; A program did what no program can do. It ends, and the others go on.
on_fault:
        ldp  p0, [FAULT_PC]
        ldp  p4, [current]
        ldp  p1, [p4 + P_BASE]          ; the address as in the program's .map file
        cmpp p0, p1                     ; one in the kernel stays
        jltu @known
        subp p0, p1
        addp p0, #PROGRAM
@known: movp p7, p0
        movp p1, #fault_text
@skip:  ldw  r0, [FAULT_TEXT]           ; `stopped: `
        cmp  r0, #' '
        jne  @skip
@next:  ldw  r0, [FAULT_TEXT]           ; and the rest of the first line
        cmp  r0, #10
        jeq  @end
        test r0, r0
        jeq  @end
        stb  [p1], r0
        addp p1, #1
        cmpp p1, #fault_text + 159
        jne  @next
@end:   mov  r0, #0
        stb  [p1], r0
        ldw  r0, [in_interrupt]
        test r0, r0
        jne  @kernel
        cmpp p4, #processes
        jeq  @kernel
        ldw  r0, [p4 + P_ENDING]
        test r0, r0
        jne  @kernel
        mov  r0, #1
        stw  [FAULT_DONE], r0
        stw  [in_kernel], r0
        movp p6, p4                     ; go on with its own stack, from the start
        addp p6, #P_STACK
        ldp  p0, [p6 + STACK_HIGH]
        stp  [p6 + STACK_NOW], p0
        stp  [STACK], p6
        ei
        movp p0, #fault_starts
        call show_text
        movp p0, p4
        addp p0, #P_NAME
        call show_text
        movp p0, #fault_at
        call show_text
        movp p0, p7
        call show_address
        movp p0, #fault_why
        call show_text
        movp p0, #fault_text
        call show_text
        movp p0, #fault_ends
        call show_text
        mov  r0, #RESULT_STOPPED
        jmp  do_exit
@kernel:
        movp p0, #fault_text
; Nothing can go on.
; In: p0 = why.
panic:  di
        pushp p0
        movp p0, #panic_starts
        call show_text
        popp p0
        call show_text
        movp p0, #panic_ends
        call show_text
@stop:  jmp  @stop

; Write an address in hexadecimal.
; In: p0 = address.
show_address:
        pushp p4
        push r10
        movp p4, p0
        mov  r10, #7                    ; digits
        shlp p4, #4
@next:  movp p0, p4
        shrp p0, #28
        shlp p4, #4
        add  r0, #'0'
        cmp  r0, #'9'
        jleu @digit
        add  r0, #'A' - '9' - 1
@digit: call show_byte
        sub  r10, #1
        jne  @next
        pop  r10
        popp p4
        ret

bar_title:    .byte "Ooze", 0
version:      .byte "Ooze 1. Type help to see what it can do", 0
first_path:   .byte "/system/shell", 0
own_first_path: .byte "/first", 0
cannot_start: .byte "system/shell cannot start: ", 0
new_line:     .byte "\n", 0
fault_starts: .byte 11, 27, "[91m", 0
fault_at:     .byte " stopped at $", 0
fault_why:    .byte ": ", 0
fault_ends:   .byte ".", 27, "[m\n", 0
panic_starts: .byte 11, 27, "[91mOoze has to stop: ", 0
panic_ends:   .byte ".\nSwitch the computer off and on.", 0

        .var kernel_end, 2              ; the last variable: other memory starts after it
