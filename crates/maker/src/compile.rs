//! Turns the handlers of one object into assembly. `engine/main.asm` explains A and B, the two
//! sets of registers that hold numbers. While a script runs, w3 points to its object.

use crate::Errors;
use crate::number::Number;
use crate::project::list;
use crate::scope::{Known, Scope, each, suggest, symbol};
use crate::script::{Action, Event, Expr, Handler, KEYWORDS, Operator, Statement};
use crate::words::{self, BUTTONS, CALLS, GLOBALS, Kind, PROPERTIES, Store};
use slime_asm::error::{Problem, Result, closest, problem};

/// A line of assembly, and the line of the project it came from.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Code {
    pub text: String,
    pub from: usize,
}

/// A script as one far routine.
pub struct Routine {
    pub code: Vec<Code>,
}

/// The label of a handler.
pub fn label(object: &str, handler: &Handler) -> String {
    match &handler.event {
        Event::Start => format!("script_{object}__on_start"),
        Event::Update => format!("script_{object}__on_update"),
        Event::Timer => format!("script_{object}__on_timer"),
        Event::Leave => format!("script_{object}__on_leave"),
        Event::Touch(name) => format!("script_{object}__touch_{name}"),
        Event::Routine(name) => format!("script_{object}__to_{name}"),
    }
}

/// The offset of an object's own variable, as the assembler names it.
pub fn own_name(object: &str, variable: &str) -> String {
    format!("own_{object}__{variable}")
}

pub fn shared_name(variable: &str) -> String {
    format!("shared_{variable}")
}

/// The object that a variable belongs to.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Base {
    /// w3.
    This,
    /// The word at `other` or `new_object`.
    Pointer(&'static str),
    /// The first object of a kind.
    First(usize),
}

/// Somewhere that holds a value.
#[derive(Clone, PartialEq, Eq, Debug)]
enum Spot {
    /// A fixed address.
    Fixed(String, Store),
    /// An offset in an object.
    Of(Base, String, Store),
}

/// A spot, and what scripts may do with it.
struct Variable {
    spot: Spot,
    kind: Kind,
    can_set: bool,
}

/// A value that can be loaded without working anything out.
#[derive(Clone, PartialEq, Eq, Debug)]
enum Simple {
    Number(Number),
    /// A name of the assembler, for a whole number.
    Symbol(String),
    Spot(Spot),
}

/// What `other` or `new` stands for at some point in a script.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Referred {
    Nothing,
    Object(usize),
    /// A tile, for `other` only.
    Tile,
}

struct Compiler<'a> {
    scope: &'a Scope<'a>,
    object: usize,
    other: Referred,
    new: Referred,
    code: Vec<Code>,
    /// Texts to put after the code: a label and the letters.
    texts: Vec<(String, String)>,
    /// The line being compiled.
    line: usize,
    labels: usize,
    /// How many loops have a word on the stack.
    counters: usize,
}

/// Compile every handler of an object.
pub fn object(scope: &Scope, object: usize, errors: &mut Errors) -> Vec<Routine> {
    let name = &scope.project.objects[object].name;
    let mut routines = Vec::new();
    for handler in &scope.project.objects[object].handlers {
        let other = match &handler.event {
            Event::Touch(touched) => {
                errors.check(handler.line, touched_thing(scope, touched)).unwrap_or(Referred::Nothing)
            }
            _ => Referred::Nothing,
        };
        let mut compiler = Compiler {
            scope,
            object,
            other,
            new: Referred::Nothing,
            code: Vec::new(),
            texts: Vec::new(),
            line: handler.line,
            labels: 0,
            counters: 0,
        };
        let label = label(name, handler);
        compiler.write(format!("; {name}, {}", handler.event));
        compiler.write(format!(".far {label}:"));
        compiler.block(&handler.body, errors);
        compiler.line = handler.line;
        compiler.op("retf");
        for (label, text) in std::mem::take(&mut compiler.texts) {
            compiler.write(format!("{label}: .byte \"{text}\", 0"));
        }
        routines.push(Routine { code: compiler.code });
    }
    routines
}

/// The object or tile that `on touch` or `touching` names.
fn touched_thing(scope: &Scope, name: &str) -> Result<Referred> {
    let object = scope.object(name);
    let is_tile = scope.names(Kind::Tile).contains(&name);
    match (object, is_tile) {
        (Some(_), true) => problem(format!("`{name}` is both an object and a tile"), "give one of them another name"),
        (Some(object), false) => Ok(Referred::Object(object)),
        (None, true) => Ok(Referred::Tile),
        (None, false) => {
            let names = [scope.names(Kind::Object), scope.names(Kind::Tile)].concat();
            problem(format!("no object or tile is called `{name}`"), suggest(Kind::Object, name, &names))
        }
    }
}

