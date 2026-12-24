//! The same kinds of cases for Game Slime 2.

use crate::{Data, Hash};
use slime_core2::float::{self, Math};
use slime_core2::isa::{self, Half, Op, Tail};
use slime_core2::machine::Sleep;
use slime_core2::memory::{RAM, RAM_END, SAVE, TABLES};
use slime_core2::{Cart, Machine};

const START: u32 = 0x80;
const VBLANK: u32 = 0x1000;
const LINE: u32 = 0x1800;
const ROM_SIZE: u32 = 0x2000;
/// Where the random programs keep their stack, which is above it, and their code.
const STACK_LIMIT: u32 = 0x87_F000;

/// A cartridge with this code and these handlers.
fn boot(code: &[u8], vblank: &[u8], line: &[u8]) -> Machine {
    let mut rom = vec![0; ROM_SIZE as usize];
    let mut put = |at: u32, bytes: &[u8]| rom[at as usize..][..bytes.len()].copy_from_slice(bytes);
    for (at, value) in [(0x00, START), (0x04, VBLANK), (0x0D, ROM_SIZE), (0x10, LINE), (0x14, STACK_LIMIT)] {
        put(at, &value.to_le_bytes());
    }
    put(0x08, b"SLIM\x02");
    put(0x18, b"hash");
    put(0x20, b"Hash");
    put(START, code);
    put(VBLANK, vblank);
    put(LINE, line);
    Machine::new(Cart::load(rom).expect("a valid cartridge"))
}

/// Everything about a machine that the programs here use: the first 4 KB of each kind of memory, and the stack.
fn hash_machine(hash: &mut Hash, m: &Machine) {
    hash.bytes(m.cpu.to_string().bytes());
    hash.bytes(m.cycles().to_le_bytes());
    hash.bytes(m.log().iter().copied());
    for start in [RAM, STACK_LIMIT, SAVE, TABLES] {
        hash.bytes((start..start + 0x1000).filter_map(|address| m.peek(address)));
    }
}

impl Data {
    fn word(&mut self) -> u16 {
        u16::from_le_bytes([self.byte(), self.byte()])
    }

    fn long(&mut self) -> u32 {
        u32::from(self.word()) | u32::from(self.word()) << 16
    }

    /// A number of a reasonable size, or any bits at all.
    fn float(&mut self) -> u32 {
        let bits = self.long();
        if self.byte() < 0xF0 { bits & 0x87FF_FFFF | 0x3C00_0000 } else { bits }
    }

    /// An address that is usually even and in some kind of memory.
    fn address(&mut self) -> u32 {
        let within = u32::from(self.word() & 0x0FFF);
        let start = [0, RAM, STACK_LIMIT, SAVE, TABLES, 0xFF_0000][self.below(6)];
        if start == 0xFF_0000 { start | within & 0xE } else { start | within & 0xFFE | u32::from(self.byte() < 8) }
    }

    /// Values that make most instructions finish: small numbers, addresses and floating-point numbers.
    fn registers(&mut self) -> [u16; 16] {
        let mut registers = [0; 16];
        for pair in registers.chunks_exact_mut(2) {
            let value = match self.below(4) {
                0 => u32::from(self.word() & 0x1F) | u32::from(self.word() & 7) << 16,
                1 => self.address(),
                2 => self.float(),
                _ => self.long(),
            };
            (pair[0], pair[1]) = (value as u16, (value >> 16) as u16);
        }
        registers
    }

    /// A correctly encoded instruction.
    fn instruction2(&mut self, op: &Op) -> Vec<u8> {
        let mut half = |half| match half {
            Half::Zero => 0,
            Half::R(_) | Half::Count => self.byte() & 15,
            Half::P(_) => self.byte() & 7,
        };
        let (hi, lo) = (half(op.form.regs.0), half(op.form.regs.1));
        let third = if let Tail::Reg(third) = op.form.tail { half(third) } else { 0 };
        let mut code = vec![op.code, hi << 4 | lo];
        match op.form.tail {
            Tail::None => {}
            Tail::Word => code.extend(self.word().to_le_bytes()),
            Tail::Offset => code.extend((i16::from(self.byte() as i8) * 2).to_le_bytes()),
            Tail::Count => code.extend([self.byte() & 31, 0]),
            Tail::Reg(_) => code.extend([third, 0]),
            Tail::Long => code.extend(self.long().to_le_bytes()),
            Tail::Address => code.extend(self.address().to_le_bytes()),
            Tail::Float => code.extend(self.float().to_le_bytes()),
        }
        code
    }
}

