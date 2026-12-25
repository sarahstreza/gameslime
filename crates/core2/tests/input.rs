//! The controller ports.

mod common;
use common::{boot, draw, get, put, rom, try_set};
use slime_core2::input::Pad;
use slime_core2::{Cart, CartError, Machine, Stop};

const PORT1: u32 = 0xFF_0200;

/// Type, held, pressed, released, then the left stick and the right one.
fn port(m: &mut Machine, number: u32) -> [u16; 8] {
    std::array::from_fn(|word| get(m, PORT1 + number * 0x20 + word as u32 * 2))
}

/// A machine whose cartridge uses the sticks.
fn with_sticks() -> Machine {
    let mut rom = rom(&[]);
    put(&mut rom, 0x40, &[1]);
    boot(rom)
}

/// Run to the start of the next vertical blank.
fn update(m: &mut Machine) {
    let turn = |m: &mut Machine| get(m, 0xFF_0000);
    while m.line() >= 240 {
        turn(m);
    }
    while m.line() < 240 {
        turn(m);
    }
}

#[test]
fn buttons_change_once_a_frame() {
    let mut m = boot(rom(&[]));
    let hold = |m: &mut Machine, held: u16| {
        m.set_pad(0, Some(Pad { held, ..Pad::default() }));
        update(m);
        port(m, 0)[..4].to_vec()
    };
    assert_eq!(hold(&mut m, 0), [1, 0, 0, 0]);
    assert_eq!(hold(&mut m, 0b0011), [1, 0b0011, 0b0011, 0]);
    assert_eq!(hold(&mut m, 0b0110), [1, 0b0110, 0b0100, 0b0001]);
    assert_eq!(hold(&mut m, 0b0110), [1, 0b0110, 0, 0]);
    // Nothing moves until the next update.
    m.set_pad(0, Some(Pad { held: 0x800, ..Pad::default() }));
    assert_eq!(port(&mut m, 0)[..4], [1, 0b0110, 0, 0]);
    update(&mut m);
    assert_eq!(port(&mut m, 0)[..4], [1, 0x800, 0x800, 0b0110]);
    // Unplugging lets go of everything.
    m.set_pad(0, None);
    update(&mut m);
    assert_eq!(port(&mut m, 0), [0, 0, 0, 0x800, 0, 0, 0, 0]);
}

#[test]
fn ports_are_empty_at_first_and_apart() {
    let mut m = boot(rom(&[]));
    m.set_pad(3, Some(Pad { held: 16, ..Pad::default() }));
    assert_eq!(port(&mut m, 3), [0; 8], "before the first update");
    draw(&mut m).unwrap();
    assert_eq!(port(&mut m, 3)[..2], [1, 16]);
    for number in 0..3 {
        assert_eq!(port(&mut m, number), [0; 8]);
    }
}

#[test]
fn sticks_need_a_cartridge_that_uses_them() {
    // Bits 14 and 15 are not buttons.
    let pad = Some(Pad { held: 0xFFFF, left: [-256, 256], right: [-9000, 100] });
    let mut m = with_sticks();
    m.set_pad(0, pad);
    update(&mut m);
    assert_eq!(port(&mut m, 0), [1, 0x3FFF, 0x3FFF, 0, -256i16 as u16, 256, -256i16 as u16, 100]);
    let mut m = boot(rom(&[]));
    m.set_pad(0, pad);
    update(&mut m);
    assert_eq!(port(&mut m, 0), [1, 0x0FFF, 0x0FFF, 0, 0, 0, 0, 0]);
}

#[test]
fn ports_can_only_be_read() {
    let mut m = boot(rom(&[]));
    for address in [PORT1, PORT1 + 0x6E] {
        assert_eq!(try_set(&mut m, address, 0).unwrap_err().reason, Stop::ReadOnly(address));
        m = boot(rom(&[]));
    }
    for address in [PORT1 + 0x10, PORT1 + 0x80] {
        assert_eq!(try_set(&mut m, address, 0).unwrap_err().reason, Stop::Unmapped(address));
        m = boot(rom(&[]));
    }
}

#[test]
fn features_must_be_known() {
    for (byte, sticks, link) in [(0, false, false), (1, true, false), (2, false, true), (3, true, true)] {
        let mut rom = rom(&[]);
        put(&mut rom, 0x40, &[byte]);
        let cart = Cart::load(rom).unwrap();
        assert_eq!((cart.sticks, cart.link), (sticks, link));
    }
    let mut rom = rom(&[]);
    put(&mut rom, 0x40, &[4]);
    assert_eq!(Cart::load(rom).unwrap_err(), CartError::Features(4));
}
