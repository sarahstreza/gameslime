//! Everything undefined stops the machine, says why, and changes nothing.

mod common;

use common::{STACK_LIMIT, START, boot, machine, poke, put, rom, set_w};
use slime_core::{Cart, CartError, Machine, Stop, isa};

/// Run one instruction that must stop the machine and leave it as it was.
fn stops(code: &[u8], before: impl FnOnce(&mut Machine), reason: Stop) {
    let mut m = machine(code);
    m.cpu.r = [0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5, 0xA6, 0xA7];
    before(&mut m);
    let expected = m.clone();
    let report = m.step().expect_err("should stop");
    assert_eq!(report.reason, reason, "{code:02X?}");
    assert_eq!(m.cpu, expected.cpu, "{reason}: registers changed");
    assert_eq!(m.cycles(), expected.cycles(), "{reason}: time passed");
    assert_eq!(m.log(), expected.log());
    for address in 0x8000..0xFC00 {
        assert_eq!(m.peek(address), expected.peek(address), "{reason}: ${address:04X} changed");
    }
    assert!(m.video() == expected.video() && m.audio() == expected.audio() && m.save() == expected.save());
    assert_eq!(m.step(), Err(report), "a stopped machine stays stopped");
}

#[test]
fn every_illegal_opcode_stops() {
    let illegal: Vec<u8> = (0..=255).filter(|&code| isa::lookup(code).is_none()).collect();
    assert_eq!(illegal.len(), 256 - 95);
    for code in illegal {
        stops(&[code], |_| {}, Stop::IllegalOpcode(code));
    }
}

#[test]
fn every_register_byte_is_checked() {
    use isa::Half;
    let limit = |half| match half {
        Half::Zero => 1,
        Half::R(_) => 8,
        Half::W(_) => 4,
    };
    // The decoder rejects every bad byte, and the machine stops on the first one of each kind.
    let check = |code: u8, operands: &dyn Fn(u8) -> [u8; 3], bad: Vec<u8>| {
        for &byte in &bad {
            let [a, b, c] = operands(byte);
            assert_eq!(isa::decode([code, a, b, c]), Err(isa::DecodeError::IllegalRegister(byte)));
        }
        let [a, b, c] = operands(bad[0]);
        stops(&[code, a, b, c], |_| {}, Stop::IllegalRegister(bad[0]));
    };
    for op in isa::ops() {
        if let Some((hi, lo)) = op.form.regs {
            check(op.code, &|byte| [byte, 0, 0], (0..=255).filter(|byte| byte & 15 >= limit(lo)).collect());
            check(op.code, &|byte| [byte, 0, 0], (0..=255).filter(|byte| byte >> 4 >= limit(hi)).collect());
        }
        if op.form.tail == isa::Tail::Reg {
            check(op.code, &|byte| [0, byte, 0], (8..=255).collect());
        }
    }
}

#[test]
fn break_stops() {
    stops(&[0x02], |_| {}, Stop::Break);
}

#[test]
fn undefined_arithmetic_stops() {
    for code in 0x60..=0x64 {
        stops(&[code, 0, 8], |_| {}, Stop::ShiftTooLarge(8));
        stops(&[code - 0x10, 0x01], |m| m.cpu.r[1] = 8, Stop::ShiftTooLarge(8));
    }
    for code in 0x83..=0x85 {
        stops(&[code, 0, 16], |_| {}, Stop::ShiftTooLarge(16));
        stops(&[code - 0x10, 0x02], |m| m.cpu.r[2] = 16, Stop::ShiftTooLarge(16));
    }
    for code in 0x92..=0x95 {
        stops(&[code, 0x01, 0x05], |m| m.cpu.r[5] = 0, Stop::DivideByZero);
    }
    let lowest_by_minus_1 = |m: &mut Machine| {
        set_w(m, 1, 0x8000);
        m.cpu.r[5] = 0xFF;
    };
    stops(&[0x93, 0x01, 0x05], lowest_by_minus_1, Stop::QuotientTooLarge);
}

