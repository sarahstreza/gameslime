//! The same cartridges must behave identically in every build of the core.
//!
//! Each case runs something fixed and hashes the result. The native program
//! prints the hashes, and `scripts/compare-wasm.mjs` checks that the WASM build
//! gives the same ones.

mod console2;
mod station;

use slime_core::isa::{self, Half, Op, Tail};
use slime_core::machine::Sleep;
use slime_core::{Cart, Machine, Report, Stop};

pub type Case = (&'static str, fn() -> u64);

pub const CASES: &[Case] = &[
    ("every opcode", every_opcode),
    ("random walk", random_walk),
    ("interrupts", interrupts),
    ("copies", copies),
    ("pictures", pictures),
    ("pads", pads),
    ("sounds", sounds),
    ("save states", states),
    ("Game Slime 2: every opcode", console2::every_opcode),
    ("Game Slime 2: random walk", console2::random_walk),
    ("Game Slime 2: floating point", console2::floating_point),
    ("Game Slime 2: interrupts", console2::interrupts),
    ("Game Slime 2: copies", console2::copies),
    ("Game Slime 2: pictures", console2::pictures),
    ("Game Slime 2: sprites", console2::sprites),
    ("Game Slime 2: pads", console2::pads),
    ("Game Slime 2: sounds", console2::sounds),
    ("Game Slime 2: scenes", console2::scenes),
    ("Game Slime 2: twice the pixels", console2::sharp),
    ("Game Slime 2: several painters", console2::painters),
    ("Game Slime 2: save states", console2::states),
    ("Slime Station 1", station::station),
];

/// The number of cases, for the WASM host.
#[unsafe(no_mangle)]
pub extern "C" fn case_count() -> u32 {
    CASES.len() as u32
}

/// The hash of one case, for the WASM host.
#[unsafe(no_mangle)]
pub extern "C" fn case_hash(index: u32) -> u64 {
    CASES[index as usize].1()
}

/// 64-bit FNV-1a.
struct Hash(u64);

impl Hash {
    fn new() -> Hash {
        Hash(0xCBF2_9CE4_8422_2325)
    }

    fn bytes(&mut self, bytes: impl IntoIterator<Item = u8>) {
        for byte in bytes {
            self.0 = (self.0 ^ u64::from(byte)).wrapping_mul(0x100_0000_01B3);
        }
    }

    /// Everything about a machine that a program could see.
    fn machine(&mut self, m: &Machine) {
        self.bytes(m.cpu.to_string().bytes());
        self.bytes(m.cycles().to_le_bytes());
        self.bytes(m.log().iter().copied());
        self.bytes((0x8000..0xFC00).filter_map(|address| m.peek(address)));
    }

    /// The memories that only the copier reaches.
    fn private_memories(&mut self, m: &Machine) {
        self.bytes([m.video(), m.audio(), m.save()].concat());
    }

    /// All of a save state. There are millions of bytes, so it takes them in larger pieces.
    fn state(&mut self, state: &[u8]) {
        self.bytes(slime_state::checksum(state).to_le_bytes());
    }

    fn result(&mut self, result: Result<(), Report>) {
        if let Err(report) = result {
            self.bytes(report.to_string().bytes());
        }
    }
}

/// A generator for test data, separate from the console's own.
struct Data(u64);

impl Data {
    fn byte(&mut self) -> u8 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        (self.0 >> 32) as u8
    }

    fn below(&mut self, limit: usize) -> usize {
        usize::from(u16::from_le_bytes([self.byte(), self.byte()])) % limit
    }

    /// A correctly encoded instruction. Addresses point into work RAM half of the time.
    fn instruction(&mut self, op: &Op, out: &mut Vec<u8>) {
        out.push(op.code);
        if let Some((hi, lo)) = op.form.regs {
            let mut half = |half| match half {
                Half::Zero => 0,
                Half::R(_) => self.byte() & 7,
                Half::W(_) => self.byte() & 3,
            };
            let (hi, lo) = (half(hi), half(lo));
            out.push(hi << 4 | lo);
        }
        let shift = op.name.starts_with("sh") || op.name.starts_with("sar") || op.name.starts_with("ro");
        match op.form.tail {
            Tail::None => {}
            Tail::Byte if shift => out.push(self.byte() & 7),
            Tail::Byte => out.push(self.byte()),
            Tail::Reg => out.push(self.byte() & 7),
            Tail::BankWord => out.extend([self.byte() & 1, self.byte(), 0x40 | self.byte() & 0x3F]),
            Tail::Word => {
                let high = self.byte();
                out.extend([self.byte(), if high & 1 == 0 { 0x80 | high >> 2 } else { high }]);
            }
        }
    }
}

