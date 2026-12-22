//! Arithmetic checked against ordinary integer math: every pair of bytes for
//! 8-bit instructions, and a spread of values for 16-bit ones.

mod common;

use common::{START, machine, set_w, w};
use slime_core::Machine;
use slime_core::alu::Flags;

/// Runs one instruction again and again with different operands.
struct Bench(Machine);

impl Bench {
    fn new(code: &[u8]) -> Bench {
        Bench(machine(code))
    }

    fn run(&mut self, carry: bool, set: impl FnOnce(&mut Machine)) -> &Machine {
        self.0.cpu.pc = START;
        self.0.cpu.flags = Flags { c: carry, ..Flags::default() };
        set(&mut self.0);
        self.0.step().unwrap();
        &self.0
    }
}

fn every_pair() -> impl Iterator<Item = (u8, u8)> {
    (0..=255).flat_map(|a| (0..=255).map(move |b| (a, b)))
}

/// Values around every point where 16-bit math changes behavior, and some between.
fn words() -> impl Iterator<Item = u16> + Clone {
    let edges = [0, 1, 2, 0x7F, 0x80, 0xFF, 0x100, 0x7FFE, 0x7FFF, 0x8000, 0x8001, 0xFF00, 0xFFFE, 0xFFFF];
    edges.into_iter().chain((0..200).map(|i: u16| i.wrapping_mul(40_503)))
}

/// The flags for a result, given its true unsigned and signed values.
fn flags8(unsigned: i32, signed: i32) -> Flags {
    let result = unsigned as u8;
    Flags { z: result == 0, c: !(0..=255).contains(&unsigned), n: result >= 0x80, v: !(-128..=127).contains(&signed) }
}

fn flags16(unsigned: i32, signed: i32) -> Flags {
    let result = unsigned as u16;
    Flags {
        z: result == 0,
        c: !(0..=65_535).contains(&unsigned),
        n: result >= 0x8000,
        v: !(-32_768..=32_767).contains(&signed),
    }
}

#[test]
fn add_and_subtract_every_pair_of_bytes() {
    // (opcode, sign, uses the carry, stores the result)
    for (code, sign, uses_carry, stores) in [
        (0x30, 1, false, true),
        (0x31, 1, true, true),
        (0x32, -1, false, true),
        (0x33, -1, true, true),
        (0x34, -1, false, false),
    ] {
        let mut bench = Bench::new(&[code, 0x01]);
        for carry in [false, true] {
            for (a, b) in every_pair() {
                let m = bench.run(carry, |m| (m.cpu.r[0], m.cpu.r[1]) = (a, b));
                let extra = i32::from(carry && uses_carry);
                let unsigned = i32::from(a) + sign * (i32::from(b) + extra);
                let signed = i32::from(a as i8) + sign * (i32::from(b as i8) + extra);
                let expected = if stores { unsigned as u8 } else { a };
                assert_eq!(m.cpu.r[0], expected, "${code:02X} {a}, {b}, carry {carry}");
                assert_eq!(m.cpu.flags, flags8(unsigned, signed), "${code:02X} {a}, {b}, carry {carry}");
            }
        }
    }
}

#[test]
fn logic_on_every_pair_of_bytes() {
    let rules: [fn(u8, u8) -> u8; 3] = [|a, b| a & b, |a, b| a | b, |a, b| a ^ b];
    for (code, rule) in (0x35..).zip(rules) {
        let mut bench = Bench::new(&[code, 0x01]);
        for (a, b) in every_pair() {
            let m = bench.run(true, |m| (m.cpu.r[0], m.cpu.r[1]) = (a, b));
            let result = rule(a, b);
            assert_eq!(m.cpu.r[0], result);
            assert_eq!(m.cpu.flags, Flags { z: result == 0, n: result >= 0x80, c: false, v: false });
        }
    }
}

#[test]
fn shift_every_byte_by_every_count() {
    let rules: [fn(u8, u32) -> u8; 5] = [
        |a, n| a << n,
        |a, n| a >> n,
        |a, n| ((a as i8) >> n) as u8,
        |a, n| a.rotate_left(n),
        |a, n| a.rotate_right(n),
    ];
    for (code, rule) in (0x50..).zip(rules) {
        let left = matches!(code, 0x50 | 0x53);
        let mut bench = Bench::new(&[code, 0x01]);
        for a in 0..=255u8 {
            for count in 0..8u8 {
                let m = bench.run(true, |m| (m.cpu.r[0], m.cpu.r[1]) = (a, count));
                let result = rule(a, count.into());
                // The last bit to leave: bit 8-n going left, bit n-1 going right.
                let c = count > 0 && a >> (if left { 8 - count } else { count - 1 }) & 1 != 0;
                assert_eq!(m.cpu.r[0], result, "${code:02X} {a} by {count}");
                assert_eq!(m.cpu.flags, Flags { z: result == 0, n: result >= 0x80, c, v: false });
            }
        }
    }
}

