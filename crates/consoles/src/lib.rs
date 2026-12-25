//! Both consoles, and Slime Station 1, behind one interface. The cartridge decides which one runs.
//!
//! What plays games uses this: the web page, through `slime-web`, and programs such as RetroArch,
//! through `slime-libretro`. A new console, or a new kind of machine built on one of these, is a new
//! variant of [`Console`]. Then the compiler points out what else it needs.

pub use slime_core2::StateError;
pub use slime_core2::input::{PAD_BUTTONS, PORTS, Pad, STICK_EDGE};
pub use slime_core2::keyboard::{Action, KEYS, KeyEvent, MODIFIERS};
use slime_core2::{Device, Machine, Model, Station, Two};

/// Frames per second, of every console.
pub const FRAME_RATE: u32 = 60;
/// Samples of sound per second, of every console.
pub const SAMPLE_RATE: u32 = slime_core2::sound::SAMPLE_RATE;

/// The ROM of Slime Station 1, from `games/station/bios`.
static BIOS: &[u8] = include_bytes!(concat!(env!("OUT_DIR"), "/bios.slime"));
/// Where its hard drive and its cartridges are.
const DISK: usize = 0;
const READER: usize = 1;

// What they have in common has to stay so.
const _: () = {
    assert!(slime_core::sound::SAMPLE_RATE == SAMPLE_RATE);
    assert!(slime_core::input::PORTS == PORTS);
};

pub enum Console {
    One(Box<slime_core::Machine>),
    Two(Box<Machine>),
    /// Slime Station 1, which is no console, but plays its programs in the same way.
    Station(Box<Machine<Station>>),
}

/// Slime Station 1 with its BIOS and nothing in its ports but a cartridge, if there is one.
pub fn station(cartridge: Option<Vec<u8>>) -> Machine<Station> {
    let mut machine = Machine::station(BIOS.to_vec()).expect("the BIOS is valid");
    machine.plug(READER, cartridge.map(Device::cartridge));
    machine
}

/// Do something that every console can do.
macro_rules! on {
    ($console:expr, $m:ident => $do:expr) => {
        match $console {
            Console::One($m) => $do,
            Console::Two($m) => $do,
            Console::Station($m) => $do,
        }
    };
}

/// A kind of memory that tools may look at and change.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Memory {
    Work,
    Video,
    Save,
}

impl Console {
    /// Start a cartridge on its own console, or say why it cannot start. A program for Slime Station 1
    /// goes in a port, for the BIOS to find. A ROM for it takes the BIOS's place.
    pub fn start(rom: Vec<u8>) -> Result<Console, String> {
        if slime_core2::cart::is_for::<Two>(&rom) {
            let cart = slime_core2::Cart::load(rom).map_err(|error| error.to_string())?;
            return Ok(Console::Two(Box::new(Machine::new(cart))));
        }
        if slime_core2::cart::is_program(&rom) {
            return Ok(Console::Station(Box::new(station(Some(rom)))));
        }
        if slime_core2::cart::is_for::<Station>(&rom) {
            let machine = Machine::station(rom).map_err(|error| error.to_string())?;
            return Ok(Console::Station(Box::new(machine)));
        }
        let cart = slime_core::Cart::load(rom).map_err(|error| error.to_string())?;
        Ok(Console::One(Box::new(slime_core::Machine::new(cart))))
    }

    /// Switch on Slime Station 1 without a cartridge.
    pub fn computer() -> Console {
        Console::Station(Box::new(station(None)))
    }

    /// Put a disk in the computer, before its first frame. What is missing at its end is 0.
    pub fn insert_disk(&mut self, data: Vec<u8>) {
        if let Console::Station(machine) = self {
            machine.plug(DISK, Some(Device::disk(data)));
        }
    }

    /// Everything on the computer's disk, or nothing if it has none.
    pub fn disk(&self) -> &[u8] {
        match self {
            Console::Station(machine) => machine.device(DISK).map_or(&[], Device::data),
            _ => &[],
        }
    }

    /// Which 64 KB of the disk have changed, counted from 0: one at a time, until there are none.
    pub fn take_disk_change(&mut self) -> Option<usize> {
        match self {
            Console::Station(machine) => machine.device_mut(DISK)?.take_change(),
            _ => None,
        }
    }

    /// Say what time it is now: seconds since 1995 began, in the person's own time.
    pub fn set_clock(&mut self, seconds: u32) {
        if let Console::Station(machine) = self {
            machine.set_clock(seconds);
        }
    }

    /// Go back to the moment when the console was switched on, but keep save RAM. Memory stays in
    /// the same place, so what [`Console::memory`] gave is still where it was. Slime Station 1 is an
    /// exception, because it has no save states. It keeps what is in its ports.
    pub fn reset(&mut self) {
        /// Load the state of a new machine.
        macro_rules! reset {
            ($m:expr) => {{
                let save = $m.save().to_vec();
                let mut state = vec![0; $m.state_size()];
                $m.switched_on().save_state(&mut state).expect("a new machine has not stopped");
                $m.load_state(&state).expect("it has the same cartridge");
                $m.load_save(&save);
            }};
        }
        match self {
            Console::One(m) => reset!(m),
            Console::Two(m) => reset!(m),
            Console::Station(m) => m.restart(),
        }
    }

