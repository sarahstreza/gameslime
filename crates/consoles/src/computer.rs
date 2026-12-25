//! Slime Station 1 with everything around its main board: its BIOS, and the older console that it turns
//! into when a cartridge asks for one.
//!
//! That console is a whole one, with its own speed and memory, so a game cannot tell where it is. The
//! computer only shows its picture larger, passes the pads on and keeps its save RAM.

use crate::{COMPUTERS, link_name};
use slime_core::video::SCREEN;
use slime_core2::input::{PORTS, Pad};
use slime_core2::station::HandOver;
use slime_core2::{Cart, Device, Machine, Model, Network, Progress, Station, Two, cart};

/// The ROM, from `games/station/bios`.
static BIOS: &[u8] = include_bytes!(concat!(env!("OUT_DIR"), "/bios.slime"));
/// Where the hard drive, the cartridges and the network adapter are.
const DISK: usize = 0;
const READER: usize = 1;
const NETWORK: usize = 2;

const WIDTH: usize = Station::WIDTH;
const HEIGHT: usize = Station::HEIGHT;

/// Slime Station 1 with its BIOS, a network adapter and, if there is one, a cartridge.
pub fn station(cartridge: Option<Vec<u8>>) -> Machine<Station> {
    let mut machine = Machine::station(BIOS.to_vec()).expect("the BIOS is valid");
    machine.plug(READER, cartridge.map(Device::cartridge));
    machine.plug(NETWORK, Some(Device::network_adapter()));
    machine
}

pub struct Computer {
    pub machine: Machine<Station>,
    /// The console that runs in its place.
    inside: Option<Inside>,
    pads: [Option<Pad>; PORTS],
    /// Save RAM of an older cartridge, while no console has it.
    save: Vec<u8>,
    /// How many painters draw the 3D.
    painters: usize,
    /// How many machines they have had to do with.
    machines: u16,
    /// The cycle at which the frame ends that has begun.
    end: Option<u64>,
}

/// An older console, and its picture at the size of the computer's screen.
struct Inside {
    console: Older,
    picture: Vec<u8>,
}

enum Older {
    One(Box<slime_core::Machine>),
    Two(Box<Machine>),
}

/// Do something that both can do.
macro_rules! on {
    ($console:expr, $m:ident => $do:expr) => {
        match $console {
            Older::One($m) => $do,
            Older::Two($m) => $do,
        }
    };
}

impl Older {
    /// `None` if the cartridge is not valid.
    fn start(rom: &[u8], sharp: bool) -> Option<Older> {
        if cart::is_for::<Two>(rom) {
            let mut machine = Machine::new(Cart::load(rom.to_vec()).ok()?);
            machine.set_sharp(sharp);
            return Some(Older::Two(Box::new(machine)));
        }
        let cart = slime_core::Cart::load(rom.to_vec()).ok()?;
        Some(Older::One(Box::new(slime_core::Machine::new(cart))))
    }

    fn save(&self) -> &[u8] {
        on!(self, m => m.save())
    }
}

/// Put a picture in the middle of the screen, with each pixel as a square of `scale` pixels.
fn enlarge(picture: &[u8], [width, height]: [usize; 2], scale: usize, screen: &mut [u8]) {
    let (left, top) = ((WIDTH - width * scale) / 2, (HEIGHT - height * scale) / 2);
    for (row, pixels) in picture.chunks_exact(width * 4).enumerate() {
        let lines = &mut screen[(top + row * scale) * WIDTH * 4..][..scale * WIDTH * 4];
        let (first, others) = lines.split_at_mut(WIDTH * 4);
        let targets = first[left * 4..][..width * scale * 4].chunks_exact_mut(scale * 4);
        for (target, pixel) in targets.zip(pixels.as_chunks::<4>().0) {
            target.as_chunks_mut::<4>().0.fill(*pixel);
        }
        others.chunks_exact_mut(WIDTH * 4).for_each(|line| line.copy_from_slice(first));
    }
}

impl Inside {
    /// Show the last finished picture of the console.
    fn show(&mut self) {
        match &self.console {
            Older::One(m) => enlarge(m.picture(), [SCREEN; 2], HEIGHT / SCREEN, &mut self.picture),
            Older::Two(m) => match m.sharp_picture() {
                Some(picture) => self.picture.copy_from_slice(picture),
                None => enlarge(m.picture(), [Two::WIDTH, Two::HEIGHT], WIDTH / Two::WIDTH, &mut self.picture),
            },
        }
    }
}

impl Computer {
    pub fn new(machine: Machine<Station>) -> Computer {
        Computer { machine, inside: None, pads: [None; PORTS], save: Vec::new(), painters: 0, machines: 0, end: None }
    }

    pub fn insert_disk(&mut self, data: Vec<u8>) {
        self.machine.plug(DISK, Some(Device::disk(data)));
    }

    pub fn disk(&self) -> Option<&Device> {
        self.machine.device(DISK)
    }

    pub fn disk_mut(&mut self) -> Option<&mut Device> {
        self.machine.device_mut(DISK)
    }

    pub fn network(&mut self) -> Option<&mut Network> {
        match &mut self.inside {
            None => self.machine.device_mut(NETWORK).and_then(Device::network),
            // The adapter becomes the link port of the console.
            Some(Inside { console: Older::Two(m), .. }) => m.link(),
            Some(Inside { console: Older::One(_), .. }) => None,
        }
    }

    pub fn network_name(&self) -> Option<&str> {
        match &self.inside {
            None => self.machine.device(NETWORK).map(|_| COMPUTERS),
            Some(Inside { console: Older::Two(m), .. }) => link_name(m),
            Some(Inside { console: Older::One(_), .. }) => None,
        }
    }

