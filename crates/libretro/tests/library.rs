//! Loads the finished library and plays games with it, as RetroArch does.
//!
//! `SLIME_LIBRARY` names a library to test instead of the one that Cargo has just built.

#[path = "../src/ffi.rs"]
#[allow(dead_code)]
mod ffi;

use ffi::*;
use libloading::Library;
use slime_consoles::{Console, Pad};
use slime_state::checksum;
use std::cell::RefCell;
use std::ffi::{CStr, c_char, c_int, c_uint, c_void};
use std::mem::MaybeUninit;
use std::path::{Path, PathBuf};
use std::ptr::null;
use std::sync::atomic::{AtomicU32, Ordering};

/// What the callbacks see and say. Each test has its own thread.
#[derive(Default)]
struct Seen {
    picture: Vec<u32>,
    size: [u32; 2],
    sound: Vec<[i16; 2]>,
    messages: Vec<String>,
    /// Address, size and place of each block in the memory map.
    blocks: Vec<(usize, usize, usize)>,
    /// The names of the first player's controls.
    controls: Vec<String>,
    held: [u16; 4],
    left: [i16; 2],
    /// Whether this frame is one that nobody hears.
    ahead: bool,
}

thread_local! {
    static SEEN: RefCell<Seen> = RefCell::default();
}

fn seen<T>(look: impl FnOnce(&mut Seen) -> T) -> T {
    SEEN.with_borrow_mut(look)
}

unsafe fn text(text: *const c_char) -> String {
    unsafe { CStr::from_ptr(text) }.to_str().unwrap().to_string()
}

unsafe extern "C" fn environment(command: c_uint, data: *mut c_void) -> bool {
    unsafe {
        match command {
            ENVIRONMENT_SET_PIXEL_FORMAT => *data.cast::<c_int>() == PIXEL_FORMAT_XRGB8888,
            ENVIRONMENT_GET_INPUT_BITMASKS | ENVIRONMENT_SET_CONTROLLER_INFO => true,
            ENVIRONMENT_GET_MESSAGE_INTERFACE_VERSION => {
                *data.cast::<c_uint>() = 1;
                true
            }
            ENVIRONMENT_SET_MESSAGE_EXT => {
                let message = text((*data.cast::<MessageExt>()).msg);
                seen(|seen| seen.messages.push(message));
                true
            }
            ENVIRONMENT_GET_AUDIO_VIDEO_ENABLE => {
                *data.cast::<c_int>() = if seen(|seen| seen.ahead) { 0 } else { 3 };
                true
            }
            ENVIRONMENT_SET_MEMORY_MAPS => {
                let map = &*data.cast::<MemoryMap>();
                let blocks = std::slice::from_raw_parts(map.descriptors, map.num_descriptors as usize);
                let block = |block: &MemoryDescriptor| (block.start, block.len, block.ptr as usize + block.offset);
                seen(|seen| seen.blocks = blocks.iter().map(block).collect());
                true
            }
            ENVIRONMENT_SET_INPUT_DESCRIPTORS => {
                let mut next = data.cast::<InputDescriptor>();
                while !(*next).description.is_null() {
                    if (*next).port == 0 {
                        seen(|seen| seen.controls.push(text((*next).description)));
                    }
                    next = next.add(1);
                }
                true
            }
            _ => false,
        }
    }
}

unsafe extern "C" fn video(data: *const c_void, width: c_uint, height: c_uint, pitch: usize) {
    assert_eq!(pitch, width as usize * 4);
    let picture = unsafe { std::slice::from_raw_parts(data.cast(), (width * height) as usize) };
    seen(|seen| (seen.picture, seen.size) = (picture.to_vec(), [width, height]));
}

/// Takes a few samples at a time, which it may.
unsafe extern "C" fn audio(data: *const i16, frames: usize) -> usize {
    let taken = frames.min(300);
    let samples = unsafe { std::slice::from_raw_parts(data.cast::<[i16; 2]>(), taken) };
    seen(|seen| seen.sound.extend(samples));
    taken
}

unsafe extern "C" fn poll() {}

