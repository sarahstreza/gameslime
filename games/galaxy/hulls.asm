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
HULL_SIZE     = 11

hulls:
        .byte 60, 50, 56, 4, 64, 6, WEAPON_LASER, 4, 16, 4, 8        ; Droplet
        .byte 45, 35, 80, 5, 80, 6, WEAPON_LASER, 2, 20, 3, 15       ; Dart
        .byte 70, 90, 34, 3, 46, 7, WEAPON_LASER, 4, 18, 4, 20       ; Dumpling
        .byte 90, 130, 28, 2, 42, 7, WEAPON_LASER, 6, 18, 5, 25      ; Ladle
        .byte 110, 100, 60, 4, 64, 7, WEAPON_HEAVY, 8, 12, 4, 40     ; Cleaver
        .byte 220, 240, 34, 2, 44, 12, WEAPON_HEAVY, 16, 8, 5, 120   ; Tureen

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
