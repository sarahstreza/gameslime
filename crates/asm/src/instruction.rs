//! Reads an instruction's operands and picks its opcode from the core's table.

use crate::args;
use crate::error::{Result, closest, problem};
use crate::expr::{Cursor, Expr};
use crate::lexer::{Token, to_text};
use crate::reserved;
use slime_core::isa::{self, Half, Op};

#[derive(Clone, PartialEq, Debug)]
pub enum Operand {
    /// `r0`
    Byte(u8),
    /// `w0`
    Pair(u8),
    /// `#x`
    Value(Expr),
    /// `[x]`
    At(Expr),
    /// `[w0]`
    AtPair(u8),
    /// `[w0+x]`
    AtPairPlus(u8, Expr),
    /// `x`
    Target(Expr),
    /// `bank:x`
    Far(Expr, Expr),
}

#[derive(Clone, PartialEq, Debug)]
pub struct Instruction {
    pub op: &'static Op,
    pub operands: Vec<Operand>,
}

impl Instruction {
    /// The number in the register byte or after it that stands for this placeholder.
    fn register(&self, half: Half) -> u8 {
        let (Half::R(letter) | Half::W(letter)) = half else { return 0 };
        let has_letter = |pattern: &str| pattern.trim_start_matches('[').chars().nth(1) == Some(letter);
        let index = patterns(self.op).position(has_letter).expect("the syntax names every register");
        match self.operands[index] {
            Operand::Byte(n) | Operand::Pair(n) | Operand::AtPair(n) | Operand::AtPairPlus(n, _) => n,
            _ => unreachable!("the operand fits its pattern"),
        }
    }

    /// The opcode, and the register byte if there is one.
    pub fn start(&self) -> Vec<u8> {
        let mut bytes = vec![self.op.code];
        bytes.extend(self.op.form.regs.map(|(hi, lo)| self.register(hi) << 4 | self.register(lo)));
        if self.op.form.tail == isa::Tail::Reg {
            bytes.push(self.register(Half::R('B')));
        }
        bytes
    }

    /// The expression in the operands. No instruction has two.
    pub fn number(&self) -> Option<&Expr> {
        self.operands.iter().find_map(|operand| match operand {
            Operand::Value(x) | Operand::At(x) | Operand::AtPairPlus(_, x) | Operand::Target(x) => Some(x),
            _ => None,
        })
    }
}

/// The operands of an opcode as its syntax shows them, such as `rD` and `[wP+n]`.
fn patterns(op: &'static Op) -> impl Iterator<Item = &'static str> {
    op.form.syntax.split(", ").filter(|pattern| !pattern.is_empty())
}

fn fits(op: &'static Op, operands: &[Operand]) -> bool {
    let far = op.form.tail == isa::Tail::BankWord;
    patterns(op).count() == operands.len()
        && patterns(op).zip(operands).all(|(pattern, operand)| match operand {
            Operand::Byte(_) => pattern.starts_with('r'),
            Operand::Pair(_) => pattern.starts_with('w'),
            Operand::Value(_) => pattern.starts_with('#'),
            Operand::At(_) => pattern == "[addr]",
            Operand::AtPair(_) => pattern == "[wP]",
            Operand::AtPairPlus(..) => pattern == "[wP+n]",
            Operand::Target(_) => pattern == "addr",
            Operand::Far(..) => pattern == "addr" && far,
        })
}

fn find(name: &str, operands: &[Operand]) -> Option<&'static Op> {
    isa::ops().find(|op| op.name == name && fits(op, operands))
}

/// Read an instruction whose name is known to exist.
pub fn parse(name: &str, tokens: &[Token]) -> Result<Instruction> {
    let text = if tokens.is_empty() { name.into() } else { format!("{name} {}", to_text(tokens)) };
    let parts = args::split(tokens)?;
    let operands = parts.iter().map(|part| operand(part, &text)).collect::<Result<Vec<_>>>()?;
    match find(name, &operands) {
        Some(op) => Ok(Instruction { op, operands }),
        None => mismatch(name, &parts, &operands, &text),
    }
}

fn register(name: &str, text: &str) -> Result<Option<Operand>> {
    if !reserved::looks_like_register(name) {
        return Ok(None);
    }
    match (name.as_bytes()[0], name[1..].parse::<u8>()) {
        (b'r', Ok(n @ 0..=7)) => Ok(Some(Operand::Byte(n))),
        (b'w', Ok(n @ 0..=3)) => Ok(Some(Operand::Pair(n))),
        (kind, _) => {
            let fix = if kind == b'r' { "use r0-r7" } else { "use w0-w3" };
            problem(format!("unknown register `{name}` in `{text}`"), fix)
        }
    }
}

