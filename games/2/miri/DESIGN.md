# Miri the Slime Girl: design

A platformer for Game Slime 2, with the console's mascot. She runs, melts into a ball, and skates.

This page holds the decisions that the code cannot show. Numbers that a test room can correct are first guesses until it has.

## Idea

**One girl, three ways to move.** Each is the best at one thing and bad at another, and she changes between them in the middle of a move.

| | Good at | Bad at |
|---|---|---|
| **On foot** | Exact jumps, stopping, turning around | Speed |
| **Ball** | Gaps, cracks, grates, rolling downhill, hitting things | Jumping, climbing |
| **Blades** | Speed, rails, long jumps, tricks | Stopping, small platforms |

**Flow is what the game is about.** Going fast has to feel wonderful, and staying fast has to be only just possible. Speed always runs out, and the next rail, slope or trick is what gives it back. A good run is one long save. Everything else on this page gives way to that.

**Trying things pays, and failing costs little.** The fun is the flow, and not getting skating right. So a mistake takes some speed and never stops her, whoever plays boldly gets more, and nobody has to do a trick to get on.

Deep Slime already is a game about exploring with a slime that squeezes through gaps. This one has stages with a start and an end, which get better the more often they are played.

## Story

Miri grew up as a little slime in a forest full of magic. Then **Grubbly Industries** came to bulldoze it and make products out of its energy. The attack fails, and in what it leaves behind Miri finds a pair of roller blades from the company's own factory. They become the way she gets around, and she sets out from the forest to the company's megafactory.

**Maximillion Grubbly** leads the company. He has built a machine that fills him with the energy of the forest. It keeps him young and makes him look wicked, and it is driving him mad. He has all the energy of a cartoon supervillain, and enjoys it. The game ends with him beaten and the megafactory destroyed.

- **It is a world of its own**, with no salt and nobody from the other games.
- **She has the blades from the first stage on.** She finds them in the opening, or some 20 seconds into a short first lesson.
- **The forest is on her side.** What haunts it is not a foe, because it is her home.
- **Short cutscenes between stages** tell most of it. One or two longer talks come at turning points inside stages.

## Miri

Young, spunky and very fashionable. [`miri.webp`](miri.webp) is the picture of her that sets the look:

<img src="miri.webp" width="320" alt="Miri, smiling with two peace signs, in front of a dark grid with neon hearts and speech bubbles">


| | |
|---|---|
| Skin | Mint green, shiny, with drops running down her neck and arms, and hatched violet blush under each eye |
| Hair | Long, wavy and made of slime. Teal, turning violet at the ends, which drip. One lock falls between her eyes with a violet tip, one curls up from the top of her head like a hook, and thick strands stick out to both sides and end in heavy drops |
| In her hair | On her right a violet pixel heart, a pink clip and a yellow star, on her left a violet pixel skull and another star. These are pixels even in the picture |
| Face | Large violet eyes with a pink heart in each, dark lashes, one small fang, and a very wide open smile that is violet inside |
| Clothes | A loose black shirt that leaves her shoulders bare, with a teal pixel slime between two pink hearts, and a black choker with a round violet smiley |
| How she stands | Head tilted, two peace signs |
| Around her | Dark blue and violet, with neon outlines in pink and teal, a thin grid, pixel hearts and stars, and speech in bubbles and small windows: `:3`, `uwu`, `slime life`, `hewo >:3c`. Her outline is dark, with a pink one around that |

As a ball she is the slime on her shirt.

## Controls

Two buttons and the cross are enough, because on a phone one thumb has all of the buttons.

| | On foot | Ball | Blades | On a rail |
|---|---|---|---|---|
| ◀ ▶ | Run | Roll | Skate, brake | |
| A | Jump, higher for longer | Hop | Jump | Jump off |
| ▼ | Become a ball, for as long as it is held | | The same, at the same speed | Drop off |
| B | Put on the blades, with a push | | Ground: push, when slow. Air: trick | Trick |

