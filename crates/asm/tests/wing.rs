//! Checks `games/2/wing.asm`: that every picture is ready in time, that the rules hold, and that its
//! missions can be won. A small pilot in this file reads the game's memory to decide where to fly.

use slime_asm::{Map, assemble};
use slime_core2::input::Pad;
use slime_core2::{Cart, Machine};

const A: u16 = 16;
const B: u16 = 32;
const X: u16 = 64;
const Y: u16 = 128;
const L: u16 = 256;
const R: u16 = 512;
const START: u16 = 1024;
const SELECT: u16 = 2048;
const L2: u16 = 4096;
const R2: u16 = 8192;

// The records of things and kinds, as in `things.asm`.
const THING_SIZE: u32 = 68;
/// Where the position is, after the angles.
const PLACE_X: u32 = 8;
const FOES: u32 = 48;
const GRAINS: u32 = 28;
const TARGET: u16 = 2;
const WANTED: u16 = 64;
const GOAL: u16 = 128;
/// How many bytes each command of a script has.
const COMMAND_SIZES: [u32; 10] = [6, 4, 22, 8, 2, 4, 6, 2, 22, 4];
/// How far the ship reaches to each side, up and ahead.
const SHIP: [f32; 3] = [1.7, 0.7, 1.8];

struct Pilot {
    machine: Machine,
    map: Map,
    /// Every change of the pad, and the frame it took effect.
    changes: Vec<(u64, Pad)>,
    frames: u64,
    /// The loudest sample so far.
    loudest: u16,
    /// Whether it flies away from a pump to come back.
    passing: bool,
}

struct Thing {
    kind: String,
    place: [f32; 3],
    speed: [f32; 3],
    /// How far its box reaches.
    reach: [f32; 3],
    flags: u16,
    touches: bool,
}

impl Pilot {
    /// Turn the console on.
    fn new() -> Pilot {
        let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../../games/2/wing.asm");
        let output = assemble(path, &|path: &str| std::fs::read(path).map_err(|error| error.to_string()))
            .unwrap_or_else(|errors| {
                panic!("{}", errors.iter().map(ToString::to_string).collect::<Vec<_>>().join("\n"))
            });
        let machine = Machine::new(Cart::load(output.rom).unwrap());
        Pilot { machine, map: output.map, changes: vec![(0, Pad::default())], frames: 0, loudest: 0, passing: false }
    }

    /// Begin the first mission after some frames on the title. The wait decides the random numbers.
    fn playing(wait: u64) -> Pilot {
        let mut pilot = Pilot::new();
        pilot.hold(0, [0, 0], 30 + wait);
        pilot.start();
        pilot
    }

    /// Begin a later mission.
    fn playing_mission(mission: u16) -> Pilot {
        let mut pilot = Pilot::new();
        pilot.hold(0, [0, 0], 30);
        while pilot.stage() != "brief" {
            pilot.hold(START, [0, 0], 2);
            pilot.hold(0, [0, 0], 8);
        }
        pilot.set("mission", mission);
        pilot.start();
        pilot
    }

    /// From the title or the end of a mission into the next one.
    fn start(&mut self) {
        while self.stage() != "play" {
            self.hold(START, [0, 0], 2);
            self.hold(0, [0, 0], 8);
        }
    }

    /// Do one thing for some frames. The 3D unit must get a new picture ready in each of them.
    fn hold(&mut self, held: u16, left: [i16; 2], frames: u64) {
        let pad = Pad { held, left, right: [0, 0] };
        if self.changes.last().unwrap().1 != pad {
            self.changes.push((self.frames, pad));
        }
        self.machine.set_pad(0, Some(pad));
        for _ in 0..frames {
            let before = (self.long(self.at("stage")), self.get("stage_time"));
            self.machine.run_frames(1).unwrap_or_else(|report| panic!("frame {}: {report}", self.frames));
            self.frames += 1;
            let sound = self.machine.take_samples();
            let loudest = sound.iter().flatten().map(|sample| sample.unsigned_abs()).max();
            self.loudest = self.loudest.max(loudest.unwrap());
            assert_eq!(self.get("scene_skipped"), 0, "the picture of frame {} is not ready in time", self.frames);
            // The CPU must be done in time as well.
            let same = before.0 == self.long(self.at("stage")) && self.get("paused") == 0 && self.frames > 3;
            let next = self.get("stage_time") != before.1 || !same;
            assert!(next, "the CPU did not finish frame {}", self.frames);
        }
    }

    /// What was done, in the form that `slime run --input` reads.
    fn script(&self) -> String {
        let mut script = String::new();
        for pair in self.changes.windows(2) {
            let ((_, before), (frame, now)) = (pair[0], pair[1]);
            script += &format!("{frame} port1");
            for (button, name) in [(A, "a"), (B, "b"), (R, "r"), (START, "start"), (L2, "l2"), (R2, "r2")] {
                if (before.held ^ now.held) & button != 0 {
                    script += if now.held & button != 0 { " +" } else { " -" };
                    script += name;
                }
            }
            if before.left != now.left {
                script += &format!(" left={},{}", now.left[0], now.left[1]);
            }
            script += "\n";
        }
        script
    }

    fn word(&self, address: u32) -> u16 {
        u16::from_le_bytes([0, 1].map(|i| self.machine.peek(address + i).unwrap()))
    }

    fn long(&self, address: u32) -> u32 {
        u32::from(self.word(address)) | u32::from(self.word(address + 2)) << 16
    }

    fn numbers(&self, address: u32) -> [f32; 3] {
        [0, 4, 8].map(|at| f32::from_bits(self.long(address + at)))
    }

    fn at(&self, name: &str) -> u32 {
        self.map.variable(name).unwrap_or_else(|| panic!("there is no variable {name}"))
    }

    fn get(&self, name: &str) -> u16 {
        self.word(self.at(name))
    }

