//! Works out the values of expressions.

use crate::error::{Problem, Result, closest, problem};
use crate::expr::{Expr, calculate};
use crate::lexer::visible_name;
use crate::names;
use crate::program::{Program, What};
use crate::reserved;

/// A number, and the bank it is an address in if it came from a label.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Value {
    pub number: i64,
    pub bank: Option<u8>,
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

fn plain(number: i64) -> Result<Value> {
    Ok(Value { number, bank: None })
}

impl Program<'_> {
    pub fn eval(&self, expr: &Expr, place: Place) -> Result<Value> {
        match expr {
            Expr::Number(number) => plain(*number),
            Expr::Name(name) => self.eval_name(name, place),
            Expr::About(function, name) => plain(self.eval_about(function, name, place)?),
            Expr::Half(half, inner) => {
                let number = self.eval(inner, place)?.number;
                let number = word(number, &format!("the value in `{half}( )`"))?;
                plain(i64::from(number.to_le_bytes()[usize::from(*half == "hi")]))
            }
            Expr::Unary(operator, inner) => {
                let value = self.eval(inner, place)?;
                if value.bank.is_some() {
                    return no_label_math(operator);
                }
                if *operator == "-" { plain(calculate("-", 0, value.number)?) } else { plain(!value.number) }
            }
            Expr::Binary(operator, a, b) => {
                let (a, b) = (self.eval(a, place)?, self.eval(b, place)?);
                let bank = match (*operator, a.bank, b.bank) {
                    (_, None, None) => None,
                    ("+", bank, None) | ("+", None, bank) | ("-", bank @ Some(_), None) => bank,
                    ("-", Some(a), Some(b)) if a == b => None,
                    ("-", Some(_), Some(_)) => {
                        return problem("these labels are in different banks", "subtract labels from the same bank");
                    }
                    _ => return no_label_math(operator),
                };
                Ok(Value { number: calculate(operator, a.number, b.number)?, bank })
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

    fn eval_name(&self, name: &str, place: Place) -> Result<Value> {
        if let Some(number) = names::value(name) {
            return plain(number);
        }
        if reserved::looks_like_register(name) {
            return problem(
                format!("`{name}` is a register, but a number is needed here"),
                "values that are only known while the game runs need instructions",
            );
        }
        let symbol = self.find(name)?;
        let late = |what: &str, fix: &str| problem(format!("{what} `{}`", visible_name(name)), fix);
        match (&symbol.what, place) {
            (What::Constant(_), _) => plain(self.eval_constant(name)?),
            (What::Asset(index), _) => plain(*index as i64 + 1),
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
                Ok(Value { number: self.address(symbol)?.into(), bank: Some(*bank) })
            }
        }
    }

    fn other_bank(&self, name: &str, bank: u8, far: bool, here: u8) -> Result<Value> {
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

    fn eval_constant(&self, name: &str) -> Result<i64> {
        let What::Constant(expr) = &self.find(name)?.what else { unreachable!("not a constant") };
        self.once(&self.constants, name, || self.eval_number(expr, Place::Constant))
    }

    fn eval_about(&self, function: &str, name: &str, place: Place) -> Result<i64> {
        let symbol = self.find(name)?;
        let shown = visible_name(name);
        let kind = symbol.what.describe();
        let wrong = |needs: &str| {
            problem(format!("`{function}( )` needs {needs}, but `{shown}` is {kind}"), format!("name {needs} instead"))
        };
        match (function, &symbol.what) {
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
                use crate::asset::Type::{Pcm, Tilemap};
                match (function, info.kind) {
                    ("count", _) => Ok(info.count() as i64),
                    ("rate", Pcm) => Ok(info.rate.into()),
                    ("loop", Pcm) => Ok(info.loop_point.into()),
                    ("width", Tilemap) => Ok(info.width.into()),
                    ("height", Tilemap) => Ok(info.height.into()),
                    ("rate" | "loop", _) => wrong("a `pcm` asset"),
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
        let known = globals.chain(names::all().map(|name| -> &str { name }));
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
