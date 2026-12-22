//! The copier: the only path to assets, video RAM, audio RAM and save RAM.
//!
//! Everything about a copy is checked before the first byte is written.

use crate::machine::Machine;
use crate::memory::{RAM_START, SPRITES};
use crate::stop::Stop;
use alloc::vec::Vec;

const RECORD_SIZE: u16 = 20;
/// Bytes read from the directory to find an asset.
const ENTRY_SIZE: u64 = 16;

const RECTANGLE: u8 = 1;
const SKIP_0: u8 = 2;

/// What is wrong with a copy.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum CopyError {
    /// The record is not wholly in ROM or work RAM.
    Record(u16),
    Source(u8),
    Dest(u8),
    Mode(u8),
    /// The byte at +3 is not 0.
    Reserved(u8),
    Asset(u16),
    /// Skipping color 0 makes no sense for a fill.
    SkipInFill,
    /// A 2-byte fill of rows with an odd length.
    OddRow(u16),
    NoRows,
    /// The rows would be written on top of each other.
    RowsOverlap,
    /// Bytes outside a memory, by address, or outside an asset, by position.
    Range {
        action: &'static str,
        memory: &'static str,
        first: u64,
        last: u64,
    },
}

/// One of the memories a copy can use.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Memory {
    /// Work RAM, the sprite table and the palette.
    Ram,
    Video,
    Audio,
    Save,
}

impl Memory {
    fn from_code(code: u8) -> Option<Memory> {
        match code {
            2 => Some(Memory::Ram),
            3 => Some(Memory::Video),
            4 => Some(Memory::Audio),
            5 => Some(Memory::Save),
            _ => None,
        }
    }

    fn name(self) -> &'static str {
        match self {
            Memory::Ram => "work RAM",
            Memory::Video => "video RAM",
            Memory::Audio => "audio RAM",
            Memory::Save => "save RAM",
        }
    }

    /// The address of its first byte.
    fn base(self) -> u64 {
        if self == Memory::Ram { RAM_START.into() } else { 0 }
    }
}

/// Rows of bytes in a memory or an asset.
#[derive(Clone, Copy)]
struct Area {
    first: u64,
    row: u64,
    rows: u64,
    stride: u64,
}

impl Area {
    /// Check that every byte is between `base` and `base + size`. Returns the offset of the first.
    fn check(self, action: &'static str, memory: &'static str, base: u64, size: usize) -> Result<usize, Stop> {
        if self.row == 0 {
            return Ok(0);
        }
        let last = self.first + (self.rows - 1) * self.stride + self.row - 1;
        if self.first < base || last >= base + size as u64 {
            return Err(Stop::Copy(CopyError::Range { action, memory, first: self.first, last }));
        }
        Ok((self.first - base) as usize)
    }

    /// The offset of each row from the first byte.
    fn offsets(self) -> impl Iterator<Item = usize> {
        (0..self.rows).map(move |row| (row * self.stride) as usize)
    }
}

impl Machine {
    fn memory(&self, memory: Memory) -> &Vec<u8> {
        match memory {
            Memory::Ram => &self.ram,
            Memory::Video => &self.video,
            Memory::Audio => &self.audio,
            Memory::Save => &self.save,
        }
    }