    /// Pixels across and down the screen.
    pub fn screen(&self) -> [usize; 2] {
        match self {
            Console::One(_) => [slime_core::video::SCREEN; 2],
            Console::Two(_) => [Two::WIDTH, Two::HEIGHT],
            Console::Station(_) => [Station::WIDTH, Station::HEIGHT],
        }
    }

    /// Whether the game uses the pads' sticks, L2 and R2.
    pub fn uses_sticks(&self) -> bool {
        match self {
            Console::One(_) => false,
            Console::Two(machine) => machine.cart.sticks,
            Console::Station(machine) => machine.cart.sticks,
        }
    }

    /// Whether this is a computer with a keyboard.
    pub fn has_keyboard(&self) -> bool {
        matches!(self, Console::Station(_))
    }

    /// Say that something happened on the keyboard, if there is one. The program sees it from the next
    /// frame.
    pub fn add_key(&mut self, event: KeyEvent) {
        if let Console::Station(machine) = self {
            machine.add_key(event);
        }
    }

    /// Plug a pad into a port (0-3), or with `None`, unplug it. The game sees it from the next
    /// frame, except for what its console or cartridge does not use.
    ///
    /// # Panics
    /// If there is no such port.
    pub fn set_pad(&mut self, port: usize, pad: Option<Pad>) {
        match self {
            Console::One(machine) => machine.set_pad(port, pad.map(|pad| pad.held)),
            Console::Two(machine) => machine.set_pad(port, pad),
            Console::Station(machine) => machine.set_pad(port, pad),
        }
    }

    /// Run one frame. If the machine stops, the error is its report.
    pub fn run_frame(&mut self) -> Result<(), String> {
        on!(self, m => m.run_frames(1).map_err(|report| report.to_string()))
    }

    /// The last finished picture: red, green, blue and 255 for each pixel, row by row.
    pub fn picture(&self) -> &[u8] {
        on!(self, m => m.picture())
    }

    /// Take the sound made since the last call: left and right for each sample.
    pub fn take_samples(&mut self) -> Vec<[i16; 2]> {
        on!(self, m => m.take_samples())
    }

    /// Everything that the game has written to the debug log.
    pub fn log(&self) -> &[u8] {
        on!(self, m => m.log())
    }

    pub fn save(&self) -> &[u8] {
        on!(self, m => m.save())
    }

    /// Put earlier save RAM back, before the game starts.
    ///
    /// # Panics
    /// If its size is wrong.
    pub fn load_save(&mut self, save: &[u8]) {
        on!(self, m => m.load_save(save));
    }

    /// Whether save RAM has changed since the last call.
    pub fn take_save_changed(&mut self) -> bool {
        on!(self, m => m.take_save_changed())
    }

    /// Bytes in a save state. It is always the same for a console, and 0 if it has none.
    pub fn state_size(&self) -> usize {
        match self {
            Console::One(m) => m.state_size(),
            Console::Two(m) => m.state_size(),
            Console::Station(_) => 0,
        }
    }

    /// Write a save state, which loads on every platform. A console that has stopped has none.
    ///
    /// # Panics
    /// If `to` has less than [`Console::state_size`] bytes.
    pub fn save_state(&self, to: &mut [u8]) -> Result<(), StateError> {
        match self {
            Console::One(m) => m.save_state(to),
            Console::Two(m) => m.save_state(to),
            Console::Station(_) => Err(StateError::Missing),
        }
    }

    /// Go on from a save state, also if the console has stopped. If there is an error, nothing has
    /// changed.
    pub fn load_state(&mut self, state: &[u8]) -> Result<(), StateError> {
        match self {
            Console::One(m) => m.load_state(state),
            Console::Two(m) => m.load_state(state),
            Console::Station(_) => Err(StateError::Missing),
        }
    }

    /// Memory to look at or change, and the address of its first byte if the CPU can reach it. It
    /// stays where it is until the console is dropped.
    pub fn memory(&mut self, kind: Memory) -> (Option<u32>, &mut [u8]) {
        match (self, kind) {
            (Console::One(m), Memory::Work) => (Some(slime_core::RAM_START.into()), m.ram_mut()),
            // Only the copier reaches these.
            (Console::One(m), Memory::Video) => (None, m.video_mut()),
            (Console::One(m), Memory::Save) => (None, m.save_mut()),
            (Console::Two(m), Memory::Work) => (Some(slime_core2::memory::RAM), m.ram_mut()),
            (Console::Two(m), Memory::Video) => (Some(slime_core2::memory::VIDEO), m.video_mut()),
            (Console::Two(m), Memory::Save) => (Some(slime_core2::memory::SAVE), m.save_mut()),
            (Console::Station(m), Memory::Work) => (Some(Station::RAM.start), m.ram_mut()),
            (Console::Station(m), Memory::Video) => (Some(Station::VIDEO.start), m.video_mut()),
            (Console::Station(m), Memory::Save) => (None, m.save_mut()),
        }
    }
}
