//! A project: what the text of a `.maker` file says, before any script is compiled.
//! `docs/MAKER.md` defines the format.

use crate::Errors;
use crate::number::Number;
use crate::outline::{self, Node};
use crate::script::{self, Handler};
use slime_asm::error::{Problem, Result, closest, problem};

/// The first line of every project.
pub const FIRST_LINE: &str = "slime maker 1";

/// The name that stands for no image, and for a cell of a room with no tile.
pub const NONE: &str = "none";

/// Something the project says, and the line that says it.
#[derive(Clone, PartialEq, Eq, Debug, Default)]
pub struct At<T> {
    pub line: usize,
    pub value: T,
}

#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Variable {
    pub line: usize,
    pub name: String,
    pub value: Value,
}

/// The first value of a variable.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Value {
    Number(Number),
    /// An image, a tile, a room or a sound.
    Name(String),
}

/// Pictures of the same size, one byte for each pixel.
#[derive(Clone, PartialEq, Eq, Debug, Default)]
pub struct Image {
    pub line: usize,
    pub name: String,
    /// Width and height in pixels.
    pub size: usize,
    /// Frames that each picture shows, or 0 to stay on one.
    pub speed: u8,
    pub pictures: Vec<Vec<u8>>,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug, Default)]
pub enum TileType {
    #[default]
    Empty,
    Solid,
    Platform,
}

#[derive(Clone, PartialEq, Eq, Debug, Default)]
pub struct Tile {
    pub line: usize,
    pub name: String,
    pub what: TileType,
    pub picture: Vec<u8>,
}

#[derive(Clone, PartialEq, Eq, Debug, Default)]
pub struct Sound {
    pub line: usize,
    pub name: String,
    /// The value of a `WAVE_` name.
    pub wave: u8,
    pub pulse: u8,
    /// As in the register `SYNTH_PITCH`.
    pub pitch: u16,
    /// Added to the pitch each frame.
    pub slide: i16,
    pub attack: u8,
    pub decay: u8,
    pub sustain: u8,
    pub release: u8,
    pub length: u8,
    pub volume: u8,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug, Default)]
pub enum Move {
    #[default]
    Freely,
    Falls,
    Patrol,
    Platformer,
    Walker,
}

/// The part of an image that touches things.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Box {
    pub x: u8,
    pub y: u8,
    pub width: u8,
    pub height: u8,
}

#[derive(Clone, PartialEq, Eq, Debug, Default)]
pub struct Object {
    pub line: usize,
    pub name: String,
    pub image: Option<At<String>>,
    /// `None` to fit the image.
    pub box_: Option<Box>,
    /// The sprite's layer: 0 behind the tiles, 1 in front of them, 2 in front of other objects.
    pub layer: u8,
    pub moves: Move,
    pub solid: bool,
    pub turns: bool,
    pub speed: Number,
    pub jump: Number,
    pub gravity: Number,
    pub variables: Vec<Variable>,
    pub handlers: Vec<Handler>,
}

/// An object in a room.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Place {
    pub line: usize,
    pub object: String,
    pub x: i16,
    pub y: i16,
    /// First values that differ from the object's own.
    pub values: Vec<(String, Value)>,
}

#[derive(Clone, PartialEq, Eq, Debug, Default)]
pub struct Room {
    pub line: usize,
    pub name: String,
    pub background: u8,
    pub follow: Option<At<String>>,
    pub columns: usize,
    /// The name of the tile in each cell, row by row, as an index in `key`.
    pub cells: Vec<usize>,
    pub key: Vec<At<String>>,
    pub places: Vec<Place>,
}

impl Room {
    pub fn rows(&self) -> usize {
        self.cells.len() / self.columns.max(1)
    }
}

#[derive(Clone, PartialEq, Eq, Debug, Default)]
pub struct Project {
    pub title: String,
    pub id: String,
    pub start: At<String>,
    pub variables: Vec<Variable>,
    pub images: Vec<Image>,
    pub tiles: Vec<Tile>,
    pub sounds: Vec<Sound>,
    pub objects: Vec<Object>,
    pub rooms: Vec<Room>,
}

/// The sections a project can have.
const SECTIONS: [&str; 6] = ["game", "image", "tile", "sound", "object", "room"];

