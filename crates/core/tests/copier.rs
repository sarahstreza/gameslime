//! The copier: every memory and mode, its cost, and everything that stops it.

mod common;

use common::{machine, poke, put, rom, set_w, word};
use slime_core::cart::AssetError;
use slime_core::copier::CopyError;
use slime_core::{Cart, CartError, Machine, Stop};

const RECORD: u16 = 0x9000;
const RAM: u8 = 2;
const VIDEO: u8 = 3;
const AUDIO: u8 = 4;
const SAVE: u8 = 5;

/// The fields of a record, in order.
#[derive(Clone, Copy, Default)]
struct Record {
    source: u8,
    dest: u8,
    mode: u8,
    reserved: u8,
    id: u16,
    first: u32,
    count: u16,
    to: u16,
    rows: u16,
    from_stride: u16,
    to_stride: u16,
}

impl Record {
    fn bytes(self) -> Vec<u8> {
        let mut bytes = vec![self.source, self.dest, self.mode, self.reserved];
        bytes.extend(word(self.id));
        bytes.extend(self.first.to_le_bytes());
        for field in [self.count, self.to, self.rows, self.from_stride, self.to_stride] {
            bytes.extend(word(field));
        }
        assert_eq!(bytes.len(), 20);
        bytes
    }
}

/// `stw [COPY], w0`, which takes 6 cycles without the copy.
const START_COPY: [u8; 4] = [0x25, 0, 0x82, 0xFC];

/// Two assets: 2 tiles of 1s and 2s, then 6 samples 11 to 16. They share the last bank.
fn cart_with_assets() -> Vec<u8> {
    let mut rom = rom(&START_COPY.repeat(8));
    rom[0x0E] = 2;
    rom[0x10..0x14].copy_from_slice(&0xC000u32.to_le_bytes());
    put(&mut rom, 3, 0x4000, &[1, 0, 1, 0, 0x40, 0xC0, 0, 0, 128, 0, 0, 0, 0, 0, 0, 0]);
    put(&mut rom, 3, 0x4010, &[5, 0, 2, 0, 0xC0, 0xC0, 0, 0, 6, 0, 0, 0, 0x40, 0x1F, 5, 0]);
    put(&mut rom, 3, 0x4040, &[[1; 64], [2; 64]].concat());
    put(&mut rom, 3, 0x40C0, &[11, 12, 13, 14, 15, 16]);
    rom
}

/// A machine about to copy. Work RAM from $8000 holds 1, 2, 3 and so on to 200.
fn ready() -> Machine {
    let mut m = common::boot(cart_with_assets());
    poke(&mut m, 0x8000, &(1..=200).collect::<Vec<u8>>());
    m
}

fn copy(m: &mut Machine, record: Record) -> Result<u64, Stop> {
    poke(m, RECORD, &record.bytes());
    set_w(m, 0, RECORD);
    let before = m.cycles();
    m.step().map_err(|report| report.reason)?;
    Ok(m.cycles() - before - 6)
}

#[test]
fn between_every_pair_of_memories() {
    // Work RAM to each other memory, back to work RAM, and on to the next.
    let mut m = ready();
    let linear = |source, dest, first, to| Record { source, dest, first, to, count: 5, ..Record::default() };
    assert_eq!(copy(&mut m, linear(RAM, VIDEO, 0x8002, 0xFFFB)), Ok(20 + 5 + 5));
    assert_eq!(m.video()[0xFFFA..], [0, 3, 4, 5, 6, 7]);
    assert_eq!(copy(&mut m, linear(VIDEO, AUDIO, 0xFFFB, 0)), Ok(30));
    assert_eq!(m.audio()[..6], [3, 4, 5, 6, 7, 0]);
    assert!(!m.take_save_changed());
    assert_eq!(copy(&mut m, linear(AUDIO, SAVE, 1, 0x1FFB)), Ok(30));
    assert_eq!(m.save()[0x1FFA..], [0, 4, 5, 6, 7, 0]);
    assert!(m.take_save_changed());
    assert!(!m.take_save_changed());
    assert_eq!(copy(&mut m, linear(SAVE, RAM, 0x1FFB, 0xFBFB)), Ok(30));
    assert_eq!(m.peek(0xFBFB), Some(4));
    assert_eq!(m.peek(0xFBFF), Some(0));
}

#[test]
fn assets_count_in_elements() {
    let mut m = ready();
    let record = Record { source: 1, dest: VIDEO, id: 1, first: 1, count: 1, to: 100, ..Record::default() };
    assert_eq!(copy(&mut m, record), Ok(20 + 16 + 64 + 64));
    assert_eq!(m.video()[99..101], [0, 2]);
    assert_eq!(m.video()[163..165], [2, 0]);
    let record = Record { source: 1, dest: AUDIO, id: 2, first: 2, count: 4, ..Record::default() };
    assert_eq!(copy(&mut m, record), Ok(20 + 16 + 8));
    assert_eq!(m.audio()[..5], [13, 14, 15, 16, 0]);
}

