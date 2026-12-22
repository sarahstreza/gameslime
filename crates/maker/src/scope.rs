//! What each name in a project stands for: its images, tiles, rooms, sounds and objects, and the
//! variables that its scripts use.

use crate::Errors;
use crate::project::{NONE, Project, Value, Variable, a, list};
use crate::script::{Action, Expr, Statement};
use crate::words::{self, CALLS, Kind, TRUTHS};
use slime_asm::error::{Result, closest, problem};

#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Known {
    pub name: String,
    pub kind: Kind,
    /// What it starts as, as an expression of the assembler for the whole part, and a fraction.
    pub first: (String, u8),
}

pub struct Scope<'a> {
    pub project: &'a Project,
    pub shared: Vec<Known>,
    /// The own variables of each object.
    pub own: Vec<Vec<Known>>,
}

/// The most variables an object can have, so that the engine can reach every one.
pub const MOST_OWN: usize = 64;
const MOST_SHARED: usize = 200;

/// A variable whose kind may not be known yet.
struct Found {
    line: usize,
    name: String,
    kind: Option<Kind>,
    first: (String, u8),
}

impl<'a> Scope<'a> {
    pub fn new(project: &'a Project, errors: &mut Errors) -> Scope<'a> {
        let mut scope = Scope { project, shared: Vec::new(), own: vec![Vec::new(); project.objects.len()] };
        scope.shared = finish(scope.declared(&project.variables, errors));
        if let Some(extra) = project.variables.get(MOST_SHARED) {
            errors.add(extra.line, format!("the game has more than {MOST_SHARED} variables"), "give some to objects");
        }
        // Setting a variable makes it. Its kind can depend on that of another, so keep looking
        // until nothing new is learned.
        let mut found: Vec<Vec<Found>> = Vec::new();
        for (i, object) in project.objects.iter().enumerate() {
            let mut own = scope.declared(&object.variables, errors);
            for handler in &object.handlers {
                scope.collect(&handler.body, &mut own);
            }
            if let Some(extra) = own.get(MOST_OWN) {
                errors.add(
                    extra.line,
                    format!("`{}` has more than {MOST_OWN} variables", object.name),
                    "use some of them for two things, or make two objects",
                );
                own.truncate(MOST_OWN);
            }
            for variable in &own {
                if scope.shared.iter().any(|shared| shared.name == variable.name) {
                    errors.add(
                        variable.line,
                        format!("`{}` is already a variable of the whole game", variable.name),
                        "use another name, or leave this line out to use the game's",
                    );
                }
            }
            scope.own[i] = known(&own);
            found.push(own);
        }
        loop {
            let mut learned = false;
            for (i, own) in found.iter_mut().enumerate() {
                for handler in &project.objects[i].handlers {
                    learned |= scope.learn(i, &handler.body, own);
                }
                scope.own[i] = known(own);
            }
            if !learned {
                break;
            }
        }
        scope.own = found.into_iter().map(finish).collect();
        scope
    }

    /// Variables with a line of their own.
    fn declared(&self, variables: &[Variable], errors: &mut Errors) -> Vec<Found> {
        let mut found: Vec<Found> = Vec::new();
        for Variable { line, name, value } in variables {
            if let Some(first) = found.iter().find(|other| other.name == *name) {
                errors.add(
                    *line,
                    format!("`{name}` is already a variable, on line {}", first.line),
                    "use another name",
                );
                continue;
            }
            let (kind, first) = errors.check(*line, self.first_value(value)).unwrap_or((Kind::Number, ("0".into(), 0)));
            found.push(Found { line: *line, name: name.clone(), kind: Some(kind), first });
        }
        found
    }

    /// The kind and value of a first value.
    fn first_value(&self, value: &Value) -> Result<(Kind, (String, u8))> {
        let name = match value {
            Value::Number(number) => return Ok((Kind::Number, (number.floor().to_string(), number.fraction()))),
            Value::Name(name) => name,
        };
        let kind = self.only_kind(name)?;
        Ok((kind, (self.symbol(kind, name)?, 0)))
    }

    /// The value of a variable that a room gives to one of its objects.
    pub fn value_as(&self, kind: Kind, value: &Value) -> Result<(String, u8)> {
        match (value, kind) {
            (Value::Name(name), Kind::Number) => {
                problem(format!("`{name}` is not a number"), "this variable holds a number, so give it one")
            }
            (Value::Name(name), _) => Ok((self.symbol(kind, name)?, 0)),
            (Value::Number(number), Kind::Number) => Ok((number.floor().to_string(), number.fraction())),
            (Value::Number(number), _) => problem(
                format!("{number} is not {}", kind.describe()),
                format!("write the name of {}", kind.describe()),
            ),
        }
    }

    /// Add every variable that some statements make.
    fn collect(&self, statements: &[Statement], own: &mut Vec<Found>) {
        each(statements, &mut |statement| {
            let Action::Set { target: Expr::Name(name), .. } = &statement.what else { return };
            let known = words::is_built_in(name)
                || own.iter().any(|other| other.name == *name)
                || self.shared.iter().any(|other| other.name == *name)
                || !self.kinds_named(name).is_empty()
                || self.object(name).is_some();
            if !known {
                own.push(Found { line: statement.line, name: name.clone(), kind: None, first: ("0".into(), 0) });
            }
        });
    }

    /// Find the kinds of variables from what statements set them to. Returns whether any is new.
    fn learn(&self, object: usize, statements: &[Statement], own: &mut [Found]) -> bool {
        let mut learned = false;
        each(statements, &mut |statement| {
            let Action::Set { target: Expr::Name(name), value } = &statement.what else { return };
            let Some(variable) = own.iter_mut().find(|other| other.name == *name && other.kind.is_none()) else {
                return;
            };
            variable.kind = self.kind_of(object, value);
            learned |= variable.kind.is_some();
        });
        learned
    }

    /// The kind of an expression in an object's script, if it is certain.
    fn kind_of(&self, object: usize, expr: &Expr) -> Option<Kind> {
        match expr {
            Expr::Name(name) => {
                if let Some(property) = words::PROPERTIES.iter().find(|property| property.name == name) {
                    return Some(property.kind);
                }
                if let Some((global, _)) = words::GLOBALS.iter().find(|(global, _)| global.name == name) {
                    return Some(global.kind);
                }
                if TRUTHS.contains(&name.as_str()) {
                    return Some(Kind::Number);
                }
                match self.own[object].iter().chain(&self.shared).find(|variable| variable.name == *name) {
                    Some(variable) => Some(variable.kind),
                    None => self.only_kind(name).ok(),
                }
            }
            Expr::Call(name, _) => CALLS.iter().find(|call| call.name == name)?.gives,
            Expr::Member(..) => None,
            _ => Some(Kind::Number),
        }
    }

    pub fn object(&self, name: &str) -> Option<usize> {
        self.project.objects.iter().position(|object| object.name == name)
    }

    pub fn names(&self, kind: Kind) -> Vec<&str> {
        let project = self.project;
        match kind {
            Kind::Image => project.images.iter().map(|item| item.name.as_str()).collect(),
            Kind::Tile => project.tiles.iter().map(|item| item.name.as_str()).collect(),
            Kind::Room => project.rooms.iter().map(|item| item.name.as_str()).collect(),
            Kind::Sound => project.sounds.iter().map(|item| item.name.as_str()).collect(),
            Kind::Object => project.objects.iter().map(|item| item.name.as_str()).collect(),
            Kind::Button => words::BUTTONS.iter().map(|(name, ..)| *name).collect(),
            Kind::Number | Kind::Text => Vec::new(),
        }
    }

    /// The kinds of thing, other than objects, that have a name.
    pub fn kinds_named(&self, name: &str) -> Vec<Kind> {
        let kinds = [Kind::Image, Kind::Tile, Kind::Room, Kind::Sound];
        kinds.into_iter().filter(|kind| self.names(*kind).contains(&name)).collect()
    }

    fn only_kind(&self, name: &str) -> Result<Kind> {
        match self.kinds_named(name)[..] {
            [kind] => Ok(kind),
            [first, second, ..] => problem(
                format!("`{name}` is both {} and {}", first.describe(), second.describe()),
                "give one of them another name",
            ),
            [] if name == NONE => {
                problem("`none` could be no image or no tile", "start with the name of one, and set it to `none` later")
            }
            [] => problem(
                format!("nothing is called `{name}`"),
                "use a number, or the name of an image, tile, room or sound",
            ),
        }
    }

    /// The assembler's name for an image, a tile, a room or a sound.
    pub fn symbol(&self, kind: Kind, name: &str) -> Result<String> {
        if name == NONE && matches!(kind, Kind::Image | Kind::Tile) {
            return Ok("0".into());
        }
        let names = self.names(kind);
        if names.contains(&name) {
            return Ok(symbol(kind, name));
        }
        problem(format!("there is no {} called `{name}`", bare(kind)), suggest(kind, name, &names))
    }
}

/// The assembler's name for something in the project.
pub fn symbol(kind: Kind, name: &str) -> String {
    format!("{}_{name}", bare(kind))
}

/// `image`, without `an`.
fn bare(kind: Kind) -> &'static str {
    kind.describe().split_once(' ').map_or(kind.describe(), |(_, name)| name)
}