    fn set(&mut self, name: &str, value: u16) {
        (self.at(name)..).zip(value.to_le_bytes()).for_each(|(address, byte)| self.machine.poke(address, byte));
    }

    fn set_long(&mut self, name: &str, value: u32) {
        (self.at(name)..).zip(value.to_le_bytes()).for_each(|(address, byte)| self.machine.poke(address, byte));
    }

    /// Put the ship somewhere.
    fn put_ship(&mut self, place: [f32; 3]) {
        let start = self.at("ship") + PLACE_X;
        let bytes = place.into_iter().flat_map(f32::to_le_bytes);
        (start..).zip(bytes).for_each(|(address, byte)| self.machine.poke(address, byte));
    }

    /// Put a thing into the first place of a pool.
    fn put(&mut self, pool: &str, kind: &str, place: [f32; 3], speed: [f32; 3]) {
        let start = self.at(pool);
        let kind = self.map.labels.iter().find(|(_, _, name)| *name == format!("{kind}_kind")).unwrap().1;
        let mut words = vec![0; THING_SIZE as usize / 4];
        words[2..5].copy_from_slice(&place.map(f32::to_bits));
        words[5..8].fill(1f32.to_bits());
        words[8] = kind;
        words[9] = self.long(kind);
        words[10..13].copy_from_slice(&speed.map(f32::to_bits));
        words[15] = u32::from(self.word(kind + 12));
        let bytes = words.into_iter().flat_map(u32::to_le_bytes);
        (start..).zip(bytes).for_each(|(address, byte)| self.machine.poke(address, byte));
    }

    fn score(&self) -> u32 {
        self.long(self.at("score"))
    }

    /// The name of a label.
    fn label(&self, address: u32) -> &str {
        self.map.labels.iter().find(|(_, at, _)| *at == address).map_or("", |(_, _, name)| name)
    }

    fn stage(&self) -> &str {
        self.label(self.long(self.at("stage")))
    }

    /// The addresses of the missions' records.
    fn missions(&self) -> Vec<u32> {
        let list = self.map.labels.iter().find(|(_, _, name)| name == "missions").unwrap().1;
        (0..).map(|number| self.long(list + number * 4)).take_while(|mission| *mission != 0).collect()
    }

    fn ship(&self) -> [f32; 3] {
        self.numbers(self.at("ship") + PLACE_X)
    }

    fn things(&self, pool: &str, count: u32) -> Vec<Thing> {
        let thing = |number| {
            let start = self.at(pool) + number * THING_SIZE;
            let kind = self.long(start + 32);
            (kind != 0).then(|| Thing {
                kind: self.label(kind).trim_end_matches("_kind").into(),
                place: self.numbers(start + PLACE_X),
                speed: self.numbers(start + 40),
                reach: self.numbers(kind + 20),
                flags: self.word(kind + 16),
                touches: self.long(kind + 8) != 0,
            })
        };
        (0..count).filter_map(thing).collect()
    }

    /// Fly for one frame in an open mission: to the next goal or a foe that is close, but past what is solid.
    fn fly_free(&mut self) {
        let ship = self.ship();
        let foes = self.things("foes", FOES);
        let off = |foe: &Thing| [0, 1, 2].map(|k| foe.place[k] - ship[k]);
        let far = |foe: &Thing| off(foe).iter().map(|x| x * x).sum::<f32>().sqrt();
        let near = |foe: &&Thing, wide: f32| far(foe) < wide;
        let closest = |foes: Vec<&Thing>| {
            foes.into_iter().min_by(|a, b| far(a).total_cmp(&far(b))).map(|foe| {
                // Aim ahead of what moves.
                let time = far(foe) / 9.0;
                let speed = if foe.speed[2] == 0.0 { [0.0; 3] } else { foe.speed };
                ([0, 1, 2].map(|k| foe.place[k] + speed[k] * time - ship[k]), foe.kind.clone())
            })
        };
        let hunters = foes.iter().filter(|foe| foe.flags & WANTED != 0 && near(foe, 230.0)).collect();
        let prizes = foes.iter().filter(|foe| ["crate", "ring"].contains(&&*foe.kind) && near(foe, 200.0)).collect();
        let home = foes.iter().filter(|foe| foe.kind == "carrier").collect();
        let goals = foes.iter().filter(|foe| foe.flags & GOAL != 0).collect();
        let wanted = foes.iter().filter(|foe| foe.flags & WANTED != 0).collect();
        let hurt = self.get("hull") < 50;
        let goal = if hurt {
            closest(home)
        } else {
            closest(prizes).or_else(|| closest(hunters)).or_else(|| closest(goals)).or_else(|| closest(wanted))
        };
        let (mut way, kind) = goal.unwrap_or(([0.0, 0.0, 1.0], String::new()));
        if kind == "carrier" {
            way[1] = 20.0 - ship[1];
        }
        let flat = way[0].hypot(way[2]);
        // Do not fly into a pump, but past it, and far enough away to turn around.
        self.passing = ["pump", "tanker", "mast"].contains(&&*kind) && flat < if self.passing { 190.0 } else { 55.0 };
        if self.passing {
            let ahead = self.numbers(self.at("ahead"));
            way = [ahead[0], 0.2, ahead[2]];
            if flat < 55.0 {
                way[0] += ahead[2];
                way[2] -= ahead[0];
            }
        }
        let turn = |x: f32| (x / std::f32::consts::TAU * 65536.0) as i32 as i16;
        let angles = self.at("ship_angles");
        let yaw = turn(way[0].atan2(way[2])).wrapping_sub(self.word(angles + 2) as i16);
        let pitch = turn(way[1].atan2(flat));
        let left = [i32::from(yaw) / 12, i32::from(pitch) / -28].map(|x| x.clamp(-256, 256) as i16);
        let mut held = if yaw.abs() < 2500 { A } else { 0 };
        if self.get("rockets") > 0 && self.frames.is_multiple_of(50) && yaw.abs() < 1500 {
            held |= B;
        }
        if yaw.abs() > 6000 {
            held |= L2;
        }
        if self.get("dodge_time") == 0 && self.frames.is_multiple_of(40) {
            held |= R;
        }
        self.hold(held, left, 1);
    }

