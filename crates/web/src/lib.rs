//! The console as a WASM module. `web/console.js` is the only caller.
//!
//! Data crosses over in buffers. The page writes a cartridge into the one
//! `cartridge_buffer` returns, and save RAM goes both ways through `save_buffer`. It reads text from `text_start` and `text_size`, and
//! the picture and the sound from `picture_start` and `samples_start`.

use slime_core::{Cart, Machine, SAVE_SIZE};
use std::cell::RefCell;

#[derive(Default)]
struct Console {
    cartridge: Vec<u8>,
    machine: Option<Machine>,
    /// Save RAM on its way in or out.
    save: Vec<u8>,
    /// Sound made by the last frame.
    samples: Vec<[i16; 2]>,
    /// Why the cartridge did not start or the machine stopped.
    error: String,
}

thread_local! {
    static CONSOLE: RefCell<Console> = RefCell::default();
}

/// Make room for a cartridge of `size` bytes and return where to write it.
#[unsafe(no_mangle)]
pub extern "C" fn cartridge_buffer(size: usize) -> *mut u8 {
    CONSOLE.with_borrow_mut(|console| {
        console.cartridge = vec![0; size];
        console.cartridge.as_mut_ptr()
    })
}

/// Start the cartridge in the buffer. Returns whether it is valid; if not, the error says why.
#[unsafe(no_mangle)]
pub extern "C" fn start() -> bool {
    CONSOLE.with_borrow_mut(|console| {
        console.error.clear();
        console.machine = match Cart::load(std::mem::take(&mut console.cartridge)) {
            Ok(cart) => Some(Machine::new(cart)),
            Err(error) => {
                console.error = error.to_string();
                None
            }
        };
        console.machine.is_some()
    })
}

/// Where save RAM crosses over: 8,192 bytes, valid until the next call.
#[unsafe(no_mangle)]
pub extern "C" fn save_buffer() -> *mut u8 {
    CONSOLE.with_borrow_mut(|console| {
        console.save.resize(SAVE_SIZE, 0);
        console.save.as_mut_ptr()
    })
}

/// Give the machine the save in the buffer. Call it after `start` and before the first frame.
#[unsafe(no_mangle)]
pub extern "C" fn load_save() {
    CONSOLE.with_borrow_mut(|console| {
        if let Some(machine) = &mut console.machine {
            machine.load_save(&console.save);
        }
    });
}

/// If the game has written to save RAM since the last call, put all of it in the buffer.
/// Returns whether it has.
#[unsafe(no_mangle)]
pub extern "C" fn take_save() -> bool {
    CONSOLE.with_borrow_mut(|console| {
        let Some(machine) = &mut console.machine else { return false };
        let changed = machine.take_save_changed();
        if changed {
            console.save.clear();
            console.save.extend(machine.save());
        }
        changed
    })
}

/// Say which buttons are held on the pad in port 1. The game sees them from the next frame.
#[unsafe(no_mangle)]
pub extern "C" fn set_pad(held: u32) {
    CONSOLE.with_borrow_mut(|console| {
        if let Some(machine) = &mut console.machine {
            machine.set_pad(0, Some(held as u16));
        }
    });
}

/// Run one frame. Returns whether the machine is still running; if not, the error says why.
#[unsafe(no_mangle)]
pub extern "C" fn run_frame() -> bool {
    CONSOLE.with_borrow_mut(|console| {
        let Some(machine) = &mut console.machine else { return false };
        let result = machine.run_frames(1);
        console.samples = machine.take_samples();
        match result {
            Ok(()) => true,
            Err(report) => {
                console.error = report.to_string();
                false
            }
        }
    })
}

/// Where the last finished picture starts: 128×128 pixels of red, green, blue and 255.
/// It is valid until the next call that runs the console. Null before a cartridge starts.
#[unsafe(no_mangle)]
pub extern "C" fn picture_start() -> *const u8 {
    CONSOLE.with_borrow(|console| console.machine.as_ref().map_or(std::ptr::null(), |m| m.picture().as_ptr()))
}

/// Where the last frame's sound starts: left and right 16-bit samples, 48,000 per second.
/// It is valid until the next call that runs the console.
#[unsafe(no_mangle)]
pub extern "C" fn samples_start() -> *const i16 {
    CONSOLE.with_borrow(|console| console.samples.as_ptr().cast())
}

/// How many pairs of samples there are.
#[unsafe(no_mangle)]
pub extern "C" fn samples_size() -> usize {
    CONSOLE.with_borrow(|console| console.samples.len())
}

/// The debug log (`which` is 0) or the error (1).
fn text<T>(which: u32, read: impl FnOnce(&[u8]) -> T) -> T {
    CONSOLE.with_borrow(|console| match (which, &console.machine) {
        (0, Some(machine)) => read(machine.log()),
        (0, None) => read(&[]),
        _ => read(console.error.as_bytes()),
    })
}

/// Where a text starts. It is valid until the next call that runs the console.
#[unsafe(no_mangle)]
pub extern "C" fn text_start(which: u32) -> *const u8 {
    text(which, <[u8]>::as_ptr)
}

#[unsafe(no_mangle)]
pub extern "C" fn text_size(which: u32) -> usize {
    text(which, <[u8]>::len)
}
