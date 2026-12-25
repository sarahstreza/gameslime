//! Checks `games/2/soccer.asm`: that it keeps 60 frames per second with everybody in the picture, that the
//! rules hold, and that its menus lead where they say.

use slime_asm::{Map, assemble};
use slime_core2::input::Pad;
use slime_core2::{Cart, Machine};

const UP: u16 = 1;
const DOWN: u16 = 2;
const LEFT: u16 = 4;
const RIGHT: u16 = 8;
const A: u16 = 16;
const B: u16 = 32;
const X: u16 = 64;
const START: u16 = 1024;
const R2: u16 = 8192;

// The phases and the ways to start again, as in `match.asm`.
const PLAY: u16 = 0;
const READY: u16 = 2;
const GOAL: u16 = 3;
const REPLAY: u16 = 4;
const INTRO: u16 = 5;
const HALF: u16 = 6;
const KICK_OFF: u16 = 0;
const THROW_IN: u16 = 1;
const CORNER: u16 = 2;
const GOAL_KICK: u16 = 3;
const PENALTY: u16 = 5;

// Parts of the records of people and teams.
const PERSON_SIZE: u32 = 128;
const P_SQUAD: u32 = 42;
const P_CARDS: u32 = 90;
const PEOPLE: u32 = 25;
const T_SIZE: u32 = 128;
const T_CLUB: u32 = 0;
const T_WAY: u32 = 16;
const T_FORMATION: u32 = 24;
const T_SCORE: u32 = 28;
const T_SHOTS: u32 = 30;
const T_SUBS: u32 = 58;

struct Game {
    machine: Machine,
    map: Map,
    frames: u64,
    loudest: u16,
    /// Whether the last frame drew a page.
    turned: bool,
}

impl Game {
    /// Turn the console on.
    fn new() -> Game {
        let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../../games/2/soccer.asm");
        let output = assemble(path, &|path: &str| std::fs::read(path).map_err(|error| error.to_string()))
            .unwrap_or_else(|errors| {
                panic!("{}", errors.iter().map(ToString::to_string).collect::<Vec<_>>().join("\n"))
            });
        let machine = Machine::new(Cart::load(output.rom).unwrap());
        Game { machine, map: output.map, frames: 0, loudest: 0, turned: true }
    }

    /// Through the menus into a match. `seed` changes how long that takes, and so the random numbers.
    fn playing(seed: u64, with_pad: bool) -> Game {
        let mut game = Game::new();
        game.hold(0, 20);
        game.enter_match(seed, with_pad);
        game
    }

    fn enter_match(&mut self, seed: u64, with_pad: bool) {
        let game = self;
        game.hold(0, seed);
        game.press(A);
        assert_eq!(game.stage(), "choose_clubs");
        if !with_pad {
            // From the club up around to who plays, and there from YOU to SECOND PAD to COMPUTER.
            game.press(DOWN);
            game.press(RIGHT);
            game.press(RIGHT);
        }
        game.press(A);
        game.press(A);
        game.press(A);
        assert_eq!(game.stage(), "playing");
        assert_eq!(game.get("phase"), INTRO);
        game.hold(0, 30);
        game.press(START);
        assert_eq!((game.get("phase"), game.get("restart_kind")), (READY, KICK_OFF));
    }

    /// Hold buttons for some frames. Each of those has to be ready in time.
    fn hold(&mut self, held: u16, frames: u64) {
        self.machine.set_pad(0, Some(Pad { held, left: [0, 0], right: [0, 0] }));
        for _ in 0..frames {
            let (lost, pages) = (self.get("frames_lost"), self.get("pages_turned"));
            self.machine.run_frames(1).unwrap_or_else(|report| panic!("frame {}: {report}", self.frames));
            self.frames += 1;
            let sound = self.machine.take_samples();
            self.loudest = self.loudest.max(sound.iter().flatten().map(|sample| sample.unsigned_abs()).max().unwrap());
            assert_eq!(self.get("scene_skipped"), 0, "the picture of frame {} is not ready in time", self.frames);
            // The CPU may only need two for drawing a page.
            let lost = self.get("frames_lost") - lost;
            assert!(lost <= u16::from(self.turned), "the CPU did not finish frame {}", self.frames);
            self.turned = self.get("pages_turned") != pages;
        }
    }

    fn press(&mut self, button: u16) {
        self.hold(button, 2);
        self.hold(0, 4);
    }

    /// Wait for a phase of the match.
    fn until(&mut self, phase: u16, longest: u64) {
        for _ in 0..longest {
            if self.get("phase") == phase {
                return;
            }
            self.hold(0, 1);
        }
        panic!("phase {phase} did not come in {longest} frames; it is {}", self.get("phase"));
    }

    fn word(&self, address: u32) -> u16 {
        u16::from_le_bytes([0, 1].map(|i| self.machine.peek(address + i).unwrap()))
    }

    fn long(&self, address: u32) -> u32 {
        u32::from(self.word(address)) | u32::from(self.word(address + 2)) << 16
    }

    fn number(&self, address: u32) -> f32 {
        f32::from_bits(self.long(address))
    }

