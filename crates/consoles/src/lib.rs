//! Both consoles, and Slime Station 1, behind one interface. The cartridge decides which one runs.
//!
//! What plays games uses this: the web page, through `slime-web`, and programs such as RetroArch,
//! through `slime-libretro`. A new console, or a new kind of machine built on one of these, is a new
//! variant of [`Console`]. Then the compiler points out what else it needs.

mod cable;
mod computer;

pub use cable::Cable;
pub use computer::{Computer, station};
pub use slime_core2::StateError;
pub use slime_core2::input::{PAD_BUTTONS, PORTS, Pad, STICK_EDGE};
pub use slime_core2::keyboard::{Action, KEYS, KeyEvent, MODIFIERS};
pub use slime_core2::network::{MACHINES, MESSAGE, Members, Message, Network, TO_ALL};
use slime_core2::{Device, Machine, Model, Station, Two};
pub use slime_core2::{Painter, Progress, Share};

/// Frames per second, of every console.
pub const FRAME_RATE: u32 = 60;
/// Samples of sound per second, of every console.
pub const SAMPLE_RATE: u32 = slime_core2::sound::SAMPLE_RATE;

// What they have in common has to stay so.
const _: () = {
    assert!(slime_core::sound::SAMPLE_RATE == SAMPLE_RATE);
    assert!(slime_core::input::PORTS == PORTS);
};

/// The name of the network of computers. No game can have it as its ID, because of the space.
pub const COMPUTERS: &str = "Slime Station";

fn link_name(machine: &Machine) -> Option<&str> {
    machine.cart.link.then(|| machine.cart.id())
}

