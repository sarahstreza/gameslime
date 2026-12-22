//! Splits a project into lines, and nests each line under the one it is indented from.

use crate::Errors;

/// A line and the lines indented under it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Node {
    /// Counting from 1.
    pub line: usize,
    /// Without its indentation or trailing spaces.
    pub text: String,
    pub children: Vec<Node>,
}

impl Node {
    /// The first word, and the rest of the line.
    pub fn split(&self) -> (&str, &str) {
        self.text.split_once(' ').map_or((&self.text, ""), |(first, rest)| (first, rest.trim()))
    }
}

/// The word that starts a script. Only scripts can have comments, because `#` is a fine way to
/// draw a tile on a map.
pub const SCRIPT: &str = "script";

/// How deep lines can nest. Reading them takes stack for each step, and a browser has little.
const DEEPEST: usize = 50;

pub fn read(text: &str, errors: &mut Errors) -> Vec<Node> {
    // The line being filled at each depth. The first stands for the whole project.
    let mut open = vec![(None, Node { line: 0, text: String::new(), children: Vec::new() })];
    let mut script_indent = None;
    let mut too_deep = false;
    for (i, whole) in text.lines().enumerate() {
        let line = i + 1;
        let text = whole.trim();
        let indent = whole.len() - whole.trim_start().len();
        if text.is_empty() {
            continue;
        }
        if whole[..indent].contains('\t') {
            errors.add(line, "this line is indented with a tab", "indent with spaces, 2 for each step");
            continue;
        }
        if script_indent.is_some() && text.starts_with('#') {
            continue;
        }
        if script_indent.is_some_and(|script| indent <= script) {
            script_indent = None;
        }
        if text == SCRIPT && script_indent.is_none() {
            script_indent = Some(indent);
        }
        let mut last = None;
        while open.last().is_some_and(|(depth, _)| depth.is_some_and(|depth| depth >= indent)) {
            last = open.last().and_then(|(depth, _)| *depth);
            close(&mut open);
        }
        // Lines side by side have the same indentation.
        if last.is_some_and(|last| last != indent) {
            errors.add(
                line,
                "this line's indentation matches no line above it",
                "line it up with the one it belongs with",
            );
        }
        if open.len() > DEEPEST {
            // Once is enough.
            if !std::mem::replace(&mut too_deep, true) {
                errors.add(
                    line,
                    "this line is indented too deep",
                    "move some of the script to a part that starts with `to`",
                );
            }
            continue;
        }
        open.push((Some(indent), Node { line, text: text.into(), children: Vec::new() }));
    }
    while open.len() > 1 {
        close(&mut open);
    }
    open.remove(0).1.children
}

fn close(open: &mut Vec<(Option<usize>, Node)>) {
    if let (Some((_, node)), Some((_, parent))) = (open.pop(), open.last_mut()) {
        parent.children.push(node);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Lines as `number text (children)`.
    fn show(nodes: &[Node]) -> String {
        let show = |node: &Node| match node.children[..] {
            [] => format!("{} {}", node.line, node.text),
            _ => format!("{} {} ({})", node.line, node.text, show(&node.children)),
        };
        nodes.iter().map(show).collect::<Vec<_>>().join(", ")
    }

    #[test]
    fn nests_lines() {
        let mut errors = Errors::new("a.maker");
        let nodes = read("a\n  b\n    c\n\n  d  \ne\r\n  f\n", &mut errors);
        assert_eq!(show(&nodes), "1 a (2 b (3 c), 5 d), 6 e (7 f)");
        assert!(errors.list().is_empty());
    }

    #[test]
    fn only_scripts_have_comments() {
        let mut errors = Errors::new("a.maker");
        let nodes = read("a\n  script\n    x\n# comment\n    # comment\n    y\n  map\n    ##\n", &mut errors);
        assert_eq!(show(&nodes), "1 a (2 script (3 x, 6 y), 7 map (8 ##))");
    }

    #[test]
    fn reports_bad_indentation() {
        let mut errors = Errors::new("a.maker");
        read("a\n    b\n  c\n\td\n", &mut errors);
        let lines: Vec<usize> = errors.list().iter().map(|error| error.at.line).collect();
        assert_eq!(lines, [3, 4]);
    }
}
