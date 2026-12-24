//! Checks games/galaxy/quests.yaml, which people edit without looking at the game's code. The
//! assembler has already counted letters. This measures them, because an `m` is wider than an `i`.

use super::common::game_with_map;
use slime_asm::Map;
use slime_core::Cart;

const FOLDER: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../games/galaxy/");

/// The width of a text in pixels, by the table in art.asm.
fn width(text: &str) -> usize {
    static WIDTHS: std::sync::LazyLock<Vec<usize>> = std::sync::LazyLock::new(|| {
        let art = std::fs::read_to_string(format!("{FOLDER}art.asm")).unwrap();
        let table = art.split("glyph_widths:").nth(1).unwrap();
        table.replace(".byte", ",").split(',').filter_map(|part| part.trim().parse().ok()).collect()
    });
    text.chars().map(|c| WIDTHS[c as usize - 32]).sum()
}

/// How many lines a text takes if it is `room` pixels wide.
fn lines(text: &str, room: usize) -> usize {
    let (mut lines, mut used) = (1, 0);
    for word in text.split(' ') {
        if used + width(word) > room {
            (lines, used) = (lines + 1, 0);
        }
        used += width(word) + width(" ");
    }
    lines
}

/// The texts in the file with some name, such as `title`, without their quotes.
fn texts(name: &str) -> Vec<(usize, String)> {
    let file = std::fs::read_to_string(format!("{FOLDER}quests.yaml")).unwrap();
    let start = format!("{name}:");
    file.lines()
        .enumerate()
        .filter_map(|(line, text)| {
            let text = text.trim().trim_start_matches("- ").strip_prefix(&start)?.trim();
            (!text.is_empty() && !text.starts_with(['>', '[', '{']))
                .then(|| (line + 1, text.trim_matches(['"', '\'']).into()))
        })
        .collect()
}

#[test]
fn the_game_builds_with_its_quests() {
    let (_, map): (Cart, Map) = game_with_map("galaxy");
    assert!(map.variable("seats").is_some());
}

#[test]
fn everything_in_the_quest_file_fits_on_the_screen() {
    let mut wrong = Vec::new();
    for (name, room, most) in [
        ("title", 57, 3), // beside someone's face
        ("title", 114, 1),
        ("about", 120, 1),
        ("say", 114, 1),
        ("yes", 114, 1),
        ("no", 114, 1),
        ("keeper", 120, 1),
        ("refused", 108, 5),
        ("caught", 108, 5),
        ("bribed", 96, 2),
        ("hunters", 96, 2),
        ("scanning", 96, 2),
        ("clear", 96, 2),
        ("lost", 96, 2),
        ("fined", 96, 2),
        ("ran", 96, 2),
        ("attack", 96, 2),
        ("safe", 96, 2),
        ("wait", 96, 2),
    ] {
        for (line, text) in texts(name) {
            // The longest price is a bribe at the worst opinion.
            let text = text.replace("{price}", "1000 cr");
            let taken = lines(&text, room);
            if taken > most {
                wrong.push(format!(
                    "quests.yaml:{line}: `{name}` takes {taken} lines, and {most} fit. Make it shorter: {text}"
                ));
            }
        }
    }
    // A ship's name stands beside the gauges.
    let file = std::fs::read_to_string(format!("{FOLDER}quests.yaml")).unwrap();
    for (line, text) in file.lines().enumerate() {
        if let Some(name) = text.trim().strip_prefix("ship: {name: ").and_then(|rest| rest.split(',').next())
            && width(name) > 77
        {
            wrong.push(format!("quests.yaml:{}: this ship's name is too wide. Make it shorter: {name}", line + 1));
        }
    }
    assert!(wrong.is_empty(), "\n{}", wrong.join("\n"));
}
