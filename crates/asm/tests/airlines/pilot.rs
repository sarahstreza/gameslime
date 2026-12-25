//! Plays Slime Airlines: it holds the pad, and reads the game's memory to decide what to do with it.

use slime_asm::{Map, assemble};
use slime_core2::input::Pad;
use slime_core2::memory::VIDEO;
use slime_core2::{Cart, Machine};

pub const DOWN: u16 = 2;
pub const LEFT: u16 = 4;
pub const RIGHT: u16 = 8;
pub const A: u16 = 16;
pub const B: u16 = 32;
pub const X: u16 = 64;
pub const Y: u16 = 128;
pub const L: u16 = 256;
pub const R: u16 = 512;
pub const START: u16 = 1024;
pub const SELECT: u16 = 2048;
pub const L2: u16 = 4096;
pub const R2: u16 = 8192;

pub const FOOT: f32 = 0.3048;
/// Degrees in one step of a longitude or a latitude.
pub const STEP: f64 = 360.0 / 4_294_967_296.0;

/// Bytes for each airport in its pack.
pub const PORT_SIZE: u32 = 96;

/// The map of the letters.
pub const TEXT: u32 = VIDEO + 0x1F_4000;

pub struct Pilot {
    pub machine: Machine,
    pub map: Map,
    /// Every change of the pad, and the frame it took effect.
    pub changes: Vec<(u64, Pad)>,
    pub frames: u64,
}

impl Pilot {
    /// Turn the console on.
    pub fn new() -> Pilot {
        let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../../games/2/airlines.asm");
        let output = assemble(path, &|path: &str| std::fs::read(path).map_err(|error| error.to_string()))
            .unwrap_or_else(|errors| {
                panic!("{}", errors.iter().map(ToString::to_string).collect::<Vec<_>>().join("\n"))
            });
        let machine = Machine::new(Cart::load(output.rom).unwrap());
        Pilot { machine, map: output.map, changes: vec![(0, Pad::default())], frames: 0 }
    }

    /// Begin a flight: 0 is ready to take off, and 1 in the air, about to land.
    pub fn flying(start: u16, helped: u16) -> Pilot {
        Pilot::flying_a(0, start, helped)
    }

