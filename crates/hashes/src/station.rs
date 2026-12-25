//! One case for Slime Station 1. The parts it shares with Game Slime 2 have theirs there. This one has
//! what differs: the larger screen, the timer, the keyboard, faults, stacks, a disk
//! and the clock.

use crate::{Data, Hash};
use slime_core2::device::{Speed, Type};
use slime_core2::keyboard::{Action, KeyEvent};
use slime_core2::{Device, Machine, Model, Station};

/// What `station.asm` assembles to, in hexadecimal.
const CARTRIDGE: &str = concat!(
    "8000e00000000000534c494d0344020000000000020000016861736800000000",
    "4861736800000000000000000000000000000000000000000000000000000000",
    "0000000000000000000000000000000000000000000000000000000000000000",
    "0000000000000000000000000000000000000000000000000000000000000000",
    "380031002e02e00035001000ff00390031001602e00035003408ff003100de01",
    "e00035003008ff0031003801e00035001808ff003100b001e00035001c08ff00",
    "31004e01e00035002008ff0011004d0015000e08ff0031000000000835000401",
    "ff001100800215000c01ff001100e00115000e01ff001100060015000001ff00",
    "11001c0015000600ff0012004209ff004800d1002201e00011200100c2006401",
    "e000030012100800ff0015010e00ff008070c0002401e000180212201201ff00",
    "5020030015021201ff001920c500180212200000000157200300c2006401e000",
    "1920c500380015020000000132004c08ff0012100000ff0055000f0055100f00",
    "40011110000035004c09ff008b000b0088000000000835005009ff0011000200",
    "15005409ff0015025609ff003900c40012005008ff004800d000dc01e0001200",
    "5208ff0012105408ff0012205608ff0015005808ff00c000b001e000c5001230",
    "4008ff0015030c00ff004833d100de01e0001130010015035808ff0015034208",
    "ff0031002202e00035004408ff000300c0008000e00000200001001000010020",
    "000100400001003000010040000100000100000000010040d000000200000000",
    "00000000",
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
    let disk = (0..32 * 512).map(|_| data.byte()).collect();
    m.plug(1, Some(Device::new(Type::Disk, "Test", Speed { delay: 5, rate: 300 }, disk)));
    m.set_clock(12);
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
    hash.bytes(m.device(1).expect("it is still there").data().iter().copied());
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