    fn at(&self, name: &str) -> u32 {
        self.map.variable(name).unwrap_or_else(|| panic!("there is no variable {name}"))
    }

    fn label(&self, name: &str) -> u32 {
        self.map.labels.iter().find(|(_, _, label)| label == name).unwrap_or_else(|| panic!("no {name}")).1
    }

    fn get(&self, name: &str) -> u16 {
        self.word(self.at(name))
    }

    fn poke(&mut self, address: u32, bytes: &[u8]) {
        (address..).zip(bytes).for_each(|(address, byte)| self.machine.poke(address, *byte));
    }

    fn set(&mut self, name: &str, value: u16) {
        self.poke(self.at(name), &value.to_le_bytes());
    }

    fn set_number(&mut self, address: u32, value: f32) {
        self.poke(address, &value.to_le_bytes());
    }

    fn stage(&self) -> &str {
        let stage = self.long(self.at("stage"));
        self.map.labels.iter().find(|(_, at, _)| *at == stage).map_or("", |(_, _, name)| name)
    }

    fn team(&self, side: u32, field: u32) -> u16 {
        self.word(self.at("teams") + side * T_SIZE + field)
    }

    fn person(&self, number: u32) -> u32 {
        self.at("people") + number * PERSON_SIZE
    }

    /// Where a person is, along the pitch and across.
    fn place(&self, number: u32) -> [f32; 2] {
        [0, 8].map(|at| self.number(self.person(number) + at))
    }

    /// Which way along the pitch each side plays.
    fn ways(&self) -> [f32; 2] {
        [0, 1].map(|side| self.number(self.at("teams") + side * T_SIZE + T_WAY))
    }

    /// Kick the ball from somewhere, with nobody near it. It was last played by `side`.
    fn free_ball(&mut self, place: [f32; 3], speed: [f32; 3], side: u16) {
        for (name, value) in ["ball_x", "ball_y", "ball_z"].into_iter().zip(place) {
            self.set_number(self.at(name), value);
        }
        for (name, value) in ["ball_speed_x", "ball_speed_y", "ball_speed_z"].into_iter().zip(speed) {
            self.set_number(self.at(name), value);
        }
        self.set("ball_owner", 0xFFFF);
        self.set("ball_to", 0xFFFF);
        self.set("ball_held", 0);
        self.set("side_with_ball", side);
        self.set("ball_last", side * 11 + 10);
        for number in 0..22 {
            let x = if number % 2 == 0 { -20.0 } else { 20.0 };
            self.set_number(self.person(number), x);
            self.set_number(self.person(number) + 8, -30.0 + number as f32);
        }
    }
}

/// Two computers play a half of two minutes, and begin the next. Gives their goals.
fn play_a_half(seed: u64) -> u16 {
    let mut game = Game::new();
    game.hold(0, 20);
    game.set("set_minutes", 0);
    game.enter_match(seed, false);
    while game.get("phase") != HALF {
        assert!(game.frames < 13_000, "the half does not end");
        game.hold(0, 1);
        if game.get("phase") == PLAY && game.frames.is_multiple_of(50) {
            for number in 0..22 {
                let [x, z] = game.place(number);
                assert!(x.abs() < 60.0 && z.abs() < 42.0, "person {number} is at {x}, {z}");
            }
        }
    }
    let shots = game.team(0, T_SHOTS) + game.team(1, T_SHOTS);
    assert!((1..40).contains(&shots), "{shots} shots in a half");
    assert_eq!(game.ways(), [1.0, -1.0]);
    game.hold(0, 100);
    game.press(A);
    assert_eq!((game.get("phase"), game.get("match_half")), (READY, 1));
    assert_eq!(game.ways(), [-1.0, 1.0], "the sides did not change ends");
    assert!(game.loudest > 2_000, "the crowd is silent");
    game.team(0, T_SCORE) + game.team(1, T_SCORE)
}

// Two tests, so that they can run at the same time.
#[test]
fn a_match_between_two_computers_keeps_the_rules_and_the_time() {
    assert!(play_a_half(0) < 8);
}

#[test]
fn another_match_does_so_too() {
    assert!(play_a_half(7) < 8);
}

#[test]
fn everybody_in_the_picture_is_still_in_time() {
    for (camera, frames) in [(0, 150), (1, 150), (3, 150)] {
        let mut game = Game::playing(3, false);
        game.set("set_camera", camera);
        let mut plainest = 2;
        for frame in 0..frames {
            // All of them in a crowd around the ball, wherever that goes.
            let [x, z] = ["ball_x", "ball_z"].map(|name| game.number(game.at(name)));
            for number in 0..PEOPLE {
                let (row, column) = (number / 5, number % 5);
                let person = game.person(number);
                game.set_number(person, x.clamp(-45.0, 45.0) + 1.6 * (column as f32 - 2.0));
                game.set_number(person + 8, z.clamp(-28.0, 28.0) + 1.6 * (row as f32 - 2.0) + 1.0);
            }
            game.hold(0, 1);
            if frame > 5 {
                plainest = plainest.min(game.get("finest"));
            }
            assert!(game.get("scene_longest") <= 290, "camera {camera}: {} lines", game.get("scene_longest"));
        }
        assert!(plainest < 2 || camera != 1, "nobody needed a plainer model");
    }
}

