//! The whole console: its state, reset, and the passing of time.

use crate::alu::Flags;
use crate::cart::Cart;
use crate::input::{PORTS, Port};
use crate::memory::{TABLES, TABLES_END};
use crate::model::{Model, Specs, Two};
use crate::random::Random;
use crate::scene::Scene;
use crate::sharp::Sharp;
use crate::sound::Sound;
use crate::sprite::Sprites;
use crate::stop::{Report, Stop};
use crate::video::Video;
use alloc::boxed::Box;
use alloc::vec;
use alloc::vec::Vec;
use core::fmt;

pub(crate) const INT_VBLANK: u16 = 1;
pub(crate) const INT_LINE: u16 = 2;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Cpu {
    pub r: [u16; 16],
    pub pc: u32,
    pub sp: u32,
    pub flags: Flags,
    /// Whether interrupts are allowed: `ei` and `di`.
    pub interrupts: bool,
    pub sleep: Sleep,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Sleep {
    Awake,
    /// In `wait`, until an interrupt is due.
    UntilInterrupt,
    /// In `vsync`, until vertical blank starts.
    UntilVblank,
}

/// The part of work RAM that the stack may use.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) struct Stack {
    pub low: u32,
    /// Where `SP` is when the stack is empty.
    pub high: u32,
}

/// Where the CPU goes at each interrupt, or 0. Their order is that of the bits of `INT_ENABLE`, and
/// the first that is due goes first.
pub(crate) type Handlers = [u32; HANDLERS.len()];
const HANDLERS: [&str; 5] = ["vertical blank", "line", "timer", "keyboard", "device"];

/// An instruction that has been carried out, while its time has not yet passed.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Rest {
    /// The cycle at which it ends.
    end: u64,
    /// Where the CPU was before it.
    pc: u32,
    sp: u32,
}

/// Why [`Machine::run_shared`] has returned.
#[derive(Clone, PartialEq, Eq, Debug)]
pub enum Progress {
    /// The machine has got where it should.
    Done,
    /// Each painter has to draw what this message says. The machine can go on in the meantime.
    Draw(Vec<u8>),
    /// It cannot go on until all painters have given it what they drew.
    Wait,
}

#[derive(Clone, Debug)]
pub struct Machine<M: Model = Two> {
    pub cart: Cart,
    pub(crate) specs: Specs,
    pub(crate) stack: Stack,
    pub(crate) handlers: Handlers,
    /// What only this model has.
    pub(crate) devices: M::Devices,
    pub cpu: Cpu,
    pub(crate) ram: Vec<u8>,
    pub(crate) video: Vec<u8>,
    /// The sprite table and the palettes.
    pub(crate) tables: Vec<u8>,
    pub(crate) save: Vec<u8>,
    pub(crate) save_changed: bool,
    pub(crate) video_unit: Video,
    pub(crate) sprites: Sprites,
    pub(crate) sound: Sound,
    pub(crate) scene: Scene,
    /// A second picture with more pixels, if somebody wants one. Nothing else depends on it.
    pub(crate) sharp: Option<Box<Sharp>>,
    pub(crate) ports: [Port; PORTS],
    /// Cycles that the current instruction takes on top of its own, for a copy.
    pub(crate) halt: u64,
    /// Cycles since reset. The line and frame are worked out from it.
    pub(crate) cycles: u64,
    /// The cycle at which the next line starts.
    pub(crate) line_end: u64,
    /// Where the loop that runs it stops. The 3D unit makes it stop at once.
    pub(crate) until: u64,
    /// What is left of an instruction that has to wait for a picture.
    pub(crate) rest: Option<Rest>,
    pub(crate) int_enable: u16,
    pub(crate) line_target: u16,
    /// Interrupts that are due but have not run.
    pub(crate) pending: u16,
    pub(crate) random: Random,
    pub(crate) log: Vec<u8>,
    pub(crate) stopped: Option<Report>,
}

impl Machine {
    /// Game Slime 2 with a cartridge.
    pub fn new(cart: Cart) -> Machine {
        Machine::with_specs(cart, Two::SPECS)
    }
}

