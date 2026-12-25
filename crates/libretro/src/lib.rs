//! Both consoles as a libretro core, for RetroArch and the other programs that load such cores.
//!
//! This file is the C interface, which `libretro.h` describes. `docs/LIBRETRO.md` says what the core
//! does with it. A program that wants several consoles at once loads several copies of the library.

mod core;
mod ffi;
mod frontend;
mod pad;

use crate::core::Core;
use ffi::*;
use std::ffi::{CString, c_uint, c_void};
use std::ptr::null_mut;
use std::slice;
use std::sync::{Mutex, MutexGuard, OnceLock, PoisonError};

/// The frontend calls from one thread at a time, but it may not always be the same one.
static CORE: Mutex<Core> = Mutex::new(Core::NEW);

fn core() -> MutexGuard<'static, Core> {
    CORE.lock().unwrap_or_else(PoisonError::into_inner)
}

/// The version of the core, with the commit if the build says so. Netplay needs the same on both sides.
fn version() -> &'static CString {
    static VERSION: OnceLock<CString> = OnceLock::new();
    VERSION.get_or_init(|| {
        let commit = option_env!("SLIME_COMMIT").map_or(String::new(), |commit| format!(" {commit}"));
        CString::new(format!("{}{commit}", env!("CARGO_PKG_VERSION"))).unwrap_or_default()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn retro_api_version() -> c_uint {
    API_VERSION
}

/// # Safety
/// `info` points to space for a `SystemInfo`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn retro_get_system_info(info: *mut SystemInfo) {
    let system = SystemInfo {
        library_name: c"Game Slime".as_ptr(),
        library_version: version().as_ptr(),
        valid_extensions: c"slime".as_ptr(),
        need_fullpath: false,
        block_extract: false,
    };
    // SAFETY: the caller promises it.
    unsafe { info.write(system) };
}

/// # Safety
/// `info` points to space for a `SystemAvInfo`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn retro_get_system_av_info(info: *mut SystemAvInfo) {
    // SAFETY: the caller promises it.
    unsafe { info.write(core().av_info()) };
}

#[unsafe(no_mangle)]
pub extern "C" fn retro_set_environment(environment: Option<Environment>) {
    core().frontend.environment = environment;
}

#[unsafe(no_mangle)]
pub extern "C" fn retro_set_video_refresh(video: Option<VideoRefresh>) {
    core().frontend.video = video;
}

/// Not used: `retro_set_audio_sample_batch` gives a faster one.
#[unsafe(no_mangle)]
pub extern "C" fn retro_set_audio_sample(_: Option<AudioSample>) {}

#[unsafe(no_mangle)]
pub extern "C" fn retro_set_audio_sample_batch(audio: Option<AudioSampleBatch>) {
    core().frontend.audio = audio;
}

#[unsafe(no_mangle)]
pub extern "C" fn retro_set_input_poll(poll: Option<InputPoll>) {
    core().frontend.poll = poll;
}

#[unsafe(no_mangle)]
pub extern "C" fn retro_set_input_state(input: Option<InputState>) {
    core().frontend.input = input;
}

/// There is nothing to do. The environment is already set, so this must not clear anything.
#[unsafe(no_mangle)]
pub extern "C" fn retro_init() {}

/// The library may stay in memory and be used again, so leave it as new.
#[unsafe(no_mangle)]
pub extern "C" fn retro_deinit() {
    let mut core = core();
    core.unload();
    *core = Core::NEW;
}

#[unsafe(no_mangle)]
pub extern "C" fn retro_set_controller_port_device(port: c_uint, device: c_uint) {
    core().plug(port as usize, device);
}

/// # Safety
/// `game` is null or points to a `GameInfo` with `size` bytes at `data`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn retro_load_game(game: *const GameInfo) -> bool {
    // SAFETY: the caller promises it.
    let Some(game) = (unsafe { game.as_ref() }) else { return false };
    if game.data.is_null() {
        return false;
    }
    // SAFETY: as above.
    core().load(unsafe { slice::from_raw_parts(game.data.cast(), game.size) })
}

/// For games of several files, which there are not.
#[unsafe(no_mangle)]
pub extern "C" fn retro_load_game_special(_: c_uint, _: *const GameInfo, _: usize) -> bool {
    false
}

#[unsafe(no_mangle)]
pub extern "C" fn retro_unload_game() {
    core().unload();
}

#[unsafe(no_mangle)]
pub extern "C" fn retro_reset() {
    core().reset();
}

#[unsafe(no_mangle)]
pub extern "C" fn retro_run() {
    core().run();
}

#[unsafe(no_mangle)]
pub extern "C" fn retro_serialize_size() -> usize {
    core().state_size()
}

/// # Safety
/// `data` is null or has space for `size` bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn retro_serialize(data: *mut c_void, size: usize) -> bool {
    // SAFETY: the caller promises it. The space may be uninitialized, but any byte is a valid `u8`.
    !data.is_null() && core().save_state(unsafe { slice::from_raw_parts_mut(data.cast(), size) })
}

/// # Safety
/// `data` is null or points to `size` bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn retro_unserialize(data: *const c_void, size: usize) -> bool {
    // SAFETY: the caller promises it.
    !data.is_null() && core().load_state(unsafe { slice::from_raw_parts(data.cast(), size) })
}

/// Frontends have cheats of their own, which change memory. There is no other format for them.
#[unsafe(no_mangle)]
pub extern "C" fn retro_cheat_reset() {}

#[unsafe(no_mangle)]
pub extern "C" fn retro_cheat_set(_: c_uint, _: bool, _: *const std::ffi::c_char) {}

#[unsafe(no_mangle)]
pub extern "C" fn retro_get_region() -> c_uint {
    REGION_NTSC
}

/// The frontend may read and write this memory between calls. It stays in its place until the game is
/// unloaded: neither a reset nor a save state moves it.
#[unsafe(no_mangle)]
pub extern "C" fn retro_get_memory_data(id: c_uint) -> *mut c_void {
    core().memory(id).map_or(null_mut(), |memory| memory.as_mut_ptr().cast())
}

#[unsafe(no_mangle)]
pub extern "C" fn retro_get_memory_size(id: c_uint) -> usize {
    core().memory(id).map_or(0, |memory| memory.len())
}