#[test]
fn addresses_past_the_end_stop() {
    let near_the_end = |m: &mut Machine| set_w(m, 3, 0xFFFE);
    for code in [0x14, 0x24] {
        stops(&[code, 0x03, 5], near_the_end, Stop::AddressTooLarge); // ld r0, [w3+5]
    }
    for code in [0x17, 0x27] {
        stops(&[code, 0x30, 5], near_the_end, Stop::AddressTooLarge); // st [w3+5], r0
    }
    stops(&[0x22, 0, 0xFF, 0xFF], |_| {}, Stop::AddressTooLarge); // ldw w0, [$FFFF]
    stops(&[0x25, 0, 0xFF, 0xFF], |_| {}, Stop::AddressTooLarge); // stw [$FFFF], w0
}

#[test]
fn code_cannot_run_from_the_sprite_table_up() {
    let mut m = machine(&[0xA0, 0x00, 0xF0]); // jmp $F000
    m.step().unwrap();
    assert_eq!(m.step().unwrap_err().reason, Stop::RanOutsideCode(0xF000));

    // An instruction that starts in work RAM may not continue into the sprite table.
    let mut m = machine(&[0xA0, 0xFF, 0xEF]); // jmp $EFFF
    poke(&mut m, 0xEFFF, &[0x18, 0x00]); // push r0
    m.step().unwrap();
    assert_eq!(m.step().unwrap_err().reason, Stop::RanOutsideCode(0xF000));

    // One that just fits is fine.
    let mut m = machine(&[0xA0, 0xFF, 0xEF]);
    poke(&mut m, 0xEFFF, &[0x01]); // nop
    m.step().unwrap();
    m.step().unwrap();
}

#[test]
fn far_calls_must_reach_a_real_bank() {
    let bad = |bank, address| Stop::FarCall { bank, address };
    stops(&[0xA5, 4, 0x00, 0x40], |_| {}, bad(4, 0x4000));
    stops(&[0xA5, 1, 0xFF, 0x3F], |_| {}, bad(1, 0x3FFF));
    stops(&[0xA5, 1, 0x00, 0x80], |_| {}, bad(1, 0x8000));
    let target = |m: &mut Machine| {
        m.cpu.r[0] = 9;
        set_w(m, 1, 0x4000);
    };
    stops(&[0xA6, 0x01], target, bad(9, 0x4000));
    let return_address = |m: &mut Machine| {
        m.cpu.sp = 0xEFFD;
        poke(m, 0xEFFD, &[9, 0x50, 0x00]);
    };
    stops(&[0xA7], return_address, bad(9, 0x0050));
}

#[test]
fn the_stack_stops_before_the_variables() {
    for (code, bytes) in
        [(&[0x18, 0][..], 1), (&[0x28, 0], 2), (&[0xA2, 0, 1], 2), (&[0xA3, 1], 2), (&[0xA5, 1, 0, 0x40], 3)]
    {
        stops(code, |m| m.cpu.sp = STACK_LIMIT + bytes - 1, Stop::StackFull);
        let mut m = machine(code);
        m.cpu.sp = STACK_LIMIT + bytes;
        m.step().unwrap();
        assert_eq!(m.cpu.sp, STACK_LIMIT, "the last free byte can be used");
    }
}

#[test]
fn popping_too_much_stops() {
    for (code, bytes) in [(&[0x19, 0][..], 1), (&[0x29, 0], 2), (&[0xA4], 2), (&[0xA7], 3), (&[0xA8], 3)] {
        stops(code, |m| m.cpu.sp = 0xF000 - bytes + 1, Stop::StackEmpty);
    }
}

#[test]
fn return_from_interrupt_checks_the_flags() {
    for flags in [0b1000_0000, 0b0100_0000, 0b1010_0000] {
        let popped = |m: &mut Machine| {
            m.cpu.sp = 0xEFFD;
            poke(m, 0xEFFD, &[flags, 0x40, 0x00]);
        };
        stops(&[0xA8], popped, Stop::SavedFlags(flags));
    }
}

#[test]
fn wait_needs_an_interrupt_that_can_happen() {
    stops(&[0x05], |_| {}, Stop::WaitForever);
    stops(&[0x05], |m| m.cpu.interrupts = true, Stop::WaitForever);
    // INT_ENABLE is on, but `ei` has not run.
    let mut m = machine(&[0x11, 0, 1, 0x15, 0, 0x80, 0xFC, 0x05]);
    m.step().unwrap();
    m.step().unwrap();
    assert_eq!(m.step().unwrap_err().reason, Stop::WaitForever);
}

