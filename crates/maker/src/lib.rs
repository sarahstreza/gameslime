//! Slime Maker: turns a project into a cartridge. `docs/MAKER.md` defines projects and scripts.
//!
//! Work happens in this order, one module each:
//!
//! 1. `outline` nests the lines, `project` reads each section, and `script` reads the scripts.
//! 2. `scope` finds what every name stands for, and `compile` turns scripts into assembly.
//! 3. `output` puts them in one program with the engine, whose source is in `engine`, and the
//!    assembler builds the cartridge.
//!
//! Every step reports what it can and carries on, so that one run finds every error.

mod compile;
pub mod number;
mod outline;
mod output;
pub mod project;
mod scope;
pub mod script;
pub mod words;

use project::Project;
use scope::Scope;
use slime_asm::error::{Error, Location, Problem, Result};
use slime_asm::{Map, assemble};

/// The first line of every program that this crate writes.
pub const ASSEMBLY_START: &str = "; Made with Slime Maker. Change the project, not this file.";

/// A finished game.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Output {
    pub rom: Vec<u8>,
    /// As the assembler makes it, except that the lines of scripts are those of the project.
    pub map: Map,
    /// The whole program, engine included. `slime asm` builds the same cartridge from it.
    pub assembly: String,
}

/// The errors found so far.
pub struct Errors {
    file: String,
    list: Vec<Error>,
}

impl Errors {
    pub fn new(file: &str) -> Errors {
        Errors { file: file.into(), list: Vec::new() }
    }

    pub fn list(&self) -> &[Error] {
        &self.list
    }

    fn push(&mut self, line: usize, problem: Problem) {
        let error = Error { at: Location { file: self.file.clone(), line }, used_at: None, problem };
        if !self.list.contains(&error) {
            self.list.push(error);
        }
    }

    fn add(&mut self, line: usize, message: impl Into<String>, fix: impl Into<String>) {
        self.push(line, Problem { message: message.into(), fix: fix.into() });
    }

    /// Report a result's problem, if it has one.
    fn check<T>(&mut self, line: usize, result: Result<T>) -> Option<T> {
        result.map_err(|problem| self.push(line, problem)).ok()
    }
}

/// Build the project in `text`. `file` is its name, for errors and the map.
pub fn build(file: &str, text: &str) -> std::result::Result<Output, Vec<Error>> {
    let mut errors = Errors::new(file);
    let project = Project::read(text, &mut errors);
    let scope = Scope::new(&project, &mut errors);
    let program = output::program(&scope, &mut errors);
    if !errors.list.is_empty() {
        // The sort keeps the order of errors about the same line.
        errors.list.sort_by_key(|error| error.at.line);
        return Err(errors.list);
    }

    let assembly: String = program.iter().map(|code| format!("{}\n", code.text)).collect();
    let assembly_file = "game.asm";
    let mut output = assemble(assembly_file, &|_| Ok(assembly.clone().into_bytes())).map_err(|mistakes| {
        let explain = |mistake: Error| Error {
            at: Location { file: file.into(), line: program[mistake.at.line - 1].from.max(1) },
            used_at: None,
            problem: Problem {
                message: format!("Slime Maker made assembly with a mistake: {}", mistake.problem.message),
                fix: "this is a bug in Slime Maker; please report it with your project".into(),
            },
        };
        mistakes.into_iter().map(explain).collect::<Vec<_>>()
    })?;
    for (_, _, _, at) in &mut output.map.lines {
        let line = at.rsplit_once(':').and_then(|(_, line)| line.parse::<usize>().ok());
        if let Some(code) = line.and_then(|line| program.get(line - 1)).filter(|code| code.from > 0) {
            *at = format!("{file}:{}", code.from);
        }
    }
    Ok(Output { rom: output.rom, map: output.map, assembly })
}