/// What to use instead of a name that does not exist.
pub fn suggest(kind: Kind, name: &str, names: &[&str]) -> String {
    let what = bare(kind);
    match (closest(name, names.iter().copied()), names) {
        (Some(name), _) => format!("did you mean `{name}`?"),
        (None, []) => format!("add {} to the project first", a(what)),
        (None, _) if names.len() <= 12 => format!("use one of these: {}", list(names)),
        (None, _) => format!("use the name of {} in the project", a(what)),
    }
}

/// Visit every statement, and those inside it.
pub fn each(statements: &[Statement], visit: &mut impl FnMut(&Statement)) {
    for statement in statements {
        visit(statement);
        match &statement.what {
            Action::If { then, otherwise, .. } => {
                each(then, visit);
                each(otherwise, visit);
            }
            Action::While { body, .. } | Action::Repeat { body, .. } => each(body, visit),
            Action::Set { .. } | Action::Stop | Action::Call { .. } => {}
        }
    }
}

fn known(found: &[Found]) -> Vec<Known> {
    let known = |found: &Found| Some(Known { name: found.name.clone(), kind: found.kind?, first: found.first.clone() });
    found.iter().filter_map(known).collect()
}

/// Variables that nothing tells the kind of are numbers.
fn finish(found: Vec<Found>) -> Vec<Known> {
    let finish =
        |found: Found| Known { name: found.name, kind: found.kind.unwrap_or(Kind::Number), first: found.first };
    found.into_iter().map(finish).collect()
}
