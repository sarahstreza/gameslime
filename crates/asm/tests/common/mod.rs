//! Helpers for assembling source written inside a test.
#![allow(dead_code)]

use slime_asm::{Map, Output, assemble};
use slime_core::Cart;

pub type Files<'a> = &'a [(&'a str, Vec<u8>)];

/// Lines that make a fragment a complete program. The fragment starts on line 5.
pub const PROLOGUE: &str = ".title \"Test\"\n.id \"test\"\n.reset test_start\ntest_start: jmp test_start\n";
/// The size of the start routine.
pub const PROLOGUE_SIZE: usize = 3;

/// The same for Game Slime 2. The fragment starts on line 6.
pub const PROLOGUE2: &str =
    ".console 2\n.title \"Test\"\n.id \"test\"\n.reset test_start\ntest_start: jmp test_start\n";
/// Where the fragment's first bytes are in the cartridge.
pub const FRAGMENT2: usize = 0x80 + 6;

/// Assemble `game.asm`. Errors come back as printed.
pub fn build_with(source: &str, files: Files) -> Result<Output, Vec<String>> {
    let read = |path: &str| {
        if path == "game.asm" {
            return Ok(source.as_bytes().to_vec());
        }
        files.iter().find(|(name, _)| *name == path).map(|(_, bytes)| bytes.clone()).ok_or("no such file".into())
    };
    let output =
        assemble("game.asm", &read).map_err(|errors| errors.iter().map(ToString::to_string).collect::<Vec<_>>())?;
    let rom = output.rom.clone();
    if slime_core2::cart::is_program(&rom) {
        slime_core2::Cart::load_program(rom).expect("the core accepts what the assembler writes");
    } else if slime_core2::cart::is_for::<slime_core2::Two>(&rom) {
        slime_core2::Cart::load(rom).expect("the core accepts what the assembler writes");
    } else if slime_core2::cart::is_for::<slime_core2::Station>(&rom) {
        slime_core2::Machine::station(rom).expect("the core accepts what the assembler writes");
    } else {
        Cart::load(rom).expect("the core accepts what the assembler writes");
    }
    Ok(output)
}

/// Assemble a game from the `games` folder, with the files it includes.
pub fn game(name: &str) -> Cart {
    game_with_map(name).0
}

/// The same, with the map of its labels and variables.
pub fn game_with_map(name: &str) -> (Cart, Map) {
    game_with(name, &[])
}

/// The same, with other files in place of some of its own.
pub fn game_with(name: &str, others: &[(&str, &[u8])]) -> (Cart, Map) {
    let folder = concat!(env!("CARGO_MANIFEST_DIR"), "/../../games");
    let read = |path: &str| match others.iter().find(|(other, _)| path.ends_with(other)) {
        Some((_, bytes)) => Ok(bytes.to_vec()),
        None => std::fs::read(path).map_err(|error| error.to_string()),
    };
    let output = assemble(&format!("{folder}/{name}.asm"), &read)
        .unwrap_or_else(|errors| panic!("{}", errors.iter().map(ToString::to_string).collect::<Vec<_>>().join("\n")));
    (Cart::load(output.rom).unwrap(), output.map)
}

pub fn fragment_with(source: &str, files: Files) -> Result<Output, Vec<String>> {
    build_with(&format!("{PROLOGUE}{source}"), files)
}

/// The first `size` bytes a fragment puts in bank 0.
pub fn bytes(source: &str, size: usize) -> Vec<u8> {
    let output = fragment_with(source, &[]).unwrap_or_else(|errors| panic!("{source}\n{}", errors.join("\n")));
    output.rom[0x40 + PROLOGUE_SIZE..][..size].to_vec()
}

/// A PNG with 8-bit red, green, blue and alpha.
pub fn png(width: u32, pixels: &[[u8; 4]]) -> Vec<u8> {
    let mut file = Vec::new();
    let mut encoder = png::Encoder::new(&mut file, width, pixels.len() as u32 / width);
    encoder.set_color(png::ColorType::Rgba);
    encoder.write_header().unwrap().write_image_data(pixels.as_flattened()).unwrap();
    file
}

/// A mono 8-bit WAV.
pub fn wav(rate: u32, samples: &[u8]) -> Vec<u8> {
    let mut file = b"RIFF\0\0\0\0WAVEfmt \x10\0\0\0\x01\0\x01\0".to_vec();
    file.extend(rate.to_le_bytes());
    file.extend(rate.to_le_bytes());
    file.extend(b"\x01\0\x08\0data");
    file.extend((samples.len() as u32).to_le_bytes());
    file.extend(samples);
    file
}
