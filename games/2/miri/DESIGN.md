# Miri the Slime Girl: design

A platformer for Game Slime 2, with the console's mascot. She runs, melts into a ball, and skates. The source will be in this folder.

Status: **draft**. Nothing is built. This page has a proposal for everything, so that there is something to disagree with. [What is not settled](#not-settled) is listed at the end.

## Idea

**One girl, three ways to move.** Each is the best at one thing and bad at another, and she changes between them in the middle of a move. A stage is fun when the player keeps changing.

| | Good at | Bad at |
|---|---|---|
| **On foot** | Exact jumps, stopping, turning around | Speed |
| **Ball** | Gaps, cracks, grates, rolling downhill, hitting things | Jumping, climbing |
| **Blades** | Speed, rails, long jumps, tricks | Stopping, small platforms |

Deep Slime already is a game about exploring with a slime that squeezes through gaps. This one is about flow: stages with a start and a goal, which get better the more often they are played.

## Controls

Two buttons and the cross are enough, because on a phone one thumb has all of the buttons.

| | On foot | Ball | Blades | On a rail |
|---|---|---|---|---|
| ◀ ▶ | Run | Roll | Skate, brake | |
| A | Jump, higher for longer | Hop | Jump | Jump off |
| ▼ | Become a ball, for as long as it is held | | The same, at the same speed | Drop off |
| B | Put on the blades, with a push | | Ground: push. Air: trick | Trick |

- **Nothing takes the blades off but standing still.** They go away when she stops. A button for it would be pressed by accident when a trick comes a moment late, and that would end the run.
- **B in the air on foot** puts on the blades too, so that she lands rolling.
- **Landing on a rail always puts on the blades.** Nobody should fall through one for being in the wrong form.
- **The ball stays a ball** while there is no room to stand up, even when ▼ is let go. After it, she is back on her blades if she still rolls fast, and otherwise on foot.
- **Mercy, as in Deep Slime:** a jump still works some frames after an edge, and a press shortly before landing counts.

## Moving

First guesses, for the test room to correct. Blocks are 16×16 pixels, and the screen is 20 by 15 of them.

| | Value |
|---|---|
| Size on foot and on blades | About 40 pixels high, so gaps of 1 or 2 blocks stop her |
| Size as a ball | 14×14, for gaps of 1 block |
| Speed on foot | 2.25 pixels per frame |
| Speed on blades | 6, and 7.5 for a while after a trick or a push |
| Jump | 4 blocks high |

- **Two kinds of physics.** On foot and in the air she has a speed in x and y. On blades, on a rail and as a rolling ball she has one speed along the ground, which slopes add to or take from.
- **Ground is at most 45 degrees steep. Everything steeper is a rail**, loops as well. A rail is a list of points and she has a place on it, so a loop needs no special rules for walls and ceilings.
- **Speed must be readable.** She is a third of the way from the back edge of the screen when she is fast, so 213 pixels are ahead of her. That is 0.6 seconds at 6 pixels per frame, and under half a second at 7.5. So what is ahead of a fast player shows itself early, with arrows, rails and rows of things to collect, and a fast route never has a blind drop.

## Tricks

- **Tricks are fuel.** Each one that ends before she lands adds to a push that she gets on landing. There are no points, so there is one reason to do them and it is felt at once.
- **Three of them:** B is short, ◀ or ▶ with B is longer, ▲ with B is the longest. The longer, the bigger the push. ▼ is free for the ball.
- **Landing in the middle of one is a wipeout:** she splats, gets up and has lost her speed. It never costs health.

## Slime

- **Gaps of one block** in walls are for rolling through.
- **Grates and cracks** in floors, walls and ceilings are thinner than she is. She flows through on her own once she is a ball and pushes against one.
- **Falling or rolling as a ball hurts foes**, and so does landing on them on foot. On blades at full speed she knocks small ones aside, because stopping for them would spoil the run.

## Stages

- **Two routes that cross.** The high one has rails and ramps, and is fast. The low one has gaps and grates, and has the secrets. Falling off the high one lands on the low one and not in a pit.
- **Three hidden things in each stage**, and each needs a different form to reach it.
- **Three hits, checkpoints, and no lives.** A fall costs one hit and goes back to the last safe ground.
- **The clock counts up.** It is never a limit. The best time is kept.
- **Size:** up to 1,024 by 64 blocks, one byte each in work RAM. That is 45 seconds at full speed without a stop, and some minutes for someone who looks around.
- **Text again.** A stage is made of pieces of up to 64 blocks across, one character for each block, as in Deep Slime's rooms. Edges and corners get their tiles from their neighbors. Rails are points beside the text.

## Drawing

- **2D, with hard pixels.** The world is tiles, and Miri and all others are sprites.
- **Sprites turn by themselves**, so she can lean with a slope or a loop without art for each angle, and stretch when she jumps, lands and melts.
- **Miri is drawn by a script** from a skeleton: a pose is a set of angles, and the script paints her over it. A new move is then a few poses and not a new drawing, and she looks the same in all of them.
- **Her hair is alive.** It is a few sprites that follow her head a moment late, so it streams at full speed and wobbles when she stops.
- **Four layers:** a sky, a far and a near background at different speeds, and the stage. Signs and numbers are sprites.
- **The 3D unit is for special moments**, such as a boss. The stages do not need it.

A picture of 48×48 pixels takes 2,304 bytes, so 120 of Miri take 270 KB of the 2 MB of video RAM. The map of a layer is at most 128 tiles wide, so stages load their columns while she moves.

## Sound

FM and drums as in the other games, with a bass that small speakers can play. If the story has people who talk, they sing vowels as in Slime Wing. Its [`voices.asm`](../wing/voices.asm) moves to `shared` then.

## Story

Being written. The game needs these from it, and nothing above depends on them:

- Who Miri is, how she looks, and what she wants
- What the places are, since each gives a world its look and its one new idea
- Who is in the way: small foes, bosses and whoever is behind it
- What the hidden things are, and what lies around everywhere to collect
- How it is told: talking before and after stages, or without words
- Whether it is the world of Slime Wing, with its salt

## Plan

| Stage | Contents | Status |
|---|---|---|
| 1 | **A test room** without art or foes: all three forms, slopes, a rail, a loop, gaps and grates, tricks. It goes on the page, and changes until moving through it is fun | Next |
| 2 | **Her look**: Miri in all three forms, from the script | |
| 3 | **One whole stage**, as good as the game will be: art, foes, music, checkpoints, hidden things, times | |
| 4 | **The first world**: its other stages, its boss, the map, saving, and how the story is told | |
| 5 | **The other worlds** and the ending | |
| 6 | **Racing a ghost** of the best run in each stage | |

The test room comes first because everything else depends on it. The sizes of gaps, jumps and slopes are in every stage, so they cannot change after stage 3.

Tests, as for the other games: every picture is ready in time, each form fits through what it should and nothing else, no place in a stage is a trap, and a player in the test finishes every stage.

## Not settled

| Question | Proposal |
|---|---|
| Which console, and 2D or 3D | Game Slime 2, in 2D |
| How the blades go on and off | B, and standing still |
| How long the blades last | As long as she moves |
| Whether she has the blades from the start | Yes, all three forms |
| What tricks are for | Speed only, no points |
| What happens to someone who is hit | Three hits, checkpoints, no lives |
| How fast it is | 6 pixels per frame, by feel in the test room |
| How large the game is | 4 worlds, each with 3 stages and a boss |
| How she looks, and whose world it is | From the story |
