//! Save states of real games. `slime_state` and each core test the details.

use slime_consoles::{Console, KeyEvent, Memory, Pad, StateError};
use std::path::Path;

const GAMES: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../games");

fn build(path: &Path) -> Vec<u8> {
    let read = |path: &str| std::fs::read(path).map_err(|error| error.to_string());
    let output = slime_asm::assemble(path.to_str().unwrap(), &read);
    output.unwrap_or_else(|errors| panic!("{}: {}", path.display(), errors[0])).rom
}

fn game(name: &str) -> Vec<u8> {
    build(&Path::new(GAMES).join(name).with_extension("asm"))
}

/// Every program in the games folder, with its name.
fn games() -> Vec<(String, Vec<u8>)> {
    let folders = [GAMES.to_string(), format!("{GAMES}/2")];
    let files = folders.iter().flat_map(|folder| std::fs::read_dir(folder).unwrap()).map(|file| file.unwrap().path());
    let programs = files.filter(|path| path.extension().is_some_and(|extension| extension == "asm"));
    let games: Vec<_> = programs.map(|path| (path.display().to_string(), build(&path))).collect();
    assert!(games.len() > 10);
    games
}

/// Numbers without a pattern, but the same every time.
struct Data(u64);

impl Data {
    fn next(&mut self, limit: u64) -> u64 {
        self.0 = self.0.wrapping_mul(6_364_136_223_846_793_005).wrapping_add(1_442_695_040_888_963_407);
        (self.0 >> 33) % limit
    }

    /// Someone who presses everything, but holds it for a while.
    fn pad(&mut self) -> Pad {
        let mut stick = || [self.next(513) as i16 - 256, self.next(513) as i16 - 256];
        let (left, right) = (stick(), stick());
        Pad { held: (self.next(1 << 14) & self.next(1 << 14)) as u16, left, right }
    }
}

fn step(console: &mut Console) -> bool {
    match console {
        Console::One(machine) => machine.step().is_ok(),
        Console::Two(machine) => machine.step().is_ok(),
        Console::Station(computer) => computer.machine.step().is_ok(),
    }
}

fn state(console: &Console) -> Vec<u8> {
    let mut state = vec![0xEE; console.state_size()];
    console.save_state(&mut state).unwrap();
    state
}

/// Play a game, and at many moments let another console go on from its state. Returns how many of
/// the states held pictures that the 3D unit had yet to show.
fn compare(name: &str, rom: &[u8]) -> usize {
    let mut data = Data(rom.len() as u64);
    let [mut first, mut second] = [(); 2].map(|()| Console::start(rom.to_vec()).unwrap());
    let mut waiting = 0;
    for round in 0..12 {
        let pad = data.pad();
        first.set_pad(0, Some(pad));
        for _ in 0..data.next(12) {
            first.run_frame().unwrap_or_else(|report| panic!("{name}: {report}"));
        }
        // Most states are not from the start of a frame.
        for _ in 0..data.next(60_000) {
            assert!(step(&mut first), "{name} stopped");
        }
        let saved = state(&first);
        if let Console::Two(_) = first {
            waiting += usize::from(saved[saved.len() - 0x20_0000..].iter().any(|byte| *byte != 0));
        }
        // The other console has gone its own way since the last state.
        second.load_state(&saved).unwrap_or_else(|error| panic!("{name}: {error}"));
        assert!(state(&second) == saved, "{name}, round {round}: the state changed");
        first.take_samples();
        let pad = data.pad();
        for frame in 0..10 {
            for console in [&mut first, &mut second] {
                console.set_pad(0, Some(pad));
                console.run_frame().unwrap_or_else(|report| panic!("{name}: {report}"));
            }
            let place = format!("{name}, round {round}, {frame} frames later");
            assert!(first.picture() == second.picture(), "{place}: the pictures differ");
            assert!(first.take_samples() == second.take_samples(), "{place}: the sound differs");
        }
        assert!(state(&first) == state(&second), "{name}, round {round}: the consoles differ");
        second.set_pad(0, None);
        for _ in 0..data.next(4) {
            second.run_frame().unwrap_or_else(|report| panic!("{name}: {report}"));
        }
    }
    waiting
}

