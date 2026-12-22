//! Writes the whole program: the engine, the tables it reads, the scripts and the art.

use crate::Errors;
use crate::compile::{self, Code, Routine, label, own_name, shared_name};
use crate::project::{Box, Image, Move, Object, Room, TileType, Value};
use crate::scope::{Known, Scope, suggest, symbol};
use crate::script::Event;
use crate::words::Kind;
use slime_asm::error::{Problem, Result, problem};

const ENGINE: [&str; 8] = [
    include_str!("engine/main.asm"),
    include_str!("engine/objects.asm"),
    include_str!("engine/move.asm"),
    include_str!("engine/touch.asm"),
    include_str!("engine/draw.asm"),
    include_str!("engine/text.asm"),
    include_str!("engine/math.asm"),
    include_str!("engine/sound.asm"),
];
const FONT: [&str; 2] = [include_str!("engine/marks.asm"), include_str!("../../../games/shared/font.asm")];

/// How many objects there can be at once.
const MAX_OBJECTS: usize = 64;
/// Bytes of an object before its own variables: `OBJECT_OWN` in the engine.
const OBJECT_OWN: usize = 30;
/// Letters in the font, from the space to `Z`.
const FONT_SIZE: usize = 59;
const TILE_BYTES: usize = 64;
/// A layer's map.
const MAP_BYTES: usize = 2048;
const VIDEO_BYTES: usize = 0x1_0000;
const BANK_BYTES: usize = 0x4000;
/// The bits in `OBJECT_TILES`.
const MOST_TOUCHED_TILES: usize = 8;

/// The longest instruction, for working out how much fits in a bank.
const LONGEST_INSTRUCTION: usize = 4;

struct Writer {
    code: Vec<Code>,
}

impl Writer {
    fn line(&mut self, text: impl Into<String>) {
        self.code.push(Code { text: text.into(), from: 0 });
    }

    fn lines(&mut self, text: &str) {
        text.lines().for_each(|line| self.line(line));
    }

    /// A heading, to find the way by.
    fn heading(&mut self, text: &str) {
        self.line("");
        self.line(format!("; ==== {text} ===="));
        self.line("");
    }

    /// Bytes in decimal, a readable number on each line.
    fn bytes(&mut self, bytes: &[u8]) {
        for row in bytes.chunks(32) {
            self.line(format!("        .byte {}", row.iter().map(u8::to_string).collect::<Vec<_>>().join(", ")));
        }
    }
}

/// The program, one line at a time. If there are errors, it is not complete.
pub fn program(scope: &Scope, errors: &mut Errors) -> Vec<Code> {
    let project = scope.project;
    let start = errors.check(project.start.line.max(1), start_room(scope));
    let mut out = Writer { code: Vec::new() };
    out.line(crate::ASSEMBLY_START);
    out.line(format!("        .title \"{}\"", project.title.replace('\\', "\\\\").replace('"', "\\\"")));
    out.line(format!("        .id    \"{}\"", project.id));
    out.line("        .reset start");

    constants(scope, &start.unwrap_or("0".into()), &mut out, errors);
    out.heading("Engine");
    ENGINE.iter().for_each(|part| out.lines(part));
    out.heading("Tables");
    tables(scope, &mut out, errors);

    let mut routines: Vec<Routine> = project.rooms.iter().map(|room| fill(scope, room, errors)).collect();
    for (object, own) in project.objects.iter().zip(&scope.own) {
        routines.extend(defaults(object, own));
        routines.extend(touches(scope, object, errors));
    }
    for object in 0..project.objects.len() {
        routines.extend(compile::object(scope, object, errors));
    }
    out.heading("Scripts");
    errors_in_banks(&routines, errors);
    banks(routines, &mut out);

    out.heading("Art");
    art(scope, &mut out);
    FONT.iter().for_each(|part| out.lines(part));
    out.code
}

fn start_room(scope: &Scope) -> Result<String> {
    let name = &scope.project.start.value;
    if name.is_empty() {
        return Ok("0".into()); // reported already
    }
    scope.symbol(Kind::Room, name)
}

