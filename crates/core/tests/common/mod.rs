//! Builds small cartridges for tests.
#![allow(dead_code)] // each test file uses a different part

use slime_core::{Cart, Machine};

/// Where test code starts: the first address after the header.
pub const START: u16 = 0x0040;
/// Handlers for the cartridges that `machine` builds.
pub const VBLANK: u16 = 0x1000;
pub const LINE: u16 = 0x2000;
/// First address after the variables, so the stack has 16 bytes.
pub const STACK_LIMIT: u16 = 0xEFF0;

pub fn word(value: u16) -> [u8; 2] {
    value.to_le_bytes()
}

/// A valid ROM with `code` at `START` and every bank filled with `brk`.
pub fn rom(code: &[u8]) -> Vec<u8> {
    const BANKS: usize = 4;
    let mut rom = vec![0x02; BANKS * 0x4000];
    rom[..0x40].fill(0);
    rom[0x00..0x02].copy_from_slice(&word(START));
    rom[0x02..0x04].copy_from_slice(&word(VBLANK));
    rom[0x04..0x06].copy_from_slice(&word(LINE));
    rom[0x06..0x08].copy_from_slice(&word(STACK_LIMIT));
    rom[0x08..0x0C].copy_from_slice(b"SLIM");
    rom[0x0C] = 1;
    rom[0x0D] = BANKS as u8 - 1;
    rom[0x18..0x1C].copy_from_slice(b"test");
    rom[0x20..0x24].copy_from_slice(b"Test");
    put(&mut rom, 0, START, code);
    rom
}

/// Write code into a bank, at the address where it will be seen.
pub fn put(rom: &mut [u8], bank: usize, address: u16, code: &[u8]) {
    let offset = bank * 0x4000 + usize::from(address % 0x4000);
    rom[offset..offset + code.len()].copy_from_slice(code);
}

pub fn boot(rom: Vec<u8>) -> Machine {
    Machine::new(Cart::load(rom).expect("a valid cartridge"))
}

pub fn machine(code: &[u8]) -> Machine {
    boot(rom(code))
}

pub fn set_w(m: &mut Machine, pair: usize, value: u16) {
    m.cpu.r[pair * 2..pair * 2 + 2].copy_from_slice(&word(value));
}

pub fn w(m: &Machine, pair: usize) -> u16 {
    u16::from_le_bytes([m.cpu.r[pair * 2], m.cpu.r[pair * 2 + 1]])
}

pub fn poke(m: &mut Machine, address: u16, bytes: &[u8]) {
    for (address, &byte) in (address..).zip(bytes) {
        m.poke(address, byte);
    }
}
