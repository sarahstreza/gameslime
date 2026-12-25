//! What the core asks of the program that loaded it, such as RetroArch.

use crate::ffi::*;
use crate::pad::{BUTTONS, PLAIN_BUTTONS};
use slime_consoles::{Console, Memory, PORTS};
use std::ffi::{CString, c_int, c_uint, c_void};
use std::ptr::{null, null_mut};

/// How long a message stays, in milliseconds.
const MESSAGE_TIME: c_uint = 12_000;

/// The functions of the frontend. It gives them one at a time, before it starts a game.
///
/// Calling them is safe as long as the frontend keeps to `libretro.h`, which nothing here can check.
#[derive(Clone, Copy)]
pub struct Frontend {
    pub environment: Option<Environment>,
    pub video: Option<VideoRefresh>,
    pub audio: Option<AudioSampleBatch>,
    pub poll: Option<InputPoll>,
    pub input: Option<InputState>,
    log: Option<LogPrintf>,
    /// Whether it gives all buttons of a pad at once.
    bitmasks: bool,
}

impl Frontend {
    pub const NONE: Frontend =
        Frontend { environment: None, video: None, audio: None, poll: None, input: None, log: None, bitmasks: false };

    /// Ask for something. Returns whether the frontend knows it and agreed.
    fn call<T>(&self, command: c_uint, data: *mut T) -> bool {
        // SAFETY: each caller passes what `libretro.h` says for its command.
        self.environment.is_some_and(|environment| unsafe { environment(command, data.cast()) })
    }

    fn tell<T>(&self, command: c_uint, data: &T) -> bool {
        self.call(command, std::ptr::from_ref(data).cast_mut())
    }

    /// Find out what the frontend can do.
    pub fn ask(&mut self) {
        let mut callback = LogCallback { log: None };
        let found = self.call(ENVIRONMENT_GET_LOG_INTERFACE, &mut callback);
        self.log = if found { callback.log } else { None };
        self.bitmasks = self.call(ENVIRONMENT_GET_INPUT_BITMASKS, null_mut::<c_void>());
    }

    pub fn log(&self, level: c_int, text: &str) {
        let Some(log) = self.log else {
            eprintln!("[Game Slime] {text}");
            return;
        };
        // SAFETY: the format takes one string.
        unsafe { log(level, c"[Game Slime] %s\n".as_ptr(), c_string(text).as_ptr()) };
    }

    /// Log an error, and show it to the player.
    pub fn report(&self, text: &str) {
        self.log(LOG_ERROR, text);
        self.notify(text);
    }

    /// Show an error to the player.
    pub fn notify(&self, text: &str) {
        let text = c_string(text);
        let mut version: c_uint = 0;
        if self.call(ENVIRONMENT_GET_MESSAGE_INTERFACE_VERSION, &mut version) && version >= 1 {
            let message = MessageExt {
                msg: text.as_ptr(),
                duration: MESSAGE_TIME,
                priority: 3,
                level: LOG_ERROR,
                target: MESSAGE_TARGET_OSD,
                kind: MESSAGE_TYPE_NOTIFICATION,
                progress: -1,
            };
            self.tell(ENVIRONMENT_SET_MESSAGE_EXT, &message);
        } else {
            let frames = MESSAGE_TIME / 1000 * slime_consoles::FRAME_RATE;
            self.tell(ENVIRONMENT_SET_MESSAGE, &Message { msg: text.as_ptr(), frames });
        }
    }

    /// Ask for pixels of 32 bits. The default of 15 bits has too few colors.
    pub fn set_pixel_format(&self) -> bool {
        self.tell(ENVIRONMENT_SET_PIXEL_FORMAT, &PIXEL_FORMAT_XRGB8888)
    }

    /// Say what can be in the ports, and what a pad has.
    pub fn describe_pads(&self, sticks: bool) {
        let types = [
            ControllerDescription { desc: c"Game Slime pad".as_ptr(), id: DEVICE_JOYPAD },
            ControllerDescription { desc: c"Nothing".as_ptr(), id: DEVICE_NONE },
        ];
        let mut ports = [(); PORTS + 1].map(|()| ControllerInfo { types: types.as_ptr(), num_types: 2 });
        ports[PORTS] = ControllerInfo { types: null(), num_types: 0 }; // the end
        self.tell(ENVIRONMENT_SET_CONTROLLER_INFO, &ports);

        let buttons = if sticks { &BUTTONS[..] } else { &BUTTONS[..PLAIN_BUTTONS] };
        let mut descriptors = Vec::new();
        for port in 0..PORTS as c_uint {
            descriptors.extend(buttons.iter().map(|button| InputDescriptor {
                port,
                device: DEVICE_JOYPAD,
                index: 0,
                id: button.id.into(),
                description: button.name.as_ptr(),
            }));
            if sticks {
                let names = [[c"Left stick X", c"Left stick Y"], [c"Right stick X", c"Right stick Y"]];
                for (index, names) in (0..).zip(names) {
                    descriptors.extend((0..).zip(names).map(|(id, name)| InputDescriptor {
                        port,
                        device: DEVICE_ANALOG,
                        index,
                        id,
                        description: name.as_ptr(),
                    }));
                }
            }
        }
        descriptors.push(InputDescriptor { port: 0, device: 0, index: 0, id: 0, description: null() }); // the end
        self.call(ENVIRONMENT_SET_INPUT_DESCRIPTORS, descriptors.as_mut_ptr());
    }

