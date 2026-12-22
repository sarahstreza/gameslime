# Galaxy of Slime: design

A space game in the spirit of Ambrosia Software's *Escape Velocity*. The source is [`galaxy.asm`](../galaxy.asm) and this folder.

This page holds the decisions that the code cannot show. Tables of numbers live in the code, and are not repeated here.

## Tone

Played mostly straight, with a little whimsy. The people are slimes, and nobody in the game finds that funny.

## Stages

| Stage | Contents | Status |
|---|---|---|
| 1 | Flight, combat, warping, the galaxy, landing, saving | Built |
| 2 | Trading, buying ships, upgrades, looting | Next |
| 3 | Jobs, reputation, hostile patrols, bribes | |
| 4 | Three quest lines, music, balancing | |

Until stage 2, a port repairs, refuels and reloads for free, and credits only add up.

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
- **Controls are only defined in [`controls.asm`](controls.asm).** The rest of the game asks about actions, never buttons, and on-screen help reads button names from the same table. The page's own list is in [`directory.json`](../directory.json).
- **Lasers bend a few degrees** toward where the target will be. Missiles home.
- **The player's shots pass through** anyone who is neither hostile nor the target, so a stray shot cannot start a war. Another ship's shots only hit what it was aiming at.
- **A course** is one thing: a place in this system or another system. Warping follows it.
- **Warping between systems** takes one jump of fuel and distance from every planet. It works under fire, as an escape.
- **Warping within a system** is free, and refused while an enemy is near.
- **Fuel refills very slowly by itself**, so nobody can be stranded.

## Planned rules

**Trade.** Six goods. Each system has a usual price for each, which drifts daily. The player's own trades push it, and news moves it sharply. A day passes with each warp between systems.

**Ships.** Six to buy, trading speed, cargo, armor and upgrade space. Upgrades share limited space: weapons, shields, engine, cargo pods, fuel tanks and a scanner. Parts sell back at a loss.

**Death.** The player returns to the last place they landed, as they were then. A pilot with one life is erased instead.

**Quests.** Six missions for each major faction. The first two are open to everyone. The third commits the player and closes the rival lines. Each line has an ending, and play continues after it.

**Reputation.** One score per faction. Helping one lowers its rivals' opinion. At low scores its ships attack on sight and its ports refuse landing. A bribe or a Skimmer bounty can repair it.

**Jobs.** Delivery, passengers, rush delivery, bounty, escort and smuggling, made fresh at each port.

**Later, maybe.** Capturing ships and hired wingmates.

## Art

`node scripts/draw-galaxy.mjs` draws every picture in `art/` and writes `art.asm`. Edit the script, not its output. The console cannot rotate images, so ships are drawn at 9 headings from up to right, and mirrored for the other 23.

Ships, planets and stations use palette entries 1 to 7 or 1 to 15 in place of real colors. The game adds an offset to pick a faction's or a planet's own colors.
