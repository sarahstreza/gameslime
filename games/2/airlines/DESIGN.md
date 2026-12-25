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
| 2 | The whole planet and its airports, a map, time of day, weather, faster time | Built |
| 3 | Air traffic control, with real phrases and frequencies to tune, and flying by sight | Built |
| 4 | Flying by instruments: beacons, ILS, clouds that hide everything, an autopilot | Built |
| 5 | More planes: the Beachcomber with two engines, the Learnt 45, the Boring 737 and the Boring 747 | Built |
| 6 | Short lessons, and a logbook of firsts, airports and ranks | Built |

## Flying

- **The forces are real.** For the Sessile 172: lift, drag, the engine, each control surface and each wheel push on the plane 60 times a second, with the published numbers of a real Cessna 172. It takes off with 55 knots, climbs about 750 feet a minute with 75, and stalls around 45.
- **The help is a pilot with a hand on the stick**, and not another set of rules. With HELP on, the plane keeps its nose and its wings where they are when the stick is let go, uses the rudder in turns, and pushes before the wing stalls. Without it, all of that is the player's work.
- **Pulling back climbs**, as in a plane. The menu turns it around.
- **The cross steers until a stick has moved**, because a keyboard has no stick. From then on it sets the flaps and the trim, which B with the cross or the stick always does.
- **A crash is short.** One line says what went wrong, and A flies the same start again.
- **A landing gets a report**: how hard, how far from the middle, how far from the start of the runway.
- **Starting in the air** begins 5 km before the runway, on the line that its lamps show. If hills are in the way it begins closer.
- **Time runs up to 16 times faster** with Y. Only the way the plane covers and the clock get faster. The forces do not, so it flies as well as always. With HELP on it levels its wings, holds its heading, and stays as high as it is or goes on to climb or sink as it did. Its height then changes evenly, because 16 times as fast every nod would be a jump, and gusts would only shake it. It ends by itself close to the ground, before a stall, 8 km before the airport that was chosen on the map, and when the player takes the stick.
- **Tips are for the first flight.** They follow what the plane does, and each goes away once it is done.

## Lessons

Y in the menu lists them. [`lessons.asm`](lessons.asm) has a table with all of them.

- **All are open from the start**, and take a few minutes each. Who only wants to land may begin there.
- **A lesson cannot be failed.** Each step waits until something in the plane is as it should be, for however long that takes. After a crash, A begins the lesson again.
- **Each has a bonus for something bold**, such as leaning 60 degrees or taxiing with 35 knots. It can be done at any time in the lesson, and nothing depends on it.
- **A lesson brings its own plane, airport, time and weather.** What the menu says is set aside, and is back afterwards.
- **When it is over, one can fly on from there.**

To add a step, add a `step` to a lesson: the text, how something has to be, where that is in the memory, the value, and for how many pictures. To add a lesson, add a record and its steps, and count it in `LESSONS`. There is room for 16, because save RAM has a bit for each, and the list has room for 8.

## The logbook

L in the menu opens it. [`logbook.asm`](logbook.asm) has it all.

- **It counts different things and not the same ones**, so that people try more of them: airports, planes, lessons, and 12 kinds of landings. A rank comes from all of them. No number in it ever gets smaller, and it does not mention crashes.
- **What is new gets a line in the report of the landing.** So one finds out that a landing in the fog counts by doing it. The page shows what is left.
- **A landing beside a runway counts as one of the 12**, because it is one if one can walk away from it.
- **The map says where one has been.** Save RAM keeps the codes of up to 1,024 airports, because their numbers change with the packs.

## The radio

[`speech.asm`](speech.asm) shows and sounds what is said, [`radio.asm`](radio.asm) has the stations and the window that X opens, and [`tower.asm`](tower.asm) has the controllers.

