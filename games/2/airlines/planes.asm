; The planes. Each is a record with its model and the numbers that flight.asm needs, so that a new plane is
; mostly a new record. Distances are in meters from the center of gravity: right, up and ahead.

        .include "art.asm"
        .include "joints.asm"

PLANE_MODEL    = 0
PLANE_NAME     = 4
PLANE_EYES     = 8
PLANE_JOINTS   = 20                   ; where its parts hang: JOINTS records of four numbers
PLANE_NUMBERS  = 24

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
P_FLAGS        = PLANE_NUMBERS + 180  ; what kind it is, as below
P_REACH        = PLANE_NUMBERS + 184  ; no part of it is farther from its middle than this
P_CAMERA       = PLANE_NUMBERS + 188  ; how far away the camera outside is
P_SHADOW       = PLANE_NUMBERS + 192  ; how much larger its shadow is than that of the Sessile
P_SPOOL        = PLANE_NUMBERS + 196  ; how much of the way to its new power the engine goes in a step
P_TORQUE       = PLANE_NUMBERS + 200  ; how hard its propeller pulls the nose to the left
P_DRAG_WHEELS  = PLANE_NUMBERS + 204  ; more drag with the wheels out,
P_DRAG_BRAKES  = PLANE_NUMBERS + 208  ; and with the air brakes
P_FASTEST      = PLANE_NUMBERS + 212  ; the speed from which the air gets much harder
P_CALM_PITCH   = PLANE_NUMBERS + 216  ; how much the plane's help works against each spin
P_CALM_ROLL    = PLANE_NUMBERS + 220
P_ROTATE       = PLANE_NUMBERS + 224  ; knots for pulling back at the takeoff,
P_CLIMB        = PLANE_NUMBERS + 228  ; for the climb,
P_LAND         = PLANE_NUMBERS + 232  ; and before a landing
P_NEEDS        = PLANE_NUMBERS + 236  ; meters of runway that it likes to have
P_PATTERN      = PLANE_NUMBERS + 240  ; how much larger it flies around an airport than the Sessile
P_CALL         = PLANE_NUMBERS + 244  ; what it is called on the radio, and what for short
P_CALL_SHORT   = PLANE_NUMBERS + 248
P_VOICE        = PLANE_NUMBERS + 252  ; the instrument of its engine

FLAG_JET    = 1                       ; it has jets, and air brakes. A propeller has neither
FLAG_WHEELS = 2                       ; its wheels go up
FLAG_GLASS  = 4                       ; it has screens and no dials
JOINTS      = 10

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

; What the menu shows, one after the other.
planes: .long sessile_172, beachcomber_55, learnt_45, boring_737_jet, boring_747_jet
PLANES = 5

; The Sessile 172: four seats, a high wing, and patience with whoever learns to fly in it.
; Its numbers are those of the plane that it is not, as Jan Roskam's books give them.
sessile_172:
        .long sessile, sessile_name
        .float -0.28, 0.62, 0.1       ; the eyes
        .long sessile_joints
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
        .long 0
        .float 5.7, 15.0, 1.0, 0.03, 320.0, 0.0, 0.0, 1000.0, 1.8, 0.5
        .float 55.0, 75.0, 65.0, 1000.0, 1.0
        .long sessile_call, sessile_short, engine_voice
sessile_joints:
        .float 0.0, 0.0, 0.0, 0.0     ; hull
        .float 0.0, 0.98, -0.95, 0.0  ; flaps
        .float 0.0, 0.98, -0.95, 0.0
        .float 0.0, 0.98, -0.95, 0.0  ; ailerons
        .float 0.0, 0.98, -0.95, 0.0
        .float 0.0, 0.2, -5.2, 0.0    ; elevator
        .float 0.0, 0.2, -5.25, 0.0   ; rudder
        .float 0.0, 0.0, 2.02, 0.0    ; propeller
        .float 0.0, 0.0, 0.0, 0.0     ; it has no second one,
        .float 0.0, 0.0, 0.0, 0.0     ; and its wheels stay where they are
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
sessile_name:  .byte "SESSILE 172", 0
sessile_call:  .byte "SESSILE 405GS", 0
sessile_short: .byte "SESSILE 5GS", 0

