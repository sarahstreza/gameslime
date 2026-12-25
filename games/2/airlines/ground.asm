; The land itself: how high it is, and of which kind, for any cell on Earth.
;
; Close to the largest airports a pack knows each cell. Everywhere else there is one sample for each 19.5 km,
; with how rugged the land is there, and the hills between are grown from it. The same place always
; gets the same hills. Last, the ground is made level around every runway.
;
; What the kinds mix with is in kinds.asm.

; ---- Hills ----

        .var corner_key, 4            ; the square of four samples that was read last: its column and its row
        .var corner_feet, 8           ; southwest, southeast, northwest, northeast
        .var corner_soft, 8           ; how much of each pattern of hills, in feet × 256 / 42
        .var corner_ridge, 8
        .var corner_kind, 8
        .var corner_sea, 2            ; 1 if it is all sea
        .var corner_least, 2          ; no land lies lower, or it would be below the water next to it
        .var rock_line, 2             ; feet above which no trees grow, for how far north it is
        .var snow_line, 2             ; and above which all is white

; How high the soft hills and the ridges are for each of the 8 degrees of ruggedness, × 6. The feet are in RELIEF in
; scripts/airlines-land.mjs: flat land has only hills, and mountains are mostly ridges.
relief: .word 0, 0
        .word 240, 0
        .word 640, 0
        .word 1400, 160
        .word 2200, 1300
        .word 2600, 3600
        .word 3200, 7200
        .word 4000, 11500

; Read the four samples around a cell. In: r8 and r9 = the cell. Keeps them, and p7. Changes the others.
read_corners:
        ldp  p6, [world_pack]
        call find_tile
        mov  r3, #1
        test r2, r2
        jeq  @sea
        cmpp p0, #0
        jeq  @sea
        ldw  r2, [p6 + LAND_LEVEL]
        call place_in_tile
        movp p5, p0
        addp p5, p2
        mov  r0, #0
        stw  [corner_sea], r0
        stw  [corner_least], r0
        movp p6, #corner_feet
        call @sample
        addp p5, #2
        call @sample
        addp p5, #TILE_ROW - 2
        call @sample
        addp p5, #2
        call @sample
        ldw  r0, [corner_least]
        add  r0, #6
        stw  [corner_least], r0
        ; The line of the snow is at 17,500 feet up to 30 degrees, and then comes down by 375 for each.
        mov  r0, r9
        test r0, r0
        jges @north
        neg  r0
@north: mov  r1, #17500
        sub  r0, #5461
        jlts @warm
        shl  r0, #1
        sub  r1, r0
        jges @warm
        mov  r1, #0
@warm:  stw  [snow_line], r1
        sub  r1, #3500
        jges @trees
        mov  r1, #0
@trees: stw  [rock_line], r1
        ret
@sea:   stw  [corner_sea], r3
        ret
; One sample, which has the kind in its top 4 bits, then 3 for how rugged it is, and 9 for its height.
@sample:
        ldw  r4, [p5]
        mov  r3, r4
        shr  r3, #12
        stw  [p6 + corner_kind - corner_feet], r3
        mov  r2, r4
        and  r2, #511
        mul  p0, r2, r2
        shrp p0, #3
        stw  [p6], r0
        test r3, r3
        jne  @land
        ldw  r2, [corner_least]
        cmp  r0, r2
        jleu @land
        stw  [corner_least], r0
@land:  shr  r4, #9
        and  r4, #7
        ext  p1, r4
        shlp p1, #2
        addp p1, #relief
        ldp  p0, [p1]
        stw  [p6 + corner_soft - corner_feet], r0
        stw  [p6 + corner_ridge - corner_feet], r1
        addp p6, #2
        ret

; A number between those of the four corners.
; In: r10 and r11 = how far to the east and north, r14 and r15 = the rest of the way, r13 = the level.
; Out: r0. Changes p0 to p3.
        .macro between what
        ldw  r0, [\what]
        muls p1, r0, r14
        ldw  r0, [\what + 2]
        muls p2, r0, r10
        addp p1, p2                   ; r2 is on the southern side
        sarp p1, r13
        ldw  r0, [\what + 4]
        muls p2, r0, r14
        ldw  r0, [\what + 6]
        muls p3, r0, r10
        addp p2, p3                   ; and r4 on the northern one
        sarp p2, r13
        muls p0, r2, r15
        muls p3, r4, r11
        addp p0, p3
        sarp p0, r13
        .endm

