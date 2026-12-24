//! Words a program cannot use as names, and words borrowed from other assemblers.

use crate::console::Console;
use crate::copy;
use crate::error::{Result, problem};

/// What to write in place of a word from another assembler.
const TRANSLATIONS: [(&str, &str); 45] = [
    ("inc", "`add r0, #1`"),
    ("dec", "`sub r0, #1`"),
    ("jz", "`jeq`"),
    ("jnz", "`jne`"),
    ("beq", "`jeq`"),
    ("bne", "`jne`"),
    ("jc", "`jltu`"),
    ("jnc", "`jgeu`"),
    ("jge", "`jgeu` for unsigned numbers, or `jges` for signed ones"),
    ("bge", "`jgeu` for unsigned numbers, or `jges` for signed ones"),
    ("jgt", "`jgtu` for unsigned numbers, or `jgts` for signed ones"),
    ("jg", "`jgtu` for unsigned numbers, or `jgts` for signed ones"),
    ("bgt", "`jgtu` for unsigned numbers, or `jgts` for signed ones"),
    ("jle", "`jleu` for unsigned numbers, or `jles` for signed ones"),
    ("ble", "`jleu` for unsigned numbers, or `jles` for signed ones"),
    ("jlt", "`jltu` for unsigned numbers, or `jlts` for signed ones"),
    ("jl", "`jltu` for unsigned numbers, or `jlts` for signed ones"),
    ("blt", "`jltu` for unsigned numbers, or `jlts` for signed ones"),
    ("jhs", "`jgeu`"),
    ("jae", "`jgeu`"),
    ("bhs", "`jgeu`"),
    ("ja", "`jgtu`"),
    ("jbe", "`jleu`"),
    ("jb", "`jltu`"),
    ("jlo", "`jltu`"),
    ("blo", "`jltu`"),
    ("bra", "`jmp`"),
    ("jsr", "`call`"),
    ("rts", "`ret`"),
    ("rti", "`reti`"),
    ("eor", "`xor`"),
    ("ora", "`or`"),
    ("asl", "`shl`"),
    ("lsr", "`shr`"),
    ("asr", "`sar`"),
    ("halt", "`wait`, or `brk` to stop with a report"),
    ("hlt", "`wait`, or `brk` to stop with a report"),
    (".db", "`.byte`"),
    (".dw", "`.word`"),
    (".ascii", "`.byte`"),
    (".text", "`.byte`"),
    (".ds", "`.var name, size` for work RAM, or `.fill` for ROM"),
    (".res", "`.var name, size` for work RAM, or `.fill` for ROM"),
    (".equ", "`NAME = value`"),
    (".org", "`.bank n`; the assembler chooses the addresses"),
];

pub fn translation(console: Console, word: &str) -> Option<String> {
    let found =
        console.translations().iter().chain(&TRANSLATIONS).find(|(other, _)| other.eq_ignore_ascii_case(word))?;
    Some(format!("use {}", found.1))
}

/// Check that a program may define this name.
pub fn check(console: Console, name: &str) -> Result<()> {
    let what = if console.is_instruction(name) {
        "an instruction"
    } else if console.looks_like_register(name) {
        "a register"
    } else if console == Console::One && copy::find(name).is_some() {
        "a built-in macro"
    } else if console.name(name).is_some() {
        "a built-in name"
    } else {
        return Ok(());
    };
    problem(format!("`{name}` is already {what}"), "use another name")
}
