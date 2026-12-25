; The missions, in the order in which they are played. To move, add or take out one, change its line here.
; Each is a file in wing/levels. wing/DESIGN.md explains what is in it.

missions:
        .long salt_flats
        .long brine_lake
        .long candy_belt
        .long milk_run
        .long 0                       ; the end

        .include "levels/salt_flats.asm"
        .include "levels/brine_lake.asm"
        .include "levels/candy_belt.asm"
        .include "levels/milk_run.asm"
