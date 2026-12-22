//! Every built-in name and its value, as listed in `docs/ASM.md`.

use std::collections::HashMap;
use std::sync::LazyLock;

const SINGLE: [(&str, i64); 75] = [
    ("PALETTE", 0xF800),
    ("LINE", 0xFC40),
    ("LINE_TARGET", 0xFC41),
    ("FRAME", 0xFC42),
    ("INT_ENABLE", 0xFC80),
    ("COPY", COPY),
    ("RANDOM", 0xFC84),
    ("SEED", 0xFC86),
    ("LOG", 0xFC88),
    ("ROM_BANK", 0xFC89),
    ("MASTER_LEFT", 0xFE80),
    ("MASTER_RIGHT", 0xFE81),
    ("INT_VBLANK", 1),
    ("INT_LINE", 2),
    ("SPRITE_ON", 1),
    ("SPRITE_4X4", 0),
    ("SPRITE_8X8", 2),
    ("SPRITE_16X16", 4),
    ("SPRITE_32X32", 6),
    ("SPRITE_FLIP_X", 8),
    ("SPRITE_FLIP_Y", 16),
    ("SPRITE_LAYER0", 0),
    ("SPRITE_LAYER1", 32),
    ("SPRITE_LAYER2", 64),
    ("SPRITE_LAYER3", 96),
    ("FLIP_X", 0x0400),
    ("FLIP_Y", 0x0800),
    ("COLOR_BANK", 0x1000),
    ("MODE_OFF", 0),
    ("MODE_TILES", 1),
    ("MODE_PIXELS", 2),
    ("WAVE_PULSE", 0),
    ("WAVE_TRIANGLE", 1),
    ("WAVE_SAW", 2),
    ("WAVE_SINE", 3),
    ("WAVE_NOISE", 4),
    ("WAVE_CUSTOM", 5),
    ("LOOP_NONE", LOOP_NONE),
    ("TYPE_NONE", 0),
    ("TYPE_PAD", 1),
    ("TYPE_CUSTOM", 2),
    ("PAD_UP", 1),
    ("PAD_DOWN", 2),
    ("PAD_LEFT", 4),
    ("PAD_RIGHT", 8),
    ("PAD_A", 16),
    ("PAD_B", 32),
    ("PAD_X", 64),
    ("PAD_Y", 128),
    ("PAD_HI_L", 1),
    ("PAD_HI_R", 2),
    ("PAD_HI_START", 4),
    ("PAD_HI_SELECT", 8),
    ("COPY_SOURCE", 0),
    ("COPY_DEST", 1),
    ("COPY_MODE", 2),
    ("COPY_ID", 4),
    ("COPY_FIRST", 6),
    ("COPY_COUNT", 10),
    ("COPY_TO", 12),
    ("COPY_ROWS", 14),
    ("COPY_FROM_STRIDE", 16),
    ("COPY_TO_STRIDE", 18),
    ("COPY_RECORD_SIZE", 20),
    ("COPY_RECTANGLE", RECTANGLE),
    ("COPY_SKIP_0", SKIP_0),
    ("MEM_ASSET", ASSET),
    ("MEM_RAM", RAM),
    ("MEM_VIDEO", VIDEO),
    ("MEM_AUDIO", AUDIO),
    ("MEM_SAVE", SAVE),
    ("MEM_FILL_BYTE", FILL_BYTE),
    ("MEM_FILL_WORD", FILL_WORD),
    ("SPRITE_USER", 6),
    ("SPRITE_COLOR", 5),
];

pub const COPY: i64 = 0xFC82;
pub const LOOP_NONE: i64 = 0xFFFF;
pub const RECTANGLE: i64 = 1;
pub const SKIP_0: i64 = 2;
pub const ASSET: i64 = 1;
pub const RAM: i64 = 2;
pub const VIDEO: i64 = 3;
pub const AUDIO: i64 = 4;
pub const SAVE: i64 = 5;
pub const FILL_BYTE: i64 = 6;
pub const FILL_WORD: i64 = 7;

/// Blocks of registers: name, first address, bytes apart, first number, how many, fields.
type Block = (&'static str, i64, i64, i64, i64, &'static [(&'static str, i64)]);

#[rustfmt::skip]
const BLOCKS: [Block; 5] = [
    ("SPRITE", 0xF000, 8, 0, 256,
        &[("X", 0), ("Y", 1), ("IMAGE", 2), ("ATTR", 4), ("COLOR", 5), ("USER", 6)]),
    ("LAYER", 0xFC00, 16, 0, 4,
        &[("MODE", 0), ("COLOR", 1), ("SCROLL_X", 2), ("SCROLL_Y", 4), ("ADDRESS", 6), ("WIDTH", 8), ("HEIGHT", 9)]),
    ("PORT", 0xFD00, 16, 1, 4,
        &[("TYPE", 0), ("CONNECTED", 1), ("HELD", 2), ("HELD_HI", 3), ("PRESSED", 4), ("PRESSED_HI", 5),
          ("RELEASED", 6), ("RELEASED_HI", 7), ("AXIS0", 8), ("AXIS1", 9), ("AXIS2", 10), ("AXIS3", 11),
          ("TOUCH_X", 12), ("TOUCH_Y", 13), ("TOUCHING", 14)]),
    ("SYNTH", 0xFE00, 16, 0, 6,
        &[("GATE", 0), ("WAVE", 1), ("PITCH", 2), ("PULSE", 4), ("ATTACK", 5), ("DECAY", 6), ("SUSTAIN", 7),
          ("RELEASE", 8), ("LEFT", 9), ("RIGHT", 10), ("WAVE_ADDRESS", 11), ("LEVEL", 13)]),
    ("PCM", 0xFE60, 16, 0, 2,
        &[("PLAY", 0), ("LEFT", 1), ("RIGHT", 2), ("START", 3), ("LENGTH", 5), ("LOOP", 7), ("RATE", 9),
          ("POSITION", 11)]),
];

const NOTES: [&str; 12] = ["C", "CS", "D", "DS", "E", "F", "FS", "G", "GS", "A", "AS", "B"];

static NAMES: LazyLock<HashMap<String, i64>> = LazyLock::new(|| {
    let mut names: HashMap<String, i64> = SINGLE.iter().map(|(name, value)| (name.to_string(), *value)).collect();
    for (block, base, size, first, count, fields) in BLOCKS {
        names.extend(fields.iter().map(|(field, offset)| (format!("{block}_{field}"), *offset)));
        for i in 0..count {
            let (name, address) = (format!("{block}{}", first + i), base + i * size);
            names.extend(fields.iter().map(|(field, offset)| (format!("{name}_{field}"), address + offset)));
            names.insert(name, address);
        }
    }
    for note in 12..=127 {
        names.insert(format!("NOTE_{}{}", NOTES[note as usize % 12], note / 12 - 1), note * 256);
    }
    names
});

pub fn value(name: &str) -> Option<i64> {
    NAMES.get(name).copied()
}

pub fn all() -> impl Iterator<Item = &'static str> {
    NAMES.keys().map(String::as_str)
}