#[test]
fn an_interrupt_needs_a_handler() {
    // mov r0, #1 / st [INT_ENABLE], r0 / ei / wait
    let mut rom = rom(&[0x11, 0, 1, 0x15, 0, 0x80, 0xFC, 0x03, 0x05]);
    rom[2..4].fill(0);
    let report = boot(rom).run_frames(1).unwrap_err();
    assert_eq!(report.reason, Stop::NoHandler("vertical blank"));
}

/// `st [address], r0`, `stw [address], w0`, `ld` and `ldw`.
fn with_address(code: u8, address: u16) -> [u8; 4] {
    let [low, high] = address.to_le_bytes();
    [code, 0, low, high]
}

#[test]
fn rom_cannot_be_written() {
    for address in [0x0000, 0x3FFF, 0x4000, 0x7FFF] {
        stops(&with_address(0x15, address), |_| {}, Stop::WriteToRom(address));
        stops(&with_address(0x25, address), |_| {}, Stop::WriteToRom(address));
    }
}

/// Every address in the register page either works or stops, as docs/SPEC.md lists.
#[test]
fn every_register_address_is_accounted_for() {
    use Stop::{BadValue, NeedsWord, ReadOnly, Unmapped, WriteOnly};
    for address in 0xFC00..=0xFFFF {
        let (load, store) = match address {
            0xFC40 | 0xFC42 | 0xFC43 | 0xFC84 | 0xFC89 => (Ok(()), Err(ReadOnly(address))),
            0xFD00..=0xFD3F if address % 16 <= 14 => (Ok(()), Err(ReadOnly(address))),
            0xFE00..=0xFE5F if address % 16 <= 12 => (Ok(()), Ok(())),
            0xFE00..=0xFE5F if address % 16 == 13 => (Ok(()), Err(ReadOnly(address))),
            0xFE60..=0xFE7F if address % 16 <= 10 => (Ok(()), Ok(())),
            0xFE60..=0xFE7F if address % 16 <= 12 => (Ok(()), Err(ReadOnly(address))),
            0xFE80 | 0xFE81 => (Ok(()), Ok(())),
            0xFC41 | 0xFC80 => (Ok(()), Ok(())),
            0xFC00..=0xFC3F if address % 16 <= 7 => (Ok(()), Ok(())),
            // WIDTH and HEIGHT cannot be 0, the value of r0 here.
            0xFC00..=0xFC3F if address % 16 <= 9 => (Ok(()), Err(BadValue { address, value: 0 })),
            0xFC82 | 0xFC83 => (Err(WriteOnly(address)), Err(NeedsWord(0xFC82))),
            0xFC86 | 0xFC87 => (Err(WriteOnly(address)), Err(NeedsWord(0xFC86))),
            0xFC88 => (Err(WriteOnly(address)), Ok(())),
            _ => (Err(Unmapped(address)), Err(Unmapped(address))),
        };
        for (code, expected) in [(0x12, load), (0x15, store)] {
            let code = with_address(code, address);
            match expected {
                Ok(()) => machine(&code).step().unwrap(),
                Err(reason) => stops(&code, |m| m.cpu.r[0] = 0, reason),
            }
        }
    }
}

#[test]
fn registers_reject_values_they_do_not_list() {
    let set = |value| move |m: &mut Machine| m.cpu.r[0] = value;
    let bad = |address, value| Stop::BadValue { address, value };
    stops(&with_address(0x15, 0xFC41), set(160), bad(0xFC41, 160));
    stops(&with_address(0x15, 0xFC80), set(4), bad(0xFC80, 4));
    for channel in (0xFE00..0xFE60).step_by(16) {
        stops(&with_address(0x15, channel), set(2), bad(channel, 2));
        stops(&with_address(0x15, channel + 1), set(6), bad(channel + 1, 6));
        stops(&with_address(0x15, channel + 3), set(128), bad(channel + 3, 128));
    }
    stops(&with_address(0x15, 0xFE60), set(2), bad(0xFE60, 2));
    for layer in [0xFC00, 0xFC10, 0xFC20, 0xFC30] {
        stops(&with_address(0x15, layer), set(3), bad(layer, 3));
        for size in [layer + 8, layer + 9] {
            stops(&with_address(0x15, size), set(0), bad(size, 0));
            stops(&with_address(0x15, size), set(129), bad(size, 129));
        }
    }
}

