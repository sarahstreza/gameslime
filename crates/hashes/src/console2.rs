//! The same kinds of cases for Game Slime 2.

use crate::{Data, Hash};
use slime_core2::cart::FEATURES;
use slime_core2::float::{self, Math};
use slime_core2::input::{PORTS, Pad};
use slime_core2::isa::{self, Half, Op, Tail};
use slime_core2::machine::{Progress, Sleep};
use slime_core2::memory::{PALETTES, RAM, RAM_END, SAVE, TABLES, VIDEO};
use slime_core2::{Cart, Machine, Painter, Share};

const START: u32 = 0x80;
const VBLANK: u32 = 0x1000;
const LINE: u32 = 0x1800;
const ROM_SIZE: u32 = 0x2000;
/// Where the random programs keep their stack, which is above it, and their code.
const STACK_LIMIT: u32 = 0x87_F000;

/// A cartridge with this code and these handlers.
fn cartridge(code: &[u8], vblank: &[u8], line: &[u8]) -> Vec<u8> {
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
    rom
}

fn boot(code: &[u8], vblank: &[u8], line: &[u8]) -> Machine {
    Machine::new(Cart::load(cartridge(code, vblank, line)).expect("a valid cartridge"))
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

/// Run one instruction with an address and a pair in `p0`, awake or not.
fn with_p0(m: &mut Machine, code: [u8; 2], address: u32, value: u32) -> Result<(), slime_core2::Report> {
    const CODE: u32 = RAM_END - 0x10;
    for (address, byte) in (CODE..).zip([&code[..], &address.to_le_bytes()].concat()) {
        m.poke(address, byte);
    }
    (m.cpu.r[0], m.cpu.r[1]) = (value as u16, (value >> 16) as u16);
    (m.cpu.pc, m.cpu.sleep) = (CODE, Sleep::Awake);
    m.step()
}

/// 2,000 copies with random records, most of them valid.
pub fn copies() -> u64 {
    const RECORD: u32 = RAM + 0x4000;
    let (mut hash, mut data) = (Hash::new(), Data(14));
    let mut m = boot(&[], &[], &[]);
    for address in RAM..RAM + 0x1000 {
        m.poke(address, data.byte());
    }
    let mut finished = 0;
    for _ in 0..2_000 {
        let mode = data.word() & 3;
        let count = data.word() & 0x3E;
        let mut place = || [RAM, VIDEO, SAVE, TABLES][data.below(4)] + u32::from(data.word() & 0x7FE);
        let (from, to) = (place(), place());
        let from = if data.byte() < 8 { from | 1 } else { from };
        let fields = [mode, data.word() % 16, from as u16, (from >> 16) as u16, to as u16, (to >> 16) as u16];
        let strides = [count, 0, data.word() & 0x7E, count + (data.word() & 0x1E)];
        for (address, byte) in (RECORD..).zip(fields.into_iter().chain(strides).flat_map(u16::to_le_bytes)) {
            m.poke(address, byte);
        }
        match with_p0(&mut m, [0x35, 0], 0xFF_0010, RECORD) {
            Ok(()) => finished += 1,
            Err(report) => {
                hash.bytes(report.to_string().bytes());
                let mut next = boot(&[], &[], &[]);
                for start in [RAM, VIDEO, SAVE, TABLES] {
                    (start..start + 0x1000).for_each(|at| next.poke(at, m.peek(at).expect("it is memory")));
                }
                m = next;
            }
        }
        hash.bytes(m.cycles().to_le_bytes());
    }
    assert!(finished > 1_500, "most copies should finish, but only {finished} did");
    hash_machine(&mut hash, &m);
    hash.bytes((VIDEO..VIDEO + 0x1000).filter_map(|address| m.peek(address)));
    hash.0
}

/// 40 frames of random layers of every kind, all drawable.
pub fn pictures() -> u64 {
    const MAP: u32 = VIDEO + 0x8_0000;
    let (mut hash, mut data) = (Hash::new(), Data(15));
    // `vsync`, then `jmp` back to it.
    let mut m = boot(&[0x06, 0, 0xC0, 0, START as u8, 0, 0, 0], &[], &[]);
    for address in (VIDEO..VIDEO + 0x4_0000).chain(PALETTES..PALETTES + 0x2000) {
        m.poke(address, data.byte());
    }
    for entry in (MAP..MAP + 0x1_0000).step_by(4) {
        let value = data.long() & 0x3FFF_0FFF;
        (entry..).zip(value.to_le_bytes()).for_each(|(address, byte)| m.poke(address, byte));
    }
    for _ in 0..40 {
        // A line table, which some of the layers use.
        for at in 0..240 * 4 {
            let (position, step) = (data.long() & 0x1FF_FFFF, (data.long() & 0x3_FFFF).wrapping_sub(0x2_0000));
            let value = if at % 4 < 2 { position } else { step };
            (RAM + at * 4..).zip(value.to_le_bytes()).for_each(|(address, byte)| m.poke(address, byte));
        }
        for layer in 0..4 {
            let start = 0xFF_0100 + layer * 0x40;
            let kind = 1 + data.word() % 3;
            let mode = kind | [0, 8, 8, 16][data.below(4)] | data.word() & 0b110_0100;
            let mut size = || if kind == 1 { 64 << (data.byte() & 1) } else { 1 + data.word() % 256 };
            let size = [size(), size()];
            let position = [(); 7].map(|()| data.word());
            let transform = [(); 3].map(|()| data.word() & 0x3FF);
            let cuts = [(); 4].map(|()| if data.byte() < 64 { data.word() & 0x7F } else { 0 });
            let words = [mode, data.word() & 0x0FFF, 0, (VIDEO >> 16) as u16, 0, (MAP >> 16) as u16]
                .into_iter()
                .chain(size)
                .chain(position)
                .chain(transform)
                .chain([0, (RAM >> 16) as u16, data.word() % 257])
                .chain(cuts);
            for (address, value) in (start..).step_by(2).zip(words) {
                // stw [address], r0
                with_p0(&mut m, [0x15, 0], address, value.into()).expect("each value fits its register");
            }
        }
        m.cpu.pc = START;
        m.run_frames(2).expect("everything can be drawn");
        hash.bytes(m.picture().iter().copied());
    }
    hash.0
}

/// 40 frames of 512 random sprites, all drawable. Some lines have too many.
pub fn sprites() -> u64 {
    let (mut hash, mut data) = (Hash::new(), Data(16));
    // `vsync`, then `jmp` back to it.
    let mut m = boot(&[0x06, 0, 0xC0, 0, START as u8, 0, 0, 0], &[], &[]);
    for address in (VIDEO..VIDEO + 0x2_0000).chain(PALETTES..PALETTES + 0x2000) {
        m.poke(address, data.byte());
    }
    for _ in 0..40 {
        for sprite in 0..512 {
            let position = [data.word() % 400, data.word() % 300].map(|at| at.wrapping_sub(60));
            // A few are large.
            let size = [(); 2].map(|()| 1 + data.word() % if sprite % 16 == 0 { 256 } else { 48 });
            let mode = (2 + data.word() % 2) | data.word() & 0b1_1111_0110_1000;
            let turn = [data.word(), data.word() & 0x3FF, data.word() & 0x3FF, data.word() & 0x1FF];
            let words = position
                .into_iter()
                .chain([0, (VIDEO >> 16) as u16])
                .chain(size)
                .chain([mode, data.word() & 0x0FFF])
                .chain(turn)
                .chain([data.word() % 257]);
            for (address, value) in (TABLES + sprite * 32..).step_by(2).zip(words) {
                (address..).zip(value.to_le_bytes()).for_each(|(address, byte)| m.poke(address, byte));
            }
        }
        m.run_frames(2).expect("everything can be drawn");
        hash.bytes(m.picture().iter().copied());
        // ldw r0, [SPRITES_LOST]
        with_p0(&mut m, [0x12, 0], 0xFF_0014, 0).expect("it can be read");
        hash.bytes(m.cpu.r[0].to_le_bytes());
        m.cpu.pc = START;
    }
    hash.0
}

/// 200 frames of random pads being used, plugged in and unplugged, with the sticks and without.
pub fn pads() -> u64 {
    let (mut hash, mut data) = (Hash::new(), Data(17));
    for sticks in [0, 1] {
        // `vsync`, then `jmp` back to it.
        let mut rom = cartridge(&[0x06, 0, 0xC0, 0, START as u8, 0, 0, 0], &[], &[]);
        rom[FEATURES] = sticks;
        let mut m = Machine::new(Cart::load(rom).expect("a valid cartridge"));
        for _ in 0..100 {
            for port in 0..PORTS {
                let mut stick = || [(); 2].map(|()| data.word() as i16 >> 6);
                let (left, right) = (stick(), stick());
                let pad = Pad { held: data.word(), left, right };
                m.set_pad(port, (data.byte() > 40).then_some(pad));
            }
            m.run_frames(1).expect("nothing here can stop it");
            for address in (0..0x80).step_by(2).filter(|offset| offset & 0x10 == 0) {
                // ldw r0, [address]
                with_p0(&mut m, [0x12, 0], 0xFF_0200 + address, 0).expect("it can be read");
                hash.bytes(m.cpu.r[0].to_le_bytes());
            }
            m.cpu.pc = START;
        }
    }
    hash.0
}

/// 200 frames of random notes and samples on every channel, all playable, with the echo.
pub fn sounds() -> u64 {
    let mut hash = Hash::new();
    play_sounds(|m| hash.bytes(m.take_samples().into_iter().flatten().flat_map(i16::to_le_bytes)));
    hash.0
}

/// Do something after each frame of the sounds.
fn play_sounds(mut after: impl FnMut(&mut Machine)) {
    const RECORD: u32 = RAM + 0x2000;
    let mut data = Data(18);
    // `vsync`, then `jmp` back to it.
    let mut m = boot(&[0x06, 0, 0xC0, 0, START as u8, 0, 0, 0], &[], &[]);
    for address in RAM..RAM + 0x1000 {
        m.poke(address, data.byte());
    }
    // stw [address], r0
    let set = |m: &mut Machine, address, value: u16| {
        with_p0(m, [0x15, 0], address, value.into()).expect("everything can be played");
    };
    for (address, value) in [(0xFF_0604, 180), (0xFF_0606, 160), (0xFF_0608, 90), (0xFF_060A, 200), (0xFF_060C, 256)] {
        set(&mut m, address, value);
    }
    for frame in 0..200u32 {
        let at = 0xFF_0300 + frame % 12 * 0x20;
        let mut record = vec![data.word() & 7, data.word() & 7, 0, (RAM >> 16) as u16];
        for _ in 0..4 {
            record.extend([data.word() % 6, data.word() % 257, data.word() % 4097, data.word() & 0x3FF]);
            record.extend([data.word() & 0xFF, data.word() & 0x3F, data.word() & 0x1FF, data.word() & 0xFF]);
            record.extend([data.word() & 0x7FF, data.word() & 0x1FF]);
        }
        for (address, byte) in (RECORD..).zip(record.into_iter().flat_map(u16::to_le_bytes)) {
            m.poke(address, byte);
        }
        let timbre = (data.word() % 511).wrapping_sub(255);
        let words = [data.word() & 0x7FFF, RECORD as u16, (RECORD >> 16) as u16];
        let volumes = [(); 3].map(|()| data.word() % 257);
        for (address, value) in (at + 2..).step_by(2).zip(words.into_iter().chain(volumes).chain([timbre])) {
            set(&mut m, address, value);
        }
        set(&mut m, at, 1);
        // Let go of one that began five frames ago.
        set(&mut m, 0xFF_0300 + (frame + 7) % 12 * 0x20, 0);

        let at = 0xFF_0500 + frame % 8 * 0x20;
        let words = [data.word() & 3, data.word() & 0x7FE, (RAM >> 16) as u16, 1 + (data.word() & 0x1FF), 0];
        let once = data.byte() < 128;
        let repeat = if once { [0xFFFF; 2] } else { [0; 2] };
        let rest = [data.word() % 48_001].into_iter().chain([(); 3].map(|()| data.word() % 257));
        for (address, value) in (at + 2..).step_by(2).zip(words.into_iter().chain(repeat).chain(rest)) {
            set(&mut m, address, value);
        }
        set(&mut m, at, 1);
        m.cpu.pc = START;
        m.run_frames(1).expect("nothing here can stop it");
        after(&mut m);
    }
}

/// Bytes of a record with fields of different sizes.
#[derive(Default)]
struct Record(Vec<u8>);

impl Record {
    fn words(&mut self, words: impl IntoIterator<Item = u16>) -> &mut Record {
        self.0.extend(words.into_iter().flat_map(u16::to_le_bytes));
        self
    }

    fn longs(&mut self, longs: impl IntoIterator<Item = u32>) -> &mut Record {
        self.0.extend(longs.into_iter().flat_map(u32::to_le_bytes));
        self
    }

    /// Whole numbers, stored as floating-point ones after dividing them by 64.
    fn numbers(&mut self, numbers: impl IntoIterator<Item = i32>) -> &mut Record {
        let sixtyfour = float::from_integer(64);
        self.longs(numbers.into_iter().map(|number| {
            float::math(Math::Div, float::from_integer(number as u32), sixtyfour).expect("it is a number")
        }))
    }
}

/// 60 random scenes of the 3D unit, with every kind of light, material and texture.
pub fn scenes() -> u64 {
    draw_scenes(false, |_| ())
}

/// The same scenes with twice the pixels each way, shown by a layer that is turned.
pub fn sharp() -> u64 {
    let mut hash = Hash::new();
    let same = draw_scenes(true, |m| hash.state(m.sharp_picture().expect("it is on")));
    assert_eq!(same, scenes(), "a program must not notice");
    hash.0
}

/// The same again, drawn once more by three painters.
pub fn painters() -> u64 {
    let mut hash = Hash::new();
    let mut painters = [0, 1, 2].map(|index| Painter::new(Share { index, count: 3 }));
    let mut number = 0;
    draw_scenes(true, |m| {
        let mut one = m.clone();
        one.run_frames(3).expect("nothing here can stop it");
        // stp [SCENE], p0 and then a jump to the loop with `vsync`
        let code = [0x35, 0, 0x18, 0, 0xFF, 0, 0xC0, 0, START as u8, 0, 0, 0];
        for (address, byte) in (RAM + 0xF000..).zip(code) {
            one.poke(address, byte);
        }
        (one.cpu.r[0], one.cpu.r[1]) = (RAM as u16, (RAM >> 16) as u16);
        (one.cpu.pc, one.cpu.sleep) = (RAM + 0xF000, Sleep::Awake);
        let mut other = one.clone();
        one.run_frames(9).expect("nothing here can stop it");

        number += 1;
        other.share_scenes(3, number);
        let (end, mut messages) = (other.end_of(9), 0);
        loop {
            match other.run_shared(end).expect("nothing here can stop it") {
                Progress::Done => break,
                Progress::Draw(message) => {
                    painters.iter_mut().for_each(|painter| other.add_rows(&painter.paint(&message)));
                    messages += 1;
                }
                Progress::Wait => unreachable!("they were quick"),
            }
        }
        assert_eq!(messages, 1);
        assert!(one.video_mut() == other.video_mut() && one.sharp_picture() == other.sharp_picture());
        hash.state(other.sharp_picture().expect("it is on"));
    });
    hash.0
}

/// Do something right after each scene has started.
fn draw_scenes(sharp: bool, mut started: impl FnMut(&Machine)) -> u64 {
    const SIDE: u16 = 160;
    const PICTURE: u32 = VIDEO + 0x10_0000;
    let (mut hash, mut data) = (Hash::new(), Data(19));
    // `vsync`, then `jmp` back to it.
    let mut m = boot(&[0x06, 0, 0xC0, 0, START as u8, 0, 0, 0], &[], &[]);
    for address in (VIDEO..VIDEO + 0x4000).chain(PALETTES..PALETTES + 0x400) {
        // Nine out of ten colors are solid, so that there is something to see.
        let solid = address % 2 == 1 && data.byte() < 230;
        m.poke(address, data.byte() | u8::from(solid) << 7);
    }
    if sharp {
        m.set_sharp(true);
        let side = u32::from(SIDE);
        // The middle of the picture goes to the middle of the screen, a little larger.
        let registers = [(4, PICTURE), (12, side | side << 16), (16, (side / 2) << 16), (20, (side / 2) << 16)];
        for (offset, value) in registers.into_iter().chain([(24, 160 | 120 << 16), (28, 0x1234 | 300 << 16), (32, 350)])
        {
            with_p0(&mut m, [0x35, 0], 0xFF_0100 + offset, value).expect("the layer can hold it");
        }
        // Direct pixels, transformed.
        with_p0(&mut m, [0x15, 0], 0xFF_0100, 11).expect("the layer can hold it");
    }
    let mut drawn = 0;
    for _ in 0..60 {
        let mut around = |range: i32| i32::from(data.word() as i16) * range / 512;
        let mut records: [Record; 7] = Default::default();
        let [picture, camera, lights, fog, materials, mesh, places] = &mut records;
        camera.numbers([(); 3].map(|()| around(2)));
        let turns = [(); 3].map(|()| around(8) as u16);
        camera.words(turns).words([0]).numbers([120 * 64, 32]).words([SIDE / 2, SIDE / 2]);
        lights.words([0, 0x1CE7]).longs([0; 4]);
        for kind in [1, 2, 2, 2] {
            lights.words([kind, around(500) as u16]).numbers([around(5), around(5), around(5) | 1, 900]);
        }
        fog.numbers([300, 1200]).words([around(500) as u16, 0]);
        for number in 0..8u16 {
            // Every kind of texture, and each blend mode with and without.
            let kind = [0, 2, 3, 3][usize::from(number % 4)];
            let extra = if kind == 0 { 0x1400 } else { 0x1F00 };
            let mode = kind | around(500) as u16 & (0x60 | extra);
            let texture = VIDEO + (around(8) as u32 & 0xFFE);
            materials.words([mode, 0x010]).longs([texture]);
            let alpha = around(500) as u16 % 257;
            materials.words([64, 16, number % 7, alpha, around(500) as u16 | 0x4210, around(500) as u16 & 63]);
        }
        const CORNERS: u16 = 60;
        const TRIANGLES: u16 = 100;
        const PARTS: u16 = 4;
        mesh.words([CORNERS, TRIANGLES, PARTS, 0]).numbers([1, 0]);
        for _ in 0..CORNERS {
            mesh.words([(); 3].map(|()| around(4) as u16));
            let part = around(500) as u16 % PARTS;
            mesh.words([around(500) as u16, around(500) as u16 & 0xFF | part << 8]);
            mesh.words([around(100) as u16, around(100) as u16, around(500) as u16 | 0x4210]);
        }
        for _ in 0..TRIANGLES {
            mesh.words([(); 3].map(|()| around(500) as u16 % CORNERS)).words([around(500) as u16 % 8]);
        }
        for part in 0..PARTS {
            places.words([part / 2]).words([(); 3].map(|()| around(500) as u16));
            let ahead = if part == 0 { 400 } else { 0 };
            places.numbers([around(1), around(1), around(1) + ahead]);
            places.numbers([(); 3].map(|()| 64 + around(1) / 2));
        }
        picture.longs([PICTURE]).words([SIDE, SIDE, SIDE, around(500) as u16 & 1, around(500) as u16, 0]);

        let (mut list, mut at) = (Record::default(), RAM + 0x100);
        for (code, record) in (1..).zip(&records[..6]) {
            let count = [1, 1, 5, 1, 8, 1][usize::from(code - 1)];
            let places = if code == 6 { at + record.0.len() as u32 } else { 0 };
            list.words([code, count]).longs([at, places]);
            for (address, &byte) in (at..).zip(&record.0) {
                m.poke(address, byte);
            }
            at += record.0.len() as u32;
        }
        for (address, &byte) in (at..).zip(&records[6].0) {
            m.poke(address, byte);
        }
        list.words([0]);
        for (address, &byte) in (RAM..).zip(&list.0) {
            m.poke(address, byte);
        }
        // stp [SCENE], p0
        with_p0(&mut m, [0x35, 0], 0xFF_0018, RAM).expect("everything can be drawn");
        // ldw r0, [SCENE_TIME]
        with_p0(&mut m, [0x12, 0], 0xFF_001E, 0).expect("it can be read");
        hash.bytes(m.cpu.r[0].to_le_bytes());
        drawn += u32::from(m.cpu.r[0] > 20);
        m.cpu.pc = START;
        started(&m);
        m.run_frames(9).expect("nothing here can stop it");
        let size = u32::from(SIDE) * u32::from(SIDE) * 2;
        hash.bytes((PICTURE..PICTURE + size).filter_map(|address| m.peek(address)));
    }
    assert!(drawn > 40, "most scenes should show a lot, but only {drawn} do");
    hash.0
}

/// Save states while sounds play and while scenes wait to be shown, each loaded and saved again.
pub fn states() -> u64 {
    let (mut hash, mut data) = (Hash::new(), Data(20));
    let mut frame = 0;
    let mut check = |m: &Machine| {
        let mut state = vec![0; m.state_size()];
        m.save_state(&mut state).expect("it has not stopped");
        let mut other = m.switched_on();
        other.load_state(&state).expect("it is a good state");
        other.save_state(&mut state).expect("it has not stopped");
        hash.state(&state);
    };
    play_sounds(|m| {
        let held = data.word();
        m.set_pad(frame % 4, Some(Pad { held, ..Pad::default() }));
        if frame % 8 == 0 {
            check(m);
        }
        frame += 1;
    });
    let mut scene = 0;
    draw_scenes(false, |m| {
        if scene % 8 == 0 {
            check(m);
        }
        scene += 1;
    });
    hash.0
}
