//! Splits a source line into tokens.

use crate::error::{Result, problem};
use std::fmt;

#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Token {
    /// A name, an instruction, a register, or a local label with its `@`.
    Name(String),
    /// A directive with its dot.
    Directive(String),
    /// A macro parameter, without its backslash.
    Parameter(String),
    /// A number, and how it was written.
    Number(i64, String),
    /// A number with a decimal point, as it was written.
    Decimal(String),
    Text(String),
    Symbol(&'static str),
}

const SYMBOLS: [&str; 19] =
    ["<<", ">>", ",", ":", "=", "#", "[", "]", "(", ")", "+", "-", "*", "/", "%", "&", "^", "|", "~"];

impl Token {
    pub fn is(&self, symbol: &str) -> bool {
        matches!(self, Token::Symbol(s) if *s == symbol)
    }
}

impl fmt::Display for Token {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            Token::Name(name) => f.write_str(visible_name(name)),
            Token::Directive(text) | Token::Number(_, text) | Token::Decimal(text) => f.write_str(text),
            Token::Parameter(name) => write!(f, "\\{name}"),
            Token::Text(text) => write!(f, "{text:?}"),
            Token::Symbol(symbol) => f.write_str(symbol),
        }
    }
}

/// A name without the parts the assembler adds to keep local labels apart.
pub fn visible_name(name: &str) -> &str {
    let local = name.find('@').map_or(name, |at| &name[at..]);
    local.split('\'').next().unwrap_or(local)
}

/// Tokens as source text, for quoting in errors.
pub fn to_text(tokens: &[Token]) -> String {
    let mut out = String::new();
    for (i, token) in tokens.iter().enumerate() {
        let next = tokens.get(i + 1);
        out += &token.to_string();
        let tight = matches!(token, Token::Symbol("#" | "[" | "(" | "~"))
            || matches!(next, None | Some(Token::Symbol("," | "]" | ")" | ":")))
            || matches!((token, next), (Token::Name(_), Some(Token::Symbol("("))));
        if !tight {
            out.push(' ');
        }
    }
    out
}

fn is_name_start(c: char) -> bool {
    c.is_ascii_alphabetic() || c == '_'
}

fn is_name_part(c: char) -> bool {
    c.is_ascii_alphanumeric() || c == '_'
}

/// Take characters from the front of `rest` while they match.
fn take<'a>(rest: &mut &'a str, matches: impl Fn(char) -> bool) -> &'a str {
    let end = rest.find(|c| !matches(c)).unwrap_or(rest.len());
    let (taken, left) = rest.split_at(end);
    *rest = left;
    taken
}

pub fn lex(line: &str) -> Result<Vec<Token>> {
    let mut tokens: Vec<Token> = Vec::new();
    let mut rest = line.trim_start();
    while let Some(first) = rest.chars().next() {
        let after = &rest[first.len_utf8()..];
        let second = after.chars().next().unwrap_or(' ');
        // `%` is an operator after a value, and starts a binary number elsewhere.
        let after_value =
            matches!(tokens.last(), Some(Token::Name(_) | Token::Number(..) | Token::Decimal(_) | Token::Parameter(_)))
                || tokens.last().is_some_and(|token| token.is(")"));
        match first {
            ';' => break,
            '.' | '@' if is_name_start(second) => {
                rest = after;
                let name = format!("{first}{}", take(&mut rest, is_name_part));
                tokens.push(if first == '.' { Token::Directive(name) } else { Token::Name(name) });
            }
            '\\' if is_name_start(second) => {
                rest = after;
                tokens.push(Token::Parameter(take(&mut rest, is_name_part).into()));
            }
            _ if is_name_start(first) => tokens.push(Token::Name(take(&mut rest, is_name_part).into())),
            '$' => {
                rest = after;
                tokens.push(number("$", take(&mut rest, is_name_part), 16)?);
            }
            '%' if !after_value && second.is_ascii_digit() => {
                rest = after;
                tokens.push(number("%", take(&mut rest, is_name_part), 2)?);
            }
            '0'..='9' => {
                let start = rest;
                let digits = take(&mut rest, is_name_part);
                let after_point =
                    rest.strip_prefix('.').filter(|after| after.starts_with(|c: char| c.is_ascii_digit()));
                tokens.push(if let Some(after) = after_point {
                    rest = after;
                    let fraction = take(&mut rest, is_name_part);
                    decimal_point(&start[..digits.len() + 1 + fraction.len()])?
                } else {
                    decimal(digits)?
                });
            }
            '.' if second.is_ascii_digit() => {
                return problem("a number cannot start with its decimal point", "write a 0 before it, as in `0.5`");
            }
            '"' => {
                let (text, left) = quoted(after, '"')?;
                tokens.push(Token::Text(text));
                rest = left;
            }
            '\'' => {
                let (text, left) = quoted(after, '\'')?;
                match text.as_bytes() {
                    [byte] if byte.is_ascii() => {
                        tokens.push(Token::Number((*byte).into(), rest[..rest.len() - left.len()].into()));
                    }
                    _ => return problem(format!("'{text}' is not one ASCII character"), "use a string in `.byte`"),
                }
                rest = left;
            }
            _ => match SYMBOLS.iter().find(|symbol| rest.starts_with(**symbol)) {
                Some(symbol) => {
                    tokens.push(Token::Symbol(symbol));
                    rest = &rest[symbol.len()..];
                }
                None => return problem(format!("`{first}` has no meaning here"), "remove it, or put it in quotes"),
            },
        }
        rest = rest.trim_start();
    }
    Ok(tokens)
}