    /// Fly for one frame.
    fn fly(&mut self) {
        if self.get("open") == 0 { self.fly_rail() } else { self.fly_free() }
    }

    /// Fly for one frame along a rail: around what is in the way, to rings, and at what can be shot.
    fn fly_rail(&mut self) {
        let ship = self.ship();
        let [wide, low, high] = self.numbers(self.long(self.at("level")) + 52);
        let pace = f32::from_bits(self.long(self.at("pace")));
        let foes = self.things("foes", FOES);
        let prize = |foe: &&Thing| ["ring", "crate"].contains(&&*foe.kind);
        let ahead = |foe: &Thing| foe.place[2] - ship[2];
        let goal = foes
            .iter()
            .filter(prize)
            .filter(|foe| (10.0..110.0).contains(&ahead(foe)))
            .min_by(|a, b| ahead(a).total_cmp(&ahead(b)));
        let target = || {
            let foes = foes.iter().filter(|foe| foe.flags & TARGET != 0 && (30.0..190.0).contains(&ahead(foe)));
            foes.min_by(|a, b| ahead(a).total_cmp(&ahead(b)))
        };
        let goal = goal.or_else(target).map_or([0.0, low + 9.0], |foe| {
            let time = ahead(foe) / 8.0;
            [
                foe.place[0].clamp(2.0 - wide, wide - 2.0) + foe.speed[0] * time,
                foe.place[1].clamp(low + 1.0, high - 2.0) + foe.speed[1] * time,
            ]
        });
        let mut dangers = self.things("grains", GRAINS);
        dangers.iter_mut().for_each(|grain| grain.reach = [0.6, 1.0, 1.2]);
        dangers.extend(foes.into_iter().filter(|foe| foe.touches && !prize(&foe)));

        // What each way to hold the stick leads to.
        let angles = self.at("ship_angles");
        let angle = [2, 0].map(|at| f32::from(self.word(angles + at) as i16));
        let mut best = (f32::MAX, [0.0, 0.0]);
        for (x, y) in (0..81).map(|i| ((i % 9 - 4) as f32 / 4.0, (i / 9 - 4) as f32 / 4.0)) {
            let (mut place, mut turn) = ([ship[0], ship[1]], angle);
            let mut cost = 0.0;
            for time in 1..=60 {
                for (k, (stick, most)) in [(x, 1.6), (y, 1.45)].into_iter().enumerate() {
                    let goal = if time <= 16 { stick * 4096.0 } else { 0.0 };
                    turn[k] += (goal - turn[k]) / 8.0;
                    place[k] += (turn[k] / 65536.0 * std::f32::consts::TAU).sin() * most;
                }
                place = [place[0].clamp(-wide, wide), place[1].clamp(low, high)];
                let time = time as f32;
                for danger in &dangers {
                    let at = [0, 1, 2].map(|k| danger.place[k] + danger.speed[k] * time);
                    let off = [at[0] - place[0], at[1] - place[1], at[2] - ship[2] - pace * time];
                    if (0..3).all(|k| off[k].abs() < danger.reach[k] + SHIP[k] + 0.9) {
                        cost += 300.0 / (time + 5.0);
                    }
                }
                if time == 24.0 {
                    cost += (goal[0] - place[0]).hypot(goal[1] - place[1]) * 0.5;
                }
            }
            if cost < best.0 {
                best = (cost, [x, y]);
            }
        }
        let mut held = A;
        // A roll throws back what comes too close.
        let close = |grain: &Thing| {
            let off = [0, 1, 2].map(|k| grain.place[k] - ship[k]);
            off[2] > 0.0 && off[2] < 26.0 && off[0].abs() < 4.0 && off[1].abs() < 4.0
        };
        if self.get("dodge_time") == 0
            && self.frames.is_multiple_of(2)
            && self.things("grains", GRAINS).iter().any(close)
        {
            held |= R;
        }
        if self.get("boss_most") != 0 && self.frames.is_multiple_of(60) {
            held |= B;
        }
        self.hold(held, [(best.1[0] * 256.0) as i16, (best.1[1] * -256.0) as i16], 1);
    }
}

/// The pilot flies each of them. `SAVE_INPUT` names a file to keep what it did, to which the mission's number is added.
#[test]
fn every_mission_can_be_won() {
    let missions = Pilot::new().missions().len() as u16;
    let fly = |mission: u16| {
        let mut pilot = Pilot::playing_mission(mission);
        let (begin, number) = (pilot.frames, mission + 1);
        while pilot.stage() == "play" {
            pilot.fly();
            assert!(pilot.frames - begin < 12_000, "mission {number} does not end");
        }
        assert_eq!(pilot.stage(), "win", "mission {number}");
        assert_eq!(pilot.long(pilot.at("best")), pilot.score());
        assert!(pilot.score() > 2000, "score {} in mission {number}", pilot.score());
        // The last seconds of a list are kept for harder scenes, and the sound for louder ones.
        let longest = pilot.get("scene_longest");
        assert!((100..=290).contains(&longest), "a list of mission {number} takes {longest} lines");
        let loudest = pilot.loudest;
        assert!((4000..32_000).contains(&loudest), "the loudest sample of mission {number} is {loudest}");
        if let Ok(file) = std::env::var("SAVE_INPUT") {
            std::fs::write(format!("{file}{number}"), pilot.script()).unwrap();
        }
    };
    std::thread::scope(|scope| (0..missions).for_each(|mission| drop(scope.spawn(move || fly(mission)))));
}

