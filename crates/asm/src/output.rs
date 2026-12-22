//! Gives everything an address, then writes the cartridge and its map.

use crate::asset::{self, Type};
use crate::copy;
use crate::error::{Result, problem};
use crate::eval::{Place, Value, byte, word};
use crate::expr::Expr;
use crate::instruction::{Instruction, Operand};
use crate::lexer::visible_name;
use crate::map::Map;
use crate::program::{Asset, Code, Contents, Data, Part, Program, What};
use slime_core::cart::{BANK_SIZE, HEADER_SIZE};
use slime_core::isa::Tail;
use slime_core::reset_color;

const RAM_START: i64 = 0x8000;
const RAM_END: i64 = 0xF000;
const MAX_ROM: usize = 256 * BANK_SIZE;

/// The address of the first byte after the header in a bank, and of the bank's end.
fn limits(bank: u8) -> (usize, usize) {
    if bank == 0 { (HEADER_SIZE.into(), BANK_SIZE) } else { (BANK_SIZE, 2 * BANK_SIZE) }
}

impl Program<'_> {
    /// Give every variable, then every label, its address.
    pub fn lay_out(&mut self) {
        let mut next = RAM_START;
        for index in 0..self.variables.len() {
            let line = self.variables[index].line;
            // Errors in a size are reported where it is worked out.
            let size = self.variable_size(index).unwrap_or(1);
            if next <= RAM_END && next + size > RAM_END {
                let problem = problem::<()>(
                    format!("the variables need {} bytes more than work RAM has", next + size - RAM_END),
                    "make them smaller; all of them together must fit in 28,672 bytes",
                );
                self.report(line, problem.unwrap_err());
            }
            self.variables[index].address = Some(next.min(RAM_END) as u16);
            next += size;
        }
        for (&bank, items) in &self.banks {
            let (mut at, end) = limits(bank);
            let mut addresses = vec![at];
            let copies = items.iter().filter(|item| matches!(item.code, Code::Copy(_)));
            let records = copies.map(|item| (item.line, copy::RECORD_SIZE));
            let sizes = items.iter().map(|item| {
                let size = match &item.code {
                    Code::Instruction(instruction) => Ok(instruction.op.size().into()),
                    Code::Data(data) => self.data_size(data),
                    Code::Copy(_) => Ok(copy::CODE_SIZE),
                };
                (
                    item.line,
                    size.unwrap_or_else(|problem| {
                        self.report(item.line, problem);
                        0
                    }),
                )
            });
            for (line, size) in sizes.chain(records) {
                if at <= end && at + size > end {
                    let problem = problem::<()>(
                        format!("bank {bank} is full: this goes {} bytes past its end", at + size - end),
                        "move code to another `.bank`, or bulk data to an `.asset`",
                    );
                    self.report(line, problem.unwrap_err());
                }
                at += size;
                addresses.push(at);
            }
            self.addresses.insert(bank, addresses);
        }
    }

    /// Write the cartridge and its map. Only meaningful if no error is reported.
    pub fn write(&self) -> (Vec<u8>, Map) {
        // Report errors in constants that nothing uses, always in the same order.
        let mut constants: Vec<_> =
            self.symbols.iter().filter(|(_, symbol)| matches!(symbol.what, What::Constant(_))).collect();
        constants.sort_by_key(|(_, symbol)| symbol.line);
        for (name, _) in constants {
            let _ = self.eval(&Expr::Name(name.clone()), Place::Constant);
        }
        let mut map = Map::default();
        let last_bank = *self.banks.keys().next_back().expect("bank 0 always exists");
        let mut rom = vec![0; (usize::from(last_bank) + 1) * BANK_SIZE];
        for (&bank, items) in &self.banks {
            let addresses = &self.addresses[&bank];
            let mut records = items.len();
            let start = usize::from(bank) * BANK_SIZE;
            let mut put = |address: usize, bytes: &[u8]| {
                let at = start + address % BANK_SIZE;
                // If the bank is too full, that is already reported.
                if let Some(space) = rom.get_mut(at..at + bytes.len()) {
                    space.copy_from_slice(bytes);
                }
            };
            for (item, &address) in items.iter().zip(addresses) {
                let bytes = match &item.code {
                    Code::Instruction(instruction) => self.encode(instruction, bank),
                    Code::Data(data) => self.data_bytes(data, bank),
                    Code::Copy(copy) => {
                        let record = addresses[records];
                        records += 1;
                        copy.record(self, bank).map(|bytes| {
                            put(record, &bytes);
                            copy::code(record as u16).to_vec()
                        })
                    }
                };
                match bytes {
                    Ok(bytes) => {
                        put(address, &bytes);
                        map.lines.push((
                            bank,
                            address as u16,
                            bytes.len() as u16,
                            self.lines[item.line].at.to_string(),
                        ));
                    }
                    Err(problem) => {
                        self.report(item.line, problem);
                    }
                }
            }
        }
        for (name, symbol) in &self.symbols {
            if let What::Label { bank, item, .. } = symbol.what {
                map.labels.push((bank, self.addresses[&bank][item] as u16, name.clone()));
            }
        }
        map.labels.sort();
        for (index, variable) in self.variables.iter().enumerate() {
            if let (Some(address), Ok(size)) = (variable.address, self.variable_size(index)) {
                map.variables.push((address, size as u16, variable.name.clone()));
            }
        }
        let directory = self.write_assets(&mut rom);
        self.write_header(&mut rom, directory);
        (rom, map)
    }

    /// Append the asset directory and the assets. Returns where the directory is.
    fn write_assets(&self, rom: &mut Vec<u8>) -> usize {
        if self.assets.is_empty() {
            return 0;
        }
        let directory = rom.len();
        rom.resize(directory + self.assets.len() * 16, 0);
        for (index, asset) in self.assets.iter().enumerate() {
            let start = rom.len();
            let bytes = self.asset_info(index).and_then(|info| Ok((info, self.asset_bytes(asset)?)));
            let (info, bytes) = match bytes {
                Ok(found) => found,
                Err(problem) => {
                    self.report(asset.line, problem);
                    continue;
                }
            };
            if start <= MAX_ROM && start + bytes.len() > MAX_ROM {
                let problem =
                    problem::<()>("the cartridge is larger than 4 MB from here on", "use smaller or fewer assets");
                self.report(asset.line, problem.unwrap_err());
            }
            let mut entry = vec![asset.kind as u8, 0];
            entry.extend((index as u16 + 1).to_le_bytes());
            entry.extend((start as u32).to_le_bytes());
            entry.extend((bytes.len() as u32).to_le_bytes());
            entry.extend(info.details());
            rom[directory + index * 16..][..16].copy_from_slice(&entry);
            rom.extend(bytes);
        }
        rom.resize(rom.len().next_multiple_of(BANK_SIZE), 0);
        directory
    }

    fn write_header(&self, rom: &mut [u8], directory: usize) {
        for (at, key) in [(0, ".reset"), (2, ".vblank"), (4, ".line")] {
            let Some((line, name)) = self.settings.get(key) else { continue };
            match self.vector(name) {
                Ok(address) => rom[at..at + 2].copy_from_slice(&address.to_le_bytes()),
                Err(problem) => {
                    self.report(*line, problem);
                }
            }
        }
        let last = self.variables.last();
        let stack_limit = last.map_or(RAM_START, |last| {
            let size = self.variable_size(self.variables.len() - 1).unwrap_or(0);
            i64::from(last.address.unwrap_or(0)) + size
        });
        rom[6..8].copy_from_slice(&(stack_limit as u16).to_le_bytes());
        rom[8..13].copy_from_slice(b"SLIM\x01");
        rom[0xD] = (rom.len() / BANK_SIZE - 1) as u8;
        rom[0xE..0x10].copy_from_slice(&(self.assets.len() as u16).to_le_bytes());
        rom[0x10..0x14].copy_from_slice(&(directory as u32).to_le_bytes());
        for (at, key) in [(0x18, ".id"), (0x20, ".title")] {
            if let Some((_, text)) = self.settings.get(key) {
                rom[at..at + text.len()].copy_from_slice(text.as_bytes());
            }
        }
    }

    fn vector(&self, name: &str) -> Result<u16> {
        let symbol = self.find(name)?;
        match symbol.what {
            What::Label { bank: 0, .. } => self.address(symbol),
            What::Label { bank, .. } => problem(
                format!("`{}` is in bank {bank}, but this must be in bank 0", visible_name(name)),
                "move it to bank 0",
            ),
            _ => problem(
                format!("`{name}` is {}, not a label", symbol.what.describe()),
                "use the label where the code starts",
            ),
        }
    }

    fn encode(&self, instruction: &Instruction, bank: u8) -> Result<Vec<u8>> {
        let op = instruction.op;
        let here = Place::Bank(bank);
        let mut bytes = instruction.start();
        match (op.form.tail, instruction.number(), instruction.operands.last()) {
            (Tail::None | Tail::Reg, _, _) => {}
            (Tail::BankWord, _, Some(Operand::Far(bank, address))) => {
                bytes.push(self.eval_within(bank, here, "the bank", 0, 255)? as u8);
                bytes.extend((self.eval_within(address, here, "the address", 0, 0xFFFF)? as u16).to_le_bytes());
            }
            (Tail::BankWord, Some(target), _) => {
                let (bank, address) = self.far_target(target)?;
                bytes.push(bank);
                bytes.extend(address.to_le_bytes());
            }
            (Tail::Word, Some(number), _) => {
                let value = self.eval(number, here)?;
                if value.bank.is_some() && matches!(instruction.operands[0], Operand::At(_)) {
                    return problem(
                        "this writes to ROM, which cannot change",
                        "reserve work RAM with `.var`, and write there",
                    );
                }
                if let (Expr::Name(name), "call") = (number, op.name)
                    && let What::Label { far: true, .. } = self.find(name)?.what
                {
                    return problem(
                        format!("`{name}` is a `.far` routine, which ends with `retf`"),
                        format!("use `callf {name}`"),
                    );
                }
                bytes.extend(word(value.number, "the value")?.to_le_bytes());
            }
            (Tail::Byte, Some(number), _) => bytes.push(self.byte_operand(instruction, number, here)?),
            _ => unreachable!("the operands fit the instruction"),
        }
        Ok(bytes)
    }

    fn byte_operand(&self, instruction: &Instruction, number: &Expr, here: Place) -> Result<u8> {
        let name = instruction.op.name;
        if instruction.operands.iter().any(|operand| matches!(operand, Operand::AtPairPlus(..))) {
            return Ok(self.eval_within(number, here, "the offset", 0, 255)? as u8);
        }
        if ["shl", "shr", "sar", "rol", "ror"].iter().any(|shift| name.starts_with(shift)) {
            let max = if name.ends_with('w') { 15 } else { 7 };
            return Ok(self.eval_within(number, here, "the shift count", 0, max)? as u8);
        }
        let value = self.eval(number, here)?;
        let Value { number, bank } = value;
        // Most instructions have a 16-bit form with a `w` at the end.
        let wide = format!("{name}w");
        if let (Operand::Byte(register), true) = (&instruction.operands[0], crate::reserved::is_instruction(&wide))
            && (bank.is_some() || !(-0x80..=0xFF).contains(&number))
        {
            let (what, shown, range) = match bank {
                Some(_) => ("an address".into(), "label".into(), "`#lo(label)` or `#hi(label)`"),
                None => (number.to_string(), number.to_string(), "-128 to 255"),
            };
            return problem(
                format!("{what} does not fit in a byte in `{name} r{register}, #{shown}`"),
                format!("use {range}, or a pair: `{wide} w{}, #{shown}`", register / 2),
            );
        }
        byte(value, &format!("in `{name}`"))
    }

    fn far_target(&self, target: &Expr) -> Result<(u8, u16)> {
        let Expr::Name(name) = target else {
            return problem("`callf` needs the name of a `.far` routine", "write `callf name`");
        };
        let symbol = self.find(name)?;
        let shown = visible_name(name);
        match symbol.what {
            What::Label { far: true, bank, .. } => Ok((bank, self.address(symbol)?)),
            What::Label { bank: 0, .. } => {
                problem(format!("`{shown}` is in bank 0, which is always visible"), format!("use `call {shown}`"))
            }
            What::Label { .. } => problem(
                format!("`{shown}` is not a `.far` routine"),
                format!("declare it with `.far {shown}:` and end it with `retf`"),
            ),
            _ => problem(format!("`{shown}` is {}, not a routine", symbol.what.describe()), "name a `.far` routine"),
        }
    }

    fn data_bytes(&self, data: &Data, bank: u8) -> Result<Vec<u8>> {
        let here = Place::Bank(bank);
        let mut bytes = Vec::new();
        match data {
            Data::Bytes(parts) => {
                for part in parts {
                    match part {
                        Part::Text(text) => bytes.extend(text.as_bytes()),
                        Part::Value(value) => bytes.push(byte(self.eval(value, here)?, "in `.byte`")?),
                    }
                }
            }
            Data::Words(values) => {
                for value in values {
                    bytes.extend(word(self.eval(value, here)?.number, "the value")?.to_le_bytes());
                }
            }
            Data::Fill(_, value) => {
                let value = value.as_ref().map_or(Ok(0), |value| byte(self.eval(value, here)?, "in `.fill`"))?;
                bytes.resize(self.data_size(data)?, value);
            }
        }
        Ok(bytes)
    }

    fn asset_bytes(&self, asset: &Asset) -> Result<Vec<u8>> {
        let size = self.asset_info(self.asset_index(&asset.name)?)?.size;
        match &asset.contents {
            Contents::Data(parts) => {
                let mut bytes = Vec::new();
                for (line, data) in parts {
                    bytes.extend(self.data_bytes(data, 0).map_err(|problem| self.report(*line, problem))?);
                }
                Ok(bytes)
            }
            Contents::Art { picture, .. } => Ok(picture.cut(size)),
            Contents::Picture(picture) if asset.kind == Type::Palette => asset::colors(picture),
            Contents::Picture(picture) => Ok(asset::match_colors(picture, &self.usable_colors(asset)?)?.cut(size)),
            Contents::Sound(_, bytes) | Contents::File(bytes) => Ok(bytes.clone()),
        }
    }

    /// The palette indexes a visible pixel can have, and their colors.
    fn usable_colors(&self, asset: &Asset) -> Result<Vec<(u8, [u8; 3])>> {
        let Some(name) = &asset.palette else {
            return Ok((1..=255).map(|index| (index, reset_color(index))).collect());
        };
        let palette = &self.assets[self.asset_index(name)?];
        if palette.kind != Type::Palette {
            return problem(format!("`{name}` is a `{}` asset", palette.kind.name()), "name a `palette` asset");
        }
        let colors = self.asset_bytes(palette)?;
        let base = match asset.options.get("base") {
            Some(base) => self.eval_within(base, Place::Size, "`base`", 0, 256 - colors.len() as i64 / 4)?,
            None => 0,
        };
        let indexed = (base..).zip(colors.as_chunks::<4>().0).map(|(index, [r, g, b, _])| (index as u8, [*r, *g, *b]));
        Ok(indexed.filter(|(index, _)| *index != 0).collect())
    }
}
