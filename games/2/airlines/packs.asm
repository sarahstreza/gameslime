; Where the world comes from. All land and all airports are in packs, and nothing in a pack is an address:
; it only says how far things are from its own start. So a pack works from anywhere in memory, and a
; console with a disk or a link could put one with finer land in front of those on the cartridge.
; DESIGN.md has the fields, and scripts/make-world.mjs writes them.
;
; A place on the Earth is two 32-bit numbers, its longitude and its latitude, with 2^32 for a full turn.
; So longitude wraps around by itself, and one step is 9 mm. The high half is the number of its cell, 611 m
; from north to south.

STEP_METERS = 0.00932022              ; in one step, from north to south
CELL_METERS = 610.809
FOOT        = 0.3048
TILE_ROW    = 65 * 4                  ; bytes from one row of a tile to the next

LAND_LEVEL  = 8                       ; its cells are 2^level of the smallest
LAND_ACROSS = 10
LAND_DOWN   = 12
LAND_COLUMN = 16
LAND_ROW    = 20
LAND_TILES  = 24                      ; where each tile is, or 0 if it is all sea

PORT_COUNT     = 6
PORT_LANDMARKS = 8
PORT_FAR       = 12                   ; where the landmarks are
PORT_LIST      = 16

AIRPORT_LON     = 0
AIRPORT_LAT     = 4
AIRPORT_FEET    = 8
AIRPORT_CLASS   = 10                  ; 0 to 2
AIRPORT_NORTH   = 12                  ; magnetic north, as an angle to the east of true north
AIRPORT_STRIPS  = 14                  ; how many runways
AIRPORT_STRIP   = 16                  ; and where they are
AIRPORT_THING   = 20
AIRPORT_THINGS  = 24
AIRPORT_CODE    = 28
AIRPORT_NAME    = 34
AIRPORT_SIZE    = 64

STRIP_LON     = 0
STRIP_LAT     = 4
STRIP_LONG    = 8                     ; half its length in meters
STRIP_WIDE    = 12                    ; half its width
STRIP_HEADING = 16                    ; of who starts or lands at its first name, from true north
STRIP_NAMES   = 20                    ; two, of 4 bytes
STRIP_SIZE    = 32

THING_LON     = 0
THING_LAT     = 4
THING_KIND    = 8
THING_HEADING = 10
THING_SCALE   = 12
THING_SIZE    = 24

MOST_PACKS = 8
        .var land_packs, (MOST_PACKS + 1) * 4 ; from fine to coarse, and then a 0
        .var ports, 4                 ; the pack of airports

        .asset seattle_land, data, file="art/seattle.land"
        .asset northwest_land, data, file="art/northwest.land"
        .asset airport_pack, data, file="art/airports.pack"

load_packs:
        movp p0, #seattle_land
        stp  [land_packs], p0
        movp p0, #northwest_land
        stp  [land_packs + 4], p0
        movp p0, #airport_pack
        stp  [ports], p0
        ret

; The tile of a pack that a cell is in.
; In: p6 = the pack, r8 and r9 = the column and the row of the cell.
; Out: r2 = 0 if the pack ends before there, or 1 and p0 = the address of the tile, or 0 for sea.
; Changes p2 and p3.
find_tile:
        ldw  r6, [p6 + LAND_LEVEL]
        add  r6, #6
        exts p0, r8
        sarp p0, r6
        ldp  p1, [p6 + LAND_COLUMN]
        subp p0, p1
        ldw  r4, [p6 + LAND_ACROSS]
        ext  p1, r4
        cmpp p0, p1
        jgeu @outside
        exts p1, r9
        sarp p1, r6
        ldp  p3, [p6 + LAND_ROW]
        subp p1, p3
        ldw  r5, [p6 + LAND_DOWN]
        ext  p3, r5
        cmpp p1, p3
        jgeu @outside
        mul  p1, r2, r4
        addp p0, p1
        shlp p0, #2
        addp p0, p6
        ldp  p0, [p0 + LAND_TILES]
        cmpp p0, #0
        jeq  @sea
        addp p0, p6
@sea:   mov  r2, #1
        ret
@outside:
        mov  r2, #0
        ret

; The sample at the southwest corner of a cell: its height in feet, signed, in the low half. The high half
; has its kind in bits 0 to 3, and in 6 signed bits each how much the land rises to the east, from bit 4,
; and to the north, from bit 10. Outside of all packs there is sea.
; In: r0 and r1 = the column and the row. Out: p0. Changes p1 to p3.
land_at:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        mov  r8, r0
        mov  r9, r1
        movp p7, #land_packs
@pack:  ldp  p6, [p7]
        addp p7, #4
        movp p0, #0
        cmpp p6, #0
        jeq  @done
        call find_tile
        test r2, r2
        jeq  @pack
        cmpp p0, #0
        jeq  @done
        ldw  r2, [p6 + LAND_LEVEL]
        call place_in_tile
        addp p0, p2
        test r2, r2
        jne  @between
        ldp  p0, [p0]
@done:  popp p7
        popp p6
        popp p5
        popp p4
        ret
