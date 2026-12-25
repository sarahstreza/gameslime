# Slime Airlines: design

A flight simulator, in the way of *Microsoft Flight Simulator* of the 1990s, for a living room. The source is [`airlines.asm`](../airlines.asm) and this folder.

This page holds the decisions that the code cannot show. Tables of numbers live in the code, and are not repeated here.

## Tone

The world is real and the flying is meant seriously. The only jokes are in the names of brands: planes, airlines, and a few landmarks. Nobody in the game notices them.

## Stages

Each stage is a whole game that can be played on the page.

| Stage | Contents | Status |
|---|---|---|
| 1 | The Sessile 172 over western Washington, from inside and outside: dials, takeoff, landing, a logbook | Built |
| 2 | The whole planet and its airports, a map, time of day, weather, faster time | Planned |
| 3 | Air traffic control, with real phrases and frequencies to tune, and flying by sight | Planned |
| 4 | Flying by instruments: beacons, ILS, clouds that hide everything, an autopilot | Planned |
| 5 | More planes: the Beachcomber with two engines, the Learnt 45, the Boring 737 and the Boring 747 | Planned |

What was decided for the later ones:

- **All airports of the world with a real runway layout**, about 4,500. The 50 largest get buildings and land of their own, and the others are furnished by rule, as those of stage 1 are.
- **The planet keeps its character.** Where there are mountains there are mountains, and where there is rainforest there are trees. The land close to the 50 largest airports has cells of about 600 m, and the rest is coarser.
- **Small planes have round dials, and jets have glass screens.**
- **Controllers talk as real ones do**, and only on the frequency that is set. The words are on the screen, and chirps through a bad radio stand for the voice. The pilot answers from a short menu.
- **Time runs up to 16 times faster** in cruise.
- **X is the radio.** Until stage 3 it does nothing.

## Flying

- **The forces are real.** Lift, drag, the engine, each control surface and each wheel push on the plane 60 times a second, with the published numbers of a real Cessna 172. It takes off with 55 knots, climbs about 750 feet a minute with 75, and stalls around 45.
- **The help is a pilot with a hand on the stick**, and not another set of rules. With HELP on, the plane keeps its nose and its wings where they are when the stick is let go, uses the rudder in turns, and pushes before the wing stalls. Without it, all of that is the player's work.
- **Pulling back climbs**, as in a plane. The menu turns it around.
- **The cross steers until a stick has moved**, because a keyboard has no stick. From then on it sets the flaps and the trim, which B with the cross or the stick always does.
- **A crash is short.** One line says what went wrong, and A flies the same start again.
- **A landing gets a report**: how hard, how far from the middle, how far from the start of the runway. The logbook keeps how many there were, and the softest.
- **Starting in the air** begins 5 km before the runway, on the line that its lamps show. If hills are in the way it begins closer.
- **Tips are for the first flight.** They follow what the plane does, and each goes away once it is done.

## Pictures

- **30 a second, with two frames for each.** That gives twice the triangles. The flight itself still has 60 steps a second, and the sound and the pad are read each frame. If a picture is late, the flight catches up.
- **A list must stay below the 640 lines of two frames.** The scenery makes room by itself: with more than `HEAVY` lines there are fewer trees and houses, and then the land gets coarser. The tests allow 625, at every runway.
- **Land is made of chunks**, meshes of 8 × 8 cells that the CPU makes in work RAM when they are needed, and keeps. Far away their cells are up to 16 times larger. A skirt around each one hides the seams.
- **What stands on the land follows from its kind.** Each cell has dice of its own, so the same trees are always in the same place, and none of them is stored. [`kinds.asm`](kinds.asm) says what grows where.
- **Text and dials are flat pixels**, over the 3D picture. Only the ground in 3D is smoothed.
- **What is painted on a runway is made of shapes**, not of a texture. A smoothed texture seen at such a flat angle turns lines into mud.

## Sound

