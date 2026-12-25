//! Checks `games/2/airlines.asm`: that every picture is ready in time, that the Sessile flies as such a
//! plane does, and that one can take off, land and crash. A small pilot in this file reads the game's
//! memory to decide what to do with the sticks.

use slime_asm::{Map, assemble};
use slime_core2::input::Pad;
use slime_core2::memory::VIDEO;
use slime_core2::{Cart, Machine};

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
const SELECT: u16 = 2048;
const L2: u16 = 4096;
const R2: u16 = 8192;

const FOOT: f32 = 0.3048;
/// Degrees in one step of a longitude or a latitude.
const STEP: f64 = 360.0 / 4_294_967_296.0;

/// Bytes for each airport in its pack.
const PORT_SIZE: u32 = 96;

/// The map of the letters.
const TEXT: u32 = VIDEO + 0x1F_4000;

struct Pilot {
    machine: Machine,
    map: Map,
    /// Every change of the pad, and the frame it took effect.
    changes: Vec<(u64, Pad)>,
    frames: u64,
}

impl Pilot {
    /// Turn the console on.
    fn new() -> Pilot {
        let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../../games/2/airlines.asm");
        let output = assemble(path, &|path: &str| std::fs::read(path).map_err(|error| error.to_string()))
            .unwrap_or_else(|errors| {
                panic!("{}", errors.iter().map(ToString::to_string).collect::<Vec<_>>().join("\n"))
            });
        let machine = Machine::new(Cart::load(output.rom).unwrap());
        Pilot { machine, map: output.map, changes: vec![(0, Pad::default())], frames: 0 }
    }

    /// Begin a flight: 0 is ready to take off, and 1 in the air, about to land.
    fn flying(start: u16, helped: u16) -> Pilot {
        let mut pilot = Pilot::new();
        pilot.hold(0, [0, 0], 20);
        pilot.press(START);
        assert_eq!(pilot.stage(), "menu");
        // From where it starts down to the third and the sixth line.
        pilot.press(DOWN);
        pilot.press(DOWN);
        if start == 1 {
            pilot.press(RIGHT);
        }
        for _ in 0..3 {
            pilot.press(DOWN);
        }
        if helped == 0 {
            pilot.press(LEFT);
        }
        assert_eq!([pilot.get("start_chosen"), pilot.get("helped")], [start, helped]);
        pilot.press(A);
        assert_eq!(pilot.stage(), "play");
        pilot
    }

    fn press(&mut self, button: u16) {
        self.hold(button, [0, 0], 4);
        self.hold(0, [0, 0], 8);
    }

    /// Do one thing for some frames.
    fn hold(&mut self, held: u16, left: [i16; 2], frames: u64) {
        let pad = Pad { held, left, right: [0, 0] };
        if self.changes.last().unwrap().1 != pad {
            self.changes.push((self.frames, pad));
        }
        self.machine.set_pad(0, Some(pad));
        for _ in 0..frames {
            self.machine.run_frames(1).unwrap_or_else(|report| panic!("frame {}: {report}", self.frames));
            self.machine.take_samples();
            self.frames += 1;
        }
    }

