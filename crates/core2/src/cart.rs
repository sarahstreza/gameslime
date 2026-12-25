//! Cartridge ROM and its header.

use crate::model::{Model, Two};
use crate::station::Station;
use alloc::vec::Vec;
use core::fmt;
use core::ops::Range;

pub const HEADER_SIZE: usize = 0x80;
/// The largest cartridge of Game Slime 2.
pub const MAX_ROM: usize = Two::ROM.end as usize;
const MAGIC: &[u8] = b"SLIM";
/// Where the header says what the game uses.
pub const FEATURES: usize = 0x40;
/// The bit for the pads' sticks, L2 and R2.
pub const STICKS: u8 = 1;
/// The bit for the link port, which only Game Slime 2 has.
pub const LINK: u8 = 2;
/// Where the header of a program for an operating system says where its list of addresses is, followed by
/// how many it has. Only programs of Slime Station 1 have this and what follows.
pub const ADDRESSES: usize = 0x44;
/// Where the header has the name of the operating system that a program needs, in 8 bytes.
pub const SYSTEM: usize = 0x4C;
const SYSTEM_END: usize = SYSTEM + 8;

/// Whether a file is a program for a kind of machine. It may still be damaged.
pub fn is_for<M: Model>(rom: &[u8]) -> bool {
    rom.get(8..12) == Some(MAGIC) && rom.get(12) == Some(&M::VERSION)
}

/// Whether a file is a program that Slime Station 1 loads into work RAM, and not a ROM. Its header says
/// so by where it starts.
pub fn is_program(rom: &[u8]) -> bool {
    let reset = rom.first_chunk().map_or(0, |bytes| u32::from_le_bytes(*bytes));
    is_for::<Station>(rom) && Station::RAM.contains(&reset)
}

/// A cartridge whose header has been checked.
#[derive(Clone, Debug)]
pub struct Cart {
    pub(crate) rom: Vec<u8>,
    pub reset: u32,
    /// Interrupt handlers, or 0 if the cartridge has none.
    pub vblank: u32,
    pub line: u32,
    /// The first address after the game's variables. The stack stays above it.
    pub stack_limit: u32,
    /// Whether the game uses the pads' sticks, L2 and R2.
    pub sticks: bool,
    /// Whether it uses the link port.
    pub link: bool,
    /// Tells save states of this cartridge from those of others.
    pub(crate) checksum: u64,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum CartError {
    Size {
        size: usize,
        most: usize,
    },
    Magic,
    /// It is for another machine than the one named.
    Version {
        actual: u8,
        expected: u8,
        name: &'static str,
    },
    Length {
        header: u32,
        actual: usize,
    },
    Vector {
        name: &'static str,
        address: u32,
    },
    /// The last two are the addresses that work RAM starts and ends at.
    StackLimit {
        limit: u32,
        start: u32,
        end: u32,
    },
    Id,
    Title,
    /// A byte that must be 0 is not.
    Reserved(usize),
    /// `$40` holds something that this console does not know.
    Features(u8),
}

impl Cart {
    /// The game's ID.
    pub fn id(&self) -> &str {
        // Both were checked when the cartridge was loaded.
        padded(&self.rom[0x18..0x20]).and_then(|id| core::str::from_utf8(id).ok()).unwrap_or_default()
    }

    /// Check a cartridge of Game Slime 2.
    pub fn load(rom: Vec<u8>) -> Result<Cart, CartError> {
        Cart::load_for::<Two>(rom, Two::SPECS.ram)
    }

    /// Check a program that Slime Station 1 loads into work RAM.
    pub fn load_program(program: Vec<u8>) -> Result<Cart, CartError> {
        let ram = Station::RAM.start..Station::RAM.start + Station::SPECS.ram;
        Cart::load_at::<Station>(program, Station::PROGRAM..ram.end, ram)
    }

    /// Check a ROM image for a machine with this much work RAM.
    pub(crate) fn load_for<M: Model>(rom: Vec<u8>, ram: u32) -> Result<Cart, CartError> {
        Cart::load_at::<M>(rom, M::ROM, M::RAM.start..M::RAM.start + ram)
    }

