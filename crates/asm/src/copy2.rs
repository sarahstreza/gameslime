//! The built-in macros that start the copier, except on Game Slime.

use crate::asset::Type;
use crate::console::Console;
use crate::copy::{Builtin, CODE_SIZE_2, Copy, RECORD_SIZE};
use crate::error::{Result, problem};
use crate::eval::{Place, word};
use crate::names2::{COPY, FILL, SKIP_CLEAR};
use crate::program::Program;
use slime_core2::isa;

pub const BUILTINS: [Builtin; 6] = [
    Builtin { name: "copy_asset", params: &["name", "to", "first", "count"], required: &["name", "to"] },
    Builtin { name: "copy_bytes", params: &["from", "to", "count", "mode"], required: &["from", "to", "count"] },
    Builtin {
        name: "copy_rows",
        params: &["from", "to", "width", "rows", "from_stride", "to_stride", "mode"],
        required: &["from", "to", "width", "rows", "from_stride", "to_stride"],
    },
    Builtin {
        name: "copy_map",
        params: &["name", "to", "x", "y", "width", "height", "col", "row", "across"],
        required: &["name", "to"],
    },
    Builtin { name: "fill_bytes", params: &["value", "to", "count"], required: &["value", "to", "count"] },
    Builtin { name: "fill_words", params: &["value", "to", "count"], required: &["value", "to", "count"] },
];

/// Point the copier at a record, changing no register or flag.
pub fn code(record: u32) -> [u8; CODE_SIZE_2] {
    let op = |name, syntax| {
        let found = isa::ops().find(|op| op.name == name && op.form.syntax == syntax);
        found.expect("the instruction exists").code
    };
    let ([r0, r1, r2, r3], [c0, c1, c2, c3]) = (record.to_le_bytes(), (COPY as u32).to_le_bytes());
    [
        op("pushp", "pS"),
        0, //
        op("movp", "pD, #nnnn"),
        0,
        r0,
        r1,
        r2,
        r3, //
        op("stp", "[addr], pS"),
        0,
        c0,
        c1,
        c2,
        c3, //
        op("popp", "pD"),
        0,
    ]
}

/// The fields of a record, apart from the mode.
#[derive(Default)]
struct Fields {
    from: i64,
    to: i64,
    /// Bytes in each row.
    count: i64,
    rows: i64,
    from_stride: i64,
    to_stride: i64,
}

/// Check that some rows are all in one memory.
fn check_range(program: &Program, action: &str, start: i64, size: i64) -> Result<()> {
    let writes = action == "write";
    let console = program.console;
    let mut regions = console.writable();
    if !program.is_in_ram() {
        regions.push(("ROM", console.rom_start()..console.rom_start() + program.rom_size() as i64));
    }
    let Some((name, region)) = regions.iter().find(|(_, region)| region.contains(&start)) else {
        return problem(
            format!("this would {action} ${start:06X}, where there is no memory for a copy"),
            if console == Console::Two {
                "use an address in work RAM, `VIDEO`, `SAVE` or `PALETTES`"
            } else {
                "use an address in work RAM, `VIDEO`, `SETTINGS` or `PALETTES`"
            },
        );
    };
    if writes && *name == "ROM" {
        return problem("this copies to ROM, which cannot change", "swap `from` and `to`, or copy to some kind of RAM");
    }
    if start + size <= region.end {
        return Ok(());
    }
    problem(
        format!(
            "this would {action} ${start:06X} to ${:06X}, but {name} ends at ${:06X}",
            start + size - 1,
            region.end - 1
        ),
        "copy less, or change the address",
    )
}