#[test]
fn a_goal_counts_and_the_others_kick_off() {
    let mut game = Game::playing(1, false);
    let club = game.team(0, T_CLUB);
    game.press(A);
    game.until(PLAY, 300);
    game.hold(0, 5);
    game.set("shooter", 10);
    game.free_ball([40.0, 1.0, 2.0], [28.0, 2.0, 0.0], 0);
    game.set("may_score", 1);
    // The keeper is among those who were moved away.
    game.until(GOAL, 60);
    assert_eq!([0, 1].map(|side| game.team(side, T_SCORE)), [1, 0]);
    assert_eq!(game.get("goal_count"), 1);
    game.until(REPLAY, 400);
    game.hold(0, 60);
    game.press(A);
    game.until(READY, 60);
    assert_eq!((game.get("restart_kind"), game.get("restart_side")), (KICK_OFF, 1));
    // Everybody but the one who kicks is in their own half.
    for number in 0..22 {
        let [x, _] = game.place(number);
        let way = if number < 11 { 1.0 } else { -1.0 };
        assert!(x * way < 1.0, "person {number} is at {x}");
    }
    assert_eq!(game.team(0, T_CLUB), club);
}

#[test]
fn the_ball_goes_out_and_comes_back_in() {
    // Where it goes, who had it, and what follows for whom. The first team plays to the right.
    for (place, speed, side, kind, who) in [
        ([5.0, 0.2, 30.0], [0.0, 0.0, 14.0], 0, THROW_IN, 1),
        ([5.0, 0.2, -30.0], [0.0, 0.0, -14.0], 1, THROW_IN, 0),
        ([46.0, 0.2, 20.0], [16.0, 0.0, 0.0], 0, GOAL_KICK, 1),
        ([46.0, 0.2, 20.0], [16.0, 0.0, 0.0], 1, CORNER, 0),
        ([-46.0, 0.2, -20.0], [-16.0, 0.0, 0.0], 0, CORNER, 1),
        ([-46.0, 0.2, -20.0], [-16.0, 0.0, 0.0], 1, GOAL_KICK, 0),
    ] {
        let mut game = Game::playing(2, false);
        game.until(PLAY, 300);
        game.hold(0, 5);
        game.free_ball(place, speed, side);
        game.until(1, 90);
        assert_eq!((game.get("restart_kind"), game.get("restart_side")), (kind, who), "from {place:?}");
        game.until(READY, 200);
        game.until(PLAY, 600);
    }
}

#[test]
fn a_penalty_leaves_the_taker_alone_with_the_keeper() {
    let mut game = Game::playing(2, false);
    game.until(PLAY, 300);
    game.hold(0, 5);
    game.free_ball([46.0, 0.2, 20.0], [16.0, 0.0, 0.0], 1);
    game.until(1, 90);
    // It would be a corner.
    game.set("restart_kind", PENALTY);
    game.set_number(game.at("restart_x"), 41.5);
    game.set_number(game.at("restart_z"), 0.0);
    game.until(READY, 200);
    game.hold(0, 2);
    let taker = u32::from(game.get("restart_taker"));
    assert!((1..11).contains(&taker));
    for number in 1..22 {
        let [x, z] = game.place(number);
        let far = (x - 41.5).hypot(z);
        match number {
            11 => assert!((x - 52.2).abs() < 0.5 && z.abs() < 0.5, "the keeper is at {x}, {z}"),
            _ if number == taker => assert!(far < 2.0, "the taker is {far} m away"),
            _ => assert!(far > 9.0 && (25.0..36.0).contains(&x), "person {number} is at {x}, {z}"),
        }
    }
}

const NOBODY: u16 = 0xFFFF;
const P_SPEED_X: u32 = 12;
const P_ACTION: u32 = 34;
const P_STRENGTH: u32 = 86;
const T_CONTROL: u32 = 56;
const ACT_RUN: u16 = 0;
const ACT_HOLD: u16 = 15;
const ACT_READY: u16 = 23;

impl Game {
    /// A match in which only some people are left on the pitch.
    fn alone(seed: u64, left: &[u32]) -> Game {
        let mut game = Game::playing(seed, true);
        game.press(B);
        game.until(PLAY, 100);
        for number in (0..22).filter(|number| !left.contains(number)) {
            game.poke(game.person(number) + P_CARDS, &2u16.to_le_bytes());
        }
        game
    }

    fn put(&mut self, number: u32, x: f32, z: f32) {
        for (at, value) in [(0, x), (8, z), (P_SPEED_X, 0.0), (P_SPEED_X + 8, 0.0)] {
            self.set_number(self.person(number) + at, value);
        }
    }

