//! Why the machine stopped. Anything the specification does not define ends here.

use crate::copier::CopyError;
use crate::device::DeviceError;
use crate::float;
use crate::isa::{self, DecodeError, LONGEST};
use crate::link::LinkError;
use crate::machine::Cpu;
use crate::scene::SceneError;
use crate::sound::SoundError;
use crate::sprite::SpriteError;
use crate::video::VideoError;
use core::fmt;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Stop {
    // CPU
    Break,
    IllegalOpcode(u8),
    IllegalRegister(u8),
    IllegalThird(u16),
    ShiftTooLarge(u32),
    DivideByZero,
    QuotientTooLarge,
    /// An address below 0 or past the last one.
    NotAnAddress {
        address: i64,
        last: u32,
    },
    /// A word, a pair or an instruction at an odd address.
    OddAddress(u32),
    /// Code can only be in ROM and work RAM.
    RanOutsideCode(u32),
    /// The record of a stack is not at an even address, wholly in ROM or work RAM.
    StackRecord(u32),
    /// What such a record says cannot be a stack.
    BadStack {
        now: u32,
        low: u32,
        high: u32,
    },
    StackFull,
    StackEmpty,
    SavedFlags(u16),
    WaitForever,
    NoHandler(&'static str),
    // Floating point
    /// An operand is infinity or NaN.
    NotANumber(u32),
    FloatTooLarge,
    RootOfNegative,
    /// A number too large to convert to a whole one.
    NotAnInteger,
    // Memory and registers
    WriteToRom(u32),
    Unmapped(u32),
    /// Registers of the hardware are words, so they have no single bytes.
    ByteOfRegister(u32),
    ReadOnly(u32),
    WriteOnly(u32),
    BadValue {
        address: u32,
        value: u16,
    },
    /// One word written to a register whose two words only work together.
    HalfOf(&'static str),
    Copy(CopyError),
    Video(VideoError),
    Sound(SoundError),
    /// A command that the device in a port cannot carry out. Ports count from 1.
    Device {
        port: u8,
        error: DeviceError,
    },
    Link(LinkError),
    /// A list of commands for the 3D unit, before it had finished the last one.
    SceneBusy,
    /// Commands count from 0.
    Scene {
        command: u16,
        problem: SceneError,
    },
}

impl From<DecodeError> for Stop {
    fn from(error: DecodeError) -> Stop {
        match error {
            DecodeError::IllegalOpcode(byte) => Stop::IllegalOpcode(byte),
            DecodeError::IllegalRegister(byte) => Stop::IllegalRegister(byte),
            DecodeError::IllegalThird(word) => Stop::IllegalThird(word),
        }
    }
}

/// What the machine was doing when it stopped.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Report {
    pub reason: Stop,
    /// The registers before the instruction. An instruction that stops the machine changes nothing.
    pub cpu: Cpu,
    /// The bytes at `cpu.pc`, or `None` if they are not in ROM or work RAM.
    pub instruction: Option<[u8; LONGEST]>,
}

impl fmt::Display for Stop {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match *self {
            Stop::Break => write!(f, "`brk` was reached"),
            Stop::IllegalOpcode(byte) => write!(f, "${byte:02X} is not an opcode"),
            Stop::IllegalRegister(byte) => write!(f, "${byte:02X} names a register that does not exist"),
            Stop::IllegalThird(word) => write!(f, "${word:04X} names a register that does not exist"),
            Stop::ShiftTooLarge(count) => write!(f, "a shift by {count} bits is more than the register holds"),
            Stop::DivideByZero => write!(f, "divided by 0"),
            Stop::QuotientTooLarge => write!(f, "the result of dividing -2147483648 by -1 does not fit"),
            Stop::NotAnAddress { address, .. } if address < 0 => write!(f, "the address is below $000000"),
            Stop::NotAnAddress { address, last } => write!(f, "the address ${address:06X} is past ${last:06X}"),
            Stop::OddAddress(address) => {
                write!(f, "${address:06X} is odd, but words, pairs and code are at even addresses")
            }
            Stop::RanOutsideCode(address) => write!(f, "tried to run code at ${address:06X}, which cannot hold code"),
            Stop::StackRecord(address) => {
                write!(f, "the stack's record at ${address:06X} is not at an even address in ROM or work RAM")
            }
            Stop::BadStack { now, low, high } => {
                write!(
                    f,
                    "a stack from ${low:06X} to ${high:06X} with SP at ${now:06X} is out of order, odd or not in work RAM"
                )
            }
            Stop::StackFull => write!(f, "the stack reached the game's variables"),
            Stop::StackEmpty => write!(f, "popped more than was pushed"),
            Stop::SavedFlags(word) => write!(f, "`reti` popped ${word:04X}, which are not flags an interrupt pushed"),
            Stop::WaitForever => write!(f, "`wait` with no interrupt able to happen; check `ei` and INT_ENABLE"),
            Stop::NoHandler(name) => write!(f, "the {name} interrupt is on but the cartridge has no handler for it"),
            Stop::NotANumber(bits) => write!(f, "${bits:08X} is not a floating-point number"),
            Stop::FloatTooLarge => write!(f, "the result is too large for a floating-point number"),
            Stop::RootOfNegative => write!(f, "a number below 0 has no square root"),
            Stop::NotAnInteger => write!(f, "the number is too large to become a 32-bit whole number"),
            Stop::WriteToRom(address) => write!(f, "wrote to ROM at ${address:06X}"),
            Stop::Unmapped(address) => write!(f, "there is nothing at ${address:06X}"),
            Stop::ByteOfRegister(address) => {
                write!(f, "used one byte of the register ${address:06X}; use `ldw` or `stw`")
            }
            Stop::ReadOnly(address) => write!(f, "wrote to the read-only register ${address:06X}"),
            Stop::WriteOnly(address) => write!(f, "read the write-only register ${address:06X}"),
            Stop::BadValue { address, value } => write!(f, "{value} is not a value for the register ${address:06X}"),
            Stop::HalfOf(name) => write!(f, "wrote half of `{name}`; use `stp`, which writes both halves at once"),
            Stop::Copy(error) => write!(f, "bad copy: {error}"),
            Stop::Video(error) => write!(f, "cannot draw {error}"),
            Stop::Sound(error) => write!(f, "cannot play {error}"),
            Stop::Link(error) => write!(f, "cannot use the link port: {error}"),
            Stop::Device { port, error } => write!(f, "cannot use port {port}: {error}"),
            Stop::SceneBusy => write!(f, "wrote to SCENE while the 3D unit works; wait until SCENE_BUSY is 0"),
            Stop::Scene { command, problem } => write!(f, "3D command {command}: {problem}"),
        }
    }
}