unsafe extern "C" fn input(port: c_uint, device: c_uint, index: c_uint, id: c_uint) -> i16 {
    seen(|seen| match (device, index, id) {
        (DEVICE_JOYPAD, 0, DEVICE_ID_JOYPAD_MASK) => seen.held[port as usize] as i16,
        (DEVICE_ANALOG, 0, _) if port == 0 => seen.left[id as usize],
        (DEVICE_ANALOG, ..) => 0,
        _ => panic!("asked for device {device}, index {index}, ID {id}"),
    })
}

/// Give a struct a method for each function of the library.
macro_rules! functions {
    ($($name:ident($($argument:ident: $type:ty),*) $(-> $result:ty)?;)*) => {
        #[allow(dead_code)]
        impl Core {
            $(fn $name(&self, $($argument: $type),*) $(-> $result)? {
                let name = concat!("retro_", stringify!($name)).as_bytes();
                // SAFETY: the types are those in `libretro.h`.
                unsafe {
                    let library = self.library.as_ref().unwrap();
                    let function = library.get::<unsafe extern "C" fn($($type),*) $(-> $result)?>(name).unwrap();
                    function($($argument),*)
                }
            })*
        }
    };
}

functions! {
    api_version() -> c_uint;
    set_environment(callback: Environment);
    set_video_refresh(callback: VideoRefresh);
    set_audio_sample(callback: AudioSample);
    set_audio_sample_batch(callback: AudioSampleBatch);
    set_input_poll(callback: InputPoll);
    set_input_state(callback: InputState);
    init();
    deinit();
    get_system_info(info: *mut SystemInfo);
    get_system_av_info(info: *mut SystemAvInfo);
    set_controller_port_device(port: c_uint, device: c_uint);
    load_game(game: *const GameInfo) -> bool;
    load_game_special(kind: c_uint, games: *const GameInfo, count: usize) -> bool;
    unload_game();
    reset();
    run();
    serialize_size() -> usize;
    serialize(data: *mut c_void, size: usize) -> bool;
    unserialize(data: *const c_void, size: usize) -> bool;
    cheat_reset();
    cheat_set(index: c_uint, enabled: bool, code: *const c_char);
    get_region() -> c_uint;
    get_memory_data(id: c_uint) -> *mut c_void;
    get_memory_size(id: c_uint) -> usize;
}

/// A copy of the library, so that it shares nothing with the others.
struct Core {
    library: Option<Library>,
    file: PathBuf,
}

impl Core {
    fn open() -> Core {
        let built = || {
            // Cargo puts the library next to this program.
            let name = format!("{}slime_libretro{}", std::env::consts::DLL_PREFIX, std::env::consts::DLL_SUFFIX);
            std::env::current_exe().unwrap().with_file_name(name)
        };
        let source = std::env::var_os("SLIME_LIBRARY").map_or_else(built, PathBuf::from);
        static COPIES: AtomicU32 = AtomicU32::new(0);
        let copy = COPIES.fetch_add(1, Ordering::Relaxed);
        let file = std::env::temp_dir().join(format!("slime-{}-{copy}.library", std::process::id()));
        std::fs::copy(&source, &file).unwrap_or_else(|error| panic!("{}: {error}", source.display()));
        // SAFETY: nothing runs when this library is loaded.
        let core = Core { library: Some(unsafe { Library::new(&file) }.unwrap()), file };
        core.set_environment(environment);
        core.set_video_refresh(video);
        core.set_audio_sample_batch(audio);
        core.set_input_poll(poll);
        core.set_input_state(input);
        core.init();
        core
    }

    fn load(&self, rom: &[u8]) -> bool {
        let game = GameInfo { path: null(), data: rom.as_ptr().cast(), size: rom.len(), meta: null() };
        self.load_game(&game)
    }

    fn start(rom: &[u8]) -> Core {
        let core = Core::open();
        assert!(core.load(rom), "{:?}", seen(|seen| seen.messages.clone()));
        core
    }

    fn state(&self) -> Vec<u8> {
        let mut state = vec![0xEE; self.serialize_size()];
        assert!(self.serialize(state.as_mut_ptr().cast(), state.len()));
        state
    }

    fn go_on(&self, state: &[u8]) -> bool {
        self.unserialize(state.as_ptr().cast(), state.len())
    }

    #[allow(clippy::mut_from_ref)] // it is the memory of the library, which a test uses once at a time
    fn memory(&self, id: c_uint) -> &mut [u8] {
        let (data, size) = (self.get_memory_data(id), self.get_memory_size(id));
        // SAFETY: no function of the library runs while a test uses this.
        unsafe { std::slice::from_raw_parts_mut(data.cast(), size) }
    }
}