    /// Let a ball fly without moving anybody.
    fn kick(&mut self, place: [f32; 3], speed: [f32; 3], by: u16) {
        for (from, values) in [("ball_x", place), ("ball_speed_x", speed)] {
            for (at, value) in values.into_iter().enumerate() {
                self.set_number(self.at(from) + at as u32 * 4, value);
            }
        }
        for (name, value) in
            [("ball_owner", NOBODY), ("ball_to", NOBODY), ("ball_held", 0), ("ball_free", 0), ("touch_time", 0)]
        {
            self.set(name, value);
        }
        for name in ["ball_last", "ball_player", "shooter"] {
            self.set(name, by);
        }
        self.set("side_with_ball", by / 11);
        self.set_number(self.at("ball_curl"), 0.0);
    }
}

#[test]
fn a_keeper_reaches_shots_on_both_sides_and_chips() {
    let mut game = Game::alone(3, &[11]);
    let [way, _] = game.ways();
    game.poke(game.person(11) + P_STRENGTH, &75u16.to_le_bytes());
    let mut before = vec![0; game.machine.state_size()];
    game.machine.save_state(&mut before).unwrap();
    // Two shots of 24 meters per second from 20 meters, and a chip from 28 that comes down behind a keeper who
    // stands far out.
    let saved = [(-2.6, 20.0, 24.0, 4.6, 3.5), (2.6, 20.0, 24.0, 4.6, 3.5), (1.0, 28.0, 18.0, 9.3, 9.0)].map(
        |(z, far, along, up, out)| {
            let saves = |frames: u64| {
                game.machine.load_state(&before).unwrap();
                game.hold(0, frames); // so that luck differs
                game.put(11, way * (52.5 - out), 0.0);
                game.kick([way * (52.5 - far), 0.11, 0.0], [way * along, up, z * along / far], 10);
                for _ in 0..200 {
                    if game.get("ball_last") == 11 || game.get("phase") != PLAY {
                        break;
                    }
                    game.hold(0, 1);
                }
                game.get("phase") == PLAY && game.get("ball_last") == 11
            };
            (1..=8).map(saves).filter(|saved| *saved).count()
        },
    );
    assert!(saved[0] >= 5 && saved[1] >= 5, "too few on one side: {saved:?} of 8");
    assert_eq!(saved[2], 8, "a chip goes over the keeper");
}

#[test]
fn a_shot_off_the_keeper_is_no_own_goal() {
    for (player, own) in [(10, 0), (11, 1)] {
        let mut game = Game::alone(5, &[11]);
        let [way, _] = game.ways();
        game.put(11, way * 40.0, 20.0);
        game.kick([way * 50.0, 0.3, 1.0], [way * 15.0, 0.0, 0.0], player);
        // The keeper was the last to touch it.
        game.set("ball_last", 11);
        game.until(GOAL, 60);
        assert_eq!((game.get("own_goal"), game.get("scorer")), (own, player));
        assert_eq!(game.team(0, T_SCORE), 1);
    }
}

#[test]
fn a_keeper_with_the_ball_never_waits_forever() {
    let mut game = Game::alone(7, &[0, 5, 11, 16]);
    let [way, _] = game.ways();
    game.put(5, 0.0, 10.0);
    game.put(16, 0.0, -10.0);
    let mut before = vec![0; game.machine.state_size()];
    game.machine.save_state(&mut before).unwrap();
    let mut give = |keeper: u32, action: u16, held: u16| {
        game.machine.load_state(&before).unwrap();
        let end = if keeper == 0 { -way } else { way };
        game.put(keeper, end * 48.0, 0.0);
        game.kick([end * 47.5, 0.11, 0.0], [0.0; 3], keeper as u16);
        game.set("ball_owner", keeper as u16);
        game.set("ball_held", held);
        game.poke(game.person(keeper) + P_ACTION, &action.to_le_bytes());
        game.hold(0, 30);
        assert_eq!(game.get("ball_owner"), keeper as u16);
        // The pad passes. The console does by itself.
        if keeper == 0 {
            game.press(B);
        }
        for _ in 0..400 {
            if game.get("ball_owner") != keeper as u16 {
                return;
            }
            game.hold(0, 1);
        }
        panic!("keeper {keeper} waits in action {action}, with the ball held: {held}");
    };
    for keeper in [0, 11] {
        for action in [ACT_RUN, ACT_READY, ACT_HOLD] {
            give(keeper, action, 0);
            give(keeper, action, 1);
        }
    }
}

#[test]
fn the_pad_runs_with_a_keeper_who_has_the_ball_at_their_feet() {
    let mut game = Game::alone(7, &[0, 5, 11]);
    let [way, _] = game.ways();
    game.put(0, way * -48.0, 0.0);
    game.kick([way * -47.5, 0.11, 0.0], [0.0; 3], 0);
    game.set("ball_owner", 0);
    game.hold(if way > 0.0 { RIGHT } else { LEFT }, 60);
    assert_eq!(game.team(0, T_CONTROL), 0, "the pad has the keeper");
    assert!((game.place(0)[0] + way * 48.0) * way > 2.0, "the keeper does not run");
}