#[test]
fn multiply_every_pair_of_bytes() {
    let (mut unsigned, mut signed) = (Bench::new(&[0x90, 0x02, 0x03]), Bench::new(&[0x91, 0x02, 0x03]));
    for (a, b) in every_pair() {
        let set = |m: &mut Machine| (m.cpu.r[2], m.cpu.r[3]) = (a, b);

        let product = i32::from(a) * i32::from(b);
        let m = unsigned.run(true, set);
        assert_eq!(w(m, 0), product as u16);
        assert_eq!(m.cpu.flags, Flags { z: product == 0, n: product > 32_767, c: product > 255, v: false });

        let product = i32::from(a as i8) * i32::from(b as i8);
        let m = signed.run(true, set);
        assert_eq!(w(m, 0) as i16 as i32, product);
        let c = !(-128..=127).contains(&product);
        assert_eq!(m.cpu.flags, Flags { z: product == 0, n: product < 0, c, v: false });
    }
}

/// Quotient × divisor + remainder gives the number back, and the remainder is
/// smaller than the divisor with the sign of the number divided.
#[test]
fn divide_words_by_every_byte() {
    let mut benches = [0x92, 0x93, 0x94, 0x95].map(|code| Bench::new(&[code, 0x01, 0x05]));
    let [div, divs, rem, rems] = &mut benches;
    for a in words() {
        for b in 1..=255u8 {
            let set = |m: &mut Machine| {
                set_w(m, 1, a);
                m.cpu.r[5] = b;
            };
            let quotient = i32::from(w(div.run(true, set), 0));
            let remainder = i32::from(rem.run(true, set).cpu.r[0]);
            assert_eq!(quotient * i32::from(b) + remainder, i32::from(a));
            assert!(remainder < i32::from(b));

            let (sa, sb) = (i32::from(a as i16), i32::from(b as i8));
            let remainder = i32::from(rems.run(true, set).cpu.r[0] as i8);
            assert!(remainder.abs() < sb.abs() && (remainder == 0 || (remainder < 0) == (sa < 0)));
            if (sa, sb) != (-32_768, -1) {
                let quotient = i32::from(w(divs.run(true, set), 0) as i16);
                assert_eq!(quotient * sb + remainder, sa, "{sa} / {sb}");
            }
        }
    }
}

#[test]
fn add_and_subtract_words() {
    for (code, sign, stores) in [(0x70, 1, true), (0x71, -1, true), (0x72, -1, false)] {
        let mut bench = Bench::new(&[code, 0x01]);
        for (a, b) in words().flat_map(|a| words().map(move |b| (a, b))) {
            let m = bench.run(true, |m| {
                set_w(m, 0, a);
                set_w(m, 1, b);
            });
            let unsigned = i32::from(a) + sign * i32::from(b);
            let signed = i32::from(a as i16) + sign * i32::from(b as i16);
            assert_eq!(w(m, 0), if stores { unsigned as u16 } else { a });
            assert_eq!(m.cpu.flags, flags16(unsigned, signed), "${code:02X} {a}, {b}");
        }
    }
}

#[test]
fn shift_words_by_every_count() {
    let rules: [fn(u16, u32) -> u16; 3] = [|a, n| a << n, |a, n| a >> n, |a, n| ((a as i16) >> n) as u16];
    for (code, rule) in (0x73..).zip(rules) {
        let mut bench = Bench::new(&[code, 0x02]);
        for (a, count) in words().flat_map(|a| (0..16u8).map(move |count| (a, count))) {
            let m = bench.run(true, |m| {
                set_w(m, 0, a);
                m.cpu.r[2] = count;
            });
            let result = rule(a, count.into());
            let c = count > 0 && a >> (if code == 0x73 { 16 - count } else { count - 1 }) & 1 != 0;
            assert_eq!(w(m, 0), result, "${code:02X} {a} by {count}");
            assert_eq!(m.cpu.flags, Flags { z: result == 0, n: result >= 0x8000, c, v: false });
        }
    }
}
