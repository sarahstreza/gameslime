//! Integer arithmetic and flags. Pure functions; `bits` is 16 or 32.

use crate::stop::Stop;

#[derive(Clone, Copy, PartialEq, Eq, Debug, Default)]
pub struct Flags {
    pub z: bool,
    pub c: bool,
    pub n: bool,
    pub v: bool,
}

const fn mask(bits: u32) -> u32 {
    u32::MAX >> (32 - bits)
}

const fn top_bit(value: u32, bits: u32) -> bool {
    value >> (bits - 1) & 1 != 0
}

/// Flags for a result that set neither carry nor overflow.
#[inline]
pub fn logic(result: u32, bits: u32) -> Flags {
    Flags { z: result == 0, c: false, n: top_bit(result, bits), v: false }
}

#[inline]
pub fn add(a: u32, b: u32, carry: bool, bits: u32) -> (u32, Flags) {
    let sum = u64::from(a) + u64::from(b) + u64::from(carry);
    let result = sum as u32 & mask(bits);
    // Overflow: both inputs have the same sign and the result has the other.
    let v = top_bit((a ^ result) & (b ^ result), bits);
    (result, Flags { c: sum >> bits != 0, v, ..logic(result, bits) })
}

#[inline]
pub fn sub(a: u32, b: u32, borrow: bool, bits: u32) -> (u32, Flags) {
    let result = a.wrapping_sub(b).wrapping_sub(u32::from(borrow)) & mask(bits);
    // Overflow: the inputs have different signs and the result has b's.
    let v = top_bit((a ^ b) & (a ^ result), bits);
    (result, Flags { c: u64::from(a) < u64::from(b) + u64::from(borrow), v, ..logic(result, bits) })
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Shift {
    Shl,
    Shr,
    Sar,
    Rol,
    Ror,
}

pub fn shift(kind: Shift, value: u32, count: u32, bits: u32) -> Result<(u32, Flags), Stop> {
    if count >= bits {
        return Err(Stop::ShiftTooLarge(count));
    }
    if count == 0 {
        return Ok((value, logic(value, bits)));
    }
    // The last bit to leave on the left, and on the right.
    let (left, right) = (value >> (bits - count) & 1 != 0, value >> (count - 1) & 1 != 0);
    let (result, c) = match kind {
        Shift::Shl => (value << count, left),
        Shift::Rol => (value << count | value >> (bits - count), left),
        Shift::Shr => (value >> count, right),
        Shift::Sar => (((value << (32 - bits)) as i32 >> (32 - bits) >> count) as u32, right),
        Shift::Ror => (value >> count | value << (bits - count), right),
    };
    let result = result & mask(bits);
    Ok((result, Flags { c, ..logic(result, bits) }))
}

/// The whole product. Carry says that it does not fit in 16 bits.
pub fn mul(a: u16, b: u16, signed: bool) -> (u32, Flags) {
    let (product, fits) = if signed {
        let product = i32::from(a as i16) * i32::from(b as i16);
        (product as u32, i16::try_from(product).is_ok())
    } else {
        let product = u32::from(a) * u32::from(b);
        (product, u16::try_from(product).is_ok())
    };
    (product, Flags { c: !fits, ..logic(product, 32) })
}

/// The product of two signed 8.8 numbers, rounded down. Carry says that it does not fit.
pub fn mul_fixed(a: u16, b: u16) -> (u16, Flags) {
    let product = (i32::from(a as i16) * i32::from(b as i16)) >> 8;
    let result = product as u16;
    (result, Flags { c: i16::try_from(product).is_err(), ..logic(result.into(), 16) })
}

pub fn div(a: u32, b: u16, signed: bool) -> Result<(u32, Flags), Stop> {
    if b == 0 {
        return Err(Stop::DivideByZero);
    }
    let quotient = if signed {
        (a as i32).checked_div(i32::from(b as i16)).ok_or(Stop::QuotientTooLarge)? as u32
    } else {
        a / u32::from(b)
    };
    Ok((quotient, logic(quotient, 32)))
}

pub fn remainder(a: u32, b: u16, signed: bool) -> Result<(u16, Flags), Stop> {
    if b == 0 {
        return Err(Stop::DivideByZero);
    }
    let remainder =
        if signed { (a as i32).wrapping_rem(i32::from(b as i16)) as u16 } else { (a % u32::from(b)) as u16 };
    Ok((remainder, logic(remainder.into(), 16)))
}
