//! Checks `games/deepslime.asm`: that the rooms fit together, that each puzzle answers to its own
//! weapon and stays solved, that saves hold, and that the game can be played to its end.

mod common;

use common::{game, game_with_map};
use slime_core::{Cart, Machine};
use std::collections::{BTreeMap, BTreeSet};

const RIGHT: u16 = 8;
const LEFT: u16 = 4;
const UP: u16 = 1;
const DOWN: u16 = 2;
const A: u16 = 16;
const B: u16 = 32;
const X: u16 = 64;
const SELECT: u16 = 2048;

// Where the game keeps things. They are its first variables, so they stay in place.
const STATE: u16 = 0x8000;
const ROOM: u16 = 0x8001;
const HERO_X: u16 = 0x8004;
const HERO_Y: u16 = 0x8006;
const ENERGY: u16 = 0x801C;
/// Seconds left to get out, or 0.
const ESCAPE: u16 = 0x801F;
const SAVE: u16 = 0x8021;
const SAVE_ROOM: usize = 2;
const SAVE_ENDED: usize = 4;
const SAVE_SECONDS: usize = 5;
const SAVE_FLAGS: usize = 8;

const TITLE: u8 = 0;
const PLAY: u8 = 1;
const NOTICE: u8 = 5;
const ENDING: u8 = 7;

// Flags.
const SQUISH: usize = 1;
const LONG_SPIT: usize = 2;
const FROST_SPIT: usize = 4;
const CHARGE_SPIT: usize = 5;
const DOUBLE_JUMP: usize = 7;
const ACID_BOMBS: usize = 8;
const FIRST_TANK: usize = 9;
const ITEMS: usize = 20;
const EEL_BEATEN: usize = 22;
const BRIDGE_DOWN: usize = 24;
const POOL_FROZEN: usize = 25;
const TANK_BROKEN: usize = 26;
const SEAL_MELTED: usize = 27;
const LASERS_OFF: usize = 28;
const SHAFT_DRAINED: usize = 30;

/// A room as it is written in `rooms.asm`.
struct Room {
    left: usize,
    top: usize,
    width: usize,
    height: usize,
    area: String,
    /// The rest of its `room` line.
    items: Vec<String>,
    rows: Vec<Vec<char>>,
}

fn rooms() -> BTreeMap<String, Room> {
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../../games/deepslime/rooms.asm");
    let text = std::fs::read_to_string(path).unwrap();
    let mut rooms = BTreeMap::new();
    for line in text.lines().filter_map(|line| line.trim().strip_prefix("room ")) {
        let fields: Vec<&str> = line.split(',').map(str::trim).collect();
        let number = |i: usize| fields[i].parse().unwrap();
        let rows = text.split_once(&format!(".asset {}, data\n", fields[5])).unwrap().1;
        let rows = rows.lines().map_while(|row| row.trim().strip_prefix(".byte \"")?.strip_suffix('"'));
        let room = Room {
            left: number(0),
            top: number(1),
            width: number(2),
            height: number(3),
            area: fields[4].to_string(),
            items: fields[6..].iter().filter_map(|field| Some(field.split_once("item_")?.1[2..].into())).collect(),
            rows: rows.map(|row| row.chars().collect()).collect(),
        };
        rooms.insert(fields[5].to_string(), room);
    }
    rooms
}

/// The whole map as one grid of letters, 16 to a screen.
fn world() -> BTreeMap<(usize, usize), (String, char)> {
    let mut world = BTreeMap::new();
    for (name, room) in rooms() {
        assert_eq!(room.rows.len(), room.height * 16, "rows in {name}");
        for (y, row) in room.rows.iter().enumerate() {
            assert_eq!(row.len(), room.width * 16, "columns in {name}, row {y}");
            for (x, letter) in row.iter().enumerate() {
                let place = (room.left * 16 + x, room.top * 16 + y);
                let before = world.insert(place, (name.clone(), *letter));
                assert!(before.is_none(), "{name} lies over {}", before.unwrap().0);
            }
        }
    }
    world
}

