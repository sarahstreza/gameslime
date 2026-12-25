//! The BIOS of Slime Station 1, and the parts of its programs that read disks and work out dates.

use slime_consoles::station;
use slime_core2::keyboard::{Action, KeyEvent};
use slime_core2::{Device, Machine, Model, Station};
use slime_disk::{Disk, START, date};
use std::path::Path;

const GAMES: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../games/station");
const DISK: usize = 0;
const DELETE: u8 = 76;
const ESCAPE: u8 = 41;
const RIGHT: u8 = 79;
const LEFT: u8 = 80;
const DOWN: u8 = 81;

/// Assemble a file, or `source` as if it were a file in the folder `games/station`.
fn build(name: &str, source: Option<&str>) -> Vec<u8> {
    let first = Path::new(GAMES).join(name);
    let read = |path: &str| match source {
        Some(source) if Path::new(path) == first => Ok(source.as_bytes().to_vec()),
        _ => std::fs::read(path).map_err(|error| error.to_string()),
    };
    slime_asm::assemble(first.to_str().unwrap(), &read).unwrap_or_else(|errors| panic!("{name}: {}", errors[0])).rom
}

/// A program that logs `letter` and the port it came from, and sleeps. It is `size` bytes longer than
/// it has to be.
fn program(letter: char, size: usize) -> Vec<u8> {
    let source = format!(
        ".console 3\n.title \"Test {letter}\"\n.id \"test\"\n.reset start\n.vblank on_vblank\n.var zero, 4\n\
         start: mov r2, #'{letter}'\nstw [LOG], r2\nadd r0, #'0'\nstw [LOG], r0\n@loop: jmp @loop\non_vblank: reti\n\
         .fill {size}, $5A\n"
    );
    build("test.asm", Some(&source))
}

fn disk(files: &[(&str, &[u8])]) -> Disk {
    let mut disk = Disk::new(Device::DISK_SIZE, "Test").unwrap();
    files.iter().for_each(|(path, bytes)| disk.write(path, bytes, true, 0).unwrap());
    disk
}

fn computer(cartridge: Option<Vec<u8>>, disk: &Disk) -> Machine<Station> {
    let mut machine = station(cartridge);
    machine.plug(DISK, Some(Device::disk(disk.data().to_vec())));
    machine
}

fn run(m: &mut Machine<Station>, frames: u64) {
    m.run_frames(frames).unwrap_or_else(|report| panic!("{report}"));
}

fn press(m: &mut Machine<Station>, keys: &[u8]) {
    for &key in keys {
        let character = if key == ESCAPE { 27 } else { 0 };
        for action in [Action::Press, Action::Release] {
            m.add_key(KeyEvent { key, action, character, modifiers: 0 });
        }
        run(m, 4);
    }
}

fn log(m: &Machine<Station>) -> String {
    String::from_utf8(m.log().to_vec()).unwrap()
}

/// The text on the screen, if it is one of `shared/screen.asm`. Its rows start anywhere.
fn text(m: &Machine<Station>) -> String {
    let map = Station::VIDEO.start + 0x4000;
    let letter = |row: u32, column: u32| {
        let at = map + row * 1024 + column * 4;
        let tile = u32::from(m.peek(at).unwrap()) | u32::from(m.peek(at + 1).unwrap()) << 8;
        char::from_u32(tile / 2 + 32).unwrap_or('?')
    };
    (0..32)
        .map(|row| (0..80).map(|column| letter(row, column)).collect::<String>().trim_end().to_string() + "\n")
        .collect()
}

