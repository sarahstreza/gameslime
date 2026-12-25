; The planes. Each is a record with its model and the numbers that flight.asm needs, so that a new plane is
; mostly a new record. Distances are in meters from the center of gravity: right, up and ahead.

        .include "art.asm"

PLANE_MODEL    = 0
PLANE_NAME     = 4
PLANE_EYES     = 8
PLANE_JOINTS   = 20                   ; three numbers for each of its 8 parts
PLANE_NUMBERS  = PLANE_JOINTS + 96

        ; The numbers, one after the other.
P_MASS         = PLANE_NUMBERS        ; kilograms
P_ROLL_MASS    = PLANE_NUMBERS + 4    ; how hard it is to turn around each axis, in kg m2
P_PITCH_MASS   = PLANE_NUMBERS + 8
P_YAW_MASS     = PLANE_NUMBERS + 12
P_AREA         = PLANE_NUMBERS + 16   ; of the wing, in m2
P_SPAN         = PLANE_NUMBERS + 20
P_CHORD        = PLANE_NUMBERS + 24
P_LIFT         = PLANE_NUMBERS + 28   ; lift when the wing points along the air,
P_LIFT_ANGLE   = PLANE_NUMBERS + 32   ; for each radian,
P_LIFT_FLAPS   = PLANE_NUMBERS + 36   ; with all flaps out,
P_LIFT_TAIL    = PLANE_NUMBERS + 40   ; and that the elevator takes away
P_STALL        = PLANE_NUMBERS + 44   ; the angle at which the wing stalls, in radians
P_DRAG         = PLANE_NUMBERS + 48
P_DRAG_LIFT    = PLANE_NUMBERS + 52   ; times the lift twice
P_DRAG_FLAPS   = PLANE_NUMBERS + 56
P_SIDE         = PLANE_NUMBERS + 60   ; sideways, when the air comes from the side
P_SIDE_RUDDER  = PLANE_NUMBERS + 64
P_ROLL_SIDE    = PLANE_NUMBERS + 68   ; what rolls it: air from the side, rolling, yawing, and the surfaces
P_ROLL_ROLL    = PLANE_NUMBERS + 72
P_ROLL_YAW     = PLANE_NUMBERS + 76
P_ROLL_AILERON = PLANE_NUMBERS + 80
P_ROLL_RUDDER  = PLANE_NUMBERS + 84
P_PITCH        = PLANE_NUMBERS + 88   ; what lifts its nose
P_PITCH_ANGLE  = PLANE_NUMBERS + 92
P_PITCH_PITCH  = PLANE_NUMBERS + 96
P_PITCH_TAIL   = PLANE_NUMBERS + 100
P_YAW_SIDE     = PLANE_NUMBERS + 104  ; what turns its nose to the right
P_YAW_ROLL     = PLANE_NUMBERS + 108
P_YAW_YAW      = PLANE_NUMBERS + 112
P_YAW_AILERON  = PLANE_NUMBERS + 116
P_YAW_RUDDER   = PLANE_NUMBERS + 120
P_THRUST       = PLANE_NUMBERS + 124  ; standing still, in newtons
P_THRUST_ENDS  = PLANE_NUMBERS + 128  ; 1 / the square of the speed where the propeller pulls no more
P_WINDMILL     = PLANE_NUMBERS + 132  ; how much it brakes without power
P_FULL_TAIL    = PLANE_NUMBERS + 136  ; how far the surfaces move, in radians
P_FULL_AILERON = PLANE_NUMBERS + 140
P_FULL_RUDDER  = PLANE_NUMBERS + 144
P_FIRM         = PLANE_NUMBERS + 148  ; the speed above which the stick moves the elevator less
P_APPROACH     = PLANE_NUMBERS + 152  ; and where to start a landing: speed, power and flaps
P_APPROACH_PWR = PLANE_NUMBERS + 156
P_APPROACH_FLP = PLANE_NUMBERS + 160
P_APPROACH_UP  = PLANE_NUMBERS + 164  ; how far up its nose is then, in radians
P_TRIM         = PLANE_NUMBERS + 168  ; the trim for a climb and for a landing
P_LEGS         = PLANE_NUMBERS + 172  ; what may touch the ground: LEGS records
P_CORNERS      = PLANE_NUMBERS + 176  ; and what may not: CORNERS of three numbers and a text

LEG_PLACE  = 0
LEG_SPRING = 12                       ; newtons for each meter
LEG_DAMPER = 16
LEG_BRAKE  = 20                       ; 1 if it has a brake
LEG_STEER  = 24                       ; 1 if it turns with the rudder
LEG_SIZE   = 28
LEGS       = 4

TIP_PLACE = 0
TIP_TEXT  = 12
TIP_SIZE  = 16
TIPS      = 4

; The Sessile 172: four seats, a high wing, and patience with whoever learns to fly in it.
; Its numbers are those of the plane that it is not, as Jan Roskam's books give them.
sessile_172:
        .long sessile, sessile_name
        .float -0.28, 0.62, 0.1       ; the eyes
        .float 0.0, 0.0, 0.0          ; hull
        .float 0.0, 0.98, -0.95       ; flaps
        .float 0.0, 0.98, -0.95
        .float 0.0, 0.98, -0.95       ; ailerons
        .float 0.0, 0.98, -0.95
        .float 0.0, 0.2, -5.2         ; elevator
        .float 0.0, 0.2, -5.25        ; rudder
        .float 0.0, 0.0, 2.02         ; propeller
        .float 1043.0, 1285.0, 1825.0, 2667.0
        .float 16.2, 11.0, 1.49
        .float 0.31, 5.143, 0.55, 0.43, 0.235
        .float 0.031, 0.054, 0.055
        .float -0.31, -0.187
        .float -0.089, -0.47, 0.096, 0.178, -0.0147
        .float -0.015, -0.89, -12.4, 1.28
        .float 0.065, -0.03, -0.099, -0.053, 0.0657
        .float 2300.0, 0.0001027, 0.1
        .float 0.28, 0.3, 0.3, 42.0
        .float 34.0, 0.3, 0.3333, 0.025, 0.23
        .long sessile_legs, sessile_tips
sessile_legs:
        .float 0.0, -1.38, 1.28, 32000.0, 4200.0, 0.0, 1.0
        .float -1.22, -1.38, -0.27, 42000.0, 5000.0, 1.0, 0.0
        .float 1.22, -1.38, -0.27, 42000.0, 5000.0, 1.0, 0.0
        .float 0.0, -0.35, -5.0, 30000.0, 3000.0, 0.0, 0.0 ; the tail, which can scrape
sessile_tips:
        .float -5.4, 0.95, -0.3
        .long tip_wing
        .float 5.4, 0.95, -0.3
        .long tip_wing
        .float 0.0, -0.75, 1.9
        .long tip_nose
        .float 0.0, 1.4, -5.2
        .long tip_over
sessile_name: .byte "SESSILE 172", 0
tip_wing: .byte "A WING HIT THE GROUND", 0
tip_nose: .byte "THE NOSE HIT THE GROUND", 0
tip_over: .byte "IT ROLLED OVER", 0