impl<M: Model> Machine<M> {
    pub(crate) fn with_specs(cart: Cart, specs: Specs) -> Machine<M> {
        let stack = Stack { low: cart.stack_limit, high: M::RAM.start + specs.ram };
        Machine {
            cpu: Cpu {
                r: [0; 16],
                pc: cart.reset,
                sp: stack.high,
                flags: Flags::default(),
                interrupts: false,
                sleep: Sleep::Awake,
            },
            stack,
            handlers: [cart.vblank, cart.line, 0, 0, 0],
            devices: M::Devices::default(),
            cart,
            ram: vec![0; specs.ram as usize],
            video: vec![0; specs.video as usize],
            tables: vec![0; (TABLES_END - TABLES) as usize],
            save: vec![0; M::SAVE_SIZE],
            save_changed: false,
            video_unit: Video::new::<M>(),
            sprites: Sprites::default(),
            sound: Sound::new(),
            scene: Scene::default(),
            sharp: None,
            ports: Default::default(),
            halt: 0,
            cycles: 0,
            line_end: specs.cycles_per_line.into(),
            until: 0,
            rest: None,
            specs,
            int_enable: 0,
            line_target: 0,
            pending: 0,
            random: Random::new(0),
            log: Vec::new(),
            stopped: None,
        }
    }

    /// Run one instruction, enter one interrupt, or sleep until the next line.
    /// Once the machine has stopped, this returns the same report every time.
    pub fn step(&mut self) -> Result<(), Report> {
        if let Some(report) = &self.stopped {
            return Err(report.clone());
        }
        self.try_step().or_else(|reason| M::recover(self, reason)).map_err(|reason| self.stop(reason))?;
        if self.scene.has_work() {
            self.draw_scene();
            self.end_instruction()?;
        }
        Ok(())
    }

    /// Run until `frames` more frames have started.
    pub fn run_frames(&mut self, frames: u64) -> Result<(), Report> {
        let end = self.end_of(frames);
        while !self.run_until(end)? {
            self.draw_scene();
        }
        Ok(())
    }

    /// The cycle at which `frames` more frames have started.
    pub fn end_of(&self, frames: u64) -> u64 {
        (self.cycles / self.cycles_per_frame() + frames) * self.cycles_per_frame()
    }

    /// Run until a cycle, with the painters that [`Machine::share_scenes`] has announced. Call it again with
    /// the same `end` until it is done.
    pub fn run_shared(&mut self, end: u64) -> Result<Progress, Report> {
        loop {
            if self.run_until(end)? {
                return Ok(Progress::Done);
            }
            if !self.scene.has_work() {
                return Ok(Progress::Wait);
            }
            if let Some(message) = self.share_scene() {
                return Ok(Progress::Draw(message));
            }
        }
    }

    /// Run until a cycle, or until the 3D unit needs something. Returns whether it is the cycle.
    fn run_until(&mut self, end: u64) -> Result<bool, Report> {
        if let Some(report) = &self.stopped {
            return Err(report.clone());
        }
        self.until = end;
        self.end_instruction()?;
        while self.cycles < self.until {
            if let Err(reason) = self.try_step().or_else(|reason| M::recover(self, reason)) {
                return Err(self.stop(reason));
            }
        }
        Ok(self.until == end)
    }

    /// Let the rest of an instruction's time go by, if it had to wait for a picture.
    fn end_instruction(&mut self) -> Result<(), Report> {
        let Some(Rest { end, pc, sp }) = self.rest.take() else { return Ok(()) };
        if let Err(reason) = self.pass(end, pc, sp) {
            (self.cpu.pc, self.cpu.sp) = (pc, sp);
            M::recover(self, reason).map_err(|reason| self.stop(reason))?;
        }
        Ok(())
    }

    /// Leave [`Machine::run_until`] after this instruction.
    pub(crate) fn pause(&mut self) {
        self.until = 0;
    }

    /// One step of a machine that has not stopped. If an instruction fails, it has changed
    /// nothing. If a line cannot be drawn, time has reached that line.
    #[inline]
    fn try_step(&mut self) -> Result<(), Stop> {
        // Every check comes before any change, apart from these two. Saving all
        // the registers here would make each instruction several times slower.
        let (pc, sp) = (self.cpu.pc, self.cpu.sp);
        let result = if self.pending != 0 && self.cpu.interrupts {
            self.enter_interrupt()
        } else if self.cpu.sleep != Sleep::Awake {
            Ok(self.line_end - self.cycles)
        } else {
            self.execute()
        };
        match result {
            Ok(cycles) => {
                let halt = core::mem::take(&mut self.halt);
                self.pass(self.cycles + cycles + halt, pc, sp)
            }
            Err(reason) => {
                (self.cpu.pc, self.cpu.sp) = (pc, sp);
                Err(reason)
            }
        }
    }

