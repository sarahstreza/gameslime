; Puts the system that it was started from on another disk. The cartridge with Ooze has this as `first`, so
; that the kernel runs it. docs/station/OOZE.md says what it asks and does.
        .console 3
        .title "install"
        .id    "install"
        .system "ooze"
        .reset start

        .include "../shared/tool.asm"
        .include "../shared/trees.asm"

; What is in a port.
NO_DISK   = 0
NOT_READY = 1                           ; it has never had files, or some that Ooze cannot read
NO_SYSTEM = 2
HAS_OOZE  = 3

        .var states, 5 * 2              ; for each port from 1
        .var port, 2
        .var answer, 80
        .var record, DISK_SIZE
        .var new_path, PATH_SIZE        ; `system.new` on the disk
        .var path, PATH_SIZE            ; something else there

start:  movp p0, #hello
        call print
ask:    call list_disks
        cmp  r9, #0
        jeq  @no_disk
        movp p0, #@which
        call question
        cmpp p0, #2                     ; a digit and Enter
        jltu @leave
        jne  @not_that
        ldb  r0, [answer]
        sub  r0, #'0'
        cmp  r0, #5
        jgeu @not_that
        stw  [port], r0
        ext  p1, r0
        shlp p1, #1
        addp p1, #states
        ldw  r8, [p1]                   ; its state from now on
        cmp  r8, #NO_DISK
        jeq  @not_that
        cmp  r8, #NOT_READY
        jne  install
        movp p0, #@empties
        call question
        cmpp p0, #4
        jne  @not_done
        ldp  p0, [answer]
        movp p1, #'y' | 'e' << 8 | 's' << 16 | 10 << 24
        cmpp p0, p1
        jne  @not_done
        ldw  r0, [port]
        movp p1, #@disk_name
        call ooze_format
        cmpp p0, #0
        jeq  install
        movp p1, p0
        movp p0, #@formatting
        call complain
@not_done:
        movp p0, #nothing
        call print
        jmp  ask
@not_that:
        movp p0, #@not_there
        call print
        jmp  ask
@no_disk:
        movp p0, #@none
        call print
        jmp  fail
@leave: movp p0, #@shell
        call print
        jmp  succeed
@which:       .byte "\nType the number of a port to install on, or only Enter to look around first: ", 0
@empties:     .byte "\nThe disk has to be made ready for files. Whatever is on it now is lost then.\nType yes to do that: ", 0
@disk_name:   .byte "Ooze", 0
@formatting:  .byte "The disk", 0
@not_there:   .byte "There is no disk in such a port.\n", 0
@none:        .byte "\nThere is no disk in any port. Switch the computer off, put one in and try again.\n", 0
@shell:       .byte "\nThis is the shell of Ooze, and all of it is on the cartridge. Type help to see\nwhat there is, or /first to install it after all.\n", 0

hello:        .byte 27, "[1mOoze on a cartridge", 27, "[m\n\n"
              .byte "This puts Ooze on a disk, so that the computer starts it from there. If the disk\n"
              .byte "has an older Ooze, the new one takes its place. Your files stay.\n", 0
nothing:      .byte "Nothing has changed.\n", 0

; Ask something.
; In: p0 = text. Out: p0 = bytes in `answer`, with Enter.
question:
        call print
        call flush
        mov  r0, #INPUT
        movp p1, #answer
        movp p2, #80
        jmp  ooze_read

; Show the disks, and fill `states`.
; Out: r9 = how many there are.
list_disks:
        push r8
        call new_line
        mov  r9, #0
        mov  r8, #1
@next:  mov  r0, r8
        call state_of
        ext  p1, r8
        shlp p1, #1
        addp p1, #states
        stw  [p1], r0
        test r0, r0
        jeq  @other
        add  r9, #1
        push r0
        movp p0, #@port
        call print
        ext  p0, r8
        call print_number
        movp p0, #@space
        call print
        pop  r0
        movp p1, #@not_ready
        cmp  r0, #NOT_READY
        jeq  @say
        push r0
        movp p0, #record + DISK_NAME
        mov  r2, #34
        call print_wide
        pop  r0
        movp p1, #@no_system
        cmp  r0, #NO_SYSTEM
        jeq  @say
        movp p1, #@has_ooze
