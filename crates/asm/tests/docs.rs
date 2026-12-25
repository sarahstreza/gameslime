//! The docs are correct: every example assembles, and every list of names is complete.

mod common;
use common::{PROLOGUE2, build_with, fragment_with, png, wav};
use slime_asm::{names, names_station, names2};
use slime_core2::keyboard::KEYS;

const DOCS: [(&str, &str); 3] = [
    ("ASM.md", include_str!("../../../docs/ASM.md")),
    ("ISA.md", include_str!("../../../docs/ISA.md")),
    ("SPEC.md", include_str!("../../../docs/SPEC.md")),
];

/// The pages about Game Slime 2.
const DOCS2: [(&str, &str); 3] = [
    ("2/ASM.md", include_str!("../../../docs/2/ASM.md")),
    ("2/ISA.md", include_str!("../../../docs/2/ISA.md")),
    ("2/SPEC.md", include_str!("../../../docs/2/SPEC.md")),
];

/// The pages about Slime Station 1.
const DOCS_STATION: [(&str, &str); 3] = [
    ("station/ASM.md", include_str!("../../../docs/station/ASM.md")),
    ("station/OOZE.md", include_str!("../../../docs/station/OOZE.md")),
    ("station/SPEC.md", include_str!("../../../docs/station/SPEC.md")),
];

