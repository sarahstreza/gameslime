//! Why the machine stopped. Anything the specification does not define ends here.

use crate::copier::CopyError;
use crate::isa;
use crate::machine::Cpu;
use crate::sound::SoundError;
use crate::video::VideoError;
use core::fmt;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Stop {
    // CPU
    Break,
    IllegalOpcode(u8),
    IllegalRegister(u8),
    ShiftTooLarge(u16),
    DivideByZero,
    QuotientTooLarge,
    /// An address calculation passed $FFFF.
    AddressTooLarge,
    /// The program counter reached $F000 or above.
    RanOutsideCode(u16),
    FarCall {
        bank: u8,
        address: u16,
    },
    StackFull,
    StackEmpty,
    SavedFlags(u8),
    WaitForever,
    NoHandler(&'static str),
    // Memory and registers
    WriteToRom(u16),
    Unmapped(u16),
    ReadOnly(u16),
    WriteOnly(u16),
    BadValue {
        address: u16,
        value: u8,
    },
    /// A register that must be written with one `stw`.
    NeedsWord(u16),
    Copy(CopyError),
    /// Something on a line cannot be drawn. No instruction is at fault.
    Video(VideoError),
    /// The next sample cannot be taken, or a PCM channel cannot start.
    Sound(SoundError),
}

impl From<isa::DecodeError> for Stop {
    fn from(error: isa::DecodeError) -> Stop {
        match error {
            isa::DecodeError::IllegalOpcode(byte) => Stop::IllegalOpcode(byte),
            isa::DecodeError::IllegalRegister(byte) => Stop::IllegalRegister(byte),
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
    pub instruction: Option<[u8; 4]>,
}

impl fmt::Display for Stop {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match *self {
            Stop::Break => write!(f, "`brk` was reached"),
            Stop::IllegalOpcode(byte) => write!(f, "${byte:02X} is not an opcode"),
            Stop::IllegalRegister(byte) => write!(f, "${byte:02X} names a register that does not exist"),
            Stop::ShiftTooLarge(count) => write!(f, "a shift by {count} bits is more than the register holds"),
            Stop::DivideByZero => write!(f, "divided by 0"),
            Stop::QuotientTooLarge => write!(f, "the result of dividing -32768 by -1 does not fit"),
            Stop::AddressTooLarge => write!(f, "the address passes $FFFF"),
            Stop::RanOutsideCode(address) => write!(f, "tried to run code at ${address:04X}, which cannot hold code"),
            Stop::FarCall { bank, address } => {
                write!(f, "far call to bank {bank}, ${address:04X}, which is not in a bank of this cartridge")
            }
            Stop::StackFull => write!(f, "the stack reached the game's variables"),
            Stop::StackEmpty => write!(f, "popped more than was pushed"),
            Stop::SavedFlags(byte) => write!(f, "`reti` popped ${byte:02X}, which are not flags an interrupt pushed"),
            Stop::WaitForever => write!(f, "`wait` with no interrupt able to happen; check `ei` and INT_ENABLE"),
            Stop::NoHandler(name) => write!(f, "the {name} interrupt is on but the cartridge has no handler for it"),
            Stop::WriteToRom(address) => write!(f, "wrote to ROM at ${address:04X}"),
            Stop::Unmapped(address) => write!(f, "there is no register at ${address:04X}"),
            Stop::ReadOnly(address) => write!(f, "wrote to the read-only register ${address:04X}"),
            Stop::WriteOnly(address) => write!(f, "read the write-only register ${address:04X}"),
            Stop::BadValue { address, value } => write!(f, "{value} is not a value for the register ${address:04X}"),
            Stop::NeedsWord(address) => write!(f, "the register ${address:04X} must be written with one `stw`"),
            Stop::Copy(error) => write!(f, "bad copy: {error}"),
            Stop::Sound(error) => write!(f, "cannot play: {error}"),
            Stop::Video(error) => write!(f, "cannot draw: {error}"),
        }
    }
}

impl fmt::Display for SoundError {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match *self {
            SoundError::Wave { channel, address } => {
                write!(f, "synth {channel} needs 32 bytes from ${address:04X}, past the end of audio RAM")
            }
            SoundError::PcmRange { channel, start, length } => {
                write!(f, "PCM {channel} needs {length} bytes from ${start:04X}, past the end of audio RAM")
            }
            SoundError::PcmLoop { channel, point, length } => {
                write!(f, "PCM {channel} loops to sample {point}, but has {length}; $FFFF means no loop")
            }
            SoundError::PcmRate { channel, rate } => write!(f, "PCM {channel} has a rate of {rate}, not 1 to 48,000"),
        }
    }
}

impl fmt::Display for VideoError {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match *self {
            VideoError::LayerRange { layer, address, size } => {
                write!(f, "layer {layer} needs {size} bytes from ${address:04X}, past the end of video RAM")
            }
            VideoError::LayerSize { layer, width, height } => {
                write!(f, "layer {layer} is {width}x{height} pixels; set its WIDTH and HEIGHT")
            }
            VideoError::SpriteRange { sprite, address, size } => {
                write!(f, "sprite {sprite} needs {size} bytes from ${address:04X}, past the end of video RAM")
            }
            VideoError::SpriteAttr { sprite, attr } => {
                write!(f, "sprite {sprite} has ${attr:02X} in ATTR, where bit 7 must be 0")
            }
        }
    }
}

impl fmt::Display for CopyError {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match *self {
            CopyError::Record(address) => write!(f, "the record at ${address:04X} is not in ROM or work RAM"),
            CopyError::Source(code) => write!(f, "{code} is not a source"),
            CopyError::Dest(code) => write!(f, "{code} is not a destination"),
            CopyError::Mode(mode) => write!(f, "{mode} is not a mode"),
            CopyError::Reserved(byte) => write!(f, "byte 3 of the record is {byte}, not 0"),
            CopyError::Asset(id) => write!(f, "there is no asset {id}"),
            CopyError::SkipInFill => write!(f, "a fill cannot skip color 0"),
            CopyError::OddRow(row) => write!(f, "a 2-byte fill cannot make rows of {row} bytes"),
            CopyError::NoRows => write!(f, "a rectangle needs at least one row"),
            CopyError::RowsOverlap => {
                write!(f, "each row would write over the one before; COPY_TO_STRIDE is too small")
            }
            CopyError::Range { action, memory, first, last } => {
                write!(f, "it would {action} ${first:04X} to ${last:04X}, which is not all inside {memory}")
            }
        }
    }
}

impl fmt::Display for Report {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        writeln!(f, "stopped: {}", self.reason)?;
        write!(f, "at ${:04X}, bank {}", self.cpu.pc, self.cpu.bank)?;
        if let Some(Ok(text)) = self.instruction.map(isa::disassemble) {
            write!(f, ": {text}")?;
        }
        write!(f, "\n{}", self.cpu)
    }
}