; A byte of the patterns of hills. In: r12 = the place, `from` moves it. Out: \out = -128 to 127. Changes p0.
        .macro pattern_at out, from
        mov  r0, r12
        add  r0, #\from & $FFFF
        ext  p0, r0
        addp p0, #hill_pack + 8
        ldb  \out, [p0]
        sub  \out, #128
        .endm

; The land where no pack is fine. In: r8 and r9 = the cell. Out: r0 = feet, r1 = the kind.
; Keeps r8, r9 and p7. Changes the others.
hills_at:
        ldp  p6, [world_pack]
        ldw  r2, [p6 + LAND_LEVEL]
        movp p0, p4
        sar  r0, r2
        sar  r1, r2
        ldp  p3, [corner_key]
        cmpp p0, p3
        jeq  @known
        stp  [corner_key], p0
        call read_corners
@known: ldw  r0, [corner_sea]
        test r0, r0
        jeq  @land
        mov  r0, #0
        mov  r1, #WATER
        ret
@land:  pushp p7
        ldp  p6, [world_pack]
        ldw  r13, [p6 + LAND_LEVEL]
        mov  r12, r9
        shl  r12, #8
        mov  r0, r8
        and  r0, #255
        or   r12, r0
        mov  r0, #1
        shl  r0, r13
        mov  r14, r0
        mov  r15, r0
        sub  r0, #1
        mov  r10, r8
        and  r10, r0
        mov  r11, r9
        and  r11, r0
        sub  r14, r10
        sub  r15, r11
        ; The kind is that of the closest corner, but the borders between them wind.
        mov  r7, r14
        add  r7, r10
        shr  r7, #1                   ; half way
        pattern_at r2, $5B61
        shl  r2, r13
        sar  r2, #7
        add  r2, r10
        pattern_at r3, $B72D
        shl  r3, r13
        sar  r3, #7
        add  r3, r11
        movp p0, #0
        cmp  r2, r7
        jlts @west
        mov  r0, #2
@west:  cmp  r3, r7
        jlts @south
        add  r0, #4
@south: addp p0, #corner_feet
        ldw  r7, [p0 + corner_kind - corner_feet]
        test r7, r7
        jeq  @water
        push r7
        between corner_feet
        push r0
        between corner_soft
        mov  r4, r0
        pattern_at r5, 0
        muls p3, r4, r5
        sarp p3, #8
        push r6
        between corner_ridge
        mov  r4, r0
        ext  p0, r12
        addp p0, #hill_pack + 8 + $10000
        ldb  r5, [p0]
        sub  r5, #128
        muls p2, r4, r5
        sarp p2, #8
        pop  r0
        add  r4, r0
        pop  r0
        add  r0, r4
        pop  r1
        ldw  r2, [corner_least]
        cmp  r0, r2
        jges @high
        mov  r0, r2
@high:  ; Up in the mountains there is rock, and then snow.
        ldw  r2, [snow_line]
        cmp  r0, r2
        jgts @snow
        cmp  r1, #SAVANNA
        jltu @patches
        cmp  r1, #SWAMP
        jgtu @patches
        ldw  r2, [rock_line]
        cmp  r0, r2
        jles @patches
        mov  r1, #ROCK
        popp p7
        ret
@snow:  mov  r1, #SNOW
        popp p7
        ret
@patches: ; Here and there a patch of what one finds between.
        ext  p3, r1
        shlp p3, #2
        addp p3, #land_mixes
        movp p5, p0
        pattern_at r2, $35A7
        movp p0, p5
        ldw  r3, [p3 + 2]
        cmp  r2, r3
        jles @same
        ldw  r1, [p3]
@same:  popp p7
        ret
@water: ldw  r0, [p0]
        mov  r1, #WATER
        popp p7
        ret

; ---- Any place ----

EDGE_CELLS = 16                       ; over so many cells a fine pack turns into the hills around it

; In: r8 and r9 = the cell. Out: r0 = how high the land is at its southwest corner, in feet, and r1 = its
; kind. Keeps r8 and r9. Changes the others.
land_at:
        movp p7, #close_packs
@pack:  ldp  p6, [p7]
        cmpp p6, #0
        jeq  @hills
        addp p7, #4
        call find_tile
        test r2, r2
        jeq  @pack
        ; How far is its edge?
        ldw  r10, [p6 + LAND_COLUMN]
        shl  r10, #5
        neg  r10
        add  r10, r8
        ldw  r2, [p6 + LAND_ACROSS]
        shl  r2, #5
        sub  r2, r10
        cmp  r2, r10
        jges @west
        mov  r10, r2
