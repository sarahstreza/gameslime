//! Cartridges of the older consoles in Slime Station 1.

use slime_consoles::{Action, Console, KeyEvent, Pad};
use std::path::Path;

const ROOT: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../..");
const WIDTH: usize = 640;
const HEIGHT: usize = 480;
const DELETE: u8 = 76;
const DOWN: u8 = 81;
const RIGHT: u8 = 79;

fn build(file: &str, source: Option<&str>) -> Vec<u8> {
    let first = Path::new(ROOT).join(file);
    let read = |path: &str| match source {
        Some(source) if Path::new(path) == first => Ok(source.as_bytes().to_vec()),
        _ => std::fs::read(path).map_err(|error| error.to_string()),
    };
    slime_asm::assemble(first.to_str().unwrap(), &read).unwrap_or_else(|errors| panic!("{file}: {}", errors[0])).rom
}

fn press(console: &mut Console, key: u8, character: char) {
    for action in [Action::Press, Action::Release] {
        console.add_key(KeyEvent { key, action, character: character as u16, modifiers: 0 });
    }
}

/// Run a computer until its cartridge has taken over, which it does without anybody's help.
fn wait(console: &mut Console) {
    for _ in 0..300 {
        console.take_samples();
        console.run_frame().unwrap();
        if !console.has_keyboard() {
            return;
        }
    }
    panic!("the cartridge did not start");
}

/// A picture with each pixel as a square, in the middle of a black screen.
fn enlarged(console: &Console, scale: usize) -> Vec<u8> {
    let [width, height] = console.screen();
    let (left, top) = ((WIDTH - width * scale) / 2, (HEIGHT - height * scale) / 2);
    let pixels = console.picture().as_chunks::<4>().0;
    let mut screen = Vec::with_capacity(WIDTH * HEIGHT * 4);
    for y in 0..HEIGHT {
        for x in 0..WIDTH {
            let inside = x >= left && x < left + width * scale && y >= top && y < top + height * scale;
            let pixel = if inside { pixels[(y - top) / scale * width + (x - left) / scale] } else { [0, 0, 0, 255] };
            screen.extend(pixel);
        }
    }
    screen
}

/// How the computer draws the game.
#[derive(Clone, Copy, PartialEq)]
enum Look {
    Finer,
    /// The setup says that it is only enlarged.
    Setup,
    /// The host is too slow for more.
    Host,
}

/// Play a game on its own console and in the computer, with the same buttons. Returns how many of the
/// computer's pictures were more than an enlarged one of the console's.
fn compare(game: &str, frames: u64, look: Look) -> u64 {
    let rom = build(&format!("games/{game}.asm"), None);
    let mut console = Console::start(rom.clone()).unwrap();
    let scale = if console.screen()[0] == 128 { 3 } else { 2 };
    let mut computer = Console::computer(Some(rom));
    if look == Look::Setup {
        (0..60).for_each(|_| computer.run_frame().unwrap());
        press(&mut computer, DELETE, '\0');
        (0..9).for_each(|_| press(&mut computer, DOWN, '\0'));
        press(&mut computer, RIGHT, '\0');
        press(&mut computer, 41, '\x1b');
    }
    let mut data = 7u64;
    let mut pads = std::iter::repeat_with(|| {
        data = data.wrapping_mul(6_364_136_223_846_793_005).wrapping_add(1_442_695_040_888_963_407);
        Pad { held: (data >> 40 & data >> 20 & 0x3FFF) as u16, ..Pad::default() }
    });
    let mut pad = pads.next();
    computer.set_pad(0, pad);
    console.set_pad(0, pad);
    wait(&mut computer);
    assert_eq!(computer.screen(), [WIDTH, HEIGHT]);
    assert_eq!(computer.uses_sticks(), console.uses_sticks());
    if look != Look::Finer {
        assert_eq!(computer.draw_enlarged(), look == Look::Host);
    }
    let mut finer = 0;
    for frame in 0..frames {
        if frame % 20 == 19 {
            pad = pads.next();
        }
        for console in [&mut console, &mut computer] {
            console.set_pad(0, pad);
            console.run_frame().unwrap();
        }
        assert!(computer.take_samples() == console.take_samples(), "{game}: the sound of frame {frame}");
        assert!(computer.cartridge_save() == console.save(), "{game}: the save of frame {frame}");
        assert_eq!(computer.take_cartridge_save_changed(), console.take_save_changed());
        finer += u64::from(computer.picture() != enlarged(&console, scale));
    }
    assert_eq!(computer.log(), console.log());
    finer
}

#[test]
fn games_play_as_on_their_own_console() {
    std::thread::scope(|scope| {
        for game in ["hop", "slimefall", "2/hello"] {
            scope.spawn(move || assert_eq!(compare(game, 150, Look::Finer), 0, "{game}"));
        }
        // These have 3D, and things that turn.
        for game in ["2/chrome", "2/squadron"] {
            scope.spawn(move || assert!(compare(game, 150, Look::Finer) > 100, "{game}"));
            scope.spawn(move || assert_eq!(compare(game, 150, Look::Setup), 0, "{game}"));
            scope.spawn(move || assert_eq!(compare(game, 150, Look::Host), 0, "{game}"));
        }
    });
}

#[test]
fn saves_belong_to_the_cartridge() {
    let rom = build("scripts/test-save.asm", None);
    let mut computer = Console::computer(Some(rom));
    assert!(computer.cartridge_save().is_empty());
    let run = |computer: &mut Console| {
        wait(computer);
        (0..3).for_each(|_| computer.run_frame().unwrap());
        assert!(computer.take_cartridge_save_changed());
        assert!(!computer.take_cartridge_save_changed());
    };
    run(&mut computer);
    assert_eq!(computer.log(), b"1");
    // It stays when the computer is switched off and on.
    computer.reset();
    assert!(computer.has_keyboard());
    assert_eq!(computer.cartridge_save()[0], 1);
    run(&mut computer);
    assert_eq!(computer.log(), b"2");
    let save = computer.cartridge_save().to_vec();
    assert!(computer.save().iter().all(|byte| *byte == 0), "the settings have nothing to do with it");

    // It can be kept somewhere else, and one of another size does no harm.
    for (save, expected) in [(save, b"3"), (vec![9; 100], b"1")] {
        let mut computer = Console::computer(Some(build("scripts/test-save.asm", None)));
        computer.load_cartridge_save(save);
        run(&mut computer);
        assert_eq!(computer.log(), expected);
    }
}

#[test]
fn a_game_that_stops_says_why() {
    let source = ".console 2\n.title \"Bad\"\n.id \"bad\"\n.reset start\nstart: vsync\nvsync\nbrk\n";
    let mut computer = Console::computer(Some(build("games/2/test.asm", Some(source))));
    wait(&mut computer);
    let report = (0..5).find_map(|_| computer.run_frame().err()).expect("it stops");
    assert!(report.contains("brk"), "{report}");
    computer.reset();
    wait(&mut computer);
}
