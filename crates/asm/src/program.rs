//! Collects what the source defines: names, code, data, variables and assets.

use crate::args;
use crate::asset::{self, Info, Picture, Sound, Type};
use crate::console::Console;
use crate::copy::{self, Copy};
use crate::error::{Error, Problem, Result, closest, problem};
use crate::eval::{Number, Place, Progress};
use crate::expr::{Cursor, Expr};
use crate::instruction::{self, Instruction};
use crate::lexer::{Token, to_text, visible_name};
use crate::mesh::Model;
use crate::reserved;
use crate::source::{Line, Read, Source, relative_to, split_label};
use std::cell::RefCell;
use std::collections::{BTreeMap, HashMap, HashSet};

/// Pixels on a side of Game Slime 2's largest layer.
const LARGEST_LAYER: i64 = 4096;
/// Pixels on a side of its largest sprite.
const LARGEST_SPRITE: i64 = 256;

pub enum What {
    Constant(Expr),
    Variable(usize),
    /// The label of an item in a bank, or of the end of the bank.
    Label {
        bank: u8,
        far: bool,
        item: usize,
    },
    Asset(usize),
}

impl What {
    pub fn describe(&self) -> &'static str {
        match self {
            What::Constant(_) => "a constant",
            What::Variable(_) => "a variable",
            What::Label { .. } => "a label",
            What::Asset(_) => "an asset",
        }
    }
}

pub struct Symbol {
    pub what: What,
    pub line: usize,
}

pub struct Variable {
    pub name: String,
    pub size: Expr,
    pub line: usize,
    pub address: Option<u32>,
}

pub enum Data {
    Bytes(Vec<Part>),
    Words(Vec<Expr>),
    /// 32-bit numbers.
    Longs(Vec<Expr>),
    Floats(Vec<Expr>),
    Fill(Expr, Option<Expr>),
}

pub enum Part {
    Text(String),
    Value(Expr),
}

pub enum Code {
    Instruction(Instruction),
    Data(Data),
    Copy(Copy),
}

/// Something that takes up space in a bank.
pub struct Item {
    pub line: usize,
    pub code: Code,
}

pub enum Contents {
    Data(Vec<(usize, Data)>),
    /// Pixels that are already palette indexes.
    Art {
        legend: Vec<(char, u8)>,
        picture: Picture<u8>,
    },
    Picture(Picture<[u8; 4]>),
    Sound(Sound),
    Model(Box<Model>),
    File(Vec<u8>),
}

pub struct Asset {
    pub name: String,
    pub line: usize,
    pub kind: Type,
    pub contents: Contents,
    /// The palette asset that its colors come from.
    pub palette: Option<String>,
    /// Options that are numbers.
    pub options: HashMap<&'static str, Expr>,
}

type Memo<T> = RefCell<HashMap<String, Progress<T>>>;

pub struct Program<'a> {
    pub console: Console,
    read: Read<'a>,
    pub lines: Vec<Line>,
    pub errors: RefCell<Vec<(usize, Error)>>,
    pub symbols: HashMap<String, Symbol>,
    /// Names whose definitions have an error.
    pub broken: HashSet<String>,
    pub variables: Vec<Variable>,
    pub assets: Vec<Asset>,
    pub banks: BTreeMap<u8, Vec<Item>>,
    /// The address of each item and of the end of each bank, once known.
    pub addresses: BTreeMap<u8, Vec<usize>>,
    /// `.title`, `.id` and `.system`, then `.reset`, `.vblank`, `.line`, `.sticks`, `.link` and `.rom`, with their
    /// lines.
    pub settings: HashMap<&'static str, (usize, String)>,
    /// How far from its usual place in work RAM the program is laid out.
    pub moved: i64,
    pub constants: Memo<Number>,
    sizes: Memo<i64>,
    infos: Memo<Info>,
}

/// Where the collector is in the source.
struct State {
    bank: u8,
    /// The global label above, and whether it is `.far`.
    scope: Option<(String, bool)>,
    /// An asset whose contents follow.
    open: Option<Asset>,
}

