# Game Slime

A fantasy console that runs in a phone browser, with touch controls. It is written in Rust and compiled to WebAssembly.

**[Play it](https://sarahstreza.github.io/gameslime/)**

> **This entire repository is AI-generated:** the code, tests, documentation, games and art.

It also plays on handhelds with built-in buttons, and with any controller the browser knows. In a game, **Hide controls** removes the touch controls and **Full screen** gives the game the whole display. If A and B are the wrong way round on your controller, press **Swap A/B, X/Y**. Hold L2 and R2 to go back to the list of games, or SELECT and START in a game that uses L2 and R2.

Game Slime is also designed for AI to write games for. The whole console is specified down to the cycle, mistakes stop it with a report instead of passing silently, and every assembler error suggests a fix.

## The console

| | |
|---|---|
| Screen | 128×128, 256 colors, 60 frames per second |
| Graphics | 4 layers of tiles or pixels, 256 sprites |
| CPU | A custom 8-bit design at 9.8304 MHz |
| Memory | 28 KB work RAM, 64 KB video RAM, 64 KB audio RAM, 8 KB save RAM |
| Sound | Stereo, 6 synth channels and 2 sample channels |
| Controls | 4 ports for pads with the SNES layout: touch, keyboard or gamepad |

- [Hardware](docs/SPEC.md)
- [CPU instructions](docs/ISA.md)
- [Assembler](docs/ASM.md)

## Game Slime 2

A second console is being built next to the first: a 16-bit CPU with floating point, 320×240 pixels and 3D graphics. So far it has everything but its link port. Its first game, [Slime Squadron](https://sarahstreza.github.io/gameslime/#squadron), runs on the page. So do a test room for [Miri the Slime Girl](https://sarahstreza.github.io/gameslime/#miri), its platformer, the first missions of [Slime Wing](https://sarahstreza.github.io/gameslime/#wing), a space shooter in 3D, [Slime FC](https://sarahstreza.github.io/gameslime/#soccer), a soccer game, a flight simulator that has just begun, [Slime Airlines](https://sarahstreza.github.io/gameslime/#airlines), a [flight over islands](https://sarahstreza.github.io/gameslime/#islands) and a [chrome slime](https://sarahstreza.github.io/gameslime/#chrome) in 3D. There are [smaller programs](games/2/README.md) too. See its [plan](docs/2/SPEC.md#plan), [CPU instructions](docs/2/ISA.md) and [assembler](docs/2/ASM.md).

## Slime Station 1

A personal computer from 1995, made of Game Slime 2's parts, is being built too: 640×480 pixels, a keyboard, a hard drive that your browser keeps, and an operating system of its own, [Ooze](docs/station/OOZE.md), with a shell and several programs at once. It is for desktop computers and tablets. [Switch it on](https://sarahstreza.github.io/gameslime/#station), and type `help`. The cartridge **Ooze** upgrades an older disk and leaves your files alone. **Cartridge** puts any game of either console in it, and draws its 3D for the larger screen. See its [plan](docs/station/SPEC.md#plan) and [assembler](docs/station/ASM.md).

## In RetroArch

Both consoles are also a [libretro](https://www.libretro.com) core, `slime_libretro`, for RetroArch and other programs that load such cores. It runs on x86 and ARM, with save states that go from one to the other. [How to install and use it](docs/LIBRETRO.md).

## Make a game

You need [Rust](https://rustup.rs). [`games/hop.asm`](games/hop.asm) is a small game to start from. [`games/breakout.asm`](games/breakout.asm) and [`games/slimefall.asm`](games/slimefall.asm) are complete ones. [`games/deepslime.asm`](games/deepslime.asm), [`games/galaxy.asm`](games/galaxy.asm) and [`games/survivors.asm`](games/survivors.asm) are larger ones, split into files.

```sh
cargo run -p slime-cli -- asm games/hop.asm
cargo run -p slime-cli -- run games/hop.slime --frames 60 --png hop.png --wav hop.wav
```

The first command builds the cartridge. The second plays it without a browser, and saves the last picture and the sound.

To put a game on the page, add it to [`games/directory.json`](games/directory.json), with scripted input for its picture in `games/pictures` if it needs any.

To build the web page into `target/site`, run `scripts/build-web.sh`.

To get every game's cartridge without building, download `cartridges.zip` from the [latest release](https://github.com/sarahstreza/gameslime/releases/latest). Game Slime's are in its folder `gameslime`, and Game Slime 2's in `gameslime2`.

## License

Released into the public domain under the [Unlicense](LICENSE).
