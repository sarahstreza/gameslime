//! How both consoles write save states.
//!
//! A state made on one computer has to work on any other, so it never holds memory as the compiler
//! lays it out. Every value is written on its own, lowest byte first, with a size that is the same
//! everywhere: there is no way to write a `usize`. What a state holds is then the same to the last
//! byte on x86, ARM and WASM.
//!
//! A state can also be damaged, or come from another cartridge or another version. Reading one
//! gives an error then. A console reads and checks all of a state before it changes anything.
//!
//! A state starts with a header:
//!
//! | Offset | Size | Contents |
//! |---|---|---|
//! | 0 | 8 | `SLSTATE` and a 0 |
//! | 8 | 2 | The console: 1 for Game Slime, 2 for Game Slime 2 |
//! | 10 | 2 | The version of that console's layout |
//! | 12 | 8 | The [`checksum`] of the cartridge |

#![no_std]

use core::fmt;

const MAGIC: [u8; 8] = *b"SLSTATE\0";

/// Which layout a state has. A console refuses all but its own.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Layout {
    pub console: u16,
    /// Goes up with every change to what the console writes.
    pub version: u16,
}

/// Why there is no state to write, or why one cannot be used.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum StateError {
    /// A machine that has stopped cannot go on, so it has no state worth keeping.
    Stopped,
    /// Not every machine has states yet.
    Missing,
    /// There are fewer bytes than a state of this console has.
    Size {
        expected: usize,
        actual: usize,
    },
    NotAState,
    Console(u16),
    Version {
        expected: u16,
        actual: u16,
    },
    Cartridge,
    /// Something that this console never writes.
    Damaged(&'static str),
}

pub type Result<T> = core::result::Result<T, StateError>;

/// A number that tells cartridges apart. Not a defense against someone who wants two to match.
pub fn checksum(rom: &[u8]) -> u64 {
    // 64-bit FNV-1a, but 4 bytes at a time, with a shift so that high bits reach the low ones.
    let (words, rest) = rom.as_chunks::<4>();
    let words = words.iter().map(|word| u32::from_le_bytes(*word));
    let mix = |hash: u64, value: u32| {
        let hash = (hash ^ u64::from(value)).wrapping_mul(0x100_0000_01B3);
        hash ^ hash >> 32
    };
    words.chain(rest.iter().map(|byte| u32::from(*byte))).fold(0xCBF2_9CE4_8422_2325 ^ rom.len() as u64, mix)
}

/// Something with the same bytes on every platform.
pub trait Value: Sized {
    fn write(&self, to: &mut Writer);
    fn read(from: &mut Reader) -> Result<Self>;
}

macro_rules! numbers {
    ($($number:ty)*) => {$(
        impl Value for $number {
            #[inline]
            fn write(&self, to: &mut Writer) {
                to.bytes(&self.to_le_bytes());
            }

            #[inline]
            fn read(from: &mut Reader) -> Result<Self> {
                from.array().map(<$number>::from_le_bytes)
            }
        }
    )*};
}

// Not usize: its size depends on the platform.
numbers!(u8 u16 u32 u64 i16);

impl Value for bool {
    fn write(&self, to: &mut Writer) {
        to.value(&u8::from(*self));
    }

    fn read(from: &mut Reader) -> Result<bool> {
        let byte: u8 = from.value()?;
        check(byte <= 1, "a flag")?;
        Ok(byte == 1)
    }
}

impl<T: Value + Copy + Default, const COUNT: usize> Value for [T; COUNT] {
    fn write(&self, to: &mut Writer) {
        self.iter().for_each(|value| to.value(value));
    }

    fn read(from: &mut Reader) -> Result<Self> {
        let mut values = [T::default(); COUNT];
        for value in &mut values {
            *value = from.value()?;
        }
        Ok(values)
    }
}

/// Check something that a state says. `what` is the part of the console that it belongs to.
pub fn check(good: bool, what: &'static str) -> Result<()> {
    if good { Ok(()) } else { Err(StateError::Damaged(what)) }
}