/// Every block of a language in a document, with its line number.
fn blocks(text: &str, language: &str) -> Vec<(usize, String)> {
    let mut blocks = Vec::new();
    let mut open: Option<(usize, bool, String)> = None;
    for (i, line) in text.lines().enumerate() {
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

#[test]
fn every_example_assembles() {
    let files = [
        ("cave.png", png(64, &[[255, 0, 0, 255]; 64 * 40])),
        ("jump.wav", wav(11_025, &[128; 500])),
        ("game.wav", wav(11_025, &[128; 500])),
    ];
    let mut count = 0;
    let mut failures = Vec::new();
    for (document, text) in DOCS {
        for (line, example) in blocks(text, "asm") {
            count += 1;
            let complete = example.contains(".reset");
            let result = if complete { build_with(&example, &files) } else { fragment_with(&example, &files) };
            if let Err(errors) = result {
                // Fragments start on line 5 of what is assembled.
                let offset = if complete { line - 1 } else { line - 5 };
                failures.push(format!("{document}, add {offset} to these line numbers:\n{}", errors.join("\n")));
            }
        }
    }
    assert!(failures.is_empty(), "{}", failures.join("\n\n"));
    assert!(count >= 23, "only {count} examples were found");
}

/// The examples of quest files are parts of one file, which needs these names from its game.
#[test]
fn the_quest_examples_make_a_quest_file() {
    let file: String =
        blocks(include_str!("../../../docs/QUESTS.md"), "yaml").into_iter().map(|(_, text)| text).collect();
    let mut source = String::from(".title \"Test\"\n.id \"test\"\n.reset start\nFACE_MARMALADE = 0\n");
    let places = ["PECTIN", "BRINE", "SALT_EXCHANGE", "CURD_STATION", "WEEP", "TERRINE", "SLACK"];
    for (prefix, names) in [
        ("PLACE", &places[..]),
        ("HULL", &["TUREEN", "LADLE"]),
        ("SIDE", &["CIVIL", "ACCORD", "UNSET", "BLOOM", "SKIMMER"]),
    ] {
        for (i, name) in names.iter().enumerate() {
            source += &format!("{prefix}_{name} = {i}\n");
        }
    }
    source += "start: jmp start\n.include \"quests.yaml\"\n";
    if let Err(errors) = build_with(&source, &[("quests.yaml", file.into_bytes())]) {
        panic!("{}", errors.join("\n"));
    }
}

#[test]
fn every_example_for_game_slime_2_assembles() {
    let ship = "v 0 0 0\nv 1 0 0\nv 0 1 0\nusemtl SHIP_HULL\nf 1 2 3\nusemtl SHIP_GLASS\nf 1 3 2";
    let files = [
        ("cave.png", png(64, &[[255, 0, 0, 255]; 64 * 40])),
        ("jump.wav", wav(11_025, &[128; 500])),
        ("paint.png", png(64, &[[255, 0, 0, 255]; 64 * 64])),
        ("ship.obj", ship.into()),
    ];
    let mut count = 0;
    let mut failures = Vec::new();
    for (document, text) in DOCS2 {
        for (line, example) in blocks(text, "asm") {
            count += 1;
            let complete = example.contains(".reset");
            let (source, first) = if complete { (example, 1) } else { (format!("{PROLOGUE2}{example}"), 6) };
            if let Err(errors) = build_with(&source, &files) {
                let (offset, errors) = (line - first, errors.join("\n"));
                failures.push(format!("{document}, add {offset} to these line numbers:\n{errors}"));
            }
        }
    }
    assert!(failures.is_empty(), "{}", failures.join("\n\n"));
    assert!(count >= 12, "only {count} examples were found");
}

#[test]
fn every_example_for_slime_station_1_assembles() {
    let mut count = 0;
    for (document, text) in DOCS_STATION {
        for (line, example) in blocks(text, "asm") {
            count += 1;
            let result = build_with(&example, &[]);
            assert!(result.is_ok(), "{document}, add {} to these line numbers:\n{:?}", line - 1, result.err());
        }
    }
    assert!(count >= 2, "only {count} examples were found");
}

/// Every register is in the SPEC with its address, and every name that the console does not have is in
/// the assembler's page.
#[test]
fn the_names_of_slime_station_1_are_documented() {
    let [(_, assembler), _, (_, spec)] = DOCS_STATION;
    let mut shown: Vec<String> = Vec::new();
    for line in spec.lines().filter(|line| line.starts_with("| `$FF") || line.starts_with("| +")) {
        let cells: Vec<&str> = line.split('|').map(str::trim).collect();
        let (name, address) = (spans(cells[3])[0], cells[1].trim_matches('`'));
        let address = match address.strip_prefix('$') {
            Some(hex) => i64::from_str_radix(hex, 16).unwrap(),
            None => address.parse().unwrap(),
        };
        assert_eq!(names_station::value(name), Some(address), "{name}");
        shown.push(name.into());
    }
    assert_eq!(shown.len(), 27 + 3 + 10 + 5);
    // Rows of keys, whose numbers go up by one from the first.
    let mut keys = 0;
    for line in section(assembler, "### Keys", "## Running it").lines().filter(|line| line.contains("`KEY_")) {
        let cells: Vec<&str> = line.split('|').map(str::trim).collect();
        let (first, last) = cells[1].split_once('–').unwrap();
        let (first, last): (i64, i64) = (first.parse().unwrap(), last.parse().unwrap());
        for name in spans(cells[2]) {
            let value = names_station::value(name).unwrap_or_else(|| panic!("there is no {name}"));
            assert!((first..=last).contains(&value), "{name}");
        }
        for (number, name) in KEYS.iter().filter(|(number, _)| (first..=last).contains(&i64::from(*number))) {
            shown.push(format!("KEY_{}", name.to_uppercase()));
            assert_eq!(names_station::value(shown.last().unwrap()), Some((*number).into()));
            keys += 1;
        }
    }
    assert_eq!(keys, KEYS.len(), "a key is in no row");
    shown.extend(spans(assembler).into_iter().map(String::from));
    // The registers of each port: `DEVICE3_TYPE` stands for `DEVICE3` and `DEVICE_TYPE` together.
    let in_a_port = |name: &str| {
        let Some((port, field)) = name.split_once('_').filter(|(port, _)| port.len() == 7) else { return false };
        let sum = names_station::value(port).zip(names_station::value(&format!("DEVICE_{field}")));
        port.starts_with("DEVICE") && sum.map(|(port, field)| port + field) == names_station::value(name)
    };
    assert_eq!(names_station::all().filter(|name| in_a_port(name)).count(), 4 * 10);
    for number in 1..=4 {
        assert_eq!(names_station::value(&format!("DEVICE{number}")), Some(0xFF_0900 + (number - 1) * 64));
        shown.push(format!("DEVICE{number}"));
    }
    let own = names_station::all().filter(|name| names2::value(name) != names_station::value(name));
    for name in own.filter(|name| !in_a_port(name)) {
        assert!(shown.iter().any(|known| known == name), "`{name}` is not in docs/station/ASM.md");
    }
    assert_eq!(names_station::value("SAVE"), None);
}

/// Every register is in the SPEC with its address, and every built-in name is in the assembler's page.
#[test]
fn the_names_of_game_slime_2_are_documented() {
    let mut registers = Vec::new();
    for line in DOCS2[2].1.lines().filter(|line| line.starts_with("| `$FF")) {
        let cells: Vec<&str> = line.split('|').map(str::trim).collect();
        let (address, name) = (spans(cells[1])[0], spans(cells[3]));
        // The memory map has a row for all of them, without a name.
        let Some(name) = name.first() else { continue };
        let address = i64::from_str_radix(address.trim_start_matches('$'), 16).unwrap();
        assert_eq!(names2::value(name), Some(address), "{name}");
        registers.push(*name);
    }
    // Tables of fields, by the heading above them.
    let mut fields = 0;
    let mut table = |from: &str, to: &str, prefix: &str| {
        for row in section(DOCS2[2].1, from, to).lines().filter(|line| line.starts_with("| +")) {
            let cells: Vec<&str> = row.split('|').map(str::trim).collect();
            // Tables of words have no column of sizes.
            let Some(names) = [cells[2], cells[3]].into_iter().find(|cell| cell.starts_with('`')) else {
                assert_eq!((cells[3], cells[4]), ("", "0"), "{row}");
                continue;
            };
            // Fields in a row share the size.
            let (offset, names): (i64, _) = (cells[1].parse().unwrap(), spans(names));
            let size = cells[2].parse().unwrap_or(0) / names.len() as i64;
            for (at, name) in (offset..).step_by(size.max(1) as usize).zip(names) {
                let name = format!("{prefix}{name}");
                assert_eq!(names2::value(&name), Some(at), "{name}");
                fields += 1;
            }
        }
    };
    table("## Copier", "| Mode |", "");
    table("## Layers", "**`MODE`**", "LAYER_");
    table("### Line tables", "All are signed", "");
    table("## Sprites", "**A sprite's `MODE`**", "SPRITE_");
    table("## Controllers", "| Button |", "PORT_");
    table("### Lists", "## Sound", "");
    table("### Synth channels", "### Instruments", "SYNTH_");
    table("### Instruments", "| | Connection |", "");
    table("### Sample channels", "### Echo and mixer", "SAMPLE_");
    assert_eq!(fields, 7 + 22 + 4 + 13 + 8 + 61 + 8 + 14 + 11);
    let buttons = section(DOCS2[2].1, "| Button |", "- **Input");
    for (name, value) in spans(buttons).into_iter().zip(buttons.split('|').filter_map(|cell| cell.trim().parse().ok()))
    {
        assert_eq!(names2::value(name), Some(value), "{name}");
    }
    // Modes, whose values are in the tables too.
    let modes = section(DOCS2[2].1, "**`MODE`**", "- **Scrolling").lines();
    let modes = modes.chain(section(DOCS2[2].1, "**A sprite's `MODE`**", "- **Order").lines());
    for row in modes.filter(|line| line.starts_with("| `")) {
        let cells: Vec<&str> = row.split('|').map(str::trim).collect();
        assert_eq!(names2::value(spans(cells[1])[0]), Some(cells[2].parse().unwrap()), "{row}");
    }
    // The 3D unit's tables have names and values in either order, and its sizes are in the text.
    let unit = section(DOCS2[2].1, "### Lists", "## Sound");
    let mut values = 0;
    for row in unit.lines().filter(|line| line.starts_with("| ") && !line.starts_with("| +")) {
        let cells: Vec<&str> = row.split('|').map(str::trim).collect();
        let (name, value) = if cells[1].starts_with('`') { (cells[1], cells[2]) } else { (cells[2], cells[1]) };
        if let (Some(name), Ok(value)) = (spans(name).first(), value.parse()) {
            assert_eq!(names2::value(name), Some(value), "{name}");
            values += 1;
        }
    }
    for (at, _) in unit.match_indices("_SIZE` (") {
        let (name, rest) = (unit[..at].rsplit('`').next().unwrap(), &unit[at + "_SIZE` (".len()..]);
        let value = rest.split(')').next().unwrap().parse().unwrap();
        assert_eq!(names2::value(&format!("{name}_SIZE")), Some(value), "{name}");
        values += 1;
    }
    assert_eq!(values, 7 + 2 + 3 + 10 + 10);
    let listed = spans(section(DOCS2[0].1, "## Built-in names", "## Errors"));
    for name in names2::all() {
        // The page describes the numbered blocks and their fields together.
        let known = ["LAYER", "SPRITE", "PORT", "SYNTH", "SAMPLE"].iter().any(|block| {
            name.strip_prefix(block).is_some_and(|rest| {
                let field = rest.trim_start_matches(|c: char| c.is_ascii_digit());
                let numbered = field.len() < rest.len();
                field.is_empty() || numbered && names2::value(&format!("{block}{field}")).is_some()
            })
        });
        let in_spec = ["LAYER_", "SPRITE_", "PORT_", "SYNTH_", "SAMPLE_"]
            .iter()
            .any(|block| name.strip_prefix(block).is_some_and(|field| spans(DOCS2[2].1).contains(&field)));
        assert!(listed.contains(&name) || known || in_spec, "`{name}` is not in docs/2/ASM.md");
    }
}

#[test]
fn the_error_examples_for_game_slime_2_are_real() {
    let expected = &blocks(DOCS2[0].1, "").into_iter().find(|(_, text)| text.contains("fix:")).unwrap().1;
    let source = format!("{PROLOGUE2}message:\nld r2, [p0]\nmovp w0, #message");
    assert_eq!(build_with(&source, &[]).unwrap_err().join("\n"), expected.trim_end());
}

#[test]
fn the_copy_example_shows_its_real_record() {
    let (_, example) = blocks(DOCS[2].1, "asm").into_iter().find(|(_, text)| text.contains("; record:")).unwrap();
    let shown = example.split("; record:").nth(1).unwrap().split_whitespace();
    let shown: Vec<u8> = shown.map(|byte| u8::from_str_radix(byte, 16).unwrap()).collect();
    assert_eq!(shown.len(), 20);
    let output = fragment_with(&example, &[("cave.png", png(64, &[[0; 4]; 64 * 40]))]).unwrap();
    // The start routine, the 12 bytes of the macro and `ret` come before the record.
    assert_eq!(output.rom[0x40 + common::PROLOGUE_SIZE + 12 + 1..][..20], shown);
}

#[test]
fn the_error_examples_are_real() {
    let expected = &blocks(DOCS[0].1, "").into_iter().find(|(_, text)| text.contains("fix:")).unwrap().1;
    let mut source = vec![String::new(); 50];
    for (line, text) in [
        (1, ".title \"T\""),
        (2, ".id \"t\""),
        (3, ".reset start"),
        (4, ".var score, 1"),
        (5, "start:"),
        (12, "add r9, #1"),
        (20, "st [SPRITE0_XX], r0"),
        (31, "mov r0, #300"),
        (44, "ld r0, score"),
    ] {
        source[line - 1] = text.into();
    }
    let errors = build_with(&source.join("\n"), &[]).unwrap_err();
    assert_eq!(errors.join("\n"), expected.trim_end());
}

/// Every `code span` in a piece of text.
fn spans(text: &str) -> Vec<&str> {
    text.split('`').skip(1).step_by(2).collect()
}

fn section<'a>(text: &'a str, from: &str, to: &str) -> &'a str {
    let start = text.find(from).unwrap_or_else(|| panic!("`{from}` is missing"));
    &text[start..start + text[start..].find(to).unwrap_or_else(|| panic!("`{to}` is missing"))]
}

