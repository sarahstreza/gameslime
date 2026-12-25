//! Checks `games/2/miri.asm`: that every picture is ready in time, that each of Miri's forms does what
//! the design says, and that the test room can be played from one end to the other and back.

use slime_asm::{Map, assemble};
use slime_core2::input::Pad;
use slime_core2::{Cart, Machine};

const UP: u16 = 1;
const DOWN: u16 = 2;
const LEFT: u16 = 4;
const RIGHT: u16 = 8;
const A: u16 = 16;
const B: u16 = 32;
const START: u16 = 1024;
const SELECT: u16 = 2048;

// `hero_state` and `hero_form` in `hero.asm`.
const ON_GROUND: u16 = 0;
const ON_RAIL: u16 = 2;
const FLOWING: u16 = 3;
const GONE: u16 = 4;
const ON_FOOT: u16 = 0;
const AS_BALL: u16 = 1;
const ON_BLADES: u16 = 2;

struct Player {
    machine: Machine,
    map: Map,
    frames: u64,
}

impl Player {
    fn new() -> Player {
        let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../../games/2/miri.asm");
        let output = assemble(path, &|path: &str| std::fs::read(path).map_err(|error| error.to_string()))
            .unwrap_or_else(|errors| {
                panic!("{}", errors.iter().map(ToString::to_string).collect::<Vec<_>>().join("\n"))
            });
        let machine = Machine::new(Cart::load(output.rom).unwrap());
        let mut player = Player { machine, map: output.map, frames: 0 };
        player.hold(0, 5);
        player
    }

    /// Start with her soles in the middle of the block above this one, standing still.
    fn at(column: u32, row: u32) -> Player {
        let mut player = Player::new();
        player.put(column, row);
        player
    }

    fn put(&mut self, column: u32, row: u32) {
        self.set_float("start_x", (column * 16 + 8) as f32);
        self.set_float("start_y", (row * 16) as f32);
        // Starting again is what a fall with no health left does.
        self.set("hero_state", GONE);
        self.set("gone_time", 1);
        self.hold(0, 30);
        assert_eq!((self.get("hero_state"), self.get("hero_form")), (ON_GROUND, ON_FOOT));
    }

    /// Hold some buttons for some frames. The game must get a new picture ready in each of them.
    fn hold(&mut self, held: u16, frames: u64) {
        self.machine.set_pad(0, Some(Pad { held, left: [0, 0], right: [0, 0] }));
        for _ in 0..frames {
            let before = self.get("ticks");
            self.machine.run_frames(1).unwrap_or_else(|report| panic!("frame {}: {report}", self.frames));
            self.frames += 1;
            let missed = self.get("ticks") == before && self.get("paused") == 0;
            assert!(!missed || self.frames < 6, "frame {} is not ready in time", self.frames);
            if std::env::var("MIRI_TRACE").is_ok() {
                println!("{} {}", self.frames, self.tell());
            }
        }
    }

    /// Hold some buttons until something is so, and fail if it takes too long. Returns the frames.
    fn until(&mut self, held: u16, most: u64, done: impl Fn(&Player) -> bool) -> u64 {
        for frame in 0..most {
            if done(self) {
                return frame;
            }
            self.hold(held, 1);
        }
        panic!("not after {most} frames: {}", self.tell());
    }

    fn tell(&self) -> String {
        format!(
            "x {:.1} ({}) y {:.1} ({}) v {:.2} {:.2} speed {:.2} angle {:04x} state {} form {} trick {} flow {} chain {} health {} points {}",
            self.x(),
            self.x() as i32 / 16,
            self.y(),
            self.y() as i32 / 16,
            self.float("hero_vx"),
            self.float("hero_vy"),
            self.float("hero_speed"),
            self.get("hero_angle"),
            self.get("hero_state"),
            self.get("hero_form"),
            self.get("trick"),
            self.get("flow"),
            self.get("chain"),
            self.get("health"),
            self.long("points")
        )
    }

    fn word(&self, address: u32) -> u16 {
        u16::from_le_bytes([0, 1].map(|i| self.machine.peek(address + i).unwrap()))
    }

    fn get(&self, name: &str) -> u16 {
        self.word(self.map.variable(name).unwrap())
    }

    fn set(&mut self, name: &str, value: u16) {
        let address = self.map.variable(name).unwrap();
        (address..).zip(value.to_le_bytes()).for_each(|(address, byte)| self.machine.poke(address, byte));
    }

