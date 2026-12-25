; df: lists the disks, and how much room they have.
        .console 3
        .title "df"
        .id    "df"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"

        .var record, DISK_SIZE

start:  movp p0, #@head
        call print
        mov  r8, #1                     ; port
@next:  mov  r0, r8
        movp p1, #record
        call ooze_disk
        cmpp p0, #0
        jne  @other
        ext  p0, r8
        mov  r2, #4
        call print_number_wide
        ldp  p0, [record + DISK_CLUSTERS]
        shlp p0, #2                     ; KB in a cluster
        mov  r2, #12
        call print_number_wide
        ldp  p0, [record + DISK_FREE]
        shlp p0, #2
        mov  r2, #12
        call print_number_wide
        movp p0, #@changes
        ldw  r2, [record + DISK_CHANGES]
        test r2, r2
        jne  @kind
        movp p0, #@fixed
@kind:  call print
        movp p0, #record + DISK_NAME
        call print
        call new_line
@other: add  r8, #1
        cmp  r8, #5
        jne  @next
        jmp  succeed
@head:  .byte 27, "[1mPORT      KBytes        Free  Changes  Name", 27, "[m\n", 0
@changes:
        .byte "  yes      ", 0
@fixed: .byte "  no       ", 0