/// Whether statements may change what `new` stands for.
fn may_spawn(statements: &[Statement]) -> bool {
    let mut found = false;
    each(statements, &mut |statement| {
        let Action::Call { name, .. } = &statement.what else { return };
        // A part of the script could spawn, and it has no name that is built in.
        found |= name == "spawn" || !words::is_built_in(name);
    });
    found
}

impl Compiler<'_> {
    fn write(&mut self, text: String) {
        self.code.push(Code { text, from: self.line });
    }

    fn op(&mut self, text: impl AsRef<str>) {
        let text = text.as_ref();
        let (name, rest) = text.split_once(' ').unwrap_or((text, ""));
        self.write(format!("        {name:<4} {rest}").trim_end().to_string());
    }

    fn new_label(&mut self) -> String {
        self.labels += 1;
        format!("@l{}", self.labels)
    }

    fn place_label(&mut self, label: &str) {
        self.write(format!("{label}:"));
    }

    // ---- Statements ----

    fn block(&mut self, statements: &[Statement], errors: &mut Errors) {
        for statement in statements {
            self.line = statement.line;
            self.write(format!("        ; {}", statement.text));
            let result = self.statement(statement, errors);
            errors.check(statement.line, result);
        }
    }

    /// Compile statements that may not run, or may run again.
    fn inner_block(&mut self, statements: &[Statement], repeats: bool, errors: &mut Errors) {
        let before = self.new;
        let spawns = may_spawn(statements);
        if repeats && spawns {
            self.new = Referred::Nothing;
        }
        self.block(statements, errors);
        self.new = if spawns { Referred::Nothing } else { before };
    }

    fn statement(&mut self, statement: &Statement, errors: &mut Errors) -> Result<()> {
        match &statement.what {
            Action::Set { target, value } => self.set(target, value),
            Action::Call { name, arguments } => self.call_statement(name, arguments),
            Action::Stop => {
                for _ in 0..self.counters {
                    self.op("popw w0");
                }
                self.op("retf");
                Ok(())
            }
            Action::If { condition, then, otherwise } => {
                let (no, end) = (self.new_label(), self.new_label());
                // Report a bad condition, but still look at what is inside.
                let result = self.jump(condition, false, &no);
                let before = self.new;
                self.inner_block(then, false, errors);
                if !otherwise.is_empty() {
                    self.op(format!("jmp {end}"));
                }
                self.place_label(&no);
                let after_then = std::mem::replace(&mut self.new, before);
                self.inner_block(otherwise, false, errors);
                if after_then == Referred::Nothing {
                    self.new = Referred::Nothing;
                }
                if !otherwise.is_empty() {
                    self.place_label(&end);
                }
                result
            }
            Action::While { condition, body } => {
                let (again, end) = (self.new_label(), self.new_label());
                self.place_label(&again);
                let result = self.jump(condition, false, &end);
                self.inner_block(body, true, errors);
                self.op(format!("jmp {again}"));
                self.place_label(&end);
                result
            }
            Action::Repeat { count, body } => {
                let (again, end) = (self.new_label(), self.new_label());
                let result = self.number(count);
                self.op("cmpw w1, #1");
                self.op(format!("jlts {end}"));
                self.place_label(&again);
                self.op("pushw w1");
                self.counters += 1;
                self.inner_block(body, true, errors);
                self.counters -= 1;
                self.op("popw w1");
                self.op("subw w1, #1");
                self.op(format!("jne {again}"));
                self.place_label(&end);
                result
            }
        }
    }

    fn set(&mut self, target: &Expr, value: &Expr) -> Result<()> {
        let (name, variable) = match target {
            Expr::Name(name) => (name.clone(), self.variable(name)?),
            Expr::Member(object, member) => (format!("{object}.{member}"), self.member(object, member)?),
            _ => return problem("this cannot be set", "write a variable before the `=`"),
        };
        if !variable.can_set {
            return problem(format!("`{name}` cannot be set"), "the game works it out; you can only read it");
        }
        self.value_as(value, variable.kind)?;
        if variable.kind == Kind::Image
            && let Spot::Of(base, _, Store::Byte) = &variable.spot
        {
            self.point_to(*base);
            self.op("call set_image");
            return Ok(());
        }
        self.store(&variable.spot);
        Ok(())
    }

    fn call_statement(&mut self, name: &str, arguments: &[Expr]) -> Result<()> {
        let routine = Event::Routine(name.into());
        let object = &self.scope.project.objects[self.object];
        if let Some(handler) = object.handlers.iter().find(|handler| handler.event == routine) {
            if !arguments.is_empty() {
                return problem(format!("`{name}` takes nothing in its parentheses"), format!("write `{name}()`"));
            }
            let label = label(&object.name, handler);
            self.op(format!("callf {label}"));
            self.new = Referred::Nothing;
            return Ok(());
        }
        let call = self.find_call(name)?;
        if call.gives.is_some() {
            return problem(
                format!("`{name}` gives a value, and nothing uses it"),
                format!("put it in a condition or a variable, as in `n = {}`", call.form),
            );
        }
        if name != "write" {
            check_count(call, arguments)?;
        }
        match name {
            "spawn" => {
                let object = self.object_named(&arguments[0], "spawn")?;
                self.spot(&arguments[1], &arguments[2])?;
                self.op(format!("mov r0, #{}", self.object_symbol(object)));
                self.op("call spawn_object");
                self.new = Referred::Object(object);
            }
            "remove" => self.remove(&arguments[0])?,
            "set_tile" => {
                self.spot(&arguments[0], &arguments[1])?;
                self.value_as(&arguments[2], Kind::Tile)?;
                self.op("mov r0, r2");
                self.op("call set_tile_at");
            }
            "play" => {
                self.value_as(&arguments[0], Kind::Sound)?;
                self.op("mov r0, r2");
                self.op("call play_sound");
            }
            "go" => {
                self.value_as(&arguments[0], Kind::Room)?;
                self.op("st [next_level], r2");
            }
            "restart" => {
                self.op("mov r0, #1");
                self.op("st [restart_wanted], r0");
            }
            "clear_text" => self.op("call clear_text"),
            _ => self.write_text(arguments)?,
        }
        Ok(())
    }

    /// Put x and y in `spot_x` and `spot_y`.
    fn spot(&mut self, x: &Expr, y: &Expr) -> Result<()> {
        self.number(x)?;
        self.op("stw [spot_x], w1");
        self.number(y)?;
        self.op("stw [spot_y], w1");
        Ok(())
    }

    fn remove(&mut self, what: &Expr) -> Result<()> {
        let Expr::Name(name) = what else {
            return problem("`remove` needs an object", "write `remove(self)` or `remove(other)`");
        };
        if name == "other" && self.other == Referred::Tile {
            for (from, to) in [("touched_x", "spot_x"), ("touched_y", "spot_y")] {
                self.op(format!("ldw w0, [{from}]"));
                self.op(format!("stw [{to}], w0"));
            }
            self.op("mov r0, #0");
            self.op("call set_tile_at");
            return Ok(());
        }
        let (base, _) = self.base(name)?;
        self.point_to(base);
        self.op("call remove_object");
        Ok(())
    }

    fn write_text(&mut self, arguments: &[Expr]) -> Result<()> {
        let [column, row, items @ ..] = arguments else {
            return problem(
                "`write` needs a column and a row",
                "write `write(0, 0, \"HELLO\")`, with each from 0 to 15",
            );
        };
        if items.is_empty() {
            return problem(
                "`write` has nothing to write",
                "add text or a number after the row, as in `write(0, 0, \"HELLO\")`",
            );
        }
        self.both(column, row)?;
        self.op("call write_at");
        for (i, item) in items.iter().enumerate() {
            if let Expr::Text(text) = item {
                let letters = letters(text)?;
                let label = format!("@text{}", self.texts.len() + 1);
                self.op(format!("movw w2, #{label}"));
                self.op("call write_text");
                self.texts.push((label, letters));
                continue;
            }
            self.number(item)?;
            self.op(if i + 1 == items.len() { "call write_last_number" } else { "call write_number" });
        }
        Ok(())
    }

    // ---- Names ----

    fn object_symbol(&self, object: usize) -> String {
        symbol(Kind::Object, &self.scope.project.objects[object].name)
    }

    fn find_call(&self, name: &str) -> Result<&'static words::Call> {
        if let Some(call) = CALLS.iter().find(|call| call.name == name) {
            return Ok(call);
        }
        let routines =
            self.scope.project.objects[self.object].handlers.iter().filter_map(|handler| match &handler.event {
                Event::Routine(name) => Some(name.as_str()),
                _ => None,
            });
        let fix = match closest(name, CALLS.iter().map(|call| call.name).chain(routines)) {
            Some(name) => format!("did you mean `{name}`?"),
            None => format!("add `to {name}` to this script, with what it does under it"),
        };
        problem(format!("nothing is called `{name}(`"), fix)
    }

    /// An object that a call takes by name.
    fn object_named(&self, argument: &Expr, call: &str) -> Result<usize> {
        let names = self.scope.names(Kind::Object);
        match argument {
            Expr::Name(name) => match self.scope.object(name) {
                Some(object) => Ok(object),
                None => problem(format!("there is no object called `{name}`"), suggest(Kind::Object, name, &names)),
            },
            _ => {
                problem(format!("`{call}` needs the name of an object"), format!("use one of these: {}", list(&names)))
            }
        }
    }

    /// The object that a word before a `.` stands for, and its kind.
    fn base(&self, name: &str) -> Result<(Base, usize)> {
        match (name, self.other, self.new) {
            ("self", ..) => Ok((Base::This, self.object)),
            ("other", Referred::Object(object), _) => Ok((Base::Pointer("other"), object)),
            ("other", Referred::Tile, _) => {
                problem("`other` is a tile here", "use only its `x` and `y`, or `remove(other)`")
            }
            ("other", ..) => problem("there is no `other` here", "use it under `on touch Name`, for what is touched"),
            ("new", _, Referred::Object(object)) => Ok((Base::Pointer("new_object"), object)),
            ("new", ..) => problem(
                "it is not certain what `new` is here",
                "use it after `spawn`, with nothing indented in between",
            ),
            _ => match self.scope.object(name) {
                Some(object) => Ok((Base::First(object), object)),
                None => {
                    let names = self.scope.names(Kind::Object);
                    problem(format!("there is no object called `{name}`"), suggest(Kind::Object, name, &names))
                }
            },
        }
    }

    /// A variable written as a single word.
    fn variable(&self, name: &str) -> Result<Variable> {
        if let Some(variable) = self.variable_of(Base::This, self.object, name) {
            return Ok(variable);
        }
        if let Some((global, address)) = GLOBALS.iter().find(|(global, _)| global.name == name) {
            let spot = Spot::Fixed(address.to_string(), global.store);
            return Ok(Variable { spot, kind: global.kind, can_set: global.can_set });
        }
        if let Some(shared) = self.scope.shared.iter().find(|shared| shared.name == name) {
            let spot = Spot::Fixed(shared_name(name), Store::Number);
            return Ok(Variable { spot, kind: shared.kind, can_set: true });
        }
        Err(self.unknown(name))
    }

    fn unknown(&self, name: &str) -> Problem {
        let kind = self.scope.kinds_named(name).first().copied().or(self.scope.object(name).map(|_| Kind::Object));
        if let Some(kind) = kind {
            let fix = match kind {
                Kind::Object => format!("use one of its variables, as in `{name}.x`"),
                Kind::Image => format!("write `image = {name}` to show it"),
                Kind::Sound => format!("write `play({name})` to hear it"),
                Kind::Room => format!("write `go({name})` to go there"),
                _ => format!("use it with `tile_at` or `set_tile`, as in `tile_at(x, y) == {name}`"),
            };
            return Problem { message: format!("`{name}` is {}, not a variable", kind.describe()), fix };
        }
        let own = self.scope.own[self.object].iter().map(|own| own.name.as_str());
        let shared = self.scope.shared.iter().map(|shared| shared.name.as_str());
        let built_in =
            PROPERTIES.iter().map(|property| property.name).chain(GLOBALS.iter().map(|(global, _)| global.name));
        let fix = match closest(name, own.chain(shared).chain(built_in).chain(KEYWORDS)) {
            Some(name) => format!("did you mean `{name}`?"),
            None => format!("set it first, as in `{name} = 0` under `on start`"),
        };
        Problem { message: format!("nothing is called `{name}`"), fix }
    }

    /// A variable written as `object.name`.
    fn member(&self, object: &str, name: &str) -> Result<Variable> {
        if object == "other" && self.other == Referred::Tile && (name == "x" || name == "y") {
            let spot = Spot::Fixed(format!("touched_{name}"), Store::Word);
            return Ok(Variable { spot, kind: Kind::Number, can_set: false });
        }
        let (base, of) = self.base(object)?;
        if let Some(variable) = self.variable_of(base, of, name) {
            return Ok(variable);
        }
        let own = self.scope.own[of].iter().map(|own| own.name.as_str());
        let fix = match closest(name, own.chain(PROPERTIES.iter().map(|property| property.name))) {
            Some(name) => format!("did you mean `{object}.{name}`?"),
            None => format!("add `variable {name} = 0` to it"),
        };
        problem(format!("`{}` has no variable `{name}`", self.scope.project.objects[of].name), fix)
    }

    /// A variable that every object of a kind has.
    fn variable_of(&self, base: Base, object: usize, name: &str) -> Option<Variable> {
        if let Some(property) = PROPERTIES.iter().find(|property| property.name == name) {
            let spot = Spot::Of(base, format!("OBJECT_{}", name.to_uppercase()), property.store);
            return Some(Variable { spot, kind: property.kind, can_set: property.can_set });
        }
        let Known { name, kind, .. } = self.scope.own[object].iter().find(|own| own.name == name)?;
        let offset = own_name(&self.scope.project.objects[object].name, name);
        Some(Variable { spot: Spot::Of(base, offset, Store::Number), kind: *kind, can_set: true })
    }

    // ---- Loading and storing ----

    /// Put the address of an object in w2. Finding the first of a kind changes A.
    fn point_to(&mut self, base: Base) {
        match base {
            Base::This => self.op("movw w2, w3"),
            Base::Pointer(name) => self.op(format!("ldw w2, [{name}]")),
            Base::First(object) => {
                self.op("push r0");
                self.op("pushw w1");
                self.op(format!("mov r0, #{}", self.object_symbol(object)));
                self.op("call first_object");
                self.op("popw w1");
                self.op("pop r0");
            }
        }
    }

    /// The operands that read each part of a spot: the fraction, then the whole part. It may point
    /// w2 to an object first.
    fn operands(&mut self, spot: &Spot) -> (String, String) {
        let (pointer, offset, store) = match spot {
            Spot::Fixed(address, store) => {
                let whole = if *store == Store::Number { format!("[{address} + 1]") } else { format!("[{address}]") };
                return (format!("[{address}]"), whole);
            }
            Spot::Of(base, offset, store) => {
                if *base != Base::This {
                    self.point_to(*base);
                }
                (if *base == Base::This { "w3" } else { "w2" }, offset, *store)
            }
        };
        let whole =
            if store == Store::Number { format!("[{pointer}+{offset} + 1]") } else { format!("[{pointer}+{offset}]") };
        (format!("[{pointer}+{offset}]"), whole)
    }

    fn store_of(spot: &Spot) -> Store {
        match spot {
            Spot::Fixed(_, store) | Spot::Of(_, _, store) => *store,
        }
    }

    /// Load A or B. Loading one leaves the other alone, unless `changes_b` says otherwise.
    fn load(&mut self, value: &Simple, into_b: bool) {
        let (fraction, whole, low, high) = if into_b { ("r1", "w2", "r4", "r5") } else { ("r0", "w1", "r2", "r3") };
        match value {
            Simple::Number(number) => {
                self.op(format!("mov {fraction}, #{}", number.fraction()));
                self.op(format!("movw {whole}, #{}", number.floor()));
            }
            Simple::Symbol(name) => {
                self.op(format!("mov {fraction}, #0"));
                self.op(format!("movw {whole}, #{name}"));
            }
            Simple::Spot(spot) => {
                let (fraction_at, whole_at) = self.operands(spot);
                match Self::store_of(spot) {
                    Store::Number => {
                        self.op(format!("ld {fraction}, {fraction_at}"));
                        self.op(format!("ldw {whole}, {whole_at}"));
                    }
                    Store::Word => {
                        self.op(format!("ldw {whole}, {whole_at}"));
                        self.op(format!("mov {fraction}, #0"));
                    }
                    Store::Byte => {
                        self.op(format!("ld {low}, {whole_at}"));
                        self.op(format!("mov {high}, #0"));
                        self.op(format!("mov {fraction}, #0"));
                    }
                }
            }
        }
    }

    /// Store A.
    fn store(&mut self, spot: &Spot) {
        let (fraction_at, whole_at) = self.operands(spot);
        match Self::store_of(spot) {
            Store::Number => {
                self.op(format!("st {fraction_at}, r0"));
                self.op(format!("stw {whole_at}, w1"));
            }
            Store::Word => self.op(format!("stw {whole_at}, w1")),
            Store::Byte => self.op(format!("st {whole_at}, r2")),
        }
    }

    /// Whether loading a value goes through w2, which is part of B.
    fn changes_b(value: &Simple) -> bool {
        matches!(value, Simple::Spot(Spot::Of(base, ..)) if *base != Base::This)
    }

    /// Whether loading a value leaves A alone.
    fn keeps_a(value: &Simple) -> bool {
        !matches!(value, Simple::Spot(Spot::Of(Base::First(_), ..)))
    }

    // ---- Expressions ----

    /// The value of a number that needs no working out while the game runs.
    fn constant(expr: &Expr) -> Option<Number> {
        match expr {
            Expr::Number(number) => Some(*number),
            Expr::Name(name) if name == "true" => Some(Number::whole(1)),
            Expr::Name(name) if name == "false" => Some(Number::ZERO),
            Expr::Negate(value) => Number::ZERO.minus(Self::constant(value)?),
            Expr::Binary(operator, left, right) => {
                let (left, right) = (Self::constant(left)?, Self::constant(right)?);
                match operator {
                    Operator::Add => left.plus(right),
                    Operator::Subtract => left.minus(right),
                    Operator::Multiply => left.multiply(right),
                    Operator::Divide => left.divide(right),
                    _ => None,
                }
            }
            _ => None,
        }
    }

    /// An expression as a simple value of the kind that is wanted, if it is one.
    fn simple(&self, expr: &Expr, wanted: Kind) -> Result<Option<Simple>> {
        if let Some(number) = Self::constant(expr) {
            check_kind(Kind::Number, wanted, || number.to_string())?;
            return Ok(Some(Simple::Number(number)));
        }
        let (text, variable) = match expr {
            Expr::Name(name) => match self.variable(name) {
                Ok(variable) => (name.clone(), variable),
                Err(unknown) => {
                    if wanted == Kind::Number {
                        return Err(unknown);
                    }
                    return match self.scope.symbol(wanted, name) {
                        Ok(symbol) => Ok(Some(Simple::Symbol(symbol))),
                        Err(no_such) => Err(no_such),
                    };
                }
            },
            Expr::Member(object, member) => (format!("{object}.{member}"), self.member(object, member)?),
            _ => return Ok(None),
        };
        check_kind(variable.kind, wanted, || format!("`{text}`"))?;
        Ok(Some(Simple::Spot(variable.spot)))
    }

    fn number(&mut self, expr: &Expr) -> Result<()> {
        self.value_as(expr, Kind::Number)
    }

    /// Work out an expression into A.
    fn value_as(&mut self, expr: &Expr, wanted: Kind) -> Result<()> {
        if let Some(simple) = self.simple(expr, wanted)? {
            self.load(&simple, false);
            return Ok(());
        }
        let gives = match expr {
            Expr::Call(name, _) => self.find_value(name)?.gives.unwrap_or(Kind::Number),
            Expr::Text(_) => Kind::Text,
            _ => Kind::Number,
        };
        check_kind(gives, wanted, || match expr {
            Expr::Call(name, _) => format!("`{name}(...)`"),
            Expr::Text(text) => format!("\"{text}\""),
            _ => "this".into(),
        })?;
        match expr {
            Expr::Negate(value) => {
                self.number(value)?;
                self.op("call negate");
            }
            Expr::Binary(operator, left, right) if !is_question(*operator) => {
                self.arithmetic(*operator, left, right)?
            }
            Expr::Call(name, arguments) if name != "held" && name != "pressed" => self.call(name, arguments)?,
            _ => {
                // A question gives 1 for yes and 0 for no.
                let (no, end) = (self.new_label(), self.new_label());
                self.jump(expr, false, &no)?;
                self.load(&Simple::Number(Number::whole(1)), false);
                self.op(format!("jmp {end}"));
                self.place_label(&no);
                self.load(&Simple::Number(Number::ZERO), false);
                self.place_label(&end);
            }
        }
        Ok(())
    }

    /// Work out two numbers into A and B.
    fn both(&mut self, left: &Expr, right: &Expr) -> Result<()> {
        self.both_as(left, right, Kind::Number)
    }

    fn both_as(&mut self, left: &Expr, right: &Expr, kind: Kind) -> Result<()> {
        if let Some(simple) = self.simple(right, kind)?.filter(Self::keeps_a) {
            self.value_as(left, kind)?;
            self.load(&simple, true);
            return Ok(());
        }
        if let Some(simple) = self.simple(left, kind)?.filter(|simple| !Self::changes_b(simple)) {
            self.value_as(right, kind)?;
            self.op("mov r1, r0");
            self.op("movw w2, w1");
            self.load(&simple, false);
            return Ok(());
        }
        self.value_as(left, kind)?;
        self.op("push r0");
        self.op("pushw w1");
        self.value_as(right, kind)?;
        self.op("mov r1, r0");
        self.op("movw w2, w1");
        self.op("popw w1");
        self.op("pop r0");
        Ok(())
    }

    fn arithmetic(&mut self, operator: Operator, left: &Expr, right: &Expr) -> Result<()> {
        let adds = matches!(operator, Operator::Add | Operator::Subtract);
        if let (true, Some(number)) = (adds, Self::constant(right)) {
            self.number(left)?;
            let (whole, carry, word) =
                if operator == Operator::Add { ("add", "adc", "addw") } else { ("sub", "sbc", "subw") };
            if number.is_whole() {
                self.op(format!("{word} w1, #{}", number.floor()));
            } else {
                let [low, high] = number.floor().to_le_bytes();
                self.op(format!("{whole} r0, #{}", number.fraction()));
                self.op(format!("{carry} r2, #{low}"));
                self.op(format!("{carry} r3, #{high}"));
            }
            return Ok(());
        }
        if matches!(operator, Operator::Divide | Operator::Remainder) && Self::constant(right) == Some(Number::ZERO) {
            return problem("this divides by 0", "divide by another number");
        }
        self.both(left, right)?;
        match operator {
            Operator::Add => self.each_part("add", "adc"),
            Operator::Subtract => self.each_part("sub", "sbc"),
            Operator::Multiply => self.op("call multiply"),
            _ => {
                self.op(if operator == Operator::Divide { "call divide" } else { "call modulo" });
                self.stop_if_divided_by_zero(right);
            }
        }
        Ok(())
    }

    /// Do something to A with B, a byte at a time.
    fn each_part(&mut self, first: &str, rest: &str) {
        self.op(format!("{first} r0, r1"));
        self.op(format!("{rest} r2, r4"));
        self.op(format!("{rest} r3, r5"));
    }

    /// The engine cannot stop the machine on the script's own line, so the script does it.
    fn stop_if_divided_by_zero(&mut self, divisor: &Expr) {
        if Self::constant(divisor).is_none() {
            self.op("div w2, w2, r4");
        }
    }

    /// A call that gives a value.
    fn find_value(&self, name: &str) -> Result<&'static words::Call> {
        let call = self.find_call(name)?;
        if call.gives.is_none() {
            return problem(format!("`{name}` gives no value"), format!("write `{}` on a line of its own", call.form));
        }
        Ok(call)
    }

    fn call(&mut self, name: &str, arguments: &[Expr]) -> Result<()> {
        check_count(self.find_value(name)?, arguments)?;
        match name {
            "count" => {
                let object = self.object_named(&arguments[0], name)?;
                self.op(format!("mov r0, #{}", self.object_symbol(object)));
                self.op("call count_objects");
            }
            "touching" => {
                let Expr::Name(thing) = &arguments[0] else {
                    return problem("`touching` needs a name", "use an object or a tile, as in `touching(Coin)`");
                };
                let (symbol, routine) = match touched_thing(self.scope, thing)? {
                    Referred::Object(object) => (self.object_symbol(object), "touching_object"),
                    _ => (symbol(Kind::Tile, thing), "touching_tile"),
                };
                self.op(format!("mov r0, #{symbol}"));
                self.op(format!("call {routine}"));
            }
            "tile_at" | "min" | "max" => {
                self.both(&arguments[0], &arguments[1])?;
                self.op(match name {
                    "tile_at" => "call get_tile",
                    "min" => "call smaller",
                    _ => "call larger",
                });
            }
            _ => {
                self.number(&arguments[0])?;
                self.op(match name {
                    "every" => "call every_frames",
                    "random" => "call random_below",
                    "abs" => "call absolute",
                    "sign" => "call sign_of",
                    _ => "mov r0, #0", // `whole`
                });
                if name == "every" {
                    self.stop_if_divided_by_zero(&arguments[0]);
                }
            }
        }
        Ok(())
    }

    /// Whether an expression never has a fraction.
    fn is_whole(&self, expr: &Expr) -> bool {
        match self.simple(expr, Kind::Number) {
            Ok(Some(Simple::Number(number))) => number.is_whole(),
            Ok(Some(Simple::Spot(spot))) => Self::store_of(&spot) != Store::Number,
            _ => matches!(expr, Expr::Call(name, _) if matches!(name.as_str(), "count" | "random" | "whole" | "sign")),
        }
    }

    /// Go to a label if the answer to a question is `when`, and carry on otherwise.
    fn jump(&mut self, expr: &Expr, when: bool, label: &str) -> Result<()> {
        if let Some(number) = Self::constant(expr) {
            if (number != Number::ZERO) == when {
                self.op(format!("jmp {label}"));
            }
            return Ok(());
        }
        match expr {
            Expr::Not(value) => self.jump(value, !when, label),
            Expr::Binary(operator @ (Operator::And | Operator::Or), left, right) => {
                // One side can decide the answer alone: a no for `and`, or a yes for `or`.
                let decides = *operator == Operator::Or;
                if decides == when {
                    self.jump(left, when, label)?;
                    return self.jump(right, when, label);
                }
                let end = self.new_label();
                self.jump(left, decides, &end)?;
                self.jump(right, when, label)?;
                self.place_label(&end);
                Ok(())
            }
            Expr::Binary(operator, left, right) if operator.compares() => {
                self.compare(*operator, left, right, when, label)
            }
            Expr::Call(name, arguments) if name == "held" || name == "pressed" => {
                check_count(self.find_value(name)?, arguments)?;
                let names = self.scope.names(Kind::Button);
                let Expr::Name(button) = &arguments[0] else {
                    return problem(format!("`{name}` needs a button"), format!("use one of these: {}", list(&names)));
                };
                let Some((_, high, bit)) = BUTTONS.iter().find(|(name, ..)| name == button) else {
                    return problem(
                        format!("there is no button called `{button}`"),
                        suggest(Kind::Button, button, &names),
                    );
                };
                self.op(format!("ld r0, [pad_{name}{}]", if *high { " + 1" } else { "" }));
                self.op(format!("test r0, #{bit}"));
                self.op(format!("{} {label}", if when { "jne" } else { "jeq" }));
                Ok(())
            }
            _ => {
                self.number(expr)?;
                self.op("or r0, r2");
                self.op("or r0, r3");
                self.op(format!("{} {label}", if when { "jne" } else { "jeq" }));
                Ok(())
            }
        }
    }

    fn compare(&mut self, operator: Operator, left: &Expr, right: &Expr, when: bool, label: &str) -> Result<()> {
        if matches!(operator, Operator::Equal | Operator::NotEqual) {
            let kind = self.kind_compared(left, right)?;
            self.both_as(left, right, kind)?;
            let whole = kind != Kind::Number || self.is_whole(left) && self.is_whole(right);
            self.op("cmpw w1, w2");
            if (operator == Operator::Equal) != when {
                self.op(format!("jne {label}"));
                if !whole {
                    self.op("cmp r0, r1");
                    self.op(format!("jne {label}"));
                }
            } else if whole {
                self.op(format!("jeq {label}"));
            } else {
                let end = self.new_label();
                self.op(format!("jne {end}"));
                self.op("cmp r0, r1");
                self.op(format!("jeq {label}"));
                self.place_label(&end);
            }
            return Ok(());
        }
        // The machine can ask if A is less than B, or not. `a > b` is `b < a`, and `a <= b` is its
        // opposite. With a constant, `a > 5` is the opposite of `a < 5 and the smallest step`.
        let swaps = matches!(operator, Operator::Greater | Operator::LessOrEqual);
        let less = matches!(operator, Operator::Less | Operator::LessOrEqual);
        let constant = Self::constant(right).and_then(|number| if swaps { number.next() } else { Some(number) });
        let less = if let Some(number) = constant {
            self.number(left)?;
            if number.is_whole() {
                self.op(format!("cmpw w1, #{}", number.floor()));
            } else {
                let [low, high] = number.floor().to_le_bytes();
                self.op(format!("sub r0, #{}", number.fraction()));
                self.op(format!("sbc r2, #{low}"));
                self.op(format!("sbc r3, #{high}"));
            }
            less
        } else {
            if swaps {
                self.both(right, left)?
            } else {
                self.both(left, right)?
            };
            self.each_part("sub", "sbc");
            less != swaps
        };
        self.op(format!("{} {label}", if less == when { "jlts" } else { "jges" }));
        Ok(())
    }

    /// What two things are, when a script asks if they are equal.
    fn kind_compared(&self, left: &Expr, right: &Expr) -> Result<Kind> {
        for expr in [left, right] {
            let kind = match expr {
                Expr::Name(name) => self.variable(name).ok().map(|variable| variable.kind),
                Expr::Member(object, member) => self.member(object, member).ok().map(|variable| variable.kind),
                Expr::Call(name, _) => self.find_value(name)?.gives,
                Expr::Text(_) => {
                    return problem("text cannot be compared", "keep a number in a variable, and compare that");
                }
                _ => Some(Kind::Number),
            };
            if let Some(kind) = kind {
                return Ok(kind);
            }
        }
        Ok(Kind::Number)
    }
}