#[test]
fn every_opening_leads_to_another() {
    let world = world();
    let open = |letter: char| ".=bzgouUGHAO".contains(letter);
    for (&(x, y), (name, letter)) in &world {
        for (x2, y2) in [(x.wrapping_sub(1), y), (x + 1, y), (x, y.wrapping_sub(1)), (x, y + 1)] {
            let other = world.get(&(x2, y2));
            if other.is_some_and(|other| other.0 == *name) || !open(*letter) {
                continue;
            }
            // The grate leads out of the drain, and the pipes are only for the eel.
            if *letter == 'O' && other.is_none() || *letter == 'o' {
                continue;
            }
            assert!(other.is_some_and(|other| open(other.1)), "{name} opens at {x}, {y} onto {other:?}");
        }
    }
}

/// A plain jump rises a little over 3 blocks, and the drain is explored before anything better is
/// found. So each of its ledges needs a step within 3 blocks below it, unless it holds a hidden item.
#[test]
fn the_drain_can_be_climbed_with_plain_jumps() {
    for (name, room) in rooms().into_iter().filter(|(_, room)| room.area == "DRAIN") {
        // Each ledge is a row and its first and last column.
        let mut ledges: Vec<(usize, usize, usize)> = Vec::new();
        for y in 1..room.rows.len() {
            for x in 0..room.width * 16 {
                let stands = "#=b".contains(room.rows[y][x]) && !"#b".contains(room.rows[y - 1][x]);
                match ledges.last_mut() {
                    Some(last) if stands && *last == (y, last.1, x.wrapping_sub(1)) => last.2 = x,
                    _ if stands => ledges.push((y, x, x)),
                    _ => {}
                }
            }
        }
        for &(y, first, last) in &ledges {
            let holds_item = room.rows[y - 1][first..=last].iter().any(|block| "12".contains(*block));
            let lowest = room.rows.len() - 2;
            let step = ledges
                .iter()
                .any(|&(y2, first2, last2)| y2 > y && y2 <= y + 3 && first2 <= last + 6 && last2 + 6 >= first);
            assert!(step || holds_item || y >= lowest, "{name}: nothing is under the ledge at {first}, {y}");
        }
    }
}

#[test]
fn every_item_is_in_one_place() {
    let mut found: Vec<String> = Vec::new();
    for (name, room) in rooms() {
        for (item, letter) in room.items.iter().zip(['1', '2']) {
            let count = room.rows.iter().flatten().filter(|block| **block == letter).count();
            assert_eq!(count, 1, "{item} in {name}");
            found.push(item.clone());
        }
    }
    let count = found.len();
    let unique: BTreeSet<String> = found.into_iter().collect();
    assert_eq!((count, unique.len()), (ITEMS, ITEMS), "{unique:?}");
}

struct Player {
    machine: Machine,
}

impl Player {
    /// Continue a save, in `room`, with these flags.
    fn new(room: u8, flags: &[usize]) -> Player {
        let mut save = vec![0; 8192];
        save[..2].copy_from_slice(b"DS");
        save[SAVE_ROOM] = room;
        save[SAVE_SECONDS] = 1;
        flags.iter().for_each(|flag| save[SAVE_FLAGS + flag] = 1);
        Player::load(game("deepslime"), &save)
    }

    fn load(cart: Cart, save: &[u8]) -> Player {
        let mut player = Player { machine: Machine::new(cart) };
        player.machine.load_save(save);
        player.hold(0, 6);
        assert_eq!(player.peek(STATE), TITLE);
        player.hold(A, 2);
        player.hold(0, 1);
        player
    }

    /// The same, with the hero on a block of the room.
    fn at(room: u8, flags: &[usize], column: i16, row: i16) -> Player {
        let mut player = Player::new(room, flags);
        player.place(column, row);
        player.hold(0, 30);
        assert_eq!((player.peek(STATE), player.peek(ROOM)), (PLAY, room));
        player
    }