#[test]
fn missions_follow_each_other() {
    let mut pilot = Pilot::playing(0);
    let missions = pilot.missions();
    let mut win = pilot.long(missions[0] + 8);
    while pilot.word(win) != 14 {
        win += COMMAND_SIZES[usize::from(pilot.word(win) / 2)];
    }
    for (number, mission) in missions.iter().enumerate() {
        assert_eq!(pilot.long(pilot.at("level")), *mission);
        assert_eq!(pilot.score(), 100 * number as u32);
        // Go to the end of the script, with a few more points.
        pilot.set_long("score", 100 * (number as u32 + 1));
        pilot.set("script_wait", 0);
        pilot.set_long("script", win);
        pilot.hold(0, [0, 0], 100);
        assert_eq!(pilot.stage(), "win");
        if number + 1 < missions.len() {
            pilot.start();
        }
    }
    // After the last mission the crew flies home and talks. Then the title comes.
    pilot.hold(START, [0, 0], 2);
    pilot.hold(0, [0, 0], 2);
    assert_eq!(pilot.stage(), "home");
    let begin = pilot.frames;
    while pilot.get("won") == 0 {
        assert!(pilot.frames - begin < 2000, "the ending does not end");
        pilot.hold(0, [0, 0], 10);
    }
    pilot.hold(START, [0, 0], 2);
    pilot.hold(0, [0, 0], 2);
    assert_eq!(pilot.stage(), "title");
}

/// Files of missions are easy to get wrong in ways that the assembler cannot see.
#[test]
fn missions_are_complete() {
    let pilot = Pilot::new();
    let text = |mut address: u32| {
        let mut text = String::new();
        while let byte @ 1.. = pilot.machine.peek(address).unwrap() {
            text.push(byte as char);
            address += 1;
        }
        text
    };
    let fits = |text: &str| {
        assert!(text.lines().count() <= 3 && text.lines().all(|line| line.len() <= 31), "too long: {text}");
        let known =
            |letter: char| letter.is_ascii_uppercase() || letter.is_ascii_digit() || " .,'?-:/!\n".contains(letter);
        assert!(text.chars().all(known), "a letter that the font does not have: {text}");
    };
    let missions = pilot.missions();
    assert!(!missions.is_empty());
    for mission in missions {
        let name = text(pilot.long(mission));
        assert!((1..=24).contains(&name.len()), "{name}");
        fits(&text(pilot.long(mission + 4)));
        let (mut at, mut last) = (pilot.long(mission + 8), 0.0);
        let (mut waits, mut foes, mut part) = (0, 0, mission);
        loop {
            let code = pilot.word(at);
            match code {
                0 => {
                    let distance = f32::from_bits(pilot.long(at + 2));
                    assert!(distance > last, "{name}: {distance} comes after {last}");
                    last = distance;
                    waits += 1;
                }
                4 => {
                    let kind = pilot.long(at + 2);
                    assert!(pilot.label(kind).ends_with("_kind"), "{name}: there is no kind at {kind}");
                    foes += 1;
                }
                6 => {
                    assert!(pilot.word(at + 2) < 8);
                    fits(&text(pilot.long(at + 4)));
                }
                12 => assert!(pilot.label(pilot.long(at + 2)).ends_with("_song")),
                14 => break,
                16 => {
                    assert!(pilot.label(pilot.long(at + 2)).ends_with("_kind"));
                    let [x, _, z] = pilot.numbers(at + 6);
                    let wide = pilot.numbers(part + 52)[0];
                    assert!(x.hypot(z) < wide - 50.0, "{name}: {x}, {z} is outside the map");
                    foes += 1;
                }
                18 => waits += 1,
                20 => {
                    // Another part, with a script of its own.
                    part = pilot.long(at + 2);
                    (at, last) = (pilot.long(part + 8), 0.0);
                    continue;
                }
                2 | 8 | 10 => {}
                _ => panic!("{name}: {code} is no command"),
            }
            at += COMMAND_SIZES[usize::from(code / 2)];
        }
        assert!(waits > 3 && foes > 10, "{name}");
    }
}

#[test]
fn a_lost_mission_starts_again() {
    let mut pilot = Pilot::playing(0);
    while pilot.stage() == "play" {
        assert!(pilot.frames < 6000, "nothing hits a ship that only flies ahead");
        pilot.hold(A, [0, 0], 1);
    }
    assert_eq!(pilot.stage(), "lose");
    assert!(pilot.score() > 0);
    pilot.hold(0, [0, 0], 60);
    pilot.hold(A, [0, 0], 2);
    assert_eq!((pilot.stage(), pilot.score(), pilot.get("hull"), pilot.get("shield")), ("play", 0, 96, 96));
    assert!(pilot.ship()[2] < 5.0);
}

#[test]
fn the_shield_takes_hits_first_and_fills_again() {
    let mut pilot = Pilot::playing(0);
    let hit = |pilot: &mut Pilot, held| {
        let [x, y, z] = pilot.ship();
        pilot.put("grains", "grain", [x, y, z + 12.0], [0.0, 0.0, -1.1]);
        pilot.hold(held, [0, 0], 12);
    };
    hit(&mut pilot, 0);
    assert_eq!((pilot.get("shield"), pilot.get("hull")), (96 - 14, 96));
    // What the shield cannot take goes to the hull.
    pilot.set("shield", 4);
    hit(&mut pilot, 0);
    assert_eq!((pilot.get("shield"), pilot.get("hull")), (0, 96 - 10));
    pilot.hold(0, [0, 0], 60);
    assert_eq!(pilot.get("shield"), 0);
    pilot.hold(0, [0, 0], 140);
    assert!(pilot.get("shield") > 20);
    assert_eq!(pilot.get("hull"), 86);
    // A roll to either side throws the grain back.
    for way in [L, R] {
        let mut pilot = Pilot::playing(0);
        pilot.set("shield", 50);
        pilot.set("shield_wait", 60);
        hit(&mut pilot, way);
        assert_eq!(pilot.get("shield"), 50);
        let shots = pilot.things("shots", 20);
        assert!(shots.iter().any(|shot| shot.kind == "grain_back" && shot.speed[2] > 5.0));
    }
}

