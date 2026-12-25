//! What differs when a program is for Slime Station 1.

mod common;

use common::build_with;
use slime_asm::Output;
use slime_core2::cart::is_program;
use slime_core2::keyboard::KeyEvent;
use slime_core2::{Cart, Machine, Station};

const START: u32 = 0xE0_0080;

fn build(source: &str) -> Output {
    let source = format!(".console 3\n.rom\n.title \"Test\"\n.id \"test\"\n.reset start\n{source}");
    build_with(&source, &[]).unwrap_or_else(|errors| panic!("{}", errors.join("\n")))
}

fn error(line: &str) -> String {
    let source = format!(".console 3\n.rom\n.title \"Test\"\n.id \"test\"\n.reset start\nstart: jmp start\n{line}\n");
    build_with(&source, &[]).err().unwrap_or_else(|| panic!("`{line}` assembled")).join("\n")
}

fn machine(source: &str) -> Machine<Station> {
    Machine::station(build(source).rom).unwrap()
}

#[test]
fn code_and_variables_are_at_the_addresses_of_the_machine() {
    let output = build(".var first, 4\n.var second, 2\nstart: ldw r1, [second]\n@again: jmp @again\n");
    #[rustfmt::skip]
    let expected = [
        0x12, 0x10, 0x04, 0x00, 0x00, 0x01, // ldw r1, [$1000004]
        0xC0, 0x00, 0x86, 0x00, 0xE0, 0x00, // jmp $E00086
    ];
    assert_eq!(output.rom[0x80..], expected);
    assert_eq!(output.rom[..4], START.to_le_bytes());
    assert_eq!(output.rom[0x0C..0x10], [3, 0x8C, 0, 0]);
    assert_eq!(output.rom[0x14..0x18], [6, 0, 0, 1], "the stack stays above the variables");
    assert_eq!(output.map.labels[0], (0, START, "start".into()));
}

/// A machine with a program where the BIOS puts it, about to start.
fn loaded(program: &[u8]) -> Machine<Station> {
    let mut m = machine("start: jmp start\n");
    (Station::PROGRAM..).zip(program).for_each(|(address, &byte)| m.poke(address, byte));
    m.cpu.pc = Cart::load_program(program.to_vec()).unwrap().reset;
    m
}

#[test]
fn a_program_is_in_work_ram_with_its_variables_after_it() {
    let source = ".console 3\n.title \"Test\"\n.id \"test\"\n.reset start\n.var first, 2\n.var second, 4\n";
    let code = "start: ldw r1, [count]\nadd r1, #1\nstw [count], r1\nstw [first], r1\ncopy_bytes count, second, 2\nbrk\ncount: .word 41\n";
    let output = build_with(&format!("{source}{code}"), &[]).unwrap();
    assert!(is_program(&output.rom) && !is_program(&build("start: jmp start\n").rom));
    const PROGRAM: u32 = 0x101_0000;
    assert_eq!(output.rom[..4], (PROGRAM + 0x80).to_le_bytes());
    let end = PROGRAM + output.rom.len() as u32;
    assert_eq!(output.map.variables[0], (end, 2, "first".into()));
    assert_eq!(output.rom[0x14..0x18], (end + 6).to_le_bytes());
    let mut m = loaded(&output.rom);
    assert_eq!(m.run_frames(1).unwrap_err().to_string().lines().next(), Some("stopped: `brk` was reached"));
    assert_eq!([m.peek(end), m.peek(end + 2)], [Some(42), Some(42)]);
    let errors = build_with(&format!("{source}start: jmp start\n.fill 8 << 20, 0\n.var third, 8 << 20\n"), &[]);
    let errors = errors.unwrap_err().join("\n");
    assert!(errors.contains("`8 << 20`") || errors.contains("the count"), "{errors}");
    let errors = build_with(&format!("{source}start: jmp start\n.fill 8 << 19, 0\n.fill 8 << 19, 0\n"), &[]);
    let errors = errors.unwrap_err().join("\n");
    assert!(errors.contains("the program is too large: this goes 65670 bytes past the end of work RAM"), "{errors}");
}

const SYSTEM: &str = ".console 3\n.title \"Test\"\n.id \"test\"\n.system \"ooze\"\n.reset start\n.var first, 2\n";

#[test]
fn a_program_for_a_system_lists_its_addresses() {
    let code = "start: call next\nnext: movp p1, #first + 2\nmovp p2, #VIDEO\nldw r1, [p1+2]\nmov r0, #last - start\n\
                copy_bytes next, VIDEO, 2\n.byte 1\nlast: .long next, 7, last - next\n\
                .asset table, data\n.long table\n.endasset\n";
    let rom = build_with(&format!("{SYSTEM}{code}"), &[]).unwrap().rom;
    let long = |at: usize| u32::from_le_bytes(*rom[at..].first_chunk().unwrap());
    assert_eq!(long(0x0C) >> 8, rom.len() as u32);
    assert_eq!(rom[0x4C..0x54], *b"ooze\0\0\0\0");
    let (end, count) = (long(0x44) as usize, long(0x48) as usize);
    assert_eq!(rom.len(), end + count * 4);
    assert_eq!(long(0x14), 0x101_0000 + end as u32 + 2, "its variables take the place of the list");
    let addresses: Vec<usize> = (0..count).map(|n| long(end + n * 4) as usize).collect();
    let start = 0x80;
    let copy = start + 6 + 6 + 6 + 4 + 4;
    let last = copy + 16 + 2;
    let record = last + 12;
    // The start and the end of the variables in the header, the call, the number for p1, the record of the
    // copy, its first address, the first number of the table, and the asset's.
    let expected = [0, 0x14, start + 2, start + 8, copy + 4, last, record + 4, record + 20];
    assert_eq!(addresses, expected);
    assert_eq!(addresses.iter().map(|at| long(*at)).collect::<Vec<_>>()[2..4], [0x101_0086, 0x101_0002 + end as u32]);
    Cart::load_program(rom).unwrap();
}

