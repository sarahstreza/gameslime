//! Works out the values of expressions.

use crate::asset;
use crate::console::Console;
use crate::error::{Problem, Result, closest, problem};
use crate::expr::{Expr, calculate, calculate_decimal};
use crate::lexer::visible_name;
use crate::program::{Program, What};

/// A number, and the bank it is an address in if it came from a label.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Value {
    pub number: i64,
    pub bank: Option<u8>,
}

/// What an expression can come to.
#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Number {
    Whole(Value),
    /// At least one number in it has a decimal point.
    Decimal(f64),
}

impl Number {
    fn decimal(self) -> Result<f64> {
        match self {
            Number::Whole(Value { bank: Some(_), .. }) => {
                problem("a label has no place in a floating-point number", "use the label where an address is needed")
            }
            Number::Whole(Value { number, .. }) => Ok(number as f64),
            Number::Decimal(number) => Ok(number),
        }
    }
}

/// Where an expression stands, which decides what it may refer to.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Place {
    /// Something that sets a size. Addresses are not known until every size is.
    Size,
    Constant,
    /// Code or data in a bank. Assets count as bank 0.
    Bank(u8),
}

/// How far something has been worked out.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Progress<T> {
    Started,
    Done(T),
    /// It has an error, which is already reported.
    Failed,
}

fn plain(number: i64) -> Result<Number> {
    Ok(Number::Whole(Value { number, bank: None }))
}