    fn long(&self, name: &str) -> u32 {
        let address = self.map.variable(name).unwrap();
        u32::from(self.word(address)) | u32::from(self.word(address + 2)) << 16
    }

    fn float(&self, name: &str) -> f32 {
        f32::from_bits(self.long(name))
    }

    fn set_float(&mut self, name: &str, value: f32) {
        let address = self.map.variable(name).unwrap();
        (address..).zip(value.to_bits().to_le_bytes()).for_each(|(address, byte)| self.machine.poke(address, byte));
    }

    fn x(&self) -> f32 {
        self.float("hero_x")
    }

    fn y(&self) -> f32 {
        self.float("hero_y")
    }

    fn grounded(&self) -> bool {
        self.get("hero_state") == ON_GROUND
    }

    /// Which block her soles are in or on.
    fn column(&self) -> i32 {
        self.x() as i32 / 16
    }

    /// The most she rises above where she is now, while she holds these buttons until she lands.
    fn jump(&mut self, held: u16) -> f32 {
        let (start, mut top) = (self.y(), self.y());
        self.hold(held, 2);
        while !self.grounded() {
            top = top.min(self.y());
            self.hold(held & !B, 1);
        }
        start - top
    }

    fn block(&self, column: u32, row: u32) -> u8 {
        self.machine.peek(self.map.variable("cells").unwrap() + row * 1024 + column).unwrap()
    }
}

#[test]
fn on_foot_she_runs_and_jumps_four_blocks() {
    let mut miri = Player::at(5, 24);
    let start = miri.x();
    miri.hold(RIGHT, 30);
    assert!((miri.x() - start - 55.0).abs() < 8.0, "{}", miri.tell());
    assert!((miri.float("hero_speed") - 2.25).abs() < 0.01);
    miri.hold(0, 20);
    assert_eq!(miri.float("hero_speed"), 0.0);
    let (high, low) = (miri.jump(A), {
        miri.hold(0, 10);
        miri.hold(A, 2);
        let start = 24.0 * 16.0;
        let mut top = miri.y();
        while !miri.grounded() {
            top = top.min(miri.y());
            miri.hold(0, 1);
        }
        start - top
    });
    assert!((60.0..70.0).contains(&high), "{high}");
    assert!((10.0..30.0).contains(&low), "a short press: {low}");
}

#[test]
fn only_the_ball_fits_through_a_gap_of_one_block() {
    for (held, fits) in [(RIGHT, false), (RIGHT | DOWN, true)] {
        let mut miri = Player::at(31, 24);
        // The grate in the middle of the tunnel lets her through as well.
        miri.hold(held, 260);
        assert_eq!(miri.column() > 41, fits, "{}", miri.tell());
        assert_eq!(miri.block(38, 23), 9, "the grate is still there");
    }
}

#[test]
fn the_ball_gets_up_only_where_there_is_room() {
    let mut miri = Player::at(31, 24);
    miri.until(RIGHT | DOWN, 200, |miri| miri.column() == 36);
    miri.until(LEFT, 60, |miri| miri.float("hero_speed") <= 0.0);
    miri.hold(0, 30);
    assert_eq!((miri.get("hero_form"), miri.column()), (AS_BALL, 36));
    miri.until(RIGHT | DOWN, 300, |miri| miri.column() == 43);
    miri.hold(0, 5);
    assert_eq!(miri.get("hero_form"), ON_FOOT);
}

#[test]
fn grates_let_the_ball_down_and_up() {
    let mut miri = Player::at(48, 24);
    miri.hold(0, 30);
    assert_eq!(miri.y(), 384.0, "a grate holds someone on foot");
    miri.until(DOWN, 60, |miri| miri.get("hero_state") == FLOWING);
    miri.until(DOWN, 90, |miri| miri.grounded() && miri.y() == 27.0 * 16.0);
    // Along the room below, and up through the other one.
    miri.until(RIGHT, 300, |miri| miri.column() == 55);
    miri.until(LEFT, 60, |miri| miri.float("hero_speed") <= 0.0);
    miri.hold(0, 10);
    miri.hold(A, 4);
    miri.until(A, 60, |miri| miri.get("hero_state") == FLOWING);
    miri.until(0, 90, |miri| miri.grounded() && miri.y() == 384.0);
    assert_eq!(miri.get("hero_form"), ON_FOOT);
}