; The Beachcomber 55: six seats, two engines, and wheels that go up. It is twice as fast.
beachcomber_55:
        .long beachcomber, beachcomber_name
        .float -0.26, 0.62, 0.3
        .long beachcomber_joints
        .float 2300.0, 5600.0, 5200.0, 9800.0
        .float 18.5, 11.5, 1.65
        .float 0.26, 5.3, 0.45, 0.45, 0.225
        .float 0.027, 0.056, 0.06
        .float -0.4, -0.2
        .float -0.08, -0.5, 0.1, 0.17, -0.014
        .float -0.01, -0.95, -14.0, 1.35
        .float 0.08, -0.03, -0.13, -0.03, 0.075
        .float 7600.0, 0.000056, 0.2
        .float 0.3, 0.3, 0.32, 62.0
        .float 50.4, 0.42, 0.6667, 0.0, 0.1
        .long beachcomber_legs, beachcomber_tips
        .long FLAG_WHEELS
        .float 6.0, 17.0, 1.05, 0.03, 500.0, 0.018, 0.0, 1000.0, 1.8, 0.5
        .float 80.0, 110.0, 98.0, 1100.0, 1.2
        .long beachcomber_call, beachcomber_short, twin_voice
beachcomber_legs:
        .float 0.0, -1.45, 2.4, 45000.0, 7000.0, 0.0, 1.0
        .float -1.6, -1.45, -0.3, 85000.0, 11000.0, 1.0, 0.0
        .float 1.6, -1.45, -0.3, 85000.0, 11000.0, 1.0, 0.0
        .float 0.0, -0.15, -5.0, 50000.0, 6000.0, 0.0, 0.0
beachcomber_tips:
        .float -5.7, -0.05, -0.1
        .long tip_wing
        .float 5.7, -0.05, -0.1
        .long tip_wing
        .float 0.0, -0.7, 1.8
        .long tip_nose
        .float 0.0, 1.7, -4.8
        .long tip_over
beachcomber_name:  .byte "BEACHCOMBER 55, TWO ENGINES", 0
beachcomber_call:  .byte "BEACHCOMBER 7SL", 0
beachcomber_short: .byte "BEACHCOMBER 7SL", 0

; The Learnt 45: a small jet for people whose time costs more than its fuel.
learnt_45:
        .long learnt, learnt_name
        .float -0.35, 0.72, 5.6
        .long learnt_joints
        .float 8600.0, 36000.0, 62000.0, 92000.0
        .float 29.0, 14.6, 2.1
        .float 0.15, 5.3, 0.6, 0.4, 0.235
        .float 0.023, 0.056, 0.075
        .float -0.6, -0.2
        .float -0.1, -0.45, 0.12, 0.13, -0.012
        .float -0.01, -1.0, -17.0, 1.3
        .float 0.11, -0.03, -0.18, -0.012, 0.085
        .float 31000.0, 0.00000625, 0.02
        .float 0.32, 0.3, 0.32, 80.0
        .float 65.3, 0.32, 1.0, 0.03, 0.1
        .long learnt_legs, learnt_tips
        .long FLAG_JET | FLAG_WHEELS | FLAG_GLASS
        .float 9.6, 26.0, 1.45, 0.012, 0.0, 0.018, 0.06, 226.0, 2.6, 0.5
        .float 125.0, 180.0, 127.0, 1700.0, 1.6
        .long learnt_call, learnt_short, jet_voice
learnt_legs:
        .float 0.0, -1.55, 6.0, 90000.0, 20000.0, 0.0, 1.0
        .float -1.35, -1.55, -0.3, 330000.0, 42000.0, 1.0, 0.0
        .float 1.35, -1.55, -0.3, 330000.0, 42000.0, 1.0, 0.0
        .float 0.0, 0.2, -8.2, 150000.0, 20000.0, 0.0, 0.0
learnt_tips:
        .float -7.3, 0.0, -1.6
        .long tip_wing
        .float 7.3, 0.0, -1.6
        .long tip_wing
        .float 0.0, -0.8, 4.0
        .long tip_nose
        .float 0.0, 2.5, -9.0
        .long tip_over
learnt_name:  .byte "LEARNT 45, A SMALL JET", 0
learnt_call:  .byte "LEARNT 45GS", 0
learnt_short: .byte "LEARNT 5GS", 0