impl fmt::Display for CopyError {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match *self {
            CopyError::Record(address) => {
                write!(f, "the record at ${address:06X} is not at an even address in ROM or work RAM")
            }
            CopyError::Mode(mode) => write!(f, "{mode} is not a mode"),
            CopyError::NoRows => write!(f, "it has 0 rows; a plain copy has 1"),
            CopyError::RowsOverlap => {
                write!(f, "its rows overlap: the stride to write is less than the bytes in a row")
            }
            CopyError::OddColors => write!(f, "colors are 2 bytes, so addresses, counts and strides must be even"),
            CopyError::Range { action, first, last } => {
                write!(
                    f,
                    "it would {action} ${first:06X} to ${last:06X}, which is not all in one memory it can {action}"
                )
            }
        }
    }
}

impl fmt::Display for VideoError {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match *self {
            VideoError::Range { layer, what, address, size } => {
                write!(f, "layer {layer}: its {what} at ${address:06X} (${size:X} bytes) are not all in video RAM")
            }
            VideoError::Odd { layer, address } => {
                write!(f, "layer {layer}: its pixels are 2 bytes, but start at the odd address ${address:06X}")
            }
            VideoError::Size { layer, width, height } => write!(f, "layer {layer}: its size is {width}x{height}"),
            VideoError::MapSize { layer, width, height } => {
                write!(f, "layer {layer}: its map is {width}x{height} tiles, but each side must be 64 or 128")
            }
            VideoError::Tile { layer, tile } => write!(f, "layer {layer}: tile {tile} is past the end of video RAM"),
            VideoError::Entry { layer, entry } => {
                write!(f, "layer {layer}: the tile entry ${entry:08X} has bits that must be 0")
            }
            VideoError::LineTable { layer, address } => {
                write!(f, "layer {layer}: its line table has no record at ${address:06X}, or that address is odd")
            }
            VideoError::Sprite { number, problem } => write!(f, "sprite {number}: {problem}"),
        }
    }
}

