//! Both consoles and Slime Station 1 as a WASM module. The cartridge decides which one runs. `web/console.js` is the only caller.
//!
//! Data crosses over in buffers. The page writes a cartridge into the one
//! `cartridge_buffer` returns, and save RAM goes both ways through `save_buffer`.
//! What the 3D unit has to draw goes out through `drawing_start` to workers, each with a module of its own.
//! They take it in through `message_buffer`, and what they give comes back through `rows_buffer`.
//! It reads text from `text_start` and `text_size`, and the picture and the sound from
//! `picture_start` and `samples_start`.

use slime_consoles::{
    Action, Console as Machine, KeyEvent, Members, Message, Pad, Painter, Progress, STICK_EDGE, Share,
};
use std::cell::RefCell;

#[derive(Default)]
struct Console {
    cartridge: Vec<u8>,
    machine: Option<Machine>,
    /// A disk on its way in.
    disk: Vec<u8>,
    /// Save RAM on its way in or out.
    save: Vec<u8>,
    /// A message for or from another computer.
    message: Vec<u8>,
    /// Sound made by the last frame.
    samples: Vec<[i16; 2]>,
    /// Why the cartridge did not start or the machine stopped.
    error: String,
    /// What the painters have to draw.
    drawing: Vec<u8>,
    /// What one of them has drawn.
    rows: Vec<u8>,
}

/// A worker's part in this.
#[derive(Default)]
struct Worker {
    painter: Option<Painter>,
    message: Vec<u8>,
    rows: Vec<u8>,
}