/// Whether an operator gives a yes or a no.
fn is_question(operator: Operator) -> bool {
    operator.compares() || matches!(operator, Operator::And | Operator::Or)
}

fn check_kind(is: Kind, wanted: Kind, text: impl Fn() -> String) -> Result<()> {
    if is == wanted {
        return Ok(());
    }
    let fix = match wanted {
        Kind::Number => "use a number, or a variable that holds one".into(),
        _ => format!("use the name of {}, or a variable that holds one", wanted.describe()),
    };
    problem(format!("{} is {}, and this needs {}", text(), is.describe(), wanted.describe()), fix)
}

fn check_count(call: &words::Call, arguments: &[Expr]) -> Result<()> {
    let (wanted, given) = (call.arguments.len(), arguments.len());
    if wanted == given {
        return Ok(());
    }
    let values = if wanted == 1 { "value" } else { "values" };
    problem(format!("`{}` takes {wanted} {values}, not {given}", call.name), format!("write it as `{}`", call.form))
}

/// Text in the letters that the font has.
fn letters(text: &str) -> Result<String> {
    let text = text.to_uppercase();
    match text.chars().find(|c| !matches!(c, ' '..='Z')) {
        Some(other) => {
            problem(format!("the font has no `{other}`"), "use English letters, digits and the marks up to `@`")
        }
        None => Ok(text),
    }
}