    #[cold]
    fn stop(&mut self, reason: Stop) -> Report {
        let report = Report { reason, cpu: self.cpu, instruction: self.code(self.cpu.pc).ok() };
        self.stopped = Some(report.clone());
        report
    }

    /// The machine's speed and memory.
    pub fn specs(&self) -> Specs {
        self.specs
    }

    pub(crate) fn cycles_per_frame(&self) -> u64 {
        u64::from(self.specs.cycles_per_line) * M::LINES
    }

    /// Cycles since reset.
    pub fn cycles(&self) -> u64 {
        self.cycles
    }

    /// The line being drawn, from 0.
    pub fn line(&self) -> u16 {
        (self.cycles / u64::from(self.specs.cycles_per_line) % M::LINES) as u16
    }

    /// Frames since reset. Wraps.
    pub fn frame(&self) -> u16 {
        (self.cycles / self.cycles_per_frame()) as u16
    }

    /// Text written to the debug log.
    pub fn log(&self) -> &[u8] {
        &self.log
    }

    /// Save RAM.
    pub fn save(&self) -> &[u8] {
        &self.save
    }

    /// Put earlier save RAM back, before the game starts.
    ///
    /// # Panics
    /// If its size is wrong.
    pub fn load_save(&mut self, save: &[u8]) {
        self.save.copy_from_slice(save);
    }

    /// Whether the game wrote to save RAM since the last call.
    pub fn take_save_changed(&mut self) -> bool {
        core::mem::take(&mut self.save_changed)
    }

    /// The lowest bit of the number of vertical blanks that have started.
    pub(crate) fn vblank_parity(&self) -> u8 {
        let blank_lines = M::LINES - M::HEIGHT as u64;
        let blank = blank_lines * u64::from(self.specs.cycles_per_line);
        (((self.cycles + blank) / self.cycles_per_frame()) & 1) as u8
    }

    /// Let time go by until the end of an instruction. `pc` and `sp` are from before it.
    #[inline]
    fn pass(&mut self, end: u64, pc: u32, sp: u32) -> Result<(), Stop> {
        // Only a copy can take several lines.
        while end >= self.line_end {
            if self.scene.is_late(self.line_end) && self.starts_vblank() {
                self.rest = Some(Rest { end, pc, sp });
                self.pause();
                return Ok(());
            }
            self.cycles = self.line_end;
            self.line_end += u64::from(self.specs.cycles_per_line);
            self.start_line()?;
        }
        self.cycles = end;
        Ok(())
    }

    /// Whether the next line is the first of vertical blank.
    fn starts_vblank(&self) -> bool {
        self.line_end / u64::from(self.specs.cycles_per_line) % M::LINES == M::HEIGHT as u64
    }

    /// What happens on a line's first cycle, before the next instruction.
    fn start_line(&mut self) -> Result<(), Stop> {
        let line = self.line();
        // Everything else happens even if the line cannot be drawn.
        let drawn = if usize::from(line) < M::HEIGHT { self.draw_line(line.into()) } else { Ok(()) };
        self.make_sound(line);
        if usize::from(line) == M::HEIGHT {
            self.finish_picture();
            self.finish_scene();
            self.update_input();
            self.pending |= self.int_enable & INT_VBLANK;
            if self.cpu.sleep == Sleep::UntilVblank {
                self.cpu.sleep = Sleep::Awake;
            }
        }
        if line == self.line_target {
            self.pending |= self.int_enable & INT_LINE;
        }
        M::start_line(self, line);
        drawn
    }

    fn enter_interrupt(&mut self) -> Result<u64, Stop> {
        let number = self.pending.trailing_zeros() as usize;
        let vector = self.handlers[number];
        if vector == 0 {
            return Err(Stop::NoHandler(HANDLERS[number]));
        }
        self.push_for_interrupt()?;
        self.pending &= !(1 << number);
        self.cpu.interrupts = false;
        self.cpu.sleep = Sleep::Awake;
        self.cpu.pc = vector;
        Ok(5)
    }
}

impl fmt::Display for Cpu {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        for (i, value) in self.r.iter().enumerate() {
            write!(f, "r{i}=${value:04X}{}", if i % 8 == 7 { '\n' } else { ' ' })?;
        }
        let Flags { z, c, n, v } = self.flags;
        write!(f, "PC=${:06X} SP=${:06X} flags=", self.pc, self.sp)?;
        for (letter, set) in [('Z', z), ('C', c), ('N', n), ('V', v), ('I', self.interrupts)] {
            write!(f, "{}", if set { letter } else { '-' })?;
        }
        Ok(())
    }
}