fn operand(tokens: &[Token], text: &str) -> Result<Operand> {
    let mut cursor = Cursor::new(tokens);
    let name = |tokens: &[Token]| match tokens.first() {
        Some(Token::Name(name)) => register(name, text),
        _ => Ok(None),
    };
    let result = if cursor.eat("#") {
        Operand::Value(cursor.expr()?)
    } else if cursor.eat("[") {
        let inside = match name(cursor.rest)? {
            Some(Operand::Byte(n)) => {
                return problem(
                    format!("`r{n}` in `{text}` is 8 bits, too small for an address"),
                    format!("use a pair; r{n} is half of `w{}`", n / 2),
                );
            }
            Some(Operand::Pair(n)) => {
                cursor.next();
                if cursor.eat("+") {
                    Operand::AtPairPlus(n, cursor.expr()?)
                } else if cursor.eat("-") {
                    return problem(
                        format!("`{text}` subtracts from an address in brackets"),
                        "only `[w0+x]` exists, with x from 0 to 255; use `subw` first",
                    );
                } else {
                    Operand::AtPair(n)
                }
            }
            _ => Operand::At(cursor.expr()?),
        };
        cursor.expect("]")?;
        inside
    } else if let Some(register) = name(cursor.rest)? {
        cursor.next();
        register
    } else {
        let value = cursor.expr()?;
        if cursor.eat(":") { Operand::Far(value, cursor.expr()?) } else { Operand::Target(value) }
    };
    cursor.end()?;
    Ok(result)
}

/// Instructions that are easy to confuse with each other.
const FAMILIES: [&[&str]; 9] = [
    &["mov", "movw", "ld", "ldw", "st", "stw", "ext"],
    &["push", "pushw"],
    &["pop", "popw"],
    &["add", "addw"],
    &["sub", "subw"],
    &["cmp", "cmpw"],
    &["shl", "shlw"],
    &["shr", "shrw"],
    &["sar", "sarw"],
];

/// The operands do not suit the instruction. Look for a small change that would.
fn mismatch<T>(name: &str, parts: &[&[Token]], operands: &[Operand], text: &str) -> Result<T> {
    let family = FAMILIES.iter().find(|family| family.contains(&name)).copied().unwrap_or(&[]);
    let names = || std::iter::once(name).chain(family.iter().copied());
    let join = |name: &str, parts: &[String]| format!("`{name} {}`", parts.join(", "));
    let written: Vec<String> = parts.iter().map(|part| to_text(part)).collect();

    // A missing `#` or `[ ]`.
    if let Some(bare) = operands.iter().position(|operand| matches!(operand, Operand::Target(_))) {
        let Operand::Target(value) = operands[bare].clone() else { unreachable!() };
        let changed = |operand: Operand, text: String| {
            let (mut operands, mut written) = (operands.to_vec(), written.clone());
            operands[bare] = operand;
            written[bare] = text;
            names().find(|name| find(name, &operands).is_some()).map(|name| (name, join(name, &written)))
        };
        let number = changed(Operand::Value(value.clone()), format!("#{}", written[bare]));
        let memory = changed(Operand::At(value.clone()), format!("[{}]", written[bare]));
        match (number, memory) {
            (Some((_, fix)), None) => return problem(format!("`{}` in `{text}` needs a `#`", written[bare]), fix),
            (Some((_, fix)), _) if matches!(value, Expr::Number(_)) => {
                return problem(format!("`{}` in `{text}` needs a `#`", written[bare]), fix);
            }
            (_, Some((found, fix))) if found == name => {
                let action = if name.starts_with("st") { "write" } else { "read" };
                return problem(format!("`{text}` needs brackets to {action} memory"), fix);
            }
            (Some((_, number)), Some((_, memory))) => {
                return problem(
                    format!("`{}` in `{text}` needs a `#` or brackets", written[bare]),
                    format!("{number} for the value itself, or {memory} for the memory there"),
                );
            }
            _ => {}
        }
    }
    let forms: Vec<String> = isa::ops()
        .filter(|op| op.name == name)
        .map(|op| format!("`{}`", format!("{name} {}", op.form.syntax).trim_end()))
        .collect();
    let other = names().find(|name| find(name, operands).is_some());
    let swapped: Vec<_> = operands.iter().rev().cloned().collect();
    let swapped_text: Vec<_> = written.iter().rev().cloned().collect();
    let fix = match other {
        // `st r0, [x]` clearly means to store, so the order is what is wrong.
        _ if find(name, &swapped).is_some() && (name.starts_with("st") || other.is_none()) => join(name, &swapped_text),
        Some(other) => join(other, &written),
        None => format!("write {}", forms.join(" or ")),
    };
    problem(format!("`{name}` does not work as `{text}`"), fix)
}

/// The error for a statement that starts with an unknown word.
pub fn unknown<T>(word: &str, macros: impl Iterator<Item = impl AsRef<str>>) -> Result<T> {
    let macros: Vec<_> = macros.collect();
    let known = isa::ops().map(|op| op.name).chain(macros.iter().map(AsRef::as_ref));
    let fix = reserved::translation(word)
        .or_else(|| closest(word, known).map(|name| format!("did you mean `{name}`?")))
        .unwrap_or_else(|| "use an instruction, or define a macro before using it".into());
    problem(format!("there is no instruction or macro `{word}`"), fix)
}
