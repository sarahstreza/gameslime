//! Checks `games/survivors.asm`: that a full crowd fits in a frame, that each weapon works, that the
//! rules hold, and that a run can be won. A small player in this file reads the game's memory to
//! decide where to go.

mod common;

use common::game_with_map;
use slime_asm::Map;
use slime_core::Machine;
use std::collections::BTreeSet;

const UP: u16 = 1;
const DOWN: u16 = 2;
const LEFT: u16 = 4;
const RIGHT: u16 = 8;
const A: u16 = 16;
const SELECT: u16 = 2048;

const PLAY: u8 = 1;
const CARDS: u8 = 2;
const END: u8 = 4;
const RESULT: u8 = 5;

const FOES: u16 = 150;
const PICKUPS: u16 = 56;
const GEM: u8 = 1;
const UPGRADES: usize = 10;
const WEAPONS: usize = 5;

/// Every direction, and standing still.
const MOVES: [(u16, i32, i32); 9] = [
    (0, 0, 0),
    (UP, 0, -10),
    (DOWN, 0, 10),
    (LEFT, -10, 0),
    (RIGHT, 10, 0),
    (UP | LEFT, -7, -7),
    (UP | RIGHT, 7, -7),
    (DOWN | LEFT, -7, 7),
    (DOWN | RIGHT, 7, 7),
];

struct Player {
    machine: Machine,
    map: Map,
    /// Every change of the buttons, and the frame it took effect.
    presses: Vec<(u64, u16)>,
    frames: u64,
}

impl Player {
    /// A run that has just started, after waiting on the title for some frames. The wait decides the
    /// random numbers.
    fn new(wait: u64) -> Player {
        let (cart, map) = game_with_map("survivors");
        let mut player = Player { machine: Machine::new(cart), map, presses: vec![(0, 0)], frames: 0 };
        player.hold(0, 10 + wait);
        player.hold(A, 2);
        player.hold(0, 1);
        assert_eq!(player.byte("state"), PLAY);
        player
    }

    fn hold(&mut self, buttons: u16, frames: u64) {
        if self.presses.last().unwrap().1 != buttons {
            self.presses.push((self.frames, buttons));
        }
        self.machine.set_pad(0, Some(buttons));
        self.machine.run_frames(frames).unwrap();
        self.frames += frames;
    }

    /// What was pressed, in the form that `slime run --input` reads.
    fn script(&self) -> String {
        let names = [(UP, "up"), (DOWN, "down"), (LEFT, "left"), (RIGHT, "right"), (A, "a")];
        let mut script = String::new();
        for pair in self.presses.windows(2) {
            let (before, (frame, now)) = (pair[0].1, pair[1]);
            script += &format!("{frame} port1");
            for (button, name) in names.iter().filter(|(button, _)| (before ^ now) & button != 0) {
                script += &format!(" {}{name}", if now & button != 0 { '+' } else { '-' });
            }
            script += "\n";
        }
        script
    }

    fn at(&self, name: &str) -> u16 {
        self.map.variable(name).unwrap_or_else(|| panic!("no variable {name}"))
    }

    fn peek(&self, address: u16) -> u8 {
        self.machine.peek(address).unwrap()
    }

    fn byte(&self, name: &str) -> u8 {
        self.peek(self.at(name))
    }

    fn poke(&mut self, name: &str, bytes: &[u8]) {
        let address = self.at(name);
        (address..).zip(bytes).for_each(|(address, value)| self.machine.poke(address, *value));
    }

    fn word(&self, name: &str) -> u16 {
        let address = self.at(name);
        u16::from_le_bytes([self.peek(address), self.peek(address + 1)])
    }

    /// Pixels from the slime to a place in the meadow, the short way.
    fn seen_from_slime(&self, x: u8, y: u8) -> (i32, i32) {
        let slime = |name| self.peek(self.at(name) + 1);
        (x.wrapping_sub(slime("slime_x")) as i8 as i32, y.wrapping_sub(slime("slime_y")) as i8 as i32)
    }

    /// Kind and place of each foe that is standing.
    fn foes(&self) -> Vec<(u8, i32, i32)> {
        let list = self.at("foes");
        let standing =
            (0..FOES).map(|i| list + i * 16).filter(|foe| self.peek(foe + 6) != 0 && self.peek(foe + 10) == 0);
        standing
            .map(|foe| {
                let (x, y) = self.seen_from_slime(self.peek(foe + 1), self.peek(foe + 3));
                (self.peek(foe + 6), x, y)
            })
            .collect()
    }

