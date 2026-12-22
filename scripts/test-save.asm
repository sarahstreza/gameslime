; Counts its own runs in save RAM, for the tests of saving.
        .title "Save test"
        .id    "testsave"
        .reset start

        .var runs, 1

start:  save_read from=save(0), count=1, to=ram(runs)
        ld   r0, [runs]
        add  r0, #1
        st   [runs], r0
        save_write from=ram(runs), count=1, to=save(0)
        add  r0, #'0'
        st   [LOG], r0
@frame: vsync
        jmp  @frame
