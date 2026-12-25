//! Reads an instruction's operands and picks the one opcode that they fit.

use crate::args;
use crate::console::{Console, Shape};
use crate::error::{Result, closest, problem};
use crate::expr::{Cursor, Expr};
use crate::lexer::{Token, to_text};
use crate::reserved;

#[derive(Clone, PartialEq, Debug)]
pub enum Operand {
    /// `r0`
    Register(u8),
    /// `w0`, or `p0` on Game Slime 2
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
    pub shape: &'static Shape,
    pub operands: Vec<Operand>,
}

impl Instruction {
    /// The number of the register that this letter stands for in the instruction's syntax.
    pub fn register(&self, letter: char) -> u8 {
        let has_letter = |pattern: &str| pattern.trim_start_matches('[').chars().nth(1) == Some(letter);
        let index = patterns(self.shape).position(has_letter).expect("the syntax names every register");
        match self.operands[index] {
            Operand::Register(n) | Operand::Pair(n) | Operand::AtPair(n) | Operand::AtPairPlus(n, _) => n,
            _ => unreachable!("the operand fits its pattern"),
        }
    }

    /// The expression in the operands. No instruction has two.
    pub fn number(&self) -> Option<&Expr> {
        self.operands.iter().find_map(|operand| match operand {
            Operand::Value(x) | Operand::At(x) | Operand::AtPairPlus(_, x) | Operand::Target(x) => Some(x),
            _ => None,
        })
    }

    /// Whether this writes to an address given as a number.
    pub fn stores_at_a_number(&self) -> bool {
        matches!(self.operands[..], [Operand::At(_), ..])
    }
}

/// The operands of an opcode as its syntax shows them, such as `rD` and `[wP+n]`.
fn patterns(shape: &'static Shape) -> impl Iterator<Item = &'static str> {
    shape.syntax.split(", ").filter(|pattern| !pattern.is_empty())
}

fn fits(shape: &'static Shape, operands: &[Operand]) -> bool {
    patterns(shape).count() == operands.len()
        && patterns(shape).zip(operands).all(|(pattern, operand)| match operand {
            Operand::Register(_) => pattern.starts_with('r'),
            Operand::Pair(_) => pattern.starts_with(['w', 'p']),
            Operand::Value(_) => pattern.starts_with('#'),
            Operand::At(_) => pattern == "[addr]",
            Operand::AtPair(_) => ["[wP]", "[pP]"].contains(&pattern),
            Operand::AtPairPlus(..) => pattern.ends_with("+n]"),
            Operand::Target(_) => pattern == "addr",
            Operand::Far(..) => pattern == "addr" && shape.name == "callf",
        })
}

fn find(console: Console, name: &str, operands: &[Operand]) -> Option<&'static Shape> {
    console.shapes().iter().find(|shape| shape.name == name && fits(shape, operands))
}

/// Read an instruction whose name is known to exist.
pub fn parse(console: Console, name: &str, tokens: &[Token]) -> Result<Instruction> {
    let text = if tokens.is_empty() { name.into() } else { format!("{name} {}", to_text(tokens)) };
    let parts = args::split(tokens)?;
    let operands = parts.iter().map(|part| operand(console, part, &text)).collect::<Result<Vec<_>>>()?;
    match find(console, name, &operands) {
        Some(shape) => Ok(Instruction { shape, operands }),
        None => mismatch(console, name, &parts, &operands, &text),
    }
}

fn register(console: Console, name: &str, text: &str) -> Result<Option<Operand>> {
    if !console.looks_like_register(name) {
        return Ok(None);
    }
    let (last, pair) = (console.last_register(), console.pair());
    let (kind, number) = (name.chars().next(), name[1..].parse::<u8>().unwrap_or(u8::MAX));
    if kind == Some('r') && number <= last {
        return Ok(Some(Operand::Register(number)));
    }
    if kind == Some(pair) && number <= last / 2 {
        return Ok(Some(Operand::Pair(number)));
    }
    let fix = match kind {
        Some('r') => format!("use r0-r{last}"),
        Some(kind) if kind == pair => format!("use {pair}0-{pair}{}", last / 2),
        _ => format!("pairs are {pair}0-{pair}{} on this console", last / 2),
    };
    problem(format!("unknown register `{name}` in `{text}`"), fix)
}

fn operand(console: Console, tokens: &[Token], text: &str) -> Result<Operand> {
    let mut cursor = Cursor::new(tokens);
    let name = |tokens: &[Token]| match tokens.first() {
        Some(Token::Name(name)) => register(console, name, text),
        _ => Ok(None),
    };
    let result = if cursor.eat("#") {
        Operand::Value(cursor.expr()?)
    } else if cursor.eat("[") {
        let inside = match name(cursor.rest)? {
            Some(Operand::Register(n)) => {
                return problem(
                    format!("`r{n}` in `{text}` is {} bits, too small for an address", console.register_bits()),
                    format!("use a pair; r{n} is half of `{}{}`", console.pair(), n / 2),
                );
            }
            Some(Operand::Pair(n)) => {
                cursor.next();
                if cursor.eat("+") {
                    Operand::AtPairPlus(n, cursor.expr()?)
                } else if cursor.rest.first().is_some_and(|token| token.is("-")) {
                    if console != Console::One {
                        // The sign is part of the offset, which is signed.
                        let offset = cursor.expr()?;
                        cursor.expect("]")?;
                        cursor.end()?;
                        return Ok(Operand::AtPairPlus(n, offset));
                    }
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

/// The operands do not suit the instruction. Look for a small change that would.
fn mismatch<T>(console: Console, name: &str, parts: &[&[Token]], operands: &[Operand], text: &str) -> Result<T> {
    let family = console.families().iter().find(|family| family.contains(&name)).copied().unwrap_or(&[]);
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
            names().find(|name| find(console, name, &operands).is_some()).map(|name| (name, join(name, &written)))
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
    let forms: Vec<String> = console
        .shapes()
        .iter()
        .filter(|shape| shape.name == name)
        .map(|shape| format!("`{}`", format!("{name} {}", shape.syntax).trim_end()))
        .collect();
    let other = names().find(|name| find(console, name, operands).is_some());
    let swapped: Vec<_> = operands.iter().rev().cloned().collect();
    let swapped_text: Vec<_> = written.iter().rev().cloned().collect();
    let fix = match other {
        // `st r0, [x]` clearly means to store, so the order is what is wrong.
        _ if find(console, name, &swapped).is_some() && (name.starts_with("st") || other.is_none()) => {
            join(name, &swapped_text)
        }
        Some(other) => join(other, &written),
        None => format!("write {}", forms.join(" or ")),
    };
    problem(format!("`{name}` does not work as `{text}`"), fix)
}

/// The error for a statement that starts with an unknown word.
pub fn unknown<T>(console: Console, word: &str, macros: impl Iterator<Item = impl AsRef<str>>) -> Result<T> {
    let macros: Vec<_> = macros.collect();
    let known = console.shapes().iter().map(|shape| shape.name).chain(macros.iter().map(AsRef::as_ref));
    let later = macros.iter().any(|name| name.as_ref() == word);
    let fix = reserved::translation(console, word)
        .or_else(|| later.then(|| format!("move the macro `{word}` above the line that uses it")))
        .or_else(|| closest(word, known).map(|name| format!("did you mean `{name}`?")))
        .unwrap_or_else(|| "use an instruction, or define a macro before using it".into());
    problem(format!("there is no instruction or macro `{word}`"), fix)
}
