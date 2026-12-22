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
PILOT_KILLS   = 16                    ; 16 bits
PILOT_SEEN    = 18                    ; a bit for each system visited
PILOT_SIZE    = 20
SAVE_VERSION  = 1
FUEL_PER_JUMP = 32

        .var pilot, PILOT_SIZE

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
        movw w0, #1000
        stw  [pilot + PILOT_CREDITS], w0
        movw w0, #1
        stw  [pilot + PILOT_DAY], w0
        stw  [pilot + PILOT_SEEN], w0
        mov  r0, #HULL_DROPLET
        st   [pilot + PILOT_HULL], r0
        ret
SAVE_MARK     = $5347

save_pilot:
        save_write from=ram(pilot), count=PILOT_SIZE, to=save(0)
        ret

; Load the saved pilot. Out: Z=1 if there is one.
load_pilot:
        save_read from=save(0), count=PILOT_SIZE, to=ram(pilot)
        ldw  w0, [pilot + PILOT_MARK]
        cmpw w0, #SAVE_MARK
        jne  @done
        ld   r0, [pilot + PILOT_VERSION]
        cmp  r0, #SAVE_VERSION
@done:  ret

; A pilot with one life has lost it.
erase_pilot:
        fill_bytes 0, PILOT_SIZE, to=ram(pilot)
        jmp  save_pilot

; In: w0 = credits to add.
add_credits:
        ldw  w1, [pilot + PILOT_CREDITS]
        addw w1, w0
        stw  [pilot + PILOT_CREDITS], w1
        jgeu @done
        ldw  w1, [pilot + PILOT_CREDITS + 2]
        addw w1, #1
        stw  [pilot + PILOT_CREDITS + 2], w1
@done:  ret

; Fill the ship's tanks and racks.
refill:
        ld   r0, [pilot + PILOT_HULL]
        call hull_row
        ld   r2, [w0+HULL_FUEL]
        shl  r2, #5                   ; 32 to a jump
        st   [pilot + PILOT_FUEL], r2
        ld   r2, [w0+STAT_MISSILES]
        st   [pilot + PILOT_MISSILES], r2
        ret
