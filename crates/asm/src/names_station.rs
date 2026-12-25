//! Every built-in name of Slime Station 1 and its value, as listed in `docs/station/ASM.md`. Most are
//! those of Game Slime 2, whose parts it is made of.

use crate::names2;
use slime_core2::keyboard::KEYS;
use slime_core2::{Model, Station};
use std::collections::BTreeMap;
use std::sync::LazyLock;

/// Names that the console does not have, or has with another value.
const OWN: [(&str, i64); 61] = [
    ("VIDEO", Station::VIDEO.start as i64),
    ("SCREEN_WIDTH", Station::WIDTH as i64),
    ("SCREEN_HEIGHT", Station::HEIGHT as i64),
    ("INT_TIMER", 4),
    ("INT_KEYS", 8),
    ("INT_DEVICES", 16),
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
    ("HANDLER_DEVICES", 0xFF_0820),
    ("HANDLER_FAULT", 0xFF_0830),
    ("FAULT_STACK", 0xFF_0834),
    ("FAULT_PC", 0xFF_0838),
    ("FAULT_SP", 0xFF_083C),
    ("FAULT_TEXT", 0xFF_0840),
    ("FAULT_DONE", 0xFF_0842),
    ("STACK", 0xFF_0844),
    ("STACK_POINTER", 0xFF_0848),
    ("STACK_NOW", 0),
    ("STACK_LOW", 4),
    ("STACK_HIGH", 8),
    ("STACK_RECORD_SIZE", 12),
    ("CLOCK", 0xFF_084C),
    ("KEY_COUNT", 0xFF_0850),
    ("KEY_CODE", 0xFF_0852),
    ("KEY_CHAR", 0xFF_0854),
    ("KEY_MODIFIERS", 0xFF_0856),
    ("KEY_NEXT", 0xFF_0858),
    ("KEYS_DOWN", 0xFF_0860),
    ("HAND_OVER", 0xFF_0880),
    ("HAND_OVER_ENLARGED", 0x100),
    ("KEY_NUMBER", 0xFF),
    ("KEY_REPEATED", 1 << 14),
    ("KEY_RELEASED", 1 << 15),
    ("MODIFIER_SHIFT", 1),
    ("MODIFIER_CONTROL", 2),
    ("MODIFIER_ALT", 4),
    ("MODIFIER_COMMAND", 8),
    ("DEVICE_SIZE", DEVICE_SIZE),
    ("TYPE_DISK", 1),
    ("TYPE_CARTRIDGE", 2),
    ("TYPE_NETWORK", 3),
    ("READ_BLOCKS", 1),
    ("WRITE_BLOCKS", 2),
    ("SEND_MESSAGE", 3),
    ("RECEIVE_MESSAGE", 4),
    // Registers of a port that only a network adapter has.
    ("NETWORK_TO", 12),
    ("NETWORK_NUMBER", 24),
    ("NETWORK_PRESENT", 26),
    ("NETWORK_WAITING", 28),
    ("NETWORK_FROM", 30),
    ("BLOCK_SIZE", 512),
    ("SETTINGS", 0xC0_0000),
    ("SETTINGS_SIZE", 256),
];

/// Bytes from the registers of one port to those of the next.
const DEVICE_SIZE: i64 = 64;
/// The registers of a port, for the device in it.
const DEVICE_FIELDS: [(&str, i64); 10] = [
    ("TYPE", 0),
    ("BUSY", 2),
    ("BLOCKS", 4),
    ("DELAY", 8),
    ("RATE", 10),
    ("BLOCK", 12),
    ("ADDRESS", 16),
    ("COUNT", 20),
    ("COMMAND", 22),
    ("NAME", 32),
];

static NAMES: LazyLock<BTreeMap<String, i64>> = LazyLock::new(|| {
    // There is no save RAM, whose place the settings have, and no link port, but a network adapter.
    let shared = names2::all().filter(|name| *name != "SAVE" && !name.starts_with("LINK_"));
    let mut names: BTreeMap<String, i64> =
        shared.map(|name| (name.into(), names2::value(name).expect("it is a name"))).collect();
    names.extend(OWN.iter().map(|(name, value)| (name.to_string(), *value)));
    names.extend(DEVICE_FIELDS.iter().map(|(field, offset)| (format!("DEVICE_{field}"), *offset)));
    for number in 0..4 {
        let (name, start) = (format!("DEVICE{}", number + 1), 0xFF_0900 + number * DEVICE_SIZE);
        names.extend(DEVICE_FIELDS.iter().map(|(field, offset)| (format!("{name}_{field}"), start + offset)));
        names.insert(name, start);
    }
    names.extend(KEYS.iter().map(|(number, name)| (format!("KEY_{}", name.to_uppercase()), i64::from(*number))));
    names
});

pub fn value(name: &str) -> Option<i64> {
    NAMES.get(name).copied()
}

pub fn all() -> impl Iterator<Item = &'static str> {
    NAMES.keys().map(String::as_str)
}
