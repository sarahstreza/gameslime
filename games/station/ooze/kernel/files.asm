; Files and folders, as docs/station/DISK.md describes them on a disk, and the calls that use them.
;
; A change goes to the disk in the order that DISK.md gives, so that the disk works after a power cut. A
; file that is being written changes when it is closed: until then, its entry leads to what it had.

STREAMS = 64

S_KIND      = 0                         ; 0 for none
S_USERS     = 2                         ; processes that have it, some perhaps twice
S_MODE      = 4                         ; what it can do: CAN_READ and CAN_WRITE
S_CHANGED   = 6                         ; 1 if its entry has to be written
S_DISK      = 8
S_FIRST     = 12                        ; its first cluster, or 0
S_BYTES     = 16
S_POSITION  = 20                        ; in bytes, or in entries for a folder
S_AT        = 24                        ; the cluster that was used last: which one of the file it is
S_AT_CLUSTER = 28                       ; and its number, or 0
S_OLD       = 32                        ; a chain to free when it is closed, or 0
S_LINK_FROM = 36                        ; where a chain that is on the disk will go on, or 0
S_LINK_TO   = 40
S_ENTRY     = 44                        ; the cluster with its entry, or 0
S_ENTRY_AT  = 48                        ; and where in it
S_ON_DISK   = 50                        ; 1 if an entry leads to its chain
S_PIPE      = 52
S_QUEUE     = 52                        ; of a channel
S_CHANNEL   = 56                        ; its number
S_SIZE      = 60

A_TERMINAL = 1
A_FILE     = 2
A_FOLDER   = 3
A_PIPE     = 4
A_CHANNEL  = 6
THE_DISKS  = 5                          ; the folder `disks`, which is on no disk

CAN_READ  = 1
CAN_WRITE = 2

        .var streams, STREAMS * S_SIZE
        .var path, PATH_SIZE            ; from the outermost folder, which is empty here
        .var found, ENTRY_SIZE          ; the entry that `find` found
        .var found_cluster, 4           ; where it is, or 0 for the outermost folder
        .var found_at, 2
        .var parent, 4                  ; first cluster of the folder that has it, or would have it, or 0
        .var last_name, 4               ; the last name in `path`

; ---- Paths

; Put a path into `path`: from the outermost folder on, and without `.`, `..` and empty names.
; In: p0 = the path. Out: p0 = 0 or an error.
make_path:
        pushp p4
        pushp p5
        pushp p6
        movp p4, p0
        movp p5, #path
        ldb  r0, [p4]
        cmp  r0, #'/'
        jeq  @next
        ldp  p3, [current]
        addp p3, #P_FOLDER
@folder:
        ldb  r0, [p3]
        test r0, r0
        jeq  @next
        stb  [p5], r0
        addp p3, #1
        addp p5, #1
        jmp  @folder
@next:  ldb  r0, [p4]
        cmp  r0, #'/'
        jne  @name
        addp p4, #1
        jmp  @next
@name:  test r0, r0
        jeq  @done
        movp p6, p4
@letter:
        ldb  r0, [p4]
        test r0, r0
        jeq  @measure
        cmp  r0, #'/'
        jeq  @measure
        cmp  r0, #32
        jltu @bad
        addp p4, #1
        jmp  @letter
@measure:
        movp p1, p4
        subp p1, p6
        ldb  r0, [p6]
        cmp  r0, #'.'
        jne  @add
        cmpp p1, #1
        jeq  @next
        cmpp p1, #2
        jne  @add
        ldb  r0, [p6 + 1]
        cmp  r0, #'.'
        jne  @add
@up:    cmpp p5, #path
        jeq  @next
        subp p5, #1
        ldb  r0, [p5]
        cmp  r0, #'/'
        jne  @up
        jmp  @next
@add:   cmpp p1, #NAME_SIZE
        jgeu @bad
        movp p0, p5
        addp p0, p1
        cmpp p0, #path + PATH_SIZE - 1
        jgeu @bad
        mov  r0, #'/'
@copy:  stb  [p5], r0
        addp p5, #1
        cmpp p6, p4
        jeq  @next
        ldb  r0, [p6]
        addp p6, #1
        jmp  @copy
@done:  mov  r0, #0
        stb  [p5], r0
        movp p0, #0
        jmp  @end
@bad:   movp p0, #BAD_NAME
@end:   popp p6
        popp p5
        popp p4
        ret

; Whether `path` starts with a text and then ends or goes on with `/`.
; In: p0 = the text. Out: Z is set if so, and p1 = the rest of `path`.
starts_with:
        movp p1, #path
@next:  ldb  r4, [p0]
        test r4, r4
        jeq  @end
        ldb  r5, [p1]
        cmp  r4, r5
        jne  @no
        addp p0, #1
        addp p1, #1
        jmp  @next
@end:   ldb  r5, [p1]
        test r5, r5
        jeq  @no
        cmp  r5, #'/'
@no:    ret

; Find what `path` leads to. Every other disk is in the folder `disks` under the number of its port.
; Out: p0 = 0, `disk` and `found`, or an error. For NOT_FOUND, `parent` is where it could be made.
find:   pushp p4
        pushp p5
        pushp p6
        movp p0, #0
        stp  [parent], p0
        stp  [found_cluster], p0
        ldp  p0, [root_disk]
        stp  [disk], p0
        movp p4, #path
        movp p0, #disks_path
        call starts_with
        jne  @walk
        ldb  r0, [p1]
        test r0, r0
        jeq  @disks
        ldb  r0, [p1 + 1]               ; `/` and a digit
        ldb  r1, [p1 + 2]
        movp p4, p1
        addp p4, #2
        test r1, r1
        jeq  @one
        cmp  r1, #'/'
        jne  @no
@one:   sub  r0, #'0'
        call disk_in
        jeq  @no
        stp  [disk], p0
@walk:  ldb  r0, [p4]
        ldp  p5, [disk]
        ldp  p5, [p5 + D_ROOT]
        test r0, r0
        jeq  @outermost
