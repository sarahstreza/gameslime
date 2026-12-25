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
TILE_SIDE   = 32                      ; cells along each side of a tile
TILE_ROW    = (TILE_SIDE + 1) * 2     ; bytes from one row of its samples to the next

LAND_LEVEL  = 8                       ; its cells are 2^level of the smallest
LAND_ACROSS = 10
LAND_DOWN   = 12
LAND_COLUMN = 16
LAND_ROW    = 20
LAND_TILES  = 24                      ; where each tile is, or 0 if it is all sea

PORT_COUNT     = 6
PORT_LANDMARKS = 8
PORT_KNOWN     = 10                   ; how many well-known airports there are
PORT_FAR       = 12                   ; where the landmarks are
PORT_SQUARES   = 16                   ; how many airports are before each square of the map
PORT_NUMBERS   = 20                   ; the numbers of the well-known ones
PORT_LIST      = 24

AIRPORT_LON     = 0
AIRPORT_LAT     = 4
AIRPORT_FEET    = 8
AIRPORT_CLASS   = 10                  ; 0 to 2
AIRPORT_NORTH   = 12                  ; magnetic north, as an angle to the east of true north
AIRPORT_STRIPS  = 14                  ; how many runways
AIRPORT_STRIP   = 16                  ; and where they are
AIRPORT_THING   = 20
AIRPORT_THINGS  = 24
AIRPORT_PARK_AHEAD = 26               ; where one parks: meters ahead of the middle of its first runway,
AIRPORT_PARK_ASIDE = 94               ; and to the right of it
AIRPORT_CODE    = 28
AIRPORT_NAME    = 34
AIRPORT_RADIO   = 64                  ; how one talks there: the bits below
AIRPORT_TUNES   = 66                  ; five frequencies, in steps of 5 kHz
AIRPORT_RADAR   = 76                  ; the name of its approach control
AIRPORT_CALL    = 80                  ; and its own on the radio
AIRPORT_SIZE    = 96
HAS_TOWER       = 1
AMERICAN        = 2
IN_INCHES       = 4

STRIP_LON     = 0
STRIP_LAT     = 4
STRIP_LONG    = 8                     ; half its length in meters
STRIP_WIDE    = 12                    ; half its width
STRIP_HEADING = 16                    ; of who starts or lands at its first name, from true north
STRIP_BEAM    = 18                    ; the frequency of its landing beams in steps of 10 kHz, or 0
STRIP_NAMES   = 20                    ; two, of 4 bytes
STRIP_SIZE    = 32

THING_LON     = 0
THING_LAT     = 4
THING_KIND    = 8
THING_HEADING = 10
THING_SCALE   = 12
THING_SIZE    = 24

MOST_PACKS = 80
MOST_CLOSE = 24
        .var land_packs, (MOST_PACKS + 1) * 4 ; those with fine land. The first one that has a place wins
        .var world_pack, 4            ; what is everywhere else
        .var close_packs, (MOST_CLOSE + 1) * 4 ; those that one may see from here, and then a 0
        .var close_cell, 4            ; where that was, in tiles
        .var ports, 4                 ; the pack of airports
        .var beacons, 4               ; and that of the beacons

        .include "world_packs.asm"

load_packs:
        copy_bytes fine_packs, land_packs, FINE_PACKS * 4
        ldp  p0, [coarse_pack]
        stp  [world_pack], p0
        movp p0, #airport_pack
        stp  [ports], p0
        movp p0, #beacon_pack
        stp  [beacons], p0
        movp p0, #$7FFF7FFF            ; nowhere
        stp  [close_cell], p0
        ret

; Which packs have land that can be seen from here? The answer is the same until the plane is in another
; tile. Changes everything.
find_packs:
        mov  r0, #CLOSE_COLUMNS
        stw  [close_columns], r0
        mov  r0, #CLOSE_ROWS
        stw  [close_rows], r0
        ldw  r8, [lon + 2]
        ldw  r9, [lat + 2]
        jmp  look_for_packs
; The same for the map, which can show a part of the Earth of any size.
find_map_packs:
        ldw  r1, [map_zoom]
        mov  r0, #7
        shl  r0, r1
        stw  [close_columns], r0
        stw  [close_rows], r0
        movp p0, #$7FFF7FFF
        stp  [close_cell], p0
        ldw  r8, [map_lon + 2]
        ldw  r9, [map_lat + 2]
look_for_packs:
        sar  r8, #5
        sar  r9, #5
        ldp  p0, [close_cell]
        cmpp p0, p4
        jeq  @done
        stp  [close_cell], p4
        movp p6, #land_packs
        movp p7, #close_packs