impl<'a> Program<'a> {
    pub fn collect(source: Source, read: Read<'a>) -> Self {
        let mut program = Program {
            console: source.console,
            read,
            lines: source.lines,
            errors: RefCell::new(source.errors),
            symbols: HashMap::new(),
            broken: HashSet::new(),
            variables: Vec::new(),
            assets: Vec::new(),
            banks: BTreeMap::from([(0, Vec::new())]),
            addresses: BTreeMap::new(),
            settings: HashMap::new(),
            moved: 0,
            constants: Memo::default(),
            sizes: Memo::default(),
            infos: Memo::default(),
        };
        let mut state = State { bank: 0, scope: None, open: None };
        for index in 0..program.lines.len() {
            let tokens = program.lines[index].tokens.clone();
            if let Err(problem) = program.line(index, &tokens, &mut state, &source.macros) {
                program.report(index, problem);
                program.broken.extend(defined_name(&tokens));
            }
        }
        if let Err(problem) = program.close_asset(&mut state, false) {
            program.report(program.lines.len().saturating_sub(1), problem);
        }
        program
    }

    /// Record a problem with a line. Returns the problem that stands for "already reported".
    pub fn report(&self, line: usize, problem: Problem) -> Problem {
        if !problem.is_reported() {
            // More than one step can meet the same problem.
            let found = (line, self.lines[line].error(problem));
            let mut errors = self.errors.borrow_mut();
            if !errors.contains(&found) {
                errors.push(found);
            }
        }
        Problem::reported()
    }

    fn line(
        &mut self,
        index: usize,
        tokens: &[Token],
        state: &mut State,
        macros: &HashMap<String, crate::error::Location>,
    ) -> Result<()> {
        if state.open.is_some() {
            if let Some(done) = self.asset_line(index, tokens, state) {
                return done;
            }
            // Not part of an asset: the end is missing. Report that, then read the line as usual.
            if let Err(problem) = self.close_asset(state, false) {
                self.report(index, problem);
            }
        }
        let (label, statement) = split_label(tokens);
        let (far, name) = match label {
            [Token::Directive(_), Token::Name(name), _] => (true, Some(name)),
            [Token::Name(name), _] => (false, Some(name)),
            _ => (false, None),
        };
        if let Some(name) = name {
            if macros.contains_key(name) {
                return problem(format!("`{name}` is already a macro"), "use another name");
            }
            self.label(index, name, far, state)?;
        }
        let statement = scoped(statement, state)?;
        match &statement[..] {
            [] => Ok(()),
            [Token::Name(name), Token::Symbol("="), value @ ..] => {
                if macros.contains_key(name) {
                    return problem(format!("`{name}` is already a macro"), "use another name");
                }
                let mut cursor = Cursor::new(value);
                let value = cursor.expr()?;
                cursor.end()?;
                self.define(name, What::Constant(value), index)
            }
            [Token::Directive(name), rest @ ..] => self.directive(index, name, rest, state),
            [Token::Name(name), rest @ ..] => {
                let code = if let Some(builtin) = copy::find(self.console, name) {
                    Code::Copy(copy::parse(self.console, builtin, rest)?)
                } else if self.console.is_instruction(name) {
                    self.check_return(name, state)?;
                    Code::Instruction(instruction::parse(self.console, name, rest)?)
                } else {
                    let builtins = copy::builtins(self.console).iter().map(|builtin| builtin.name.to_string());
                    return instruction::unknown(
                        self.console,
                        visible_name(name),
                        macros.keys().cloned().chain(builtins),
                    );
                };
                self.add(index, code, state);
                Ok(())
            }
            [Token::Text(_), ..] => {
                problem("this text is not part of an `.art` picture", "for data, write `.byte \"text\"`")
            }
            [token, ..] => problem(
                format!("a line cannot start with `{token}`"),
                "start with a label, an instruction, a directive, a macro or `NAME = value`",
            ),
        }
    }

    fn add(&mut self, line: usize, code: Code, state: &State) {
        self.banks.entry(state.bank).or_default().push(Item { line, code });
    }

