//! Cartridge ROM and its header.

use crate::memory::{RAM, RAM_END};
use alloc::vec::Vec;
use core::fmt;

pub const HEADER_SIZE: usize = 0x80;
pub const MAX_ROM: usize = 0x80_0000;
const MAGIC: &[u8] = b"SLIM";
/// The format version, which also says which console a cartridge is for.
pub const VERSION: u8 = 2;
/// Where the header says what the game uses.
pub const FEATURES: usize = 0x40;
/// The bit for the pads' sticks, L2 and R2.
pub const STICKS: u8 = 1;

/// Whether a file is a cartridge for this console. It may still be damaged.
pub fn is_for_this_console(rom: &[u8]) -> bool {
    rom.get(8..12) == Some(MAGIC) && rom.get(12) == Some(&VERSION)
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
    /// Tells save states of this cartridge from those of others.
    pub(crate) checksum: u64,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum CartError {
    Size(usize),
    Magic,
    Version(u8),
    Length {
        header: u32,
        actual: usize,
    },
    Vector {
        name: &'static str,
        address: u32,
    },
    StackLimit(u32),
    Id,
    Title,
    /// A byte that must be 0 is not.
    Reserved(usize),
    /// `$40` holds something that this console does not know.
    Features(u8),
}

impl Cart {
    /// Check a ROM image.
    pub fn load(rom: Vec<u8>) -> Result<Cart, CartError> {
        if !(HEADER_SIZE..=MAX_ROM).contains(&rom.len()) || !rom.len().is_multiple_of(4) {
            return Err(CartError::Size(rom.len()));
        }
        let long = |at: usize| u32::from_le_bytes([rom[at], rom[at + 1], rom[at + 2], rom[at + 3]]);
        if &rom[0x08..0x0C] != MAGIC {
            return Err(CartError::Magic);
        }
        if rom[0x0C] != VERSION {
            return Err(CartError::Version(rom[0x0C]));
        }
        let length = long(0x0C) >> 8;
        if length as usize != rom.len() {
            return Err(CartError::Length { header: length, actual: rom.len() });
        }
        let (reset, vblank, line, stack_limit) = (long(0x00), long(0x04), long(0x10), long(0x14));
        for (name, address, optional) in [("reset", reset, false), ("vblank", vblank, true), ("line", line, true)] {
            let in_code = (HEADER_SIZE..rom.len()).contains(&(address as usize)) && address % 2 == 0;
            if !in_code && !(optional && address == 0) {
                return Err(CartError::Vector { name, address });
            }
        }
        if !(RAM..=RAM_END).contains(&stack_limit) || stack_limit % 2 != 0 {
            return Err(CartError::StackLimit(stack_limit));
        }
        let id = padded(&rom[0x18..0x20]).ok_or(CartError::Id)?;
        if !id.iter().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || b"-_".contains(c)) {
            return Err(CartError::Id);
        }
        padded(&rom[0x20..0x40]).and_then(|title| core::str::from_utf8(title).ok()).ok_or(CartError::Title)?;
        if rom[FEATURES] & !STICKS != 0 {
            return Err(CartError::Features(rom[FEATURES]));
        }
        if let Some(at) = (FEATURES + 1..HEADER_SIZE).find(|at| rom[*at] != 0) {
            return Err(CartError::Reserved(at));
        }
        let sticks = rom[FEATURES] & STICKS != 0;
        let checksum = slime_state::checksum(&rom);
        Ok(Cart { rom, reset, vblank, line, stack_limit, sticks, checksum })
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
            CartError::Size(size) => {
                write!(f, "the ROM is {size} bytes, not a multiple of 4 from {HEADER_SIZE} to {MAX_ROM}")
            }
            CartError::Magic => write!(f, "this is not a Game Slime cartridge: `SLIM` is missing at $000008"),
            CartError::Version(v) => write!(f, "cartridge format {v} is not for Game Slime 2; expected {VERSION}"),
            CartError::Length { header, actual } => {
                write!(f, "the header says the ROM is {header} bytes but it is {actual}")
            }
            CartError::Vector { name, address } => {
                write!(f, "the {name} vector ${address:06X} is not an even address in the ROM after the header")
            }
            CartError::StackLimit(limit) => {
                write!(f, "the stack limit ${limit:06X} is not an even address from ${RAM:06X} to ${RAM_END:06X}")
            }
            CartError::Id => write!(f, "the game ID is not 1 to 8 lowercase letters, digits, `-` or `_`"),
            CartError::Title => write!(f, "the title is empty or not valid UTF-8"),
            CartError::Features(bits) => write!(f, "the header asks for features ${bits:02X}, which are not all known"),
            CartError::Reserved(at) => write!(f, "the header's byte ${at:02X} is reserved, but is not 0"),
        }
    }
}
