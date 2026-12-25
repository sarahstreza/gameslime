//! The copier: moves blocks and rectangles between memories.
//!
//! Everything about a copy is checked before the first byte is written.

use crate::machine::Machine;
use crate::model::Model;
use crate::stop::Stop;
use alloc::vec::Vec;

const RECORD_SIZE: usize = 20;

pub(crate) const COPY: u16 = 0;
pub(crate) const SKIP_0: u16 = 1;
pub(crate) const SKIP_CLEAR: u16 = 2;
const FILL: u16 = 3;

/// What is wrong with a copy.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum CopyError {
    /// The record is not at an even address, wholly in ROM or work RAM.
    Record(u32),
    Mode(u16),
    NoRows,
    /// The rows would be written on top of each other.
    RowsOverlap,
    /// Colors are 2 bytes, at even addresses.
    OddColors,
    /// The bytes from the first to the last are not all in one memory.
    Range {
        action: &'static str,
        first: u64,
        last: u64,
    },
}

/// Rows of bytes.
#[derive(Clone, Copy)]
pub(crate) struct Area {
    pub first: u32,
    pub row: u32,
    pub rows: u16,
    pub stride: u16,
}

impl Area {
    /// Bytes from the first to the last, for an area with at least one.
    fn size(self) -> u64 {
        (u64::from(self.rows) - 1) * u64::from(self.stride) + u64::from(self.row)
    }

    /// The offset of each row from the first byte.
    pub fn offsets(self) -> impl Iterator<Item = usize> {
        (0..usize::from(self.rows)).map(move |row| row * usize::from(self.stride))
    }

    fn out_of_range(self, action: &'static str) -> Stop {
        let first = u64::from(self.first);
        Stop::Copy(CopyError::Range { action, first, last: first + self.size() - 1 })
    }
}

impl<M: Model> Machine<M> {
    /// Carry out the copy described by the record at an address. The CPU then halts for its cost.
    pub(crate) fn copy(&mut self, address: u32) -> Result<(), Stop> {
        let bad = |error| Err(Stop::Copy(error));
        let record = if address.is_multiple_of(2) { self.program_memory(address) } else { None };
        let Some(record) = record.and_then(|bytes| bytes.first_chunk::<RECORD_SIZE>()) else {
            return bad(CopyError::Record(address));
        };
        let word = |at: usize| u16::from_le_bytes([record[at], record[at + 1]]);
        let long = |at: usize| u32::from(word(at)) | u32::from(word(at + 2)) << 16;
        let (mode, rows, from, to, count) = (word(0), word(2), long(4), long(8), long(12));
        let (from_stride, to_stride) = (word(16), word(18));

        if mode > FILL {
            return bad(CopyError::Mode(mode));
        }
        if rows == 0 {
            return bad(CopyError::NoRows);
        }
        if rows > 1 && u32::from(to_stride) < count {
            return bad(CopyError::RowsOverlap);
        }
        let strides = if rows > 1 { from_stride | to_stride } else { 0 };
        if mode == SKIP_CLEAR && (from | to | count | u32::from(strides)) % 2 != 0 {
            return bad(CopyError::OddColors);
        }
        let mut cost = RECORD_SIZE as u64 / 2;
        if count == 0 {
            self.halt = cost;
            return Ok(());
        }

        let from_area = Area { first: from, row: count, rows, stride: from_stride };
        let to_area = Area { first: to, row: count, rows, stride: to_stride };
        // Writable memory is known to be there before anything large is read.
        let fits = self.bytes(to).is_some_and(|bytes| bytes.len() as u64 >= to_area.size());
        if !fits || !self.is_ram(to) {
            return Err(to_area.out_of_range("write"));
        }

        // Read everything before writing anything, so that overlapping is safe.
        let row = count as usize;
        let row_cost = u64::from(count.div_ceil(2));
        let mut read = Vec::new();
        if mode != FILL {
            let source = self.bytes(from).and_then(|bytes| bytes.get(..usize::try_from(from_area.size()).ok()?));
            let Some(source) = source else { return Err(from_area.out_of_range("read")) };
            read.reserve_exact(row * usize::from(rows));
            for offset in from_area.offsets() {
                read.extend_from_slice(&source[offset..][..row]);
            }
            cost += row_cost * u64::from(rows);
        }
        self.halt = cost + row_cost * u64::from(rows);
        self.copy_sharp(mode, &read, &from_area, &to_area);
        let target = self.bytes_mut(to).expect("checked above");
        for (index, offset) in to_area.offsets().enumerate() {
            let target = &mut target[offset..][..row];
            if mode == FILL {
                for (byte, value) in target.iter_mut().zip(from.to_le_bytes().into_iter().cycle()) {
                    *byte = value;
                }
                continue;
            }
            let read = &read[index * row..][..row];
            match mode {
                SKIP_0 => {
                    for (target, &byte) in target.iter_mut().zip(read) {
                        *target = if byte == 0 { *target } else { byte };
                    }
                }
                SKIP_CLEAR => {
                    for (target, color) in target.as_chunks_mut::<2>().0.iter_mut().zip(read.as_chunks::<2>().0) {
                        *target = if color[1] < 0x80 { *target } else { *color };
                    }
                }
                _ => target.copy_from_slice(read),
            }
        }
        Ok(())
    }
}
