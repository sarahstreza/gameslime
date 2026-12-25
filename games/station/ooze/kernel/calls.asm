; The calls of Ooze, in the order of their addresses in ooze.asm.

        .macro service routine
        call enter_kernel
        call \routine
        jmp  leave_kernel
        .endm

SERVICE_SIZE = 18                       ; bytes in each of these
CALL_PLACES  = 128                      ; how many calls there can be

services:
        service do_exit
        service do_run
        service do_wait
        service do_kill
        service do_sleep
        service do_time
        service do_processes
        service do_allocate
        service do_free
        service do_open
        service do_close
        service do_read
        service do_write
        service do_seek
        service do_next
        service do_status
        service do_make_folder
        service do_remove
        service do_rename
        service do_mark
        service do_set_folder
        service do_get_folder
        service do_disk
        service do_pipe
        service do_terminal
        service do_foreground
        service do_error_text
        service do_exchange
        service do_format
        service do_channel
        service do_send
        service do_receive
        service do_network
unknown_call:
        movp p0, #UNKNOWN_CALL
        ret

; Put a jump to each of them where programs call it. The other places say that they are not known, so that
; a program can ask an older Ooze what it can do.
start_calls:
        movp p0, #OOZE
        movp p1, #services
        mov  r6, #CALL_PLACES
@next:  mov  r7, #$00C0                 ; `jmp`
        stw  [p0], r7
        stw  [p0 + 2], r2
        stw  [p0 + 4], r3
        addp p0, #8
        cmpp p1, #unknown_call
        jeq  @last
        addp p1, #SERVICE_SIZE
@last:  sub  r6, #1
        jne  @next
        ret

; In: p0 = an error. Out: p0 = address of what it means.
do_error_text:
        negp p0
        cmpp p0, #(error_texts_end - error_texts) / 4
        jltu @known
        movp p0, #0
@known: shlp p0, #2
        addp p0, #error_texts
        ldp  p0, [p0]
        ret

error_texts:
        .long text_nothing_wrong
        .long text_not_found
        .long text_is_a_folder
        .long text_not_a_folder
        .long text_exists
        .long text_not_empty
        .long text_disk_full
        .long text_read_only
        .long text_in_use
        .long text_not_a_program
        .long text_no_memory
        .long text_too_many
        .long text_no_such_stream
        .long text_no_such_process
        .long text_bad_name
        .long text_bad_argument
        .long text_other_disk
        .long text_unknown_call
error_texts_end:
text_nothing_wrong:   .byte "Something went wrong", 0
text_not_found:       .byte "There is no such file or folder", 0
text_is_a_folder:     .byte "It is a folder", 0
text_not_a_folder:    .byte "It is not a folder", 0
text_exists:          .byte "That name is taken", 0
text_not_empty:       .byte "The folder is not empty", 0
text_disk_full:       .byte "The disk is full", 0
text_read_only:       .byte "The disk cannot be changed", 0
text_in_use:          .byte "It is in use", 0
text_not_a_program:   .byte "It is not a program for Ooze", 0
text_no_memory:       .byte "There is not enough memory", 0
text_too_many:        .byte "There are too many", 0
text_no_such_stream:  .byte "There is no such stream", 0
text_no_such_process: .byte "There is no such process", 0
text_bad_name:        .byte "A name is not possible, or too long", 0
text_bad_argument:    .byte "A number or an address makes no sense", 0
text_other_disk:      .byte "It is on another disk", 0
text_unknown_call:    .byte "This Ooze is too old for that", 0
