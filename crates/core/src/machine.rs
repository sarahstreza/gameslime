//! The whole console: its state, reset, and the passing of time.

use crate::alu::Flags;
use crate::cart::Cart;
use crate::input::{PORTS, Port};
use crate::memory::{PALETTE, RAM_START, REGISTERS, SAVE_SIZE, SPRITES};
use crate::palette::reset_color;
use crate::random::Random;
use crate::sound::Sound;
use crate::stop::{Report, Stop};
use crate::video::Video;
use alloc::vec;
use alloc::vec::Vec;
use core::fmt;

pub const CYCLES_PER_LINE: u64 = 1024;
pub const LINES_PER_FRAME: u64 = 160;
pub const CYCLES_PER_FRAME: u64 = CYCLES_PER_LINE * LINES_PER_FRAME;
/// The first line of vertical blank.
pub const VBLANK_LINE: u8 = 128;

pub(crate) const INT_VBLANK: u8 = 1;
pub(crate) const INT_LINE: u8 = 2;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Cpu {
    pub r: [u8; 8],
    pub pc: u16,
    pub sp: u16,
    pub flags: Flags,
    /// Whether interrupts are allowed: `ei` and `di`.
    pub interrupts: bool,
    /// The bank in the ROM window.
    pub bank: u8,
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
    /// $8000-$FBFF: work RAM, the sprite table and the palette.
    pub(crate) ram: Vec<u8>,
    pub(crate) video: Vec<u8>,
    pub(crate) video_unit: Video,
    pub(crate) audio: Vec<u8>,
    pub(crate) sound: Sound,
    pub(crate) ports: [Port; PORTS],
    pub(crate) save: Vec<u8>,
    pub(crate) save_changed: bool,
    /// Cycles the CPU must still wait for the copy its last instruction started.
    pub(crate) halt: u64,
    /// Cycles since reset. The line and frame are worked out from it.
    pub(crate) cycles: u64,
    /// The cycle on which the next sound sample is taken.
    pub(crate) next_sample: u64,
    pub(crate) int_enable: u8,
    pub(crate) line_target: u8,
    /// Interrupts that are due but have not run.
    pub(crate) pending: u8,
    pub(crate) random: Random,
    pub(crate) log: Vec<u8>,
    pub(crate) stopped: Option<Report>,
}

impl Machine {
    pub fn new(cart: Cart) -> Machine {
        let mut machine = Machine {
            cpu: Cpu {
                r: [0; 8],
                pc: cart.reset,
                sp: SPRITES,
                flags: Flags::default(),
                interrupts: false,
                bank: 0,
                sleep: Sleep::Awake,
            },
            cart,
            ram: vec![0; usize::from(REGISTERS - RAM_START)],
            video: vec![0; 0x1_0000],
            video_unit: Video::new(),
            audio: vec![0; 0x1_0000],
            sound: Sound::new(),
            ports: [Port::default(); PORTS],
            save: vec![0; SAVE_SIZE],
            save_changed: false,
            halt: 0,
            cycles: 0,
            next_sample: Sound::new().next_sample(),
            int_enable: 0,
            line_target: 0,
            pending: 0,
            random: Random::new(0),
            log: Vec::new(),
            stopped: None,
        };
        for index in 0..=255u8 {
            for (channel, value) in (0..).zip(reset_color(index)) {
                machine.poke(PALETTE + u16::from(index) * 4 + channel, value);
            }
        }
        machine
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
    /// nothing. If a line cannot be drawn or a sound played, time has reached that moment.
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
        let report = Report { reason, cpu: self.cpu, instruction: self.instruction_bytes().ok() };
        self.stopped = Some(report.clone());
        report
    }

    /// Cycles since reset.
    pub fn cycles(&self) -> u64 {
        self.cycles
    }

    /// The line being drawn, 0-159.
    pub fn line(&self) -> u8 {
        (self.cycles / CYCLES_PER_LINE % LINES_PER_FRAME) as u8
    }

    /// Frames since reset. Wraps.
    pub fn frame(&self) -> u16 {
        (self.cycles / CYCLES_PER_FRAME) as u16
    }

    /// Text written to the debug log.
    pub fn log(&self) -> &[u8] {
        &self.log
    }

    /// The lowest bit of the number of vertical blanks that have started.
    pub(crate) fn vblank_parity(&self) -> u8 {
        let blank_lines = LINES_PER_FRAME - u64::from(VBLANK_LINE);
        (((self.cycles + blank_lines * CYCLES_PER_LINE) / CYCLES_PER_FRAME) & 1) as u8
    }

    fn advance(&mut self, cycles: u64) -> Result<(), Stop> {
        let end = self.cycles + cycles;
        // Every line starts on the cycle of a sample, so nothing happens between samples.
        while self.next_sample <= end {
            self.cycles = self.next_sample;
            self.sound.take_sample(&self.audio)?;
            self.next_sample = self.sound.next_sample();
            if self.cycles.is_multiple_of(CYCLES_PER_LINE) {
                self.start_line()?;
            }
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
        if line == VBLANK_LINE {
            self.finish_picture();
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
        let [low, high] = self.cpu.pc.to_le_bytes();
        self.push(&[high, low, self.flags_to_push()])?;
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
            write!(f, "r{i}=${value:02X} ")?;
        }
        let Flags { z, c, n, v } = self.flags;
        write!(f, "PC=${:04X} SP=${:04X} bank={} flags=", self.pc, self.sp, self.bank)?;
        for (letter, set) in [('Z', z), ('C', c), ('N', n), ('V', v), ('I', self.interrupts)] {
            write!(f, "{}", if set { letter } else { '-' })?;
        }
        Ok(())
    }
}
