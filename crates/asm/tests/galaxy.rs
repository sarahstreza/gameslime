//! Flies `games/galaxy.asm` with a bot. It presses buttons as a player does, and looks up ships
//! and places by the names of the game's variables, because most of space is off screen.

mod common;

use common::game_with_map;
use slime_asm::Map;
use slime_core::{Cart, Machine};
use std::sync::LazyLock;

const UP: u16 = 1;
const DOWN: u16 = 2;
const LEFT: u16 = 4;
const RIGHT: u16 = 8;
const A: u16 = 16;
const B: u16 = 32;
const X: u16 = 64;
const Y: u16 = 128;
const L: u16 = 256;
const R: u16 = 512;
const START: u16 = 1024;

// The modes and other numbers here are written again by hand, from galaxy.asm and its includes.
const TITLE: u8 = 0;
const FLY: u8 = 1;
const MAP: u8 = 2;
const PAUSE: u8 = 3;
const LANDED: u8 = 4;
const LOST: u8 = 5;

const SHIPS: u16 = 10;
const SHIP_SIZE: u16 = 42;
const SKIMMER: u8 = 4;

/// Links on the map, by the numbers of the systems.
const LINKS: [&[u8]; 16] = [
    &[1, 2, 12, 15],
    &[0, 8, 15],
    &[0, 4, 13],
    &[4, 5, 6],
    &[2, 3, 5],
    &[3, 4],
    &[3, 13],
    &[8, 9, 10],
    &[1, 7, 10],
    &[7, 14],
    &[7, 8],
    &[12, 13],
    &[0, 11],
    &[2, 6, 11],
    &[9, 15],
    &[0, 1, 14],
];

/// The first place in each system, by the numbers of both.
const FIRST_PLACES: [u8; 16] = [0, 2, 4, 6, 11, 9, 8, 12, 14, 15, 17, 18, 20, 21, 22, 23];

static GAME: LazyLock<(Cart, Map)> = LazyLock::new(|| game_with_map("galaxy"));

/// A ship, as the game keeps it. Positions are in pixels and speeds in pixels per frame.
#[derive(Clone, Copy, PartialEq, Debug)]
struct Ship {
    address: u16,
    hull: u8,
    side: u8,
    at: (f64, f64),
    speed: (f64, f64),
    heading: u8,
    shield: u8,
    armor: u8,
    missiles: u8,
    hostile: bool,
    target: u16,
}

struct Player {
    machine: Machine,
}

fn turn_between(from: u8, to: f64) -> f64 {
    (to - f64::from(from) + 128.0).rem_euclid(256.0) - 128.0
}

/// The heading of a step, as the game counts them: 0 is up and 64 is right.
fn heading(x: f64, y: f64) -> f64 {
    x.atan2(-y).to_degrees() * 256.0 / 360.0
}

impl Player {
    /// At the title, with a save or without one.
    fn new(save: Option<&[u8]>) -> Player {
        let mut machine = Machine::new(GAME.0.clone());
        if let Some(save) = save {
            machine.load_save(save);
        }
        let mut player = Player { machine };
        player.wait(10);
        assert_eq!(player.byte("mode"), TITLE);
        player
    }

    /// Landed on Pectin as a new pilot. `wait` decides the game's random numbers.
    fn landed(wait: u32) -> Player {
        let mut player = Player::new(None);
        player.wait(wait);
        player.tap(A);
        player.wait(5);
        assert_eq!(player.byte("mode"), LANDED);
        player
    }

    fn flying(wait: u32) -> Player {
        let mut player = Player::landed(wait);
        player.take_off();
        player
    }

    fn take_off(&mut self) {
        self.tap(A);
        self.wait(2);
        assert_eq!(self.byte("mode"), FLY);
    }

    fn frame(&mut self, held: u16) {
        self.machine.set_pad(0, Some(held));
        if let Err(report) = self.machine.run_frames(1) {
            let place = GAME.1.describe(report.cpu.bank, report.cpu.pc);
            panic!("frame {}: {report}\n{place:?}", self.machine.frame());
        }
    }

    fn hold(&mut self, held: u16, frames: u32) {
        (0..frames).for_each(|_| self.frame(held));
    }

    fn wait(&mut self, frames: u32) {
        self.hold(0, frames);
    }

    fn tap(&mut self, button: u16) {
        self.frame(button);
        self.frame(0);
    }

    fn peek(&self, address: u16) -> u8 {
        self.machine.peek(address).unwrap()
    }

