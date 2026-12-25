; Disks as clusters: the table of each in memory, and a few clusters that were used last. files.asm makes
; files of them.
;
; Everything here needs `lock_files`, because a process that waits for a disk lets others run. `disk` is
; the record of the disk in question.

D_PORT     = 0                          ; the registers of its port, or 0 for no disk
D_START    = 4                          ; the block where its files begin
D_CLUSTERS = 8
D_ROOT     = 12
D_TABLE    = 16                         ; address of its table
D_CHANGED  = 20                         ; address of a byte for each block of the table: 1 if it has to be written
D_BLOCKS   = 24                         ; how many of those
D_FREE     = 28                         ; free clusters
D_NEXT     = 32                         ; where to look for one
D_CHANGES  = 36                         ; 1 if it can be written
D_NAME     = 38
D_SIZE     = 72

CACHED        = 15                      ; clusters in memory
CACHE_BUFFERS = WORK_RAM + $1000        ; up to where the BIOS loads the kernel

C_DISK    = 0                           ; the disk's record, or 0
C_CLUSTER = 4
C_USED    = 8                           ; when, to find the one that nobody used for longest
C_CHANGED = 12                          ; a bit for each block that has to be written
C_SIZE    = 16

PORTS = 4

        .var disks, PORTS * D_SIZE
        .var root_disk, 4               ; the one that the system started from
        .var disk, 4
        .var cache, CACHED * C_SIZE
        .var cache_uses, 4
        .var files_owner, 4             ; the process that has the lock, or 0

; ---- The lock

; Wait until nobody else works with files. All registers stay.
lock_files:
        pushp p0
        pushp p1
        pushp p2
        pushp p3
@again: ldp  p0, [files_owner]
        cmpp p0, #0
        jeq  @take
        di
        mov  r0, #WAIT_FILES
        movp p1, #0
        call block
        jmp  @again
@take:  ldp  p0, [current]
        stp  [files_owner], p0
        popp p3
        popp p2
        popp p1
        popp p0
        ret

unlock_files:                           ; all registers stay
        pushp p0
        pushp p1
        pushp p2
        pushp p3
        movp p0, #0
        stp  [files_owner], p0
        mov  r0, #WAIT_FILES
        movp p1, #0
        call wake
        popp p3
        popp p2
        popp p1
        popp p0
        ret

; Give the lock back if the process that ends still has it.
leave_files:
        ldp  p0, [files_owner]
        ldp  p1, [current]
        cmpp p0, p1
        jeq  unlock_files
        ret

; ---- Clusters

; Move blocks of `disk` to or from memory, and let others run until that is done.
; In: p0 = first block, p1 = address, r4 = how many, r5 = READ_BLOCKS or WRITE_BLOCKS.
move_blocks:
        ldp  p3, [disk]
        pushp p4
        ldp  p4, [p3 + D_START]
        addp p0, p4
        popp p4
        ldp  p3, [p3 + D_PORT]
        stp  [p3 + DEVICE_BLOCK], p0
        stp  [p3 + DEVICE_ADDRESS], p1
        stw  [p3 + DEVICE_COUNT], r4
        stw  [p3 + DEVICE_COMMAND], r5
@wait:  di
        ldw  r0, [p3 + DEVICE_BUSY]
        test r0, r0
        jeq  @done
        movp p1, p3
        pushp p3
        mov  r0, #WAIT_DEVICE
        call block
        popp p3
        jmp  @wait
@done:  ei
        ret

on_device:
        enter_interrupt
        mov  r0, #WAIT_DEVICE
        movp p1, #DEVICE1
@next:  ldw  r4, [p1 + DEVICE_BUSY]
        test r4, r4
        jne  @busy
        call wake
@busy:  addp p1, #DEVICE_SIZE
        cmpp p1, #DEVICE1 + PORTS * DEVICE_SIZE
        jne  @next
        call drive_adapter
        jmp  leave_interrupt

