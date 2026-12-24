//! Checks `games/2/squadron.asm`: that every picture is ready in time, that the rules hold, and that a
//! round can be won. A small pilot in this file reads the game's memory to decide where to fly.

use slime_asm::{Map, assemble};
use slime_core2::input::Pad;
use slime_core2::memory::SPRITES;
use slime_core2::{Cart, Machine};

const UP: u16 = 1;
const A: u16 = 16;
const B: u16 = 32;
const START: u16 = 1024;
const SELECT: u16 = 2048;

// The pools of objects, as in `objects.asm`.
const OBJECT_SIZE: u32 = 48;
const STARS: u32 = 48;
const PRIZES: u32 = 4;
const SHOTS: u32 = 48;
const FOES: u32 = 24;
const EFFECTS: u32 = 160;
const GRAINS: u32 = 128;
const FIRST_FOE: u32 = PRIZES + SHOTS;
const SHIP: u32 = FIRST_FOE + FOES + 1;
const FIRST_GRAIN: u32 = SHIP + 1 + EFFECTS;
const OBJECTS: u32 = FIRST_GRAIN + GRAINS;

struct Pilot {
    machine: Machine,
    map: Map,
    /// Every change of the pad, and the frame it took effect.
    changes: Vec<(u64, Pad)>,
    frames: u64,
    /// The loudest sample so far.
    loudest: u16,
    /// The songs that have played, in order.
    songs: Vec<String>,
}

struct Object {
    x: i32,
    y: i32,
    vx: f32,
    vy: f32,
}

impl Pilot {
    /// Turn the console on.
    fn new() -> Pilot {
        let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../../games/2/squadron.asm");
        let output = assemble(path, &|path: &str| std::fs::read(path).map_err(|error| error.to_string()))
            .unwrap_or_else(|errors| {
                panic!("{}", errors.iter().map(ToString::to_string).collect::<Vec<_>>().join("\n"))
            });
        let machine = Machine::new(Cart::load(output.rom).unwrap());
        Pilot { machine, map: output.map, changes: vec![(0, Pad::default())], frames: 0, loudest: 0, songs: vec![] }
    }

    /// Start a game after some frames on the title. The wait decides the random numbers.
    fn playing(wait: u64) -> Pilot {
        let mut pilot = Pilot::new();
        pilot.hold(0, [0, 0], 30 + wait);
        pilot.hold(START, [0, 0], 2);
        pilot.hold(0, [0, 0], 1);
        assert_eq!(pilot.get("lives"), 3);
        pilot
    }

    /// Do one thing for some frames. The game must get a new picture ready in each of them.
    fn hold(&mut self, held: u16, left: [i16; 2], frames: u64) {
        let pad = Pad { held, left, right: [0, 0] };
        if self.changes.last().unwrap().1 != pad {
            self.changes.push((self.frames, pad));
        }
        self.machine.set_pad(0, Some(pad));
        for _ in 0..frames {
            let before = self.get("scene_time");
            self.machine.run_frames(1).unwrap_or_else(|report| panic!("frame {}: {report}", self.frames));
            self.frames += 1;
            let sound = self.machine.take_samples();
            let loudest = sound.iter().flatten().map(|sample| sample.unsigned_abs()).max();
            self.loudest = self.loudest.max(loudest.unwrap());
            let song = self.long("song");
            let label = |(_, address, name): &&(u8, u32, String)| *address == song && name.ends_with("_song");
            let song = self.map.labels.iter().find(label).map_or("none".into(), |(_, _, name)| name.clone());
            if self.songs.last() != Some(&song) {
                self.songs.push(song);
            }
            // The game counts its pictures, unless it is paused.
            let missed = self.get("scene_time") == before && self.get("paused") == 0;
            assert!(!missed || self.frames < 3, "frame {} is not ready in time", self.frames);
        }
    }