    /// Whether an older console runs in its place.
    pub fn is_older(&self) -> bool {
        self.inside.is_some()
    }

    /// Switch it off and on. What is in the ports stays, and so does what is saved.
    pub fn reset(&mut self) {
        if let Some(inside) = self.inside.take() {
            self.save = inside.console.save().to_vec();
        }
        self.machine.restart();
        self.end = None;
        self.share_scenes(self.painters);
    }

    /// Let so many painters draw the 3D of what runs.
    pub fn share_scenes(&mut self, painters: usize) {
        self.painters = painters;
        self.machines = self.machines.wrapping_add(1);
        match &mut self.inside {
            None => self.machine.share_scenes(painters, self.machines),
            Some(Inside { console: Older::Two(m), .. }) => m.share_scenes(painters, self.machines),
            Some(Inside { console: Older::One(_), .. }) => (),
        }
    }

    pub fn add_rows(&mut self, rows: &[u8]) {
        match &mut self.inside {
            None => self.machine.add_rows(rows),
            Some(Inside { console: Older::Two(m), .. }) => m.add_rows(rows),
            Some(Inside { console: Older::One(_), .. }) => (),
        }
    }

    /// Run one frame of what runs. If it stops, the error is its report.
    ///
    /// # Panics
    /// If there are painters.
    pub fn run_frame(&mut self) -> Result<(), String> {
        assert_eq!(self.painters, 0, "painters need `run_shared_frame`");
        self.run_shared_frame().map(|_| ())
    }

    /// The same, or go on with one that has to wait for painters.
    pub fn run_shared_frame(&mut self) -> Result<Progress, String> {
        fn run<M: Model>(machine: &mut Machine<M>, end: &mut Option<u64>) -> Result<Progress, String> {
            let until = *end.get_or_insert_with(|| machine.end_of(1));
            let progress = machine.run_shared(until).map_err(|report| report.to_string())?;
            if progress == Progress::Done {
                *end = None;
            }
            Ok(progress)
        }
        if let Some(inside) = &mut self.inside {
            let progress = match &mut inside.console {
                Older::One(m) => m.run_frames(1).map(|()| Progress::Done).map_err(|report| report.to_string()),
                Older::Two(m) => run(m, &mut self.end),
            };
            if matches!(progress, Ok(Progress::Done) | Err(_)) {
                inside.show();
            }
            return progress;
        }
        let progress = run(&mut self.machine, &mut self.end)?;
        if progress == Progress::Done
            && let Some(wish) = self.machine.take_hand_over()
        {
            self.hand_over(wish);
        }
        Ok(progress)
    }

    /// Become the console that a cartridge is for. If it is not valid, the BIOS goes on and says so.
    fn hand_over(&mut self, HandOver { port, enlarged }: HandOver) {
        let rom = self.machine.device(port).map_or(&[][..], Device::given);
        let Some(mut console) = Older::start(rom, !enlarged) else { return };
        if console.save().len() == self.save.len() {
            on!(&mut console, m => m.load_save(&self.save));
        }
        // The rest of what the BIOS had to play is not for this console.
        self.machine.take_samples();
        self.inside = Some(Inside { console, picture: [0, 0, 0, 255].repeat(WIDTH * HEIGHT) });
        for (port, pad) in self.pads.into_iter().enumerate() {
            self.set_pad(port, pad);
        }
        self.share_scenes(self.painters);
    }

    /// From now on, only enlarge the picture of the console that runs. Returns whether that is new.
    pub fn draw_enlarged(&mut self) -> bool {
        let Some(Inside { console: Older::Two(machine), .. }) = &mut self.inside else { return false };
        let is_new = machine.sharp_picture().is_some();
        machine.set_sharp(false);
        is_new
    }

    pub fn set_pad(&mut self, port: usize, pad: Option<Pad>) {
        self.pads[port] = pad;
        match &mut self.inside {
            None => self.machine.set_pad(port, pad),
            Some(Inside { console: Older::One(m), .. }) => m.set_pad(port, pad.map(|pad| pad.held)),
            Some(Inside { console: Older::Two(m), .. }) => m.set_pad(port, pad),
        }
    }

    pub fn uses_sticks(&self) -> bool {
        match &self.inside {
            None => self.machine.cart.sticks,
            Some(Inside { console: Older::One(_), .. }) => false,
            Some(Inside { console: Older::Two(m), .. }) => m.cart.sticks,
        }
    }

    pub fn picture(&self) -> &[u8] {
        self.inside.as_ref().map_or(self.machine.picture(), |inside| &inside.picture)
    }

    pub fn take_samples(&mut self) -> Vec<[i16; 2]> {
        match &mut self.inside {
            None => self.machine.take_samples(),
            Some(inside) => on!(&mut inside.console, m => m.take_samples()),
        }
    }

    pub fn log(&self) -> &[u8] {
        match &self.inside {
            None => self.machine.log(),
            Some(inside) => on!(&inside.console, m => m.log()),
        }
    }

    /// Save RAM of the older cartridge in the reader, or nothing if it has not run.
    pub fn cartridge_save(&self) -> &[u8] {
        self.inside.as_ref().map_or(&self.save, |inside| inside.console.save())
    }

    /// Put that back, before the first frame. Of another size, it is another cartridge's, and is ignored.
    pub fn load_cartridge_save(&mut self, save: Vec<u8>) {
        self.save = save;
    }

    pub fn take_cartridge_save_changed(&mut self) -> bool {
        self.inside.as_mut().is_some_and(|inside| on!(&mut inside.console, m => m.take_save_changed()))
    }
}
