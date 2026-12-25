//! Gives everything an address, then writes the cartridge and its map.

use crate::asset::{self, Sound, Type};
use crate::console::Console;
use crate::copy;
use crate::copy2;
use crate::error::{Result, problem};
use crate::eval::{Place, Value, byte, long, word};
use crate::expr::Expr;
use crate::instruction::{Instruction, Operand};
use crate::lexer::visible_name;
use crate::map::Map;
use crate::mesh::Model;
use crate::program::{Asset, Code, Contents, Data, Part, Program, What};
use slime_core::cart::BANK_SIZE;
use slime_core::isa::{self, Half, Tail};
use slime_core::reset_color;
use slime_core2::Station;
use slime_core2::cart::HEADER_SIZE;

const MAX_ROM: usize = 256 * BANK_SIZE;

/// A number with commas between its thousands.
fn with_commas(number: i64) -> String {
    if number < 1000 { number.to_string() } else { format!("{},{:03}", with_commas(number / 1000), number % 1000) }
}

/// How much the ROM can hold, except on Game Slime.
fn size_of_rom(console: Console) -> &'static str {
    if console == Console::Station { "128 KB" } else { "8 MB" }
}

pub fn writes_to_rom<T>() -> Result<T> {
    problem("this writes to ROM, which cannot change", "reserve work RAM with `.var`, and write there")
}