    /// Carry out the copy described by the record at an address. Returns its cost in cycles.
    pub(crate) fn copy(&mut self, address: u16) -> Result<u64, Stop> {
        let bad = |error| Err(Stop::Copy(error));
        if address > SPRITES - RECORD_SIZE {
            return bad(CopyError::Record(address));
        }
        let mut record = [0; RECORD_SIZE as usize];
        for (address, byte) in (address..).zip(&mut record) {
            *byte = self.peek(address).expect("below the registers");
        }
        let word = |at: usize| u16::from_le_bytes([record[at], record[at + 1]]);
        let [source, dest, mode, reserved, ..] = record;
        let (id, count, to, rows) = (word(4), word(10), word(12), word(14));
        let first = u64::from(word(6)) | u64::from(word(8)) << 16;
        let (from_stride, to_stride) = (word(16), word(18));

        if !(1..=7).contains(&source) {
            return bad(CopyError::Source(source));
        }
        let Some(dest) = Memory::from_code(dest) else { return bad(CopyError::Dest(dest)) };
        if mode & !(RECTANGLE | SKIP_0) != 0 {
            return bad(CopyError::Mode(mode));
        }
        if reserved != 0 {
            return bad(CopyError::Reserved(reserved));
        }
        let (rectangle, skip_0, fill) = (mode & RECTANGLE != 0, mode & SKIP_0 != 0, source >= 6);
        if fill && skip_0 {
            return bad(CopyError::SkipInFill);
        }
        if rectangle && rows == 0 {
            return bad(CopyError::NoRows);
        }
        if rectangle && source == 7 && count % 2 != 0 {
            return bad(CopyError::OddRow(count));
        }
        if rectangle && rows > 1 && to_stride < count {
            return bad(CopyError::RowsOverlap);
        }

        // The source: its bytes, the first address in it, and the size of an element.
        let mut cost = u64::from(RECORD_SIZE);
        let (from, base, element, name) = match source {
            1 => {
                let Some((bytes, element)) = self.cart.asset(id) else { return bad(CopyError::Asset(id)) };
                cost += ENTRY_SIZE;
                (bytes, 0, element as u64, "the asset")
            }
            6 => (&[][..], 0, 1, ""),
            7 => (&[][..], 0, 2, ""),
            _ => {
                let memory = Memory::from_code(source).expect("checked above");
                (&self.memory(memory)[..], memory.base(), 1, memory.name())
            }
        };
        let row = if rectangle { count.into() } else { u64::from(count) * element };
        let rows = if rectangle { rows.into() } else { 1 };
        let from_area = Area { first: first * element, row, rows, stride: from_stride.into() };
        let to_area = Area { first: to.into(), row, rows, stride: to_stride.into() };
        let to_start = to_area.check("write", dest.name(), dest.base(), self.memory(dest).len())?;

        // Read everything before writing anything, so that overlapping is safe.
        let row = row as usize;
        let mut bytes = Vec::with_capacity(row * rows as usize);
        if fill {
            let pattern = id.to_le_bytes();
            bytes.extend((0..row * rows as usize).map(|i| pattern[i % element as usize]));
        } else {
            let start = from_area.check("read", name, base, from.len())?;
            for offset in from_area.offsets() {
                bytes.extend_from_slice(&from[start + offset..][..row]);
            }
            cost += bytes.len() as u64;
        }
        let memory = match dest {
            Memory::Ram => &mut self.ram,
            Memory::Video => &mut self.video,
            Memory::Audio => &mut self.audio,
            Memory::Save => {
                self.save_changed |= row > 0;
                &mut self.save
            }
        };
        if row > 0 {
            for (offset, bytes) in to_area.offsets().zip(bytes.chunks_exact(row)) {
                let target = &mut memory[to_start + offset..][..row];
                if skip_0 {
                    for (target, &byte) in target.iter_mut().zip(bytes).filter(|(_, byte)| **byte != 0) {
                        *target = byte;
                        cost += 1;
                    }
                } else {
                    target.copy_from_slice(bytes);
                    cost += row as u64;
                }
            }
        }
        Ok(cost)
    }

    /// Video RAM, for tools and tests.
    pub fn video(&self) -> &[u8] {
        &self.video
    }

    /// Audio RAM, for tools and tests.
    pub fn audio(&self) -> &[u8] {
        &self.audio
    }

    /// Save RAM: 8,192 bytes.
    pub fn save(&self) -> &[u8] {
        &self.save
    }

    /// Fill save RAM before the game starts.
    ///
    /// # Panics
    /// If there are not exactly 8,192 bytes.
    pub fn load_save(&mut self, bytes: &[u8]) {
        self.save.copy_from_slice(bytes);
    }

    /// Whether a copy has written to save RAM since this was last called.
    pub fn take_save_changed(&mut self) -> bool {
        core::mem::take(&mut self.save_changed)
    }
}
