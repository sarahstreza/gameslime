//! Helpers for building and playing projects written inside a test.
#![allow(dead_code)]

use slime_core::{Cart, Machine};
use slime_maker::{Output, build};

pub const UP: u16 = 1;
pub const DOWN: u16 = 2;
pub const LEFT: u16 = 4;
pub const RIGHT: u16 = 8;
pub const A: u16 = 16;

/// A room one screen in size, with a floor of solid tiles on its last two rows. `rows` replaces
/// some of the empty rows above it, counting from the top.
pub fn room(rows: &[(usize, &str)], lines: &str) -> String {
    let mut map = vec!["................"; 14];
    map.extend(["################"; 2]);
    for (row, text) in rows {
        map[*row] = text;
    }
    let map: String = map.iter().map(|row| format!("    {row}\n")).collect();
    format!("room Main\n  tiles #=Wall ==Ledge o=Coin\n  map\n{map}{lines}")
}

/// The tiles that `room` uses, and images 8 and 16 pixels wide with nothing left empty.
pub fn art() -> String {
    let square = |size: usize| format!("    {}\n", "a".repeat(size)).repeat(size);
    let mut art = String::new();
    for (name, kind) in [("Wall", "solid"), ("Ledge", "platform"), ("Coin", "empty")] {
        art += &format!("tile {name}\n  type {kind}\n  colors a=9\n  picture\n{}", square(8));
    }
    for (name, size) in [("Small", 8), ("Big", 16)] {
        art += &format!("image {name}\n  size {size}\n  colors a=10\n  picture\n{}", square(size));
    }
    art + "sound Beep\n  wave pulse\n"
}

/// A whole project. `game` holds lines for its `game` section.
pub fn project(game: &str, sections: &str) -> String {
    format!("slime maker 1\ngame\n  title Test\n  id test\n  start Main\n{game}{sections}{}", art())
}

/// Build a project. Errors come back as printed.
pub fn try_build(text: &str) -> Result<Output, Vec<String>> {
    build("test.maker", text).map_err(|errors| errors.iter().map(ToString::to_string).collect())
}

pub struct Game {
    pub machine: Machine,
    pub output: Output,
}

impl Game {
    pub fn new(text: &str) -> Game {
        let output = try_build(text).unwrap_or_else(|errors| panic!("{}", errors.join("\n")));
        let mut game = Game { machine: Machine::new(Cart::load(output.rom.clone()).unwrap()), output };
        // The first frame sets up, and the room is on the screen after the second.
        game.play(2, 0);
        game
    }

    /// Run frames with buttons held.
    pub fn play(&mut self, frames: u64, held: u16) {
        for _ in 0..frames {
            self.machine.set_pad(0, Some(held));
            if let Err(report) = self.machine.run_frames(1) {
                let at = self.output.map.describe(report.cpu.bank, report.cpu.pc);
                panic!("frame {}: {report}\n{at:?}", self.machine.frame());
            }
        }
    }

    pub fn byte(&self, address: u16) -> u8 {
        self.machine.peek(address).unwrap()
    }

    pub fn word(&self, address: u16) -> i16 {
        i16::from_le_bytes([self.byte(address), self.byte(address + 1)])
    }

    pub fn address(&self, name: &str) -> u16 {
        self.output.map.variable(name).unwrap_or_else(|| panic!("there is no `{name}`"))
    }

    /// A number in 1/256ths.
    pub fn parts(&self, address: u16) -> i32 {
        i32::from(self.word(address + 1)) * 256 + i32::from(self.byte(address))
    }

    /// A variable of the whole game.
    pub fn shared(&self, name: &str) -> f64 {
        f64::from(self.parts(self.address(&format!("shared_{name}")))) / 256.0
    }

    /// The address of the object in a place, counting from 0 in the order they were made.
    pub fn object(&self, place: u16) -> u16 {
        let map = &self.output.map;
        let (_, size, _) = map.variables.iter().find(|(_, _, name)| name == "no_object").unwrap();
        self.address("objects") + place * size
    }

    pub fn is_live(&self, place: u16) -> bool {
        self.byte(self.object(place)) == 1
    }

    /// Where an object is.
    pub fn at(&self, place: u16) -> (f64, f64) {
        let object = self.object(place);
        (f64::from(self.parts(object + 2)) / 256.0, f64::from(self.parts(object + 5)) / 256.0)
    }

    pub fn log(&self) -> String {
        String::from_utf8_lossy(self.machine.log()).into()
    }

    /// A row of the text on the screen.
    pub fn text(&self, row: u16) -> String {
        let constant = |line: &str| line.strip_prefix("FONT_TILE = ").and_then(|value| value.parse::<u16>().ok());
        let font = self.output.assembly.lines().find_map(constant).unwrap();
        let cell = |column: u16| {
            let at = self.address("text") + row * 64 + column * 2;
            match self.word(at) as u16 {
                0 => ' ',
                tile => char::from_u32(u32::from(tile - font) + 32).unwrap(),
            }
        };
        (0..16).map(cell).collect::<String>().trim_end().into()
    }
}

/// Run a script as `on start` in an object with nothing else, and return the game.
pub fn run(game: &str, script: &str) -> Game {
    let script: String = script.lines().map(|line| format!("      {line}\n")).collect();
    let object = format!("object Thing\n  script\n    on start\n{script}");
    Game::new(&project(game, &format!("{object}{}", room(&[], "  place Thing 8 8\n"))))
}
