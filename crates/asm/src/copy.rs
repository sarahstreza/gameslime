//! The built-in macros that start the copier: how they are written on both consoles, and the
//! records of Game Slime. `copy2` has those of Game Slime 2.

use crate::args;
use crate::asset::Type;
use crate::console::Console;
use crate::copy2;
use crate::error::{Result, problem};
use crate::eval::{Place, word};
use crate::expr::{Cursor, Expr, PLACES};
use crate::lexer::{Token, to_text};
use crate::names::{ASSET, AUDIO, COPY, FILL_BYTE, FILL_WORD, RAM, RECTANGLE, SAVE, SKIP_0, VIDEO};
use crate::program::Program;
use slime_core::isa;

pub struct Builtin {
    pub name: &'static str,
    pub params: &'static [&'static str],
    /// Parameters without a default.
    pub required: &'static [&'static str],
}

const fn asset_copy(name: &'static str) -> Builtin {
    Builtin { name, params: &["name", "first", "count", "to"], required: &["name", "to"] }
}

const BUILTINS: [Builtin; 11] = [
    asset_copy("copy_tiles"),
    asset_copy("copy_sprites"),
    asset_copy("copy_palette"),
    Builtin {
        name: "copy_map",
        params: &["name", "x", "y", "width", "height", "to", "col", "row"],
        required: &["name", "to"],
    },
    asset_copy("copy_pcm"),
    asset_copy("copy_data"),
    Builtin { name: "draw_image", params: &["name", "first", "to", "stride"], required: &["name", "to"] },
    Builtin { name: "save_write", params: &["from", "count", "to"], required: &["from", "count", "to"] },
    Builtin { name: "save_read", params: &["from", "count", "to"], required: &["from", "count", "to"] },
    Builtin { name: "fill_bytes", params: &["value", "count", "to"], required: &["value", "count", "to"] },
    Builtin { name: "fill_words", params: &["value", "count", "to"], required: &["value", "count", "to"] },
];

pub fn builtins(console: Console) -> &'static [Builtin] {
    match console {
        Console::One => &BUILTINS,
        Console::Two | Console::Station => &copy2::BUILTINS,
    }
}

pub fn find(console: Console, name: &str) -> Option<&'static Builtin> {
    builtins(console).iter().find(|builtin| builtin.name == name)
}

/// Bytes a copy adds to the code, and bytes in its record.
pub const CODE_SIZE: usize = 12;
pub const CODE_SIZE_2: usize = 16;
pub const RECORD_SIZE: usize = 20;

/// Point the copier at a record, changing no register or flag.
pub fn code(record: u16) -> [u8; CODE_SIZE] {
    let op = |name, syntax| {
        let found = isa::ops().find(|op| op.name == name && op.form.syntax == syntax);
        found.expect("the instruction exists").code
    };
    let ([record_lo, record_hi], [copy_lo, copy_hi]) = (record.to_le_bytes(), (COPY as u16).to_le_bytes());
    [
        op("pushw", "wS"),
        0, //
        op("movw", "wD, #nn"),
        0,
        record_lo,
        record_hi, //
        op("stw", "[addr], wS"),
        0,
        copy_lo,
        copy_hi, //
        op("popw", "wD"),
        0,
    ]
}

#[derive(Clone, PartialEq, Debug)]
enum Arg {
    Asset(String),
    Number(Expr),
    /// A place function and its argument.
    Place(String, Expr),
}

