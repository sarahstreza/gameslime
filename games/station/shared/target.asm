; The last argument of `cp` and `mv`: a new name, or a folder for all the others. Include it after trees.asm.

        .var target, 4
        .var into, 2                    ; 1 if it is a folder that is there
        .var target_path, PATH_SIZE + NAME_SIZE

; Work out where something goes.
; In: p0 = its path. Out: p0 = 0 and `target_path`, or an error.
aim:    pushp p4
        call trim_path
        movp p4, p0
        ldp  p0, [target]
        movp p1, #target_path
        call set_path
        movp p0, #0
        ldw  r2, [into]
        test r2, r2
        jeq  @done
        movp p0, p4
        call last_part
        movp p1, p0
        movp p0, #target_path
        call add_name
        cmpp p0, #0
        movp p0, #0
        jne  @done
        movp p0, #BAD_NAME
@done:  popp p4
        ret

; Look at the last argument, and leave it out of those that `next_argument` gives.
; Out: Z is set if there are fewer than two.
take_target:
        ldw  r0, [arguments_left]
        cmp  r0, #2
        jltu @few
        sub  r0, #1
        stw  [arguments_left], r0
        ext  p1, r0
        shlp p1, #2
        ldp  p0, [arguments_at]
        addp p0, p1
        ldp  p0, [p0]
        stp  [target], p0
        movp p1, #tree_entry
        call ooze_status
        cmpp p0, #0
        jlts @one
        ldw  r0, [tree_entry + ENTRY_KIND]
        cmp  r0, #IS_FOLDER
        jne  @one
        mov  r0, #1
        stw  [into], r0
        jmp  @fine
@one:   ldw  r0, [arguments_left]       ; several things can only go into a folder
        cmp  r0, #1
        jeq  @fine
        ldp  p0, [target]
        movp p1, #NOT_A_FOLDER
        call complain
        jmp  fail
@fine:  mov  r0, #1
        test r0, r0
        ret
@few:   cmp  r0, r0
        ret