impl Drop for Core {
    fn drop(&mut self) {
        self.unload_game();
        self.deinit();
        // Windows does not delete a library that is still loaded.
        self.library = None;
        let _ = std::fs::remove_file(&self.file);
    }
}

fn build(path: &str) -> Vec<u8> {
    let path = format!("{}/../../{path}.asm", env!("CARGO_MANIFEST_DIR"));
    let output = slime_asm::assemble(&path, &|path: &str| std::fs::read(path).map_err(|error| error.to_string()));
    output.unwrap_or_else(|errors| panic!("{}", errors[0])).rom
}

/// A cartridge for the first console with this code after `start:`.
fn cartridge(code: &str) -> Vec<u8> {
    let source = format!(".title \"Test\"\n.id \"test\"\n.reset start\nstart:\n{code}\n");
    let output = slime_asm::assemble("test.asm", &|_: &str| Ok(source.clone().into_bytes()));
    output.unwrap_or_else(|errors| panic!("{}", errors[0])).rom
}

const START: u16 = 1 << 3;
const A: u16 = 1 << 8;

/// Hold something for frame `frame`, and return what the console should see then.
fn hold(frame: u32) -> Pad {
    // START and A by turns, and the stick all the way to one side after another.
    let held = [START, 0, A, 0][frame as usize / 4 % 4];
    let left = [[0x7FFF, 0], [0, 0x7FFF], [0, 0], [0, -0x7FFF]][frame as usize / 30 % 4];
    seen(|seen| (seen.held[0], seen.left) = (held, left));
    let stick = left.map(|value: i16| value.signum() * 256);
    Pad { held: if held == START { 1 << 10 } else { held >> 8 << 4 }, left: stick, right: [0; 2] }
}

#[test]
fn games_look_and_sound_as_they_should() {
    for (name, size) in [("games/slimefall", [128; 2]), ("games/2/wing", [320, 240])] {
        let rom = build(name);
        let core = Core::start(&rom);
        let mut console = Console::start(rom).unwrap();
        for port in 1..4 {
            console.set_pad(port, Some(Pad::default()));
        }
        for frame in 0..240 {
            let mut pad = hold(frame);
            if !console.uses_sticks() {
                // Then the stick is the cross.
                let [x, y] = pad.left;
                pad.held |= u16::from(y < 0) | u16::from(y > 0) << 1 | u16::from(x > 0) << 3;
            }
            console.set_pad(0, Some(pad));
            console.run_frame().unwrap();
            core.run();
            let picture: Vec<u8> = seen(|seen| {
                seen.picture.iter().flat_map(|color| [color >> 16, color >> 8, *color, 255]).collect::<Vec<_>>()
            })
            .into_iter()
            .map(|value| value as u8)
            .collect();
            assert!(picture == console.picture(), "{name}: the picture of frame {frame}");
            let sound = seen(|seen| std::mem::take(&mut seen.sound));
            assert!(sound == console.take_samples(), "{name}: the sound of frame {frame}");
        }
        assert_eq!(seen(|seen| seen.size), size);
        let mut state = vec![0; console.state_size()];
        console.save_state(&mut state).unwrap();
        assert!(core.state() == state, "{name}: the states differ");
        assert_eq!(seen(|seen| seen.messages.len()), 0);
    }
}

#[test]
fn it_says_what_it_is() {
    let core = Core::open();
    assert_eq!(core.api_version(), 1);
    let mut info = MaybeUninit::uninit();
    core.get_system_info(info.as_mut_ptr());
    let info = unsafe { info.assume_init() };
    assert_eq!(
        unsafe { (text(info.library_name), text(info.valid_extensions)) },
        ("Game Slime".into(), "slime".into())
    );
    assert!(unsafe { text(info.library_version) }.starts_with(env!("CARGO_PKG_VERSION")));

    let screen = || {
        let mut info = MaybeUninit::uninit();
        core.get_system_av_info(info.as_mut_ptr());
        let SystemAvInfo { geometry, timing } = unsafe { info.assume_init() };
        assert_eq!((timing.fps, timing.sample_rate), (60.0, 48_000.0));
        (geometry.base_width, geometry.base_height, geometry.aspect_ratio)
    };
    assert_eq!(core.serialize_size(), 0);
    assert!(core.load(&build("games/hop")));
    assert_eq!(screen(), (128, 128, 1.0));
    assert_eq!(seen(|seen| std::mem::take(&mut seen.controls)).len(), 12);
    // Another game without closing the first.
    assert!(core.load(&build("games/2/wing")));
    assert_eq!(screen(), (320, 240, 4.0 / 3.0));
    let controls = seen(|seen| std::mem::take(&mut seen.controls));
    assert_eq!(controls.len(), 18);
    assert!(controls.contains(&"Left stick Y".to_string()));
}