@west:  ldw  r2, [p6 + LAND_ROW]
        shl  r2, #5
        neg  r2
        add  r2, r9
        cmp  r2, r10
        jges @south
        mov  r10, r2
@south: ldw  r3, [p6 + LAND_DOWN]
        shl  r3, #5
        sub  r3, r2
        cmp  r3, r10
        jges @north
        mov  r10, r3
@north: movp p6, p0
        mov  r0, #0
        mov  r1, #WATER
        cmpp p6, #0
        jeq  @read
        mov  r2, #0
        call place_in_tile
        addp p6, p2
        ldw  r1, [p6]                 ; the kind in the top 4 bits, and then the root of 512 times its height
        mov  r4, r1
        and  r4, #$0FFF
        mul  p3, r4, r4
        shrp p3, #9
        shr  r1, #12
        mov  r0, r6
@read:  cmp  r10, #EDGE_CELLS
        jges @done
        push r0
        push r1
        push r10
        call hills_at
        pop  r10
        pop  r3
        pop  r2
        ; r2 and r3 are the height and the kind in the pack, r0 and r1 those of the hills.
        cmp  r10, #EDGE_CELLS / 2
        jltu @outer
        mov  r1, r3
        test r3, r3
        jne  @blend
        mov  r0, r2                   ; water stays level
        ret
@outer: test r1, r1
        jeq  @done
@blend: sub  r2, r0
        muls p2, r2, r10
        sarp p2, #4                   ; EDGE_CELLS is 16
        add  r0, r4
@done:  ret
@hills: jmp  hills_at

; ---- Around airports ----

; The runways that the land of a chunk has to make room for.
FLAT_LON   = 0
FLAT_LAT   = 4
FLAT_EAST  = 8                        ; meters in one step of longitude there
FLAT_SIN   = 12                       ; of its heading
FLAT_COS   = 16
FLAT_LONG  = 20                       ; half its length
FLAT_ROOM  = 24                       ; meters around it that belong to the airport
FLAT_FEET  = 28                       ; its height, as a floating-point number
FLAT_SIZE  = 32
MOST_FLATS = 40
FLAT_FADES = 4500.0                   ; meters over which the land gets its own height back
FLAT_CELL  = 930.0                    ; from one corner of a cell to the other
        .var flats, MOST_FLATS * FLAT_SIZE
        .var flat_count, 2

; How far a place is from the land of a runway. In: p0 and p1 = its longitude and latitude, p7 = the runway.
; Out: p0 = meters, below 0 on that land. Changes p1 to p3, p5 and p6.
flat_away:
        ldp  p2, [p7 + FLAT_LAT]
        subp p1, p2
        itof p1, p1
        mulf p1, #STEP_METERS
        ldp  p2, [p7 + FLAT_LON]
        subp p0, p2
        itof p0, p0
        ldp  p2, [p7 + FLAT_EAST]
        mulf p0, p2
        ldp  p5, [p7 + FLAT_SIN]
        ldp  p6, [p7 + FLAT_COS]
        movp p2, p0
        mulf p2, p5
        movp p3, p1
        mulf p3, p6
        addf p2, p3                   ; ahead
        absf p2
        ldp  p3, [p7 + FLAT_LONG]
        subf p2, p3
        cmpf p2, #0
        jges @beyond
        movf p2, #0
@beyond:
        mulf p0, p6
        mulf p1, p5
        subf p0, p1                   ; aside
        mulf p0, p0
        mulf p2, p2
        addf p0, p2
        sqrt p0, p0
        ldp  p2, [p7 + FLAT_ROOM]
        subf p0, p2
        ret

; Make the ground of a chunk level around the runways in `flats`. The closer one is, the more its height
; counts: ((1 - x) / x)^2, where x goes from 0 on its land to 1 where that no longer matters. Along the grid, how far
; a corner is ahead of a runway and to its side changes by the same from each to the next.
; Changes everything.
level_grid:
        ldw  r0, [flat_count]
        test r0, r0
        jne  @some
        ret
@some:  stw  [level_left], r0
        fill_bytes 0, level_sums, GRID_BYTES * 2
        movp p7, #flats
@flat:  pushp p7
        call @runway
        popp p7
        addp p7, #FLAT_SIZE
        ldw  r0, [level_left]
        sub  r0, #1
        stw  [level_left], r0
        jne  @flat
        ; Every corner gets the mean of its own height and of those that count there.
        movp p7, #grid