@between:
        ; In a coarse pack, the height is between those of four corners.
        movp p5, p0
        mov  r3, #1
        shl  r3, r2
        mov  r4, r8                   ; how far into the coarse cell to the east, and what is left
        sub  r3, #1
        and  r4, r3
        and  r9, r3
        add  r3, #1
        mov  r5, r3
        sub  r5, r4
        ldw  r0, [p5]
        muls p3, r0, r5
        ldw  r0, [p5 + 4]
        muls p0, r0, r4
        addp p3, p0
        sarp p3, r2                   ; r6 is the height on the southern side
        ldw  r0, [p5 + TILE_ROW]
        muls p7, r0, r5
        ldw  r0, [p5 + TILE_ROW + 4]
        muls p0, r0, r4
        addp p7, p0
        sarp p7, r2                   ; and r14 on the northern one
        sub  r3, r9
        muls p0, r6, r3
        muls p3, r14, r9
        addp p0, p3
        sarp p0, r2
        ldw  r1, [p5 + 2]
        jmp  @done

; How far into a tile the sample of a cell is, in bytes.
; In: r8 and r9 = the cell, r2 = the level of the pack. Out: p2. Changes r3.
place_in_tile:
        mov  r3, r9
        sar  r3, r2
        and  r3, #63
        mov  r4, #65
        mul  p2, r3, r4
        mov  r3, r8
        sar  r3, r2
        and  r3, #63
        add  r4, r3
        shlp p2, #2
        ret

; The four samples at the corners of a cell: southwest, southeast, northwest and northeast.
        .var cell, 16

; In: r0 and r1 = the column and the row. Changes p0 to p3.
load_cell:
        pushp p4
        pushp p5
        pushp p6
        mov  r8, r0
        mov  r9, r1
        ldp  p6, [land_packs]
        cmpp p6, #0
        jeq  @slow
        ldw  r2, [p6 + LAND_LEVEL]
        test r2, r2
        jne  @slow
        call find_tile
        test r2, r2
        jeq  @slow
        cmpp p0, #0
        jeq  @sea
        mov  r2, #0
        call place_in_tile
        addp p0, p2
        ldp  p1, [p0]
        stp  [cell], p1
        ldp  p1, [p0 + 4]
        stp  [cell + 4], p1
        ldp  p1, [p0 + TILE_ROW]
        stp  [cell + 8], p1
        ldp  p1, [p0 + TILE_ROW + 4]
        stp  [cell + 12], p1
        jmp  @done
@sea:   stp  [cell], p0
        stp  [cell + 4], p0
        stp  [cell + 8], p0
        stp  [cell + 12], p0
        jmp  @done
@slow:  movp p5, #cell
@next:  mov  r0, r8
        mov  r1, r9
        call land_at
        stp  [p5], p0
        add  r8, #1
        mov  r0, r8
        mov  r1, r9
        call land_at
        stp  [p5 + 4], p0
        sub  r8, #1
        add  r9, #1
        addp p5, #8
        cmpp p5, #cell + 16
        jne  @next
@done:  popp p6
        popp p5
        popp p4
        ret

; One corner of the cell as a height in meters.
        .macro corner_height out, corner
        ldw  r7, [cell + \corner * 4]
        exts \out, r7
        itof \out, \out
        .endm

; How high the land is in the cell that was loaded last, on the same two triangles that are drawn.
; In: p0 and p1 = how far into the cell, east and north, from 0 to 1.
; Out: p0 = meters above the sea, r2 = the kind of land. Changes p1 to p3.
height_in_cell:
        pushp p4
        pushp p5
        corner_height p4, 0
        corner_height p5, 3
        cmpf p1, p0
        jlts @right
        ; Southwest, northwest, northeast.
        corner_height p2, 2
        subf p5, p2
        mulf p0, p5
        subf p2, p4
        mulf p1, p2
        addf p0, p1
        addf p0, p4
        ldw  r3, [cell + 10]
        jmp  @kind
@right: ; Southwest, northeast, southeast.
        corner_height p2, 1
        subf p5, p2
        mulf p1, p5
        subf p2, p4
        mulf p0, p2
        addf p0, p1
        addf p0, p4
        ldw  r3, [cell + 6]
@kind:  mulf p0, #FOOT
        ; A triangle has the kind that two of its corners share, or else that of the first.
        ldw  r2, [cell + 2]
        ldw  r4, [cell + 14]
        and  r2, #15
        and  r3, #15
        and  r4, #15
        cmp  r3, r4
        jne  @done
        mov  r2, r3
@done:  popp p5
        popp p4
        ret

; How high the ground is somewhere. In: p0 = the longitude, p1 = the latitude.
; Out: p0 = meters above the sea, r2 = the kind of land. Changes p1 to p3.
ground_height:
        pushp p4
        pushp p5
        ext  p4, r0
        ext  p5, r2
        mov  r0, r1
        mov  r1, r3
        call load_cell
        itof p0, p4
        divf p0, #65536
        itof p1, p5
        divf p1, #65536
        call height_in_cell
        popp p5
        popp p4
        ret

; ---- Airports ----

; In: r0 = its number. Out: p0 = the airport's record. Changes p1.
airport_at:
        mov  r1, #AIRPORT_SIZE
        mul  p0, r0, r1
        ldp  p1, [ports]
        addp p0, p1
        addp p0, #PORT_LIST
        ret

; How far something is from the plane, on a flat map around it.
; In: p7 = a record that begins with its place. Out: p0 and p1 = meters to the east and north.
; Changes p2.
from_plane:
        ldp  p0, [p7 + 4]
        ldp  p1, [lat]
        subp p0, p1
        itof p1, p0
        mulf p1, #STEP_METERS
        ldp  p0, [p7]
        ldp  p2, [lon]
        subp p0, p2
        itof p0, p0
        ldp  p2, [east_meters]
        mulf p0, p2
        ret
