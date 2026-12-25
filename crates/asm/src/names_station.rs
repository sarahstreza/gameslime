//! Every built-in name of Slime Station 1 and its value, as listed in `docs/station/ASM.md`. Most are
//! those of Game Slime 2, whose parts it is made of.

use crate::names2;
use slime_core2::keyboard::KEYS;
use slime_core2::{Model, Station};
use std::collections::BTreeMap;
use std::sync::LazyLock;

/// Names that the console does not have, or has with another value.
const OWN: [(&str, i64); 40] = [
    ("VIDEO", Station::VIDEO.start as i64),
    ("SCREEN_WIDTH", Station::WIDTH as i64),
    ("SCREEN_HEIGHT", Station::HEIGHT as i64),
    ("INT_TIMER", 4),
    ("INT_KEYS", 8),
    ("RAM_SIZE", 0xFF_0800),
    ("VIDEO_SIZE", 0xFF_0804),
    ("CPU_SPEED", 0xFF_0808),
    ("SCENE_SPEED", 0xFF_080C),
    ("TIMER", 0xFF_080E),
    ("LINES_PER_SECOND", 38_400),
    ("HANDLER_VBLANK", 0xFF_0810),
    ("HANDLER_LINE", 0xFF_0814),
    ("HANDLER_TIMER", 0xFF_0818),
    ("HANDLER_KEYS", 0xFF_081C),
    ("HANDLER_FAULT", 0xFF_0820),
    ("FAULT_STACK", 0xFF_0824),
    ("FAULT_PC", 0xFF_0828),
    ("FAULT_SP", 0xFF_082C),
    ("FAULT_TEXT", 0xFF_0830),
    ("FAULT_DONE", 0xFF_0832),
    ("STACK", 0xFF_0834),
    ("STACK_POINTER", 0xFF_0838),
    ("STACK_NOW", 0),
    ("STACK_LOW", 4),
    ("STACK_HIGH", 8),
    ("STACK_RECORD_SIZE", 12),
    ("KEY_COUNT", 0xFF_0840),
    ("KEY_CODE", 0xFF_0842),
    ("KEY_CHAR", 0xFF_0844),
    ("KEY_MODIFIERS", 0xFF_0846),
    ("KEY_NEXT", 0xFF_0848),
    ("KEYS_DOWN", 0xFF_0850),
    ("KEY_NUMBER", 0xFF),
    ("KEY_REPEATED", 1 << 14),
    ("KEY_RELEASED", 1 << 15),
    ("MODIFIER_SHIFT", 1),
    ("MODIFIER_CONTROL", 2),
    ("MODIFIER_ALT", 4),
    ("MODIFIER_COMMAND", 8),
];

static NAMES: LazyLock<BTreeMap<String, i64>> = LazyLock::new(|| {
    // There is no save RAM.
    let shared = names2::all().filter(|name| *name != "SAVE");
    let mut names: BTreeMap<String, i64> =
        shared.map(|name| (name.into(), names2::value(name).expect("it is a name"))).collect();
    names.extend(OWN.iter().map(|(name, value)| (name.to_string(), *value)));
    names.extend(KEYS.iter().map(|(number, name)| (format!("KEY_{}", name.to_uppercase()), i64::from(*number))));
    names
});

pub fn value(name: &str) -> Option<i64> {
    NAMES.get(name).copied()
}

pub fn all() -> impl Iterator<Item = &'static str> {
    NAMES.keys().map(String::as_str)
}
