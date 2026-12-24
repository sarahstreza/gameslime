//! Floating point: the CPU's instructions for it. Only this, `geometry` and `raster` may use it.
//!
//! Every platform must give the same results. IEEE 754 fixes the result of adding,
//! subtracting, multiplying, dividing and converting down to the last bit, and both WASM
//! and native builds follow it. It leaves one thing open: the bits of a NaN. No NaN can
//! get in or out here, because the machine stops instead. Anything that a library would
//! work out, such as a sine or a square root, is done with integers.
//!
//! Numbers go in and out as their bits, so the rest of the core never holds an `f32`.

#![allow(clippy::float_arithmetic)]

use crate::alu::Flags;
use crate::stop::Stop;
use alloc::format;
use alloc::string::String;
use core::cmp::Ordering;

/// The number that these bits stand for, unless they are infinity or NaN.
fn read(bits: u32) -> Result<f32, Stop> {
    let number = f32::from_bits(bits);
    if number.is_finite() { Ok(number) } else { Err(Stop::NotANumber(bits)) }
}

/// These bits, if they stand for a number.
pub fn check(bits: u32) -> Result<u32, Stop> {
    read(bits).map(|_| bits)
}

/// A result, whose inputs were finite: so if it is not, it was too large.
fn write(number: f32) -> Result<u32, Stop> {
    if number.is_finite() { Ok(number.to_bits()) } else { Err(Stop::FloatTooLarge) }
}

