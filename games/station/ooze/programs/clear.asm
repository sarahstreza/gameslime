; clear: empties the screen.
        .console 3
        .title "clear"
        .id    "clear"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"

start:  movp p0, #@codes
        call print
        jmp  succeed
@codes: .byte 27, "[2J", 27, "[H", 0
