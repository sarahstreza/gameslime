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
| 3 | A manager: lineups, transfers, a budget, training, injuries, players who grow and age, and a board that can lose its patience, over many seasons | Built |

## A season

- **Every league goes on**, not only the one with the player's club. The results of the others come from how good the clubs are, and from chance. Each goal gets a scorer.
- **Any match can be skipped**, and only its result seen. Nobody has to play 22 matches to see how a season ends.
- **It is saved after every round.** A match that is left early has not happened, and waits. Whoever wants another try can have it.
- **Two clubs change places** between the divisions of a country, and the next season begins with the same club.
- **Only the results are kept.** Tables are worked out from them when somebody looks. [`season.asm`](season.asm) has what is saved.

## A manager

A season in which the players change. It has its own save, next to that of a season without a manager.

- **A page for each job, and no more.** The team sheet, transfers and the office are one press away from the next match, and nothing has to be done before playing it. Between two rounds, one page says who is hurt, who is back, who got better, and what came in.
- **Clubs exchange players.** Whoever comes takes the place of somebody of the same position, and the difference is paid. So every squad has 18 players and enough for each position, always, and nobody has to fill holes. Each round has other players to choose from, about as good as the club.
- **Money goes with the club.** What a match and a season bring is a part of what a player as good as the club is worth. A year is enough for one or two of those, for big clubs and small ones.
- **Tired players start with less breath**, get hurt more often, and count less in a match that is only worked out. Rest and training for fitness help. No more than three are hurt at once.
- **A red card costs the next match.** Whoever is out leaves the eleven by themselves, for the best on the bench. Coming back is up to the manager.
- **Players grow while young, and more when they play** or when their position is trained. From 31 they get worse, and at 36 somebody of 17 or 18 takes their place. Keepers have three more years.
- **Clubs keep their level.** Whoever comes from the youth is about as good as the one that place began with, so all of soccer neither rises nor sinks. When you change how players age, look at the mean of all of them over 30 years.
- **The board wants a rank that fits the squad.** Its trust moves with every result, and more at the end of a season. A loss against a much better club costs less. Without any trust left, the manager is sacked, and weaker clubs offer a job. With a lot of it, better ones do after the season.

[`manager.asm`](manager.asm) has all of it, with the numbers to turn.

## A match

- **Halves of 3 minutes**, which count as 45. Settings offer 2, 5 and 10.
- **All the rules are on, and the referee is lenient.** Offside, fouls and cards can each be turned off. Injuries belong to the manager.
- **Passes help.** Of whoever stands about where the stick points, the pass goes to the one with the freest way. Shots go between the posts unless the player shoots badly. Settings turn both down in two steps.
- **Whoever a pass is for goes to meet it**, wherever the stick points, because it still points where the pass went. The stick has them again with the first touch.
- **B defends by itself.** Held, it brings the player between the ball and the goal, and takes the ball when it is near enough. That is enough to defend. A and Y do more, and risk fouls.
- **The keeper thinks alone**, except that X sends them out, and that the pad plays them while they have the ball at their feet.
- **A keeper stops what a keeper should.** Nearly every ball from beyond 25 meters, chips over their head too, about seven of ten from 16 to 20, and half of those into a corner. When you change them, count over shots from many places, at both sides.
- **A shot that somebody only turns stays a goal of who shot.** An own goal is one that the other side kicked, headed or carried in.
- **The camera follows whoever runs with the ball**, not the ball, which jumps ahead of their feet and waits for them again. It follows the ball while that is free.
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
