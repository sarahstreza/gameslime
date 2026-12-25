; Copying and removing files, and folders with all that is in them. Include it after tool.asm.
;
;       movp p0, #from
;       movp p1, #to
;       call copy_tree
;       cmpp p0, #0
;       jlts @wrong                     ; `failed_path` says where
;
; Both work on `from_path` and `to_path`, which get longer on the way into folders. Each folder on the way
; is a stream, so that they go 12 deep or so.

COPIED_AT_ONCE = 32768

        .var from_path, PATH_SIZE + NAME_SIZE
        .var to_path, PATH_SIZE + NAME_SIZE
        .var failed_path, PATH_SIZE + NAME_SIZE ; what a mistake was about
        .var made_folder, 4             ; the cluster of the folder that `copy_tree` made first
        .var made_port, 2               ; and its disk
        .var tree_entry, ENTRY_SIZE
        .var copied, COPIED_AT_ONCE

; Copy a path of up to PATH_SIZE bytes, with its 0.
; In: p0 = text, p1 = one of the paths above. Out: p1 = its end, where the 0 is.
set_path:
        mov  r6, #PATH_SIZE - 1
@next:  ldb  r4, [p0]
        stb  [p1], r4
        test r4, r4
        jeq  @done
        addp p0, #1
        addp p1, #1
        sub  r6, #1
        jne  @next
        mov  r4, #0
        stb  [p1], r4
@done:  ret

; Put `/` and a name at the end of a path, which is not empty.
; In: p0 = path, p1 = name. Out: p0 = where the path ended before, to write a 0 there again, or p0 = 0 if
; it would be too long.
add_name:
        movp p2, p0
        movp p3, p0
        addp p3, #PATH_SIZE - 1
@end:   ldb  r0, [p2]
        test r0, r0
        jeq  @there
        addp p2, #1
        jmp  @end
@there: movp p0, p2
        cmpp p2, p3
        jgeu @long
        pushp p4
        movp p4, p1
        ldb  r2, [p2 - 1]               ; the outermost folder has its `/` already
        cmp  r2, #'/'
        jeq  @next
        mov  r2, #'/'
        stb  [p2], r2
        addp p2, #1
@next:  ldb  r2, [p4]
        stb  [p2], r2
        test r2, r2
        jeq  @done
        addp p4, #1
        addp p2, #1
        cmpp p2, p3
        jne  @next
        mov  r2, #0
        stb  [p0], r2
        popp p4
@long:  movp p0, #0
        ret
@done:  popp p4
        ret

; Out: p0 = the last name in a path: what is after its last `/` that something follows.
; In: p0 = path.
last_part:
        movp p1, p0
@next:  ldb  r4, [p1]
        test r4, r4
        jeq  @done
        addp p1, #1
        cmp  r4, #'/'
        jne  @next
        ldb  r5, [p1]
        cmp  r5, #'/'
        jeq  @next
        test r5, r5
        jeq  @done
        movp p0, p1
        jmp  @next
@done:  ret

; Take `/` away from the end of a path, unless it is all of it.
; In: p0 = path.
trim_path:
        movp p1, p0
@end:   ldb  r4, [p1]
        test r4, r4
        jeq  @back
        addp p1, #1
        jmp  @end
@back:  subp p1, #1
        cmpp p1, p0
        jleu @done
        ldb  r4, [p1]
        cmp  r4, #'/'
        jne  @done
        mov  r4, #0
        stb  [p1], r4
        jmp  @back
@done:  ret

; Remember what went wrong, but not again on the way back.
; In: p0 = error, p1 = path. Out: p0 = error.
fail_at:
        pushp p0
        movp p0, p1
        movp p1, #failed_path
        call set_path
        popp p0
        ret

; Copy one file, and whether it is a program.
; In: p0 = from, p1 = to. Out: p0 = 0 or an error, and `failed_path`.
copy_file:
        pushp p4
        pushp p5
        push r12
        push r13
        movp p4, p0
        movp p5, p1
        movp p1, #tree_entry
        call ooze_status
        movp p1, p4
        cmpp p0, #0
        jlts @failed
        movp p0, p4
        mov  r2, #OPEN_READ
        call ooze_open
        movp p1, p4
        cmpp p0, #0
        jlts @failed
        mov  r12, r0
        movp p0, p5
        mov  r2, #OPEN_REPLACE
        call ooze_open
        cmpp p0, #0
        jlts @not_made
        mov  r13, r0
@next:  mov  r0, r12
        movp p1, #copied
        movp p2, #COPIED_AT_ONCE
        call ooze_read
        cmpp p0, #0
        jeq  @end
        movp p1, p4
        jlts @broken
        pushp p0
        movp p2, p0
        movp p1, #copied
        mov  r0, r13
        call ooze_write
        popp p2
        cmpp p0, p2                     ; all of it, or the disk is full
        jeq  @next
        movp p1, p5
        cmpp p0, #0
        jlts @broken
        movp p0, #DISK_FULL
@broken:                                ; half a file is worse than none
        call fail_at
        pushp p0
        mov  r0, r13
        call ooze_close
        mov  r0, r12
        call ooze_close
        movp p0, p5
        call ooze_remove
        popp p0
        jmp  @done