#[test]
fn rectangles() {
    let mut m = ready();
    let record = Record {
        source: RAM,
        dest: VIDEO,
        mode: 1,
        first: 0x8000,
        count: 2,
        to: 10,
        rows: 3,
        from_stride: 5,
        to_stride: 4,
        id: 0,
        reserved: 0,
    };
    assert_eq!(copy(&mut m, record), Ok(20 + 6 + 6));
    assert_eq!(m.video()[9..22], [0, 1, 2, 0, 0, 6, 7, 0, 0, 11, 12, 0, 0]);
    // A single row needs no stride.
    assert_eq!(copy(&mut m, Record { rows: 1, to_stride: 0, to: 30, ..record }), Ok(20 + 2 + 2));
    assert_eq!(m.video()[29..33], [0, 1, 2, 0]);
    // One source row can be repeated.
    assert_eq!(copy(&mut m, Record { from_stride: 0, to: 40, to_stride: 2, ..record }), Ok(32));
    assert_eq!(m.video()[40..47], [1, 2, 1, 2, 1, 2, 0]);
    // From an asset: rows are bytes, but the start is still an element.
    let record =
        Record { source: 1, id: 1, first: 1, count: 3, rows: 2, to: 60, from_stride: 8, to_stride: 3, ..record };
    assert_eq!(copy(&mut m, record), Ok(20 + 16 + 6 + 6));
    assert_eq!(m.video()[59..67], [0, 2, 2, 2, 2, 2, 2, 0]);
}

#[test]
fn skipping_color_0() {
    let mut m = ready();
    poke(&mut m, 0x8000, &[0, 7, 0, 8]);
    copy(&mut m, Record { source: 6, dest: VIDEO, id: 9, count: 6, ..Record::default() }).unwrap();
    let record = Record { source: RAM, dest: VIDEO, mode: 2, first: 0x8000, count: 4, to: 1, ..Record::default() };
    assert_eq!(copy(&mut m, record), Ok(20 + 4 + 2));
    assert_eq!(m.video()[..7], [9, 9, 7, 9, 8, 9, 0]);
}

#[test]
fn fills() {
    let mut m = ready();
    // Only the low byte counts for a byte fill.
    assert_eq!(
        copy(&mut m, Record { source: 6, dest: AUDIO, id: 0x1234, count: 3, to: 1, ..Record::default() }),
        Ok(23)
    );
    assert_eq!(m.audio()[..5], [0, 0x34, 0x34, 0x34, 0]);
    assert_eq!(
        copy(&mut m, Record { source: 7, dest: VIDEO, id: 0x1234, count: 2, to: 1, ..Record::default() }),
        Ok(24)
    );
    assert_eq!(m.video()[..6], [0, 0x34, 0x12, 0x34, 0x12, 0]);
    let rows = Record {
        source: 7,
        dest: VIDEO,
        mode: 1,
        id: 0x5678,
        count: 2,
        to: 10,
        rows: 2,
        to_stride: 3,
        ..Record::default()
    };
    assert_eq!(copy(&mut m, rows), Ok(24));
    assert_eq!(m.video()[10..16], [0x78, 0x56, 0, 0x78, 0x56, 0]);
}

#[test]
fn overlapping_copies_read_everything_first() {
    let mut m = ready();
    copy(&mut m, Record { source: RAM, dest: RAM, first: 0x8000, count: 5, to: 0x8002, ..Record::default() }).unwrap();
    assert_eq!(
        [0x8000, 0x8001, 0x8002, 0x8003, 0x8004, 0x8005, 0x8006, 0x8007].map(|a| m.peek(a).unwrap()),
        [1, 2, 1, 2, 3, 4, 5, 8]
    );
    copy(&mut m, Record { source: RAM, dest: RAM, first: 0x8002, count: 5, to: 0x8000, ..Record::default() }).unwrap();
    assert_eq!([0x8000, 0x8001, 0x8002, 0x8003, 0x8004, 0x8005].map(|a| m.peek(a).unwrap()), [1, 2, 3, 4, 5, 4]);
}

#[test]
fn copying_nothing_is_allowed_anywhere() {
    let mut m = ready();
    assert_eq!(
        copy(&mut m, Record { source: SAVE, dest: SAVE, first: 0xFFFF_FFFF, to: 0xFFFF, ..Record::default() }),
        Ok(20)
    );
    assert_eq!(
        copy(&mut m, Record { source: 1, id: 2, dest: SAVE, mode: 1, rows: 0xFFFF, ..Record::default() }),
        Ok(36)
    );
    assert!(!m.take_save_changed());
}

