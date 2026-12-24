//! Every built-in name of Game Slime 2 and its value, as listed in `docs/2/ASM.md`.

use slime_core2::memory::{PALETTES, SAVE, VIDEO};
use slime_core2::video::{HEIGHT, WIDTH};
use std::collections::BTreeMap;
use std::sync::LazyLock;

pub const COPY: i64 = 0xFF_0010;
pub const SKIP_0: i64 = 1;
pub const SKIP_CLEAR: i64 = 2;
pub const FILL: i64 = 3;

const SINGLE: [(&str, i64); 48] = [
    ("LINE", 0xFF_0000),
    ("LINE_TARGET", 0xFF_0002),
    ("FRAME", 0xFF_0004),
    ("INT_ENABLE", 0xFF_0006),
    ("RANDOM", 0xFF_0008),
    ("SEED", 0xFF_000A),
    ("LOG", 0xFF_000C),
    ("BACKDROP", 0xFF_000E),
    ("COPY", COPY),
    ("INT_VBLANK", 1),
    ("INT_LINE", 2),
    ("VIDEO", VIDEO as i64),
    ("SAVE", SAVE as i64),
    ("PALETTES", PALETTES as i64),
    ("PALETTE_SIZE", 512),
    ("SCREEN_WIDTH", WIDTH as i64),
    ("SCREEN_HEIGHT", HEIGHT as i64),
    ("COPY_MODE", 0),
    ("COPY_ROWS", 2),
    ("COPY_FROM", 4),
    ("COPY_TO", 8),
    ("COPY_COUNT", 12),
    ("COPY_FROM_STRIDE", 16),
    ("COPY_TO_STRIDE", 18),
    ("COPY_RECORD_SIZE", 20),
    ("COPY_SKIP_0", SKIP_0),
    ("COPY_SKIP_CLEAR", SKIP_CLEAR),
    ("COPY_FILL", FILL),
    ("MODE_TILES", 1),
    ("MODE_INDEXED", 2),
    ("MODE_DIRECT", 3),
    ("MODE_WRAP", 4),
    ("MODE_TRANSFORM", 8),
    ("MODE_LINES", 16),
    ("BLEND_MIX", 32),
    ("BLEND_ADD", 64),
    ("BLEND_SUBTRACT", 96),
    ("TILE_OFFSET", 1 << 16),
    ("TILE_PALETTE", 1 << 24),
    ("FLIP_X", 1 << 28),
    ("FLIP_Y", 1 << 29),
    ("LINE_U", 0),
    ("LINE_V", 4),
    ("LINE_DU", 8),
    ("LINE_DV", 12),
    ("LINE_RECORD_SIZE", 16),
    ("COLOR_SOLID", 0x8000),
    ("LAYER_SIZE", LAYER_SIZE),
];

const LAYERS: i64 = 0xFF_0100;
/// Bytes from one layer's registers to the next.
const LAYER_SIZE: i64 = 0x40;
/// The registers of a layer and their offsets.
const LAYER_FIELDS: [(&str, i64); 22] = [
    ("MODE", 0),
    ("PALETTE", 2),
    ("IMAGE", 4),
    ("MAP", 8),
    ("WIDTH", 12),
    ("HEIGHT", 14),
    ("X_FINE", 16),
    ("X", 18),
    ("Y_FINE", 20),
    ("Y", 22),
    ("CENTER_X", 24),
    ("CENTER_Y", 26),
    ("ANGLE", 28),
    ("SCALE_X", 30),
    ("SCALE_Y", 32),
    ("SHEAR", 34),
    ("LINES", 36),
    ("ALPHA", 40),
    ("CUT_LEFT", 42),
    ("CUT_TOP", 44),
    ("CUT_RIGHT", 46),
    ("CUT_BOTTOM", 48),
];

static NAMES: LazyLock<BTreeMap<String, i64>> = LazyLock::new(|| {
    let mut names: BTreeMap<String, i64> = SINGLE.iter().map(|(name, value)| (name.to_string(), *value)).collect();
    for layer in 0..4 {
        let start = LAYERS + layer * LAYER_SIZE;
        names.insert(format!("LAYER{layer}"), start);
        names.extend(LAYER_FIELDS.iter().map(|(field, offset)| (format!("LAYER{layer}_{field}"), start + offset)));
    }
    names.extend(LAYER_FIELDS.iter().map(|(field, offset)| (format!("LAYER_{field}"), *offset)));
    names
});

pub fn value(name: &str) -> Option<i64> {
    NAMES.get(name).copied()
}

pub fn all() -> impl Iterator<Item = &'static str> {
    NAMES.keys().map(String::as_str)
}
