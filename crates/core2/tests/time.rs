//! Lines, frames, interrupts, sleeping and the registers of the hardware.

mod common;

use common::{LINE, STACK, START, VBLANK, boot, machine, poke, put, rom, set_p};
use slime_core2::machine::Sleep;
use slime_core2::{Machine, SAVE_SIZE};

const LINE_CYCLES: u64 = 1280;
const FRAME_CYCLES: u64 = 320 * LINE_CYCLES;
const VBLANK_START: u64 = 240 * LINE_CYCLES;

const WAIT: [u8; 2] = [0x05, 0];
const VSYNC: [u8; 2] = [0x06, 0];
const NOP: [u8; 2] = [0x01, 0];
const RETI: [u8; 2] = [0xC5, 0];
/// `add r7, #1`
const COUNT: [u8; 4] = [0x50, 0x70, 1, 0];

/// Turn interrupts on (bit 0 vertical blank, bit 1 line) and run `ei`. This is 22 bytes.
fn enable(interrupts: u8, line_target: u16) -> Vec<u8> {
    let [low, high] = line_target.to_le_bytes();
    #[rustfmt::skip]
    let code = [
        0x11, 0, low, high,         // mov r0, #line_target
        0x15, 0, 2, 0, 0xFF, 0,     // stw [LINE_TARGET], r0
        0x11, 0, interrupts, 0,     // mov r0, #interrupts
        0x15, 0, 6, 0, 0xFF, 0,     // stw [INT_ENABLE], r0
        0x03, 0,                    // ei
    ];
    code.to_vec()
}

const AFTER_ENABLE: u32 = START + 22;

/// A machine that enables interrupts and then runs `code`, with these handlers.
fn interrupted(enabled: Vec<u8>, code: &[&[u8]], vblank: &[&[u8]], line: &[&[u8]]) -> Machine {
    let mut rom = rom(&[&enabled, &code.concat()[..]].concat());
    put(&mut rom, VBLANK, &vblank.concat());
    put(&mut rom, LINE, &line.concat());
    boot(rom)
}

fn step(m: &mut Machine, times: usize) {
    for _ in 0..times {
        m.step().unwrap_or_else(|report| panic!("{report}"));
    }
}

/// Step until the program counter is at `pc`.
fn run_to(m: &mut Machine, pc: u32) {
    for _ in 0..1_000_000 {
        if m.cpu.pc == pc && m.cpu.sleep == Sleep::Awake {
            return;
        }
        step(m, 1);
    }
    panic!("never reached ${pc:06X}");
}

#[test]
fn reset_matches_the_specification() {
    let m = boot(rom(&NOP));
    assert_eq!((m.cpu.r, m.cpu.pc, m.cpu.sp), ([0; 16], START, STACK));
    assert_eq!(m.cpu.flags, common::flags(""));
    assert!(!m.cpu.interrupts);
    assert_eq!((m.line(), m.frame(), m.cycles()), (0, 0, 0));
    for region in [0x80_0000..0x88_0000, 0x90_0000..0xB0_0000, 0xC0_0000..0xC0_8000, 0xD0_0000..0xD0_6000] {
        assert!(region.into_iter().all(|address| m.peek(address) == Some(0)));
    }
}

#[test]
fn line_and_frame_registers_follow_the_cycles() {
    let mut m = machine(&[0xC0, 0, START as u8, 0, 0, 0]); // jmp to itself, 3 cycles
    while m.cycles() < 2 * FRAME_CYCLES + 5000 {
        assert_eq!(u64::from(m.line()), m.cycles() / LINE_CYCLES % 320);
        assert_eq!(u64::from(m.frame()), m.cycles() / FRAME_CYCLES);
        step(&mut m, 1);
    }
}

#[test]
fn registers_read_the_time_at_the_instructions_first_cycle() {
    // vsync / ldw r1, [LINE] / vsync / ldp p1, [LINE_TARGET], whose second word is FRAME
    let code = [&VSYNC[..], &[0x12, 0x10, 0, 0, 0xFF, 0], &VSYNC, &[0x32, 0x10, 2, 0, 0xFF, 0]].concat();
    let mut m = machine(&code);
    run_to(&mut m, START + 8);
    assert_eq!(m.cpu.r[1], 240);
    run_to(&mut m, START + 16);
    assert_eq!((m.cpu.r[2], m.cpu.r[3]), (0, 1));
}

#[test]
fn vsync_wakes_at_vertical_blank_with_interrupts_off() {
    let mut m = machine(&[VSYNC; 3].concat());
    for frame in 0..3u64 {
        run_to(&mut m, START + 2 + 2 * frame as u32);
        assert_eq!(m.cycles(), frame * FRAME_CYCLES + VBLANK_START);
    }
}

