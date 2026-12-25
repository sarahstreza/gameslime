; Finds a program in the ports, loads it and hands the machine over to it.

        .var order, PORTS               ; the ports, from 0, in the order to try them
        .var problem, 4                 ; why the last one cannot start: text, or 0

; Start the first port that has something to start. If this comes back, none has.
start_any:
        push r8
        call find_order
        mov  r8, #0
@next:  ext  p0, r8
        addp p0, #order
        ldb  r0, [p0]
        call start_port
        add  r8, #1
        cmp  r8, #PORTS
        jne  @next
        call new_row
        pop  r8
        ret

; Start what is in a port. If this comes back, it has said why there is nothing.
; In: r0 = port, from 0.
start_port:
        push r8
        mov  r8, r0
        movp p0, #0
        stp  [problem], p0
        mov  r0, r8
        call load_from
        cmp  r0, #1
        jeq  hand_over
        jltu @why
        call play_older                 ; only comes back if it cannot
@why:   ldp  p0, [problem]
        cmpp p0, #0
        jeq  @done                      ; an empty port needs no words
        movp p0, #port
        call print
        ext  p0, r8
        addp p0, #1
        call print_number
        ldp  p0, [problem]
        call print
@done:  pop  r8
        ret

; Let the computer become the console that the port's cartridge is for. The machine does that between two
; frames, so this only goes on if it could not.
; In: r8 = port, from 0. Out: `problem`.
play_older:
        mov  r0, r8
        add  r0, #1
        ldb  r1, [SETTINGS_OLDER]
        test r1, r1
        jeq  @ask
        or   r0, #HAND_OVER_ENLARGED
@ask:   stw  [HAND_OVER], r0
        vsync
        vsync
        movp p0, #@damaged
        stp  [problem], p0
        ret
@damaged:
        .byte " has a damaged cartridge for an older console.\n", 0

; Load the program of a port.
; In: r0 = port, from 0.
; Out: r0 = 1 if it is at `PROGRAM`, 2 if it is for an older console, or 0 and perhaps `problem`.
load_from:
        pushp p4
        call port_registers
        stp  [disk], p0
        ldw  r2, [p0 + DEVICE_TYPE]
        cmp  r2, #TYPE_DISK
        jeq  @disk
        cmp  r2, #TYPE_CARTRIDGE
        jne  @no

        movp p0, #0                     ; the header says how much there is to load
        movp p1, #PROGRAM
        mov  r4, #1
        mov  r5, #READ_BLOCKS
        call move_blocks
        ldp  p0, [PROGRAM + CART_MAGIC]
        cmpp p0, #SLIM
        jne  @check
        ldb  r1, [PROGRAM + CART_CONSOLE]
        mov  r0, #2
        cmp  r1, #3
        jltu @done
@check: call check_program
        cmpp p0, #0
        jeq  @no
        addp p0, #BLOCK_SIZE - 1
        shrp p0, #9
        ldp  p1, [disk]
        ldp  p1, [p1 + DEVICE_BLOCKS]
        movp p2, #not_a_program
        cmpp p0, p1
        jgtu @problem
        mov  r4, r0
        movp p0, #0
        movp p1, #PROGRAM
        mov  r5, #READ_BLOCKS
        call move_blocks
        mov  r0, #1
        jmp  @done

@disk:  call open_disk
        movp p2, #@no_files
        test r0, r0
        jeq  @problem
        movp p0, #@path
        call find_file
        movp p2, #@no_system
        test r0, r0
        jeq  @problem
        ldp  p4, [entry]
        ldp  p4, [p4 + ENTRY_BYTES]
        movp p2, #not_a_program
        cmpp p4, #CART_HEADER
        jltu @problem
        ldp  p0, [RAM_SIZE]
        subp p0, #PROGRAM - WORK_RAM + CLUSTER_SIZE
        movp p2, #too_large
        cmpp p4, p0
        jgtu @problem
        movp p0, #PROGRAM
        call read_file
        call check_program
        cmpp p0, #0
        jeq  @no
        movp p2, #not_a_program
        cmpp p0, p4
        jne  @problem
        mov  r0, #1
        jmp  @done

@problem:
        stp  [problem], p2
@no:    mov  r0, #0
@done:  popp p4
        ret

@path:  .byte "system/start", 0
@no_files:
        .byte " has a disk without files.\n", 0
@no_system:
        .byte " has a disk without a system.\n", 0

; Look at the header at `PROGRAM`.
; Out: p0 = bytes in the program, or 0 and `problem`.
check_program:
        ldp  p0, [PROGRAM + CART_MAGIC]
        movp p2, #not_a_program
        cmpp p0, #SLIM
        jne  @problem
        ldb  r0, [PROGRAM + CART_CONSOLE]
        cmp  r0, #3
        jne  @problem
        ldp  p0, [PROGRAM]              ; a ROM starts somewhere else
        cmpp p0, #PROGRAM + CART_HEADER
        jltu @problem
        movp p2, #@needs_system
        ldb  r0, [PROGRAM + CART_SYSTEM]
        test r0, r0
        jne  @problem
        movp p2, #too_large
        ldp  p1, [RAM_SIZE]
        addp p1, #WORK_RAM - STACK_SIZE
        ldp  p0, [PROGRAM + CART_LIMIT]
        cmpp p0, p1
        jgtu @problem
        ldp  p0, [PROGRAM + CART_LENGTH]
        shrp p0, #8
        movp p3, p0
        addp p3, #PROGRAM
        cmpp p3, p1
        jgtu @problem
        ret