    fn define(&mut self, name: &str, what: What, line: usize) -> Result<()> {
        if !name.contains('@') {
            reserved::check(self.console, name)?;
        }
        if let Some(earlier) = self.symbols.get(name) {
            let at = &self.lines[earlier.line].at;
            return problem(
                format!("`{}` is already defined at {at}", visible_name(name)),
                "use another name, or remove one",
            );
        }
        self.symbols.insert(name.into(), Symbol { what, line });
        Ok(())
    }

    fn label(&mut self, line: usize, name: &str, far: bool, state: &mut State) -> Result<()> {
        let bank = state.bank;
        if far && self.console != Console::One {
            return self.unknown_directive(".far");
        }
        let what = What::Label { bank, far, item: self.banks.entry(bank).or_default().len() };
        if name.starts_with('@') {
            if far {
                return problem("a `.far` routine cannot have a local name", "remove the `@`");
            }
            let Some((scope, _)) = &state.scope else { return no_scope(name) };
            return self.define(&format!("{scope}{name}"), what, line);
        }
        state.scope = Some((name.into(), far));
        if far && bank == 0 {
            return problem(
                format!("`{name}` is in bank 0, which every bank can call directly"),
                "remove `.far` and use `call` and `ret`, or put `.bank 1` above it",
            );
        }
        self.define(name, what, line)
    }

    /// `ret` and `retf` must match how the routine is called.
    fn check_return(&self, name: &str, state: &State) -> Result<()> {
        let (scope, far) = state.scope.as_ref().map_or(("", false), |(scope, far)| (scope.as_str(), *far));
        match name {
            "ret" if far => problem(
                format!("`{scope}` is a `.far` routine, so `ret` would return to the wrong place"),
                "use `retf`",
            ),
            "retf" if !far => problem(
                "`retf` only ends a `.far` routine",
                if scope.is_empty() {
                    "use `ret`".into()
                } else {
                    format!("use `ret`, or declare it with `.far {scope}:`")
                },
            ),
            _ => Ok(()),
        }
    }

    fn directive(&mut self, index: usize, name: &str, rest: &[Token], state: &mut State) -> Result<()> {
        if let Some(data) = data(self.console, name, rest)? {
            self.add(index, Code::Data(data), state);
            return Ok(());
        }
        let mut cursor = Cursor::new(rest);
        match name {
            _ if !self.console.directives().contains(&name) => self.unknown_directive(name),
            ".console" => Ok(()), // checked while the lines were read
            ".var" => {
                let name = cursor.name("a name")?;
                cursor.expect(",")?;
                let size = cursor.expr()?;
                cursor.end()?;
                self.define(&name, What::Variable(self.variables.len()), index)?;
                self.variables.push(Variable { name, size, line: index, address: None });
                Ok(())
            }
            ".bank" => {
                let bank = cursor.expr()?;
                cursor.end()?;
                // Constants may be defined further down, but banks shape everything, so only numbers here.
                let Expr::Number(bank) = bank else {
                    return problem("the bank must be written as a number", "use a number from 0 to 255");
                };
                let Ok(bank) = u8::try_from(bank) else {
                    return problem(format!("there is no bank {bank}"), "use a number from 0 to 255");
                };
                (state.bank, state.scope) = (bank, None);
                self.banks.entry(bank).or_default();
                Ok(())
            }
            ".title" | ".id" | ".system" => {
                let [Token::Text(text)] = rest else {
                    return problem(format!("`{name}` needs one quoted text"), format!("write `{name} \"slime\"`"));
                };
                let key = [".title", ".id", ".system"].into_iter().find(|key| *key == name).expect("matched above");
                if key == ".title" && (text.is_empty() || text.len() > 32 || text.contains('\0')) {
                    return problem(format!("the title is {} bytes", text.len()), "use 1 to 32 bytes of text");
                }
                let allowed = |c: u8| c.is_ascii_lowercase() || c.is_ascii_digit() || b"-_".contains(&c);
                if key != ".title" && !((1..=8).contains(&text.len()) && text.bytes().all(allowed)) {
                    let what = if key == ".id" { "a valid game ID" } else { "the name of an operating system" };
                    return problem(
                        format!("{text:?} is not {what}"),
                        "use 1 to 8 lowercase letters, digits, `-` or `_`",
                    );
                }
                self.set(key, text.clone(), index)
            }
            ".reset" | ".vblank" | ".line" => {
                let label = cursor.name("a label")?;
                cursor.end()?;
                let key = [".reset", ".vblank", ".line"].into_iter().find(|key| *key == name).expect("matched above");
                self.set(key, label, index)
            }
            ".sticks" | ".link" | ".rom" => {
                cursor.end()?;
                let key = [".sticks", ".link", ".rom"].into_iter().find(|key| *key == name).expect("matched above");
                self.set(key, String::new(), index)
            }
            ".asset" => self.asset(index, rest, state),
            ".endasset" => problem("there is no asset to end", "remove `.endasset`; an asset with `file=` is one line"),
            ".art" => {
                problem("`.art` only works inside an asset", "put `.asset name, tiles` above it and `.endasset` below")
            }
            ".far" => problem("`.far` needs a label", "write `.far name:`"),
            _ => self.unknown_directive(name),
        }
    }

