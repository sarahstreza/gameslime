; Memory, in blocks one after another from `memory_start` to `memory_end`. Each starts with a header.
; Nothing here runs in an interrupt.

M_BYTES  = 0                            ; with the header
M_OWNER  = 4                            ; a process, NOBODY or KERNEL
M_MARK   = 6                            ; always the same, to notice that something wrote over it
M_HEADER = 16

NOBODY = 0
KERNEL = $FFFF
MARK   = $5A0E

        .var memory_start, 4
        .var memory_end, 4
        .var copying, COPY_RECORD_SIZE
        .var clearing, COPY_RECORD_SIZE

start_memory:
        mov  r0, #1
        stw  [copying + COPY_ROWS], r0
        stw  [clearing + COPY_ROWS], r0
        mov  r0, #COPY_FILL
        stw  [clearing + COPY_MODE], r0
        movp p0, #kernel_end + 15
        and  r0, #$FFF0
        stp  [memory_start], p0
        ldp  p1, [RAM_SIZE]
        addp p1, #WORK_RAM
        stp  [memory_end], p1
        subp p1, p0
        stp  [p0 + M_BYTES], p1
        mov  r2, #NOBODY
        stw  [p0 + M_OWNER], r2
        mov  r2, #MARK
        stw  [p0 + M_MARK], r2
        ret

; In: p0 = from, p1 = to, p2 = how many bytes.
copy_memory:
        stp  [copying + COPY_FROM], p0
        stp  [copying + COPY_TO], p1
        stp  [copying + COPY_COUNT], p2
        movp p0, #copying
        stp  [COPY], p0
        ret

; In: p0 = where, p1 = how many bytes.
clear_memory:
        stp  [clearing + COPY_TO], p0
        stp  [clearing + COPY_COUNT], p1
        movp p0, #clearing
        stp  [COPY], p0
        ret

; Find room, and fill it with 0.
; In: p0 = bytes, r2 = owner. Out: p0 = address, a multiple of 16, or 0 if there is no room.
allocate:
        pushp p4
        pushp p5
        push r12
        mov  r12, r2
        cmpp p0, #$7000000
        jgtu @none
        addp p0, #M_HEADER + 15
        and  r0, #$FFF0
        movp p5, p0
        ldp  p4, [memory_start]
@block: ldw  r0, [p4 + M_MARK]
        cmp  r0, #MARK
        jne  memory_damaged
        ldp  p0, [p4 + M_BYTES]
        ldw  r2, [p4 + M_OWNER]
        test r2, r2
        jne  @next
@join:  movp p1, p4                     ; free blocks after it become part of it
        addp p1, p0
        ldp  p2, [memory_end]
        cmpp p1, p2
        jeq  @joined
        ldw  r4, [p1 + M_OWNER]
        test r4, r4
        jne  @joined
        ldp  p2, [p1 + M_BYTES]
        addp p0, p2
        stp  [p4 + M_BYTES], p0
        jmp  @join
@joined:
        cmpp p0, p5
        jgeu @take
@next:  addp p4, p0
        ldp  p0, [memory_end]
        cmpp p4, p0
        jne  @block
@none:  movp p0, #0
        jmp  @done
@take:  subp p0, p5                     ; what is left becomes a block, unless it is tiny
        cmpp p0, #2 * M_HEADER
        jltu @whole
        movp p1, p4
        addp p1, p5
        stp  [p1 + M_BYTES], p0
        mov  r4, #NOBODY
        stw  [p1 + M_OWNER], r4
        mov  r4, #MARK
        stw  [p1 + M_MARK], r4
        stp  [p4 + M_BYTES], p5
@whole: stw  [p4 + M_OWNER], r12
        ldp  p1, [p4 + M_BYTES]
        subp p1, #M_HEADER
        addp p4, #M_HEADER
        movp p0, p4
        call clear_memory
        movp p0, p4
@done:  pop  r12
        popp p5
        popp p4
        ret

; Give a block back.
; In: p0 = its address, r2 = its owner. Out: p0 = 0, or an error if that is no block of the owner.
free:   ldp  p2, [memory_start]
@block: movp p3, p2
        addp p3, #M_HEADER
        cmpp p3, p0
        jeq  @found
        jgtu @wrong
        call next_block
        jne  @block
@wrong: movp p0, #BAD_ARGUMENT
        ret
@found: ldw  r3, [p2 + M_OWNER]
        cmp  r3, r2
        jne  @wrong
        mov  r3, #NOBODY
        stw  [p2 + M_OWNER], r3
        movp p0, #0
        ret

; Give back all that a process has.
; In: r2 = owner.
free_all:
        ldp  p2, [memory_start]
@block: ldw  r3, [p2 + M_OWNER]
        cmp  r3, r2
        jne  @other
        mov  r3, #NOBODY
        stw  [p2 + M_OWNER], r3
@other: call next_block
        jne  @block
        ret

; In: r2 = owner. Out: p0 = bytes that it has.
memory_of:
        movp p0, #0
        ldp  p2, [memory_start]
@block: ldw  r3, [p2 + M_OWNER]
        cmp  r3, r2
        jne  @other
        ldp  p3, [p2 + M_BYTES]
        addp p0, p3
@other: call next_block
        jne  @block
        ret

; In: p2 = a block. Out: p2 = the next, and Z is set if there is none. Only p2 and p3 change.
next_block:
        ldw  r6, [p2 + M_MARK]
        cmp  r6, #MARK
        jne  memory_damaged
        ldp  p3, [p2 + M_BYTES]
        addp p2, p3
        ldp  p3, [memory_end]
        cmpp p2, p3
        ret

memory_damaged:
        movp p0, #@text
        jmp  panic
@text:  .byte "a program wrote over memory that is not its own", 0

; Whether a program may read or write somewhere.
; In: p1 = address, p2 = bytes. Out: Z is set if it is fine. p1 and p2 stay.
check_memory:
        cmpp p1, #WORK_RAM
        jltu @no
        movp p3, p1
        addp p3, p2
        cmpp p3, p1
        jltu @no
        cmpp p1, #VIDEO
        jgeu @video
        ldp  p0, [memory_end]
@compare:
        cmpp p3, p0
        jgtu @no
        cmp  r0, r0
        ret
@video: ldp  p0, [VIDEO_SIZE]
        addp p0, #VIDEO
        jmp  @compare
@no:    mov  r0, #1
        test r0, r0
        ret

do_allocate:
        ldp  p1, [current]
        ldw  r2, [p1 + P_NUMBER]
        call allocate
        cmpp p0, #0
        jne  @done
        movp p0, #NO_MEMORY
@done:  ret

do_free:
        ldp  p1, [current]
        ldw  r2, [p1 + P_NUMBER]
        jmp  free