@problem:
        stp  [problem], p2
        movp p0, #0
        ret
@needs_system:
        .byte " has a program that only an operating system can start.\n", 0
not_a_program:
        .byte " has nothing that this computer can start.\n", 0
too_large:
        .byte " has a program that needs more memory than there is.\n", 0

; Which port to try first: the one that the settings say, or cartridges before disks.
; Out: `order`.
find_order:
        mov  r6, #0                     ; the ports that the settings have, as bits
        movp p1, #order
        movp p2, #SETTINGS_ORDER
@set:   ldb  r0, [p2]
        sub  r0, #1
        cmp  r0, #PORTS
        jgeu @choose
        stb  [p1], r0
        mov  r7, #1
        shl  r7, r0
        or   r6, r7
        addp p1, #1
        addp p2, #1
        cmpp p1, #order + PORTS
        jne  @set
        cmp  r6, #(1 << PORTS) - 1
        jne  @choose
        ret
@choose:
        movp p1, #order
        mov  r4, #TYPE_CARTRIDGE
        call @all_of
        mov  r4, #TYPE_DISK
        call @all_of
        mov  r4, #TYPE_NETWORK          ; nothing starts from one, but every port has a place
        call @all_of
        mov  r4, #TYPE_NONE
@all_of:                                ; add the ports with one type
        mov  r5, #0
@next:  mov  r0, r5
        call port_registers
        ldw  r0, [p0 + DEVICE_TYPE]
        cmp  r0, r4
        jne  @other
        stb  [p1], r5
        addp p1, #1
@other: add  r5, #1
        cmp  r5, #PORTS
        jne  @next
        ret

        .var handed_stack, STACK_RECORD_SIZE
        .var handed_fill, COPY_RECORD_SIZE

; Start the program at `PROGRAM`, with everything else as it is after a reset. It never comes back.
; In: r8 = port, from 0.
hand_over:
        vsync
        di
        mov  r2, #0
        stw  [INT_ENABLE], r2
        movp p0, #LAYER0
@layer: stw  [p0], r2
        addp p0, #2
        cmpp p0, #LAYER0_CUT_BOTTOM + 2
        jne  @bar
        movp p0, #LAYER1
@bar:   cmpp p0, #LAYER1_CUT_BOTTOM + 2
        jne  @layer
        stw  [BACKDROP], r2
        stw  [SYNTH0_GATE], r2
        stw  [SYNTH0_PITCH], r2
        stw  [SYNTH0_LEFT], r2
        stw  [SYNTH0_RIGHT], r2
        movp p0, #0
        stp  [SYNTH0_INSTRUMENT], p0
        stp  [HANDLER_KEYS], p0
        stp  [HANDLER_FAULT], p0
        stp  [FAULT_STACK], p0
        mov  r1, #1
@key:   ldw  r0, [KEY_COUNT]
        test r0, r0
        jeq  @keys
        stw  [KEY_NEXT], r1
        jmp  @key
@keys:  ldp  p0, [PROGRAM + 4]
        stp  [HANDLER_VBLANK], p0
        ldp  p0, [PROGRAM + CART_LINE]
        stp  [HANDLER_LINE], p0

        ldp  p0, [PROGRAM + CART_LENGTH]
        shrp p0, #8
        addp p0, #PROGRAM
        ldp  p1, [RAM_SIZE]
        addp p1, #WORK_RAM
        movp p3, p1
        subp p1, p0
        call @clear
        movp p0, #VIDEO
        ldp  p1, [VIDEO_SIZE]
        call @clear
        movp p0, #SPRITES
        movp p1, #$6000                 ; the palettes too
        call @clear

        ldp  p0, [PROGRAM + CART_LIMIT]
        stp  [handed_stack + STACK_LOW], p0
        stp  [handed_stack + STACK_NOW], p3
        stp  [handed_stack + STACK_HIGH], p3
        movp p0, #handed_stack
        stp  [STACK], p0
        movp p0, #@own_memory
        stp  [COPY], p0
        mov  r0, r8
        add  r0, #1
        ldp  p1, [PROGRAM]
        jmp  p1

@clear: stp  [handed_fill + COPY_TO], p0
        stp  [handed_fill + COPY_COUNT], p1
        mov  r0, #COPY_FILL
        stw  [handed_fill + COPY_MODE], r0
        mov  r0, #1
        stw  [handed_fill + COPY_ROWS], r0
        movp p0, #handed_fill
        stp  [COPY], p0
        ret

@own_memory:
        .word COPY_FILL, 1
        .long 0, WORK_RAM, PROGRAM - WORK_RAM
        .word 0, 0