/// One use of a built-in macro.
#[derive(Clone, PartialEq, Debug)]
pub struct Copy {
    pub name: &'static str,
    args: Vec<(&'static str, Arg)>,
}

pub fn parse(console: Console, builtin: &'static Builtin, tokens: &[Token]) -> Result<Copy> {
    let mut parsed = Vec::new();
    for (param, tokens) in builtin.params.iter().zip(args::assign(builtin.name, builtin.params, tokens)?) {
        let Some(tokens) = tokens else {
            if builtin.required.contains(param) {
                return problem(
                    format!("`{}` needs `{param}`", builtin.name),
                    format!("its parameters are: {}", builtin.params.join(", ")),
                );
            }
            continue;
        };
        let mut cursor = Cursor::new(tokens);
        let arg = match *param {
            "name" => Arg::Asset(cursor.name("the name of an asset")?),
            "to" | "from" if console == Console::One => match tokens {
                [Token::Name(place), Token::Symbol("("), ..] if PLACES.contains(&place.as_str()) => {
                    cursor.next();
                    cursor.next();
                    let inner = cursor.expr()?;
                    cursor.expect(")")?;
                    Arg::Place(place.clone(), inner)
                }
                _ => {
                    let places: Vec<_> = PLACES.iter().map(|place| format!("`{place}( )`")).collect();
                    return problem(
                        format!("`{param}={}` does not say which memory", to_text(tokens)),
                        format!("use one of {}", places.join(" ")),
                    );
                }
            },
            "to" | "from" => match tokens {
                [Token::Name(place), Token::Symbol("("), ..] if PLACES.contains(&place.as_str()) => {
                    return problem(
                        format!("`{place}( )` is not needed, because every memory has its own addresses"),
                        "write the address, such as `to=VIDEO + 64`",
                    );
                }
                _ => Arg::Number(cursor.expr()?),
            },
            _ => Arg::Number(cursor.expr()?),
        };
        cursor.end()?;
        parsed.push((*param, arg));
    }
    Ok(Copy { name: builtin.name, args: parsed })
}

/// The fields of a copy record.
#[derive(Default)]
struct Record {
    source: i64,
    dest: i64,
    mode: i64,
    id: u16,
    first: i64,
    count: i64,
    to: i64,
    rows: i64,
    from_stride: i64,
    to_stride: i64,
}

/// The name of a memory, and the addresses the copier can reach in it.
fn memory(code: i64) -> (&'static str, i64, i64) {
    match code {
        RAM => ("work RAM, the sprite table and the palette", 0x8000, 0xFC00),
        VIDEO => ("video RAM", 0, 0x1_0000),
        AUDIO => ("audio RAM", 0, 0x1_0000),
        SAVE => ("save RAM", 0, 0x2000),
        _ => unreachable!("not a memory with addresses"),
    }
}

/// Check that a copy stays inside a memory.
fn check_range(action: &str, code: i64, start: i64, size: i64) -> Result<()> {
    let (name, low, high) = memory(code);
    if size == 0 || (start >= low && start + size <= high) {
        return Ok(());
    }
    problem(
        format!(
            "this would {action} ${start:04X} to ${:04X}, but {name} is ${low:04X} to ${:04X}",
            start + size - 1,
            high - 1
        ),
        "copy less, or change the address",
    )
}

impl Copy {
    fn get(&self, param: &str) -> Option<&Arg> {
        self.args.iter().find(|(name, _)| *name == param).map(|(_, arg)| arg)
    }

    pub fn number(&self, param: &str) -> Option<&Expr> {
        match self.get(param)? {
            Arg::Number(expr) => Some(expr),
            _ => None,
        }
    }

    /// The name of the asset to copy.
    pub fn asset(&self) -> Option<&str> {
        match self.get("name")? {
            Arg::Asset(name) => Some(name),
            _ => None,
        }
    }

