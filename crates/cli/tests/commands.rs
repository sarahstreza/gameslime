//! The `slime` command, run as a person would.

use std::path::{Path, PathBuf};
use std::process::Command;

/// A new folder for one test.
fn folder(name: &str) -> PathBuf {
    let path = Path::new(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_dir_all(&path);
    std::fs::create_dir_all(&path).unwrap();
    path
}

/// Run `slime` in a folder. Returns whether it worked, its output and its errors.
fn slime(folder: &Path, args: &[&str]) -> (bool, String, String) {
    let result = Command::new(env!("CARGO_BIN_EXE_slime")).args(args).current_dir(folder).output().unwrap();
    let text = |bytes| String::from_utf8(bytes).unwrap();
    (result.status.success(), text(result.stdout), text(result.stderr))
}

#[test]
fn builds_and_runs_a_game() {
    let folder = folder("builds");
    std::fs::write(folder.join("hello.asm"), include_str!("../../../games/hello.asm")).unwrap();
    assert_eq!(slime(&folder, &["asm", "hello.asm"]), (true, String::new(), String::new()));
    let (worked, output, errors) = slime(&folder, &["run", "hello.slime", "--frames", "2"]);
    assert!(worked, "{errors}");
    assert!(output.starts_with("Hello, world!\nr0="), "{output}");
}

#[test]
fn runs_game_slime_2_cartridges() {
    let folder = folder("second");
    let source = ".console 2\n.title \"A\"\n.id \"a\"\n.reset start\nstart: ldw r0, [$C00000]\nadd r0, #'A'\n\
                  stw [LOG], r0\nstw [$C00000], r0\n@loop: vsync\njmp @loop\n";
    std::fs::write(folder.join("a.asm"), source).unwrap();
    assert_eq!(slime(&folder, &["asm", "a.asm"]), (true, String::new(), String::new()));
    let (worked, output, errors) = slime(&folder, &["run", "a.slime", "--save-out", "a.save"]);
    assert!(worked, "{errors}");
    assert!(output.starts_with("A\nr0=$0041"), "{output}");
    let save = std::fs::read(folder.join("a.save")).unwrap();
    assert_eq!((save.len(), &save[..3]), (32_768, &[65, 0, 0][..]));
    // The next run goes on from the save: 65 + 65 is 130.
    let (_, output, _) = slime(&folder, &["run", "a.slime", "--save-in", "a.save"]);
    assert!(output.contains("r0=$0082"), "{output}");

    // A picture, even without a program that draws one.
    assert!(slime(&folder, &["run", "a.slime", "--png", "a.png"]).0);
    let file = std::io::BufReader::new(std::fs::File::open(folder.join("a.png")).unwrap());
    let reader = png::Decoder::new(file).read_info().unwrap();
    assert_eq!((reader.info().width, reader.info().height), (320, 240));

    // Its sound, which is silence here, but as long as it should be: 800 samples for each frame.
    assert!(slime(&folder, &["run", "a.slime", "--frames", "3", "--wav", "a.wav"]).0);
    let file = std::fs::read(folder.join("a.wav")).unwrap();
    assert_eq!((file.len(), &file[..4]), (44 + 3 * 800 * 4, &b"RIFF"[..]));

    std::fs::write(folder.join("a.asm"), format!("{source}@bad: brk").replace("jmp @loop", "nop")).unwrap();
    assert!(slime(&folder, &["asm", "a.asm"]).0);
    let (_, _, errors) = slime(&folder, &["run", "a.slime"]);
    assert!(errors.trim_end().ends_with("source: start@bad, a.asm:11"), "{errors}");
}

#[test]
fn a_stop_report_names_the_source_line() {
    let folder = folder("stops");
    std::fs::write(folder.join("a.asm"), ".title \"A\"\n.id \"a\"\n.reset start\nstart: nop\n@bad: brk\n").unwrap();
    assert!(slime(&folder, &["asm", "a.asm"]).0);
    let (worked, _, errors) = slime(&folder, &["run", "a.slime"]);
    assert!(!worked);
    assert!(errors.trim_end().ends_with("source: start@bad, a.asm:5"), "{errors}");
}

#[test]
fn errors_write_no_files() {
    let folder = folder("errors");
    std::fs::write(folder.join("a.asm"), "start: mov r0, 5\n").unwrap();
    let (worked, _, errors) = slime(&folder, &["asm", "a.asm"]);
    assert!(!worked);
    assert!(errors.starts_with("a.asm:1: error: `5` in `mov r0, 5` needs a `#`\n  fix: `mov r0, #5`\n"), "{errors}");
    assert_eq!(std::fs::read_dir(&folder).unwrap().count(), 1);
}

/// The backdrop turns red, then the machine stops on frame 2.
#[test]
fn saves_the_picture_even_if_the_game_stops() {
    let folder = folder("picture");
    let source = ".title \"A\"\n.id \"a\"\n.reset start\nstart: mov r0, #200\nst [PALETTE], r0\nvsync\nbrk\n";
    std::fs::write(folder.join("a.asm"), source).unwrap();
    assert!(slime(&folder, &["asm", "a.asm"]).0);
    let (worked, _, errors) = slime(&folder, &["run", "--png", "a.png", "a.slime"]);
    assert!(!worked);
    assert!(errors.starts_with("stopped: "), "{errors}");
    let file = std::io::BufReader::new(std::fs::File::open(folder.join("a.png")).unwrap());
    let mut reader = png::Decoder::new(file).read_info().unwrap();
    let mut pixels = vec![0; reader.output_buffer_size().unwrap()];
    let info = reader.next_frame(&mut pixels).unwrap();
    assert_eq!((info.width, info.height, pixels.len()), (128, 128, 128 * 128 * 4));
    // Line 0 is drawn before the first instruction.
    assert_eq!((&pixels[..4], &pixels[128 * 4..][..4]), (&[0, 0, 0, 255][..], &[200, 0, 0, 255][..]));
}

#[test]
fn bad_options_say_what_is_wrong() {
    let folder = folder("options");
    for (args, expected) in [
        (&["run"][..], "usage:"),
        (&["run", "a.slime", "--frames"], "`--frames` needs a value"),
        (&["run", "a.slime", "--frames", "x"], "`x` is not a number of frames"),
        (&["run", "a.slime", "--gif", "x"], "there is no option `--gif`"),
        (&["run", "a.slime", "b.slime"], "`b.slime` is a second cartridge"),
    ] {
        let (worked, _, errors) = slime(&folder, args);
        assert!(!worked && errors.starts_with(expected), "{args:?}: {errors}");
    }
}

/// The game writes `A` to the log on each frame that A goes down.
#[test]
fn plays_with_scripted_input() {
    let folder = folder("input");
    let source = ".title \"A\"\n.id \"a\"\n.reset start\nstart: vsync\nld r0, [PORT1_PRESSED]\ntest r0, #PAD_A\n\
                  jeq start\nmov r0, #'A'\nst [LOG], r0\njmp start\n";
    std::fs::write(folder.join("a.asm"), source).unwrap();
    std::fs::write(folder.join("a.input"), "3 port1 +a\n5 port1 -a\n9 port1 +a +up\n").unwrap();
    assert!(slime(&folder, &["asm", "a.asm"]).0);
    let run = |frames| slime(&folder, &["run", "a.slime", "--input", "a.input", "--frames", frames]);
    let (worked, output, errors) = run("10");
    assert!(worked, "{errors}");
    assert!(output.starts_with("AA\n"), "{output}");
    let (worked, _, errors) = run("9");
    assert!(!worked);
    assert!(errors.trim_end().ends_with("only 9 frames play\n  fix: use `--frames 10` or more"), "{errors}");
}

/// The game logs `A` plus how far right the left stick is, until L2 goes down.
#[test]
fn plays_game_slime_2_with_scripted_input() {
    let folder = folder("input2");
    let source = ".console 2\n.title \"A\"\n.id \"a\"\n.sticks\n.reset start\nstart: vsync\n\
                  ldw r0, [PORT1_LEFT_X]\nadd r0, #'A'\nstw [LOG], r0\nldw r0, [PORT1_PRESSED]\n\
                  test r0, #PAD_L2\njeq start\nbrk\n";
    std::fs::write(folder.join("a.asm"), source).unwrap();
    std::fs::write(folder.join("a.input"), "2 port1 left=1,0\n3 port1 left=2,-5 +l2\n").unwrap();
    assert!(slime(&folder, &["asm", "a.asm"]).0);
    let (_, output, errors) = slime(&folder, &["run", "a.slime", "--input", "a.input", "--frames", "10"]);
    assert!(output.starts_with("AABC"), "{output} {errors}");
}

/// A square wave from the second frame on: 16-bit stereo, with a frame's 800 samples and the first one.
#[test]
fn saves_the_sound() {
    let folder = folder("sound");
    let source = ".title \"A\"\n.id \"a\"\n.reset start\nstart: vsync\nmovw w0, #NOTE_A4\nstw [SYNTH0_PITCH], w0\n\
                  mov r0, #255\nst [SYNTH0_SUSTAIN], r0\nst [SYNTH0_RIGHT], r0\nmov r0, #1\nst [SYNTH0_GATE], r0\n\
                  loop: jmp loop\n";
    std::fs::write(folder.join("a.asm"), source).unwrap();
    assert!(slime(&folder, &["asm", "a.asm"]).0);
    assert!(slime(&folder, &["run", "a.slime", "--frames", "2", "--wav", "a.wav"]).0);
    let file = std::fs::read(folder.join("a.wav")).unwrap();
    let samples = 2 * 800 + 1;
    assert_eq!(file.len(), 44 + samples * 4);
    assert_eq!(file[..4], *b"RIFF");
    assert_eq!(file[4..8], (36 + samples as u32 * 4).to_le_bytes());
    assert_eq!(file[8..24], *b"WAVEfmt \x10\0\0\0\x01\0\x02\0");
    assert_eq!(file[24..28], 48_000u32.to_le_bytes());
    assert_eq!(file[28..32], 192_000u32.to_le_bytes());
    assert_eq!(file[32..40], *b"\x04\0\x10\0data");
    assert_eq!(file[40..44], (samples as u32 * 4).to_le_bytes());
    // Silent until line 128 of the first frame. Then PULSE is 0, so it stays low: -8034, on the right only.
    assert_eq!(file[44 + 640 * 4..][..4], [0; 4]);
    assert_eq!(file[44 + 641 * 4..][..4], [0, 0, 0x9E, 0xE0]);
}

/// Each run adds 1 to the first byte of save RAM and logs it.
#[test]
fn saves_carry_over_between_runs() {
    let folder = folder("saves");
    std::fs::write(folder.join("a.asm"), include_str!("../../../scripts/test-save.asm")).unwrap();
    assert!(slime(&folder, &["asm", "a.asm"]).0);
    let first = slime(&folder, &["run", "a.slime", "--save-out", "a.sav"]);
    assert!(first.0 && first.1.starts_with("1\n"), "{first:?}");
    let save = std::fs::read(folder.join("a.sav")).unwrap();
    assert_eq!((save.len(), save[0]), (8192, 1));
    let second = slime(&folder, &["run", "a.slime", "--save-in", "a.sav", "--save-out", "a.sav"]);
    assert!(second.0 && second.1.starts_with("2\n"), "{second:?}");
    assert_eq!(std::fs::read(folder.join("a.sav")).unwrap()[0], 2);

    std::fs::write(folder.join("short.sav"), "short").unwrap();
    let (worked, _, errors) = slime(&folder, &["run", "a.slime", "--save-in", "short.sav"]);
    assert!(!worked);
    assert!(errors.starts_with("short.sav: error: a save is 8192 bytes, and this file has 5\n  fix: "), "{errors}");
}

#[test]
fn types_on_slime_station_1() {
    let folder = folder("station");
    let source = ".console 3\n.title \"A\"\n.id \"a\"\n.reset start\n.vblank keys\nstart: mov r0, #INT_VBLANK\n\
                  stw [INT_ENABLE], r0\nei\n@loop: wait\njmp @loop\n\
                  keys: ldw r0, [KEY_COUNT]\ntest r0, r0\njeq @done\nldw r0, [KEY_CHAR]\ntest r0, r0\njeq @next\n\
                  stw [LOG], r0\n@next: mov r0, #1\nstw [KEY_NEXT], r0\njmp keys\n@done: reti\n";
    std::fs::write(folder.join("a.asm"), source).unwrap();
    std::fs::write(folder.join("keys.txt"), "260 type \"Hi; \\\"you\\\"!\" ; hello\n290 keys +enter\n").unwrap();
    assert_eq!(slime(&folder, &["asm", "a.asm"]), (true, String::new(), String::new()));
    let (worked, output, errors) =
        slime(&folder, &["run", "a.slime", "--input", "keys.txt", "--png", "a.png", "--frames", "300"]);
    assert!(worked, "{errors}");
    assert!(output.starts_with("Hi; \"you\"!\n\nr0="), "{output}");
    let file = std::io::BufReader::new(std::fs::File::open(folder.join("a.png")).unwrap());
    let reader = png::Decoder::new(file).read_info().unwrap();
    assert_eq!((reader.info().width, reader.info().height), (640, 480));
}

#[test]
fn runs_from_a_disk_and_keeps_what_is_written() {
    let folder = folder("starts");
    let works = |args: &[&str]| {
        let (worked, output, errors) = slime(&folder, args);
        assert!(worked, "{args:?}: {errors}");
        output
    };
    // It writes its clock on the last block, and logs a letter.
    let source = ".console 3\n.title \"A\"\n.id \"a\"\n.reset start\n.vblank none\n.var block, BLOCK_SIZE\n\
                  start: ldp p0, [CLOCK]\nstp [block], p0\nldp p0, [DEVICE1_BLOCKS]\nsubp p0, #1\nstp [DEVICE1_BLOCK], p0\n\
                  movp p0, #block\nstp [DEVICE1_ADDRESS], p0\nmov r0, #1\nstw [DEVICE1_COUNT], r0\n\
                  mov r0, #WRITE_BLOCKS\nstw [DEVICE1_COMMAND], r0\nmov r0, #'A'\nstw [LOG], r0\n@loop: jmp @loop\nnone: reti\n";
    std::fs::write(folder.join("a.asm"), source).unwrap();
    works(&["asm", "a.asm"]);
    works(&["disk", "new", "a.disk"]);
    works(&["disk", "put", "a.disk", "a.slime", "system/start"]);
    let before = std::fs::read(folder.join("a.disk")).unwrap();
    works(&["run", "--disk", "a.disk", "--frames", "60"]);
    assert!(std::fs::read(folder.join("a.disk")).unwrap() == before, "nothing has started yet");
    assert!(works(&["run", "--disk", "a.disk", "--frames", "300", "--time", "1995-01-02 00:00"]).starts_with("A\n"));
    let after = std::fs::read(folder.join("a.disk")).unwrap();
    assert!(after.len() > (40 << 20) - 512, "it reaches to the last block");
    let clock = u32::from_le_bytes(
        after[(40 << 20) - 512..].iter().copied().chain([0; 4]).take(4).collect::<Vec<_>>().try_into().unwrap(),
    );
    assert!((86_401..86_406).contains(&clock), "{clock}");
    assert!(!slime(&folder, &["run"]).0);
    std::fs::write(folder.join("b.asm"), ".title \"B\"\n.id \"b\"\n.reset start\nstart: jmp start\n").unwrap();
    works(&["asm", "b.asm"]);
    // The computer also plays what is for an older console.
    let source = ".console 2\n.title \"C\"\n.id \"c\"\n.reset start\nstart: ldw r0, [$C00000]\nadd r0, #'C'\n\
                  stw [LOG], r0\nstw [$C00000], r0\n@loop: vsync\njmp @loop\n";
    std::fs::write(folder.join("c.asm"), source).unwrap();
    works(&["asm", "c.asm"]);
    works(&["run", "b.slime", "--disk", "a.disk", "--frames", "250"]);
    let run = ["run", "c.slime", "--station", "--frames", "250", "--png", "c.png", "--save-out", "c.save"];
    assert_eq!(works(&run), "C\n");
    let file = std::io::BufReader::new(std::fs::File::open(folder.join("c.png")).unwrap());
    let reader = png::Decoder::new(file).read_info().unwrap();
    assert_eq!((reader.info().width, reader.info().height), (640, 480));
    let save = std::fs::read(folder.join("c.save")).unwrap();
    assert_eq!((save.len(), save[0]), (32_768, b'C'));
}

#[test]
fn moves_files_on_and_off_a_disk() {
    let folder = folder("disk");
    let works = |args: &[&str]| {
        let (worked, output, errors) = slime(&folder, args);
        assert!(worked, "{args:?}: {errors}");
        output
    };
    let fails = |args: &[&str]| {
        let (worked, _, errors) = slime(&folder, args);
        assert!(!worked, "{args:?}");
        errors
    };
    std::fs::write(folder.join("a.txt"), "Hello").unwrap();
    let program = ".console 3\n.title \"A\"\n.id \"a\"\n.reset start\nstart: jmp start\n";
    std::fs::write(folder.join("a.asm"), program).unwrap();
    works(&["asm", "a.asm"]);
    works(&["disk", "new", "my.disk", "My disk"]);
    assert!(std::fs::metadata(folder.join("my.disk")).unwrap().len() < 100_000, "the zeros are left out");
    works(&["disk", "put", "my.disk", "a.txt", "notes/first note"]);
    works(&["disk", "put", "my.disk", "a.slime", "system/start", "--time", "1995-12-25 09:30"]);
    let expected = "1995-01-01 00:00:00             notes/
1995-01-01 00:00:00          5  notes/first note
1995-12-25 09:30:00             system/
1995-12-25 09:30:00        136  system/start*
";
    assert_eq!(works(&["disk", "list", "my.disk"]), expected);
    assert_eq!(works(&["disk", "list", "my.disk", "system"]), "1995-12-25 09:30:00        136  system/start*\n");
    works(&["disk", "get", "my.disk", "notes/first note", "b.txt"]);
    assert_eq!(std::fs::read(folder.join("b.txt")).unwrap(), b"Hello");
    works(&["disk", "remove", "my.disk", "notes"]);
    assert_eq!(works(&["disk", "list", "my.disk"]).lines().count(), 2);

    works(&["disk", "cartridge", "my.disk", "a.slime", "b.slime"]);
    let cartridge = std::fs::read(folder.join("b.slime")).unwrap();
    assert!(cartridge.starts_with(&std::fs::read(folder.join("a.slime")).unwrap()));
    assert_eq!(cartridge[512..520], *b"SLIMDISK");
    assert!(
        fails(&["disk", "cartridge", "my.disk", "a.txt", "c.slime"])
            .contains("a.txt: that is no program for Slime Station 1")
    );

    assert!(fails(&["disk", "new", "my.disk"]).contains("there is a file already"));
    assert!(fails(&["disk", "list", "a.txt"]).contains("this is not a disk of Slime Station 1"));
    assert!(fails(&["disk", "get", "my.disk", "gone", "b.txt"]).contains("there is no `gone` on the disk"));
    assert!(fails(&["disk", "put", "my.disk", "a.txt", "a", "--time", "noon"]).contains("`noon` is not a date"));
    assert!(fails(&["disk", "put", "my.disk", "a.txt", "a", "--force"]).contains("there is no option `--force`"));
    assert!(fails(&["disk", "eat", "my.disk"]).starts_with("usage:"));
}

#[test]
fn connects_computers_with_each_other() {
    let folder = folder("network");
    // It sends its letter to the others, and logs what comes.
    let source = ".console 3\n.title \"A\"\n.id \"a\"\n.reset start\n.vblank none\n.var letter, 2\n\
                  start: ldw r0, [DEVICE3 + NETWORK_PRESENT]\ntest r0, r0\njeq start\n\
                  ldw r0, [DEVICE3 + NETWORK_NUMBER]\nadd r0, #'A'\nstw [letter], r0\n\
                  movp p0, #letter\nstp [DEVICE3_ADDRESS], p0\nmovp p0, #TO_ALL\nstp [DEVICE3 + NETWORK_TO], p0\n\
                  mov r0, #1\nstw [DEVICE3_COUNT], r0\nmov r0, #SEND_MESSAGE\nstw [DEVICE3_COMMAND], r0\n\
                  @next: ldw r0, [DEVICE3_BUSY]\ntest r0, r0\njne @next\nldw r0, [DEVICE3 + NETWORK_WAITING]\n\
                  test r0, r0\njeq @next\nmov r0, #RECEIVE_MESSAGE\nstw [DEVICE3_COMMAND], r0\n\
                  @busy: ldw r0, [DEVICE3_BUSY]\ntest r0, r0\njne @busy\nldw r0, [letter]\nstw [LOG], r0\njmp @next\n\
                  none: reti\n";
    std::fs::write(folder.join("a.asm"), source).unwrap();
    assert_eq!(slime(&folder, &["asm", "a.asm"]), (true, String::new(), String::new()));
    // The first one's frames are those of all, so this input is not too late.
    std::fs::write(folder.join("keys.txt"), "250 keys +a\n").unwrap();
    let third = ["--and", "a.slime", "--png", "c.png", "--input", "keys.txt"];
    let three = [&["run", "a.slime", "--frames", "260", "--and", "a.slime"][..], &third].concat();
    let (worked, output, errors) = slime(&folder, &three);
    assert!(worked, "{errors}");
    assert_eq!(output, "computer 1:\nBC\ncomputer 2:\nAC\ncomputer 3:\nAB\n");
    assert!(folder.join("c.png").exists());
    // Consoles are linked without a computer around them, so they start at once.
    let source = ".console 2\n.title \"B\"\n.id \"b\"\n.reset start\n.link\nstart: ldw r0, [LINK_PRESENT]\n\
                  cmp r0, #3\njne start\nldw r0, [LINK_NUMBER]\nadd r0, #'A'\nstw [LOG], r0\nstop: jmp stop\n";
    std::fs::write(folder.join("b.asm"), source).unwrap();
    assert_eq!(slime(&folder, &["asm", "b.asm"]), (true, String::new(), String::new()));
    let (worked, output, errors) =
        slime(&folder, &["run", "b.slime", "--frames", "3", "--png", "b.png", "--and", "b.slime"]);
    assert!(worked, "{errors}");
    assert_eq!(output, "computer 1:\nA\ncomputer 2:\nB\n");
    let (worked, _, errors) = slime(&folder, &["run", "a.slime", "--and", "--frames", "2"]);
    assert!(!worked && errors.starts_with("usage"), "{errors}");
    let (worked, _, errors) = slime(&folder, &[&three[..], &["--and", "a.slime", "--and", "a.slime"]].concat());
    assert!(!worked && errors.contains("5 computers, but a network has at most 4"), "{errors}");
}
