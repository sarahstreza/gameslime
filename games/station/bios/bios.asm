; The BIOS of Slime Station 1: what its ROM holds. It counts the memory, lists what is in the ports and
; starts the first of them that has something to start. docs/station/SPEC.md says what it promises to
; the programs that it starts, and what it keeps in the settings.
        .console 3
        .rom
        .title "Slime Station 1"
        .id    "station"
        .sticks
        .reset start
        .vblank on_vblank

PORTS        = 4
WORK_RAM     = $1000000
PROGRAM      = WORK_RAM + $10000        ; where programs go. What is before it is the BIOS's
STACK_SIZE   = 4096
FRAMES_FOR_SETUP = 120                  ; how long it waits for a key that opens the setup

SETTINGS_AHEAD = SETTINGS               ; seconds that the clock is ahead of the host's, 4 bytes
SETTINGS_ORDER = SETTINGS + 4           ; the port to try first and those after it, from 1, or 0
SETTINGS_OLDER = SETTINGS + 8           ; 1 to only enlarge the pictures of older consoles, a byte

        .include "../shared/keys.asm"
        .include "../shared/frames.asm"
        .include "../shared/machine.asm"
        .include "../shared/clock.asm"
        .include "../shared/files.asm"
        .include "../../2/shared/sound.asm"
        .include "../../2/shared/instruments.asm"
        .include "setup.asm"
        .include "start.asm"

        .var main_stack, STACK_SIZE
        .var fault_stack, STACK_SIZE

stack_record:
        .long main_stack + STACK_SIZE, main_stack, main_stack + STACK_SIZE
fault_stack_record:
        .long fault_stack + STACK_SIZE, fault_stack, fault_stack + STACK_SIZE

start:  movp p0, #stack_record
        stp  [STACK], p0
        movp p0, #fault_stack_record
        stp  [FAULT_STACK], p0
        movp p0, #on_fault
        stp  [HANDLER_FAULT], p0
        movp p0, #on_keys
        stp  [HANDLER_KEYS], p0
        call open_screen
        call load_logo
        mov  r0, #1
        movp p1, #bar_title
        call bar_print
        mov  r0, #INT_VBLANK + INT_KEYS
        stw  [INT_ENABLE], r0
        ei
        movp p0, #version
        call show_machine
        call beep
        call count_memory
        call list_ports
        mov  r0, #YELLOW_INK
        stw  [ink], r0
        movp p0, #how_to_set_up
        call print
        call wait_for_setup
        test r0, r0
        jeq  @start
        call setup
@start: mov  r0, #DIM_INK
        stw  [ink], r0
        call start_any
; Only without anything to start does it come back.
nothing_to_start:
        mov  r0, #WHITE_INK
        stw  [ink], r0
        movp p0, #nothing
        call print
@wait:  call read_key
        cmp  r1, #10
        jeq  @again
        call opens_setup
        jne  @wait
        call setup
        jmp  @start
@again: call new_row
@start: mov  r0, #DIM_INK
        stw  [ink], r0
        call start_any
        jmp  nothing_to_start

; Whether a key opens the setup. Many keyboards of Macs only have a Delete that is Backspace.
; In: r0 and r1 from `read_key`. Out: Z is set if it does.
opens_setup:
        cmp  r0, #KEY_DELETE
        jeq  @done
        cmp  r1, #127
        jeq  @done
        cmp  r1, #8
@done:  ret

; Give a person time to open the setup.
; Out: r0 = 1 if they want to.
wait_for_setup:
        push r8
        mov  r8, #FRAMES_FOR_SETUP
@next:  call keys_ready
        test r0, r0
        jeq  @frame
        call read_key
        call opens_setup
        jeq  @setup
        cmp  r1, #10                    ; Enter goes on at once
        jne  @next
        jmp  @no
@frame: vsync
        sub  r8, #1
        jne  @next
@no:    mov  r0, #0
        jmp  @done
@setup: mov  r0, #1
@done:  pop  r8
        ret

; Try a word in every 64 KB of work RAM, and show how much there is.
count_memory:
        pushp p4
        pushp p5
        movp p0, #memory
        call print_label
        movp p4, #0
        ldp  p5, [RAM_SIZE]
@next:  movp p0, p4
        addp p0, #WORK_RAM + $FFFE      ; the last word is not the BIOS's
        ldw  r2, [p0]
        mov  r3, #$5AA5
        stw  [p0], r3
        ldw  r4, [p0]
        stw  [p0], r2
        cmp  r3, r4
        jne  @done
        addp p4, #$10000
        test r9, #7                     ; show it at every 512 KB
        jne  @quick
        mov  r0, #VALUE_COLUMN
        stw  [column], r0
        movp p0, p4
        shrp p0, #10
        call print_number
        movp p0, #kilobytes
        call print
        vsync
@quick: cmpp p4, p5
        jltu @next
@done:  popp p5
        popp p4
        jmp  new_row

list_ports:
        push r8
        mov  r8, #0
