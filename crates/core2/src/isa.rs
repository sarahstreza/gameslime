//! The instruction table: the one place that says which opcodes exist, how
//! they are encoded and what they cost. The CPU, the disassembler, the tables
//! in `docs/2/ISA.md` and the tests all read it.

use crate::float;
use alloc::format;
use alloc::string::String;

/// What half of the register byte holds.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Half {
    /// Must be 0.
    Zero,
    /// A 16-bit register, 0-15. The letter is its placeholder in the syntax.
    R(char),
    /// A 32-bit pair, 0-7.
    P(char),
    /// A shift count, 0-15.
    Count,
}

/// The words after the opcode and the register byte.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Tail {
    None,
    /// A 16-bit number.
    Word,
    /// A signed 16-bit offset from an address in a pair.
    Offset,
    /// A shift count for a pair, 0-31.
    Count,
    /// A 32-bit number, low word first.
    Long,
    /// A 24-bit address in two words, low word first.
    Address,
    /// A floating-point number in two words, low word first.
    Float,
    /// A third register, in the lowest 4 bits. The other bits must be 0.
    Reg(Half),
}

/// How an instruction is written and encoded.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Form {
    /// The operands as written, with placeholders such as `rD` and `addr`.
    pub syntax: &'static str,
    /// The register byte, high half first.
    pub regs: (Half, Half),
    pub tail: Tail,
}

const fn form(syntax: &'static str, hi: Half, lo: Half, tail: Tail) -> Form {
    Form { syntax, regs: (hi, lo), tail }
}

use Half::{Count, P, R, Zero};
const NONE: Form = form("", Zero, Zero, Tail::None);
const RD_RS: Form = form("rD, rS", R('D'), R('S'), Tail::None);
const RD_NN: Form = form("rD, #nn", R('D'), Zero, Tail::Word);
const RD_ADDR: Form = form("rD, [addr]", R('D'), Zero, Tail::Address);
const RD_PTR: Form = form("rD, [pP]", R('D'), P('P'), Tail::None);
const RD_PTR_N: Form = form("rD, [pP+n]", R('D'), P('P'), Tail::Offset);
const ADDR_RS: Form = form("[addr], rS", Zero, R('S'), Tail::Address);
const PTR_RS: Form = form("[pP], rS", P('P'), R('S'), Tail::None);
const PTR_N_RS: Form = form("[pP+n], rS", P('P'), R('S'), Tail::Offset);
const RS: Form = form("rS", Zero, R('S'), Tail::None);
const RD: Form = form("rD", R('D'), Zero, Tail::None);
const RD_COUNT: Form = form("rD, #n", R('D'), Count, Tail::None);
const PD_PS: Form = form("pD, pS", P('D'), P('S'), Tail::None);
const PD_LONG: Form = form("pD, #nnnn", P('D'), Zero, Tail::Long);
const PD_ADDR: Form = form("pD, [addr]", P('D'), Zero, Tail::Address);
const PD_PTR: Form = form("pD, [pP]", P('D'), P('P'), Tail::None);
const PD_PTR_N: Form = form("pD, [pP+n]", P('D'), P('P'), Tail::Offset);
const ADDR_PS: Form = form("[addr], pS", Zero, P('S'), Tail::Address);
const PTR_PS: Form = form("[pP], pS", P('P'), P('S'), Tail::None);
const PTR_N_PS: Form = form("[pP+n], pS", P('P'), P('S'), Tail::Offset);
const PS: Form = form("pS", Zero, P('S'), Tail::None);
const PD: Form = form("pD", P('D'), Zero, Tail::None);
const PD_RS: Form = form("pD, rS", P('D'), R('S'), Tail::None);
const PD_COUNT: Form = form("pD, #n", P('D'), Zero, Tail::Count);
const PD_FLOAT: Form = form("pD, #x", P('D'), Zero, Tail::Float);
const PD_RA_RB: Form = form("pD, rA, rB", P('D'), R('A'), Tail::Reg(R('B')));
const RD_RA_RB: Form = form("rD, rA, rB", R('D'), R('A'), Tail::Reg(R('B')));
const PD_PA_RB: Form = form("pD, pA, rB", P('D'), P('A'), Tail::Reg(R('B')));
const RD_PA_RB: Form = form("rD, pA, rB", R('D'), P('A'), Tail::Reg(R('B')));
const RD_PA_PB: Form = form("rD, pA, pB", R('D'), P('A'), Tail::Reg(P('B')));
const ADDR: Form = form("addr", Zero, Zero, Tail::Address);
const PP: Form = form("pP", Zero, P('P'), Tail::None);