    fn unknown_directive<T>(&self, name: &str) -> Result<T> {
        let known = self.console.directives();
        let fix = reserved::translation(self.console, name)
            .or_else(|| closest(name, known.iter().copied()).map(|known| format!("did you mean `{known}`?")))
            .unwrap_or_else(|| format!("use one of: {}", known.join(" ")));
        problem(format!("there is no directive `{name}`"), fix)
    }

    fn set(&mut self, key: &'static str, value: String, line: usize) -> Result<()> {
        if let Some((earlier, _)) = self.settings.get(key) {
            return problem(format!("`{key}` is already given at {}", self.lines[*earlier].at), "remove one of them");
        }
        self.settings.insert(key, (line, value));
        Ok(())
    }

    fn asset(&mut self, line: usize, tokens: &[Token], state: &mut State) -> Result<()> {
        const FORM: &str = "write `.asset name, type, option=value`";
        let parts = args::split(tokens)?;
        let (Some([Token::Name(name)]), Some([Token::Name(kind)])) = (parts.first(), parts.get(1)) else {
            return problem("an asset needs a name and a type", FORM);
        };
        let types = || Type::all(self.console).iter().map(|kind| kind.name());
        let Some(&kind) = Type::all(self.console).iter().find(|known| known.name() == kind) else {
            return problem(
                format!("there is no asset type `{kind}`"),
                format!("use one of: {}", types().collect::<Vec<_>>().join(" ")),
            );
        };
        let (mut file, mut palette, mut options) = (None, None, HashMap::new());
        for part in &parts[2..] {
            let Some((option, value)) = args::named(part) else {
                return problem(format!("`{}` is not an option", to_text(part)), FORM);
            };
            let Some(option) = kind.options(self.console).iter().find(|known| **known == option) else {
                return problem(
                    format!("a `{}` asset has no option `{option}`", kind.name()),
                    format!("its options are: {}", kind.options(self.console).join(" ")),
                );
            };
            if options.contains_key(option)
                || (*option == "file" && file.is_some())
                || (*option == "palette" && palette.is_some())
            {
                return problem(format!("`{option}=` is given twice"), "remove one of them");
            }
            match (*option, value) {
                ("file", [Token::Text(path)]) => file = Some(path.clone()),
                ("file", _) => return problem("`file=` needs a quoted name", "write `file=\"cave.png\"`"),
                ("palette", [Token::Name(name)]) => palette = Some(name.clone()),
                ("palette", _) => {
                    return problem("`palette=` needs the name of a palette asset", "write `palette=name`");
                }
                ("loop", [Token::Name(none)]) if none == "none" => {}
                _ => {
                    let mut cursor = Cursor::new(value);
                    options.insert(*option, cursor.expr()?);
                    cursor.end()?;
                }
            }
        }
        let needed: &[&str] = match kind {
            Type::Sprites if self.console == Console::One => &["size"],
            Type::Sprites | Type::Tilemap => &["width", "height"],
            Type::Pcm if file.is_none() => &["rate"],
            _ => &[],
        };
        if kind == Type::Direct && file.is_none() {
            return problem("a `direct` asset needs a picture", "add `file=` and the name of a PNG");
        }
        if kind == Type::Mesh && file.is_none() {
            return problem("a `mesh` asset needs a model", "add `file=` and the name of an OBJ file");
        }
        if kind == Type::Mesh && options.contains_key("radius") && !options.contains_key("parts") {
            return problem("the assembler works out the radius of a mesh with one part", "remove `radius=`");
        }
        if options.contains_key("levels") && file.is_none() {
            return problem("text art has no smaller copies", "use a PNG, or remove `levels=`");
        }
        if self.console != Console::One && kind.is_picture() && file.is_some() && palette.is_none() {
            return problem(
                "a PNG needs a palette to look its colors up in",
                "add `palette=name`, the name of a `palette` asset; it can come from the same PNG",
            );
        }
        if let Some(missing) = needed.iter().find(|option| !options.contains_key(**option)) {
            return problem(
                format!("this `{}` asset needs `{missing}=`", kind.name()),
                format!("add `{missing}=` and a number"),
            );
        }
        if let Some(option) = ["rate", "format"].iter().find(|option| file.is_some() && options.contains_key(**option))
        {
            return problem(format!("the {option} comes from the WAV file"), format!("remove `{option}=`"));
        }
        if options.contains_key("base") && palette.is_none() {
            return problem(
                "`base=` says where a `palette=` is loaded, but there is none",
                "add `palette=name`, or remove `base=`",
            );
        }
        if palette.is_some() && file.is_none() {
            return problem("text art names its colors itself, so `palette=` has no use", "remove `palette=`");
        }
        let contents = match &file {
            Some(file) => {
                let path = relative_to(&self.lines[line].at.file, file);
                let bytes = (self.read)(&path).or_else(|reason| {
                    problem(
                        format!("cannot read `{path}`: {reason}"),
                        "check the path; it is relative to the file it is written in",
                    )
                })?;
                match kind {
                    Type::Tiles | Type::Sprites | Type::Palette | Type::Indexed | Type::Direct => {
                        Contents::Picture(asset::read_png(&bytes)?)
                    }
                    Type::Pcm => Contents::Sound(asset::read_wav(&bytes, self.console)?),
                    Type::Mesh => Contents::Model(Box::new(Model::read(&bytes)?)),
                    _ => Contents::File(bytes),
                }
            }
            None if kind.is_picture() => {
                Contents::Art { legend: Vec::new(), picture: Picture { width: 0, pixels: Vec::new() } }
            }
            None => Contents::Data(Vec::new()),
        };
        self.define(name, What::Asset(self.assets.len()), line)?;
        let asset = Asset { name: name.clone(), line, kind, contents, palette, options };
        if file.is_some() {
            self.assets.push(asset);
        } else {
            state.open = Some(asset);
        }
        Ok(())
    }