@next:  ldp  p5, [p6]
        cmpp p5, #0
        jeq  @end
        addp p6, #4
        ; From its edges to here, in tiles. Columns are narrow in the north, so there are more of them.
        ldw  r0, [p5 + LAND_COLUMN]
        sub  r0, r8
        shl  r0, #5                   ; around the world
        sar  r0, #5
        ldw  r2, [close_columns]
        cmp  r0, r2
        jgts @next
        ldw  r1, [p5 + LAND_ACROSS]
        add  r0, r1
        neg  r2
        cmp  r0, r2
        jlts @next
        ldw  r0, [p5 + LAND_ROW]
        sub  r0, r9
        ldw  r2, [close_rows]
        cmp  r0, r2
        jgts @next
        ldw  r1, [p5 + LAND_DOWN]
        add  r0, r1
        neg  r2
        cmp  r0, r2
        jlts @next
        stp  [p7], p5
        addp p7, #4
        cmpp p7, #close_packs + MOST_CLOSE * 4
        jne  @next
@end:   movp p0, #0
        stp  [p7], p0
@done:  ret
CLOSE_COLUMNS = 22
CLOSE_ROWS    = 11
        .var close_columns, 2
        .var close_rows, 2

; The tile of a pack that a cell is in.
; In: p6 = the pack, r8 and r9 = the column and the row of the cell.
; Out: r2 = 0 if the pack ends before there, or 1 and p0 = the address of the tile, or 0 for sea.
; Changes p2 and p3.
find_tile:
        ldw  r6, [p6 + LAND_LEVEL]
        add  r6, #5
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

; How far into a tile the sample of a cell is, in bytes.
; In: r8 and r9 = the cell, r2 = the level of the pack. Out: p2. Changes r3.
place_in_tile:
        mov  r3, r9
        sar  r3, r2
        and  r3, #TILE_SIDE - 1
        mov  r4, #TILE_SIDE + 1
        mul  p2, r3, r4
        mov  r3, r8
        sar  r3, r2
        and  r3, #TILE_SIDE - 1
        add  r4, r3
        shl  r4, #1
        ret

; ---- Airports ----

; Every airport in the squares of the map that are less than some way from a place. A square is 1/128 of the
; way around the Earth, about 312 km.
; In: p0 = the longitude, p1 = the latitude, p2 = meters, p3 = the routine for each: it gets the airport's
; record in p7, and may change everything. Changes everything.
visit_airports:
        stp  [visitor], p3
        movp p4, p0
        movp p5, p1
        divf p2, #STEP_METERS
        ftoi p6, p2                   ; how far that is to the north and south
        cos  p0, r11
        limit p0, 0.05, 1.0
        divf p2, p0
        limit p2, 0.0, 2000000000.0
        ftoi p7, p2                   ; and to the east and west
        movp p0, p4
        subp p0, p7
        shr  r1, #9
        stw  [visit_first], r1
        addp p4, p7
        shr  r9, #9
        stw  [visit_last], r9
        addp p5, #$40000000
        movp p0, p5
        subp p0, p6
        jges @south
        movp p0, #0
@south: shr  r1, #9
        stw  [visit_row], r1
        addp p5, p6
        shr  r11, #9
        cmp  r11, #63
        jleu @north
        mov  r11, #63
@north: stw  [visit_top], r11
@row:   ldw  r8, [visit_first]
@square:
        push r8
        ldw  r0, [visit_row]
        shl  r0, #7
        or   r0, r8
        ext  p0, r0
        shlp p0, #1
        ldp  p6, [ports]
        addp p0, p6
        ldp  p1, [p6 + PORT_SQUARES]
        addp p0, p1
        ldw  r9, [p0 + 2]             ; after its last one
        ldw  r0, [p0]                 ; its first one
        sub  r9, r0
        jeq  @none
        call airport_at
        movp p7, p0
@next:  push r9
        pushp p7
        ldp  p0, [visitor]
        call p0
        popp p7
        pop  r9
        addp p7, #AIRPORT_SIZE
        sub  r9, #1
        jne  @next
@none:  pop  r8
        ldw  r0, [visit_last]
        cmp  r8, r0
        jeq  @above
        add  r8, #1
        and  r8, #127
        jmp  @square
@above: ldw  r0, [visit_row]
        ldw  r1, [visit_top]
        cmp  r0, r1
        jgeu @done
        add  r0, #1
        stw  [visit_row], r0
        jmp  @row
@done:  ret
        .var visitor, 4
        .var visit_first, 2           ; the columns
        .var visit_last, 2
        .var visit_row, 2
        .var visit_top, 2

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