#[test]
fn starts_a_disk_as_after_a_reset() {
    // Neither its folder nor its clusters are next to each other.
    let bytes = program('d', 150_000);
    let mut disk = Disk::new(Device::DISK_SIZE, "Test").unwrap();
    for number in 0..80 {
        disk.write(&format!("before {number}"), &[1; 5000], false, 0).unwrap();
        disk.write(&format!("system/other {number}"), &[2; 5000], false, 0).unwrap();
    }
    (0..80).filter(|number| number % 7 < 3).for_each(|number| disk.remove(&format!("before {number}")).unwrap());
    disk.write(START, &bytes, true, 0).unwrap();
    let mut m = computer(None, &disk);
    run(&mut m, 260);
    assert_eq!(log(&m), "d1");
    let ram = m.ram_mut().to_vec();
    let (before, rest) = ram.split_at(0x1_0000);
    assert!(before.iter().all(|byte| *byte == 0), "nothing of the BIOS is left");
    let (loaded, after) = rest.split_at(bytes.len());
    assert!(loaded == bytes, "the whole program is there");
    assert!(after.iter().all(|byte| *byte == 0), "its variables and its stack are 0");
    assert!(m.video_mut().iter().all(|byte| *byte == 0));
    assert_eq!(m.cpu.sp, Station::RAM.start + (8 << 20));
}

#[test]
fn a_cartridge_comes_first_until_the_settings_say_otherwise() {
    let disk = disk(&[(START, &program('d', 0))]);
    let mut m = computer(Some(program('c', 70_000)), &disk);
    run(&mut m, 260);
    assert_eq!(log(&m), "c2");
    m.restart();
    run(&mut m, 60);
    assert!(text(&m).contains("Port 2    Cartridge reader, Test c"), "{}", text(&m));
    press(&mut m, &[DELETE, RIGHT, RIGHT, RIGHT, ESCAPE]);
    assert_eq!(m.save()[4..8], [1, 4, 2, 3]);
    run(&mut m, 60);
    assert_eq!(log(&m), "d1");
    m.restart();
    run(&mut m, 260);
    assert_eq!(log(&m), "d1");
}

#[test]
fn says_what_it_cannot_start() {
    // The end of each of these is missing.
    let damaged = |name: &str| {
        let rom = build(&format!("../{name}"), None);
        rom[..rom.len() - 4].to_vec()
    };
    let cases = [
        (Some(damaged("2/hello.asm")), "Port 2 has a damaged cartridge for an older console."),
        (Some(damaged("hello.asm")), "Port 2 has a damaged cartridge for an older console."),
        (Some(b"hello".to_vec()), "Port 2 has nothing that this computer can start."),
        (Some(program('c', 3000)[..2000].to_vec()), "Port 2 has nothing that this computer can start."),
        (
            Some(build(
                "test.asm",
                Some(".console 3\n.title \"Tool\"\n.id \"tool\"\n.system \"ooze\"\n.reset start\nstart: jmp start\n"),
            )),
            "Port 2 has a program that only an operating system can start.",
        ),
        (None, "Port 1 has a disk without a system."),
    ];
    std::thread::scope(|scope| {
        for (cartridge, expected) in cases {
            scope.spawn(move || {
                let mut m = computer(cartridge, &disk(&[("system/other", b"")]));
                run(&mut m, 260);
                assert!(text(&m).contains(expected), "{expected}\n{}", text(&m));
                assert!(text(&m).contains("There is nothing to start."));
            });
        }
        scope.spawn(|| {
            let mut m = station(None);
            m.plug(DISK, Some(Device::disk(vec![])));
            run(&mut m, 260);
            assert!(text(&m).contains("Port 1 has a disk without files."), "{}", text(&m));
        });
        scope.spawn(|| {
            // A chain that leads outside the disk stops the BIOS, which says so and goes on.
            let mut bad = disk(&[(START, &program('d', 9000))]).data().to_vec();
            bad[516..600].fill(0x7F);
            let mut m = station(None);
            m.plug(DISK, Some(Device::disk(bad)));
            run(&mut m, 260);
            assert!(text(&m).contains("stopped: "), "{}", text(&m));
            press(&mut m, &[DELETE]);
            assert!(text(&m).contains("Leave the setup"), "{}", text(&m));
        });
    });
}

