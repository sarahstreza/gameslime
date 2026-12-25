; mkdir FOLDERS: makes folders.
        .console 3
        .title "mkdir"
        .id    "mkdir"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"

start:  call take_arguments
        mov  r8, #0                     ; the result
        call next_argument
        jeq  @usage
@next:  movp p5, p0
        call ooze_make_folder
        cmpp p0, #0
        jeq  @made
        movp p1, p0
        movp p0, p5
        call complain
        mov  r8, #1
@made:  call next_argument
        jne  @next
        mov  r0, r8
        ret
@usage: movp p0, #@text
        jmp  usage
@text:  .byte "Type mkdir and names of folders to make.\n", 0
