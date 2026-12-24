//! Every built-in name of Game Slime 2 and its value, as listed in `docs/2/ASM.md`.

const NAMES: [(&str, i64); 9] = [
    ("LINE", 0xFF_0000),
    ("LINE_TARGET", 0xFF_0002),
    ("FRAME", 0xFF_0004),
    ("INT_ENABLE", 0xFF_0006),
    ("RANDOM", 0xFF_0008),
    ("SEED", 0xFF_000A),
    ("LOG", 0xFF_000C),
    ("INT_VBLANK", 1),
    ("INT_LINE", 2),
];

pub fn value(name: &str) -> Option<i64> {
    NAMES.iter().find(|(known, _)| *known == name).map(|(_, value)| *value)
}

pub fn all() -> impl Iterator<Item = &'static str> {
    NAMES.iter().map(|(name, _)| *name)
}