; Move whole clusters.
; In: p0 = the first, p1 = address, r4 = how many, up to 4,096, r5 = READ_BLOCKS or WRITE_BLOCKS.
move_clusters:
        shlp p0, #3
        shl  r4, #3
        jmp  move_blocks

; Have a cluster in memory. It may go when another 14 were asked for.
; In: p0 = cluster, r2 = 1, or 0 if what it has does not matter: then it is full of 0.
; Out: p0 = its bytes, p1 = its record in `cache`.
get_cluster:
        pushp p4
        pushp p5
        pushp p6
        movp p5, p0
        mov  r12, r2
        ldp  p2, [disk]
        ldp  p0, [cache_uses]
        addp p0, #1
        stp  [cache_uses], p0
        movp p3, #cache
        movp p4, p3                     ; the one to give up
@next:  ldp  p1, [p3 + C_CLUSTER]
        cmpp p1, p5
        jne  @other
        ldp  p1, [p3 + C_DISK]
        cmpp p1, p2
        jeq  @found
@other: ldp  p0, [p3 + C_USED]
        ldp  p1, [p4 + C_USED]
        cmpp p0, p1
        jgeu @newer
        movp p4, p3
@newer: addp p3, #C_SIZE
        cmpp p3, #cache + CACHED * C_SIZE
        jne  @next
        movp p0, p4
        call write_cached
        movp p0, #0                     ; until it has been read
        stp  [p4 + C_DISK], p0
        test r12, r12
        jeq  @empty
        movp p0, p4
        call buffer_of
        movp p1, p0
        movp p0, p5
        mov  r4, #1
        mov  r5, #READ_BLOCKS
        call move_clusters
        jmp  @have
@found: movp p4, p3
        test r12, r12
        jne  @have
@empty: movp p0, p4
        call buffer_of
        movp p1, #CLUSTER_SIZE
        call clear_memory
@have:  stp  [p4 + C_CLUSTER], p5
        ldp  p0, [disk]
        stp  [p4 + C_DISK], p0
        ldp  p0, [cache_uses]
        stp  [p4 + C_USED], p0
        movp p0, p4
        call buffer_of
        movp p1, p4
        popp p6
        popp p5
        popp p4
        ret

; In: p0 = a record in `cache`. Out: p0 = its bytes. Changes nothing else.
buffer_of:
        subp p0, #cache
        shlp p0, #8                     ; CLUSTER_SIZE / C_SIZE
        addp p0, #CACHE_BUFFERS
        ret

; Write what has changed in a cluster. Its disk may be another than `disk`.
; In: p0 = its record in `cache`.
write_cached:
        pushp p4
        pushp p5
        movp p4, p0
        ldw  r1, [p4 + C_CHANGED]
        test r1, r1
        jeq  @done
        ldp  p5, [disk]
        ldp  p1, [p4 + C_DISK]
        stp  [disk], p1
        ldw  r1, [p4 + C_CHANGED]
        mov  r6, #0                     ; the first
@first: test r1, #1
        jne  @has
        shr  r1, #1
        add  r6, #1
        jmp  @first
@has:   mov  r4, #0                     ; how many up to the last
@count: add  r4, #1
        shr  r1, #1
        jne  @count
        push r4
        movp p0, p4
        call buffer_of
        movp p1, p0
        ext  p2, r6
        shlp p2, #9
        addp p1, p2
        ldp  p0, [p4 + C_CLUSTER]
        shlp p0, #3
        ext  p2, r6
        addp p0, p2
        pop  r4
        mov  r5, #WRITE_BLOCKS
        call move_blocks
        mov  r0, #0
        stw  [p4 + C_CHANGED], r0
        stp  [disk], p5
@done:  popp p5
        popp p4
        ret

; Write all clusters of `disk` that have changed.
write_clusters:
        pushp p4
        movp p4, #cache