fn constants(scope: &Scope, start: &str, out: &mut Writer, errors: &mut Errors) {
    let project = scope.project;
    out.heading("Names in the project");
    for (kind, names) in
        [Kind::Object, Kind::Image, Kind::Tile, Kind::Room, Kind::Sound].map(|kind| (kind, scope.names(kind)))
    {
        for (i, name) in names.iter().enumerate() {
            out.line(format!("{} = {}", symbol(kind, name), i + 1));
        }
    }
    for (object, own) in project.objects.iter().zip(&scope.own) {
        for (i, variable) in own.iter().enumerate() {
            out.line(format!("{} = {}", own_name(&object.name, &variable.name), OBJECT_OWN + 3 * i));
        }
    }

    out.heading("Sizes that depend on the project");
    let most_own = scope.own.iter().map(Vec::len).max().unwrap_or(0);
    let tiles = project.tiles.len() + 1; // tile 0 is empty
    let view = (tiles + FONT_SIZE) * TILE_BYTES;
    let images = view + 2 * MAP_BYTES;
    for (name, value) in [
        ("FIRST_LEVEL", start.to_string()),
        ("MAX_OBJECTS", MAX_OBJECTS.to_string()),
        ("OBJECT_SIZE", (OBJECT_OWN + 3 * most_own).to_string()),
        ("SHARED_SIZE", (3 * scope.shared.len()).to_string()),
        ("FONT_TILE", tiles.to_string()),
        ("VIDEO_VIEW", view.to_string()),
        ("VIDEO_TEXT", (view + MAP_BYTES).to_string()),
        ("VIDEO_IMAGES", images.to_string()),
    ] {
        out.line(format!("{name} = {value}"));
    }
    let mut end = images;
    for image in &project.images {
        end += image.pictures.len() * image.size * image.size;
        if end > VIDEO_BYTES {
            let message = format!("`{}` does not fit in video RAM with the images before it", image.name);
            errors.add(image.line, message, "remove some pictures, or make some images smaller");
            break;
        }
    }

    out.line("");
    out.line("        .var shared, 1                ; marks where they start, as a variable cannot have size 0");
    for variable in &scope.shared {
        out.line(format!("        .var {}, 3", shared_name(&variable.name)));
    }
}

fn tables(scope: &Scope, out: &mut Writer, errors: &mut Errors) {
    let project = scope.project;
    out.line("; What the shared variables start as.");
    out.line("first_shared:");
    for variable in &scope.shared {
        first_value(variable, out);
    }

    out.line("; What each tile does. The first is where there is no tile.");
    let types = project.tiles.iter().map(|tile| match tile.what {
        TileType::Empty => "EMPTY",
        TileType::Solid => "SOLID",
        TileType::Platform => "PLATFORM",
    });
    let types: Vec<&str> = std::iter::once("EMPTY").chain(types).collect();
    out.line("types_of_tiles:");
    types.chunks(12).for_each(|row| out.line(format!("        .byte {}", row.join(", "))));

    out.line("images:");
    let mut address = 0;
    for image in &project.images {
        out.line(format!("        .word VIDEO_IMAGES + {address}         ; {}", image.name));
        let (bits, shift) = match image.size {
            4 => ("SPRITE_4X4", 4),
            8 => ("SPRITE_8X8", 6),
            16 => ("SPRITE_16X16", 8),
            _ => ("SPRITE_32X32", 10),
        };
        out.line(format!("        .byte {}, {}, {bits}, {shift}", image.pictures.len(), image.speed));
        address += image.pictures.len() << shift;
    }

    out.line("sounds:");
    for sound in &project.sounds {
        out.line(format!("        .byte {}, {}                    ; {}", sound.wave, sound.pulse, sound.name));
        out.line(format!("        .word {}, {}", sound.pitch, sound.slide));
        let bytes = [sound.attack, sound.decay, sound.sustain, sound.release, sound.length, sound.volume];
        out.bytes(&bytes);
    }

    out.line("levels:");
    for room in &project.rooms {
        let follow = match &room.follow {
            Some(name) => errors.check(name.line, scope.symbol(Kind::Object, &name.value)).unwrap_or_default(),
            None => "0".into(),
        };
        for tile in &room.key {
            errors.check(tile.line, scope.symbol(Kind::Tile, &tile.value));
        }
        let fill = fill_label(room);
        // Entry 0 of the palette is the background itself, so its own color, black, is taken from 16.
        let background = if room.background == 0 { 16 } else { room.background };
        out.line(format!("        .word cells_{}", room.name));
        out.line(format!("        .byte {}, {}, {background}, {follow}, bank({fill})", room.columns, room.rows()));
        out.line(format!("        .word faraddr({fill})"));
    }

    out.line("kinds:");
    for (object, own) in project.objects.iter().zip(&scope.own) {
        kind(scope, object, own, out, errors);
    }

    out.line("; Put the art in video RAM.");
    out.line("load_art:");
    if !project.tiles.is_empty() {
        out.line("        copy_tiles tileset, to=tile(1)");
    }
    out.line("        copy_tiles marks, to=tile(FONT_TILE)");
    out.line("        copy_tiles digits, to=tile(FONT_TILE + '0' - ' ')");
    out.line("        copy_tiles more_marks, to=tile(FONT_TILE + ':' - ' ')");
    out.line("        copy_tiles letters, to=tile(FONT_TILE + 'A' - ' ')");
    let mut address = 0;
    for image in &project.images {
        out.line(format!("        copy_sprites art_{}, to=video(VIDEO_IMAGES + {address})", image.name));
        address += image.pictures.len() * image.size * image.size;
    }
    out.line("        ret");
}

