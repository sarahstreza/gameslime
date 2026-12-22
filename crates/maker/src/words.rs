//! Every word that scripts are given: variables that objects always have, and things to call.
//! `docs/MAKER.md` lists them all, and a test checks that it does.

/// What a value is.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Kind {
    Number,
    Image,
    Tile,
    Room,
    Sound,
    /// The name of an object, which only some calls take.
    Object,
    Button,
    Text,
}

impl Kind {
    /// In an error, as in `this is a number`.
    pub fn describe(self) -> &'static str {
        match self {
            Kind::Number => "a number",
            Kind::Image => "an image",
            Kind::Tile => "a tile",
            Kind::Room => "a room",
            Kind::Sound => "a sound",
            Kind::Object => "an object",
            Kind::Button => "a button",
            Kind::Text => "text",
        }
    }
}

/// How the engine stores a variable.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Store {
    /// 3 bytes, with a fraction.
    Number,
    /// 2 bytes, whole.
    Word,
    /// 1 byte, whole, from 0.
    Byte,
}

/// A variable that every object has.
pub struct Property {
    pub name: &'static str,
    pub store: Store,
    pub kind: Kind,
    /// Whether scripts can set it.
    pub can_set: bool,
}

const fn property(name: &'static str, store: Store, can_set: bool) -> Property {
    Property { name, store, kind: Kind::Number, can_set }
}

/// The engine calls each one `OBJECT_` and its name in capitals.
pub const PROPERTIES: [Property; 13] = [
    property("x", Store::Number, true),
    property("y", Store::Number, true),
    property("speed_x", Store::Number, true),
    property("speed_y", Store::Number, true),
    property("timer", Store::Word, true),
    Property { name: "image", store: Store::Byte, kind: Kind::Image, can_set: true },
    property("frame", Store::Byte, true),
    property("flip", Store::Byte, true),
    property("visible", Store::Byte, true),
    property("finished", Store::Byte, false),
    property("on_ground", Store::Byte, false),
    property("hit_wall", Store::Byte, false),
    property("hit_ceiling", Store::Byte, false),
];

/// Variables of the game as a whole, with the engine's name for each.
pub const GLOBALS: [(Property, &str); 3] = [
    (property("camera_x", Store::Word, true), "camera_x"),
    (property("camera_y", Store::Word, true), "camera_y"),
    (Property { name: "room", store: Store::Byte, kind: Kind::Room, can_set: false }, "this_level"),
];

/// Something to call.
pub struct Call {
    pub name: &'static str,
    /// As in the documentation, such as `random(n)`.
    pub form: &'static str,
    pub arguments: &'static [Kind],
    /// `None` if it does something instead of giving a value.
    pub gives: Option<Kind>,
}

const fn call(form: &'static str, name: &'static str, arguments: &'static [Kind], gives: Option<Kind>) -> Call {
    Call { name, form, arguments, gives }
}

const NUMBER: Option<Kind> = Some(Kind::Number);

/// `touching`, `remove` and `write` take more than their kinds say. `compile` checks those itself.
pub const CALLS: [Call; 20] = [
    call("held(button)", "held", &[Kind::Button], NUMBER),
    call("pressed(button)", "pressed", &[Kind::Button], NUMBER),
    call("touching(name)", "touching", &[Kind::Object], NUMBER),
    call("count(object)", "count", &[Kind::Object], NUMBER),
    call("tile_at(x, y)", "tile_at", &[Kind::Number, Kind::Number], Some(Kind::Tile)),
    call("every(frames)", "every", &[Kind::Number], NUMBER),
    call("random(n)", "random", &[Kind::Number], NUMBER),
    call("whole(n)", "whole", &[Kind::Number], NUMBER),
    call("abs(n)", "abs", &[Kind::Number], NUMBER),
    call("sign(n)", "sign", &[Kind::Number], NUMBER),
    call("min(a, b)", "min", &[Kind::Number, Kind::Number], NUMBER),
    call("max(a, b)", "max", &[Kind::Number, Kind::Number], NUMBER),
    call("spawn(object, x, y)", "spawn", &[Kind::Object, Kind::Number, Kind::Number], None),
    call("remove(object)", "remove", &[Kind::Object], None),
    call("set_tile(x, y, tile)", "set_tile", &[Kind::Number, Kind::Number, Kind::Tile], None),
    call("play(sound)", "play", &[Kind::Sound], None),
    call("write(column, row, ...)", "write", &[Kind::Number, Kind::Number], None),
    call("clear_text()", "clear_text", &[], None),
    call("go(room)", "go", &[Kind::Room], None),
    call("restart()", "restart", &[], None),
];

/// Buttons, and the bit of each in `pad_held`: whether it is in the high byte, and its name there.
pub const BUTTONS: [(&str, bool, &str); 12] = [
    ("Up", false, "PAD_UP"),
    ("Down", false, "PAD_DOWN"),
    ("Left", false, "PAD_LEFT"),
    ("Right", false, "PAD_RIGHT"),
    ("A", false, "PAD_A"),
    ("B", false, "PAD_B"),
    ("X", false, "PAD_X"),
    ("Y", false, "PAD_Y"),
    ("L", true, "PAD_HI_L"),
    ("R", true, "PAD_HI_R"),
    ("Start", true, "PAD_HI_START"),
    ("Select", true, "PAD_HI_SELECT"),
];

/// Words for objects: the one whose script runs, the one being touched, and the one made last.
pub const OBJECTS: [&str; 3] = ["self", "other", "new"];

pub const TRUTHS: [&str; 2] = ["true", "false"];

/// Buttons are not here, because they can only be named where nothing else can.
pub fn is_built_in(name: &str) -> bool {
    PROPERTIES.iter().any(|property| property.name == name)
        || GLOBALS.iter().any(|(property, _)| property.name == name)
        || CALLS.iter().any(|call| call.name == name)
        || OBJECTS.contains(&name)
        || TRUTHS.contains(&name)
}
