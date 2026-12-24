//! The copier, with results worked out by hand from docs/2/SPEC.md.

mod common;
use common::{boot, memory, poke, rom, set, try_set, try_set_long};
use slime_core2::{CopyError, Machine, Stop};

const COPY: u32 = 0xFF_0010;
const RECORD: u32 = 0x80_0100;
const RAM: u32 = 0x80_0000;
const VIDEO: u32 = 0x90_0000;
const SAVE: u32 = 0xC0_0000;
const PALETTES: u32 = 0xD0_4000;

struct Copy {
    mode: u16,
    rows: u16,
    from: u32,
    to: u32,
    count: u32,
    strides: (u16, u16),
}

/// One row of bytes.
fn plain(from: u32, to: u32, count: u32) -> Copy {
    Copy { mode: 0, rows: 1, from, to, count, strides: (0, 0) }
}

impl Copy {
    /// Do the copy. Returns the cycles it took on top of the 5 of `stp`.
    fn start(&self, m: &mut Machine) -> Result<u64, Stop> {
        let mut record = [self.mode.to_le_bytes(), self.rows.to_le_bytes()].concat();
        record.extend([self.from, self.to, self.count].map(u32::to_le_bytes).concat());
        record.extend([self.strides.0, self.strides.1].map(u16::to_le_bytes).concat());
        poke(m, RECORD, &record);
        let before = m.cycles();
        try_set_long(m, COPY, RECORD).map_err(|report| report.reason)?;
        Ok(m.cycles() - before - 5)
    }
}

fn new() -> Machine {
    boot(rom(&[]))
}

fn read(m: &Machine, address: u32, count: u32) -> Vec<u8> {
    (address..address + count).map(|address| m.peek(address).unwrap()).collect()
}

#[test]
fn copies_between_any_memories() {
    for (from, to) in
        [(RAM, VIDEO), (VIDEO + 1, SAVE + 3), (SAVE, PALETTES), (PALETTES, RAM + 0x4001), (VIDEO, VIDEO + 9)]
    {
        let mut m = new();
        poke(&mut m, from, &[1, 2, 3, 4, 5]);
        // 10 for the record, and 5 bytes are 3 cycles to read and 3 to write.
        assert_eq!(plain(from, to, 5).start(&mut m), Ok(16));
        assert_eq!(read(&m, to, 6), [1, 2, 3, 4, 5, 0], "${from:06X} to ${to:06X}");
        assert_eq!(m.take_save_changed(), to == SAVE + 3);
    }
    let mut m = new();
    plain(8, RAM, 4).start(&mut m).unwrap();
    assert_eq!(read(&m, RAM, 4), b"SLIM");
}

#[test]
fn rectangles_have_their_own_strides() {
    let mut m = new();
    poke(&mut m, RAM, &[1, 2, 3, 4, 5, 6, 7, 8, 9]);
    let copy = Copy { mode: 0, rows: 3, from: RAM, to: VIDEO, count: 2, strides: (3, 4) };
    assert_eq!(copy.start(&mut m), Ok(16));
    assert_eq!(read(&m, VIDEO, 12), [1, 2, 0, 0, 4, 5, 0, 0, 7, 8, 0, 0]);
    // A stride of 0 repeats one row.
    Copy { strides: (0, 2), ..copy }.start(&mut m).unwrap();
    assert_eq!(read(&m, VIDEO, 7), [1, 2, 1, 2, 1, 2, 0]);
}

#[test]
fn clear_pixels_can_be_skipped() {
    let mut m = new();
    poke(&mut m, RAM, &[1, 0, 0, 0x80, 5, 0x7F]);
    poke(&mut m, VIDEO, &[9; 14]);
    let copy = Copy { mode: 1, ..plain(RAM, VIDEO, 6) };
    assert_eq!(copy.start(&mut m), Ok(16), "skipped bytes cost the same");
    // As colors these are $0001, clear; $8000, solid; and $7F05, clear.
    Copy { mode: 2, to: VIDEO + 8, ..copy }.start(&mut m).unwrap();
    assert_eq!(read(&m, VIDEO, 14), [1, 9, 9, 0x80, 5, 0x7F, 9, 9, 9, 9, 0, 0x80, 9, 9]);
}

#[test]
fn fills_repeat_four_bytes_on_each_row() {
    let mut m = new();
    let copy = Copy { mode: 3, rows: 2, from: 0x4433_2211, to: VIDEO + 1, count: 6, strides: (0, 7) };
    assert_eq!(copy.start(&mut m), Ok(16));
    assert_eq!(read(&m, VIDEO, 15), [0, 0x11, 0x22, 0x33, 0x44, 0x11, 0x22, 0, 0x11, 0x22, 0x33, 0x44, 0x11, 0x22, 0]);
}

#[test]
fn overlapping_is_safe_both_ways() {
    for (from, to, expected) in [(0, 2, [1, 2, 1, 2, 3, 4]), (2, 0, [3, 4, 5, 6, 5, 6])] {
        let mut m = new();
        poke(&mut m, RAM, &[1, 2, 3, 4, 5, 6]);
        plain(RAM + from, RAM + to, 4).start(&mut m).unwrap();
        assert_eq!(read(&m, RAM, 6), expected);
    }
}

