; ls [-l] [PATHS]: lists what is in folders, in order of their names, or the files themselves. Folders have a
; `/` after their names. -l also shows sizes and dates. Files that are named come before folders.
        .console 3
        .title "ls"
        .id    "ls"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"
        .include "../../shared/clock.asm"

        .var entry, ENTRY_SIZE
        .var long, 2                    ; 1 after -l
        .var paths, 2                   ; how many there are
        .var folders, 2                 ; 0 while only files are shown, and then 1
        .var entries, 4                 ; address of what is in the folder
        .var room, 4                    ; bytes there
        .var size, 4                    ; and how many are used

start:  mov  r8, #0                     ; the result
        cmp  r0, #0
        jeq  @options
        ldp  p2, [p1]
        ldb  r6, [p2]
        cmp  r6, #'-'
        jne  @options
        ldb  r6, [p2 + 1]
        cmp  r6, #'l'
        jne  @usage
        ldb  r6, [p2 + 2]
        test r6, r6
        jne  @usage
        mov  r6, #1
        stw  [long], r6
        addp p1, #4
        sub  r0, #1
@options:
        stw  [paths], r0
        call take_arguments
        movp p0, #8192
        stp  [room], p0
        call ooze_allocate
        cmpp p0, #0
        jles @memory
        stp  [entries], p0
        call next_argument
        jne  @path
        mov  r0, #1
        stw  [folders], r0
        movp p7, #@here
        jmp  @list
@path:  movp p7, p0
@list:  movp p0, p7
        movp p1, #entry
        call ooze_status
        ldw  r9, [folders]
        cmpp p0, #0
        jges @is_there
        cmp  r9, #0                     ; say so only once
        jne  @next
        jmp  @wrong
@is_there:
        ldw  r0, [entry + ENTRY_KIND]
        cmp  r0, #IS_FOLDER
        jeq  @folder
        cmp  r9, #0
        jne  @next
        movp p4, #entry
        call show_entry
        jmp  @next
@folder:
        cmp  r9, #0
        jeq  @next
        ldw  r0, [paths]
        cmp  r0, #2
        jltu @one
        movp p0, p7
        call print
        mov  r0, #':'
        call put_char
        call new_line
@one:   movp p0, p7
        call list_folder
        cmpp p0, #0
        jeq  @next
@wrong: movp p1, p0
        movp p0, p7
        call complain
        mov  r8, #1
@next:  call next_argument
        jne  @path
        ldw  r1, [folders]
        cmp  r1, #0
        jne  @end
        mov  r1, #1
        stw  [folders], r1
        ldw  r0, [paths]                ; the same arguments again
        stw  [arguments_left], r0
        ext  p1, r0
        shlp p1, #2
        ldp  p0, [arguments_at]
        subp p0, p1
        stp  [arguments_at], p0
        jmp  @next
@end:   mov  r0, r8
        jmp  finish
@memory:
        movp p1, p0
        movp p0, #@name
        call complain
        jmp  fail
@usage: movp p0, #@text
        jmp  usage
@here:  .byte ".", 0
@name:  .byte "ls", 0
@text:  .byte "Type ls, perhaps -l, and perhaps names of folders.\n", 0

; In: p0 = path of a folder. Out: p0 = 0 or an error.
list_folder:
        pushp p4
        pushp p5
        push r12
        mov  r2, #OPEN_READ
        call ooze_open
        cmpp p0, #0
        jlts @done
        mov  r12, r0
        movp p0, #0
        stp  [size], p0
@read:  ldp  p5, [size]
        ldp  p0, [room]
        cmpp p0, p5
        jne  @fits
        shlp p0, #1                     ; twice as much memory
        stp  [room], p0
        call ooze_allocate
        cmpp p0, #0
        jles @no_room
        movp p4, p0
        ldp  p1, [entries]
        ldp  p2, [size]
@move:  ldp  p3, [p1]
        stp  [p0], p3
        addp p0, #4
        addp p1, #4
        subp p2, #4
        jne  @move
        ldp  p0, [entries]
        stp  [entries], p4
        call ooze_free
@fits:  ldp  p1, [entries]
        addp p1, p5
        mov  r0, r12
        call ooze_next
        cmpp p0, #0
        jles @read_all
        addp p5, #ENTRY_SIZE
        stp  [size], p5
        jmp  @read
@no_room:
        ldp  p1, [size]
        stp  [room], p1
@read_all:
        movp p5, p0                     ; 0 or an error
        mov  r0, r12
        call ooze_close
        cmpp p5, #0
        jne  @end
        call show_all
@end:   movp p0, p5
@done:  pop  r12
        popp p5
        popp p4
        ret

; Show the entries in order: again and again the first one of those that are left.
show_all:
        pushp p4
        pushp p5
        pushp p6
@again: movp p4, #0                     ; the first one so far
        ldp  p5, [entries]
        ldp  p6, [size]
        addp p6, p5
@next:  cmpp p5, p6
        jeq  @first
        ldw  r0, [p5 + ENTRY_KIND]
        test r0, r0
        jeq  @other
        cmpp p4, #0
        jeq  @better
        movp p0, p5
        movp p1, p4
@letter:
        ldb  r4, [p0 + ENTRY_NAME]
        ldb  r5, [p1 + ENTRY_NAME]
        cmp  r4, r5
        jltu @better
        jne  @other
        addp p0, #1
        addp p1, #1
        test r4, r4
        jne  @letter
        jmp  @other
@better:
        movp p4, p5
@other: addp p5, #ENTRY_SIZE
        jmp  @next
@first: cmpp p4, #0
        jeq  @done
        call show_entry
        mov  r0, #0
        stw  [p4 + ENTRY_KIND], r0
        jmp  @again
@done:  popp p6
        popp p5
        popp p4
        ret

; In: p4 = entry.
show_entry:
        ldw  r0, [long]
        test r0, r0
        jeq  @name
        ldw  r0, [p4 + ENTRY_KIND]
        cmp  r0, #IS_FOLDER
        jeq  @no_size
        ldp  p0, [p4 + ENTRY_BYTES]
        mov  r2, #10
        call print_number_wide
        jmp  @date
@no_size:
        movp p0, #@empty
        mov  r2, #10
        call print_wide
@date:  movp p0, #@empty
        mov  r2, #2
        call print_wide
        ldp  p0, [p4 + ENTRY_DATE]
        call work_out_date
        call write_date
        mov  r0, #0
        stb  [date_text + 16], r0       ; without the seconds
        movp p0, #date_text
        mov  r2, #18
        call print_wide
@name:  movp p0, p4
        addp p0, #ENTRY_NAME
        call print
        ldw  r0, [p4 + ENTRY_KIND]
        cmp  r0, #IS_FOLDER
        jne  @done
        ldb  r0, [p4 + ENTRY_NAME]      ; the outermost one is that already
        cmp  r0, #'/'
        jeq  @done
        mov  r0, #'/'
        call put_char
@done:  jmp  new_line
@empty: .byte 0