#[test]
fn a_pass_is_met_wherever_the_stick_points() {
    for stick in [LEFT, RIGHT, UP, DOWN] {
        let mut game = Game::alone(6, &[0, 6, 9, 11]);
        game.put(6, -9.0, 0.0);
        game.put(9, 9.0, 4.0);
        game.kick([-8.0, 0.11, 0.0], [14.0, 0.0, 3.0], 6);
        game.set("ball_to", 9);
        for _ in 0..150 {
            if game.get("ball_owner") != NOBODY {
                break;
            }
            game.hold(stick, 1);
        }
        assert_eq!(game.get("ball_owner"), 9, "with the stick at {stick}");
    }
}

#[test]
fn the_camera_goes_evenly_with_a_runner() {
    let mut game = Game::alone(4, &[9]);
    let [way, _] = game.ways();
    game.put(9, way * -35.0, 0.0);
    game.kick([way * -34.5, 0.11, 0.0], [0.0; 3], 9);
    game.set("ball_owner", 9);
    let run = R2 | if way > 0.0 { RIGHT } else { LEFT };
    game.hold(run, 100);
    let mut speeds = Vec::new();
    for _ in 0..180 {
        let before = game.number(game.at("look"));
        game.hold(run, 1);
        speeds.push((game.number(game.at("look")) - before) * way * 60.0);
    }
    let (slow, fast) = speeds.iter().fold((99.0f32, 0.0f32), |(low, high), speed| (low.min(*speed), high.max(*speed)));
    assert!(slow > 7.0 && fast - slow < 1.0, "the camera goes from {slow} to {fast} meters per second");
}

// Where things are in what a season saves, as in `season.asm`.
const CAREER_CLUB: u32 = 2;
const CAREER_YEAR: u32 = 4;
const CAREER_ROUND: u32 = 6;
const CAREER_PLACES: u32 = 48;
const CAREER_RESULTS: u32 = CAREER_PLACES + 96;
const CAREER_GOALS: u32 = CAREER_RESULTS + 8 * 132;
const NOT_PLAYED: u8 = 0xFF;

impl Game {
    /// Begin a season with a club that chance picks, and see the page before its first match.
    fn season(seed: u64) -> Game {
        Game::career_of(1, seed)
    }

    /// The same for a manager.
    fn manager(seed: u64) -> Game {
        Game::career_of(2, seed)
    }

    fn career_of(line: u32, seed: u64) -> Game {
        let mut game = Game::new();
        game.hold(0, 20 + seed);
        (0..line).for_each(|_| game.press(DOWN));
        game.press(A);
        assert_eq!(game.stage(), "choose_clubs");
        game.press(A);
        assert_eq!(game.stage(), "hub");
        game
    }

    fn career(&self, field: u32) -> u16 {
        self.word(self.at("career") + field)
    }

    fn saved_byte(&self, field: u32) -> u8 {
        self.machine.peek(self.at("career") + field).unwrap()
    }

    /// The match is not played, and the results of the round are seen.
    fn skip_match(&mut self) {
        self.press(DOWN);
        self.press(A);
        assert_eq!(self.stage(), "league_stage");
        self.press(A);
    }

    /// The clubs of a league, by the places in it.
    fn league(&self, league: u32) -> Vec<u8> {
        (0..12).map(|place| self.saved_byte(CAREER_PLACES + league * 12 + place)).collect()
    }

    /// Each club of a league with its points, difference and goals, the best one first, worked out anew.
    fn table(&self, league: u32) -> Vec<(u8, [i32; 3])> {
        let mut table: Vec<_> = self.league(league).into_iter().map(|club| (club, [0; 3])).collect();
        for round in 0..22 {
            let mut busy = [false; 12];
            for number in 0..6 {
                let result = self.saved_byte(CAREER_RESULTS + league * 132 + round * 6 + number);
                assert_ne!(result, NOT_PLAYED, "league {league}, round {round}");
                let goals = [result >> 4, result & 15].map(i32::from);
                for (side, place) in fixture(round, number).into_iter().enumerate() {
                    assert!(!std::mem::replace(&mut busy[place], true), "{place} plays twice in round {round}");
                    let (own, other) = (goals[side], goals[1 - side]);
                    let points = if own > other { 3 } else { i32::from(own == other) };
                    let row = &mut table[place].1;
                    *row = [row[0] + points, row[1] + own - other, row[2] + own];
                }
            }
        }
        // The sort keeps the order of places for equals.
        table.sort_by_key(|(_, row)| row.map(|number| -number));
        table
    }
}

/// Who plays in a round: the places at home and away.
fn fixture(round: u32, number: u32) -> [usize; 2] {
    let turn = round % 11;
    let (mut pair, mut turned) = match number {
        0 => ([turn, 11], turn % 2 == 1),
        _ => ([(turn + number) % 11, (turn + 11 - number) % 11], number.is_multiple_of(2)),
    };
    turned ^= round >= 11;
    if turned {
        pair.reverse();
    }
    pair.map(|place| place as usize)
}

#[test]
fn everybody_meets_everybody_at_home_and_away() {
    let mut met = [[0; 12]; 12];
    (0..22).flat_map(|round| (0..6).map(move |number| fixture(round, number))).for_each(|[a, b]| met[a][b] += 1);
    for (home, others) in met.iter().enumerate() {
        for (away, times) in others.iter().enumerate() {
            assert_eq!(*times, u32::from(home != away), "{home} against {away}");
        }
    }
}