- **Holding B for half a second on the ground takes the blades off**, for climbing. It has to be pressed there, so the button of a trick that is still down when she lands does nothing. Standing still and hard hits take them off too.
- **B in the air on foot** puts on the blades too, so that she lands rolling.
- **Landing on a rail always puts on the blades.** Nobody should fall through one for being in the wrong form.
- **The ball stays a ball** while there is no room to stand up, even when ▼ is let go. After it, she is back on her blades if she still rolls fast, and otherwise on foot.
- **She is never quite still.** On foot she looks around and after 3 seconds sits down, the ball wobbles, and on her blades she rolls to and fro with her hands on her hips, until she does a handstand and the blades fly off. Any button ends it at once. There will be more of these. The sitting one is for the box.
- **Mercy, as in Deep Slime:** a jump still works some frames after an edge, and a press shortly before landing counts.

## Moving

- **Two kinds of physics.** In the air she has a speed in x and y. On the ground and on a rail she has one speed along it, which slopes add to or take from.
- **Ground is at most 45 degrees steep. Everything steeper is a rail**, loops as well. A rail is a list of points and she has a place on it, so a loop needs no special rules for walls and ceilings.
- **A steep slope that ends is a ramp.** She flies off it when she is fast, and stays on the ground when she is not.
- **Skating alone is not flow.** Holding a direction gets her to 4 pixels per frame and no further. Flow starts at 5, and the most is 8. Above 4 she slows down all the time, so from the top she has 2 to 3 seconds before it ends.
- **She starts and stops quickly.** Speed is something to keep, not to wait for: skating pace takes half a second, and braking from it a fifth.
- **A rail keeps her at the speed of skating** while the way she goes is held, and dips add to that.
- **A loop is a thrill and not a test.** In flow it makes her faster all the way around, and throws her out near the most she can go. At skating pace she feels how steep it is, and at a crawl it is barely possible, but it always works while the way is held. She can also jump past it.
- **Rails with gaps are what holds flow best:** a row of dips that end upward, 7 blocks apart, leaves time for a trick between any two. With one in each gap she stays well inside flow, and with different ones near the top. Clean jumps alone still keep her at its edge. One long rail is dull.
- **Speed must be readable.** She is a third of the way from the back edge of the screen when she is fast, so 213 pixels are ahead of her: 0.6 seconds at 6 pixels per frame, and under half a second at 8. So what is ahead shows itself early, with arrows, rails and rows of things to collect, and a fast route never has a blind drop.

## Tricks

- **A trick gives points and speed, and only when it is landed.** All that ended before she touches the ground pay out at once.
- **Three of them:** B alone is short, ◀ or ▶ against the way she goes makes it longer, and ▲ the longest. Longer ones give more of both. The longest just fits into a jump from flat ground.
- **Another trick than the last pays double**, and pushes more. That is what rewards trying things. Pressing B all the time works, but it is worth the least. Whether there is more to do with that button is open.
- **The chain is how flow counts.** Each trick and each rail adds 1 to it and is worth its points times the chain, up to 20 times. It ends when she has been out of flow for a while or is hit.
- **70% of a trick is enough to stay on her feet.** She stumbles, loses an eighth of her speed, and gets half of its points. The chain goes on.
- **Landing before that is a fall.** She is up again in under half a second with 60% of her speed and half of her chain. It never costs health.

## Health

- **She has 20 points of slime.** A usual hit takes 5, light ones 2, and the worst 10.
- **What she loses splashes off her** and is gone in half a second. It shows how bad it was, and cannot be picked up again.
- **Small glens fill her up.** They are common in the forest and rare in the factory, so the way in gets harder without foes that hit harder.
- **Checkpoints, and no lives.** With no slime left she starts at the last one. A fall takes 5 and goes back to safe ground.

## Slime