#[test]
fn every_built_in_name_is_documented_with_its_value() {
    let text = section(DOCS[0].1, "## Built-in names", "**Directives:**");
    let mut documented = Vec::new();
    // Tables of values: names in one column, numbers in the other.
    for row in text[text.find("**Values**").unwrap()..].lines().filter(|line| line.starts_with("| `")) {
        let cells: Vec<&str> = row.split('|').collect();
        let row_names = spans(cells[1]);
        documented.extend(row_names.iter().map(|name| name.to_string()));
        let numbers: Vec<i64> = cells[2]
            .split(|c: char| !c.is_ascii_alphanumeric() && c != '$')
            .filter_map(|word| match word.strip_prefix('$') {
                Some(hex) => i64::from_str_radix(hex, 16).ok(),
                None => word.parse().ok(),
            })
            .collect();
        if row_names.len() == numbers.len() {
            for (name, number) in row_names.iter().zip(numbers) {
                assert_eq!(names::value(name), Some(number), "{name}");
            }
        }
    }
    for (name, value) in [("NOTE_C4", 0x3C00), ("NOTE_A4", 0x4500), ("NOTE_FS4", 66 * 256), ("NOTE_G9", 127 * 256)] {
        assert_eq!(names::value(name), Some(value), "{name}");
    }
    let shown = |name: &str| spans(text).iter().any(|span| span.split(' ').any(|word| word == name));
    for name in names::all() {
        // Blocks and notes are described as ranges.
        let family = name.split('_').next().unwrap().trim_end_matches(|c: char| c.is_ascii_digit());
        let in_range = family == "NOTE"
            || ["SPRITE", "LAYER", "PORT", "SYNTH", "PCM"].contains(&family)
                && name.split_once('_').is_none_or(|(_, field)| shown(field) || field.starts_with("LAYER"));
        assert!(shown(name) || in_range, "`{name}` is not in docs/ASM.md");
    }
    assert!(documented.len() > 40);
}

