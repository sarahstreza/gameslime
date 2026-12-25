//! What differs between the consoles, for the parts of the assembler that serve both.

use crate::{names, names_station, names2};
use slime_core2::cart::HEADER_SIZE;
use slime_core2::memory::{SAVE, SAVE_END, TABLES, TABLES_END};
use slime_core2::{Model, Station};
use std::sync::LazyLock;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Console {
    /// Game Slime.
    One,
    /// Game Slime 2.
    Two,
    /// Slime Station 1, which differs from Game Slime 2 only in its names and addresses.
    Station,
}

/// How an instruction is written, from the console's own instruction table.
#[derive(PartialEq, Eq, Debug)]
pub struct Shape {
    pub code: u8,
    pub name: &'static str,
    pub syntax: &'static str,
}

/// Addresses that a console gives out, from the first to the one after the last.
type Range = std::ops::Range<i64>;

impl Console {
    pub fn from_number(number: i64) -> Option<Console> {
        [None, Some(Console::One), Some(Console::Two), Some(Console::Station)]
            .get(usize::try_from(number).ok()?)
            .copied()?
    }

    pub fn title(self) -> &'static str {
        match self {
            Console::One => "Game Slime",
            Console::Two => slime_core2::Two::NAME,
            Console::Station => Station::NAME,
        }
    }

    /// The value of `LOOP_NONE`.
    pub fn no_loop(self) -> i64 {
        match self {
            Console::One => crate::names::LOOP_NONE,
            Console::Two | Console::Station => 0xFFFF_FFFF,
        }
    }

    /// Every instruction, in the order of its opcodes.
    pub fn shapes(self) -> &'static [Shape] {
        static ONE: LazyLock<Vec<Shape>> = LazyLock::new(|| {
            let shape = |op: &slime_core::isa::Op| Shape { code: op.code, name: op.name, syntax: op.form.syntax };
            slime_core::isa::ops().map(shape).collect()
        });
        static TWO: LazyLock<Vec<Shape>> = LazyLock::new(|| {
            let shape = |op: &slime_core2::isa::Op| Shape { code: op.code, name: op.name, syntax: op.form.syntax };
            slime_core2::isa::ops().map(shape).collect()
        });
        match self {
            Console::One => &ONE,
            Console::Two | Console::Station => &TWO,
        }
    }

    pub fn is_instruction(self, name: &str) -> bool {
        self.shapes().iter().any(|shape| shape.name == name)
    }

    /// The largest number of a register.
    pub fn last_register(self) -> u8 {
        if self == Console::One { 7 } else { 15 }
    }

    /// The letter that starts the name of a pair.
    pub fn pair(self) -> char {
        if self == Console::One { 'w' } else { 'p' }
    }

    /// Bits in a register. A pair has twice as many.
    pub fn register_bits(self) -> u32 {
        if self == Console::One { 8 } else { 16 }
    }

    /// Whether a name has the form of a register, even one that does not exist.
    /// Game Slime's pairs count in both, so that an old habit gets a useful error.
    pub fn looks_like_register(self, name: &str) -> bool {
        name.strip_prefix(['r', 'w', self.pair()])
            .is_some_and(|n| !n.is_empty() && n.bytes().all(|c| c.is_ascii_digit()))
    }

    /// The value of a built-in name.
    pub fn name(self, name: &str) -> Option<i64> {
        match self {
            Console::One => names::value(name),
            Console::Two => names2::value(name),
            Console::Station => names_station::value(name),
        }
    }

    pub fn names(self) -> Box<dyn Iterator<Item = &'static str>> {
        match self {
            Console::One => Box::new(names::all()),
            Console::Two => Box::new(names2::all()),
            Console::Station => Box::new(names_station::all()),
        }
    }

    /// Instructions that are easy to confuse with each other.
    pub fn families(self) -> &'static [&'static [&'static str]] {
        match self {
            Console::One => &[
                &["mov", "movw", "ld", "ldw", "st", "stw", "ext"],
                &["push", "pushw"],
                &["pop", "popw"],
                &["add", "addw"],
                &["sub", "subw"],
                &["cmp", "cmpw"],
                &["shl", "shlw"],
                &["shr", "shrw"],
                &["sar", "sarw"],
            ],
            Console::Two | Console::Station => &[
                &["mov", "movp", "ldw", "ldp", "stw", "stp", "ext"],
                &["ldb", "stb", "mov"],
                &["push", "pushp"],
                &["pop", "popp"],
                &["add", "addp"],
                &["sub", "subp"],
                &["cmp", "cmpp"],
                &["neg", "negp"],
                &["shl", "shlp"],
                &["shr", "shrp"],
                &["sar", "sarp"],
            ],
        }
    }

    /// The directives that write numbers.
    pub fn data_directives(self) -> &'static [&'static str] {
        match self {
            Console::One => &[".byte", ".word", ".fill"],
            Console::Two | Console::Station => &[".byte", ".word", ".long", ".float", ".fill"],
        }
    }

    pub fn directives(self) -> &'static [&'static str] {
        match self {
            Console::One => &[
                ".art",
                ".asset",
                ".bank",
                ".byte",
                ".console",
                ".endasset",
                ".endm",
                ".far",
                ".fill",
                ".id",
                ".include",
                ".line",
                ".macro",
                ".reset",
                ".title",
                ".var",
                ".vblank",
                ".word",
            ],
            Console::Two => &[
                ".art",
                ".asset",
                ".byte",
                ".console",
                ".endasset",
                ".endm",
                ".fill",
                ".float",
                ".id",
                ".include",
                ".line",
                ".link",
                ".long",
                ".macro",
                ".reset",
                ".sticks",
                ".title",
                ".var",
                ".vblank",
                ".word",
            ],
            Console::Station => &[
                ".art",
                ".asset",
                ".byte",
                ".console",
                ".endasset",
                ".endm",
                ".fill",
                ".float",
                ".id",
                ".include",
                ".line",
                ".long",
                ".macro",
                ".reset",
                ".rom",
                ".sticks",
                ".system",
                ".title",
                ".var",
                ".vblank",
                ".word",
            ],
        }
    }

    /// What to write in place of a word that only Game Slime has.
    pub fn translations(self) -> &'static [(&'static str, &'static str)] {
        match self {
            Console::One => &[],
            Console::Two | Console::Station => &[
                ("ld", "`ldw` for a word, `ldb` for a byte or `ldp` for a pair"),
                ("st", "`stw` for a word, `stb` for a byte or `stp` for a pair"),
                ("movw", "`mov` for 16 bits, or `movp` for a pair"),
                ("pushw", "`push` for 16 bits, or `pushp` for a pair"),
                ("popw", "`pop` for 16 bits, or `popp` for a pair"),
                ("addw", "`add` for 16 bits, or `addp` for a pair"),
                ("subw", "`sub` for 16 bits, or `subp` for a pair"),
                ("cmpw", "`cmp` for 16 bits, or `cmpp` for a pair"),
                ("shlw", "`shl` for 16 bits, or `shlp` for a pair"),
                ("shrw", "`shr` for 16 bits, or `shrp` for a pair"),
                ("sarw", "`sar` for 16 bits, or `sarp` for a pair"),
                ("callf", "`call`; there are no banks"),
                ("retf", "`ret`; there are no banks"),
                ("copy_tiles", "`copy_asset`"),
                ("copy_palette", "`copy_asset`, with `to=PALETTES`"),
                ("copy_data", "`copy_asset`"),
                ("draw_image", "`copy_rows` with `mode=COPY_SKIP_0`"),
                ("save_write", "`copy_bytes` with `to=SAVE`"),
                ("save_read", "`copy_bytes` with `from=SAVE`"),
                (".bank", "one place for everything; there are no banks, and any code can use any label"),
                (".far", "a plain label; there are no banks, and `call` reaches everything"),
                (".org", "labels; the assembler chooses the addresses"),
                (".dl", "`.long`"),
                (".dd", "`.long`"),
            ],
        }
    }

    /// Where variables go.
    pub fn ram(self) -> Range {
        match self {
            Console::One => 0x8000..0xF000,
            Console::Two => slime_core2::memory::RAM.into()..slime_core2::memory::RAM_END.into(),
            // The first model's. A program that needs more has to ask for it.
            Console::Station => {
                let start = i64::from(Station::RAM.start);
                start..start + i64::from(Station::SPECS.ram)
            }
        }
    }

    /// Kinds of memory that the copier can write, with their names.
    pub fn writable(self) -> Vec<(&'static str, Range)> {
        let tables = ("the sprite table and the palettes", TABLES.into()..TABLES_END.into());
        let (ram, video) = match self {
            Console::Station => (Station::RAM, Station::VIDEO),
            _ => (slime_core2::Two::RAM, slime_core2::Two::VIDEO),
        };
        let mut kinds = vec![
            ("work RAM", ram.start.into()..ram.end.into()),
            ("video RAM", video.start.into()..video.end.into()),
            tables,
        ];
        if self == Console::Two {
            kinds.push(("save RAM", SAVE.into()..SAVE_END.into()));
        } else {
            kinds.push(("the settings", SAVE.into()..i64::from(SAVE) + Station::SAVE_SIZE as i64));
        }
        kinds
    }

    /// The last address.
    pub fn last_address(self) -> i64 {
        let addresses = if self == Console::Station { Station::ADDRESSES } else { slime_core2::Two::ADDRESSES };
        i64::from(addresses) - 1
    }

    /// The address of a ROM's first byte.
    pub fn rom_start(self) -> i64 {
        if self == Console::Station { Station::ROM.start.into() } else { 0 }
    }

    /// The addresses of a bank, without the header. Only Game Slime has more than one bank.
    pub fn bank(self, bank: u8) -> Range {
        const SIZE: i64 = slime_core::cart::BANK_SIZE as i64;
        match self {
            Console::One if bank == 0 => slime_core::cart::HEADER_SIZE.into()..SIZE,
            Console::One => SIZE..2 * SIZE,
            Console::Two => HEADER_SIZE as i64..slime_core2::Two::ROM.end.into(),
            Console::Station => i64::from(Station::ROM.start) + HEADER_SIZE as i64..Station::ROM.end.into(),
        }
    }
}