#[test]
fn a_whole_memory_fits_and_an_empty_copy_does_nothing() {
    let mut m = new();
    poke(&mut m, VIDEO, &[7]);
    // 2 MB takes 5.1 frames, and time passes line by line meanwhile.
    let fill = Copy { mode: 3, ..plain(0x0101_0101, VIDEO, 0x20_0000) };
    assert_eq!(fill.start(&mut m), Ok(10 + 0x10_0000));
    assert_eq!((m.frame(), m.peek(0xAF_FFFF)), (2, Some(1)));
    // With nothing to copy, addresses do not matter.
    assert_eq!(plain(1, 2, 0).start(&mut m), Ok(10));
}

#[test]
fn bad_copies_stop_and_change_nothing() {
    let range = |action, first, last| Stop::Copy(CopyError::Range { action, first, last });
    let bad = Stop::Copy;
    let copy = |from, to, count| plain(from, to, count);
    for (copy, expected) in [
        (Copy { mode: 4, ..copy(RAM, VIDEO, 1) }, bad(CopyError::Mode(4))),
        (Copy { rows: 0, ..copy(RAM, VIDEO, 1) }, bad(CopyError::NoRows)),
        (Copy { rows: 2, strides: (0, 3), ..copy(RAM, VIDEO, 4) }, bad(CopyError::RowsOverlap)),
        (Copy { mode: 2, ..copy(RAM + 1, VIDEO, 2) }, bad(CopyError::OddColors)),
        (Copy { mode: 2, ..copy(RAM, VIDEO + 1, 2) }, bad(CopyError::OddColors)),
        (Copy { mode: 2, ..copy(RAM, VIDEO, 3) }, bad(CopyError::OddColors)),
        (Copy { mode: 2, rows: 2, strides: (2, 3), ..copy(RAM, VIDEO, 2) }, bad(CopyError::OddColors)),
        (copy(RAM, 0x100, 2), range("write", 0x100, 0x101)),
        (copy(RAM, 0x8F_FFFF, 2), range("write", 0x8F_FFFF, 0x90_0000)),
        (copy(RAM, 0xAF_FFFF, 2), range("write", 0xAF_FFFF, 0xB0_0000)),
        (copy(RAM, 0xFF_0100, 2), range("write", 0xFF_0100, 0xFF_0101)),
        (copy(RAM, 0xFFFF_FFFF, 2), range("write", 0xFFFF_FFFF, 0x1_0000_0000)),
        (copy(RAM, VIDEO, u32::MAX), range("write", 0x90_0000, 0x1_008F_FFFE)),
        (copy(0x3FFF, VIDEO, 2), range("read", 0x3FFF, 0x4000)),
        (copy(0xFF_0000, VIDEO, 2), range("read", 0xFF_0000, 0xFF_0001)),
        // The last row is what goes too far.
        (Copy { rows: 3, strides: (0x4000, 2), ..copy(SAVE, RAM, 2) }, range("read", 0xC0_0000, 0xC0_8001)),
        (Copy { rows: 3, strides: (0, 0x4000), ..copy(RAM, SAVE, 2) }, range("write", 0xC0_0000, 0xC0_8001)),
    ] {
        let mut m = new();
        // `start` writes the record itself, so compare what is after it.
        let before = memory(&m)[0x200..].to_vec();
        assert_eq!(copy.start(&mut m), Err(expected));
        assert_eq!(memory(&m)[0x200..], before);
        assert!(!m.take_save_changed());
    }
}

#[test]
fn copy_takes_a_whole_address_of_a_record() {
    for address in [0xFF_0010, 0xFF_0012] {
        assert_eq!(try_set(&mut new(), address, 0).unwrap_err().reason, Stop::HalfOf("COPY"));
    }
    // A pair that covers one half of it.
    for address in [0xFF_000E, 0xFF_0012] {
        assert_eq!(try_set_long(&mut new(), address, 0).unwrap_err().reason, Stop::HalfOf("COPY"));
    }
    for record in [0x80_0001, 0x87_FFEE, 0x90_0000, 0xFF_0000, 0x3FFE, 0x100_0000] {
        let report = try_set_long(&mut new(), COPY, record).unwrap_err();
        assert_eq!(report.reason, Stop::Copy(CopyError::Record(record)));
    }
}

/// The interrupt that became due during a copy runs after it.
#[test]
fn interrupts_wait_for_the_end() {
    let mut m = new();
    set(&mut m, 0xFF_0006, 1);
    m.cpu.interrupts = true;
    let fill = Copy { mode: 3, ..plain(0, VIDEO, 0x10_0000) };
    fill.start(&mut m).unwrap();
    // 524,298 cycles: line 240 passed at 307,200, and the copy still finished in one step.
    assert_eq!(m.cpu.pc, 0x87_0006);
    m.step().unwrap();
    assert_eq!(m.cpu.pc, common::VBLANK);
}
