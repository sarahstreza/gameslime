//! Reads scripts into handlers, statements and expressions. `docs/MAKER.md` defines the language.
//!
//! Reading checks only the form of a script. `compile` checks what its names mean.

use crate::Errors;
use crate::number::Number;
use crate::outline::Node;
use crate::project::check_name;
use crate::words;
use slime_asm::error::{Result, problem};
use std::fmt;

/// What makes a handler run.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Event {
    Start,
    Update,
    Timer,
    Leave,
    /// The name of an object or a tile.
    Touch(String),
    /// `to name`: another part of the script calls it.
    Routine(String),
}

impl fmt::Display for Event {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            Event::Start => write!(f, "on start"),
            Event::Update => write!(f, "on update"),
            Event::Timer => write!(f, "on timer"),
            Event::Leave => write!(f, "on leave"),
            Event::Touch(name) => write!(f, "on touch {name}"),
            Event::Routine(name) => write!(f, "to {name}"),
        }
    }
}

#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Handler {
    pub line: usize,
    pub event: Event,
    pub body: Vec<Statement>,
}

#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Statement {
    pub line: usize,
    /// As written, without a comment.
    pub text: String,
    pub what: Action,
}

#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Action {
    /// `target = value`. `target += 1` is read as `target = target + 1`.
    Set {
        target: Expr,
        value: Expr,
    },
    If {
        condition: Expr,
        then: Vec<Statement>,
        otherwise: Vec<Statement>,
    },
    While {
        condition: Expr,
        body: Vec<Statement>,
    },
    Repeat {
        count: Expr,
        body: Vec<Statement>,
    },
    Stop,
    Call {
        name: String,
        arguments: Vec<Expr>,
    },
}

#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Expr {
    Number(Number),
    Text(String),
    Name(String),
    /// `other.x`: an object and one of its variables.
    Member(String, String),
    Negate(Box<Expr>),
    Not(Box<Expr>),
    Binary(Operator, Box<Expr>, Box<Expr>),
    Call(String, Vec<Expr>),
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Operator {
    Or,
    And,
    Equal,
    NotEqual,
    Less,
    LessOrEqual,
    Greater,
    GreaterOrEqual,
    Add,
    Subtract,
    Multiply,
    Divide,
    Remainder,
}

impl Operator {
    /// Those with a higher number are worked out first.
    fn strength(self) -> u8 {
        match self {
            Operator::Or => 1,
            Operator::And => 2,
            Operator::Equal | Operator::NotEqual => 3,
            Operator::Less | Operator::LessOrEqual | Operator::Greater | Operator::GreaterOrEqual => 3,
            Operator::Add | Operator::Subtract => 4,
            Operator::Multiply | Operator::Divide | Operator::Remainder => 5,
        }
    }

    pub fn compares(self) -> bool {
        self.strength() == 3
    }
}

const NOT_STRENGTH: u8 = 3;

const OPERATORS: [(&str, Operator); 13] = [
    ("or", Operator::Or),
    ("and", Operator::And),
    ("==", Operator::Equal),
    ("!=", Operator::NotEqual),
    ("<", Operator::Less),
    ("<=", Operator::LessOrEqual),
    (">", Operator::Greater),
    (">=", Operator::GreaterOrEqual),
    ("+", Operator::Add),
    ("-", Operator::Subtract),
    ("*", Operator::Multiply),
    ("/", Operator::Divide),
    ("%", Operator::Remainder),
];

/// Words with a meaning in the language itself.
pub const KEYWORDS: [&str; 11] = ["on", "to", "if", "else", "while", "repeat", "stop", "and", "or", "not", "none"];

/// Whether a word cannot be the name of anything in a project.
pub fn is_reserved(name: &str) -> bool {
    KEYWORDS.contains(&name) || words::is_built_in(name)
}

#[derive(Clone, PartialEq, Eq, Debug)]
enum Token {
    Word(String),
    Number(Number),
    Text(String),
    Symbol(&'static str),
}

/// Longer ones come first, so that `<=` is not read as `<`.
const SYMBOLS: [&str; 26] = [
    "==", "!=", "<=", ">=", "+=", "-=", "*=", "/=", "&&", "||", "++", "--", "=", "<", ">", "+", "-", "*", "/", "%",
    "(", ")", ",", ".", "!", ":",
];

impl fmt::Display for Token {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            Token::Word(word) => f.write_str(word),
            Token::Number(number) => write!(f, "{number}"),
            Token::Text(text) => write!(f, "\"{text}\""),
            Token::Symbol(symbol) => f.write_str(symbol),
        }
    }
}