#[test]
fn a_season_ends_with_promotions_and_goes_on() {
    let mut game = Game::season(3);
    let club = game.career(CAREER_CLUB) as u8;
    for round in 0..22 {
        assert_eq!(game.career(CAREER_ROUND), round);
        game.skip_match();
    }
    assert_eq!(game.stage(), "season_over");
    let tables: Vec<_> = (0..8).map(|league| game.table(league)).collect();
    let goals: u32 = (0..96 * 18).map(|player| u32::from(game.saved_byte(CAREER_GOALS + player))).sum();
    let scored: i32 = tables.iter().flatten().map(|(_, row)| row[2]).sum();
    assert_eq!(goals, scored as u32, "every goal has a scorer");
    let mean = f64::from(scored) / f64::from(8 * 132);
    assert!((2.0..3.6).contains(&mean), "{mean} goals in a match");
    // The page of the table agrees.
    game.press(X);
    let own = tables.iter().position(|table| table.iter().any(|(other, _)| *other == club)).unwrap();
    let places = game.league(own as u32);
    let ranks: Vec<u8> = (0..12).map(|rank| places[usize::from(game.word(game.at("ranks") + rank * 2))]).collect();
    assert_eq!(ranks, tables[own].iter().map(|(club, _)| *club).collect::<Vec<_>>());
    game.press(B);
    game.press(A);
    assert_eq!((game.stage(), game.career(CAREER_YEAR), game.career(CAREER_ROUND)), ("hub", 2, 0));
    for country in 0..4 {
        let [upper, lower] = [0, 1].map(|division| &tables[country * 2 + division]);
        let mut expected: Vec<u8> = upper[..10].iter().chain(&lower[..2]).map(|(club, _)| *club).collect();
        let mut now = game.league(country as u32 * 2);
        expected.sort();
        now.sort();
        assert_eq!(now, expected, "country {country}");
    }
    let mut everybody: Vec<u8> = (0..8).flat_map(|league| game.league(league)).collect();
    everybody.sort();
    assert_eq!(everybody, (0..96).collect::<Vec<u8>>());
}

#[test]
fn a_match_of_a_season_counts_and_is_saved() {
    let mut game = Game::season(8);
    let own = game.word(game.at("my_side"));
    game.press(A);
    assert_eq!(game.stage(), "playing");
    game.hold(0, 30);
    game.press(START);
    // The pad plays the own club.
    let pads = [0, 1].map(|side| game.long(game.at("teams") + side * T_SIZE + 12) != 0);
    assert_eq!(pads, [own == 0, own == 1]);
    // It leaves, comes back, and the match still waits.
    game.press(START);
    (0..3).for_each(|_| game.press(DOWN));
    game.press(A);
    assert_eq!((game.stage(), game.career(CAREER_ROUND)), ("hub", 0));
    game.press(A);
    game.hold(0, 30);
    game.press(START);
    game.hold(0, 60);
    for (side, goals) in [(0, 2u16), (1, 1)] {
        game.poke(game.at("teams") + side * T_SIZE + T_SCORE, &goals.to_le_bytes());
    }
    // Nearly over.
    game.set("match_half", 1);
    game.set_number(game.at("match_clock"), 2690.0);
    game.until(7, 5000);
    let score = [0, 1].map(|side| game.team(side, T_SCORE) as u8);
    game.hold(0, 100);
    game.press(A);
    assert_eq!((game.stage(), game.career(CAREER_ROUND)), ("league_stage", 1));
    let league = u32::from(game.get("my_league"));
    let number = u32::from(game.get("my_match"));
    assert_eq!(game.saved_byte(CAREER_RESULTS + league * 132 + number), score[0] << 4 | score[1]);
    let saved = game.machine.save().to_vec();
    let club = game.career(CAREER_CLUB);
    let mut again = Game::new();
    again.machine.load_save(&saved);
    again.hold(0, 20);
    again.press(DOWN);
    again.press(A);
    assert_eq!(again.stage(), "season_menu");
    again.press(A);
    assert_eq!((again.stage(), again.career(CAREER_ROUND), again.career(CAREER_CLUB)), ("hub", 1, club));
}

// What a manager has besides, as in `manager.asm`, and the record of a player.
const OFFICE_MONEY: u32 = 0;
const OFFICE_TRUST: u32 = 4;
const PLAYER_AGE: u32 = 3;
const PLAYER_KIND: u32 = 4;
const PLAYER_OVERALL: u32 = 5;
const PLAYER_FORM: u32 = 7;
const CAREER_LINEUP: u32 = 12;

impl Game {
    fn office(&self, field: u32) -> u16 {
        self.word(self.at("office") + field)
    }

    fn set_office(&mut self, field: u32, value: u16) {
        self.poke(self.at("office") + field, &value.to_le_bytes());
    }

    /// A field of a player's record, by the club and the place in its squad.
    fn player(&self, club: u16, place: u32, field: u32) -> u8 {
        self.machine.peek(self.at("book") + (u32::from(club) * 18 + place) * 8 + field).unwrap()
    }

