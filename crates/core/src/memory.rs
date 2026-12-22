//! The CPU's 64 KB address space.
//!
//! Every access is checked before anything changes, so an instruction that
//! stops the machine leaves no trace.

use crate::machine::Machine;
use crate::random::Random;
use crate::sound::Register;
use crate::stop::Stop;

pub const RAM_START: u16 = 0x8000;
/// First address of the sprite table. Code cannot run from here on.
pub const SPRITES: u16 = 0xF000;
pub const PALETTE: u16 = 0xF800;
/// Bytes of save RAM.
pub const SAVE_SIZE: usize = 0x2000;
/// First register. Work RAM, the sprite table and the palette are below it.
pub const REGISTERS: u16 = 0xFC00;

const LAYERS: u16 = 0xFC00;
const LINE: u16 = 0xFC40;
const PORT1: u16 = 0xFD00;
const LINE_TARGET: u16 = 0xFC41;
const FRAME: u16 = 0xFC42;
const FRAME_HI: u16 = 0xFC43;
const INT_ENABLE: u16 = 0xFC80;
const COPY: u16 = 0xFC82;
const COPY_HI: u16 = 0xFC83;
const RANDOM: u16 = 0xFC84;
const SEED: u16 = 0xFC86;
const SEED_HI: u16 = 0xFC87;
const LOG: u16 = 0xFC88;
const ROM_BANK: u16 = 0xFC89;

/// `SEED` and `COPY` must be written whole.
fn check_not_half(address: u16) -> Result<(), Stop> {
    match address {
        SEED | SEED_HI => Err(Stop::NeedsWord(SEED)),
        COPY | COPY_HI => Err(Stop::NeedsWord(COPY)),
        _ => Ok(()),
    }
}

/// The position of a layer register among all of them, if there is one at this address.
fn layer_register(address: u16) -> Option<usize> {
    let at = usize::from(address.wrapping_sub(LAYERS));
    (at < 0x40 && at % 16 < 10).then_some(at)
}

/// The port and position of a controller register, if there is one at this address.
fn port_register(address: u16) -> Option<(usize, usize)> {
    let at = usize::from(address.wrapping_sub(PORT1));
    (at < 0x40 && at % 16 < 15).then_some((at / 16, at % 16))
}

impl Machine {
    #[inline]
    pub(crate) fn load8(&mut self, address: u16) -> Result<u8, Stop> {
        // Most loads are from RAM, so they skip the checks for registers.
        if (RAM_START..REGISTERS).contains(&address) {
            return Ok(self.ram[usize::from(address - RAM_START)]);
        }
        self.check_load(address)?;
        Ok(self.load_checked(address))
    }

    pub(crate) fn load16(&mut self, address: u16) -> Result<u16, Stop> {
        let next = address.checked_add(1).ok_or(Stop::AddressTooLarge)?;
        self.check_load(address)?;
        self.check_load(next)?;
        Ok(u16::from_le_bytes([self.load_checked(address), self.load_checked(next)]))
    }

    #[inline]
    pub(crate) fn store8(&mut self, address: u16, value: u8) -> Result<(), Stop> {
        if (RAM_START..REGISTERS).contains(&address) {
            self.ram[usize::from(address - RAM_START)] = value;
            return Ok(());
        }
        check_not_half(address)?;
        self.check_store(address, value)?;
        self.store_checked(address, value);
        Ok(())
    }

    pub(crate) fn store16(&mut self, address: u16, value: u16) -> Result<(), Stop> {
        match address {
            SEED => {
                self.random = Random::new(value);
                return Ok(());
            }
            COPY => {
                self.halt = self.copy(value)?;
                return Ok(());
            }
            _ => {}
        }
        let next = address.checked_add(1).ok_or(Stop::AddressTooLarge)?;
        check_not_half(address)?;
        check_not_half(next)?;
        let [low, high] = value.to_le_bytes();
        self.check_store(address, low)?;
        self.check_store(next, high)?;
        self.store_checked(address, low);
        self.store_checked(next, high);
        Ok(())
    }

