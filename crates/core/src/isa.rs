//! The instruction table: the one place that says which opcodes exist, how
//! they are encoded and what they cost. The CPU, the disassembler, the tables
//! in `docs/ISA.md` and the tests all read it.

use alloc::format;
use alloc::string::String;

/// What half of a register byte selects.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Half {
    /// Must be 0.
    Zero,
    /// An 8-bit register, 0-7. The letter is its placeholder in the syntax.
    R(char),
    /// A 16-bit pair, 0-3.
    W(char),
}

/// The operand bytes after the register byte.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Tail {
    None,
    /// An 8-bit number.
    Byte,
    /// A 16-bit number, low byte first.
    Word,
    /// A bank number, then an address.
    BankWord,
    /// A second register byte whose high half must be 0.
    Reg,
}

/// How an instruction is written and encoded.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Form {
    /// The operands as written, with placeholders such as `rD` and `addr`.
    pub syntax: &'static str,
    /// The register byte, high half first, if there is one.
    pub regs: Option<(Half, Half)>,
    pub tail: Tail,
}

const fn form(syntax: &'static str, regs: Option<(Half, Half)>, tail: Tail) -> Form {
    Form { syntax, regs, tail }
}

use Half::{R, W, Zero};
const NONE: Form = form("", None, Tail::None);
const RD_RS: Form = form("rD, rS", Some((R('D'), R('S'))), Tail::None);
const RD_N: Form = form("rD, #n", Some((Zero, R('D'))), Tail::Byte);
const RD_ADDR: Form = form("rD, [addr]", Some((Zero, R('D'))), Tail::Word);
const RD_PTR: Form = form("rD, [wP]", Some((R('D'), W('P'))), Tail::None);
const RD_PTR_N: Form = form("rD, [wP+n]", Some((R('D'), W('P'))), Tail::Byte);
const ADDR_RS: Form = form("[addr], rS", Some((Zero, R('S'))), Tail::Word);
const PTR_RS: Form = form("[wP], rS", Some((W('P'), R('S'))), Tail::None);
const PTR_N_RS: Form = form("[wP+n], rS", Some((W('P'), R('S'))), Tail::Byte);
const RS: Form = form("rS", Some((Zero, R('S'))), Tail::None);
const RD: Form = form("rD", Some((Zero, R('D'))), Tail::None);
const WD_WS: Form = form("wD, wS", Some((W('D'), W('S'))), Tail::None);
const WD_NN: Form = form("wD, #nn", Some((Zero, W('D'))), Tail::Word);
const WD_ADDR: Form = form("wD, [addr]", Some((Zero, W('D'))), Tail::Word);
const WD_PTR: Form = form("wD, [wP]", Some((W('D'), W('P'))), Tail::None);
const WD_PTR_N: Form = form("wD, [wP+n]", Some((W('D'), W('P'))), Tail::Byte);
const ADDR_WS: Form = form("[addr], wS", Some((Zero, W('S'))), Tail::Word);
const PTR_WS: Form = form("[wP], wS", Some((W('P'), W('S'))), Tail::None);
const PTR_N_WS: Form = form("[wP+n], wS", Some((W('P'), W('S'))), Tail::Byte);
const WS: Form = form("wS", Some((Zero, W('S'))), Tail::None);
const WD: Form = form("wD", Some((Zero, W('D'))), Tail::None);
const WD_RS: Form = form("wD, rS", Some((W('D'), R('S'))), Tail::None);
const WD_N: Form = form("wD, #n", Some((Zero, W('D'))), Tail::Byte);
const WD_RA_RB: Form = form("wD, rA, rB", Some((W('D'), R('A'))), Tail::Reg);
const WD_WA_RB: Form = form("wD, wA, rB", Some((W('D'), W('A'))), Tail::Reg);
const RD_WA_RB: Form = form("rD, wA, rB", Some((R('D'), W('A'))), Tail::Reg);
const ADDR: Form = form("addr", None, Tail::Word);
const WP: Form = form("wP", Some((Zero, W('P'))), Tail::None);
const BANK_ADDR: Form = form("addr", None, Tail::BankWord);
const RB_WP: Form = form("rB, wP", Some((R('B'), W('P'))), Tail::None);