/// The 3 bytes that a variable starts as.
fn first_value(variable: &Known, out: &mut Writer) {
    let (whole, fraction) = &variable.first;
    out.line(format!("        .byte {fraction}"));
    out.line(format!("        .word {whole}                      ; {}", variable.name));
}

/// A far pointer to a routine, or to nothing.
fn far_pointer(label: Option<String>) -> [String; 2] {
    match label {
        Some(label) => [format!("        .byte bank({label})"), format!("        .word faraddr({label})")],
        None => ["        .byte 0".into(), "        .word 0".into()],
    }
}

/// The label of an object's script for an event.
fn handler_label(object: &Object, event: &Event) -> Option<String> {
    object.handlers.iter().find(|handler| handler.event == *event).map(|handler| label(&object.name, handler))
}

/// An object's record in `kinds`.
fn kind(scope: &Scope, object: &Object, own: &[Known], out: &mut Writer, errors: &mut Errors) {
    let mut image = "0".to_string();
    let mut fitted = Box { x: 0, y: 0, width: 8, height: 8 };
    if let Some(name) = &object.image {
        image = errors.check(name.line, scope.symbol(Kind::Image, &name.value)).unwrap_or_default();
        if let Some(image) = scope.project.images.iter().find(|image| image.name == name.value) {
            fitted = fit(image);
        }
    }
    let Box { x, y, width, height } = object.box_.unwrap_or(fitted);
    let moves = match object.moves {
        Move::Freely => "MOVE_FREELY",
        Move::Falls => "MOVE_FALLS",
        Move::Patrol => "MOVE_PATROL",
        Move::Platformer => "MOVE_PLATFORMER",
        Move::Walker => "MOVE_WALKER",
    };
    out.line(format!("        .byte {x}, {y}, {width}, {height}             ; {}", object.name));
    out.line(format!("        .byte {moves}, {}", u8::from(object.turns)));
    for number in [object.speed, object.jump, object.gravity] {
        out.line(format!("        .byte {}", number.fraction()));
        out.line(format!("        .word {}", number.floor()));
    }
    out.line(format!("        .byte {image}, SPRITE_LAYER{}, {}", object.layer, u8::from(object.solid)));
    let mut labels: Vec<Option<String>> = [Event::Start, Event::Update, Event::Timer, Event::Leave]
        .iter()
        .map(|event| handler_label(object, event))
        .collect();
    let touches = object.handlers.iter().any(|handler| matches!(handler.event, Event::Touch(_)));
    labels.push(touches.then(|| format!("touches_{}", object.name)));
    labels.push(own.iter().any(starts_with_something).then(|| format!("defaults_{}", object.name)));
    labels.into_iter().flat_map(far_pointer).for_each(|line| out.line(line));
}

/// Whether a variable needs a first value. All of them are 0 when an object is made.
fn starts_with_something(variable: &Known) -> bool {
    variable.first != ("0".into(), 0)
}

/// The instructions that set a variable of the object at `w3`.
fn set_own(object: &str, variable: &str, (whole, fraction): &(String, u8)) -> [String; 4] {
    let offset = own_name(object, variable);
    [
        format!("mov  r0, #{fraction}"),
        format!("movw w1, #{whole}"),
        format!("st   [w3+{offset}], r0"),
        format!("stw  [w3+{offset} + 1], w1"),
    ]
}