impl Copy {
    /// The bytes of the record, except on Game Slime.
    pub fn record2(&self, program: &Program) -> Result<[u8; RECORD_SIZE]> {
        const HERE: Place = Place::Bank(0);
        let most = program.console.last_address();
        let number = |param: &str, default: i64, min: i64, max: i64| match self.number(param) {
            Some(expr) => program.eval_within(expr, HERE, &format!("`{param}`"), min, max),
            None => Ok(default),
        };
        let address = |param: &str| -> Result<i64> {
            let number = program.eval(self.number(param).expect("addresses are required"), HERE)?.number;
            if (0..=most).contains(&number) {
                return Ok(number);
            }
            problem(format!("`{param}` is {number}"), format!("use an address from $000000 to ${most:06X}"))
        };
        let mode = number("mode", 0, 0, SKIP_CLEAR)?;
        let mut fields = Fields { rows: 1, to: address("to")?, ..Fields::default() };
        // A fill's value, which it repeats.
        let mut fill = None;
        match self.name {
            "copy_bytes" => {
                (fields.from, fields.count) = (address("from")?, number("count", 0, 0, most)?);
            }
            "copy_rows" => {
                fields.from = address("from")?;
                (fields.count, fields.rows) = (number("width", 0, 0, 0xFFFF)?, number("rows", 0, 1, 0xFFFF)?);
                fields.from_stride = number("from_stride", 0, 0, 0xFFFF)?;
                fields.to_stride = number("to_stride", 0, fields.count, 0xFFFF)?;
            }
            "fill_bytes" => {
                fill = Some(u32::from(number("value", 0, -0x80, 0xFF)? as u8) * 0x0101_0101);
                fields.count = number("count", 0, 0, most)?;
            }
            "fill_words" => {
                let value = word(number("value", 0, -0x8000, 0xFFFF)?, "`value`")?;
                fill = Some(u32::from(value) * 0x1_0001);
                fields.count = number("count", 0, 0, most / 2)? * 2;
            }
            name => {
                let (index, start) = program.asset_address(self.asset().expect("the name is required"))?;
                let info = program.asset_info(index)?;
                let count = info.count() as i64;
                if name == "copy_asset" {
                    let element = info.element as i64;
                    let first = number("first", 0, 0, count)?;
                    fields.from = start + first * element;
                    fields.count = number("count", count - first, 0, count - first)? * element;
                } else {
                    if info.kind != Type::Tilemap {
                        return problem(
                            format!("`copy_map` cannot copy a `{}` asset", info.kind.name()),
                            "use `copy_asset`",
                        );
                    }
                    let (map_width, map_height) = (i64::from(info.width), i64::from(info.height));
                    let across = number("across", 64, 64, 128)?;
                    if ![64, 128].contains(&across) {
                        return problem(
                            format!("`across` is {across}"),
                            "use 64 or 128, the same as the layer's `WIDTH`",
                        );
                    }
                    let (x, y) = (number("x", 0, 0, map_width - 1)?, number("y", 0, 0, map_height - 1)?);
                    let (col, row) = (number("col", 0, 0, across - 1)?, number("row", 0, 0, 127)?);
                    let width = number("width", map_width - x, 1, map_width - x)?;
                    let height = number("height", map_height - y, 1, map_height - y)?;
                    if col + width > across || row + height > 128 {
                        return problem(
                            format!(
                                "{width}x{height} tiles at column {col}, row {row} do not fit in a map {across} wide"
                            ),
                            "copy a smaller part with `width=` and `height=`, or use `across=128` for a wider map",
                        );
                    }
                    fields.from = start + (y * map_width + x) * 4;
                    fields.to += (row * across + col) * 4;
                    (fields.count, fields.rows) = (width * 4, height);
                    (fields.from_stride, fields.to_stride) = (map_width * 4, across * 4);
                }
            }
        }
        if fields.count > 0 {
            let size = |stride| (fields.rows - 1) * stride + fields.count;
            if fill.is_none() {
                check_range(program, "read", fields.from, size(fields.from_stride))?;
            }
            check_range(program, "write", fields.to, size(fields.to_stride))?;
        }
        let odd = |value: i64| value % 2 != 0;
        if mode == SKIP_CLEAR
            && [fields.from, fields.to, fields.count, fields.from_stride, fields.to_stride].into_iter().any(odd)
        {
            return problem(
                "colors are 2 bytes, so `COPY_SKIP_CLEAR` needs even addresses, sizes and strides",
                "use `COPY_SKIP_0` for indexed pixels, or correct the odd number",
            );
        }
        let (mode, from) = fill.map_or((mode, fields.from as u32), |value| (FILL, value));
        let mut bytes = Vec::with_capacity(RECORD_SIZE);
        bytes.extend([mode as u16, fields.rows as u16].map(u16::to_le_bytes).concat());
        bytes.extend([from, fields.to as u32, fields.count as u32].map(u32::to_le_bytes).concat());
        bytes.extend([fields.from_stride as u16, fields.to_stride as u16].map(u16::to_le_bytes).concat());
        Ok(bytes.try_into().expect("a record is 20 bytes"))
    }
}
