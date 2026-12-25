//! The CPU's address space. The addresses named here are Game Slime 2's. Those of the tables and the
//! registers are the same on every machine.
//!
//! Every access is checked before anything changes, so an instruction that
//! stops the machine leaves no trace.

use crate::input;
use crate::isa::{self, LONGEST};
use crate::machine::Machine;
use crate::model::{Model, Two};
use crate::random::Random;
use crate::sound::Sound;
use crate::stop::Stop;
use crate::video::Video;

/// Work RAM.
pub const RAM: u32 = Two::RAM.start;
pub const RAM_END: u32 = Two::RAM.end;
/// Video RAM.
pub const VIDEO: u32 = Two::VIDEO.start;
pub const VIDEO_END: u32 = Two::VIDEO.end;
/// Save RAM.
pub const SAVE: u32 = 0xC0_0000;
pub const SAVE_END: u32 = SAVE + SAVE_SIZE as u32;
/// Bytes of save RAM.
pub const SAVE_SIZE: usize = Two::SAVE_SIZE;
/// The sprite table, with the palettes right after it.
pub const SPRITES: u32 = 0xD0_0000;
pub const TABLES: u32 = SPRITES;
pub const TABLES_END: u32 = 0xD0_6000;
pub const PALETTES: u32 = 0xD0_4000;
/// The registers of the hardware. Each is one word.
pub const REGISTERS: u32 = 0xFF_0000;
/// One more than the address of the last register.
const REGISTERS_END: u32 = 0x100_0000;
/// One more than the largest address.
pub const ADDRESSES: u32 = Two::ADDRESSES;

const LINE: u32 = 0xFF_0000;
const LINE_TARGET: u32 = 0xFF_0002;
const FRAME: u32 = 0xFF_0004;
const INT_ENABLE: u32 = 0xFF_0006;
const RANDOM: u32 = 0xFF_0008;
const SEED: u32 = 0xFF_000A;
const LOG: u32 = 0xFF_000C;
pub(crate) const BACKDROP: u32 = 0xFF_000E;
/// Two words, which only work together.
const COPY: u32 = 0xFF_0010;
const COPY_HIGH: u32 = 0xFF_0012;
const SPRITES_LOST: u32 = 0xFF_0014;
/// Two words, which only work together.
const SCENE: u32 = 0xFF_0018;
const SCENE_HIGH: u32 = 0xFF_001A;
const SCENE_BUSY: u32 = 0xFF_001C;
const SCENE_TIME: u32 = 0xFF_001E;
/// The registers of layer 0. The other layers follow.
pub(crate) const LAYERS: u32 = 0xFF_0100;

impl<M: Model> Machine<M> {
    /// Memory from an address to the end of its region, unless it is a register or nothing.
    #[inline(always)]
    fn memory(&self, address: u32) -> Option<&[u8]> {
        let at = |start: u32| (address - start) as usize;
        if M::ROM.contains(&address) {
            return self.cart.rom.get(at(M::ROM.start)..);
        }
        if M::RAM.contains(&address) {
            return self.ram.get(at(M::RAM.start)..);
        }
        if M::VIDEO.contains(&address) {
            return self.video.get(at(M::VIDEO.start)..);
        }
        match address {
            SAVE..SAVE_END => self.save.get(at(SAVE)..),
            TABLES..TABLES_END => self.tables.get(at(TABLES)..),
            _ => None,
        }
    }

    /// Memory that can hold programs and what they point the hardware to, which is ROM and work RAM,
    /// from an address to the end of its region.
    #[inline(always)]
    pub(crate) fn program_memory(&self, address: u32) -> Option<&[u8]> {
        if M::ROM.contains(&address) || M::RAM.contains(&address) { self.memory(address) } else { None }
    }

    /// Bytes to write. `None` if they are not all in one kind of RAM.
    #[inline(always)]
    fn memory_mut<const COUNT: usize>(&mut self, address: u32) -> Option<&mut [u8; COUNT]> {
        let at = |start: u32| (address - start) as usize;
        if M::RAM.contains(&address) {
            return self.ram.get_mut(at(M::RAM.start)..)?.first_chunk_mut();
        }
        if M::VIDEO.contains(&address) {
            let bytes = self.video.get_mut(at(M::VIDEO.start)..)?.first_chunk_mut()?;
            if let Some(sharp) = &mut self.sharp {
                sharp.forget(at(M::VIDEO.start)..at(M::VIDEO.start) + COUNT);
            }
            return Some(bytes);
        }
        match address {
            SAVE..SAVE_END => {
                let bytes = self.save.get_mut(at(SAVE)..)?.first_chunk_mut()?;
                self.save_changed = true;
                Some(bytes)
            }
            TABLES..TABLES_END => {
                self.sprites.changed |= address < PALETTES;
                self.tables.get_mut(at(TABLES)..)?.first_chunk_mut()
            }
            _ => None,
        }
    }