#[test]
fn a_program_for_a_system_cannot_depend_on_its_place() {
    for (line, expected) in [
        ("mov r0, #lo(start)", "game.asm:8: error: this depends on where the program is in memory"),
        ("mov r0, #hi(first)", "game.asm:8: error: this depends on where the program is in memory"),
        (".long 0 - first", "game.asm:8: error: this depends on where the program is in memory"),
        ("copy_bytes start, VIDEO, first / 65536", "game.asm:8: error: this depends on where"),
        (".vblank start", "interrupts cannot belong to a program that an operating system starts"),
        (".rom", "the machine's ROM cannot belong to a program that an operating system starts"),
        (".system \"Ooze!\"", "\"Ooze!\" is not the name of an operating system\n  fix: use 1 to 8 lowercase letters"),
        (".system \"other\"", "`.system` is already given at game.asm:4"),
    ] {
        let error = build_with(&format!("{SYSTEM}start: jmp start\n{line}\n"), &[]).unwrap_err().join("\n");
        assert!(error.contains(expected), "{line}: {error}");
    }
}

#[test]
fn copies_reach_every_memory() {
    let mut m = machine(
        "start:  copy_bytes text, VIDEO + $300000, 6
         fill_words $1234, PALETTES, 256
         copy_bytes VIDEO + $300000, buffer, 6
         brk
         .var buffer, 6
text:    .byte \"slime\", 0\n",
    );
    assert_eq!(m.run_frames(1).unwrap_err().to_string().lines().next(), Some("stopped: `brk` was reached"));
    let read = |address: u32| (address..address + 6).map(|at| m.peek(at).unwrap()).collect::<Vec<_>>();
    assert_eq!(read(0x830_0000), b"slime\0");
    assert_eq!(read(0x100_0000), b"slime\0");
    assert_eq!(read(0xD0_4000), [0x34, 0x12, 0x34, 0x12, 0x34, 0x12]);
}

#[test]
fn errors_name_the_addresses_of_the_machine() {
    for (line, expected) in [
        ("ldw r0, [$10000000]", "the address is 268435456\n  fix: use $000000 to $FFFFFFF"),
        ("ldb r0, [KEY_CODE]", "`ldb` uses one byte, but the hardware's registers are whole words\n  fix: use `ldw`"),
        ("stw [start], r0", "this writes to ROM, which cannot change"),
        (
            "copy_bytes start, $C00100, 2",
            "this would write $C00100, where there is no memory for a copy\n  fix: use an address in work RAM, `VIDEO`, `SETTINGS` or `PALETTES`",
        ),
        ("ldw r0, [SAVE]", "`SAVE`"),
        (".fill 130944, 0", "the cartridge is full: this goes 6 bytes past the end of 128 KB"),
        ("mov r0, #bank(start)", "there are no banks on Slime Station 1\n  fix: use `start` itself"),
        ("KEY_ENTER = 3", "`KEY_ENTER` is already a built-in name"),
    ] {
        let error = error(line);
        assert!(error.contains(expected), "{line}: {error}");
    }
    // A byte of video RAM is no register, although its address is larger than theirs.
    build("start: stb [VIDEO + 1], r0\nldb r0, [$1000001]\n");
}

/// The example in `docs/station/ASM.md`.
#[test]
fn the_example_does_what_its_page_says() {
    let page = include_str!("../../../docs/station/ASM.md");
    let source = page.split("```asm\n").nth(1).unwrap().split("```").next().unwrap();
    let mut m = loaded(&build_with(source, &[]).unwrap().rom);
    let mut pixel = |events: &[KeyEvent]| {
        events.iter().for_each(|event| m.add_key(*event));
        m.run_frames(2).unwrap_or_else(|report| panic!("{report}"));
        [m.picture()[0], m.picture()[1], m.picture()[2]]
    };
    let space = KeyEvent { key: 44, ..KeyEvent::default() };
    let released = slime_core2::keyboard::Action::Release;
    // The channels have 5 bits: 40 is 5 of 31, 200 is 24 and 80 is 10.
    let green = [41, 198, 82];
    assert_eq!(pixel(&[]), [0; 3]);
    assert_eq!(pixel(&[KeyEvent { key: 4, ..space }]), [0; 3]);
    assert_eq!(pixel(&[space]), green);
    assert_eq!(pixel(&[]), green);
    assert_eq!(pixel(&[KeyEvent { action: released, ..space }]), [0; 3]);
}
