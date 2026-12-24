; Ships that can be bought or met, and what they carry when new.

HULL_DROPLET  = 1
HULL_DART     = 2
HULL_DUMPLING = 3
HULL_LADLE    = 4
HULL_CLEAVER  = 5
HULL_TUREEN   = 6

STAT_SHIELD   = 0                     ; the bytes of a hull; a ship in space has a copy
STAT_ARMOR    = 1
STAT_ACCEL    = 2                     ; thrust, in 1/2048 pixels per frame, each frame
STAT_TURN     = 3                     ; in 1/256 turns per frame
STAT_SPEED    = 4                     ; top speed, in 1/32 pixels per frame
STAT_RADIUS   = 5
STAT_LASER    = 6                     ; its weapon
STAT_MISSILES = 7                     ; how many it holds
STAT_REGEN    = 8                     ; frames to regain a point of shield
STATS         = 9
HULL_FUEL     = 9                     ; jumps in a full tank
HULL_BOUNTY   = 10                    ; tens of credits for destroying a Skimmer's
HULL_CARGO    = 11                    ; tons
HULL_SPACE    = 12                    ; for parts
HULL_PRICE    = 13                    ; in thousands of credits
HULL_SIZE     = 14
HULLS         = 6

hulls:
        .byte 60, 50, 45, 4, 51, 6, WEAPON_LASER, 4, 16, 4, 8, 10, 12, 4         ; Droplet
        .byte 45, 35, 64, 5, 64, 6, WEAPON_LASER, 2, 20, 3, 15, 6, 8, 9          ; Dart
        .byte 70, 90, 27, 3, 37, 7, WEAPON_LASER, 4, 18, 4, 20, 40, 16, 14       ; Dumpling
        .byte 90, 130, 22, 2, 34, 7, WEAPON_LASER, 6, 18, 5, 25, 90, 24, 45      ; Ladle
        .byte 110, 100, 48, 4, 51, 7, WEAPON_HEAVY, 8, 12, 4, 40, 20, 22, 70     ; Cleaver
        .byte 220, 240, 27, 2, 35, 12, WEAPON_HEAVY, 16, 8, 5, 120, 60, 40, 250  ; Tureen

hull_names: .word @droplet, @dart, @dumpling, @ladle, @cleaver, @tureen
@droplet:   .byte "Droplet", 0
@dart:      .byte "Dart", 0
@dumpling:  .byte "Dumpling", 0
@ladle:     .byte "Ladle", 0
@cleaver:   .byte "Cleaver", 0
@tureen:    .byte "Tureen", 0

; In: r0 = hull. Out: w0 = its row in `hulls`.
hull_row:
        mov  r1, #HULL_SIZE
        mul  w0, r0, r1
        addw w0, #hulls - HULL_SIZE
        ret

; In: r0 = hull. Out: w0 = its name.
hull_name:
        ext  w0, r0
        shlw w0, #1
        addw w0, #hull_names - 2
        ldw  w0, [w0]
        ret

; The picture of a hull. In: r0 = hull, r1 = number of the heading's picture.
; Out: r0 = the high byte of its address, whose low byte is 0; Z=1 for the large Tureen.
hull_image:
        cmp  r0, #HULL_TUREEN
        jeq  @tureen
        push r1
        mov  r1, #9
        mul  w0, r0, r1
        pop  r1
        add  r0, r1                   ; 256 bytes to an image
        add  r0, #(SHIP_IMAGES >> 8) - 9
        cmp  r0, #0
        ret
@tureen:
        mov  r0, r1
        shl  r0, #2                   ; 1,024 bytes to an image
        add  r0, #TUREEN_IMAGES >> 8
        cmp  r0, r0
        ret

; ---- Sides

SIDE_CIVIL    = 0                     ; the order of the colors in `livery_colors`
SIDE_ACCORD   = 1
SIDE_UNSET    = 2
SIDE_BLOOM    = 3
SIDE_SKIMMER  = 4
SIDE_PLAYER   = 5
SIDE_FLASH    = 6                     ; only a color

side_names: .word @civil, @accord, @unset, @bloom, @skimmer
@civil:     .byte "Independent", 0
@accord:    .byte "Aspic Accord", 0
@unset:     .byte "The Unset", 0
@bloom:     .byte "The Bloom", 0
@skimmer:   .byte "Skimmers", 0

; In: r0 = side. Out: w0 = its name.
side_name:
        ext  w0, r0
        shlw w0, #1
        addw w0, #side_names
        ldw  w0, [w0]
        ret

; ---- Weapons

WEAPON_LASER   = 0
WEAPON_HEAVY   = 1
WEAPON_MISSILE = 2

WEAPON_DAMAGE  = 0                    ; the bytes of a weapon
WEAPON_SPEED   = 1                    ; in 1/32 pixels per frame, up to 127
WEAPON_LIFE    = 2                    ; frames
WEAPON_RELOAD  = 3                    ; frames between shots
WEAPON_SIZE    = 4

weapons:
        .byte 8, 112, 30, 14
        .byte 15, 104, 36, 20
        .byte 45, 84, 130, 50

; In: r0 = weapon. Out: w0 = its row in `weapons`.
weapon_row:
        ext  w0, r0
        shlw w0, #2
        addw w0, #weapons
        ret

; ---- Parts, which take up space in a hull and change what it can do

PART_LASER    = 0
PART_SHIELD   = 1
PART_ARMOR    = 2
PART_THRUST   = 3
PART_GYRO     = 4
PART_POD      = 5
PART_TANK     = 6
PART_RACK     = 7
PART_SCANNER  = 8
PART_HIDDEN   = 9
PARTS         = 10

PART_SPACE    = 0
PART_PRICE    = 1                     ; in hundreds of credits
PART_MOST     = 2                     ; how many fit in one ship
PART_STAT     = 3                     ; which of `own` it changes
PART_ADDS     = 4                     ; and by how much
PART_STAT_2   = 5
PART_ADDS_2   = 6
PART_SIZE     = 7

parts:
        .byte 6, 60, 1, STAT_LASER, 1, OWN_NOTHING, 0       ; heavy laser
        .byte 4, 30, 4, STAT_SHIELD, 25, OWN_NOTHING, 0     ; shield gel
        .byte 4, 20, 4, STAT_ARMOR, 30, OWN_NOTHING, 0      ; armor plate
        .byte 5, 45, 2, STAT_ACCEL, 11, STAT_SPEED, 6       ; thrusters
        .byte 3, 25, 1, STAT_TURN, 1, OWN_NOTHING, 0        ; gyro
        .byte 3, 15, 8, OWN_CARGO, 8, OWN_NOTHING, 0        ; cargo pod
        .byte 3, 12, 2, OWN_FUEL, 32, OWN_NOTHING, 0        ; fuel tank
        .byte 3, 15, 4, STAT_MISSILES, 4, OWN_NOTHING, 0    ; missile rack
        .byte 2, 20, 1, OWN_SCANNER, 1, OWN_NOTHING, 0      ; scanner
        .byte 8, 40, 2, OWN_CARGO, 3, OWN_HIDDEN, 3         ; hidden hold

; In: r0 = part. Out: w0 = its row in `parts`.
part_row:
        mov  r1, #PART_SIZE
        mul  w0, r0, r1
        addw w0, #parts
        ret
