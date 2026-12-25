; The kinds of land: what stands on each. To change how a part of the world looks, change a line here; to
; change which kind is where, see world/README.md. The textures are `land_` and the name, and
; scripts/draw-airlines.mjs draws them.

; The names and the order are those in scripts/airlines-land.mjs.
WATER      = 0
SNOW       = 1
ROCK       = 2
DESERT     = 3
GRASS      = 4
SAVANNA    = 5
FARMLAND   = 6
BROADLEAF  = 7
CONIFER    = 8
RAINFOREST = 9
SWAMP      = 10
TUNDRA     = 11
SUBURB     = 12
CITY       = 13
DOWNTOWN   = 14
AIRFIELD   = 15
KINDS      = 16

; Up to two models stand on a kind of land, each with how many of it a cell has. A cell is 611 m from north
; to south. The last number is 1 for what stands in line with the streets.
KIND_FIRST  = 0
KIND_COUNT  = 4
KIND_SECOND = 8
KIND_MORE   = 12
KIND_LINES  = 14
KIND_SIZE   = 16

        .macro grows first, count, second, more, lines
        .long \first
        .word \count, 0
        .long \second
        .word \more, \lines
        .endm

land_kinds:
        grows 0, 0, 0, 0, 0                       ; water
        grows 0, 0, 0, 0, 0                       ; snow
        grows conifers, 1, 0, 0, 0                ; rock
        grows 0, 0, 0, 0, 0                       ; desert
        grows round_trees, 1, barn, 1, 0          ; grass
        grows round_trees, 2, 0, 0, 0             ; savanna
        grows barn, 1, round_trees, 1, 0          ; farmland
        grows round_trees, 6, 0, 0, 0             ; broadleaf forest
        grows conifers, 6, 0, 0, 0                ; conifer forest
        grows palms, 3, round_trees, 5, 0         ; rainforest
        grows round_trees, 2, 0, 0, 0             ; swamp
        grows conifers, 1, 0, 0, 0                ; tundra
        grows houses, 4, conifers, 2, 1           ; suburb
        grows blocks, 2, houses, 2, 1             ; city
        grows blocks, 5, 0, 0, 1                  ; downtown
        grows 0, 0, 0, 0, 0                       ; airfield