#[test]
fn skating_alone_is_not_flow() {
    let mut miri = Player::at(264, 28);
    miri.hold(RIGHT | B, 1);
    assert_eq!(miri.get("hero_form"), ON_BLADES);
    miri.hold(RIGHT, 50);
    assert!((miri.float("hero_speed") - 4.0).abs() < 0.05, "{}", miri.tell());
    assert_eq!(miri.get("flow"), 0);
    // Standing still, she stands on her hands and the blades fly off.
    miri.until(LEFT, 20, |miri| miri.float("hero_speed") <= 0.0);
    miri.hold(0, 90);
    assert_eq!(miri.get("hero_form"), ON_BLADES);
    miri.hold(0, 30);
    assert_eq!((miri.get("hero_form"), miri.float("hero_speed")), (ON_FOOT, 0.0), "{}", miri.tell());
    assert!(miri.get("flourish") > 0);
    miri.hold(RIGHT, 1);
    assert_eq!(miri.get("flourish"), 0, "she does not make anyone wait");
}

#[test]
fn holding_b_takes_the_blades_off() {
    let mut miri = Player::at(264, 28);
    // Putting them on and holding does not.
    miri.hold(RIGHT | B, 60);
    assert_eq!(miri.get("hero_form"), ON_BLADES);
    miri.hold(RIGHT, 5);
    miri.hold(RIGHT | B, 20);
    assert_eq!(miri.get("hero_form"), ON_BLADES);
    miri.hold(RIGHT | B, 12);
    assert_eq!(miri.get("hero_form"), ON_FOOT);
    miri.hold(RIGHT, 10);
    assert_eq!(miri.float("hero_speed"), 2.25);

    // Nor does a trick whose button is still down when she lands.
    let mut miri = Player::at(264, 28);
    miri.hold(RIGHT | B, 30);
    miri.hold(RIGHT, 5);
    miri.hold(RIGHT | A, 3);
    miri.hold(RIGHT | A | B, 100);
    assert_eq!((miri.get("hero_state"), miri.get("hero_form")), (ON_GROUND, ON_BLADES));
}

#[test]
fn flow_runs_out_in_two_to_three_seconds() {
    let mut miri = Player::at(4, 24);
    miri.hold(RIGHT | B, 1);
    // On an endless floor, which the room does not have.
    let mut frames = 0;
    miri.set_float("hero_speed", 8.0);
    miri.hold(RIGHT, 1);
    while miri.get("flow") == 1 {
        miri.set_float("hero_x", 100.0);
        miri.hold(RIGHT, 1);
        frames += 1;
    }
    assert!((120..180).contains(&frames), "{frames}");
}