- **Controllers talk as real ones do**, and only on the frequency that is set. The words are on the screen, and chirps through a bad radio stand for the voice. In the USA and Canada they use the phrases of the FAA, and elsewhere those of ICAO, with QNH and holding points.
- **Nobody has to talk.** One can always take off and land without a word, and nobody complains. Who does it properly gets a line in the report of the landing, and the logbook counts it.
- **The window lists what makes sense now.** First what one can say, then the stations that are in reach, and at the end the dial, for who wants to turn it by hand. Choosing a station tunes it.
- **X also says an order back**, as pilots must. The report of the landing counts how often, but an order holds without it.
- **The green mark shows what they mean**: the way along the taxiway, the corners of the pattern, the final leg. While it does, the goal from the map has to wait. So nobody needs to know the words to follow them.
- **Real frequencies, where there is a list of them.** Airports without one get theirs from a table, always the same. The runway in use follows from the wind, as in the weather report.
- **The pattern is flown as in the books**: 1,000 feet high, or up to twice that in a faster plane, on the side that is closer to where the plane comes from, and to the left at first.
- **Without a tower the pilot tells the others** what the plane is about to do, on the frequency they share. Nobody answers.
- **Time is normal while somebody speaks**, and goes back to what it was.
- **A long runway is entered at its middle**, at Alpha 2, if half of it is enough for the plane. Nobody wants to roll for two miles.
- **Up to two other planes** use the runway as well, small ones everywhere and airliners where there are terminals. [`traffic.asm`](traffic.asm) moves them. On the tower's frequency one hears them, in another ink. They can hold the player up a little, with "hold short" or "number 2", but they always give way in the end: they go around if the player is on the runway, and nobody can hit them.
- **Everything said is a template**, a text with numbers in it for what changes: the runway, the wind, the position. `say_table` in `speech.asm` has them all.

## Flying by instruments

[`guide.asm`](guide.asm) has the needles and the autopilot. Its page is behind that of the radio: X, then Y.

- **There is one receiver**, and it is set by name and not by turning a dial, because one cannot know what there is. It lists the beams of the airports around, for the side where one lands in this wind, and the five closest beacons, with their real frequencies. Those of the beams come from the script, because no free list has them.
- **A beam is shown twice.** The arrow on the compass has a middle that moves to the side where the line is, and a diamond next to the horizon shows the glide path. That is how it really works, and it takes practice. So two pink bars on the horizon say what to do: keep them crossed in the middle, and the plane lands. A start in the air has them from the beginning if one sees less than 6 km.
- **The autopilot follows the same bars.** It holds a height, and a heading, or flies to the green mark, to a beacon or along a beam. It never lets the plane stall or fly into the ground. The power stays with the pilot in planes with propellers. In a jet the autopilot has that too, and R2 and L2 set the speed that it holds. On the glide path it slows down for the landing, as far as the flaps allow.
- **It does not land.** At 200 feet over the ground it gives the plane back, and that is where low clouds let one see the runway.
- **Moving the stick turns it off**, because nobody looks for a button when something is wrong.

[`approach.asm`](approach.asm) has the controllers of such a flight.

- **A flight to an airport from the map can have a clearance.** One asks for it on the ground, where clearances are given, and flies as always. After the start the tower hands the plane over to the controllers with the radar. They send it straight to where it goes, and the next ones, 60 km before it, give it headings that lead to the beam. Then comes the tower there.
- **Who is in the air can ask for the beam only**, from the approach control of an airport close by. It takes no plan, so it is a way out for who is caught by clouds.
- **With HELP on, what was said back is set on the autopilot.** So X is all one has to press, and the pink bars, or the autopilot, follow what the controller says. Without help the pilot sets it.
- **Controllers know the hills.** They look at the same land as the picture, and give heights 1,000 feet over the highest of it between the plane and where they send it. A beam that a mountain is in is not offered: Innsbruck has none for this reason. The last part is by sight there.
- **Nothing is lost by a mistake.** Who flies through the beam gets new headings, who goes around is led back, and who does not follow a heading hears it again. "Cancel IFR" ends it all.
- **Time runs at most 4 times faster in turns**, or twice as fast in a jet, and while there are headings to follow. A turn takes as long as always, and at 16 times the speed it would go around half a county.