    /// The same, for the copier and the video hardware.
    pub(crate) fn bytes(&self, address: u32) -> Option<&[u8]> {
        self.memory(address)
    }

    /// Whether an address is in some kind of RAM.
    pub(crate) fn is_ram(&self, address: u32) -> bool {
        !M::ROM.contains(&address) && self.memory(address).is_some()
    }

    /// RAM of any kind from an address to the end of its region, to write to.
    pub(crate) fn bytes_mut(&mut self, address: u32) -> Option<&mut [u8]> {
        let at = |start: u32| (address - start) as usize;
        if M::RAM.contains(&address) {
            return self.ram.get_mut(at(M::RAM.start)..);
        }
        if M::VIDEO.contains(&address) {
            return self.video.get_mut(at(M::VIDEO.start)..);
        }
        match address {
            SAVE..SAVE_END => {
                self.save_changed = true;
                self.save.get_mut(at(SAVE)..)
            }
            TABLES..TABLES_END => {
                self.sprites.changed |= address < PALETTES;
                self.tables.get_mut(at(TABLES)..)
            }
            _ => None,
        }
    }

    /// The bytes at an address that holds code. Those past an instruction's end may be anything.
    #[inline(always)]
    pub(crate) fn code(&self, address: u32) -> Result<[u8; LONGEST], Stop> {
        let bytes = self.program_memory(address);
        match bytes.and_then(|bytes| bytes.first_chunk()) {
            Some(bytes) => Ok(*bytes),
            None => last_code(address, bytes.unwrap_or(&[])),
        }
    }

    /// Whether an address is in the ROM that is there.
    #[inline]
    fn is_rom(&self, address: u32) -> bool {
        M::ROM.contains(&address) && ((address - M::ROM.start) as usize) < self.cart.rom.len()
    }

    /// Whether code can start at an address.
    #[inline]
    pub(crate) fn holds_code(&self, address: u32) -> bool {
        self.is_rom(address) || M::RAM.contains(&address) && ((address - M::RAM.start) as usize) < self.ram.len()
    }

    #[inline]
    pub(crate) fn load8(&self, address: u32) -> Result<u8, Stop> {
        match self.memory(address).and_then(|bytes| bytes.first()) {
            Some(byte) => Ok(*byte),
            None if is_register(address) => Err(Stop::ByteOfRegister(address)),
            None => Err(Stop::Unmapped(address)),
        }
    }

    #[inline]
    pub(crate) fn load16(&mut self, address: u32) -> Result<u16, Stop> {
        check_even(address)?;
        if let Some(bytes) = self.memory(address).and_then(|bytes| bytes.first_chunk()) {
            return Ok(u16::from_le_bytes(*bytes));
        }
        self.check_load(address)?;
        Ok(self.load_register(address))
    }

    #[inline]
    pub(crate) fn load32(&mut self, address: u32) -> Result<u32, Stop> {
        check_even(address)?;
        if let Some(bytes) = self.memory(address).and_then(|bytes| bytes.first_chunk()) {
            return Ok(u32::from_le_bytes(*bytes));
        }
        let next = second_word::<M>(address)?;
        // No region touches another, so either both words are registers or this stops.
        if self.memory(address).is_some_and(|bytes| !bytes.is_empty()) {
            return Err(Stop::Unmapped(next));
        }
        self.check_load(address)?;
        self.check_load(next)?;
        let low = self.load_register(address);
        Ok(u32::from(low) | u32::from(self.load_register(next)) << 16)
    }

    #[inline]
    pub(crate) fn store8(&mut self, address: u32, value: u8) -> Result<(), Stop> {
        match self.memory_mut(address) {
            Some(bytes) => *bytes = [value],
            None if is_register(address) => return Err(Stop::ByteOfRegister(address)),
            None => return Err(self.cannot_write(address)),
        }
        Ok(())
    }

    #[inline]
    pub(crate) fn store16(&mut self, address: u32, value: u16) -> Result<(), Stop> {
        check_even(address)?;
        if let Some(bytes) = self.memory_mut(address) {
            *bytes = value.to_le_bytes();
            return Ok(());
        }
        self.check_store(address, value)?;
        self.store_register(address, value);
        Ok(())
    }

    #[inline]
    pub(crate) fn store32(&mut self, address: u32, value: u32) -> Result<(), Stop> {
        check_even(address)?;
        if let Some(bytes) = self.memory_mut(address) {
            *bytes = value.to_le_bytes();
            return Ok(());
        }
        if address == COPY {
            return self.copy(value);
        }
        if address == SCENE {
            return self.start_scene(value);
        }
        if let Some(result) = M::store_long(self, address, value) {
            return result;
        }
        let next = second_word::<M>(address)?;
        // In the last word of a kind of RAM, only the second half has nowhere to go.
        if !M::ROM.contains(&address) && self.peek(address).is_some() {
            return Err(Stop::Unmapped(next));
        }
        let (low, high) = (value as u16, (value >> 16) as u16);
        self.check_store(address, low)?;
        self.check_store(next, high)?;
        self.store_register(address, low);
        self.store_register(next, high);
        Ok(())
    }