@mean:  ldp  p1, [p7 + level_sums - grid]
        cmpf p1, #0
        jles @done
        ldw  r0, [p7]
        exts p0, r0
        itof p0, p0
        movp p3, p0
        ldp  p2, [p7 + level_highs - grid]
        addf p0, p2
        addf p1, #1
        divf p0, p1
        ldw  r2, [p7 + 2]
        test r2, r2
        jne  @take
        cmpf p0, p3
        jges @done                    ; water stays where it is, unless it is above a runway
@take:  ftoi p0, p0
        stw  [p7], r0
@done:  addp p7, #4
        cmpp p7, #grid + GRID_BYTES
        jne  @mean
        ret

@runway:
        ; One step of the grid to the east is so many meters ahead and to the right.
        ldw  r0, [fill_step]
        ext  p4, r0
        itof p4, p4
        movp p3, p4
        mulf p4, #65536
        ldp  p0, [p7 + FLAT_EAST]
        mulf p4, p0
        mulf p3, #CELL_METERS
        ldp  p5, [p7 + FLAT_SIN]
        ldp  p6, [p7 + FLAT_COS]
        movp p0, p4
        mulf p0, p5
        stp  [level_east], p0
        mulf p4, p6
        stp  [level_east + 4], p4
        ; And one to the north.
        movp p0, p3
        mulf p0, p6
        stp  [level_north], p0
        mulf p3, p5
        negf p3
        stp  [level_north + 4], p3
        ; The southwest corner.
        mov  r0, #0
        ldw  r1, [fill_west]
        ldp  p2, [p7 + FLAT_LON]
        subp p0, p2
        itof p0, p0
        ldp  p2, [p7 + FLAT_EAST]
        mulf p0, p2
        mov  r2, #0
        ldw  r3, [fill_south]
        ldp  p2, [p7 + FLAT_LAT]
        subp p1, p2
        itof p1, p1
        mulf p1, #STEP_METERS
        movp p2, p0
        mulf p2, p5
        movp p3, p1
        mulf p3, p6
        addf p2, p3
        stp  [level_place], p2
        mulf p0, p6
        mulf p1, p5
        subf p0, p1
        stp  [level_place + 4], p0
        ldp  p0, [p7 + FLAT_FEET]
        stp  [level_feet], p0
        ldp  p6, [p7 + FLAT_ROOM]
        stp  [level_room], p6
        addf p6, #FLAT_FADES          ; what is farther away does not matter
        ldp  p5, [p7 + FLAT_LONG]
        movp p7, #grid
@row:   movp p0, p7
        addp p0, #GRID_ROW
        stp  [level_end], p0
        ldp  p0, [level_place]
        ldp  p1, [level_place + 4]
        ldp  p4, [level_east]
@corner:
        movp p2, p0
        absf p2
        subf p2, p5
        jges @beyond
        movf p2, #0
@beyond:
        cmpf p2, p6
        jges @next
        movp p3, p1
        absf p3
        cmpf p3, p6
        jges @next
        call @count
@next:  addf p0, p4
        ldp  p2, [level_east + 4]
        addf p1, p2
        addp p7, #4
        ldp  p2, [level_end]
        cmpp p7, p2
        jne  @corner
        ldp  p0, [level_place]
        ldp  p1, [level_north]
        addf p0, p1
        stp  [level_place], p0
        ldp  p0, [level_place + 4]
        ldp  p1, [level_north + 4]
        addf p0, p1
        stp  [level_place + 4], p0
        cmpp p7, #grid + GRID_BYTES
        jne  @row
        ret

; In: p2 and p3 = how far the corner is beyond the end and to the side.
@count: pushp p0
        pushp p1
        mulf p2, p2
        mulf p3, p3
        addf p2, p3
        sqrt p2, p2
        ldp  p3, [level_room]
        ldw  r0, [p7 + 2]
        test r0, r0
        jne  @dry
        ldw  r0, [p7]
        exts p0, r0
        itof p0, p0
        ldp  p1, [level_feet]
        cmpf p0, p1
        jgts @dry
        movf p3, #FLAT_CELL           ; it takes only as much from the water as it needs