#[test]
fn a_word_access_checks_both_halves_first() {
    // LINE_TARGET can be written but FRAME after it cannot.
    stops(&with_address(0x25, 0xFC41), |m| set_w(m, 0, 5), Stop::ReadOnly(0xFC42));
    // The palette can be written, but not a mode of 161 after it.
    stops(&with_address(0x25, 0xFBFF), |_| {}, Stop::BadValue { address: 0xFC00, value: 0xA1 });
    // RANDOM must not move on when the byte after it cannot be read.
    stops(&with_address(0x22, 0xFC84), |_| {}, Stop::Unmapped(0xFC85));
    stops(&with_address(0x25, 0xFC87), |_| {}, Stop::NeedsWord(0xFC86));
}

#[test]
fn the_report_can_be_read_by_a_person() {
    let mut m = machine(&[0x01, 0x92, 0x01, 0x05]);
    m.step().unwrap();
    assert_eq!(
        m.step().unwrap_err().to_string(),
        "stopped: divided by 0\n\
         at $0041, bank 0: div w0, w1, r5\n\
         r0=$00 r1=$00 r2=$00 r3=$00 r4=$00 r5=$00 r6=$00 r7=$00 PC=$0041 SP=$F000 bank=0 flags=-----"
    );
}

#[test]
fn bad_cartridges_do_not_start() {
    let load = |change: fn(&mut Vec<u8>)| {
        let mut rom = rom(&[]);
        change(&mut rom);
        Cart::load(rom).map(|_| ()).unwrap_err()
    };
    assert_eq!(load(|rom| rom.clear()), CartError::Size(0));
    assert_eq!(load(|rom| rom.push(0)), CartError::Size(0x1_0001));
    assert_eq!(load(|rom| rom[8] = b's'), CartError::Magic);
    assert_eq!(load(|rom| rom[0x0C] = 2), CartError::Version(2));
    assert_eq!(load(|rom| rom[0x0D] = 0), CartError::BankCount { header: 1, actual: 4 });
    assert_eq!(load(|rom| rom[0] = 0x3F), CartError::Vector { name: "reset", address: 0x3F });
    assert_eq!(load(|rom| rom[..2].fill(0)), CartError::Vector { name: "reset", address: 0 });
    assert_eq!(load(|rom| rom[3] = 0x40), CartError::Vector { name: "vblank", address: 0x4000 });
    assert_eq!(load(|rom| rom[5] = 0x80), CartError::Vector { name: "line", address: 0x8000 });
    assert_eq!(load(|rom| rom[7] = 0x7F), CartError::StackLimit(0x7FF0));
    assert_eq!(load(|rom| rom[0x18] = b'T'), CartError::Id);
    assert_eq!(load(|rom| rom[0x1F] = b'x'), CartError::Id);
    assert_eq!(load(|rom| rom[0x20..0x24].fill(0)), CartError::Title);
    assert_eq!(load(|rom| rom[0x20] = 0xFF), CartError::Title);
}

#[test]
fn code_runs_in_the_window_and_in_work_ram() {
    let mut rom = rom(&[0xA5, 3, 0x10, 0x40]); // callf 3:$4010
    put(&mut rom, 3, 0x4010, &[0x11, 0, 7, 0xA7]); // mov r0, #7 / retf
    let mut m = boot(rom);
    for _ in 0..3 {
        m.step().unwrap();
    }
    assert_eq!((m.cpu.r[0], m.cpu.pc, m.cpu.bank), (7, START + 4, 0));

    let mut m = machine(&[0xA0, 0x00, 0x80]); // jmp $8000
    poke(&mut m, 0x8000, &[0x11, 0, 9]); // mov r0, #9
    m.step().unwrap();
    m.step().unwrap();
    assert_eq!(m.cpu.r[0], 9);
}
