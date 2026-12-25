//! The Game Slime console.
//!
//! This crate has no access to a clock, files, threads or a browser, and uses
//! only integer math, so the same cartridge and inputs give the same result on
//! every platform. `docs/SPEC.md` and `docs/ISA.md` define what it does.

#![no_std]
#![deny(clippy::float_arithmetic)]

extern crate alloc;

pub mod alu;
pub mod cart;
pub mod copier;
mod cpu;
pub mod input;
pub mod isa;
pub mod machine;
mod memory;
mod palette;
mod random;
pub mod sound;
mod state;
pub mod stop;
pub mod tables;
pub mod video;

pub use cart::{Cart, CartError};
pub use machine::Machine;
pub use memory::{RAM_START, SAVE_SIZE};
pub use palette::reset_color;
pub use slime_state::StateError;
pub use stop::{Report, Stop};