    fn set_player(&mut self, club: u16, place: u32, field: u32, value: u8) {
        self.poke(self.at("book") + (u32::from(club) * 18 + place) * 8 + field, &[value]);
    }

    fn lineup(&self) -> Vec<u32> {
        (0..18).map(|place| u32::from(self.career(CAREER_LINEUP + place * 2))).collect()
    }

    /// See only the result, those of the others and the report.
    fn skip_round(&mut self) {
        self.skip_match();
        assert_eq!(self.stage(), "report_page");
        self.press(A);
    }

    /// The mean of a field over everybody.
    fn mean(&self, field: u32) -> f64 {
        let all = (0..96).flat_map(|club| (0..18).map(move |place| (club, place)));
        all.map(|(club, place)| f64::from(self.player(club, place, field))).sum::<f64>() / f64::from(96 * 18)
    }
}

#[test]
fn a_manager_goes_from_season_to_season() {
    let mut game = Game::manager(4);
    let club = game.career(CAREER_CLUB);
    let (age, overall) = (game.mean(PLAYER_AGE), game.mean(PLAYER_OVERALL));
    for year in 1..=3 {
        for round in 0..22 {
            assert_eq!((game.career(CAREER_YEAR), game.career(CAREER_ROUND)), (year, round));
            game.skip_round();
            // Neither sacked nor wanted elsewhere.
            game.set_office(OFFICE_TRUST, 45);
            let mut lineup = game.lineup();
            for place in &lineup[..11] {
                assert_eq!(game.player(club, *place, PLAYER_FORM), 0, "somebody who is out plays");
            }
            lineup.sort();
            assert_eq!(lineup, (0..18).collect::<Vec<_>>());
        }
        assert_eq!(game.stage(), "season_over");
        game.press(A);
        game.hold(0, 60);
        assert_eq!(game.stage(), "hub");
    }
    assert_eq!(game.career(CAREER_CLUB), club);
    assert!((game.mean(PLAYER_AGE) - age).abs() < 3.0 && (game.mean(PLAYER_OVERALL) - overall).abs() < 2.0);
    for club in 0..96 {
        assert_eq!((0..18).filter(|place| game.player(club, *place, PLAYER_KIND) >> 4 & 3 == 0).count(), 2);
        assert!((0..18).all(|place| (17..40).contains(&game.player(club, place, PLAYER_AGE))));
    }
}

#[test]
fn players_change_clubs_for_money() {
    let mut game = Game::manager(6);
    let club = game.career(CAREER_CLUB);
    (0..3).for_each(|_| game.press(DOWN));
    game.press(A);
    assert_eq!(game.stage(), "market_page");
    game.press(RIGHT);
    assert!(game.get("market_count") > 0);
    let wanted = u32::from(game.word(game.at("market")));
    let record = |game: &Game, number: u32| -> Vec<u8> {
        (0..8).map(|at| game.machine.peek(game.at("book") + number * 8 + at).unwrap()).collect()
    };
    let comes = record(&game, wanted);
    game.press(A);
    assert_eq!(game.stage(), "exchange");
    let own = u32::from(club) * 18 + u32::from(game.word(game.at("leavers")));
    let goes = record(&game, own);
    assert_eq!(comes[4] >> 4, goes[4] >> 4, "both play in the same position");
    // Without money nothing happens, unless whoever goes is worth more.
    game.poke(game.at("office") + OFFICE_MONEY, &0u32.to_le_bytes());
    game.set_player(club, own % 18, PLAYER_OVERALL, 40);
    let goes = record(&game, own);
    game.press(A);
    assert_eq!((game.stage(), record(&game, own)), ("exchange", goes.clone()));
    game.poke(game.at("office") + OFFICE_MONEY, &30_000u32.to_le_bytes());
    game.press(A);
    assert_eq!(game.stage(), "market_page");
    assert_eq!((record(&game, own), record(&game, wanted)), (comes, goes));
    let left = game.long(game.at("office") + OFFICE_MONEY);
    assert!(left < 30_000, "{left}");
    // It is saved.
    let saved = game.machine.save().to_vec();
    let mut again = Game::new();
    again.machine.load_save(&saved);
    again.hold(0, 20);
    again.press(DOWN);
    again.press(DOWN);
    again.press(A);
    assert_eq!(again.stage(), "season_menu");
    again.press(A);
    assert_eq!((again.stage(), again.career(CAREER_CLUB)), ("hub", club));
    assert_eq!((record(&again, own), again.long(again.at("office"))), (record(&game, own), left));
}

#[test]
fn a_season_and_a_job_are_saved_apart() {
    let mut game = Game::season(3);
    let club = game.career(CAREER_CLUB);
    game.skip_match();
    let saved = game.machine.save().to_vec();
    let mut again = Game::new();
    again.machine.load_save(&saved);
    again.hold(0, 45);
    again.press(DOWN);
    again.press(DOWN);
    again.press(A);
    assert_eq!(again.stage(), "choose_clubs", "there is no job yet");
    again.press(A);
    again.skip_round();
    again.skip_round();
    let saved = again.machine.save().to_vec();
    let mut third = Game::new();
    third.machine.load_save(&saved);
    third.hold(0, 20);
    third.press(DOWN);
    third.press(A);
    third.press(A);
    assert_eq!((third.stage(), third.career(CAREER_CLUB), third.career(CAREER_ROUND)), ("hub", club, 1));
}

