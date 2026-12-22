# Game Slime

A fantasy console in Rust, compiled to WASM for phone browsers. It is built for AI to write: both the games and this codebase.

The name is "Game Slime" in prose and on screen. `gameslime` is only the repository's name, and `slime` is the command.

## Where the truth is

- `docs/SPEC.md`: the hardware. `docs/ISA.md`: the CPU. `docs/ASM.md`: the assembler. `docs/MAKER.md`: Slime Maker.
- If the code and the docs disagree, one of them has a bug. Fix it in the same commit; never leave them apart.
- The instruction table in `crates/core/src/isa.rs` drives the CPU and the tables in `docs/ISA.md`. After changing it, run `cargo run -p slime-docgen`.

## Rules

- `crates/core` is deterministic: integer math only, and no clock, files, threads or browser.
- Anything the spec does not define stops the machine with a report. An instruction that stops it changes nothing.
- Every opcode has a test, with expected results written by hand.
- Every `asm`, `maker` and `slime` example in `docs/` must build; a test checks them all.
- Every assembler and Slime Maker error says what is wrong and suggests a fix.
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
| `crates/asm` | The assembler |
| `crates/maker` | Slime Maker: turns a project and its scripts into assembly, then a cartridge. The engine that every such game runs on is in `src/engine` |
| `crates/cli` | The `slime` command: `slime asm` builds a cartridge, `slime make` builds one from a Slime Maker project, `slime run` plays it without a browser |
| `crates/web` | The core as a WASM module, called only by `web/console.js` |
| `crates/docgen` | Writes the generated tables in `docs/ISA.md` |
| `crates/hashes` | Fixed cartridges for comparing builds |
| `games` | Source of the games. Cartridges are built, not committed. `meadow.maker` is the project that Slime Maker starts from. `directory.json` lists those the page shows, `pictures` holds the input that plays to each one's picture, and `shared` holds files that games include. A long game keeps its parts in a folder of its own name. For Galaxy of Slime, in `galaxy`, read its `DESIGN.md` first, and draw its art with `node scripts/draw-galaxy.mjs` |
| `web` | The page. `scripts/build-web.sh` puts it and the WASM in `target/site`, which GitHub Pages serves |
