; sort [-r] [FILES]: writes lines in order, by the numbers of their characters. -r turns the order around.
        .console 3
        .title "sort"
        .id    "sort"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"
        .include "../../shared/lines.asm"

FIRST_ROOM = 65536

        .var backwards, 2               ; 1 after -r
        .var texts, 4                   ; all lines, each ending in 0
        .var texts_size, 4
        .var texts_room, 4
        .var places, 4                  ; where each of them starts in `texts`
        .var places_size, 4             ; 4 bytes for each
        .var places_room, 4
        .var gap, 4

start:  call take_arguments
        ldw  r0, [arguments_left]
        test r0, r0
        jeq  @options
        ldp  p0, [p1]
        ldb  r2, [p0]
        cmp  r2, #'-'
        jne  @options
        ldb  r2, [p0 + 1]
        cmp  r2, #'r'
        jne  @options
        ldb  r2, [p0 + 2]
        test r2, r2
        jne  @options
        mov  r2, #1
        stw  [backwards], r2
        call next_argument
@options:
        movp p0, #FIRST_ROOM
        stp  [texts_room], p0
        call ooze_allocate
        cmpp p0, #0
        jles no_memory
        stp  [texts], p0
        movp p0, #FIRST_ROOM
        stp  [places_room], p0
        call ooze_allocate
        cmpp p0, #0
        jles no_memory
        stp  [places], p0

@read:  call next_line
        jne  @sort
        movp p4, p0
        movp p5, p1
        addp p5, #1                     ; with its 0
        movp p6, #texts
        call make_room
        movp p6, #places
        pushp p5
        movp p5, #4
        call make_room
        popp p5
        ldp  p0, [places]
        ldp  p1, [places_size]
        addp p0, p1
        addp p1, #4
        stp  [places_size], p1
        ldp  p1, [texts_size]
        stp  [p0], p1
        ldp  p0, [texts]
        addp p0, p1
        addp p1, p5
        stp  [texts_size], p1
@copy:  ldb  r2, [p4]
        stb  [p0], r2
        addp p4, #1
        addp p0, #1
        test r2, r2
        jne  @copy
        jmp  @read

; Compare lines that are far apart first, and then closer ones, down to neighbors.
@sort:  push r0
        ldp  p0, [places_size]
        stp  [gap], p0
@pass:  ldp  p0, [gap]
        shrp p0, #1
        and  r0, #$FFFC
        stp  [gap], p0
        cmpp p0, #0
        jeq  @write
        movp p4, p0                     ; the one to put in its place
@line:  ldp  p0, [places_size]
        cmpp p4, p0
        jgeu @pass
        ldp  p5, [places]
        addp p5, p4
        ldp  p6, [p5]                   ; its text
@back:  ldp  p0, [gap]                  ; those before it that come later move up
        movp p7, p5
        subp p7, p0
        ldp  p1, [places]
        cmpp p7, p1
        jltu @place
        ldp  p0, [p7]
        ldp  p2, [texts]
        addp p0, p2
        addp p2, p6
@compare:
        ldb  r2, [p0]
        ldb  r3, [p2]
        cmp  r2, r3
        jne  @differ
        addp p0, #1
        addp p2, #1
        test r2, r2
        jne  @compare
@differ:
        jleu @place
        ldp  p0, [p7]
        stp  [p5], p0
        movp p5, p7
        jmp  @back
@place: stp  [p5], p6
        addp p4, #4
        jmp  @line

@write: ldp  p4, [places]
        ldp  p5, [places_size]
        addp p5, p4
@next:  cmpp p4, p5
        jeq  @done
        ldw  r2, [backwards]
        test r2, r2
        jne  @from_the_end
        ldp  p0, [p4]
        addp p4, #4
        jmp  @one
@from_the_end:
        subp p5, #4
        ldp  p0, [p5]
@one:   ldp  p1, [texts]
        addp p0, p1
        call print
        call new_line
        jmp  @next
@done:  pop  r0
        jmp  finish

; Make sure that so many bytes more fit.
; In: p6 = address of the record: address, size and room, p5 = bytes.
make_room:
        ldp  p0, [p6 + 4]
        addp p0, p5
        ldp  p1, [p6 + 8]
        cmpp p0, p1
        jleu @done
        shlp p1, #1
        stp  [p6 + 8], p1
        movp p0, p1
        call ooze_allocate
        cmpp p0, #0
        jles no_memory
        movp p7, p0
        ldp  p1, [p6]
        ldp  p2, [p6 + 4]
        addp p2, p1
@copy:  cmpp p1, p2
        jgeu @copied
        ldp  p3, [p1]
        stp  [p0], p3
        addp p0, #4
        addp p1, #4
        jmp  @copy
@copied:
        ldp  p0, [p6]
        stp  [p6], p7
        call ooze_free
@done:  ret

no_memory:
        movp p0, #@name
        movp p1, #NO_MEMORY
        call complain
        jmp  fail
@name:  .byte "sort", 0
