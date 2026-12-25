//! Reads the source files and expands includes and macros into one list of lines.

use crate::args;
use crate::console::Console;
use crate::error::{Error, Location, Problem, Result, closest, problem};
use crate::lexer::{Token, lex};
use crate::quests;
use crate::reserved;
use std::collections::{HashMap, HashSet};

/// Reads a file, or says why it cannot.
pub type Read<'a> = &'a dyn Fn(&str) -> std::result::Result<Vec<u8>, String>;

/// A line of the program after expansion.
#[derive(Clone, Debug)]
pub struct Line {
    pub at: Location,
    /// The line outside any macro that led here, if this line is from a macro.
    pub used_at: Option<Location>,
    pub tokens: Vec<Token>,
}

impl Line {
    pub fn error(&self, problem: Problem) -> Error {
        Error { at: self.at.clone(), used_at: self.used_at.clone(), problem }
    }
}

struct Macro {
    at: Location,
    params: Vec<(String, Option<Vec<Token>>)>,
    body: Vec<(Location, Vec<Token>)>,
}

/// The expanded program. Each error comes with the number of the line it precedes.
pub struct Source {
    pub console: Console,
    pub lines: Vec<Line>,
    pub errors: Vec<(usize, Error)>,
    /// Where each macro is defined.
    pub macros: HashMap<String, Location>,
    /// A quest file has mistakes, so the names it defines are missing.
    pub quests_missing: bool,
}

struct Expander<'a> {
    read: Read<'a>,
    console: Console,
    /// Where the program says which console it is for.
    console_line: Option<Location>,
    lines: Vec<Line>,
    errors: Vec<(usize, Error)>,
    macros: HashMap<String, Macro>,
    files: HashSet<String>,
    /// Macros used so far, to tell their local labels apart.
    uses: usize,
    quests_missing: bool,
}

pub fn expand(path: &str, read: Read) -> Source {
    // Windows takes both kinds of slash, and the paths of included files are made with this one.
    let path = &if cfg!(windows) { path.replace('\\', "/") } else { path.into() };
    let (console, console_line) = find_console(path, read);
    let mut expander = Expander {
        read,
        console,
        console_line,
        lines: Vec::new(),
        errors: Vec::new(),
        macros: HashMap::new(),
        files: HashSet::new(),
        uses: 0,
        quests_missing: false,
    };
    if let Err(problem) = expander.file(path) {
        expander.error(&Location { file: path.into(), line: 1 }, None, problem);
    }
    let macros = expander.macros.into_iter().map(|(name, m)| (name, m.at)).collect();
    let Expander { lines, errors, quests_missing, .. } = expander;
    Source { console, lines, errors, macros, quests_missing }
}

/// The console a program is for, and the line that says so. The line has to be the first one of
/// the program, because names and instructions depend on it. Its mistakes are reported later.
fn find_console(path: &str, read: Read) -> (Console, Option<Location>) {
    let text = read(path).ok().and_then(|bytes| String::from_utf8(bytes).ok()).unwrap_or_default();
    let first = text.lines().enumerate().map(|(i, line)| (i + 1, lex(line))).find(|(_, tokens)| match tokens {
        Ok(tokens) => !tokens.is_empty(),
        Err(_) => true,
    });
    match first {
        Some((line, Ok(tokens))) => match &tokens[..] {
            [Token::Directive(name), rest @ ..] if name == ".console" => {
                let console = match rest {
                    [Token::Number(number, _)] => Console::from_number(*number),
                    _ => None,
                };
                (console.unwrap_or(Console::One), Some(Location { file: path.into(), line }))
            }
            _ => (Console::One, None),
        },
        _ => (Console::One, None),
    }
}