    fn word_at(&self, address: u16) -> u16 {
        u16::from_le_bytes([self.peek(address), self.peek(address + 1)])
    }

    fn address(name: &str) -> u16 {
        GAME.1.variable(name).unwrap_or_else(|| panic!("the game has no variable `{name}`"))
    }

    fn byte(&self, name: &str) -> u8 {
        self.peek(Player::address(name))
    }

    fn pilot(&self, offset: u16) -> u8 {
        self.peek(Player::address("pilot") + offset)
    }

    fn system(&self) -> u8 {
        self.pilot(10)
    }

    fn day(&self) -> u16 {
        self.word_at(Player::address("pilot") + 8)
    }

    fn credits(&self) -> u32 {
        let at = Player::address("pilot") + 4;
        u32::from(self.word_at(at)) + (u32::from(self.word_at(at + 2)) << 16)
    }

    fn ship(&self, number: u16) -> Option<Ship> {
        let address = Player::address("ships") + number * SHIP_SIZE;
        let position = |offset| {
            let bytes = [0, 1, 2].map(|i| self.peek(address + offset + i));
            f64::from(i32::from_le_bytes([0, bytes[0], bytes[1], bytes[2]])) / 65536.0
        };
        let speed = |offset| f64::from(self.word_at(address + offset) as i16) / 4096.0;
        let hull = self.peek(address);
        (hull != 0).then(|| Ship {
            address,
            hull,
            side: self.peek(address + 1),
            at: (position(2), position(5)),
            speed: (speed(8), speed(10)),
            heading: self.peek(address + 12),
            shield: self.peek(address + 14),
            armor: self.peek(address + 15),
            missiles: self.peek(address + 16),
            hostile: self.peek(address + 21) == 1,
            target: self.word_at(address + 22),
        })
    }

    fn me(&self) -> Ship {
        self.ship(0).expect("the player's ship")
    }

    fn others(&self) -> Vec<Ship> {
        (1..SHIPS).filter_map(|number| self.ship(number)).collect()
    }

    /// Where a place in this system is.
    fn place(&self, number: u16) -> (f64, f64) {
        let at = Player::address("here") + number * 4;
        (f64::from(self.word_at(at) as i16), f64::from(self.word_at(at + 2) as i16))
    }

    /// The buttons that turn toward a heading.
    fn toward(&self, to: f64) -> u16 {
        match turn_between(self.me().heading, to) {
            turn if turn > 3.0 => RIGHT,
            turn if turn < -3.0 => LEFT,
            _ => 0,
        }
    }

    /// Fly until the ship passes a point slowly.
    fn fly_to(&mut self, place: (f64, f64)) {
        for _ in 0..4000 {
            let me = self.me();
            let (x, y) = (place.0 - me.at.0, place.1 - me.at.1);
            let speed = me.speed.0.hypot(me.speed.1);
            if x.hypot(y) < 25.0 && speed < 0.9 {
                return;
            }
            let wanted = |gap: f64| (gap / 90.0).clamp(-1.6, 1.6);
            let push = (wanted(x) - me.speed.0, wanted(y) - me.speed.1);
            let to = heading(push.0, push.1);
            let mut held = self.toward(to);
            if push.0.hypot(push.1) > 0.12 && turn_between(me.heading, to).abs() < 16.0 {
                held |= UP;
            }
            self.frame(held);
        }
        panic!("never arrived: {:?} from {place:?}", self.me());
    }

    fn land(&mut self, number: u16) {
        self.fly_to(self.place(number));
        self.tap(Y);
        self.wait(2);
        assert_eq!(self.byte("mode"), LANDED);
    }

    /// Set a course on the map by moving its cursor from system to system.
    fn set_course(&mut self, to: u8) {
        self.tap(L);
        self.wait(2);
        assert_eq!(self.byte("mode"), MAP);
        let mut seen = vec![(self.byte("map_at"), Vec::new())];
        // Try every way to press the arrows until one gets there.
        let start = self.machine.clone();
        let mut next = 0;
        while seen[next].0 != to {
            let (_, presses) = seen[next].clone();
            for button in [UP, DOWN, LEFT, RIGHT] {
                self.machine = start.clone();
                let presses: Vec<u16> = presses.iter().copied().chain([button]).collect();
                presses.iter().for_each(|button| self.tap(*button));
                let at = self.byte("map_at");
                if seen.iter().all(|(system, _)| *system != at) {
                    seen.push((at, presses));
                }
            }
            next += 1;
            assert!(next < seen.len(), "the cursor cannot reach system {to}");
        }
        self.machine = start;
        seen[next].1.iter().for_each(|button| self.tap(*button));
        self.tap(A);
        self.wait(2);
        assert_eq!((self.byte("mode"), self.byte("course"), self.byte("course_to")), (FLY, 2, to));
    }

