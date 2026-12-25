//! The core itself, without the C interface.

use crate::ffi::*;
use crate::frontend::Frontend;
use crate::pad::pad;
use slime_consoles::{Console, FRAME_RATE, Memory, PORTS, SAMPLE_RATE};
use std::ffi::c_uint;

const SAMPLES_PER_FRAME: usize = (SAMPLE_RATE / FRAME_RATE) as usize;

pub struct Core {
    pub frontend: Frontend,
    console: Option<Console>,
    /// Which ports have a pad.
    plugged: [bool; PORTS],
    /// The picture as the frontend wants it.
    picture: Vec<u32>,
    /// Bytes of the debug log that are in the frontend's log.
    logged: usize,
    /// Whether the player knows that the game has stopped.
    told: bool,
}

impl Core {
    pub const NEW: Core = Core {
        frontend: Frontend::NONE,
        console: None,
        plugged: [true; PORTS],
        picture: Vec::new(),
        logged: 0,
        told: false,
    };

    /// Start a cartridge. Returns whether it works, and tells the player if not.
    pub fn load(&mut self, rom: &[u8]) -> bool {
        self.unload();
        self.frontend.ask();
        if !self.frontend.set_pixel_format() {
            self.frontend.report("Game Slime needs a frontend that can show XRGB8888 pictures.");
            return false;
        }
        let mut console = match Console::start(rom.to_vec()) {
            Ok(console) => console,
            Err(error) => {
                self.frontend.report(&format!("Cannot start this cartridge: {error}"));
                return false;
            }
        };
        if console.has_keyboard() {
            self.frontend.report("This core does not run programs for Slime Station 1 yet. The web page does.");
            return false;
        }
        self.frontend.describe_pads(console.uses_sticks());
        self.frontend.describe_memory(&mut console);
        self.console = Some(console);
        true
    }

    pub fn unload(&mut self) {
        self.write_log(true);
        (self.console, self.logged, self.told) = (None, 0, false);
    }

    /// Pixels and times. Before a cartridge starts, they are those of the first console.
    pub fn av_info(&self) -> SystemAvInfo {
        let [width, height] = self.console.as_ref().map_or([128; 2], Console::screen);
        let (base_width, base_height) = (width as c_uint, height as c_uint);
        SystemAvInfo {
            geometry: GameGeometry {
                base_width,
                base_height,
                max_width: base_width,
                max_height: base_height,
                aspect_ratio: width as f32 / height as f32, // pixels are square
            },
            timing: SystemTiming { fps: FRAME_RATE.into(), sample_rate: SAMPLE_RATE.into() },
        }
    }

    pub fn plug(&mut self, port: usize, device: c_uint) {
        if let Some(plugged) = self.plugged.get_mut(port) {
            *plugged = device & DEVICE_MASK != DEVICE_NONE;
        }
    }

    /// Run a frame, and give the frontend its picture and sound.
    pub fn run(&mut self) {
        let frontend = self.frontend;
        frontend.poll();
        let Some(console) = &mut self.console else { return };
        let sticks = console.uses_sticks();
        for (port, plugged) in self.plugged.iter().enumerate() {
            let read = || pad(frontend.buttons(port), frontend.stick(port, 0), frontend.stick(port, 1), sticks);
            console.set_pad(port, plugged.then(read));
        }
        let result = console.run_frame();
        let mut samples = console.take_samples();
        if result.is_err() {
            // It is silent now, but many frontends keep time by the sound. Other frames may have a few
            // samples more or less, when an instruction goes on into the next one.
            samples.resize(samples.len().max(SAMPLES_PER_FRAME), [0; 2]);
        }

        self.picture.clear();
        let pixels = console.picture().as_chunks::<4>().0;
        self.picture.extend(pixels.iter().map(|&[r, g, b, _]| u32::from_be_bytes([0, r, g, b])));
        frontend.show(&self.picture, console.screen());
        if frontend.wants_sound() {
            frontend.play(&samples);
            // The frame counts: it is not one of several tries. So this is said only once.
            match result {
                Ok(()) => self.told = false,
                Err(_) if self.told => {}
                Err(report) => {
                    self.told = true;
                    frontend.log(LOG_ERROR, &format!("The game {report}"));
                    // The registers are for whoever made the game.
                    let reason = report.lines().next().unwrap_or_default();
                    frontend.notify(&format!("The game {reason}. Reset it, or load an earlier save state."));
                }
            }
            self.write_log(false);
        }
    }

    /// Pass on whole lines of the game's debug log, or at the end, everything.
    fn write_log(&mut self, all: bool) {
        let Some(console) = &self.console else { return };
        let new = &console.log()[self.logged..];
        let size = if all { new.len() } else { new.iter().rposition(|byte| *byte == b'\n').map_or(0, |at| at + 1) };
        String::from_utf8_lossy(&new[..size]).lines().for_each(|line| self.frontend.log(LOG_INFO, line));
        self.logged += size;
    }

    pub fn reset(&mut self) {
        if let Some(console) = &mut self.console {
            console.reset();
        }
    }

    pub fn state_size(&self) -> usize {
        self.console.as_ref().map_or(0, Console::state_size)
    }

    /// Write a save state. There is none if the game has stopped.
    pub fn save_state(&self, to: &mut [u8]) -> bool {
        self.console.as_ref().is_some_and(|console| to.len() >= console.state_size() && console.save_state(to).is_ok())
    }

    /// Go on from a save state, or tell the player why not. Then nothing has changed.
    pub fn load_state(&mut self, state: &[u8]) -> bool {
        let Some(console) = &mut self.console else { return false };
        let result = console.load_state(state);
        if let Err(error) = result {
            self.frontend.report(&format!("Cannot load: {error}."));
        }
        result.is_ok()
    }

    /// Memory that the frontend may use between calls, for as long as the game is loaded.
    pub fn memory(&mut self, id: c_uint) -> Option<&mut [u8]> {
        let kind = match id & MEMORY_MASK {
            MEMORY_SAVE_RAM => Memory::Save,
            MEMORY_SYSTEM_RAM => Memory::Work,
            MEMORY_VIDEO_RAM => Memory::Video,
            _ => return None,
        };
        Some(self.console.as_mut()?.memory(kind).1)
    }
}
