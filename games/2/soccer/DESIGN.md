# Slime FC: design

A soccer game with the pace of the FIFA games from 2015 to 2022: a little arcade, easy to pick up, and grounded in how it moves and how it is shown. The source is [`soccer.asm`](../soccer.asm) and this folder.

This page holds the decisions that the code cannot show. Tables of numbers live in the code, and are not repeated here.

## Tone

People play, not slimes. It should look like a match on television in 1996, on a console that cost far too much. The slimes only pay for it: they are on the boards around the pitch.

## Names

Countries are real. **Clubs, towns, leagues, crests and players are invented**, and no name or crest may come close to a real one. When you add one, look for a real club with that name, or with those colors in that pattern in the same country. [`soccer-clubs.mjs`](../../../scripts/soccer-clubs.mjs) has them all.

There are four countries with two divisions of 12 clubs: 96 clubs with 18 players each.

## Stages

| Stage | Contents | Status |
|---|---|---|
| 1 | A match with all its rules and its presentation, between any two clubs, against the console, somebody else or by itself | Built |
| 2 | A season: 22 matches, results of all the others, tables, promotion and relegation, saved | Built |
| 3 | A manager: lineups, transfers, a budget, training, injuries, players who grow and age, and a board that can lose its patience, over many seasons | Planned |

## A season

- **Every league goes on**, not only the one with the player's club. The results of the others come from how good the clubs are, and from chance. Each goal gets a scorer.
- **Any match can be skipped**, and only its result seen. Nobody has to play 22 matches to see how a season ends.
- **It is saved after every round.** A match that is left early has not happened, and waits. Whoever wants another try can have it.
- **Two clubs change places** between the divisions of a country, and the next season begins with the same club.
- **Only the results are kept.** Tables are worked out from them when somebody looks. [`season.asm`](season.asm) has what is saved.

## A match

- **Halves of 3 minutes**, which count as 45. Settings offer 2, 5 and 10.
- **All the rules are on, and the referee is lenient.** Offside, fouls and cards can each be turned off. Injuries belong to the manager.
- **Passes help.** Of whoever stands about where the stick points, the pass goes to the one with the freest way. Shots go between the posts unless the player shoots badly. Settings turn both down in two steps.
- **B defends by itself.** Held, it brings the player between the ball and the goal, and takes the ball when it is near enough. That is enough to defend. A and Y do more, and risk fouls.
- **The keeper is never controlled**, except that X sends them out.
- **Levels change the console's players, not the rules.** They run slower, aim worse, try the ball less often and look less often than their numbers say. In a match between two consoles both have the usual level.
- **A match between two consoles must look like soccer.** When you change how players think, watch one, and count goals, shots and passes over several. [`minds.asm`](minds.asm) and the tables in [`squads.asm`](squads.asm) have what to turn.

## The pitch

Meters and seconds everywhere. The pitch is 105 by 68, with the middle at 0. `x` goes along it, `z` across it, away from the main camera, and `y` up. Angle 0 looks along `z` and grows toward `x`.

There are 25 people in one table: 0 to 10 and 11 to 21 are the teams, whose first is the keeper, 22 is the referee and the last two are at the lines.

## Sixty pictures per second

Everything moves at 60 frames per second, always. A test puts all 25 people into the picture around the ball, with each camera, and fails when the 3D unit needs more than 290 of its 320 lines.

- **People come in three models**, fine, usual and plain, chosen by their size on the screen. When all those in the picture would cost too much, everybody gets a plainer one, before anything is late. [`people.asm`](people.asm) decides.
- **The crowd is a picture**, and another one when it cheers.
- **The menus are drawn once** and shown until something changes. Drawing a whole page takes the CPU into a second frame. The 3D picture behind it waits for that frame, and the music does not.

## People

A body has 11 parts, each with a joint. A move is a list of poses. In every frame each part goes half of the way to where the move wants it, so one move flows into the next. [`soccer-people.mjs`](../../../scripts/soccer-people.mjs) has both. To add a move, add a clip there and an `ACT_` in [`people.asm`](people.asm).

What somebody wears are colors of the palette, which the match loads for the two clubs. If their shirts are too much alike, the visitors wear their other ones.

## Sound

The song is on the title and in the menus. During a match there is only the crowd, which gets louder with the ball near a goal. [`make-soccer-sounds.mjs`](../../../scripts/make-soccer-sounds.mjs) makes the crowd out of voices that nobody recorded.
