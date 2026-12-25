; The program of the hash for Slime Station 1. `station.rs` holds what it assembles to, so that this
; crate needs no assembler, and a test checks that they agree. Its keyboard handler fails for most
; keys, and the handler for faults starts again. Each block that the disk reads into the picture is
; written back somewhere else.
        .console 3
        .rom
        .title "Hash"
        .id    "hash"
        .reset start
        .var disk_command, 2
start:  copy_bytes $1000000, PALETTES, 512
        movp p0, #records
        stp  [FAULT_STACK], p0
        movp p0, #on_fault
        stp  [HANDLER_FAULT], p0
        movp p0, #on_timer
        stp  [HANDLER_TIMER], p0
        movp p0, #on_keys
        stp  [HANDLER_KEYS], p0
        movp p0, #on_devices
        stp  [HANDLER_DEVICES], p0
        mov  r0, #77
        stw  [TIMER], r0
        movp p0, #VIDEO
        stp  [LAYER0_IMAGE], p0
        mov  r0, #640
        stw  [LAYER0_WIDTH], r0
        mov  r0, #480
        stw  [LAYER0_HEIGHT], r0
        mov  r0, #MODE_INDEXED + MODE_WRAP
        stw  [LAYER0_MODE], r0
        mov  r0, #INT_TIMER + INT_KEYS + INT_DEVICES
        stw  [INT_ENABLE], r0
        ldw  r0, [DEVICE2_BUSY]         ; still, if a fault came in between
        test r0, r0
        jne  @busy
        mov  r2, #READ_BLOCKS
        call use_disk
@busy:  ei
@loop:  ldw  r1, [RANDOM]
        stw  [BACKDROP], r1
        addp p7, p0
        jmp  @loop

on_timer:
        push r2
        ldw  r2, [LAYER0_X]
        add  r2, #3
        stw  [LAYER0_X], r2
        pop  r2
        reti

on_devices:
        push r2
        ldw  r2, [disk_command]
        xor  r2, #READ_BLOCKS ^ WRITE_BLOCKS
        call use_disk
        pop  r2
        reti

; In: r2 = command.
use_disk:
        pushp p0
        stw  [disk_command], r2
        ldp  p0, [CLOCK]
        ldw  r1, [LINE]
        and  r0, #15
        and  r1, #15
        add  r0, r1
        mov  r1, #0
        stp  [DEVICE2_BLOCK], p0
        shlp p0, #11
        addp p0, #VIDEO
        stp  [DEVICE2_ADDRESS], p0
        mov  r0, #2
        stw  [DEVICE2_COUNT], r0
        stw  [DEVICE2_COMMAND], r2
        popp p0
        ret

on_keys:
        ldw  r0, [KEY_COUNT]
        test r0, r0
        jeq  @done
        ldw  r0, [KEY_CODE]
        ldw  r1, [KEY_CHAR]
        ldw  r2, [KEY_MODIFIERS]
        stw  [KEY_NEXT], r0             ; only 1 is allowed, so most keys are a fault
        jmp  on_keys
@done:  reti

on_fault:
        ldw  r3, [FAULT_TEXT]
        stw  [LOG], r3
        test r3, r3
        jne  on_fault
        mov  r3, #1
        stw  [KEY_NEXT], r3
        stw  [FAULT_DONE], r3
        movp p0, #records + 12
        stp  [STACK], p0
        ei
        jmp  start
records:
        .long $1002000, $1001000, $1002000
        .long $1004000, $1003000, $1004000
