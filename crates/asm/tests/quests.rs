//! Quest files: what they turn into, and what is said about mistakes in them.

mod common;
use common::build_with;

/// Names that a game must define for `SMALL`.
const NAMES: &str = "PLACE_DOCK = 3\nPLACE_FAR_MOON = 9\nFACE_BO = 1\nHULL_TUB = 2\n\
    SIDE_CIVIL = 0\nSIDE_ACCORD = 1\nSIDE_UNSET = 2\nSIDE_BLOOM = 3\nSIDE_SKIMMER = 4\n";

const RADIO: &str = "radio:
  accord: {refused: No., bribed: Yes., hunters: You.}
  unset: {refused: No., bribed: Yes., hunters: You.}
  bloom: {refused: No., bribed: Yes., hunters: You.}
  skimmers: {refused: 'Pay {price}.', bribed: Yes., hunters: You.}
  customs: {scanning: Hm., clear: Go., lost: Oh., caught: 'Pay {price}.', fined: Ta., ran: Stop.}
  escort: {attack: Help., safe: Thanks., lost: Alas., wait: Not yet.}
  bounty: {found: 'It is {ship}.'}
";

const SMALL: &str = "bars:
  dock:
    name: The Dock
    keeper: Al
    says: [Hello., Goodbye.]
people:
  bo:
    name: Bo
    about: A slime
    face: bo
    bars: [dock]
    says: Nice day.
jobs:
  soup-run:
    from: bo
    kind: delivery
    title: Soup
    to: [dock, far-moon]
    tons: 4
    cargo: Soup
    pay: 300
    pay-per-jump: 50
    standing: {bloom: 5, skimmers: -2}
    needs: {accord: 10}
    offer: Take {tons} t to {place}.
    done: Ta.
    failed: Oh.
  hunt:
    from: bo
    kind: bounty
    after: soup-run
    once: yes
    title: Hunt
    to: dock
    ship: {name: Big Al, hull: tub, side: skimmers}
    pay: 900
    offer: \"Find \\u201C{ship}\\u201D\\u2026\"
    ask:
      - {say: Why?, reply: Because.}
    done: Ta.
    failed: Oh.
";

/// Build a game that only holds a quest file, with bank 0 from the first table on.
fn build(file: &str) -> Result<slime_asm::Output, Vec<String>> {
    let source =
        format!(".title \"Test\"\n.id \"test\"\n.reset start\n{NAMES}start: jmp start\n.include \"quests.yaml\"\n");
    build_with(&source, &[("quests.yaml", format!("{file}{RADIO}").into_bytes())])
}

#[test]
fn a_quest_file_becomes_tables() {
    let output = build(SMALL).unwrap_or_else(|errors| panic!("{}", errors.join("\n")));
    // The start routine, a list for the bar, two for the person, and the places of both jobs.
    let mut expected: Vec<u8> = vec![2, 0];
    let texts =
        b"\0The Dock\0Al\0Hello.\0Goodbye.\0Bo\0A slime\0Nice day.\0Soup\0Soup\0Take \x04 t to \x01.\0Ta.\0Oh.\0\
        Hunt\0Big Al\0Find \"\x06\"...\0Why?\0Because.\0Ta.\0Oh.\0";
    let find = |text: &str, from: usize| {
        let at = texts[from..].windows(text.len() + 1).position(|bytes| bytes == [text.as_bytes(), b"\0"].concat());
        from + at.unwrap()
    };
    let word = |at: usize| (at as u16).to_le_bytes();
    expected.extend([word(find("Hello.", 0)), word(find("Goodbye.", 0))].concat());
    expected.extend([1, 0]);
    expected.extend(word(find("Nice day.", 0)));
    expected.extend([3, 255, 3, 9, 255, 3, 255]);
    let start = 0x40 + 3;
    assert_eq!(output.rom[start..start + expected.len()], expected);
    assert!(output.rom.windows(texts.len()).any(|bytes| bytes == texts), "the texts are together in one asset");

    // The bar: its place, name, keeper, what is said there, and nothing for friends or enemies.
    let row = start + expected.len();
    let list =
        |offset: usize| word(usize::from(u16::from_le_bytes([output.rom[row + 6], output.rom[row + 7]])) + offset);
    let bar = [&[3, 0][..], &word(1), &word(find("Al", 0)), &list(0), &[0; 4]].concat();
    assert_eq!(output.rom[row..row + 12], bar);
    let person = [&word(find("Bo", 0))[..], &word(find("A slime", 0)), &list(6), &list(10), &[1, 0]].concat();
    assert_eq!(output.rom[row + 12..row + 22], person);
    let job = &output.rom[row + 22 + 54..][..54];
    let key = &output.rom[row + 22..][..2];
    let hunt = find("Hunt", 0);
    let expected = [
        &[3, 0, 1, 0][..],                 // a bounty from Bo, once, no tons
        &[132, 3, 0, 0],                   // 900
        &[0, 0, 0, 0, 128, 128, 128, 128], // changes no opinion, and needs none
        key,
        &[0, 0],
        &list(15),
        &[2, 4, 0, 4], // a Skimmer's Tub, alone
        &word(hunt),
        &[0, 0],
        &word(find("Big Al", hunt)),
        &word(find("Find \"\x06\"...", hunt)),
        &word(find("Why?", hunt)),
        &word(find("Because.", hunt)),
        &[0; 4],
        &[0; 6],
        &word(find("Ta.", hunt)),
        &word(find("Oh.", hunt)),
    ]
    .concat();
    assert_eq!(job[2..], expected);
}