thread_local! {
    static CONSOLE: RefCell<Console> = RefCell::default();
    static WORKER: RefCell<Worker> = RefCell::default();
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

/// Switch on Slime Station 1 with the cartridge in the buffer in its reader, or with none if the
/// buffer is empty. Its BIOS says what is wrong with a cartridge that does not start.
#[unsafe(no_mangle)]
pub extern "C" fn start_computer() {
    CONSOLE.with_borrow_mut(|console| {
        console.error.clear();
        let cartridge = std::mem::take(&mut console.cartridge);
        console.machine = Some(Machine::computer((!cartridge.is_empty()).then_some(cartridge)));
    });
}

/// Make room for `size` bytes of a disk and return where to write them.
#[unsafe(no_mangle)]
pub extern "C" fn disk_buffer(size: usize) -> *mut u8 {
    CONSOLE.with_borrow_mut(|console| {
        console.disk = vec![0; size];
        console.disk.as_mut_ptr()
    })
}

/// Put the disk in the buffer into the computer. Call it before the first frame.
#[unsafe(no_mangle)]
pub extern "C" fn insert_disk() {
    CONSOLE.with_borrow_mut(|console| {
        let disk = std::mem::take(&mut console.disk);
        if let Some(machine) = &mut console.machine {
            machine.insert_disk(disk);
        }
    });
}

/// Where the computer's disk starts. It is valid until the next call that runs the console.
#[unsafe(no_mangle)]
pub extern "C" fn disk_start() -> *const u8 {
    CONSOLE.with_borrow(|console| console.machine.as_ref().map_or(std::ptr::null(), |machine| machine.disk().as_ptr()))
}

/// Bytes on the computer's disk, or 0 if it has none.
#[unsafe(no_mangle)]
pub extern "C" fn disk_size() -> usize {
    CONSOLE.with_borrow(|console| console.machine.as_ref().map_or(0, |machine| machine.disk().len()))
}

/// One 64 KB of the disk that has changed, counted from 0, or -1 when there are no more.
#[unsafe(no_mangle)]
pub extern "C" fn take_disk_change() -> i32 {
    CONSOLE.with_borrow_mut(|console| {
        console.machine.as_mut().and_then(Machine::take_disk_change).map_or(-1, |piece| piece as i32)
    })
}

/// Say what time it is now: seconds since 1995 began, in the person's own time.
#[unsafe(no_mangle)]
pub extern "C" fn set_clock(seconds: u32) {
    CONSOLE.with_borrow_mut(|console| {
        if let Some(machine) = &mut console.machine {
            machine.set_clock(seconds);
        }
    });
}

/// Whether this can be on a network now. Only a computer can, and not while an older console runs in it.
#[unsafe(no_mangle)]
pub extern "C" fn has_network() -> bool {
    CONSOLE.with_borrow_mut(|console| console.machine.as_mut().is_some_and(|machine| machine.network().is_some()))
}

/// Say which computer on the network this is, and which ones are there: bit 0 for computer 0 and so on, or
/// 0 without a network.
#[unsafe(no_mangle)]
pub extern "C" fn join_network(number: u32, present: u32) {
    CONSOLE.with_borrow_mut(|console| {
        if let Some(network) = console.machine.as_mut().and_then(Machine::network) {
            network.join(Members { number: number as u16, present: present as u16 });
        }
    });
}

/// Make room for a message of `size` bytes and return where to write it.
#[unsafe(no_mangle)]
pub extern "C" fn network_buffer(size: usize) -> *mut u8 {
    CONSOLE.with_borrow_mut(|console| {
        console.message = vec![0; size];
        console.message.as_mut_ptr()
    })
}

/// Give the computer the message in the buffer, from another one.
#[unsafe(no_mangle)]
pub extern "C" fn add_message(from: u32) {
    CONSOLE.with_borrow_mut(|console| {
        let bytes = std::mem::take(&mut console.message);
        if let Some(network) = console.machine.as_mut().and_then(Machine::network) {
            network.add(Message { machine: from as u16, bytes });
        }
    });
}

/// How many messages its program has not taken yet.
#[unsafe(no_mangle)]
pub extern "C" fn waiting_messages() -> usize {
    CONSOLE.with_borrow_mut(|console| {
        console.machine.as_mut().and_then(Machine::network).map_or(0, |network| network.waiting())
    })
}

/// Take a message to pass on. Returns whom it is for, or -1 if there is none.
#[unsafe(no_mangle)]
pub extern "C" fn take_message() -> i32 {
    CONSOLE.with_borrow_mut(|console| {
        let message = console.machine.as_mut().and_then(Machine::network).and_then(|network| network.take_sent());
        message.map_or(-1, |message| {
            console.message = message.bytes;
            message.machine.into()
        })
    })
}

/// Where the message starts that was taken. It is valid until the next one.
#[unsafe(no_mangle)]
pub extern "C" fn message_start() -> *const u8 {
    CONSOLE.with_borrow(|console| console.message.as_ptr())
}

#[unsafe(no_mangle)]
pub extern "C" fn message_size() -> usize {
    CONSOLE.with_borrow(|console| console.message.len())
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
    CONSOLE.with_borrow(|console| console.machine.as_ref().map_or(0, |machine| machine.save().len()))
}

/// Where save RAM crosses over: `save_size` bytes, valid until the next call.
#[unsafe(no_mangle)]
pub extern "C" fn save_buffer() -> *mut u8 {
    CONSOLE.with_borrow_mut(|console| {
        let size = console.machine.as_ref().map_or(0, |machine| machine.save().len());
        console.save.resize(size, 0);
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

/// Make room for `size` bytes of save RAM of an older console's cartridge in a computer, and return
/// where they cross over. They are valid until the next call about a save.
#[unsafe(no_mangle)]
pub extern "C" fn cartridge_save_buffer(size: usize) -> *mut u8 {
    CONSOLE.with_borrow_mut(|console| {
        console.save.resize(size, 0);
        console.save.as_mut_ptr()
    })
}

/// Give the cartridge the save in that buffer. Call it before the first frame.
#[unsafe(no_mangle)]
pub extern "C" fn load_cartridge_save() {
    CONSOLE.with_borrow_mut(|console| {
        let save = std::mem::take(&mut console.save);
        if let Some(machine) = &mut console.machine {
            machine.load_cartridge_save(save);
        }
    });
}

/// If that save RAM has changed since the last call, put all of it in the buffer. Returns its size,
/// or 0 if it has not.
#[unsafe(no_mangle)]
pub extern "C" fn take_cartridge_save() -> usize {
    CONSOLE.with_borrow_mut(|console| {
        let Some(machine) = &mut console.machine else { return 0 };
        if !machine.take_cartridge_save_changed() {
            return 0;
        }
        console.save.clear();
        console.save.extend(machine.cartridge_save());
        console.save.len()
    })
}

/// Whether the game uses the pad's sticks, L2 and R2. In a computer that can change when an older
/// console's cartridge starts.
#[unsafe(no_mangle)]
pub extern "C" fn uses_sticks() -> bool {
    CONSOLE.with_borrow(|console| console.machine.as_ref().is_some_and(Machine::uses_sticks))
}

/// Say what is held on the pad in port 1, and where its sticks are: right and down, from -256 to
/// 256. The game sees it from the next frame, except for what its console or cartridge does not use.
#[unsafe(no_mangle)]
pub extern "C" fn set_pad(held: u32, left_x: i32, left_y: i32, right_x: i32, right_y: i32) {
    let edge = i32::from(STICK_EDGE);
    let stick = |x: i32, y: i32| [x, y].map(|value| value.clamp(-edge, edge) as i16);
    CONSOLE.with_borrow_mut(|console| {
        if let Some(machine) = &mut console.machine {
            let pad = Pad { held: held as u16, left: stick(left_x, left_y), right: stick(right_x, right_y) };
            machine.set_pad(0, Some(pad));
        }
    });
}

/// Whether this is a computer that listens to its keyboard. It does not while an older console's
/// cartridge runs, so the keys can be a pad then.
#[unsafe(no_mangle)]
pub extern "C" fn has_keyboard() -> bool {
    CONSOLE.with_borrow(|console| console.machine.as_ref().is_some_and(Machine::has_keyboard))
}

/// Say that a key was pressed (`action` is 0), is still held (1) or was let go (2). The program sees
/// it from the next frame.
#[unsafe(no_mangle)]
pub extern "C" fn add_key(key: u32, action: u32, character: u32, modifiers: u32) {
    let action = match action {
        0 => Action::Press,
        1 => Action::Repeat,
        _ => Action::Release,
    };
    let event = KeyEvent { key: key as u8, action, character: character as u16, modifiers: modifiers as u8 };
    CONSOLE.with_borrow_mut(|console| {
        if let Some(machine) = &mut console.machine {
            machine.add_key(event);
        }
    });
}

/// The machine has stopped, and the error says why.
const STOPPED: u32 = 0;
const DONE: u32 = 1;
/// The painters have something to draw. The frame can go on at once.
const DRAW: u32 = 2;
/// The frame cannot go on without what they draw.
const WAIT: u32 = 3;

/// Run one frame, or go on with one that is not done. Returns one of the numbers above. Without painters
/// it is always done, or the machine has stopped.
#[unsafe(no_mangle)]
pub extern "C" fn run_frame() -> u32 {
    CONSOLE.with_borrow_mut(|console| {
        let Some(machine) = &mut console.machine else { return STOPPED };
        let result = match machine.run_shared_frame() {
            Ok(Progress::Done) => DONE,
            Ok(Progress::Draw(message)) => {
                console.drawing = message;
                return DRAW;
            }
            Ok(Progress::Wait) => return WAIT,
            Err(report) => {
                console.error = report;
                STOPPED
            }
        };
        console.samples = machine.take_samples();
        result
    })
}

/// Let so many painters draw the 3D of a computer. Call it before the first frame.
#[unsafe(no_mangle)]
pub extern "C" fn share_scenes(painters: usize) {
    CONSOLE.with_borrow_mut(|console| {
        if let Some(machine) = &mut console.machine {
            machine.share_scenes(painters);
        }
    });
}

/// Where the message starts that every painter needs. It is valid until the next call that runs the
/// console.
#[unsafe(no_mangle)]
pub extern "C" fn drawing_start() -> *const u8 {
    CONSOLE.with_borrow(|console| console.drawing.as_ptr())
}

#[unsafe(no_mangle)]
pub extern "C" fn drawing_size() -> usize {
    CONSOLE.with_borrow(|console| console.drawing.len())
}

/// Make room for `size` bytes that a painter has drawn, and return where to write them.
#[unsafe(no_mangle)]
pub extern "C" fn rows_buffer(size: usize) -> *mut u8 {
    CONSOLE.with_borrow_mut(|console| {
        console.rows.resize(size, 0);
        console.rows.as_mut_ptr()
    })
}

/// Give the machine what is in that buffer.
#[unsafe(no_mangle)]
pub extern "C" fn add_rows() {
    CONSOLE.with_borrow_mut(|console| {
        if let Some(machine) = &mut console.machine {
            machine.add_rows(&console.rows);
        }
    });
}

/// Make this module a painter, one of `count`. It is for a worker, and `index` is from 0.
#[unsafe(no_mangle)]
pub extern "C" fn become_painter(index: usize, count: usize) {
    WORKER.with_borrow_mut(|worker| worker.painter = Some(Painter::new(Share { index, count })));
}

/// Make room for a message of `size` bytes to a painter, and return where to write it.
#[unsafe(no_mangle)]
pub extern "C" fn message_buffer(size: usize) -> *mut u8 {
    WORKER.with_borrow_mut(|worker| {
        worker.message.resize(size, 0);
        worker.message.as_mut_ptr()
    })
}

/// Draw what the message says. Returns how many bytes there are at `painted_start`.
#[unsafe(no_mangle)]
pub extern "C" fn paint() -> usize {
    WORKER.with_borrow_mut(|worker| {
        let Some(painter) = &mut worker.painter else { return 0 };
        worker.rows = painter.paint(&worker.message);
        worker.rows.len()
    })
}

/// Where what it has drawn starts. It is valid until the next message.
#[unsafe(no_mangle)]
pub extern "C" fn painted_start() -> *const u8 {
    WORKER.with_borrow(|worker| worker.rows.as_ptr())
}

/// Only enlarge an older game's picture in a computer from now on, because this device is too slow to
/// draw it finer. Returns whether that is new.
#[unsafe(no_mangle)]
pub extern "C" fn draw_enlarged() -> bool {
    CONSOLE.with_borrow_mut(|console| console.machine.as_mut().is_some_and(Machine::draw_enlarged))
}

/// Where the last finished picture starts: red, green, blue and 255 for each pixel, row by row.
/// It is valid until the next call that runs the console. Null before a cartridge starts.
#[unsafe(no_mangle)]
pub extern "C" fn picture_start() -> *const u8 {
    CONSOLE
        .with_borrow(|console| console.machine.as_ref().map_or(std::ptr::null(), |machine| machine.picture().as_ptr()))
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
