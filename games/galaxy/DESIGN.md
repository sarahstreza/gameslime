# Galaxy of Slime: design

A space game in the spirit of Ambrosia Software's *Escape Velocity*. The source is [`galaxy.asm`](../galaxy.asm) and this folder.

This page holds the decisions that the code cannot show. Tables of numbers live in the code, and are not repeated here.

## Tone

Played mostly straight, with a little whimsy. The people are slimes, and nobody in the game finds that funny.

## Stages

| Stage | Contents | Status |
|---|---|---|
| 1 | Flight, combat, warping, the galaxy, landing, saving | Built |
| 2 | Trading, buying ships, upgrades, looting | Built |
| 3 | Jobs, reputation, hostile patrols, bribes | Next |
| 4 | Three quest lines, music, balancing | |

## Factions

Jelly that has set, jelly that refuses to, and jelly that is alive.

| Faction | Who they are | Home |
|---|---|---|
| **The Aspic Accord** | Law, taxes and patrols. They believe everything should set, firmly, in the approved mold | Terrine |
| **The Unset** | Rebels and smugglers who will not hold a shape for anyone | Meniscus |
| **The Bloom** | One living colony with many mouths. It wants to absorb everyone, and is very polite about it | Agar |
| **Skimmers** | Pirates. They take whatever floats to the top | Dregs |

Independent systems sit between them. The Accord and the Unset are at war. The Bloom fights nobody who has not hurt it. Skimmers fight everyone.

## Flying

- **Ships drift.** Nothing slows a ship but thrust the other way. Each hull has a top speed.
- **The player's turns start slowly**, so a tap moves the nose by a few degrees and holding the button spins the ship. Without this nobody could aim, because a tap of a thumb lasts about 6 frames.
- **Controls are only defined in [`controls.asm`](controls.asm).** The rest of the game asks about actions, never buttons, and on-screen help reads button names from the same table. The page's own list is in [`directory.json`](../directory.json).
- **Lasers bend a few degrees** toward where a ship will be. The player's bend toward whichever foe is nearest to dead ahead, or the target. Missiles home.
- **The sight shows the truth.** A line shows where the player's laser would go now, bend included. When a shot would reach a ship, the line turns red and the ship gets a red dot. `take_aim` in [`combat.asm`](combat.asm) decides both the line and the shot, and a test checks that 9 in 10 shots at a marked ship hit.
- **The player's shots pass through** anyone who is neither hostile nor the target, so a stray shot cannot start a war. Another ship's shots only hit what it was aiming at.
- **A course** is one thing: a place in this system or another system. Warping follows it.
- **Warping between systems** takes one jump of fuel and distance from every planet. It works under fire, as an escape.
- **Warping within a system** is free, and refused while an enemy is near.
- **Fuel refills very slowly by itself**, so nobody can be stranded.

## Money

- **Prices** have a base for each good, a usual level for each system and a daily drift. The usual levels are in [`goods.asm`](goods.asm). A round trip between neighbors should earn a new pilot a few hundred credits, and several times that with each larger hauler. The best routes touch Skimmer space.
- **A day passes** with each jump between systems. Prices then wander and settle back toward usual. News pushes one price hard, and the port's menu reports it.
- **The player's own trades** move a price by a step every four tons. Selling back at once never gains anything.
- **Comparing prices** works only for neighbors that the player has visited, so exploring pays.
- **The Accord forbids ferment.** Its ports do not trade it. Being caught with it comes in stage 3.
- **Ships and parts.** Every hull has space for parts, and large hulls are not better at everything. Not every port has a workshop or a shipyard. Parts sell back at half price. A ship trades in for three quarters of its price, and its parts for half.
- **The dock** charges for fuel, armor and missiles, and does as much as the player can pay for. It patches armor up to half for free, so nobody is stuck with a wreck.
- **Wrecks** often leave a jar of goods. It is lost after 25 seconds.
- **Saving** happens at landing, on leaving a shop and at takeoff. When a ship is lost, the player returns to the last place they landed, as they were then. A pilot with one life is erased instead.

Saves from stage 1 still work. `load_pilot` in [`pilot.asm`](pilot.asm) brings old versions up to date.

## Planned rules

**Quests.** Six missions for each major faction. The first two are open to everyone. The third commits the player and closes the rival lines. Each line has an ending, and play continues after it.

**Reputation.** One score per faction. Helping one lowers its rivals' opinion. At low scores its ships attack on sight and its ports refuse landing. A bribe or a Skimmer bounty can repair it.

**Jobs.** Delivery, passengers, rush delivery, bounty, escort and smuggling, made fresh at each port.

**Later, maybe.** Capturing ships and hired wingmates.

## Art

`node scripts/draw-galaxy.mjs` draws every picture in `art/` and writes `art.asm`. Edit the script, not its output. The console cannot rotate images, so ships are drawn at 9 headings from up to right, and mirrored for the other 23.

Ships, planets and stations use palette entries 1 to 7 or 1 to 15 in place of real colors. The game adds an offset to pick a faction's or a planet's own colors.
