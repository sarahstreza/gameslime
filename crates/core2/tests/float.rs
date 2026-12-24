//! Floating point gives exactly the documented results.

use slime_core2::Stop;
use slime_core2::float::{self, Math, SINE};

/// Many different numbers of every size, and the ones at the edges.
fn numbers() -> impl Iterator<Item = f32> {
    let edges = [0, 1, 0x7F_FFFF, 0x80_0000, 0x80_0001, 0x3F80_0000, 0x7F7F_FFFF].into_iter();
    let spread = (0..200_000u32).map(|i| i.wrapping_mul(0x9E37_79B1));
    edges.chain(spread).map(f32::from_bits).filter(|number| number.is_finite())
}

#[test]
fn square_roots_are_rounded_to_nearest() {
    for number in numbers().map(f32::abs) {
        // IEEE 754 defines this to the last bit, so the host's is right too.
        assert_eq!(float::sqrt(number.to_bits()), Ok(number.sqrt().to_bits()), "{number:e}");
    }
    assert_eq!(float::sqrt((-0.0f32).to_bits()), Ok((-0.0f32).to_bits()));
    assert_eq!(float::sqrt((-1.0f32).to_bits()), Err(Stop::RootOfNegative));
}

#[test]
fn the_sine_table_is_right() {
    for (i, entry) in SINE.iter().enumerate() {
        let exact = (i as f64 * std::f64::consts::TAU / 65_536.0).sin() * f64::from(1 << 30);
        // The host's sine has 53 bits, so the nearest whole number is beyond doubt unless it is almost a tie.
        assert!((exact - f64::from(*entry)).abs() < 0.500_01, "entry {i} is {entry}, not {exact}");
    }
    assert_eq!((SINE[0], SINE[0x2000], SINE[0x4000]), (0, 759_250_125, 1 << 30));
}

#[test]
fn sines_of_all_angles_are_right() {
    for angle in 0..=u16::MAX {
        let sine = f32::from_bits(float::sin(angle));
        let exact = (f64::from(angle) * std::f64::consts::TAU / 65_536.0).sin();
        assert!((f64::from(sine) - exact).abs() < 4e-8, "{angle}: {sine} and {exact}");
    }
}

#[test]
fn atan2_finds_every_angle_again() {
    for angle in 0..=u16::MAX {
        for size in [1.0, 1e-30, 3e20] {
            let (y, x) = (float::sin(angle), float::sin(angle.wrapping_add(0x4000)));
            let scaled = |bits| (f32::from_bits(bits) * size).to_bits();
            assert_eq!(float::atan2(scaled(y), scaled(x)), Ok(angle), "times {size}");
        }
    }
}

#[test]
fn atan2_is_the_nearest_angle() {
    let all: Vec<f32> = numbers().collect();
    for (y, x) in all.iter().zip(all.iter().rev()) {
        let angle = float::atan2(y.to_bits(), x.to_bits()).unwrap();
        let exact = f64::from(*y).atan2(f64::from(*x)) * 65_536.0 / std::f64::consts::TAU;
        let apart = (f64::from(angle) - exact).rem_euclid(65_536.0);
        assert!(apart.min(65_536.0 - apart) < 0.5001, "atan2({y:e}, {x:e}) is {angle}, not {exact}");
    }
    let angle = |y: f32, x: f32| float::atan2(y.to_bits(), x.to_bits()).unwrap();
    assert_eq!([angle(0.0, 0.0), angle(-0.0, -0.0), angle(0.0, 1.0), angle(-0.0, 1.0)], [0; 4]);
    assert_eq!([angle(1.0, 0.0), angle(0.0, -1.0), angle(-1.0, 0.0)], [0x4000, 0x8000, 0xC000]);
    assert_eq!(angle(f32::MIN_POSITIVE / 1e6, -f32::MAX), 0x8000);
}

#[test]
fn conversions_round_as_documented() {
    let convert = |number: f32, down| float::to_integer(number.to_bits(), down).map(|value| value as i32);
    for (number, toward_0, down) in [
        (0.0, 0, 0),
        (-0.0, 0, 0),
        (2.75, 2, 2),
        (-2.75, -2, -3),
        (-3.0, -3, -3),
        (-1e-40, 0, -1),
        (2_147_483_520.0, 2_147_483_520, 2_147_483_520),
        (-2_147_483_648.0, i32::MIN, i32::MIN),
    ] {
        assert_eq!((convert(number, false), convert(number, true)), (Ok(toward_0), Ok(down)), "{number}");
    }
    for number in [2_147_483_648.0, -2_147_483_904.0, 1e30] {
        assert_eq!(convert(number, false), Err(Stop::NotAnInteger));
        assert_eq!(convert(number, true), Err(Stop::NotAnInteger));
    }
}

#[test]
fn nothing_gives_infinity_or_nan() {
    let math = |kind, a: f32, b: f32| float::math(kind, a.to_bits(), b.to_bits());
    assert_eq!(math(Math::Add, f32::MAX, f32::MAX), Err(Stop::FloatTooLarge));
    assert_eq!(math(Math::Sub, -f32::MAX, f32::MAX), Err(Stop::FloatTooLarge));
    assert_eq!(math(Math::Mul, 1e20, 1e20), Err(Stop::FloatTooLarge));
    assert_eq!(math(Math::Div, 1e20, 1e-20), Err(Stop::FloatTooLarge));
    assert_eq!(math(Math::Div, 0.0, 0.0), Err(Stop::DivideByZero));
    assert_eq!(math(Math::Div, 1.0, -0.0), Err(Stop::DivideByZero));
    // Too small is fine: the result is a denormal number or 0.
    assert_eq!(math(Math::Mul, 1e-20, 1e-20), Ok(0x0001_16C2));
    assert_eq!(math(Math::Mul, 1e-30, 1e-30), Ok(0));

    let one = 1.0f32.to_bits();
    for bad in [f32::INFINITY, f32::NEG_INFINITY, f32::NAN, -f32::NAN].map(f32::to_bits) {
        let stop = Stop::NotANumber(bad);
        for kind in [Math::Add, Math::Sub, Math::Mul, Math::Div] {
            assert_eq!(float::math(kind, bad, one), Err(stop));
            assert_eq!(float::math(kind, one, bad), Err(stop));
        }
        assert_eq!((float::compare(bad, one), float::compare(one, bad)), (Err(stop), Err(stop)));
        assert_eq!((float::sqrt(bad), float::check(bad)), (Err(stop), Err(stop)));
        assert_eq!((float::sign(bad, true), float::sign(bad, false)), (Err(stop), Err(stop)));
        assert_eq!((float::to_integer(bad, true), float::to_integer(bad, false)), (Err(stop), Err(stop)));
        assert_eq!((float::atan2(bad, one), float::atan2(one, bad)), (Err(stop), Err(stop)));
    }
}
