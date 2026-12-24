; The player's pilot: everything that is saved.

PILOT_MARK    = 0                     ; "GS" shows that the save is ours
PILOT_VERSION = 2
PILOT_ONCE    = 3                     ; 1 for a pilot with one life
PILOT_CREDITS = 4                     ; 32 bits
PILOT_DAY     = 8                     ; 16 bits
PILOT_SYSTEM  = 10
PILOT_PLACE   = 11                    ; where they last landed
PILOT_HULL    = 12
PILOT_FUEL    = 13                    ; in 1/32 jumps
PILOT_MISSILES = 14
PILOT_ARMOR   = 15
PILOT_KILLS   = 16                    ; 16 bits
PILOT_SEEN    = 18                    ; a bit for each system visited
PILOT_CARGO   = 20                    ; tons of each good
PILOT_OLD_PARTS = 26                  ; 9 parts, in versions before 3
PILOT_NEWS_DAYS = 35                  ; for how many more days there is news, or 0
PILOT_NEWS_SYSTEM = 36
PILOT_NEWS_GOOD = 37
PILOT_NEWS_UP = 38                    ; 1 if the good is dear, 0 if it is cheap
PILOT_MARKET  = 40                    ; for each system, how far each good is from its usual price
MARKET_SIZE   = SYSTEMS * GOODS
PILOT_PARTS   = PILOT_MARKET + MARKET_SIZE ; how many of each part, with room for 16 parts
PILOT_STANDING = PILOT_PARTS + 16     ; what each side thinks, with room for 6 sides
PILOT_JOBS    = PILOT_STANDING + 6    ; the jobs they have taken
PILOT_FINISHED = PILOT_JOBS + JOBS_MOST * HELD_SIZE ; the key of every job ever done, then zeros
FINISHED_MOST = 128
PILOT_SIZE    = PILOT_FINISHED + FINISHED_MOST * 2
SAVE_VERSION  = 3
SIZE_1        = 20                    ; version 1 ended before the cargo
SIZE_2        = PILOT_PARTS           ; and version 2 before this

; A job that the pilot has taken. What the quest file says about it is found by its key.
HELD_KEY      = 0                     ; 16 bits
HELD_STATE    = 2
HELD_PLACE    = 3                     ; where it goes, or where an escort starts
HELD_PAY      = 4                     ; 16 bits
HELD_TONS     = 6                     ; in the hold now
HELD_KIND     = 7
HELD_SIZE     = 8
JOBS_MOST     = 3

STATE_NONE    = 0
STATE_GOING   = 1
STATE_DONE    = 2                     ; the client has yet to hear of it, at the next landing
STATE_FAILED  = 3
FUEL_PER_JUMP = 32
FIRST_CREDITS = 1000

        .var pilot, PILOT_SIZE

; What the pilot's ship can do with its parts: first the stats of its hull, then these.
OWN_FUEL      = STATS                 ; a full tank, in 1/32 jumps
OWN_CARGO     = STATS + 1             ; tons
OWN_SPACE     = STATS + 2             ; left for parts
OWN_SCANNER   = STATS + 3             ; 1 if it has one
OWN_HIDDEN    = STATS + 4             ; tons that customs may miss
OWN_NOTHING   = STATS + 5             ; for parts that change only one thing
OWN_SIZE      = STATS + 6
        .var own, OWN_SIZE

; Start a new pilot in work RAM. In: r0 = 1 for one life.
new_pilot:
        push r0
        fill_bytes 0, PILOT_SIZE, to=ram(pilot)
        movw w0, #SAVE_MARK
        stw  [pilot + PILOT_MARK], w0
        mov  r0, #SAVE_VERSION
        st   [pilot + PILOT_VERSION], r0
        pop  r0
        st   [pilot + PILOT_ONCE], r0
        movw w0, #FIRST_CREDITS
        stw  [pilot + PILOT_CREDITS], w0
        movw w0, #1
        stw  [pilot + PILOT_DAY], w0
        stw  [pilot + PILOT_SEEN], w0
        mov  r0, #HULL_DROPLET
        st   [pilot + PILOT_HULL], r0
        movw w1, #pilot + PILOT_MARKET ; no two galaxies start with the same prices