@next:  ldp  p0, [p4 + C_DISK]
        ldp  p1, [disk]
        cmpp p0, p1
        jne  @other
        movp p0, p4
        call write_cached
@other: addp p4, #C_SIZE
        cmpp p4, #cache + CACHED * C_SIZE
        jne  @next
        popp p4
        ret

; Clusters are written from elsewhere, so those in memory are out of date.
; In: p0 = first, p1 = how many.
forget_clusters:
        pushp p4
        pushp p5
        movp p4, #cache
        ldp  p5, [disk]
@next:  ldp  p2, [p4 + C_DISK]
        cmpp p2, p5
        jne  @other
        ldp  p2, [p4 + C_CLUSTER]
        subp p2, p0
        cmpp p2, p1
        jgeu @other
        movp p2, #0
        stp  [p4 + C_DISK], p2
        stp  [p4 + C_USED], p2
        stw  [p4 + C_CHANGED], r4
@other: addp p4, #C_SIZE
        cmpp p4, #cache + CACHED * C_SIZE
        jne  @next
        popp p5
        popp p4
        ret

; Write one block of a cluster now.
; In: p1 = its record in `cache`, r0 = offset of something in the block.
write_block:
        shr  r0, #9
        mov  r4, #1
        shl  r4, r0
        ldw  r5, [p1 + C_CHANGED]
        or   r5, r4
        stw  [p1 + C_CHANGED], r5
        movp p0, p1
        jmp  write_cached

; ---- The table

; In: p0 = cluster. Out: p0 = the next one of its chain, or LAST_CLUSTER. Changes p1.
next_cluster:
        shlp p0, #2
        ldp  p1, [disk]
        ldp  p1, [p1 + D_TABLE]
        addp p0, p1
        ldp  p0, [p0]
        ret

; In: p0 = cluster, p1 = what comes after it, or LAST_CLUSTER, or 0 for a free one. Changes p2 and p3.
set_next:
        ldp  p3, [disk]
        ldp  p2, [p3 + D_TABLE]
        ldp  p3, [p3 + D_CHANGED]
        shlp p0, #2
        addp p2, p0
        stp  [p2], p1
        shrp p0, #9
        addp p3, p0
        mov  r4, #1
        stb  [p3], r4
        ret

; Out: p0 = a cluster that was free and is now a chain of its own, or 0 if the disk is full.
allocate_cluster:
        pushp p4
        pushp p5
        ldp  p4, [disk]
        ldp  p0, [p4 + D_FREE]
        cmpp p0, #0
        jeq  @done
        subp p0, #1
        stp  [p4 + D_FREE], p0
        ldp  p0, [p4 + D_NEXT]
        ldp  p5, [p4 + D_TABLE]
        ldp  p2, [p4 + D_CLUSTERS]
@next:  addp p0, #1
        cmpp p0, p2
        jltu @look
        movp p0, #1
@look:  movp p1, p0
        shlp p1, #2
        addp p1, p5
        ldp  p1, [p1]
        cmpp p1, #0
        jne  @next
        stp  [p4 + D_NEXT], p0
        pushp p0
        movp p1, #LAST_CLUSTER
        call set_next
        popp p0
@done:  popp p5
        popp p4
        ret

; Make a chain free, in memory only.
; In: p0 = its first cluster, or 0.
free_chain:
        pushp p4
        pushp p5
        movp p4, p0
        cmpp p4, #0
        jeq  @done
@next:  movp p0, p4
        call next_cluster
        movp p5, p0
        movp p0, p4
        movp p1, #0
        call set_next
        ldp  p1, [disk]
        ldp  p0, [p1 + D_FREE]
        addp p0, #1
        stp  [p1 + D_FREE], p0
        movp p0, p4
        movp p1, #1
        call forget_clusters
        movp p4, p5
        cmpp p4, #LAST_CLUSTER
        jne  @next
@done:  popp p5
        popp p4
        ret