; The Boring 737: the bus of the sky.
boring_737_jet:
        .long boring_737, boring_737_name
        .float -0.5, 1.15, 13.0
        .long boring_737_joints
        .float 60000.0, 1400000.0, 3000000.0, 4300000.0
        .float 125.0, 34.3, 4.0
        .float 0.15, 5.4, 0.9, 0.36, 0.24
        .float 0.021, 0.044, 0.085
        .float -0.8, -0.22
        .float -0.12, -0.45, 0.13, 0.12, -0.01
        .float -0.01, -1.15, -20.0, 1.35
        .float 0.13, -0.05, -0.25, -0.006, 0.1
        .float 230000.0, 0.00000567, 0.1
        .float 0.34, 0.32, 0.32, 85.0
        .float 71.0, 0.27, 1.0, 0.03, 0.1
        .long boring_737_legs, boring_737_tips
        .long FLAG_JET | FLAG_WHEELS | FLAG_GLASS
        .float 20.0, 46.0, 3.3, 0.009, 0.0, 0.02, 0.06, 230.0, 6.0, 0.6
        .float 140.0, 210.0, 138.0, 2300.0, 1.8
        .long boring_737_call, boring_737_call, jet_voice
boring_737_legs:
        .float 0.0, -3.4, 12.0, 400000.0, 90000.0, 0.0, 1.0
        .float -2.8, -3.4, -0.5, 1700000.0, 260000.0, 1.0, 0.0
        .float 2.8, -3.4, -0.5, 1700000.0, 260000.0, 1.0, 0.0
        .float 0.0, -0.4, -16.0, 900000.0, 150000.0, 0.0, 0.0
boring_737_tips:
        .float -17.0, 0.6, -6.0
        .long tip_wing
        .float 17.0, 0.6, -6.0
        .long tip_wing
        .float 0.0, -2.2, 8.0
        .long tip_nose
        .float 0.0, 8.2, -18.0
        .long tip_over
boring_737_name: .byte "BORING 737, AN AIRLINER", 0
boring_737_call: .byte "SLIMELINE 737", 0

; The Boring 747: four engines, two floors, and 265 tons. It does nothing quickly.
boring_747_jet:
        .long boring_747, boring_747_name
        .float -0.6, 3.9, 27.5
        .long boring_747_joints
        .float 265000.0, 24700000.0, 44900000.0, 67400000.0
        .float 525.0, 64.4, 8.3
        .float 0.18, 5.5, 0.85, 0.34, 0.24
        .float 0.021, 0.047, 0.085
        .float -0.96, -0.2
        .float -0.14, -0.45, 0.12, 0.11, -0.008
        .float -0.01, -1.2, -21.0, 1.34
        .float 0.15, -0.06, -0.3, -0.004, 0.11
        .float 1000000.0, 0.0000054, 0.4
        .float 0.36, 0.34, 0.32, 90.0
        .float 77.0, 0.28, 1.0, 0.03, 0.1
        .long boring_747_legs, boring_747_tips
        .long FLAG_JET | FLAG_WHEELS | FLAG_GLASS
        .float 37.0, 82.0, 6.1, 0.007, 0.0, 0.02, 0.06, 240.0, 8.0, 0.8
        .float 145.0, 230.0, 150.0, 3000.0, 2.0
        .long boring_747_call, boring_747_call, jet_voice
boring_747_legs:
        .float 0.0, -5.2, 23.5, 1500000.0, 380000.0, 0.0, 1.0
        .float -4.0, -5.2, -1.0, 7000000.0, 1150000.0, 1.0, 0.0
        .float 4.0, -5.2, -1.0, 7000000.0, 1150000.0, 1.0, 0.0
        .float 0.0, 0.2, -31.0, 4000000.0, 700000.0, 0.0, 0.0
boring_747_tips:
        .float -31.5, 1.6, -15.0
        .long tip_wing
        .float 31.5, 1.6, -15.0
        .long tip_wing
        .float 0.0, -3.6, 14.0
        .long tip_nose
        .float 0.0, 13.4, -34.0
        .long tip_over
boring_747_name: .byte "BORING 747, FOUR ENGINES", 0
boring_747_call: .byte "SLIMELINE 47 HEAVY", 0

tip_wing: .byte "A WING HIT THE GROUND", 0
tip_nose: .byte "THE NOSE HIT THE GROUND", 0
tip_over: .byte "IT ROLLED OVER", 0