    /// Kind and place of everything on the ground.
    fn pickups(&self) -> Vec<(u8, i32, i32)> {
        let list = self.at("pickups");
        let lying = (0..PICKUPS).map(|i| list + i * 8).filter(|pickup| self.peek(pickup + 2) != 0);
        lying
            .map(|pickup| {
                let (x, y) = self.seen_from_slime(self.peek(pickup), self.peek(pickup + 1));
                (self.peek(pickup + 2), x, y)
            })
            .collect()
    }

    /// Where to go now: away from the crowd, and toward gems.
    fn choose_move(&self) -> u16 {
        let foes = self.foes();
        let pickups = self.pickups();
        let score = |&(_, dx, dy): &(u16, i32, i32)| -> i64 {
            let mut score = 0;
            for (reach, weight) in [(1, 3), (2, 2)] {
                let (sx, sy) = (dx * reach, dy * reach);
                for &(kind, x, y) in &foes {
                    let size = if kind >= 10 { 12 } else { 0 };
                    let distance = ((x - sx).pow(2) + (y - sy).pow(2)) as i64;
                    let near = (distance - size * size).max(20);
                    score -= weight * 60_000 / near + if near < 130 { weight * 4000 } else { 0 };
                }
            }
            for &(kind, x, y) in &pickups {
                let distance = (((x - dx).pow(2) + (y - dy).pow(2)) as i64).max(30);
                score += if kind == GEM { 90_000 } else { 300_000 } / distance;
            }
            score
        };
        MOVES.iter().max_by_key(|choice| score(choice)).unwrap().0
    }

    /// Play one decision: moving for some frames, or taking a card. `wanted` lists upgrades, best first.
    fn play(&mut self, wanted: &[u8], frames: u64) {
        match self.byte("state") {
            CARDS => {
                let cards = self.at("cards");
                let rank = |card: u8| wanted.iter().position(|upgrade| *upgrade == card).unwrap_or(wanted.len());
                let best = (0..3).min_by_key(|card| rank(self.peek(cards + card))).unwrap();
                self.hold(0, 20);
                for _ in 0..best {
                    self.hold(DOWN, 2);
                    self.hold(0, 2);
                }
                self.hold(A, 2);
                self.hold(0, 2);
            }
            PLAY => self.hold(self.choose_move(), frames),
            _ => self.hold(0, 4),
        }
    }
}

/// Wins a whole run, which goes through every wave, both kinds of captain and the Hero. Not every
/// choice of upgrades wins, so after a change to the balance this may need another; `balance` has some.
#[test]
fn a_run_can_be_won_without_dropping_frames() {
    let mut player = Player::new(4);
    let late = |player: &Player| player.machine.frame().wrapping_sub(player.word("ticks"));
    let (before, mut busiest) = (late(&player), 0);
    while player.byte("state") != RESULT {
        player.play(&[0, 5, 6, 3, 4, 9, 7, 1, 2, 8], 4);
        busiest = busiest.max(player.byte("crowd"));
    }
    assert_eq!((player.byte("escaped"), player.machine.save()[8]), (1, 1));
    assert!(player.word("seconds") > 600, "the Hero comes after 10 minutes");
    assert_eq!(u16::from_le_bytes([player.machine.save()[4], player.machine.save()[5]]), player.word("seconds"));
    assert_eq!(busiest as u16, FOES, "the meadow was full at some point");
    assert!(late(&player) - before <= 5, "{} frames came late", late(&player) - before);
}

#[test]
fn each_weapon_beats_foes_by_itself() {
    for weapon in 0..WEAPONS {
        for level in [1, 5] {
            let mut player = Player::new(weapon as u64);
            let mut levels = [0; UPGRADES];
            levels[weapon] = level;
            player.poke("levels", &levels);
            player.poke("xp_needed", &[255, 255]); // no cards
            for _ in 0..40 {
                player.poke("health", &[100]);
                player.hold(RIGHT, 15);
                player.hold(LEFT, 15);
            }
            let kills = player.word("kills");
            assert!(kills >= 8, "weapon {weapon} at level {level} beat {kills}");
        }
    }
}

#[test]
fn cards_offer_only_what_the_slime_can_take() {
    // One weapon and one other upgrade are at their last level, and there are four weapons already.
    let levels = [5, 1, 1, 1, 0, 0, 5, 0, 0, 1];
    let mut seen = BTreeSet::new();
    for wait in 0..12 {
        let mut player = Player::new(wait);
        player.poke("levels", &levels);
        player.poke("treasures", &[1]);
        player.hold(0, 2);
        assert_eq!(player.byte("state"), CARDS);
        let cards: Vec<u8> = (0..3).map(|card| player.peek(player.at("cards") + card)).collect();
        assert_eq!(cards.iter().collect::<BTreeSet<_>>().len(), 3, "{cards:?}");
        seen.extend(cards.iter().copied());

        // The second card, whatever it is, goes up by a level.
        player.hold(0, 30);
        player.hold(DOWN, 2);
        player.hold(0, 2);
        player.hold(A, 2);
        assert_eq!(player.byte("state"), PLAY);
        let mut now = levels;
        now[cards[1] as usize] += 1;
        let address = player.at("levels");
        assert_eq!((address..).take(UPGRADES).map(|at| player.peek(at)).collect::<Vec<_>>(), now);
    }
    assert_eq!(seen, BTreeSet::from([1, 2, 3, 5, 7, 8, 9]));
}