    /// What was done, in the form that `slime run --input` reads.
    fn script(&self) -> String {
        let mut script = String::new();
        for pair in self.changes.windows(2) {
            let ((_, before), (frame, now)) = (pair[0], pair[1]);
            script += &format!("{frame} port1");
            for (button, name) in [(A, "a"), (B, "b"), (START, "start")] {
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

    fn set_word(&mut self, address: u32, value: u16) {
        (address..).zip(value.to_le_bytes()).for_each(|(address, byte)| self.machine.poke(address, byte));
    }

    fn get(&self, name: &str) -> u16 {
        self.word(self.map.variable(name).unwrap())
    }

    fn set(&mut self, name: &str, value: u16) {
        self.set_word(self.map.variable(name).unwrap(), value);
    }

    fn long(&self, name: &str) -> u32 {
        let address = self.map.variable(name).unwrap();
        u32::from(self.word(address)) | u32::from(self.word(address + 2)) << 16
    }

    fn score(&self) -> u32 {
        self.long("score")
    }

    fn object(&self, number: u32) -> Option<Object> {
        let start = self.map.variable("objects").unwrap() + number * OBJECT_SIZE;
        let long = |at: u32| (u32::from(self.word(start + at)) | u32::from(self.word(start + at + 2)) << 16) as i32;
        let speed = |at: u32| long(at) as f32 / 65536.0;
        (self.word(start + 16) != 0).then(|| Object { x: long(0) >> 16, y: long(4) >> 16, vx: speed(8), vy: speed(12) })
    }

    /// Fly for one frame: away from what is about to hit, and otherwise to the height of a foe.
    fn fly(&mut self) {
        let Some(ship) = self.object(SHIP) else { return self.hold(A, [0, 0], 1) };
        let dangers: Vec<(Object, [f32; 2])> = (FIRST_FOE..FIRST_FOE + FOES)
            .map(|number| (number, if number == FIRST_FOE && self.fights_mill() { [60.0, 74.0] } else { [36.0, 34.0] }))
            .chain((FIRST_GRAIN..OBJECTS).map(|number| (number, [20.0, 16.0])))
            .filter_map(|(number, reach)| Some((self.object(number)?, reach)))
            .collect();
        let foe = (FIRST_FOE..FIRST_FOE + FOES)
            .filter_map(|number| self.object(number))
            .filter(|foe| foe.x > ship.x + 40 && foe.x < 330)
            .min_by_key(|foe| (foe.y - ship.y).abs() + foe.x / 4);
        let prize = (0..PRIZES).find_map(|number| self.object(number));
        let (goal_x, goal_y) = match (&prize, &foe) {
            (Some(prize), _) if prize.x < 300 => (prize.x, prize.y),
            (_, Some(foe)) => (70, foe.y - 6),
            _ => (70, 112),
        };
        let mut best = (f32::MAX, [0, 0]);
        for step in 0..17 {
            let angle = step as f32 * std::f32::consts::TAU / 8.0;
            let push = [0.0, 256.0, 110.0][(step as usize).div_ceil(8)];
            let left = [(angle.cos() * push) as i16, (angle.sin() * push) as i16];
            let mut cost = 0.0;
            for (danger, [across, down]) in &dangers {
                for frame in [2.0, 6.0, 10.0, 15.0, 21.0, 28.0] {
                    let at = |place: i32, push: i16, low: f32, high: f32| {
                        (place as f32 + f32::from(push) / 256.0 * 2.73 * frame).clamp(low, high)
                    };
                    let x = danger.x as f32 + danger.vx * frame - at(ship.x, left[0], 30.0, 296.0);
                    let y = danger.y as f32 + danger.vy * frame - at(ship.y, left[1], 26.0, 208.0);
                    if x.abs() < *across && y.abs() < *down {
                        cost += (40.0 - frame) * (2.0 - (x / across).abs() - (y / down).abs() + 0.3) * 20.0;
                    }
                }
            }
            let ahead = |place: i32, push: i16| place as f32 + f32::from(push) / 256.0 * 20.0;
            cost += (ahead(ship.y, left[1]) - goal_y as f32).abs();
            cost += (ahead(ship.x, left[0]) - goal_x as f32).abs() * 0.6;
            if cost < best.0 {
                best = (cost, left);
            }
        }
        // A bomb is for when there is no way out.
        let bomb = if best.0 > 900.0 && self.get("safe") == 0 && self.frames.is_multiple_of(2) { B } else { 0 };
        self.hold(A | bomb, best.1, 1);
    }

    fn fights_mill(&self) -> bool {
        self.object(FIRST_FOE + 1).is_some_and(|crank| crank.vx == 0.0) && self.get("mill_health") > 0
    }
}

#[test]
fn a_round_can_be_won() {
    let mut pilot = Pilot::playing(0);
    while pilot.get("round") == 0 {
        pilot.fly();
        assert!(pilot.get("lives") > 0, "lost at frame {} with {} points", pilot.frames, pilot.score());
        assert!(pilot.frames < 60 * 300, "still in the first round after 5 minutes");
    }
    assert!(pilot.score() > 30_000, "{}", pilot.score());
    assert_eq!(pilot.songs, ["title_song", "stage_song", "mill_song", "won_song", "stage_song"]);
    // Loud, but never cut off at the limit.
    assert!((16_000..32_000).contains(&pilot.loudest), "{}", pilot.loudest);
    if let Ok(path) = std::env::var("SQUADRON_INPUT") {
        std::fs::write(path, pilot.script()).unwrap();
        println!("{} frames, {} points", pilot.frames, pilot.score());
    }
}

/// Nobody flies this ship, so the salt takes every life. The score is still there after the console was
/// off.
#[test]
fn a_game_ends_and_the_best_score_stays() {
    let mut pilot = Pilot::playing(0);
    let mut lives = vec![3];
    while pilot.get("lives") > 0 {
        pilot.hold(A, [0, 0], 1);
        if pilot.get("lives") != lives[lives.len() - 1] {
            lives.push(pilot.get("lives"));
        }
        assert!(pilot.frames < 60 * 120, "{lives:?} after 2 minutes");
    }
    assert_eq!(lives, [3, 2, 1, 0]);
    pilot.hold(0, [0, 0], 500);
    let (score, best) = (pilot.score(), pilot.long("best"));
    assert!(score > 0);
    assert_eq!(best, score);
    assert_eq!(pilot.songs, ["title_song", "stage_song", "lost_song", "title_song"]);

    let mut again = Pilot::new();
    again.machine.load_save(pilot.machine.save());
    again.hold(0, [0, 0], 10);
    assert_eq!(again.long("best"), score);
}

#[test]
fn the_cross_flies_like_the_stick() {
    let ways = [(UP, [0, 0]), (0, [0, -256])].map(|(held, left)| {
        let mut pilot = Pilot::playing(0);
        pilot.hold(0, [0, 0], 60);
        let before = pilot.object(SHIP).unwrap().y;
        pilot.hold(held, left, 20);
        before - pilot.object(SHIP).unwrap().y
    });
    assert_eq!(ways, [55, 55]);
}

#[test]
fn a_pause_stops_everything() {
    let mut pilot = Pilot::playing(0);
    pilot.hold(A, [0, 0], 300);
    let sky = |pilot: &Pilot| {
        let start = pilot.map.variable("objects").unwrap();
        (0..OBJECTS * OBJECT_SIZE).map(|at| pilot.machine.peek(start + at).unwrap()).collect::<Vec<_>>()
    };
    pilot.hold(START, [0, 0], 1);
    let before = sky(&pilot);
    pilot.hold(A, [256, 0], 60);
    assert!(sky(&pilot) == before);
    pilot.hold(START, [0, 0], 1);
    pilot.hold(0, [0, 0], 5);
    assert!(sky(&pilot) != before);
}

/// Fill every pool with copies of what is flying, so that nothing is left out of the work of a frame.
/// Then drop a bomb on all of it.
#[test]
fn a_full_sky_is_ready_in_time() {
    /// `foe_shaker - foe_types` in `foes.asm`.
    const SHAKER: u16 = 4 * 26;
    let mut pilot = Pilot::playing(0);
    let start = pilot.map.variable("objects").unwrap();
    let pools = [(PRIZES, SHOTS), (FIRST_FOE, FOES), (SHIP + 1, EFFECTS), (FIRST_GRAIN, GRAINS)];
    let models = loop {
        pilot.fly();
        assert!(pilot.frames < 6000);
        let models = pools.map(|(first, count)| {
            (first..first + count).find(|number| match pilot.word(start + number * OBJECT_SIZE + 16) {
                0 => false,
                kind => first != FIRST_FOE || kind == SHAKER,
            })
        });
        if let [Some(shot), Some(foe), Some(effect), Some(grain)] = models {
            break [shot, foe, effect, grain];
        }
    };
    for ((first, count), model) in pools.into_iter().zip(models) {
        let model: Vec<u8> =
            (0..OBJECT_SIZE).map(|at| pilot.machine.peek(start + model * OBJECT_SIZE + at).unwrap()).collect();
        for number in 0..count {
            let object = start + (first + number) * OBJECT_SIZE;
            (object..).zip(&model).for_each(|(address, byte)| pilot.machine.poke(address, *byte));
            // Along the bottom or on the right, where the ship is not.
            let place = if first == FIRST_FOE { [230 + number as u16 * 3, 60 + number as u16 * 5] } else { [100, 230] };
            pilot.set_word(object + 2, place[0]);
            pilot.set_word(object + 6, place[1]);
            for speed in [8, 10, 12, 14] {
                pilot.set_word(object + speed, 0);
            }
            pilot.set_word(object + 36, 500); // health, so that no foe goes
        }
    }
    pilot.set("safe", 0);
    pilot.set("bombs", 1);
    let alive = |pilot: &Pilot, (first, count): (u32, u32)| {
        (first..first + count).filter(|number| pilot.object(*number).is_some()).count() as u32
    };
    pilot.hold(A, [0, 0], 3);
    assert_eq!(pools.map(|pool| alive(&pilot, pool)), [SHOTS, FOES, EFFECTS, GRAINS]);
    pilot.hold(A | B, [0, 0], 1);
    assert_eq!(pilot.get("bombs"), 0);
    assert_eq!(alive(&pilot, pools[3]), 0, "a bomb dissolves the salt");
    pilot.hold(A, [0, 0], 30);
}

/// Put a grain at each place around the core. Only those within 7 pixels of it break the ship, and the
/// screen shows the core where it really is.
#[test]
fn only_the_core_can_be_hit() {
    let mut pilot = Pilot::playing(0);
    // Until the ship has flown in. The first foes are still far away then.
    pilot.hold(0, [0, 0], 45);
    let objects = pilot.map.variable("objects").unwrap();
    let [ship_kind, grain] = [SHIP * OBJECT_SIZE + 16, FIRST_GRAIN * OBJECT_SIZE].map(|at| objects + at);
    let around = (-12..=12).step_by(3).flat_map(|x| (-12..=12).step_by(3).map(move |y| (x, y)));
    // On the nose and on a fin.
    for (x, y) in around.chain([(30, 0), (-10, -16), (-10, 14)]) {
        for (name, value) in [("safe", 0), ("lives", 3)] {
            pilot.set(name, value);
        }
        pilot.set_word(ship_kind, 1);
        let core = ["core_x", "core_y"].map(|name| i32::from(pilot.get(name)));
        let ship = pilot.object(SHIP).unwrap();
        assert_eq!(core, [ship.x - 7, ship.y + 2]);
        // The scale and the alpha are 256.
        for (field, value) in [(2, core[0] + x), (6, core[1] + y), (16, 1), (22, 256), (24, 256), (28, 256)] {
            pilot.set_word(grain + field, value as u16);
        }
        pilot.hold(0, [0, 0], 1);
        assert_eq!(pilot.object(SHIP).is_none(), x * x + y * y <= 49, "a grain {x}, {y} from the core");
        // The last sprite is the core, 12 pixels wide.
        let sprite = SPRITES + (STARS + OBJECTS + 14) * 32;
        if pilot.object(SHIP).is_some() {
            pilot.hold(0, [0, 0], 1);
            assert_eq!([0, 2].map(|at| i32::from(pilot.word(sprite + at)) + 6), core);
        }
        pilot.set_word(grain + 16, 0);
    }
}

#[test]
fn select_turns_only_the_music_off() {
    let mut pilot = Pilot::playing(0);
    pilot.hold(SELECT, [0, 0], 1);
    // The last notes and their echo end.
    pilot.hold(0, [0, 0], 240);
    pilot.loudest = 0;
    pilot.hold(0, [0, 0], 5);
    assert_eq!((pilot.songs.last().unwrap().as_str(), pilot.loudest / 64), ("none", 0));
    pilot.hold(A, [0, 0], 10);
    assert!(pilot.loudest > 500, "a shot is only {}", pilot.loudest);
    // On again, with what would play now.
    pilot.hold(SELECT, [0, 0], 1);
    pilot.hold(0, [0, 0], 1);
    assert_eq!(pilot.songs.last().unwrap(), "stage_song");
}

/// Otherwise the voices would drift apart when a song repeats.
#[test]
fn every_voice_of_a_song_is_equally_long() {
    let pilot = Pilot::new();
    let long = |at: u32| u32::from(pilot.word(at)) | u32::from(pilot.word(at + 2)) << 16;
    let label = |name: &str| pilot.map.labels.iter().find(|(_, _, label)| label == name).unwrap().1;
    // The steps of a list of patterns, and where it goes on.
    let steps = |list: u32| {
        let (mut at, mut steps) = (list, 0);
        while long(at) != 0 {
            let notes = (long(at)..).step_by(2).map(|note| u32::from(pilot.machine.peek(note + 1).unwrap()));
            steps += notes.take_while(|length| *length > 0).sum::<u32>();
            at += 4;
        }
        (steps, long(at + 4))
    };
    for name in ["title_song", "stage_song", "mill_song", "won_song", "lost_song"] {
        let song = label(name);
        let voices = u32::from(pilot.word(song + 2));
        let lists = (0..voices).map(|voice| long(song + 12 + voice * 16 + 12)).chain([long(song + 4)]);
        let lists: Vec<_> = lists.filter(|list| *list != 0).map(|list| (list, steps(list))).collect();
        let repeats = lists.iter().any(|(_, (_, next))| *next != label("silence"));
        // Bars of 16 steps, and as long as the longest or a part of it.
        let longest = lists.iter().map(|(_, (steps, _))| *steps).max().unwrap();
        for (list, (length, next)) in &lists {
            assert_eq!(length % 16, 0, "{name}: a list of {length} steps");
            if repeats {
                assert_ne!(*next, label("silence"), "{name}: a voice that ends");
                let around = steps(*next).0;
                assert_eq!(longest % around, longest % steps(lists[0].1.1).0, "{name}: {around} steps");
                assert_eq!((longest - length) % around, 0, "{name}: {length} of {longest}, then {around}");
                assert!(*next >= *list, "{name}: a list that goes on in another");
            }
        }
    }
}
