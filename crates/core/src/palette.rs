//! The colors the palette holds at reset: the xterm 256-color set.

const SYSTEM: [u32; 16] = [
    0x000000, 0x800000, 0x008000, 0x808000, 0x000080, 0x800080, 0x008080, 0xC0C0C0, //
    0x808080, 0xFF0000, 0x00FF00, 0xFFFF00, 0x0000FF, 0xFF00FF, 0x00FFFF, 0xFFFFFF,
];
const LEVELS: [u8; 6] = [0, 95, 135, 175, 215, 255];

/// Red, green and blue of a palette entry at reset.
pub fn reset_color(index: u8) -> [u8; 3] {
    match index {
        0..16 => {
            let [_, r, g, b] = SYSTEM[usize::from(index)].to_be_bytes();
            [r, g, b]
        }
        16..232 => {
            let cube = usize::from(index - 16);
            [LEVELS[cube / 36], LEVELS[cube / 6 % 6], LEVELS[cube % 6]]
        }
        232.. => [8 + 10 * (index - 232); 3],
    }
}

#[cfg(test)]
mod tests {
    use super::reset_color;

    #[test]
    fn matches_known_xterm_colors() {
        assert_eq!(reset_color(0), [0, 0, 0]);
        assert_eq!(reset_color(16), [0, 0, 0]);
        assert_eq!(reset_color(46), [0, 255, 0]);
        assert_eq!(reset_color(208), [255, 135, 0]);
        assert_eq!(reset_color(231), [255, 255, 255]);
        assert_eq!(reset_color(255), [238, 238, 238]);
    }
}
