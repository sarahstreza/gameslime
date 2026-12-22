//! Cartridge ROM and its header.

use alloc::vec::Vec;
use core::fmt;

pub const BANK_SIZE: usize = 0x4000;
pub const HEADER_SIZE: u16 = 0x40;
const MAGIC: &[u8] = b"SLIM";
const VERSION: u8 = 1;

/// A cartridge whose header has been checked.
#[derive(Clone, Debug)]
pub struct Cart {
    rom: Vec<u8>,
    pub reset: u16,
    /// Interrupt handlers, or 0 if the cartridge has none.
    pub vblank: u16,
    pub line: u16,
    /// The first address after the game's variables. The stack stays above it.
    pub stack_limit: u16,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum CartError {
    Size(usize),
    Magic,
    Version(u8),
    BankCount { header: u16, actual: u16 },
    Vector { name: &'static str, address: u16 },
    StackLimit(u16),
    Id,
    Title,
}

impl Cart {
    /// Check a ROM image. The asset directory is not checked yet: that comes
    /// with the copier, its only reader.
    pub fn load(rom: Vec<u8>) -> Result<Cart, CartError> {
        if rom.is_empty() || !rom.len().is_multiple_of(BANK_SIZE) || rom.len() > 256 * BANK_SIZE {
            return Err(CartError::Size(rom.len()));
        }
        let word = |at: usize| u16::from_le_bytes([rom[at], rom[at + 1]]);
        if &rom[0x08..0x0C] != MAGIC {
            return Err(CartError::Magic);
        }
        if rom[0x0C] != VERSION {
            return Err(CartError::Version(rom[0x0C]));
        }
        let banks = (u16::from(rom[0x0D]) + 1, (rom.len() / BANK_SIZE) as u16);
        if banks.0 != banks.1 {
            return Err(CartError::BankCount { header: banks.0, actual: banks.1 });
        }
        let (reset, vblank, line, stack_limit) = (word(0), word(2), word(4), word(6));
        for (name, address, optional) in [("reset", reset, false), ("vblank", vblank, true), ("line", line, true)] {
            let in_bank_0 = (HEADER_SIZE..BANK_SIZE as u16).contains(&address);
            if !in_bank_0 && !(optional && address == 0) {
                return Err(CartError::Vector { name, address });
            }
        }
        if !(0x8000..=0xF000).contains(&stack_limit) {
            return Err(CartError::StackLimit(stack_limit));
        }
        let id = padded(&rom[0x18..0x20]).ok_or(CartError::Id)?;
        if !id.iter().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || b"-_".contains(c)) {
            return Err(CartError::Id);
        }
        padded(&rom[0x20..0x40]).and_then(|title| core::str::from_utf8(title).ok()).ok_or(CartError::Title)?;
        Ok(Cart { rom, reset, vblank, line, stack_limit })
    }

    pub fn has_bank(&self, bank: u8) -> bool {
        usize::from(bank) < self.rom.len() / BANK_SIZE
    }

    /// The contents of a bank that exists.
    #[inline]
    pub fn bank(&self, bank: u8) -> &[u8; BANK_SIZE] {
        self.rom[usize::from(bank) * BANK_SIZE..].first_chunk().expect("the ROM is whole banks")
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
            CartError::Size(size) => write!(f, "the ROM is {size} bytes, not 1 to 256 whole banks of 16,384"),
            CartError::Magic => write!(f, "this is not a gameslime cartridge: `SLIM` is missing at $0008"),
            CartError::Version(v) => write!(f, "cartridge format {v} is not supported; expected {VERSION}"),
            CartError::BankCount { header, actual } => {
                write!(f, "the header says {header} banks but the ROM has {actual}")
            }
            CartError::Vector { name, address } => {
                write!(f, "the {name} vector ${address:04X} is not in bank 0 after the header")
            }
            CartError::StackLimit(limit) => write!(f, "the stack limit ${limit:04X} is not in $8000-$F000"),
            CartError::Id => write!(f, "the game ID is not 1 to 8 lowercase letters, digits, `-` or `_`"),
            CartError::Title => write!(f, "the title is empty or not valid UTF-8"),
        }
    }
}
