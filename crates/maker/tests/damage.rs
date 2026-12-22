//! Whatever a project holds, the compiler answers with a cartridge or with errors about the project.

mod common;

use common::try_build;

const PROJECT: &str = include_str!("../../../games/meadow.maker");

/// Random numbers, the same in every run.
struct Random(u32);

impl Random {
    fn below(&mut self, limit: usize) -> usize {
        self.0 = self.0.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        (self.0 >> 8) as usize % limit
    }
}

/// Pieces of a line: words, numbers and marks.
fn pieces(line: &str) -> Vec<&str> {
    line.split_inclusive(|c: char| !c.is_alphanumeric() && c != '_').collect()
}

#[test]
fn damaged_projects_are_explained() {
    let lines: Vec<&str> = PROJECT.lines().collect();
    // Scripts are where most can go wrong, so half of the damage is done there.
    let script_end = lines.iter().position(|line| line.starts_with("room ")).unwrap();
    let mut random = Random(1);
    let (mut built, mut refused) = (0, 0);
    for round in 0..1500 {
        let mut lines: Vec<String> = lines.iter().map(ToString::to_string).collect();
        let within = if round % 2 == 0 { script_end } else { lines.len() };
        for _ in 0..=random.below(2) {
            let (at, from) = (random.below(within), random.below(within));
            match random.below(6) {
                0 => lines[at].clear(),
                1 => lines[at] = lines[from].clone(),
                2 => lines[at].insert_str(0, "  "),
                3 => {
                    let half = lines[at].len() / 2;
                    lines[at].truncate(half);
                }
                _ => {
                    let source = lines[from].clone();
                    let (mut to, from) = (pieces(&lines[at]), pieces(&source));
                    if !to.is_empty() && !from.is_empty() {
                        let (i, j) = (random.below(to.len()), random.below(from.len()));
                        to[i] = from[j];
                        let line = to.concat();
                        lines[at] = line;
                    }
                }
            }
        }
        let text = lines.join("\n");
        match try_build(&text) {
            Ok(_) => built += 1,
            Err(errors) => {
                refused += 1;
                assert!(!errors.is_empty());
                let bug = errors.iter().find(|error| error.contains("bug in Slime Maker"));
                assert!(bug.is_none(), "{}\n{text}", bug.unwrap());
            }
        }
    }
    assert!(built > 100 && refused > 100, "{built} built and {refused} were refused");
}