## Pictures

- **30 a second, with two frames for each.** That gives twice the triangles. The flight itself still has 60 steps a second, and the sound and the pad are read each frame. If a picture is late, the flight catches up.
- **A list must stay below the 640 lines of two frames.** The scenery makes room by itself: with more than `HEAVY` lines there are fewer trees and houses, and then the land gets coarser. The tests allow 625, at every runway.
- **Land is made of chunks**, meshes of 8 × 8 cells that the CPU makes in work RAM when they are needed, and keeps. Far away their cells are up to 16 times larger. A skirt around each one hides the seams.
- **A picture makes only a few new chunks.** Where one is still missing, the larger one around it stands in for all four of its parts, so land gets finer over a few pictures instead of making one late. Only the first picture of a flight takes the time it needs.
- **What stands on the land follows from its kind.** Each cell has dice of its own, so the same trees are always in the same place, and none of them is stored. [`kinds.asm`](kinds.asm) says what grows where.
- **Text and dials are flat pixels**, over the 3D picture. Only the ground in 3D is smoothed.
- **What is painted on a runway is made of shapes**, not of a texture. A smoothed texture seen at such a flat angle turns lines into mud.

## The sky

[`sky.asm`](sky.asm) has all of it, with a table for the colors of the day and one for the weather.

- **The sun goes where it really would**, for the place and the time, on a day in late April. TIME in the menu is that of the sun, so sunset in Seattle and in Singapore both look like one. The clock then runs on during the flight. The moon is always full, and across from the sun.
- **The height of the sun decides every color**: the sky, the haze, the light on the land and the clouds. The sky is repainted a few rows at a time.
- **At night towns glow**, with textures of their own that need no light, and runways have lamps along their edges: white at the sides, green where one comes in, and red at the far end. In fog they are on as well.
- **There are six weathers, and CHANGING**, which goes from one to another every seven minutes or so, over about two. They change what one sees, how gray it is, the wind and its gusts.
- **A few clouds are pictures that face the camera**, one at most in each square of 4.9 km, always the same ones. An overcast is one sheet. Inside of either one sees almost nothing, and over the sheet the sun shines. Fog is such a sheet on the ground, that lets one see 1.8 km. LOW CLOUDS begin 430 feet over the land, for landing by the beam.
- **The wind comes from about ahead of the runway that was chosen**, as at a real airport, and it is stronger higher up.
- **Soft edges in the sky are dots.** The sky is a layer behind the 3D picture, so there is nothing for a cloud to be mixed with.

## The map

- **It shows the land that the flight has**, from the same packs and the same hills, seen from above with the light from the west. From the closest zoom to the whole Earth, one pixel is 611 m to 156 km.
- **It is a picture that repeats**, of 16 × 8 tiles in video RAM. A tile takes a while, so it gets a few large pixels first, and all of them later. Those in the middle come first.
- **The cross takes the closest airport by itself**, because a stick is not a mouse. From far away only the larger airports have a dot.
- **From the menu it chooses where a flight starts. From the pause it chooses where the panel leads to**, along the shortest way around the Earth. Such a place is green on the panel, and the closest airport, which it shows otherwise, is gold. A green mark hangs over it in the window, or points to the side where it is, and another one goes around the compass.
- **From a flight it opens on what is close**, 390 km from side to side, and the cross starts slowly, or it would be over the ocean in a second.
- **The 3D unit rests while it is open**, and the flight waits.

## Sound

- **The engine must not tire anyone**, because it never stops. That of the Sessile is a low drone with little above 600 Hz, and an octave of it that small speakers can play. It is loud while its turns change, and then steps back.