#[test]
fn a_frame_that_runs_late_drops_to_the_next_one() {
    #[rustfmt::skip]
    let mut m = machine(&[
        0x06, 0,                    // vsync
        0x31, 0x30, 0x60, 0xEA, 0, 0, // movp p3, #60000: 7 cycles each is just over a frame
        0x89, 0x30, 1, 0, 0, 0,     // subp p3, #1
        0x01, 0,                    // nop
        0xD1, 0, 0x88, 0, 0, 0,     // jne to the subp
        0x06, 0, 0x01, 0,           // vsync / nop
    ]);
    run_to(&mut m, START + 24);
    assert_eq!(m.cycles(), 2 * FRAME_CYCLES + VBLANK_START);
}

#[test]
fn wait_sleeps_until_an_interrupt_has_been_handled() {
    let mut m = interrupted(enable(1, 0), &[&WAIT, &NOP], &[&RETI], &[]);
    run_to(&mut m, AFTER_ENABLE);
    let before = m.cycles();
    step(&mut m, 1);
    assert_eq!((m.cpu.sleep, m.cycles()), (Sleep::UntilInterrupt, before + 1));
    run_to(&mut m, AFTER_ENABLE + 2);
    assert_eq!(m.cycles(), VBLANK_START + 5 + 4);
}

#[test]
fn an_interrupt_saves_and_restores_everything_it_uses() {
    // sub r1, r1 (sets Z) / wait, and a handler of add r0, #$FFFF (sets C, clears Z) / reti
    let mut m = interrupted(enable(1, 0), &[&[0x42, 0x11], &WAIT], &[&[0x50, 0, 0xFF, 0xFF], &RETI], &[]);
    run_to(&mut m, VBLANK);
    assert_eq!(m.cycles(), VBLANK_START + 5);
    assert_eq!((m.cpu.sp, m.cpu.interrupts), (STACK - 6, false));
    // Pushed: flags (Z and I), then the address after `wait`.
    let after_wait = AFTER_ENABLE + 4;
    let pushed: Vec<_> = (STACK - 6..STACK).map(|address| m.peek(address).unwrap()).collect();
    assert_eq!(pushed, [0b1_0001, 0, after_wait as u8, 0, 0, 0]);
    step(&mut m, 2);
    assert_eq!((m.cpu.pc, m.cpu.sp, m.cpu.interrupts), (after_wait, STACK, true));
    assert_eq!(m.cpu.flags, common::flags("Z"));
}

#[test]
fn the_line_interrupt_comes_at_its_lines_first_cycle() {
    for line in [1, 63, 239, 240, 319, 0] {
        let mut m = interrupted(enable(2, line), &[&WAIT], &[], &[]);
        run_to(&mut m, LINE);
        // Line 0 of the first frame had already begun when the interrupt was turned on.
        let start = if line == 0 { FRAME_CYCLES } else { u64::from(line) * LINE_CYCLES };
        assert_eq!(m.cycles(), start + 5, "line {line}");
    }
}

#[test]
fn vertical_blank_goes_first_when_both_are_due() {
    let mut m = interrupted(enable(3, 240), &[&WAIT], &[&RETI], &[]);
    run_to(&mut m, VBLANK);
    run_to(&mut m, LINE);
    assert_eq!(m.cycles(), VBLANK_START + 5 + 4 + 5);
}

#[test]
fn a_held_off_interrupt_runs_once_when_allowed() {
    // di / vsync / vsync / ei / nop / nop
    let code = [&[0x04, 0][..], &VSYNC, &VSYNC, &[0x03, 0], &NOP, &NOP];
    let mut m = interrupted(enable(1, 0), &code, &[&COUNT, &RETI], &[]);
    let end = AFTER_ENABLE + 12;
    run_to(&mut m, end - 4);
    assert_eq!(m.cpu.r[7], 0, "`ei` itself finishes first");
    run_to(&mut m, end);
    assert_eq!(m.cpu.r[7], 1);
}

#[test]
fn turning_an_interrupt_off_drops_it() {
    #[rustfmt::skip]
    let code = [
        0x04, 0, 0x06, 0,           // di / vsync: the interrupt is now waiting
        0x11, 0, 0, 0,              // mov r0, #0
        0x15, 0, 6, 0, 0xFF, 0,     // stw [INT_ENABLE], r0
        0x03, 0, 0x01, 0, 0x01, 0,  // ei / nop / nop
    ];
    let mut m = interrupted(enable(1, 0), &[&code], &[], &[]); // the handler is `brk`, so reaching it would panic
    run_to(&mut m, AFTER_ENABLE + 20);
}

#[test]
fn an_interrupt_needs_a_handler() {
    let mut bytes = rom(&[&enable(1, 0)[..], &WAIT].concat());
    put(&mut bytes, 0x04, &[0; 4]);
    let mut m = boot(bytes);
    let report = m.run_frames(1).unwrap_err();
    assert_eq!(report.reason, slime_core2::Stop::NoHandler("vertical blank"));
    // The same mistake with nothing turned on at all.
    let mut m = machine(&[0x03, 0, 0x05, 0]);
    assert_eq!(m.run_frames(1).unwrap_err().reason, slime_core2::Stop::WaitForever);
}