@end:   mov  r0, r13
        call ooze_close
        mov  r0, r12
        call ooze_close
        movp p0, #0
        ldw  r2, [tree_entry + ENTRY_PROGRAM]
        test r2, r2
        jeq  @done
        movp p0, p5
        call ooze_mark
        movp p0, #0
        jmp  @done
@not_made:
        pushp p0
        mov  r0, r12
        call ooze_close
        popp p0
        movp p1, p5
@failed:
        call fail_at
@done:  pop  r13
        pop  r12
        popp p5
        popp p4
        ret

; Copy a file, or a folder with all that is in it. Files that are there already are replaced.
; In: p0 = from, p1 = to. Out: p0 = 0 or an error, and `failed_path`.
copy_tree:
        pushp p1
        movp p1, #from_path
        call set_path
        popp p0
        movp p1, #to_path
        call set_path
        movp p0, #0
        stp  [made_folder], p0
copy_paths:                             ; the same for `from_path` and `to_path`
        pushp p4
        pushp p5
        push r12
        movp p0, #from_path
        movp p1, #tree_entry
        call ooze_status
        movp p1, #from_path
        cmpp p0, #0
        jlts @failed
        ldw  r2, [tree_entry + ENTRY_KIND]
        cmp  r2, #IS_FOLDER
        jeq  @folder
        movp p0, #from_path
        movp p1, #to_path
        call copy_file
        jmp  @done
@folder:
        ldp  p1, [made_folder]          ; the copy itself, in what is copied, is left out
        cmpp p1, #0
        jeq  @make
        ldp  p2, [tree_entry + ENTRY_CLUSTER]
        cmpp p1, p2
        jne  @make
        ldw  r2, [made_port]
        cmp  r0, r2
        movp p0, #0
        jeq  @done
@make:  movp p0, #to_path
        call ooze_make_folder
        cmpp p0, #0
        jeq  @made
        cmpp p0, #EXISTS
        jne  @not_made
@made:  movp p0, #to_path
        movp p1, #tree_entry
        call ooze_status
        cmpp p0, #0
        jlts @not_made
        ldw  r2, [tree_entry + ENTRY_KIND]
        cmp  r2, #IS_FOLDER
        jne  @file_there
        ldp  p1, [made_folder]
        cmpp p1, #0
        jne  @open
        stw  [made_port], r0
        ldp  p1, [tree_entry + ENTRY_CLUSTER]
        stp  [made_folder], p1
@open:  movp p0, #from_path
        mov  r2, #OPEN_READ
        call ooze_open
        movp p1, #from_path
        cmpp p0, #0
        jlts @failed
        mov  r12, r0
@next:  mov  r0, r12
        movp p1, #tree_entry
        call ooze_next
        cmpp p0, #0
        jeq  @close
        jlts @broken
        movp p0, #from_path
        movp p1, #tree_entry + ENTRY_NAME
        call add_name
        cmpp p0, #0
        jeq  @too_long
        movp p4, p0
        movp p0, #to_path
        movp p1, #tree_entry + ENTRY_NAME
        call add_name
        cmpp p0, #0
        jeq  @too_long
        movp p5, p0
        call copy_paths
        mov  r2, #0
        stb  [p4], r2
        stb  [p5], r2
        cmpp p0, #0
        jeq  @next
        jmp  @close
@too_long:
        movp p0, #BAD_NAME
@broken:
        movp p1, #from_path
        call fail_at
@close: pushp p0
        mov  r0, r12
        call ooze_close
        popp p0
        jmp  @done
@file_there:
        movp p0, #EXISTS
@not_made:
        movp p1, #to_path
@failed:
        call fail_at
@done:  pop  r12
        popp p5
        popp p4
        ret

; Remove a file, or a folder with all that is in it.
; In: p0 = path. Out: p0 = 0 or an error, and `failed_path`.
remove_tree:
        movp p1, #from_path
        call set_path
remove_path:                            ; the same for `from_path`
        pushp p4
        push r12
        movp p0, #from_path
        call ooze_remove
        cmpp p0, #NOT_EMPTY
        jne  @result
        movp p0, #from_path
        mov  r2, #OPEN_READ
        call ooze_open
        cmpp p0, #0
        jlts @result
        mov  r12, r0
@next:  mov  r0, r12
        movp p1, #tree_entry
        call ooze_next
        cmpp p0, #0
        jles @end
        movp p0, #from_path
        movp p1, #tree_entry + ENTRY_NAME
        call add_name
        cmpp p0, #0
        jeq  @too_long
        movp p4, p0
        call remove_path
        mov  r2, #0
        stb  [p4], r2
        cmpp p0, #0
        jeq  @next
@end:   pushp p0
        mov  r0, r12
        call ooze_close
        popp p0
        cmpp p0, #0
        jne  @done
        movp p0, #from_path
        call ooze_remove
        jmp  @result
@too_long:
        movp p0, #BAD_NAME
        movp p1, #from_path
        call fail_at
        jmp  @end
@result:
        cmpp p0, #0
        jeq  @done
        movp p1, #from_path
        call fail_at
@done:  pop  r12
        popp p4
        ret