pub enum Console {
    One(Box<slime_core::Machine>),
    Two(Box<Machine>),
    /// Slime Station 1, which is no console, but plays its programs in the same way.
    Station(Box<Computer>),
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
            return Ok(Console::computer(Some(rom)));
        }
        if slime_core2::cart::is_for::<Station>(&rom) {
            let machine = Machine::station(rom).map_err(|error| error.to_string())?;
            return Ok(Console::Station(Box::new(Computer::new(machine))));
        }
        let cart = slime_core::Cart::load(rom).map_err(|error| error.to_string())?;
        Ok(Console::One(Box::new(slime_core::Machine::new(cart))))
    }

    /// Switch on Slime Station 1, perhaps with a cartridge in its reader. That can be one of the older
    /// consoles too, and the BIOS says if it cannot start.
    pub fn computer(cartridge: Option<Vec<u8>>) -> Console {
        Console::Station(Box::new(Computer::new(station(cartridge))))
    }

    /// Put a disk in the computer, before its first frame. What is missing at its end is 0.
    pub fn insert_disk(&mut self, data: Vec<u8>) {
        if let Console::Station(computer) = self {
            computer.insert_disk(data);
        }
    }

    /// Everything on the computer's disk, or nothing if it has none.
    pub fn disk(&self) -> &[u8] {
        match self {
            Console::Station(computer) => computer.disk().map_or(&[], Device::data),
            _ => &[],
        }
    }

    /// Which 64 KB of the disk have changed, counted from 0: one at a time, until there are none.
    pub fn take_disk_change(&mut self) -> Option<usize> {
        match self {
            Console::Station(computer) => computer.disk_mut()?.take_change(),
            _ => None,
        }
    }

    /// Where messages for other machines come and go, for whoever connects them. `None` for what is on no
    /// network, such as a game that does not use the link port.
    pub fn network(&mut self) -> Option<&mut Network> {
        match self {
            Console::Two(machine) => machine.link(),
            Console::Station(computer) => computer.network(),
            _ => None,
        }
    }

    /// Who understands its messages: those with the same name. That is the ID of a game that uses the link
    /// port, or [`COMPUTERS`] for Slime Station 1's own programs. `None` if it is on no network.
    pub fn network_name(&self) -> Option<&str> {
        match self {
            Console::One(_) => None,
            Console::Two(machine) => link_name(machine),
            Console::Station(computer) => computer.network_name(),
        }
    }

    /// Say what time it is now: seconds since 1995 began, in the person's own time.
    pub fn set_clock(&mut self, seconds: u32) {
        if let Console::Station(computer) = self {
            computer.machine.set_clock(seconds);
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
            Console::Station(computer) => computer.reset(),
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
            Console::Station(computer) => computer.uses_sticks(),
        }
    }

    /// Whether this is a computer whose keyboard does something. If not, its keys can be a pad, also while
    /// the computer runs an older console.
    pub fn has_keyboard(&self) -> bool {
        matches!(self, Console::Station(computer) if !computer.is_older())
    }

    /// Say that something happened on the keyboard, if there is one. The program sees it from the next
    /// frame.
    pub fn add_key(&mut self, event: KeyEvent) {
        if let Console::Station(computer) = self {
            computer.machine.add_key(event);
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
            Console::Station(computer) => computer.set_pad(port, pad),
        }
    }

    /// Run one frame. If the machine stops, the error is its report.
    pub fn run_frame(&mut self) -> Result<(), String> {
        match self {
            Console::One(m) => m.run_frames(1).map_err(|report| report.to_string()),
            Console::Two(m) => m.run_frames(1).map_err(|report| report.to_string()),
            Console::Station(computer) => computer.run_frame(),
        }
    }

    /// Let so many [`Painter`]s draw the computer's 3D, or none. Call it before the first frame. The older
    /// consoles have so few pixels that they need none, except in a computer.
    pub fn share_scenes(&mut self, painters: usize) {
        if let Console::Station(computer) = self {
            computer.share_scenes(painters);
        }
    }

    /// Run one frame together with the painters, or go on with it. It has ended with [`Progress::Done`].
    /// Until then, do what it says and call this again.
    pub fn run_shared_frame(&mut self) -> Result<Progress, String> {
        match self {
            Console::Station(computer) => computer.run_shared_frame(),
            _ => self.run_frame().map(|()| Progress::Done),
        }
    }

    /// Give the computer what a painter has drawn.
    pub fn add_rows(&mut self, rows: &[u8]) {
        if let Console::Station(computer) = self {
            computer.add_rows(rows);
        }
    }

    /// For a host that is too slow to draw an older game finer in a computer: only enlarge its picture until
    /// the computer is reset. Returns whether that is new. The game cannot tell.
    pub fn draw_enlarged(&mut self) -> bool {
        if let Console::Station(computer) = self { computer.draw_enlarged() } else { false }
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

    /// Save RAM, or the settings of a computer.
    pub fn save(&self) -> &[u8] {
        match self {
            Console::One(m) => m.save(),
            Console::Two(m) => m.save(),
            Console::Station(computer) => computer.machine.save(),
        }
    }

    /// Put earlier save RAM back, before the game starts.
    ///
    /// # Panics
    /// If its size is wrong.
    pub fn load_save(&mut self, save: &[u8]) {
        match self {
            Console::One(m) => m.load_save(save),
            Console::Two(m) => m.load_save(save),
            Console::Station(computer) => computer.machine.load_save(save),
        }
    }

    /// Whether save RAM has changed since the last call.
    pub fn take_save_changed(&mut self) -> bool {
        match self {
            Console::One(m) => m.take_save_changed(),
            Console::Two(m) => m.take_save_changed(),
            Console::Station(computer) => computer.machine.take_save_changed(),
        }
    }

    /// Save RAM of an older cartridge in a computer, which is apart from the computer's own settings. It is
    /// empty if there is none, or if it has not run and nothing was put back.
    pub fn cartridge_save(&self) -> &[u8] {
        if let Console::Station(computer) = self { computer.cartridge_save() } else { &[] }
    }

    /// Put that back, before the first frame. If its size is wrong, the cartridge starts without it.
    pub fn load_cartridge_save(&mut self, save: Vec<u8>) {
        if let Console::Station(computer) = self {
            computer.load_cartridge_save(save);
        }
    }

    /// Whether that has changed since the last call.
    pub fn take_cartridge_save_changed(&mut self) -> bool {
        if let Console::Station(computer) = self { computer.take_cartridge_save_changed() } else { false }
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
            (Console::Station(c), Memory::Work) => (Some(Station::RAM.start), c.machine.ram_mut()),
            (Console::Station(c), Memory::Video) => (Some(Station::VIDEO.start), c.machine.video_mut()),
            (Console::Station(c), Memory::Save) => (None, c.machine.save_mut()),
        }
    }
}