#[test]
fn tricks_pay_and_mistakes_cost_little() {
    // After the glen the ground is level for long enough.
    let skate = || {
        let mut miri = Player::at(264, 28);
        miri.set("chain", 0);
        miri.set("points", 0);
        miri.hold(RIGHT | B, 1);
        miri.set_float("hero_speed", 4.0);
        miri.set_float("hero_x", 265.0 * 16.0);
        miri
    };
    let land = |mut miri: Player, tricks: &[(u64, u16)]| {
        miri.hold(RIGHT, 12);
        let mut frame = 0;
        miri.hold(RIGHT | A, 1);
        while !miri.grounded() {
            frame += 1;
            let press = tricks.iter().find(|(at, _)| *at == frame).map(|(_, held)| *held);
            miri.hold(press.unwrap_or(RIGHT | A), 1);
        }
        miri
    };
    let plain = land(skate(), &[]);
    assert_eq!((plain.get("chain"), plain.long("points")), (0, 0));

    let spin = land(skate(), &[(2, RIGHT | A | B)]);
    assert_eq!((spin.get("chain"), spin.long("points"), spin.get("splat")), (1, 100, 0), "{}", spin.tell());
    assert!(spin.float("hero_speed") > plain.float("hero_speed") + 0.6);

    let two = land(skate(), &[(2, RIGHT | A | B), (22, RIGHT | A | B)]);
    assert_eq!((two.get("chain"), two.long("points")), (2, 100 + 200), "{}", two.tell());
    assert_eq!(two.get("flow"), 1);

    let grab = land(skate(), &[(2, LEFT | A | B)]);
    assert_eq!((grab.get("chain"), grab.long("points")), (1, 250), "{}", grab.tell());
    assert!(grab.float("hero_speed") > spin.float("hero_speed") + 0.4);

    // A flip fits into a jump from level ground, for someone who starts it soon.
    let flip = land(skate(), &[(2, UP | A | B)]);
    assert_eq!((flip.get("chain"), flip.long("points"), flip.get("splat")), (1, 600, 0), "{}", flip.tell());

    // Another trick than the last pays double. Here the second is worth twice 100, times 2.
    let mixed = land(skate(), &[(2, UP | A | B), (40, RIGHT | A)]);
    assert_eq!(mixed.long("points"), 600);
    let mut mixed = skate();
    mixed.set("chain", 1);
    mixed.set("last_trick", 9);
    let mixed = land(mixed, &[(2, RIGHT | A | B)]);
    assert_eq!((mixed.get("chain"), mixed.long("points")), (2, 100 * 2 * 2), "{}", mixed.tell());

    // Most of a flip is enough to stay on her feet. It costs some speed and pays half.
    let rough = land(skate(), &[(12, UP | A | B)]);
    assert_eq!((rough.get("splat"), rough.long("points")), (0, 300), "{}", rough.tell());
    assert!((3.0..4.0).contains(&rough.float("hero_speed")), "{}", rough.tell());

    // Less than that is a fall, and still she keeps most of her speed.
    let fall = land(skate(), &[(28, UP | A | B)]);
    assert_eq!(fall.long("points"), 0, "{}", fall.tell());
    assert!(fall.get("splat") > 0 && fall.float("hero_speed") > 2.0, "{}", fall.tell());
    assert_eq!(fall.get("health"), 20, "a fall never hurts");
}

#[test]
fn the_ramp_is_long_enough_for_a_flip() {
    let mut miri = Player::at(62, 24);
    miri.hold(RIGHT | B, 1);
    miri.until(RIGHT, 300, |miri| miri.column() == 97);
    miri.hold(RIGHT | A, 1);
    miri.hold(RIGHT | A | UP | B, 1);
    miri.until(RIGHT | A, 120, Player::grounded);
    assert_eq!((miri.get("splat"), miri.get("chain")), (0, 1), "{}", miri.tell());
    assert_eq!(miri.get("flow"), 1);
}

#[test]
fn the_loop_works_at_any_speed_and_pays_for_flow() {
    // (speed before it, the most frames it takes, the least speed after it)
    for (speed, most, after) in [(2.0, 180, 3.5), (4.0, 155, 3.5), (5.5, 80, 7.5), (7.0, 72, 7.8)] {
        let mut miri = Player::at(137, 27);
        miri.hold(RIGHT | B, 1);
        miri.until(RIGHT, 60, |miri| miri.x() > 2236.0);
        miri.set_float("hero_speed", speed);
        miri.until(RIGHT, 10, |miri| miri.get("hero_state") == ON_RAIL);
        miri.set_float("hero_speed", speed);
        let mut upside_down = false;
        let mut frames = 0;
        while miri.get("hero_state") == ON_RAIL {
            miri.hold(RIGHT, 1);
            upside_down |= miri.get("hero_angle").abs_diff(0x8000) < 0x1000;
            frames += 1;
            assert!(frames <= most, "from {speed}: {}", miri.tell());
        }
        miri.until(RIGHT, 5, Player::grounded);
        println!("from {speed}: {frames} frames, {}", miri.tell());
        assert!(upside_down && miri.column() > 150, "from {speed}: {}", miri.tell());
        assert!(miri.float("hero_speed") >= after, "from {speed}: {}", miri.tell());
        assert_eq!(miri.long("points"), if speed > 5.0 { 500 } else { 200 });
    }
}

#[test]
fn she_can_jump_past_the_loop() {
    let mut miri = Player::at(135, 27);
    miri.hold(RIGHT | B, 1);
    miri.set_float("hero_speed", 4.0);
    miri.until(RIGHT, 60, |miri| miri.x() > 2228.0);
    miri.hold(RIGHT | A, 24);
    while miri.column() < 152 {
        miri.hold(RIGHT, 1);
        assert_ne!(miri.get("hero_state"), ON_RAIL, "{}", miri.tell());
    }
}