#[test]
fn bad_cartridges_are_explained() {
    let core = Core::open();
    assert!(!core.load_game(null()));
    assert!(!core.load(b"not a cartridge"));
    let messages = seen(|seen| std::mem::take(&mut seen.messages));
    assert_eq!(messages, ["Cannot start this cartridge: the ROM is 15 bytes, not 1 to 256 whole banks of 16,384"]);
    assert!(!core.load(&build("games/station/station")));
    let messages = seen(|seen| std::mem::take(&mut seen.messages));
    assert_eq!(messages, ["This core does not run programs for Slime Station 1 yet. The web page does."]);
    // Nothing is loaded, and nothing minds.
    core.run();
    core.reset();
    assert!(!core.go_on(&[1, 2, 3]));
    assert!(core.get_memory_data(MEMORY_SAVE_RAM).is_null());
}

/// The frontend writes the save into memory after it has loaded the game, and reads it from there.
#[test]
fn save_ram_is_the_frontends() {
    let core = Core::start(&build("scripts/test-save"));
    let save = core.memory(MEMORY_SAVE_RAM);
    assert_eq!(save.len(), 0x2000);
    save[0] = 6;
    core.run();
    assert_eq!(core.memory(MEMORY_SAVE_RAM)[0], 7);
    // A reset is the next run of the game.
    core.reset();
    core.run();
    assert_eq!(core.memory(MEMORY_SAVE_RAM)[0], 8);
}

#[test]
fn memory_has_addresses() {
    for (game, sizes) in [("games/hop", [0x7C00, 0x1_0000]), ("games/2/hello", [0x8_0000, 0x20_0000])] {
        let core = Core::start(&build(game));
        let place = core.get_memory_data(MEMORY_SYSTEM_RAM) as usize;
        assert_eq!([MEMORY_SYSTEM_RAM, MEMORY_VIDEO_RAM].map(|id| core.get_memory_size(id)), sizes);
        let blocks = seen(|seen| std::mem::take(&mut seen.blocks));
        let ram = if sizes[0] == 0x7C00 { 0x8000 } else { 0x80_0000 };
        assert_eq!(blocks[0].0, ram);
        for (start, len, at) in blocks {
            assert!(len.is_power_of_two() && start.is_multiple_of(len), "{start:X} {len:X}");
            if start < ram + sizes[0] {
                assert_eq!(at - place, start - ram);
            }
        }
        // It stays in its place, whatever happens.
        let state = core.state();
        core.run();
        core.reset();
        assert!(core.go_on(&state));
        assert_eq!(core.get_memory_data(MEMORY_SYSTEM_RAM) as usize, place);
    }
}

#[test]
fn a_game_that_stops_can_go_on_from_a_state() {
    // It stops when A is held.
    let core = Core::start(&cartridge("vsync\nld r0, [$FD02]\nand r0, #$10\njeq start\nbrk"));
    (0..3).for_each(|_| core.run());
    let state = core.state();
    seen(|seen| seen.held[0] = A);
    seen(|seen| seen.ahead = true);
    (0..3).for_each(|_| core.run());
    assert_eq!(seen(|seen| seen.messages.len()), 0); // these frames never happened
    seen(|seen| (seen.ahead, seen.sound) = (false, Vec::new()));
    (0..3).for_each(|_| core.run());
    let messages = seen(|seen| std::mem::take(&mut seen.messages));
    assert_eq!(messages, ["The game stopped: `brk` was reached. Reset it, or load an earlier save state."]);
    // It is silent, but time goes on.
    assert_eq!(seen(|seen| std::mem::take(&mut seen.sound)), [[0; 2]; 2400]);
    let mut none = vec![0; core.serialize_size()];
    assert!(!core.serialize(none.as_mut_ptr().cast(), none.len()));

    seen(|seen| seen.held[0] = 0);
    assert!(core.go_on(&state));
    (0..3).for_each(|_| core.run());
    core.state();
    seen(|seen| seen.held[0] = A);
    (0..3).for_each(|_| core.run());
    assert_eq!(seen(|seen| seen.messages.len()), 1); // it is told again
}