impl Program<'_> {
    /// A whole number or an address.
    pub fn eval(&self, expr: &Expr, place: Place) -> Result<Value> {
        match self.eval_any(expr, place)? {
            Number::Whole(value) => Ok(value),
            Number::Decimal(number) => {
                let fix = match self.console {
                    Console::One => "leave out the decimal point",
                    Console::Two | Console::Station => {
                        "leave out the decimal point, or use a floating-point instruction such as `movf`, or `.float`"
                    }
                };
                problem(format!("{number:?} has a decimal point, but a whole number is needed here"), fix)
            }
        }
    }

    /// A floating-point number of 32 bits. Whole numbers are fine too.
    pub fn eval_float(&self, expr: &Expr, place: Place) -> Result<f32> {
        let number = self.eval_any(expr, place)?.decimal()?;
        // This rounds to the nearest number, as the console does.
        let rounded = number as f32;
        if rounded.is_finite() {
            return Ok(rounded);
        }
        problem(format!("{number:?} is too large for a floating-point number"), "the largest is about 3.4 × 10^38")
    }

    pub fn eval_any(&self, expr: &Expr, place: Place) -> Result<Number> {
        match expr {
            Expr::Number(number) => plain(*number),
            Expr::Decimal(number) => Ok(Number::Decimal(*number)),
            Expr::Name(name) => self.eval_name(name, place),
            Expr::About(function, name) => plain(self.eval_about(function, name, place)?),
            Expr::Half(half, inner) => {
                let number = self.eval(inner, place)?.number;
                let what = format!("the value in `{half}( )`");
                let high = *half == "hi";
                plain(match self.console {
                    Console::One => word(number, &what)?.to_le_bytes()[usize::from(high)].into(),
                    Console::Two | Console::Station => {
                        ((long(number, &what)? >> (if high { 16 } else { 0 })) & 0xFFFF).into()
                    }
                })
            }
            Expr::Rgb(_) if self.console == Console::One => {
                problem("colors are 4 bytes on this console", "write red, green, blue and 0 with `.byte`")
            }
            Expr::Rgb(parts) => {
                let mut channels = [0; 3];
                for ((channel, part), name) in channels.iter_mut().zip(&**parts).zip(["red", "green", "blue"]) {
                    *channel = self.eval_within(part, place, name, 0, 255)? as u8;
                }
                plain(asset::color16(channels).into())
            }
            Expr::Unary(operator, inner) => match self.eval_any(inner, place)? {
                Number::Whole(Value { bank: Some(_), .. }) => no_label_math(operator),
                Number::Whole(value) if *operator == "-" => plain(calculate("-", 0, value.number)?),
                Number::Whole(value) => plain(!value.number),
                Number::Decimal(number) if *operator == "-" => Ok(Number::Decimal(-number)),
                Number::Decimal(_) => {
                    problem(format!("`{operator}` only works on whole numbers"), "leave out the decimal point")
                }
            },
            Expr::Binary(operator, a, b) => {
                let (a, b) = match (self.eval_any(a, place)?, self.eval_any(b, place)?) {
                    (Number::Whole(a), Number::Whole(b)) => (a, b),
                    (a, b) => {
                        return calculate_decimal(operator, a.decimal()?, b.decimal()?).map(Number::Decimal);
                    }
                };
                let bank = match (*operator, a.bank, b.bank) {
                    (_, None, None) => None,
                    ("+", bank, None) | ("+", None, bank) | ("-", bank @ Some(_), None) => bank,
                    ("-", Some(a), Some(b)) if a == b => None,
                    ("-", Some(_), Some(_)) => {
                        return problem("these labels are in different banks", "subtract labels from the same bank");
                    }
                    _ => return no_label_math(operator),
                };
                Ok(Number::Whole(Value { number: calculate(operator, a.number, b.number)?, bank }))
            }
        }
    }

    /// A value that cannot be an address of a label.
    pub fn eval_number(&self, expr: &Expr, place: Place) -> Result<i64> {
        let value = self.eval(expr, place)?;
        if value.bank.is_some() {
            return problem("this must be a plain number, not a label", "use a number or a constant");
        }
        Ok(value.number)
    }

    /// A plain number within limits.
    pub fn eval_within(&self, expr: &Expr, place: Place, what: &str, min: i64, max: i64) -> Result<i64> {
        let number = self.eval_number(expr, place)?;
        if (min..=max).contains(&number) {
            return Ok(number);
        }
        problem(format!("{what} is {number}"), format!("use {min} to {max}"))
    }

    fn eval_name(&self, name: &str, place: Place) -> Result<Number> {
        if let Some(number) = self.console.name(name) {
            return plain(number);
        }
        if self.console.looks_like_register(name) {
            return problem(
                format!("`{name}` is a register, but a number is needed here"),
                "values that are only known while the game runs need instructions",
            );
        }
        let symbol = self.find(name)?;
        let late = |what: &str, fix: &str| problem(format!("{what} `{}`", visible_name(name)), fix);
        match (&symbol.what, place) {
            (What::Constant(_), _) => self.eval_constant(name),
            (What::Asset(index), _) if self.console == Console::One => plain(*index as i64 + 1),
            (What::Asset(_), Place::Bank(_)) => {
                Ok(Number::Whole(Value { number: self.asset_address(name)?.1, bank: Some(0) }))
            }
            (What::Asset(_), _) => late(
                "this cannot depend on the address of the asset",
                "use the asset's name itself where its address is needed",
            ),
            (What::Variable(index), _) => match self.variables.get(*index).and_then(|v| v.address) {
                Some(address) => plain(address.into()),
                None => late("a size cannot depend on the address of", "use `sizeof( )`, a constant or a number"),
            },
            (What::Label { .. }, Place::Constant) => {
                late("a constant cannot contain the label", "use the label itself where the constant is used")
            }
            (What::Label { .. }, Place::Size) => {
                late("a size cannot depend on the label", "use `count( )`, a constant or a number")
            }
            (What::Label { bank, far, .. }, Place::Bank(here)) => {
                if *bank != 0 && *bank != here {
                    return self.other_bank(name, *bank, *far, here);
                }
                Ok(Number::Whole(Value { number: self.address(symbol)?.into(), bank: Some(*bank) }))
            }
        }
    }

    fn other_bank(&self, name: &str, bank: u8, far: bool, here: u8) -> Result<Number> {
        let name = visible_name(name);
        let fix = if far {
            format!("call it with `callf {name}`, or put `faraddr({name})` and `bank({name})` in a table")
        } else if here == 0 {
            format!("move `{name}` to bank 0, or reach it through a `.far` routine in bank {bank}")
        } else {
            format!("move `{name}` to bank 0 or bank {here}, or reach it through a `.far` routine in bank {bank}")
        };
        problem(format!("`{name}` is in bank {bank}, which bank {here} cannot see"), fix)
    }

    fn eval_constant(&self, name: &str) -> Result<Number> {
        let What::Constant(expr) = &self.find(name)?.what else { unreachable!("not a constant") };
        self.once(&self.constants, name, || self.eval_any(expr, Place::Constant))
    }

    fn eval_about(&self, function: &str, name: &str, place: Place) -> Result<i64> {
        let symbol = self.find(name)?;
        let shown = visible_name(name);
        let kind = symbol.what.describe();
        let wrong = |needs: &str| {
            problem(format!("`{function}( )` needs {needs}, but `{shown}` is {kind}"), format!("name {needs} instead"))
        };
        match (function, &symbol.what) {
            ("bank" | "faraddr", _) if self.console != Console::One => {
                problem(format!("there are no banks on {}", self.console.title()), format!("use `{shown}` itself"))
            }
            ("sizeof", What::Variable(index)) => self.variable_size(*index),
            ("sizeof", What::Asset(_)) => problem(
                format!("`sizeof( )` is for variables, but `{shown}` is an asset"),
                format!("use `count({shown})`"),
            ),
            ("sizeof", _) => wrong("a variable"),
            ("bank", What::Label { bank, .. }) => Ok((*bank).into()),
            ("bank", _) => wrong("a label"),
            ("faraddr", What::Label { bank: 0, .. }) => {
                problem(format!("`{shown}` is in bank 0, which is always visible"), format!("use `{shown}` itself"))
            }
            ("faraddr", What::Label { far: false, .. }) => problem(
                format!("`{shown}` is not a `.far` routine"),
                format!("declare it with `.far {shown}:` and end it with `retf`"),
            ),
            ("faraddr", What::Label { .. }) if !matches!(place, Place::Bank(_)) => problem(
                format!("this cannot depend on the address of `{shown}`"),
                "use `faraddr( )` where the value is needed",
            ),
            ("faraddr", What::Label { .. }) => Ok(self.address(symbol)?.into()),
            ("faraddr", _) => wrong("a `.far` routine"),
            (_, What::Asset(index)) => {
                let info = self.asset_info(*index)?;
                use crate::asset::Type::{Direct, Indexed, Pcm, Sprites, Tilemap};
                let two = self.console != Console::One;
                match (function, info.kind) {
                    ("count", _) => Ok(info.count() as i64),
                    ("rate", Pcm) => Ok(info.rate.into()),
                    ("loop", Pcm) => Ok(info.loop_point.map_or(self.console.no_loop(), i64::from)),
                    ("format", Pcm) if two => Ok(info.format.into()),
                    ("format", _) if !two => problem(
                        "`format( )` is only on Game Slime 2",
                        "remove it: every sound is 8-bit and mono on this console",
                    ),
                    ("levels", _) if !two => {
                        problem("`levels( )` is only on Game Slime 2", "remove it: this console has no 3D unit")
                    }
                    ("width", Tilemap | Indexed | Direct) => Ok(info.width.into()),
                    ("width", Sprites) if two => Ok(info.width.into()),
                    ("height", Tilemap | Indexed | Direct) => Ok(info.height.into()),
                    ("height", Sprites) if two => Ok(info.height.into()),
                    ("levels", Indexed | Direct) => Ok(info.levels.into()),
                    ("levels", _) => wrong("an `indexed` or `direct` asset"),
                    ("rate" | "loop" | "format", _) => wrong("a `pcm` asset"),
                    _ if two => wrong("a `sprites`, `tilemap`, `indexed` or `direct` asset"),
                    _ => wrong("a `tilemap` asset"),
                }
            }
            _ => wrong("an asset"),
        }
    }

    /// Look up a name that the program defines.
    pub fn find(&self, name: &str) -> Result<&crate::program::Symbol> {
        if let Some(symbol) = self.symbols.get(name) {
            return Ok(symbol);
        }
        let shown = visible_name(name);
        if shown.starts_with('@') {
            let scope = name.split('@').next().unwrap_or_default();
            let nearby = self.symbols.keys().filter(|key| key.split_once('@').is_some_and(|(owner, _)| owner == scope));
            let fix = closest(shown, nearby.map(|key| visible_name(key))).map_or_else(
                || "local labels are only visible until the next global label".into(),
                |label| format!("did you mean `{label}`?"),
            );
            return problem(format!("there is no label `{shown}` under `{scope}`"), fix);
        }
        if self.broken.contains(name) {
            return Err(Problem::reported());
        }
        let globals = self.symbols.keys().map(String::as_str).filter(|key| !key.contains('@'));
        let known = globals.chain(self.console.names().map(|name| -> &str { name }));
        let fix = match closest(name, known) {
            Some(known) => format!("did you mean `{known}`?"),
            None => "define it, or check its spelling".into(),
        };
        problem(format!("unknown name `{name}`"), fix)
    }
}

