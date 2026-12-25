//! The whole console: its state, reset, and the passing of time.

use crate::alu::Flags;
use crate::cart::Cart;
use crate::input::{PORTS, Port};
use crate::memory::{RAM, RAM_END, SAVE_SIZE, TABLES, TABLES_END, VIDEO, VIDEO_END};
use crate::random::Random;
use crate::scene::Scene;
use crate::sound::Sound;
use crate::sprite::Sprites;
use crate::stop::{Report, Stop};
use crate::video::{HEIGHT, Video};
use alloc::vec;
use alloc::vec::Vec;
use core::fmt;

pub const CYCLES_PER_LINE: u64 = 1280;
pub const LINES_PER_FRAME: u64 = 320;
pub const CYCLES_PER_FRAME: u64 = CYCLES_PER_LINE * LINES_PER_FRAME;
/// The first line of vertical blank.
pub const VBLANK_LINE: u16 = HEIGHT as u16;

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

#[derive(Clone, Debug)]
pub struct Machine {
    pub cart: Cart,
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
    pub(crate) ports: [Port; PORTS],
    /// Cycles that the current instruction takes on top of its own, for a copy.
    pub(crate) halt: u64,
    /// Cycles since reset. The line and frame are worked out from it.
    pub(crate) cycles: u64,
    pub(crate) int_enable: u16,
    pub(crate) line_target: u16,
    /// Interrupts that are due but have not run.
    pub(crate) pending: u16,
    pub(crate) random: Random,
    pub(crate) log: Vec<u8>,
    pub(crate) stopped: Option<Report>,
}

impl Machine {
    pub fn new(cart: Cart) -> Machine {
        Machine {
            cpu: Cpu {
                r: [0; 16],
                pc: cart.reset,
                sp: RAM_END,
                flags: Flags::default(),
                interrupts: false,
                sleep: Sleep::Awake,
            },
            cart,
            ram: vec![0; (RAM_END - RAM) as usize],
            video: vec![0; (VIDEO_END - VIDEO) as usize],
            tables: vec![0; (TABLES_END - TABLES) as usize],
            save: vec![0; SAVE_SIZE],
            save_changed: false,
            video_unit: Video::new(),
            sprites: Sprites::default(),
            sound: Sound::new(),
            scene: Scene::default(),
            ports: Default::default(),
            halt: 0,
            cycles: 0,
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
        self.try_step().map_err(|reason| self.stop(reason))
    }

    /// Run until `frames` more frames have started.
    pub fn run_frames(&mut self, frames: u64) -> Result<(), Report> {
        if let Some(report) = &self.stopped {
            return Err(report.clone());
        }
        let end = (self.cycles / CYCLES_PER_FRAME + frames) * CYCLES_PER_FRAME;
        while self.cycles < end {
            if let Err(reason) = self.try_step() {
                return Err(self.stop(reason));
            }
        }
        Ok(())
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
            Ok(CYCLES_PER_LINE - self.cycles % CYCLES_PER_LINE)
        } else {
            self.execute()
        };
        match result {
            Ok(cycles) => {
                let halt = core::mem::take(&mut self.halt);
                self.advance(cycles + halt)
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

    /// Cycles since reset.
    pub fn cycles(&self) -> u64 {
        self.cycles
    }

    /// The line being drawn, 0-319.
    pub fn line(&self) -> u16 {
        (self.cycles / CYCLES_PER_LINE % LINES_PER_FRAME) as u16
    }

    /// Frames since reset. Wraps.
    pub fn frame(&self) -> u16 {
        (self.cycles / CYCLES_PER_FRAME) as u16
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
    /// If it is not [`SAVE_SIZE`] bytes.
    pub fn load_save(&mut self, save: &[u8]) {
        self.save.copy_from_slice(save);
    }

    /// Whether the game wrote to save RAM since the last call.
    pub fn take_save_changed(&mut self) -> bool {
        core::mem::take(&mut self.save_changed)
    }

    /// The lowest bit of the number of vertical blanks that have started.
    pub(crate) fn vblank_parity(&self) -> u8 {
        let blank_lines = LINES_PER_FRAME - u64::from(VBLANK_LINE);
        (((self.cycles + blank_lines * CYCLES_PER_LINE) / CYCLES_PER_FRAME) & 1) as u8
    }

    #[inline]
    fn advance(&mut self, cycles: u64) -> Result<(), Stop> {
        let end = self.cycles + cycles;
        let mut line_end = self.cycles - self.cycles % CYCLES_PER_LINE + CYCLES_PER_LINE;
        // Only a copy can take several lines.
        while end >= line_end {
            self.cycles = line_end;
            self.start_line()?;
            line_end += CYCLES_PER_LINE;
        }
        self.cycles = end;
        Ok(())
    }

    /// What happens on a line's first cycle, before the next instruction.
    fn start_line(&mut self) -> Result<(), Stop> {
        let line = self.line();
        if line < VBLANK_LINE {
            self.draw_line(line.into())?;
        }
        self.make_sound(line);
        if line == VBLANK_LINE {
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
        Ok(())
    }

    fn enter_interrupt(&mut self) -> Result<u64, Stop> {
        let (bit, vector, name) = if self.pending & INT_VBLANK != 0 {
            (INT_VBLANK, self.cart.vblank, "vertical blank")
        } else {
            (INT_LINE, self.cart.line, "line")
        };
        if vector == 0 {
            return Err(Stop::NoHandler(name));
        }
        self.push_for_interrupt()?;
        self.pending &= !bit;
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