/// The most of each thing there can be.
pub const MOST_TILES: usize = 255;
pub const MOST_PLACES: usize = 64;
const MOST: [(&str, usize); 5] = [("image", 100), ("tile", MOST_TILES), ("sound", 100), ("object", 100), ("room", 100)];
/// Rooms are at least a screen in size, 16 tiles, and at most this.
const LARGEST_ROOM: usize = 64;
const TILE_SIZE: usize = 8;

impl Project {
    pub fn read(text: &str, errors: &mut Errors) -> Project {
        let mut project = Project::default();
        let mut nodes = outline::read(text, errors);
        if nodes.first().is_none_or(|node| node.text != FIRST_LINE || node.line != 1) {
            errors.add(1, "this is not a Slime Maker project", format!("start with the line `{FIRST_LINE}`"));
            return project;
        }
        let mut game = None;
        for node in nodes.split_off(1) {
            let (section, name) = node.split();
            if !SECTIONS.contains(&section) {
                let fix = match closest(section, SECTIONS) {
                    Some(section) => format!("did you mean `{section}`?"),
                    None => format!("use one of these: {}", list(&SECTIONS)),
                };
                errors.add(node.line, format!("there is no section called `{section}`"), fix);
                continue;
            }
            if section == "game" {
                if let Some(first) = game.replace(node.line) {
                    errors.add(node.line, format!("the game is already described on line {first}"), "put both in one");
                }
                project.game(&node, errors);
                continue;
            }
            errors.check(node.line, check_name(section, name));
            let (line, name) = (node.line, name.to_string());
            match section {
                "image" => project.images.push(Image { line, name, ..image(&node, errors) }),
                "tile" => project.tiles.push(Tile { line, name, ..tile(&node, errors) }),
                "sound" => project.sounds.push(Sound { line, name, ..sound(&node, errors) }),
                "object" => project.objects.push(Object { line, name, ..object(&node, errors) }),
                _ => project.rooms.push(Room { line, name, ..room(&node, errors) }),
            }
        }
        if game.is_none() {
            errors.add(
                1,
                "the project has no `game` section",
                "add `game`, with a `title`, an `id` and a `start` under it",
            );
        }
        project.check_sections(errors);
        project
    }

    fn game(&mut self, node: &Node, errors: &mut Errors) {
        let fields = Fields::new(node, &["title", "id", "start", "variable"], errors);
        self.title = fields.take("title", errors, |_, text| match text.len() {
            1..=32 => Ok(text.into()),
            _ => problem(format!("the title is {} bytes long", text.len()), "use 1 to 32, where most letters are 1"),
        });
        self.id = fields.take("id", errors, |_, text| {
            let allowed = |c: u8| c.is_ascii_lowercase() || c.is_ascii_digit() || c == b'-' || c == b'_';
            if (1..=8).contains(&text.len()) && text.bytes().all(allowed) {
                return Ok(text.into());
            }
            problem(format!("`{text}` cannot be an ID"), "use 1 to 8 lowercase letters, digits, `-` or `_`")
        });
        self.start = fields.take("start", errors, |line, text| Ok(At { line, value: text.to_string() }));
        self.variables = fields.all("variable", errors, variable);
        for (name, example) in [("title", "title My Game"), ("id", "id my-game"), ("start", "start Meadow")] {
            fields.require(name, example, errors);
        }
    }

