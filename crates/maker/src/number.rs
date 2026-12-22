//! The numbers that games use: a signed 16-bit whole part and a fraction in 1/256ths.

use slime_asm::error::{Result, problem};
use std::fmt;

/// Parts in one whole.
const ONE: i64 = 256;

#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug, Default)]
pub struct Number(i32);

impl Number {
    pub const ZERO: Number = Number(0);

    pub fn whole(value: i16) -> Number {
        Number(i32::from(value) * ONE as i32)
    }

    /// From 1/256ths, or `None` if it is out of range.
    fn from_parts(parts: i64) -> Option<Number> {
        (-(1 << 23)..1 << 23).contains(&parts).then_some(Number(parts as i32))
    }

    /// Read digits with an optional point and sign, such as `-2.75`. The fraction is rounded to
    /// the nearest 1/256.
    pub fn parse(text: &str) -> Result<Number> {
        let (negative, digits) = match text.strip_prefix('-') {
            Some(digits) => (true, digits),
            None => (false, text),
        };
        let (whole, fraction) = digits.split_once('.').unwrap_or((digits, ""));
        let all_digits = |text: &str| text.bytes().all(|c| c.is_ascii_digit());
        if whole.is_empty() || !all_digits(whole) || !all_digits(fraction) || digits.ends_with('.') {
            return problem(format!("`{text}` is not a number"), "write it like 3, -20 or 0.25");
        }
        let too_large = || problem(format!("{text} is too large"), "use numbers from -32768 to 32767");
        // Six digits are far finer than 1/256.
        let fraction: i64 = format!("{fraction:0<6}")[..6].parse().unwrap_or(0);
        let Ok(whole) = whole.parse::<i32>() else { return too_large() };
        let parts = i64::from(whole) * ONE + (fraction * ONE + 500_000) / 1_000_000;
        Number::from_parts(if negative { -parts } else { parts }).map_or_else(too_large, Ok)
    }

    /// The low byte.
    pub fn fraction(self) -> u8 {
        self.0 as u8
    }

    /// The whole part, rounded down.
    pub fn floor(self) -> i16 {
        (self.0 >> 8) as i16
    }

    pub fn is_whole(self) -> bool {
        self.fraction() == 0
    }

    /// The next number up, or `None` after the last.
    pub fn next(self) -> Option<Number> {
        Number::from_parts(i64::from(self.0) + 1)
    }

    pub fn plus(self, other: Number) -> Option<Number> {
        Number::from_parts(i64::from(self.0) + i64::from(other.0))
    }

    pub fn minus(self, other: Number) -> Option<Number> {
        Number::from_parts(i64::from(self.0) - i64::from(other.0))
    }

    /// Drops what is smaller than 1/256, as the engine's `multiply` does.
    pub fn multiply(self, other: Number) -> Option<Number> {
        Number::from_parts(i64::from(self.0) * i64::from(other.0) / ONE)
    }

    pub fn divide(self, other: Number) -> Option<Number> {
        (other != Number::ZERO).then(|| Number::from_parts(i64::from(self.0) * ONE / i64::from(other.0)))?
    }
}

impl fmt::Display for Number {
    /// The shortest decimal that reads back as the same number.
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        let sign = if self.0 < 0 { "-" } else { "" };
        let parts = i64::from(self.0).abs();
        let (whole, fraction) = (parts / ONE, parts % ONE);
        if fraction == 0 {
            return write!(f, "{sign}{whole}");
        }
        for places in 1..=3 {
            let scale = 10_i64.pow(places);
            let digits = (fraction * scale + ONE / 2) / ONE;
            let text = format!("{sign}{whole}.{digits:0width$}", width = places as usize);
            if digits < scale && Number::parse(&text) == Ok(*self) {
                return f.write_str(&text);
            }
        }
        unreachable!("three places tell any two 1/256ths apart")
    }
}

#[cfg(test)]
mod tests {
    use super::Number;

    #[test]
    fn reads_and_rounds() {
        let parts = |text| Number::parse(text).unwrap().0;
        assert_eq!(parts("1"), 256);
        assert_eq!(parts("0.5"), 128);
        assert_eq!(parts("-2.75"), -704);
        assert_eq!(parts("0.2"), 51); // 51.2
        assert_eq!(parts("0.999"), 256); // 255.7
        assert_eq!(parts("32767.99"), 0x7F_FFFD);
        assert_eq!(parts("-32768"), -0x80_0000);
        for bad in ["32768", "-32768.5", "1.", ".5", "1.2.3", "--1", "", "x", "99999999999"] {
            assert!(Number::parse(bad).is_err(), "{bad}");
        }
    }

    #[test]
    fn rounds_down_and_splits() {
        let number = Number::parse("-0.25").unwrap();
        assert_eq!((number.floor(), number.fraction()), (-1, 192));
        assert_eq!(Number::whole(-3).floor(), -3);
    }

    #[test]
    fn every_fraction_survives_being_written() {
        for parts in -600..600 {
            assert_eq!(Number::parse(&Number(parts).to_string()), Ok(Number(parts)));
        }
        assert_eq!(Number::parse("0.2").unwrap().to_string(), "0.2");
        assert_eq!(Number::parse("-3.5").unwrap().to_string(), "-3.5");
    }

    #[test]
    fn calculates() {
        let number = |text| Number::parse(text).unwrap();
        assert_eq!(number("-1.5").multiply(number("2.5")), Some(number("-3.75")));
        assert_eq!(number("7").divide(number("-2")), Some(number("-3.5")));
        assert_eq!(number("1").divide(Number::ZERO), None);
        assert_eq!(number("32767").plus(number("1")), None);
    }
}
