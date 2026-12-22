//! Lines, frames, interrupts and sleeping.

mod common;

use common::{LINE, START, VBLANK, boot, machine, poke, put, rom, set_w, w};
use slime_core::Machine;
use slime_core::machine::Sleep;

const LINE_CYCLES: u64 = 1024;
const FRAME_CYCLES: u64 = 160 * LINE_CYCLES;
const VBLANK_START: u64 = 128 * LINE_CYCLES;

/// Turn interrupts on (bit 0 vertical blank, bit 1 line) and run `ei`.
fn enable(interrupts: u8, line_target: u8) -> [u8; 15] {
    #[rustfmt::skip]
    let code = [
        0x11, 0, line_target,   // mov r0, #line_target
        0x15, 0, 0x41, 0xFC,    // st [LINE_TARGET], r0
        0x11, 0, interrupts,    // mov r0, #interrupts
        0x15, 0, 0x80, 0xFC,    // st [INT_ENABLE], r0
        0x03,                   // ei
    ];
    code
}

fn step(m: &mut Machine, times: usize) {
    for _ in 0..times {
        m.step().unwrap_or_else(|report| panic!("{report}"));
    }
}

/// Step until the program counter is at `pc`.
fn run_to(m: &mut Machine, pc: u16) {
    for _ in 0..1_000_000 {
        if m.cpu.pc == pc && m.cpu.sleep == Sleep::Awake {
            return;
        }
        step(m, 1);
    }
    panic!("never reached ${pc:04X}");
}

#[test]
fn reset_matches_the_specification() {
    let m = machine(&[0x01]);
    assert_eq!((m.cpu.r, m.cpu.pc, m.cpu.sp, m.cpu.bank), ([0; 8], START, 0xF000, 0));
    assert!(!m.cpu.interrupts);
    assert_eq!((m.line(), m.frame(), m.cycles()), (0, 0, 0));
    assert!((0x8000..0xF800).all(|address| m.peek(address) == Some(0)));
    let color = |index: u16| [0, 1, 2, 3].map(|i| m.peek(0xF800 + index * 4 + i).unwrap());
    assert_eq!(color(0), [0, 0, 0, 0]);
    assert_eq!(color(208), [255, 135, 0, 0]);
}

#[test]
fn line_and_frame_registers_follow_the_cycles() {
    let mut m = machine(&[0xA0, 0x40, 0x00]); // jmp to itself, 3 cycles
    while m.cycles() < 2 * FRAME_CYCLES + 5000 {
        assert_eq!(u64::from(m.line()), m.cycles() / LINE_CYCLES % 160);
        assert_eq!(u64::from(m.frame()), m.cycles() / FRAME_CYCLES);
        step(&mut m, 1);
    }
}

#[test]
fn registers_read_the_time_at_the_instructions_first_cycle() {
    let mut m = machine(&[0x06, 0x12, 1, 0x40, 0xFC, 0x06, 0x22, 1, 0x42, 0xFC]); // vsync / ld r1, [LINE] / vsync / ldw w1, [FRAME]
    run_to(&mut m, START + 5);
    assert_eq!(m.cpu.r[1], 128);
    run_to(&mut m, START + 10);
    assert_eq!(w(&m, 1), 1);
}

#[test]
fn vsync_wakes_at_vertical_blank_with_interrupts_off() {
    let mut m = machine(&[0x06, 0x06, 0x06]);
    for frame in 0..3u64 {
        run_to(&mut m, START + 1 + frame as u16);
        assert_eq!(m.cycles(), frame * FRAME_CYCLES + VBLANK_START);
    }
}

#[test]
fn a_frame_that_runs_late_drops_to_the_next_one() {
    #[rustfmt::skip]
    let mut m = machine(&[
        0x06,                   // vsync
        0x21, 3, 0xCC, 0x5B,    // movw w3, #23500: 7 cycles each, just over a frame
        0x81, 3, 1, 0,          // subw w3, #1
        0xB1, 0x45, 0x00,       // jne to the subw
        0x06, 0x01,             // vsync / nop
    ]);
    run_to(&mut m, START + 13);
    assert_eq!(m.cycles(), 2 * FRAME_CYCLES + VBLANK_START);
}

