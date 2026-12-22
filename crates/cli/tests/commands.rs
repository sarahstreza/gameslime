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

const MEADOW: &str = include_str!("../../../games/meadow.maker");

#[test]
fn makes_a_project_and_its_assembly() {
    let folder = folder("makes");
    std::fs::write(folder.join("a.maker"), MEADOW).unwrap();
    assert_eq!(slime(&folder, &["make", "a.maker"]), (true, String::new(), String::new()));
    assert!(!folder.join("a.asm").exists());
    let (worked, _, errors) = slime(&folder, &["run", "a.slime", "--frames", "5"]);
    assert!(worked, "{errors}");

    // The assembly builds the same cartridge. Making it again may replace it.
    let cartridge = std::fs::read(folder.join("a.slime")).unwrap();
    for _ in 0..2 {
        assert_eq!(slime(&folder, &["make", "a.maker", "--asm"]), (true, String::new(), String::new()));
    }
    std::fs::remove_file(folder.join("a.slime")).unwrap();
    assert!(slime(&folder, &["asm", "a.asm"]).0);
    assert!(std::fs::read(folder.join("a.slime")).unwrap() == cartridge);
}

#[test]
fn make_leaves_other_assembly_alone() {
    let folder = folder("alone");
    std::fs::write(folder.join("a.maker"), MEADOW).unwrap();
    std::fs::write(folder.join("a.asm"), "; my own work\n").unwrap();
    let (worked, _, errors) = slime(&folder, &["make", "a.maker", "--asm"]);
    assert!(!worked);
    assert!(errors.starts_with("a.asm: this file was not made from a project"), "{errors}");
    assert_eq!(std::fs::read_to_string(folder.join("a.asm")).unwrap(), "; my own work\n");
    assert!(!folder.join("a.slime").exists());
}

#[test]
fn make_errors_and_stops_name_the_project_line() {
    let folder = folder("lines");
    let line = |text: &str, part: &str| text.lines().position(|line| line.contains(part)).unwrap() + 1;
    let broken = MEADOW.replace("coins += 1", "coins += on");
    std::fs::write(folder.join("a.maker"), &broken).unwrap();
    let (worked, _, errors) = slime(&folder, &["make", "a.maker"]);
    assert!(!worked);
    assert!(errors.starts_with(&format!("a.maker:{}: error: ", line(&broken, "coins += on"))), "{errors}");
    assert_eq!(std::fs::read_dir(&folder).unwrap().count(), 1);

    let stops = MEADOW.replace("play(Jump)", "lives = lives / coins");
    std::fs::write(folder.join("a.maker"), &stops).unwrap();
    std::fs::write(folder.join("a.input"), "20 port1 +a\n").unwrap();
    assert!(slime(&folder, &["make", "a.maker"]).0);
    let (worked, _, errors) = slime(&folder, &["run", "a.slime", "--input", "a.input"]);
    assert!(!worked);
    let place = format!("a.maker:{}", line(&stops, "lives / coins"));
    assert!(errors.trim_end().ends_with(&place), "{errors}");
}