#[test]
fn a_rail_catches_her_in_any_form_but_the_ball() {
    for (held, caught) in [(RIGHT, true), (RIGHT | DOWN, false)] {
        let mut miri = Player::at(156, 27);
        miri.hold(RIGHT, 20);
        miri.hold(RIGHT | A, 24);
        for _ in 0..60 {
            miri.hold(held, 1);
            if miri.get("hero_state") == ON_RAIL {
                break;
            }
        }
        assert_eq!(miri.get("hero_state") == ON_RAIL, caught, "{}", miri.tell());
        if caught {
            assert_eq!(miri.get("hero_form"), ON_BLADES);
            // Over the spikes, to the other side.
            miri.until(RIGHT, 300, |miri| miri.grounded());
            assert!(miri.column() >= 185 && miri.get("health") == 20, "{}", miri.tell());
        }
    }
}

#[test]
fn crates_break_for_a_fast_ball_and_for_blades() {
    // (form, speed, whether it breaks)
    for (form, speed, breaks) in [
        (ON_FOOT, 2.25, false),
        (ON_BLADES, 4.0, true),
        (ON_BLADES, 6.0, true),
        (AS_BALL, 4.0, true),
        (AS_BALL, 1.5, false),
    ] {
        let mut miri = Player::at(130, 27);
        let held = RIGHT | if form == AS_BALL { DOWN } else { 0 };
        miri.hold(held | if form == ON_BLADES { B } else { 0 }, 1);
        miri.set_float("hero_speed", speed);
        miri.hold(held, 30);
        assert_eq!(miri.block(133, 26) == 0, breaks, "form {form} at {speed}: {}", miri.tell());
        assert_eq!(miri.column() > 133, breaks);
    }
}

#[test]
fn hits_cost_what_the_design_says() {
    // Brambles below the ramp, spikes near the start, and the wires.
    for (column, row, cost, falls) in [(100, 28, 2, false), (25, 24, 5, true), (240, 28, 10, true)] {
        let mut miri = Player::new();
        miri.set("safe", 0);
        miri.set_float("start_x", (column * 16 + 8) as f32);
        miri.set_float("start_y", (row * 16) as f32);
        miri.set("hero_state", GONE);
        miri.set("gone_time", 1);
        miri.until(0, 10, |miri| miri.get("health") < 20);
        assert_eq!(miri.get("health"), 20 - cost);
        assert_eq!(miri.get("stunned") > 0, falls);
        // Nothing hurts her for a moment.
        miri.hold(0, 60);
        assert_eq!(miri.get("health"), 20 - cost, "{}", miri.tell());
    }
}

#[test]
fn a_glen_heals_and_no_health_is_a_new_start() {
    let mut miri = Player::at(261, 28);
    miri.set("health", 3);
    miri.hold(0, 200);
    assert_eq!(miri.get("health"), 20);

    miri.put(21, 24);
    miri.set("health", 5);
    miri.until(RIGHT, 300, |miri| miri.get("hero_state") == GONE);
    miri.hold(0, 90);
    assert_eq!((miri.get("health"), miri.column()), (20, 21), "{}", miri.tell());
}

#[test]
fn she_sits_down_after_a_while() {
    let mut miri = Player::at(5, 24);
    miri.hold(0, 240);
    let sits = miri.get("pose");
    assert!((2..6).contains(&sits), "{sits}");
    miri.hold(RIGHT, 3);
    assert!(miri.get("pose") >= 6);
}

#[test]
fn a_pause_stops_everything() {
    let mut miri = Player::at(5, 24);
    miri.hold(RIGHT, 20);
    miri.hold(START, 1);
    let x = miri.x();
    miri.hold(RIGHT, 30);
    assert_eq!(miri.x(), x);
    miri.hold(START, 1);
    miri.hold(RIGHT, 10);
    assert!(miri.x() > x);
    // Going back to the start loads the room again, which takes longer than a frame.
    miri.machine.set_pad(0, Some(Pad { held: SELECT, left: [0, 0], right: [0, 0] }));
    miri.machine.run_frames(10).unwrap();
    assert_eq!(miri.x(), 88.0);
}