- **The engine must not tire anyone**, because it never stops. It is a low drone with little above 600 Hz, and an octave of it that small speakers can play. It is loud while its turns change, and then steps back.

## The world

[`world/README.md`](world/README.md) says how to edit the land and the airports.

A place is two 32-bit numbers, its longitude and its latitude, with 2^32 for a full turn. The high half is the number of its *cell*, which is 611 m from north to south. Everything is drawn from the plane outward, so floating point is fine enough anywhere on Earth.

## Packs

The land and the airports are in *packs*. A later console may have a disk or the Internet, and could get finer land, more airports or other planes from there. So:

- **Nothing in a pack is an address.** All places count from its own start, so it works from anywhere in memory.
- **The game finds packs through a list** in work RAM, `land_packs`, from fine to coarse. The first one that covers a place wins. To patch the world, put another one in front.
- **Each has a version and an encoding**, for what comes later. Both formats have version 1. Encoding 0 is plain.

Numbers are little endian. `long` has 32 bits, `word` has 16.

### Land: `.land`

| Offset | Type | Contents |
|---|---|---|
| 0 | 4 bytes | `LAND` |
| 4 | word | Version |
| 6 | word | Encoding |
| 8 | word | Level: its cells are 2^level of the smallest |
| 10 | word | Tiles from west to east |
| 12 | word | Tiles from south to north |
| 14 | word | 0 |
| 16 | long | Column of its first tile, in tiles of its level. Signed |
| 20 | long | Row of its first tile, from the equator. Signed |
| 24 | longs | Where each tile is, from the southwest on, row by row. 0 is a tile that is all sea |

A tile is 64 × 64 cells. It has 65 × 65 longs, one for each corner, from the southwest on, row by row. So tiles share their edges.

| Bits | Contents |
|---|---|
| 0–15 | Height in feet, signed |
| 16–19 | Kind of land, from [`kinds.asm`](kinds.asm) |
| 20–25 | How much it rises to the east, signed, in 64 feet for each of the smallest cells. For the light |
| 26–31 | The same to the north |

### Airports: `.pack`

| Offset | Type | Contents |
|---|---|---|
| 0 | 4 bytes | `PORT` |
| 4 | word | Version |
| 6 | word | How many airports |
| 8 | word | How many landmarks |
| 10 | word | 0 |
| 12 | long | Where the landmarks are. They are things, as below |
| 16 | | The airports, 64 bytes each |

An airport:

| Offset | Type | Contents |
|---|---|---|
| 0 | 2 longs | Longitude and latitude |
| 8 | word | Height in feet, signed |
| 10 | word | Size, from 0 to 2 |
| 12 | word | Magnetic north, as an angle to the east of true north |
| 14 | word | How many runways |
| 16 | long | Where they are |
| 20 | long | Where its things are |
| 24 | word | How many things |
| 26 | word | 0 |
| 28 | 6 bytes | Code, ending with 0 |
| 34 | 30 bytes | Name, ending with 0 |

A runway, with 32 bytes:

| Offset | Type | Contents |
|---|---|---|
| 0 | 2 longs | Longitude and latitude of its middle |
| 8 | float | Half its length in meters |
| 12 | float | Half its width |
| 16 | word | Heading from true north, for its first name |
| 18 | word | 0 |
| 20 | 4 bytes | Name of the end where one lands with that heading |
| 24 | 4 bytes | Name of the other end |
| 28 | long | 0 |

A thing, with 24 bytes:

| Offset | Type | Contents |
|---|---|---|
| 0 | 2 longs | Longitude and latitude |
| 8 | word | What it is: its number in `thing_looks` in [`things.asm`](things.asm) |
| 10 | word | Heading |
| 12 | 3 floats | Size to the right, up and ahead, in meters or as a factor |

## Planes

A plane is a record in [`planes.asm`](planes.asm): a model, where the eyes are, and the numbers for the flight. [`scripts/draw-airlines.mjs`](../../../scripts/draw-airlines.mjs) makes the models, and all other pictures but the land.