    /// Fly clear of every place and jump along the course.
    fn jump(&mut self) {
        let (from, day) = (self.system(), self.day());
        for _ in 0..40 {
            self.tap(R);
            if self.byte("warp_state") != 0 {
                self.wait(200);
                assert_ne!(self.system(), from, "the jump never ended");
                assert_eq!(self.day(), day + 1);
                return;
            }
            self.hold(UP, 30);
        }
        panic!("the jump never began: {}", self.message());
    }

    fn message(&self) -> String {
        let at = Player::address("message");
        (at..).map(|at| self.peek(at)).take_while(|c| *c != 0).map(char::from).collect()
    }

    fn late(&self) -> u16 {
        self.word_at(Player::address("late_frames"))
    }
}

/// Jumps between two systems.
fn jumps(from: u8, to: u8) -> u8 {
    let mut reached = vec![from];
    for count in 0.. {
        if reached.contains(&to) {
            return count;
        }
        reached = reached.iter().flat_map(|system| LINKS[usize::from(*system)]).chain(&reached).copied().collect();
        reached.sort();
        reached.dedup();
    }
    unreachable!()
}

#[test]
fn a_ship_drifts_until_it_turns_and_brakes() {
    let mut player = Player::flying(0);
    assert_eq!(player.me().speed, (0.0, 0.0));
    player.hold(UP, 200);
    let me = player.me();
    assert!(me.speed.0.abs() < 0.05 && (-2.1..-1.85).contains(&me.speed.1), "a Droplet's top speed is 2: {me:?}");
    player.wait(100);
    let later = player.me();
    assert_eq!(later.speed, me.speed);
    assert!((later.at.1 - me.at.1 - 100.0 * me.speed.1).abs() < 1.0);
    // Down turns the ship around, and holds there.
    player.hold(DOWN, 60);
    assert!(turn_between(player.me().heading, 128.0).abs() <= 2.0);
    player.hold(UP, 75);
    let me = player.me();
    assert!(me.speed.1.abs() < 0.3, "{me:?}");
    // A quarter turn right, at 4 / 256 of a turn each frame.
    let before = player.me().heading;
    player.hold(RIGHT, 16);
    assert_eq!(player.me().heading, before.wrapping_add(64));
}

#[test]
fn landing_saves_the_pilot_and_continue_returns_there() {
    let mut player = Player::flying(3);
    player.tap(X);
    // Pectin's station is far off, so warp to it. Takeoff has already set the course.
    assert_eq!((player.byte("course"), player.byte("course_to")), (1, 1));
    player.tap(R);
    player.wait(200);
    player.land(1);
    assert_eq!(player.pilot(11), 1, "Curd Station");
    let save = player.machine.save().to_vec();
    assert_eq!(&save[..2], b"GS");

    let mut again = Player::new(Some(&save));
    again.tap(A);
    again.wait(5);
    assert_eq!((again.byte("mode"), again.pilot(11)), (LANDED, 1));
    again.take_off();
    let (me, station) = (again.me(), again.place(1));
    assert!((me.at.0 - station.0).hypot(me.at.1 - station.1) < 3.0);

    // A new pilot replaces the old one only after a second question.
    let mut fresh = Player::new(Some(&save));
    fresh.tap(DOWN);
    fresh.tap(A);
    fresh.tap(B);
    fresh.wait(3);
    assert_eq!((fresh.byte("mode"), fresh.machine.save()[11]), (TITLE, 1));
    fresh.tap(A);
    fresh.tap(A);
    fresh.wait(5);
    assert_eq!((fresh.byte("mode"), fresh.machine.save()[11]), (LANDED, 0));
}

#[test]
fn a_course_leads_across_the_galaxy() {
    // Isinglass is as far from Pectin as its first tank reaches.
    let mut player = Player::flying(0);
    player.set_course(3);
    let distance = jumps(0, 3);
    assert_eq!((distance, player.byte("course_jumps")), (3, 3));
    let mut at = 0;
    for left in (0..distance).rev() {
        player.jump();
        assert!(LINKS[usize::from(at)].contains(&player.system()), "{at} does not link to {}", player.system());
        at = player.system();
        assert_eq!(jumps(at, 3), left);
        let tank = player.pilot(13);
        assert_eq!(tank / 32, 1 + left, "{tank}");
    }
    assert_eq!((player.byte("course"), player.byte("course_to")), (1, 0), "then the way to its first place");
    player.land(0);
    assert_eq!((player.pilot(11), player.pilot(13)), (6, 128), "Terrine fills the tank");
}