- **Gaps of one block** in walls are for rolling through.
- **Grates** in floors, walls and ceilings are thinner than she is. She flows through once she is a ball and pushes against one, but not at speed, so that a fast ball can roll over them.
- **A fast ball breaks things**, and so do blades, because stopping for a crate would spoil the run. Out of flow it costs a little speed.

## Stages

- **Six worlds of two stages, and each stage ends with a boss.** That makes 12 of both.
- **Keys open the boss.** Each stage has a few things to solve, reach or destroy before the way to its boss is open. They stand where the two routes meet, so that nobody has to go back for one.
- **Two routes that cross.** The high one has rails and ramps, and is fast. The low one has gaps and grates. Falling off the high one lands on the low one and not in a pit.
- **Three secrets in each stage**, and each needs a different form to reach it.
- **The clock counts up.** It is never a limit. The best time and the most points are kept.
- **Size:** up to 1,024 by 64 blocks of 16×16 pixels, one byte each in work RAM. That is 45 seconds at 6 pixels per frame, and some minutes for someone who looks around.
- **Text again.** A stage is made of pieces, one character for each block, as in Deep Slime's rooms. Edges get their tiles from their neighbors. Rails are lines and curves beside the text.

The worlds, from her home to the machine:

| World | Place | Glens |
|---|---|---|
| 1 | **The forest.** One part goes through an old library, abandoned and grown over, at full speed. Ghosts wander in it, and they help: they carry her flow on, and slow down or confuse whoever is after her | Everywhere |
| 2 | **The bulldozed edge.** Heavy machines at work, and plenty to ride on. It is a building site and not a graveyard: never bleak | Many |
| 3 | **Pipes and dams.** It is the 90s, so there is a sewer level. Four turtles who are very good at martial arts may live there, as a wink and with names and looks of their own | Some |
| 4 | **The company's town.** Industry, not offices or homes: towers of workshops, markets full of parts, cables, signs and neon, as in Shenzhen today | Few |
| 5 | **The refinery**, where minerals, trees and oil are ground down and boiled | One in each stage |
| 6 | **The megafactory.** Maximillion Grubbly waits at its end with the machine that drinks the forest's magic | Almost none |

## Drawing

- **2D, with hard pixels.** The world is tiles, and Miri and all others are sprites.
- **Sprites turn by themselves**, so she can lean with a slope or a loop without art for each angle, and stretch when she jumps, lands and melts.
- **Miri is drawn by a script** from a skeleton: a pose is a set of angles, and the script paints her over it. A new move is then a few poses and not a new drawing, and she looks the same in all of them.
- **Her hair is alive.** Its ends are sprites that follow her head a moment late, so it streams at full speed and wobbles when she stops.
- **Flow can be seen:** copies of her trail behind for as long as it lasts.
- **The 3D unit is for special moments**, such as a boss. The stages do not need it.

## Sound

FM and drums as in the other games, with a bass that small speakers can play. People who talk sing vowels as in Slime Wing. Its [`voices.asm`](../wing/voices.asm) moves to `shared` then.

## Plan

| Stage | Contents | Status |
|---|---|---|
| 1 | **A test room** with all three forms, slopes, rails, a loop, gaps, grates, tricks and things that hurt, but without real art or foes. It is on the page, and changes until moving through it is fun. She has art to try poses with, not her real look | Built, to be tuned |
| 2 | **Her look**: Miri in all three forms, as in her picture | Next |
| 3 | **One whole stage**, as good as the game will be: art, foes, keys, a boss, music, checkpoints, secrets, times | |
| 4 | **The first world**: its other stage, the map, saving, and the opening with its first lesson | |
| 5 | **The other worlds** and the ending | |
| 6 | **Racing a ghost** of the best run in each stage | |

The test room comes first because everything else depends on it. The sizes of gaps, jumps and slopes are in every stage, so they cannot change after stage 3.