    fn check_sections(&self, errors: &mut Errors) {
        type Named<'a> = (&'static str, Vec<(usize, &'a String)>);
        let sections: [Named; 5] = [
            ("image", self.images.iter().map(|item| (item.line, &item.name)).collect()),
            ("tile", self.tiles.iter().map(|item| (item.line, &item.name)).collect()),
            ("sound", self.sounds.iter().map(|item| (item.line, &item.name)).collect()),
            ("object", self.objects.iter().map(|item| (item.line, &item.name)).collect()),
            ("room", self.rooms.iter().map(|item| (item.line, &item.name)).collect()),
        ];
        for (what, items) in sections {
            for (i, (line, name)) in items.iter().enumerate() {
                if let Some((first, _)) = items[..i].iter().find(|(_, other)| other == name) {
                    errors.add(
                        *line,
                        format!("there is already {} called `{name}`, on line {first}", a(what)),
                        "use another name",
                    );
                }
            }
            let most = MOST.iter().find(|(section, _)| *section == what).map_or(0, |(_, most)| *most);
            if let Some((line, _)) = items.get(most) {
                errors.add(
                    *line,
                    format!("there are {} {what}s, and {most} is the most", items.len()),
                    "remove some, or make two games",
                );
            }
        }
    }
}

/// `an image`, `a tile`.
pub fn a(what: &str) -> String {
    format!("{} {what}", if what.starts_with(['a', 'e', 'i', 'o', 'u']) { "an" } else { "a" })
}

/// `a, b, c`, each in backticks.
pub fn list<T: AsRef<str>>(items: &[T]) -> String {
    items.iter().map(|item| format!("`{}`", item.as_ref())).collect::<Vec<_>>().join(", ")
}

/// Check a name that the project gives to something.
pub fn check_name(what: &str, name: &str) -> Result<()> {
    if name.is_empty() {
        return problem(format!("this {what} has no name"), format!("write `{what} Slime`, or another name"));
    }
    let letters = name.bytes().all(|c| c.is_ascii_alphanumeric() || c == b'_');
    if !letters || !name.starts_with(|c: char| c.is_ascii_alphabetic()) {
        return problem(
            format!("`{name}` cannot be a name"),
            "use letters, digits and `_`, with a letter first and no spaces",
        );
    }
    if name.contains("__") || name.ends_with('_') {
        return problem(format!("`{name}` cannot be a name"), "use a single `_`, and only between other letters");
    }
    if name.len() > 32 {
        return problem(format!("`{name}` is too long for a name"), "use up to 32 letters");
    }
    if script::is_reserved(name) {
        return problem(format!("`{name}` already means something in scripts"), "use another name");
    }
    Ok(())
}

/// The lines under a section, each starting with a key.
struct Fields<'a> {
    section: &'a Node,
    nodes: Vec<&'a Node>,
}

