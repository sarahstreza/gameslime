; What the disk of Slime Station 1 starts until there is Ooze: a few commands to type. It is the file
; `system/start` on that disk.
        .console 3
        .title "First system"
        .id    "system"
        .reset start
        .vblank on_vblank

TICKS_PER_SECOND = 100
STACK_SIZE       = 4096

        .include "../shared/keys.asm"
        .include "../shared/machine.asm"
        .include "../shared/clock.asm"
        .include "../shared/files.asm"
        .include "../../2/shared/sound.asm"
        .include "../../2/shared/instruments.asm"

        .var ticks, 4                   ; hundredths of a second since the start
        .var main_stack, STACK_SIZE
        .var fault_stack, STACK_SIZE
        .var arguments, 4               ; what follows a command's name
        .var next_note, 4               ; in a tune, or 0
        .var tune_frame, 2
        .var started_from, 2            ; the port, from 1
        .var note_text, CLUSTER_SIZE

stack_record:
        .long main_stack + STACK_SIZE, main_stack, main_stack + STACK_SIZE
fault_stack_record:
        .long fault_stack + STACK_SIZE, fault_stack, fault_stack + STACK_SIZE

start:  stw  [started_from], r0         ; the BIOS says so
        movp p0, #stack_record
        stp  [STACK], p0
        movp p0, #fault_stack_record
        stp  [FAULT_STACK], p0
        movp p0, #on_fault
        stp  [HANDLER_FAULT], p0
        movp p0, #on_timer
        stp  [HANDLER_TIMER], p0
        movp p0, #on_keys
        stp  [HANDLER_KEYS], p0
        mov  r0, #LINES_PER_SECOND / TICKS_PER_SECOND
        stw  [TIMER], r0
        mov  r0, #180
        stw  [ECHO_DELAY], r0
        mov  r0, #90
        stw  [ECHO_FEEDBACK], r0
        stw  [ECHO_DAMP], r0
        mov  r0, #128
        stw  [ECHO_LEFT], r0
        stw  [ECHO_RIGHT], r0
        call open_screen
        call load_logo
        mov  r0, #1
        movp p1, #bar_title
        call bar_print
        mov  r0, #INT_VBLANK + INT_TIMER + INT_KEYS
        stw  [INT_ENABLE], r0
        ei
        call about
        movp p0, #start_tune
        call play_tune
        movp p0, #try_help
        call print

; Read commands and carry them out.
shell:  mov  r0, #GREEN_INK
        stw  [ink], r0
        mov  r0, #'>'
        call put_char
        mov  r0, #' '
        call put_char
        mov  r0, #WHITE_INK
        stw  [ink], r0
        call read_line
        movp p0, #typed
        call run_command
        jmp  shell

; Find a command and carry it out.
; In: p0 = text, a name and perhaps more after spaces.
run_command:
        pushp p4
        pushp p5
@space: ldb  r2, [p0]                   ; skip spaces before the name
        cmp  r2, #' '
        jne  @start
        addp p0, #1
        jmp  @space
@start: test r2, r2
        jeq  @done
        movp p4, p0
        movp p5, #commands
@command:
        ldp  p1, [p5]
        cmpp p1, #0
        jeq  @unknown
        movp p0, p4
@letter:
        ldb  r4, [p1]
        ldb  r5, [p0]
        test r4, r4
        jeq  @name_ends
        cmp  r5, #'A'                   ; capitals are the same as small letters
        jltu @compare
        cmp  r5, #'Z'
        jgtu @compare
        add  r5, #'a' - 'A'
@compare:
        cmp  r4, r5
        jne  @next
        addp p0, #1
        addp p1, #1
        jmp  @letter
@name_ends:
        test r5, r5
        jeq  @run
        cmp  r5, #' '
        jeq  @skip
@next:  addp p5, #12
        jmp  @command
@skip:  addp p0, #1
        ldb  r5, [p0]
        cmp  r5, #' '
        jeq  @skip
@run:   stp  [arguments], p0
        ldp  p1, [p5 + 4]
        call p1
        jmp  @done
@unknown:
        mov  r0, #PINK_INK
        stw  [ink], r0
@name:  ldb  r0, [p4]
        test r0, r0
        jeq  @named
        cmp  r0, #' '
        jeq  @named
        call put_char
        addp p4, #1
        jmp  @name
@named: movp p0, #not_a_command
        call print
@done:  popp p5
        popp p4
        ret

; ---- Commands

commands:                               ; name, routine, and what `help` says
        .long name_about, about, about_about
        .long name_beep, beep, about_beep
        .long name_clear, clear_screen, about_clear
        .long name_colors, show_colors, about_colors
        .long name_crash, crash, about_crash
        .long name_date, show_date, about_date
        .long name_echo, echo, about_echo
        .long name_help, help, about_help
        .long name_keys, show_keys, about_keys
        .long name_note, keep_note, about_note
        .long name_uptime, uptime, about_uptime
        .long 0

