//! Writes what is particular to a program for Game Slime 2 or Slime Station 1: its instructions and
//! its header.

use crate::console::Console;
use crate::error::{Result, problem};
use crate::eval::{Place, Value, long};
use crate::expr::Expr;
use crate::instruction::{Instruction, Operand};
use crate::output::writes_to_rom;
use crate::program::{Code, Program};
use slime_core2::cart::{ADDRESSES, FEATURES, LINK, STICKS, SYSTEM};
use slime_core2::isa::{self, Half, Tail};
use slime_core2::memory::REGISTERS;
use slime_core2::{Model, Station, Two};

const HERE: Place = Place::Bank(0);

/// Where a program is laid out for the second time, to find the addresses in it. Both halves of an
/// address differ then, so that half of one is not taken for a whole one.
pub const ELSEWHERE: i64 = 0x1_2340;

impl Program<'_> {
    pub fn encode2(&self, instruction: &Instruction) -> Result<Vec<u8>> {
        let op = isa::lookup(instruction.shape.code).expect("the shape is from the table");
        let number = || instruction.number().expect("the operands fit the instruction");
        let count = |max| self.eval_within(number(), HERE, "the shift count", 0, max);
        let half = |half| match half {
            Half::Zero => Ok(0),
            Half::R(letter) | Half::P(letter) => Ok(instruction.register(letter)),
            Half::Count => count(15).map(|count| count as u8),
        };
        let mut bytes = vec![op.code, half(op.form.regs.0)? << 4 | half(op.form.regs.1)?];
        match op.form.tail {
            Tail::None => {}
            Tail::Reg(third) => bytes.extend([half(third)?, 0]),
            Tail::Count => bytes.extend([count(31)? as u8, 0]),
            Tail::Word => bytes.extend(self.word_operand(instruction, number())?.to_le_bytes()),
            Tail::Offset => {
                let offset = self.eval_within(number(), HERE, "the offset", -0x8000, 0x7FFF)?;
                bytes.extend((offset as i16).to_le_bytes());
            }
            Tail::Long => bytes.extend(long(self.eval(number(), HERE)?.number, "the value")?.to_le_bytes()),
            Tail::Address => bytes.extend(self.address_operand(instruction, number())?.to_le_bytes()),
            Tail::Float => bytes.extend(self.eval_float(number(), HERE)?.to_le_bytes()),
        }
        Ok(bytes)
    }

    /// A 16-bit number. Addresses are longer, so one here is a mistake even if it would fit.
    fn word_operand(&self, instruction: &Instruction, number: &Expr) -> Result<u16> {
        let Value { number, bank } = self.eval(number, HERE)?;
        let is_address = bank.is_some() || self.console.ram().contains(&number);
        if !is_address && (-0x8000..=0xFFFF).contains(&number) {
            return Ok(number as u16);
        }
        let name = instruction.shape.name;
        let register = instruction.register('D');
        let (what, shown, range) = if is_address {
            ("an address".into(), "name".into(), "")
        } else {
            (number.to_string(), number.to_string(), "-32768 to 65535, or ")
        };
        // Most instructions have a 32-bit form.
        let wide = match name {
            "mov" => "movp".into(),
            _ => format!("{name}p"),
        };
        let fix = if self.console.is_instruction(&wide) {
            format!("use {range}a pair: `{wide} p{}, #{shown}`", register / 2)
        } else {
            format!("use {range}its halves, `#lo({shown})` and `#hi({shown})`")
        };
        problem(format!("{what} does not fit in 16 bits in `{name} r{register}, #{shown}`"), fix)
    }

    /// An address that this instruction can use.
    fn address_operand(&self, instruction: &Instruction, number: &Expr) -> Result<u32> {
        let value = self.eval(number, HERE)?;
        let name = instruction.shape.name;
        if value.bank.is_some() && !self.is_in_ram() && instruction.stores_at_a_number() {
            return writes_to_rom();
        }
        let last = self.console.last_address();
        let Some(address) = u32::try_from(value.number).ok().filter(|address| i64::from(*address) <= last) else {
            return problem(format!("the address is {}", value.number), format!("use $000000 to ${last:06X}"));
        };
        let is_jump = matches!(instruction.operands[..], [Operand::Target(_)]);
        let is_byte = name.starts_with("ldb") || name == "stb";
        if is_byte && address & !0xFFFF == REGISTERS {
            return problem(
                format!("`{name}` uses one byte, but the hardware's registers are whole words"),
                if name == "stb" { "use `stw`" } else { "use `ldw`" },
            );
        }
        if !is_byte && !address.is_multiple_of(2) {
            return if is_jump {
                problem(format!("${address:06X} is odd, but code is at even addresses"), "use the label of some code")
            } else {
                problem(
                    format!("${address:06X} is odd, but `{name}` needs an even address"),
                    if name.starts_with("ld") { "use `ldb` for each byte" } else { "use `stb` for each byte" },
                )
            };
        }
        Ok(address)
    }

    pub fn write_header2(&self, rom: &mut [u8]) {
        for (at, key) in [(0x00, ".reset"), (0x04, ".vblank"), (0x10, ".line")] {
            let Some((line, name)) = self.settings.get(key) else { continue };
            match self.vector(name).and_then(|address| self.code_at(address, name)) {
                Ok(address) => rom[at..at + 4].copy_from_slice(&address.to_le_bytes()),
                Err(problem) => {
                    self.report(*line, problem);
                }
            }
        }
        if let Some((_, system)) = self.settings.get(".system") {
            rom[SYSTEM..][..system.len()].copy_from_slice(system.as_bytes());
            for (key, fix) in [
                (".vblank", "remove `.vblank` and ask the system to wait"),
                (".line", "remove `.line`"),
                (".rom", "remove `.rom` or `.system`"),
            ] {
                if let Some((line, _)) = self.settings.get(key) {
                    let what = if key == ".rom" { "the machine's ROM" } else { "interrupts" };
                    let message = format!("{what} cannot belong to a program that an operating system starts");
                    self.report(*line, problem::<()>(message, fix).unwrap_err());
                }
            }
        }
        rom[0x08..0x0C].copy_from_slice(b"SLIM");
        rom[0x0C] = if self.console == Console::Station { Station::VERSION } else { Two::VERSION };
        let length = rom.len() as u32;
        rom[0x0D..0x10].copy_from_slice(&length.to_le_bytes()[..3]);
        let stack_limit = (self.end_of_variables() as u32).next_multiple_of(2);
        rom[0x14..0x18].copy_from_slice(&stack_limit.to_le_bytes());
        if self.settings.contains_key(".sticks") {
            rom[FEATURES] |= STICKS;
        }
        if self.settings.contains_key(".link") {
            rom[FEATURES] |= LINK;
        }
        self.write_names(rom);
    }

    /// Put a list of the addresses in a program after it, so that an operating system can load it
    /// anywhere. `elsewhere` is the same program laid out `ELSEWHERE` bytes further on.
    pub fn append_addresses(&self, rom: &mut Vec<u8>, elsewhere: &[u8]) {
        let long = |rom: &[u8], at: usize| {
            rom.get(at..at + 4).map(|bytes| i64::from(u32::from_le_bytes(bytes.try_into().expect("it has 4"))))
        };
        let end = rom.len();
        let mut addresses = Vec::new();
        let mut at = 0;
        while at < end {
            if rom[at..at + 2] == elsewhere[at..at + 2] {
                at += 2;
            } else if long(rom, at).zip(long(elsewhere, at)).is_some_and(|(here, there)| there - here == ELSEWHERE) {
                // The header is adjusted with the rest, as it holds addresses too.
                addresses.extend((at as u32).to_le_bytes());
                at += 4;
            } else {
                self.report(
                    self.line_at(at),
                    problem::<()>(
                        "this depends on where the program is in memory, which is not known before it is loaded",
                        "use the whole address: `movp` in place of `lo( )` and `hi( )`, and `.long` in a table",
                    )
                    .unwrap_err(),
                );
                at += 4;
            }
        }
        rom[ADDRESSES..][..4].copy_from_slice(&(end as u32).to_le_bytes());
        rom[ADDRESSES + 4..][..4].copy_from_slice(&(addresses.len() as u32 / 4).to_le_bytes());
        rom.extend(addresses);
        let length = rom.len() as u32;
        rom[0x0D..0x10].copy_from_slice(&length.to_le_bytes()[..3]);
    }

    /// The line that a byte of the program comes from.
    fn line_at(&self, at: usize) -> usize {
        let address = at + self.code_start() as usize;
        let items = &self.banks[&0];
        let copies = items.iter().filter(|item| matches!(item.code, Code::Copy(_)));
        let lines = items.iter().chain(copies).map(|item| item.line).chain(self.assets.iter().map(|asset| asset.line));
        let before = lines.zip(&self.addresses[&0]).take_while(|(_, start)| **start <= address);
        before.last().map_or(0, |(line, _)| line)
    }

    /// Check that a label for the hardware is one of code, as far as its address shows.
    fn code_at(&self, address: u32, name: &str) -> Result<u32> {
        let in_code = self.addresses[&0].last().is_some_and(|end| (address as usize) < *end);
        if address.is_multiple_of(2) && in_code {
            return Ok(address);
        }
        problem(format!("there is no code at `{name}`"), "use the label where the code starts")
    }
}
