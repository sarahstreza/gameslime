//! Everything undefined stops the machine, says why, and changes nothing.

mod common;

use common::{ROM_SIZE, STACK, STACK_LIMIT, START, boot, machine, memory, poke, put, rom, set_f, set_p};
use slime_core2::{Cart, CartError, Machine, Stop, isa};

/// Run one instruction that must stop the machine and leave it as it was.
fn stops(code: &[u8], before: impl FnOnce(&mut Machine), reason: Stop) {
    let mut m = machine(code);
    before(&mut m);
    let mut expected = m.clone();
    let report = m.step().expect_err("should stop");
    assert_eq!(report.reason, reason, "{code:02X?}");
    assert_eq!(report.cpu, expected.cpu);
    assert_eq!(m.cpu, expected.cpu, "{reason}: registers changed");
    assert_eq!(m.cycles(), expected.cycles(), "{reason}: time passed");
    assert_eq!(m.log(), expected.log());
    assert!(memory(&m) == memory(&expected), "{reason}: memory changed");
    assert_eq!(m.take_save_changed(), expected.take_save_changed(), "{reason}");
    assert_eq!(m.step(), Err(report), "a stopped machine stays stopped");
}

fn not_an_address(address: i64) -> Stop {
    Stop::NotAnAddress { address, last: 0xFF_FFFF }
}

#[test]
fn every_illegal_opcode_stops() {
    let illegal: Vec<u8> = (0..=255).filter(|&code| isa::lookup(code).is_none()).collect();
    assert_eq!(illegal.len(), 256 - 123);
    for code in illegal {
        stops(&[code, 0], |_| {}, Stop::IllegalOpcode(code));
    }
}

#[test]
fn every_register_byte_is_checked() {
    use isa::{Half, Tail};
    let limit = |half| match half {
        Half::Zero => 1,
        Half::R(_) | Half::Count => 16,
        Half::P(_) => 8,
    };
    // The decoder rejects every bad byte, and the machine stops on the first one of each opcode.
    for op in isa::ops() {
        let (hi, lo) = op.form.regs;
        let bad: Vec<u8> = (0..=255).filter(|byte| byte >> 4 >= limit(hi) || byte & 15 >= limit(lo)).collect();
        for &byte in &bad {
            let decoded = isa::decode([op.code, byte, 0, 0, 0, 0]);
            assert_eq!(decoded, Err(isa::DecodeError::IllegalRegister(byte)));
        }
        if let Some(&byte) = bad.first() {
            stops(&[op.code, byte], |_| {}, Stop::IllegalRegister(byte));
        }
        if let Tail::Reg(half) = op.form.tail {
            for word in u16::from(limit(half))..=0xFFFF {
                let [low, high] = word.to_le_bytes();
                let decoded = isa::decode([op.code, 0, low, high, 0, 0]);
                assert_eq!(decoded, Err(isa::DecodeError::IllegalThird(word)));
            }
            stops(&[op.code, 0, limit(half), 0], |_| {}, Stop::IllegalThird(limit(half).into()));
        }
    }
}

#[test]
fn arithmetic() {
    stops(&[0x02, 0], |_| {}, Stop::Break);
    for code in 0x60..=0x64 {
        stops(&[code, 0x01], |m| m.cpu.r[1] = 16, Stop::ShiftTooLarge(16));
    }
    for code in 0x83..=0x85 {
        stops(&[code, 0x02], |m| m.cpu.r[2] = 32, Stop::ShiftTooLarge(32));
    }
    for code in 0x8B..=0x8D {
        stops(&[code, 0, 32, 0], |_| {}, Stop::ShiftTooLarge(32));
    }
    for code in 0x93..=0x96 {
        stops(&[code, 0x01, 5, 0], |m| m.cpu.r[5] = 0, Stop::DivideByZero);
    }
    let smallest = |m: &mut Machine| {
        set_p(m, 1, 0x8000_0000);
        m.cpu.r[5] = 0xFFFF;
    };
    stops(&[0x94, 0x01, 5, 0], smallest, Stop::QuotientTooLarge);
}

