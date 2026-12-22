//! Words a program cannot use as names, and words borrowed from other assemblers.

use crate::copy;
use crate::error::{Result, problem};
use crate::names;
use slime_core::isa;

pub const DIRECTIVES: [&str; 17] = [
    ".art",
    ".asset",
    ".bank",
    ".byte",
    ".endasset",
    ".endm",
    ".far",
    ".fill",
    ".id",
    ".include",
    ".line",
    ".macro",
    ".reset",
    ".title",
    ".var",
    ".vblank",
    ".word",
];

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

pub fn translation(word: &str) -> Option<String> {
    let found = TRANSLATIONS.iter().find(|(other, _)| other.eq_ignore_ascii_case(word))?;
    Some(format!("use {}", found.1))
}

/// Whether a name has the form of a register, even one that does not exist.
pub fn looks_like_register(name: &str) -> bool {
    name.strip_prefix(['r', 'w']).is_some_and(|n| !n.is_empty() && n.bytes().all(|c| c.is_ascii_digit()))
}

pub fn is_instruction(name: &str) -> bool {
    isa::ops().any(|op| op.name == name)
}

/// Check that a program may define this name.
pub fn check(name: &str) -> Result<()> {
    let what = if is_instruction(name) {
        "an instruction"
    } else if looks_like_register(name) {
        "a register"
    } else if copy::find(name).is_some() {
        "a built-in macro"
    } else if names::value(name).is_some() {
        "a built-in name"
    } else {
        return Ok(());
    };
    problem(format!("`{name}` is already {what}"), "use another name")
}