fn no_label_math<T>(operator: &str) -> Result<T> {
    problem(
        format!("`{operator}` does not work on a label"),
        "only add or subtract a number, subtract another label, or use `lo( )` and `hi( )`",
    )
}

/// Check that a number fits in 16 bits.
pub fn word(number: i64, what: &str) -> Result<u16> {
    match number {
        -0x8000..=0xFFFF => Ok(number as u16),
        _ => problem(format!("{what} is {number}, which does not fit in 16 bits"), "use -32768 to 65535"),
    }
}

/// Check that a number fits in 32 bits.
pub fn long(number: i64, what: &str) -> Result<u32> {
    match number {
        -0x8000_0000..=0xFFFF_FFFF => Ok(number as u32),
        _ => problem(format!("{what} is {number}, which does not fit in 32 bits"), "use -2147483648 to 4294967295"),
    }
}

/// Check that a number fits in a byte.
pub fn byte(value: Value, what: &str) -> Result<u8> {
    match value {
        Value { bank: Some(_), .. } => {
            problem(format!("an address does not fit in a byte {what}"), "use `lo( )` or `hi( )`, or a 16-bit form")
        }
        Value { number: number @ -0x80..=0xFF, .. } => Ok(number as u8),
        Value { number, .. } => problem(format!("{number} does not fit in a byte {what}"), "use -128 to 255"),
    }
}