- **Voices are syllables**, made of two tones and noise by [`make-airlines-sounds.mjs`](../../../scripts/make-airlines-sounds.mjs). Each person has their own pitch, and the pilot sounds closer than the rest.

## The world

[`world/README.md`](world/README.md) says how to edit the land and the airports.

A place is two 32-bit numbers, its longitude and its latitude, with 2^32 for a full turn. The high half is the number of its *cell*, which is 611 m from north to south. Everything is drawn from the plane outward, so floating point is fine enough anywhere on Earth. Within 5 degrees of the poles that no longer works, so the map ends there.

- **The planet keeps its character.** Where there are mountains there are mountains, and where there is rainforest there are trees.
- **Around the largest airports the land is real**, in cells of 611 m. There are 52 such regions.
- **Everywhere else it is grown from a coarse map.** That has a cell each 19.5 km, with the height, the kind of land, and how rugged it is. [`ground.asm`](ground.asm) adds hills or ridges as high as that says, lets the borders between kinds wander, mixes in what else usually grows there, and puts rock and snow on what is high. It always gives the same land for the same place. Coasts away from the regions are therefore only roughly where they should be.
- **Every airport stands on level ground.** The game pulls the land around the runways to their height, wherever it came from, and takes back from the sea what they need.
- **All airports with a runway for airliners are there**, about 4,500, with their real runways. The small ones, for planes such as the Sessile, are there only in western Washington. Buildings and taxiways follow from an airport's size, so none are drawn by hand.

## Packs

The land and the airports are in *packs*. A later console may have a disk or the Internet, and could get finer land, more airports or other planes from there. So:

- **Nothing in a pack is an address.** All places count from its own start, so it works from anywhere in memory.
- **The game finds packs through a list** in work RAM, `land_packs`, from fine to coarse. The first one that covers a place wins. To patch the world, put another one in front.
- **Each has a version and an encoding**, for what comes later. The land has version 2, the airports have version 3, and the beacons have version 1.

Numbers are little endian. `long` has 32 bits, `word` has 16.

### Land: `.land`

| Offset | Type | Contents |
|---|---|---|
| 0 | 4 bytes | `LAND` |
| 4 | word | Version |
| 6 | word | Encoding: 1 for real land, 2 for the coarse map |
| 8 | word | Level: its cells are 2^level of the smallest |
| 10 | word | Tiles from west to east |
| 12 | word | Tiles from south to north |
| 14 | word | 0 |
| 16 | long | Column of its first tile, in tiles of its level. Signed |
| 20 | long | Row of its first tile, from the equator. Signed |
| 24 | longs | Where each tile is, from the southwest on, row by row. 0 is a tile that is all sea |

A tile is 32 × 32 cells. It has 33 × 33 words, one for each corner, from the southwest on, row by row. So tiles share their edges.

| Bits | Encoding 1 | Encoding 2 |
|---|---|---|
| 0–8 | The low bits of v | v |
| 9–11 | The high bits of v | How rugged it is: a number in `RELIEF` in [`scripts/airlines-land.mjs`](../../../scripts/airlines-land.mjs) |
| 12–15 | Kind of land, from [`kinds.asm`](kinds.asm) | The same |

The height in feet is v² / 512 in encoding 1, and v² / 8 in encoding 2. So plains are finer than mountains, where nobody sees a step of 20 feet. Land below the sea is at its level.

### Patterns: `hills.pack`

After `HILL`, a version and a word with 0 come two patterns of 256 × 256 bytes that repeat without a seam, one of soft hills and one of ridges. The grown land is made of them.

### Airports: `.pack`

| Offset | Type | Contents |
|---|---|---|
| 0 | 4 bytes | `PORT` |
| 4 | word | Version |
| 6 | word | How many airports |
| 8 | word | How many landmarks |
| 10 | word | How many well-known airports |
| 12 | long | Where the landmarks are. They are things, as below |
| 16 | long | Where the squares are |
| 20 | long | Where the numbers of the well-known airports are, a word for each, for the menu |
| 24 | | The airports, 96 bytes each |