#[test]
fn a_mistake_is_reported_on_its_line_with_a_fix() {
    for (from, to, expected) in [
        ("tons: 4", "tones: 4", "19: unknown name `tones` / use `tons`"),
        ("    tons: 4\n", "", "14: the job `soup-run` has no `tons` / add `tons:` to it"),
        ("tons: 4", "tons: lots", "19: `lots` does not work here / use a number from 1 to 90"),
        (
            "from: bo\n    kind: delivery",
            "from: bob\n    kind: delivery",
            "15: unknown name `bob` / did you mean `bo`?",
        ),
        ("kind: delivery", "kind: dilevery", "16: unknown name `dilevery` / did you mean `delivery`?"),
        ("far-moon", "far-mon", "18: unknown name `PLACE_FAR_MON` / did you mean `PLACE_FAR_MOON`?"),
        ("{tons} t", "{ton} t", "25: unknown name `ton` / did you mean `tons`?"),
        (
            "{tons} t",
            "{tons t",
            "25: unknown name `tons t to {place` / use one of: place, system, pay, tons, cargo, ship",
        ),
        ("Goodbye.", "'Goodbye {place}'", "5: `{place}` does not work here / write it out"),
        ("Hello.", "Hell\u{00f6}.", "5: the game cannot show `\u{00f6}` / use plain letters"),
        ("after: soup-run", "after: soup", "31: unknown name `soup` / use one of: soup-run, hunt"),
        (
            "keeper: Al",
            "keeper: Alexander the Great",
            "4: this text has 19 letters, and 14 fit here / make it 5 shorter",
        ),
        ("  hunt:", "  soup-run:", "28: `soup-run` is already on line 14 / keep one of them"),
        ("bloom: 5", "blooms: 5", "23: unknown name `blooms` / did you mean `bloom`?"),
        (
            "    title: Soup\n",
            "    title: Soup: hot\n",
            "17: this is not YAML: mapping values are not allowed in this context / check the spaces at the start of the line, and put quotes around text that has a `:` or `#` in it",
        ),
    ] {
        assert!(SMALL.contains(from), "{from}");
        let Err(errors) = build(&SMALL.replacen(from, to, 1)) else { panic!("no error for {to}") };
        let short: Vec<String> = errors
            .iter()
            .map(|error| {
                error.replacen("quests.yaml:", "", 1).replacen(" error: ", " ", 1).replacen("\n  fix: ", " / ", 1)
            })
            .collect();
        assert_eq!(short, [expected]);
    }
}

#[test]
fn a_mistake_does_not_make_every_use_of_the_file_an_error() {
    let source = format!(
        ".title \"Test\"\n.id \"test\"\n.reset start\n{NAMES}start: mov r0, #QUEST_BARS\n.include \"quests.yaml\"\n"
    );
    let file = format!("{}{RADIO}", SMALL.replacen("tons: 4", "tons: lots", 1));
    let Err(errors) = build_with(&source, &[("quests.yaml", file.into_bytes())]) else { panic!("no error") };
    assert_eq!(errors.len(), 1, "{errors:?}");
}