@price: ld   r0, [RANDOM]
        sar  r0, #2
        st   [w1], r0
        addw w1, #1
        cmpw w1, #pilot + PILOT_MARKET + MARKET_SIZE
        jne  @price
        mov  r0, #SKIMMERS_START
        st   [pilot + PILOT_STANDING + SIDE_SKIMMER], r0
        mov  r0, #0
        st   [seats_filled], r0
        call work_out_ship
        jmp  refill
SAVE_MARK     = $5347

save_pilot:
        save_write from=ram(pilot), count=PILOT_SIZE, to=save(0)
        ret

; Load the saved pilot. Out: Z=1 if there is one.
load_pilot:
        mov  r0, #0
        st   [seats_filled], r0
        save_read from=save(0), count=PILOT_SIZE, to=ram(pilot)
        ldw  w0, [pilot + PILOT_MARK]
        cmpw w0, #SAVE_MARK
        jne  @done
        ld   r0, [pilot + PILOT_VERSION]
        cmp  r0, #SAVE_VERSION
        jeq  @ready
        cmp  r0, #2
        jeq  @second
        cmp  r0, #1
        jne  @done
        fill_bytes 0, SIZE_2 - SIZE_1, to=ram(pilot + SIZE_1) ; from before there was trade
        call @second
        ld   r0, [own + STAT_ARMOR]
        st   [pilot + PILOT_ARMOR], r0
        cmp  r0, r0
        ret
@second:                              ; from before there were jobs
        fill_bytes 0, PILOT_SIZE - SIZE_2, to=ram(pilot + SIZE_2)
        movw w0, #pilot + PILOT_OLD_PARTS
        movw w1, #pilot + PILOT_PARTS
@part:  ld   r4, [w0]
        st   [w1], r4
        addw w0, #1
        addw w1, #1
        cmpw w0, #pilot + PILOT_OLD_PARTS + 9
        jne  @part
        mov  r0, #SKIMMERS_START
        st   [pilot + PILOT_STANDING + SIDE_SKIMMER], r0
        mov  r0, #SAVE_VERSION
        st   [pilot + PILOT_VERSION], r0
@ready: callf forget_lost_jobs
        call work_out_ship
        cmp  r0, r0                   ; Z=1
@done:  ret

; A pilot with one life has lost it.
erase_pilot:
        fill_bytes 0, PILOT_SIZE, to=ram(pilot)
        jmp  save_pilot

; ---- Money. Sums that may not fit in 16 bits go through `cost`.

        .var cost, 4

; Multiply. In: w0, r2. Out: [cost] = w0 x r2.
times:
        pushw w2
        mov  r4, r1
        mov  r5, r2
        mul  w0, r0, r5
        mul  w1, r4, r5
        st   [cost], r0
        add  r2, r1
        adc  r3, #0
        st   [cost + 1], r2
        st   [cost + 2], r3
        mov  r0, #0
        st   [cost + 3], r0
        popw w2
        ret

; In: w0 = credits to add.
add_credits:
        stw  [cost], w0
        movw w0, #0
        stw  [cost + 2], w0
; Continue into earn_cost.

; Add `cost` to the pilot's credits.
earn_cost:
        pushw w2
        ldw  w0, [pilot + PILOT_CREDITS]
        ldw  w1, [cost]
        addw w0, w1
        stw  [pilot + PILOT_CREDITS], w0
        ldw  w2, [pilot + PILOT_CREDITS + 2] ; loads and stores have kept the carry
        ldw  w1, [cost + 2]
        adc  r4, r2
        adc  r5, r3
        stw  [pilot + PILOT_CREDITS + 2], w2
        popw w2
        ret

