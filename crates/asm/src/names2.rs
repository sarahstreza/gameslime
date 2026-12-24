//! Every built-in name of Game Slime 2 and its value, as listed in `docs/2/ASM.md`.

use slime_core2::memory::{PALETTES, SAVE, SPRITES, VIDEO};
use slime_core2::video::{HEIGHT, WIDTH};
use std::collections::BTreeMap;
use std::sync::LazyLock;

pub const COPY: i64 = 0xFF_0010;
pub const SKIP_0: i64 = 1;
pub const SKIP_CLEAR: i64 = 2;
pub const FILL: i64 = 3;

const SINGLE: [(&str, i64); 203] = [
    ("LINE", 0xFF_0000),
    ("LINE_TARGET", 0xFF_0002),
    ("FRAME", 0xFF_0004),
    ("INT_ENABLE", 0xFF_0006),
    ("RANDOM", 0xFF_0008),
    ("SEED", 0xFF_000A),
    ("LOG", 0xFF_000C),
    ("BACKDROP", 0xFF_000E),
    ("COPY", COPY),
    ("SPRITES_LOST", 0xFF_0014),
    ("SCENE", 0xFF_0018),
    ("SCENE_BUSY", 0xFF_001C),
    ("SCENE_TIME", 0xFF_001E),
    ("INT_VBLANK", 1),
    ("INT_LINE", 2),
    ("VIDEO", VIDEO as i64),
    ("SAVE", SAVE as i64),
    ("PALETTES", PALETTES as i64),
    ("SPRITES", SPRITES as i64),
    ("SPRITE_COUNT", 512),
    ("SPRITE_SIZE", SPRITE_SIZE),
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
    ("SPRITE_FLIP_X", 0x100),
    ("SPRITE_FLIP_Y", 0x200),
    ("SPRITE_LAYER0", 0),
    ("SPRITE_LAYER1", 0x400),
    ("SPRITE_LAYER2", 0x800),
    ("SPRITE_LAYER3", 0xC00),
    ("SPRITE_CUT", 0x1000),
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
    ("PORT_SIZE", PORT_SIZE),
    ("TYPE_NONE", 0),
    ("TYPE_PAD", 1),
    ("PAD_UP", 1),
    ("PAD_DOWN", 2),
    ("PAD_LEFT", 4),
    ("PAD_RIGHT", 8),
    ("PAD_A", 16),
    ("PAD_B", 32),
    ("PAD_X", 64),
    ("PAD_Y", 128),
    ("PAD_L", 0x100),
    ("PAD_R", 0x200),
    ("PAD_START", 0x400),
    ("PAD_SELECT", 0x800),
    ("PAD_L2", 0x1000),
    ("PAD_R2", 0x2000),
    ("SYNTH_COUNT", 12),
    ("SYNTH_SIZE", CHANNEL_SIZE),
    ("SAMPLE_COUNT", 8),
    ("SAMPLE_SIZE", CHANNEL_SIZE),
    ("MASTER_LEFT", 0xFF_0600),
    ("MASTER_RIGHT", 0xFF_0602),
    ("ECHO_DELAY", 0xFF_0604),
    ("ECHO_FEEDBACK", 0xFF_0606),
    ("ECHO_DAMP", 0xFF_0608),
    ("ECHO_LEFT", 0xFF_060A),
    ("ECHO_RIGHT", 0xFF_060C),
    ("WAVE_PULSE", 0),
    ("WAVE_TRIANGLE", 1),
    ("WAVE_SAW", 2),
    ("WAVE_SINE", 3),
    ("WAVE_NOISE", 4),
    ("WAVE_CUSTOM", 5),
    ("FORMAT_16", 1),
    ("FORMAT_STEREO", 2),
    ("LOOP_NONE", 0xFFFF_FFFF),
    ("INSTRUMENT_CONNECTION", 0),
    ("INSTRUMENT_FEEDBACK", 2),
    ("INSTRUMENT_WAVE", 4),
    ("INSTRUMENT_OPERATORS", 8),
    ("INSTRUMENT_SIZE", 88),
    ("OPERATOR_WAVE", 0),
    ("OPERATOR_PULSE", 2),
    ("OPERATOR_MULTIPLE", 4),
    ("OPERATOR_DETUNE", 6),
    ("OPERATOR_LEVEL", 8),
    ("OPERATOR_ATTACK", 10),
    ("OPERATOR_DECAY", 12),
    ("OPERATOR_SUSTAIN", 14),
    ("OPERATOR_FADE", 16),
    ("OPERATOR_RELEASE", 18),
    ("OPERATOR_SIZE", 20),
    ("SCENE_END", 0),
    ("SCENE_PICTURE", 1),
    ("SCENE_CAMERA", 2),
    ("SCENE_LIGHTS", 3),
    ("SCENE_FOG", 4),
    ("SCENE_MATERIALS", 5),
    ("SCENE_MESH", 6),
    ("COMMAND_CODE", 0),
    ("COMMAND_COUNT", 2),
    ("COMMAND_RECORD", 4),
    ("COMMAND_PLACES", 8),
    ("COMMAND_SIZE", 12),
    ("PICTURE_IMAGE", 0),
    ("PICTURE_WIDTH", 4),
    ("PICTURE_HEIGHT", 6),
    ("PICTURE_STRIDE", 8),
    ("PICTURE_MODE", 10),
    ("PICTURE_COLOR", 12),
    ("PICTURE_DITHER", 1),
    ("PICTURE_KEEP", 2),
    ("PICTURE_SIZE", 16),
    ("CAMERA_X", 0),
    ("CAMERA_Y", 4),
    ("CAMERA_Z", 8),
    ("CAMERA_ANGLE_X", 12),
    ("CAMERA_ANGLE_Y", 14),
    ("CAMERA_ANGLE_Z", 16),
    ("CAMERA_ZOOM", 20),
    ("CAMERA_NEAR", 24),
    ("CAMERA_CENTER_X", 28),
    ("CAMERA_CENTER_Y", 30),
    ("CAMERA_SIZE", 32),
    ("LIGHT_KIND", 0),
    ("LIGHT_COLOR", 2),
    ("LIGHT_X", 4),
    ("LIGHT_Y", 8),
    ("LIGHT_Z", 12),
    ("LIGHT_REACH", 16),
    ("LIGHT_BASE", 0),
    ("LIGHT_SUN", 1),
    ("LIGHT_LAMP", 2),
    ("LIGHT_SIZE", 20),
    ("FOG_START", 0),
    ("FOG_FULL", 4),
    ("FOG_COLOR", 8),
    ("FOG_SIZE", 12),
    ("MATERIAL_MODE", 0),
    ("MATERIAL_PALETTE", 2),
    ("MATERIAL_IMAGE", 4),
    ("MATERIAL_WIDTH", 8),
    ("MATERIAL_HEIGHT", 10),
    ("MATERIAL_LEVELS", 12),
    ("MATERIAL_ALPHA", 14),
    ("MATERIAL_COLOR", 16),
    ("MATERIAL_GLOW", 18),
    ("MATERIAL_SMOOTH", 0x100),
    ("MATERIAL_CLAMP", 0x200),
    ("MATERIAL_FLAT", 0x400),
    ("MATERIAL_SHINY", 0x800),
    ("MATERIAL_BOTH_SIDES", 0x1000),
    ("MATERIAL_SIZE", 20),
    ("PLACE_PARENT", 0),
    ("PLACE_ANGLE_X", 2),
    ("PLACE_ANGLE_Y", 4),
    ("PLACE_ANGLE_Z", 6),
    ("PLACE_X", 8),
    ("PLACE_Y", 12),
    ("PLACE_Z", 16),
    ("PLACE_SCALE_X", 20),
    ("PLACE_SCALE_Y", 24),
    ("PLACE_SCALE_Z", 28),
    ("PLACE_SIZE", 32),
    ("MESH_CORNERS", 0),
    ("MESH_TRIANGLES", 2),
    ("MESH_PARTS", 4),
    ("MESH_SCALE", 8),
    ("MESH_RADIUS", 12),
    ("MESH_SIZE", 16),
    ("CORNER_X", 0),
    ("CORNER_Y", 2),
    ("CORNER_Z", 4),
    ("CORNER_NORMAL", 6),
    ("CORNER_PART", 9),
    ("CORNER_U", 10),
    ("CORNER_V", 12),
    ("CORNER_COLOR", 14),
    ("CORNER_SIZE", 16),
    ("TRIANGLE_SIZE", 8),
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

/// Bytes from one sprite's record to the next.
const SPRITE_SIZE: i64 = 32;
/// The fields of a sprite and their offsets.
const SPRITE_FIELDS: [(&str, i64); 13] = [
    ("X", 0),
    ("Y", 2),
    ("IMAGE", 4),
    ("WIDTH", 8),
    ("HEIGHT", 10),
    ("MODE", 12),
    ("PALETTE", 14),
    ("ANGLE", 16),
    ("SCALE_X", 18),
    ("SCALE_Y", 20),
    ("SHEAR", 22),
    ("ALPHA", 24),
    ("USER", 26),
];

const PORTS: i64 = 0xFF_0200;
/// Bytes from the registers of one controller port to those of the next.
const PORT_SIZE: i64 = 0x20;
const PORT_FIELDS: [(&str, i64); 8] = [
    ("TYPE", 0),
    ("HELD", 2),
    ("PRESSED", 4),
    ("RELEASED", 6),
    ("LEFT_X", 8),
    ("LEFT_Y", 10),
    ("RIGHT_X", 12),
    ("RIGHT_Y", 14),
];

const SYNTHS: i64 = 0xFF_0300;
const SAMPLES: i64 = 0xFF_0500;
/// Bytes from the registers of one sound channel to those of the next.
const CHANNEL_SIZE: i64 = 0x20;
const SYNTH_FIELDS: [(&str, i64); 8] = [
    ("GATE", 0),
    ("PITCH", 2),
    ("INSTRUMENT", 4),
    ("LEFT", 8),
    ("RIGHT", 10),
    ("ECHO", 12),
    ("TIMBRE", 14),
    ("PLAYING", 16),
];
const SAMPLE_FIELDS: [(&str, i64); 11] = [
    ("PLAY", 0),
    ("FORMAT", 2),
    ("START", 4),
    ("LENGTH", 8),
    ("LOOP", 12),
    ("RATE", 16),
    ("LEFT", 18),
    ("RIGHT", 20),
    ("ECHO", 22),
    ("RELEASE", 24),
    ("POSITION", 28),
];

/// Blocks of registers: name, first address, bytes apart, first number, how many, fields.
type Block = (&'static str, i64, i64, i64, i64, &'static [(&'static str, i64)]);

static NAMES: LazyLock<BTreeMap<String, i64>> = LazyLock::new(|| {
    let mut names: BTreeMap<String, i64> = SINGLE.iter().map(|(name, value)| (name.to_string(), *value)).collect();
    let blocks: [Block; 5] = [
        ("LAYER", LAYERS, LAYER_SIZE, 0, 4, &LAYER_FIELDS),
        ("SPRITE", SPRITES.into(), SPRITE_SIZE, 0, 512, &SPRITE_FIELDS),
        ("PORT", PORTS, PORT_SIZE, 1, 4, &PORT_FIELDS),
        ("SYNTH", SYNTHS, CHANNEL_SIZE, 0, 12, &SYNTH_FIELDS),
        ("SAMPLE", SAMPLES, CHANNEL_SIZE, 0, 8, &SAMPLE_FIELDS),
    ];
    for (block, address, size, first, count, fields) in blocks {
        names.extend(fields.iter().map(|(field, offset)| (format!("{block}_{field}"), *offset)));
        for number in 0..count {
            let (name, start) = (format!("{block}{}", first + number), address + number * size);
            names.extend(fields.iter().map(|(field, offset)| (format!("{name}_{field}"), start + offset)));
            names.insert(name, start);
        }
    }
    names
});

pub fn value(name: &str) -> Option<i64> {
    NAMES.get(name).copied()
}

pub fn all() -> impl Iterator<Item = &'static str> {
    NAMES.keys().map(String::as_str)
}