#[test]
fn every_register_address_matches_the_spec() {
    // Single registers and blocks, from the table in SPEC.md that starts at `$FC00`.
    let mut checked = 0;
    for line in DOCS[2].1.lines().filter(|line| line.starts_with("| `$F")) {
        let cells: Vec<&str> = line.split('|').map(str::trim).collect();
        let (address, name) = (spans(cells[1]), spans(cells[3]));
        let (Some(address), Some(name)) = (address.first(), name.first()) else { continue };
        let Ok(address) = i64::from_str_radix(address.trim_start_matches('$'), 16) else { continue };
        assert_eq!(names::value(name), Some(address), "{name}");
        checked += 1;
    }
    assert!(checked >= 14, "only {checked} registers were found");
}

#[test]
fn every_field_offset_matches_the_spec() {
    // Tables of fields, by the text above them, from the table of offsets in each.
    let mut checked = 0;
    for (heading, block) in [
        ("**Sprite**, 8 bytes", "SPRITE"),
        ("**Layer**", "LAYER"),
        ("**Controller port**", "PORT"),
        ("**Synth channel**", "SYNTH"),
        ("**PCM channel**", "PCM"),
    ] {
        let table = section(DOCS[2].1, heading, "\n\n**");
        for row in table.lines().filter(|line| line.starts_with("| +")) {
            let cells: Vec<&str> = row.split('|').map(str::trim).collect();
            let offset: i64 = cells[1].parse().unwrap();
            // `AXIS0`–`AXIS3` are one byte each; other rows have one name.
            for (i, field) in spans(cells[3]).iter().enumerate() {
                let offset = if i == 0 { offset } else { offset + 3 };
                assert_eq!(names::value(&format!("{block}_{field}")), Some(offset), "{block}_{field}");
                checked += 1;
            }
        }
    }
    for (high, low) in [("HELD_HI", "HELD"), ("PRESSED_HI", "PRESSED"), ("RELEASED_HI", "RELEASED")] {
        let value = |field| names::value(&format!("PORT_{field}")).unwrap();
        assert_eq!(value(high), value(low) + 1);
    }
    assert_eq!(checked, 43);
}

