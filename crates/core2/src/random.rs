//! The `RANDOM` register's number sequence.

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Random(u32);

impl Random {
    pub fn new(seed: u16) -> Random {
        Random(u32::from(seed) * 0x1_0001)
    }

    /// The place in the sequence, for save states.
    pub fn place(self) -> u32 {
        self.0
    }

    pub fn at(place: u32) -> Random {
        Random(place)
    }

    pub fn next(&mut self) -> u16 {
        self.0 = self.0.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        (self.0 >> 16) as u16
    }
}

#[cfg(test)]
mod tests {
    use super::Random;

    #[test]
    fn matches_the_specification() {
        let first = |seed| {
            let mut random = Random::new(seed);
            [(); 4].map(|()| random.next())
        };
        assert_eq!(first(0), [0x3C6E, 0x4750, 0xD1CC, 0xAAF9]);
        assert_eq!(first(0x1234), [0xAF68, 0xA99A, 0x2FA5, 0x6578]);
    }
}