@next:  movp p0, #port
        call print_label
        ext  p0, r8
        addp p0, #1
        call print_number
        mov  r0, #VALUE_COLUMN
        stw  [column], r0
        mov  r0, r8
        call describe_device
        call new_row
        add  r8, #1
        cmp  r8, #PORTS
        jne  @next
        pop  r8
        jmp  new_row

LABEL_COLUMN = 2
VALUE_COLUMN = 12

; In: p0 = text.
print_label:
        mov  r2, #DIM_INK
        stw  [ink], r2
        mov  r2, #LABEL_COLUMN
        stw  [column], r2
        call print
        mov  r0, #WHITE_INK
        stw  [ink], r0
        ret

; In: r0 = port, from 0. Out: p0 = its registers.
port_registers:
        ext  p0, r0
        shlp p0, #6                     ; DEVICE_SIZE
        addp p0, #DEVICE1
        ret

        .var first_block, BLOCK_SIZE    ; of a cartridge
        .var cartridge_title, 34

CART_MAGIC   = 8
CART_CONSOLE = 12
CART_LENGTH  = 12                       ; the upper 3 bytes of this pair
CART_LINE    = 16
CART_LIMIT   = 20
CART_TITLE   = 32
CART_SYSTEM  = 76                       ; the operating system that a program needs
CART_HEADER  = 128
SLIM = $4D494C53                        ; "SLIM"

; Write what is in a port, such as `Slimegate 40, 40 MB`.
; In: r0 = port, from 0.
describe_device:
        pushp p4
        call port_registers
        movp p4, p0
        stp  [disk], p0
        ldw  r0, [p4 + DEVICE_TYPE]
        test r0, r0
        jeq  @empty
        movp p3, p4                     ; the name is in registers, two characters in each
        addp p3, #DEVICE_NAME
@name:  ldw  r0, [p3]
        addp p3, #2
        push r0
        pushp p3
        and  r0, #$FF
        jeq  @named
        call put_char
        popp p3
        pop  r0
        shr  r0, #8
        jeq  @end
        pushp p3
        call put_char
        popp p3
        jmp  @name
@named: popp p3
        pop  r0
@end:   ldw  r0, [p4 + DEVICE_TYPE]
        cmp  r0, #TYPE_CARTRIDGE
        jeq  @cartridge
        cmp  r0, #TYPE_NETWORK
        jeq  @done
        movp p0, #comma
        call print
        ldp  p0, [p4 + DEVICE_BLOCKS]
        shrp p0, #11                    ; blocks in a megabyte
        call print_number
        movp p0, #megabytes
        call print
        jmp  @done
@cartridge:
        movp p0, #0
        movp p1, #first_block
        mov  r4, #1
        mov  r5, #READ_BLOCKS
        call move_blocks
        ldp  p0, [first_block + CART_MAGIC]
        cmpp p0, #SLIM
        jne  @done
        movp p0, #comma
        call print
        copy_bytes first_block + CART_TITLE, cartridge_title, 32
        movp p0, #cartridge_title       ; the 0 after it never changes
        call print
        jmp  @done
@empty: mov  r0, #DIM_INK
        stw  [ink], r0
        movp p0, #empty
        call print
@done:  popp p4
        ret

beep:   mov  r0, #81 * 256              ; A5
        stw  [SYNTH0_PITCH], r0
        movp p0, #bell
        stp  [SYNTH0_INSTRUMENT], p0
        mov  r0, #140
        stw  [SYNTH0_LEFT], r0
        stw  [SYNTH0_RIGHT], r0
        mov  r0, #1
        stw  [SYNTH0_GATE], r0
        ret

on_vblank:
        pushp p0
        pushp p1
        pushp p2
        pushp p3
        ldw  r0, [in_setup]
        test r0, r0
        jeq  @cursor
        call hide_cursor
        jmp  @time
@cursor:
        call update_cursor
@time:  ldp  p0, [CLOCK]
        call bar_time
        popp p3
        popp p2
        popp p1
        popp p0
        reti

; A disk with damage can lead here. Say what went wrong, and let a person choose something else.
on_fault:
        mov  r0, #0
        stw  [in_setup], r0
        mov  r0, #PINK_INK
        stw  [ink], r0
        call new_row
@next:  ldw  r0, [FAULT_TEXT]
        test r0, r0
        jeq  @done
        call put_char
        jmp  @next
@done:  call new_row
        movp p0, #stack_record          ; give up what it was doing
        stp  [STACK], p0
        mov  r0, #1
        stw  [FAULT_DONE], r0
        ei
        jmp  nothing_to_start

bar_title: .byte "Slime Station 1", 0
version:   .byte "BIOS 1", 0
memory:    .byte "Memory", 0
kilobytes: .byte " KB", 0
megabytes: .byte " MB", 0
port:      .byte "Port ", 0
comma:     .byte ", ", 0
empty:     .byte "Empty", 0
how_to_set_up:
        .byte "Press Delete for the setup.\n\n", 0
nothing:
        .byte "There is nothing to start. Put in a cartridge, or a disk with a system on it.\n"
        .byte "Press Delete for the setup, or Enter to look again.\n", 0
