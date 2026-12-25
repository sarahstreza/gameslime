# Slime Wing: design

A space shooter in 3D, in the way of *Star Fox*, with open missions in the way of *Terminal Velocity* and *TIE Fighter*. The source is [`wing.asm`](../wing.asm) and this folder.

This page holds the decisions that the code cannot show. Tables of numbers live in the code, and are not repeated here.

## Tone

The slime in the jam jar from [Slime Squadron](../squadron.asm) takes the fight to the fleet of the salt. Everybody takes it seriously, and nobody mentions that it is about snacks.

| On the radio | Who they are |
|---|---|
| **Mama** | Mama Marmalade commands from the carrier *Pantry*. Calm, and calls everyone dear |
| **Pip** | A wingmate in pink. New, and thrilled by all of it |
| **Dollop** | A wingmate in blue, who has seen it all and is too old for this |
| **The Grinder** | A pepper mill who went over to the salt |
| **The Drain** | The plug at the bottom of a lake, who likes the salt that is left |

## Stages

| Stage | Contents | Status |
|---|---|---|
| 1 | Flying on a rail, shooting, wingmates, the radio, one mission with a boss | Built |
| 2 | An open mission over land with a tunnel at its end, with the carrier for repairs and missiles | Built |
| 3 | A rail in space, and an open mission in space | Next |
| 4 | A battle in space that turns into a flight through a trench, once enough of the defenses are gone | |

The campaign is a short line of missions. Branches may come later.

## Flying

- **Arcade rules.** The shield fills again after about 3 seconds without a hit. The hull does not. There are no lives: a lost mission starts again, with the score that it began with. One with several parts starts at the last one.
- **The nose shows where shots go.** The ship moves the way it points, so the player steers and aims with one stick. The two green sights are 45 and 130 units ahead on that line.
- **The guns lock on.** Within 7 degrees of the line, the near sight jumps to a target and turns red, and bolts fly to where it will be when they get there. The far sight stays on the line. It takes a little more to lose a lock than to get it, so that the sight does not flicker between two targets.
- **Missiles see more.** Orange corners mark what one would follow, up to 12 degrees from the line, as long as there is no lock.
- **A roll with L or R throws grains back**, and they hurt whoever they hit.
- **Up climbs**, since most players today expect that. Y on the title turns it around, and the game remembers it.
- **The wingmates never win the mission.** Their shots hit nothing, and nothing hits them.

## The radio

Nobody says real words. The voice sings each vowel of the text as it appears, so what they say has the rhythm of what is written, and the mouth is open while it sounds. [`voices.asm`](voices.asm) makes vowels from the two frequencies that a mouth lets through best. Everybody has a pitch and vowels of their own: Mama is calm, Pip jumps up and down, Dollop is low and slow, and the villains growl. The voices have synth channel 7, so songs for this game can have 7 voices.

## Open missions

- **The ship flies where it points**, and turns by leaning. Braking makes the turns tighter. Beyond the edge of the map it turns around by itself.
- **A barrel roll clears the tail.** With L and R together the ship brakes and flies once around a big circle. Every hunter within 38 degrees of straight behind speeds up, passes, and ends up about 50 units ahead, where it flies straight on for almost 2 seconds. It always works, because being followed should be a chance and not a chore. The price is a full afterburner, which it empties, so it cannot follow another one for about 3 seconds. [`barrel.asm`](barrel.asm) has the numbers.
- **Hills never hurt.** The ship glides over them, so flying low is fun and not a risk.
- **There is always a next step.** The gold mark points to the closest goal, at the edge of the screen if that is somewhere else, with the distance below the radar. The radar shows goals in gold, foes in red and the carrier in green.
- **Goals leave a crate of missiles behind, and every third foe a ring.** They fly to a ship that comes close.
- **The *Pantry* repairs.** Flying through the light below it fills everything up.
- **A mission can go on somewhere else.** Its script ends with `enter`, and the ship keeps its hull and missiles. The next part can be a tunnel.

## Missions

[`levels.asm`](levels.asm) lists the missions in order. To move, add or take out one, change its line there. Each is a file of its own in [`levels`](levels), and knows nothing about the others.

A mission is a record with its name, its briefing, its look and its limits, and a script. [`script.asm`](script.asm) has the macros for scripts:

| Macro | Meaning |
|---|---|
| `at distance` | Wait until the ship has flown this far |
| `after frames` | Wait, 60 frames for each second |
| `clear` | Wait until no foes are left that fly |
| `place kind, x, y, z, value` | Make something in an open mission. `x` and `z` are places on the map, `y` is up from the ground there |
| `goals_left count` | Wait until no more than this many goals are left |
| `enter part` | Wait until the ship flies into a shaft, and go on with the record of another part |
| `spawn kind, x, y, z, value` | Make something, `z` ahead of the ship. The value depends on the [kind](foes.asm) |
| `say_on_radio who, text` | Somebody talks. Up to 3 lines of 31 letters |
| `wingmates here` | They come with 1, and leave with 0 |
| `play_song song` | Change the music |
| `win_mission` | The mission is complete |

- A record also says what is below: nothing, flat ground or a tunnel, and whether the ship flies freely. Hills come on top of flat ground, which is the water between them.
- `TERRAINS` in [`scripts/draw-wing.mjs`](../../../scripts/draw-wing.mjs) makes hills from noise, with flat places where something can stand and craters for shafts. They are 2,048 units wide, in cells of 64.
- The ship cruises at 1.3 units per frame, so 100 units take 1.3 seconds.
- Things that stand on the land start at 300 or more ahead, where the fog hides them. What flies in from the side can start closer.
- A test walks through every script, and another one lets a pilot win every mission. Both find new missions by themselves.

## Drawing

- **One list for each picture.** The CPU writes it while the 3D unit draws the one before. The signs on the screen wait for one frame, so that they fit the picture that they belong to.
- **Glow needs something behind it.** Added light on a clear pixel would hide the layers below, so the sky is part of the 3D picture: a dome that stays around the camera, with one color for each of a few angles.
- **Shapes are flat and have few colors**, as in 1993, but they get light, fog and a shadow, as in 1996. Only the ground, the sky, the glow and chrome have textures.
- **Something that is hit turns white.** The list switches to a second set of paints for it.
- [`scripts/draw-wing.mjs`](../../../scripts/draw-wing.mjs) makes every model and picture, and [`art.asm`](art.asm).
- A list takes up to about 230 of the 320 lines that a frame has. The test allows 290.
