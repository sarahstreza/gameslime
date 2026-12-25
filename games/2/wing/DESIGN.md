# Slime Wing: design

A space shooter in 3D, in the way of *Star Fox*, with open missions like those of *TIE Fighter* to come. The source is [`wing.asm`](../wing.asm) and this folder.

This page holds the decisions that the code cannot show. Tables of numbers live in the code, and are not repeated here.

## Tone

The slime in the jam jar from [Slime Squadron](../squadron.asm) takes the fight to the fleet of the salt. Everybody takes it seriously, and nobody mentions that it is about snacks.

| On the radio | Who they are |
|---|---|
| **Mama** | Mama Marmalade commands from the carrier *Pantry*. Calm, and calls everyone dear |
| **Pip** | A wingmate in pink. New, and thrilled by all of it |
| **Dollop** | A wingmate in blue, who has seen it all and is too old for this |
| **The Grinder** | A pepper mill who went over to the salt |

## Stages

| Stage | Contents | Status |
|---|---|---|
| 1 | Flying on a rail, shooting, wingmates, the radio, one mission with a boss | Built |
| 2 | An open mission over land, with the carrier for repairs and missiles | Next |
| 3 | A rail in space, and an open mission in space | |
| 4 | A battle in space that turns into a flight through a trench, once enough of the defenses are gone | |

The campaign is a short line of missions. Branches may come later.

## Flying

- **Arcade rules.** The shield fills again after about 3 seconds without a hit. The hull does not. There are no lives: a lost mission starts again, with the score that it began with.
- **The nose shows where shots go.** The ship moves the way it points, so the player steers and aims with one stick. The two green sights are 45 and 130 units ahead on that line.
- **Shots bend a little.** They go right at a target within 3 degrees of the line. The red sight shows which one that is, and missiles follow it.
- **A roll with L or R throws grains back**, and they hurt whoever they hit.
- **Up climbs**, since most players today expect that. Y on the title turns it around, and the game remembers it.
- **The wingmates never win the mission.** Their shots hit nothing, and nothing hits them.

## Missions

[`levels.asm`](levels.asm) lists the missions in order. To move, add or take out one, change its line there. Each is a file of its own in [`levels`](levels), and knows nothing about the others.

A mission is a record with its name, its briefing, its look and its limits, and a script. [`script.asm`](script.asm) has the macros for scripts:

| Macro | Meaning |
|---|---|
| `at distance` | Wait until the ship has flown this far |
| `after frames` | Wait, 60 frames for each second |
| `clear` | Wait until no foes are left that fly |
| `spawn kind, x, y, z, value` | Make something, `z` ahead of the ship. The value depends on the [kind](foes.asm) |
| `say_on_radio who, text` | Somebody talks. Up to 3 lines of 31 letters |
| `wingmates here` | They come with 1, and leave with 0 |
| `play_song song` | Change the music |
| `win_mission` | The mission is complete |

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