#[test]
fn a_missile_finds_its_target() {
    let mut pilot = Pilot::playing(0);
    pilot.hold(0, [0, 0], 20);
    let [x, y, z] = pilot.ship();
    pilot.put("foes", "crystal", [x + 9.0, y + 6.0, z + 130.0], [0.0; 3]);
    pilot.put("foes", "shaker", [x + 14.0, y, z + 130.0], [0.0; 3]);
    let (score, rockets) = (pilot.score(), pilot.get("rockets"));
    pilot.hold(0, [0, 0], 1);
    pilot.hold(B, [0, 0], 1);
    pilot.hold(0, [0, 0], 60);
    assert_eq!(pilot.get("rockets"), rockets - 1);
    assert_eq!(pilot.score(), score + 250);
}

#[test]
fn the_throttle_uses_up_the_boost() {
    let mut pilot = Pilot::playing(0);
    let pace = |pilot: &Pilot| f32::from_bits(pilot.long(pilot.at("pace")));
    let cruise = pace(&pilot);
    pilot.hold(R2, [0, 0], 50);
    assert!(pace(&pilot) > cruise * 1.8);
    assert!(pilot.get("boost") < 50);
    pilot.hold(R2, [0, 0], 150);
    assert!(pace(&pilot) < cruise * 1.2, "it lasts forever");
    pilot.hold(0, [0, 0], 100);
    assert!(pilot.get("boost") > 40);
    pilot.hold(L2, [0, 0], 40);
    assert!(pace(&pilot) < cruise * 0.7);
}

#[test]
fn up_can_climb_or_dive() {
    for dives in [false, true] {
        let mut pilot = Pilot::new();
        pilot.hold(0, [0, 0], 30);
        if dives {
            pilot.hold(Y, [0, 0], 1);
        }
        pilot.start();
        let before = pilot.ship()[1];
        pilot.hold(0, [0, -256], 20);
        assert_eq!(pilot.ship()[1] < before, dives);
    }
}

#[test]
fn the_cross_flies_like_the_stick() {
    let places = [(1 | 8, [0, 0]), (0, [256, -256])].map(|(held, left)| {
        let mut pilot = Pilot::playing(0);
        pilot.hold(held, left, 40);
        pilot.ship()
    });
    assert_eq!(places[0], places[1]);
    assert!(places[0][0] > 5.0);
}

#[test]
fn a_pause_stops_everything() {
    let mut pilot = Pilot::playing(0);
    pilot.hold(START, [0, 0], 1);
    let before = pilot.ship();
    pilot.hold(A, [256, 256], 50);
    assert_eq!(pilot.ship(), before);
    pilot.hold(START, [0, 0], 1);
    pilot.hold(0, [0, 0], 5);
    assert!(pilot.ship()[2] > before[2]);
}

#[test]
fn select_turns_only_the_music_off() {
    let mut pilot = Pilot::playing(0);
    assert_ne!(pilot.long(pilot.at("song")), 0);
    pilot.hold(SELECT, [0, 0], 1);
    assert_eq!(pilot.long(pilot.at("song")), 0);
    pilot.hold(0, [0, 0], 1);
    pilot.hold(SELECT, [0, 0], 1);
    assert_ne!(pilot.long(pilot.at("song")), 0);
}

#[test]
fn the_cockpit_shows_no_ship() {
    let mut pilot = Pilot::playing(0);
    let far = |pilot: &Pilot| pilot.ship()[2] - pilot.numbers(pilot.at("camera"))[2];
    assert!(far(&pilot) > 10.0);
    pilot.hold(X, [0, 0], 1);
    pilot.hold(0, [0, 0], 1);
    assert!(far(&pilot) < 0.0);
}

#[test]
fn the_guns_lock_on_what_is_close_to_the_sights() {
    // Each is so many units beside the line, 130 ahead.
    for (beside, locks) in [(0.0, true), (9.0, true), (24.0, false)] {
        let mut pilot = Pilot::playing(0);
        pilot.hold(0, [0, 0], 20);
        let [x, y, z] = pilot.ship();
        pilot.put("foes", "shaker", [x + beside, y, z + 130.0], [0.0; 3]);
        let score = pilot.score();
        pilot.hold(0, [0, 0], 2);
        assert_eq!(pilot.long(pilot.at("target")), pilot.at("foes"), "a missile follows it at {beside}");
        assert_eq!(pilot.long(pilot.at("lock")) != 0, locks, "{beside}");
        pilot.hold(A, [0, 0], 45);
        assert_eq!(pilot.score() > score, locks, "{beside}");
    }
}

#[test]
fn a_lock_aims_ahead_of_what_flies() {
    let mut pilot = Pilot::playing(0);
    pilot.hold(0, [0, 0], 20);
    let [x, y, z] = pilot.ship();
    for x in [x - 6.0, x - 5.5, x - 5.0] {
        pilot.put("foes", "shaker", [x, y, z + 120.0], [0.0; 3]);
        pilot.hold(0, [0, 0], 1);
    }
    let aim = pilot.numbers(pilot.at("aim"));
    let foe = &pilot.things("foes", 1)[0];
    let off = foe.place[0] - pilot.ship()[0];
    assert!(aim[0] * 120.0 > off + 5.0, "it aims at {aim:?} for a foe at {off}");
}