#[test]
fn floating_point() {
    // The registers' starting values are not special, so only the ones set here matter.
    for (code, a, b, reason) in [
        (0xA0, f32::MAX, f32::MAX, Stop::FloatTooLarge),
        (0xA1, f32::MAX, -f32::MAX, Stop::FloatTooLarge),
        (0xA2, f32::MAX, 2.0, Stop::FloatTooLarge),
        (0xA3, 1.0, 0.0, Stop::DivideByZero),
        (0xA4, 1.0, f32::INFINITY, Stop::NotANumber(0x7F80_0000)),
        (0xA7, 1.0, -1.0, Stop::RootOfNegative),
        (0xAC, 1.0, 1e10, Stop::NotAnInteger),
        (0xAD, 1.0, -1e10, Stop::NotAnInteger),
    ] {
        let before = |m: &mut Machine| {
            set_f(m, 1, a);
            set_f(m, 2, b);
        };
        stops(&[code, 0x12], before, reason);
    }
    let infinite = Stop::NotANumber(0x7F80_0000);
    for code in [0xA5, 0xA6] {
        stops(&[code, 0x10], |m| set_f(m, 1, f32::INFINITY), infinite);
    }
    stops(&[0xAA, 0x01, 2, 0], |m| set_f(m, 2, f32::INFINITY), infinite);
    for code in 0xB0..=0xB5 {
        stops(&[code, 0x10, 0, 0, 0x80, 0x7F], |m| set_f(m, 1, 1.0), infinite);
    }
}

/// The instructions that use memory: opcodes with an address, with a pair, and with a pair and an offset.
const LOAD_BYTE: [[u8; 3]; 2] = [[0x20, 0x21, 0x22], [0x23, 0x24, 0x25]];
const STORE_BYTE: [u8; 3] = [0x26, 0x27, 0x28];
const LOAD: [[u8; 3]; 2] = [[0x12, 0x13, 0x14], [0x32, 0x33, 0x34]];
const STORE: [[u8; 3]; 2] = [[0x15, 0x16, 0x17], [0x35, 0x36, 0x37]];

/// Use an address in each of the three ways. Loads go to `r0` or `p0`, and stores take `r0` or `p0` = 0.
fn access(codes: [u8; 3], load: bool, address: u32, reason: Stop) {
    let [a, b, c, d] = address.to_le_bytes();
    let pair = if load { 0x02 } else { 0x20 };
    stops(&[codes[0], 0, a, b, c, d], |m| set_p(m, 0, 0), reason);
    let before = |offset: u32| {
        move |m: &mut Machine| {
            set_p(m, 0, 0);
            set_p(m, 2, address.wrapping_sub(offset));
        }
    };
    stops(&[codes[1], pair], before(0), reason);
    // For the largest addresses this starts past the end and comes back, and stops just the same.
    stops(&[codes[2], pair, 0xFE, 0xFF], before(-2i32 as u32), reason);
}

#[test]
fn memory_that_does_not_exist() {
    let end = ROM_SIZE as u32;
    for address in [end, 0x7F_FFFE, 0x88_0000, 0x8F_FFFE, 0xB0_0000, 0xC0_8000, 0xCF_FFFE, 0xD0_6000, 0xFE_FFFE] {
        let reason = Stop::Unmapped(address);
        LOAD_BYTE.into_iter().chain(LOAD).for_each(|codes| access(codes, true, address, reason));
        [STORE_BYTE].into_iter().chain(STORE).for_each(|codes| access(codes, false, address, reason));
    }
    // A pair needs both of its words.
    for next in [end, 0x88_0000, 0xB0_0000, 0xC0_8000, 0xD0_6000] {
        access(LOAD[1], true, next - 2, Stop::Unmapped(next));
        if next != end {
            access(STORE[1], false, next - 2, Stop::Unmapped(next));
        }
    }
}

#[test]
fn addresses_need_24_bits_and_words_need_even_ones() {
    for address in [0x100_0000, 0x8000_0000] {
        let reason = not_an_address(address.into());
        LOAD_BYTE.into_iter().chain(LOAD).for_each(|codes| access(codes, true, address, reason));
        [STORE_BYTE].into_iter().chain(STORE).for_each(|codes| access(codes, false, address, reason));
    }
    stops(&[0x14, 0x02, 0xFE, 0xFF], |m| set_p(m, 2, 0), not_an_address(-2));
    for address in [0x81, 0x80_0001, 0xFF_0001, ROM_SIZE as u32 + 1] {
        LOAD.into_iter().for_each(|codes| access(codes, true, address, Stop::OddAddress(address)));
        STORE.into_iter().for_each(|codes| access(codes, false, address, Stop::OddAddress(address)));
    }
}

#[test]
fn rom_cannot_be_written() {
    for address in [0, 0x80, ROM_SIZE as u32 - 2] {
        let reason = Stop::WriteToRom(address);
        [STORE_BYTE].into_iter().chain(STORE).for_each(|codes| access(codes, false, address, reason));
    }
}