@dry:   ldp  p1, [p7 + level_sums - grid]
        cmpf p1, #0
        jlts @counted                 ; another runway has it
        ldp  p0, [level_feet]
        subf p2, p3
        jles @airport
        divf p2, #FLAT_FADES
        cmpf p2, #1
        jges @counted
        movf p3, #1
        subf p3, p2
        divf p3, p2
        mulf p3, p3
        addf p1, p3
        stp  [p7 + level_sums - grid], p1
        mulf p3, p0
        ldp  p1, [p7 + level_highs - grid]
        addf p1, p3
        stp  [p7 + level_highs - grid], p1
@counted:
        popp p1
        popp p0
        ret
@airport:
        movf p1, #-1
        stp  [p7 + level_sums - grid], p1
        ftoi p0, p0
        mov  r1, #AIRFIELD
        stp  [p7], p0
        popp p1
        popp p0
        ret
        ; The land of the chunk that is made now, for each corner: feet, and then the kind. After it, how much
        ; the runways count there, and the sum of their heights times that.
GRID_BYTES  = GRID_SIDE * GRID_ROW
        .var grid, GRID_BYTES
        .var level_sums, GRID_BYTES
        .var level_highs, GRID_BYTES
        .var level_left, 2
        .var level_east, 8
        .var level_north, 8
        .var level_place, 8
        .var level_feet, 4
        .var level_room, 4
        .var level_end, 4

; Find the runways for a chunk. In: p0 and p1 = the longitude and latitude of its middle, p2 = how far
; its corners are from there, in meters. Changes everything.
find_flats:
        mov  r8, #0
        stw  [flat_count], r8
        stp  [flat_middle], p0
        stp  [flat_middle + 4], p1
        stp  [flat_corner], p2
        addf p2, #FLAT_FADES + 5000
        stp  [flat_reach], p2
        movp p3, #@one
        jmp  visit_airports
@one:   ldp  p0, [p7 + AIRPORT_LAT]
        ldp  p1, [flat_middle + 4]
        subp p0, p1
        itof p0, p0
        mulf p0, #STEP_METERS
        absf p0
        ldp  p2, [flat_reach]
        cmpf p0, p2
        jgts @done
        ldw  r0, [p7 + AIRPORT_LAT + 2]
        cos  p5, r0
        mulf p5, #STEP_METERS
        ldp  p0, [p7 + AIRPORT_LON]
        ldp  p1, [flat_middle]
        subp p0, p1
        itof p0, p0
        mulf p0, p5
        absf p0
        cmpf p0, p2
        jgts @done
        ; All its runways.
        ldw  r8, [p7 + AIRPORT_STRIPS]
        ldp  p6, [p7 + AIRPORT_STRIP]
        ldp  p0, [ports]
        addp p6, p0
@strip: ldw  r0, [flat_count]
        cmp  r0, #MOST_FLATS
        jeq  @done
        ext  p1, r0
        shlp p1, #5
        addp p1, #flats
        ldp  p0, [p6 + STRIP_LON]
        stp  [p1 + FLAT_LON], p0
        ldp  p0, [p6 + STRIP_LAT]
        stp  [p1 + FLAT_LAT], p0
        stp  [p1 + FLAT_EAST], p5
        ldw  r4, [p6 + STRIP_HEADING]
        sin  p0, r4
        stp  [p1 + FLAT_SIN], p0
        cos  p0, r4
        stp  [p1 + FLAT_COS], p0
        ldp  p0, [p6 + STRIP_LONG]
        stp  [p1 + FLAT_LONG], p0
        ldw  r4, [p7 + AIRPORT_CLASS]
        ext  p2, r4
        itof p2, p2
        mulf p2, #200
        addf p2, #900
        stp  [p1 + FLAT_ROOM], p2
        ldw  r4, [p7 + AIRPORT_FEET]
        exts p2, r4
        itof p2, p2
        stp  [p1 + FLAT_FEET], p2
        ; Is it close enough to any part of the chunk?
        pushp p5
        pushp p6
        pushp p7
        push r8
        movp p7, p1
        ldp  p0, [flat_middle]
        ldp  p1, [flat_middle + 4]
        call flat_away
        pop  r8
        popp p7
        popp p6
        popp p5
        ldp  p1, [flat_corner]
        subf p0, p1
        cmpf p0, #FLAT_FADES
        jges @next
        ldw  r0, [flat_count]
        add  r0, #1
        stw  [flat_count], r0
@next:  addp p6, #STRIP_SIZE
        sub  r8, #1
        jne  @strip
@done:  ret
        .var flat_middle, 8
        .var flat_reach, 4
        .var flat_corner, 4
