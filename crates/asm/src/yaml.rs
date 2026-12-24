//! Reads YAML into a tree that remembers which line everything is on.

use crate::error::Problem;
use saphyr_parser::{Event, Parser};

#[derive(Clone, Debug)]
pub struct Node {
    pub line: usize,
    pub value: Value,
}

#[derive(Clone, Debug)]
pub enum Value {
    Text(String),
    List(Vec<Node>),
    /// Each name with its line and value, in the order of the file.
    Fields(Vec<(usize, String, Node)>),
}

/// A problem and the number of its line.
pub type At<T> = Result<T, (usize, Problem)>;

fn problem<T>(line: usize, message: impl Into<String>, fix: impl Into<String>) -> At<T> {
    Err((line, Problem { message: message.into(), fix: fix.into() }))
}

pub fn read(text: &str) -> At<Node> {
    let mut events = Vec::new();
    for event in Parser::new_from_str(text) {
        match event {
            Ok((Event::StreamStart | Event::DocumentStart(_) | Event::Nothing, _)) => {}
            Ok((Event::DocumentEnd | Event::StreamEnd, _)) => break,
            Ok((event, span)) => events.push((span.start.line(), event)),
            Err(error) => {
                return problem(
                    error.marker().line(),
                    format!("this is not YAML: {}", error.info()),
                    "check the spaces at the start of the line, and put quotes around text that has a `:` or `#` in it",
                );
            }
        }
    }
    let mut events = events.into_iter();
    match events.next() {
        Some((line, first)) => node(line, first, &mut events),
        None => problem(1, "the file is empty", "write `people:` and `jobs:`"),
    }
}

fn node<'a>(line: usize, first: Event<'a>, events: &mut impl Iterator<Item = (usize, Event<'a>)>) -> At<Node> {
    let value = match first {
        Event::Scalar(text, ..) => Value::Text(text.into_owned()),
        Event::SequenceStart(..) => {
            let mut list = Vec::new();
            loop {
                match events.next() {
                    Some((_, Event::SequenceEnd)) | None => break Value::List(list),
                    Some((line, first)) => list.push(node(line, first, events)?),
                }
            }
        }
        Event::MappingStart(..) => {
            let mut fields: Vec<(usize, String, Node)> = Vec::new();
            loop {
                let (at, name) = match events.next() {
                    Some((_, Event::MappingEnd)) | None => break Value::Fields(fields),
                    Some((at, Event::Scalar(name, ..))) => (at, name.into_owned()),
                    Some((at, _)) => return problem(at, "a name is missing before the `:`", "write `name: value`"),
                };
                if let Some((earlier, ..)) = fields.iter().find(|(_, other, _)| *other == name) {
                    return problem(at, format!("`{name}` is already on line {earlier}"), "keep one of them");
                }
                let Some((line, first)) = events.next() else { break Value::Fields(fields) };
                fields.push((at, name, node(line, first, events)?));
            }
        }
        _ => return problem(line, "`*` has a special meaning here", "put quotes around the text"),
    };
    Ok(Node { line, value })
}