@step:  addp p4, #1                     ; p4 = a name, p5 = the folder that it is in
        movp p0, p5
        movp p1, p4
        call find_name
        movp p6, p4
@letter:
        ldb  r1, [p6]
        test r1, r1
        jeq  @last
        cmp  r1, #'/'
        jeq  @middle
        addp p6, #1
        jmp  @letter
@middle:
        test r0, r0
        jeq  @no
        ldw  r0, [found + ENTRY_KIND]
        cmp  r0, #IS_FOLDER
        jne  @not_a_folder
        ldp  p5, [found + ENTRY_CLUSTER]
        movp p4, p6
        jmp  @step
@last:  stp  [parent], p5
        stp  [last_name], p4
        test r0, r0
        jne  @yes
@no:    movp p0, #NOT_FOUND
        jmp  @done
@not_a_folder:
        movp p0, #NOT_A_FOLDER
        jmp  @done
@disks: movp p5, #0
@outermost:                             ; it has no entry, so make one up
        movp p0, #found
        movp p1, #ENTRY_SIZE
        call clear_memory
        mov  r0, #IS_FOLDER
        stw  [found + ENTRY_KIND], r0
        stp  [found + ENTRY_CLUSTER], p5
        mov  r0, #'/'
        stb  [found + ENTRY_NAME], r0
        movp p0, #0
        stp  [found_cluster], p0
@yes:   movp p0, #0
@done:  popp p6
        popp p5
        popp p4
        ret

disks_path:
        .byte "/disks", 0

; Look for a name in a folder.
; In: p0 = the folder's first cluster, p1 = the name, which ends in 0 or `/`.
; Out: r0 = 1, `found`, `found_cluster` and `found_at`, or r0 = 0.
find_name:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        movp p4, p0
        movp p5, p1
@cluster:
        movp p0, p4
        mov  r2, #1
        call get_cluster
        movp p6, p0
        movp p7, p0
        addp p7, #CLUSTER_SIZE
@entry: ldw  r0, [p6 + ENTRY_KIND]
        test r0, r0
        jeq  @other
        movp p0, p5
        movp p1, p6
@letter:
        ldb  r4, [p0]
        cmp  r4, #'/'
        jne  @compare
        mov  r4, #0
@compare:
        ldb  r5, [p1 + ENTRY_NAME]
        cmp  r4, r5
        jne  @other
        test r4, r4
        jeq  @found
        addp p0, #1
        addp p1, #1
        jmp  @letter
@other: addp p6, #ENTRY_SIZE
        cmpp p6, p7
        jne  @entry
        movp p0, p4
        call next_cluster
        movp p4, p0
        cmpp p4, #LAST_CLUSTER
        jne  @cluster
        mov  r0, #0
        jmp  @done
@found: stp  [found_cluster], p4
        mov  r0, r12
        and  r0, #CLUSTER_SIZE - 1
        stw  [found_at], r0
        movp p0, p6
        movp p1, #found
        movp p2, #ENTRY_SIZE
        call copy_memory
        mov  r0, #1
@done:  popp p7
        popp p6
        popp p5
        popp p4
        ret

; ---- Entries

; Write `found` to `found_cluster` and `found_at`, now.
write_entry:
        ldp  p0, [found_cluster]
        mov  r2, #1
        call get_cluster
        pushp p1
        ldw  r4, [found_at]
        ext  p2, r4
        addp p0, p2
        movp p1, p0
        movp p0, #found
        movp p2, #ENTRY_SIZE
        call copy_memory
        popp p1
        ldw  r0, [found_at]
        jmp  write_block

; Entries that have to change together go into `changes`. They are written to the disk's header first, so
; that a power cut between them is made up for when the disk is found again.
CHANGES_SIZE = 4 + MOST_CHANGES * CHANGE_SIZE

        .var changes, CHANGES_SIZE

; Add `found` to them, for `found_cluster` and `found_at`. `write_changes` has to follow.
add_change:
        ldp  p0, [changes]
        movp p1, p0
        addp p1, #1
        stp  [changes], p1
        mov  r2, #CHANGE_SIZE
        mul  p1, r0, r2
        addp p1, #changes + 4
        ldp  p0, [found_cluster]
        stp  [p1 + CHANGE_CLUSTER], p0
        ldw  r0, [found_at]
        ext  p0, r0
        stp  [p1 + CHANGE_AT], p0
        addp p1, #CHANGE_ENTRY
        movp p0, #found
        movp p2, #ENTRY_SIZE
        jmp  copy_memory

write_changes:
        movp p0, #0
        mov  r2, #1
        call get_cluster
        pushp p1
        movp p1, p0
        addp p1, #HEADER_NOTED
        movp p0, #changes
        movp p2, #CHANGES_SIZE
        call copy_memory
        popp p1
        mov  r0, #0
        call write_block
; Go on after the header has them.
make_changes:
        pushp p4
        pushp p5
        ldp  p5, [changes]
        movp p4, #changes + 4
@next:  ldp  p0, [p4 + CHANGE_CLUSTER]
        stp  [found_cluster], p0
        ldp  p0, [p4 + CHANGE_AT]
        stw  [found_at], r0
        movp p0, p4
        addp p0, #CHANGE_ENTRY
        movp p1, #found
        movp p2, #ENTRY_SIZE
        call copy_memory
        call write_entry
        addp p4, #CHANGE_SIZE
        subp p5, #1
        jne  @next
        stp  [changes], p5
        movp p0, #0
        mov  r2, #1
        call get_cluster
        stp  [p0 + HEADER_NOTED], p5
        mov  r0, #0
        call write_block
        popp p5
        popp p4
        ret

; Put `last_name` into `found`.
set_name:
        movp p0, #found + ENTRY_NAME
        movp p1, #NAME_SIZE
        call clear_memory
        ldp  p0, [last_name]
        movp p1, #found + ENTRY_NAME
@next:  ldb  r4, [p0]
        test r4, r4
        jeq  @done
        stb  [p1], r4
        addp p0, #1
        addp p1, #1
        jmp  @next
@done:  ret

