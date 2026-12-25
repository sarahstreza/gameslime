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
| **Captain Saltine** | A cracker in command of a frigate, and very proud of it |
| **The Baron** | Baron von Brezel, a pretzel dipped in chocolate, and the best pilot that the salt has. He says so himself |
| **Lord Sodium** | Built the Salt Cellar, a shaker as large as a moon. Takes his time |

## Stages

| Stage | Contents | Status |
|---|---|---|
| 1 | Flying on a rail, shooting, wingmates, the radio, one mission with a boss | Built |
| 2 | An open mission over land with a tunnel at its end, with the carrier for repairs and missiles | Built |
| 3 | A rail in space, through a belt of rocks and over the deck of a frigate | Built |
| 4 | An open mission in space: a convoy, and a duel with an ace | Built |
| 5 | A battle in space that turns into a flight through a trench, once enough of the defenses are gone, and the way home | Built |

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
- **A mission can go on somewhere else.** Its script ends with `enter`, and the ship keeps its hull and missiles. The next part can be a tunnel or a trench.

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
| `enter part` | Wait until the ship flies into a shaft, or a kind like `wall_kind` says that it is through, and go on with the record of another part |
| `spawn kind, x, y, z, value` | Make something, `z` ahead of the ship. The value depends on the [kind](foes.asm) |
| `say_on_radio who, text` | Somebody talks. Up to 3 lines of 31 letters |
| `wingmates here` | They come with 1, and leave with 0 |
| `play_song song` | Change the music |
| `win_mission` | The mission is complete |

- A record also says what is below: nothing, flat ground, a tunnel or a trench, and whether the ship flies freely. Hills come on top of flat ground, which is the water between them. The last field is the mesh that is far away on all sides, such as mountains or stars.
- `TERRAINS` in [`scripts/draw-wing.mjs`](../../../scripts/draw-wing.mjs) makes hills from noise, with flat places where something can stand and craters for shafts. They are 2,048 units wide, in cells of 64.
- After the last mission comes `ending`, a part like any other. The ship flies by itself there, while its script lets the crew talk.
- The ship cruises at 1.3 units per frame, so 100 units take 1.3 seconds.
- Things that stand on the land start at 300 or more ahead, where the fog hides them. What flies in from the side can start closer.
- A test walks through every script, and another one lets a pilot win every mission. Both find new missions by themselves.

## In space

- **Dust shows the speed.** Without ground nothing else would. A few specks stay in a box around the camera, and one that leaves it comes back on the other side.
- **Pink breaks, grey and brown do not.** Rocks that can be shot are the color of candy, in every mission in space.
- **Heights count from 0 in the middle of an open map**, and the record says how far below that the ship can go.
- **Tankers fly in a circle**, so that a convoy never leaves the map.
- **The Baron answers what the player does.** Guns that stay locked on him make him roll away, so short bursts work better than holding on. A barrel roll works on him too.
- **The frigate is one thing with others on it.** Everything on its deck follows its place, and it knows how far it is ahead of the ship. When it falls behind, it dives, passes below and rises again, with the vents that are left as damaged as they were.

## The Salt Cellar

- **Enough is enough.** Four of seven generators open the trench, and the others burn out. Looking for the last one is no fun.
- **The trench is a rail**, 30 wide and 26 deep, in pieces of 64 that repeat. It has the sky above, which is what makes it a trench and not a tunnel.
- **The hole at the end can be missed.** The wall comes closer for about 7 seconds. If the hole is still there, the ship pulls up, loses some shield, and flies in again. The damage to the hole stays, so another try is always easier.

## Drawing

- **One list for each picture.** The CPU writes it while the 3D unit draws the one before. The signs on the screen wait for one frame, so that they fit the picture that they belong to.
- **Glow needs something behind it.** Added light on a clear pixel would hide the layers below, so the sky is part of the 3D picture: a dome that stays around the camera, with one color for each of a few angles.
- **Shapes are flat and have few colors**, as in 1993, but they get light, fog and a shadow, as in 1996. Only the ground, the sky, the glow and chrome have textures.
- **Something that is hit turns white.** The list switches to a second set of paints for it.
- [`scripts/draw-wing.mjs`](../../../scripts/draw-wing.mjs) makes every model and picture, and [`art.asm`](art.asm).
- **What the camera is about to enter is left out.** It would hide everything, and faces that close cost the most.
- **Only what can be seen is in the art of the trench**, because six pieces of it are drawn at once: no sides that face away, and `night` has stars only above the horizon.
- A list takes up to about 280 of the 320 lines that a frame has. The test allows 290.