const START: usize = 0x40;

/// A two-bank cartridge with `code` after the header, and handlers at $3000 and $3800.
fn boot(code: &[u8], vblank: &[u8], line: &[u8]) -> Machine {
    let mut rom = vec![0; 0x8000];
    rom[0x00..0x08].copy_from_slice(&[START as u8, 0, 0x00, 0x30, 0x00, 0x38, 0x00, 0xE0]);
    rom[0x08..0x0E].copy_from_slice(b"SLIM\x01\x01");
    rom[0x18..0x1C].copy_from_slice(b"hash");
    rom[0x20..0x24].copy_from_slice(b"Hash");
    for (at, bytes) in [(START, code), (0x3000, vblank), (0x3800, line)] {
        rom[at..at + bytes.len()].copy_from_slice(bytes);
    }
    Machine::new(Cart::load(rom).expect("a valid cartridge"))
}

/// Every opcode with 64 sets of random operands, registers and memory.
fn every_opcode() -> u64 {
    let (mut hash, mut data) = (Hash::new(), Data(1));
    for op in isa::ops() {
        for _ in 0..64 {
            let mut code = Vec::new();
            data.instruction(op, &mut code);
            let mut m = boot(&code, &[], &[]);
            m.cpu.r = [(); 8].map(|()| data.byte());
            m.cpu.sp = 0xEF00;
            for address in 0xEF00..0xF000 {
                m.poke(address, data.byte());
            }
            let result = m.step();
            hash.result(result);
            hash.machine(&m);
        }
    }
    hash.0
}

/// 20,000 random instructions on one machine, so results feed into later ones.
/// When one stops the machine, the run goes on from just before it. When the video unit
/// cannot draw what they made, memory starts again from nothing.
fn random_walk() -> u64 {
    const CODE: u16 = 0xEF00;
    let (mut hash, mut data) = (Hash::new(), Data(2));
    let ops: Vec<_> = isa::ops().collect();
    let mut m = boot(&[], &[], &[]);
    let mut finished = 0;
    for _ in 0..20_000 {
        let mut code = Vec::new();
        let op = ops[data.below(ops.len())];
        data.instruction(op, &mut code);
        for (address, byte) in (CODE..).zip(code) {
            m.poke(address, byte);
        }
        m.cpu.pc = CODE;
        let before = m.clone();
        match m.step() {
            Ok(()) => finished += 1,
            Err(report) => {
                let undrawable = matches!(report.reason, Stop::Video(_));
                hash.result(Err(report));
                m = if undrawable { boot(&[], &[], &[]) } else { before };
            }
        }
        m.cpu.sleep = Sleep::Awake;
        hash.bytes(m.cpu.to_string().bytes());
    }
    assert!(finished > 10_000, "most instructions should finish, but only {finished} did");
    hash.machine(&m);
    hash.0
}

/// Both interrupts for 30 frames, with the handlers and main loop all changing memory.
#[rustfmt::skip]
fn interrupts() -> u64 {
    let main = [
        0x11, 0, 63,            // mov r0, #63
        0x15, 0, 0x41, 0xFC,    // st [LINE_TARGET], r0
        0x11, 0, 3,             // mov r0, #INT_VBLANK | INT_LINE
        0x15, 0, 0x80, 0xFC,    // st [INT_ENABLE], r0
        0x21, 3, 0x00, 0x80,    // movw w3, #$8000
        0x03,                   // ei
        0x06,                   // vsync                    ($0053)
        0x12, 0, 0x84, 0xFC,    // ld r0, [RANDOM]
        0x16, 0x30,             // st [w3], r0
        0x80, 3, 1, 0,          // addw w3, #1
        0xA0, 0x53, 0x00,       // jmp to the vsync
    ];
    let vblank = [
        0x28, 0,                // pushw w0
        0x22, 0, 0x42, 0xFC,    // ldw w0, [FRAME]
        0x25, 0, 0x00, 0x90,    // stw [$9000], w0
        0x29, 0,                // popw w0
        0xA8,                   // reti
    ];
    let line = [
        0x18, 0,                // push r0
        0x12, 0, 0x40, 0xFC,    // ld r0, [LINE]
        0x15, 0, 0x41, 0xFC,    // st [LINE_TARGET], r0
        0x15, 0, 0x88, 0xFC,    // st [LOG], r0
        0x19, 0,                // pop r0
        0xA8,                   // reti
    ];
    let mut m = boot(&main, &vblank, &line);
    let mut hash = Hash::new();
    for _ in 0..30 {
        m.run_frames(1).expect("this program never stops");
        hash.machine(&m);
    }
    hash.0
}