#[test]
fn an_empty_tank_slowly_fills_itself() {
    let mut save = pilot_at(0, 0, 1, 4, false);
    save[13] = 0;
    let mut player = Player::new(Some(&save));
    player.tap(A);
    player.wait(3);
    player.take_off();
    player.set_course(1);
    player.hold(UP, 400);
    player.tap(R);
    assert_eq!(player.byte("warp_state"), 0, "there is no fuel to jump with");
    let before = player.pilot(13);
    player.wait(1280);
    assert_eq!(player.pilot(13), before + 10);
}

#[test]
fn every_system_loads_and_both_its_places_can_be_landed_on() {
    for system in 0..16 {
        // Start in the system, as a pilot who landed there.
        let place = FIRST_PLACES[system];
        let mut save = Player::landed(0).machine.save().to_vec();
        (save[10], save[11]) = (system as u8, place);
        let mut player = Player::new(Some(&save));
        player.tap(A);
        player.wait(3);
        let links = Player::address("system") + 10;
        let links: Vec<u8> = (links..links + 5).map(|at| player.peek(at)).filter(|link| *link != 255).collect();
        assert_eq!(links, LINKS[system]);
        player.take_off();
        if player.byte("course") == 1 {
            let other = player.byte("course_to");
            assert_eq!(other, 1);
            // Enemies may keep it from warping, but not from flying there.
            player.tap(R);
            player.wait(150);
            if player.ship(0).is_some_and(|me| !player.others().iter().any(|ship| ship.target == me.address)) {
                player.land(1);
                assert_eq!(player.pilot(11), place + 1);
            }
        }
    }
}

#[test]
fn descriptions_stay_inside_their_margin() {
    // Text starts at column 4. Whatever is left of it is sky, which is the same in every port,
    // and any line that wraps around the edge of the screen would show there.
    let margin = |place: u8| -> Vec<(usize, usize)> {
        let system = (0..16).filter(|system| FIRST_PLACES[*system] <= place).max_by_key(|system| FIRST_PLACES[*system]);
        let mut player = Player::new(Some(&pilot_at(system.unwrap() as u8, place, 1, 4, false)));
        player.tap(A);
        player.wait(5);
        assert_eq!((player.byte("mode"), player.pilot(11)), (LANDED, place));
        let picture = player.machine.picture();
        let white = |(x, y): &(usize, usize)| picture[(y * 128 + x) * 4..][..3].iter().all(|part| *part > 230);
        (48..98).flat_map(|y| (0..4).map(move |x| (x, y))).filter(white).collect()
    };
    let expected = margin(0);
    for place in 1..24 {
        assert_eq!(margin(place), expected, "place {place}");
    }
}

/// Save a pilot who last landed in a system, with some ship.
fn pilot_at(system: u8, place: u8, hull: u8, missiles: u8, once: bool) -> Vec<u8> {
    let mut save = Player::landed(0).machine.save().to_vec();
    (save[3], save[10], save[11], save[12], save[14]) = (once.into(), system, place, hull, missiles);
    save[13] = 64; // every hull holds enough fuel for two jumps
    save
}

/// Fight until so many Skimmers are gone or the player is. Returns how many the player destroyed.
fn fight(player: &mut Player, wins: u16, missiles: bool) -> u16 {
    let kills = |player: &Player| player.word_at(Player::address("pilot") + 16);
    let start = kills(player);
    for count in 0..15_000 {
        let Some(me) = player.ship(0) else { break };
        if kills(player) - start >= wins {
            break;
        }
        let target = player.others().into_iter().find(|ship| ship.address == me.target);
        let mut held = 0;
        match target {
            Some(foe) if foe.hostile => {
                let (x, y) = (foe.at.0 - me.at.0, foe.at.1 - me.at.1);
                let gap = x.hypot(y);
                let time = gap / 3.5;
                let to = heading(x + (foe.speed.0 - me.speed.0) * time, y + (foe.speed.1 - me.speed.1) * time);
                held |= player.toward(to);
                let off = turn_between(me.heading, to).abs();
                if gap > 70.0 && off < 24.0 {
                    held |= UP;
                }
                if gap < 110.0 && off < 12.0 {
                    held |= A;
                }
                if missiles && gap < 200.0 && off < 40.0 {
                    held |= B;
                }
            }
            _ if count % 20 == 0 => held |= X,
            _ => {
                let to = -heading(me.at.0, -me.at.1);
                held |= player.toward(to + 180.0 * 256.0 / 360.0);
            }
        }
        player.frame(held);
    }
    kills(player) - start
}