/// Every opcode with 64 sets of random operands, registers and memory.
pub fn every_opcode() -> u64 {
    let (mut hash, mut data) = (Hash::new(), Data(11));
    let mut empty = boot(&[], &[], &[]);
    for address in (RAM..RAM + 0x1000).chain(STACK_LIMIT..RAM_END) {
        empty.poke(address, data.byte());
    }
    let (mut m, mut finished) = (empty.clone(), 0);
    for op in isa::ops() {
        for _ in 0..64 {
            m.cpu.r = data.registers();
            m.cpu.sp = RAM_END - 0x100;
            m.cpu.pc = RAM + 0x800;
            // Something for returns to go back to.
            let back = data.address() & 0x80_0FFE;
            let saved = u32::from(data.byte() & 0x1F) | back << 16;
            let top = if op.name == "reti" { [saved, back >> 16] } else { [back, 0] };
            for (address, byte) in (m.cpu.sp..).zip(top.map(u32::to_le_bytes).concat()) {
                m.poke(address, byte);
            }
            for (address, byte) in (m.cpu.pc..).zip(data.instruction2(op)) {
                m.poke(address, byte);
            }
            let result = m.step();
            hash_machine(&mut hash, &m);
            match result {
                Ok(()) => {
                    finished += 1;
                    m.cpu.sleep = Sleep::Awake;
                }
                Err(report) => {
                    hash.bytes(report.to_string().bytes());
                    m = empty.clone();
                }
            }
        }
    }
    assert!(finished > 4_000, "most instructions should finish, but only {finished} did");
    hash.0
}

/// 20,000 random instructions on one machine, so results feed into later ones.
/// When one stops the machine, another starts.
pub fn random_walk() -> u64 {
    let code = RAM_END - 0x10;
    let (mut hash, mut data) = (Hash::new(), Data(12));
    let ops: Vec<_> = isa::ops().collect();
    let start = |data: &mut Data| {
        let mut m = boot(&[], &[], &[]);
        m.cpu.r = data.registers();
        m.cpu.sp = RAM_END - 0x800;
        m
    };
    let (mut m, mut finished) = (start(&mut data), 0);
    for _ in 0..20_000 {
        let op = ops[data.below(ops.len())];
        for (address, byte) in (code..).zip(data.instruction2(op)) {
            m.poke(address, byte);
        }
        m.cpu.pc = code;
        match m.step() {
            Ok(()) => finished += 1,
            Err(report) => {
                hash.bytes(report.to_string().bytes());
                m = start(&mut data);
            }
        }
        m.cpu.sleep = Sleep::Awake;
        hash.bytes(m.cpu.to_string().bytes());
    }
    assert!(finished > 10_000, "most instructions should finish, but only {finished} did");
    hash_machine(&mut hash, &m);
    hash.0
}

/// Every floating-point operation on 100,000 pairs of numbers, and the sine of every angle.
pub fn floating_point() -> u64 {
    let (mut hash, mut data) = (Hash::new(), Data(13));
    let mut add = |result: Result<u32, slime_core2::Stop>| match result {
        Ok(bits) => hash.bytes(bits.to_le_bytes()),
        Err(stop) => hash.bytes(stop.to_string().bytes()),
    };
    for _ in 0..100_000 {
        let (a, b) = (data.float(), data.float());
        for math in [Math::Add, Math::Sub, Math::Mul, Math::Div] {
            add(float::math(math, a, b));
        }
        add(float::sqrt(a));
        add(float::atan2(a, b).map(u32::from));
        add(float::to_integer(a, false));
        add(float::to_integer(a, true));
        add(Ok(float::from_integer(a)));
        add(float::compare(a, b).map(|flags| u32::from(flags.z) | u32::from(flags.n) << 1));
    }
    for angle in 0..=u16::MAX {
        add(Ok(float::sin(angle)));
    }
    hash.0
}

/// Both interrupts for 30 frames, with the handlers and main loop all changing memory.
#[rustfmt::skip]
pub fn interrupts() -> u64 {
    let main = [
        0x11, 0, 63, 0,             // mov r0, #63
        0x15, 0, 2, 0, 0xFF, 0,     // stw [LINE_TARGET], r0
        0x11, 0, 3, 0,              // mov r0, #INT_VBLANK | INT_LINE
        0x15, 0, 6, 0, 0xFF, 0,     // stw [INT_ENABLE], r0
        0x31, 0x10, 0, 0, 0x80, 0,  // movp p1, #$800000
        0x03, 0,                    // ei
        0x06, 0,                    // vsync                    ($00009C)
        0x12, 0, 8, 0, 0xFF, 0,     // ldw r0, [RANDOM]
        0x16, 0x10,                 // stw [p1], r0
        0x88, 0x10, 2, 0, 0, 0,     // addp p1, #2
        0xC0, 0, 0x9C, 0, 0, 0,     // jmp to the vsync
    ];
    let vblank = [
        0x18, 0,                    // push r0
        0x12, 0, 4, 0, 0xFF, 0,     // ldw r0, [FRAME]
        0x15, 0, 0, 1, 0x80, 0,     // stw [$800100], r0
        0x19, 0,                    // pop r0
        0xC5, 0,                    // reti
    ];
    let line = [
        0x18, 0,                    // push r0
        0x12, 0, 0, 0, 0xFF, 0,     // ldw r0, [LINE]
        0x15, 0, 2, 0, 0xFF, 0,     // stw [LINE_TARGET], r0
        0x15, 0, 0x0C, 0, 0xFF, 0,  // stw [LOG], r0
        0x19, 0,                    // pop r0
        0xC5, 0,                    // reti
    ];
    let mut m = boot(&main, &vblank, &line);
    let mut hash = Hash::new();
    for _ in 0..30 {
        m.run_frames(1).expect("this program never stops");
        hash_machine(&mut hash, &m);
    }
    hash.0
}
