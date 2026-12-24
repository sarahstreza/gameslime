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
| 3 | Bars, jobs, reputation, hostile patrols, bribes | Built |
| 4 | Three quest lines, music, balancing | Next |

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
- **The Accord forbids ferment.** Its ports do not trade it, and its patrols look for it.
- **Ships and parts.** Every hull has space for parts, and large hulls are not better at everything. Not every port has a workshop or a shipyard. Parts sell back at half price. A ship trades in for three quarters of its price, and its parts for half.
- **The dock** charges for fuel, armor and missiles, and does as much as the player can pay for. It patches armor up to half for free, so nobody is stuck with a wreck.
- **Wrecks** often leave a jar of goods. It is lost after 25 seconds.
- **Saving** happens at landing, on leaving a shop and at takeoff. When a ship is lost, the player returns to the last place they landed, as they were then. A pilot with one life is erased instead.

Saves from earlier stages still work. `load_pilot` in [`pilot.asm`](pilot.asm) brings old versions up to date.

## Bars and jobs

**Everything anyone says is in [`quests.yaml`](quests.yaml)**, with the people, the bars and the jobs. Its first lines explain how to change it, and [`docs/QUESTS.md`](../../docs/QUESTS.md) has the whole format. Mistakes stop the build with a message that says how to fix them.

- **Every place has its own bar**, with its own picture and keeper. Up to three people sit in it. Who they are, and what they offer, depends only on the place and the day, so leaving and coming back changes nothing.
- **A pilot can hold three jobs.** Cargo and passengers take up tons in the hold. No job has a time limit.
- **Being paid.** Deliveries pay at their destination. Bounties and escorts pay at the next landing anywhere.
- **Failing** pays nothing, and the client's friends think less of the pilot: each faction that would have been pleased is displeased by twice as much. Giving a job up on the pause screen is failing it.
- **Escorts** cross one system, from where the job was taken. Raiders come in waves, and the pilot cannot land or jump until it is over.
- **A save knows a job by a hash of its name**, so jobs can be added, removed and put in another order. Renaming one makes it a new job. One that is no longer in the file is forgotten without blame.

## Standing

Each faction has an opinion of the pilot from -100 to 100. The levels are in [`standing.asm`](standing.asm). The pause screen shows words, never numbers.

- **It never fades.** Jobs, fighting a faction's enemies and bribes change it.
- **At -30 a faction's patrols attack**, and its ports refuse to land the pilot without a bribe. A bribe also mends a little of the damage, so there is always a way back. Independent ports take everyone.
- **At -60 it also sends hunters**, who are waiting at one arrival in six. Skimmers only do so at -90.
- **Skimmers start at -50** and never rise above 0. They can be brought to a truce, but not to friendship. Their ports ask everyone they dislike for a parking fee.
- **Friends of a faction** hear different greetings, and some jobs are only for them.

## Customs

Accord patrols sometimes scan a ship that carries cargo, and more often one with ferment or smuggled cargo. They trust pilots they adore. Flying away in time ends a scan. If they find something, the pilot can drop it and pay a fine, or run and be shot at.

A **hidden hold** is a part that carries 3 tons and takes a lot of space for that. If everything forbidden on board fits in it, customs find it one time in five.

## Later

**Quests.** Six missions for each major faction. The first two are open to everyone. The third commits the player and closes the rival lines. Each line has an ending, and play continues after it. They go in `quests.yaml` too.

**Maybe.** Capturing ships, hired wingmates, and escorts across several systems.

## Art

`node scripts/draw-galaxy.mjs` draws every picture in `art/` and writes `art.asm`. Edit the script, not its output. The bars are in `scripts/galaxy-bars.mjs` and the people in `scripts/galaxy-people.mjs`. The console cannot rotate images, so ships are drawn at 9 headings from up to right, and mirrored for the other 23.

Ships, planets and stations use palette entries 1 to 7 or 1 to 15 in place of real colors. The game adds an offset to pick a faction's or a planet's own colors.