#[test]
fn a_good_pilot_beats_skimmers_for_their_bounty() {
    // A Cleaver at the Skimmers' own home.
    let mut player = Player::new(Some(&pilot_at(14, 22, 5, 8, false)));
    player.tap(A);
    player.wait(3);
    player.take_off();
    let before = player.credits();
    assert_eq!(fight(&mut player, 2, true), 2);
    let earned = player.credits() - before;
    assert!((160..=800).contains(&earned), "{earned} credits");
    assert!(player.me().missiles < 8);
    assert_eq!(player.late(), 0, "frames took too long");
}

/// Sit among Skimmers until they win.
fn lose(player: &mut Player) {
    player.tap(A);
    player.wait(3);
    player.take_off();
    for _ in 0..20_000 {
        player.frame(0);
        if player.byte("mode") == LOST {
            player.wait(5);
            return;
        }
    }
    panic!("nobody attacked");
}

#[test]
fn a_lost_ship_returns_unless_the_pilot_had_one_life() {
    let save = pilot_at(14, 22, 1, 4, false);
    let mut player = Player::new(Some(&save));
    lose(&mut player);
    assert_eq!(player.machine.save(), save);
    player.tap(A);
    player.wait(5);
    assert_eq!((player.byte("mode"), player.pilot(11)), (LANDED, 22));

    let mut player = Player::new(Some(&pilot_at(14, 22, 1, 4, true)));
    lose(&mut player);
    assert_eq!(player.machine.save()[..20], [0; 20]);
    player.tap(A);
    player.wait(5);
    assert_eq!(player.byte("mode"), TITLE);
}

#[test]
fn shots_pass_through_anyone_who_is_not_a_foe_or_the_target() {
    let mut player = Player::flying(0);
    // Shoot in a circle at everyone near, without choosing a target.
    for _ in 0..1500 {
        player.frame(A | RIGHT);
        for ship in player.others() {
            assert!(ship.side == SKIMMER || !ship.hostile, "{ship:?}");
        }
    }
}

/// Numbers that look random but are the same every time.
fn random(state: &mut u32) -> u32 {
    *state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
    *state >> 16
}

/// Press buttons at random for a long time. Any mistake that stops the machine fails the test.
fn mash(seed: u32) {
    let mut state = seed;
    let system = (seed % 16) as u8;
    let hull = 1 + (seed / 3 % 6) as u8;
    let mut player = Player::new(Some(&pilot_at(system, FIRST_PLACES[usize::from(system)], hull, 16, false)));
    player.tap(A);
    player.wait(3);
    player.take_off();
    let mut late = 0;
    for _ in 0..900 {
        let held = match random(&mut state) % 16 {
            0..=3 => UP,
            4..=5 => UP | A | LEFT,
            6..=7 => UP | A | B | RIGHT,
            8 => X | A,
            9 => Y,
            10 => R,
            11 => L,
            12 => START,
            13 => DOWN | A,
            14 => A,
            _ => (random(&mut state) & 0xFFF) as u16,
        };
        player.hold(held, 1 + random(&mut state) % 24);
        player.frame(0);
        // Loading a system may take longer than a frame. Flying may not.
        if player.byte("mode") == FLY && player.byte("white_flash") == 0 {
            assert_eq!(player.late(), late, "a frame of flight took too long");
        }
        late = player.late();
    }
}

#[test]
fn mashing_buttons_never_stops_the_machine() {
    std::thread::scope(|scope| (0..16).for_each(|seed| drop(scope.spawn(move || mash(seed * 7 + 1)))));
}

#[test]
fn time_stands_still_on_the_pause_screen_and_the_map() {
    let mut player = Player::flying(0);
    player.hold(UP, 40);
    for (button, mode) in [(START, PAUSE), (L, MAP)] {
        let before = (player.me(), player.others());
        player.tap(button);
        player.wait(100);
        assert_eq!(player.byte("mode"), mode);
        let (paused, _) = (player.me(), assert_eq!(player.others(), before.1));
        assert_eq!(paused.at, before.0.at);
        player.tap(B);
        player.wait(3);
        assert_eq!(player.byte("mode"), FLY);
    }
}