impl Program<'_> {
    fn instruction_size(&self, instruction: &Instruction) -> usize {
        const KNOWN: &str = "the shape is from the table";
        let code = instruction.shape.code;
        match self.console {
            Console::One => isa::lookup(code).expect(KNOWN).size().into(),
            Console::Two | Console::Station => slime_core2::isa::lookup(code).expect(KNOWN).size().into(),
        }
    }

    /// The number that the address of some data must be a multiple of.
    pub fn alignment(&self, data: &Data) -> usize {
        match data {
            _ if self.console == Console::One => 1,
            Data::Bytes(_) | Data::Fill(..) => 1,
            _ => 2,
        }
    }

    /// Give every label, then every variable, its address.
    pub fn lay_out(&mut self) {
        for (&bank, items) in &self.banks {
            let limits = self.code_range(bank);
            let (mut at, end) = (limits.start as usize, limits.end as usize);
            let mut addresses = Vec::new();
            // What is not data must be at an even address, except on Game Slime.
            let (even, copy_size) = match self.console {
                Console::One => (1, copy::CODE_SIZE),
                Console::Two | Console::Station => (2, copy::CODE_SIZE_2),
            };
            let copies = items.iter().filter(|item| matches!(item.code, Code::Copy(_)));
            let records = copies.map(|item| (item.line, copy::RECORD_SIZE, even));
            // Game Slime 2's assets are at the end, like its records, so that no code runs into them.
            let assets = if self.console != Console::One { &self.assets[..] } else { &[] };
            let assets = assets.iter().enumerate().map(|(index, asset)| {
                // Problems are reported where they are worked out.
                (asset.line, self.asset_info(index).map_or(0, |info| info.length), 2)
            });
            let sizes = items.iter().map(|item| {
                let size = match &item.code {
                    Code::Instruction(instruction) => Ok(self.instruction_size(instruction)),
                    Code::Data(data) => self.data_size(data),
                    Code::Copy(_) => Ok(copy_size),
                };
                (
                    item.line,
                    size.unwrap_or_else(|problem| {
                        self.report(item.line, problem);
                        0
                    }),
                    if let Code::Data(data) = &item.code { self.alignment(data) } else { even },
                )
            });
            for (line, size, alignment) in sizes.chain(records).chain(assets) {
                // A label belongs to the item after it, so it is aligned too.
                at = at.next_multiple_of(alignment);
                addresses.push(at);
                if at <= end && at + size > end {
                    let past = at + size - end;
                    let problem = match self.console {
                        Console::One => problem::<()>(
                            format!("bank {bank} is full: this goes {past} bytes past its end"),
                            "move code to another `.bank`, or bulk data to an `.asset`",
                        ),
                        _ if self.is_in_ram() => problem(
                            format!("the program is too large: this goes {past} bytes past the end of work RAM"),
                            "make its data smaller",
                        ),
                        Console::Two | Console::Station => problem(
                            format!(
                                "the cartridge is full: this goes {past} bytes past the end of {}",
                                size_of_rom(self.console)
                            ),
                            "make its data smaller",
                        ),
                    };
                    self.report(line, problem.unwrap_err());
                }
                at += size;
            }
            addresses.push(at);
            self.addresses.insert(bank, addresses);
        }
        let ram = self.console.ram();
        let mut next = self.variables_start();
        for index in 0..self.variables.len() {
            let line = self.variables[index].line;
            // Errors in a size are reported where it is worked out.
            let size = self.variable_size(index).unwrap_or(1);
            if self.console != Console::One && size > 1 {
                next += next % 2; // a word needs an even address
            }
            if next <= ram.end && next + size > ram.end {
                let problem = problem::<()>(
                    format!("the variables need {} bytes more than work RAM has", next + size - ram.end),
                    format!(
                        "make them smaller; all of them together must fit in {} bytes",
                        with_commas(ram.end - self.variables_start())
                    ),
                );
                self.report(line, problem.unwrap_err());
            }
            self.variables[index].address = Some(next.min(ram.end) as u32);
            next += size;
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
        let mut rom = vec![
            0;
            match self.console {
                Console::One => (usize::from(last_bank) + 1) * BANK_SIZE,
                Console::Two | Console::Station => self.rom_size(),
            }
        ];
        for (&bank, items) in &self.banks {
            let addresses = &self.addresses[&bank];
            let mut records = items.len();
            let start = usize::from(bank) * BANK_SIZE;
            let mut put = |address: usize, bytes: &[u8]| {
                let at = match self.console {
                    Console::One => start + address % BANK_SIZE,
                    _ => address - self.code_start() as usize,
                };
                // If the bank is too full, that is already reported.
                if let Some(space) = rom.get_mut(at..at + bytes.len()) {
                    space.copy_from_slice(bytes);
                }
            };
            for (item, &address) in items.iter().zip(addresses) {
                let bytes = match &item.code {
                    Code::Instruction(instruction) => match self.console {
                        Console::One => self.encode(instruction, bank),
                        Console::Two | Console::Station => self.encode2(instruction),
                    },
                    Code::Data(data) => self.data_bytes(data, bank),
                    Code::Copy(copy) => {
                        let record = addresses[records];
                        records += 1;
                        let bytes = match self.console {
                            Console::One => copy.record(self, bank),
                            Console::Two | Console::Station => copy.record2(self),
                        };
                        bytes.map(|bytes| {
                            put(record, &bytes);
                            match self.console {
                                Console::One => copy::code(record as u16).to_vec(),
                                Console::Two | Console::Station => copy2::code(record as u32).to_vec(),
                            }
                        })
                    }
                };
                match bytes {
                    Ok(bytes) => {
                        put(address, &bytes);
                        map.lines.push((
                            bank,
                            address as u32,
                            bytes.len() as u32,
                            self.lines[item.line].at.to_string(),
                        ));
                    }
                    Err(problem) => {
                        self.report(item.line, problem);
                    }
                }
            }
            if self.console != Console::One {
                for (asset, &address) in self.assets.iter().zip(&addresses[records..]) {
                    map.labels.push((0, address as u32, asset.name.clone()));
                    match self.asset_bytes(asset) {
                        Ok(bytes) => put(address, &bytes),
                        Err(problem) => {
                            self.report(asset.line, problem);
                        }
                    }
                }
            }
        }
        for (name, symbol) in &self.symbols {
            if let What::Label { bank, item, .. } = symbol.what {
                map.labels.push((bank, self.addresses[&bank][item] as u32, name.clone()));
            }
        }
        map.labels.sort();
        for (index, variable) in self.variables.iter().enumerate() {
            if let (Some(address), Ok(size)) = (variable.address, self.variable_size(index)) {
                map.variables.push((address, size as u32, variable.name.clone()));
            }
        }
        match self.console {
            Console::One => {
                let directory = self.write_assets(&mut rom);
                self.write_header(&mut rom, directory);
            }
            Console::Two | Console::Station => self.write_header2(&mut rom),
        }
        (rom, map)
    }

    /// Whether the program is loaded into work RAM, as all are on Slime Station 1 except the one in its
    /// ROM.
    pub fn is_in_ram(&self) -> bool {
        self.console == Console::Station && !self.settings.contains_key(".rom")
    }

    /// Where the header is, except on Game Slime.
    pub fn code_start(&self) -> i64 {
        if self.is_in_ram() { i64::from(Station::PROGRAM) + self.moved } else { self.console.rom_start() }
    }

    /// The addresses of a bank, without the header.
    pub fn code_range(&self, bank: u8) -> std::ops::Range<i64> {
        if self.is_in_ram() {
            self.code_start() + HEADER_SIZE as i64..self.console.ram().end
        } else {
            self.console.bank(bank)
        }
    }

    /// Where the first variable goes: after a program in work RAM, or at its start.
    fn variables_start(&self) -> i64 {
        if self.is_in_ram() { self.code_start() + self.rom_size() as i64 } else { self.console.ram().start }
    }

    /// Bytes in a cartridge, except on Game Slime.
    pub fn rom_size(&self) -> usize {
        self.addresses[&0].last().map_or(0, |end| end.next_multiple_of(4) - self.code_start() as usize)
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
                Ok(address) => rom[at..at + 2].copy_from_slice(&(address as u16).to_le_bytes()),
                Err(problem) => {
                    self.report(*line, problem);
                }
            }
        }
        rom[6..8].copy_from_slice(&(self.end_of_variables() as u16).to_le_bytes());
        rom[8..13].copy_from_slice(b"SLIM\x01");
        rom[0xD] = (rom.len() / BANK_SIZE - 1) as u8;
        rom[0xE..0x10].copy_from_slice(&(self.assets.len() as u16).to_le_bytes());
        rom[0x10..0x14].copy_from_slice(&(directory as u32).to_le_bytes());
        self.write_names(rom);
    }

    /// The game's ID and title, which are at the same place on both consoles.
    pub fn write_names(&self, rom: &mut [u8]) {
        for (at, key) in [(0x18, ".id"), (0x20, ".title")] {
            if let Some((_, text)) = self.settings.get(key) {
                rom[at..at + text.len()].copy_from_slice(text.as_bytes());
            }
        }
    }

    /// The first address after the last variable.
    pub fn end_of_variables(&self) -> i64 {
        let last = self.variables.last().and_then(|last| last.address);
        last.map_or(self.variables_start(), |address| {
            i64::from(address) + self.variable_size(self.variables.len() - 1).unwrap_or(0)
        })
    }

    /// The address of a label that the hardware jumps to.
    pub fn vector(&self, name: &str) -> Result<u32> {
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
        let op = isa::lookup(instruction.shape.code).expect("the shape is from the table");
        let here = Place::Bank(bank);
        let register = |half| match half {
            Half::Zero => 0,
            Half::R(letter) | Half::W(letter) => instruction.register(letter),
        };
        let mut bytes = vec![op.code];
        bytes.extend(op.form.regs.map(|(hi, lo)| register(hi) << 4 | register(lo)));
        if op.form.tail == Tail::Reg {
            bytes.push(instruction.register('B'));
        }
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
                if value.bank.is_some() && instruction.stores_at_a_number() {
                    return writes_to_rom();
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
        let name = instruction.shape.name;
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
        if let (Operand::Register(register), true) = (&instruction.operands[0], self.console.is_instruction(&wide))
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
            What::Label { far: true, bank, .. } => Ok((bank, self.address(symbol)? as u16)),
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
                    let value = self.eval(value, here)?;
                    if self.console != Console::One && value.bank.is_some() {
                        return problem("an address does not fit in a word", "use `.long`");
                    }
                    bytes.extend(word(value.number, "the value")?.to_le_bytes());
                }
            }
            Data::Longs(values) => {
                for value in values {
                    bytes.extend(long(self.eval(value, here)?.number, "the value")?.to_le_bytes());
                }
            }
            Data::Floats(values) => {
                for value in values {
                    bytes.extend(self.eval_float(value, here)?.to_le_bytes());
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
        let image = self.asset_info(self.asset_index(&asset.name)?)?.image;
        match &asset.contents {
            Contents::Data(parts) => {
                let mut bytes = Vec::new();
                for (line, data) in parts {
                    bytes.resize(bytes.len().next_multiple_of(self.alignment(data)), 0);
                    bytes.extend(self.data_bytes(data, 0).map_err(|problem| self.report(*line, problem))?);
                }
                Ok(bytes)
            }
            Contents::Art { picture, .. } => Ok(picture.cut(image)),
            Contents::Picture(picture) if asset.kind == Type::Palette => match self.console {
                Console::One => asset::colors(picture),
                Console::Two | Console::Station => asset::colors16(picture),
            },
            Contents::Picture(picture) if asset.kind == Type::Direct => {
                let all = asset::shrink(picture, self.asset_info(self.asset_index(&asset.name)?)?.levels);
                Ok(all.iter().map(asset::direct).collect::<Result<Vec<_>>>()?.concat())
            }
            Contents::Picture(picture) if asset.kind == Type::Indexed => {
                let palette = self.usable_colors(asset)?;
                let mut bytes = asset::match_colors(&asset::round(picture), &palette)?.pixels;
                // The smaller copies have colors in between, which the palette need not have.
                let all = asset::shrink(picture, self.asset_info(self.asset_index(&asset.name)?)?.levels);
                bytes.extend(all[1..].iter().flat_map(|copy| asset::nearest_colors(copy, &palette)));
                Ok(bytes)
            }
            Contents::Picture(picture) if self.console != Console::One => {
                Ok(asset::match_colors(&asset::round(picture), &self.usable_colors(asset)?)?.cut(image))
            }
            Contents::Picture(picture) => Ok(asset::match_colors(picture, &self.usable_colors(asset)?)?.cut(image)),
            Contents::Model(model) => self.mesh_bytes(asset, model),
            Contents::Sound(Sound { samples: bytes, .. }) | Contents::File(bytes) => Ok(bytes.clone()),
        }
    }

    /// The numbers of materials and parts are constants with the names that the model gives them.
    fn mesh_bytes(&self, asset: &Asset, model: &Model) -> Result<Vec<u8>> {
        let number = |name: &String, what: &str, limit: i64| -> Result<i64> {
            let fix = format!("write `{name} = 0`, with the number of the {what}");
            let good = name.starts_with(|c: char| c.is_ascii_alphabetic() || c == '_');
            if !good || !name.chars().all(|c| c.is_ascii_alphanumeric() || c == '_') {
                return problem(
                    format!("the model has a {what} `{name}`, which cannot be the name of a constant"),
                    "rename it in the model, with only letters, digits and `_`",
                );
            }
            if !matches!(self.symbols.get(name).map(|symbol| &symbol.what), Some(What::Constant(_))) {
                return problem(format!("the model has a {what} `{name}`, but no constant has that name"), fix);
            }
            self.eval_within(&Expr::Name(name.clone()), Place::Constant, &format!("the {what} `{name}`"), 0, limit)
        };
        let materials = model.materials.iter().map(|name| Ok(number(name, "material", 0xFFFF)? as u16));
        let several = match asset.options.get("parts") {
            Some(parts) => self.eval_within(parts, Place::Size, "`parts`", 0, 1)? == 1,
            None => false,
        };
        let parts = model.parts.iter().filter(|_| several).map(|name| Ok(number(name, "part", 15)? as u8));
        let radius = match asset.options.get("radius") {
            Some(radius) => self.eval_float(radius, Place::Size)?,
            None => 0.0,
        };
        model.mesh(&materials.collect::<Result<Vec<_>>>()?, &parts.collect::<Result<Vec<_>>>()?, radius)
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
        let bytes = self.asset_bytes(palette)?;
        // Colors that show nothing cannot stand for a pixel.
        let colors: Vec<Option<[u8; 3]>> = match self.console {
            Console::One => bytes.as_chunks::<4>().0.iter().map(|[r, g, b, _]| Some([*r, *g, *b])).collect(),
            Console::Two | Console::Station => {
                bytes.as_chunks::<2>().0.iter().map(|bytes| asset::shown(u16::from_le_bytes(*bytes))).collect()
            }
        };
        let base = match asset.options.get("base") {
            Some(base) => self.eval_within(base, Place::Size, "`base`", 0, 256 - colors.len() as i64)?,
            None => 0,
        };
        let indexed = (base..).zip(colors).filter_map(|(index, color)| Some((index as u8, color?)));
        Ok(indexed.filter(|(index, _)| *index != 0).collect())
    }
}
