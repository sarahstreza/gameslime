; date: shows the date and time.
        .console 3
        .title "date"
        .id    "date"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"
        .include "../../shared/clock.asm"

start:  ldp  p0, [CLOCK]
        call work_out_date
        call write_date
        movp p0, #date_text
        call print
        call new_line
        jmp  succeed