help:   pushp p4
        movp p4, #commands
@next:  ldp  p0, [p4]
        cmpp p0, #0
        jeq  @done
        mov  r2, #GREEN_INK
        stw  [ink], r2
        call print
        mov  r0, #WHITE_INK
        stw  [ink], r0
        mov  r0, #10
        stw  [column], r0
        ldp  p0, [p4 + 8]
        call print
        call new_row
        addp p4, #12
        jmp  @next
@done:  popp p4
        ret

about:  movp p0, #@first_system
        jmp  show_machine
@first_system:
        .byte "This is a first system, from its disk. Ooze will take its place.", 0

show_date:
        ldp  p0, [CLOCK]
        call work_out_date
        call write_date
        movp p0, #date_text
        call print
        jmp  new_row

; Show the note on the disk that this started from, or change it to what follows the command.
keep_note:
        ldw  r0, [started_from]
        sub  r0, #1
        ext  p0, r0
        shlp p0, #6                     ; DEVICE_SIZE
        addp p0, #DEVICE1
        call open_disk
        test r0, r0
        jeq  @none
        movp p0, #note_path
        call find_file
        test r0, r0
        jeq  @none
        ldp  p0, [arguments]
        ldb  r4, [p0]
        test r4, r4
        jne  @change
        movp p0, #note_text
        call read_file
        ldp  p0, [entry]                ; put a 0 after it
        ldp  p0, [p0 + ENTRY_BYTES]
        addp p0, #note_text
        mov  r2, #0
        stb  [p0], r2
        movp p0, #note_text
        call print
        jmp  new_row
@change:
        movp p1, #note_text
@copy:  ldb  r4, [p0]
        test r4, r4
        jeq  @copied
        stb  [p1], r4
        addp p0, #1
        addp p1, #1
        jmp  @copy
@copied:
        subp p1, #note_text
        movp p0, #note_text
        call replace_file
        movp p0, #kept
        jmp  print
@none:  movp p0, #no_note
        jmp  print

echo:   ldp  p0, [arguments]
        call print
        jmp  new_row

beep:   movp p0, #beep_tune
        jmp  play_tune

show_colors:
        push r8
        mov  r8, #0
@next:  stw  [ink], r8
        movp p0, #color_sample
        call print
        add  r8, #1
        cmp  r8, #INKS
        jne  @next
        pop  r8
        jmp  new_row

; Use an address where nothing is. The fault handler explains it.
crash:  movp p0, #0
        ldw  r0, [p0]
        ret

show_keys:
        push r8
        push r9
        movp p0, #press_escape
        call print
@next:  call read_key
        cmp  r0, #KEY_ESCAPE
        jeq  @done
        mov  r8, r0
        mov  r9, r1
        cmp  r9, #27                    ; without a key
        jeq  @done
        movp p0, #key_text
        call print
        ext  p0, r8
        call print_number
        movp p0, #character_text
        call print
        ext  p0, r9
        call print_number
        cmp  r9, #' '
        jleu @blank
        mov  r0, #' '
        call put_char
        mov  r0, r9
        call put_char
@blank: call new_row
        jmp  @next
@done:  pop  r9
        pop  r8
        ret

uptime: ldp  p0, [ticks]
        mov  r2, #TICKS_PER_SECOND
        div  p0, p0, r2
        pushp p0
        movp p0, #uptime_text
        call print
        popp p0
        call print_number
        jmp  new_row

; ---- Interrupts

on_timer:
        pushp p0
        ldp  p0, [ticks]
        addp p0, #1
        stp  [ticks], p0
        popp p0
        reti

on_vblank:
        pushp p0
        pushp p1
        pushp p2
        pushp p3
        call update_cursor
        ldp  p0, [CLOCK]
        call bar_time
        call show_last_key
        call play_notes
        popp p3
        popp p2
        popp p1
        popp p0
        reti

; The number of the last key, and what is held with it, in the middle of the bar.
show_last_key:
        ldw  r0, [last_key]
        test r0, r0
        jeq  @none
        push r8
        push r9
        mov  r0, #36
        movp p1, #last_key_text
        call bar_print
        ldw  r1, [last_key]
        ext  p0, r1
        mov  r2, #100
        mod  r9, p0, r2
        div  p0, p0, r2
        mov  r1, r0
        add  r1, #'0'
        mov  r0, #40
        call bar_char
        mov  r0, #41
        mov  r1, r9
        call bar_two_digits
        mov  r8, #0
@next:  mov  r1, #' '                   ; a letter for each of the four
        ldw  r2, [last_modifiers]
        shr  r2, r8
        test r2, #1
        jeq  @show
        ext  p1, r8
        addp p1, #modifier_letters
        ldb  r1, [p1]