#[test]
fn an_interrupt_saves_and_restores_everything_it_uses() {
    let mut code = enable(1, 0).to_vec();
    code.extend([0x32, 0x11, 0x05]); // sub r1, r1 (sets Z) / wait
    let mut rom = rom(&code);
    put(&mut rom, 0, VBLANK, &[0x40, 0, 0xFF, 0xA8]); // add r0, #255 (sets C, clears Z) / reti
    let mut m = boot(rom);
    run_to(&mut m, VBLANK);
    assert_eq!(m.cycles(), VBLANK_START + 5);
    assert_eq!((m.cpu.sp, m.cpu.interrupts), (0xEFFD, false));
    // Pushed: flags (Z and I), then the address after `wait`, high byte last.
    let after_wait = START + code.len() as u16;
    let [low, high] = after_wait.to_le_bytes();
    assert_eq!([0xEFFD, 0xEFFE, 0xEFFF].map(|a| m.peek(a)), [Some(0b1_0001), Some(low), Some(high)]);
    step(&mut m, 2);
    assert_eq!((m.cpu.pc, m.cpu.sp, m.cpu.interrupts), (after_wait, 0xF000, true));
    assert!(m.cpu.flags.z && !m.cpu.flags.c);
}

#[test]
fn the_line_interrupt_comes_at_its_lines_first_cycle() {
    for line in [1, 63, 127, 128, 159, 0] {
        let mut code = enable(2, line).to_vec();
        code.push(0x05); // wait
        let mut m = machine(&code);
        run_to(&mut m, LINE);
        // Line 0 of the first frame had already begun when the interrupt was turned on.
        let start = if line == 0 { FRAME_CYCLES } else { u64::from(line) * LINE_CYCLES };
        assert_eq!(m.cycles(), start + 5, "line {line}");
    }
}

#[test]
fn vertical_blank_goes_first_when_both_are_due() {
    let mut code = enable(3, 128).to_vec();
    code.push(0x05);
    let mut rom = rom(&code);
    put(&mut rom, 0, VBLANK, &[0xA8]);
    let mut m = boot(rom);
    run_to(&mut m, VBLANK);
    run_to(&mut m, LINE);
    assert_eq!(m.cycles(), VBLANK_START + 5 + 4 + 5);
}

#[test]
fn a_held_off_interrupt_runs_once_when_allowed() {
    // Interrupts on, then di, two vertical blanks, ei, nop.
    let mut code = enable(1, 0).to_vec();
    code.extend([0x04, 0x06, 0x06, 0x03, 0x01, 0x01]); // di / vsync / vsync / ei / nop / nop
    let mut rom = rom(&code);
    put(&mut rom, 0, VBLANK, &[0x40, 7, 1, 0xA8]); // add r7, #1 / reti
    let mut m = boot(rom);
    let end = START + code.len() as u16;
    run_to(&mut m, end - 2);
    assert_eq!(m.cpu.r[7], 0, "`ei` itself finishes first");
    run_to(&mut m, end);
    assert_eq!(m.cpu.r[7], 1);
}

#[test]
fn turning_an_interrupt_off_drops_it() {
    let mut code = enable(1, 0).to_vec();
    #[rustfmt::skip]
    code.extend([
        0x04, 0x06,             // di / vsync: the interrupt is now waiting
        0x11, 0, 0,             // mov r0, #0
        0x15, 0, 0x80, 0xFC,    // st [INT_ENABLE], r0
        0x03, 0x01, 0x01,       // ei / nop / nop
    ]);
    let mut m = machine(&code); // the handler is `brk`, so reaching it would panic
    run_to(&mut m, START + code.len() as u16);
}

#[test]
fn vsync_with_the_vblank_interrupt_runs_the_handler_first() {
    let mut code = enable(1, 0).to_vec();
    code.extend([0x06, 0x01]); // vsync / nop
    let mut rom = rom(&code);
    put(&mut rom, 0, VBLANK, &[0xA8]);
    let mut m = boot(rom);
    run_to(&mut m, VBLANK);
    run_to(&mut m, START + 16);
    assert_eq!(m.cycles(), VBLANK_START + 5 + 4);
}

