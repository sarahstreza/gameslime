; rm [-r] PATHS: removes files, and with -r folders with all that is in them.
        .console 3
        .title "rm"
        .id    "rm"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"
        .include "../../shared/trees.asm"

        .var all, 2                     ; 1 after -r

start:  call take_arguments
        mov  r8, #0                     ; the result
        call next_argument
        jeq  @usage
        ldb  r2, [p0]
        cmp  r2, #'-'
        jne  @next
        ldb  r2, [p0 + 1]
        cmp  r2, #'r'
        jne  @usage
        ldb  r2, [p0 + 2]
        test r2, r2
        jne  @usage
        mov  r2, #1
        stw  [all], r2
        call next_argument
        jeq  @usage
@next:  movp p5, p0
        ldw  r2, [all]
        test r2, r2
        jne  @tree
        call ooze_remove
        movp p1, p0
        movp p0, p5
        jmp  @look
@tree:  call remove_tree
        movp p1, p0
        movp p0, #failed_path
@look:  cmpp p1, #0
        jeq  @removed
        call complain
        mov  r8, #1
@removed:
        call next_argument
        jne  @next
        mov  r0, r8
        ret
@usage: movp p0, #@text
        jmp  usage
@text:  .byte "Type rm and names of files, or rm -r and also names of folders.\n", 0
