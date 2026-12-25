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

    pub fn next(&mut self) -> u8 {
        self.0 = self.0.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        (self.0 >> 24) as u8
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
        assert_eq!(first(0), [0x3C, 0x47, 0xD1, 0xAA]);
        assert_eq!(first(0x1234), [0xAF, 0xA9, 0x2F, 0x65]);
    }
}