#[test]
fn ports_can_be_empty() {
    // Log TYPE of port 2 through work RAM.
    let core = Core::start(&cartridge("vsync\nld r0, [$FD10]\nst [$9000], r0\njmp start"));
    for (device, expected) in [(DEVICE_JOYPAD, 1), (DEVICE_NONE, 0), (DEVICE_JOYPAD | 1 << 8, 1)] {
        core.set_controller_port_device(1, device);
        core.set_controller_port_device(9, device); // there is no such port
        (0..3).for_each(|_| core.run());
        assert_eq!(core.memory(MEMORY_SYSTEM_RAM)[0x1000], expected);
    }
}

#[test]
fn states_for_something_else_are_explained() {
    let [hop, breakout] = ["games/hop", "games/breakout"].map(|name| Core::start(&build(name)));
    let state = hop.state();
    assert!(!breakout.go_on(&state));
    assert!(!hop.go_on(&state[..99]));
    let messages = seen(|seen| std::mem::take(&mut seen.messages));
    assert!(messages[0].contains("for another cartridge"), "{messages:?}");
    assert!(messages[1].contains("part of the file is missing"), "{messages:?}");
    assert!(!hop.serialize(vec![0; 99].as_mut_ptr().cast(), 99));
}

/// People save on one device and go on on another, whose CPU may be of another kind.
///
/// `SLIME_STATES` names a folder. If states from another device are in it, this one goes on from
/// them, and everything has to be as it was there. If not, they are written. Without a folder, both
/// happen here.
#[test]
fn states_go_from_one_device_to_another() {
    let folder = std::env::var_os("SLIME_STATES").map(PathBuf::from);
    let temporary = std::env::temp_dir().join(format!("slime-states-{}", std::process::id()));
    let states = folder.clone().unwrap_or(temporary.clone());
    if folder.is_none() || !states.join("wing.state").exists() {
        std::fs::create_dir_all(&states).unwrap();
        println!("writing states to {}", states.display());
        carry(&states, true);
    }
    println!("going on from states in {}", states.display());
    carry(&states, false);
    if folder.is_none() {
        std::fs::remove_dir_all(&temporary).unwrap();
    }
}

/// Write the states of some games and what comes after them, or check that the same comes.
fn carry(folder: &Path, write: bool) {
    for path in
        ["games/deepslime", "games/galaxy", "games/2/squadron", "games/2/chrome", "games/2/wing", "games/2/soccer"]
    {
        let name = path.rsplit('/').next().unwrap();
        // The cartridge goes along, since a state is only for exactly the same one.
        let file = |extension: &str| folder.join(name).with_extension(extension);
        if write {
            let rom = build(path);
            let core = Core::start(&rom);
            for frame in 0..400 {
                hold(frame);
                core.run();
            }
            std::fs::write(file("slime"), rom).unwrap();
            std::fs::write(file("state"), core.state()).unwrap();
        }
        let core = Core::start(&std::fs::read(file("slime")).unwrap());
        assert!(core.go_on(&std::fs::read(file("state")).unwrap()), "{:?}", seen(|seen| seen.messages.clone()));
        // Not the standard library's hashes, which depend on the platform.
        let mut sums = Vec::new();
        seen(|seen| seen.sound.clear());
        for frame in 0..200 {
            hold(frame);
            core.run();
            seen(|seen| {
                let picture = seen.picture.iter().flat_map(|color| color.to_le_bytes());
                let sound = seen.sound.drain(..).flatten().flat_map(i16::to_le_bytes);
                sums.extend(checksum(&picture.chain(sound).collect::<Vec<u8>>()).to_le_bytes());
            });
        }
        sums.extend(checksum(&core.state()).to_le_bytes());
        let later = format!("{:016x}\n", checksum(&sums));
        if write {
            std::fs::write(file("later"), later).unwrap();
        } else {
            assert_eq!(later, std::fs::read_to_string(file("later")).unwrap(), "{name} went on differently");
        }
    }
}