/// One opcode.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Op {
    pub code: u8,
    pub name: &'static str,
    pub form: Form,
    /// Loads and stores of data, each of a byte or a word.
    pub accesses: u8,
    /// Cycles on top of one per word of the instruction and one per access.
    pub extra_cycles: u8,
    /// Which flags change, for the reference. Empty if none do.
    pub flags: &'static str,
    pub effect: &'static str,
    /// The encoded example shown in the reference.
    pub example: &'static [u8],
}

/// Bytes in the longest instruction.
pub const LONGEST: usize = 6;

impl Op {
    /// Length in bytes.
    pub const fn size(&self) -> u8 {
        match self.form.tail {
            Tail::None => 2,
            Tail::Word | Tail::Offset | Tail::Count | Tail::Reg(_) => 4,
            Tail::Long | Tail::Address | Tail::Float => 6,
        }
    }

    /// Cost in cycles.
    pub const fn cycles(&self) -> u8 {
        self.size() / 2 + self.accesses + self.extra_cycles
    }
}

/// A group of opcodes in the reference.
pub struct Section {
    pub title: &'static str,
    pub note: &'static str,
    pub ops: &'static [Op],
}

#[allow(clippy::too_many_arguments)]
const fn op(
    code: u8,
    name: &'static str,
    form: Form,
    accesses: u8,
    extra_cycles: u8,
    flags: &'static str,
    effect: &'static str,
    example: &'static [u8],
) -> Op {
    Op { code, name, form, accesses, extra_cycles, flags, effect, example }
}

/// Every opcode in order.
pub fn ops() -> impl Iterator<Item = &'static Op> {
    SECTIONS.iter().flat_map(|section| section.ops)
}

/// What the decoder needs to know about an opcode, worked out in advance.
#[derive(Clone, Copy)]
struct Entry {
    op: &'static Op,
    size: u8,
    cycles: u8,
    /// Each half of the register byte must be below its limit.
    hi_limit: u8,
    lo_limit: u8,
}

/// The entry for each byte, or `None` if it is illegal.
static BY_CODE: [Option<Entry>; 256] = {
    let mut table: [Option<Entry>; 256] = [None; 256];
    let mut s = 0;
    while s < SECTIONS.len() {
        let mut i = 0;
        while i < SECTIONS[s].ops.len() {
            let op = &SECTIONS[s].ops[i];
            assert!(table[op.code as usize].is_none(), "two instructions share an opcode");
            let (hi, lo) = op.form.regs;
            table[op.code as usize] =
                Some(Entry { op, size: op.size(), cycles: op.cycles(), hi_limit: hi.limit(), lo_limit: lo.limit() });
            i += 1;
        }
        s += 1;
    }
    table
};

pub fn lookup(code: u8) -> Option<&'static Op> {
    BY_CODE[code as usize].as_ref().map(|entry| entry.op)
}

/// An instruction ready to run.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Decoded {
    pub op: &'static Op,
    pub args: Args,
    pub size: u8,
    pub cycles: u8,
}

/// Operand values taken from an instruction's bytes.
#[derive(Clone, Copy, PartialEq, Eq, Debug, Default)]
pub struct Args {
    /// High and low halves of the register byte.
    pub hi: u8,
    pub lo: u8,
    /// The number, address or third register in the tail. An offset has its sign extended.
    pub n: u32,
}

/// Why bytes could not be decoded.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum DecodeError {
    IllegalOpcode(u8),
    /// The register byte names a register that does not exist, or is not 0 where it must be.
    IllegalRegister(u8),
    /// The word with the third register does the same.
    IllegalThird(u16),
}