#[test]
fn a_record_can_be_in_rom() {
    let mut rom = cart_with_assets();
    let record = Record { source: 6, dest: VIDEO, id: 5, count: 1, ..Record::default() };
    put(&mut rom, 0, 0x3FF0, &record.bytes()[..16]);
    put(&mut rom, 2, 0x4000, &record.bytes()[16..]);
    let mut m = common::boot(rom);
    m.cpu.bank = 2;
    set_w(&mut m, 0, 0x3FF0);
    m.step().unwrap();
    assert_eq!(m.video()[0], 5);
}

/// A copy takes hold at once, and interrupts wait for it to end.
#[test]
fn time_passes_during_a_copy() {
    let mut m = ready();
    poke(&mut m, RECORD, &Record { source: 6, dest: VIDEO, id: 5, count: 2000, ..Record::default() }.bytes());
    set_w(&mut m, 0, RECORD);
    m.step().unwrap();
    assert_eq!((m.cycles(), m.line()), (2026, 1));
    // The next instruction, `mov r0, #1`, does not wait again.
    m.cpu.pc = 0x9100;
    poke(&mut m, 0x9100, &[0x11, 0, 1]);
    m.step().unwrap();
    assert_eq!(m.cycles(), 2026 + 3);
}

#[test]
fn bad_copies_stop_and_change_nothing() {
    let good = Record { source: RAM, dest: VIDEO, first: 0x8000, count: 4, ..Record::default() };
    let rows = Record { mode: 1, rows: 2, from_stride: 4, to_stride: 4, ..good };
    let asset = Record { source: 1, id: 1, first: 0, count: 2, ..good };
    let range = |action, memory, first, last| CopyError::Range { action, memory, first, last };
    for (record, error) in [
        (Record { source: 0, ..good }, CopyError::Source(0)),
        (Record { source: 8, ..good }, CopyError::Source(8)),
        (Record { dest: 0, ..good }, CopyError::Dest(0)),
        (Record { dest: 1, ..good }, CopyError::Dest(1)),
        (Record { dest: 6, ..good }, CopyError::Dest(6)),
        (Record { mode: 4, ..good }, CopyError::Mode(4)),
        (Record { reserved: 1, ..good }, CopyError::Reserved(1)),
        (Record { id: 0, ..asset }, CopyError::Asset(0)),
        (Record { id: 3, count: 0, ..asset }, CopyError::Asset(3)),
        (Record { source: 6, mode: 2, ..good }, CopyError::SkipInFill),
        (Record { source: 7, count: 3, ..rows }, CopyError::OddRow(3)),
        (Record { rows: 0, ..rows }, CopyError::NoRows),
        (Record { to_stride: 3, ..rows }, CopyError::RowsOverlap),
        (Record { first: 0x7FFF, ..good }, range("read", "work RAM", 0x7FFF, 0x8002)),
        (Record { first: 0xFBFD, ..good }, range("read", "work RAM", 0xFBFD, 0xFC00)),
        (Record { first: 0x1_8000, ..good }, range("read", "work RAM", 0x1_8000, 0x1_8003)),
        (Record { source: SAVE, first: 0x1FFD, ..good }, range("read", "save RAM", 0x1FFD, 0x2000)),
        (Record { source: AUDIO, first: 0xFFFF_FFFF, ..good }, range("read", "audio RAM", 0xFFFF_FFFF, 0x1_0000_0002)),
        (Record { to: 0xFFFD, ..good }, range("write", "video RAM", 0xFFFD, 0x1_0000)),
        (Record { dest: RAM, to: 0x7FFF, ..good }, range("write", "work RAM", 0x7FFF, 0x8002)),
        (Record { dest: SAVE, to: 0x1FFD, ..good }, range("write", "save RAM", 0x1FFD, 0x2000)),
        (Record { to: 0xFFF9, ..rows }, range("write", "video RAM", 0xFFF9, 0x1_0000)),
        (Record { from_stride: 0x7BFD, ..rows }, range("read", "work RAM", 0x8000, 0xFC00)),
        (Record { first: 1, ..asset }, range("read", "the asset", 64, 191)),
        (Record { source: 7, count: 0x8001, ..good }, range("write", "video RAM", 0, 0x1_0001)),
    ] {
        let mut m = ready();
        let before = m.clone();
        assert_eq!(copy(&mut m, record), Err(Stop::Copy(error)));
        assert!(m.video() == before.video() && m.audio() == before.audio() && m.save() == before.save(), "{error}");
        assert_eq!((m.cycles(), m.cpu.pc), (before.cycles(), before.cpu.pc), "{error}");
        assert_eq!(m.peek(0x8000), Some(1));
    }
}

