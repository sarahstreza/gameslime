//! Builds small cartridges for tests.
#![allow(dead_code)] // each test file uses a different part

use slime_core2::alu::Flags;
use slime_core2::{Cart, Machine};

/// Where test code starts: the first address after the header.
pub const START: u32 = 0x80;
/// Handlers for the cartridges that `machine` builds.
pub const VBLANK: u32 = 0x1000;
pub const LINE: u32 = 0x2000;
/// First address after the variables, so the stack has 16 bytes.
pub const STACK_LIMIT: u32 = 0x87_FFF0;
/// The address of the empty stack.
pub const STACK: u32 = 0x88_0000;
pub const ROM_SIZE: usize = 0x4000;

/// A valid ROM with `code` at `START` and the rest filled with `brk`.
pub fn rom(code: &[u8]) -> Vec<u8> {
    let mut rom = [0x02, 0x00].repeat(ROM_SIZE / 2);
    rom[..START as usize].fill(0);
    for (at, value) in [(0x00, START), (0x04, VBLANK), (0x10, LINE), (0x14, STACK_LIMIT)] {
        put(&mut rom, at, &value.to_le_bytes());
    }
    put(&mut rom, 0x08, b"SLIM\x02");
    put(&mut rom, 0x0D, &(ROM_SIZE as u32).to_le_bytes()[..3]);
    put(&mut rom, 0x18, b"test");
    put(&mut rom, 0x20, b"Test");
    put(&mut rom, START, code);
    rom
}

pub fn put(rom: &mut [u8], address: u32, bytes: &[u8]) {
    rom[address as usize..][..bytes.len()].copy_from_slice(bytes);
}

pub fn boot(rom: Vec<u8>) -> Machine {
    Machine::new(Cart::load(rom).expect("a valid cartridge"))
}

/// A machine about to run `code`, with a different value in each register.
pub fn machine(code: &[u8]) -> Machine {
    let mut m = boot(rom(code));
    for (value, register) in (0xA0A0..).step_by(0x101).zip(&mut m.cpu.r) {
        *register = value;
    }
    m
}

pub fn set_p(m: &mut Machine, pair: usize, value: u32) {
    (m.cpu.r[pair * 2], m.cpu.r[pair * 2 + 1]) = (value as u16, (value >> 16) as u16);
}

pub fn set_f(m: &mut Machine, pair: usize, value: f32) {
    set_p(m, pair, value.to_bits());
}

pub fn p(m: &Machine, pair: usize) -> u32 {
    u32::from(m.cpu.r[pair * 2]) | u32::from(m.cpu.r[pair * 2 + 1]) << 16
}

pub fn poke(m: &mut Machine, address: u32, bytes: &[u8]) {
    for (address, &byte) in (address..).zip(bytes) {
        m.poke(address, byte);
    }
}

pub fn flags(set: &str) -> Flags {
    Flags { z: set.contains('Z'), c: set.contains('C'), n: set.contains('N'), v: set.contains('V') }
}

/// Every byte a program could see, apart from the registers of the hardware.
pub fn memory(m: &Machine) -> Vec<u8> {
    let ranges =
        [0x80_0000..0x80_1000, 0x87_F000..0x88_0000, 0x90_0000..0x90_1000, 0xC0_0000..0xC0_8000, 0xD0_0000..0xD0_6000];
    ranges.into_iter().flatten().map(|address| m.peek(address).unwrap()).collect()
}
