//! `docs/MAKER.md` is correct: every example builds, and every word is listed.

mod common;

use common::{project, room, try_build};
use slime_maker::project::BEHAVIORS;
use slime_maker::script::KEYWORDS;
use slime_maker::words;

const DOCUMENT: &str = include_str!("../../../docs/MAKER.md");

/// Every block of a language, with its line number.
fn blocks(language: &str) -> Vec<(usize, String)> {
    let mut blocks = Vec::new();
    let mut open: Option<(usize, bool, String)> = None;
    for (i, line) in DOCUMENT.lines().enumerate() {
        match (line.strip_prefix("```"), &mut open) {
            (Some(found), None) => open = Some((i + 2, found == language, String::new())),
            (Some(_), Some(_)) => {
                let (start, wanted, block) = open.take().unwrap();
                blocks.extend(wanted.then_some((start, block)));
            }
            (None, Some((_, _, block))) => *block += &format!("{line}\n"),
            (None, None) => {}
        }
    }
    blocks
}

/// A project around a script, with the objects that the examples name.
fn around(script: &str) -> String {
    let script: String = script.lines().map(|line| format!("    {line}\n")).collect();
    let objects = "object Player\nobject Spark\n";
    project("", &format!("object Thing\n  script\n{script}{objects}{}", room(&[], "  place Thing 8 8\n")))
}

#[test]
fn every_example_builds() {
    let mut count = 0;
    for (line, example) in blocks("maker") {
        count += 1;
        let complete = example.starts_with("slime maker 1");
        let text = if complete { example } else { project("", &format!("{example}{}", room(&[], ""))) };
        try_build(&text).unwrap_or_else(|errors| panic!("line {line}:\n{}", errors.join("\n")));
    }
    for (line, example) in blocks("slime") {
        count += 1;
        try_build(&around(&example)).unwrap_or_else(|errors| panic!("line {line}:\n{}", errors.join("\n")));
    }
    assert!(count >= 4, "only {count} examples were found");
}

#[test]
fn the_error_examples_are_real() {
    let expected = &blocks("").into_iter().find(|(_, text)| text.contains("fix:")).unwrap().1;
    let text = "slime maker 1\ngame\n  title T\n  id t\n  start Main\nobject Thing\n  script\n    on update\n      if lives = 0\n        stop\n      Restart()\n      n = sped_x\nroom Main\n  map\n"
        .to_string()
        + &"    ................\n".repeat(16);
    let errors = try_build(&text).unwrap_err();
    assert_eq!(errors.join("\n").replace("test.maker", "game.maker"), expected.trim_end());
}

/// Every `code span` in a piece of text.
fn spans(text: &str) -> Vec<&str> {
    text.split('`').skip(1).step_by(2).collect()
}

#[test]
fn every_word_is_documented() {
    let outside_blocks: String = {
        let mut inside = false;
        let lines = DOCUMENT.lines().filter(|line| {
            let fence = line.starts_with("```");
            inside ^= fence;
            !inside && !fence
        });
        lines.collect::<Vec<_>>().join("\n")
    };
    let spans = spans(&outside_blocks);
    let shown = |word: &str| assert!(spans.contains(&word), "`{word}` is not in docs/MAKER.md");
    words::PROPERTIES.iter().for_each(|property| shown(property.name));
    words::GLOBALS.iter().for_each(|(global, _)| shown(global.name));
    words::CALLS.iter().for_each(|call| shown(call.form));
    words::BUTTONS.iter().for_each(|(button, ..)| shown(button));
    words::TRUTHS.iter().for_each(|truth| shown(truth));
    for word in KEYWORDS.iter().chain(&words::OBJECTS) {
        let shown = spans.iter().any(|span| span.split(|c: char| !c.is_alphanumeric()).any(|part| part == *word));
        assert!(shown, "`{word}` is not in docs/MAKER.md");
    }
    for (name, settings) in BEHAVIORS {
        shown(name);
        if !settings.is_empty() {
            let settings: Vec<String> = settings.iter().map(|(name, value)| format!("{name}={value}")).collect();
            shown(&settings.join(" "));
        }
    }
}