impl Half {
    /// One more than the largest value allowed.
    const fn limit(self) -> u8 {
        match self {
            Zero => 1,
            R(_) | Count => 16,
            P(_) => 8,
        }
    }
}

/// Decode the instruction at the start of `bytes`. Bytes past its end are ignored.
#[inline(always)]
pub fn decode(bytes: [u8; LONGEST]) -> Result<Decoded, DecodeError> {
    let Some(entry) = &BY_CODE[bytes[0] as usize] else {
        return Err(DecodeError::IllegalOpcode(bytes[0]));
    };
    let (hi, lo) = (bytes[1] >> 4, bytes[1] & 15);
    if hi >= entry.hi_limit || lo >= entry.lo_limit {
        return Err(DecodeError::IllegalRegister(bytes[1]));
    }
    let word = u16::from_le_bytes([bytes[2], bytes[3]]);
    let n = match entry.op.form.tail {
        Tail::None => 0,
        Tail::Word | Tail::Count => word as u32,
        Tail::Offset => word as i16 as u32,
        Tail::Long | Tail::Address | Tail::Float => u32::from_le_bytes([bytes[2], bytes[3], bytes[4], bytes[5]]),
        Tail::Reg(half) => {
            if word >= half.limit() as u16 {
                return Err(DecodeError::IllegalThird(word));
            }
            word as u32
        }
    };
    Ok(Decoded { op: entry.op, args: Args { hi, lo, n }, size: entry.size, cycles: entry.cycles })
}

/// The instruction at the start of `bytes` as assembly source.
pub fn disassemble(bytes: [u8; LONGEST]) -> Result<String, DecodeError> {
    let Decoded { op, args: Args { hi, lo, n }, .. } = decode(bytes)?;
    let mut text = String::from(op.form.syntax);
    match op.form.tail {
        Tail::None => {}
        Tail::Word => text = text.replace("nn", &format!("${n:04X}")),
        Tail::Offset => text = text.replace("+n", &format!("{:+}", n as i32)),
        Tail::Count => text = text.replace("#n", &format!("#{n}")),
        Tail::Long => text = text.replace("nnnn", &format!("${n:08X}")),
        Tail::Address => text = text.replace("addr", &format!("${n:06X}")),
        Tail::Float => text = text.replace("#x", &format!("#{}", float::text(n))),
        Tail::Reg(_) => {}
    }
    let third = if let Tail::Reg(half) = op.form.tail { (half, n as u8) } else { (Zero, 0) };
    for (half, value) in [(op.form.regs.0, hi), (op.form.regs.1, lo), third] {
        match half {
            Zero => {}
            R(letter) => text = text.replace(&format!("r{letter}"), &format!("r{value}")),
            P(letter) => text = text.replace(&format!("p{letter}"), &format!("p{value}")),
            Count => text = text.replace("#n", &format!("#{value}")),
        }
    }
    Ok(if text.is_empty() { op.name.into() } else { format!("{} {text}", op.name) })
}