/// One opcode.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Op {
    pub code: u8,
    pub name: &'static str,
    pub form: Form,
    /// Bytes read from or written to memory, besides the instruction itself.
    pub data_bytes: u8,
    /// Cycles on top of one per byte moved.
    pub extra_cycles: u8,
    /// Which flags change, for the reference. Empty if none do.
    pub flags: &'static str,
    pub effect: &'static str,
    /// The encoded example shown in the reference.
    pub example: &'static [u8],
}

impl Op {
    /// Length in bytes, opcode included.
    pub const fn size(&self) -> u8 {
        let tail = match self.form.tail {
            Tail::None => 0,
            Tail::Byte | Tail::Reg => 1,
            Tail::Word => 2,
            Tail::BankWord => 3,
        };
        1 + self.form.regs.is_some() as u8 + tail
    }

    /// Cost in cycles.
    pub const fn cycles(&self) -> u8 {
        self.size() + self.data_bytes + self.extra_cycles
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
    data_bytes: u8,
    extra_cycles: u8,
    flags: &'static str,
    effect: &'static str,
    example: &'static [u8],
) -> Op {
    Op { code, name, form, data_bytes, extra_cycles, flags, effect, example }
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
    has_regs: bool,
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
            let (has_regs, hi_limit, lo_limit) = match op.form.regs {
                Some((hi, lo)) => (true, hi.limit(), lo.limit()),
                None => (false, 0, 0),
            };
            table[op.code as usize] =
                Some(Entry { op, size: op.size(), cycles: op.cycles(), has_regs, hi_limit, lo_limit });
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
    /// The number, address or second register after it.
    pub n: u16,
    pub bank: u8,
}

/// Why bytes could not be decoded.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum DecodeError {
    IllegalOpcode(u8),
    /// A register byte names a register that does not exist.
    IllegalRegister(u8),
}

impl Half {
    /// One more than the largest value allowed.
    const fn limit(self) -> u8 {
        match self {
            Zero => 1,
            R(_) => 8,
            W(_) => 4,
        }
    }
}

/// Decode the instruction at the start of `bytes`. Bytes past its end are ignored.
#[inline(always)]
pub fn decode(bytes: [u8; 4]) -> Result<Decoded, DecodeError> {
    let Some(entry) = &BY_CODE[bytes[0] as usize] else {
        return Err(DecodeError::IllegalOpcode(bytes[0]));
    };
    let mut args = Args::default();
    let mut rest = [bytes[1], bytes[2], bytes[3]];
    if entry.has_regs {
        (args.hi, args.lo) = (bytes[1] >> 4, bytes[1] & 15);
        if args.hi >= entry.hi_limit || args.lo >= entry.lo_limit {
            return Err(DecodeError::IllegalRegister(bytes[1]));
        }
        rest = [bytes[2], bytes[3], 0];
    }
    match entry.op.form.tail {
        Tail::None => {}
        Tail::Byte => args.n = rest[0] as u16,
        Tail::Word => args.n = u16::from_le_bytes([rest[0], rest[1]]),
        Tail::BankWord => {
            args.bank = rest[0];
            args.n = u16::from_le_bytes([rest[1], rest[2]]);
        }
        Tail::Reg => {
            if rest[0] > 7 {
                return Err(DecodeError::IllegalRegister(rest[0]));
            }
            args.n = rest[0] as u16;
        }
    }
    Ok(Decoded { op: entry.op, args, size: entry.size, cycles: entry.cycles })
}

