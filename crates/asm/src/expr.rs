//! Expressions, and reading tokens in order.

use crate::error::{Result, problem};
use crate::lexer::Token;

#[derive(Clone, PartialEq, Debug)]
pub enum Expr {
    Number(i64),
    Decimal(f64),
    Name(String),
    /// A function of an expression: `lo` or `hi`.
    Half(&'static str, Box<Expr>),
    /// A function of a name, such as `bank(label)`.
    About(&'static str, String),
    /// A 16-bit color, from its red, green and blue.
    Rgb(Box<[Expr; 3]>),
    Unary(&'static str, Box<Expr>),
    Binary(&'static str, Box<Expr>, Box<Expr>),
}

/// Functions whose argument must be a name. The last is only on Game Slime 2, so an error that lists
/// them leaves it out, as it does `rgb`.
const ABOUT: [&str; 10] = ["sizeof", "bank", "faraddr", "count", "rate", "loop", "width", "height", "format", "levels"];
/// Functions that name a place in memory. They only work in `to=` and `from=`.
pub const PLACES: [&str; 6] = ["ram", "video", "audio", "save", "tile", "color"];

/// Binary operators, loosest first.
const LEVELS: [&[&str]; 6] = [&["|"], &["^"], &["&"], &["<<", ">>"], &["+", "-"], &["*", "/", "%"]];

/// Reads a line's tokens from left to right.
pub struct Cursor<'a> {
    pub rest: &'a [Token],
}

impl<'a> Cursor<'a> {
    pub fn new(rest: &'a [Token]) -> Self {
        Cursor { rest }
    }

    pub fn next(&mut self) -> Option<&'a Token> {
        let (first, rest) = self.rest.split_first()?;
        self.rest = rest;
        Some(first)
    }

    /// Take the next token if it is this symbol.
    pub fn eat(&mut self, symbol: &str) -> bool {
        let found = self.rest.first().is_some_and(|token| token.is(symbol));
        if found {
            self.rest = &self.rest[1..];
        }
        found
    }

    pub fn expect(&mut self, symbol: &str) -> Result<()> {
        if self.eat(symbol) {
            Ok(())
        } else {
            problem(format!("expected `{symbol}` {}", self.here()), format!("add `{symbol}`"))
        }
    }

    pub fn name(&mut self, what: &str) -> Result<String> {
        match self.rest.first() {
            Some(Token::Name(name)) => {
                self.rest = &self.rest[1..];
                Ok(name.clone())
            }
            _ => problem(format!("expected {what} {}", self.here()), format!("add {what}")),
        }
    }

    pub fn end(&self) -> Result<()> {
        match self.rest.first() {
            None => Ok(()),
            Some(token) => problem(format!("did not expect `{token}` here"), "remove it, or put it on its own line"),
        }
    }

    fn here(&self) -> String {
        self.rest.first().map_or("at the end of the line".into(), |token| format!("before `{token}`"))
    }

    pub fn expr(&mut self) -> Result<Expr> {
        self.level(0)
    }

    fn level(&mut self, level: usize) -> Result<Expr> {
        let Some(operators) = LEVELS.get(level) else { return self.unary() };
        let mut left = self.level(level + 1)?;
        while let Some(operator) = operators.iter().find(|operator| self.eat(operator)) {
            left = Expr::Binary(operator, left.into(), self.level(level + 1)?.into());
        }
        Ok(left)
    }

    fn unary(&mut self) -> Result<Expr> {
        for operator in ["-", "~"] {
            if self.eat(operator) {
                return Ok(Expr::Unary(operator, self.unary()?.into()));
            }
        }
        if self.eat("(") {
            let inner = self.expr()?;
            self.expect(")")?;
            return Ok(inner);
        }
        let here = self.here();
        match self.next() {
            Some(Token::Number(value, _)) => Ok(Expr::Number(*value)),
            Some(Token::Decimal(text)) => {
                Ok(Expr::Decimal(text.replace('_', "").parse().expect("the lexer checked its digits")))
            }
            Some(Token::Name(name)) if self.eat("(") => self.function(name),
            Some(Token::Name(name)) => Ok(Expr::Name(name.clone())),
            Some(Token::Parameter(name)) => {
                problem(format!("`\\{name}` is not a parameter of this macro"), "check its name in the `.macro` line")
            }
            Some(token @ Token::Text(_)) => {
                problem(format!("{token} is text where a number is needed"), "for one character, use 'A'")
            }
            _ => problem(format!("expected a value {here}"), "add a number or a name"),
        }
    }

    fn function(&mut self, name: &str) -> Result<Expr> {
        let result = if let Some(half) = ["lo", "hi"].into_iter().find(|half| *half == name) {
            Expr::Half(half, self.expr()?.into())
        } else if let Some(about) = ABOUT.into_iter().find(|about| *about == name) {
            Expr::About(about, self.name("a name")?)
        } else if name == "rgb" {
            let mut next = |end: &str| {
                let part = self.expr()?;
                // The last `)` is read below.
                if end == "," { self.expect(end).map(|()| part) } else { Ok(part) }
            };
            Expr::Rgb(Box::new([next(",")?, next(",")?, next(")")?]))
        } else if PLACES.contains(&name) {
            return problem(
                format!("`{name}( )` names a place for a copy, not a number"),
                "use it only after `to=` or `from=`",
            );
        } else {
            return problem(
                format!("there is no function `{name}`"),
                format!("use one of: lo hi {}", ABOUT[..8].join(" ")),
            );
        };
        self.expect(")")?;
        Ok(result)
    }
}

/// Work out an operator on plain numbers.
pub fn calculate(operator: &str, a: i64, b: i64) -> Result<i64> {
    let result = match operator {
        "+" => a.checked_add(b),
        "-" => a.checked_sub(b),
        "*" => a.checked_mul(b),
        "/" | "%" if b == 0 => return problem("this divides by 0", "check the value after the operator"),
        "/" => a.checked_div(b),
        "%" => a.checked_rem(b),
        "<<" => u32::try_from(b).ok().filter(|b| *b < 63).and_then(|b| a.checked_mul(1 << b)),
        ">>" => u32::try_from(b).ok().and_then(|b| a.checked_shr(b)),
        "&" => Some(a & b),
        "^" => Some(a ^ b),
        "|" => Some(a | b),
        _ => unreachable!("not an operator"),
    };
    match result {
        Some(result) => Ok(result),
        None => problem(format!("{a} {operator} {b} is too large to work out"), "use smaller numbers"),
    }
}

/// Work out an operator on numbers of which at least one has a decimal point.
pub fn calculate_decimal(operator: &str, a: f64, b: f64) -> Result<f64> {
    let result = match operator {
        "+" => a + b,
        "-" => a - b,
        "*" => a * b,
        "/" if b == 0.0 => return problem("this divides by 0", "check the value after the operator"),
        "/" => a / b,
        _ => return problem(format!("`{operator}` only works on whole numbers"), "use `+`, `-`, `*` or `/`"),
    };
    if result.is_finite() {
        return Ok(result);
    }
    problem(format!("{a} {operator} {b} is too large to work out"), "use smaller numbers")
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::lexer::lex;

    fn value(expr: &Expr) -> i64 {
        match expr {
            Expr::Number(value) => *value,
            Expr::Unary("-", a) => -value(a),
            Expr::Unary(_, a) => !value(a),
            Expr::Binary(operator, a, b) => calculate(operator, value(a), value(b)).unwrap(),
            _ => panic!("not a plain number"),
        }
    }

    #[test]
    fn operators_follow_their_order() {
        for (source, expected) in [
            ("2 + 3 * 4", 14),
            ("(2 + 3) * 4", 20),
            ("10 - 3 - 2", 5),
            ("100 / 7 % 5", 4),
            ("-7 / 2", -3),
            ("-7 % 2", -1),
            ("1 << 2 + 1", 8),
            ("-16 >> 2", -4),
            ("1 | 6 & 3 ^ 1", 3),
            ("~0 & $FF", 255),
            ("- - 5", 5),
            ("-2 * 3", -6),
        ] {
            let tokens = lex(source).unwrap();
            let mut cursor = Cursor::new(&tokens);
            assert_eq!(value(&cursor.expr().unwrap()), expected, "{source}");
            cursor.end().unwrap();
        }
    }

    #[test]
    fn impossible_math_is_an_error() {
        for (operator, a, b) in
            [("/", 1, 0), ("%", 1, 0), ("*", i64::MAX, 2), ("<<", 1, 64), ("<<", 1, -1), ("/", i64::MIN, -1)]
        {
            assert!(calculate(operator, a, b).is_err(), "{a} {operator} {b}");
        }
    }
}
