//! Arithmetic and flags. Pure functions; `bits` is 8 or 16.

use crate::stop::Stop;

#[derive(Clone, Copy, PartialEq, Eq, Debug, Default)]
pub struct Flags {
    pub z: bool,
    pub c: bool,
    pub n: bool,
    pub v: bool,
}

const fn mask(bits: u32) -> u32 {
    (1 << bits) - 1
}

const fn top_bit(value: u32, bits: u32) -> bool {
    value >> (bits - 1) & 1 != 0
}

/// Flags for a result that set neither carry nor overflow.
pub fn logic(result: u32, bits: u32) -> Flags {
    Flags { z: result == 0, c: false, n: top_bit(result, bits), v: false }
}

pub fn add(a: u32, b: u32, carry: bool, bits: u32) -> (u32, Flags) {
    let sum = a + b + u32::from(carry);
    let result = sum & mask(bits);
    // Overflow: both inputs have the same sign and the result has the other.
    let v = top_bit((a ^ result) & (b ^ result), bits);
    (result, Flags { c: sum > mask(bits), v, ..logic(result, bits) })
}

pub fn sub(a: u32, b: u32, borrow: bool, bits: u32) -> (u32, Flags) {
    let result = a.wrapping_sub(b).wrapping_sub(u32::from(borrow)) & mask(bits);
    // Overflow: the inputs have different signs and the result has b's.
    let v = top_bit((a ^ b) & (a ^ result), bits);
    (result, Flags { c: a < b + u32::from(borrow), v, ..logic(result, bits) })
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Shift {
    Shl,
    Shr,
    Sar,
    Rol,
    Ror,
}

pub fn shift(kind: Shift, value: u32, count: u16, bits: u32) -> Result<(u32, Flags), Stop> {
    if u32::from(count) >= bits {
        return Err(Stop::ShiftTooLarge(count));
    }
    let (mut value, mut c) = (value, false);
    for _ in 0..count {
        let (high, low) = (top_bit(value, bits), value & 1);
        c = if matches!(kind, Shift::Shl | Shift::Rol) { high } else { low != 0 };
        value = match kind {
            Shift::Shl => value << 1 & mask(bits),
            Shift::Rol => value << 1 & mask(bits) | u32::from(high),
            Shift::Shr => value >> 1,
            Shift::Sar => value >> 1 | u32::from(high) << (bits - 1),
            Shift::Ror => value >> 1 | low << (bits - 1),
        };
    }
    Ok((value, Flags { c, ..logic(value, bits) }))
}

pub fn mul(a: u8, b: u8, signed: bool) -> (u16, Flags) {
    let (product, fits) = if signed {
        let product = i16::from(a as i8) * i16::from(b as i8);
        (product as u16, i8::try_from(product).is_ok())
    } else {
        let product = u16::from(a) * u16::from(b);
        (product, u8::try_from(product).is_ok())
    };
    (product, Flags { c: !fits, ..logic(product.into(), 16) })
}

pub fn div(a: u16, b: u8, signed: bool) -> Result<(u16, Flags), Stop> {
    if b == 0 {
        return Err(Stop::DivideByZero);
    }
    let quotient = if signed {
        (a as i16).checked_div(i16::from(b as i8)).ok_or(Stop::QuotientTooLarge)? as u16
    } else {
        a / u16::from(b)
    };
    Ok((quotient, logic(quotient.into(), 16)))
}

pub fn remainder(a: u16, b: u8, signed: bool) -> Result<(u8, Flags), Stop> {
    if b == 0 {
        return Err(Stop::DivideByZero);
    }
    let remainder = if signed { (a as i16).wrapping_rem(i16::from(b as i8)) as u8 } else { (a % u16::from(b)) as u8 };
    Ok((remainder, logic(remainder.into(), 8)))
}