/// Writes a state, or only counts how large it will be.
pub struct Writer<'a> {
    /// `None` to count.
    to: Option<&'a mut [u8]>,
    size: usize,
}

impl<'a> Writer<'a> {
    /// The size that `write` gives a state.
    pub fn count(write: impl FnOnce(&mut Writer)) -> usize {
        let mut counter = Writer { to: None, size: 0 };
        counter.header(Layout { console: 0, version: 0 }, 0);
        write(&mut counter);
        counter.size
    }

    /// Start a state with its header.
    ///
    /// # Panics
    /// This and what follows panic if `to` is too small.
    pub fn new(to: &'a mut [u8], layout: Layout, cartridge: u64) -> Writer<'a> {
        let mut writer = Writer { to: Some(to), size: 0 };
        writer.header(layout, cartridge);
        writer
    }

    fn header(&mut self, layout: Layout, cartridge: u64) {
        self.bytes(&MAGIC);
        self.value(&layout.console);
        self.value(&layout.version);
        self.value(&cartridge);
    }

    #[inline]
    pub fn value(&mut self, value: &impl Value) {
        value.write(self);
    }

    #[inline]
    pub fn bytes(&mut self, bytes: &[u8]) {
        self.space(bytes.len(), |space| space.copy_from_slice(bytes));
    }

    /// Fill the next `size` bytes, which may hold anything before.
    #[inline]
    pub fn space(&mut self, size: usize, fill: impl FnOnce(&mut [u8])) {
        if let Some(to) = &mut self.to {
            fill(&mut to[self.size..][..size]);
        }
        self.size += size;
    }

    /// Clear what is left after the state, so that nothing depends on what was there.
    pub fn finish(self) {
        if let Some(to) = self.to {
            to[self.size..].fill(0);
        }
    }
}

/// Reads a state.
pub struct Reader<'a> {
    from: &'a [u8],
}

impl<'a> Reader<'a> {
    /// Check that a state is for this console and cartridge. `size` is what it has to be. More
    /// bytes than that are fine, because some programs round sizes up.
    pub fn new(from: &'a [u8], size: usize, layout: Layout, cartridge: u64) -> Result<Reader<'a>> {
        let mut reader = Reader { from };
        // What it is comes first: a state for something else is likely to have another size too.
        if reader.array::<8>().ok() != Some(MAGIC) {
            return Err(StateError::NotAState);
        }
        let (console, version) = (reader.value()?, reader.value()?);
        if console != layout.console {
            return Err(StateError::Console(console));
        }
        if version != layout.version {
            return Err(StateError::Version { expected: layout.version, actual: version });
        }
        if reader.value::<u64>()? != cartridge {
            return Err(StateError::Cartridge);
        }
        if from.len() < size {
            return Err(StateError::Size { expected: size, actual: from.len() });
        }
        Ok(reader)
    }

    pub fn value<T: Value>(&mut self) -> Result<T> {
        T::read(self)
    }

    /// The next `size` bytes.
    pub fn bytes(&mut self, size: usize) -> Result<&'a [u8]> {
        let missing = StateError::Size { expected: size, actual: self.from.len() };
        self.from.split_off(..size).ok_or(missing)
    }

    fn array<const COUNT: usize>(&mut self) -> Result<[u8; COUNT]> {
        Ok(*self.bytes(COUNT)?.first_chunk().expect("it has this size"))
    }
}

impl fmt::Display for StateError {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            StateError::Missing => write!(f, "this machine has no save states"),
            StateError::Stopped => write!(f, "the game has stopped, so there is no state to save"),
            StateError::Size { expected, actual } => {
                write!(f, "the save state has {actual} bytes, not {expected}; part of the file is missing")
            }
            StateError::NotAState => write!(f, "this is not a Game Slime save state"),
            StateError::Console(1) => write!(f, "this save state is for Game Slime, a different console"),
            StateError::Console(2) => write!(f, "this save state is for Game Slime 2, a different console"),
            StateError::Console(console) => write!(f, "this save state is for a console with the number {console}"),
            StateError::Version { expected, actual } => {
                let which = if actual > expected { "a newer" } else { "an older" };
                write!(
                    f,
                    "this save state has format {actual}, from {which} version; expected {expected}. Use the same version everywhere"
                )
            }
            StateError::Cartridge => {
                write!(f, "this save state is for another cartridge, or for another build of this one")
            }
            StateError::Damaged(what) => write!(f, "the save state is damaged: {what} cannot be like that"),
        }
    }
}