#[test]
fn vsync_sleeps_on_after_a_line_interrupt() {
    let mut code = enable(2, 50).to_vec();
    code.extend([0x06, 0x01, 0xA0, 0x4F, 0x00]); // vsync / nop / jmp to the vsync
    let mut rom = rom(&code);
    put(&mut rom, 0, LINE, &[0x40, 7, 1, 0xA8]); // add r7, #1 / reti
    let mut m = boot(rom);
    for frame in 0..4 {
        run_to(&mut m, START + 16);
        assert_eq!(m.cycles(), frame * FRAME_CYCLES + VBLANK_START);
        assert_eq!(u64::from(m.cpu.r[7]), frame + 1);
        step(&mut m, 1);
    }
}

/// The case that the two extra bits in the pushed flags exist for.
#[test]
fn vsync_ends_if_vertical_blank_began_during_a_line_handler() {
    let mut code = enable(2, 127).to_vec();
    code.extend([0x06, 0x01]);
    let mut rom = rom(&code);
    // movw w3, #400 / subw w3, #1 / jne / reti: about 7 cycles × 400, so past line 128.
    put(&mut rom, 0, LINE, &[0x21, 3, 0x90, 0x01, 0x81, 3, 1, 0, 0xB1, 0x04, 0x20, 0xA8]);
    let mut m = boot(rom);
    run_to(&mut m, START + 16);
    assert!(m.cycles() > VBLANK_START && m.cycles() < FRAME_CYCLES, "woke in the same frame");
}

#[test]
fn a_far_call_in_a_handler_leaves_the_bank_alone() {
    let mut rom = rom(&[0xA5, 1, 0x00, 0x40]); // callf 1:$4000
    let mut code = enable(1, 0).to_vec();
    code.extend([0x05, 0xA7]); // wait / retf
    put(&mut rom, 1, 0x4000, &code);
    put(&mut rom, 0, VBLANK, &[0xA5, 2, 0x00, 0x40, 0xA8]); // callf 2:$4000 / reti
    put(&mut rom, 2, 0x4000, &[0xA7]); // retf
    let mut m = boot(rom);
    run_to(&mut m, VBLANK);
    run_to(&mut m, 0x4000 + 16);
    assert_eq!(m.cpu.bank, 1);
    step(&mut m, 1);
    assert_eq!((m.cpu.bank, m.cpu.pc, m.cpu.sp), (0, START + 4, 0xF000));
}

#[test]
fn random_and_seed() {
    let read = |m: &mut Machine| {
        m.cpu.pc = START;
        step(m, 1);
        m.cpu.r[1]
    };
    let mut m = machine(&[0x12, 1, 0x84, 0xFC, 0x25, 1, 0x86, 0xFC]); // ld r1, [RANDOM] / stw [SEED], w1
    assert_eq!([(); 4].map(|()| read(&mut m)), [0x3C, 0x47, 0xD1, 0xAA]);
    m.cpu.pc = START + 4;
    set_w(&mut m, 1, 0x1234);
    step(&mut m, 1);
    assert_eq!([(); 4].map(|()| read(&mut m)), [0xAF, 0xA9, 0x2F, 0x65]);
}

#[test]
fn the_log_collects_characters() {
    let mut m = machine(&[0x11, 0, b'H', 0x15, 0, 0x88, 0xFC, 0x11, 0, b'i', 0x15, 0, 0x88, 0xFC]);
    step(&mut m, 4);
    assert_eq!(m.log(), b"Hi");
}

#[test]
fn sprites_and_palette_are_ordinary_memory() {
    let mut m = machine(&[0x25, 0, 0x00, 0xF0, 0x22, 1, 0xFE, 0xFB]); // stw [$F000], w0 / ldw w1, [$FBFE]
    set_w(&mut m, 0, 0x1234);
    poke(&mut m, 0xFBFE, &[0x78, 0x56]);
    step(&mut m, 2);
    assert_eq!((m.peek(0xF000), m.peek(0xF001)), (Some(0x34), Some(0x12)));
    assert_eq!(w(&m, 1), 0x5678);
}