; Put `found` into the folder `parent`, with `last_name`.
; Out: p0 = 0, or DISK_FULL.
add_entry:
        call find_place
        cmpp p0, #0
        jne  @done
        call set_name
        call write_entry
        movp p0, #0
@done:  ret

; Find room for an entry in the folder `parent`.
; Out: p0 = 0, `found_cluster` and `found_at`, or DISK_FULL.
find_place:
        pushp p4
        pushp p5
        ldp  p4, [parent]
@cluster:
        movp p0, p4
        mov  r2, #1
        call get_cluster
        movp p2, p0
        addp p2, #CLUSTER_SIZE
@look:  ldw  r6, [p0 + ENTRY_KIND]
        test r6, r6
        jeq  @free
        addp p0, #ENTRY_SIZE
        cmpp p0, p2
        jne  @look
        movp p5, p4
        movp p0, p4
        call next_cluster
        movp p4, p0
        cmpp p4, #LAST_CLUSTER
        jne  @cluster
        call new_folder_cluster         ; the folder is full
        cmpp p0, #0
        jeq  @full
        movp p4, p0
        movp p0, p5
        movp p1, p4
        call set_next
        call write_table
        movp p0, #0
@free:  and  r0, #CLUSTER_SIZE - 1
        stw  [found_at], r0
        stp  [found_cluster], p4
        movp p0, #0
        jmp  @done
@full:  movp p0, #DISK_FULL
@done:  popp p5
        popp p4
        ret

; Write an empty cluster of a folder, and the table with it.
; Out: p0 = its number, or 0 if the disk is full.
new_folder_cluster:
        pushp p4
        call allocate_cluster
        movp p4, p0
        cmpp p4, #0
        jeq  @done
        mov  r2, #0
        call get_cluster
        mov  r0, #$FF
        stw  [p1 + C_CHANGED], r0
        movp p0, p1
        call write_cached
        call write_table
@done:  movp p0, p4
        popp p4
        ret

; Whether a stream uses the file at `found_cluster` and `found_at` on `disk`.
; Out: r0 = 0 if none does, 1 if they only read it, or 2 if one can write it.
who_uses:
        pushp p4
        ldp  p4, [disk]
        mov  r0, #0
        movp p1, #streams
@next:  ldw  r4, [p1 + S_KIND]
        test r4, r4
        jeq  @other
        ldp  p2, [p1 + S_ENTRY]
        cmpp p2, #0
        jeq  @other
        ldp  p3, [found_cluster]
        cmpp p2, p3
        jne  @other
        ldw  r4, [p1 + S_ENTRY_AT]
        ldw  r5, [found_at]
        cmp  r4, r5
        jne  @other
        ldp  p2, [p1 + S_DISK]
        cmpp p2, p4
        jne  @other
        mov  r0, #1
        ldw  r4, [p1 + S_MODE]
        test r4, #CAN_WRITE
        jeq  @other
        mov  r0, #2
        jmp  @done
@other: addp p1, #S_SIZE
        cmpp p1, #streams + STREAMS * S_SIZE
        jne  @next
@done:  popp p4
        ret

; ---- Streams

; Out: p0 = an empty stream with one user, or TOO_MANY.
new_stream:
        pushp p4
        movp p4, #streams
@next:  ldw  r0, [p4 + S_KIND]
        test r0, r0
        jeq  @found
        addp p4, #S_SIZE
        cmpp p4, #streams + STREAMS * S_SIZE
        jne  @next
        movp p0, #TOO_MANY
        jmp  @done
@found: movp p0, p4
        movp p1, #S_SIZE
        call clear_memory
        mov  r0, #1
        stw  [p4 + S_USERS], r0
        movp p0, p4
@done:  popp p4
        ret

; Give the process that runs a number for a stream.
; In: p0 = the stream. Out: p0 = the number, or TOO_MANY.
number_stream:
        ldp  p1, [current]
        addp p1, #P_STREAMS
        mov  r4, #0
@next:  ldp  p3, [p1]
        cmpp p3, #0
        jeq  @found
        addp p1, #4
        add  r4, #1
        cmp  r4, #STREAMS_EACH
        jne  @next
        movp p0, #TOO_MANY
        ret
@found: stp  [p1], p0
        ext  p0, r4
        ret

; In: r0 = number. Out: p0 = the stream, and p1 = where the process keeps it, or p0 = NO_SUCH_STREAM.
; The flags are those of p0 compared with 0.
stream_of:
        cmp  r0, #STREAMS_EACH
        jgeu @none
        ext  p1, r0
        shlp p1, #2
        ldp  p0, [current]
        addp p1, p0
        addp p1, #P_STREAMS
        ldp  p0, [p1]
        cmpp p0, #0
        jne  @done
@none:  movp p0, #NO_SUCH_STREAM
        cmpp p0, #0
@done:  ret

; Open a file or a folder. It needs `lock_files`.
; In: p0 = path, r2 = mode. Out: p0 = a stream, or an error.
open_stream:
        pushp p4
        pushp p5
        mov  r8, r2
        cmp  r8, #OPEN_CHANGE
        jgtu @wrong
        call make_path
        cmpp p0, #0
        jne  @done
        call find
        cmpp p0, #0
        jeq  @there
        cmpp p0, #NOT_FOUND
        jne  @done
        ldp  p1, [parent]
        cmpp p1, #0
        jeq  @done
        cmp  r8, #OPEN_REPLACE
        jeq  @make
        cmp  r8, #OPEN_APPEND
        jne  @done
@make:  call can_change
        jne  @done
        movp p0, #found
        movp p1, #ENTRY_SIZE
        call clear_memory
        mov  r0, #IS_FILE
        stw  [found + ENTRY_KIND], r0
        ldp  p0, [CLOCK]
        stp  [found + ENTRY_DATE], p0
        call add_entry
        cmpp p0, #0
        jne  @done
@there: ldw  r0, [found + ENTRY_KIND]
        cmp  r0, #IS_FOLDER
        jne  @file
        movp p0, #IS_A_FOLDER
        test r8, r8
        jne  @done
        call new_stream
        cmpp p0, #0
        jlts @done
        movp p5, p0
        ldp  p1, [found + ENTRY_CLUSTER]
        mov  r0, #A_FOLDER
        cmpp p1, #0
        jne  @kind
        mov  r0, #THE_DISKS