#[test]
fn the_setup_moves_the_clock() {
    let mut m = station(None);
    m.set_clock(date::parse("2024-02-29 23:59").unwrap());
    run(&mut m, 60);
    press(&mut m, &[DELETE, DOWN, DOWN, DOWN, DOWN, RIGHT]);
    // 2025 has no February 29.
    assert!(text(&m).contains("Year                2025"), "{}", text(&m));
    assert!(text(&m).contains("Day                 28"), "{}", text(&m));
    press(&mut m, &[DOWN, LEFT, LEFT, DOWN, DOWN, RIGHT, DOWN, RIGHT]);
    for expected in
        ["Month               12", "Day                 28", "Hour                0", "Minute              0"]
    {
        assert!(text(&m).contains(expected), "{expected}\n{}", text(&m));
    }
    let ahead = u32::from_le_bytes(*m.save().first_chunk().unwrap());
    let [from, to] = ["2024-02-29 23:59", "2025-12-28 00:00"].map(|text| date::parse(text).unwrap());
    assert_eq!(ahead, to - from);
}

#[test]
fn dates_are_those_of_slime_disk() {
    let mut times: Vec<u32> = (0..400).map(|step: u32| step.wrapping_mul(10_737_419)).collect();
    times.extend(
        (1995..=2130)
            .flat_map(|year| ["02-28", "03-01", "12-31"].map(|day| format!("{year}-{day} 23:59")))
            .map(|text| date::parse(&text).unwrap()),
    );
    let list = times.iter().map(|time| format!(".long {time}\n")).collect::<String>();
    let source = format!(
        ".console 3\n.title \"Dates\"\n.id \"dates\"\n.reset start\n.include \"shared/clock.asm\"\n\
         start: movp p7, #list\n@next: ldp p0, [p7]\ncall work_out_date\ncall write_date\nmovp p0, #date_text\n\
         @letter: ldb r4, [p0]\naddp p0, #1\ntest r4, r4\njeq @back\nstw [LOG], r4\njmp @letter\n\
         @back: call date_to_seconds\nldp p1, [p7]\ncmpp p0, p1\njeq @right\nmov r4, #'!'\nstw [LOG], r4\n\
         @right: mov r4, #10\nstw [LOG], r4\naddp p7, #4\ncmpp p7, #list_end\njne @next\n@done: jmp @done\n\
         list:\n{list}list_end:\n"
    );
    let mut m = station(Some(build("test.asm", Some(&source))));
    run(&mut m, 260);
    let expected: String = times.iter().map(|time| date::to_text(*time) + "\n").collect();
    assert_eq!(log(&m), expected);
}

#[test]
fn the_first_system_keeps_a_note() {
    let system = build("system/system.asm", None);
    let mut m = computer(None, &disk(&[(START, &system), ("note", b"Old, and longer than the new one")]));
    m.set_clock(date::parse("1995-12-25 09:30").unwrap());
    run(&mut m, 260);
    let lines = "note\nnote Milk\nnote\n";
    for character in lines.chars() {
        KeyEvent::typing(character).into_iter().for_each(|event| m.add_key(event));
        run(&mut m, if character == '\n' { 10 } else { 1 });
    }
    let text = text(&m);
    assert!(
        text.contains("> note\nOld, and longer than the new one\n> note Milk\nIt is on the disk now.\n> note\nMilk\n"),
        "{text}"
    );
    assert!(m.device_mut(DISK).unwrap().take_change().is_some());
    let disk = Disk::open(m.device(DISK).unwrap().data().to_vec()).unwrap();
    assert_eq!(disk.read("note").unwrap(), b"Milk");
    assert!(disk.read(START).unwrap() == system);
    let entry = disk.list("").unwrap().into_iter().find(|entry| entry.name == "note").unwrap();
    assert!(date::to_text(entry.date).starts_with("1995-12-25 09:30:0"));
}
