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
    /// In ID order. The first has ID 1.
    assets: Vec<Asset>,
    /// Tells save states of this cartridge from those of others.
    pub(crate) checksum: u64,
}

/// One entry of the asset directory.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
struct Asset {
    start: usize,
    length: usize,
    /// Bytes in one element.
    element: usize,
}

/// What is wrong with an asset's directory entry.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum AssetError {
    Type(u8),
    /// The ID is out of order, or bytes that must be 0 are not.
    Entry,
    OutsideRom,
    Length,
    Details,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum CartError {
    Size(usize),
    Magic,
    Version(u8),
    BankCount {
        header: u16,
        actual: u16,
    },
    Vector {
        name: &'static str,
        address: u16,
    },
    StackLimit(u16),
    Id,
    Title,
    /// The directory does not fit in the ROM.
    Directory,
    Asset {
        id: u16,
        problem: AssetError,
    },
    /// Custom control layouts are not built yet.
    ControlLayout,
}

impl Cart {
    /// Check a ROM image.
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
        if rom[0x14..0x18] != [0; 4] {
            return Err(CartError::ControlLayout);
        }
        let assets = read_directory(&rom)?;
        let checksum = slime_state::checksum(&rom);
        Ok(Cart { rom, reset, vblank, line, stack_limit, assets, checksum })
    }

    pub fn has_bank(&self, bank: u8) -> bool {
        usize::from(bank) < self.rom.len() / BANK_SIZE
    }

    /// The contents of a bank that exists.
    #[inline]
    pub fn bank(&self, bank: u8) -> &[u8; BANK_SIZE] {
        self.rom[usize::from(bank) * BANK_SIZE..].first_chunk().expect("the ROM is whole banks")
    }

    /// The bytes of an asset and the size of one element, or `None` if there is no such asset.
    pub fn asset(&self, id: u16) -> Option<(&[u8], usize)> {
        let asset = self.assets.get(usize::from(id).checked_sub(1)?)?;
        Some((&self.rom[asset.start..][..asset.length], asset.element))
    }
}

fn read_directory(rom: &[u8]) -> Result<Vec<Asset>, CartError> {
    let count = u16::from_le_bytes([rom[0x0E], rom[0x0F]]);
    let start = u32::from_le_bytes([rom[0x10], rom[0x11], rom[0x12], rom[0x13]]) as usize;
    let entries = rom.get(start..).and_then(|rest| rest.get(..usize::from(count) * 16)).ok_or(CartError::Directory)?;
    let read =
        |(id, entry): (u16, &[u8; 16])| read_asset(rom, id, entry).map_err(|problem| CartError::Asset { id, problem });
    (1..=count).zip(entries.as_chunks::<16>().0).map(read).collect()
}

fn read_asset(rom: &[u8], id: u16, entry: &[u8; 16]) -> Result<Asset, AssetError> {
    let word = |at: usize| u16::from_le_bytes([entry[at], entry[at + 1]]);
    let long = |at: usize| u32::from_le_bytes([entry[at], entry[at + 1], entry[at + 2], entry[at + 3]]) as usize;
    if entry[1] != 0 || word(2) != id {
        return Err(AssetError::Entry);
    }
    let (start, length) = (long(4), long(8));
    if rom.get(start..).is_none_or(|rest| rest.len() < length) {
        return Err(AssetError::OutsideRom);
    }
    let (a, b) = (word(12), word(14));
    let element = match entry[0] {
        1 => 64,
        2 if a > 3 => return Err(AssetError::Details),
        2 => 16 << (2 * a),
        3 => 4,
        4 => 2,
        5 | 6 => 1,
        other => return Err(AssetError::Type(other)),
    };
    if !length.is_multiple_of(element) {
        return Err(AssetError::Length);
    }
    let details_fit = match entry[0] {
        2 => b == 0,
        4 => u64::from(a) * u64::from(b) * 2 == length as u64,
        5 => (1..=48_000).contains(&a) && (b == 0xFFFF || usize::from(b) < length),
        _ => a == 0 && b == 0,
    };
    if details_fit { Ok(Asset { start, length, element }) } else { Err(AssetError::Details) }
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
            CartError::Magic => write!(f, "this is not a Game Slime cartridge: `SLIM` is missing at $0008"),
            CartError::Version(2) => write!(f, "this cartridge is for Game Slime 2, a different console"),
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
            CartError::Directory => write!(f, "the asset directory is not inside the ROM"),
            CartError::ControlLayout => write!(f, "the cartridge has a control layout, which is not built yet"),
            CartError::Asset { id, problem } => {
                write!(f, "asset {id}: ")?;
                match problem {
                    AssetError::Type(kind) => write!(f, "{kind} is not an asset type"),
                    AssetError::Entry => {
                        write!(f, "its directory entry has the wrong ID or a reserved byte that is not 0")
                    }
                    AssetError::OutsideRom => write!(f, "its contents are not inside the ROM"),
                    AssetError::Length => write!(f, "its length is not a whole number of elements"),
                    AssetError::Details => write!(f, "its size, rate or loop point does not suit its type and length"),
                }
            }
        }
    }
}