    /// The byte at an address below the registers. Has no side effects.
    pub fn peek(&self, address: u16) -> Option<u8> {
        match address {
            0..0x4000 => Some(self.cart.bank(0)[usize::from(address)]),
            0x4000..RAM_START => Some(self.cart.bank(self.cpu.bank)[usize::from(address - 0x4000)]),
            RAM_START..REGISTERS => Some(self.ram[usize::from(address - RAM_START)]),
            REGISTERS.. => None,
        }
    }

    /// Set a byte of work RAM, the sprite table or the palette, for tools and tests.
    ///
    /// # Panics
    /// If the address is not in one of those.
    pub fn poke(&mut self, address: u16, value: u8) {
        assert!((RAM_START..REGISTERS).contains(&address), "${address:04X} is not RAM");
        self.ram[usize::from(address - RAM_START)] = value;
    }

    fn check_load(&self, address: u16) -> Result<(), Stop> {
        match address {
            0..REGISTERS => Ok(()),
            LINE | LINE_TARGET | FRAME | FRAME_HI | INT_ENABLE | RANDOM | ROM_BANK => Ok(()),
            _ if layer_register(address).is_some() || port_register(address).is_some() => Ok(()),
            _ if Register::at(address).is_some() => Ok(()),
            SEED | SEED_HI | COPY | COPY_HI | LOG => Err(Stop::WriteOnly(address)),
            _ => Err(Stop::Unmapped(address)),
        }
    }

    fn load_checked(&mut self, address: u16) -> u8 {
        match address {
            LINE => self.line(),
            LINE_TARGET => self.line_target,
            FRAME => self.frame() as u8,
            FRAME_HI => (self.frame() >> 8) as u8,
            INT_ENABLE => self.int_enable,
            RANDOM => self.random.next(),
            ROM_BANK => self.cpu.bank,
            _ => {
                if let Some(at) = layer_register(address) {
                    self.video_unit.layers[at]
                } else if let Some((port, at)) = port_register(address) {
                    self.ports[port].registers[at]
                } else if let Some(register) = Register::at(address) {
                    self.sound.load(register)
                } else {
                    self.peek(address).expect("checked")
                }
            }
        }
    }

    fn check_store(&self, address: u16, value: u8) -> Result<(), Stop> {
        if let Some(at) = layer_register(address) {
            let listed = match at % 16 {
                0 => value <= 2,                     // MODE
                8 | 9 => (1..=128).contains(&value), // WIDTH and HEIGHT
                _ => true,
            };
            return if listed { Ok(()) } else { Err(Stop::BadValue { address, value }) };
        }
        if let Some(register) = Register::at(address) {
            return self.sound.check_store(register, address, value);
        }
        let limit = match address {
            0..RAM_START => return Err(Stop::WriteToRom(address)),
            RAM_START..REGISTERS | LOG => 255,
            LINE_TARGET => 159,
            INT_ENABLE => 3,
            LINE | FRAME | FRAME_HI | RANDOM | ROM_BANK => return Err(Stop::ReadOnly(address)),
            _ if port_register(address).is_some() => return Err(Stop::ReadOnly(address)),
            _ => return Err(Stop::Unmapped(address)),
        };
        if value <= limit { Ok(()) } else { Err(Stop::BadValue { address, value }) }
    }

    fn store_checked(&mut self, address: u16, value: u8) {
        match address {
            LINE_TARGET => self.line_target = value,
            INT_ENABLE => {
                self.int_enable = value;
                self.pending &= value; // turning an interrupt off drops it if it is waiting
            }
            LOG => self.log.push(value),
            _ => {
                if let Some(at) = layer_register(address) {
                    self.video_unit.layers[at] = value;
                } else if let Some(register) = Register::at(address) {
                    self.sound.store(register, value);
                } else {
                    self.poke(address, value);
                }
            }
        }
    }
}
