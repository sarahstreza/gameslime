//! The map file: where labels and variables are, and which source line each address comes from.

use std::fmt;

const FIRST_LINE: &str = "Game Slime map 1";

#[derive(Clone, PartialEq, Eq, Debug, Default)]
pub struct Map {
    /// Bank, address and name. The bank is always 0 on Game Slime 2.
    pub labels: Vec<(u8, u32, String)>,
    /// Address, size in bytes and name.
    pub variables: Vec<(u32, u32, String)>,
    /// Bank, address, size in bytes, and `file:line`.
    pub lines: Vec<(u8, u32, u32, String)>,
}

impl fmt::Display for Map {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        writeln!(f, "{FIRST_LINE}")?;
        for (bank, address, name) in &self.labels {
            writeln!(f, "label {bank} ${address:04X} {name}")?;
        }
        for (address, size, name) in &self.variables {
            writeln!(f, "var 0 ${address:04X} {size} {name}")?;
        }
        for (bank, address, size, line) in &self.lines {
            writeln!(f, "line {bank} ${address:04X} {size} {line}")?;
        }
        Ok(())
    }
}

impl Map {
    /// Read a map file. Returns `None` if it is not one.
    pub fn parse(text: &str) -> Option<Map> {
        let hex = |text: &str| u32::from_str_radix(text.strip_prefix('$')?, 16).ok();
        let mut map = Map::default();
        let mut lines = text.lines();
        if lines.next()? != FIRST_LINE {
            return None;
        }
        for line in lines {
            let mut words = line.splitn(5, ' ');
            let (kind, bank, address) = (words.next()?, words.next()?.parse().ok()?, hex(words.next()?)?);
            match kind {
                "label" => map.labels.push((bank, address, words.next()?.into())),
                "var" => map.variables.push((address, words.next()?.parse().ok()?, words.next()?.into())),
                "line" => map.lines.push((bank, address, words.next()?.parse().ok()?, words.next()?.into())),
                _ => return None,
            }
        }
        Some(map)
    }

    /// The address of a variable.
    pub fn variable(&self, name: &str) -> Option<u32> {
        self.variables.iter().find(|(_, _, variable)| variable == name).map(|(address, _, _)| *address)
    }

    /// Where an address comes from, such as `print+3, game.asm:16`. `bank` is the one in the ROM window.
    pub fn describe(&self, bank: u8, address: u32) -> Option<String> {
        let bank = if address < 0x4000 { 0 } else { bank };
        let (_, _, _, line) =
            self.lines.iter().find(|(b, start, size, _)| *b == bank && (*start..start + size).contains(&address))?;
        let label =
            self.labels.iter().filter(|(b, start, _)| *b == bank && *start <= address).max_by_key(|label| label.1);
        Some(match label {
            Some((_, start, name)) if *start == address => format!("{name}, {line}"),
            Some((_, start, name)) => format!("{name}+{}, {line}", address - start),
            None => line.clone(),
        })
    }
}

#[cfg(test)]
mod tests {
    use super::Map;

    #[test]
    fn survives_being_written_and_read() {
        let map = Map {
            labels: vec![(0, 0x40, "start".into()), (0, 0x44, "start@loop".into()), (1, 0x4000, "far".into())],
            variables: vec![(0x8000, 2, "score".into()), (0x8002, 1, "lives".into())],
            lines: vec![
                (0, 0x40, 4, "my games/a.asm:3".into()),
                (0, 0x44, 3, "a.asm:4".into()),
                (1, 0x4000, 2, "b.asm:1".into()),
            ],
        };
        assert_eq!(Map::parse(&map.to_string()), Some(map.clone()));
        assert_eq!(map.describe(1, 0x41).unwrap(), "start+1, my games/a.asm:3");
        assert_eq!(map.describe(0, 0x44).unwrap(), "start@loop, a.asm:4");
        assert_eq!(map.describe(1, 0x4001).unwrap(), "far+1, b.asm:1");
        assert_eq!(map.describe(0, 0x4001), None);
        assert_eq!(map.describe(0, 0x47), None);
        assert_eq!((map.variable("lives"), map.variable("start")), (Some(0x8002), None));
        assert_eq!(Map::parse("something else"), None);
    }
}
