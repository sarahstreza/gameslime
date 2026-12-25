//! Save states: everything that decides what the console does next, as bytes.
//!
//! They are the same on every platform, as `slime_state` explains. Not in them are what tools gave
//! the console, which are the cartridge and the pads, and what waits for tools to take it: the debug
//! log and the sound.

use crate::alu::Flags;
use crate::input::PORTS;
use crate::machine::{Cpu, Machine, Sleep};
use crate::memory::SPRITES;
use crate::random::Random;
use crate::sound::Sound;
use crate::video::{PICTURE_SIZE, Video};
use slime_state::{Layout, Reader, StateError, Value, Writer, check};

/// Raise the version with every change to what `write` writes. `tests/state.rs` notices one.
const LAYOUT: Layout = Layout { console: 1, version: 1 };
/// More than two hundred years. It leaves room to calculate with the time.
const MOST_CYCLES: u64 = 1 << 56;

impl Machine {
    /// Bytes in a save state. It is always the same.
    pub fn state_size(&self) -> usize {
        Writer::count(|to| self.write(to))
    }

    /// Write a save state to the start of `to`, and zeros after it. The only error is that the
    /// machine has stopped.
    ///
    /// # Panics
    /// If `to` has less than [`Machine::state_size`] bytes.
    pub fn save_state(&self, to: &mut [u8]) -> Result<(), StateError> {
        if self.stopped.is_some() {
            return Err(StateError::Stopped);
        }
        let mut writer = Writer::new(to, LAYOUT, self.cart.checksum);
        self.write(&mut writer);
        writer.finish();
        Ok(())
    }

    /// Another machine with the same cartridge, which has just been switched on.
    pub fn switched_on(&self) -> Machine {
        Machine::new(self.cart.clone())
    }

    fn write(&self, to: &mut Writer) {
        // This names every field, so that none can be forgotten.
        let Machine {
            cart: _,
            cpu,
            ram,
            video,
            video_unit: Video { layers, drawing, finished },
            audio,
            sound,
            ports,
            save,
            save_changed: _,
            halt: _, // always 0 between steps
            cycles,
            next_sample: _, // follows from `cycles`
            int_enable,
            line_target,
            pending,
            random,
            log: _,
            stopped: _,
        } = self;
        to.value(cycles);
        cpu.write(to);
        to.value(&[*int_enable, *line_target, *pending]);
        to.value(&random.place());
        to.value(layers);
        ports.iter().for_each(|port| to.value(&port.registers));
        sound.write(to);
        for memory in [ram, video, audio, save, drawing, finished] {
            to.bytes(memory);
        }
    }

    /// Go on from a save state. If there is an error, nothing has changed. The pads, the debug log
    /// and the memory that things are in stay as they are.
    pub fn load_state(&mut self, state: &[u8]) -> Result<(), StateError> {
        let mut reader = Reader::new(state, self.state_size(), LAYOUT, self.cart.checksum)?;
        let from = &mut reader;

        // Read and check everything first.
        let cycles = from.value()?;
        check(cycles <= MOST_CYCLES, "the time")?;
        let cpu = Cpu::read(from)?;
        let good = self.cart.has_bank(cpu.bank) && (self.cart.stack_limit..=SPRITES).contains(&cpu.sp);
        check(good, "the CPU")?;
        let [int_enable, line_target, pending]: [u8; 3] = from.value()?;
        check(int_enable <= 3 && line_target <= 159 && pending & !int_enable == 0, "the interrupts")?;
        let random = Random::at(from.value()?);
        let layers = from.value()?;
        check(Video::accepts(&layers), "the layers")?;
        let ports: [[u8; 15]; PORTS] = from.value()?;
        let sound = Sound::read(from, cycles)?;
        let mut memory = |size: usize| from.bytes(size);
        let (ram, video, audio) = (memory(self.ram.len())?, memory(self.video.len())?, memory(self.audio.len())?);
        let (save, drawing, finished) = (memory(self.save.len())?, memory(PICTURE_SIZE)?, memory(PICTURE_SIZE)?);

        for (port, registers) in self.ports.iter_mut().zip(ports) {
            port.registers = registers;
        }
        (self.cycles, self.cpu, self.random) = (cycles, cpu, random);
        (self.int_enable, self.line_target, self.pending) = (int_enable, line_target, pending);
        self.video_unit.layers = layers;
        self.next_sample = sound.next_sample();
        self.sound = sound;
        self.save_changed |= self.save != save;
        self.ram.copy_from_slice(ram);
        self.video.copy_from_slice(video);
        self.audio.copy_from_slice(audio);
        self.save.copy_from_slice(save);
        self.video_unit.drawing.copy_from_slice(drawing);
        self.video_unit.finished.copy_from_slice(finished);
        self.halt = 0;
        self.stopped = None;
        Ok(())
    }

    /// Work RAM, the sprite table and the palette, from $8000 on, for tools that change memory.
    /// They stay where they are for as long as the machine does. So do the others.
    pub fn ram_mut(&mut self) -> &mut [u8] {
        &mut self.ram
    }

    pub fn video_mut(&mut self) -> &mut [u8] {
        &mut self.video
    }

    pub fn save_mut(&mut self) -> &mut [u8] {
        &mut self.save
    }
}

impl Cpu {
    fn write(&self, to: &mut Writer) {
        let Cpu { r, pc, sp, flags: Flags { z, c, n, v }, interrupts, bank, sleep } = *self;
        to.value(&r);
        to.value(&[pc, sp]);
        to.value(&[z, c, n, v, interrupts]);
        to.value(&bank);
        to.value(&match sleep {
            Sleep::Awake => 0u8,
            Sleep::UntilInterrupt => 1,
            Sleep::UntilVblank => 2,
        });
    }

    fn read(from: &mut Reader) -> Result<Cpu, StateError> {
        let r = from.value()?;
        let [pc, sp] = from.value()?;
        let [z, c, n, v, interrupts] = from.value()?;
        let bank = from.value()?;
        let sleep = match u8::read(from)? {
            0 => Sleep::Awake,
            1 => Sleep::UntilInterrupt,
            2 => Sleep::UntilVblank,
            _ => return Err(StateError::Damaged("the CPU")),
        };
        Ok(Cpu { r, pc, sp, flags: Flags { z, c, n, v }, interrupts, bank, sleep })
    }
}