#[test]
fn hardware_registers() {
    let word = |codes: [u8; 3], load, address, reason| access(codes, load, address, reason);
    for address in 0xFF_0000..0xFF_0010 {
        LOAD_BYTE.into_iter().for_each(|codes| access(codes, true, address, Stop::ByteOfRegister(address)));
        access(STORE_BYTE, false, address, Stop::ByteOfRegister(address));
    }
    for address in [0xFF_000A, 0xFF_000C] {
        LOAD.into_iter().for_each(|codes| word(codes, true, address, Stop::WriteOnly(address)));
    }
    for address in [0xFF_0000, 0xFF_0004, 0xFF_0008] {
        STORE.into_iter().for_each(|codes| word(codes, false, address, Stop::ReadOnly(address)));
    }
    for address in [0xFF_0020, 0xFF_FFFC] {
        LOAD.into_iter().for_each(|codes| word(codes, true, address, Stop::Unmapped(address)));
        STORE.into_iter().for_each(|codes| word(codes, false, address, Stop::Unmapped(address)));
    }
    // A pair is two registers, and both must be right before either changes.
    word(LOAD[1], true, 0xFF_0008, Stop::WriteOnly(0xFF_000A));
    word(LOAD[1], true, 0xFF_FFFE, not_an_address(0x100_0000));
    word(STORE[1], false, 0xFF_0002, Stop::ReadOnly(0xFF_0004));
    for (address, value) in [(0xFF_0002u32, 320), (0xFF_0006, 4), (0xFF_000C, 256)] {
        let [a, b, c, d] = address.to_le_bytes();
        stops(&[0x15, 0, a, b, c, d], |m| m.cpu.r[0] = value, Stop::BadValue { address, value });
    }
}

#[test]
fn jumps_to_places_without_code() {
    for (target, reason) in [
        (0x81, Stop::OddAddress(0x81)),
        (ROM_SIZE as u32, Stop::RanOutsideCode(ROM_SIZE as u32)),
        (0x90_0000, Stop::RanOutsideCode(0x90_0000)),
        (0xFF_0000, Stop::RanOutsideCode(0xFF_0000)),
        (0x100_0080, not_an_address(0x100_0080)),
    ] {
        let [a, b, c, d] = target.to_le_bytes();
        for code in [0xC0, 0xC2, 0xD1] {
            stops(&[code, 0, a, b, c, d], |_| {}, reason);
        }
        for code in [0xC1, 0xC3] {
            stops(&[code, 0x04], |m| set_p(m, 4, target), reason);
        }
        let pushed = |m: &mut Machine| {
            m.cpu.sp = STACK - 4;
            poke(m, STACK - 4, &[a, b, c, d]);
        };
        stops(&[0xC4, 0], pushed, reason);
        let interrupted = |m: &mut Machine| {
            m.cpu.sp = STACK - 6;
            poke(m, STACK - 6, &[0, 0, a, b, c, d]);
        };
        stops(&[0xC5, 0], interrupted, reason);
        // A branch that is not taken goes nowhere, so its address does not matter.
        let mut m = machine(&[0xD0, 0, a, b, c, d]);
        m.step().unwrap();
        assert_eq!(m.cpu.pc, START + 6);
    }
}

#[test]
fn running_past_the_end_of_memory() {
    let end = ROM_SIZE as u32;
    // Just past the end, and an instruction whose second half is there.
    for (code, start, reason) in [
        (&[][..], end, Stop::RanOutsideCode(end)),
        (&[0xC0, 0][..], end - 2, Stop::RanOutsideCode(end)),
        (&[0xC0, 0, 0, 0][..], end - 4, Stop::RanOutsideCode(end)),
        (&[0x11, 0][..], end - 2, Stop::RanOutsideCode(end)),
        (&[0x00, 0][..], end - 2, Stop::IllegalOpcode(0)),
    ] {
        let mut bytes = rom(&[]);
        put(&mut bytes, start, code);
        let mut m = boot(bytes);
        m.cpu.pc = start;
        assert_eq!(m.step().unwrap_err().reason, reason);
    }
    // The last instruction in the ROM and in work RAM can run.
    let mut bytes = rom(&[]);
    put(&mut bytes, end - 4, &[0x11, 0, 5, 0]);
    let mut m = boot(bytes);
    m.cpu.pc = end - 4;
    m.step().unwrap();
    assert_eq!((m.cpu.r[0], m.step().unwrap_err().reason), (5, Stop::RanOutsideCode(end)));
    let mut m = machine(&[]);
    poke(&mut m, 0x87_FFFE, &[0x01, 0]);
    m.cpu.pc = 0x87_FFFE;
    m.step().unwrap();
    assert_eq!(m.step().unwrap_err().reason, Stop::RanOutsideCode(0x88_0000));
}

