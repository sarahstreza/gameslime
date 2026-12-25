//! Builds small cartridges for tests.
#![allow(dead_code)] // each test file uses a different part

use slime_core2::alu::Flags;
use slime_core2::machine::{Progress, Sleep};
use slime_core2::{Cart, Machine, Painter, Report, Share};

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

/// Where helpers put code that they run.
const SCRATCH: u32 = 0x87_0000;

/// Run one instruction from work RAM, awake or not.
pub fn run(m: &mut Machine, code: &[u8]) -> Result<(), Report> {
    poke(m, SCRATCH, code);
    m.cpu.pc = SCRATCH;
    m.cpu.sleep = Sleep::Awake;
    m.step()
}

fn with_address(opcode: u8, registers: u8, address: u32) -> Vec<u8> {
    [&[opcode, registers][..], &address.to_le_bytes()].concat()
}

/// Write a word as a program would, with `stw [address], r0`.
pub fn try_set(m: &mut Machine, address: u32, value: u16) -> Result<(), Report> {
    m.cpu.r[0] = value;
    run(m, &with_address(0x15, 0x00, address))
}

pub fn set(m: &mut Machine, address: u32, value: u16) {
    try_set(m, address, value).unwrap_or_else(|report| panic!("{report}"));
}

/// Write a pair with `stp [address], p0`.
pub fn try_set_long(m: &mut Machine, address: u32, value: u32) -> Result<(), Report> {
    set_p(m, 0, value);
    run(m, &with_address(0x35, 0x00, address))
}

pub fn set_long(m: &mut Machine, address: u32, value: u32) {
    try_set_long(m, address, value).unwrap_or_else(|report| panic!("{report}"));
}

/// Read a word with `ldw r0, [address]`.
pub fn get(m: &mut Machine, address: u32) -> u16 {
    run(m, &with_address(0x12, 0x00, address)).unwrap_or_else(|report| panic!("{report}"));
    m.cpu.r[0]
}

/// Do nothing but `vsync` until a whole picture has been drawn from what is there now.
pub fn draw(m: &mut Machine) -> Result<(), Report> {
    idle(m, 2)
}

/// Do nothing but `vsync` until this many frames have ended.
pub fn idle(m: &mut Machine, frames: u64) -> Result<(), Report> {
    // `vsync`, then `jmp` back to it.
    poke(m, SCRATCH, &[&[0x06, 0x00][..], &with_address(0xC0, 0x00, SCRATCH)].concat());
    m.cpu.pc = SCRATCH;
    m.cpu.sleep = Sleep::Awake;
    m.run_frames(frames)
}

/// Write a pair as `try_set_long` does and then do nothing for some frames, while so many painters draw
/// what the 3D unit has to. They only do so when the machine cannot go on without them.
pub fn share_and_idle(m: &mut Machine, painters: usize, address: u32, value: u32, frames: u64) -> Result<(), Report> {
    m.share_scenes(painters, 7);
    let mut painters: Vec<_> = (0..painters).map(|index| Painter::new(Share { index, count: painters })).collect();
    let next = SCRATCH + 6;
    let code = [&with_address(0x35, 0x00, address)[..], &[0x06, 0x00], &with_address(0xC0, 0x00, next)].concat();
    poke(m, SCRATCH, &code);
    set_p(m, 0, value);
    m.cpu.pc = SCRATCH;
    m.cpu.sleep = Sleep::Awake;
    let end = m.end_of(frames);
    let mut messages = Vec::new();
    loop {
        match m.run_shared(end)? {
            Progress::Done => break,
            Progress::Draw(message) => messages.push(message),
            Progress::Wait => {
                let message = messages.pop().expect("there is something to wait for");
                assert_eq!(m.run_shared(end)?, Progress::Wait);
                for painter in painters.iter_mut().rev() {
                    let rows = painter.paint(&message);
                    m.add_rows(&rows);
                    m.add_rows(&rows); // a second time makes no difference
                }
            }
        }
    }
    Ok(())
}

/// A solid color from 5-bit channels.
pub fn rgb(r: u16, g: u16, b: u16) -> u16 {
    0x8000 | b << 10 | g << 5 | r
}

pub fn colors(m: &mut Machine, address: u32, colors: &[u16]) {
    poke(m, address, &colors.iter().flat_map(|color| color.to_le_bytes()).collect::<Vec<_>>());
}

/// The 5-bit color of a pixel of the finished picture, with the top bit set.
pub fn pixel(m: &Machine, x: usize, y: usize) -> u16 {
    let [r, g, b, a] = m.picture().as_chunks::<4>().0[y * slime_core2::video::WIDTH + x];
    assert_eq!(a, 255);
    let five = |value: u8| {
        assert_eq!(value, value >> 3 << 3 | value >> 5, "a 5-bit value shown with 8 bits");
        u16::from(value >> 3)
    };
    rgb(five(r), five(g), five(b))
}

/// Random numbers.
pub struct Data(pub u64);

impl Data {
    pub fn below(&mut self, limit: u64) -> u64 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        (self.0 >> 8) % limit
    }

    pub fn word(&mut self) -> u16 {
        self.below(0x1_0000) as u16
    }
}