/// 2,000 copies with random records, most of them valid.
fn copies() -> u64 {
    const RECORD: u16 = 0x8000;
    let (mut hash, mut data) = (Hash::new(), Data(3));
    let mut m = boot(&[], &[], &[]);
    // Random sprites could not be drawn, so leave their table empty.
    for address in 0x8000..0xF000 {
        m.poke(address, data.byte());
    }
    // stw [COPY], w0
    for (address, byte) in (0xEF00..).zip([0x25, 0, 0x82, 0xFC]) {
        m.poke(address, byte);
    }
    let mut finished = 0;
    for _ in 0..2_000 {
        // Save RAM only has addresses below $2000, and work RAM only from $8000.
        let mut place = |code: u8| match code {
            2 => (code, 0x80 | data.byte() & 0x3F),
            5 => (code, data.byte() & 0x0F),
            _ => (code, data.byte() & 0x7F),
        };
        let ((source, from), (dest, to)) = (place(2 + (finished % 6) as u8), place(3 + (finished % 3) as u8));
        let fill = source >= 6;
        let mode = if fill { data.byte() & 1 } else { data.byte() & 3 };
        let (row, extra) = (data.byte() & 0x3E, data.byte());
        let record = [
            source,
            dest,
            mode,
            0,
            data.byte(),
            data.byte(),
            data.byte(),
            from,
            0,
            0, //
            row,
            0,
            data.byte(),
            to,
            1 + data.byte() % 16,
            0,
            data.byte(),
            0,
            row.saturating_add(extra),
            0,
        ];
        for (address, byte) in (RECORD..).zip(record) {
            m.poke(address, byte);
        }
        m.cpu.pc = 0xEF00;
        (m.cpu.r[0], m.cpu.r[1]) = (0x00, 0x80);
        let before = m.clone();
        match m.step() {
            Ok(()) => finished += 1,
            stopped => {
                hash.result(stopped);
                m = before;
            }
        }
        hash.bytes(m.cycles().to_le_bytes());
    }
    assert!(finished > 1_500, "most copies should finish, but only {finished} did");
    hash.machine(&m);
    hash.private_memories(&m);
    hash.0
}

/// 40 frames of random layers, sprites, tiles and colors, all drawable.
fn pictures() -> u64 {
    let (mut hash, mut data) = (Hash::new(), Data(4));
    for _ in 0..40 {
        // For each layer register: movw w0, #value, then stw [address], w0.
        let mut code = Vec::new();
        for layer in 0..4u8 {
            let mode = data.byte() % 3;
            for (field, low, high) in [
                (0, mode, data.byte()),
                (2, data.byte(), if mode == 1 { data.byte() } else { data.byte() % 2 * 255 }),
                (4, data.byte(), if mode == 1 { data.byte() } else { data.byte() % 2 * 255 }),
                (6, data.byte(), data.byte() % 0xC0),
                (8, 1 + data.byte() % 128, 1 + data.byte() % 128),
            ] {
                code.extend([0x21, 0, low, high, 0x25, 0, layer * 16 + field, 0xFC]);
            }
        }
        // Fill video RAM from work RAM: movw w0, #record, then stw [COPY], w0. Then jump here.
        code.extend([0x21, 0, 0x00, 0x90, 0x25, 0, 0x82, 0xFC, 0x21, 0, 0x14, 0x90, 0x25, 0, 0x82, 0xFC]);
        let here = START as u16 + code.len() as u16;
        code.extend([0xA0, here as u8, (here >> 8) as u8]);
        let mut m = boot(&code, &[], &[]);
        for address in 0x8000..0xFC00 {
            // About half of the pixels are transparent.
            let byte = data.byte();
            m.poke(address, if byte & 1 == 0 { 0 } else { data.byte() });
        }
        for sprite in (0xF000..0xF800).step_by(8) {
            m.poke(sprite + 3, data.byte() % 0xFC);
            m.poke(sprite + 4, data.byte() & 0x7F);
        }
        for (address, record) in [
            (0x9000, [2, 3, 0, 0, 0, 0, 0, 0x80, 0, 0, 0, 0x7C, 0, 0]),
            (0x9014, [2, 3, 0, 0, 0, 0, 0, 0x81, 0, 0, 0, 0x7A, 0, 0x7C]),
        ] {
            for (address, byte) in (address..).zip(record) {
                m.poke(address, byte);
            }
        }
        m.run_frames(2).expect("everything can be drawn");
        hash.bytes(m.picture().iter().copied());
    }
    hash.0
}

