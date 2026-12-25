# Game Slime

A fantasy console in Rust, compiled to WASM for phone browsers. It is built for AI to write: both the games and this codebase.

The name is "Game Slime" in prose and on screen. `gameslime` is only the repository's name, and `slime` is the command.

## Where the truth is

- `docs/SPEC.md`: the hardware. `docs/ISA.md`: the CPU. `docs/ASM.md`: the assembler. `docs/QUESTS.md`: files of people, jobs and dialogue.
- `docs/2/SPEC.md`: Game Slime 2, a second console, with its CPU in `docs/2/ISA.md` and how its assembler differs in `docs/2/ASM.md`. The SPEC says which parts are built.
- `docs/station/SPEC.md`: Slime Station 1, a computer made of Game Slime 2's parts, with its assembler in `docs/station/ASM.md`, how it keeps files on a disk in `docs/station/DISK.md`, and its operating system in `docs/station/OOZE.md`. Its plan says which steps are built.
- `docs/LIBRETRO.md`: what the libretro core does, and how to install it.
- If the code and the docs disagree, one of them has a bug. Fix it in the same commit; never leave them apart.
- The instruction table in each core's `src/isa.rs` drives its CPU and the tables in its ISA page. After changing one, run `cargo run -p slime-docgen`.

## Rules

- `crates/core` and `crates/core2` are deterministic: integer math only, and no clock, files, threads or browser. The exceptions are `float.rs`, which says why it is safe, `geometry.rs` and `raster.rs` in `crates/core2/src`.
- Save states hold the same bytes on every platform, because people take them from one to another. A change to what a console writes raises the version in its `state.rs`.
- Anything the spec does not define stops the machine with a report. An instruction that stops it changes nothing.
- Every opcode has a test, with expected results written by hand.
- Every `asm` example in `docs/` must assemble; a test checks them all.
- Every assembler error says what is wrong and suggests a fix.
- Commits are small, pass every check on their own, and explain why.
- Each piece of work gets a branch and a pull request, merged with a merge commit once CI passes.

## Checks

```sh
cargo fmt --check
cargo clippy --all-targets -- -D warnings
cargo test
node scripts/compare-wasm.mjs   # native and WASM builds give the same results
scripts/build-web.sh && node --test scripts/test-web.mjs   # the web page
```

## Layout

| Path | Contents |
|---|---|
| `crates/core` | The console |
| `crates/core2` | Game Slime 2, and Slime Station 1, which is another `Model` of the same parts |
| `crates/state` | How both consoles write save states |
| `crates/asm` | The assembler |
| `crates/disk` | The files on a disk of Slime Station 1 |
| `crates/cli` | The `slime` command: `slime asm` builds a cartridge, `slime run` plays it without a browser, `slime disk` moves files on and off a disk, and puts a disk on a cartridge |
| `crates/consoles` | Both consoles and Slime Station 1, with its BIOS, behind one interface, for what plays games. The cartridge decides which one runs |
| `crates/web` | That as a WASM module, called only by `web/console.js` |
| `crates/libretro` | That as a libretro core, for RetroArch. Its tests load the finished library. `scripts/build-libretro.sh` builds it for each platform |
| `crates/docgen` | Writes the generated tables in both ISA pages |
| `crates/hashes` | Fixed cartridges for comparing builds |
| `games` | Source of the games. Cartridges are built, not committed. `directory.json` lists those the page shows, `pictures` holds the input that plays to each one's picture, if it needs any, and `shared` holds files that games include. A long game keeps its parts in a folder of its own name. For Slime Survivors, in `survivors`, Galaxy of Slime, in `galaxy`, Slime Wing, in `2/wing`, Slime Airlines, in `2/airlines`, Miri the Slime Girl, in `2/miri`, and Slime FC, in `2/soccer`, read its `DESIGN.md` first. Draw Galaxy's art with `node scripts/draw-galaxy.mjs`. Its people, jobs and dialogue are in `galaxy/quests.yaml`. `2` holds Game Slime 2's programs and `station` those of Slime Station 1, each with its own `shared`. `station/bios` is that computer's BIOS, which `crates/consoles` builds in, and `station/ooze` is Ooze, its operating system: the kernel, the shell and `programs`, which `scripts/build-disk.sh` puts on a new disk, and `install.asm`, which it puts on a cartridge with them. Draw the art of `2/squadron` with `node scripts/draw-squadron.mjs` and of `2/miri` with `node scripts/draw-miri.mjs`, make the models and textures of `2/chrome` with `node scripts/draw-chrome.mjs`, of `2/wing` with `node scripts/draw-wing.mjs` and of `2/airlines` with `node scripts/draw-airlines.mjs`, make everything in `2/soccer/art` and its clubs with `node scripts/draw-soccer.mjs` and its crowd with `node scripts/make-soccer-sounds.mjs`, make the voices on the radio of `2/airlines` with `node scripts/make-airlines-sounds.mjs`, and make the drums and blasts in `2/shared/sounds` with `node scripts/make-sounds.mjs`. The land and the airports of `2/airlines` are files to edit in its `world`, whose README says how; `node scripts/make-world.mjs` turns them into what the game reads |
| `web` | The page. `scripts/build-web.sh` puts it and the WASM in `target/site`, which GitHub Pages serves |