@kind:  stw  [p5 + S_KIND], r0
        mov  r0, #CAN_READ
        jmp  @fill
@file:  test r8, r8
        jeq  @reads
        call can_change
        jne  @done
@reads: call who_uses
        test r8, r8
        jeq  @shared
        test r0, r0
        jne  @in_use
@shared:
        cmp  r0, #2
        jeq  @in_use
        call new_stream
        cmpp p0, #0
        jlts @done
        movp p5, p0
        mov  r0, #A_FILE
        stw  [p5 + S_KIND], r0
        ext  p0, r8
        addp p0, #@modes
        ldb  r0, [p0]
@fill:  stw  [p5 + S_MODE], r0
        ldp  p0, [disk]
        stp  [p5 + S_DISK], p0
        ldp  p0, [found_cluster]
        stp  [p5 + S_ENTRY], p0
        ldw  r0, [found_at]
        stw  [p5 + S_ENTRY_AT], r0
        ldp  p0, [found + ENTRY_CLUSTER]
        cmp  r8, #OPEN_REPLACE
        jeq  @replace
        stp  [p5 + S_FIRST], p0
        cmpp p0, #0
        jeq  @bytes
        mov  r2, #1
        stw  [p5 + S_ON_DISK], r2
@bytes: ldp  p0, [found + ENTRY_BYTES]
        stp  [p5 + S_BYTES], p0
        cmp  r8, #OPEN_APPEND
        jne  @opened
        stp  [p5 + S_POSITION], p0
        jmp  @opened
@replace:
        stp  [p5 + S_OLD], p0
        mov  r0, #1
        stw  [p5 + S_CHANGED], r0
@opened:
        movp p0, p5
        jmp  @done
@in_use:
        movp p0, #IN_USE
        jmp  @done
@wrong: movp p0, #BAD_ARGUMENT
@done:  popp p5
        popp p4
        ret
@modes: .byte CAN_READ, CAN_WRITE, CAN_WRITE, CAN_READ + CAN_WRITE

; Out: Z is set if `disk` can be written. Otherwise p0 = READ_ONLY.
can_change:
        ldp  p1, [disk]
        ldw  r2, [p1 + D_CHANGES]
        cmp  r2, #1
        jeq  @done
        movp p0, #READ_ONLY
@done:  ret

; One user less. Without any, the stream is gone, and what was written is on the disk.
; In: p0 = the stream.
close_stream:
        pushp p4
        movp p4, p0
        ldw  r0, [p4 + S_USERS]
        sub  r0, #1
        stw  [p4 + S_USERS], r0
        jne  @done
        ldw  r0, [p4 + S_KIND]
        cmp  r0, #A_PIPE
        jne  @file
        movp p0, p4
        call close_pipe
        jmp  @gone
@file:  cmp  r0, #A_CHANNEL
        jne  @last
        movp p0, p4
        call close_channel
        jmp  @done
@last:  ldw  r0, [p4 + S_CHANGED]
        test r0, r0
        jeq  @gone
        call lock_files
        movp p0, p4
        call finish_file
        call unlock_files
@gone:  mov  r0, #0
        stw  [p4 + S_KIND], r0
@done:  popp p4
        ret

; Put everything that was written to a file on the disk, and its entry last.
; In: p0 = the stream. `lock_files` is done.
finish_file:
        pushp p4
        movp p4, p0
        ldp  p0, [p4 + S_DISK]
        stp  [disk], p0
        call write_clusters
        call write_table
        ldp  p0, [p4 + S_LINK_FROM]
        cmpp p0, #0
        jeq  @linked
        ldp  p1, [p4 + S_LINK_TO]
        call set_next
        call write_table
        movp p0, #0
        stp  [p4 + S_LINK_FROM], p0
@linked:
        ldp  p0, [p4 + S_ENTRY]
        mov  r2, #1
        call get_cluster
        ldw  r4, [p4 + S_ENTRY_AT]
        ext  p2, r4
        addp p0, p2
        ldp  p2, [p4 + S_FIRST]
        stp  [p0 + ENTRY_CLUSTER], p2
        ldp  p2, [p4 + S_BYTES]
        stp  [p0 + ENTRY_BYTES], p2
        ldp  p2, [CLOCK]
        stp  [p0 + ENTRY_DATE], p2
        ldw  r0, [p4 + S_ENTRY_AT]
        call write_block
        ldp  p0, [p4 + S_OLD]
        cmpp p0, #0
        jeq  @done
        call free_chain
        call write_table
        movp p0, #0
        stp  [p4 + S_OLD], p0
@done:  mov  r0, #0
        stw  [p4 + S_CHANGED], r0
        mov  r0, #1
        stw  [p4 + S_ON_DISK], r0
        popp p4
        ret

; ---- Reading and writing

; In: p0 = stream, p1 = which cluster of the file, from 0. Out: p0 = its number, or LAST_CLUSTER if the
; file has fewer.
cluster_at:
        pushp p4
        pushp p5
        pushp p6
        movp p4, p0
        movp p5, p1
        ldp  p0, [p4 + S_AT_CLUSTER]
        ldp  p6, [p4 + S_AT]
        cmpp p0, #0
        jeq  @start
        cmpp p6, p5
        jleu @walk
@start: movp p6, #0
        ldp  p0, [p4 + S_FIRST]
        cmpp p0, #0
        jeq  @none
@walk:  cmpp p6, p5
        jeq  @there
        ldp  p1, [p4 + S_LINK_FROM]
        cmpp p0, p1
        jne  @table
        ldp  p0, [p4 + S_LINK_TO]
        jmp  @step
@table: call next_cluster
        cmpp p0, #LAST_CLUSTER
        jeq  @done
@step:  addp p6, #1
        jmp  @walk
@there: stp  [p4 + S_AT_CLUSTER], p0
        stp  [p4 + S_AT], p6
        jmp  @done