; Write what has changed in the table of `disk`.
write_table:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        ldp  p4, [disk]
        ldp  p5, [p4 + D_CHANGED]
        movp p6, #0                     ; a block of the table
        ldp  p7, [p4 + D_BLOCKS]
@next:  movp p0, p5
        addp p0, p6
        ldb  r2, [p0]
        test r2, r2
        jeq  @other
        mov  r4, #0                     ; how many together
        mov  r3, #0
@count: stb  [p0], r3
        add  r4, #1
        addp p0, #1
        ldb  r2, [p0]                   ; after the last one is a 0
        test r2, r2
        jne  @count
        movp p1, p6
        shlp p1, #9
        ldp  p0, [p4 + D_TABLE]
        addp p1, p0
        movp p0, p6
        addp p0, #1                     ; the header is before it
        mov  r5, #WRITE_BLOCKS
        call move_blocks
@other: addp p6, #1
        cmpp p6, p7
        jne  @next
        popp p7
        popp p6
        popp p5
        popp p4
        ret

; ---- Finding disks

        .var header, BLOCK_SIZE

; Look for a disk with files in every port.
; In: r0 = the port that the system started from, from 1.
find_disks:
        push r8
        push r9
        pushp p5
        mov  r9, r0
        mov  r8, #0
        movp p5, #disks
@next:  stp  [disk], p5
        mov  r0, r8
        call find_disk
        add  r8, #1
        cmp  r8, r9
        jne  @other
        ldp  p0, [p5 + D_PORT]
        cmpp p0, #0
        jeq  @other
        stp  [root_disk], p5
@other: addp p5, #D_SIZE
        cmp  r8, #PORTS
        jne  @next
        popp p5
        pop  r9
        pop  r8
        ret

; Look at one port. What is there may be a disk, or a cartridge that has one after its program.
; In: r0 = port, from 0, `disk` = its record, which is empty.
find_disk:
        pushp p4
        pushp p5
        ldp  p4, [disk]
        ext  p5, r0
        shlp p5, #6                     ; DEVICE_SIZE
        addp p5, #DEVICE1
        ldw  r0, [p5 + DEVICE_TYPE]
        mov  r2, #1
        cmp  r0, #TYPE_DISK
        jeq  @writes
        mov  r2, #0
        cmp  r0, #TYPE_CARTRIDGE
        jne  @done
@writes:
        stw  [p4 + D_CHANGES], r2
        stp  [p4 + D_PORT], p5
        call @read_header
        ldw  r0, [p5 + DEVICE_TYPE]
        cmp  r0, #TYPE_CARTRIDGE
        jne  @look
        ldp  p0, [header + 12]          ; the length of its program is in the upper 3 bytes
        shrp p0, #8
        addp p0, #BLOCK_SIZE - 1
        shrp p0, #9
        stp  [p4 + D_START], p0
        ldp  p1, [p5 + DEVICE_BLOCKS]
        cmpp p0, p1
        jgeu @no
        call @read_header
@look:  movp p0, #header
        movp p1, #disk_magic
@letter:
        ldw  r4, [p0]
        ldw  r5, [p1]
        cmp  r4, r5
        jne  @no
        addp p0, #2
        addp p1, #2
        cmpp p1, #disk_magic + 12
        jne  @letter
        ldp  p0, [header + HEADER_CLUSTERS]
        stp  [p4 + D_CLUSTERS], p0
        shlp p0, #3
        ldp  p1, [p4 + D_START]
        addp p0, p1
        ldp  p1, [p5 + DEVICE_BLOCKS]
        cmpp p0, p1
        jgtu @no
        ldp  p0, [header + HEADER_ROOT]
        stp  [p4 + D_ROOT], p0
        movp p0, #header + HEADER_NAME
        movp p1, p4
        addp p1, #D_NAME
        movp p2, #32
        call copy_memory
        ldp  p0, [p4 + D_CLUSTERS]      ; the table: 128 clusters to a block
        addp p0, #127
        shrp p0, #7
        cmpp p0, #$FFFF
        jgtu @no
        stp  [p4 + D_BLOCKS], p0
        movp p5, p0
        addp p0, #1                     ; and a 0 after them
        mov  r2, #KERNEL
        call allocate
        cmpp p0, #0
        jeq  @no
        stp  [p4 + D_CHANGED], p0
        movp p0, p5
        shlp p0, #9
        mov  r2, #KERNEL
        call allocate
        cmpp p0, #0
        jeq  @no
        stp  [p4 + D_TABLE], p0
        movp p1, p0
        movp p0, #1
        mov  r4, r10
        mov  r5, #READ_BLOCKS
        call move_blocks

        ldp  p0, [p4 + D_TABLE]         ; count what is free
        ldp  p1, [p4 + D_CLUSTERS]
        movp p3, #0
