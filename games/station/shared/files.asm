; Files on a disk, as docs/station/DISK.md describes them. This finds, reads and changes files.
; `crates/disk` is the same in Rust.
;
;       movp p0, #DEVICE1
;       call open_disk          ; r0 is 0 if that is no disk with files
;       movp p0, #path          ; "system/start", 0
;       call find_file          ; r0 is 0 if there is none
;       movp p0, #buffer
;       call read_file

CLUSTER_SIZE   = 4096
CLUSTER_BLOCKS = CLUSTER_SIZE / BLOCK_SIZE
LAST_CLUSTER   = $FFFFFFFF
DISK_FORMAT    = 1

HEADER_FORMAT   = 8
HEADER_CLUSTERS = 12
HEADER_ROOT     = 16

ENTRY_KIND    = 0
ENTRY_PROGRAM = 2
ENTRY_CLUSTER = 4
ENTRY_BYTES   = 8
ENTRY_DATE    = 12
ENTRY_NAME    = 16
ENTRY_SIZE    = 128
IS_FILE   = 1
IS_FOLDER = 2

        .var disk, 4                    ; the registers of the disk's port
        .var disk_header, BLOCK_SIZE
        .var table_part, BLOCK_SIZE     ; a block of the table
        .var table_block, 4             ; which one, or 0
        .var folder_part, CLUSTER_SIZE  ; a cluster of a folder
        .var folder_cluster, 4          ; which one
        .var entry, 4                   ; the entry that `find_file` found, in `folder_part`

; Move blocks between the disk and memory, and wait until that is done.
; In: p0 = first block, p1 = address, r4 = how many, r5 = READ_BLOCKS or WRITE_BLOCKS.
move_blocks:
        push r8
        ldp  p3, [disk]
@ready: ldw  r8, [p3 + DEVICE_BUSY]     ; a fault can leave a command behind
        test r8, r8
        jne  @ready
        stp  [p3 + DEVICE_BLOCK], p0
        stp  [p3 + DEVICE_ADDRESS], p1
        stw  [p3 + DEVICE_COUNT], r4
        stw  [p3 + DEVICE_COMMAND], r5
@wait:  ldw  r8, [p3 + DEVICE_BUSY]
        test r8, r8
        jne  @wait
        pop  r8
        ret

; Use the disk in a port.
; In: p0 = the port's registers. Out: r0 = 1, or 0 if that is no disk with files.
open_disk:
        stp  [disk], p0
        ldw  r2, [p0 + DEVICE_TYPE]
        cmp  r2, #TYPE_DISK
        jne  @no
        movp p0, #0
        stp  [table_block], p0
        movp p1, #disk_header
        mov  r4, #1
        mov  r5, #READ_BLOCKS
        call move_blocks
        movp p3, #disk_header
        movp p2, #@magic
@next:  ldw  r0, [p3]
        ldw  r1, [p2]
        cmp  r0, r1
        jne  @no
        addp p3, #2
        addp p2, #2
        cmpp p2, #@magic + 12
        jne  @next
        ldp  p0, [disk_header + HEADER_CLUSTERS]
        shlp p0, #3                     ; CLUSTER_BLOCKS
        ldp  p1, [disk]
        ldp  p1, [p1 + DEVICE_BLOCKS]
        cmpp p0, p1
        jgtu @no
        mov  r0, #1
        ret
@no:    mov  r0, #0
        ret
@magic: .byte "SLIMDISK"
        .long DISK_FORMAT

; In: p0 = cluster. Out: p0 = the next one of its chain, or LAST_CLUSTER.
next_cluster:
        pushp p4
        mov  r8, r0
        and  r8, #BLOCK_SIZE / 4 - 1
        shl  r8, #2
        shrp p0, #7                     ; numbers in a block
        addp p0, #1                     ; the table comes after the header
        ldp  p1, [table_block]
        cmpp p0, p1
        jeq  @there
        stp  [table_block], p0
        movp p1, #table_part
        mov  r4, #1
        mov  r5, #READ_BLOCKS
        call move_blocks
@there: ext  p1, r8
        addp p1, #table_part
        ldp  p0, [p1]
        popp p4
        ret