@none:  movp p0, #LAST_CLUSTER
@done:  popp p6
        popp p5
        popp p4
        ret

; The same, but the file gets another cluster if it has one too few.
; Out: p0 = its number, or LAST_CLUSTER if the disk is full.
cluster_for:
        pushp p4
        pushp p5
        pushp p6
        movp p4, p0
        movp p5, p1
        call cluster_at
        cmpp p0, #LAST_CLUSTER
        jne  @done
        call allocate_cluster
        cmpp p0, #0
        jeq  @full
        movp p6, p0
        cmpp p5, #0
        jeq  @first
        movp p0, p4
        movp p1, p5
        subp p1, #1
        call cluster_at
        ldw  r2, [p4 + S_ON_DISK]
        test r2, r2
        jeq  @link
        ldp  p1, [p4 + S_LINK_FROM]
        cmpp p1, #0
        jne  @link
        stp  [p4 + S_LINK_FROM], p0     ; only once the new chain is on the disk
        stp  [p4 + S_LINK_TO], p6
        jmp  @have
@link:  movp p1, p6
        call set_next
        jmp  @have
@first: stp  [p4 + S_FIRST], p6
@have:  movp p0, p6
        jmp  @done
@full:  movp p0, #LAST_CLUSTER
@done:  popp p6
        popp p5
        popp p4
        ret

        .var moved, 4                   ; bytes so far
        .var together, 4                ; clusters one after another, to move at once
        .var get_next, 4                ; `cluster_at` or `cluster_for`

; Count clusters that follow each other on the disk, and that the bytes left reach to the end of.
; In: p4 = stream, p6 = bytes left, at least CLUSTER_SIZE, p7 = the cluster at the position.
; Out: `together`.
count_together:
        movp p0, #1
@next:  stp  [together], p0
        cmpp p0, #1024
        jeq  @done
        addp p0, #1
        shlp p0, #12
        cmpp p0, p6
        jgtu @done
        ldp  p1, [p4 + S_POSITION]
        shrp p1, #12
        ldp  p0, [together]
        addp p1, p0
        movp p0, p4
        ldp  p2, [get_next]
        call p2
        ldp  p1, [together]
        subp p0, p1
        cmpp p0, p7
        jne  @done
        addp p1, #1
        movp p0, p1
        jmp  @next
@done:  ret

; In: p0 = stream, p1 = where to, p2 = how many bytes. `lock_files` is done. Out: p0 = how many it was.
read_file:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        movp p4, p0                     ; stream
        movp p5, p1                     ; where to
        ldp  p6, [p4 + S_BYTES]         ; how many are left
        ldp  p1, [p4 + S_POSITION]
        subp p6, p1
        cmpp p6, p2
        jleu @start
        movp p6, p2
@start: stp  [moved], p6
        ldp  p0, [p4 + S_DISK]
        stp  [disk], p0
        movp p0, #cluster_at
        stp  [get_next], p0
@next:  cmpp p6, #0
        jeq  @done
        movp p0, p4
        ldp  p1, [p4 + S_POSITION]
        shrp p1, #12
        call cluster_at
        movp p7, p0
        ldw  r0, [p4 + S_POSITION]
        and  r0, #CLUSTER_SIZE - 1
        jne  @part
        test r10, #1
        jne  @part
        cmpp p6, #CLUSTER_SIZE
        jltu @part
        ldw  r0, [p4 + S_MODE]
        test r0, #CAN_WRITE
        jeq  @on_disk
        call write_clusters
@on_disk:
        call count_together
        movp p0, p7
        movp p1, p5
        ldw  r4, [together]
        mov  r5, #READ_BLOCKS
        call move_clusters
        ldp  p2, [together]
        shlp p2, #12
        jmp  @advance
@part:  movp p0, p7
        mov  r2, #1
        call get_cluster
        call part_of_cluster
        movp p1, p5
        pushp p2
        call copy_memory
        popp p2
@advance:
        ldp  p0, [p4 + S_POSITION]
        addp p0, p2
        stp  [p4 + S_POSITION], p0
        addp p5, p2
        subp p6, p2
        jmp  @next
@done:  ldp  p0, [moved]
        popp p7
        popp p6
        popp p5
        popp p4
        ret

; What to copy in one go.
; In: p4 = stream, p6 = bytes left, p0 = the bytes of its cluster. Out: p0 = where the position is among
; them, p2 = how many bytes. Changes p1.
part_of_cluster:
        ldw  r2, [p4 + S_POSITION]
        and  r2, #CLUSTER_SIZE - 1
        ext  p1, r2
        addp p0, p1
        movp p2, #CLUSTER_SIZE
        subp p2, p1
        cmpp p2, p6
        jleu @done
        movp p2, p6
@done:  ret

; The same for writing. Out: p0 = how many bytes it was, or DISK_FULL if it was none.
write_file:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        movp p4, p0
        movp p5, p1
        movp p6, p2
        stp  [moved], p6
        ldp  p0, [p4 + S_DISK]
        stp  [disk], p0
        movp p0, #cluster_for
        stp  [get_next], p0
@next:  cmpp p6, #0
        jeq  @done
        mov  r0, #1
        stw  [p4 + S_CHANGED], r0
        movp p0, p4
        ldp  p1, [p4 + S_POSITION]
        shrp p1, #12
        call cluster_for
        cmpp p0, #LAST_CLUSTER
        jeq  @full
        movp p7, p0
        ldw  r0, [p4 + S_POSITION]
        and  r0, #CLUSTER_SIZE - 1
        jne  @part
        test r10, #1
        jne  @part
        cmpp p6, #CLUSTER_SIZE
        jltu @part
        call count_together
        movp p0, p7
        ldp  p1, [together]
        call forget_clusters
        movp p0, p7
        movp p1, p5
        ldw  r4, [together]
        mov  r5, #WRITE_BLOCKS
        call move_clusters
        ldp  p2, [together]
        shlp p2, #12
        jmp  @advance