/// The flags for a floating-point result. Minus 0 counts as 0.
pub fn flags(bits: u32) -> Flags {
    let zero = bits << 1 == 0;
    Flags { z: zero, c: false, n: bits >> 31 != 0 && !zero, v: false }
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Math {
    Add,
    Sub,
    Mul,
    Div,
}

pub fn math(kind: Math, a: u32, b: u32) -> Result<u32, Stop> {
    let (a, b) = (read(a)?, read(b)?);
    write(match kind {
        Math::Add => a + b,
        Math::Sub => a - b,
        Math::Mul => a * b,
        Math::Div if b == 0.0 => return Err(Stop::DivideByZero),
        Math::Div => a / b,
    })
}

/// Flags that make both the signed and the unsigned branches work.
pub fn compare(a: u32, b: u32) -> Result<Flags, Stop> {
    let order = read(a)?.partial_cmp(&read(b)?).expect("neither is NaN");
    let less = order == Ordering::Less;
    Ok(Flags { z: order == Ordering::Equal, c: less, n: less, v: false })
}

/// Set or clear the sign. `flip` turns it around instead.
pub fn sign(bits: u32, flip: bool) -> Result<u32, Stop> {
    check(bits)?;
    Ok(if flip { bits ^ 1 << 31 } else { bits & !(1 << 31) })
}

/// A number above 0 as a whole number times a power of 2.
fn split(bits: u32) -> (u32, i32) {
    let (exponent, fraction) = ((bits >> 23 & 0xFF) as i32, bits & 0x7F_FFFF);
    if exponent == 0 { (fraction, -149) } else { (fraction | 0x80_0000, exponent - 150) }
}

pub fn sqrt(bits: u32) -> Result<u32, Stop> {
    let number = read(bits)?;
    if number < 0.0 {
        return Err(Stop::RootOfNegative);
    }
    if number == 0.0 {
        return Ok(bits); // minus 0 stays itself, as in IEEE 754
    }
    let (whole, exponent) = split(bits);
    // Make the number large enough for a root of 25 bits, one more than the result has.
    // The exponent must stay even, so that half of it is whole.
    let mut shift = 49 - whole.ilog2() as i32;
    shift += (exponent - shift) & 1;
    let root = (u64::from(whole) << shift).isqrt() as u32;
    let exponent = (exponent - shift) / 2;
    // Round to 24 bits. A root is never exactly halfway: its square would be odd.
    let extra = root.ilog2() - 23;
    let rounded = (root >> (extra - 1)).div_ceil(2);
    // Roots are far from the largest and smallest numbers, so this multiplication is exact.
    Ok((rounded as f32 * power_of_2(exponent + extra as i32)).to_bits())
}

/// 2 to a power from -126 to 127.
fn power_of_2(exponent: i32) -> f32 {
    f32::from_bits(((exponent + 127) as u32) << 23)
}

pub fn from_integer(value: u32) -> u32 {
    (value as i32 as f32).to_bits()
}

/// A number as a whole one, rounded toward 0 or down.
pub fn to_integer(bits: u32, down: bool) -> Result<u32, Stop> {
    let number = read(bits)?;
    const LIMIT: f32 = 2_147_483_648.0;
    if !(-LIMIT..LIMIT).contains(&number) {
        return Err(Stop::NotAnInteger);
    }
    let whole = number as i32;
    // Whole numbers this large have no fraction, so `whole` converts back exactly.
    let above = down && whole as f32 > number;
    Ok((whole - i32::from(above)) as u32)
}

/// Steps in a quarter of a turn.
const QUARTER: usize = 0x4000;

/// 2³⁰ × sin(2π × i ÷ 65,536), rounded to nearest, for the first quarter of a turn.
#[allow(long_running_const_eval)]
pub static SINE: [u32; QUARTER + 1] = {
    /// π ÷ 2 × 2⁶⁰.
    const HALF_PI: u128 = 1_811_004_864_519_280_711;
    let mut table = [0; QUARTER + 1];
    let mut i = 0;
    while i <= QUARTER {
        // sin x = x − x³ ÷ 3! + x⁵ ÷ 5! − …, with 60 bits after the point.
        let x = HALF_PI * i as u128 / QUARTER as u128;
        let square = (x * x) >> 60;
        let (mut term, mut sum, mut n) = (x as i128, x as i128, 1);
        while term != 0 {
            term = -((term * square as i128) >> 60) / ((n + 1) * (n + 2));
            sum += term;
            n += 2;
        }
        table[i] = ((sum + (1 << 29)) >> 30) as u32;
        i += 1;
    }
    table
};

/// The sine of an angle, times 2³⁰.
fn sine(angle: u16) -> i32 {
    let step = usize::from(angle) % QUARTER;
    let quarter = usize::from(angle) / QUARTER;
    let size = SINE[if quarter.is_multiple_of(2) { step } else { QUARTER - step }] as i32;
    if quarter < 2 { size } else { -size }
}

/// The sine of an angle of which 65,536 make a full turn. The cosine is a quarter turn ahead.
pub fn sin(angle: u16) -> u32 {
    (sine(angle) as f32 * power_of_2(-30)).to_bits()
}

/// The sine and cosine of an angle, times 2³⁰, for the video hardware.
pub(crate) fn sin_cos(angle: u16) -> (i64, i64) {
    (sine(angle).into(), sine(angle.wrapping_add(QUARTER as u16)).into())
}

/// The angle of the direction (x, y), or 0 if both are 0.
pub fn atan2(y: u32, x: u32) -> Result<u16, Stop> {
    let (y, x) = (read(y)?, read(x)?);
    let (up, right) = (y.abs(), x.abs());
    if up == 0.0 && right == 0.0 {
        return Ok(0);
    }
    // Find the angle in the first eighth of a turn, then turn it to where it belongs.
    let eighth = angle_below(up.min(right).to_bits(), up.max(right).to_bits());
    let quarter = QUARTER as u16;
    let above = if up > right { quarter - eighth } else { eighth };
    let half = if x < 0.0 { 2 * quarter - above } else { above };
    Ok(if y < 0.0 { half.wrapping_neg() } else { half })
}

/// The angle whose tangent is nearest to `small` ÷ `large`, up to an eighth of a turn.
fn angle_below(small: u32, large: u32) -> u16 {
    let ((small, small_exponent), (large, large_exponent)) = (split(small), split(large));
    let shift = large_exponent - small_exponent;
    if shift > 15 {
        return 0; // less than half a step
    }
    let (y, x) = (i128::from(small), i128::from(large) << shift);
    // How far the direction is ahead of an angle: above 0 until the angle passes it.
    let ahead = |angle: usize| y * i128::from(SINE[QUARTER - angle]) - x * i128::from(SINE[angle]);
    let (mut low, mut high) = (0, QUARTER / 2 + 1);
    while high - low > 1 {
        let middle = (low + high) / 2;
        if ahead(middle) >= 0 {
            low = middle;
        } else {
            high = middle;
        }
    }
    let nearest = if low < QUARTER / 2 && -ahead(low + 1) < ahead(low) { low + 1 } else { low };
    nearest as u16
}

/// The number as assembly source, exactly.
pub fn text(bits: u32) -> String {
    let text = format!("{}", f32::from_bits(bits));
    if text.contains(|c: char| !c.is_ascii_digit() && c != '-') { text } else { text + ".0" }
}
