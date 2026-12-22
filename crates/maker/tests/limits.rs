//! The largest projects that the limits allow, and names that could clash.

mod common;

use common::{Game, project, room, try_build};
use slime_maker::words;
use std::fmt::Write;

/// Everything at its limit at once still builds, so no other limit is reached first.
#[test]
fn a_project_at_every_limit_builds() {
    let rows = |size: usize, letter: &str| format!("    {}\n", letter.repeat(size)).repeat(size);
    let mut text = String::new();
    for i in 0..252 {
        write!(text, "tile T{i}\n  colors a=9\n  picture\n{}", rows(8, "a")).unwrap();
    }
    for i in 0..98 {
        write!(text, "image I{i}\n  size 8\n  colors a=9\n  picture\n{}", rows(8, "a")).unwrap();
    }
    for i in 0..99 {
        writeln!(text, "sound S{i}\n  wave saw").unwrap();
    }
    for i in 0..100 {
        writeln!(text, "object O{i}").unwrap();
        (0..64).for_each(|v| writeln!(text, "  variable v{v} = {v}").unwrap());
        text += "  script\n    on start\n      total += v63\n    on update\n      v0 += 1\n";
        (0..8).for_each(|tile| writeln!(text, "    on touch T{tile}\n      v1 += 1").unwrap());
    }
    let places: String = (0..64).map(|i| format!("  place O{i} 8 8\n")).collect();
    let empty = format!("    {}\n", ".".repeat(64)).repeat(64);
    (0..99).for_each(|i| write!(text, "room R{i}\n  map\n{empty}{places}").unwrap());
    let shared: String = (0..199).map(|i| format!("  variable s{i} = 1\n")).collect();
    let text = project(&format!("  variable total = 0\n{shared}"), &format!("{text}{}", room(&[], &places)));
    let mut game = Game::new(&text);
    game.play(20, 0);
    assert_eq!(game.shared("total"), 64.0 * 63.0);
}

#[test]
fn too_much_is_an_error() {
    let image = |name: &str| {
        let picture = format!("  picture\n{}", format!("    {}\n", "a".repeat(32)).repeat(32));
        format!("image {name}\n  size 32\n  colors a=9\n{}", picture.repeat(50))
    };
    let errors = try_build(&project("", &format!("{}{}{}", image("A"), image("B"), room(&[], "")))).unwrap_err();
    assert_eq!(errors.len(), 1);
    assert!(errors[0].contains("error: `B` does not fit in video RAM with the images before it\n"), "{}", errors[0]);

    let script = "      n = n * n / 3\n".repeat(3000);
    let object = format!("object A\n  script\n    on start\n{script}");
    let errors = try_build(&project("", &format!("{object}{}", room(&[], "")))).unwrap_err();
    assert!(errors.len() == 1 && errors[0].contains("error: this script is too long\n"), "{}", errors.join("\n"));
}

/// Scripts can spread over several banks and call each other between them.
#[test]
fn scripts_can_fill_many_banks() {
    let mut script = String::from("    on start\n      part0()\n");
    for i in 0..12 {
        let next = if i < 11 { format!("      part{}()\n", i + 1) } else { String::new() };
        write!(script, "    to part{i}\n{}{next}", "      total += random(1) + 1\n".repeat(300)).unwrap();
    }
    let object = format!("object A\n  script\n{script}");
    let mut game = Game::new(&project("  variable total = 0\n", &format!("{object}{}", room(&[], "  place A 8 8\n"))));
    game.play(20, 0);
    assert!(game.output.rom.len() > 4 * 0x4000);
    assert_eq!(game.shared("total"), 3600.0);
}

/// A project may use any name that is not reserved, even one that the engine or the assembler
/// uses, so the names that the compiler writes must never be the same as theirs.
#[test]
fn names_never_clash() {
    let plain = try_build(&project("", &room(&[], ""))).unwrap();
    let mut names: Vec<String> = plain
        .assembly
        .lines()
        .filter_map(|line| {
            let end = line.find(|c: char| !c.is_ascii_alphanumeric() && c != '_')?;
            let name = &line[..end];
            (!name.is_empty() && (line[end..].starts_with(':') || line[end..].trim_start().starts_with('=')))
                .then(|| name.to_string())
        })
        .collect();
    names.extend(plain.map.variables.iter().map(|(_, _, name)| name.clone()));
    // What follows a prefix that the compiler uses is what a project could be calling something.
    let prefixes = [
        "object", "image", "tile", "room", "sound", "own", "shared", "script", "defaults", "touches", "cells", "place",
        "art",
    ];
    let of_project = ["object_", "image_", "tile_", "room_", "sound_", "cells_", "place_", "art_"];
    let known = ["Wall", "Ledge", "Coin", "Small", "Big", "Beep", "Main"];
    for name in names {
        let Some((prefix, rest)) = name.split_once('_') else { continue };
        let by_project = of_project.iter().any(|of| name.starts_with(of)) && known.contains(&rest);
        assert!(!prefixes.contains(&prefix) || by_project, "`{name}` could also be made from a name in a project");
    }
    // Names that mean something to the assembler are fine.
    let sections = "object mov\nobject r0\nobject SPRITE0\n  variable add = 1\n  script\n    to call\n      add = 2\n";
    try_build(&project("  variable lo = 1\n", &format!("{sections}{}", room(&[], "")))).unwrap();
    assert!(!words::is_built_in("mov"));
}

/// A browser has a small stack, so what nests without end is refused instead of filling it.
#[test]
fn nesting_has_an_end() {
    let build = |lines: &str| {
        let object = format!("object A\n  script\n    on start\n{lines}");
        try_build(&project("", &format!("{object}{}", room(&[], "")))).map(|_| ()).map_err(|errors| errors.join("\n"))
    };
    let parentheses = |count: usize| build(&format!("      n = {}1{}\n", "(".repeat(count), ")".repeat(count)));
    let ifs = |count: usize| {
        let ifs: String = (0..count).map(|i| format!("{}if n == 1\n", "  ".repeat(3 + i))).collect();
        build(&format!("      n = 1\n{ifs}{}n = 2\n", "  ".repeat(3 + count)))
    };
    let branches = |count: usize| {
        build(&format!(
            "      n = 1\n      if n == 1\n        n = 2\n{}",
            "      else if n == 1\n        n = 2\n".repeat(count)
        ))
    };
    assert_eq!((parentheses(48), ifs(45), branches(100)), (Ok(()), Ok(()), Ok(())));
    assert!(parentheses(100_000).unwrap_err().contains("error: this line is too long\n"));
    assert!(ifs(2_000).unwrap_err().contains("error: this line is indented too deep\n"));
    assert!(branches(50_000).unwrap_err().contains("error: this `if` has more than 100 `else` lines\n"));
}
