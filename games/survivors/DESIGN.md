# Slime Survivors: design

A horde game in the spirit of *Vampire Survivors*. The source is [`survivors.asm`](../survivors.asm) and this folder.

This page holds the decisions that the code cannot show. Tables of numbers live in the code, and are not repeated here.

## Idea

In every fantasy story, the slime is what beginners fight for experience. Here the player is the slime, and the whole guild has come to level up on it. It wants out of the meadow. After 10 minutes the crowd stands aside for the Hero, and whoever beats the Hero escapes.

The slime is cute and takes no part in the joke. The adventurers look like the heroes of their own story.

## Stages

| Stage | Contents | Status |
|---|---|---|
| 1 | A whole run: 5 weapons, 5 other upgrades, 20 waves, captains with chests, the Hero, sound and music | Built |
| 2 | 3 more weapons, 3 more upgrades, evolutions, coins and a shop, two more slimes, tuning | Next |

## Rules

- **One thumb is enough.** The player only moves. Weapons fire by themselves, and A is only for cards and menus.
- **How a weapon aims is part of what it is.** Spit goes to the nearest foe, spikes go the way the slime faces, droplets circle, the puddle stays, and geysers erupt under anyone on the screen. The pad has 8 directions, so aiming everything by facing would feel stiff.
- **Four weapons and four other upgrades** at most, with 5 levels each. Cards never offer what cannot be taken.
- **The game stops while cards are open,** and ignores the pad for the first moments, because a thumb is usually on it.
- **Touching drains health.** There is a limit to how fast, however many foes or waves touch at once, so a mistake leaves time to run.
- **Captains and warlords drop a chest,** which is three more cards.
- **A gem is never lost for lack of room.** It is added to one that is already lying there.

## The meadow

It is 256 pixels each way and wraps, which is the size of a tile map and the range of a byte. A foe left behind on one side comes back on the other. That is what makes it cheap to have 150 of them, and [`survivors.asm`](../survivors.asm) says how it is used.

Of the 256 sprites, foes have 150, gems 56 and shots 40.

## Balance

Three tests in [`survivors.rs`](../../crates/asm/tests/survivors.rs) help with it. One wins a whole run on every push. The others are run by hand. `balance` prints how ten runs go: five plans for upgrades, each with quick hands and with someone who looks around four times a second. `standing` prints how long a slime with finished weapons lasts if it stands still in each wave.

```sh
cargo test --release --test survivors -- --ignored --nocapture balance standing
```

- Quick hands should win with most plans.
- The other should win with a good plan, and otherwise last at least 5 minutes.
- Someone who stands still and never takes a weapon should be caught within the first minute.
- A finished slime may stand still and enjoy it for a minute or two. From the seventh minute, it has to move, whatever its weapons are.
- Droplets hurt more than they push. With a strong push, the ring is a wall that nobody gets through.
- The last upgrades should come around the eighth minute.

## Planned for stage 2

**Evolutions.** A weapon at its last level and the upgrade that belongs to it become something ridiculous, from a chest.

**Coins** come from captains and buy small permanent upgrades. The save has room for them after `save_escapes`.

**Slimes.** Three, each with its own first weapon. Two are unlocked by playing.

## Art

`art.asm` is text, and is edited by hand. Adventurers share one set of palette entries, and each kind has its own bank of colors, so a veteran is a rookie in better clothes.