    /// The same with another plane, by its number in the menu.
    pub fn flying_a(plane: u16, start: u16, helped: u16) -> Pilot {
        let mut pilot = Pilot::new();
        pilot.hold(0, [0, 0], 20);
        pilot.press(START);
        assert_eq!(pilot.stage(), "menu");
        // From the plane down to the fourth and the seventh line.
        for _ in 0..plane {
            pilot.press(RIGHT);
        }
        pilot.press(DOWN);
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

    pub fn press(&mut self, button: u16) {
        self.hold(button, [0, 0], 4);
        self.hold(0, [0, 0], 8);
    }

    /// Do one thing for some frames.
    pub fn hold(&mut self, held: u16, left: [i16; 2], frames: u64) {
        let pad = Pad { held, left, right: [0, 0] };
        if self.changes.last().unwrap().1 != pad {
            self.changes.push((self.frames, pad));
        }
        self.machine.set_pad(0, Some(pad));
        for _ in 0..frames {
            if let Err(report) = self.machine.run_frames(1) {
                // Who called whom? Everything on the stack that could be an address in the program.
                let stack: Vec<_> = (0x87_FF80..0x87_FFFD).step_by(2).map(|at| self.long(at)).collect();
                let label =
                    |at: u32| self.map.labels.iter().filter(|(_, to, _)| *to <= at).max_by_key(|(_, to, _)| *to);
                let names: Vec<_> =
                    stack.iter().filter_map(|at| label(*at).filter(|_| *at < 0x2_0000 && *at > 0x400)).collect();
                panic!("frame {}: {report}\n{names:?}", self.frames);
            }
            self.machine.take_samples();
            self.frames += 1;
        }
    }

    /// What was done, in the form that `slime run --input` reads.
    pub fn script(&self) -> String {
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

    pub fn word(&self, address: u32) -> u16 {
        u16::from_le_bytes([0, 1].map(|i| self.machine.peek(address + i).unwrap()))
    }

    pub fn long(&self, address: u32) -> u32 {
        u32::from(self.word(address)) | u32::from(self.word(address + 2)) << 16
    }

    pub fn at(&self, name: &str) -> u32 {
        self.map.variable(name).unwrap_or_else(|| panic!("there is no variable {name}"))
    }

    pub fn get(&self, name: &str) -> u16 {
        self.word(self.at(name))
    }

    pub fn number(&self, name: &str) -> f32 {
        self.number_at(name, 0)
    }

    /// The number so many bytes after the start of a variable.
    pub fn number_at(&self, name: &str, offset: u32) -> f32 {
        f32::from_bits(self.long(self.at(name) + offset))
    }

    pub fn set(&mut self, name: &str, value: u16) {
        (self.at(name)..).zip(value.to_le_bytes()).for_each(|(address, byte)| self.machine.poke(address, byte));
    }

    pub fn set_long(&mut self, name: &str, value: u32) {
        (self.at(name)..).zip(value.to_le_bytes()).for_each(|(address, byte)| self.machine.poke(address, byte));
    }

    /// Some letters on the screen.
    pub fn shown(&self, row: u32, column: u32, letters: u32) -> String {
        let tile = |at| self.word(TEXT + (row * 64 + column + at) * 4) as u8;
        (0..letters).map(|at| if tile(at) == 0 { ' ' } else { char::from(tile(at)) }).collect()
    }

    pub fn set_number(&mut self, name: &str, value: f32) {
        (self.at(name)..).zip(value.to_le_bytes()).for_each(|(address, byte)| self.machine.poke(address, byte));
    }

    /// Choose another plane, for the next time the flight starts.
    pub fn change_plane(&mut self, number: u16) {
        self.set("plane_chosen", number);
        let table = self.map.labels.iter().find(|(_, _, name)| name == "planes").unwrap().1;
        let plane = self.long(table + u32::from(number) * 4);
        self.set_long("plane", plane);
    }

    /// Start the flight again, at a time and in a weather by their numbers in the menu.
    pub fn again(&mut self, time: u16, weather: u16) {
        self.set("time_chosen", time);
        self.set("weather_chosen", weather);
        self.press(START);
        self.press(A);
        assert_eq!([self.stage(), &self.broken()], ["play", ""]);
    }

    pub fn stage(&self) -> &str {
        let address = self.long(self.at("stage"));
        self.map.labels.iter().find(|(_, at, _)| *at == address).map_or("", |(_, _, name)| name)
    }

    /// One of the texts in ROM.
    pub fn text(&self, address: u32) -> String {
        (address..).map(|at| self.machine.peek(at).unwrap()).take_while(|byte| *byte != 0).map(char::from).collect()
    }

    /// Meters from the wheels to the ground.
    pub fn height(&self) -> f32 {
        self.number("above_ground") - 1.3
    }

    /// Where the plane is from the middle of the chosen runway: meters ahead of it and to its right, for who
    /// lands there.
    pub fn on_course(&self) -> [f32; 2] {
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
    pub fn steer(&mut self, up: f32, bank: f32, power: f32, frames: u64) {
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
    pub fn climb_to(&mut self, height: f32) {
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
    pub fn land(&mut self) {
        // The lamps are for touching down 300 m behind the start of the runway.
        let half = f32::from_bits(self.long(self.strip() + 8)) - 300.0;
        let from = self.frames;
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
            assert!(self.frames < from + 12_000, "it never comes down: {height} m, {to_go} m to go");
            assert_eq!(self.broken(), "");
        }
        while self.number("speed_x").hypot(self.number("speed_z")) > 1.0 {
            self.hold(A, [0, 0], 4);
            assert!(self.frames < from + 14_000, "it does not stop");
        }
        self.hold(0, [0, 0], 8);
    }

    /// Meters a second to the right of the runway's direction.
    pub fn drift(&self) -> f32 {
        let (sin, cos) = (self.course() as f32).sin_cos();
        self.number("speed_x") * cos - self.number("speed_z") * sin
    }

    /// The record of the chosen runway.
    pub fn strip(&self) -> u32 {
        self.port() - self.port_offset() + self.long(self.port() + 16) + u32::from(self.get("strip_chosen") / 2) * 32
    }

    /// The record of the chosen airport.
    pub fn port(&self) -> u32 {
        self.long(self.at("ports")) + self.port_offset()
    }

    pub fn port_offset(&self) -> u32 {
        24 + u32::from(self.get("port_chosen")) * PORT_SIZE
    }

    /// Where one lands on the chosen end of the runway, in radians from true north.
    pub fn course(&self) -> f64 {
        let turned = f64::from(self.word(self.strip() + 16)) / 65_536.0 + f64::from(self.get("strip_chosen") % 2) / 2.0;
        turned * std::f64::consts::TAU
    }

    /// Choose the airport with this code.
    pub fn choose_port(&mut self, code: &str) {
        let ports = self.word(self.long(self.at("ports")) + 6);
        let found = (0..ports).find(|port| {
            self.set("port_chosen", *port);
            self.text(self.port() + 28) == code
        });
        assert!(found.is_some(), "there is no {code}");
        self.set("strip_chosen", 0);
    }

    pub fn broken(&self) -> String {
        match self.long(self.at("broken")) {
            0 => String::new(),
            text => self.text(text),
        }
    }
}