@part:  ldp  p0, [p4 + S_POSITION]      ; what it had matters, unless the file ended before it
        mov  r2, #1
        test r0, #CLUSTER_SIZE - 1
        jne  @get
        ldp  p1, [p4 + S_BYTES]
        cmpp p0, p1
        mov  r2, #1
        jne  @get
        mov  r2, #0
@get:   movp p0, p7
        call get_cluster
        pushp p1
        call part_of_cluster
        popp p1
        pushp p2
        call mark_changed
        popp p2
        movp p1, p0
        movp p0, p5
        pushp p2
        call copy_memory
        popp p2
@advance:
        ldp  p0, [p4 + S_POSITION]
        addp p0, p2
        stp  [p4 + S_POSITION], p0
        ldp  p1, [p4 + S_BYTES]
        cmpp p0, p1
        jleu @inside
        stp  [p4 + S_BYTES], p0
@inside:
        addp p5, p2
        subp p6, p2
        jmp  @next
@full:  ldp  p0, [moved]
        subp p0, p6
        jne  @end
        movp p0, #DISK_FULL
        jmp  @end
@done:  ldp  p0, [moved]
@end:   popp p7
        popp p6
        popp p5
        popp p4
        ret

; Note which blocks of a cluster change.
; In: p1 = its record in `cache`, p4 = stream, p2 = bytes from its position on, at least 1. p0 stays.
mark_changed:
        ldw  r6, [p4 + S_POSITION]
        and  r6, #CLUSTER_SIZE - 1
        add  r4, r6
        sub  r4, #1
        shr  r4, #9                     ; the last block
        shr  r6, #9                     ; the first
        ldw  r7, [p1 + C_CHANGED]
@next:  mov  r5, #1
        shl  r5, r6
        or   r7, r5
        add  r6, #1
        cmp  r6, r4
        jleu @next
        stw  [p1 + C_CHANGED], r7
        ret

; ---- Calls

; In: p0 = path, r2 = mode. Out: p0 = number of the stream, or an error.
do_open:
        pushp p4
        call lock_files
        call open_stream
        movp p4, p0
        cmpp p4, #0
        jlts @done
        call number_stream
        cmpp p0, #0
        jges @done
        movp p1, p4                     ; no number is left. Nothing was written yet
        movp p4, p0
        mov  r0, #0
        stw  [p1 + S_KIND], r0
        movp p0, p4
@done:  call unlock_files
        popp p4
        ret

; In: r0 = number.
do_close:
        call stream_of
        jlts @done
        movp p2, #0
        stp  [p1], p2
        call close_stream
        movp p0, #0
@done:  ret

; In: r0 = number, p1 = where to, p2 = how many bytes. Out: p0 = how many it was, 0 at the end.
do_read:
        mov  r7, #CAN_READ
        call prepare
        jne  @done
        ldw  r6, [p0 + S_KIND]
        cmp  r6, #A_TERMINAL
        jeq  read_terminal
        cmp  r6, #A_PIPE
        jeq  read_pipe
        call lock_files
        call read_file
        jmp  unlock_files
@done:  ret

; In: r0 = number, p1 = from where, p2 = how many bytes. Out: p0 = how many it was, or an error.
do_write:
        mov  r7, #CAN_WRITE
        call prepare
        jne  @done
        ldw  r6, [p0 + S_KIND]
        cmp  r6, #A_TERMINAL
        jeq  write_terminal
        cmp  r6, #A_PIPE
        jeq  write_pipe
        call lock_files
        call write_file
        jmp  unlock_files
@done:  ret

; Look whether a stream can be used like this.
; In: r0 = number, p1 = memory, p2 = bytes, r7 = CAN_READ or CAN_WRITE.
; Out: Z is set and p0 = the stream, or p0 = an error. p1 and p2 stay.
prepare:
        pushp p1
        call stream_of
        popp p1
        jlts @no
        ldw  r6, [p0 + S_KIND]
        cmp  r6, #A_FOLDER
        jeq  @folder
        cmp  r6, #THE_DISKS
        jeq  @folder
        ldw  r6, [p0 + S_MODE]
        test r6, r7
        jeq  @other_way
        pushp p0
        call check_memory
        popp p0
        jne  @wrong
        cmp  r0, r0
        ret
@folder:
        movp p0, #IS_A_FOLDER
        jmp  @no
@other_way:
        movp p0, #NO_SUCH_STREAM
        jmp  @no
@wrong: movp p0, #BAD_ARGUMENT
@no:    cmpp p0, #0
        ret

; In: r0 = number, p1 = position. Out: p0 = position, or an error.
do_seek:
        pushp p1
        call stream_of
        popp p1
        jlts @done
        ldw  r6, [p0 + S_KIND]
        cmp  r6, #A_FILE
        jne  @wrong
        ldp  p2, [p0 + S_BYTES]
        cmpp p1, p2
        jgtu @wrong
        stp  [p0 + S_POSITION], p1
        movp p0, p1
@done:  ret
@wrong: movp p0, #BAD_ARGUMENT
        ret

; The next entry of a folder.
; In: r0 = number of a stream, p1 = where the entry goes. Out: p0 = 1, or 0 after the last, or an error.
do_next:
        pushp p4
        pushp p5
        pushp p6
        movp p5, p1
        call stream_of
        jlts @done
        movp p4, p0
        movp p1, p5
        movp p2, #ENTRY_SIZE
        call check_memory
        jne  @wrong
        ldw  r0, [p4 + S_KIND]
        cmp  r0, #THE_DISKS
        jeq  @disks
        cmp  r0, #A_FOLDER
        jne  @wrong
        call lock_files
        ldp  p0, [p4 + S_DISK]
        stp  [disk], p0
@entry: movp p0, p4
        ldp  p1, [p4 + S_POSITION]
        shrp p1, #5                     ; entries in a cluster
        call cluster_at
        cmpp p0, #LAST_CLUSTER
        jeq  @end
        mov  r2, #1
        call get_cluster
        ldp  p1, [p4 + S_POSITION]
        movp p2, p1
        addp p2, #1
        stp  [p4 + S_POSITION], p2
        and  r2, #31
        mov  r3, #0
        shlp p1, #7                     ; ENTRY_SIZE
        addp p0, p1
        ldw  r4, [p0 + ENTRY_KIND]
        test r4, r4
        jeq  @entry
        movp p1, p5
        movp p2, #ENTRY_SIZE
        call copy_memory
        movp p0, #1
        jmp  @unlock