impl<'a> Fields<'a> {
    /// Every key must be in `keys`.
    fn new(section: &'a Node, keys: &[&str], errors: &mut Errors) -> Fields<'a> {
        let mut nodes = Vec::new();
        for node in &section.children {
            let (key, _) = node.split();
            if keys.contains(&key) {
                nodes.push(node);
                continue;
            }
            let fix = match closest(key, keys.iter().copied()) {
                Some(key) => format!("did you mean `{key}`?"),
                None => format!("use one of these: {}", list(keys)),
            };
            errors.add(node.line, format!("`{}` has no `{key}`", section.split().0), fix);
        }
        Fields { section, nodes }
    }

    /// Every line with a key, without lines under it.
    fn all<T>(&self, key: &str, errors: &mut Errors, read: impl Fn(usize, &str) -> Result<T>) -> Vec<T> {
        let mut values = Vec::new();
        for node in self.nodes.iter().filter(|node| node.split().0 == key) {
            if let Some(child) = node.children.first() {
                errors.add(child.line, format!("nothing can go under `{key}`"), "indent this line less");
            }
            let text = node.split().1;
            let value = if text.is_empty() {
                problem(format!("`{key}` is empty"), "write its value after it, on the same line")
            } else {
                read(node.line, text)
            };
            values.extend(errors.check(node.line, value));
        }
        values
    }

    /// The one line with a key, or the default if there is none.
    fn take<T: Default>(&self, key: &str, errors: &mut Errors, read: impl Fn(usize, &str) -> Result<T>) -> T {
        self.once(key, errors);
        self.all(key, errors, read).into_iter().next().unwrap_or_default()
    }

    fn take_or<T>(&self, key: &str, or: T, errors: &mut Errors, read: impl Fn(&str) -> Result<T>) -> T {
        self.once(key, errors);
        self.all(key, errors, |_, text| read(text)).into_iter().next().unwrap_or(or)
    }

    /// Report a second line with a key.
    fn once(&self, key: &str, errors: &mut Errors) {
        if let Some(second) = self.nodes.iter().filter(|node| node.split().0 == key).nth(1) {
            errors.add(second.line, format!("there is already a `{key}` here"), "keep one of them");
        }
    }

    fn has(&self, key: &str) -> bool {
        self.nodes.iter().any(|node| node.split().0 == key)
    }

    fn require(&self, key: &str, example: &str, errors: &mut Errors) {
        if !self.has(key) {
            let problem = format!("`{}` has no `{key}`", self.section.text);
            errors.add(self.section.line, problem, format!("add a line under it such as `{example}`"));
        }
    }

    /// The lines with a key that have other lines under them, such as the rows of a picture.
    fn blocks(&self, key: &'a str) -> impl Iterator<Item = &'a Node> + '_ {
        self.nodes.iter().copied().filter(move |node| node.split().0 == key)
    }
}

fn number(text: &str, least: i64, most: i64) -> Result<i64> {
    match text.parse() {
        Ok(number) if (least..=most).contains(&number) => Ok(number),
        _ => problem(format!("`{text}` does not fit here"), format!("use a whole number from {least} to {most}")),
    }
}

fn byte(text: &str) -> Result<u8> {
    number(text, 0, 255).map(|number| number as u8)
}

/// One of a list of words.
fn choice<T: Copy>(text: &str, choices: &[(&str, T)]) -> Result<T> {
    match choices.iter().find(|(name, _)| *name == text) {
        Some((_, value)) => Ok(*value),
        None => problem(
            format!("`{text}` is not one of the choices"),
            format!("use one of these: {}", list(&choices.iter().map(|(name, _)| *name).collect::<Vec<_>>())),
        ),
    }
}

/// `name = value`, for a variable's first value.
fn variable(line: usize, text: &str) -> Result<Variable> {
    let Some((name, value)) = text.split_once('=') else {
        return problem(format!("the variable `{text}` has no first value"), format!("write `variable {text} = 0`"));
    };
    let name = name.trim();
    check_name("variable", name)?;
    Ok(Variable { line, name: name.into(), value: value_of(value.trim())? })
}

fn value_of(text: &str) -> Result<Value> {
    match text {
        "true" => return Ok(Value::Number(Number::whole(1))),
        "false" => return Ok(Value::Number(Number::ZERO)),
        _ => {}
    }
    if text.starts_with(|c: char| c.is_ascii_alphabetic()) {
        if text != NONE {
            check_name("value", text)?;
        }
        return Ok(Value::Name(text.into()));
    }
    Number::parse(text).map(Value::Number)
}

/// Pairs such as `g=77 l=157`: one character and what it stands for.
fn key(text: &str) -> Result<Vec<(char, &str)>> {
    text.split_whitespace()
        .map(|pair| {
            let mut characters = pair.chars();
            match (characters.next(), characters.next(), characters.as_str()) {
                (Some(character), Some('='), value) if !value.is_empty() => Ok((character, value)),
                _ => problem(
                    format!("`{pair}` does not say what a character stands for"),
                    "write one character, `=` and its meaning, with no spaces, as in `g=77`",
                ),
            }
        })
        .collect()
}

/// Every pair from every line with a key. `.` always comes first.
fn whole_key<T: Clone>(
    fields: &Fields,
    name: &str,
    nothing: T,
    errors: &mut Errors,
    read: impl Fn(usize, &str) -> Result<T>,
) -> Vec<(char, T)> {
    let mut pairs = vec![('.', nothing)];
    let lines = fields.all(name, errors, |line, text| {
        key(text)?
            .into_iter()
            .map(|(character, value)| Ok((character, read(line, value)?, line)))
            .collect::<Result<Vec<_>>>()
    });
    for (character, value, line) in lines.into_iter().flatten() {
        if character == '.' {
            errors.add(line, "`.` always means nothing is there", "use another character");
        } else if pairs.iter().any(|(other, _)| *other == character) {
            errors.add(line, format!("`{character}` already has a meaning"), "use another character");
        } else {
            pairs.push((character, value));
        }
    }
    pairs
}

/// Read rows of characters. Rows that are too short or long are reported, and cut or filled.
fn grid<T: Clone>(node: &Node, width: usize, key: &[(char, T)], key_name: &str, errors: &mut Errors) -> Vec<T> {
    let mut cells = Vec::new();
    for row in &node.children {
        let length = row.text.chars().count();
        if length != width {
            errors.add(
                row.line,
                format!("this row has {length} characters, not {width}"),
                "use the same number in every row, with `.` where there is nothing",
            );
        }
        let mut row_cells = Vec::new();
        for character in row.text.chars().take(width) {
            match key.iter().find(|(other, _)| *other == character) {
                Some((_, value)) => row_cells.push(value.clone()),
                None => {
                    errors.add(
                        row.line,
                        format!("`{character}` has no meaning here"),
                        format!("add it to `{key_name}`, or use one that is there"),
                    );
                    break;
                }
            }
        }
        row_cells.resize(width, key[0].1.clone());
        cells.extend(row_cells);
        if let Some(child) = row.children.first() {
            errors.add(child.line, "this row is indented more than the one above", "line up every row");
        }
    }
    cells
}

/// The pictures of an image or a tile.
fn pictures(fields: &Fields, size: usize, errors: &mut Errors) -> Vec<Vec<u8>> {
    let colors = whole_key(fields, "colors", 0, errors, |_, value| number(value, 1, 255).map(|number| number as u8));
    let mut pictures = Vec::new();
    for node in fields.blocks("picture") {
        if node.children.len() != size {
            errors.add(
                node.line,
                format!("this picture has {} rows, not {size}", node.children.len()),
                format!("draw {size} rows of {size} characters under it"),
            );
        }
        let mut pixels = grid(node, size, &colors, "colors", errors);
        pixels.resize(size * size, 0);
        pictures.push(pixels);
    }
    if pictures.is_empty() {
        errors.add(
            fields.section.line,
            format!("`{}` has no picture", fields.section.text),
            format!("add `picture`, with {size} rows of {size} characters under it"),
        );
        pictures.push(vec![0; size * size]);
    }
    pictures
}

fn image(node: &Node, errors: &mut Errors) -> Image {
    let fields = Fields::new(node, &["size", "speed", "colors", "picture"], errors);
    let sizes = [("4", 4), ("8", 8), ("16", 16), ("32", 32)];
    let size = fields.take_or("size", 16, errors, |text| choice(text, &sizes));
    let speed = fields.take_or("speed", 8, errors, byte);
    let pictures = pictures(&fields, size, errors);
    if pictures.len() > 64 {
        errors.add(node.line, format!("an image cannot have {} pictures", pictures.len()), "use up to 64");
    }
    // One picture has nothing to change to, so it never finishes.
    Image { size, speed: if pictures.len() == 1 { 0 } else { speed }, pictures, ..Image::default() }
}

fn tile(node: &Node, errors: &mut Errors) -> Tile {
    let fields = Fields::new(node, &["type", "colors", "picture"], errors);
    let types = [("empty", TileType::Empty), ("solid", TileType::Solid), ("platform", TileType::Platform)];
    let what = fields.take("type", errors, |_, text| choice(text, &types));
    if let Some(second) = fields.blocks("picture").nth(1) {
        errors.add(second.line, "a tile has only one picture", "remove this one, or make it an object");
    }
    let picture = pictures(&fields, TILE_SIZE, errors).swap_remove(0);
    Tile { what, picture, ..Tile::default() }
}

const WAVES: [(&str, u8); 5] = [("pulse", 0), ("triangle", 1), ("saw", 2), ("sine", 3), ("noise", 4)];

/// A note such as `C4` or `F#3`, as its number.
fn note(text: &str) -> Result<u16> {
    let read = || {
        let mut letters = text.chars();
        let base = match letters.next()? {
            'C' => 0,
            'D' => 2,
            'E' => 4,
            'F' => 5,
            'G' => 7,
            'A' => 9,
            'B' => 11,
            _ => return None,
        };
        let rest = letters.as_str();
        let (sharp, octave) = rest.strip_prefix('#').map_or((0, rest), |octave| (1, octave));
        let octave: u16 = octave.parse().ok().filter(|_| octave.len() == 1)?;
        Some((octave + 1) * 12 + base + sharp).filter(|note| *note <= 127)
    };
    match read() {
        Some(note) => Ok(note),
        None => problem(format!("`{text}` is not a note"), "use C0 to G9, with `#` for a sharp, as in `F#4`"),
    }
}

fn sound(node: &Node, errors: &mut Errors) -> Sound {
    let keys = ["wave", "pulse", "note", "slide", "attack", "decay", "sustain", "release", "length", "volume"];
    let fields = Fields::new(node, &keys, errors);
    Sound {
        wave: fields.take("wave", errors, |_, text| choice(text, &WAVES)),
        pulse: fields.take_or("pulse", 128, errors, byte),
        pitch: fields.take_or("note", 60, errors, note) * 256,
        slide: fields.take("slide", errors, |_, text| {
            let slide = Number::parse(text)?;
            let limit = Number::whole(24);
            if slide > limit || slide < Number::whole(-24) {
                return problem(format!("a slide of {slide} is too fast"), "use -24 to 24 semitones a frame");
            }
            Ok(slide.floor() * 256 + i16::from(slide.fraction()))
        }),
        attack: fields.take("attack", errors, |_, text| byte(text)),
        decay: fields.take_or("decay", 20, errors, byte),
        sustain: fields.take("sustain", errors, |_, text| byte(text)),
        release: fields.take("release", errors, |_, text| byte(text)),
        length: fields.take_or("length", 20, errors, |text| number(text, 1, 255).map(|number| number as u8)),
        volume: fields.take_or("volume", 160, errors, byte),
        ..Sound::default()
    }
}

/// A setting of a behavior: its name, and what it is if left out.
type Setting = (&'static str, &'static str);

/// Every behavior and its settings.
pub const BEHAVIORS: [(&str, &[Setting]); 5] = [
    ("platformer", &[("speed", "1"), ("jump", "3"), ("gravity", "0.15")]),
    ("walker", &[("speed", "1")]),
    ("patrol", &[("speed", "0.5"), ("gravity", "0.15"), ("edges", "turn")]),
    ("falls", &[("gravity", "0.15")]),
    ("solid", &[]),
];

fn behavior(object: &mut Object, text: &str) -> Result<()> {
    let mut words = text.split_whitespace();
    let name = words.next().unwrap_or_default();
    let choices: Vec<_> = BEHAVIORS.iter().map(|(name, settings)| (*name, *settings)).collect();
    let settings = choice(name, &choices)?;
    let mut values: Vec<(&str, &str)> = settings.to_vec();
    for word in words {
        let names: Vec<&str> = settings.iter().map(|(name, _)| *name).collect();
        let found =
            word.split_once('=').and_then(|(key, value)| Some((names.iter().position(|name| *name == key)?, value)));
        let Some((i, value)) = found else {
            let fix = match names[..] {
                [] => "it has none".into(),
                _ => format!("use {}, as in `{}={}`", list(&names), settings[0].0, settings[0].1),
            };
            return problem(format!("`{word}` is not a setting of `{name}`"), fix);
        };
        values[i].1 = value;
    }
    let setting = |key: &str| {
        let Some((_, text)) = values.iter().find(|(name, _)| *name == key) else { return Ok(Number::ZERO) };
        let value = Number::parse(text)?;
        if value < Number::ZERO || value > Number::whole(8) {
            return problem(format!("`{key}` cannot be {text}"), "use 0 to 8 pixels a frame");
        }
        Ok(value)
    };
    if name == "solid" {
        object.solid = true;
        return Ok(());
    }
    if object.moves != Move::Freely {
        return problem("this object already has a behavior that moves it", "keep one of them");
    }
    object.moves = match name {
        "platformer" => Move::Platformer,
        "walker" => Move::Walker,
        "patrol" => Move::Patrol,
        _ => Move::Falls,
    };
    (object.speed, object.jump, object.gravity) = (setting("speed")?, setting("jump")?, setting("gravity")?);
    if let Some((_, edges)) = values.iter().find(|(name, _)| *name == "edges") {
        object.turns = choice(edges, &[("turn", true), ("fall", false)])?;
    }
    Ok(())
}

fn object(node: &Node, errors: &mut Errors) -> Object {
    let keys = ["image", "box", "depth", "behavior", "variable", outline::SCRIPT];
    let fields = Fields::new(node, &keys, errors);
    let mut object = Object {
        image: fields
            .take("image", errors, |line, text| Ok((text != NONE).then(|| At { line, value: text.to_string() }))),
        box_: fields.take("box", errors, |_, text| {
            let sides: Vec<u8> = text.split_whitespace().map_while(|side| side.parse().ok()).collect();
            match sides[..] {
                [x, y, width, height]
                    if width > 0
                        && height > 0
                        && u16::from(x) + u16::from(width) <= 32
                        && u16::from(y) + u16::from(height) <= 32
                        && text.split_whitespace().count() == 4 =>
                {
                    Ok(Some(Box { x, y, width, height }))
                }
                _ => problem(
                    format!("`{text}` is not a box"),
                    "write its left, top, width and height in pixels, inside 32 by 32, as in `box 2 4 12 12`",
                ),
            }
        }),
        layer: fields.take_or("depth", 1, errors, |text| choice(text, &[("behind", 0), ("normal", 1), ("front", 2)])),
        variables: fields.all("variable", errors, variable),
        ..Object::default()
    };
    for (line, text) in fields.all("behavior", errors, |line, text| Ok((line, text.to_string()))) {
        errors.check(line, behavior(&mut object, &text));
    }
    fields.once(outline::SCRIPT, errors);
    if let Some(script) = fields.blocks(outline::SCRIPT).next() {
        object.handlers = script::read(&script.children, errors);
    }
    object
}

fn place(line: usize, text: &str) -> Result<Place> {
    let mut words = text.split_whitespace();
    let (Some(object), Some(x), Some(y)) = (words.next(), words.next(), words.next()) else {
        return problem(
            format!("`place {text}` is not complete"),
            "write an object, x and y, as in `place Slime 16 80`",
        );
    };
    let edge = |text| number(text, -128, 1024).map(|number| number as i16);
    let values = words.map(|word| match word.split_once('=') {
        Some((name, value)) => Ok((name.to_string(), value_of(value)?)),
        None => problem(
            format!("`{word}` does not set a variable"),
            "write a variable of the object, `=` and a value, with no spaces, as in `lives=2`",
        ),
    });
    Ok(Place { line, object: object.into(), x: edge(x)?, y: edge(y)?, values: values.collect::<Result<_>>()? })
}

fn room(node: &Node, errors: &mut Errors) -> Room {
    let fields = Fields::new(node, &["background", "follow", "tiles", "map", "place"], errors);
    let mut room = Room {
        background: fields.take("background", errors, |_, text| byte(text)),
        follow: fields.take("follow", errors, |line, text| Ok(Some(At { line, value: text.to_string() }))),
        places: fields.all("place", errors, place),
        ..Room::default()
    };
    if let Some(extra) = room.places.get(MOST_PLACES) {
        let message = format!("this room starts with {} objects, and {MOST_PLACES} is the most", room.places.len());
        errors.add(extra.line, message, "make some of them tiles, or spread them over more rooms");
    }
    let nothing = At { line: node.line, value: NONE.to_string() };
    let key = whole_key(&fields, "tiles", nothing, errors, |line, value| Ok(At { line, value: value.to_string() }));
    room.key = key.iter().map(|(_, tile)| tile.clone()).collect();
    fields.once("map", errors);
    let sizes = SCREEN_TILES..=LARGEST_ROOM;
    let size_problem = |what: &str, size: usize| Problem {
        message: format!("this map is {size} {what}"),
        fix: format!("use {SCREEN_TILES} to {LARGEST_ROOM}; a screen shows {SCREEN_TILES}"),
    };
    match fields.blocks("map").next() {
        Some(map) => {
            room.columns = map.children.first().map_or(0, |row| row.text.chars().count());
            if !sizes.contains(&map.children.len()) {
                errors.push(map.line, size_problem("tiles high", map.children.len()));
            } else if !sizes.contains(&room.columns) {
                errors.push(map.line, size_problem("tiles wide", room.columns));
            }
            let positions: Vec<(char, usize)> =
                key.iter().enumerate().map(|(i, (character, _))| (*character, i)).collect();
            room.cells = grid(map, room.columns, &positions, "tiles", errors);
        }
        None => fields.require("map", "map", errors),
    }
    room
}

/// Tiles that fit across or down the screen.
const SCREEN_TILES: usize = 16;
