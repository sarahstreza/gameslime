# Slime Maker reference

Status: **the compiler is built**. The page to make games on comes next.

Slime Maker makes Game Slime games without assembly. A **project** is one text file that holds a game's rooms, objects, pictures, sounds and scripts. The compiler turns it into a program, and the [assembler](ASM.md) turns that into an ordinary cartridge.

This page covers the project file and its script language. A test builds every example on it. An example that starts with `slime maker 1` is a complete project. The others are fragments.

## Running it

`slime make game.maker` writes `game.slime`, the cartridge, and `game.map`, which lets a [stop report](SPEC.md#when-the-machine-stops) name the line of the project. With `--asm` it also writes `game.asm`, the whole program, to read or to learn from.

If there is any error, no file is written. There are no warnings.

## A complete project

```maker
slime maker 1

game
  title Slime Walk
  id slimewlk
  start Meadow
  variable coins = 0

object Player
  image Slime
  behavior platformer jump=3
  script
    on update
      if pressed(A) and on_ground
        play(Jump)

    on touch Coin
      coins += 1
      remove(other)
      write(0, 0, "COINS ", coins)

image Slime
  size 8
  colors g=46 k=16
  picture
    ..gggg..
    .gggggg.
    gggggggg
    ggkggkgg
    ggkggkgg
    gggggggg
    gggkkggg
    gggggggg

tile Grass
  type solid
  colors g=76 d=94
  picture
    gggggggg
    gggggggg
    dgdgdgdg
    dddddddd
    dddddddd
    dddddddd
    dddddddd
    dddddddd

tile Coin
  colors y=220
  picture
    ........
    ..yyyy..
    .yyyyyy.
    .yyyyyy.
    .yyyyyy.
    .yyyyyy.
    ..yyyy..
    ........

sound Jump
  wave pulse
  note C4
  slide 0.5

room Meadow
  background 117
  tiles #=Grass o=Coin
  map
    ................
    ................
    ................
    ................
    ................
    ................
    ................
    ................
    ................
    ................
    ......o.o.......
    ................
    ................
    ................
    ################
    ################
  place Player 16 104
```

[`games/meadow.maker`](../games/meadow.maker) is a larger one to start from, with two rooms, enemies and a lift.

## The project file

- The first line is `slime maker 1`.
- Each **section** starts at the left with its type and name, as in `object Player`. Its details go under it, indented by 2 spaces. Sections can be in any order, and can name things from later ones.
- A name has letters, digits and `_`, and starts with a letter. Capital and small letters are different. Two things of the same type cannot share a name.
- Blank lines are ignored. Only scripts can have comments.
- Tabs are an error.

| Section | How many | What it is |
|---|---|---|
| `game` | 1 | The title and other facts about the whole game |
| `room` | 1–100 | A map of tiles, and the objects that start in it |
| `object` | Up to 100 | Something that moves, touches things or has a script |
| `image` | Up to 100 | One or more pictures for objects |
| `tile` | Up to 255 | An 8×8 picture that rooms are made of |
| `sound` | Up to 100 | A sound effect |

### Game

| Line | Needed | Meaning |
|---|---|---|
| `title My Game` | Yes | Up to 32 bytes |
| `id my-game` | Yes | 1–8 lowercase letters, digits, `-` or `_`. Never change it once the game is out |
| `start Meadow` | Yes | The room that the game starts in |
| `variable coins = 0` | No | A variable that every script shares, and its first value |

### Pictures

`colors` gives characters a meaning, and `picture` draws with them, one row on each line. A `.` is always empty. The numbers are [colors of the palette](ASM.md#png-files), 1–255.

An **image** is square, and takes these lines:

| Line | If left out | Meaning |
|---|---|---|
| `size 16` | 16 | 4, 8, 16 or 32 pixels |
| `speed 8` | 8 | How many frames each picture shows, 1–255, or 0 to stay on one |
| `colors g=46 k=16` | | Can be repeated |
| `picture` | Needed | Repeat it to animate, up to 64 times |

A **tile** has one picture, and these lines:

| Line | If left out | Meaning |
|---|---|---|
| `type solid` | `empty` | `empty` things can be walked through. `solid` ones stop objects that have a behavior. A `platform` stops only what falls on it from above |
| `colors g=46 k=16` | | Can be repeated |
| `picture` | Needed | 8 rows of 8 |

All images share about 56 KB of video RAM. A 16×16 picture takes 256 bytes.

### Sounds

```maker
sound Laser
  wave saw
  note C6
  slide -1.5
  decay 15
  length 15
```

| Line | If left out | Meaning |
|---|---|---|
| `wave pulse` | `pulse` | `pulse`, `triangle`, `saw`, `sine` or `noise` |
| `pulse 128` | 128 | Shape of a pulse wave, 0–255. 128 is an even square |
| `note C4` | `C4` | `C0` to `G9`. A sharp is `F#4` |
| `slide 0.5` | 0 | Semitones added each frame, −24 to 24 |
| `attack 0` | 0 | Frames to reach full volume |
| `decay 20` | 20 | Frames to fall to the sustain level |
| `sustain 0` | 0 | Level held until the sound is let go, 0–255 |
| `release 0` | 0 | Frames to fall silent after that |
| `length 20` | 20 | Frames until the sound is let go, 1–255 |
| `volume 160` | 160 | 0–255 |

Two sounds can play at once. A third takes the place of the older one. The other channels are kept for music, which is not built yet.

### Objects

| Line | If left out | Meaning |
|---|---|---|
| `image Slime` | None | What it looks like at first. An object without one cannot be seen, but its script runs |
| `box 2 4 12 12` | Fits the image | The part that touches things: left, top, width and height in pixels |
| `depth front` | `normal` | `behind` the tiles, `normal`, or in `front` of all other objects |
| `behavior walker` | None | How it moves; see below |
| `variable lives = 3` | | A variable of its own, and its first value. A room can give each object another |
| `script` | None | See [Scripts](#scripts) |

The box fits what is drawn in the image's first picture, with equal margins left and right. An object without an image has a box of 8×8.

**Behaviors.** An object can have `solid` and one other.

| Behavior | Settings, if left out | What it does |
|---|---|---|
| `platformer` | `speed=1 jump=3 gravity=0.15` | Left and Right walk. A jumps from the ground |
| `walker` | `speed=1` | Walks in all directions, seen from above |
| `patrol` | `speed=0.5 gravity=0.15 edges=turn` | Walks back and forth, turning at walls and at the edge of a drop. `edges=fall` walks off |
| `falls` | `gravity=0.15` | Falls and lands |
| `solid` | | Stops other objects, and carries those that stand on it when it moves |

- Speeds are in pixels per frame, 0 to 8, and there are 60 frames in a second. Gravity is added to the downward speed each frame, which stops growing at 5.
- **Only objects with a behavior that moves them are stopped by walls.** Others, including those that are only `solid`, go through everything.
- The left and right sides of a room are walls. Its top and bottom are open, except to a `walker`.
- An object that leaves a room at the left, right or bottom is removed. At the top, it can go 64 pixels past the edge.

### Rooms

| Line | If left out | Meaning |
|---|---|---|
| `background 117` | Black | The color behind everything, 0–255 |
| `follow Player` | None | The camera stays on the first object of this type |
| `tiles #=Grass o=Coin` | | What the characters of the map mean. Can be repeated |
| `map` | Needed | One character for each tile, 16–64 across and 16–64 down. The screen shows 16×16 |
| `place Player 16 104` | | An object, and the left and top of its image in pixels |

- `place` can also set the object's variables, as in `place Door 80 96 leads_to=Cave`. The object needs a `variable` line for each.
- Up to 64 objects can exist at once. Those placed later are drawn on top.

## Scripts

A script belongs to an object, and every object of that type runs it for itself. It says what happens **on** something:

| Line | Runs |
|---|---|
| `on start` | Once, when the object appears. By then, every object that the room starts with is in place |
| `on update` | Every frame, after the object's behavior chose its speed and before it moves |
| `on touch Coin` | When it begins to touch an object or a tile. It must stop touching before this runs again |
| `on timer` | When `timer` counts down to 0 |
| `on leave` | When it leaves the room, just before it is removed |
| `to bounce` | When another part of the same script says `bounce()` |

```slime
on start
  timer = 60          # a second

on timer
  bounce()
  timer = 60

# Other parts can use this too.
to bounce
  speed_y = -3
```

- Lines that belong to another line go under it, indented by 2 spaces.
- `#` starts a comment.
- A line can have up to 100 words and marks, and an `if` up to 100 `else` lines.
- Solid things are touched from beside them, since nothing can get inside. All others must overlap.

### Statements

| Written | Does |
|---|---|
| `x = 5` | Sets a variable |
| `x += 1` | Also `-=`, `*=` and `/=` |
| `if`, `else if`, `else` | Chooses |
| `while lives > 0` | Repeats as long as something is true |
| `repeat 10` | Repeats a number of times |
| `stop` | Leaves this part of the script |
| `play(Jump)` | Does something: see [What scripts can do](#what-scripts-can-do) |

```slime
on update
  if held(Up) and touching(Player)
    speed_y = -1
  else if y > 100
    speed_y = 0
  else
    speed_y += 0.1

  repeat 3
    spawn(Spark, x + random(16), y)
```

### Numbers

- A number goes from −32,768 to 32,767 and can have a fraction, in steps of 1/256. So 0.1 is really 0.1015625.
- A result that is too large wraps around: 32,767 + 1 is −32,768.
- `7 / 2` is 3.5. Use `whole(7 / 2)` to get 3.
- `a % b` is the remainder, and is never below 0: `-1 % 8` is 7. Dividing by 0 stops the game with a report.
- Yes is 1 and no is 0, also written `true` and `false`. Any number but 0 counts as yes.

Operators run in this order, first to last: `-x`; then `*` `/` `%`; then `+` `-`; then `==` `!=` `<` `<=` `>` `>=`; then `not`; then `and`; then `or`. Parentheses group as usual. `and` and `or` skip their right side if the left one decides.

### Variables

Setting a new name makes a variable of that object. It starts at 0. To share one between all scripts, give the `game` section a `variable` line. Besides numbers, a variable can hold an image, a tile, a room or a sound, but always the same type.

Every object also has these:

| Name | Meaning |
|---|---|
| `x` `y` | The left and top of its image, in pixels from the room's top left |
| `speed_x` `speed_y` | Added to `x` and `y` every frame. Below 0 is left or up |
| `timer` | Counts down by 1 every frame, and runs `on timer` when it gets to 0 |
| `image` | What it looks like. `none` hides it. Another image starts from its first picture |
| `frame` | Which picture shows, from 0 |
| `finished` | 1 once all the pictures have shown. Read only |
| `flip` | 1 to face left |
| `visible` | 0 to hide it |
| `on_ground` | 1 if something stopped it from falling in the last frame. Read only |
| `hit_wall` | 1 if something stopped it from going sideways. Read only |
| `hit_ceiling` | 1 if something stopped it from going up. Read only |

And these belong to the game:

| Name | Meaning |
|---|---|
| `room` | The room it is in. Read only |
| `camera_x` `camera_y` | The left and top of the screen in the room. A room with `follow` sets them itself |

**Other objects.** A name and a `.` reach the variables of another object:

| Written | Means |
|---|---|
| `other.x` | The object being touched, under `on touch`. If that is a tile, it has only `x` and `y`, read only |
| `new.speed_x` | The object that `spawn` just made, in the lines after it |
| `Player.x` | The first `Player` in the room. If there is none, it reads as 0 and setting it does nothing |
| `self.x` | The same as `x` |

### What scripts can do

| Written | Does |
|---|---|
| `spawn(object, x, y)` | Makes an object and runs its `on start`. With 64 in the room already, it does nothing |
| `remove(object)` | Removes `self`, `other`, `new`, or the first object with a name. If `other` is a tile, it clears it |
| `set_tile(x, y, tile)` | Changes the tile at a pixel of the room, or clears it with `none`. The room is as it was the next time it starts |
| `play(sound)` | Plays a sound |
| `write(column, row, ...)` | Writes text and numbers on the screen, separated by commas. Columns and rows go from 0 to 15 |
| `clear_text()` | Clears everything that was written |
| `go(room)` | Starts a room at the end of this frame. `go(room)`, with that very word, starts the same one again |
| `restart()` | Starts the whole game again, with every variable at its first value |

Text stays on the screen until it is covered or cleared, or the room changes. Small letters show as capitals. A number shows its whole part, rounded down. If it comes last, it also clears what a longer one left behind.

| Written | Gives |
|---|---|
| `held(button)` | 1 while a button is down |
| `pressed(button)` | 1 in the frame that it goes down |
| `touching(name)` | 1 while this object touches an object or a tile |
| `count(object)` | How many there are in the room |
| `tile_at(x, y)` | The tile at a pixel of the room, as in `tile_at(x, y) == Coin` |
| `every(frames)` | 1 once every so many frames, counted from when the room started |
| `random(n)` | A whole number from 0 to n − 1 |
| `whole(n)` | n rounded down |
| `abs(n)` | n without its sign |
| `sign(n)` | −1, 0 or 1 |
| `min(a, b)` | The smaller |
| `max(a, b)` | The larger |

The buttons are `Up`, `Down`, `Left`, `Right`, `A`, `B`, `X`, `Y`, `L`, `R`, `Start` and `Select`.

## Errors

Every error gives the line, the problem and a suggested fix. One run reports all of them.

```
game.maker:9: error: `if lives = 0` sets a value instead of asking
  fix: use `==` to ask if two values are equal
game.maker:11: error: nothing is called `Restart(`
  fix: did you mean `restart`?
game.maker:12: error: nothing is called `sped_x`
  fix: did you mean `speed_x`?
```

A name that is set but was meant to be another, as in `scroe = 5`, is not an error. It makes a new variable.

## How it works

The compiled program has three parts, which `--asm` shows:

1. **The engine**, in [`crates/maker/src/engine`](../crates/maker/src/engine). It is the same for every game. Each frame, it runs every object in turn: its behavior, `on update`, its move, then its timer. Then it looks for things that began to touch. Last, it prepares the next picture.
2. **Tables** that describe the project.
3. **Scripts**, compiled to machine code. Each part of a script is one far routine, so scripts can fill as many ROM banks as they need.

A game that takes longer than a frame drops to 30 frames a second instead of showing half-finished pictures. There is room for about 50 objects with behaviors and short scripts.
