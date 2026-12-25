; cp [-r] FILES TARGET: copies a file to a new name, or files into a folder. -r copies folders too.
        .console 3
        .title "cp"
        .id    "cp"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"
        .include "../../shared/trees.asm"
        .include "../../shared/target.asm"

        .var all, 2                     ; 1 after -r

start:  call take_arguments
        mov  r8, #0                     ; the result
        ldw  r0, [arguments_left]
        test r0, r0
        jeq  @usage
        ldp  p0, [p1]
        ldb  r2, [p0]
        cmp  r2, #'-'
        jne  @options
        ldb  r2, [p0 + 1]
        cmp  r2, #'r'
        jne  @usage
        ldb  r2, [p0 + 2]
        test r2, r2
        jne  @usage
        mov  r2, #1
        stw  [all], r2
        call next_argument
@options:
        call take_target
        jeq  @usage
@next:  call next_argument
        jeq  @end
        movp p5, p0
        call aim
        cmpp p0, #0
        jne  @wrong
        movp p0, p5
        movp p1, #tree_entry
        call ooze_status
        cmpp p0, #0
        jlts @wrong
        ldw  r2, [tree_entry + ENTRY_KIND]
        cmp  r2, #IS_FOLDER
        jne  @copy
        ldw  r2, [all]
        test r2, r2
        movp p0, #IS_A_FOLDER
        jeq  @wrong
@copy:  movp p0, p5
        movp p1, #target_path
        call copy_tree
        cmpp p0, #0
        jeq  @next
        movp p1, p0
        movp p0, #failed_path
        jmp  @say
@wrong: movp p1, p0
        movp p0, p5
@say:   call complain
        mov  r8, #1
        jmp  @next
@end:   mov  r0, r8
        ret
@usage: movp p0, #@text
        jmp  usage
@text:  .byte "Type cp, a file and a new name, or cp, files and a folder. cp -r copies folders.\n", 0