#[test]
fn every_game_goes_on_alike() {
    let games = games();
    let waiting: usize = std::thread::scope(|scope| {
        let runs: Vec<_> = games.iter().map(|(name, rom)| scope.spawn(|| compare(name, rom))).collect();
        runs.into_iter().map(|run| run.join().unwrap()).sum()
    });
    assert!(waiting > 8, "only {waiting} states held pictures that wait");
}

/// Whatever is in a state, loading it must not crash, and neither must what comes after.
#[test]
fn damaged_states_do_no_harm() {
    // The part before the memories, where nearly every byte matters.
    let tests = [("slimefall", 300), ("deepslime", 300), ("2/squadron", 1900), ("2/wing", 1900)];
    std::thread::scope(|scope| {
        for (name, small) in tests {
            scope.spawn(move || {
                let mut data = Data(small);
                let mut console = Console::start(game(name)).unwrap();
                for _ in 0..200 {
                    console.set_pad(0, Some(data.pad()));
                    console.run_frame().unwrap();
                }
                let good = state(&console);
                let (mut loaded, mut refused) = (0, 0);
                for _ in 0..1200 {
                    let mut damaged = good.clone();
                    for _ in 0..=data.next(3) {
                        // After the header, which is refused whatever changes.
                        damaged[20 + data.next(small - 20) as usize] = data.next(256) as u8;
                    }
                    let before = state(&console);
                    if console.load_state(&damaged).is_ok() {
                        loaded += 1;
                        // It may stop, which is no crash.
                        let _ = (console.run_frame(), console.run_frame());
                        console.take_samples();
                        console.load_state(&good).unwrap();
                    } else {
                        refused += 1;
                        assert!(state(&console) == before, "a bad state changed something");
                    }
                }
                assert!(loaded > 100 && refused > 100, "{name}: {loaded} loaded, {refused} refused");
            });
        }
    });
}

#[test]
fn states_for_other_games_are_refused() {
    let mut consoles = ["hop", "breakout", "2/hello", "2/balls"].map(|name| Console::start(game(name)).unwrap());
    let states = consoles.each_ref().map(state);
    for (at, console) in consoles.iter_mut().enumerate() {
        for (from, state) in states.iter().enumerate() {
            let expected = match (at / 2, from / 2) {
                _ if at == from => Ok(()),
                (a, b) if a == b => Err(StateError::Cartridge),
                (_, console) => Err(StateError::Console(console as u16 + 1)),
            };
            assert_eq!(console.load_state(state), expected);
        }
        assert!(matches!(console.load_state(&states[at][..5000]), Err(StateError::Size { .. })));
        assert_eq!(console.load_state(b"RASTATE and more than that"), Err(StateError::NotAState));
    }
}

#[test]
fn reset_keeps_only_save_ram() {
    for name in ["slimefall", "2/squadron"] {
        let mut console = Console::start(game(name)).unwrap();
        let new = state(&console);
        let places = [Memory::Work, Memory::Video, Memory::Save].map(|kind| console.memory(kind).1.as_ptr());
        (0..100).for_each(|_| console.run_frame().unwrap());
        console.memory(Memory::Save).1[5] = 77;
        console.reset();
        assert_eq!(console.save()[5], 77);
        assert_eq!([Memory::Work, Memory::Video, Memory::Save].map(|kind| console.memory(kind).1.as_ptr()), places);
        console.memory(Memory::Save).1.fill(0);
        assert!(state(&console) == new);
    }
}

#[test]
fn a_computer_has_no_states_but_can_be_reset() {
    let play = |console: &mut Console, key: Option<char>| {
        // The time goes on through a reset, and it is on the screen.
        console.set_clock(0);
        for frame in 0..300 {
            for event in key.filter(|_| frame == 270).into_iter().flat_map(KeyEvent::typing) {
                console.add_key(event);
            }
            console.run_frame().unwrap();
        }
        console.picture().to_vec()
    };
    let mut console = Console::start(game("station/system/system")).unwrap();
    assert!(console.has_keyboard());
    assert_eq!((console.screen(), console.state_size()), ([640, 480], 0));
    assert_eq!(console.save_state(&mut []), Err(StateError::Missing));
    assert_eq!(console.load_state(&[]), Err(StateError::Missing));
    let typed = play(&mut console, Some('a'));
    console.reset();
    let quiet = play(&mut console, None);
    assert!(quiet != typed, "it shows the letter");
    console.reset();
    assert!(play(&mut console, Some('a')) == typed);
}