    /// Put the hero on a block.
    fn place(&mut self, column: i16, row: i16) {
        for (address, value) in [(HERO_X, column * 8 + 4), (HERO_Y, row * 8 + 8)] {
            let [low, high] = (value * 64).to_le_bytes();
            self.machine.poke(address, low);
            self.machine.poke(address + 1, high);
        }
    }

    fn hold(&mut self, buttons: u16, frames: u64) {
        self.machine.set_pad(0, Some(buttons));
        self.machine.run_frames(frames).unwrap();
    }

    fn play(&mut self, steps: &[(u16, u64)]) {
        steps.iter().for_each(|&(buttons, frames)| self.hold(buttons, frames));
    }

    fn peek(&self, address: u16) -> u8 {
        self.machine.peek(address).unwrap()
    }

    fn word(&self, address: u16) -> i16 {
        i16::from_le_bytes([self.peek(address), self.peek(address + 1)])
    }

    /// Whether a flag is set, both in the game and in the save.
    fn has(&self, flag: usize) -> bool {
        let now = self.peek(SAVE + (SAVE_FLAGS + flag) as u16) != 0;
        assert_eq!(now, self.machine.save()[SAVE_FLAGS + flag] != 0, "flag {flag} in the save");
        now
    }
}

/// Buttons, and how many frames they are held.
type Steps = &'static [(u16, u64)];
/// The flags a player has, and what they do.
type Attempt = (&'static [usize], Steps);

const SPIT_LEFT: Steps = &[(LEFT, 3), (B, 2), (0, 90)];
const SPIT_RIGHT: Steps = &[(RIGHT, 3), (B, 2), (0, 170)];
const CHARGE_LEFT: Steps = &[(LEFT, 3), (B, 45), (0, 90)];
const BOMB_RIGHT: Steps = &[(RIGHT, 3), (X, 2), (0, 8), (B, 2), (0, 90)];
const BOMB_LEFT: Steps = &[(LEFT, 3), (X, 2), (0, 8), (B, 2), (0, 90)];
const CHARGE_BELOW: Steps = &[(B, 45), (B | A, 8), (B | DOWN, 4), (DOWN, 8), (0, 100)];

/// A room and its puzzle: what solves it, and what must not.
struct Puzzle {
    name: &'static str,
    room: u8,
    place: (i16, i16),
    solved: usize,
    right: Attempt,
    wrong: &'static [Attempt],
}

#[test]
fn each_puzzle_answers_to_its_own_weapon_and_stays_solved() {
    let puzzles = [
        Puzzle {
            name: "the beam",
            room: 7,
            place: (7, 13),
            solved: BRIDGE_DOWN,
            right: (&[LONG_SPIT], SPIT_RIGHT),
            wrong: &[(&[], SPIT_RIGHT), (&[ACID_BOMBS], BOMB_RIGHT)],
        },
        Puzzle {
            name: "the falls",
            room: 12,
            place: (26, 13),
            solved: POOL_FROZEN,
            right: (&[LONG_SPIT, FROST_SPIT], SPIT_LEFT),
            wrong: &[(&[LONG_SPIT], SPIT_LEFT), (&[LONG_SPIT, CHARGE_SPIT], CHARGE_LEFT)],
        },
        Puzzle {
            name: "the tank",
            room: 13,
            place: (16, 29),
            solved: TANK_BROKEN,
            right: (&[LONG_SPIT, CHARGE_SPIT], CHARGE_LEFT),
            wrong: &[(&[LONG_SPIT, FROST_SPIT], SPIT_LEFT), (&[LONG_SPIT, FROST_SPIT], CHARGE_LEFT)],
        },
        Puzzle {
            name: "the seal",
            room: 14,
            place: (11, 13),
            solved: SEAL_MELTED,
            right: (&[ACID_BOMBS], BOMB_RIGHT),
            wrong: &[(&[LONG_SPIT, FROST_SPIT, CHARGE_SPIT], &[(RIGHT, 3), (B, 45), (0, 90)])],
        },
        Puzzle {
            name: "the terminal",
            room: 14,
            place: (24, 13), // the far side, away from the hopper
            solved: LASERS_OFF,
            right: (&[ACID_BOMBS, SEAL_MELTED], BOMB_LEFT),
            wrong: &[(&[LONG_SPIT, SEAL_MELTED], SPIT_LEFT)],
        },
        Puzzle {
            name: "the shaft",
            room: 23,
            place: (8, 13),
            solved: SHAFT_DRAINED,
            right: (&[LONG_SPIT, CHARGE_SPIT], CHARGE_BELOW),
            wrong: &[(&[LONG_SPIT, FROST_SPIT], CHARGE_BELOW)],
        },
    ];
    for puzzle in puzzles {
        let try_it = |(flags, steps): Attempt| {
            let mut player = Player::at(puzzle.room, flags, puzzle.place.0, puzzle.place.1);
            assert!(!player.has(puzzle.solved), "{} starts solved", puzzle.name);
            player.play(steps);
            player
        };
        for &wrong in puzzle.wrong {
            assert!(!try_it(wrong).has(puzzle.solved), "{} is solved with {:?}", puzzle.name, wrong.0);
        }
        let player = try_it(puzzle.right);
        assert!(player.has(puzzle.solved), "{} is not solved", puzzle.name);
        let again = Player::load(game("deepslime"), player.machine.save());
        assert!(again.has(puzzle.solved), "{} is forgotten", puzzle.name);
    }
}

/// Double Jump lies on the hatch out of the eel's room. A hero who stands there when the eel dies must
/// not fall before it appears.
#[test]
fn the_eels_hatch_waits_for_double_jump() {
    const BODIES: u16 = 24;
    const BODY_SIZE: u16 = 26;
    let map = game_with_map("deepslime").1;
    let address = |name| map.variable(name).unwrap() as u16;
    let mut player = Player::at(17, &[], 4, 13);
    player.hold(0, 30);
    assert_eq!(player.peek(address("arena")), 2, "the fight has started");
    for body in 0..BODIES {
        player.machine.poke(address("bodies") + body * BODY_SIZE, 0);
    }
    player.place(8, 13);
    player.hold(0, 50);
    assert!(player.has(EEL_BEATEN) && !player.has(DOUBLE_JUMP));
    assert_eq!(player.peek(ROOM), 17, "fell through the hatch");
    player.hold(0, 30);
    assert_eq!(player.peek(STATE), NOTICE, "Double Jump appears where the hero stands");
    player.play(&[(0, 45), (A, 2), (0, 120)]);
    assert!(player.has(DOUBLE_JUMP));
    assert_eq!((player.peek(STATE), player.peek(ROOM)), (PLAY, 18), "the hatch is open");
}

#[test]
fn an_item_is_kept_after_dying() {
    // Squish is on a pedestal at 13, 11, and there is something to be hurt by next to it.
    let mut player = Player::at(5, &[], 10, 13);
    player.machine.poke(SAVE + SAVE_ROOM as u16, 4);
    for _ in 0..40 {
        player.play(&[(RIGHT | A, 14), (RIGHT, 6)]);
        if player.peek(STATE) == NOTICE {
            break;
        }
    }
    assert_eq!(player.peek(STATE), NOTICE);
    player.play(&[(0, 45), (A, 2), (0, 20)]);
    assert!(player.has(SQUISH));
    player.machine.poke(ENERGY, 1);
    for _ in 0..60 {
        player.play(&[(RIGHT, 20), (LEFT, 20)]);
        if player.peek(ROOM) == 4 {
            break;
        }
    }
    player.hold(0, 30);
    assert_eq!((player.peek(STATE), player.peek(ROOM)), (PLAY, 4), "back at the save room");
    assert_eq!(player.peek(ENERGY), 60);
    assert!(player.has(SQUISH));
}

#[test]
fn every_area_has_music_and_select_stops_it() {
    // A save room in each area, where nothing else makes a sound.
    let mut heard = BTreeSet::new();
    for room in [4, 16, 24] {
        let mut player = Player::new(room, &[]);
        player.hold(0, 60);
        let loudness = |player: &mut Player| -> Vec<u16> {
            player.machine.take_samples();
            player.hold(0, 300);
            let samples = player.machine.take_samples();
            samples.chunks(4800).map(|part| part.iter().map(|sample| sample[0].unsigned_abs()).max().unwrap()).collect()
        };
        let music = loudness(&mut player);
        assert!(music.iter().filter(|part| **part > 500).count() > music.len() / 2, "room {room}: {music:?}");
        heard.insert(music);
        player.play(&[(SELECT, 2), (0, 60)]);
        let quiet = loudness(&mut player);
        assert!(quiet.iter().all(|part| *part == 0), "room {room}: {quiet:?}");
    }
    assert_eq!(heard.len(), 3, "each area has its own");
}

#[test]
fn tanks_add_energy() {
    let flags: Vec<usize> = (FIRST_TANK..FIRST_TANK + 6).collect();
    assert_eq!(Player::new(0, &flags).peek(ENERGY), 180);
}

#[test]
fn the_laboratory_falls_if_the_hero_is_too_slow() {
    let mut player = Player::new(26, &(1..=30).collect::<Vec<_>>());
    player.hold(0, 60 * 60);
    assert_eq!((player.peek(STATE), player.peek(ROOM)), (PLAY, 26));
    let place = (player.word(HERO_X), player.word(HERO_Y));
    player.hold(LEFT, 10);
    assert!(player.word(HERO_X) < place.0);
    player.hold(0, 60 * 30 + 120);
    // It starts again where the escape does.
    assert_eq!((player.word(HERO_X), player.word(HERO_Y)), place);
}

/// Plays the whole game: every upgrade, all three bosses and the escape. The input was found by a
/// program that searches for a way through, so a change to the game's movement needs a new one.
#[test]
fn can_be_finished() {
    let mut machine = Machine::new(game("deepslime"));
    let (mut held, mut now) = (0, 0);
    for line in include_str!("deepslime.input").lines().filter(|line| !line.starts_with(';')) {
        let mut words = line.split_whitespace();
        let frame: u64 = words.next().unwrap().parse().unwrap();
        machine.run_frames(frame - now).unwrap();
        now = frame;
        assert_eq!(words.next(), Some("port1"));
        for change in words {
            let (sign, name) = change.split_at(1);
            let button = match name {
                "up" => UP,
                "down" => DOWN,
                "left" => LEFT,
                "right" => RIGHT,
                "a" => A,
                "b" => B,
                "x" => X,
                _ => panic!("no button {name}"),
            };
            held = if sign == "+" { held | button } else { held & !button };
        }
        machine.set_pad(0, Some(held));
    }
    machine.run_frames(60).unwrap();
    assert_eq!(machine.peek(STATE).unwrap(), ENDING);
    assert_eq!(machine.save()[SAVE_ENDED], 1);
    let flags = &machine.save()[SAVE_FLAGS..];
    assert!((SQUISH..=ACID_BOMBS).all(|flag| flags[flag] != 0), "{:?}", &flags[..32]);

    // Continuing goes back to the start, with everything found and nothing falling down.
    machine.set_pad(0, Some(0));
    machine.run_frames(180).unwrap();
    for buttons in [A, 0, A, 0] {
        machine.set_pad(0, Some(buttons));
        machine.run_frames(30).unwrap();
    }
    let at = |address| machine.peek(address).unwrap();
    assert_eq!((at(STATE), at(ROOM), at(ESCAPE)), (PLAY, 0, 0));
    assert_eq!(at(SAVE + (SAVE_FLAGS + ACID_BOMBS) as u16), 1);
}