@end:   movp p0, #0
@unlock:
        call unlock_files
        jmp  @done
@disks: ldp  p6, [p4 + S_POSITION]
        addp p6, #1
        cmpp p6, #PORTS
        jgtu @none
        stp  [p4 + S_POSITION], p6
        mov  r0, r12
        call disk_in
        jeq  @disks
        movp p0, p5
        movp p1, #ENTRY_SIZE
        call clear_memory
        mov  r0, #IS_FOLDER
        stw  [p5 + ENTRY_KIND], r0
        add  r12, #'0'
        stb  [p5 + ENTRY_NAME], r12
        movp p0, #1
        jmp  @done
@none:  movp p0, #0
        jmp  @done
@wrong: movp p0, #BAD_ARGUMENT
@done:  popp p6
        popp p5
        popp p4
        ret

; In: p0 = path, p1 = where its entry goes. Out: p0 = the port of its disk, from 1, 0 for the folder with
; all disks, or an error.
do_status:
        pushp p4
        movp p4, p1
        call find_path
        jne  @done
        movp p1, p4
        movp p2, #ENTRY_SIZE
        call check_memory
        movp p0, #BAD_ARGUMENT
        jne  @done
        movp p0, #found
        call copy_memory
        ldp  p0, [found_cluster]
        ldp  p1, [found + ENTRY_CLUSTER]
        addp p0, p1
        jeq  @done                      ; `/disks`, but also an empty file is in some folder
        ldp  p0, [disk]
        ldp  p0, [p0 + D_PORT]
        subp p0, #DEVICE1
        shrp p0, #6                     ; DEVICE_SIZE
        addp p0, #1
@done:  call unlock_files
        popp p4
        ret

; Start a call about a path: the caller has to `unlock_files`.
; In: p0 = path. Out: Z is set and `found`, or p0 = an error.
find_path:
        call lock_files
        call make_path
        cmpp p0, #0
        jne  @done
        call find
        cmpp p0, #0
@done:  ret

; In: p0 = path. Out: p0 = 0 or an error.
do_make_folder:
        pushp p4
        call find_path
        jeq  @exists
        cmpp p0, #NOT_FOUND
        jne  @done
        ldp  p1, [parent]
        cmpp p1, #0
        jeq  @done
        call can_change
        jne  @done
        call new_folder_cluster
        cmpp p0, #0
        jeq  @full
        movp p4, p0
        movp p0, #found
        movp p1, #ENTRY_SIZE
        call clear_memory
        mov  r0, #IS_FOLDER
        stw  [found + ENTRY_KIND], r0
        stp  [found + ENTRY_CLUSTER], p4
        ldp  p0, [CLOCK]
        stp  [found + ENTRY_DATE], p0
        call add_entry
        cmpp p0, #0
        jeq  @done
        movp p0, p4                     ; no room for the entry, so the folder goes too
        call free_chain
@full:  movp p0, #DISK_FULL
        jmp  @done
@exists:
        movp p0, #EXISTS
@done:  call unlock_files
        popp p4
        ret

; Out: Z is set if the entry at `found_cluster` and `found_at` can go: it is no outermost folder, its
; disk can be written, and nobody uses it. Otherwise p0 = an error.
can_go: ldp  p0, [found_cluster]
        cmpp p0, #0
        jeq  @wrong
        call can_change
        jne  @done
        call who_uses
        test r0, r0
        jeq  @done
        movp p0, #IN_USE
@done:  ret
@wrong: movp p0, #BAD_ARGUMENT
        cmpp p0, #0
        ret

; In: p0 = path of a file or of an empty folder. Out: p0 = 0 or an error.
do_remove:
        pushp p4
        call find_path
        jne  @done
        call can_go
        jne  @done
        ldp  p4, [found + ENTRY_CLUSTER]
        ldw  r0, [found + ENTRY_KIND]
        cmp  r0, #IS_FOLDER
        jne  @go
@cluster:                               ; it has to be empty
        movp p0, p4
        mov  r2, #1
        call get_cluster
        movp p2, p0
        addp p2, #CLUSTER_SIZE
@look:  ldw  r6, [p0 + ENTRY_KIND]
        test r6, r6
        jne  @not_empty
        addp p0, #ENTRY_SIZE
        cmpp p0, p2
        jne  @look
        movp p0, p4
        call next_cluster
        movp p4, p0
        cmpp p4, #LAST_CLUSTER
        jne  @cluster
@go:    ldp  p4, [found + ENTRY_CLUSTER]
        call clear_entry
        movp p0, p4
        call free_chain
        call write_table
        movp p0, #0
        jmp  @done
@not_empty:
        movp p0, #NOT_EMPTY
@done:  call unlock_files
        popp p4
        ret

; Make the entry at `found_cluster` and `found_at` free.
clear_entry:
        movp p0, #found
        movp p1, #ENTRY_SIZE
        call clear_memory
        jmp  write_entry

        .var moving, ENTRY_SIZE         ; the entry that gets another name
        .var moving_cluster, 4
        .var moving_at, 2
        .var moving_parent, 4
        .var moving_disk, 4
        .var moving_path, PATH_SIZE
        .var buffer, PATH_SIZE

