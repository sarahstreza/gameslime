; mv PATHS TARGET: gives a file or folder a new name, or moves several into a folder.
        .console 3
        .title "mv"
        .id    "mv"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"
        .include "../../shared/trees.asm"
        .include "../../shared/target.asm"

start:  call take_arguments
        mov  r8, #0                     ; the result
        call take_target
        jeq  @usage
@next:  call next_argument
        jeq  @end
        movp p5, p0
        call aim
        cmpp p0, #0
        jne  @wrong
        movp p0, p5
        movp p1, #target_path
        call ooze_rename
        cmpp p0, #0
        jeq  @next
        cmpp p0, #OTHER_DISK
        jne  @wrong
        movp p0, p5                     ; copy it, and then remove it
        movp p1, #target_path
        call copy_tree
        cmpp p0, #0
        jne  @in_there
        movp p0, p5
        call remove_tree
        cmpp p0, #0
        jeq  @next
@in_there:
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
@text:  .byte "Type mv, a name and a new name, or mv, names and a folder.\n", 0