/// A path written in `file`, seen from where the assembler runs.
pub fn relative_to(file: &str, path: &str) -> String {
    let folder = if path.starts_with('/') { "" } else { file.rsplit_once('/').map_or("", |(folder, _)| folder) };
    let rooted = path.starts_with('/') || file.starts_with('/');
    let mut parts: Vec<&str> = Vec::new();
    for part in folder.split('/').chain(path.split('/')) {
        match part {
            "" | "." => {}
            ".." if parts.last().is_some_and(|last| *last != "..") => {
                parts.pop();
            }
            _ => parts.push(part),
        }
    }
    format!("{}{}", if rooted { "/" } else { "" }, parts.join("/"))
}

/// Split a line into its label, if any, and its statement.
pub fn split_label(tokens: &[Token]) -> (&[Token], &[Token]) {
    let size = match tokens {
        [Token::Name(_), Token::Symbol(":"), ..] => 2,
        [Token::Directive(far), Token::Name(_), Token::Symbol(":"), ..] if far == ".far" => 3,
        _ => 0,
    };
    tokens.split_at(size)
}

impl Expander<'_> {
    fn error(&mut self, at: &Location, used_at: Option<&Location>, problem: Problem) {
        let error = Error { at: at.clone(), used_at: used_at.cloned(), problem };
        self.errors.push((self.lines.len(), error));
    }

    fn file(&mut self, path: &str) -> Result<()> {
        if !self.files.insert(path.into()) {
            return problem(format!("`{path}` is already included"), "include each file once, from one place");
        }
        let bytes = match (self.read)(path) {
            Ok(bytes) => bytes,
            Err(reason) => {
                return problem(
                    format!("cannot read `{path}`: {reason}"),
                    "check the path; it is relative to the file it is written in",
                );
            }
        };
        let Ok(text) = String::from_utf8(bytes) else {
            return problem(format!("`{path}` is not UTF-8 text"), "save it as UTF-8");
        };
        if path.ends_with(".yaml") {
            self.quests(path, &text);
            return Ok(());
        }
        let mut open: Option<(String, Macro)> = None;
        for (i, line) in text.lines().enumerate() {
            let at = Location { file: path.into(), line: i + 1 };
            let tokens = match lex(line) {
                Ok(tokens) => tokens,
                Err(problem) => {
                    self.error(&at, None, problem);
                    continue;
                }
            };
            match (tokens.first(), &mut open) {
                (Some(Token::Directive(name)), Some(_)) if name == ".endm" => {
                    let (name, definition) = open.take().expect("a macro is open");
                    self.macros.insert(name, definition);
                }
                (Some(Token::Directive(name)), None) if name == ".macro" => match self.start_macro(&at, &tokens[1..]) {
                    Ok(started) => open = Some(started),
                    Err(problem) => {
                        self.error(&at, None, problem);
                        // Skip the body quietly: its real problem is the first line.
                        let params = Vec::new();
                        open = Some((String::new(), Macro { at, params, body: Vec::new() }));
                    }
                },
                (_, Some((name, definition))) => {
                    if name.is_empty() {
                        continue;
                    }
                    match check_body(self.console, &tokens, definition) {
                        Ok(()) => definition.body.push((at, tokens)),
                        Err(problem) => self.error(&at, None, problem),
                    }
                }
                (_, None) => self.line(at, None, tokens, &[]),
            }
        }
        match open {
            Some((_, definition)) => {
                let problem = Problem { message: "this macro has no end".into(), fix: "add `.endm` after it".into() };
                self.error(&definition.at, None, problem);
                Ok(())
            }
            None => Ok(()),
        }
    }

    /// Add the lines that a quest file stands for.
    fn quests(&mut self, path: &str, text: &str) {
        let at = |line| Location { file: path.into(), line };
        if self.console != Console::One {
            let message = format!("quest files do not work on {} yet", self.console.title());
            self.error(&at(1), None, Problem { message, fix: "write the tables in assembly".into() });
            self.quests_missing = true;
            return;
        }
        match quests::translate(text) {
            Ok(lines) => {
                for (line, text) in lines {
                    let tokens = lex(&text).expect("the lines of a quest file are well formed");
                    self.line(at(line), None, tokens, &[]);
                }
            }
            Err(errors) => {
                self.quests_missing = true;
                errors.into_iter().for_each(|(line, problem)| self.error(&at(line), None, problem));
            }
        }
    }

    fn start_macro(&self, at: &Location, tokens: &[Token]) -> Result<(String, Macro)> {
        let Some((Token::Name(name), rest)) = tokens.split_first() else {
            return problem("the macro has no name", "write `.macro name parameter, parameter=default`");
        };
        reserved::check(self.console, name)?;
        if let Some(earlier) = self.macros.get(name) {
            return problem(format!("`{name}` is already defined at {}", earlier.at), "use another name");
        }
        let mut params: Vec<(String, Option<Vec<Token>>)> = Vec::new();
        for part in args::split(rest)? {
            let (param, default) = match (args::named(part), part) {
                (Some((_, [])), _) => return problem("a default is missing after `=`", "add it, or remove the `=`"),
                (Some((param, default)), _) => (param.to_string(), Some(default.to_vec())),
                (None, [Token::Name(param)]) => (param.clone(), None),
                _ => return problem("this is not a list of parameters", "write `parameter, parameter=default`"),
            };
            if param.starts_with('@') || params.iter().any(|(other, _)| *other == param) {
                return problem(
                    format!("`{param}` cannot be a parameter here"),
                    "give each parameter its own plain name",
                );
            }
            params.push((param, default));
        }
        Ok((name.clone(), Macro { at: at.clone(), params, body: Vec::new() }))
    }

    /// Add a line, expanding it if it is an include or uses a macro.
    /// `inside` lists the macros being expanded.
    fn line(&mut self, at: Location, used_at: Option<Location>, tokens: Vec<Token>, inside: &[&str]) {
        let (label, statement) = split_label(&tokens);
        let result = match statement {
            [Token::Directive(name), rest @ ..] if name == ".include" => {
                self.label(&at, used_at.as_ref(), label);
                match rest {
                    [Token::Text(path)] => self.file(&relative_to(&at.file, path)),
                    _ => problem("`.include` needs one file name", "write `.include \"enemies.asm\"`"),
                }
            }
            [Token::Directive(name), rest @ ..] if name == ".console" => match rest {
                _ if self.console_line.as_ref() != Some(&at) => problem(
                    "`.console` is not the first line of the program",
                    "move it to the top of the file that the assembler starts with",
                ),
                [Token::Number(1..=3, _)] => Ok(()),
                _ => problem(
                    "`.console` needs the number of a console",
                    "write `.console 1`, `.console 2` or `.console 3`",
                ),
            },
            [Token::Directive(name), ..] if name == ".endm" => problem("there is no macro to end", "remove `.endm`"),
            [Token::Name(name), rest @ ..] if self.macros.contains_key(name) && args::named(statement).is_none() => {
                self.label(&at, used_at.as_ref(), label);
                self.use_macro(name, rest, used_at.as_ref().unwrap_or(&at), inside)
            }
            [] if label.is_empty() => Ok(()),
            _ => {
                self.lines.push(Line { at, used_at, tokens });
                return;
            }
        };
        if let Err(problem) = result {
            self.error(&at, used_at.as_ref(), problem);
        }
    }

    /// Add the label of a line whose statement expands to other lines.
    fn label(&mut self, at: &Location, used_at: Option<&Location>, label: &[Token]) {
        if !label.is_empty() {
            self.lines.push(Line { at: at.clone(), used_at: used_at.cloned(), tokens: label.to_vec() });
        }
    }

    fn use_macro(&mut self, name: &str, tokens: &[Token], used_at: &Location, inside: &[&str]) -> Result<()> {
        if inside.contains(&name) {
            return problem(format!("the macro `{name}` uses itself"), "write a routine with a loop instead");
        }
        let definition = &self.macros[name];
        let params: Vec<&str> = definition.params.iter().map(|(param, _)| param.as_str()).collect();
        let mut values = HashMap::new();
        for ((param, default), given) in definition.params.iter().zip(args::assign(name, &params, tokens)?) {
            match given.or(default.as_deref()) {
                Some(value) => values.insert(param.clone(), as_one_value(value)),
                None => {
                    return problem(
                        format!("`{name}` needs a value for `{param}`"),
                        format!("its parameters are: {}", params.join(", ")),
                    );
                }
            };
        }
        self.uses += 1;
        let mut lines = Vec::new();
        for (at, body) in &definition.body {
            let mut tokens = Vec::new();
            for token in body {
                match token {
                    Token::Parameter(param) => tokens.extend(values[param].iter().cloned()),
                    Token::Name(local) if local.starts_with('@') => {
                        tokens.push(Token::Name(format!("{local}'{}", self.uses)));
                    }
                    _ => tokens.push(token.clone()),
                }
            }
            lines.push((at.clone(), tokens));
        }
        let inside = [inside, &[name]].concat();
        for (at, tokens) in lines {
            self.line(at, Some(used_at.clone()), tokens, &inside);
        }
        Ok(())
    }
}