    /// Read a line as part of the open asset. Returns `None` if it cannot be part of one.
    fn asset_line(&mut self, index: usize, tokens: &[Token], state: &mut State) -> Option<Result<()>> {
        let asset = state.open.as_mut()?;
        let result = match (tokens, &mut asset.contents) {
            ([Token::Directive(name)], _) if name == ".endasset" => self.close_asset(state, true),
            ([Token::Directive(name), rest @ ..], Contents::Art { legend, .. }) if name == ".art" => match rest {
                [Token::Text(text)] => asset::read_legend(text).map(|new| *legend = new),
                _ => problem("`.art` needs one quoted text", "write `.art \".=0 g=46\"`, then the rows"),
            },
            ([Token::Text(row)], Contents::Art { legend, picture }) => {
                if legend.is_empty() {
                    return Some(problem(
                        "a row of pixels needs an `.art` line above it",
                        "add `.art \".=0 g=46\"` before the first row",
                    ));
                }
                let pixels = asset::read_row(row, legend);
                if picture.width == 0 {
                    picture.width = row.chars().count();
                }
                match pixels {
                    Ok(pixels) if pixels.len() == picture.width => {
                        picture.pixels.extend(pixels);
                        Ok(())
                    }
                    wrong => {
                        // Keep its place, or the picture's height would seem wrong too.
                        picture.pixels.extend(std::iter::repeat_n(0, picture.width));
                        wrong.and_then(|pixels| {
                            problem(
                                format!("this row has {} pixels, but the first has {}", pixels.len(), picture.width),
                                "make every row equally long",
                            )
                        })
                    }
                }
            }
            ([Token::Directive(name), rest @ ..], contents)
                if self.console.data_directives().contains(&name.as_str()) =>
            {
                match contents {
                    Contents::Data(parts) => {
                        scoped(rest, &State { bank: 0, scope: None, open: None }).and_then(|rest| {
                            parts.extend(data(self.console, name, &rest)?.map(|data| (index, data)));
                            Ok(())
                        })
                    }
                    _ => problem(
                        format!("a `{}` asset holds a picture, not `{name}`", asset.kind.name()),
                        "use `.art`, or `file=` with a PNG",
                    ),
                }
            }
            ([Token::Directive(name), ..], _) if name == ".art" => problem(
                format!("a `{}` asset cannot hold `.art`", asset.kind.name()),
                "use `.byte`, `.word` or `.fill`",
            ),
            _ => return None,
        };
        Some(result)
    }