    /// What was done, in the form that `slime run --input` reads.
    fn script(&self) -> String {
        let mut script = String::new();
        for pair in self.changes.windows(2) {
            let ((_, before), (frame, now)) = (pair[0], pair[1]);
            script += &format!("{frame} port1");
            let names = ["up", "down", "left", "right", "a", "b", "x", "y", "l", "r", "start", "select", "l2", "r2"];
            for (bit, name) in names.into_iter().enumerate() {
                let button = 1 << bit;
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

    fn at(&self, name: &str) -> u32 {
        self.map.variable(name).unwrap_or_else(|| panic!("there is no variable {name}"))
    }

    fn get(&self, name: &str) -> u16 {
        self.word(self.at(name))
    }

    fn number(&self, name: &str) -> f32 {
        self.number_at(name, 0)
    }

    /// The number so many bytes after the start of a variable.
    fn number_at(&self, name: &str, offset: u32) -> f32 {
        f32::from_bits(self.long(self.at(name) + offset))
    }

    fn set(&mut self, name: &str, value: u16) {
        (self.at(name)..).zip(value.to_le_bytes()).for_each(|(address, byte)| self.machine.poke(address, byte));
    }

    /// Some letters on the screen.
    fn shown(&self, row: u32, column: u32, letters: u32) -> String {
        let tile = |at| self.word(TEXT + (row * 64 + column + at) * 4) as u8;
        (0..letters).map(|at| if tile(at) == 0 { ' ' } else { char::from(tile(at)) }).collect()
    }

    fn set_number(&mut self, name: &str, value: f32) {
        (self.at(name)..).zip(value.to_le_bytes()).for_each(|(address, byte)| self.machine.poke(address, byte));
    }

    /// Start the flight again, at a time and in a weather by their numbers in the menu.
    fn again(&mut self, time: u16, weather: u16) {
        self.set("time_chosen", time);
        self.set("weather_chosen", weather);
        self.press(START);
        self.press(A);
        assert_eq!([self.stage(), &self.broken()], ["play", ""]);
    }

    fn stage(&self) -> &str {
        let address = self.long(self.at("stage"));
        self.map.labels.iter().find(|(_, at, _)| *at == address).map_or("", |(_, _, name)| name)
    }

    /// One of the texts in ROM.
    fn text(&self, address: u32) -> String {
        (address..).map(|at| self.machine.peek(at).unwrap()).take_while(|byte| *byte != 0).map(char::from).collect()
    }

    /// Meters from the wheels to the ground.
    fn height(&self) -> f32 {
        self.number("above_ground") - 1.3
    }

    /// Where the plane is from the middle of the chosen runway: meters ahead of it and to its right, for who
    /// lands there.
    fn on_course(&self) -> [f32; 2] {
        let strip = self.strip();
        let away = |name, at| self.long(self.at(name)).wrapping_sub(self.long(strip + at)).cast_signed() as f64 * STEP;
        let latitude = f64::from(self.long(strip + 4).cast_signed()) * STEP;
        let north = away("lat", 4) * 111_194.0;
        let east = away("lon", 0) * 111_194.0 * latitude.to_radians().cos();
        let (sin, cos) = self.course().sin_cos();
        [(east * sin + north * cos) as f32, (east * cos - north * sin) as f32]
    }

    /// Push the stick so that the nose goes to an angle and the wings to a bank, both in radians, and set the
    /// power for a speed.
    fn steer(&mut self, up: f32, bank: f32, power: f32, frames: u64) {
        let push = |by: f32| (by * 256.0).clamp(-256.0, 256.0) as i16;
        let y = push((up - self.number("pitch_now")) * 5.0 - self.number("spin_pitch") * 1.5);
        let x = push((bank - self.number("roll_now")) * 1.6 - self.number("spin_roll") * 0.5);
        let throttle = self.number("throttle");
        let levers = if throttle < power - 0.02 {
            R2
        } else if throttle > power + 0.02 {
            L2
        } else {
            0
        };
        // A stick this close to its middle does nothing.
        let quiet = |by: i16| if by.abs() < 24 { 0 } else { by };
        self.hold(levers, [quiet(x), quiet(y)], frames);
    }

    /// Take off, and climb to a height in meters.
    fn climb_to(&mut self, height: f32) {
        while self.number("knots") < 55.0 {
            self.steer(0.0, 0.0, 1.0, 4);
            assert!(self.frames < 4_000, "it does not get fast enough: {} knots", self.number("knots"));
        }
        while self.height() < height {
            let up = (0.11 + (self.number("knots") - 74.0) * 0.012).clamp(0.02, 0.2);
            self.steer(up, 0.0, 1.0, 4);
            assert!(self.frames < 9_000, "it does not climb: {} m", self.height());
        }
    }

    /// Follow the glide path down to the runway, land and brake until the plane stands.
    fn land(&mut self) {
        // The lamps are for touching down 300 m behind the start of the runway.
        let half = f32::from_bits(self.long(self.strip() + 8)) - 300.0;
        while self.get("wheels_down") == 0 {
            let [ahead, right] = self.on_course();
            let to_go = -ahead - half;
            let path = (to_go * 0.0524).max(0.0);
            let height = self.height();
            let speed = self.number("speed_y");
            let (sink, power) = if height > 7.0 {
                let knots = self.number("knots");
                (-1.75 + ((path - height) * 0.12).clamp(-1.5, 1.5), 0.32 + (66.0 - knots) * 0.04)
            } else {
                (-0.35 - height * 0.22, 0.0)
            };
            let up = (0.03 + (sink - speed) * 0.05).clamp(-0.08, 0.16);
            let drift = self.drift();
            let bank = (-right * 0.01 - drift * 0.1).clamp(-0.3, 0.3);
            self.steer(up, bank, power.clamp(0.0, 1.0), 4);
            assert!(self.frames < 12_000, "it never comes down: {height} m, {to_go} m to go");
            assert_eq!(self.broken(), "");
        }
        while self.number("speed_x").hypot(self.number("speed_z")) > 1.0 {
            self.hold(A, [0, 0], 4);
            assert!(self.frames < 14_000, "it does not stop");
        }
        self.hold(0, [0, 0], 8);
    }

    /// Meters a second to the right of the runway's direction.
    fn drift(&self) -> f32 {
        let (sin, cos) = (self.course() as f32).sin_cos();
        self.number("speed_x") * cos - self.number("speed_z") * sin
    }

    /// The record of the chosen runway.
    fn strip(&self) -> u32 {
        self.port() - self.port_offset() + self.long(self.port() + 16) + u32::from(self.get("strip_chosen") / 2) * 32
    }

    /// The record of the chosen airport.
    fn port(&self) -> u32 {
        self.long(self.at("ports")) + self.port_offset()
    }

    fn port_offset(&self) -> u32 {
        24 + u32::from(self.get("port_chosen")) * PORT_SIZE
    }

    /// Where one lands on the chosen end of the runway, in radians from true north.
    fn course(&self) -> f64 {
        let turned = f64::from(self.word(self.strip() + 16)) / 65_536.0 + f64::from(self.get("strip_chosen") % 2) / 2.0;
        turned * std::f64::consts::TAU
    }

    fn broken(&self) -> String {
        match self.long(self.at("broken")) {
            0 => String::new(),
            text => self.text(text),
        }
    }
}

/// What a list may take of the 640 lines that a picture has.
const LINES: u16 = 625;

#[test]
fn it_takes_off_and_every_picture_is_in_time() {
    let mut pilot = Pilot::flying(0, 1);
    pilot.hold(0, [0, 0], 60);
    pilot.set("late", 0);
    pilot.climb_to(300.0);
    let climb = pilot.number("climb_shown") / FOOT * 60.0;
    assert!((550.0..950.0).contains(&climb), "it climbs {climb} feet a minute, and the real one 720");
    // Around in a circle, to see everything. It stays as high as it was.
    let height = pilot.number("plane_y");
    for _ in 0..500 {
        let up = 0.02 + (height - pilot.number("plane_y")) * 0.004 - pilot.number("speed_y") * 0.01;
        pilot.steer(up, 0.5, 0.75, 4);
        assert!((pilot.number("plane_y") - height).abs() < 60.0, "it does not keep its height in a turn");
    }
    assert!(pilot.get("longest_list") < LINES, "a picture takes {} lines", pilot.get("longest_list"));
    assert_eq!(pilot.get("late"), 0);
}

#[test]
fn it_lands_and_the_logbook_keeps_it() {
    let mut pilot = Pilot::flying(1, 1);
    pilot.hold(0, [0, 0], 60);
    pilot.set("late", 0);
    pilot.land();
    if let Ok(path) = std::env::var("AIRLINES_INPUT") {
        std::fs::write(path, pilot.script()).unwrap();
    }
    assert_eq!(pilot.stage(), "play");
    assert_ne!(pilot.long(pilot.at("strip_found")), 0, "it is not on the runway");
    let [sink, past, aside] = ["worst_touch", "strip_past", "strip_aside"].map(|name| pilot.number(name));
    assert!((1.0..480.0).contains(&sink), "it came down with {sink} feet a minute");
    assert!((50.0..700.0).contains(&past), "it touched {past} m behind the start of the runway");
    assert!(aside < 8.0, "it touched {aside} m from the middle");
    assert_eq!(pilot.get("late"), 0);
    // It is in save RAM.
    let landings = u16::from_le_bytes([8, 9].map(|at| pilot.machine.save()[at]));
    assert_eq!([landings, pilot.get("landings")], [1, 1]);
}

#[test]
fn what_was_chosen_is_still_there_the_next_time() {
    let mut pilot = Pilot::new();
    pilot.hold(0, [0, 0], 20);
    pilot.press(START);
    // Another airport, the other end of its runway, in the air, at sunset, without clouds, and no help.
    for _ in 0..6 {
        pilot.press(RIGHT);
        pilot.press(DOWN);
    }
    let names = ["port_chosen", "strip_chosen", "start_chosen", "time_chosen", "weather_chosen", "helped"];
    let chosen = names.map(|name| pilot.get(name));
    assert_eq!(chosen[1..], [1, 1, 1, 1, 0]);
    pilot.press(A);
    assert_eq!(pilot.stage(), "play");
    let mut again = Pilot::new();
    assert_ne!(again.get("port_chosen"), chosen[0]);
    again.machine.load_save(pilot.machine.save());
    again.hold(0, [0, 0], 20);
    assert_eq!(again.stage(), "title");
    assert_eq!(names.map(|name| again.get(name)), chosen);
}

#[test]
fn the_map_finds_airports() {
    let mut pilot = Pilot::new();
    pilot.hold(0, [0, 0], 20);
    pilot.press(START);
    let code = |pilot: &Pilot| pilot.text(pilot.port() + 28);
    assert_eq!(code(&pilot), "KBFI");
    pilot.press(X);
    assert_eq!([pilot.stage(), &code(&pilot)], ["map_stage", "KBFI"]);
    // To the east, until there is another one next to the middle, and away again without it.
    let next = |pilot: &mut Pilot| {
        let before = pilot.long(pilot.at("map_port"));
        for _ in 0..200 {
            pilot.hold(RIGHT, [0, 0], 2);
            pilot.hold(0, [0, 0], 4);
            let port = pilot.long(pilot.at("map_port"));
            if port != 0 && port != before {
                return port;
            }
        }
        panic!("there is no airport to the east");
    };
    next(&mut pilot);
    pilot.press(B);
    assert_eq!([pilot.stage(), &code(&pilot)], ["menu", "KBFI"]);
    // From the closest zoom to the whole Earth. At both of them, all tiles get painted.
    pilot.press(X);
    for _ in 0..8 {
        pilot.press(R);
    }
    assert_eq!(pilot.get("map_zoom"), 0);
    for zoom in 0..=8 {
        assert_eq!(pilot.get("map_zoom"), zoom);
        if zoom % 8 == 0 {
            pilot.hold(0, [0, 0], 20);
            let from = pilot.frames;
            while pilot.long(pilot.at("job_tag")) != 0 {
                pilot.hold(0, [0, 0], 10);
                assert!(pilot.frames < from + 1_200, "zoom {zoom} is never finished");
            }
        }
        pilot.press(L);
    }
    for _ in 0..3 {
        pilot.press(R);
    }
    let port = next(&mut pilot);
    pilot.press(A);
    assert_eq!([pilot.stage().to_string(), code(&pilot)], ["menu".to_string(), pilot.text(port + 28)]);
    pilot.press(A);
    pilot.hold(0, [0, 0], 30);
    assert_eq!([pilot.stage(), &pilot.broken()], ["play", ""]);
    assert!(pilot.get("wheels_down") >= 3);
    // During the flight it finds a place to go to, and the flight goes on where it was.
    let place = ["lon", "lat", "plane_y"].map(|name| pilot.long(pilot.at(name)));
    pilot.press(START);
    pilot.press(X);
    assert_eq!(pilot.stage(), "map_stage");
    let port = next(&mut pilot);
    pilot.press(A);
    assert_eq!([pilot.stage(), &pilot.broken()], ["play", ""]);
    assert_eq!(pilot.long(pilot.at("goal")), port);
    assert_eq!(["lon", "lat", "plane_y"].map(|name| pilot.long(pilot.at(name))), place);
    // The panel has its code, and how far away it is, in nautical miles and tenths.
    let line = pilot.shown(19, 21, 17);
    let words: Vec<_> = line.split_whitespace().collect();
    assert_eq!(words[0], pilot.text(port + 28));
    let away = {
        let [from, to] = [[place[0], place[1]], [pilot.long(port), pilot.long(port + 4)]]
            .map(|at| at.map(|angle| f64::from(angle.cast_signed()) * STEP));
        let north = (to[1] - from[1]) * 60.0;
        north.hypot((to[0] - from[0]) * 60.0 * from[1].to_radians().cos())
    };
    let miles: f64 = words[1].parse().unwrap();
    assert!((miles - away).abs() < 1.0, "the panel says {line}, and it is {away} away");
    // And back in the air.
    pilot.press(START);
    pilot.set("late", 0);
    pilot.hold(0, [0, 0], 60);
    assert_eq!(pilot.get("late"), 0);
}

const NIGHT: u16 = 2;
const RAIN: u16 = 3;
const FOG: u16 = 4;
const CHANGING: u16 = 5;

#[test]
fn every_sky_is_in_time() {
    let mut pilot = Pilot::flying(1, 1);
    for (time, weather) in (0..6).flat_map(|weather| [(0, weather), (NIGHT, weather)]) {
        pilot.again(time, weather);
        let (base, deep) = (pilot.number("cloud_base"), 260.0);
        // Below the clouds, in the middle of them, right over them, and high up.
        for height in [250.0, base + deep / 2.0, base + deep + 70.0, 3_000.0] {
            pilot.set_number("plane_y", pilot.number("land_level") + height.max(250.0));
            // Finer land has to come first.
            pilot.hold(0, [0, 0], 60);
            pilot.set("longest_list", 0);
            pilot.set("late", 0);
            pilot.hold(0, [0, 0], 60);
            let name = format!("time {time}, weather {weather}, {height} m high");
            assert!(pilot.get("longest_list") < LINES, "{name}: a picture takes {} lines", pilot.get("longest_list"));
            assert_eq!(pilot.get("late"), 0, "{name}");
            let sight = pilot.number("view_far");
            if height > base + deep {
                assert!(sight > 60_000.0, "{name}: one sees only {sight} m");
            } else if weather == RAIN {
                assert!(sight < 10_000.0, "{name}: one sees {sight} m");
            } else if weather == FOG {
                assert!(sight < 2_500.0, "{name}: one sees {sight} m");
            }
            if (2..=RAIN).contains(&weather) && height == base + deep / 2.0 {
                assert!(sight < 300.0, "{name}: one sees {sight} m inside of a cloud");
            }
        }
    }
}

#[test]
fn the_weather_changes() {
    let mut pilot = Pilot::flying(0, 1);
    pilot.again(0, CHANGING);
    let mut seen = [false; 5];
    for _ in 0..40 {
        // It is time for another one, and that comes slowly.
        pilot.set_number("weather_left", 0.0);
        let before = pilot.number("gray_clouds");
        pilot.hold(0, [0, 0], 4);
        seen[usize::from(pilot.get("weather_now"))] = true;
        assert!((pilot.number("gray_clouds") - before).abs() < 0.01);
    }
    assert_eq!(seen, [true; 5]);
    // Halfway to an overcast, its sheet has holes. That is in time too.
    pilot.set("weather_now", 2);
    pilot.set_number("weather_left", 1_000.0);
    pilot.set_number("gray_clouds", 0.4);
    pilot.hold(0, [0, 0], 30);
    pilot.set("late", 0);
    pilot.hold(0, [0, 0], 30);
    assert_eq!(pilot.get("late"), 0);
    assert!(pilot.number("gray_clouds") > 0.4);
}

#[test]
fn the_sun_goes_its_way_everywhere() {
    let mut pilot = Pilot::flying(0, 1);
    let ports = pilot.word(pilot.long(pilot.at("ports")) + 6);
    // Some airports from the south to the north.
    for port in (0..ports).step_by(usize::from(ports / 24)) {
        pilot.set("port_chosen", port);
        pilot.set("strip_chosen", 0);
        let north = place(&pilot, port)[1];
        let mut heights = [0.0; 6];
        for time in 0..6 {
            pilot.again(time, 1);
            heights[usize::from(time)] = pilot.number_at("sun_way", 4).asin().to_degrees();
        }
        let [_, sunset, night, sunrise, _, noon] = heights;
        // On that day it stands over 12 degrees north, and the game's noon is half an hour late.
        let [(sin, cos), (up, across)] = [north, 12.0].map(|angle: f64| angle.to_radians().sin_cos());
        let highest = (sin * up + cos * across * 8.24_f64.to_radians().cos()).asin().to_degrees() as f32;
        assert!((noon - highest).abs() < 0.2, "{north} north: the sun is {noon} high at noon, and not {highest}");
        if north < 75.0 {
            for (name, height) in [("sunset", sunset), ("sunrise", sunrise)] {
                assert!((0.0..4.0).contains(&height), "{north} north: at {name} the sun is {height} high");
            }
            assert!(night < 0.0, "{north} north: the sun is {night} high at night");
        }
    }
}

#[test]
fn time_can_run_faster() {
    let mut pilot = Pilot::flying(1, 1);
    // Close to the ground it does not, and says so.
    pilot.press(Y);
    assert_eq!(pilot.get("time_rate"), 1);
    pilot.hold(0, [0, 0], 6);
    assert!(pilot.text(pilot.long(pilot.at("tip"))).starts_with("TIME CAN"));
    pilot.hold(0, [0, 0], 260);
    assert!(!pilot.text(pilot.long(pilot.at("tip"))).starts_with("TIME CAN"));
    pilot.again(0, CHANGING);
    pilot.set_number("plane_y", 1_500.0);
    for _ in 0..200 {
        let up = 0.02 + (1_500.0 - pilot.number("plane_y")) * 0.002 - pilot.number("speed_y") * 0.02;
        pilot.steer(up.clamp(-0.1, 0.1), 0.0, 0.7, 4);
    }
    for _ in 0..4 {
        pilot.press(Y);
    }
    assert_eq!(pilot.get("time_rate"), 16);
    pilot.hold(0, [0, 0], 60);
    let now = |pilot: &Pilot| {
        let place = ["lat", "lon", "clock"].map(|name| f64::from(pilot.long(pilot.at(name)).cast_signed()) * STEP);
        (place, pilot.number("plane_y"))
    };
    let (before, high) = now(&pilot);
    let speed = f64::from(pilot.number("speed_x").hypot(pilot.number("speed_z")));
    pilot.set("late", 0);
    pilot.hold(0, [0, 0], 1_200);
    let (after, still) = now(&pilot);
    let north = (after[0] - before[0]) * 111_194.0;
    let east = (after[1] - before[1]) * 111_194.0 * before[0].to_radians().cos();
    // 20 seconds, 16 times as fast.
    let share = north.hypot(east) / (speed * 320.0);
    assert!((0.8..1.2).contains(&share), "it flew {share} times as far as it should have");
    assert!((after[2] - before[2] - 320.0 / 240.0).abs() < 0.02, "the clock went {} degrees", after[2] - before[2]);
    assert!((high - still).abs() < 60.0, "it was {high} m high, and is {still} now");
    assert_eq!(pilot.get("late"), 0);
    // Whoever takes the stick needs to have time.
    pilot.hold(0, [120, 0], 6);
    assert_eq!(pilot.get("time_rate"), 1);
}

#[test]
fn a_faster_clock_does_not_shake_it() {
    // Level, up and down, with the power for that, level without enough of it, and right out of a turn.
    let ways = [(0.0, 0.7, false), (2.5, 1.0, false), (-2.5, 0.4, false), (0.0, 0.3, false), (0.0, 0.8, true)];
    let flights = ways.map(|way| std::thread::spawn(move || fly_fast(way)));
    flights.into_iter().for_each(|flight| flight.join().unwrap());
}

/// Fly 16 times as fast. In: how fast it climbs before that, its power, and whether it turns.
fn fly_fast((climb, power, turns): (f32, f32, bool)) {
    let mut pilot = Pilot::flying(1, 1);
    pilot.set_number("plane_y", 1_500.0);
    let mut wanted = 1_500.0;
    for _ in 0..200 {
        wanted += climb * 4.0 / 60.0;
        let up = 0.02 + (wanted - pilot.number("plane_y")) * 0.004 + (climb - pilot.number("speed_y")) * 0.02;
        pilot.steer(up.clamp(-0.1, 0.15), if turns { 0.6 } else { 0.0 }, power, 4);
    }
    pilot.hold(0, [0, 0], 30);
    for _ in 0..4 {
        pilot.press(Y);
    }
    pilot.hold(0, [0, 0], if turns { 240 } else { 60 });
    let name = format!("climb {climb}, power {power}, turns {turns}");
    let mut seen = Vec::new();
    for _ in 0..60 {
        pilot.hold(0, [0, 0], 10);
        assert_eq!(pilot.get("time_rate"), 16, "{name}");
        seen.push(["plane_y", "knots"].map(|name| pilot.number(name)));
    }
    assert!(pilot.number("roll_now").abs() < 0.05, "{name}: it leans {}", pilot.number("roll_now"));
    let steps: Vec<f32> = seen.windows(2).map(|pair| pair[1][0] - pair[0][0]).collect();
    // Up or down, but never one after the other.
    let [least, most] = [f32::min, f32::max].map(|pick| steps.iter().copied().reduce(pick).unwrap());
    let shaken = if climb > 0.0 {
        least < 0.0
    } else if climb < 0.0 || power < 0.5 {
        most > 0.0
    } else {
        most - least > 0.5
    };
    assert!(!shaken, "{name}: {seen:?}");
    // The needle for the speed goes one way as well, and does not go back and forth.
    let knots: Vec<f32> = seen.iter().map(|seen| seen[1]).collect();
    let way: f32 = knots.windows(2).map(|pair| (pair[1] - pair[0]).abs()).sum();
    let shaken = way - (knots[knots.len() - 1] - knots[0]).abs();
    assert!(shaken < 6.0, "{name}: {shaken} knots back and forth, {knots:?}");
    assert!(knots.iter().all(|knots| *knots > 58.0), "{name}: too slow, {knots:?}");
}

#[test]
fn the_mark_leads_to_the_airport_from_the_map() {
    let mut pilot = Pilot::flying(1, 1);
    pilot.set_number("plane_y", 700.0);
    pilot.press(START);
    pilot.press(X);
    assert_eq!([pilot.stage(), &pilot.shown(28, 4, 13)], ["map_stage", "LEAD ME THERE"]);
    pilot.hold(RIGHT, [0, 0], 30);
    pilot.hold(0, [0, 0], 20);
    let port = pilot.long(pilot.at("map_port"));
    assert_ne!(port, 0, "a short push on the cross does not lead to an airport close by");
    pilot.press(A);
    pilot.press(START);
    pilot.hold(0, [0, 0], 8);
    assert_eq!(pilot.long(pilot.at("goal")), port);
    assert!(pilot.shown(1, 2, 14).starts_with("THE GREEN MARK"));
    let away = pilot.number("goal_away");
    assert!((5_000.0..80_000.0).contains(&away), "it is {away} m away");
    // Follow the mark with the stick, and let time run whenever it is ahead.
    let from = pilot.frames;
    let mut slowed = false;
    while pilot.number("goal_away") > 1_500.0 {
        // The sign after those of the panel.
        let x = pilot.word(pilot.at("show") + 12 + 13 * 32) as i16;
        let side = f32::from(x + 6 - 160) / 150.0;
        assert!(side.abs() < 1.05);
        if side.abs() > 0.08 {
            let up = 0.02 + (700.0 - pilot.number("plane_y")) * 0.002 - pilot.number("speed_y") * 0.02;
            pilot.steer(up.clamp(-0.1, 0.1), side.clamp(-0.4, 0.4), 0.7, 4);
        } else {
            if pilot.get("time_rate") < 16 {
                pilot.press(Y);
            }
            pilot.hold(0, [0, 0], 4);
        }
        if (7_000.0..8_000.0).contains(&pilot.number("goal_away")) {
            slowed |= pilot.get("time_rate") == 1;
        }
        assert_eq!(pilot.broken(), "");
        assert!(pilot.frames < from + 7_200, "after two minutes it is still {} m", pilot.number("goal_away"));
    }
    assert!(slowed, "time does not slow down when the airport comes close");
    // A flight from somewhere else forgets it.
    pilot.set("port_chosen", pilot.get("port_chosen") + 1);
    pilot.again(0, 1);
    assert_eq!(pilot.long(pilot.at("goal")), 0);
}

#[test]
fn the_tips_come_one_after_the_other_and_keep_to_their_lines() {
    let mut pilot = Pilot::flying(0, 1);
    let mut seen: Vec<String> = Vec::new();
    for _ in 0..1_000 {
        // It needs a while from 20 m to 220.
        if (20.0..200.0).contains(&pilot.height()) {
            pilot.set_number("plane_y", pilot.number("plane_y") + 220.0 - pilot.height());
        }
        // Each of the later tips stays for 300 pictures, and most of those are left out here.
        let step = pilot.get("tip_step");
        if step > 0 && (20..280).contains(&(step % 300)) {
            pilot.set("tip_step", step / 300 * 300 + 280);
        }
        // Rolling, then up to 400 m, and level there.
        let up = match pilot.number("knots") {
            ..55.0 => 0.0,
            _ if pilot.height() < 400.0 => 0.12,
            _ => 0.02 + (400.0 - pilot.height()) * 0.002 - pilot.number("speed_y") * 0.02,
        };
        pilot.steer(up, 0.0, if pilot.height() < 400.0 { 1.0 } else { 0.7 }, 4);
        let tip = pilot.shown(1, 2, 12);
        if seen.last() != Some(&tip) {
            seen.push(tip);
        }
        if seen.len() == 8 {
            break;
        }
        for row in 4..19 {
            assert_eq!(pilot.shown(row, 0, 64).trim(), "", "row {row}, {} m high, after {seen:?}", pilot.height());
        }
    }
    assert_eq!(pilot.broken(), "");
    let tips = ["HOLD R2", "STAY IN", "PULL BACK", "CLIMB WITH", "LET GO", "SELECT", "START, AND", ""];
    assert!(
        seen.len() == tips.len() && seen.iter().zip(tips).all(|(seen, tip)| seen.trim().starts_with(tip)),
        "{seen:?}"
    );
}

/// Start at every runway of some airports, on the ground and in the air. Out: what is wrong there.
fn start_at(chosen: impl Fn(&Pilot, u16) -> bool) -> Vec<String> {
    let mut pilot = Pilot::flying(0, 1);
    let ports = pilot.word(pilot.long(pilot.at("ports")) + 6);
    assert!(ports > 4_000);
    // At night there are the most lamps to draw.
    pilot.set("time_chosen", NIGHT);
    let mut wrong = Vec::new();
    for port in (0..ports).filter(|port| chosen(&pilot, *port)).collect::<Vec<_>>() {
        pilot.set("port_chosen", port);
        let strips = pilot.word(pilot.port() + 14);
        let north = f64::from(pilot.long(pilot.port() + 4).cast_signed()) * STEP;
        // Both ends of the first runway, and one of each other.
        for strip in (0..strips * 2).filter(|strip| *strip < 2 || strip % 2 == 0) {
            for start in 0..2 {
                pilot.set("strip_chosen", strip);
                pilot.set("start_chosen", start);
                pilot.set("longest_list", 0);
                // From the pause to the start.
                pilot.hold(START, [0, 0], 2);
                pilot.hold(0, [0, 0], 4);
                pilot.hold(A, [0, 0], 2);
                pilot.hold(0, [0, 0], 24);
                let name = format!("{} strip {strip} start {start}", pilot.text(pilot.port() + 28));
                let before = wrong.len();
                let mut check = |right: bool, what: String| {
                    if !right {
                        wrong.push(format!("{name}: {what}"));
                    }
                };
                check(pilot.stage() == "play" && pilot.broken().is_empty(), pilot.broken());
                // The map is flat, which one can tell 5 km away in the far north.
                let aside = pilot.on_course()[1].abs();
                check(aside < if north.abs() > 70.0 { 10.0 } else { 1.0 }, format!("{aside} m beside the runway"));
                if start == 0 {
                    check(pilot.get("wheels_down") >= 3, format!("{} m high", pilot.height()));
                    check(pilot.get("ground_kind") == 15, "not on an airfield".into());
                } else {
                    check(pilot.height() > 40.0, format!("only {} m high", pilot.height()));
                }
                let lines = pilot.get("longest_list");
                check(lines < LINES, format!("a picture takes {lines} lines"));
                // More than 1100 things would not all be drawn.
                let used = (pilot.long(pilot.at("next_place")) - pilot.at("places")) / 32;
                check(used < 1_050, format!("a picture has {used} things"));
                if wrong.len() > before {
                    pilot = Pilot::flying(0, 1);
                    pilot.set("time_chosen", NIGHT);
                    pilot.set("port_chosen", port);
                }
            }
        }
    }
    wrong
}

/// Where an airport is, in degrees to the east and north.
fn place(pilot: &Pilot, port: u16) -> [f64; 2] {
    let list = pilot.long(pilot.at("ports")) + 24;
    [0, 4].map(|at| f64::from(pilot.long(list + u32::from(port) * PORT_SIZE + at).cast_signed()) * STEP)
}

#[test]
fn a_flight_can_start_where_the_game_begins() {
    let wrong = start_at(|pilot, port| {
        let [lon, lat] = place(pilot, port);
        (-123.6..-120.8).contains(&lon) && (46.5..48.9).contains(&lat)
    });
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}

#[test]
fn the_airport_with_the_most_lamps_has_room_for_all() {
    let wrong = start_at(|pilot, port| {
        pilot.text(pilot.long(pilot.at("ports")) + 24 + u32::from(port) * PORT_SIZE + 28) == "KORD"
    });
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}

/// The same for the whole Earth, which takes minutes. Run it after a change to the land or the airports:
/// `cargo test --release -p slime-asm --test airlines -- --ignored`. With `PORTS=KSEA,EGLL` it looks only there.
#[test]
#[ignore = "it takes minutes"]
fn a_flight_can_start_at_every_runway() {
    let codes = std::env::var("PORTS").unwrap_or_default();
    let parts: Vec<_> = (0..4)
        .map(|part| {
            let codes = codes.clone();
            std::thread::spawn(move || {
                start_at(|pilot, port| {
                    let code = pilot.text(pilot.long(pilot.at("ports")) + 24 + u32::from(port) * PORT_SIZE + 28);
                    port % 4 == part && (codes.is_empty() || codes.split(',').any(|wanted| wanted == code))
                })
            })
        })
        .collect();
    let wrong: Vec<_> = parts.into_iter().flat_map(|part| part.join().unwrap()).collect();
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}

#[test]
fn it_stalls_and_can_be_saved() {
    let mut pilot = Pilot::flying(1, 0);
    // No power, and the stick back a little more all the time.
    let mut pull = 0;
    while pilot.number("stalling") == 0.0 {
        pull = (pull + 1).min(256);
        pilot.hold(L2, [0, pull], 4);
        assert!(pilot.height() > 30.0, "it does not stall with {} knots", pilot.number("knots"));
    }
    let knots = pilot.number("knots");
    assert!((36.0..52.0).contains(&knots), "it stalls with {knots} knots, and the real one with 40 to 48");
    // The nose down and power: it flies again.
    for _ in 0..60 {
        pilot.steer(-0.15, 0.0, 1.0, 4);
    }
    for _ in 0..80 {
        pilot.steer(0.08, 0.0, 1.0, 4);
    }
    assert_eq!([pilot.number("stalling"), 0.0], [0.0; 2]);
    assert_eq!(pilot.broken(), "");
    assert!(pilot.number("speed_y") > 0.0, "it does not climb again");
}

#[test]
fn the_help_never_lets_it_stall_and_holds_the_nose() {
    let mut pilot = Pilot::flying(1, 1);
    for _ in 0..300 {
        pilot.hold(L2, [0, 256], 2);
        // At its slowest it touches the edge of a stall, too little to feel.
        assert!(pilot.number("stalling") < 0.01, "it stalls at {} knots", pilot.number("knots"));
        assert_eq!(pilot.broken(), "");
    }
    // With power and the stick let go, the nose and the wings stay where they are put.
    let mut pilot = Pilot::flying(1, 1);
    for _ in 0..60 {
        pilot.steer(0.1, 0.35, 1.0, 4);
    }
    pilot.hold(0, [0, 0], 60);
    let before = ["pitch_now", "roll_now"].map(|name| pilot.number(name));
    pilot.hold(0, [0, 0], 600);
    let after = ["pitch_now", "roll_now"].map(|name| pilot.number(name));
    for (before, after) in before.into_iter().zip(after) {
        assert!((before - after).abs() < 0.05, "it went from {before} to {after}");
    }
}

#[test]
fn a_crash_says_why_and_the_flight_can_start_again() {
    let mut pilot = Pilot::flying(1, 1);
    while pilot.stage() == "play" {
        pilot.hold(R2, [0, -256], 4);
        assert!(pilot.frames < 4_000, "it never hits the ground");
    }
    assert_eq!(pilot.stage(), "crash");
    assert!(["THE WHEELS CAME DOWN TOO HARD", "THE NOSE HIT THE GROUND"].contains(&pilot.broken().as_str()));
    pilot.hold(0, [0, 0], 60);
    pilot.press(A);
    assert_eq!([pilot.stage(), &pilot.broken()], ["play", ""]);
    assert!(pilot.height() > 200.0);
}

#[test]
fn the_views_the_pause_and_the_cross_work() {
    let mut pilot = Pilot::flying(1, 1);
    assert_eq!([pilot.get("view"), pilot.get("panel_shown")], [0, 1]);
    pilot.press(SELECT);
    assert_eq!([pilot.get("view"), pilot.get("panel_shown")], [1, 0]);
    // The keyboard has no sticks, so its cross leans the plane.
    pilot.hold(RIGHT, [0, 0], 40);
    assert!(pilot.number("roll_now") > 0.1, "{}", pilot.number("roll_now"));
    assert!(pilot.number("flap_lever") < 0.4);
    // With B it moves the levers, and once there is a stick it always does.
    pilot.hold(B, [0, 0], 4);
    pilot.hold(B | RIGHT, [0, 0], 4);
    assert!(pilot.number("flap_lever") > 0.6);
    pilot.hold(0, [200, 0], 10);
    pilot.hold(0, [0, 0], 10);
    pilot.press(RIGHT);
    assert!(pilot.number("flap_lever") > 0.9);
    pilot.press(START);
    let place = pilot.long(pilot.at("lat"));
    pilot.hold(0, [0, 0], 30);
    assert_eq!(pilot.long(pilot.at("lat")), place, "it flies in a pause");
    pilot.press(B);
    assert_eq!(pilot.stage(), "title");
}