/// The instruction at the start of `bytes` as assembly source.
pub fn disassemble(bytes: [u8; 4]) -> Result<String, DecodeError> {
    let Decoded { op, args, .. } = decode(bytes)?;
    let mut text = String::from(op.form.syntax);
    match op.form.tail {
        Tail::None => {}
        Tail::Byte => text = text.replace('n', &format!("{}", args.n)),
        Tail::Word => {
            let number = format!("${:04X}", args.n);
            text = text.replace("addr", &number).replace("nn", &number);
        }
        Tail::BankWord => text = format!("{}:${:04X}", args.bank, args.n),
        Tail::Reg => text = text.replace("rB", &format!("r{}", args.n)),
    }
    if let Some((hi, lo)) = op.form.regs {
        for (half, value) in [(hi, args.hi), (lo, args.lo)] {
            match half {
                Zero => {}
                R(letter) => text = text.replace(&format!("r{letter}"), &format!("r{value}")),
                W(letter) => text = text.replace(&format!("w{letter}"), &format!("w{value}")),
            }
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
            op(0x01, "nop", NONE, 0, 0, "", "Do nothing", &[0x01]),
            op(0x02, "brk", NONE, 0, 0, "", "Stop the machine with a report, on purpose", &[0x02]),
            op(0x03, "ei", NONE, 0, 0, "", "Allow interrupts", &[0x03]),
            op(0x04, "di", NONE, 0, 0, "", "Hold off interrupts", &[0x04]),
            op(0x05, "wait", NONE, 0, 0, "", "Sleep until the next enabled interrupt has been handled", &[0x05]),
            op(0x06, "vsync", NONE, 0, 0, "", "Sleep until the next start of vertical blank", &[0x06]),
        ],
    },
    Section {
        title: "8-bit moves",
        note: "",
        ops: &[
            op(0x10, "mov", RD_RS, 0, 0, "", "rD = rS", &[0x10, 0x21]),
            op(0x11, "mov", RD_N, 0, 0, "", "rD = n", &[0x11, 0x02, 0x0A]),
            op(0x12, "ld", RD_ADDR, 1, 0, "", "Load a byte from addr", &[0x12, 0x02, 0x00, 0x80]),
            op(0x13, "ld", RD_PTR, 1, 0, "", "Load a byte from the address in wP", &[0x13, 0x23]),
            op(0x14, "ld", RD_PTR_N, 1, 0, "", "Load a byte from wP + n, n = 0–255", &[0x14, 0x23, 0x05]),
            op(0x15, "st", ADDR_RS, 1, 0, "", "Store rS at addr", &[0x15, 0x02, 0x00, 0x80]),
            op(0x16, "st", PTR_RS, 1, 0, "", "Store rS at the address in wP", &[0x16, 0x32]),
            op(0x17, "st", PTR_N_RS, 1, 0, "", "Store rS at wP + n, n = 0–255", &[0x17, 0x32, 0x05]),
            op(0x18, "push", RS, 1, 0, "", "Push rS", &[0x18, 0x02]),
            op(0x19, "pop", RD, 1, 0, "", "Pop into rD", &[0x19, 0x02]),
            op(0x1A, "ext", WD_RS, 0, 0, "", "wD = rS, widened as an unsigned number", &[0x1A, 0x15]),
            op(0x1B, "exts", WD_RS, 0, 0, "", "wD = rS, widened as a signed number", &[0x1B, 0x15]),
        ],
    },
    Section {
        title: "16-bit moves",
        note: "",
        ops: &[
            op(0x20, "movw", WD_WS, 0, 0, "", "wD = wS", &[0x20, 0x21]),
            op(0x21, "movw", WD_NN, 0, 0, "", "wD = nn", &[0x21, 0x02, 0x34, 0x12]),
            op(0x22, "ldw", WD_ADDR, 2, 0, "", "Load two bytes from addr", &[0x22, 0x02, 0x00, 0x80]),
            op(0x23, "ldw", WD_PTR, 2, 0, "", "Load two bytes from the address in wP", &[0x23, 0x23]),
            op(0x24, "ldw", WD_PTR_N, 2, 0, "", "Load two bytes from wP + n, n = 0–255", &[0x24, 0x23, 0x05]),
            op(0x25, "stw", ADDR_WS, 2, 0, "", "Store wS at addr", &[0x25, 0x02, 0x00, 0x80]),
            op(0x26, "stw", PTR_WS, 2, 0, "", "Store wS at the address in wP", &[0x26, 0x32]),
            op(0x27, "stw", PTR_N_WS, 2, 0, "", "Store wS at wP + n, n = 0–255", &[0x27, 0x32, 0x05]),
            op(0x28, "pushw", WS, 2, 0, "", "Push wS", &[0x28, 0x02]),
            op(0x29, "popw", WD, 2, 0, "", "Pop into wD", &[0x29, 0x02]),
        ],
    },
    Section {
        title: "8-bit arithmetic and logic",
        note: "S is a register or a number.",
        ops: &[
            op(0x30, "add", RD_RS, 0, 0, "ZCNV", "rD = rD + rS", &[0x30, 0x25]),
            op(0x31, "adc", RD_RS, 0, 0, "ZCNV", "rD = rD + rS + C", &[0x31, 0x25]),
            op(0x32, "sub", RD_RS, 0, 0, "ZCNV", "rD = rD − rS", &[0x32, 0x25]),
            op(0x33, "sbc", RD_RS, 0, 0, "ZCNV", "rD = rD − rS − C", &[0x33, 0x25]),
            op(0x34, "cmp", RD_RS, 0, 0, "ZCNV", "Set flags for rD − rS; rD is unchanged", &[0x34, 0x25]),
            op(0x35, "and", RD_RS, 0, 0, "ZN, CV=0", "rD = rD & rS", &[0x35, 0x25]),
            op(0x36, "or", RD_RS, 0, 0, "ZN, CV=0", "rD = rD | rS", &[0x36, 0x25]),
            op(0x37, "xor", RD_RS, 0, 0, "ZN, CV=0", "rD = rD ^ rS", &[0x37, 0x25]),
            op(0x38, "test", RD_RS, 0, 0, "ZN, CV=0", "Set flags for rD & rS; rD is unchanged", &[0x38, 0x25]),
            op(0x40, "add", RD_N, 0, 0, "ZCNV", "rD = rD + n", &[0x40, 0x02, 0x0A]),
            op(0x41, "adc", RD_N, 0, 0, "ZCNV", "rD = rD + n + C", &[0x41, 0x02, 0x0A]),
            op(0x42, "sub", RD_N, 0, 0, "ZCNV", "rD = rD − n", &[0x42, 0x02, 0x0A]),
            op(0x43, "sbc", RD_N, 0, 0, "ZCNV", "rD = rD − n − C", &[0x43, 0x02, 0x0A]),
            op(0x44, "cmp", RD_N, 0, 0, "ZCNV", "Set flags for rD − n; rD is unchanged", &[0x44, 0x02, 0x0A]),
            op(0x45, "and", RD_N, 0, 0, "ZN, CV=0", "rD = rD & n", &[0x45, 0x02, 0x0A]),
            op(0x46, "or", RD_N, 0, 0, "ZN, CV=0", "rD = rD | n", &[0x46, 0x02, 0x0A]),
            op(0x47, "xor", RD_N, 0, 0, "ZN, CV=0", "rD = rD ^ n", &[0x47, 0x02, 0x0A]),
            op(0x48, "test", RD_N, 0, 0, "ZN, CV=0", "Set flags for rD & n; rD is unchanged", &[0x48, 0x02, 0x0A]),
        ],
    },
    Section {
        title: "8-bit shifts and single-register operations",
        note: "The shift count is 0–7. A larger count stops the machine.",
        ops: &[
            op(0x50, "shl", RD_RS, 0, 0, "ZCN, V=0", "Shift rD left by rS bits, filling with 0", &[0x50, 0x25]),
            op(0x51, "shr", RD_RS, 0, 0, "ZCN, V=0", "Shift rD right by rS bits, filling with 0", &[0x51, 0x25]),
            op(0x52, "sar", RD_RS, 0, 0, "ZCN, V=0", "Shift rD right by rS bits, copying the sign bit", &[0x52, 0x25]),
            op(0x53, "rol", RD_RS, 0, 0, "ZCN, V=0", "Rotate rD left by rS bits", &[0x53, 0x25]),
            op(0x54, "ror", RD_RS, 0, 0, "ZCN, V=0", "Rotate rD right by rS bits", &[0x54, 0x25]),
            op(0x58, "not", RD, 0, 0, "ZN, CV=0", "Flip every bit of rD", &[0x58, 0x02]),
            op(0x59, "neg", RD, 0, 0, "ZCNV", "rD = 0 − rD, with flags as for sub", &[0x59, 0x02]),
            op(0x60, "shl", RD_N, 0, 0, "ZCN, V=0", "Shift rD left by n bits, filling with 0", &[0x60, 0x02, 0x03]),
            op(0x61, "shr", RD_N, 0, 0, "ZCN, V=0", "Shift rD right by n bits, filling with 0", &[0x61, 0x02, 0x03]),
            op(0x62, "sar", RD_N, 0, 0, "ZCN, V=0", "Shift rD right by n bits, copying the sign bit", &[0x62, 0x02, 0x03]),
            op(0x63, "rol", RD_N, 0, 0, "ZCN, V=0", "Rotate rD left by n bits", &[0x63, 0x02, 0x03]),
            op(0x64, "ror", RD_N, 0, 0, "ZCN, V=0", "Rotate rD right by n bits", &[0x64, 0x02, 0x03]),
        ],
    },
    Section {
        title: "16-bit arithmetic and shifts",
        note: "Flags describe the 16-bit result. The shift count is 0–15. A larger count stops the machine.",
        ops: &[
            op(0x70, "addw", WD_WS, 0, 0, "ZCNV", "wD = wD + wS", &[0x70, 0x13]),
            op(0x71, "subw", WD_WS, 0, 0, "ZCNV", "wD = wD − wS", &[0x71, 0x13]),
            op(0x72, "cmpw", WD_WS, 0, 0, "ZCNV", "Set flags for wD − wS; wD is unchanged", &[0x72, 0x13]),
            op(0x73, "shlw", WD_RS, 0, 0, "ZCN, V=0", "Shift wD left by rS bits, filling with 0", &[0x73, 0x15]),
            op(0x74, "shrw", WD_RS, 0, 0, "ZCN, V=0", "Shift wD right by rS bits, filling with 0", &[0x74, 0x15]),
            op(0x75, "sarw", WD_RS, 0, 0, "ZCN, V=0", "Shift wD right by rS bits, copying the sign bit", &[0x75, 0x15]),
            op(0x80, "addw", WD_NN, 0, 0, "ZCNV", "wD = wD + nn", &[0x80, 0x01, 0x34, 0x12]),
            op(0x81, "subw", WD_NN, 0, 0, "ZCNV", "wD = wD − nn", &[0x81, 0x01, 0x34, 0x12]),
            op(0x82, "cmpw", WD_NN, 0, 0, "ZCNV", "Set flags for wD − nn; wD is unchanged", &[0x82, 0x01, 0x34, 0x12]),
            op(0x83, "shlw", WD_N, 0, 0, "ZCN, V=0", "Shift wD left by n bits, filling with 0", &[0x83, 0x01, 0x03]),
            op(0x84, "shrw", WD_N, 0, 0, "ZCN, V=0", "Shift wD right by n bits, filling with 0", &[0x84, 0x01, 0x03]),
            op(0x85, "sarw", WD_N, 0, 0, "ZCN, V=0", "Shift wD right by n bits, copying the sign bit", &[0x85, 0x01, 0x03]),
        ],
    },
    Section {
        title: "Multiply and divide",
        note: "",
        ops: &[
            op(0x90, "mul", WD_RA_RB, 0, 4, "ZCN, V=0", "wD = rA × rB, unsigned", &[0x90, 0x02, 0x03]),
            op(0x91, "muls", WD_RA_RB, 0, 4, "ZCN, V=0", "wD = rA × rB, signed", &[0x91, 0x02, 0x03]),
            op(0x92, "div", WD_WA_RB, 0, 8, "ZN, CV=0", "wD = wA ÷ rB, unsigned", &[0x92, 0x01, 0x05]),
            op(0x93, "divs", WD_WA_RB, 0, 8, "ZN, CV=0", "wD = wA ÷ rB, signed", &[0x93, 0x01, 0x05]),
            op(0x94, "mod", RD_WA_RB, 0, 8, "ZN, CV=0", "rD = remainder of wA ÷ rB, unsigned", &[0x94, 0x01, 0x05]),
            op(0x95, "mods", RD_WA_RB, 0, 8, "ZN, CV=0", "rD = remainder of wA ÷ rB, signed", &[0x95, 0x01, 0x05]),
        ],
    },
    Section {
        title: "Jumps and calls",
        note: "",
        ops: &[
            op(0xA0, "jmp", ADDR, 0, 0, "", "Go to addr", &[0xA0, 0x23, 0x01]),
            op(0xA1, "jmp", WP, 0, 0, "", "Go to the address in wP", &[0xA1, 0x01]),
            op(0xA2, "call", ADDR, 2, 0, "", "Push the return address, go to addr", &[0xA2, 0x23, 0x01]),
            op(0xA3, "call", WP, 2, 0, "", "Push the return address, go to the address in wP", &[0xA3, 0x02]),
            op(0xA4, "ret", NONE, 2, 0, "", "Pop the return address and go there", &[0xA4]),
            op(0xA5, "callf", BANK_ADDR, 3, 0, "", "Push the return address, push the bank, show the new bank, go to addr", &[0xA5, 0x02, 0x23, 0x41]),
            op(0xA6, "callf", RB_WP, 3, 0, "", "The same, with the bank in rB and the address in wP", &[0xA6, 0x62]),
            op(0xA7, "retf", NONE, 3, 0, "", "Pop the bank and show it, pop the return address and go there", &[0xA7]),
            op(0xA8, "reti", NONE, 3, 0, "All restored", "Pop the flags, pop the return address and go there", &[0xA8]),
        ],
    },
    Section {
        title: "Branches",
        note: "Each goes to `addr` if its condition holds, and otherwise continues. The cost is the same either way.",
        ops: &[
            op(0xB0, "jeq", ADDR, 0, 0, "", "Go if equal, or result was 0 (Z=1)", &[0xB0, 0x23, 0x01]),
            op(0xB1, "jne", ADDR, 0, 0, "", "Go if not equal, or result was not 0 (Z=0)", &[0xB1, 0x23, 0x01]),
            op(0xB2, "jltu", ADDR, 0, 0, "", "Go if less, unsigned (C=1)", &[0xB2, 0x23, 0x01]),
            op(0xB3, "jleu", ADDR, 0, 0, "", "Go if less or equal, unsigned (C=1 or Z=1)", &[0xB3, 0x23, 0x01]),
            op(0xB4, "jgtu", ADDR, 0, 0, "", "Go if greater, unsigned (C=0 and Z=0)", &[0xB4, 0x23, 0x01]),
            op(0xB5, "jgeu", ADDR, 0, 0, "", "Go if greater or equal, unsigned (C=0)", &[0xB5, 0x23, 0x01]),
            op(0xB6, "jlts", ADDR, 0, 0, "", "Go if less, signed (N≠V)", &[0xB6, 0x23, 0x01]),
            op(0xB7, "jles", ADDR, 0, 0, "", "Go if less or equal, signed (Z=1 or N≠V)", &[0xB7, 0x23, 0x01]),
            op(0xB8, "jgts", ADDR, 0, 0, "", "Go if greater, signed (Z=0 and N=V)", &[0xB8, 0x23, 0x01]),
            op(0xB9, "jges", ADDR, 0, 0, "", "Go if greater or equal, signed (N=V)", &[0xB9, 0x23, 0x01]),
        ],
    },
];
