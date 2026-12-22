//! The controller ports, as a game reads them.

mod common;

use common::{START, machine};
use slime_core::Machine;

const RIGHT: u16 = 8;
const A: u16 = 16;
const START_BUTTON: u16 = 1 << 10;

/// Every register of a port, read by the CPU with `ld r0, [address]`.
fn port(m: &Machine, port: u16) -> [u8; 15] {
    std::array::from_fn(|at| {
        let mut m = m.clone();
        let [low, high] = (0xFD00 + port * 16 + at as u16).to_le_bytes();
        for (address, byte) in (0x8000..).zip([0x12, 0, low, high]) {
            m.poke(address, byte);
        }
        m.cpu.pc = 0x8000;
        m.step().unwrap();
        m.cpu.r[0]
    })
}

/// `jmp` to itself.
fn idle() -> Machine {
    machine(&[0xA0, START as u8, 0])
}

const EMPTY: [u8; 15] = [0; 15];

#[test]
fn input_changes_only_when_vertical_blank_starts() {
    let mut m = idle();
    m.set_pad(0, Some(RIGHT));
    while m.line() < 127 {
        m.step().unwrap();
    }
    assert_eq!(port(&m, 0), EMPTY);
    while m.line() < 128 {
        m.step().unwrap();
    }
    let held = [1, 1, 8, 0, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    assert_eq!(port(&m, 0), held);
    // It holds still until the next one.
    m.set_pad(0, Some(0));
    m.run_frames(1).unwrap();
    assert_eq!(port(&m, 0), held);
}

#[test]
fn presses_and_releases_show_for_one_frame() {
    let mut m = idle();
    let mut frame = |held| {
        m.set_pad(0, Some(held));
        m.run_frames(1).unwrap();
        port(&m, 0)[2..8].to_vec()
    };
    //                                     held     pressed  released
    assert_eq!(frame(0), /*             */ [0, 0, /**/ 0, 0, /**/ 0, 0]);
    assert_eq!(frame(RIGHT), /*         */ [8, 0, /**/ 8, 0, /**/ 0, 0]);
    assert_eq!(frame(RIGHT | A), /*     */ [24, 0, /**/ 16, 0, /**/ 0, 0]);
    assert_eq!(frame(RIGHT | A), /*     */ [24, 0, /**/ 0, 0, /**/ 0, 0]);
    assert_eq!(frame(START_BUTTON | A), [16, 4, /**/ 0, 4, /**/ 8, 0]);
    assert_eq!(frame(0), /*             */ [0, 0, /**/ 0, 0, /**/ 16, 4]);
}

#[test]
fn ports_are_separate() {
    let mut m = idle();
    m.set_pad(3, Some(A));
    m.set_pad(1, Some(0));
    m.run_frames(1).unwrap();
    assert_eq!(port(&m, 0), EMPTY);
    assert_eq!(port(&m, 1), [1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
    assert_eq!(port(&m, 2), EMPTY);
    assert_eq!(port(&m, 3), [1, 1, 16, 0, 16, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
}

#[test]
fn unplugging_releases_everything() {
    let mut m = idle();
    m.set_pad(0, Some(A));
    m.run_frames(1).unwrap();
    m.set_pad(0, None);
    m.run_frames(1).unwrap();
    assert_eq!(port(&m, 0), [0, 0, 0, 0, 0, 0, 16, 0, 0, 0, 0, 0, 0, 0, 0]);
}

#[test]
fn bits_that_are_not_buttons_are_ignored() {
    let mut m = idle();
    m.set_pad(0, Some(0xFFFF));
    m.run_frames(1).unwrap();
    assert_eq!(port(&m, 0)[2..6], [0xFF, 0x0F, 0xFF, 0x0F]);
}

/// `vsync` returns with this frame's input: vsync, then ld r0, [PORT1_PRESSED].
#[test]
fn vsync_returns_after_the_update() {
    let mut m = machine(&[0x06, 0x12, 0, 0x04, 0xFD, 0xA0, 0x45, 0]);
    m.set_pad(0, Some(A));
    m.run_frames(1).unwrap();
    assert_eq!(m.cpu.r[0], 16);
}