@count: ldp  p2, [p0]
        cmpp p2, #0
        jne  @used
        addp p3, #1
@used:  addp p0, #4
        subp p1, #1
        jne  @count
        stp  [p4 + D_FREE], p3
        ldw  r0, [p4 + D_CHANGES]
        test r0, r0
        jeq  @done
        movp p0, #header + HEADER_NOTED ; what a power cut interrupted
        movp p1, #changes
        movp p2, #CHANGES_SIZE
        call copy_memory
        ldp  p0, [changes]
        cmpp p0, #0
        jeq  @done
        cmpp p0, #MOST_CHANGES
        jgtu @no
        call make_changes
        jmp  @done
@no:    movp p0, #0
        stp  [p4 + D_PORT], p0
@done:  popp p5
        popp p4
        ret

@read_header:
        movp p0, #0
        movp p1, #header
        mov  r4, #1
        mov  r5, #READ_BLOCKS
        jmp  move_blocks

disk_magic:
        .byte "SLIMDISK"
        .long DISK_FORMAT

; Make a disk empty, with a name. What was on it is gone.
; In: r0 = port, from 1, p1 = name. Out: p0 = 0 or an error.
do_format:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        call lock_files
        sub  r0, #1
        cmp  r0, #PORTS
        jgeu @not_there
        ext  p5, r0                     ; its registers
        shlp p5, #6                     ; DEVICE_SIZE
        addp p5, #DEVICE1
        mov  r4, #D_SIZE
        mul  p0, r0, r4
        addp p0, #disks
        movp p4, p0
        ldw  r4, [p5 + DEVICE_TYPE]
        cmp  r4, #TYPE_DISK
        jne  @not_there
        movp p0, #header + BLOCK_SIZE
@zero:  subp p0, #2
        mov  r4, #0
        stw  [p0], r4
        cmpp p0, #header
        jne  @zero
        movp p0, #header + HEADER_NAME  ; at most 31 bytes
@name:  ldb  r4, [p1]
        test r4, r4
        jeq  @named
        cmpp p0, #header + HEADER_NAME + 31
        jeq  @bad_name
        stb  [p0], r4
        addp p0, #1
        addp p1, #1
        jmp  @name
@named: ldp  p0, [root_disk]
        cmpp p0, p4
        jeq  @in_use
        movp p1, #streams
@stream:
        ldw  r4, [p1 + S_KIND]
        test r4, r4
        jeq  @other
        ldp  p0, [p1 + S_DISK]
        cmpp p0, p4
        jeq  @in_use
@other: addp p1, #S_SIZE
        cmpp p1, #streams + STREAMS * S_SIZE
        jne  @stream

        stp  [disk], p4                 ; forget what is known about it
        ldp  p0, [p4 + D_TABLE]
        mov  r2, #KERNEL
        call free
        ldp  p0, [p4 + D_CHANGED]
        mov  r2, #KERNEL
        call free
        movp p1, #cache