#[test]
fn voices_sound_while_letters_come() {
    let mut pilot = Pilot::playing_mission(1);
    let (mut spoken, mut silent) = (0, 0);
    while pilot.long(pilot.at("radio_text")) != 0 || spawned(&pilot) < 5 {
        pilot.hold(0, [0, 0], 1);
        if pilot.get("voice_left") > 0 {
            spoken += 1
        } else {
            silent += 1
        }
        assert!(spoken + silent < 500, "somebody never stops talking");
    }
    assert!(spoken > 80 && silent > 10, "{spoken} frames with a voice, {silent} without");
    pilot.hold(0, [0, 0], 10);
    assert_eq!(pilot.get("voice_left"), 0);
}

fn spawned(pilot: &Pilot) -> usize {
    pilot.things("foes", FOES).len()
}

/// How high the hills of the second mission are, from the corners of its map.
fn ground(pilot: &Pilot, [x, _, z]: [f32; 3]) -> f32 {
    let start = pilot.map.labels.iter().find(|(_, _, name)| name == "lake_heights").unwrap().1;
    let at = |i: f32, k: f32| f32::from_bits(pilot.long(start + (k as u32 * 33 + i as u32) * 4));
    let (x, z) = (x / 64.0 + 16.0, z / 64.0 + 16.0);
    let (i, k) = (x.floor(), z.floor());
    let (u, v) = (x - i, z - k);
    let (near, far) = (at(i, k), at(i + 1.0, k + 1.0));
    // The diagonal goes from one of those to the other.
    let height = if u > v {
        let right = at(i + 1.0, k);
        near + (right - near) * u + (far - right) * v
    } else {
        let left = at(i, k + 1.0);
        near + (left - near) * v + (far - left) * u
    };
    height.max(0.0)
}

#[test]
fn the_ship_glides_over_the_hills() {
    let mut pilot = Pilot::playing_mission(1);
    let mut highest = 0f32;
    for start in [[-300.0, 90.0, 0.0], [200.0, 90.0, 300.0], [-700.0, 90.0, 300.0]] {
        pilot.put_ship(start);
        for _ in 0..250 {
            pilot.set("hull", 96);
            pilot.set("shield", 96);
            pilot.hold(0, [0, 256], 1);
            let hill = ground(&pilot, pilot.ship());
            assert!(pilot.ship()[1] > hill + 2.4, "the ship is at {:?}, the ground at {hill}", pilot.ship());
            highest = highest.max(hill);
        }
    }
    assert!(highest > 30.0, "that is only {highest}");
    assert_eq!(pilot.stage(), "play");
}

#[test]
fn the_carrier_repairs_the_ship() {
    let mut pilot = Pilot::playing_mission(1);
    pilot.hold(0, [0, 0], 10);
    pilot.set("hull", 20);
    pilot.set("rockets", 0);
    pilot.hold(0, [0, 0], 5);
    assert_eq!((pilot.get("hull"), pilot.get("rockets")), (20, 0));
    pilot.put_ship([0.0, 20.0, -122.0]);
    pilot.hold(0, [0, 0], 3);
    assert_eq!((pilot.get("hull"), pilot.get("rockets")), (96, 6));
}

#[test]
fn a_mission_lost_in_its_second_part_starts_there_again() {
    let mut pilot = Pilot::playing_mission(1);
    // Go to the end of the script, where it waits for the ship to fly into the shaft.
    let mut at = pilot.long(pilot.at("script"));
    while pilot.word(at) != 20 {
        at += 2;
    }
    pilot.set_long("script", at);
    pilot.set("script_wait", 0);
    pilot.set_long("score", 700);
    pilot.hold(0, [0, 0], 2);
    assert_eq!(pilot.get("open"), 1);
    pilot.set("entered", 1);
    pilot.hold(0, [0, 0], 2);
    assert_eq!(pilot.get("open"), 0);
    pilot.set("shield", 0);
    pilot.set("hull", 0);
    pilot.hold(0, [0, 0], 60);
    assert_eq!(pilot.stage(), "lose");
    pilot.hold(A, [0, 0], 2);
    assert_eq!((pilot.stage(), pilot.get("open"), pilot.get("hull"), pilot.score()), ("play", 0, 96, 700));
}

#[test]
fn a_doughnut_is_solid_around_its_hole() {
    for (off, shield) in [([0.0, 0.0], 96), ([9.0, 4.0], 96), ([16.0, 6.0], 0)] {
        let mut pilot = Pilot::playing_mission(2);
        let [x, y, z] = pilot.ship();
        pilot.put("foes", "donut", [x + off[0], y + off[1], z + 20.0], [0.0; 3]);
        let mut lowest = 96;
        for _ in 0..30 {
            pilot.hold(0, [0, 0], 1);
            lowest = lowest.min(pilot.get("shield"));
        }
        assert_eq!(lowest == 96, shield == 96, "{off:?} away from its middle the shield is {lowest}");
    }
}

#[test]
fn what_the_camera_enters_is_not_drawn() {
    // How long the longest list takes, with a boulder ahead of the camera and beside the ship.
    let time = |ahead: f32| {
        let mut pilot = Pilot::playing_mission(2);
        pilot.hold(0, [0, 0], 10);
        pilot.set("scene_longest", 0);
        let [x, y, z] = pilot.numbers(pilot.at("camera"));
        pilot.put("foes", "boulder", [x + 8.9, y, z + ahead], [0.0; 3]);
        pilot.hold(0, [0, 0], 3);
        pilot.get("scene_longest")
    };
    let [inside, close, away] = [8.0, 16.0, -500.0].map(time);
    assert!(inside <= away + 2 && close > away + 10, "{inside}, {close} and {away} lines");
}