    fn load_at<M: Model>(rom: Vec<u8>, place: Range<u32>, ram: Range<u32>) -> Result<Cart, CartError> {
        let most = place.len();
        if !(HEADER_SIZE..=most).contains(&rom.len()) || !rom.len().is_multiple_of(4) {
            return Err(CartError::Size { size: rom.len(), most });
        }
        let long = |at: usize| u32::from_le_bytes([rom[at], rom[at + 1], rom[at + 2], rom[at + 3]]);
        if &rom[0x08..0x0C] != MAGIC {
            return Err(CartError::Magic);
        }
        if rom[0x0C] != M::VERSION {
            return Err(CartError::Version { actual: rom[0x0C], expected: M::VERSION, name: M::NAME });
        }
        let length = long(0x0C) >> 8;
        if length as usize != rom.len() {
            return Err(CartError::Length { header: length, actual: rom.len() });
        }
        let (reset, vblank, line, stack_limit) = (long(0x00), long(0x04), long(0x10), long(0x14));
        for (name, address, optional) in [("reset", reset, false), ("vblank", vblank, true), ("line", line, true)] {
            let at = address.checked_sub(place.start).map_or(0, |at| at as usize);
            let in_code = (HEADER_SIZE..rom.len()).contains(&at) && address % 2 == 0;
            if !in_code && !(optional && address == 0) {
                return Err(CartError::Vector { name, address });
            }
        }
        let Range { start, end } = ram;
        if !(start..=end).contains(&stack_limit) || stack_limit % 2 != 0 {
            return Err(CartError::StackLimit { limit: stack_limit, start, end });
        }
        let id = padded(&rom[0x18..0x20]).ok_or(CartError::Id)?;
        if !id.iter().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || b"-_".contains(c)) {
            return Err(CartError::Id);
        }
        padded(&rom[0x20..0x40]).and_then(|title| core::str::from_utf8(title).ok()).ok_or(CartError::Title)?;
        let features = if M::VERSION == Two::VERSION { STICKS | LINK } else { STICKS };
        if rom[FEATURES] & !features != 0 {
            return Err(CartError::Features(rom[FEATURES]));
        }
        let known = if place.start == Station::PROGRAM { ADDRESSES..SYSTEM_END } else { 0..0 };
        if let Some(at) = (FEATURES + 1..HEADER_SIZE).find(|at| rom[*at] != 0 && !known.contains(at)) {
            return Err(CartError::Reserved(at));
        }
        let (sticks, link) = (rom[FEATURES] & STICKS != 0, rom[FEATURES] & LINK != 0);
        let checksum = slime_state::checksum(&rom);
        Ok(Cart { rom, reset, vblank, line, stack_limit, sticks, link, checksum })
    }
}

/// The text in a zero-padded field, or `None` if it is empty or continues after a zero.
fn padded(field: &[u8]) -> Option<&[u8]> {
    let end = field.iter().position(|&byte| byte == 0).unwrap_or(field.len());
    (end > 0 && field[end..].iter().all(|&byte| byte == 0)).then_some(&field[..end])
}

impl fmt::Display for CartError {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            CartError::Size { size, most } => {
                write!(f, "the ROM is {size} bytes, not a multiple of 4 from {HEADER_SIZE} to {most}")
            }
            CartError::Magic => write!(f, "this is not a Game Slime cartridge: `SLIM` is missing at $000008"),
            CartError::Version { actual, expected, name } => {
                write!(f, "cartridge format {actual} is not for {name}; expected {expected}")
            }
            CartError::Length { header, actual } => {
                write!(f, "the header says the ROM is {header} bytes but it is {actual}")
            }
            CartError::Vector { name, address } => {
                write!(f, "the {name} vector ${address:06X} is not the even address of code after the header")
            }
            CartError::StackLimit { limit, start, end } => {
                write!(f, "the stack limit ${limit:06X} is not an even address from ${start:06X} to ${end:06X}")
            }
            CartError::Id => write!(f, "the game ID is not 1 to 8 lowercase letters, digits, `-` or `_`"),
            CartError::Title => write!(f, "the title is empty or not valid UTF-8"),
            CartError::Features(bits) => write!(f, "the header asks for features ${bits:02X}, which are not all known"),
            CartError::Reserved(at) => write!(f, "the header's byte ${at:02X} is reserved, but is not 0"),
        }
    }
}