@say:   movp p0, p1
        call print
@other: add  r8, #1
        cmp  r8, #5
        jne  @next
        pop  r8
        ret
@port:      .byte "  Port ", 0
@space:     .byte "   ", 0
@not_ready: .byte "A disk that is not ready for files\n", 0
@no_system: .byte "Without Ooze\n", 0
@has_ooze:  .byte "Starts the computer already\n", 0

; In: r0 = port. Out: r0 = its state, and `record` if it has files.
state_of:
        push r8
        mov  r8, r0
        stw  [port], r0
        ext  p1, r0
        shlp p1, #6                     ; DEVICE_SIZE
        addp p1, #DEVICE1 - DEVICE_SIZE
        ldw  r1, [p1 + DEVICE_TYPE]
        mov  r0, #NO_DISK
        cmp  r1, #TYPE_DISK
        jne  @done
        mov  r0, r8
        movp p1, #record
        call ooze_disk
        cmpp p0, #0
        mov  r0, #NOT_READY
        jne  @done
        movp p0, #@start
        call exists
        mov  r0, #NO_SYSTEM
        jne  @done
        mov  r0, #HAS_OOZE
@done:  pop  r8
        ret
@start: .byte "system/start", 0

; Make a path on the disk in `port`.
; In: p0 = the rest of it, p1 = where to.
on_disk:
        pushp p4
        pushp p0
        movp p4, p1
        movp p0, #@disks
        call set_path
        ldw  r0, [port]
        add  r0, #'0'
        stb  [p4 + 7], r0
        movp p0, p4
        popp p1
        call add_name
        popp p4
        ret
@disks: .byte "/disks/N", 0

; Whether something is on the disk in `port`.
; In: p0 = path without the disk. Out: Z is set if so, and `path` is all of it.
exists: movp p1, #path
        call on_disk
        movp p0, #path
        movp p1, #tree_entry
        call ooze_status
        cmpp p0, #0
        jlts @done
        cmp  r0, r0
@done:  ret

; Copy the system next to the one that is there, and let them trade places at the end.
; In: r8 = state.
install:
        cmp  r8, #HAS_OOZE
        jeq  @copy
        movp p0, #@system
        call exists
        jne  @copy
        movp p0, #@other_system         ; somebody else's folder
        call print
        jmp  ask
@copy:  movp p0, #@copying
        call print
        call flush
        movp p0, #@system_new
        movp p1, #new_path
        call on_disk
        movp p0, #new_path              ; what an interrupted try has left
        call remove_tree
        movp p0, #@from
        movp p1, #new_path
        call copy_tree
        cmpp p0, #0
        jne  @failed
        movp p0, #@system
        call exists
        movp p0, #new_path
        movp p1, #path
        jne  @first_time
        call ooze_exchange
        cmpp p0, #0
        jne  @not_placed
        movp p0, #new_path              ; the old one now
        call remove_tree
        jmp  @placed
@first_time:
        call ooze_rename
        cmpp p0, #0
        jne  @not_placed
        movp p0, #@welcome
        call exists
        jeq  @placed
        movp p0, #@from_welcome
        movp p1, #path
        call copy_file
@placed:
        movp p0, #@done
        call print
        jmp  succeed
@not_placed:
        movp p1, #path
        call fail_at
@failed:
        movp p1, p0
        movp p0, #failed_path
        call complain
        movp p0, #new_path
        call remove_tree
        movp p0, #nothing
        call print
        jmp  ask
@system:       .byte "system", 0
@system_new:   .byte "system.new", 0
@welcome:      .byte "welcome", 0
@from:         .byte "/system", 0
@from_welcome: .byte "/welcome", 0
@copying:      .byte "\nCopying Ooze...\n", 0
@other_system: .byte "\nThat disk has a folder or file called system that is not Ooze's. Give it another\nname first.\n", 0
@done:         .byte "\nOoze is on the disk. Take the cartridge out, and the computer starts from there.\n", 0