/// On the rails home, jumps alone hold her at the edge of flow, a trick in each gap keeps her well inside
/// it, and different ones make her faster still.
#[test]
fn tricks_between_rails_hold_flow() {
    let ways: [(&[u16], std::ops::Range<f32>); 3] =
        [(&[LEFT], 4.8..5.2), (&[LEFT | B], 5.6..6.2), (&[LEFT | B, UP | B], 6.2..8.1)];
    for (tricks, expected) in ways {
        let mut miri = Player::at(304, 9);
        miri.hold(LEFT | B, 1);
        for rail in 1..=9 {
            miri.until(LEFT, 300, |miri| miri.get("hero_state") == ON_RAIL && miri.get("hero_angle") == 3000);
            // The first is where she starts, and the second where she gets fast.
            let speed = -miri.float("hero_speed");
            assert!(rail < 3 || expected.contains(&speed), "{} tricks, rail {rail}: {}", tricks.len(), miri.tell());
            miri.hold(LEFT | A, 1);
            miri.hold(A | tricks[rail % tricks.len()], 1);
            if rail < 9 {
                miri.until(LEFT | A, 100, |miri| miri.get("hero_state") == ON_RAIL);
            }
        }
    }
}

/// Plays the whole room as someone would, with no help from the test but the buttons.
#[test]
fn the_room_can_be_played_there_and_back() {
    let mut miri = Player::new();
    let blades = RIGHT | B;
    // Up the steps, and over the spikes.
    miri.until(RIGHT, 100, |miri| miri.x() > 180.0);
    miri.hold(RIGHT | A, 24);
    miri.until(RIGHT, 100, |miri| miri.grounded());
    println!("steps: {}", miri.tell());
    miri.until(RIGHT, 200, |miri| miri.x() > 19.6 * 16.0);
    miri.hold(RIGHT | A, 24);
    miri.until(RIGHT, 100, |miri| miri.grounded());
    println!("spikes: {}", miri.tell());
    miri.hold(0, 20);
    if miri.column() < 30 {
        miri.hold(RIGHT | A, 24);
        miri.until(RIGHT, 100, |miri| miri.grounded());
    }
    println!("platforms: {}", miri.tell());
    // The tunnel, the grates.
    miri.until(RIGHT | DOWN, 400, |miri| miri.column() == 48);
    println!("tunnel: {}", miri.tell());
    miri.until(LEFT | DOWN, 60, |miri| miri.float("hero_speed") <= 0.0);
    miri.until(DOWN, 300, |miri| miri.grounded() && miri.y() == 432.0);
    miri.until(RIGHT, 300, |miri| miri.column() == 55);
    miri.until(LEFT, 60, |miri| miri.float("hero_speed") <= 0.0);
    miri.hold(0, 10);
    miri.hold(A, 4);
    miri.until(A, 100, |miri| miri.get("hero_state") == FLOWING);
    miri.until(RIGHT, 100, |miri| miri.grounded());
    println!("grates: {}", miri.tell());
    // Blades: down the slope, off the ramp with a flip.
    miri.until(RIGHT, 100, |miri| miri.column() == 61);
    miri.hold(blades, 1);
    miri.until(RIGHT, 300, |miri| miri.column() == 97);
    miri.hold(RIGHT | A, 1);
    miri.hold(RIGHT | A | UP | B, 1);
    miri.until(RIGHT | A, 120, Player::grounded);
    println!("ramp: {}", miri.tell());
    // Through the crates, around the loop, along the rail over the pit.
    miri.until(RIGHT, 300, |miri| miri.get("hero_state") == ON_RAIL);
    println!("loop starts: {}", miri.tell());
    miri.until(RIGHT, 300, |miri| miri.grounded() && miri.column() > 148);
    println!("loop ends: {}", miri.tell());
    miri.until(RIGHT, 300, |miri| miri.x() > 159.0 * 16.0);
    miri.hold(RIGHT | A, 16);
    miri.until(RIGHT, 100, |miri| miri.get("hero_state") == ON_RAIL);
    miri.until(RIGHT, 300, |miri| miri.grounded());
    println!("rail: {}", miri.tell());
    // Over the hill, and over the wires with a jump off the last slope.
    miri.until(RIGHT, 400, |miri| miri.column() == 217);
    println!("hilltop: {}", miri.tell());
    miri.until(RIGHT, 400, |miri| miri.column() >= 235);
    println!("wires: {}", miri.tell());
    miri.hold(RIGHT | A, 24);
    miri.until(RIGHT, 200, |miri| miri.grounded() && miri.column() > 246);
    println!("after the wires: {}", miri.tell());
    assert_eq!(miri.get("health"), 20);
    // Up the ledges, from one side to the other.
    miri.until(RIGHT, 400, |miri| miri.column() >= 283);
    miri.until(LEFT, 100, |miri| miri.float("hero_speed") <= 0.0);
    miri.hold(0, 120);
    println!("ledges: {}", miri.tell());
    assert_eq!(miri.get("hero_form"), ON_FOOT);
    miri.until(RIGHT, 200, |miri| miri.x() > 289.4 * 16.0);
    miri.hold(0, 15);
    for (side, row) in [(0, 25), (RIGHT, 22), (LEFT, 19), (RIGHT, 16), (LEFT, 13), (RIGHT, 11)] {
        miri.hold(side | A, 20);
        let middle = if side == RIGHT { 293.5 } else { 289.5 } * 16.0;
        while !miri.grounded() {
            let off = miri.x() - middle;
            miri.hold(
                if off > 6.0 {
                    LEFT
                } else if off < -6.0 {
                    RIGHT
                } else {
                    0
                },
                1,
            );
        }
        miri.hold(0, 15);
        println!("row {row}: {}", miri.tell());
        assert_eq!(miri.y(), row as f32 * 16.0);
    }
    miri.hold(RIGHT | A, 24);
    miri.until(RIGHT, 60, |miri| miri.grounded() && miri.y() == 144.0);
    miri.until(RIGHT, 100, |miri| miri.column() == 304);
    // And the long way home.
    miri.hold(0, 10);
    miri.hold(LEFT | B, 1);
    miri.until(LEFT, 200, |miri| miri.get("hero_state") == ON_RAIL);
    println!("way home: {}", miri.tell());
    let mut frames = 0;
    for rail in 1..=9 {
        // The last part of each has this angle.
        let end = |miri: &Player| miri.get("hero_state") == ON_RAIL && miri.get("hero_angle") == 3000;
        frames += miri.until(LEFT, 300, end);
        miri.hold(LEFT | A, 1);
        // A flip and a spin in turns, because another trick than the last pays double.
        miri.hold(if rail % 2 == 0 { UP | A | B } else { LEFT | A | B }, 1);
        frames += 2;
        println!("off rail {rail}: {}", miri.tell());
        if rail < 9 {
            frames += miri.until(LEFT | A, 100, |miri| miri.get("hero_state") == ON_RAIL);
        }
    }
    println!("home after {frames}: {}", miri.tell());
    miri.until(0, 200, |miri| miri.grounded());
    println!("landed: {}", miri.tell());
    assert!(miri.column() < 20);
    assert_eq!(miri.get("health"), 20);
}