/// Limits on what nests, for the same reason as in `outline`.
const MOST_TOKENS: usize = 100;
const MOST_BRANCHES: usize = 100;

/// Split a line into tokens, without its comment. Also returns the line without its comment.
fn tokens(line: &str) -> Result<(Vec<Token>, &str)> {
    let mut tokens = Vec::new();
    let mut rest = line;
    while let Some(first) = rest.chars().next() {
        if first == '#' {
            break;
        }
        if tokens.len() == MOST_TOKENS {
            return problem(
                "this line is too long",
                "work out part of it on a line before, and keep that in a variable",
            );
        }
        if first.is_whitespace() {
            rest = &rest[first.len_utf8()..];
        } else if first.is_ascii_digit() || first == '-' && starts_number(&rest[1..], tokens.last()) {
            // A point belongs to the number only if a digit follows it.
            let digits = |text: &str| text.bytes().take_while(u8::is_ascii_digit).count();
            let sign = usize::from(first == '-');
            let mut end = sign + digits(&rest[sign..]);
            if rest[end..].starts_with('.') && digits(&rest[end + 1..]) > 0 {
                end += 1 + digits(&rest[end + 1..]);
            }
            tokens.push(Token::Number(Number::parse(&rest[..end])?));
            rest = &rest[end..];
        } else if first.is_ascii_alphabetic() || first == '_' {
            let end = rest.bytes().take_while(|c| c.is_ascii_alphanumeric() || *c == b'_').count();
            tokens.push(Token::Word(rest[..end].into()));
            rest = &rest[end..];
        } else if first == '"' {
            let Some(end) = rest[1..].find('"') else {
                return problem("this text has no end", "add a `\"` after it");
            };
            tokens.push(Token::Text(rest[1..=end].into()));
            rest = &rest[end + 2..];
        } else if let Some(symbol) = SYMBOLS.iter().find(|symbol| rest.starts_with(**symbol)) {
            tokens.push(Token::Symbol(symbol));
            rest = &rest[symbol.len()..];
        } else {
            let fix = if first == '\'' { "put text in double quotes, as in \"SCORE\"" } else { "remove it" };
            return problem(format!("`{first}` has no meaning in a script"), fix);
        }
    }
    Ok((tokens, line[..line.len() - rest.len()].trim()))
}

/// Whether a `-` belongs to the number after it, as in `x = -5`, and does not subtract it from
/// something, as in `x -5`.
fn starts_number(rest: &str, before: Option<&Token>) -> bool {
    let after_value = match before {
        Some(Token::Word(word)) => !KEYWORDS.contains(&word.as_str()) || word == "none",
        Some(Token::Symbol(symbol)) => *symbol == ")",
        Some(Token::Number(_) | Token::Text(_)) => true,
        None => false,
    };
    !after_value && rest.starts_with(|c: char| c.is_ascii_digit())
}

/// Read every handler of a script.
pub fn read(nodes: &[Node], errors: &mut Errors) -> Vec<Handler> {
    let mut handlers: Vec<Handler> = Vec::new();
    for node in nodes {
        let event = tokens(&node.text).and_then(|(tokens, text)| event(&tokens, text));
        // The body is read even if its event is wrong, so that one try finds every error.
        let body = block(&node.children, errors);
        let Some(event) = errors.check(node.line, event) else { continue };
        if body.is_empty() && node.children.is_empty() {
            errors.add(node.line, format!("`{event}` has nothing to do"), "add lines under it, indented by 2 spaces");
        }
        if let Some(first) = handlers.iter().find(|handler| handler.event == event) {
            let message = format!("there is already an `{event}` on line {}", first.line);
            errors.add(node.line, message.replace("an `to", "a `to"), "put the lines of both under one of them");
        }
        handlers.push(Handler { line: node.line, event, body });
    }
    handlers
}