#[test]
fn snacks_fill_the_cards_when_nothing_is_left() {
    let mut player = Player::new(0);
    player.poke("levels", &[5, 5, 5, 5, 0, 5, 5, 5, 5, 0]);
    player.poke("health", &[50]);
    player.poke("treasures", &[1]);
    player.hold(0, 32);
    let cards = player.at("cards");
    assert_eq!([0, 1, 2].map(|card| player.peek(cards + card)), [UPGRADES as u8; 3]);
    player.hold(A, 2);
    assert_eq!((player.byte("state"), player.byte("health")), (PLAY, 80));
}

#[test]
fn a_slime_that_stands_still_is_caught_and_can_start_again() {
    let mut player = Player::new(0);
    player.poke("levels", &[0; UPGRADES]);
    while player.byte("state") != END {
        assert_eq!(player.byte("state"), PLAY);
        assert!(player.word("seconds") < 60, "nobody came");
        player.hold(0, 10);
    }
    assert_eq!((player.byte("health"), player.byte("escaped")), (0, 0));
    let seconds = player.word("seconds");
    player.hold(0, 200);
    assert_eq!(player.byte("state"), RESULT);
    assert_eq!(player.machine.save()[4] as u16, seconds);

    // To the title, and into a new run.
    for _ in 0..2 {
        player.hold(A, 2);
        player.hold(0, 30);
    }
    assert_eq!((player.byte("state"), player.byte("health"), player.word("seconds")), (PLAY, 100, 0));
    assert_eq!(player.machine.save()[4] as u16, seconds);
}

/// A finished slime may enjoy itself for a while, but the crowd catches up with it.
#[test]
fn standing_still_stops_working_late_in_a_run() {
    // Spit, droplets, puddle and geyser.
    let (seconds, ..) = stand(&[0, 1, 2, 4], 10, 30);
    assert_eq!(seconds, 30, "at 5:00");
    for wave in [14, 16, 18] {
        let (seconds, health, _) = stand(&[0, 1, 2, 4], wave, 45);
        assert_eq!(health, 0, "at {}:00, {seconds} seconds were not enough", wave / 2);
    }
}

/// However many foes and waves touch the slime at once, it has time to get away.
#[test]
fn a_crowd_takes_seconds_to_win() {
    let mut player = Player::new(0);
    let foes = player.at("foes");
    let place = [player.at("slime_x"), player.at("slime_x") + 1, player.at("slime_y"), player.at("slime_y") + 1];
    let place = place.map(|address| player.peek(address));
    for foe in 0..60 {
        // A paladin with plenty of health, in the slime's own place.
        let record = [&place[..], &[255, 0, 9, 0, 0, 0, 0, 40, 6, 8, 0, 0]].concat();
        (foes + foe * 16..).zip(record).for_each(|(address, value)| player.machine.poke(address, value));
    }
    player.poke("crowd", &[60]);
    player.hold(0, 60);
    let health = player.byte("health");
    assert!((30..=60).contains(&health), "{health} left after a second");
}

#[test]
fn select_stops_the_music() {
    let mut player = Player::new(0);
    let loudest = |player: &mut Player| {
        player.machine.take_samples();
        player.hold(0, 60);
        player.machine.take_samples().iter().map(|sample| sample[0].unsigned_abs()).max().unwrap()
    };
    player.poke("levels", &[0; UPGRADES]); // and with nothing to shoot, nothing else makes a sound
    assert!(loudest(&mut player) > 1000);
    player.hold(SELECT, 2);
    player.hold(0, 30);
    assert_eq!(loudest(&mut player), 0);
}