/// The routine that gives an object's variables their first values.
fn defaults(object: &Object, own: &[Known]) -> Option<Routine> {
    let set = own.iter().filter(|variable| starts_with_something(variable));
    let set: Vec<String> = set.flat_map(|variable| set_own(&object.name, &variable.name, &variable.first)).collect();
    if set.is_empty() {
        return None;
    }
    let mut code = vec![Code { text: format!(".far defaults_{}:", object.name), from: object.line }];
    code.extend(set.iter().map(|text| Code { text: format!("        {text}"), from: object.line }));
    code.push(Code { text: "        retf".into(), from: object.line });
    Some(Routine { code })
}

/// The box around everything drawn in an image's first picture, as wide on both sides of the
/// middle, so that it is the same when the image is flipped.
fn fit(image: &Image) -> Box {
    let size = image.size;
    let drawn = |x: usize, y: usize| image.pictures[0][y * size + x] != 0;
    let rows: Vec<usize> = (0..size).filter(|y| (0..size).any(|x| drawn(x, *y))).collect();
    let columns: Vec<usize> = (0..size).filter(|x| (0..size).any(|y| drawn(*x, y))).collect();
    let (Some(top), Some(bottom), Some(left), Some(right)) =
        (rows.first(), rows.last(), columns.first(), columns.last())
    else {
        return Box { x: 0, y: 0, width: size as u8, height: size as u8 };
    };
    let margin = *left.min(&(size - 1 - right));
    Box { x: margin as u8, y: *top as u8, width: (size - 2 * margin) as u8, height: (bottom + 1 - top) as u8 }
}

/// The routine that has `touch_list` go through everything that an object can touch.
fn touches(scope: &Scope, object: &Object, errors: &mut Errors) -> Option<Routine> {
    let mut list = Vec::new();
    let mut tiles = 0;
    for handler in &object.handlers {
        let Event::Touch(name) = &handler.event else { continue };
        let (what, kind, bit) = match scope.object(name) {
            Some(_) => ("TOUCH_OBJECT", Kind::Object, 0),
            None if tiles == MOST_TOUCHED_TILES => {
                errors.add(
                    handler.line,
                    format!("`{}` has `on touch` for more than {MOST_TOUCHED_TILES} tiles", object.name),
                    "ask with `touching(Name)` under `on update` for some of them",
                );
                return None;
            }
            None => {
                tiles += 1;
                ("TOUCH_TILE", Kind::Tile, 1 << (tiles - 1))
            }
        };
        list.push(format!("        .byte {what}, {}", symbol(kind, name)));
        list.extend(far_pointer(handler_label(object, &handler.event)));
        list.push(format!("        .byte {bit}"));
    }
    if list.is_empty() {
        return None;
    }
    let mut lines = vec![
        format!(".far touches_{}:", object.name),
        "        movw w0, #@list".into(),
        "        call touch_list".into(),
        "        retf".into(),
        "@list:".into(),
    ];
    lines.extend(list);
    lines.push("        .byte 0".into());
    Some(Routine { code: lines.into_iter().map(|text| Code { text, from: object.line }).collect() })
}

fn fill_label(room: &Room) -> String {
    format!("place_{}", room.name)
}

/// The routine that makes the objects a room starts with.
fn fill(scope: &Scope, room: &Room, errors: &mut Errors) -> Routine {
    let label = fill_label(room);
    let mut code = vec![Code { text: format!(".far {label}:"), from: room.line }];
    for place in &room.places {
        let mut op = |text: String| code.push(Code { text: format!("        {text}"), from: place.line });
        let Some(object) = scope.object(&place.object) else {
            let names = scope.names(Kind::Object);
            let message = format!("there is no object called `{}`", place.object);
            errors.push(place.line, Problem { message, fix: suggest(Kind::Object, &place.object, &names) });
            continue;
        };
        for (spot, value) in [("spot_x", place.x), ("spot_y", place.y)] {
            op(format!("movw w0, #{value}"));
            op(format!("stw  [{spot}], w0"));
        }
        op(format!("mov  r0, #{}", symbol(Kind::Object, &place.object)));
        op("call make_object".into());
        for (name, value) in &place.values {
            if let Some(value) = errors.check(place.line, own_value(scope, object, name, value)) {
                set_own(&place.object, name, &value).into_iter().for_each(&mut op);
            }
        }
    }
    code.push(Code { text: "        retf".into(), from: room.line });
    Routine { code }
}

