//! Why the machine stopped. Anything the specification does not define ends here.

use crate::isa::{self, DecodeError, LONGEST};
use crate::machine::Cpu;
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
    /// An address does not fit in 24 bits.
    AddressTooLarge(i64),
    /// A word, a pair or an instruction at an odd address.
    OddAddress(u32),
    /// Code can only be in ROM and work RAM.
    RanOutsideCode(u32),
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
            Stop::AddressTooLarge(address) if address < 0 => write!(f, "the address is below $000000"),
            Stop::AddressTooLarge(address) => write!(f, "the address ${address:06X} is past $FFFFFF"),
            Stop::OddAddress(address) => {
                write!(f, "${address:06X} is odd, but words, pairs and code are at even addresses")
            }
            Stop::RanOutsideCode(address) => write!(f, "tried to run code at ${address:06X}, which cannot hold code"),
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