    /// Finish the open asset, if any. `ended` is whether `.endasset` was there.
    fn close_asset(&mut self, state: &mut State, ended: bool) -> Result<()> {
        let Some(asset) = state.open.take() else { return Ok(()) };
        let name = asset.name.clone();
        self.assets.push(asset);
        if ended {
            Ok(())
        } else {
            problem(format!("the asset `{name}` has no end"), "add `.endasset` after its contents")
        }
    }

    /// Work something out once, however often it is needed.
    pub fn once<T: std::marker::Copy>(
        &self,
        memo: &Memo<T>,
        name: &str,
        work: impl FnOnce() -> Result<T>,
    ) -> Result<T> {
        let before = memo.borrow().get(name).copied();
        match before {
            Some(Progress::Done(value)) => return Ok(value),
            Some(Progress::Failed) => return Err(Problem::reported()),
            Some(Progress::Started) => {
                return problem(
                    format!("this depends on `{name}`, which depends on this"),
                    "give one of them a number",
                );
            }
            None => {}
        }
        memo.borrow_mut().insert(name.into(), Progress::Started);
        let result = work().map_err(|problem| match self.symbols.get(name) {
            Some(symbol) => self.report(symbol.line, problem),
            None => problem,
        });
        let progress = result.as_ref().map_or(Progress::Failed, |value| Progress::Done(*value));
        memo.borrow_mut().insert(name.into(), progress);
        result
    }

    pub fn variable_size(&self, index: usize) -> Result<i64> {
        let (variable, ram) = (&self.variables[index], self.console.ram());
        self.once(&self.sizes, &variable.name, || {
            self.eval_within(&variable.size, Place::Size, "the size", 1, ram.end - ram.start)
        })
    }

    pub fn data_size(&self, data: &Data) -> Result<usize> {
        Ok(match data {
            Data::Bytes(parts) => {
                parts.iter().map(|part| if let Part::Text(text) = part { text.len() } else { 1 }).sum()
            }
            Data::Words(values) => values.len() * 2,
            Data::Longs(values) | Data::Floats(values) => values.len() * 4,
            Data::Fill(count, _) => {
                let bank = self.code_range(0);
                let most = if self.console == Console::One { bank.end } else { bank.end - bank.start };
                self.eval_within(count, Place::Size, "the count", 0, most)? as usize
            }
        })
    }

    pub fn asset_index(&self, name: &str) -> Result<usize> {
        match &self.find(name)?.what {
            What::Asset(index) => Ok(*index),
            other => problem(format!("`{name}` is {}, not an asset", other.describe()), "use the name of an `.asset`"),
        }
    }

    pub fn asset_info(&self, index: usize) -> Result<Info> {
        let asset = &self.assets[index];
        self.once(&self.infos, &asset.name, || self.work_out_info(asset))
    }