#[cfg(test)]
mod tests {
    extern crate alloc;
    use super::*;
    use alloc::vec;

    const LAYOUT: Layout = Layout { console: 2, version: 3 };

    fn write(writer: &mut Writer) {
        writer.value(&0x1234u16);
        writer.value(&-2i16);
        writer.value(&[true, false]);
        writer.space(3, |space| space.fill(7));
        writer.value(&0x89AB_CDEFu32);
    }

    #[test]
    fn bytes_are_the_same_everywhere() {
        let size = Writer::count(write);
        let mut state = vec![0xEE; size + 2];
        let mut writer = Writer::new(&mut state, LAYOUT, 0x0102_0304_0506_0708);
        write(&mut writer);
        writer.finish();
        let expected = [
            &b"SLSTATE\0"[..],
            &[2, 0, 3, 0],
            &[8, 7, 6, 5, 4, 3, 2, 1],
            &[0x34, 0x12, 0xFE, 0xFF, 1, 0, 7, 7, 7, 0xEF, 0xCD, 0xAB, 0x89],
            &[0, 0],
        ];
        assert_eq!(state, expected.concat());

        let mut reader = Reader::new(&state, size, LAYOUT, 0x0102_0304_0506_0708).unwrap();
        assert_eq!(reader.value(), Ok(0x1234u16));
        assert_eq!(reader.value(), Ok(-2i16));
        assert_eq!(reader.value(), Ok([true, false]));
        assert_eq!(reader.value::<bool>(), Err(StateError::Damaged("a flag")));
        assert_eq!(reader.bytes(2), Ok(&[7, 7][..]));
        assert_eq!(reader.value(), Ok(0x89AB_CDEFu32));
        assert_eq!(reader.bytes(3), Err(StateError::Size { expected: 3, actual: 2 }));
    }

    #[test]
    fn states_for_something_else_are_refused() {
        let mut state = [0; 20];
        Writer::new(&mut state, LAYOUT, 5).finish();
        let read = |state: &[u8], size, layout, cartridge| Reader::new(state, size, layout, cartridge).err();
        assert_eq!(read(&state, 20, LAYOUT, 5), None);
        assert_eq!(read(&state, 19, LAYOUT, 5), None);
        assert_eq!(read(&state, 21, LAYOUT, 5), Some(StateError::Size { expected: 21, actual: 20 }));
        assert_eq!(read(&state, 20, LAYOUT, 6), Some(StateError::Cartridge));
        assert_eq!(read(&state, 20, Layout { console: 1, ..LAYOUT }, 5), Some(StateError::Console(2)));
        let version = StateError::Version { expected: 4, actual: 3 };
        assert_eq!(read(&state, 20, Layout { version: 4, ..LAYOUT }, 5), Some(version));
        assert_eq!(read(&state[1..], 19, LAYOUT, 5), Some(StateError::NotAState));
        assert_eq!(read(&[], 20, LAYOUT, 5), Some(StateError::NotAState));
        assert!(read(&state[..15], 20, LAYOUT, 5).is_some());
    }

    #[test]
    fn checksums() {
        let rom = [1, 2, 3, 4, 5, 6, 7, 8];
        let first = checksum(&rom);
        // Worked out once. If it changes, states from before cannot be loaded.
        assert_eq!(first, 0x7DC0_0572_3A46_083E);
        for at in 0..rom.len() {
            for bit in 0..8 {
                let mut other = rom;
                other[at] ^= 1 << bit;
                assert_ne!(checksum(&other), first);
            }
        }
        assert_ne!(checksum(&rom[..7]), first);
        assert_ne!(checksum(&[0; 4]), checksum(&[0; 8]));
    }
}