The airports are sorted by square. A square is 1/128 of a turn wide and high, and they go from the South Pole and longitude 0 to the east, and then row by row to the north, 64 of them. The list of squares has a word for each, which says how many airports are before it, and one more at its end.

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
| 26 | word | How many meters ahead of the middle of its first runway a flight begins that starts parked |
| 28 | 6 bytes | Code, ending with 0 |
| 34 | 30 bytes | Name, ending with 0 |
| 64 | word | Bit 0 is set if it has a tower, bit 1 if one talks there as in the USA, and bit 2 if air pressure is in inches |
| 66 | 5 words | The frequencies of its weather, clearances, ground, tower and approach, in steps of 5 kHz, or 0 for one that it does not have. Without a tower the fourth is the one that all planes there share |
| 76 | long | Where the name of its approach control is, ending with 0 |
| 80 | 14 bytes | What it is called on the radio, ending with 0 |
| 94 | word | And how many to the right of it |

A runway, with 32 bytes:

| Offset | Type | Contents |
|---|---|---|
| 0 | 2 longs | Longitude and latitude of its middle |
| 8 | float | Half its length in meters |
| 12 | float | Half its width |
| 16 | word | Heading from true north, for its first name |
| 18 | word | Frequency of its landing beams in steps of 10 kHz, or 0 |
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

### Beacons: `beacons.pack`

After `BEAC`, a version and a word with how many there are come the beacons, from the south to the north. Each has 32 bytes:

| Offset | Type | Contents |
|---|---|---|
| 0 | 2 longs | Longitude and latitude |
| 8 | word | Frequency in steps of 5 kHz |
| 10 | 4 bytes | Code, ending with 0 |
| 14 | 18 bytes | Name, ending with 0 |

## Planes

The menu has five, from the easiest to the heaviest. Nothing has to be earned first.

| Plane | Takes off at | Lands with | What is new about it |
|---|---|---|---|
| Sessile 172 | 55 knots | 65 | |
| Beachcomber 55 | 80 | 98 | Two propellers, and wheels that go up |
| Learnt 45 | 125 | 127 | Jets, screens, air brakes, and power for steep climbs |
| Boring 737 | 140 | 138 | 60 tons, which want to be told early what comes next |
| Boring 747 | 145 | 150 | 265 tons, and a long way from the eyes to the wheels |

- **Small planes have round dials, and jets have glass screens.** On those, speed and height are numbers in front of running tapes. The horizon and the compass are in the same places in both, so whoever can read one can read the other.
- **The Sessile has the published numbers of the plane that it is not.** The others have those that could be found, and the rest was chosen so that they take off, climb and land at the right speeds, with the nose where it belongs. What makes a big plane feel big is that everything about it takes longer: turning, leaning, and getting power from its engines.
- **B and A together move the wheels.** With HELP on, they also go up and come out by themselves, until the pilot has done it once in a flight. Whoever comes close to the ground without them is told, help or not.
- **In a jet, A opens the air brakes in the air**, and on the runway the brakes of the wheels, the air brakes and the engines all work together.
- **A jet flies slowly only with its flaps out.** The tips say when. It starts on the runway with the first step of them, and in the air with all.
- **While it rolls with HELP on, a plane stays straight** once the stick is let go. A big one is hard to catch when it has begun to turn.
- **Any runway can be tried with any plane.** The menu says if one is short for it, and lets one go. The tower sends big planes to its long runways, and to their ends.

A plane is a record in [`planes.asm`](planes.asm): a model, where the eyes are, and the numbers for the flight. Where the moving parts hang is in [`joints.asm`](joints.asm), which comes from the script with the models. [`scripts/draw-airlines.mjs`](../../../scripts/draw-airlines.mjs) makes the models, and all other pictures but the land.