    /// Say which addresses the memories have, for cheats and achievements.
    pub fn describe_memory(&self, console: &mut Console) {
        let mut descriptors = Vec::new();
        for (kind, flags) in
            [(Memory::Work, MEMDESC_SYSTEM_RAM), (Memory::Video, MEMDESC_VIDEO_RAM), (Memory::Save, MEMDESC_SAVE_RAM)]
        {
            let (Some(address), bytes) = console.memory(kind) else { continue };
            let (address, ptr) = (address as usize, bytes.as_mut_ptr().cast::<c_void>());
            descriptors.extend(blocks(address, bytes.len()).map(|(start, len)| MemoryDescriptor {
                flags,
                ptr,
                offset: start - address,
                start,
                select: 0,
                disconnect: 0,
                len,
                addrspace: null(),
            }));
        }
        let map = MemoryMap { descriptors: descriptors.as_ptr(), num_descriptors: descriptors.len() as c_uint };
        self.tell(ENVIRONMENT_SET_MEMORY_MAPS, &map);
        self.tell(ENVIRONMENT_SET_SUPPORT_ACHIEVEMENTS, &true);
    }

    /// Whether the sound of this frame is heard. When the frontend runs frames ahead, it tries some
    /// several times, and only one of them is.
    pub fn wants_sound(&self) -> bool {
        let mut flags: c_int = 0;
        !self.call(ENVIRONMENT_GET_AUDIO_VIDEO_ENABLE, &mut flags) || flags & AV_ENABLE_AUDIO != 0
    }

    pub fn poll(&self) {
        if let Some(poll) = self.poll {
            // SAFETY: this is only called from `retro_run`.
            unsafe { poll() };
        }
    }

    fn input(&self, port: usize, device: c_uint, index: c_uint, id: c_uint) -> i16 {
        // SAFETY: as above.
        self.input.map_or(0, |input| unsafe { input(port as c_uint, device, index, id) })
    }

    /// The buttons that are held, with a bit for each of libretro's.
    pub fn buttons(&self, port: usize) -> u16 {
        if self.bitmasks {
            return self.input(port, DEVICE_JOYPAD, 0, DEVICE_ID_JOYPAD_MASK) as u16;
        }
        let held = |id: &u16| self.input(port, DEVICE_JOYPAD, 0, (*id).into()) != 0;
        BUTTONS.iter().map(|button| button.id).filter(held).map(|id| 1 << id).sum()
    }

    /// Where the left (0) or right (1) stick is.
    pub fn stick(&self, port: usize, index: c_uint) -> [i16; 2] {
        [0, 1].map(|id| self.input(port, DEVICE_ANALOG, index, id))
    }

    pub fn show(&self, picture: &[u32], [width, height]: [usize; 2]) {
        let Some(video) = self.video else { return };
        assert_eq!(picture.len(), width * height);
        // SAFETY: the picture has this size.
        unsafe { video(picture.as_ptr().cast(), width as c_uint, height as c_uint, width * 4) };
    }

    pub fn play(&self, mut samples: &[[i16; 2]]) {
        let Some(audio) = self.audio else { return };
        while !samples.is_empty() {
            // SAFETY: there are this many pairs of samples.
            let taken = unsafe { audio(samples.as_ptr().cast(), samples.len()) };
            if taken == 0 {
                return; // it has no room for the rest
            }
            samples = &samples[taken.min(samples.len())..];
        }
    }
}

/// A string for C, which ends at the first 0.
fn c_string(text: &str) -> CString {
    CString::new(text.replace('\0', "")).expect("there are no zeros left")
}

/// Split a range of addresses into blocks whose size is a power of two that divides their start. A
/// frontend only takes such blocks, or it has to be told how addresses repeat.
fn blocks(start: usize, size: usize) -> impl Iterator<Item = (usize, usize)> {
    let (mut start, end) = (start, start + size);
    std::iter::from_fn(move || {
        let left = end - start;
        let size = (1 << left.checked_ilog2()?).min(1 << start.trailing_zeros());
        start += size;
        Some((start - size, size))
    })
}

#[cfg(test)]
mod tests {
    use super::blocks;

    #[test]
    fn memory_is_split_into_blocks() {
        let split = |start, size| blocks(start, size).collect::<Vec<_>>();
        assert_eq!(split(0x80_0000, 0x8_0000), [(0x80_0000, 0x8_0000)]);
        assert_eq!(split(0x90_0000, 0x20_0000), [(0x90_0000, 0x10_0000), (0xA0_0000, 0x10_0000)]);
        let expected = [(0x8000, 0x4000), (0xC000, 0x2000), (0xE000, 0x1000), (0xF000, 0x800), (0xF800, 0x400)];
        assert_eq!(split(0x8000, 0x7C00), expected);
    }
}
