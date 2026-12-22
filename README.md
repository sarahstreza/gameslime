# Game Slime

A fantasy console that runs in a phone browser, with touch controls. It is written in Rust and compiled to WebAssembly.

**[Play it](https://sarahstreza.github.io/gameslime/)**

> **This entire repository is AI-generated:** the code, tests, documentation, games and art.

It also plays on handhelds with built-in buttons, and with any controller the browser knows. In a game, **Hide controls** removes the touch controls and **Full screen** gives the game the whole display. If A and B are the wrong way round on your controller, press **Swap A/B, X/Y**. Hold L2 and R2 to go back to the list of games.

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
- [Slime Maker](docs/MAKER.md), for making games without assembly

## Make a game

You need [Rust](https://rustup.rs). [`games/hop.asm`](games/hop.asm) is a small game to start from. [`games/breakout.asm`](games/breakout.asm) and [`games/slimefall.asm`](games/slimefall.asm) are complete ones. [`games/deepslime.asm`](games/deepslime.asm) and [`games/galaxy.asm`](games/galaxy.asm) are larger ones, split into files.

```sh
cargo run -p slime-cli -- asm games/hop.asm
cargo run -p slime-cli -- run games/hop.slime --frames 60 --png hop.png --wav hop.wav
```

The first command builds the cartridge. The second plays it without a browser, and saves the last picture and the sound.

Without assembly, start from [`games/meadow.maker`](games/meadow.maker), a small platformer with short scripts. `make` builds it, and `run` plays it as above:

```sh
cargo run -p slime-cli -- make games/meadow.maker
```

To put a game on the page, add it to [`games/directory.json`](games/directory.json), with scripted input for its picture in `games/pictures`.

To build the web page into `target/site`, run `scripts/build-web.sh`.

## License

Released into the public domain under the [Unlicense](LICENSE).