#[test]
fn the_stack_has_limits() {
    for (code, bytes) in [([0x18, 0], 2), ([0x38, 0], 4), ([0xC3, 0x04], 4)] {
        let room = |left: u32| {
            move |m: &mut Machine| {
                m.cpu.sp = STACK_LIMIT + left;
                set_p(m, 4, 0x1234);
            }
        };
        stops(&code, room(bytes - 2), Stop::StackFull);
        let mut m = machine(&code);
        room(bytes)(&mut m);
        m.step().unwrap();
        assert_eq!(m.cpu.sp, STACK_LIMIT);
    }
    for (code, bytes) in [([0x19, 0], 2), ([0x39, 0], 4), ([0xC4, 0], 4), ([0xC5, 0], 6)] {
        stops(&code, |m| m.cpu.sp = STACK - (bytes - 2), Stop::StackEmpty);
    }
}

#[test]
fn reti_checks_the_flags() {
    for flags in [0x0040u16, 0x0080, 0x0100, 0x8000] {
        let before = |m: &mut Machine| {
            m.cpu.sp = STACK - 6;
            poke(m, STACK - 6, &flags.to_le_bytes());
            poke(m, STACK - 4, &START.to_le_bytes());
        };
        stops(&[0xC5, 0], before, Stop::SavedFlags(flags));
    }
}

#[test]
fn reports_say_where_and_what() {
    let mut m = machine(&[0x93, 0x01, 5, 0]);
    m.cpu.r[5] = 0;
    let report = m.step().unwrap_err().to_string();
    let expected = "stopped: divided by 0
at $000080: div p0, p1, r5
r0=$A0A0 r1=$A1A1 r2=$A2A2 r3=$A3A3 r4=$A4A4 r5=$0000 r6=$A6A6 r7=$A7A7
r8=$A8A8 r9=$A9A9 r10=$AAAA r11=$ABAB r12=$ACAC r13=$ADAD r14=$AEAE r15=$AFAF
PC=$000080 SP=$880000 flags=-----";
    assert_eq!(report, expected);
}

#[test]
fn bad_cartridges_are_rejected() {
    let load = |change: &dyn Fn(&mut Vec<u8>)| {
        let mut bytes = rom(&[]);
        change(&mut bytes);
        Cart::load(bytes).err()
    };
    assert_eq!(load(&|_| {}), None);
    assert_eq!(load(&|rom| rom.truncate(0x7C)), Some(CartError::Size { size: 0x7C, most: 0x80_0000 }));
    assert_eq!(load(&|rom| rom.truncate(0x1002)), Some(CartError::Size { size: 0x1002, most: 0x80_0000 }));
    assert_eq!(load(&|rom| rom.resize(0x80_0004, 0)), Some(CartError::Size { size: 0x80_0004, most: 0x80_0000 }));
    assert_eq!(load(&|rom| rom[8] = 0), Some(CartError::Magic));
    assert_eq!(load(&|rom| rom[0x0C] = 1), Some(CartError::Version { actual: 1, expected: 2, name: "Game Slime 2" }));
    assert_eq!(load(&|rom| rom.truncate(0x3FFC)), Some(CartError::Length { header: 0x4000, actual: 0x3FFC }));
    for (at, name) in [(0x00, "reset"), (0x04, "vblank"), (0x10, "line")] {
        for address in [0x7Eu32, 0x81, 0x4000, 0x0100_0080] {
            let bad = |rom: &mut Vec<u8>| put(rom, at, &address.to_le_bytes());
            assert_eq!(load(&bad), Some(CartError::Vector { name, address }));
        }
        let none = |rom: &mut Vec<u8>| put(rom, at, &[0; 4]);
        let expected = (at == 0).then_some(CartError::Vector { name, address: 0 });
        assert_eq!(load(&none), expected);
    }
    for limit in [0x7F_FFFEu32, 0x80_0001, 0x88_0002] {
        assert_eq!(
            load(&|rom| put(rom, 0x14, &limit.to_le_bytes())),
            Some(CartError::StackLimit { limit, start: 0x80_0000, end: 0x88_0000 })
        );
    }
    assert_eq!(load(&|rom| rom[0x18] = b'A'), Some(CartError::Id));
    assert_eq!(load(&|rom| rom[0x1F] = b'a'), Some(CartError::Id));
    assert_eq!(load(&|rom| rom[0x20] = 0), Some(CartError::Title));
    assert_eq!(load(&|rom| rom[0x20] = 0xFF), Some(CartError::Title));
    assert_eq!(load(&|rom| rom[0x7F] = 1), Some(CartError::Reserved(0x7F)));
}