#[test]
fn the_frigate_comes_back_until_its_vents_are_gone() {
    let mut pilot = Pilot::playing_mission(2);
    let no_harm = |pilot: &mut Pilot, frames| {
        for _ in 0..frames {
            pilot.set("shield", 96);
            pilot.set("hull", 96);
            pilot.hold(0, [0, 256], 1);
        }
    };
    pilot.put("foes", "frigate", [0.0, -110.0, 440.0], [0.0; 3]);
    no_harm(&mut pilot, 5);
    assert_eq!(pilot.get("boss_most"), pilot.get("boss_health"));
    let far = |pilot: &Pilot| f32::from_bits(pilot.long(pilot.at("frigate_far")));
    let count = |pilot: &Pilot, kind: &str| pilot.things("foes", FOES).iter().filter(|foe| foe.kind == kind).count();
    assert_eq!((count(&pilot, "vent"), count(&pilot, "tower")), (3, 5));
    pilot.set_long("frigate_far", (-184.5f32).to_bits());
    no_harm(&mut pilot, 2);
    assert!(far(&pilot) > 300.0);
    // Without its vents it breaks, and takes along what stands on it.
    pilot.set("boss_health", 0);
    no_harm(&mut pilot, 200);
    assert_eq!((count(&pilot, "frigate"), count(&pilot, "vent"), count(&pilot, "tower")), (0, 0, 0));
    assert_eq!(pilot.get("boss_most"), 0);
}

/// Both buttons together put whatever is behind the ship in front of it.
#[test]
fn a_barrel_roll_lets_the_tail_fly_past() {
    for (x, y, behind) in [(0.0, 0.0, 30.0), (10.0, 8.0, 60.0), (-40.0, -5.0, 120.0), (60.0, 30.0, 200.0)] {
        for (first, pace) in [(0, 0), (L, R2), (R, L2)] {
            let mut pilot = Pilot::playing_mission(1);
            // Nobody else is there.
            pilot.set("script_wait", 5000);
            pilot.put_ship([0.0, 60.0, 150.0]);
            pilot.hold(pace, [0, 0], 20);
            pilot.put("foes", "hunter", [x, 60.0 + y, pilot.ship()[2] - behind], [0.0; 3]);
            // Its value is how fast it flies.
            let speed = pilot.at("foes") + 52;
            (speed..).zip(1.25f32.to_le_bytes()).for_each(|(address, byte)| pilot.machine.poke(address, byte));
            let hunter = |pilot: &Pilot| {
                let place = pilot.things("foes", 1)[0].place;
                let ship = pilot.ship();
                [0, 1, 2].map(|k| place[k] - ship[k])
            };
            pilot.hold(first, [0, 0], 3);
            pilot.set("boost", 96);
            let before = pilot.ship();
            pilot.hold(L | R, [0, 0], 1);
            let mut highest = 0f32;
            for _ in 0..71 {
                pilot.hold(L | R, [256, 256], 1);
                highest = highest.max(pilot.ship()[1] - before[1]);
            }
            assert!(highest > 12.0, "the circle is {highest} high");
            let ship = pilot.ship();
            assert!((ship[0] - before[0]).abs() < 6.0 && (ship[1] - before[1]).abs() < 2.0, "{before:?} to {ship:?}");
            assert_eq!((pilot.get("shield"), pilot.get("hull")), (96, 96));
            let [x, y, ahead] = hunter(&pilot);
            assert!(x.abs() < 6.0 && y.abs() < 5.0 && (38.0..60.0).contains(&ahead), "{:?}", [x, y, ahead]);
            // There is time to shoot it, and the guns lock on it.
            pilot.hold(0, [0, 0], 30);
            assert_ne!(pilot.long(pilot.at("lock")), 0);
            assert!(hunter(&pilot)[2] > 25.0);
            pilot.hold(A, [0, 0], 60);
            assert_eq!(pilot.score(), 200);
        }
    }
}

#[test]
fn a_barrel_roll_moves_only_what_is_behind() {
    let mut pilot = Pilot::playing_mission(1);
    pilot.set("script_wait", 5000);
    for place in [[0.0, 0.0, 90.0], [100.0, 0.0, -40.0], [0.0, 0.0, -300.0]] {
        pilot.put_ship([0.0, 60.0, 0.0]);
        pilot.put("foes", "hunter", [place[0], 60.0, pilot.ship()[2] + place[2]], [0.0; 3]);
        pilot.set("boost", 96);
        pilot.hold(L | R, [0, 0], 1);
        assert_ne!(pilot.get("barrel_time"), 0);
        assert_eq!(pilot.word(pilot.at("foes") + 58), 0, "it flies past from {place:?}");
        pilot.hold(0, [0, 0], 80);
    }
    // It throws grains back, as the small roll does.
    pilot.set("boost", 96);
    let [x, y, z] = pilot.ship();
    pilot.hold(L | R, [0, 0], 1);
    pilot.put("grains", "grain", [x, y, z + 1.0], [0.0; 3]);
    pilot.hold(0, [0, 0], 1);
    assert!(pilot.things("shots", 20).iter().any(|shot| shot.kind == "grain_back"));
    // There is none on a rail.
    let mut pilot = Pilot::playing(0);
    pilot.hold(L | R, [0, 0], 1);
    assert_eq!(pilot.get("barrel_time"), 0);
    assert_ne!(pilot.get("dodge_time"), 0);
}

#[test]
fn a_barrel_roll_takes_a_full_afterburner() {
    let mut pilot = Pilot::playing_mission(1);
    pilot.hold(0, [0, 0], 10);
    pilot.set("boost", 90);
    pilot.hold(L | R, [0, 0], 1);
    assert_eq!(pilot.get("barrel_time"), 0);
    assert_ne!(pilot.get("dodge_time"), 0, "it should do the small roll");
    pilot.hold(0, [0, 0], 60);
    assert_eq!(pilot.get("boost"), 96);
    pilot.hold(L | R, [0, 0], 1);
    assert_eq!((pilot.get("barrel_time"), pilot.get("boost")), (72, 0));
    // It stays empty for the whole roll, and then takes a while to fill.
    pilot.hold(0, [0, 0], 71);
    assert_eq!((pilot.get("barrel_time"), pilot.get("boost")), (1, 0));
    pilot.hold(0, [0, 0], 100);
    pilot.hold(L | R, [0, 0], 1);
    assert_eq!(pilot.get("barrel_time"), 0);
    pilot.hold(0, [0, 0], 100);
    pilot.hold(L | R, [0, 0], 1);
    assert_eq!(pilot.get("barrel_time"), 72);
}