#[test]
fn sprite_layers_match_the_spec() {
    // Bits 5-6 of `ATTR`.
    for layer in 0..4 {
        assert_eq!(names::value(&format!("SPRITE_LAYER{layer}")), Some(layer << 5));
    }
}

/// The page about Ooze has every call and every error, with the numbers that its programs use.
#[test]
fn the_calls_of_ooze_are_in_its_page() {
    let page = include_str!("../../../docs/station/OOZE.md");
    let source = include_str!("../../../games/station/shared/ooze.asm");
    let mut found = [0, 0];
    for line in source.lines() {
        let words: Vec<&str> = line.split_whitespace().collect();
        let row = match words[..] {
            [name, "=", "OOZE", ref rest @ ..] if name.starts_with("ooze_") => {
                found[0] += 1;
                let offset: u32 = rest.get(1).map_or(0, |offset| offset.parse().unwrap());
                format!("| `${:X}` | `{name}` |", 0x100_0000 + offset)
            }
            [name, "=", value, ..] if value.starts_with('-') => {
                found[1] += 1;
                format!("| \u{2212}{} | `{name}` |", &value[1..])
            }
            _ => continue,
        };
        assert!(page.contains(&row), "docs/station/OOZE.md does not have {row}");
    }
    assert_eq!(found, [29, 17]);
}