    #[cold]
    fn cannot_write(&self, address: u32) -> Stop {
        if self.is_rom(address) { Stop::WriteToRom(address) } else { Stop::Unmapped(address) }
    }

    /// The byte at an address below the registers. Has no side effects.
    pub fn peek(&self, address: u32) -> Option<u8> {
        self.memory(address)?.first().copied()
    }

    /// Set a byte of RAM, for tools and tests.
    ///
    /// # Panics
    /// If the address is not in RAM of any kind.
    pub fn poke(&mut self, address: u32, value: u8) {
        let changed = self.save_changed;
        *self.memory_mut(address).unwrap_or_else(|| panic!("${address:06X} is not RAM")) = [value];
        self.save_changed = changed;
    }

    fn check_load(&self, address: u32) -> Result<(), Stop> {
        match address {
            LINE | LINE_TARGET | FRAME | INT_ENABLE | RANDOM | SPRITES_LOST | SCENE_BUSY | SCENE_TIME => Ok(()),
            _ if Video::has_register(address) || input::has_register(address) || Sound::has_register(address) => Ok(()),
            SEED | LOG | COPY | COPY_HIGH | SCENE | SCENE_HIGH => Err(Stop::WriteOnly(address)),
            _ => M::check_load(self, address).unwrap_or(Err(Stop::Unmapped(address))),
        }
    }

    fn load_register(&mut self, address: u32) -> u16 {
        match address {
            LINE => self.line(),
            LINE_TARGET => self.line_target,
            FRAME => self.frame(),
            INT_ENABLE => self.int_enable,
            RANDOM => self.random.next(),
            SPRITES_LOST => self.sprites.lost_count,
            SCENE_BUSY => self.scene.is_busy().into(),
            SCENE_TIME => self.scene.time,
            _ if Video::has_register(address) => self.video_unit.load(address),
            _ if input::has_register(address) => self.load_port(address),
            _ if Sound::has_register(address) => self.sound.load(address),
            _ => M::load(self, address),
        }
    }

    fn check_store(&self, address: u32, value: u16) -> Result<(), Stop> {
        let limit = match address {
            LINE_TARGET => M::LINES as u16 - 1,
            INT_ENABLE => M::INTERRUPTS,
            SEED => 0xFFFF,
            LOG => 0xFF,
            LINE | FRAME | RANDOM | SPRITES_LOST | SCENE_BUSY | SCENE_TIME => return Err(Stop::ReadOnly(address)),
            COPY | COPY_HIGH => return Err(Stop::HalfOf("COPY")),
            SCENE | SCENE_HIGH => return Err(Stop::HalfOf("SCENE")),
            _ => {
                if input::has_register(address) {
                    return Err(Stop::ReadOnly(address));
                }
                if Sound::has_register(address) {
                    return self.check_sound(address, value);
                }
                if let Some(result) = M::check_store(self, address, value) {
                    return result;
                }
                return match Video::accepts::<M>(address, value) {
                    Some(true) => Ok(()),
                    Some(false) => Err(Stop::BadValue { address, value }),
                    None => Err(self.cannot_write(address)),
                };
            }
        };
        if value <= limit { Ok(()) } else { Err(Stop::BadValue { address, value }) }
    }

    fn store_register(&mut self, address: u32, value: u16) {
        match address {
            LINE_TARGET => self.line_target = value,
            INT_ENABLE => {
                self.int_enable = value;
                self.pending &= value; // turning an interrupt off drops it if it is waiting
            }
            SEED => self.random = Random::new(value),
            LOG => self.log.push(value as u8),
            _ if Video::has_register(address) => self.video_unit.store(address, value),
            _ if Sound::has_register(address) => self.store_sound(address, value),
            _ => M::store(self, address, value),
        }
    }
}

#[inline]
fn check_even(address: u32) -> Result<(), Stop> {
    if address & 1 == 0 { Ok(()) } else { Err(Stop::OddAddress(address)) }
}

/// The address of a pair's second word.
#[inline]
fn second_word<M: Model>(address: u32) -> Result<u32, Stop> {
    let next = address + 2;
    if next < M::ADDRESSES { Ok(next) } else { Err(M::not_an_address(next.into())) }
}

fn is_register(address: u32) -> bool {
    (REGISTERS..REGISTERS_END).contains(&address)
}

/// The rare case where a part of memory ends within the longest instruction.
#[cold]
fn last_code(address: u32, bytes: &[u8]) -> Result<[u8; LONGEST], Stop> {
    let mut padded = [0; LONGEST];
    padded[..bytes.len()].copy_from_slice(bytes);
    // Only the bytes that the instruction really has must be there.
    let size = isa::lookup(padded[0]).map_or(2, isa::Op::size);
    if bytes.len() >= size.into() { Ok(padded) } else { Err(Stop::RanOutsideCode(address + bytes.len() as u32)) }
}
