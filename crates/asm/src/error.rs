//! Errors: where, what is wrong, and how to fix it.

use std::fmt;

/// A line in a source file.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Location {
    pub file: String,
    pub line: usize,
}

impl fmt::Display for Location {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{}:{}", self.file, self.line)
    }
}

/// A problem and its suggested fix, before anyone has said where it is.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Problem {
    pub message: String,
    pub fix: String,
}

impl Problem {
    /// Stands for a problem that is already in the list, so that it is not reported again.
    pub fn reported() -> Problem {
        Problem { message: String::new(), fix: String::new() }
    }

    pub fn is_reported(&self) -> bool {
        self.message.is_empty()
    }
}

pub type Result<T> = std::result::Result<T, Problem>;

pub fn problem<T>(message: impl Into<String>, fix: impl Into<String>) -> Result<T> {
    Err(Problem { message: message.into(), fix: fix.into() })
}

#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Error {
    pub at: Location,
    /// If `at` is inside a macro, the line that used the macro.
    pub used_at: Option<Location>,
    pub problem: Problem,
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{}: error: {}\n  fix: {}", self.at, self.problem.message, self.problem.fix)?;
        match &self.used_at {
            Some(used_at) => write!(f, "\n  in the macro used at {used_at}"),
            None => Ok(()),
        }
    }
}

/// The candidate most like `name`, if any is close enough to be a typing mistake.
pub fn closest<'a>(name: &str, candidates: impl IntoIterator<Item = &'a str>) -> Option<&'a str> {
    let limit = 1 + name.len() / 4;
    candidates
        .into_iter()
        .map(|candidate| {
            let same_letters = candidate.eq_ignore_ascii_case(name);
            (if same_letters { 0 } else { distance(name, candidate) }, candidate)
        })
        .filter(|(distance, _)| *distance <= limit)
        .min()
        .map(|(_, candidate)| candidate)
}

/// The number of mistakes between two words. A mistake is a wrong, missing or
/// extra character, or two neighbors in the wrong order.
fn distance(a: &str, b: &str) -> usize {
    let (a, b): (Vec<char>, Vec<char>) = (a.chars().collect(), b.chars().collect());
    let mut table = vec![vec![0; b.len() + 1]; a.len() + 1];
    for i in 0..=a.len() {
        for j in 0..=b.len() {
            table[i][j] = if i == 0 || j == 0 {
                i + j
            } else {
                let replaced = table[i - 1][j - 1] + usize::from(a[i - 1] != b[j - 1]);
                let mut least = replaced.min(table[i - 1][j] + 1).min(table[i][j - 1] + 1);
                if i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1] {
                    least = least.min(table[i - 2][j - 2] + 1);
                }
                least
            };
        }
    }
    table[a.len()][b.len()]
}