@show:  mov  r0, r8
        add  r0, #45
        call bar_char
        add  r8, #1
        cmp  r8, #4
        jne  @next
        pop  r9
        pop  r8
@none:  ret

; ---- Faults

; Say what went wrong, and go back to the commands.
on_fault:
        mov  r0, #PINK_INK
        stw  [ink], r0
        ldw  r0, [column]
        test r0, r0
        jeq  @report
        call new_row
@report:
        ldw  r0, [FAULT_TEXT]
        test r0, r0
        jeq  @done
        call put_char
        jmp  @report
@done:  call new_row
        movp p0, #stack_record          ; give up what it was doing
        stp  [STACK], p0
        mov  r0, #1
        stw  [FAULT_DONE], r0
        ei
        jmp  shell

; ---- Tunes

; A tune is a row for each note: the frame it starts at, its channel as an offset, its pitch and its
; instrument. A frame of $FFFF ends it.
        .macro note frame, channel, key, instrument
        .word \frame, \channel * SYNTH_SIZE, \key * 256
        .long \instrument
        .endm

NOTE_SIZE = 10

; In: p0 = tune.
play_tune:
        di
        stp  [next_note], p0
        mov  r0, #0
        stw  [tune_frame], r0
        ei
        ret

; Start the notes of this frame.
play_notes:
        pushp p4
        ldp  p4, [next_note]
        cmpp p4, #0
        jeq  @done
@next:  ldw  r0, [p4]
        cmp  r0, #$FFFF
        jeq  @end
        ldw  r1, [tune_frame]
        cmp  r0, r1
        jne  @later
        ldw  r2, [p4 + 2]
        ext  p1, r2
        addp p1, #SYNTH0
        ldw  r0, [p4 + 4]
        stw  [p1 + SYNTH_PITCH], r0
        ldp  p0, [p4 + 6]
        stp  [p1 + SYNTH_INSTRUMENT], p0
        mov  r0, #150
        stw  [p1 + SYNTH_LEFT], r0
        stw  [p1 + SYNTH_RIGHT], r0
        mov  r0, #70
        stw  [p1 + SYNTH_ECHO], r0
        mov  r0, #1
        stw  [p1 + SYNTH_GATE], r0
        addp p4, #NOTE_SIZE
        jmp  @next
@end:   movp p4, #0
@later: stp  [next_note], p4
        ldw  r0, [tune_frame]
        add  r0, #1
        stw  [tune_frame], r0
@done:  popp p4
        ret

start_tune:
        note 6, 4, D2, slap_bass
        note 6, 0, D4, electric_piano
        note 12, 1, A4, electric_piano
        note 18, 2, CS5, electric_piano
        note 24, 4, G2, slap_bass
        note 24, 0, B4, electric_piano
        note 30, 1, D5, electric_piano
        note 36, 2, FS5, electric_piano
        note 42, 4, D2, slap_bass
        note 42, 3, A5, bell
        .word $FFFF

beep_tune:
        note 0, 3, A5, bell
        .word $FFFF

; ---- Text

bar_title:     .byte "Slime Station 1", 0
try_help:      .byte "Type help and press Enter to see what it can do.\n\n", 0
not_a_command: .byte " is not a command. Type help to see them all.\n", 0
color_sample:  .byte " Slime ", 0
press_escape:  .byte "Press keys to see their numbers, and Escape to stop.\n", 0
key_text:      .byte "Key ", 0
character_text:
        .byte ", character ", 0
uptime_text:   .byte "Seconds since the start: ", 0
note_path:     .byte "note", 0
kept:          .byte "It is on the disk now.\n", 0
no_note:       .byte "The disk that this started from has no file for a note.\n", 0
last_key_text: .byte "Key", 0
modifier_letters:
        .byte "SCAM"                    ; Shift, Control, Alt and Command

name_about:    .byte "about", 0
name_beep:     .byte "beep", 0
name_clear:    .byte "clear", 0
name_colors:   .byte "colors", 0
name_crash:    .byte "crash", 0
name_date:     .byte "date", 0
name_echo:     .byte "echo", 0
name_help:     .byte "help", 0
name_keys:     .byte "keys", 0
name_note:     .byte "note", 0
name_uptime:   .byte "uptime", 0

about_about:   .byte "What this machine is", 0
about_beep:    .byte "Ring a bell", 0
about_clear:   .byte "Empty the screen", 0
about_colors:  .byte "Show the colors that text can have", 0
about_crash:   .byte "Make a mistake on purpose. The machine goes on", 0
about_date:    .byte "Tell the date and time", 0
about_echo:    .byte "Write what follows it", 0
about_help:    .byte "Show this list", 0
about_keys:    .byte "Show the number of each key that you press", 0
about_note:    .byte "Show the note on the disk. note and a text changes it", 0
about_uptime:  .byte "Tell how long the machine has been on", 0