    fn work_out_info(&self, asset: &Asset) -> Result<Info> {
        let option = |name: &str, min, max| match asset.options.get(name) {
            Some(expr) => self.eval_within(expr, Place::Size, &format!("`{name}`"), min, max).map(Some),
            None => Ok(None),
        };
        let most = if asset.kind == Type::Sprites { LARGEST_SPRITE } else { 0xFFFF };
        let (width, height) = (option("width", 1, most)?.unwrap_or(0), option("height", 1, most)?.unwrap_or(0));
        // A whole picture is not cut into images.
        let whole = matches!(asset.kind, Type::Indexed | Type::Direct);
        let image = match asset.kind {
            Type::Tiles => [8, 8],
            Type::Sprites if self.console != Console::One => [width as usize, height as usize],
            Type::Sprites => match option("size", 4, 32)? {
                Some(size @ (4 | 8 | 16 | 32)) => [size as usize; 2],
                size => return problem(format!("`size` is {}", size.unwrap_or_default()), "use 4, 8, 16 or 32"),
            },
            _ => [1, 1],
        };
        let levels = option("levels", 0, 8)?.unwrap_or(0) as u16;
        let length = match &asset.contents {
            Contents::Data(parts) => {
                let mut length = 0usize;
                for (line, data) in parts {
                    length = length.next_multiple_of(self.alignment(data));
                    length += self.data_size(data).map_err(|problem| self.report(*line, problem))?;
                }
                length
            }
            Contents::Art { picture, .. } if picture.pixels.is_empty() => 0,
            Contents::Art { picture, .. } => picture.check_size(image).map(|()| picture.pixels.len())?,
            Contents::Picture(picture) if asset.kind == Type::Palette => match self.console {
                Console::One => picture.pixels.len() * 4,
                Console::Two | Console::Station => asset::colors16(picture)?.len(),
            },
            Contents::Picture(picture) if whole => {
                let [width, height] = [picture.width, picture.height()];
                if levels > 0 && !(width.is_power_of_two() && height.is_power_of_two()) {
                    return problem(
                        format!("a picture of {width}x{height} pixels cannot have `levels=`"),
                        "make each side 8, 16, 32, 64, 128 or 256 pixels, as the 3D unit needs it",
                    );
                }
                let most = width.max(height).ilog2();
                if u32::from(levels) > most {
                    return problem(
                        format!(
                            "a picture of {width}x{height} pixels has {most} smaller copies, but `levels` is {levels}"
                        ),
                        format!("use `levels={most}` or less"),
                    );
                }
                let pixels: usize = (0..=levels).map(|level| (width >> level).max(1) * (height >> level).max(1)).sum();
                pixels * if asset.kind == Type::Direct { 2 } else { 1 }
            }
            Contents::Picture(picture) => picture.check_size(image).map(|()| picture.pixels.len())?,
            Contents::Model(model) => model.size(),
            Contents::Sound(Sound { samples: bytes, .. }) | Contents::File(bytes) => bytes.len(),
        };
        if length == 0 {
            return problem(format!("the asset `{}` is empty", asset.name), "add its contents, then `.endasset`");
        }
        let (rate, format) = match &asset.contents {
            Contents::Sound(Sound { rate, format, .. }) => (*rate, *format),
            _ => (option("rate", 1, 48_000)?.unwrap_or(0) as u16, option("format", 0, 3)?.unwrap_or(0) as u16),
        };
        let element = match asset.kind {
            Type::Tiles | Type::Sprites => image[0] * image[1],
            Type::Palette if self.console == Console::One => 4,
            Type::Palette | Type::Direct => 2,
            Type::Tilemap if self.console == Console::One => 2,
            Type::Tilemap => 4,
            Type::Pcm => asset::sample_size(format),
            Type::Data | Type::Indexed | Type::Mesh => 1,
        };
        if !length.is_multiple_of(element) {
            return problem(
                format!("the asset is {length} bytes, but one element of a `{}` asset is {element}", asset.kind.name()),
                "complete the last element",
            );
        }
        let count = length / element;
        if asset.kind == Type::Palette && count > 256 {
            return problem(format!("the palette has {count} colors"), "use at most 256");
        }
        if asset.kind == Type::Tilemap && width * height != count as i64 {
            return problem(
                format!("the map is {width}x{height}, which is {} entries, but it has {count}", width * height),
                format!(
                    "write one `{}` entry per tile, or correct the size",
                    if self.console == Console::One { ".word" } else { ".long" }
                ),
            );
        }
        let (width, height) = match &asset.contents {
            Contents::Picture(Picture { width, pixels }) if whole => (*width as i64, (pixels.len() / width) as i64),
            Contents::Art { picture, .. } if whole => (picture.width as i64, picture.height() as i64),
            _ => (width, height),
        };
        if whole && width.max(height) > LARGEST_LAYER {
            return problem(
                format!("the picture is {width}x{height} pixels"),
                format!("make it at most {LARGEST_LAYER} on each side, which is as large as a layer can be"),
            );
        }
        let loop_point = option("loop", 0, (count as i64 - 1).min(self.console.no_loop() - 1))?;
        Ok(Info {
            kind: asset.kind,
            length,
            element,
            image,
            rate,
            loop_point: loop_point.map(|sample| sample as u32),
            format,
            width: width as u16,
            height: height as u16,
            levels,
        })
    }

