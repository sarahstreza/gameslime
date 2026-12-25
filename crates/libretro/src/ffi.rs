//! The parts of `libretro.h` that this core uses, under their names there without the prefix.
//!
//! <https://github.com/libretro/RetroArch/blob/master/libretro-common/include/libretro.h>

use std::ffi::{c_char, c_int, c_uint, c_void};

pub const API_VERSION: c_uint = 1;
pub const REGION_NTSC: c_uint = 0;

pub const DEVICE_NONE: c_uint = 0;
pub const DEVICE_JOYPAD: c_uint = 1;
pub const DEVICE_ANALOG: c_uint = 5;
/// The bits of a device that say its basic kind.
pub const DEVICE_MASK: c_uint = 0xFF;
/// Asks for all buttons at once.
pub const DEVICE_ID_JOYPAD_MASK: c_uint = 256;

pub const MEMORY_MASK: c_uint = 0xFF;
pub const MEMORY_SAVE_RAM: c_uint = 0;
pub const MEMORY_SYSTEM_RAM: c_uint = 2;
pub const MEMORY_VIDEO_RAM: c_uint = 3;

pub const MEMDESC_SYSTEM_RAM: u64 = 1 << 2;
pub const MEMDESC_SAVE_RAM: u64 = 1 << 3;
pub const MEMDESC_VIDEO_RAM: u64 = 1 << 4;

const EXPERIMENTAL: c_uint = 0x1_0000;
pub const ENVIRONMENT_SET_MESSAGE: c_uint = 6;
pub const ENVIRONMENT_SET_PIXEL_FORMAT: c_uint = 10;
pub const ENVIRONMENT_SET_INPUT_DESCRIPTORS: c_uint = 11;
pub const ENVIRONMENT_GET_LOG_INTERFACE: c_uint = 27;
pub const ENVIRONMENT_SET_CONTROLLER_INFO: c_uint = 35;
pub const ENVIRONMENT_SET_MEMORY_MAPS: c_uint = 36 | EXPERIMENTAL;
pub const ENVIRONMENT_SET_SUPPORT_ACHIEVEMENTS: c_uint = 42 | EXPERIMENTAL;
pub const ENVIRONMENT_GET_AUDIO_VIDEO_ENABLE: c_uint = 47 | EXPERIMENTAL;
pub const ENVIRONMENT_GET_INPUT_BITMASKS: c_uint = 51 | EXPERIMENTAL;
pub const ENVIRONMENT_GET_MESSAGE_INTERFACE_VERSION: c_uint = 59;
pub const ENVIRONMENT_SET_MESSAGE_EXT: c_uint = 60;

pub const AV_ENABLE_AUDIO: c_int = 2;

pub const PIXEL_FORMAT_XRGB8888: c_int = 1;

pub const LOG_INFO: c_int = 1;
pub const LOG_ERROR: c_int = 3;
pub const MESSAGE_TARGET_OSD: c_int = 1;
pub const MESSAGE_TYPE_NOTIFICATION: c_int = 0;

pub type Environment = unsafe extern "C" fn(command: c_uint, data: *mut c_void) -> bool;
pub type VideoRefresh = unsafe extern "C" fn(data: *const c_void, width: c_uint, height: c_uint, pitch: usize);
pub type AudioSample = unsafe extern "C" fn(left: i16, right: i16);
pub type AudioSampleBatch = unsafe extern "C" fn(data: *const i16, frames: usize) -> usize;
pub type InputPoll = unsafe extern "C" fn();
pub type InputState = unsafe extern "C" fn(port: c_uint, device: c_uint, index: c_uint, id: c_uint) -> i16;
pub type LogPrintf = unsafe extern "C" fn(level: c_int, format: *const c_char, ...);

#[repr(C)]
pub struct LogCallback {
    pub log: Option<LogPrintf>,
}

#[repr(C)]
pub struct Message {
    pub msg: *const c_char,
    pub frames: c_uint,
}

#[repr(C)]
pub struct MessageExt {
    pub msg: *const c_char,
    pub duration: c_uint,
    pub priority: c_uint,
    pub level: c_int,
    pub target: c_int,
    pub kind: c_int,
    pub progress: i8,
}

#[repr(C)]
pub struct InputDescriptor {
    pub port: c_uint,
    pub device: c_uint,
    pub index: c_uint,
    pub id: c_uint,
    pub description: *const c_char,
}

#[repr(C)]
pub struct ControllerDescription {
    pub desc: *const c_char,
    pub id: c_uint,
}

#[repr(C)]
pub struct ControllerInfo {
    pub types: *const ControllerDescription,
    pub num_types: c_uint,
}

#[repr(C)]
pub struct MemoryDescriptor {
    pub flags: u64,
    pub ptr: *mut c_void,
    pub offset: usize,
    pub start: usize,
    pub select: usize,
    pub disconnect: usize,
    pub len: usize,
    pub addrspace: *const c_char,
}

#[repr(C)]
pub struct MemoryMap {
    pub descriptors: *const MemoryDescriptor,
    pub num_descriptors: c_uint,
}

#[repr(C)]
pub struct SystemInfo {
    pub library_name: *const c_char,
    pub library_version: *const c_char,
    pub valid_extensions: *const c_char,
    pub need_fullpath: bool,
    pub block_extract: bool,
}

#[repr(C)]
pub struct GameGeometry {
    pub base_width: c_uint,
    pub base_height: c_uint,
    pub max_width: c_uint,
    pub max_height: c_uint,
    pub aspect_ratio: f32,
}

#[repr(C)]
pub struct SystemTiming {
    pub fps: f64,
    pub sample_rate: f64,
}

#[repr(C)]
pub struct SystemAvInfo {
    pub geometry: GameGeometry,
    pub timing: SystemTiming,
}

#[repr(C)]
pub struct GameInfo {
    pub path: *const c_char,
    pub data: *const c_void,
    pub size: usize,
    pub meta: *const c_char,
}