; Give something another name, perhaps in another folder. A file with that name goes, in one step.
; In: p0 = path, p1 = new path. Out: p0 = 0 or an error.
do_rename:
        pushp p4
        pushp p5
        movp p4, p1
        call find_path
        jne  @done
        call can_go
        jne  @done
        copy_bytes found, moving, ENTRY_SIZE
        copy_bytes path, moving_path, PATH_SIZE
        ldp  p0, [found_cluster]
        stp  [moving_cluster], p0
        ldw  r0, [found_at]
        stw  [moving_at], r0
        ldp  p0, [parent]
        stp  [moving_parent], p0
        ldp  p0, [disk]
        stp  [moving_disk], p0
        movp p0, p4
        call make_path
        cmpp p0, #0
        jne  @done
        movp p0, #moving_path
        call starts_with
        jeq  @inside
        call find
        movp p4, p0
        ldp  p0, [disk]
        ldp  p1, [moving_disk]
        cmpp p0, p1
        jne  @other_disk
        cmpp p4, #0
        jeq  @there
        cmpp p4, #NOT_FOUND
        jne  @error
        ldp  p0, [parent]
        cmpp p0, #0
        jeq  @error
        copy_bytes moving, found, ENTRY_SIZE
        ldp  p1, [moving_parent]
        cmpp p0, p1
        jeq  @same_folder
        call find_place
        cmpp p0, #0
        jne  @done
        movp p5, #0
        jmp  @both
@same_folder:
        call set_name
        call @take_place
        call write_entry
        jmp  @ok
@there: ldw  r0, [found + ENTRY_KIND]
        cmp  r0, #IS_FILE
        jne  @exists
        ldw  r0, [moving + ENTRY_KIND]
        cmp  r0, #IS_FILE
        jne  @exists
        call can_go
        jne  @done
        ldp  p5, [found + ENTRY_CLUSTER]
        copy_bytes moving, found, ENTRY_SIZE
@both:  call set_name                   ; the entry in its new place, and none in the old one
        call add_change
        call @take_place
        movp p0, #found
        movp p1, #ENTRY_SIZE
        call clear_memory
        call add_change
        call write_changes
        movp p0, p5                     ; the file that was there
        call free_chain
        call write_table
@ok:    movp p0, #0
        jmp  @done
@exists:
        movp p0, #EXISTS
        jmp  @done
@other_disk:
        movp p0, #OTHER_DISK
        cmpp p4, #0
        jeq  @done
        cmpp p4, #NOT_FOUND
        jeq  @done
@error: movp p0, p4
        jmp  @done
@inside:                                ; its own name is fine, but not a place in itself
        ldb  r0, [p1]
        test r0, r0
        jeq  @ok
        movp p0, #BAD_ARGUMENT
@done:  call unlock_files
        popp p5
        popp p4
        ret

@take_place:                            ; go back to where the entry was
        ldp  p0, [moving_cluster]
        stp  [found_cluster], p0
        ldw  r0, [moving_at]
        stw  [found_at], r0
        ret

; Let two files or folders on the same disk trade places, in one step. The names stay where they are.
; In: p0 and p1 = paths. Out: p0 = 0 or an error.
do_exchange:
        pushp p4
        movp p4, p1
        call find_path
        jne  @done
        call can_go
        jne  @done
        copy_bytes found, moving, ENTRY_SIZE
        copy_bytes path, moving_path, PATH_SIZE
        ldp  p0, [found_cluster]
        stp  [moving_cluster], p0
        ldw  r0, [found_at]
        stw  [moving_at], r0
        ldp  p0, [disk]
        stp  [moving_disk], p0
        movp p0, p4
        call make_path
        cmpp p0, #0
        jne  @done
        call find
        cmpp p0, #0
        jne  @done
        call can_go
        jne  @done
        ldp  p1, [moving_disk]
        ldp  p2, [disk]
        movp p0, #OTHER_DISK
        cmpp p1, p2
        jne  @done
        movp p0, #moving_path           ; neither can be in the other
        call starts_with
        jeq  @wrong
        copy_bytes path, buffer, PATH_SIZE
        copy_bytes moving_path, path, PATH_SIZE
        movp p0, #buffer
        call starts_with
        jeq  @wrong
        copy_bytes found, buffer, ENTRY_SIZE
        copy_bytes moving, found, ENTRY_NAME        ; all but the name
        call add_change
        copy_bytes moving + ENTRY_NAME, found + ENTRY_NAME, NAME_SIZE
        copy_bytes buffer, found, ENTRY_NAME
        ldp  p0, [moving_cluster]
        stp  [found_cluster], p0
        ldw  r0, [moving_at]
        stw  [found_at], r0
        call add_change
        call write_changes
        movp p0, #0
        jmp  @done
@wrong: movp p0, #BAD_ARGUMENT
@done:  call unlock_files
        popp p4
        ret

; Say whether a file is a program.
; In: p0 = path, r2 = 1 or 0. Out: p0 = 0 or an error.
do_mark:
        push r8
        mov  r8, r2
        call find_path
        jne  @done
        call can_go
        jne  @done
        movp p0, #BAD_ARGUMENT
        cmp  r8, #1
        jgtu @done
        movp p0, #IS_A_FOLDER
        ldw  r1, [found + ENTRY_KIND]
        cmp  r1, #IS_FILE
        jne  @done
        stw  [found + ENTRY_PROGRAM], r8
        call write_entry
        movp p0, #0
@done:  call unlock_files
        pop  r8
        ret

; Change the folder that paths without `/` at the start are in.
; In: p0 = path. Out: p0 = 0 or an error.
do_set_folder:
        call find_path
        jne  @done
        movp p0, #NOT_A_FOLDER
        ldw  r2, [found + ENTRY_KIND]
        cmp  r2, #IS_FOLDER
        jne  @done
        movp p0, #path
        ldp  p1, [current]
        addp p1, #P_FOLDER
        movp p2, #PATH_SIZE
        call copy_memory
        movp p0, #0
@done:  jmp  unlock_files

; In: p0 = where its path goes, PATH_SIZE bytes. Out: p0 = 0 or an error.
do_get_folder:
        movp p1, p0
        movp p2, #PATH_SIZE
        call check_memory
        jne  @wrong
        ldp  p0, [current]
        addp p0, #P_FOLDER
        ldb  r6, [p0]
        test r6, r6
        jne  @copy
        movp p0, #@outermost
        movp p2, #2
@copy:  call copy_memory
        movp p0, #0
        ret
@wrong: movp p0, #BAD_ARGUMENT
        ret
@outermost:
        .byte "/", 0