/// Plays whole runs and prints how they go, to help with balancing.
/// `cargo test --release --test survivors -- --ignored --nocapture`
#[test]
#[ignore = "prints numbers for a person to read"]
fn balance() {
    let builds: [(&str, &[u8]); 5] = [
        ("spit first", &[0, 5, 6, 3, 4, 9, 7, 1, 2, 8]),
        ("close by", &[2, 1, 9, 5, 0, 7, 8, 6, 4, 3]),
        ("wide", &[4, 6, 0, 5, 1, 8, 7, 9, 3, 2]),
        ("spikes", &[3, 6, 5, 0, 1, 7, 9, 8, 4, 2]),
        ("no plan", &[]),
    ];
    std::thread::scope(|scope| {
        for (name, wanted) in builds {
            // Quick hands, and those of someone who looks around four times a second.
            for frames in [4, 15] {
                scope.spawn(move || {
                    let mut player = Player::new(frames);
                    let (mut line, mut minute, mut busiest) = (String::new(), 0, 0);
                    let late = |player: &Player| player.machine.frame().wrapping_sub(player.word("ticks"));
                    let before = late(&player);
                    while player.byte("state") != RESULT {
                        player.play(wanted, frames);
                        busiest = busiest.max(player.byte("crowd"));
                        if player.word("seconds") / 60 > minute {
                            minute = player.word("seconds") / 60;
                            let (level, health) = (player.byte("level"), player.byte("health"));
                            line += &format!(" {level}/{health}/{}", player.byte("crowd"));
                        }
                    }
                    let levels: Vec<u8> = (0..UPGRADES as u16).map(|i| player.peek(player.at("levels") + i)).collect();
                    println!(
                        "{name}, every {frames}: {}s escaped {} level {} kills {} crowd {busiest} late {} {levels:?}\n   level/health/crowd by minute:{line}",
                        player.word("seconds"),
                        player.byte("escaped"),
                        player.byte("level"),
                        player.word("kills"),
                        late(&player).wrapping_sub(before),
                    );
                });
            }
        }
    });
}

/// Prints a run as input for `slime run`. The directory's picture uses the start of it, up to its frame:
/// `cargo test --release --test survivors record -- --ignored --nocapture`
#[test]
#[ignore = "prints input for `slime run`"]
fn record() {
    let mut player = Player::new(4);
    while player.byte("state") != RESULT {
        player.play(&[0, 1, 4, 5, 6, 3, 8, 7, 9, 2], 10);
    }
    println!("; Played by the player in crates/asm/tests/survivors.rs.\n{}", player.script());
}

/// Prints how long a slime with everything at its last level lasts when it stands still, in each
/// wave from the fourth minute on. There are no captains or other events.
/// `cargo test --release --test survivors standing -- --ignored --nocapture`
#[test]
#[ignore = "prints numbers for a person to read"]
fn standing() {
    let weapons: [(&str, &[usize]); 8] = [
        ("droplets", &[1]),
        ("puddle", &[2]),
        ("droplets, puddle", &[1, 2]),
        ("droplets, puddle, spit, geyser", &[1, 2, 0, 4]),
        ("droplets, puddle, spikes, geyser", &[1, 2, 3, 4]),
        ("puddle, spit, spikes, geyser", &[2, 0, 3, 4]),
        ("droplets, spit, spikes, geyser", &[1, 0, 3, 4]),
        ("spit, spikes, geyser", &[0, 3, 4]),
    ];
    std::thread::scope(|scope| {
        for (name, weapons) in weapons {
            let waves: Vec<_> = (8..20).map(|wave| (wave, scope.spawn(move || stand(weapons, wave, 45)))).collect();
            let mut line = format!("{name}: seconds/health/kills");
            for (wave, result) in waves {
                let (seconds, health, kills) = result.join().unwrap();
                line += &format!("  {}:{:02} {seconds}/{health}/{kills}", wave / 2, wave % 2 * 30);
            }
            println!("{line}");
        }
    });
}

/// Stands still in one wave, with some weapons and Power, Haste, Sticky and Big Heart at their last
/// level. Returns the seconds it lasted, the health left, and the kills.
fn stand(weapons: &[usize], wave: u16, most_seconds: u16) -> (u16, u8, u16) {
    let mut player = Player::new(wave as u64);
    let mut levels = [0, 0, 0, 0, 0, 5, 5, 0, 5, 5];
    weapons.iter().for_each(|weapon| levels[*weapon] = 5);
    let line = player.word("wave") + wave * 6;
    let toughness = player.peek(line + 4);
    player.poke("levels", &levels);
    player.poke("health", &[200]);
    player.poke("most_health", &[200]);
    player.poke("xp_needed", &[255, 255]); // no cards
    player.poke("wave", &line.to_le_bytes());
    player.poke("toughness", &[toughness]);
    player.poke("wave_seconds", &[255]);
    while player.byte("state") == PLAY && player.word("seconds") < most_seconds {
        player.hold(0, 10);
    }
    (player.word("seconds"), player.byte("health"), player.word("kills"))
}