fn number(prefix: &str, digits: &str, radix: u32) -> Result<Token> {
    let written = format!("{prefix}{digits}");
    match i64::from_str_radix(&digits.replace('_', ""), radix) {
        Ok(value) => Ok(Token::Number(value, written)),
        Err(_) => {
            let kind = if radix == 16 { "hexadecimal, like `$7F`" } else { "binary, like `%1010`" };
            problem(format!("`{written}` is not a number"), format!("`{prefix}` starts a number in {kind}"))
        }
    }
}

fn decimal(digits: &str) -> Result<Token> {
    if let Ok(value) = digits.replace('_', "").parse() {
        return Ok(Token::Number(value, digits.into()));
    }
    let lower = digits.to_ascii_lowercase();
    let hex = lower.strip_prefix("0x").or(lower.strip_suffix('h'));
    let binary = lower.strip_prefix("0b").filter(|bits| bits.chars().all(|c| matches!(c, '0' | '1')));
    let fix = match (binary, hex) {
        (Some(bits), _) => format!("write `%{bits}`"),
        (_, Some(hex)) if hex.chars().all(|c| c.is_ascii_hexdigit()) => format!("write `${}`", hex.to_uppercase()),
        _ => "use decimal digits, `$` for hexadecimal or `%` for binary; names cannot start with a digit".into(),
    };
    problem(format!("`{digits}` is not a number"), fix)
}

fn decimal_point(written: &str) -> Result<Token> {
    if written.bytes().all(|c| c.is_ascii_digit() || matches!(c, b'_' | b'.')) {
        return Ok(Token::Decimal(written.into()));
    }
    problem(format!("`{written}` is not a number"), "write all of its digits, as in `0.0015`")
}

/// Read up to the closing quote. Returns the text and what follows the quote.
fn quoted(source: &str, quote: char) -> Result<(String, &str)> {
    let mut text = String::new();
    let mut chars = source.char_indices();
    while let Some((at, c)) = chars.next() {
        match c {
            _ if c == quote => return Ok((text, &source[at + 1..])),
            '\\' => match chars.next() {
                Some((_, c @ ('"' | '\'' | '\\'))) => text.push(c),
                Some((_, 'n')) => text.push('\n'),
                Some((_, '0')) => text.push('\0'),
                other => {
                    let name = other.map_or(String::new(), |(_, c)| c.into());
                    return problem(format!("`\\{name}` is not an escape"), r#"use \" \' \\ \n or \0"#);
                }
            },
            _ => text.push(c),
        }
    }
    problem("the quoted text has no end", format!("add a closing {quote}"))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn numbers(line: &str) -> Vec<i64> {
        let tokens = lex(line).unwrap().into_iter();
        tokens.filter_map(|token| if let Token::Number(value, _) = token { Some(value) } else { None }).collect()
    }

    #[test]
    fn every_way_to_write_a_number() {
        assert_eq!(
            numbers(r"123, $7f, $7F, %1010_0001, 48_000, 'A', '\n', '\''"),
            [123, 127, 127, 161, 48_000, 65, 10, 39]
        );
    }

    #[test]
    fn decimal_points() {
        let tokens = lex("1.5, 0.000_1").unwrap();
        assert_eq!(tokens, [Token::Decimal("1.5".into()), Token::Symbol(","), Token::Decimal("0.000_1".into())]);
        for (written, fix) in
            [("1.5e3", "write all of its digits, as in `0.0015`"), (".5", "write a 0 before it, as in `0.5`")]
        {
            assert_eq!(lex(written).unwrap_err().fix, fix);
        }
    }

    #[test]
    fn percent_depends_on_what_is_before_it() {
        assert_eq!(numbers("10 %10"), [10, 10]);
        assert_eq!(numbers("(10) %10"), [10, 10]);
        assert_eq!(numbers("10 + %10"), [10, 2]);
        assert_eq!(numbers(".byte %10"), [2]);
    }

    #[test]
    fn other_notations_get_a_translation() {
        for (written, fix) in [("0x7f", "write `$7F`"), ("7Fh", "write `$7F`"), ("0b101", "write `%101`")] {
            assert_eq!(lex(written).unwrap_err().fix, fix);
        }
    }

    #[test]
    fn comments_end_the_line_except_in_quotes() {
        assert_eq!(lex(r#"".;" ; ".""#).unwrap(), [Token::Text(".;".into())]);
        assert_eq!(numbers("';' ; 5"), [59]);
    }

    #[test]
    fn tokens_print_as_source() {
        for text in ["ld r0, [score + 1]", "mov r0, #SPRITE_ON | 2", ".word lo(label), $12", "callf 2:$4123"] {
            assert_eq!(to_text(&lex(text).unwrap()).replace(": ", ":"), text);
        }
    }
}