    /// The number of an asset, and its address on Game Slime 2.
    pub fn asset_address(&self, name: &str) -> Result<(usize, i64)> {
        let index = self.asset_index(name)?;
        // The assets come last, before the end.
        let addresses = &self.addresses[&0];
        Ok((index, addresses[addresses.len() - 1 - self.assets.len() + index] as i64))
    }

    /// The address of a label.
    pub fn address(&self, symbol: &Symbol) -> Result<u32> {
        let What::Label { bank, item, .. } = symbol.what else { unreachable!("not a label") };
        Ok(self.addresses[&bank][item] as u32)
    }
}

/// The name a broken line meant to define, so that its uses are not reported as well.
fn defined_name(tokens: &[Token]) -> Option<String> {
    let (label, statement) = split_label(tokens);
    match (label, statement) {
        ([.., Token::Name(name), _], _) => Some(name.clone()),
        (_, [Token::Name(name), Token::Symbol("="), ..]) => Some(name.clone()),
        (_, [Token::Directive(directive), Token::Name(name), ..]) if directive == ".var" || directive == ".asset" => {
            Some(name.clone())
        }
        _ => None,
    }
}

fn no_scope<T>(name: &str) -> Result<T> {
    problem(
        format!("the local label `{}` has no global label above it", visible_name(name)),
        "put it under a label without `@`",
    )
}

/// Add the global label above to the name of each local label.
fn scoped(tokens: &[Token], state: &State) -> Result<Vec<Token>> {
    let add = |token: &Token| match (token, &state.scope) {
        (Token::Name(name), Some((scope, _))) if name.starts_with('@') => Ok(Token::Name(format!("{scope}{name}"))),
        (Token::Name(name), None) if name.starts_with('@') => no_scope(name),
        _ => Ok(token.clone()),
    };
    tokens.iter().map(add).collect()
}

/// Read a data directive. Returns `None` if it is something else.
fn data(console: Console, name: &str, tokens: &[Token]) -> Result<Option<Data>> {
    if !console.data_directives().contains(&name) {
        return Ok(None);
    }
    let value = |tokens: &[Token]| {
        let mut cursor = Cursor::new(tokens);
        let value = cursor.expr()?;
        cursor.end()?;
        Ok(value)
    };
    let parts = args::split(tokens)?;
    if parts.is_empty() {
        return problem(format!("`{name}` has no values"), format!("write `{name} 1`"));
    }
    Ok(Some(match name {
        ".byte" => {
            let part = |tokens: &&[Token]| match tokens {
                [Token::Text(text)] => Ok(Part::Text(text.clone())),
                _ => value(tokens).map(Part::Value),
            };
            Data::Bytes(parts.iter().map(part).collect::<Result<_>>()?)
        }
        ".word" => Data::Words(parts.into_iter().map(value).collect::<Result<_>>()?),
        ".long" => Data::Longs(parts.into_iter().map(value).collect::<Result<_>>()?),
        ".float" => Data::Floats(parts.into_iter().map(value).collect::<Result<_>>()?),
        _ => match parts[..] {
            [count] => Data::Fill(value(count)?, None),
            [count, byte] => Data::Fill(value(count)?, Some(value(byte)?)),
            _ => return problem("`.fill` takes a count and one value", "write `.fill count, value`"),
        },
    }))
}
