# gameslime

A fantasy console in Rust, compiled to WASM for phone browsers. It is built for AI to write: both the games and this codebase.

## Where the truth is

- `docs/SPEC.md`: the hardware. `docs/ISA.md`: the CPU. `docs/ASM.md`: the assembler.
- If the code and the docs disagree, one of them has a bug. Fix it in the same commit; never leave them apart.
- The instruction table in `crates/core/src/isa.rs` drives the CPU and the tables in `docs/ISA.md`. After changing it, run `cargo run -p slime-docgen`.

## Rules

- `crates/core` is deterministic: integer math only, and no clock, files, threads or browser.
- Anything the spec does not define stops the machine with a report. An instruction that stops it changes nothing.
- Every opcode has a test, with expected results written by hand.
- Commits are small, pass every check on their own, and explain why.

## Checks

```sh
cargo fmt --check
cargo clippy --all-targets -- -D warnings
cargo test
node scripts/compare-wasm.mjs   # native and WASM builds give the same results
```

## Layout

| Path | Contents |
|---|---|
| `crates/core` | The console |
| `crates/docgen` | Writes the generated tables in `docs/ISA.md` |
| `crates/hashes` | Fixed cartridges for comparing builds |
| `web` | The page that GitHub Pages serves |
