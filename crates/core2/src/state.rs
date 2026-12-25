//! Save states: everything that decides what the console does next, as bytes.
//!
//! They are the same on every platform, as `slime_state` explains. Not in them are what tools gave
//! the console, which are the cartridge and the pads, and what waits for tools to take it: the debug
//! log and the sound.

use crate::alu::Flags;
use crate::input::{PORT_WORDS, PORTS};
use crate::link::Link;
use crate::machine::{Cpu, Machine, Sleep};
use crate::memory::ADDRESSES;
use crate::model::Model;
use crate::random::Random;
use crate::scene::Scene;
use crate::sharp::Sharp;
use crate::sound::Sound;
use crate::sprite::Sprites;
use crate::video::{PICTURE_SIZE, Video};
use slime_state::{Layout, Reader, StateError, Value, Writer, check};

/// Raise the version with every change to what `write` writes. `tests/state.rs` notices one.
const LAYOUT: Layout = Layout { console: 2, version: 2 };
/// Almost a hundred years. It leaves room to calculate with the time.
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

    fn write(&self, to: &mut Writer) {
        // This names every field, so that none can be forgotten.
        let Machine {
            cart: _,
            // These follow from the cartridge, or from the time.
            specs: _,
            stack: _,
            handlers: _,
            line_end: _,
            until: _,
            rest: _,
            sharp: _, // only for showing
            cpu,
            ram,
            video,
            tables,
            save,
            save_changed: _,
            video_unit,
            sprites,
            sound,
            scene,
            ports,
            devices,
            halt: _, // always 0 between steps
            cycles,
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
        video_unit.write(to);
        sprites.write(to);
        ports.iter().for_each(|port| to.value(&port.registers));
        scene.write(to);
        sound.write(to);
        devices.write(to);
        for memory in [ram, tables, save, &video_unit.drawing, &video_unit.finished, video] {
            to.bytes(memory);
        }
        scene.write_pictures(to, video.len());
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
        check(cpu.pc < ADDRESSES && (self.stack.low..=self.stack.high).contains(&cpu.sp), "the CPU")?;
        let [int_enable, line_target, pending]: [u16; 3] = from.value()?;
        check(int_enable <= 3 && line_target <= 319 && pending & !int_enable == 0, "the interrupts")?;
        let random = Random::at(from.value()?);
        let (backdrop, layers) = Video::read(from)?;
        let sprites = Sprites::read(from)?;
        let ports: [[u16; PORT_WORDS]; PORTS] = from.value()?;
        let mut scene = Scene::read(from, cycles)?;
        let sound = Sound::read(from, self.cart.rom.len())?;
        let link = Link::read(from)?;
        let mut memory = |size: usize| from.bytes(size);
        let (ram, tables, save) = (memory(self.ram.len())?, memory(self.tables.len())?, memory(self.save.len())?);
        let (drawing, finished) = (memory(PICTURE_SIZE)?, memory(PICTURE_SIZE)?);
        let video = memory(self.video.len())?;
        scene.read_pictures(memory(self.video.len() / 16)?, memory(self.video.len())?);

        for (port, registers) in self.ports.iter_mut().zip(ports) {
            port.registers = registers;
        }
        self.devices.go_back(link);
        (self.cycles, self.cpu, self.random) = (cycles, cpu, random);
        let line = u64::from(self.specs.cycles_per_line);
        self.line_end = (cycles / line + 1) * line;
        (self.int_enable, self.line_target, self.pending) = (int_enable, line_target, pending);
        (self.video_unit.backdrop, self.video_unit.layers) = (backdrop, layers);
        (self.sprites, self.scene, self.sound) = (sprites, scene, sound);
        self.save_changed |= self.save != save;
        self.ram.copy_from_slice(ram);
        self.tables.copy_from_slice(tables);
        self.save.copy_from_slice(save);
        self.video_unit.drawing.copy_from_slice(drawing);
        self.video_unit.finished.copy_from_slice(finished);
        self.video.copy_from_slice(video);
        self.halt = 0;
        self.rest = None;
        self.stopped = None;
        if let Some(sharp) = &mut self.sharp {
            // 3D pictures have the console's pixels until the game draws them again.
            sharp.clear();
        }
        Ok(())
    }
}

impl<M: Model> Machine<M> {
    /// Another machine with the same parts and cartridge, which has just been switched on.
    pub fn switched_on(&self) -> Machine<M> {
        let mut machine = Machine::with_specs(self.cart.clone(), self.specs);
        machine.sharp = self.sharp.is_some().then(|| Sharp::boxed::<M>(self.video.len()));
        machine
    }

    /// Work RAM, for tools that change memory. It stays where it is for as long as the machine
    /// does. So do the others.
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
        let Cpu { r, pc, sp, flags: Flags { z, c, n, v }, interrupts, sleep } = *self;
        to.value(&r);
        to.value(&[pc, sp]);
        to.value(&[z, c, n, v, interrupts]);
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
        let sleep = match u8::read(from)? {
            0 => Sleep::Awake,
            1 => Sleep::UntilInterrupt,
            2 => Sleep::UntilVblank,
            _ => return Err(StateError::Damaged("the CPU")),
        };
        Ok(Cpu { r, pc, sp, flags: Flags { z, c, n, v }, interrupts, sleep })
    }
}
