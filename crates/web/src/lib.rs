//! Both consoles as a WASM module. The cartridge decides which one runs. `web/console.js` is the only caller.
//!
//! Data crosses over in buffers. The page writes a cartridge into the one
//! `cartridge_buffer` returns, and save RAM goes both ways through `save_buffer`.
//! It reads text from `text_start` and `text_size`, and the picture and the sound from
//! `picture_start` and `samples_start`.

use slime_core2::input::Pad;
use std::cell::RefCell;

enum Machine {
    One(Box<slime_core::Machine>),
    Two(Box<slime_core2::Machine>),
}

/// Do something that both machines can do.
macro_rules! on {
    ($machine:expr, $m:ident => $do:expr) => {
        match $machine {
            Machine::One($m) => $do,
            Machine::Two($m) => $do,
        }
    };
}

impl Machine {
    /// The cartridge's own console, or why it cannot start.
    fn start(rom: Vec<u8>) -> Result<Machine, String> {
        if slime_core2::cart::is_for_this_console(&rom) {
            let cart = slime_core2::Cart::load(rom).map_err(|error| error.to_string())?;
            return Ok(Machine::Two(Box::new(slime_core2::Machine::new(cart))));
        }
        let cart = slime_core::Cart::load(rom).map_err(|error| error.to_string())?;
        Ok(Machine::One(Box::new(slime_core::Machine::new(cart))))
    }

    /// Pixels across and down the screen.
    fn screen(&self) -> [usize; 2] {
        match self {
            Machine::One(_) => [slime_core::video::SCREEN; 2],
            Machine::Two(_) => [slime_core2::video::WIDTH, slime_core2::video::HEIGHT],
        }
    }
}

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
        console.machine = match Machine::start(std::mem::take(&mut console.cartridge)) {
            Ok(machine) => Some(machine),
            Err(error) => {
                console.error = error;
                None
            }
        };
        console.machine.is_some()
    })
}

/// Pixels across the screen, or 0 before a cartridge starts.
#[unsafe(no_mangle)]
pub extern "C" fn screen_width() -> usize {
    CONSOLE.with_borrow(|console| console.machine.as_ref().map_or(0, |machine| machine.screen()[0]))
}

/// Pixels down the screen, or 0 before a cartridge starts.
#[unsafe(no_mangle)]
pub extern "C" fn screen_height() -> usize {
    CONSOLE.with_borrow(|console| console.machine.as_ref().map_or(0, |machine| machine.screen()[1]))
}

/// Bytes of save RAM, or 0 before a cartridge starts.
#[unsafe(no_mangle)]
pub extern "C" fn save_size() -> usize {
    CONSOLE.with_borrow(|console| console.machine.as_ref().map_or(0, |machine| on!(machine, m => m.save().len())))
}

/// Where save RAM crosses over: `save_size` bytes, valid until the next call.
#[unsafe(no_mangle)]
pub extern "C" fn save_buffer() -> *mut u8 {
    CONSOLE.with_borrow_mut(|console| {
        let size = console.machine.as_ref().map_or(0, |machine| on!(machine, m => m.save().len()));
        console.save.resize(size, 0);
        console.save.as_mut_ptr()
    })
}

/// Give the machine the save in the buffer. Call it after `start` and before the first frame.
#[unsafe(no_mangle)]
pub extern "C" fn load_save() {
    CONSOLE.with_borrow_mut(|console| {
        if let Some(machine) = &mut console.machine {
            on!(machine, m => m.load_save(&console.save));
        }
    });
}

/// If the game has written to save RAM since the last call, put all of it in the buffer.
/// Returns whether it has.
#[unsafe(no_mangle)]
pub extern "C" fn take_save() -> bool {
    CONSOLE.with_borrow_mut(|console| {
        let Some(machine) = &mut console.machine else { return false };
        let changed = on!(machine, m => m.take_save_changed());
        if changed {
            console.save.clear();
            console.save.extend(on!(machine, m => m.save()));
        }
        changed
    })
}

/// Whether the game uses the pad's sticks, L2 and R2.
#[unsafe(no_mangle)]
pub extern "C" fn uses_sticks() -> bool {
    CONSOLE.with_borrow(|console| matches!(&console.machine, Some(Machine::Two(machine)) if machine.cart.sticks))
}

/// Say what is held on the pad in port 1, and where its sticks are: right and down, from -256 to
/// 256. The game sees it from the next frame, except for what its console or cartridge does not use.
#[unsafe(no_mangle)]
pub extern "C" fn set_pad(held: u32, left_x: i32, left_y: i32, right_x: i32, right_y: i32) {
    let stick = |x: i32, y: i32| [x, y].map(|value| value.clamp(-256, 256) as i16);
    CONSOLE.with_borrow_mut(|console| match &mut console.machine {
        Some(Machine::One(machine)) => machine.set_pad(0, Some(held as u16)),
        Some(Machine::Two(machine)) => {
            let pad = Pad { held: held as u16, left: stick(left_x, left_y), right: stick(right_x, right_y) };
            machine.set_pad(0, Some(pad));
        }
        None => {}
    });
}

/// Run one frame. Returns whether the machine is still running; if not, the error says why.
#[unsafe(no_mangle)]
pub extern "C" fn run_frame() -> bool {
    CONSOLE.with_borrow_mut(|console| {
        let Some(machine) = &mut console.machine else { return false };
        let result = on!(machine, m => m.run_frames(1).map_err(|report| report.to_string()));
        // Game Slime 2 has no sound yet.
        console.samples = if let Machine::One(m) = machine { m.take_samples() } else { Vec::new() };
        match result {
            Ok(()) => true,
            Err(report) => {
                console.error = report;
                false
            }
        }
    })
}

/// Where the last finished picture starts: red, green, blue and 255 for each pixel, row by row.
/// It is valid until the next call that runs the console. Null before a cartridge starts.
#[unsafe(no_mangle)]
pub extern "C" fn picture_start() -> *const u8 {
    CONSOLE.with_borrow(|console| {
        console.machine.as_ref().map_or(std::ptr::null(), |machine| on!(machine, m => m.picture().as_ptr()))
    })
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
        (0, Some(machine)) => read(on!(machine, m => m.log())),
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
