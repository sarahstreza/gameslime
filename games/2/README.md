# Game Slime 2 programs

Game Slime 2 has everything but its link port so far. Build and run a program with:

```sh
cargo run --release -p slime-cli -- asm games/2/islands.asm
cargo run --release -p slime-cli -- run games/2/islands.slime --frames 420 --png islands.png
```

[`soccer.asm`](https://sarahstreza.github.io/gameslime/#soccer), [`miri.asm`](https://sarahstreza.github.io/gameslime/#miri), [`airlines.asm`](https://sarahstreza.github.io/gameslime/#airlines), [`wing.asm`](https://sarahstreza.github.io/gameslime/#wing), [`squadron.asm`](https://sarahstreza.github.io/gameslime/#squadron), [`chrome.asm`](https://sarahstreza.github.io/gameslime/#chrome) and [`islands.asm`](https://sarahstreza.github.io/gameslime/#islands) also run on the page. The others are older than the console's picture and draw with text in the debug log, which the second command prints. The pictures below are what they print; a test checks them. Each needs a font whose characters all have the same width.

## `soccer.asm`

*Slime FC*, a soccer game with the pace of FIFA from 2015 to 2022. Any two of 96 invented clubs from four countries meet in a quick match: against the console, a second pad, or with the console on both sides. Or one of them plays season after season, with tables, results and scorers of all eight leagues. All 22 players and three referees are on the pitch, always at 60 frames per second. It has offside, fouls, cards, free kicks with walls, penalties, throw-ins, substitutions, formations, replays and four cameras, and settings for most of it. Or somebody takes the job of a manager, over many seasons: transfers, training, injuries, players who grow and age, and a board that can lose its patience. [`soccer/DESIGN.md`](soccer/DESIGN.md) explains the decisions.

| Button | With the ball | Without it |
|---|---|---|
| Left stick or cross | Run, and aim | Run |
| B | Pass | Hold it to stay between the ball and the goal, and to take the ball when it is near |
| X | Pass ahead of somebody | Send the keeper out |
| Y | High ball, or a cross | Slide |
| A | Shoot: longer is harder and higher. With L2 it curls | Tackle |
| R or R2 | Sprint | Sprint |
| L2 | Shield the ball | Stay in front of them |
| L | | Switch to another player |
| START | Pause, with the team sheets and settings | Pause |

A, B and START skip an introduction or a replay.

The clubs, people, crests and pitch come from [`scripts/draw-soccer.mjs`](../../scripts/draw-soccer.mjs), and the crowd's voices from [`scripts/make-soccer-sounds.mjs`](../../scripts/make-soccer-sounds.mjs).

## `miri.asm`

*Miri the Slime Girl*, a platformer with the console's mascot. So far it is a test room: one of everything she can meet, in a row, to find out how moving should feel before there are stages. She starts on foot at the left. At the right end, ledges lead up to nine rails that go back over the whole room.

| Button | Does |
|---|---|
| ◀ ▶ | Run, roll or skate |
| A | Jump, higher for longer |
| ▼ | Be a ball, for as long as it is held. On a rail: drop off |
| B, on the ground | Put on the blades, with a push. Holding it for half a second takes them off, and so does standing still |
| B, in the air | On blades, a trick. Against the way she goes it is a longer one, and with ▲ the longest. Another trick than the last pays double |
| START, SELECT | Pause, and back to the start |

The upper bar is her slime and the lower one her speed. Right of its mark she is in flow: the bar turns pink and copies of her trail behind. Tricks give points and speed when she lands, and coming down a little early costs only some speed. A loop works at any speed, and in flow it makes her faster. Rails and tricks in a row count as a chain.

[`miri/DESIGN.md`](miri/DESIGN.md) says what the game will be. Its parts are in [`miri`](miri), and [`scripts/draw-miri.mjs`](../../scripts/draw-miri.mjs) draws its art.

## `airlines.asm`

*Slime Airlines*, a flight simulator with 30 pictures a second. Five planes, from a Sessile 172 to a Boring 747, take off from any of 4,504 real airports, and land again. A map of the whole Earth finds them. It flies by day and by night, in clouds, rain and fog. Controllers talk on real frequencies, with the phrases of real ones, and other planes take off and land between them. In low clouds an autopilot, beacons and landing beams show the way, and controllers with a radar lead to them. Eight short lessons teach all of it, and a logbook keeps what was done for the first time. The land has the heights, water, forests and cities of the real one. [`airlines/DESIGN.md`](airlines/DESIGN.md) explains the rules and the files that hold the world, and [`airlines/world/README.md`](airlines/world/README.md) how to change that world.

## `wing.asm`

*Slime Wing*, a space shooter in 3D. The slime in the jam jar flies low over salt flats, between pillars and through arches, with a wingmate on each side and a pepper mill of chrome at the end. The second mission is an open map: hills around a lake, five pumps to shoot in any order, dogfights, a carrier for repairs, and a tunnel at the end. The third goes through a belt of rock candy in space and over the deck of a frigate. In the fourth, tankers full of stolen milk cross an open map in space, and an ace waits for a duel. The last one is a battle over a station as large as a moon, and then a flight through its trench. Each of the five is a file of its own. [`wing/DESIGN.md`](wing/DESIGN.md) explains the rules and how to write a mission.

| Button | Does |
|---|---|
| Left stick or cross | Fly |
| A | Fire. The sight turns red when it locks on a target |
| B | Shoot a missile at what is marked |
| L, R | Roll, which throws shots back |
| L + R, in open missions | Barrel roll, which lets whatever is behind fly past. It needs a full afterburner and empties it |
| R2, L2 | Afterburner and brake |
| X | See from the cockpit |
| Y, on the title | Choose whether up climbs or dives |
| START, SELECT | Pause, and music on or off |

## `squadron.asm`

*Slime Squadron*, a shoot-em-up and the console's first game. A slime in a jam jar flies against the fleet of the salt: pretzels, chips, crackers, shakers and crystals, through a day, an evening and a night. The salt mill waits at the end. After it comes the next round, which is harder.

| Control | Does |
|---|---|
| Left stick or cross | Fly |
| A or R2 | Fire, for as long as it is held |
| B or L2 | Drop a bomb: it hurts every foe and dissolves all the salt in the air |
| START | Pause |
| SELECT | Turn the music off or on |

A blue bubble with goo in it makes the shots stronger, one with a bomb is a bomb, and the mill leaves a life. Another life comes at every 30,000 points. Losing a life makes the shots weaker by one step. Only the golden core in the slime can be hit: salt may touch the rest of the ship. It is hit when a grain meets the core on the screen. The best score stays when the console is off.

It is built from what the console does by itself:

| Part | With |
|---|---|
| Everything that flies: up to 366 things, 48 stars and 15 signs | Sprites, all of which can turn and grow |
| Glows, rings and flashes | Sprites added to the picture |
| The bar behind the mill's health | A sprite subtracted from it |
| A foe turning white when it is hit | Another palette for the same picture |
| Clouds, mountains and ground, each line at its own speed | One line table for each layer |
| Day, evening, night and storm | Palettes that fade from one to the next |
| Brass, bass, strings and bells | FM on 7 synth channels, with the echo |
| Drums | Sample channels |
| Effects | 4 synth and 4 sample channels of their own, louder on the side where something happens |

The game changes only a copy of the sprite table and copies it to the hardware at the start of the vertical blank. So it can work through the whole frame, not only the blank. The fullest sky takes a third of that.

Its parts are in [`squadron`](squadron), and [`scripts/draw-squadron.mjs`](../../scripts/draw-squadron.mjs) draws its art.

## Sound for any game

| File in [`shared`](shared) | Has |
|---|---|
| `notes.asm` | The names of the notes |
| `sound.asm` | Macros for instruments, and effects that come from a place on the screen |
| `instruments.asm` | A brass lead, a soft lead, a bass, a pluck, strings, a bell and an electric piano |
| `music.asm` | A player for songs with up to 8 voices, and drums |
| `sounds` | Drums, blasts and breaking glass, made by [`scripts/make-sounds.mjs`](../../scripts/make-sounds.mjs) |

The comment at the top of each file explains how to use it. Slime Squadron's [songs](squadron/songs.asm) and [effects](squadron/sounds.asm) are examples. To listen to a program without a browser, `slime run` with `--wav sound.wav` writes what it plays.

## `chrome.asm`

A chrome slime hops among columns at sunset, while a golden snake and three lamps go around it. The left stick or the cross moves the camera, and A makes the slime hop. It shows what the 3D unit does:

| Part | With |
|---|---|
| The slime and the snake | Shiny materials, which reflect a picture of the sky, the columns and the floor. It stands still while the camera and the slime move |
| The lamps in the chrome | That picture is drawn anew each time, with the lamps where they are now |
| The snake's bends | One mesh with 16 parts, each hanging on the one before it |
| Light on the floor, the columns and the snake | A base light, a sun and three lamps that move |
| The haze in the distance | Fog in the color of the horizon |
| The polished floor | Everything that stands on it is drawn upside down first, and then a floor that lets it shine through |
| The glow around the lamps | Squares that face the camera, added to the picture |
| Marble that does not shimmer far away | Smaller copies of its texture |

Every picture is ready in time, 60 times per second, and the unit takes up to 303 of the 320 lines that a frame has. So this is about as much as it can draw at that speed.

[`shared/scene.asm`](shared/scene.asm) has macros that write lists for the 3D unit, and a routine that starts them. It also keeps the longest time that a list took. [`scripts/draw-chrome.mjs`](../../scripts/draw-chrome.mjs) makes the models and textures.

## `islands.asm`

A flight over islands that the console makes up itself, and draws while it does. It uses all four layers:

| Layer | Shows | With |
|---|---|---|
| 0 | The sky | Direct color, one pixel wide and repeated |
| 1 | Clouds, which are the islands in other colors | A line table, added to the sky |
| 2 | The sea and islands, 512×512 pixels that repeat | A line table, mixed with the sky by a fog that a line interrupt thins out |
| 3 | A glider | Turned and enlarged by a transform |

[`shared/floor.asm`](shared/floor.asm) fills both line tables. Any program can use it for a floor or a ceiling that goes into the distance.

## `balls.asm`

Physics: 20 balls of three sizes and weights fall into a room, bounce off its sides and knock each other about. The physics runs 60 times per second in the vertical blank interrupt. After one second, and at rest:

```text
  ... . . . . . . . . . . . . . . . . . . . . . . . . . . . ...
  . ..                                                    ..  .
  .   ..                                                ..    .
  .     ..                                            ..      .
  .       ..                                        ..        .
  .         ..                                    ...         .
  .           .. #*                             ...           .
              @@@@$*=:.......$..................
  .          *###**=;~.    $@@@$#*=     $@$$*= .              .
             ;===;:~,..  #@@@@$$#*=;$@@$*=$$#!=~
  .           .,,.....@@@@$$#*=*!=;$@@$#*=~@@@$#*=            .
  .            @@@$#@@@@@@$$#*!=::=***!=;~,.@$##!=:,          .
  .           !##*#$$@@$$$##*!=;:-.~:~~-...##*!=;:-.          .
  .            ::~*######**!!=;:~,.. .....===;:~-,..          .
                 .!!***!!!==;:~-,..*!@#*=-,-,,.....
  .              $:;;;;;;;:~~-,....#*$@@@@$#!;...,  $$*       .
  .           @@@@@--~~~--,,......#*$@@@$$#*!;~~,#@@@$#!;.    .
  .         #$@@@$$#.............*!!####**!=;:-..*##**=;~.    .
  .         *#####**!=;:.....====;;;=!!==;::-,.. :;;;:~,..    .
  .         =!!!!!==;:~-... -~~~~--,-~~~~-,.....  .......     .
  .         ~:$#:::~-,....  $#*...............;~              .
  .        $@@@$*=:......@@@@$#*!:~-,..=!!!=;:-..             .
  .        *##*!=:-.....#$$$##*!;~,.....-~~-,...              .
  .        :;;:~-...    !!*!!=;:~,.       ....  ..            .
  .         ......      -:::~~-,...               ..          .
  .       ...             .......                   ..        .
  .     ..                                            ..      .
  .   ..                                                ..    .
  . ..                                                    ..  .
  ..                                                        ...
  . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . .
```

```text
  ... . . . . . . . . . . . . . . . . . . . . . . . . . . . ...
  . ..                                                    ..  .
  .   ..                                                ..    .
  .     ..                                            ..      .
  .       ..                                        ..        .
  .         ..                                    ...         .
  .           ..                                ...           .
                ................................
  .              .                             .              .
                 .                             .
  .              .                             .              .
  .              .                             .              .
  .              .                             .              .
  .              @@#     $$#*     @@@$#!       .              .
                ##*!:$@@@@@$##*=:$@$$#*=;-@$#* .
  .            $@$!.$@@@@@$$#*!=;~**!=;:-.@$#*!;-             .
  .           $$#*=#$$$$$##**!=;:-,::~-...##*@@@$#!:          .
  .           ;;;~=*******!!=;:~-,.....$@@$#*=$$#*!;-         .
  .        $@@$*$$#;======;;:~-,...$$$@@@@$#*!;~!;:-..        .
  .       $@$$#!;-$-~::::~~--,.....@*$$$$##*!=:-.-,..         .
  .      =***!=:-.#*...,..........$$!!**!!=;;~-.....          .
  .       ~~~-,...!!=;~........####*~:;;::~~-....@$*=         .
  .       ;=....==;::-,.....@@@@$#*=;..,,.......@$#*!;~       .
  .        ~:::::~~-,.... #@@@@$#*!=:-,......####*!=;:-.      .
  .         .@@@$*=..... =*####**!=:~,..$@@@#*;!==;:~,..      .
  .       .*$$$#*!;~.    ~=!!!==;:~-...#$$$#*=:-~-,....       .
  .     .. =!!!=;:-..     -~~~~~-,.... !!!!=;~,...... ..      .
  .   ..    -~--,...        ........   .-~-,....        ..    .
  . ..        ....                        ...             ..  .
  ..                                                        ...
  . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . .
```

## `donut.asm`

A spinning donut with a light on it, at about 10 pictures per second. It has 10,000 points and a depth buffer.

```text
                       @ @@@@$@@@@@@@@@@@@
                  $$$$$$$$*$$$$#$#$$$$*$$$$$$$$
               $$$$#$*#$$$!#=#=##=#!#$##*######$$#
            ####*#!##=#=*#*#:#:#:**:*;**=*#**#*######
          #####!*#=*;****~*-**!*-!-!!~!!:!*;*!=!*******
        #********;!!~*-!,!!==.==.=.==,==-=!:!!!;=!!!!***
      ******!*!!~=!-!,==.=.;;.;.;;.;;.;;.;;;====;===!=!!!
     !*!!!!!;==~=-==;;;.;.::.::.::.::~:::.::::;;;;;;===!==
    !!!=!====;;;;;;::.::~~~.~~~-~-.----~~~.~~~:~::;:;;;;==
    =====;=;;:::,::~~~~---.--.,,,,.,,,,,,.------~~:~::;:;;;
   ;==;;;;;::~:~~~---,-,.,,..................,,,-----~~~:::
   ;;;;::::~~-~---,,,............................,,-,--~~~:
   :::~:~~~--,--,..................................,.,----~
   :::~~---,,,,.......................................,,--
   ~~~-~--,,...............          ;~................,,,
    ----,,,.............,;!*!   *##*!=~..................
    ,,,,,...............-:!*#$$@@$$#*!;~,...............
     ,..................~;=*##$$$$$#*!;:~,,............
       ...............,-~;=!**#$###*!!=;~--,.........
        .............,--:;=!!!*****!!=;::~--,.....
           ..........,-~~:;;=!!!!!===;:~--,....
              .......,,,--~:::::::~~--,,....
                   ..................
```

## `knot.asm`

A speed test. The CPU turns 1,000 points in 3D and finds where each is on the screen in 147 lines, of the 320 in a frame.

```text
                           -=====
                        ----    +++
                       :-         ++
                      ::           +
                     ::            ++
                     :              +        -----====
                    .:               +  ------       ===++
                    .                +::-                ++
                    .            --::+                    +*
                    . ------------   ++                    **
                -------               +                     o
              ---    .                ++                    o
             --      ..                +=                  o
           --         .                 ===               oo
           -          ..:                 ==             oo
          --            ::                 ==           ##
          -              ::--               =         ###
          -                +=                =      ###
           -               ++                =   ###
           --               +**              ####
            -                 ***oooooooo#####
             --                            ==
              --                          ==
               ---                      ===
                  ---                 ===
                    ----===     ======
                          =======
```

## `mandelbrot.asm`

The Mandelbrot set, in 13 frames.

```text
                        .................................
                    ...........................,,............
                 ..............................,::,,,...........
              ................................,,,:=:,,.............
            ................................,,::;##*:,,..............
          ...............................,,,,,;@@@@@#;,,...............
         ............................,,,,,,,::;@@@@@x:,,,,,,,,.........
        ...........................,,:==+:;%#@@@@@@@@####:,,:+:,.......
      ...........................,,,,:#@@#@@@@@@@@@@@@@@@#+@@#;,.......
     ..........................,,,,:+;#@@@@@@@@@@@@@@@@@@@@@*:,,,......
     ..............,,;,,,,,,,,,,,,,:+#@@@@@@@@@@@@@@@@@@@@@@@#:::......
    ...............,,==%;::#;::::::=@@@@@@@@@@@@@@@@@@@@@@@@@@@+,,.....
    ..............,,,:;%@#@@@@##;;%@@@@@@@@@@@@@@@@@@@@@@@@@@@#;,......
   .............,:,::;@@@@@@@@@@@=#@@@@@@@@@@@@@@@@@@@@@@@@@@@@:,......
   ......,,,,,,,,:====@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@:,.......
   x####@#########@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@#;:,,.......
   ......,,,,,,,,:====@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@:,.......
   .............,:,::;@@@@@@@@@@@=#@@@@@@@@@@@@@@@@@@@@@@@@@@@@:,......
    ..............,,,:;%@#@@@@##;;%@@@@@@@@@@@@@@@@@@@@@@@@@@@#;,......
    ...............,,==%;::#;::::::=@@@@@@@@@@@@@@@@@@@@@@@@@@@+,,.....
     ..............,,;,,,,,,,,,,,,,:+#@@@@@@@@@@@@@@@@@@@@@@@#:::......
     ..........................,,,,:+;#@@@@@@@@@@@@@@@@@@@@@*:,,,......
      ...........................,,,,:#@@#@@@@@@@@@@@@@@@#+@@#;,.......
        ...........................,,:==+:;%#@@@@@@@@####:,,:+:,.......
         ............................,,,,,,,::;@@@@@x:,,,,,,,,.........
          ...............................,,,,,;@@@@@#;,,...............
            ................................,,::;##*:,,..............
              ................................,,,:=:,,.............
                 ..............................,::,,,...........
                    ...........................,,............
                        .................................
```

## `hello.asm`

The smallest useful program.