impl fmt::Display for SpriteError {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match *self {
            SpriteError::Mode(mode) => write!(f, "{mode} is not a mode for a sprite"),
            SpriteError::Palette(palette) => write!(f, "its palette field ${palette:04X} has bits that must be 0"),
            SpriteError::Alpha(alpha) => write!(f, "its alpha is {alpha}, but the most is 256"),
            SpriteError::Size { width, height } => {
                write!(f, "its size is {width}x{height}, but each side must be 1 to 256")
            }
            SpriteError::Odd(address) => {
                write!(f, "its pixels are 2 bytes, but start at the odd address ${address:06X}")
            }
            SpriteError::Range { address, size } => {
                write!(f, "its pixels at ${address:06X} (${size:X} bytes) are not all in video RAM")
            }
        }
    }
}

impl fmt::Display for SoundError {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match *self {
            SoundError::Instrument { channel, address } => write!(
                f,
                "synth channel {channel}: its instrument at ${address:06X} is not all in ROM or work RAM, or that address is odd"
            ),
            SoundError::Field { channel, operator: 0, field, value, most } => {
                write!(f, "synth channel {channel}: its instrument's {field} is {value}, but the most is {most}")
            }
            SoundError::Field { channel, operator, field, value, most } => {
                write!(f, "synth channel {channel}: {field} of operator {operator} is {value}, but the most is {most}")
            }
            SoundError::Wave { channel, address } => {
                write!(f, "synth channel {channel}: its custom wave at ${address:06X} is not all in ROM or work RAM")
            }
            SoundError::Range { channel, address, size } => write!(
                f,
                "sample channel {channel}: its samples at ${address:06X} (${size:X} bytes) are not all in ROM or work RAM"
            ),
            SoundError::Odd { channel, address } => {
                write!(
                    f,
                    "sample channel {channel}: its samples are 2 bytes, but start at the odd address ${address:06X}"
                )
            }
            SoundError::Loop { channel, point, length } => {
                write!(f, "sample channel {channel}: it loops to sample {point}, but has only {length}")
            }
        }
    }
}

impl fmt::Display for SceneError {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match *self {
            SceneError::Range { what, address, size } => {
                write!(
                    f,
                    "its {what} at ${address:06X} (${size:X} bytes) is not all in ROM or work RAM, or its address is odd"
                )
            }
            SceneError::Command(code) => write!(f, "{code} is not a command"),
            SceneError::Field { what, field, value } => write!(f, "{field} of its {what} cannot be {value}"),
            SceneError::Number { what, field, bits } => match float::check(bits) {
                Ok(bits) => write!(f, "{field} of its {what} cannot be {}", float::text(bits)),
                Err(_) => write!(f, "{field} of its {what} is ${bits:08X}, which is not a floating-point number"),
            },
            SceneError::Dark => write!(f, "a sun needs a direction, but its X, Y and Z are 0 or too large"),
            SceneError::Missing(what) => write!(f, "a mesh needs a {what} earlier in the list"),
            SceneError::Parent { part: 0, parent } => {
                write!(f, "PARENT of part 0 is {parent}, but it stands in the world, so it must be 0")
            }
            SceneError::Parent { part, parent } => {
                write!(f, "PARENT of part {part} is {parent}, but it must be a part before it")
            }
            SceneError::Pixels { what, address, size } => {
                write!(
                    f,
                    "its {what} at ${address:06X} (${size:X} bytes) is not all in video RAM, or its address is odd"
                )
            }
            SceneError::Past { what, value, count } => write!(f, "its mesh uses {what} {value}, but has only {count}"),
            SceneError::TooLarge => write!(f, "a corner is too far away for a floating-point number"),
            SceneError::TooLong => write!(f, "the list takes more than 8 frames"),
        }
    }
}

impl fmt::Display for Report {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        writeln!(f, "stopped: {}", self.reason)?;
        write!(f, "at ${:06X}", self.cpu.pc)?;
        if let Some(Ok(text)) = self.instruction.map(isa::disassemble) {
            write!(f, ": {text}")?;
        }
        write!(f, "\n{}", self.cpu)
    }
}