    /// The bytes of the record, for code in this bank.
    pub fn record(&self, program: &Program, bank: u8) -> Result<[u8; RECORD_SIZE]> {
        let at = Place::Bank(bank);
        let number = |param: &str, default: i64, min: i64, max: i64| match self.get(param) {
            Some(Arg::Number(expr)) => program.eval_within(expr, at, &format!("`{param}`"), min, max),
            _ => Ok(default),
        };
        let place = |param: &str| -> Result<(i64, i64)> {
            let Some(Arg::Place(place, expr)) = self.get(param) else { unreachable!("places are required") };
            let address = |max| program.eval_within(expr, at, &format!("the value in `{place}( )`"), 0, max);
            Ok(match place.as_str() {
                "ram" => (RAM, address(0xFFFF)?),
                "video" => (VIDEO, address(0xFFFF)?),
                "audio" => (AUDIO, address(0xFFFF)?),
                "save" => (SAVE, address(0x1FFF)?),
                "tile" => (VIDEO, address(1023)? * 64),
                _ => (RAM, 0xF800 + address(255)? * 4),
            })
        };
        let only = |param: &str, needed: i64| -> Result<i64> {
            let (code, address) = place(param)?;
            if code == needed {
                return Ok(address);
            }
            problem(
                format!("`{}` needs `{param}=` in {}, not {}", self.name, memory(needed).0, memory(code).0),
                "change the place, or use `copy_data`, which copies anything anywhere",
            )
        };
        let mut record = Record::default();
        // The number of bytes read and written, for checking.
        let size;
        match self.name {
            "save_write" | "save_read" => {
                let (from, to) = if self.name == "save_write" { (RAM, SAVE) } else { (SAVE, RAM) };
                (record.source, record.dest) = (from, to);
                (record.first, record.to) = (only("from", from)?, only("to", to)?);
                record.count = number("count", 0, 0, 0x2000)?;
                size = record.count;
                check_range("read", from, record.first, size)?;
            }
            "fill_bytes" | "fill_words" => {
                let (code, width) = if self.name == "fill_bytes" { (FILL_BYTE, 1) } else { (FILL_WORD, 2) };
                record.source = code;
                (record.dest, record.to) = place("to")?;
                record.count = number("count", 0, 0, 0xFFFF)?;
                size = record.count * width;
                record.id = if width == 1 {
                    number("value", 0, -0x80, 0xFF)? as u8 as u16
                } else {
                    word(number("value", 0, -0x8000, 0xFFFF)?, "`value`")?
                };
            }
            _ => {
                let Some(Arg::Asset(name)) = self.get("name") else { unreachable!("the name is required") };
                let index = program.asset_index(name)?;
                let info = program.asset_info(index)?;
                let needed = match self.name {
                    "copy_tiles" => Some(Type::Tiles),
                    "copy_sprites" | "draw_image" => Some(Type::Sprites),
                    "copy_palette" => Some(Type::Palette),
                    "copy_map" => Some(Type::Tilemap),
                    "copy_pcm" => Some(Type::Pcm),
                    _ => None,
                };
                if needed.is_some_and(|needed| needed != info.kind) {
                    let right = match info.kind {
                        Type::Tiles => "copy_tiles",
                        Type::Sprites => "copy_sprites",
                        Type::Palette => "copy_palette",
                        Type::Tilemap => "copy_map",
                        Type::Pcm => "copy_pcm",
                        Type::Data => "copy_data",
                        Type::Indexed | Type::Direct | Type::Mesh => unreachable!("only on Game Slime 2"),
                    };
                    return problem(
                        format!("`{}` cannot copy `{name}`, a `{}` asset", self.name, info.kind.name()),
                        format!("use `{right}`"),
                    );
                }
                (record.source, record.id) = (ASSET, index as u16 + 1);
                let count = info.count() as i64;
                if self.name == "copy_map" {
                    let (map_width, map_height) = (i64::from(info.width), i64::from(info.height));
                    let x = number("x", 0, 0, map_width - 1)?;
                    let y = number("y", 0, 0, map_height - 1)?;
                    let (col, row) = (number("col", 0, 0, 31)?, number("row", 0, 0, 31)?);
                    let width = number("width", map_width - x, 1, map_width - x)?;
                    let height = number("height", map_height - y, 1, map_height - y)?;
                    if col + width > 32 || row + height > 32 {
                        return problem(
                            format!(
                                "{width}x{height} tiles at column {col}, row {row} do not fit in a 32x32 layer map"
                            ),
                            "copy a smaller part with `width=` and `height=`",
                        );
                    }
                    record.dest = VIDEO;
                    record.mode = RECTANGLE;
                    record.first = y * map_width + x;
                    record.to = only("to", VIDEO)? + (row * 32 + col) * 2;
                    (record.count, record.rows) = (width * 2, height);
                    (record.from_stride, record.to_stride) = (map_width * 2, 64);
                    size = (height - 1) * 64 + width * 2;
                } else if self.name == "draw_image" {
                    let side = info.image[0] as i64;
                    record.dest = VIDEO;
                    record.mode = RECTANGLE | SKIP_0;
                    record.first = number("first", 0, 0, count - 1)?;
                    record.to = only("to", VIDEO)?;
                    (record.count, record.rows, record.from_stride) = (side, side, side);
                    record.to_stride = number("stride", 128, side, 0xFFFF)?;
                    size = (side - 1) * record.to_stride + side;
                } else {
                    (record.dest, record.to) = match self.name {
                        "copy_tiles" | "copy_sprites" => (VIDEO, only("to", VIDEO)?),
                        "copy_palette" => (RAM, only("to", RAM)?),
                        "copy_pcm" => (AUDIO, only("to", AUDIO)?),
                        _ => place("to")?,
                    };
                    record.first = number("first", 0, 0, count)?;
                    record.count = number("count", count - record.first, 0, count - record.first)?;
                    if record.count > 0xFFFF {
                        return problem(
                            format!("{} elements are too many for one copy", record.count),
                            "copy at most 65535 at a time, with `first=` and `count=`",
                        );
                    }
                    size = record.count * info.element as i64;
                }
            }
        }
        check_range("write", record.dest, record.to, size)?;
        let mut bytes = vec![record.source as u8, record.dest as u8, record.mode as u8, 0];
        bytes.extend(record.id.to_le_bytes());
        bytes.extend((record.first as u32).to_le_bytes());
        for field in [record.count, record.to, record.rows, record.from_stride, record.to_stride] {
            bytes.extend((field as u16).to_le_bytes());
        }
        Ok(bytes.try_into().expect("a record is 20 bytes"))
    }
}