/// Check a line of a macro when it is defined, so that a mistake is reported once.
fn check_body(console: Console, tokens: &[Token], definition: &Macro) -> Result<()> {
    let params = || definition.params.iter().map(|(param, _)| param.as_str());
    for token in tokens {
        if let Token::Parameter(name) = token
            && !params().any(|param| param == name)
        {
            let fix = match closest(name, params()) {
                Some(param) => format!("did you mean `\\{param}`?"),
                None => "add it to the `.macro` line".into(),
            };
            return problem(format!("`\\{name}` is not a parameter of this macro"), fix);
        }
    }
    let (label, statement) = split_label(tokens);
    let fix = "define it outside the macro, and pass its name as an argument";
    match (label, statement) {
        ([Token::Name(name), ..], _) if !name.starts_with('@') => {
            problem(format!("a macro cannot define the global label `{name}`"), "use a local label, such as `@loop`")
        }
        ([Token::Directive(_), ..], _) => problem("a macro cannot define a `.far` routine", fix),
        (_, [Token::Name(name), Token::Symbol("="), ..]) => {
            problem(format!("a macro cannot define the constant `{name}`"), fix)
        }
        (_, [Token::Directive(name), ..]) if !console.data_directives().contains(&name.as_str()) => {
            problem(format!("a macro cannot contain `{name}`"), "write it outside the macro")
        }
        _ => Ok(()),
    }
}

/// Put an argument in parentheses if operators next to it could split it.
fn as_one_value(tokens: &[Token]) -> Vec<Token> {
    let operand = matches!(tokens, [_] | [Token::Symbol("#" | "["), ..]);
    let one_call = matches!(tokens, [Token::Name(_), Token::Symbol("("), inner @ .., Token::Symbol(")")]
        if !inner.iter().any(|token| token.is(")")));
    if operand || one_call {
        return tokens.to_vec();
    }
    [&[Token::Symbol("(")], tokens, &[Token::Symbol(")")]].concat()
}

#[cfg(test)]
mod tests {
    use super::relative_to;

    #[test]
    fn paths_start_at_the_file_they_are_in() {
        for (file, path, expected) in [
            ("game.asm", "a.png", "a.png"),
            ("games/x/game.asm", "../art/./a.png", "games/art/a.png"),
            ("/g/game.asm", "a.png", "/g/a.png"),
            ("game.asm", "../a.png", "../a.png"),
            ("games/game.asm", "/tmp/a.png", "/tmp/a.png"),
        ] {
            assert_eq!(relative_to(file, path), expected);
        }
    }
}