; Take 16 bits of credits from the pilot. In: w0. Out: as for pay_cost.
pay:
        stw  [cost], w0
        movw w0, #0
        stw  [cost + 2], w0
; Continue into pay_cost.

; Take `cost` from the pilot's credits. Out: C=1 if they do not have enough, and keep it all.
pay_cost:
        pushw w2
        ldw  w0, [pilot + PILOT_CREDITS]
        ldw  w1, [cost]
        subw w0, w1
        ldw  w2, [pilot + PILOT_CREDITS + 2]
        ldw  w1, [cost + 2]
        sbc  r4, r2
        sbc  r5, r3
        jltu @poor
        stw  [pilot + PILOT_CREDITS], w0
        stw  [pilot + PILOT_CREDITS + 2], w2
@poor:  popw w2
        ret

; ---- The pilot's ship

; Work out `own` from the hull and its parts.
work_out_ship:
        pushw w2
        pushw w3
        ld   r0, [pilot + PILOT_HULL]
        call hull_row
        movw w2, w0
        movw w3, #own
        mov  r2, #STATS
@copy:  ld   r0, [w2]
        st   [w3], r0
        addw w2, #1
        addw w3, #1
        sub  r2, #1
        jne  @copy
        ldw  w1, [w2]                 ; HULL_FUEL and HULL_BOUNTY
        shl  r2, #5                   ; 32 to a jump
        st   [own + OWN_FUEL], r2
        ld   r0, [w2+HULL_CARGO - STATS]
        st   [own + OWN_CARGO], r0
        ld   r0, [w2+HULL_SPACE - STATS]
        st   [own + OWN_SPACE], r0
        mov  r0, #0
        st   [own + OWN_SCANNER], r0
        st   [own + OWN_HIDDEN], r0

        movw w2, #parts
        movw w3, #pilot + PILOT_PARTS
@part:  ld   r0, [w3]
@each:  test r0, r0
        jeq  @next
        push r0
        ld   r0, [own + OWN_SPACE]
        ld   r1, [w2+PART_SPACE]
        sub  r0, r1
        st   [own + OWN_SPACE], r0
        ld   r0, [w2+PART_STAT]
        ld   r2, [w2+PART_ADDS]
        call @add
        ld   r0, [w2+PART_STAT_2]
        ld   r2, [w2+PART_ADDS_2]
        call @add
        pop  r0
        sub  r0, #1
        jmp  @each
@next:  addw w2, #PART_SIZE
        addw w3, #1
        cmpw w2, #parts + PARTS * PART_SIZE
        jne  @part
        popw w3
        popw w2
        ret
@add:   ext  w0, r0                   ; add r2 to one of `own`, up to 255
        addw w0, #own
        ld   r3, [w0]
        add  r3, r2
        jgeu @fits
        mov  r3, #255
@fits:  st   [w0], r3
        ret

; Fill the ship's tanks and racks, and mend it.
refill:
        ld   r0, [own + OWN_FUEL]
        st   [pilot + PILOT_FUEL], r0
        ld   r0, [own + STAT_MISSILES]
        st   [pilot + PILOT_MISSILES], r0
        ld   r0, [own + STAT_ARMOR]
        st   [pilot + PILOT_ARMOR], r0
        ret

; Out: r0 = tons in the hold, with what jobs have put there.
cargo_total:
        call job_tons
        movw w1, #pilot + PILOT_CARGO
        push r4
@next:  ld   r4, [w1]
        add  r0, r4
        addw w1, #1
        cmpw w1, #pilot + PILOT_CARGO + GOODS
        jne  @next
        pop  r4
        ret

; Out: r0 = tons in the hold that belong to jobs.
job_tons:
        ld   r0, [pilot + PILOT_JOBS + HELD_TONS]
        ld   r1, [pilot + PILOT_JOBS + HELD_SIZE + HELD_TONS]
        add  r0, r1
        ld   r1, [pilot + PILOT_JOBS + HELD_SIZE * 2 + HELD_TONS]
        add  r0, r1
        ret