/// Random buttons from many places, which must neither stop the machine nor get her into a wall.
#[test]
fn random_buttons_do_no_harm() {
    let mut random = 2_463_534_242_u32;
    let mut next = |below: u32| {
        random ^= random << 13;
        random ^= random >> 17;
        random ^= random << 5;
        random % below
    };
    let places =
        [(5, 24), (31, 24), (48, 24), (62, 24), (110, 25), (130, 27), (156, 27), (190, 27), (214, 19), (304, 9)];
    let rounds = std::env::var("MIRI_ROUNDS").map_or(10, |rounds| rounds.parse().unwrap());
    let mut miri = Player::new();
    for round in 0..rounds {
        let (column, row) = places[round % places.len()];
        miri.set("health", 20);
        miri.put(column, row);
        // Mostly one way, as people play.
        let way = if next(4) == 0 { LEFT } else { RIGHT };
        for _ in 0..40 {
            let mut held = if next(6) == 0 { way ^ LEFT ^ RIGHT } else { way };
            for (button, one_in) in [(A, 2), (B, 3), (DOWN, 5), (UP, 6)] {
                held |= if next(one_in) == 0 { button } else { 0 };
            }
            miri.hold(held, u64::from(next(18)) + 1);
            let (x, y) = (miri.x(), miri.y());
            assert!((32.0..318.0 * 16.0).contains(&x) && y < 512.0, "{}", miri.tell());
            if ![GONE, FLOWING].contains(&miri.get("hero_state")) {
                let inside = miri.block(x as u32 / 16, (y.max(8.0) - 7.0) as u32 / 16);
                assert!(inside != 1, "in a wall: {}", miri.tell());
            }
        }
    }
}