#[test]
fn tankers_fly_in_a_circle() {
    let mut pilot = Pilot::playing_mission(3);
    let tankers = |pilot: &Pilot| {
        let tankers = pilot.things("foes", FOES).into_iter().filter(|foe| foe.kind == "tanker");
        tankers.map(|foe| foe.place).collect::<Vec<_>>()
    };
    pilot.hold(0, [0, 0], 3);
    let before = tankers(&pilot);
    assert_eq!(before.len(), 4);
    for _ in 0..600 {
        pilot.set("hull", 96);
        pilot.hold(0, [0, 0], 1);
    }
    for (from, to) in before.iter().zip(tankers(&pilot)) {
        let [near, far] = [from, &to].map(|place| place[0].hypot(place[2]));
        assert!((near - 348.0).abs() < 4.0 && (far - 348.0).abs() < 4.0, "{near} and {far} from the middle");
        assert!((to[0] - from[0]).hypot(to[2] - from[2]) > 170.0);
    }
}

#[test]
fn the_baron_rolls_away_and_calls_for_help() {
    let mut pilot = Pilot::playing_mission(3);
    pilot.set("script_wait", 5000);
    pilot.put_ship([0.0, 100.0, 0.0]);
    pilot.put("foes", "baron", [0.0, 100.0, -80.0], [0.0; 3]);
    let speed = pilot.at("foes") + 52;
    (speed..).zip(1.4f32.to_le_bytes()).for_each(|(address, byte)| pilot.machine.poke(address, byte));
    // He flies past a barrel roll like everybody else.
    pilot.set("boost", 96);
    pilot.hold(L | R, [0, 0], 1);
    pilot.hold(0, [0, 0], 72);
    let baron = |pilot: &Pilot| pilot.things("foes", 1)[0].place;
    assert!(baron(&pilot)[2] - pilot.ship()[2] > 38.0);
    assert_eq!((pilot.get("boss_most"), pilot.get("boss_health")), (56, 56));
    // The guns have been on him for a while.
    let mut rolled = false;
    for _ in 0..70 {
        pilot.hold(0, [0, 0], 1);
        rolled |= pilot.get("baron_roll") > 0;
    }
    assert!(rolled);
    let hunters = |pilot: &Pilot| pilot.things("foes", FOES).iter().filter(|foe| foe.kind == "hunter").count();
    let before = hunters(&pilot);
    pilot.set("boss_health", 28);
    pilot.hold(0, [0, 0], 30);
    assert_eq!(hunters(&pilot), before + 2);
}

/// Load a part of a mission, as the script does when the ship flies into it. Its script waits.
fn enter(pilot: &mut Pilot, part: &str) {
    let part = pilot.map.labels.iter().find(|(_, _, name)| name == part).unwrap().1;
    // A script of one command, `enter`, in the place of the last bit, which nothing uses yet.
    let command = pilot.at("bits") + 39 * 68;
    let bytes = [&20u16.to_le_bytes()[..], &part.to_le_bytes()].concat();
    (command..).zip(bytes).for_each(|(address, byte)| pilot.machine.poke(address, byte));
    pilot.set_long("script", command);
    pilot.set("script_wait", 0);
    pilot.set("entered", 1);
    // Copying the ground and the sky takes longer than a frame.
    pilot.hold(0, [0, 0], 5);
    assert_eq!(pilot.long(pilot.at("level")), part);
    pilot.set("script_wait", 5000);
}

#[test]
fn the_other_generators_burn_out() {
    let mut pilot = Pilot::playing_mission(4);
    pilot.hold(0, [0, 0], 3);
    let count = |pilot: &Pilot, kind: &str| pilot.things("foes", FOES).iter().filter(|foe| foe.kind == kind).count();
    assert_eq!(count(&pilot, "mast"), 7);
    pilot.set("script_wait", 5000);
    pilot.hold(0, [0, 0], 60);
    assert_eq!(count(&pilot, "mast"), 7);
    pilot.put("foes", "mouth", [0.0; 3], [0.0; 3]);
    pilot.put_ship([400.0, 60.0, -400.0]);
    pilot.hold(0, [0, 0], 600);
    assert_eq!((count(&pilot, "mast"), count(&pilot, "mouth")), (0, 1));
}

#[test]
fn a_missed_hole_can_be_tried_again() {
    let mut pilot = Pilot::playing_mission(4);
    enter(&mut pilot, "cellar_trench");
    pilot.put("foes", "wall", [0.0, 0.0, 430.0], [0.0; 3]);
    pilot.hold(0, [0, 0], 2);
    assert_eq!((pilot.get("boss_most"), pilot.get("boss_health")), (120, 120));
    pilot.set("boss_health", 50);
    let wall = |pilot: &Pilot| {
        let wall = pilot.things("foes", FOES).into_iter().find(|foe| foe.kind == "wall").unwrap();
        wall.place[2] - pilot.ship()[2]
    };
    let mut before = wall(&pilot);
    let mut frames = 0;
    while wall(&pilot) <= before {
        before = wall(&pilot);
        pilot.set("hull", 96);
        pilot.hold(0, [0, 0], 1);
        frames += 1;
        assert!(frames < 500, "the ship flies into the wall");
    }
    assert!(before > 40.0 && wall(&pilot) > 400.0, "from {before} to {}", wall(&pilot));
    assert_eq!(pilot.get("boss_health"), 50);
    // Without it, the wall breaks and the ship is through.
    pilot.set("boss_health", 0);
    pilot.hold(0, [0, 0], 200);
    assert_eq!((pilot.get("entered"), pilot.get("boss_most")), (1, 0));
}