fn event(tokens: &[Token], text: &str) -> Result<Event> {
    let words: Option<Vec<&str>> =
        tokens.iter().map(|token| if let Token::Word(word) = token { Some(word.as_str()) } else { None }).collect();
    match words.as_deref() {
        Some(["on", "start"]) => return Ok(Event::Start),
        Some(["on", "update"]) => return Ok(Event::Update),
        Some(["on", "timer"]) => return Ok(Event::Timer),
        Some(["on", "leave"]) => return Ok(Event::Leave),
        Some(["on", "touch", name]) => return Ok(Event::Touch(name.to_string())),
        Some(["to", name]) => {
            check_name("part", name)?;
            return Ok(Event::Routine(name.to_string()));
        }
        _ => {}
    }
    let first = tokens.first().map(ToString::to_string).unwrap_or_default();
    if tokens.last() == Some(&Token::Symbol(":")) {
        return problem(format!("`{text}` ends with a `:`"), "remove the `:`; indenting the next lines is enough");
    }
    match first.as_str() {
        "on" if words.as_deref() == Some(&["on", "touch"]) => {
            problem("`on touch` does not say what is touched", "add an object or a tile, as in `on touch Coin`")
        }
        "on" => problem(
            format!("`{text}` is not something that happens"),
            "use `on start`, `on update`, `on touch Name`, `on timer` or `on leave`",
        ),
        "to" => problem(format!("`{text}` does not name a part"), "write one name after `to`, as in `to bounce`"),
        "def" | "func" | "function" | "fn" | "sub" => {
            problem(format!("`{first}` has no meaning in a script"), "write `to` and a name, as in `to bounce`")
        }
        _ => problem(
            format!("`{text}` is not inside anything that happens"),
            "put it under a line such as `on start` or `on update`, indented by 2 spaces",
        ),
    }
}

/// Read statements that run one after another.
fn block(nodes: &[Node], errors: &mut Errors) -> Vec<Statement> {
    let mut statements = Vec::new();
    let mut branches = 0;
    for node in nodes {
        let result = tokens(&node.text).and_then(|(tokens, text)| Line { tokens, at: 0, text }.statement());
        let body = block(&node.children, errors);
        let Some(first) = errors.check(node.line, result) else { continue };
        let nests = matches!(first, Start::If(_) | Start::Else(_) | Start::While(_) | Start::Repeat(_));
        let text = tokens(&node.text).map(|(_, text)| text.to_string()).unwrap_or_default();
        if nests && node.children.is_empty() {
            errors.add(node.line, format!("`{text}` has nothing to do"), "add lines under it, indented by 2 spaces");
        }
        if let (false, Some(child)) = (nests, node.children.first()) {
            errors.add(child.line, format!("nothing can go under `{text}`"), "indent this line less");
        }
        let what = match first {
            Start::Else(condition) => {
                branches += 1;
                if branches > MOST_BRANCHES {
                    // Once is enough.
                    if branches == MOST_BRANCHES + 1 {
                        let fix = "end this `if` and start another, or use `to` to split it into parts";
                        errors.add(node.line, format!("this `if` has more than {MOST_BRANCHES} `else` lines"), fix);
                    }
                    continue;
                }
                if !otherwise(&mut statements, condition, body, node.line, &text) {
                    errors.add(node.line, format!("`{text}` does not follow an `if`"), "line it up with its `if`");
                }
                continue;
            }
            Start::If(condition) => Action::If { condition, then: body, otherwise: Vec::new() },
            Start::While(condition) => Action::While { condition, body },
            Start::Repeat(count) => Action::Repeat { count, body },
            Start::Whole(what) => what,
        };
        branches = 0;
        statements.push(Statement { line: node.line, text, what });
    }
    statements
}

/// Give the `if` that ends `statements` its `else`, or its `else if` with a condition. Returns
/// whether there was one that can have it.
fn otherwise(
    statements: &mut [Statement],
    condition: Option<Expr>,
    body: Vec<Statement>,
    line: usize,
    text: &str,
) -> bool {
    let Some(Statement { what: Action::If { otherwise: rest, .. }, .. }) = statements.last_mut() else { return false };
    // An `else if` is an `if` that is the only statement of an `else`.
    if rest.first().is_some_and(|first| first.text.starts_with("else")) {
        return otherwise(rest, condition, body, line, text);
    }
    if !rest.is_empty() {
        return false;
    }
    *rest = match condition {
        Some(condition) => vec![Statement {
            line,
            text: text.into(),
            what: Action::If { condition, then: body, otherwise: Vec::new() },
        }],
        None => body,
    };
    true
}

/// A statement before the lines under it have been added.
enum Start {
    If(Expr),
    Else(Option<Expr>),
    While(Expr),
    Repeat(Expr),
    Whole(Action),
}