/// The whole instruction set, grouped as in the reference.
#[rustfmt::skip]
pub static SECTIONS: &[Section] = &[
    Section {
        title: "System",
        note: "",
        ops: &[
            op(0x01, "nop", NONE, 0, 0, "", "Do nothing", &[0x01, 0x00]),
            op(0x02, "brk", NONE, 0, 0, "", "Stop the machine with a report, on purpose", &[0x02, 0x00]),
            op(0x03, "ei", NONE, 0, 0, "", "Allow interrupts", &[0x03, 0x00]),
            op(0x04, "di", NONE, 0, 0, "", "Hold off interrupts", &[0x04, 0x00]),
            op(0x05, "wait", NONE, 0, 0, "", "Sleep until the next enabled interrupt has been handled", &[0x05, 0x00]),
            op(0x06, "vsync", NONE, 0, 0, "", "Sleep until the next start of vertical blank", &[0x06, 0x00]),
        ],
    },
    Section {
        title: "16-bit moves",
        note: "",
        ops: &[
            op(0x10, "mov", RD_RS, 0, 0, "", "rD = rS", &[0x10, 0x29]),
            op(0x11, "mov", RD_NN, 0, 0, "", "rD = nn", &[0x11, 0x20, 0x34, 0x12]),
            op(0x12, "ldw", RD_ADDR, 1, 0, "", "Load a word from addr", &[0x12, 0x20, 0x34, 0x12, 0x80, 0x00]),
            op(0x13, "ldw", RD_PTR, 1, 0, "", "Load a word from the address in pP", &[0x13, 0x23]),
            op(0x14, "ldw", RD_PTR_N, 1, 0, "", "Load a word from pP + n", &[0x14, 0x23, 0x06, 0x00]),
            op(0x15, "stw", ADDR_RS, 1, 0, "", "Store rS at addr", &[0x15, 0x02, 0x34, 0x12, 0x80, 0x00]),
            op(0x16, "stw", PTR_RS, 1, 0, "", "Store rS at the address in pP", &[0x16, 0x32]),
            op(0x17, "stw", PTR_N_RS, 1, 0, "", "Store rS at pP + n", &[0x17, 0x32, 0x06, 0x00]),
            op(0x18, "push", RS, 1, 0, "", "Push rS", &[0x18, 0x02]),
            op(0x19, "pop", RD, 1, 0, "", "Pop into rD", &[0x19, 0x20]),
            op(0x1A, "ext", PD_RS, 0, 0, "", "pD = rS, widened as an unsigned number", &[0x1A, 0x15]),
            op(0x1B, "exts", PD_RS, 0, 0, "", "pD = rS, widened as a signed number", &[0x1B, 0x15]),
        ],
    },
    Section {
        title: "Byte loads and stores",
        note: "",
        ops: &[
            op(0x20, "ldb", RD_ADDR, 1, 0, "", "Load a byte from addr; the high byte of rD becomes 0", &[0x20, 0x20, 0x34, 0x12, 0x80, 0x00]),
            op(0x21, "ldb", RD_PTR, 1, 0, "", "Load a byte from the address in pP, the same way", &[0x21, 0x23]),
            op(0x22, "ldb", RD_PTR_N, 1, 0, "", "Load a byte from pP + n, the same way", &[0x22, 0x23, 0x05, 0x00]),
            op(0x23, "ldbs", RD_ADDR, 1, 0, "", "Load a signed byte from addr; the high byte of rD copies its sign", &[0x23, 0x20, 0x34, 0x12, 0x80, 0x00]),
            op(0x24, "ldbs", RD_PTR, 1, 0, "", "Load a signed byte from the address in pP, the same way", &[0x24, 0x23]),
            op(0x25, "ldbs", RD_PTR_N, 1, 0, "", "Load a signed byte from pP + n, the same way", &[0x25, 0x23, 0x05, 0x00]),
            op(0x26, "stb", ADDR_RS, 1, 0, "", "Store the low byte of rS at addr", &[0x26, 0x02, 0x34, 0x12, 0x80, 0x00]),
            op(0x27, "stb", PTR_RS, 1, 0, "", "Store the low byte of rS at the address in pP", &[0x27, 0x32]),
            op(0x28, "stb", PTR_N_RS, 1, 0, "", "Store the low byte of rS at pP + n", &[0x28, 0x32, 0x05, 0x00]),
        ],
    },
    Section {
        title: "32-bit moves",
        note: "",
        ops: &[
            op(0x30, "movp", PD_PS, 0, 0, "", "pD = pS", &[0x30, 0x21]),
            op(0x31, "movp", PD_LONG, 0, 0, "", "pD = nnnn", &[0x31, 0x20, 0x78, 0x56, 0x34, 0x12]),
            op(0x32, "ldp", PD_ADDR, 2, 0, "", "Load two words from addr", &[0x32, 0x20, 0x34, 0x12, 0x80, 0x00]),
            op(0x33, "ldp", PD_PTR, 2, 0, "", "Load two words from the address in pP", &[0x33, 0x23]),
            op(0x34, "ldp", PD_PTR_N, 2, 0, "", "Load two words from pP + n", &[0x34, 0x23, 0x06, 0x00]),
            op(0x35, "stp", ADDR_PS, 2, 0, "", "Store pS at addr", &[0x35, 0x02, 0x34, 0x12, 0x80, 0x00]),
            op(0x36, "stp", PTR_PS, 2, 0, "", "Store pS at the address in pP", &[0x36, 0x32]),
            op(0x37, "stp", PTR_N_PS, 2, 0, "", "Store pS at pP + n", &[0x37, 0x32, 0x06, 0x00]),
            op(0x38, "pushp", PS, 2, 0, "", "Push pS", &[0x38, 0x02]),
            op(0x39, "popp", PD, 2, 0, "", "Pop into pD", &[0x39, 0x20]),
        ],
    },
    Section {
        title: "16-bit arithmetic and logic",
        note: "The second operand is a register or a number.",
        ops: &[
            op(0x40, "add", RD_RS, 0, 0, "ZCNV", "rD = rD + rS", &[0x40, 0x25]),
            op(0x41, "adc", RD_RS, 0, 0, "ZCNV", "rD = rD + rS + C", &[0x41, 0x25]),
            op(0x42, "sub", RD_RS, 0, 0, "ZCNV", "rD = rD − rS", &[0x42, 0x25]),
            op(0x43, "sbc", RD_RS, 0, 0, "ZCNV", "rD = rD − rS − C", &[0x43, 0x25]),
            op(0x44, "cmp", RD_RS, 0, 0, "ZCNV", "Set flags for rD − rS; rD is unchanged", &[0x44, 0x25]),
            op(0x45, "and", RD_RS, 0, 0, "ZN, CV=0", "rD = rD & rS", &[0x45, 0x25]),
            op(0x46, "or", RD_RS, 0, 0, "ZN, CV=0", "rD = rD | rS", &[0x46, 0x25]),
            op(0x47, "xor", RD_RS, 0, 0, "ZN, CV=0", "rD = rD ^ rS", &[0x47, 0x25]),
            op(0x48, "test", RD_RS, 0, 0, "ZN, CV=0", "Set flags for rD & rS; rD is unchanged", &[0x48, 0x25]),
            op(0x50, "add", RD_NN, 0, 0, "ZCNV", "rD = rD + nn", &[0x50, 0x20, 0x34, 0x12]),
            op(0x51, "adc", RD_NN, 0, 0, "ZCNV", "rD = rD + nn + C", &[0x51, 0x20, 0x34, 0x12]),
            op(0x52, "sub", RD_NN, 0, 0, "ZCNV", "rD = rD − nn", &[0x52, 0x20, 0x34, 0x12]),
            op(0x53, "sbc", RD_NN, 0, 0, "ZCNV", "rD = rD − nn − C", &[0x53, 0x20, 0x34, 0x12]),
            op(0x54, "cmp", RD_NN, 0, 0, "ZCNV", "Set flags for rD − nn; rD is unchanged", &[0x54, 0x20, 0x34, 0x12]),
            op(0x55, "and", RD_NN, 0, 0, "ZN, CV=0", "rD = rD & nn", &[0x55, 0x20, 0x34, 0x12]),
            op(0x56, "or", RD_NN, 0, 0, "ZN, CV=0", "rD = rD | nn", &[0x56, 0x20, 0x34, 0x12]),
            op(0x57, "xor", RD_NN, 0, 0, "ZN, CV=0", "rD = rD ^ nn", &[0x57, 0x20, 0x34, 0x12]),
            op(0x58, "test", RD_NN, 0, 0, "ZN, CV=0", "Set flags for rD & nn; rD is unchanged", &[0x58, 0x20, 0x34, 0x12]),
        ],
    },
    Section {
        title: "16-bit shifts and single-register operations",
        note: "The shift count is 0–15. A larger count in rS stops the machine. A count written as a number is part of the register byte.",
        ops: &[
            op(0x60, "shl", RD_RS, 0, 0, "ZCN, V=0", "Shift rD left by rS bits, filling with 0", &[0x60, 0x25]),
            op(0x61, "shr", RD_RS, 0, 0, "ZCN, V=0", "Shift rD right by rS bits, filling with 0", &[0x61, 0x25]),
            op(0x62, "sar", RD_RS, 0, 0, "ZCN, V=0", "Shift rD right by rS bits, copying the sign bit", &[0x62, 0x25]),
            op(0x63, "rol", RD_RS, 0, 0, "ZCN, V=0", "Rotate rD left by rS bits", &[0x63, 0x25]),
            op(0x64, "ror", RD_RS, 0, 0, "ZCN, V=0", "Rotate rD right by rS bits", &[0x64, 0x25]),
            op(0x68, "not", RD, 0, 0, "ZN, CV=0", "Flip every bit of rD", &[0x68, 0x20]),
            op(0x69, "neg", RD, 0, 0, "ZCNV", "rD = 0 − rD, with flags as for sub", &[0x69, 0x20]),
            op(0x70, "shl", RD_COUNT, 0, 0, "ZCN, V=0", "Shift rD left by n bits, filling with 0", &[0x70, 0x23]),
            op(0x71, "shr", RD_COUNT, 0, 0, "ZCN, V=0", "Shift rD right by n bits, filling with 0", &[0x71, 0x23]),
            op(0x72, "sar", RD_COUNT, 0, 0, "ZCN, V=0", "Shift rD right by n bits, copying the sign bit", &[0x72, 0x23]),
            op(0x73, "rol", RD_COUNT, 0, 0, "ZCN, V=0", "Rotate rD left by n bits", &[0x73, 0x23]),
            op(0x74, "ror", RD_COUNT, 0, 0, "ZCN, V=0", "Rotate rD right by n bits", &[0x74, 0x23]),
        ],
    },
    Section {
        title: "32-bit arithmetic and shifts",
        note: "Flags describe the 32-bit result. The shift count is 0–31. A larger count stops the machine.",
        ops: &[
            op(0x80, "addp", PD_PS, 0, 0, "ZCNV", "pD = pD + pS", &[0x80, 0x13]),
            op(0x81, "subp", PD_PS, 0, 0, "ZCNV", "pD = pD − pS", &[0x81, 0x13]),
            op(0x82, "cmpp", PD_PS, 0, 0, "ZCNV", "Set flags for pD − pS; pD is unchanged", &[0x82, 0x13]),
            op(0x83, "shlp", PD_RS, 0, 0, "ZCN, V=0", "Shift pD left by rS bits, filling with 0", &[0x83, 0x15]),
            op(0x84, "shrp", PD_RS, 0, 0, "ZCN, V=0", "Shift pD right by rS bits, filling with 0", &[0x84, 0x15]),
            op(0x85, "sarp", PD_RS, 0, 0, "ZCN, V=0", "Shift pD right by rS bits, copying the sign bit", &[0x85, 0x15]),
            op(0x86, "negp", PD, 0, 0, "ZCNV", "pD = 0 − pD, with flags as for subp", &[0x86, 0x10]),
            op(0x88, "addp", PD_LONG, 0, 0, "ZCNV", "pD = pD + nnnn", &[0x88, 0x10, 0x78, 0x56, 0x34, 0x12]),
            op(0x89, "subp", PD_LONG, 0, 0, "ZCNV", "pD = pD − nnnn", &[0x89, 0x10, 0x78, 0x56, 0x34, 0x12]),
            op(0x8A, "cmpp", PD_LONG, 0, 0, "ZCNV", "Set flags for pD − nnnn; pD is unchanged", &[0x8A, 0x10, 0x78, 0x56, 0x34, 0x12]),
            op(0x8B, "shlp", PD_COUNT, 0, 0, "ZCN, V=0", "Shift pD left by n bits, filling with 0", &[0x8B, 0x10, 0x03, 0x00]),
            op(0x8C, "shrp", PD_COUNT, 0, 0, "ZCN, V=0", "Shift pD right by n bits, filling with 0", &[0x8C, 0x10, 0x03, 0x00]),
            op(0x8D, "sarp", PD_COUNT, 0, 0, "ZCN, V=0", "Shift pD right by n bits, copying the sign bit", &[0x8D, 0x10, 0x03, 0x00]),
        ],
    },
    Section {
        title: "Multiply and divide",
        note: "",
        ops: &[
            op(0x90, "mul", PD_RA_RB, 0, 2, "ZCN, V=0", "pD = rA × rB, unsigned", &[0x90, 0x02, 0x03, 0x00]),
            op(0x91, "muls", PD_RA_RB, 0, 2, "ZCN, V=0", "pD = rA × rB, signed", &[0x91, 0x02, 0x03, 0x00]),
            op(0x92, "mulq", RD_RA_RB, 0, 2, "ZCN, V=0", "rD = (rA × rB) >> 8, signed: multiply 8.8 fixed-point numbers", &[0x92, 0x02, 0x03, 0x00]),
            op(0x93, "div", PD_PA_RB, 0, 12, "ZN, CV=0", "pD = pA ÷ rB, unsigned", &[0x93, 0x01, 0x05, 0x00]),
            op(0x94, "divs", PD_PA_RB, 0, 12, "ZN, CV=0", "pD = pA ÷ rB, signed", &[0x94, 0x01, 0x05, 0x00]),
            op(0x95, "mod", RD_PA_RB, 0, 12, "ZN, CV=0", "rD = remainder of pA ÷ rB, unsigned", &[0x95, 0x01, 0x05, 0x00]),
            op(0x96, "mods", RD_PA_RB, 0, 12, "ZN, CV=0", "rD = remainder of pA ÷ rB, signed", &[0x96, 0x01, 0x05, 0x00]),
        ],
    },
    Section {
        title: "Floating point",
        note: "Each pair holds a floating-point number, unless the effect says otherwise. A result that would be infinite or not a number stops the machine.",
        ops: &[
            op(0xA0, "addf", PD_PS, 0, 3, "ZN, CV=0", "pD = pD + pS", &[0xA0, 0x13]),
            op(0xA1, "subf", PD_PS, 0, 3, "ZN, CV=0", "pD = pD − pS", &[0xA1, 0x13]),
            op(0xA2, "mulf", PD_PS, 0, 3, "ZN, CV=0", "pD = pD × pS", &[0xA2, 0x13]),
            op(0xA3, "divf", PD_PS, 0, 11, "ZN, CV=0", "pD = pD ÷ pS", &[0xA3, 0x13]),
            op(0xA4, "cmpf", PD_PS, 0, 1, "ZCN, V=0", "Set flags for comparing pD with pS; pD is unchanged", &[0xA4, 0x13]),
            op(0xA5, "negf", PD, 0, 0, "ZN, CV=0", "pD = −pD", &[0xA5, 0x10]),
            op(0xA6, "absf", PD, 0, 0, "ZN, CV=0", "pD = pD without its sign", &[0xA6, 0x10]),
            op(0xA7, "sqrt", PD_PS, 0, 11, "ZN, CV=0", "pD = the square root of pS", &[0xA7, 0x13]),
            op(0xA8, "sin", PD_RS, 0, 7, "ZN, CV=0", "pD = the sine of the angle in rS", &[0xA8, 0x15]),
            op(0xA9, "cos", PD_RS, 0, 7, "ZN, CV=0", "pD = the cosine of the angle in rS", &[0xA9, 0x15]),
            op(0xAA, "atan2", RD_PA_PB, 0, 19, "ZN, CV=0", "rD = the angle of the direction with y in pA and x in pB", &[0xAA, 0x21, 0x02, 0x00]),
            op(0xAB, "itof", PD_PS, 0, 1, "ZN, CV=0", "pD = the signed whole number in pS, as a floating-point number", &[0xAB, 0x13]),
            op(0xAC, "ftoi", PD_PS, 0, 1, "ZN, CV=0", "pD = pS as a signed whole number, rounded toward 0", &[0xAC, 0x13]),
            op(0xAD, "floor", PD_PS, 0, 1, "ZN, CV=0", "pD = pS as a signed whole number, rounded down", &[0xAD, 0x13]),
            op(0xB0, "addf", PD_FLOAT, 0, 3, "ZN, CV=0", "pD = pD + x", &[0xB0, 0x10, 0x00, 0x00, 0xC0, 0x3F]),
            op(0xB1, "subf", PD_FLOAT, 0, 3, "ZN, CV=0", "pD = pD − x", &[0xB1, 0x10, 0x00, 0x00, 0xC0, 0x3F]),
            op(0xB2, "mulf", PD_FLOAT, 0, 3, "ZN, CV=0", "pD = pD × x", &[0xB2, 0x10, 0x00, 0x00, 0xC0, 0x3F]),
            op(0xB3, "divf", PD_FLOAT, 0, 11, "ZN, CV=0", "pD = pD ÷ x", &[0xB3, 0x10, 0x00, 0x00, 0xC0, 0x3F]),
            op(0xB4, "cmpf", PD_FLOAT, 0, 1, "ZCN, V=0", "Set flags for comparing pD with x; pD is unchanged", &[0xB4, 0x10, 0x00, 0x00, 0xC0, 0x3F]),
            op(0xB5, "movf", PD_FLOAT, 0, 0, "", "pD = x", &[0xB5, 0x10, 0x00, 0x00, 0xC0, 0x3F]),
        ],
    },
    Section {
        title: "Jumps and calls",
        note: "",
        ops: &[
            op(0xC0, "jmp", ADDR, 0, 0, "", "Go to addr", &[0xC0, 0x00, 0x34, 0x12, 0x00, 0x00]),
            op(0xC1, "jmp", PP, 0, 0, "", "Go to the address in pP", &[0xC1, 0x04]),
            op(0xC2, "call", ADDR, 2, 0, "", "Push the return address, go to addr", &[0xC2, 0x00, 0x34, 0x12, 0x00, 0x00]),
            op(0xC3, "call", PP, 2, 0, "", "Push the return address, go to the address in pP", &[0xC3, 0x04]),
            op(0xC4, "ret", NONE, 2, 0, "", "Pop the return address and go there", &[0xC4, 0x00]),
            op(0xC5, "reti", NONE, 3, 0, "All restored", "Pop the flags, pop the return address and go there", &[0xC5, 0x00]),
        ],
    },
    Section {
        title: "Branches",
        note: "Each goes to `addr` if its condition holds, and otherwise continues. The cost is the same either way.",
        ops: &[
            op(0xD0, "jeq", ADDR, 0, 0, "", "Go if equal, or result was 0 (Z=1)", &[0xD0, 0x00, 0x34, 0x12, 0x00, 0x00]),
            op(0xD1, "jne", ADDR, 0, 0, "", "Go if not equal, or result was not 0 (Z=0)", &[0xD1, 0x00, 0x34, 0x12, 0x00, 0x00]),
            op(0xD2, "jltu", ADDR, 0, 0, "", "Go if less, unsigned (C=1)", &[0xD2, 0x00, 0x34, 0x12, 0x00, 0x00]),
            op(0xD3, "jleu", ADDR, 0, 0, "", "Go if less or equal, unsigned (C=1 or Z=1)", &[0xD3, 0x00, 0x34, 0x12, 0x00, 0x00]),
            op(0xD4, "jgtu", ADDR, 0, 0, "", "Go if greater, unsigned (C=0 and Z=0)", &[0xD4, 0x00, 0x34, 0x12, 0x00, 0x00]),
            op(0xD5, "jgeu", ADDR, 0, 0, "", "Go if greater or equal, unsigned (C=0)", &[0xD5, 0x00, 0x34, 0x12, 0x00, 0x00]),
            op(0xD6, "jlts", ADDR, 0, 0, "", "Go if less, signed (N≠V)", &[0xD6, 0x00, 0x34, 0x12, 0x00, 0x00]),
            op(0xD7, "jles", ADDR, 0, 0, "", "Go if less or equal, signed (Z=1 or N≠V)", &[0xD7, 0x00, 0x34, 0x12, 0x00, 0x00]),
            op(0xD8, "jgts", ADDR, 0, 0, "", "Go if greater, signed (Z=0 and N=V)", &[0xD8, 0x00, 0x34, 0x12, 0x00, 0x00]),
            op(0xD9, "jges", ADDR, 0, 0, "", "Go if greater or equal, signed (N=V)", &[0xD9, 0x00, 0x34, 0x12, 0x00, 0x00]),
        ],
    },
];