@cached:
        ldp  p0, [p1 + C_DISK]
        cmpp p0, p4
        jne  @not_its
        movp p0, #0
        stp  [p1 + C_DISK], p0
        stw  [p1 + C_CHANGED], r0
@not_its:
        addp p1, #C_SIZE
        cmpp p1, #cache + CACHED * C_SIZE
        jne  @cached
        movp p0, p4
        movp p1, #D_SIZE
        call clear_memory
        stp  [p4 + D_PORT], p5

        ldp  p6, [p5 + DEVICE_BLOCKS]   ; clusters
        shrp p6, #3
        movp p0, p6                     ; the table's size, in whole clusters with the header
        shlp p0, #2
        addp p0, #BLOCK_SIZE + CLUSTER_SIZE - 1
        shrp p0, #12
        stp  [header + HEADER_ROOT], p0
        stp  [header + HEADER_CLUSTERS], p6
        addp p0, #1                     ; and the outermost folder
        movp p7, p0
        shlp p0, #12
        mov  r2, #KERNEL
        call allocate
        cmpp p0, #0
        jeq  @memory
        movp p6, p0
        addp p0, #BLOCK_SIZE            ; the clusters up to there are taken
        movp p1, #LAST_CLUSTER
        ldp  p2, [header + HEADER_ROOT]
@taken: stp  [p0], p1
        addp p0, #4
        subp p2, #1
        jges @taken
        movp p0, #0                     ; first without its header, so that it is no disk until the end
        movp p1, p6
        mov  r4, r14
        shl  r4, #3
        mov  r5, #WRITE_BLOCKS
        call move_blocks
        movp p0, p6
        mov  r2, #KERNEL
        call free
        movp p0, #disk_magic
        movp p1, #header
        movp p2, #12
        call copy_memory
        movp p0, #0
        movp p1, #header
        mov  r4, #1
        mov  r5, #WRITE_BLOCKS
        call move_blocks
        movp p0, p4                     ; and find it like any other
        movp p1, #D_SIZE
        call clear_memory
        movp p0, p5
        subp p0, #DEVICE1
        shrp p0, #6
        call find_disk
        movp p0, #0
        jmp  @done
@memory:
        movp p0, #NO_MEMORY
        jmp  @done
@bad_name:
        movp p0, #BAD_NAME
        jmp  @done
@in_use:
        movp p0, #IN_USE
        jmp  @done
@not_there:
        movp p0, #NOT_FOUND
@done:  call unlock_files
        popp p7
        popp p6
        popp p5
        popp p4
        ret

; Describe a disk.
; In: r0 = port, from 1, p1 = where the record goes. Out: p0 = 0 or an error.
do_disk:
        pushp p4
        pushp p5
        movp p5, p1
        mov  r8, r0
        movp p2, #DISK_SIZE
        call check_memory
        movp p0, #BAD_ARGUMENT
        jne  @done
        mov  r0, r8
        call disk_in
        movp p4, p0
        movp p0, #NOT_FOUND
        jeq  @done
        ldp  p0, [p4 + D_CLUSTERS]
        stp  [p5 + DISK_CLUSTERS], p0
        ldp  p0, [p4 + D_FREE]
        stp  [p5 + DISK_FREE], p0
        ldw  r0, [p4 + D_CHANGES]
        stw  [p5 + DISK_CHANGES], r0
        movp p0, p4
        addp p0, #D_NAME
        movp p1, p5
        addp p1, #DISK_NAME
        movp p2, #32
        call copy_memory
        movp p0, #0
@done:  popp p5
        popp p4
        ret

; In: r0 = port, from 1. Out: p0 = the record of its disk, and Z is set if there is none.
disk_in:
        sub  r0, #1
        cmp  r0, #PORTS
        jgeu @none
        mov  r2, #D_SIZE
        mul  p0, r0, r2
        addp p0, #disks
        ldp  p1, [p0 + D_PORT]
        cmpp p1, #0
        ret
@none:  cmp  r0, r0
        ret