/// A program that logs six controller registers on each of 200 frames.
fn pads() -> u64 {
    let mut code = vec![0x06]; // vsync
    for register in [0x01, 0x02, 0x04, 0x07, 0x16, 0x13] {
        // ld r0, [$FD00 + register], then st [LOG], r0
        code.extend([0x12, 0, register, 0xFD, 0x15, 0, 0x88, 0xFC]);
    }
    code.extend([0xA0, START as u8, 0]); // jmp to the vsync
    let (mut hash, mut data) = (Hash::new(), Data(5));
    let mut m = boot(&code, &[], &[]);
    for _ in 0..200 {
        let port = usize::from(data.byte() & 1);
        let held = u16::from_le_bytes([data.byte(), data.byte()]);
        m.set_pad(port, (data.byte() > 30).then_some(held));
        m.run_frames(1).expect("this program never stops");
    }
    hash.machine(&m);
    hash.0
}

/// 120 frames of random sounds on every channel, all playable.
fn sounds() -> u64 {
    let mut hash = Hash::new();
    play_sounds(|m| hash.bytes(m.take_samples().into_iter().flatten().flat_map(i16::to_le_bytes)));
    hash.0
}

/// Do something after each frame of the sounds.
fn play_sounds(mut after: impl FnMut(&mut Machine)) {
    /// Run one `st` ($15) or `stw` ($25), then go back to doing nothing.
    fn store(m: &mut Machine, code: u8, address: u16, value: [u8; 2]) {
        let [low, high] = address.to_le_bytes();
        for (at, byte) in (0xE100..).zip([code, 0, low, high]) {
            m.poke(at, byte);
        }
        m.cpu.r[..2].copy_from_slice(&value);
        m.cpu.pc = 0xE100;
        m.step().expect("everything can be played");
        m.cpu.pc = START as u16;
    }
    let mut data = Data(6);
    let mut m = boot(&[0xA0, START as u8, 0], &[], &[]); // jmp to itself
    // Copy $4000 random bytes to the start of audio RAM.
    for address in 0x8000..0xC000 {
        m.poke(address, data.byte());
    }
    for (address, byte) in (0xE000..).zip([2, 4, 0, 0, 0, 0, 0x00, 0x80, 0, 0, 0x00, 0x40]) {
        m.poke(address, byte);
    }
    store(&mut m, 0x25, 0xFC82, [0x00, 0xE0]);
    for frame in 0..120u16 {
        let channel = 0xFE00 + frame % 8 * 16;
        if frame % 8 < 6 {
            for at in 1..=12 {
                let value = match at {
                    1 => data.byte() % 6,
                    3 => data.byte() & 127,
                    5 | 6 | 8 => data.byte() & 7,
                    12 => data.byte() & 63,
                    _ => data.byte(),
                };
                store(&mut m, 0x15, channel + at, [value, 0]);
            }
        } else {
            store(&mut m, 0x25, channel + 1, [data.byte(), data.byte()]); // LEFT and RIGHT
            store(&mut m, 0x25, channel + 3, [data.byte(), data.byte() & 31]); // START
            store(&mut m, 0x25, channel + 5, [data.byte(), 1 + (data.byte() & 15)]); // LENGTH
            store(&mut m, 0x25, channel + 7, if data.byte() & 1 == 0 { [0xFF; 2] } else { [data.byte(), 0] }); // LOOP
            store(&mut m, 0x25, channel + 9, [data.byte(), 1 + data.byte() % 180]); // RATE
        }
        store(&mut m, 0x15, channel, [u8::from(data.byte() > 60), 0]);
        m.run_frames(1).expect("everything can be played");
        after(&mut m);
    }
}

/// Save states while sounds play, each loaded and saved again.
fn states() -> u64 {
    let (mut hash, mut data) = (Hash::new(), Data(7));
    let mut frame = 0;
    play_sounds(|m| {
        m.set_pad(frame % 4, Some(u16::from_le_bytes([data.byte(), data.byte()])));
        frame += 1;
        let mut state = vec![0; m.state_size()];
        m.save_state(&mut state).expect("it has not stopped");
        let mut other = m.switched_on();
        other.load_state(&state).expect("it is a good state");
        other.save_state(&mut state).expect("it has not stopped");
        hash.state(&state);
    });
    hash.0
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hashes_repeat() {
        for (name, case) in CASES {
            assert_eq!(case(), case(), "{name}");
        }
    }

    /// People keep save states, and take them from one device to another. If one of these numbers
    /// changes because of what a console writes, raise the version in its `state.rs`. If instead
    /// the console itself now does something else, only the number here changes.
    #[test]
    fn save_states_look_as_they_did() {
        assert_eq!(states(), 0x91F8_8298_9A96_1D4B);
        assert_eq!(console2::states(), 0xD2FA_B64E_5311_9C4B);
    }
}