#[test]
fn whoever_is_sent_off_misses_the_next_match() {
    let mut game = Game::manager(9);
    let (club, side) = (game.career(CAREER_CLUB), u32::from(game.get("my_side")));
    game.press(A);
    game.hold(0, 30);
    game.press(START);
    game.hold(0, 60);
    let place = u32::from(game.word(game.person(side * 11 + 4) + P_SQUAD));
    game.poke(game.at("squads") + (side * 18 + place) * 8 + 1, &[2]);
    game.set("match_half", 1);
    game.set_number(game.at("match_clock"), 2690.0);
    game.until(7, 5000);
    game.hold(0, 100);
    game.press(A);
    game.press(A);
    assert_eq!(game.stage(), "report_page");
    game.press(A);
    assert_eq!(game.player(club, place, PLAYER_FORM), 128 + 1);
    assert!(!game.lineup()[..11].contains(&place));
    game.skip_round();
    assert_eq!(game.player(club, place, PLAYER_FORM), 0);
}

#[test]
fn a_board_without_trust_looks_for_somebody_else() {
    let mut game = Game::manager(12);
    let club = game.career(CAREER_CLUB);
    game.skip_match();
    game.set_office(OFFICE_TRUST, 0);
    game.press(A);
    assert_eq!(game.stage(), "jobs_page");
    let offered = game.word(game.at("jobs"));
    game.press(A);
    assert_eq!((game.stage(), game.career(CAREER_CLUB)), ("hub", offered));
    assert_ne!(offered, club);
    assert_eq!(game.office(OFFICE_TRUST), 60);
}

#[test]
fn settings_stay_when_the_console_is_off() {
    let mut game = Game::new();
    game.hold(0, 20);
    assert_eq!((game.get("set_minutes"), game.get("set_offside"), game.get("set_music")), (1, 1, 1));
    game.press(DOWN);
    game.press(DOWN);
    game.press(DOWN);
    game.press(A);
    assert_eq!(game.stage(), "settings");
    game.press(RIGHT);
    for _ in 0..3 {
        game.press(DOWN);
    }
    game.press(RIGHT);
    game.press(B);
    assert_eq!(game.stage(), "title");
    assert_eq!((game.get("set_minutes"), game.get("set_offside")), (2, 0));
    let saved = game.machine.save().to_vec();
    let mut again = Game::new();
    again.machine.load_save(&saved);
    again.hold(0, 20);
    assert_eq!((again.get("set_minutes"), again.get("set_offside"), again.get("set_music")), (2, 0, 1));
}

#[test]
fn a_team_sheet_changes_who_plays() {
    let mut game = Game::playing(4, true);
    game.press(START);
    assert_eq!(game.stage(), "pause");
    game.press(DOWN);
    game.press(A);
    assert_eq!(game.stage(), "team_sheet");
    let before = game.team(0, T_FORMATION);
    game.press(RIGHT);
    assert_ne!(game.team(0, T_FORMATION), before);
    // The last of the eleven for the last on the bench, six times. The rules allow five.
    let row = |game: &mut Game, to: u16| {
        while game.get("sheet_row") != to {
            game.press(DOWN);
        }
    };
    for change in 0..6 {
        let playing = game.word(game.person(change + 1) + P_SQUAD);
        row(&mut game, 2 + change as u16 + 1);
        game.press(A);
        row(&mut game, 2 + 12 + change as u16);
        game.press(A);
        let now = game.word(game.person(change + 1) + P_SQUAD);
        assert_eq!(now != playing, change < 5, "change {change}");
    }
    assert_eq!(game.team(0, T_SUBS), 5);
    game.press(B);
    game.press(B);
    game.press(B);
    assert_eq!(game.stage(), "playing");
    game.hold(0, 60);
}

#[test]
fn every_club_has_a_team() {
    let game = Game::new();
    let (clubs, players) = (game.label("clubs"), game.label("players"));
    for club in 0..96 {
        let name = game.long(clubs + club * 40);
        let text: Vec<u8> = (0..).map(|at| game.machine.peek(name + at).unwrap()).take_while(|c| *c != 0).collect();
        assert!((6..=20).contains(&text.len()), "club {club}");
        let mut positions = [0; 4];
        for player in 0..18 {
            let kind = game.machine.peek(players + (club * 18 + player) * 8 + 4).unwrap();
            positions[usize::from(kind >> 4 & 3)] += 1;
        }
        assert!(positions[0] >= 2 && positions[1..].iter().all(|count| *count >= 3), "club {club}: {positions:?}");
    }
}

#[test]
fn nobody_with_a_red_card_plays_on() {
    let mut game = Game::playing(5, false);
    let person = game.person(15);
    game.poke(person + P_CARDS, &2u16.to_le_bytes());
    game.until(PLAY, 300);
    let place = game.place(15);
    game.hold(0, 300);
    assert_eq!(game.place(15), place);
}
