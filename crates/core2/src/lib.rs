//! The Game Slime 2 console, and Slime Station 1, a computer made of its parts.
//!
//! This crate has no access to a clock, files, threads or a browser, so the same
//! cartridge and inputs give the same result on every platform. It uses integer math,
//! except in [`float`], which explains why that is safe, and in the 3D unit's `geometry` and
//! `raster`. `docs/2/SPEC.md` and `docs/2/ISA.md` define what the
//! console does, and `docs/station/SPEC.md` what differs on the computer.

#![no_std]
#![deny(clippy::float_arithmetic)]

extern crate alloc;

pub mod alu;
pub mod cart;
mod copier;
mod cpu;
pub mod device;
pub mod float;
mod geometry;
pub mod input;
pub mod isa;
pub mod keyboard;
pub mod link;
pub mod machine;
pub mod memory;
pub mod model;
pub mod network;
mod painting;
mod random;
mod raster;
pub mod scene;
mod sharp;
pub mod sound;
mod sprite;
mod state;
pub mod station;
pub mod stop;
pub mod tables;
pub mod video;

pub use cart::{Cart, CartError};
pub use copier::CopyError;
pub use device::{Device, DeviceError};
pub use link::LinkError;
pub use machine::{Machine, Progress};
pub use memory::SAVE_SIZE;
pub use model::{Model, Specs, Two};
pub use network::{Members, Message, Network};
pub use painting::{Painter, Share};
pub use scene::SceneError;
pub use slime_state::StateError;
pub use sound::SoundError;
pub use sprite::SpriteError;
pub use station::Station;
pub use stop::{Report, Stop};
pub use video::VideoError;