/// The value that a room gives to a variable of an object.
fn own_value(scope: &Scope, object: usize, name: &str, value: &Value) -> Result<(String, u8)> {
    let declared = &scope.project.objects[object].variables;
    // Only these are certain to keep the value, since a script sets the others itself.
    let Some(known) = scope.own[object].iter().find(|own| own.name == name && declared.iter().any(|v| v.name == name))
    else {
        let object = &scope.project.objects[object].name;
        let names: Vec<&str> = declared.iter().map(|variable| variable.name.as_str()).collect();
        let fix = match slime_asm::error::closest(name, names) {
            Some(name) => format!("did you mean `{name}`?"),
            None => format!("add `variable {name} = 0` to `object {object}`"),
        };
        return problem(format!("`{object}` has no `variable` line for `{name}`"), fix);
    };
    scope.value_as(known.kind, value)
}

/// The most bytes a routine can take.
fn size(routine: &Routine) -> usize {
    let size = |code: &Code| match code.text.trim_start() {
        text if text.starts_with(';') => 0,
        text if text.contains(".byte") => text.len(),
        _ => LONGEST_INSTRUCTION,
    };
    routine.code.iter().map(size).sum()
}

fn errors_in_banks(routines: &[Routine], errors: &mut Errors) {
    for routine in routines.iter().filter(|routine| size(routine) > BANK_BYTES) {
        let line = routine.code.first().map_or(1, |code| code.from);
        errors.add(line, "this script is too long", "move some of it to parts that start with `to`");
    }
}

/// Put routines in banks from 1 up, in order, starting another when one is full.
fn banks(routines: Vec<Routine>, out: &mut Writer) {
    let (mut bank, mut used) = (0, BANK_BYTES);
    for routine in routines {
        let size = size(&routine);
        if used + size > BANK_BYTES {
            (bank, used) = (bank + 1, 0);
            out.line(format!("        .bank {bank}"));
        }
        used += size;
        out.code.extend(routine.code);
        out.line("");
    }
}

fn art(scope: &Scope, out: &mut Writer) {
    let project = scope.project;
    if !project.tiles.is_empty() {
        out.line("        .asset tileset, tiles");
        project.tiles.iter().for_each(|tile| picture(&tile.picture, 8, out));
        out.line("        .endasset");
    }
    for image in &project.images {
        out.line(format!("        .asset art_{}, sprites, size={}", image.name, image.size));
        image.pictures.iter().for_each(|pixels| picture(pixels, image.size, out));
        out.line("        .endasset");
    }
    for room in &project.rooms {
        out.line(format!("        .asset cells_{}, data", room.name));
        let tiles = scope.names(Kind::Tile);
        let numbers: Vec<u8> = room
            .key
            .iter()
            .map(|name| tiles.iter().position(|tile| **tile == name.value).map_or(0, |i| i as u8 + 1))
            .collect();
        let cells: Vec<u8> = room.cells.iter().map(|cell| numbers[*cell]).collect();
        out.bytes(&cells);
        out.line("        .endasset");
    }
}

/// Text art, with a character for each color in the picture.
fn picture(pixels: &[u8], width: usize, out: &mut Writer) {
    let mut colors: Vec<u8> = pixels.iter().copied().filter(|color| *color != 0).collect();
    colors.sort_unstable();
    colors.dedup();
    // Letters and digits first, then more letters from U+00C0 on, enough for every color.
    let characters: Vec<char> = ('a'..='z').chain('A'..='Z').chain('0'..='9').chain('À'..='ſ').take(255).collect();
    let character = |color: u8| colors.iter().position(|other| *other == color).map_or('.', |i| characters[i]);
    let key: String = colors.iter().map(|color| format!(" {}={color}", character(*color))).collect();
    out.line(format!("        .art \".=0{key}\""));
    for row in pixels.chunks(width) {
        out.line(format!("        \"{}\"", row.iter().map(|color| character(*color)).collect::<String>()));
    }
}