#[test]
fn records_must_be_whole_and_in_code_memory() {
    for (address, fits) in [(0xEFEC, true), (0xEFED, false), (0xFFFF, false)] {
        let mut m = ready();
        if fits {
            poke(&mut m, address, &Record { source: 6, dest: VIDEO, ..Record::default() }.bytes());
        }
        set_w(&mut m, 0, address);
        let expected = if fits { Ok(()) } else { Err(Stop::Copy(CopyError::Record(address))) };
        assert_eq!(m.step().map_err(|report| report.reason), expected);
    }
}

#[test]
fn copy_must_be_written_whole() {
    // st [COPY], r0 / st [COPY + 1], r0 / stw one byte early and late.
    for (code, reason) in [
        ([0x15, 0, 0x82, 0xFC], Stop::NeedsWord(0xFC82)),
        ([0x15, 0, 0x83, 0xFC], Stop::NeedsWord(0xFC82)),
        ([0x25, 0, 0x81, 0xFC], Stop::NeedsWord(0xFC82)),
        ([0x25, 0, 0x83, 0xFC], Stop::NeedsWord(0xFC82)),
        ([0x12, 0, 0x82, 0xFC], Stop::WriteOnly(0xFC82)),
    ] {
        assert_eq!(machine(&code).step().unwrap_err().reason, reason);
    }
}

#[test]
fn save_ram_can_be_loaded_before_the_game() {
    let mut m = ready();
    let mut save = vec![0; 0x2000];
    save[7] = 42;
    m.load_save(&save);
    assert_eq!(m.save(), save);
    assert!(!m.take_save_changed());
}

#[test]
fn a_bad_asset_directory_does_not_start() {
    let load = |change: fn(&mut Vec<u8>)| {
        let mut rom = cart_with_assets();
        change(&mut rom);
        Cart::load(rom).err()
    };
    let asset = |id, problem| Some(CartError::Asset { id, problem });
    assert_eq!(load(|_| {}), None);
    assert_eq!(load(|rom| rom[0x12] = 1), Some(CartError::Directory));
    assert_eq!(load(|rom| rom[0x13] = 0xFF), Some(CartError::Directory));
    assert_eq!(load(|rom| rom[0x14] = 1), Some(CartError::ControlLayout));
    assert_eq!(load(|rom| rom[0xC000] = 0), asset(1, AssetError::Type(0)));
    assert_eq!(load(|rom| rom[0xC000] = 7), asset(1, AssetError::Type(7)));
    assert_eq!(load(|rom| rom[0xC001] = 1), asset(1, AssetError::Entry));
    assert_eq!(load(|rom| rom[0xC012] = 3), asset(2, AssetError::Entry));
    assert_eq!(load(|rom| rom[0xC006] = 1), asset(1, AssetError::OutsideRom));
    assert_eq!(load(|rom| rom[0xC00A] = 1), asset(1, AssetError::OutsideRom));
    // The samples may be the last bytes of the ROM, but not go past it.
    assert_eq!(load(|rom| rom[0xC014..0xC016].copy_from_slice(&word(0xFFFA))), None);
    assert_eq!(load(|rom| rom[0xC014..0xC016].copy_from_slice(&word(0xFFFB))), asset(2, AssetError::OutsideRom));
    assert_eq!(load(|rom| rom[0xC008] = 127), asset(1, AssetError::Length));
    assert_eq!(load(|rom| rom[0xC00C] = 1), asset(1, AssetError::Details));
    // Samples: a rate of 1 to 48,000, and a loop point inside or none.
    assert_eq!(load(|rom| rom[0xC01C..0xC01E].fill(0)), asset(2, AssetError::Details));
    assert_eq!(load(|rom| rom[0xC01C..0xC01E].copy_from_slice(&word(48_000))), None);
    assert_eq!(load(|rom| rom[0xC01C..0xC01E].copy_from_slice(&word(48_001))), asset(2, AssetError::Details));
    assert_eq!(load(|rom| rom[0xC01E] = 6), asset(2, AssetError::Details));
    assert_eq!(load(|rom| rom[0xC01E..0xC020].fill(0xFF)), None);
    // Sprites: sizes 0 to 3, whose images are 16 to 1,024 bytes.
    assert_eq!(load(|rom| rom[0xC000] = 2), None);
    assert_eq!(load(|rom| (rom[0xC000], rom[0xC00C]) = (2, 2)), asset(1, AssetError::Length));
    assert_eq!(load(|rom| (rom[0xC000], rom[0xC00C]) = (2, 4)), asset(1, AssetError::Details));
    // A tilemap of 128 bytes is 64 entries.
    let map = |rom: &mut Vec<u8>, width, height| (rom[0xC000], rom[0xC00C], rom[0xC00E]) = (4, width, height);
    let mut rom = cart_with_assets();
    map(&mut rom, 16, 4);
    assert!(Cart::load(rom.clone()).is_ok());
    map(&mut rom, 16, 5);
    assert_eq!(Cart::load(rom).err(), asset(1, AssetError::Details));
}
