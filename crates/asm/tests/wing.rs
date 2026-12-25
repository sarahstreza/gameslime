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
        Pilot { machine, map: output.map, changes: vec![(0, Pad::default())], frames: 0, loudest: 0 }
    }

    /// Begin the first mission after some frames on the title. The wait decides the random numbers.
    fn playing(wait: u64) -> Pilot {
        let mut pilot = Pilot::new();
        pilot.hold(0, [0, 0], 30 + wait);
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
            for (button, name) in [(A, "a"), (B, "b"), (R, "r"), (START, "start"), (R2, "r2")] {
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

    /// Fly for one frame: around what is in the way, to rings, and at what can be shot.
    fn fly(&mut self) {
        let ship = self.ship();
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
        let goal = goal.or_else(target).map_or([0.0, 10.0], |foe| {
            let time = ahead(foe) / 8.0;
            [foe.place[0].clamp(-19.0, 19.0) + foe.speed[0] * time, foe.place[1].clamp(3.0, 22.0) + foe.speed[1] * time]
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
                place = [place[0].clamp(-21.0, 21.0), place[1].clamp(2.0, 24.0)];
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

/// The pilot flies them all. `SAVE_INPUT` names a file to keep what it did.
#[test]
fn every_mission_can_be_won() {
    let mut pilot = Pilot::playing(0);
    let missions = pilot.missions().len();
    for mission in 0..missions {
        let begin = pilot.frames;
        while pilot.stage() == "play" {
            pilot.fly();
            assert!(pilot.frames - begin < 12_000, "mission {} does not end", mission + 1);
        }
        assert_eq!(pilot.stage(), "win", "mission {}", mission + 1);
        assert_eq!(pilot.long(pilot.at("best")), pilot.score());
        pilot.hold(0, [0, 0], 100);
        if mission + 1 < missions {
            pilot.start();
        }
    }
    assert!(pilot.score() > 5000, "score {}", pilot.score());
    // The last seconds of a list are kept for harder scenes, and the sound for louder ones.
    assert!((100..=290).contains(&pilot.get("scene_longest")), "a list takes {} lines", pilot.get("scene_longest"));
    assert!((4000..32_000).contains(&pilot.loudest), "the loudest sample is {}", pilot.loudest);
    if let Ok(file) = std::env::var("SAVE_INPUT") {
        std::fs::write(file, pilot.script()).unwrap();
    }
    // After the last mission comes the title.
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
        let (mut waits, mut foes) = (0, 0);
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
                    assert!(pilot.word(at + 2) < 4);
                    fits(&text(pilot.long(at + 4)));
                }
                12 => assert!(pilot.label(pilot.long(at + 2)).ends_with("_song")),
                14 => break,
                2 | 8 | 10 => {}
                _ => panic!("{name}: {code} is no command"),
            }
            at += [6, 4, 22, 8, 2, 4, 6][usize::from(code / 2)];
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
    pilot.hold(A, [0, 0], 1);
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
