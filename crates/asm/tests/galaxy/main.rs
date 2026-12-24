//! Flies `games/galaxy.asm` with a bot. It presses buttons as a player does, and looks up ships
//! and places by the names of the game's variables, because most of space is off screen.

#[path = "../common/mod.rs"]
mod common;
mod content;
mod jobs;

use common::game_with;
use slime_asm::Map;
use slime_core::machine::Sleep;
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
const MARKET: u8 = 6;
const WORKSHOP: u8 = 7;
const SHIPYARD: u8 = 8;
const BAR: u8 = 9;
const HAIL: u8 = 10;

// Lines of a port's menu.
const BAR_LINE: u8 = 1;
const SERVICE: u8 = 3;

// Where the save has parts, what factions think, jobs, and which jobs have been done.
const PARTS: u16 = 136;
const STANDING: usize = 152;
const JOBS: usize = 158;
const FINISHED: usize = 182;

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

/// The game with this folder's quests.yaml, so that these tests do not depend on what the real one says.
static GAME: LazyLock<(Cart, Map)> =
    LazyLock::new(|| game_with("galaxy", &[("galaxy/quests.yaml", include_bytes!("quests.yaml"))]));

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

    /// Play one frame, and stop when the game has finished its work and waits for the next.
    fn frame(&mut self, held: u16) {
        self.machine.set_pad(0, Some(held));
        let mut result = self.machine.run_frames(1);
        while result.is_ok() && self.machine.cpu.sleep == Sleep::Awake {
            result = self.machine.step();
        }
        if let Err(report) = result {
            let place = GAME.1.describe(report.cpu.bank, report.cpu.pc.into());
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
        GAME.1.variable(name).unwrap_or_else(|| panic!("the game has no variable `{name}`")) as u16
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

    /// Choose a line of the port's menu.
    fn choose(&mut self, line: u8) {
        while self.byte("port_choice") != line {
            self.tap(DOWN);
        }
        self.tap(A);
        self.wait(3);
    }

    /// Visit one of the shops. Their modes are in the order of the menu, but for the dock.
    fn enter(&mut self, shop: u8) {
        self.choose(if shop == MARKET { 2 } else { shop - 3 });
        assert_eq!(self.byte("mode"), shop);
    }

    fn leave(&mut self) {
        self.tap(B);
        self.wait(3);
        assert_eq!(self.byte("mode"), LANDED);
    }

    fn cargo(&self) -> Vec<u8> {
        (20..26).map(|good| self.pilot(good)).collect()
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
    assert!(me.speed.0.abs() < 0.05 && (-1.7..-1.5).contains(&me.speed.1), "a Droplet's top speed is 1.6: {me:?}");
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
}

#[test]
fn a_tap_turns_a_little_and_holding_turns_fast() {
    let mut player = Player::flying(0);
    let mut turned = |held, frames| {
        let before = player.me().heading;
        player.hold(held, frames);
        let turn = player.me().heading.wrapping_sub(before) as i8;
        player.wait(1);
        turn
    };
    // It speeds up every 4 frames, to 4 / 256 of a turn in each.
    assert_eq!(turned(RIGHT, 1), 1);
    assert_eq!(turned(RIGHT, 4), 4);
    assert_eq!(turned(LEFT, 6), -(4 + 2 * 2));
    assert_eq!(turned(RIGHT, 20), 4 + 8 + 12 + 8 * 4);
    // Turning the other way starts slowly again, with no pause between.
    assert_eq!(turned(RIGHT, 8), 12);
    player.hold(RIGHT, 20);
    let before = player.me().heading;
    player.hold(LEFT, 4);
    assert_eq!(before.wrapping_sub(player.me().heading), 4);
}

/// Fire only when the sight has marked a ship. Returns how many shots there were, and how many hit.
fn fire_when_marked(wait: u32) -> (u32, u32) {
    let mut player = Player::new(Some(&pilot_at(14, 22, 5, 0, false)));
    player.wait(wait);
    player.tap(A);
    player.wait(3);
    player.take_off();
    let (shots, aim_ship) = (Player::address("shots"), Player::address("aim_ship"));
    let sight = Player::address("sprites") + 116 * 8;
    let (mut fired, mut hits) = (0, 0);
    let mut flying: Vec<(u16, u8)> = Vec::new();
    for count in 0..6000 {
        let Some(me) = player.ship(0) else { break };
        let aimed = player.word_at(aim_ship);
        let mut held = if count % 20 == 0 && me.target == 0 { X } else { 0 };
        if let Some(foe) = player.others().into_iter().find(|ship| ship.address == me.target) {
            let gap = (foe.at.0 - me.at.0, foe.at.1 - me.at.1);
            held |= player.toward(heading(gap.0, gap.1)) | if gap.0.hypot(gap.1) > 70.0 { UP } else { 0 };
        }
        player.frame(held | if aimed == 0 { 0 } else { A });
        if player.ship(0).is_none() {
            break;
        }
        // Each shot goes the way the line pointed. One that ends with time left has hit something.
        flying.retain(|(shot, life)| {
            let (gone, hit) = (player.peek(*shot) == 0, *life > 1);
            hits += u32::from(gone && hit);
            !gone
        });
        flying.iter_mut().for_each(|(_, life)| *life -= 1);
        for shot in (0..32).map(|shot| shots + shot * 18) {
            let mine = player.peek(shot) != 0 && player.word_at(shot + 14) == me.address;
            if mine && flying.iter().all(|(old, _)| *old != shot) {
                flying.push((shot, player.peek(shot + 13)));
                fired += 1;
            }
        }
        // The mark is on screen exactly when a ship on screen is marked.
        let marked = player.others().into_iter().find(|ship| ship.address == player.word_at(aim_ship));
        let on_screen =
            marked.is_some_and(|ship| [28, 30].iter().all(|offset| player.word_at(ship.address + offset) < 128));
        // Only the middle of the mark is white. The line is gray or red.
        let white = |sprite| player.peek(sprite + 4) != 0 && player.peek(sprite + 5) == 0;
        assert_eq!((0..43).any(|sprite| white(sight + sprite * 8)), on_screen);
    }
    assert_eq!(player.late(), 0, "frames took too long");
    (fired, hits)
}

#[test]
fn shots_at_marked_ships_hit() {
    let fights = std::thread::scope(|scope| {
        let fights: Vec<_> = (0..12).map(|wait| scope.spawn(move || fire_when_marked(wait))).collect();
        fights.into_iter().map(|fight| fight.join().unwrap()).collect::<Vec<_>>()
    });
    let (fired, hits) = fights.iter().fold((0, 0), |sum, fight| (sum.0 + fight.0, sum.1 + fight.1));
    assert!(fired > 200, "{fired} shots");
    assert!(hits * 10 >= fired * 9, "{hits} of {fired} shots hit");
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
    assert_eq!(player.pilot(11), 6, "Terrine");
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
        (68..110).flat_map(|y| (0..4).map(move |x| (x, y))).filter(white).collect()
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
    save[15] = [50, 35, 90, 130, 100, 240][usize::from(hull) - 1]; // whole
    save
}

/// The usual price of each good in a system, in 64ths of these bases. Written again by hand.
const BASES: [u32; 6] = [25, 60, 140, 280, 480, 800];
const PECTIN: [u32; 6] = [40, 72, 78, 66, 70, 60];
const BRINE: [u32; 6] = [74, 40, 54, 70, 62, 72];

/// A pilot at Curd Station, where there are all kinds of shops, with prices as usual.
fn shopper(credits: u32, hull: u8) -> Player {
    let mut save = pilot_at(0, 1, hull, 0, false);
    save[4..8].copy_from_slice(&credits.to_le_bytes());
    save[40..136].fill(0);
    let mut player = Player::new(Some(&save));
    player.tap(A);
    player.wait(5);
    player
}

#[test]
fn a_market_pays_what_it_shows() {
    let mut player = shopper(1000, 1);
    player.enter(MARKET);
    // One ton of each of the first four goods, at 64ths of the base price, rounded down.
    let mut credits = 1000;
    for good in 0..4 {
        player.tap(RIGHT);
        credits -= BASES[good] * PECTIN[good] / 64;
        assert_eq!(player.credits(), credits, "good {good}");
        player.tap(DOWN);
    }
    assert_eq!(player.cargo(), [1, 1, 1, 1, 0, 0]);
    // The next is too dear, and there is none of it to sell.
    player.tap(RIGHT);
    player.tap(LEFT);
    assert_eq!((player.credits(), player.cargo()), (credits, vec![1, 1, 1, 1, 0, 0]));

    // Buying and selling again never gains anything.
    player.tap(UP);
    player.tap(LEFT);
    assert!(player.credits() <= credits + BASES[3] * PECTIN[3] / 64);
    player.tap(DOWN);
    player.tap(DOWN);
    player.tap(DOWN); // around to the first
    player.hold(RIGHT, 120);
    assert_eq!(player.cargo().iter().sum::<u8>(), 10, "a Droplet holds 10 tons");
    player.hold(LEFT, 120);
    assert_eq!(player.cargo(), [0, 1, 1, 0, 0, 0]);
    let worth = [1, 2].map(|good| BASES[good] * PECTIN[good] / 64).iter().sum::<u32>();
    assert!((980..=1000).contains(&(player.credits() + worth)), "{}", player.credits());

    // The hold is saved on the way out.
    player.leave();
    assert_eq!(player.machine.save()[20..26], [0, 1, 1, 0, 0, 0]);
}

#[test]
fn trade_between_neighbors_pays() {
    // Salt from Brine, where the pans are, sells well at Pectin. Gears do too.
    let mut save = pilot_at(1, 2, 1, 4, false);
    save[40..136].fill(0);
    let mut player = Player::new(Some(&save));
    player.tap(A);
    player.wait(5);
    player.enter(MARKET);
    player.tap(DOWN);
    player.tap(DOWN);
    player.hold(RIGHT, 120);
    let gears = player.cargo()[2];
    assert_eq!(u32::from(gears), 1000 / (BASES[2] * BRINE[2] / 64), "as many as 1,000 credits buy");
    player.leave();
    player.choose(0);
    player.set_course(0);
    player.jump();
    player.land(0);
    player.enter(MARKET);
    player.tap(DOWN);
    player.tap(DOWN);
    player.hold(LEFT, 120);
    assert_eq!(player.cargo(), [0; 6]);
    let credits = player.credits();
    assert!((1200..1700).contains(&credits), "{credits} credits");
    assert_ne!(player.machine.save()[40..], save[40..136], "a day has moved the prices");
}

#[test]
fn prices_wander_but_stay_near_usual() {
    let mut save = pilot_at(0, 0, 6, 4, false);
    save[40..136].fill(0);
    let mut news = 0;
    for day in 1..60 {
        let mut player = Player::new(Some(&save));
        player.wait(day % 7); // for other random numbers
        player.tap(A);
        player.wait(5);
        player.take_off();
        let from = player.system();
        player.set_course(1 - from);
        player.jump();
        let markets: Vec<i32> = (40..136).map(|i| i32::from(player.pilot(i) as i8)).collect();
        if player.pilot(35) == 6 {
            news += 1;
            let market = usize::from(player.pilot(36)) * 6 + usize::from(player.pilot(37));
            assert_eq!(markets[market], if player.pilot(38) == 1 { 110 } else { -110 });
        }
        // News moves a few prices far. The rest stay within a third.
        let far = markets.iter().filter(|market| market.abs() > 80).count();
        assert!(far <= 6, "day {day}: {markets:?}");
        assert!(markets.iter().any(|market| *market > 5) && markets.iter().any(|market| *market < -5));
        // Go on from here with a full tank.
        save[..136].copy_from_slice(&(0..136).map(|i| player.pilot(i)).collect::<Vec<u8>>());
        (save[11], save[13]) = (FIRST_PLACES[usize::from(1 - from)], 160);
    }
    assert!((8..40).contains(&news), "{news} of 59 days had news");
}

#[test]
fn parts_change_the_ship_and_sell_for_half() {
    let mut player = shopper(10_000, 1);
    player.enter(WORKSHOP);
    // Gyro, cargo pod, missile rack and scanner are for sale here. The first line is not.
    player.tap(RIGHT);
    assert_eq!(player.credits(), 10_000);
    (0..4).for_each(|_| player.tap(DOWN));
    player.tap(RIGHT);
    player.tap(RIGHT); // a second gyro does not fit
    assert_eq!(player.credits(), 7_500);
    player.tap(DOWN);
    player.tap(RIGHT);
    player.tap(RIGHT);
    player.tap(RIGHT);
    assert_eq!(player.credits(), 3_000);
    // That fills the 12 units of space.
    player.tap(RIGHT);
    assert_eq!((player.credits(), player.pilot(PARTS + 5)), (3_000, 3));
    player.leave();

    player.enter(MARKET);
    player.hold(RIGHT, 200);
    assert_eq!(player.cargo()[0], 34, "10 tons and three pods of 8");
    player.leave();
    player.enter(WORKSHOP);
    (0..5).for_each(|_| player.tap(DOWN));
    let credits = player.credits();
    player.tap(LEFT);
    assert_eq!(player.credits(), credits, "there is cargo in the pod");
    player.tap(UP);
    player.tap(LEFT);
    assert_eq!(player.credits(), credits + 1_250);
    player.tap(RIGHT); // and buy the gyro back
    let credits = player.credits();
    assert!(credits < 3_000, "not enough for it: {credits}");
    player.leave();
    player.choose(0);
    let before = player.me().heading;
    player.hold(RIGHT, 24);
    // The gyro is still there. Without it this would be 72.
    assert_eq!(player.me().heading.wrapping_sub(before), 4 * (1 + 2 + 3 + 4 + 5 + 5));
}

#[test]
fn a_ship_trades_in_with_its_parts() {
    let mut player = shopper(20_000, 1);
    player.enter(WORKSHOP);
    (0..5).for_each(|_| player.tap(DOWN));
    player.tap(RIGHT); // a cargo pod
    assert_eq!(player.credits(), 18_500);
    player.leave();
    player.enter(SHIPYARD);
    // Droplet, Dart and Dumpling, in a circle.
    player.tap(LEFT);
    player.tap(A);
    player.tap(B); // not sure after all
    assert_eq!((player.byte("mode"), player.pilot(12)), (SHIPYARD, 1));
    player.tap(A);
    player.tap(A);
    // 18,500, and 3,000 for the Droplet, and 750 for the pod, less 14,000 for the Dumpling.
    assert_eq!((player.pilot(12), player.credits()), (3, 8_250));
    assert_eq!((player.pilot(15), player.pilot(13), player.pilot(14), player.pilot(PARTS + 5)), (90, 128, 4, 0));
    player.leave();
    // Fill it with more than a Dart can hold.
    player.enter(MARKET);
    player.hold(RIGHT, 60);
    player.leave();
    player.enter(SHIPYARD);
    player.tap(RIGHT);
    player.tap(A);
    player.tap(A);
    assert_eq!(player.pilot(12), 3);
    player.leave();
    player.choose(0);
    let me = player.me();
    assert_eq!((me.hull, me.shield, me.armor, me.missiles), (3, 70, 90, 4));
}

#[test]
fn a_ship_worth_more_pays_the_difference() {
    // A Tureen for a Droplet: 187,500 for one, less 4,000 for the other.
    let mut player = shopper(100, 6);
    player.enter(SHIPYARD);
    player.tap(A);
    player.tap(A);
    assert_eq!((player.pilot(12), player.credits()), (1, 183_600));
}

#[test]
fn the_dock_does_what_the_pilot_can_pay_for() {
    // 64 of 128 fuel, 10 of 50 armor and none of 4 missiles.
    for (credits, left, fuel, armor, missiles) in
        [(1000, 1000 - 64 - 120 - 120, 128, 50, 4), (100, 0, 128, 22, 0), (0, 0, 64, 10, 0)]
    {
        let mut save = shopper(credits, 1).machine.save().to_vec();
        save[4..8].copy_from_slice(&credits.to_le_bytes());
        save[15] = 10;
        let mut player = Player::new(Some(&save));
        player.tap(A);
        player.wait(5);
        player.choose(SERVICE);
        assert_eq!((player.credits(), player.pilot(13)), (left, fuel));
        // What is left over after armor does not reach a missile.
        assert_eq!((player.pilot(15), player.pilot(14)), (armor, missiles));
    }
}

#[test]
fn a_pilot_from_before_there_was_trade_carries_on() {
    let mut save = vec![0xFF; 8192]; // whatever followed the old save
    save[..20].copy_from_slice(&[b'G', b'S', 1, 0, 0x39, 5, 0, 0, 7, 0, 5, 10, 1, 100, 2, 0, 3, 0, 0x21, 0]);
    let mut player = Player::new(Some(&save));
    player.tap(A);
    player.wait(5);
    assert_eq!((player.byte("mode"), player.pilot(11), player.credits(), player.day()), (LANDED, 10, 1337, 7));
    assert_eq!((player.pilot(15), player.cargo()), (50, vec![0; 6]));
    player.take_off();
    assert_eq!((player.me().armor, player.me().missiles), (50, 2));
}

#[test]
fn a_wreck_leaves_a_jar_to_pick_up() {
    let mut player = Player::new(Some(&pilot_at(14, 22, 5, 8, false)));
    player.tap(A);
    player.wait(3);
    player.take_off();
    for _ in 0..6 {
        fight(&mut player, 1, true);
        let jars = Player::address("jars");
        for _ in 0..600 {
            // Fly to the nearest jar, whoever is shooting.
            let jar = (0..4).map(|jar| jars + jar * 14).find(|jar| player.peek(*jar) != 0);
            let (Some(jar), Some(me)) = (jar, player.ship(0)) else { break };
            let at = |offset| f64::from(player.word_at(jar + offset) as i16);
            let (x, y) = (at(3) - me.at.0, at(6) - me.at.1);
            let (good, tons) = (player.peek(jar) - 1, player.peek(jar + 1));
            let push = ((x / 60.0).clamp(-1.8, 1.8) - me.speed.0, (y / 60.0).clamp(-1.8, 1.8) - me.speed.1);
            let to = heading(push.0, push.1);
            let thrust = if turn_between(me.heading, to).abs() < 20.0 { UP } else { 0 };
            player.frame(player.toward(to) | thrust);
            let cargo = player.cargo();
            if cargo.iter().any(|held| *held > 0) {
                assert_eq!(cargo[usize::from(good)], tons.min(20));
                assert!(player.message().starts_with(&format!("Found {tons} t of ")), "{}", player.message());
                return;
            }
        }
    }
    panic!("never picked up a jar");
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
    // Only the systems they have seen may differ, as taking off counts this one.
    let kept = |save: &[u8]| [&save[..18], &save[20..136]].concat();
    assert_eq!(kept(player.machine.save()), kept(&save));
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
    let place = FIRST_PLACES[usize::from(system)];
    let mut save = pilot_at(system, place, hull, 16, false);
    jobs::busy(&mut save, seed, place);
    let mut player = Player::new(Some(&save));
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

/// Press buttons at random in ports with every kind of shop, with credits to spend.
#[test]
fn mashing_buttons_in_shops_never_stops_the_machine() {
    let mash = |seed: u32| {
        let mut state = seed;
        let (system, place) = [(0, 1), (1, 3), (5, 10), (11, 19)][seed as usize % 4];
        let mut save = pilot_at(system, place, 1 + (seed % 6) as u8, 2, false);
        save[4..8].copy_from_slice(&(3_000_u32 << (2 * (seed % 5))).to_le_bytes());
        let mut player = Player::new(Some(&save));
        player.tap(A);
        player.wait(5);
        for _ in 0..700 {
            let held = [UP, DOWN, DOWN, LEFT, RIGHT, RIGHT, A, A, B, X, START][random(&mut state) as usize % 11];
            player.hold(held, if random(&mut state).is_multiple_of(8) { 60 } else { 1 });
            player.wait(2);
            if player.byte("mode") == FLY {
                player = Player::new(Some(player.machine.save()));
                player.tap(A);
                player.wait(5);
            }
            let hold: u32 = player.cargo().iter().map(|tons| u32::from(*tons)).sum();
            assert!(hold <= 154, "{hold} tons");
            assert!(player.credits() < 3_000_000, "{} credits", player.credits());
        }
    };
    std::thread::scope(|scope| (0..12).for_each(|seed| drop(scope.spawn(move || mash(seed)))));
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