#[test]
fn vsync_with_the_vblank_interrupt_runs_the_handler_first() {
    let mut m = interrupted(enable(1, 0), &[&VSYNC, &NOP], &[&RETI], &[]);
    run_to(&mut m, VBLANK);
    run_to(&mut m, AFTER_ENABLE + 2);
    assert_eq!(m.cycles(), VBLANK_START + 5 + 4);
}

#[test]
fn vsync_sleeps_on_after_a_line_interrupt() {
    // vsync / nop / jmp to the vsync
    let code = [&VSYNC[..], &NOP, &[0xC0, 0, AFTER_ENABLE as u8, 0, 0, 0]];
    let mut m = interrupted(enable(2, 50), &code, &[], &[&COUNT, &RETI]);
    for frame in 0..4 {
        run_to(&mut m, AFTER_ENABLE + 2);
        assert_eq!(m.cycles(), frame * FRAME_CYCLES + VBLANK_START);
        assert_eq!(u64::from(m.cpu.r[7]), frame + 1);
        step(&mut m, 1);
    }
}

/// The case that the two extra bits in the pushed flags exist for.
#[test]
fn vsync_ends_if_vertical_blank_began_during_a_line_handler() {
    // mov r7, #400 / sub r7, #1 / jne / reti: 5 cycles × 400, so past line 240.
    let slow = [&[0x11, 0x70, 0x90, 0x01][..], &[0x52, 0x70, 1, 0], &[0xD1, 0, 0x04, 0x20, 0, 0], &RETI];
    let mut m = interrupted(enable(2, 239), &[&VSYNC, &NOP], &[], &slow);
    run_to(&mut m, AFTER_ENABLE + 2);
    assert!(m.cycles() > VBLANK_START && m.cycles() < FRAME_CYCLES, "woke in the same frame");
}

#[test]
fn run_frames_stops_at_the_start_of_a_frame() {
    let mut m = machine(&[0xC0, 0, START as u8, 0, 0, 0]);
    for frames in [1, 3] {
        let before = m.frame();
        m.run_frames(frames).unwrap();
        assert_eq!((u64::from(m.frame() - before), m.line()), (frames, 0));
    }
}

#[test]
fn random_and_seed() {
    let read = |m: &mut Machine| {
        m.cpu.pc = START;
        step(m, 1);
        m.cpu.r[1]
    };
    // ldw r1, [RANDOM] / stw [SEED], r1
    let mut m = machine(&[0x12, 0x10, 8, 0, 0xFF, 0, 0x15, 1, 0x0A, 0, 0xFF, 0]);
    assert_eq!([(); 4].map(|()| read(&mut m)), [0x3C6E, 0x4750, 0xD1CC, 0xAAF9]);
    m.cpu.pc = START + 6;
    m.cpu.r[1] = 0x1234;
    step(&mut m, 1);
    assert_eq!([(); 4].map(|()| read(&mut m)), [0xAF68, 0xA99A, 0x2FA5, 0x6578]);
}

#[test]
fn the_log_collects_characters() {
    let write = |character| [0x11, 0, character, 0, 0x15, 0, 0x0C, 0, 0xFF, 0]; // mov r0, #x / stw [LOG], r0
    let mut m = machine(&[write(b'H'), write(b'i')].concat());
    step(&mut m, 4);
    assert_eq!(m.log(), b"Hi");
}

#[test]
fn saves_are_kept_and_noticed() {
    let mut m = machine(&[0x26, 0, 0xFF, 0x7F, 0xC0, 0, 0x26, 0, 0, 0, 0x80, 0]); // stb [$C07FFF], r0 / stb [$800000], r0
    let mut save = vec![0; SAVE_SIZE];
    save[3] = 7;
    m.load_save(&save);
    assert_eq!(m.peek(0xC0_0003), Some(7));
    assert!(!m.take_save_changed());
    step(&mut m, 1);
    save[0x7FFF] = 0xA0;
    assert!(m.save() == save);
    assert!(m.take_save_changed());
    step(&mut m, 1);
    assert!(!m.take_save_changed());
}

#[test]
fn code_can_change_itself_in_work_ram() {
    // stw [p1+2], r4 changes the number in the `mov` that follows.
    let mut m = machine(&[]);
    poke(&mut m, 0x80_0000, &[0x17, 0x14, 2, 0, 0x11, 0x50, 0, 0]);
    set_p(&mut m, 1, 0x80_0004);
    m.cpu.pc = 0x80_0000;
    step(&mut m, 2);
    assert_eq!(m.cpu.r[5], 0xA4A4);
}