/// A line being read.
struct Line<'a> {
    tokens: Vec<Token>,
    at: usize,
    text: &'a str,
}

/// What to write in place of something from another language.
const TRANSLATIONS: [(&str, &str); 14] = [
    ("elif", "write `else if`"),
    ("elseif", "write `else if`"),
    ("var", "leave it out; setting a variable makes it"),
    ("let", "leave it out; setting a variable makes it"),
    ("local", "leave it out; setting a variable makes it"),
    ("const", "leave it out; setting a variable makes it"),
    ("return", "write `stop`"),
    ("for", "write `repeat 10` or `while`"),
    ("then", "leave it out"),
    ("end", "leave it out; indenting is enough"),
    ("print", "write `write(0, 0, \"HELLO\")`, with a column and a row from 0 to 15"),
    ("null", "write `none`"),
    ("nil", "write `none`"),
    ("this", "write `self`"),
];

fn translation(word: &str) -> Option<&'static str> {
    TRANSLATIONS.iter().find(|(other, _)| *other == word).map(|(_, fix)| *fix)
}

impl Line<'_> {
    fn next(&self) -> Option<&Token> {
        self.tokens.get(self.at)
    }

    /// Go past a word or symbol if it is next.
    fn skip(&mut self, expected: &str) -> bool {
        let found = match self.next() {
            Some(Token::Word(word)) => word == expected,
            Some(Token::Symbol(symbol)) => *symbol == expected,
            _ => false,
        };
        self.at += usize::from(found);
        found
    }

    fn statement(mut self) -> Result<Start> {
        if self.tokens.last() == Some(&Token::Symbol(":")) {
            return problem(
                format!("`{}` ends with a `:`", self.text),
                "remove the `:`; indenting the next lines is enough",
            );
        }
        if let Some(Token::Word(word)) = self.next()
            && !matches!(self.tokens.get(1), Some(Token::Symbol("=" | "(")))
            && let Some(fix) = translation(word)
        {
            return problem(format!("`{word}` has no meaning in a script"), fix);
        }
        let start = if self.skip("if") {
            Start::If(self.condition()?)
        } else if self.skip("else") {
            let condition = if self.skip("if") { Some(self.condition()?) } else { None };
            Start::Else(condition)
        } else if self.skip("while") {
            Start::While(self.condition()?)
        } else if self.skip("repeat") {
            Start::Repeat(self.expression(0)?)
        } else if self.skip("stop") {
            Start::Whole(Action::Stop)
        } else if matches!(self.next(), Some(Token::Word(word)) if word == "on" || word == "to") {
            return problem(
                format!("`{}` is inside something else", self.text),
                "indent it as far as the other `on` lines",
            );
        } else {
            Start::Whole(self.action()?)
        };
        match self.next() {
            None => Ok(start),
            Some(Token::Symbol("=")) => {
                problem(format!("`{}` has a `=` too many", self.text), "use `==` to ask if two values are equal")
            }
            Some(extra) => {
                problem(format!("`{extra}` is not expected in `{}`", self.text), "remove it, or start a new line")
            }
        }
    }

    fn condition(&mut self) -> Result<Expr> {
        let condition = self.expression(0)?;
        if self.next() == Some(&Token::Symbol("=")) {
            return problem(
                format!("`{}` sets a value instead of asking", self.text),
                "use `==` to ask if two values are equal",
            );
        }
        Ok(condition)
    }

    /// Setting a variable, or calling something.
    fn action(&mut self) -> Result<Action> {
        let target = self.value()?;
        if let Expr::Call(name, arguments) = target {
            return Ok(Action::Call { name, arguments });
        }
        let nothing_done = || {
            let fix = match &target {
                Expr::Name(name) => format!("write `{name} = 0` to set it, or `{name}()` to do it"),
                _ => "write a variable, `=` and a value, as in `speed_x = 2`".into(),
            };
            problem(format!("`{}` does nothing", self.text), fix)
        };
        if !matches!(target, Expr::Name(_) | Expr::Member(..)) {
            return nothing_done();
        }
        let Some(Token::Symbol(symbol)) = self.next() else { return nothing_done() };
        let operator = match *symbol {
            "=" => None,
            "+=" => Some(Operator::Add),
            "-=" => Some(Operator::Subtract),
            "*=" => Some(Operator::Multiply),
            "/=" => Some(Operator::Divide),
            "++" => return problem("`++` has no meaning in a script", "write `+= 1`"),
            "--" => return problem("`--` has no meaning in a script", "write `-= 1`"),
            "==" => {
                return problem(
                    format!("`{}` asks instead of setting a value", self.text),
                    "use a single `=` to set it",
                );
            }
            _ => return nothing_done(),
        };
        self.at += 1;
        let value = self.expression(0)?;
        let value = match operator {
            Some(operator) => Expr::Binary(operator, Box::new(target.clone()), Box::new(value)),
            None => value,
        };
        Ok(Action::Set { target, value })
    }

    /// The operator that comes next, if any.
    fn operator(&self) -> Result<Option<Operator>> {
        let word = match self.next() {
            Some(Token::Word(word)) => word.as_str(),
            Some(Token::Symbol("&&")) => return problem("`&&` has no meaning in a script", "write `and`"),
            Some(Token::Symbol("||")) => return problem("`||` has no meaning in a script", "write `or`"),
            Some(Token::Symbol(symbol)) => symbol,
            _ => return Ok(None),
        };
        Ok(OPERATORS.iter().find(|(text, _)| *text == word).map(|(_, operator)| *operator))
    }

    /// Read operators that are at least as strong as `least`.
    fn expression(&mut self, least: u8) -> Result<Expr> {
        let mut left =
            if self.skip("not") { Expr::Not(Box::new(self.expression(NOT_STRENGTH)?)) } else { self.value()? };
        while let Some(operator) = self.operator()?.filter(|operator| operator.strength() >= least) {
            self.at += 1;
            let right = self.expression(operator.strength() + 1)?;
            if operator.compares() && self.operator()?.is_some_and(Operator::compares) {
                return problem(
                    format!("`{}` compares three things at once", self.text),
                    "compare them two at a time, as in `x > 10 and x < 20`",
                );
            }
            left = Expr::Binary(operator, Box::new(left), Box::new(right));
        }
        Ok(left)
    }

    /// A number, a name, a call, or something in parentheses.
    fn value(&mut self) -> Result<Expr> {
        let Some(token) = self.next().cloned() else {
            return problem(format!("`{}` stops too soon", self.text), "finish it with a value, such as a number");
        };
        self.at += 1;
        match token {
            Token::Number(number) => Ok(Expr::Number(number)),
            Token::Text(text) => Ok(Expr::Text(text)),
            Token::Symbol("-") => Ok(Expr::Negate(Box::new(self.value()?))),
            Token::Symbol("(") => {
                let value = self.expression(0)?;
                self.close()?;
                Ok(value)
            }
            Token::Symbol("!") => problem("`!` has no meaning in a script", "write `not`"),
            Token::Word(word) if KEYWORDS.contains(&word.as_str()) && word != "none" => {
                problem(format!("`{word}` is not a value"), "write a number, a variable or a call before it")
            }
            Token::Word(word) if self.skip("(") => {
                let mut arguments = Vec::new();
                if !self.skip(")") {
                    loop {
                        arguments.push(self.expression(0)?);
                        if !self.skip(",") {
                            break;
                        }
                    }
                    self.close()?;
                }
                Ok(Expr::Call(word, arguments))
            }
            Token::Word(word) if self.skip(".") => match self.next().cloned() {
                Some(Token::Word(member)) => {
                    self.at += 1;
                    if self.next() == Some(&Token::Symbol("(")) {
                        return problem(
                            format!("`{word}.{member}(` has no meaning in a script"),
                            format!("use a variable, as in `{word}.x`"),
                        );
                    }
                    Ok(Expr::Member(word, member))
                }
                _ => {
                    problem(format!("`{word}.` stops too soon"), format!("add one of its variables, as in `{word}.x`"))
                }
            },
            Token::Word(word) => Ok(Expr::Name(word)),
            Token::Symbol(symbol) => problem(
                format!("`{symbol}` is not expected in `{}`", self.text),
                "write a value before it, such as a number",
            ),
        }
    }

    fn close(&mut self) -> Result<()> {
        if self.skip(")") {
            return Ok(());
        }
        match self.next() {
            None => problem(format!("`{}` has a `(` that is never closed", self.text), "add a `)`"),
            Some(token) => {
                problem(format!("`{token}` is not expected in `{}`", self.text), "add a `,` or a `)` before it")
            }
        }
    }
}