; Find a file.
; In: p0 = its path, with `/` between names and 0 at the end. Out: r0 = 1 and `entry`, or r0 = 0.
find_file:
        pushp p4
        pushp p5
        movp p4, p0
        ldp  p5, [disk_header + HEADER_ROOT]
@folder:                                ; p4 = the next name, p5 = a cluster of the folder it is in
        stp  [folder_cluster], p5
        movp p0, p5
        shlp p0, #3
        movp p1, #folder_part
        mov  r4, #CLUSTER_BLOCKS
        mov  r5, #READ_BLOCKS
        call move_blocks
        movp p2, #folder_part
@entry: ldw  r0, [p2 + ENTRY_KIND]
        test r0, r0
        jeq  @next
        movp p0, p4                     ; compare the names
        movp p3, p2
@letter:
        ldb  r2, [p0]
        ldb  r3, [p3 + ENTRY_NAME]
        test r3, r3
        jeq  @end
        cmp  r2, r3
        jne  @next
        addp p0, #1
        addp p3, #1
        jmp  @letter
@end:   ldw  r3, [p2 + ENTRY_KIND]
        test r2, r2
        jeq  @last
        cmp  r2, #'/'
        jne  @next
        cmp  r3, #IS_FOLDER
        jne  @none
        addp p0, #1
        movp p4, p0
        ldp  p5, [p2 + ENTRY_CLUSTER]
        jmp  @folder
@last:  cmp  r3, #IS_FILE
        jne  @none
        stp  [entry], p2
        mov  r0, #1
        jmp  @done
@next:  addp p2, #ENTRY_SIZE
        cmpp p2, #folder_part + CLUSTER_SIZE
        jne  @entry
        movp p0, p5
        call next_cluster
        movp p5, p0
        cmpp p5, #LAST_CLUSTER
        jne  @folder
@none:  mov  r0, #0
@done:  popp p5
        popp p4
        ret

; Read all of `entry` into memory. It takes whole clusters there, so up to 4,095 bytes more than the
; file has.
; In: p0 = where to.
read_file:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        movp p4, p0
        ldp  p5, [entry]
        ldp  p5, [p5 + ENTRY_CLUSTER]
        cmpp p5, #0
        jeq  @done                      ; it is empty
@part:  movp p6, p5                     ; p5 to p6 are clusters one after another
@grow:  movp p0, p6
        call next_cluster
        movp p7, p0
        subp p0, #1
        cmpp p0, p6
        jne  @read
        movp p1, p6
        subp p1, p5
        cmpp p1, #1024                  ; not too many for DEVICE_COUNT
        jeq  @read
        movp p6, p7
        jmp  @grow
@read:  subp p6, p5
        addp p6, #1
        movp p0, p5
        shlp p0, #3
        movp p1, p4
        mov  r4, r12
        shl  r4, #3
        mov  r5, #READ_BLOCKS
        call move_blocks
        shlp p6, #12                    ; CLUSTER_SIZE
        addp p4, p6
        movp p5, p7
        cmpp p5, #LAST_CLUSTER
        jne  @part
@done:  popp p7
        popp p6
        popp p5
        popp p4
        ret

; Put other bytes into `entry`, whose file has exactly one cluster.
; In: p0 = bytes, up to CLUSTER_SIZE, p1 = how many, at least 1. All of CLUSTER_SIZE has to be there.
replace_file:
        pushp p4
        ldp  p4, [entry]
        stp  [p4 + ENTRY_BYTES], p1
        movp p1, p0
        ldp  p0, [CLOCK]
        stp  [p4 + ENTRY_DATE], p0
        ldp  p0, [p4 + ENTRY_CLUSTER]
        shlp p0, #3
        mov  r4, #CLUSTER_BLOCKS
        mov  r5, #WRITE_BLOCKS
        call move_blocks
        subp p4, #folder_part           ; the block with the entry
        shrp p4, #9
        ldp  p0, [folder_cluster]
        shlp p0, #3
        addp p0, p4
        movp p1, p4
        shlp p1, #9
        addp p1, #folder_part
        mov  r4, #1
        mov  r5, #WRITE_BLOCKS
        call move_blocks
        popp p4
        ret
