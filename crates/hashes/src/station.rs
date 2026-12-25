//! One case for Slime Station 1. The parts it shares with Game Slime 2 have theirs there. This one has
//! what differs: the larger screen, the timer, the keyboard, faults and stacks.

use crate::{Data, Hash};
use slime_core2::keyboard::{Action, KeyEvent};
use slime_core2::{Machine, Model, Station};

/// What `station.asm` assembles to, in hexadecimal.
const CARTRIDGE: &str = concat!(
    "8000e00000000000534c494d03bc010000000000000000016861736800000000",
    "4861736800000000000000000000000000000000000000000000000000000000",
    "0000000000000000000000000000000000000000000000000000000000000000",
    "0000000000000000000000000000000000000000000000000000000000000000",
    "38003100a801e00035001000ff00390031009001e00035002408ff0031005801",
    "e00035002008ff0031001401e00035001808ff0031002a01e00035001c08ff00",
    "11004d0015000e08ff0031000000000835000401ff001100800215000c01ff00",
    "1100e00115000e01ff001100060015000001ff0011000c0015000600ff000300",
    "12100800ff0015010e00ff008070c0000001e000180212201201ff0050200300",
    "15021201ff001920c50012004008ff004800d0005601e00012004208ff001210",
    "4408ff0012204608ff0015004808ff00c0002a01e000c50012303008ff001503",
    "0c00ff004833d1005801e0001130010015034808ff0015033208ff0031009c01",
    "e00035003408ff000300c0008000e00000200001001000010020000100400001",
    "003000010040000100000100000000010040d0000002000000000000",
);

fn cartridge() -> Vec<u8> {
    let digit = |digit: u8| char::from(digit).to_digit(16).expect("a digit") as u8;
    CARTRIDGE.as_bytes().chunks(2).map(|pair| digit(pair[0]) << 4 | digit(pair[1])).collect()
}

pub fn station() -> u64 {
    let (mut hash, mut data) = (Hash::new(), Data(21));
    let mut m = Machine::station(cartridge()).expect("a valid cartridge");
    m.ram_mut()[..512].fill_with(|| data.byte());
    let pixels = Station::WIDTH * Station::HEIGHT;
    m.video_mut()[..pixels].fill_with(|| data.byte());
    for _ in 0..30 {
        for _ in 0..data.below(4) {
            let action = [Action::Press, Action::Repeat, Action::Release][data.below(3)];
            // Key 1 is the one that is no fault.
            let key = if data.byte() < 128 { 1 } else { data.byte() };
            let character = u16::from_le_bytes([data.byte(), data.byte()]);
            m.add_key(KeyEvent { key, action, character, modifiers: data.byte() });
        }
        m.run_frames(1).expect("its handler takes every fault");
        hash.bytes(m.cpu.to_string().bytes());
        hash.bytes(m.cycles().to_le_bytes());
        hash.bytes(m.picture().iter().copied());
    }
    hash.bytes(m.log().iter().copied());
    hash.0
}

#[test]
fn the_cartridge_is_what_its_source_makes() {
    let read = |_: &str| Ok(include_bytes!("station.asm").to_vec());
    let output = slime_asm::assemble("station.asm", &read).unwrap_or_else(|errors| panic!("{}", errors[0]));
    let hex: String = output.rom.iter().map(|byte| format!("{byte:02x}")).collect();
    assert!(hex == CARTRIDGE, "it should be: {hex}");
}

/// Otherwise the hash says little.
#[test]
fn the_program_does_what_it_is_for() {
    let mut m = Machine::station(cartridge()).expect("a valid cartridge");
    m.run_frames(1).unwrap();
    let first = m.picture().to_vec();
    m.ram_mut()[..512].fill(0xFF);
    m.video_mut()[..2].copy_from_slice(&[1, 2]);
    m.add_key(KeyEvent { key: 3, ..KeyEvent::default() });
    for _ in 0..3 {
        m.run_frames(1).unwrap();
    }
    assert!(m.log().starts_with(b"stopped: "), "{:?}", String::from_utf8_lossy(m.log()));
    assert!(m.picture() != first);
}
