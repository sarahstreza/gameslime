//! What differs between the machines that are made of these parts.
//!
//! The parts are the CPU, the copier, layers, sprites, sound and the 3D unit. A [`Model`] is fixed when
//! this crate is built, so each machine is as fast as if it were the only one. What can differ from one
//! machine of a model to another, such as the size of its memory, is in its [`Specs`].

use crate::link::Link;
use crate::machine::Machine;
use crate::stop::Stop;
use core::fmt::Debug;
use core::ops::Range;

/// How fast the parts of a machine are, and how much memory it has.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Specs {
    /// Cycles of the CPU in one line of the screen.
    pub cycles_per_line: u32,
    /// Bytes of work RAM.
    pub ram: u32,
    /// Bytes of video RAM.
    pub video: u32,
    /// Pixels that the 3D unit draws in one of its own cycles.
    pub scene_pixels: u32,
}

pub trait Model: Clone + Copy + Debug + Sized + 'static {
    /// The format of its programs, which also says which machine one is for.
    const VERSION: u8;
    const NAME: &'static str;
    /// Pixels across and down the screen.
    const WIDTH: usize;
    const HEIGHT: usize;
    /// Lines in a frame, visible or not.
    const LINES: u64;
    /// The most pixels that sprites can cover on a line.
    const SPRITE_PIXELS: usize;
    /// One more than the largest address.
    const ADDRESSES: u32;
    /// Where kinds of memory can be. A machine can have less than this.
    const ROM: Range<u32>;
    const RAM: Range<u32>;
    const VIDEO: Range<u32>;
    /// Bytes of save RAM.
    const SAVE_SIZE: usize;
    /// The interrupts that it has, as bits of `INT_ENABLE`.
    const INTERRUPTS: u16;
    /// What it has besides the parts that all have.
    type Devices: Clone + Debug + Default;

    /// Whether a register that only this machine has can be read. `None` if there is none.
    #[doc(hidden)]
    fn check_load(_: &Machine<Self>, _address: u32) -> Option<Result<(), Stop>> {
        None
    }

    /// Read a register after `check_load` has allowed it.
    #[doc(hidden)]
    fn load(_: &mut Machine<Self>, _address: u32) -> u16 {
        0
    }

    /// Whether a register that only this machine has can take a value now. `None` if there is none.
    #[doc(hidden)]
    fn check_store(_: &Machine<Self>, _address: u32, _value: u16) -> Option<Result<(), Stop>> {
        None
    }

    /// Write to a register after `check_store` has allowed it.
    #[doc(hidden)]
    fn store(_: &mut Machine<Self>, _address: u32, _value: u16) {}

    /// Write to a register whose two words only work together.
    #[doc(hidden)]
    fn store_long(_: &mut Machine<Self>, _address: u32, _value: u32) -> Option<Result<(), Stop>> {
        None
    }

    /// What its own devices do at the start of a line.
    #[doc(hidden)]
    fn start_line(_: &mut Machine<Self>, _line: u16) {}

    /// Go on after something that would stop the machine. The error is what stops it.
    #[doc(hidden)]
    fn recover(_: &mut Machine<Self>, reason: Stop) -> Result<(), Stop> {
        Err(reason)
    }

    /// The error for a number that is not an address.
    #[doc(hidden)]
    fn not_an_address(address: i64) -> Stop {
        Stop::NotAnAddress { address, last: Self::ADDRESSES - 1 }
    }
}

/// Game Slime 2.
#[derive(Clone, Copy, Debug)]
pub struct Two;

impl Two {
    pub const SPECS: Specs = Specs { cycles_per_line: 1280, ram: 0x8_0000, video: 0x20_0000, scene_pixels: 1 };
}

impl Model for Two {
    const VERSION: u8 = 2;
    const NAME: &'static str = "Game Slime 2";
    const WIDTH: usize = 320;
    const HEIGHT: usize = 240;
    const LINES: u64 = 320;
    const SPRITE_PIXELS: usize = 8192;
    const ADDRESSES: u32 = 0x100_0000;
    const ROM: Range<u32> = 0..0x80_0000;
    const RAM: Range<u32> = 0x80_0000..0x88_0000;
    const VIDEO: Range<u32> = 0x90_0000..0xB0_0000;
    const SAVE_SIZE: usize = 0x8000;
    const INTERRUPTS: u16 = 3;
    type Devices = Link;

    fn check_load(m: &Machine<Two>, address: u32) -> Option<Result<(), Stop>> {
        m.check_link_load(address)
    }

    fn load(m: &mut Machine<Two>, address: u32) -> u16 {
        m.devices.load(address)
    }

    fn check_store(m: &Machine<Two>, address: u32, value: u16) -> Option<Result<(), Stop>> {
        m.check_link_store(address, value)
    }

    fn store(m: &mut Machine<Two>, address: u32, value: u16) {
        m.store_link(address, value);
    }

    fn store_long(m: &mut Machine<Two>, address: u32, value: u32) -> Option<Result<(), Stop>> {
        m.store_link_address(address, value)
    }

    fn start_line(m: &mut Machine<Two>, line: u16) {
        if usize::from(line) == Two::HEIGHT {
            m.devices.network.update();
        }
    }
}
