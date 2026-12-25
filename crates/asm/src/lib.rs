//! The Game Slime assembler. `docs/ASM.md` defines the language.
//!
//! Work happens in this order, one module each:
//!
//! 1. `lexer` splits lines into tokens, and `source` expands includes and macros. `quests` turns
//!    quest files into source lines, from the tree that `yaml` reads.
//! 2. `program` collects names, code, data, variables and assets.
//! 3. `output` gives everything an address and writes the cartridge, with `output2` for what only
//!    Game Slime 2 has.
//!
//! `console` says what differs between the consoles, so that the rest can serve both.
//! `eval` works out expressions for all of them. Every step reports what it can
//! and carries on, so that one run finds every error.

mod args;
mod asset;
pub mod console;
mod copy;
mod copy2;
pub mod error;
mod eval;
mod expr;
mod instruction;
mod lexer;
mod map;
mod mesh;
pub mod names;
pub mod names2;
pub mod names_station;
mod output;
mod output2;
mod program;
mod quests;
mod reserved;
mod source;
mod yaml;

pub use error::{Error, Location};
pub use map::Map;
pub use source::Read;

use error::Problem;
use program::Program;

/// A finished cartridge.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Output {
    pub rom: Vec<u8>,
    pub map: Map,
}

/// Assemble the program that starts in the file `path`, using `read` for every file.
pub fn assemble(path: &str, read: Read) -> Result<Output, Vec<Error>> {
    let source = source::expand(path, read);
    if source.quests_missing {
        // Every use of its names would be an error too, and hide the ones that matter.
        return Err(source.errors.into_iter().map(|(_, error)| error).collect());
    }
    let mut program = Program::collect(source, read);
    program.lay_out();
    let (mut rom, map) = program.write();
    if program.settings.contains_key(".system") && program.errors.borrow().is_empty() {
        // Whatever differs in a program that is laid out elsewhere is an address in it.
        let mut elsewhere = Program::collect(source::expand(path, read), read);
        elsewhere.moved = output2::ELSEWHERE;
        elsewhere.lay_out();
        program.append_addresses(&mut rom, &elsewhere.write().0);
    }
    let mut errors = program.errors.into_inner();
    // The sort keeps the order of errors about the same line.
    errors.sort_by_key(|(line, _)| *line);
    let mut errors: Vec<Error> = errors.into_iter().map(|(_, error)| error).collect();
    for (key, example) in [(".title", ".title \"My Game\""), (".id", ".id \"my-game\""), (".reset", ".reset start")] {
        if !program.settings.contains_key(key) {
            let problem =
                Problem { message: format!("the game has no `{key}`"), fix: format!("add a line such as `{example}`") };
            errors.push(Error { at: Location { file: path.into(), line: 1 }, used_at: None, problem });
        }
    }
    if errors.is_empty() { Ok(Output { rom, map }) } else { Err(errors) }
}
