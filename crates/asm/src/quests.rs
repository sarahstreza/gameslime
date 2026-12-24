//! Turns a quest file into assembly. `docs/QUESTS.md` defines the format.
//!
//! The result is a list of source lines, each with the line of the quest file it came from, so
//! that errors found later still point there. It has the texts in one asset, `quest_text`, and
//! tables that refer to them by their offset in it.

use crate::error::{Problem, closest};
use crate::yaml::{self, At, Node, Value};

/// Lines of assembly, each with the line of the quest file it came from.
pub type Lines = Vec<(usize, String)>;

/// The factions that have an opinion of the player, in the order of the game's SIDE_ numbers.
const SIDES: [(&str, &str); 5] = [
    ("independents", "SIDE_CIVIL"),
    ("accord", "SIDE_ACCORD"),
    ("unset", "SIDE_UNSET"),
    ("bloom", "SIDE_BLOOM"),
    ("skimmers", "SIDE_SKIMMER"),
];
const KINDS: [&str; 5] = ["delivery", "passengers", "smuggling", "bounty", "escort"];
/// What can stand in braces in a text, and the byte the game sees instead.
const SLOTS: [(&str, u8); 7] =
    [("place", 1), ("system", 2), ("pay", 3), ("tons", 4), ("cargo", 5), ("ship", 6), ("price", 7)];
const JOB_SLOTS: &[&str] = &["place", "system", "pay", "tons", "cargo", "ship"];

// The most letters that fit, by where a text is shown.
const LONG: usize = 480; // a speech, over several pages
const NAME: usize = 20;
const SHIP: usize = 16; // beside the gauges in flight
const LINE: usize = 24;
const SHORT: usize = 14;
const CHOICE: usize = 23;
const RADIO: usize = 38;
const HAIL: usize = 110;

/// Said over the radio: the section, the name, how long it can be and what it can mention.
const RADIO_LINES: [(&str, &str, usize, &[&str]); 23] = [
    ("accord", "refused", HAIL, &["price"]),
    ("unset", "refused", HAIL, &["price"]),
    ("bloom", "refused", HAIL, &["price"]),
    ("skimmers", "refused", HAIL, &["price"]),
    ("accord", "bribed", RADIO, &[]),
    ("unset", "bribed", RADIO, &[]),
    ("bloom", "bribed", RADIO, &[]),
    ("skimmers", "bribed", RADIO, &[]),
    ("accord", "hunters", RADIO, &[]),
    ("unset", "hunters", RADIO, &[]),
    ("bloom", "hunters", RADIO, &[]),
    ("skimmers", "hunters", RADIO, &[]),
    ("customs", "scanning", RADIO, &[]),
    ("customs", "clear", RADIO, &[]),
    ("customs", "lost", RADIO, &[]),
    ("customs", "caught", HAIL, &["price"]),
    ("customs", "fined", RADIO, &[]),
    ("customs", "ran", RADIO, &[]),
    ("escort", "attack", RADIO, &[]),
    ("escort", "safe", RADIO, &[]),
    ("escort", "lost", RADIO, &[]),
    ("escort", "wait", RADIO, &[]),
    ("bounty", "found", RADIO, &["ship"]),
];

/// The names a job can have, so that `done` is not taken for a mistyped `tons`.
const JOB_FIELDS: [&str; 22] = [
    "kind",
    "from",
    "title",
    "once",
    "tons",
    "cargo",
    "to",
    "ship",
    "foes",
    "pay",
    "pay-per-jump",
    "standing",
    "needs",
    "after",
    "offer",
    "ask",
    "yes",
    "no",
    "taken",
    "done",
    "failed",
    "name",
];

fn problem<T>(line: usize, message: impl Into<String>, fix: impl Into<String>) -> At<T> {
    Err((line, Problem { message: message.into(), fix: fix.into() }))
}

/// The fields of one entry, taken out as they are read. Whatever is left at the end is a mistake.
struct Entry {
    line: usize,
    /// What it is, for errors: "the job `jam-run`".
    what: String,
    left: Vec<(usize, String, Node)>,
    known: Vec<&'static str>,
}

impl Entry {
    fn new(node: Node, what: impl Into<String>) -> At<Entry> {
        let what = what.into();
        match node.value {
            Value::Fields(left) => Ok(Entry { line: node.line, what, left, known: Vec::new() }),
            _ => problem(node.line, format!("{what} needs lines such as `name: value`"), "indent them below it"),
        }
    }

    fn take(&mut self, name: &'static str) -> Option<Node> {
        self.known.push(name);
        let at = self.left.iter().position(|(_, other, _)| other == name)?;
        Some(self.left.remove(at).2)
    }

    fn need(&mut self, name: &'static str) -> At<Node> {
        match self.take(name) {
            Some(node) => Ok(node),
            None => match closest(name, self.left.iter().map(|(_, other, _)| other.as_str()))
                .filter(|other| !JOB_FIELDS.contains(other))
            {
                Some(other) => {
                    let line =
                        self.left.iter().find(|(_, left, _)| left == other).map_or(self.line, |(line, ..)| *line);
                    problem(line, format!("unknown name `{other}`"), format!("use `{name}`"))
                }
                None => problem(self.line, format!("{} has no `{name}`", self.what), format!("add `{name}:` to it")),
            },
        }
    }

    fn finish(self) -> At<()> {
        match self.left.first() {
            None => Ok(()),
            Some((line, name, _)) => {
                let fix = match closest(name, self.known.iter().copied()) {
                    Some(known) => format!("did you mean `{known}`?"),
                    None => format!("use one of: {}", self.known.join(", ")),
                };
                problem(*line, format!("{} cannot have `{name}`", self.what), fix)
            }
        }
    }
}

fn text(node: Node) -> At<(usize, String)> {
    match node.value {
        Value::Text(text) => Ok((node.line, text)),
        Value::List(_) => problem(node.line, "one text is needed here, not a list", "remove the `-` or brackets"),
        Value::Fields(_) => {
            problem(node.line, "one text is needed here", "put quotes around text that has a `:` in it")
        }
    }
}

/// A list, or one value that stands for a list of itself.
fn list(node: Node) -> Vec<Node> {
    match node.value {
        Value::List(list) => list,
        _ => vec![node],
    }
}

fn number(node: Node, least: i32, most: i32) -> At<i32> {
    let (line, text) = text(node)?;
    match text.parse::<i32>() {
        Ok(number) if (least..=most).contains(&number) => Ok(number),
        _ => problem(line, format!("`{text}` does not work here"), format!("use a number from {least} to {most}")),
    }
}

fn one_of<'a>(line: usize, text: &str, choices: impl Iterator<Item = &'a str> + Clone) -> At<usize> {
    match choices.clone().position(|choice| choice == text) {
        Some(at) => Ok(at),
        None => {
            let fix = match closest(text, choices.clone()) {
                Some(choice) => format!("did you mean `{choice}`?"),
                None => format!("use one of: {}", choices.collect::<Vec<_>>().join(", ")),
            };
            problem(line, format!("unknown name `{text}`"), fix)
        }
    }
}

/// The game's own constant for a name, such as `PLACE_CURD_STATION`.
fn constant(prefix: &str, node: Node) -> At<(usize, String)> {
    let (line, name) = text(node)?;
    if name.is_empty() || !name.chars().all(|c| c.is_ascii_alphanumeric() || c == '-') {
        return problem(
            line,
            format!("`{name}` is not a short name"),
            "use small letters and `-`, as in `curd-station`",
        );
    }
    Ok((line, format!("{prefix}_{}", name.to_uppercase().replace('-', "_"))))
}

/// A number that stands for a name in saved games. It must not change when other jobs do.
fn key_of(name: &str) -> u16 {
    let hash = name.bytes().fold(0x811C_9DC5_u32, |hash, byte| (hash ^ u32::from(byte)).wrapping_mul(0x0100_0193));
    match (hash ^ (hash >> 16)) as u16 {
        0 => 1,
        key => key,
    }
}

#[derive(Default)]
struct Writer {
    lines: Lines,
    /// All texts, each ending in 0. The first is empty, so offset 0 means there is none.
    texts: Vec<u8>,
    lists: usize,
}

impl Writer {
    fn line(&mut self, at: usize, text: impl Into<String>) {
        self.lines.push((at, text.into()));
    }

    /// Keep a text for the game. Returns its offset in `quest_text`.
    fn keep(&mut self, node: Node, most: usize, slots: &[&str]) -> At<usize> {
        let (line, text) = text(node)?;
        let bytes = game_text(line, &text, slots)?;
        if bytes.is_empty() {
            return problem(line, "this text is empty", "write something, or remove the line");
        }
        if bytes.len() > most {
            return problem(
                line,
                format!("this text has {} letters, and {most} fit here", bytes.len()),
                format!("make it {} shorter", bytes.len() - most),
            );
        }
        let at = self.texts.len();
        self.texts.extend(bytes);
        self.texts.push(0);
        if self.texts.len() > 0xFFFF {
            return problem(line, "all texts together are over 64 KB", "make some of them shorter");
        }
        Ok(at)
    }

    /// The same for a text that may be left out.
    fn keep_if(&mut self, node: Option<Node>, most: usize, slots: &[&str]) -> At<usize> {
        node.map_or(Ok(0), |node| self.keep(node, most, slots))
    }

    /// Write a table of its own, and return its label.
    fn table(&mut self, line: usize, values: &str) -> String {
        self.lists += 1;
        let label = format!("quest_list_{}", self.lists);
        self.line(line, format!("{label}: {values}"));
        label
    }

    /// Write texts to choose from: how many, then the offset of each. Returns the label, or 0.
    fn choices(&mut self, node: Option<Node>) -> At<String> {
        let Some(node) = node else { return Ok("0".into()) };
        let line = node.line;
        let mut offsets = Vec::new();
        for node in list(node) {
            offsets.push(self.keep(node, LONG, &[])?.to_string());
        }
        if offsets.is_empty() {
            return problem(line, "this list is empty", "add a line such as `- Hello.`");
        }
        Ok(self.table(line, &format!(".word {}, {}", offsets.len(), offsets.join(", "))))
    }

    /// Write places to choose from, ending in 255. Returns the label.
    fn places(&mut self, node: Node) -> At<String> {
        let line = node.line;
        let mut names = Vec::new();
        for node in list(node) {
            let (line, name) = constant("PLACE", node)?;
            // Each place is on a line of its own, to report an unknown one there.
            names.push((line, name));
        }
        if names.is_empty() {
            return problem(line, "this list is empty", "add a place, such as `[pectin]`");
        }
        self.lists += 1;
        let label = format!("quest_list_{}", self.lists);
        self.line(line, format!("{label}:"));
        for (line, name) in names {
            self.line(line, format!(".byte {name}"));
        }
        self.line(line, ".byte 255");
        Ok(label)
    }
}

/// A text as the game keeps it: plain letters, single spaces, and a byte for each slot.
fn game_text(line: usize, text: &str, slots: &[&str]) -> At<Vec<u8>> {
    let mut plain = String::new();
    for c in text.split_whitespace().collect::<Vec<_>>().join(" ").chars() {
        match c {
            '\u{2018}' | '\u{2019}' => plain.push('\''),
            '\u{201C}' | '\u{201D}' => plain.push('"'),
            '\u{2026}' => plain.push_str("..."),
            '\u{2013}' | '\u{2014}' => plain.push('-'),
            ' '..='~' => plain.push(c),
            _ => return problem(line, format!("the game cannot show `{c}`"), "use plain letters"),
        }
    }
    let mut bytes = Vec::new();
    let mut rest = plain.as_str();
    while let Some(open) = rest.find('{') {
        let Some(size) = rest[open..].find('}') else {
            return problem(line, "a `{` has no `}`", "write `{place}`, or remove the `{`");
        };
        let name = &rest[open + 1..open + size];
        if slots.is_empty() {
            return problem(line, format!("`{{{name}}}` does not work here"), "write it out");
        }
        let at = one_of(line, name, slots.iter().copied())?;
        let (_, byte) = SLOTS.iter().find(|(slot, _)| *slot == slots[at]).expect("every slot is listed");
        bytes.extend(rest[..open].bytes());
        bytes.push(*byte);
        rest = &rest[open + size + 1..];
    }
    bytes.extend(rest.bytes());
    Ok(bytes)
}

/// Writes one entry's texts and lists, and returns its row in the table.
type Write<'a> = dyn Fn(&mut Writer, usize, &str, Node) -> At<Lines> + 'a;

/// Everyone or everything in one section, with its name and line.
fn section(file: &mut Entry, name: &'static str) -> At<Vec<(usize, String, Node)>> {
    Ok(Entry::new(file.need(name)?, format!("`{name}`"))?.left)
}

/// Turn a quest file into source lines, or say everything that is wrong with it.
pub fn translate(text: &str) -> Result<Lines, Vec<(usize, Problem)>> {
    let mut errors = Vec::new();
    let mut writer = Writer { texts: vec![0], ..Writer::default() };
    if let Err(error) = file(text, &mut writer, &mut errors) {
        errors.push(error);
    }
    if !errors.is_empty() {
        errors.sort_by_key(|(line, _)| *line);
        return Err(errors);
    }
    let texts = std::mem::take(&mut writer.texts);
    writer.line(1, ".asset quest_text, data");
    for bytes in texts.chunks(32) {
        let bytes: Vec<String> = bytes.iter().map(ToString::to_string).collect();
        writer.line(1, format!(".byte {}", bytes.join(", ")));
    }
    writer.line(1, ".endasset");
    Ok(writer.lines)
}

fn file(text: &str, writer: &mut Writer, errors: &mut Vec<(usize, Problem)>) -> At<()> {
    let mut file = Entry::new(yaml::read(text)?, "the quest file")?;
    let bars = section(&mut file, "bars")?;
    let people = section(&mut file, "people")?;
    let jobs = section(&mut file, "jobs")?;
    let radio = file.need("radio")?;
    file.finish()?;

    let people_names: Vec<String> = people.iter().map(|(_, name, _)| name.clone()).collect();
    let job_names: Vec<String> = jobs.iter().map(|(_, name, _)| name.clone()).collect();
    for (i, (line, name, _)) in jobs.iter().enumerate() {
        if let Some(other) = job_names[..i].iter().find(|other| key_of(other) == key_of(name)) {
            // Saved games cannot tell these two apart.
            errors.push((
                *line,
                Problem {
                    message: format!("`{name}` is too much like `{other}`"),
                    fix: "give this job another short name".into(),
                },
            ));
        }
    }

    let mut rows = Vec::new();
    let mut each = |section: Vec<(usize, String, Node)>, writer: &mut Writer, write: &Write| {
        for (line, name, node) in section {
            match write(writer, line, &name, Node { line, ..node }) {
                Ok(row) => rows.extend(row),
                Err(error) => errors.push(error),
            }
        }
        std::mem::take(&mut rows)
    };
    let counts = [bars.len(), people.len(), jobs.len()];
    let bar_rows = each(bars, writer, &bar);
    let people_rows = each(people, writer, &person);
    let job_rows =
        each(jobs, writer, &|writer, line, name, node| job(writer, line, name, node, &people_names, &job_names));
    let radio_row = match radio_lines(writer, radio) {
        Ok(row) => row,
        Err(error) => {
            errors.push(error);
            Vec::new()
        }
    };

    for (i, kind) in KINDS.iter().enumerate() {
        writer.line(1, format!("QUEST_{} = {i}", kind.to_uppercase()));
    }
    for (i, (section, name, ..)) in RADIO_LINES.iter().enumerate() {
        writer.line(1, format!("RADIO_{}_{} = {i}", section.to_uppercase(), name.to_uppercase()));
    }
    for (label, count, size, rows) in [
        ("quest_bars", counts[0], BAR_SIZE, bar_rows),
        ("quest_people", counts[1], PERSON_SIZE, people_rows),
        ("quest_jobs", counts[2], JOB_SIZE, job_rows),
        ("quest_radio", RADIO_LINES.len(), 2, radio_row),
    ] {
        let name = label.to_uppercase();
        writer.line(1, format!("{name} = {count}"));
        writer.line(1, format!("{name}_SIZE = {size}"));
        writer.line(1, format!("{label}:"));
        writer.lines.extend(rows);
    }
    Ok(())
}

// The game's bar.asm and jobs.asm name the offsets in these rows.
const BAR_SIZE: usize = 12;
const PERSON_SIZE: usize = 10;
const JOB_SIZE: usize = 54;

fn bar(writer: &mut Writer, line: usize, name: &str, node: Node) -> At<Lines> {
    let mut entry = Entry::new(node, format!("the bar in `{name}`"))?;
    let (_, place) = constant("PLACE", Node { line, value: Value::Text(name.into()) })?;
    let title = writer.keep(entry.need("name")?, LINE, &[])?;
    let keeper = writer.keep(entry.need("keeper")?, SHORT, &[])?;
    let says = entry.need("says")?;
    let says = writer.choices(Some(says))?;
    let friends = writer.choices(entry.take("to-friends"))?;
    let enemies = writer.choices(entry.take("to-enemies"))?;
    entry.finish()?;
    Ok(vec![
        (line, format!(".byte {place}, 0")),
        (line, format!(".word {title}, {keeper}, {says}, {friends}, {enemies}")),
    ])
}

fn person(writer: &mut Writer, line: usize, name: &str, node: Node) -> At<Lines> {
    let mut entry = Entry::new(node, format!("the person `{name}`"))?;
    let title = writer.keep(entry.need("name")?, NAME, &[])?;
    let about = writer.keep(entry.need("about")?, LINE, &[])?;
    let (face_line, face) = constant("FACE", entry.need("face")?)?;
    let says = entry.need("says")?;
    let says = writer.choices(Some(says))?;
    let bars = entry.need("bars")?;
    let bars = match &bars.value {
        Value::Text(text) if text == "anywhere" => "0".into(),
        _ => writer.places(bars)?,
    };
    entry.finish()?;
    Ok(vec![(line, format!(".word {title}, {about}, {says}, {bars}")), (face_line, format!(".byte {face}, 0"))])
}

/// Four numbers, one for the opinion of each faction. `other` is for those not in the list.
fn opinions(node: Option<Node>, what: &str, other: i32) -> At<Vec<String>> {
    let mut values = [other; 4];
    if let Some(node) = node {
        for (line, name, node) in Entry::new(node, format!("`{what}`"))?.left {
            let side = one_of(line, &name, SIDES[1..].iter().map(|(side, _)| *side))?;
            values[side] = number(node, -100, 100)?;
        }
    }
    Ok(values.iter().map(ToString::to_string).collect())
}

struct Ship {
    name: usize,
    hull: (usize, String),
    side: &'static str,
}

fn ship(writer: &mut Writer, node: Node) -> At<Ship> {
    let mut entry = Entry::new(node, "`ship`")?;
    let name = writer.keep(entry.need("name")?, SHIP, &[])?;
    let hull = constant("HULL", entry.need("hull")?)?;
    let side = side(entry.take("side"), "SIDE_CIVIL")?;
    entry.finish()?;
    Ok(Ship { name, hull, side })
}

fn side(node: Option<Node>, other: &'static str) -> At<&'static str> {
    let Some(node) = node else { return Ok(other) };
    let (line, name) = text(node)?;
    Ok(SIDES[one_of(line, &name, SIDES.iter().map(|(side, _)| *side))?].1)
}

fn job(writer: &mut Writer, line: usize, name: &str, node: Node, people: &[String], jobs: &[String]) -> At<Lines> {
    let mut entry = Entry::new(node, format!("the job `{name}`"))?;
    let (kind_line, kind_name) = text(entry.need("kind")?)?;
    let kind = KINDS[one_of(kind_line, &kind_name, KINDS.iter().copied())?];
    let (from_line, from) = text(entry.need("from")?)?;
    let from = one_of(from_line, &from, people.iter().map(String::as_str))?;
    let title = writer.keep(entry.need("title")?, LINE, &[])?;
    let once = match entry.take("once") {
        None => 0,
        Some(node) => {
            let (line, text) = text(node)?;
            one_of(line, &text, ["no", "yes", "false", "true"].into_iter())? % 2
        }
    };

    // What the job is about. Only some kinds have a cargo, or ships.
    let carries = ["delivery", "passengers", "smuggling"].contains(&kind);
    let (tons, cargo) = if carries {
        (number(entry.need("tons")?, 1, 90)?, writer.keep(entry.need("cargo")?, NAME, &[])?)
    } else {
        (0, 0)
    };
    let places = if kind == "escort" { "0".into() } else { writer.places(entry.need("to")?)? };
    let (target, foes, foe_side) = if carries {
        (Ship { name: 0, hull: (line, "0".into()), side: "0" }, 0, "0")
    } else {
        let target = ship(writer, entry.need("ship")?)?;
        // A bounty may fly with friends. Whoever is escorted has enemies.
        let foes = if kind == "escort" { Some(entry.need("foes")?) } else { entry.take("foes") };
        let own_side = if kind == "escort" { "SIDE_SKIMMER" } else { target.side };
        match foes {
            None => (target, 0, own_side),
            Some(node) => {
                let mut entry = Entry::new(node, "`foes`")?;
                let count = number(entry.need("count")?, 1, 5)?;
                let side = side(entry.take("side"), own_side)?;
                entry.finish()?;
                (target, count, side)
            }
        }
    };

    let pay = number(entry.need("pay")?, 0, 60_000)?;
    let per_jump = entry.take("pay-per-jump").map_or(Ok(0), |node| number(node, 0, 2000))?;
    let standing = opinions(entry.take("standing"), "standing", 0)?;
    let needs = opinions(entry.take("needs"), "needs", -128)?;
    let mut after = Vec::new();
    for node in entry.take("after").map_or(Vec::new(), list) {
        let (line, name) = text(node)?;
        let job = one_of(line, &name, jobs.iter().map(String::as_str))?;
        if after.len() == 2 {
            return problem(line, "a job can wait for two others at most", "remove one of them");
        }
        after.push(key_of(&jobs[job]));
    }
    after.resize(2, 0);

    let offer = writer.keep(entry.need("offer")?, LONG, JOB_SLOTS)?;
    let mut asks = [0; 4];
    for (i, node) in entry.take("ask").map_or(Vec::new(), list).into_iter().enumerate() {
        if i == 2 {
            return problem(node.line, "there is room for two questions", "remove one of them");
        }
        let mut ask = Entry::new(node, "a question")?;
        asks[i * 2] = writer.keep(ask.need("say")?, CHOICE, &[])?;
        asks[i * 2 + 1] = writer.keep(ask.need("reply")?, LONG, JOB_SLOTS)?;
        ask.finish()?;
    }
    let yes = writer.keep_if(entry.take("yes"), CHOICE, &[])?;
    let no = writer.keep_if(entry.take("no"), CHOICE, &[])?;
    let taken = writer.keep_if(entry.take("taken"), LONG, JOB_SLOTS)?;
    let done = writer.keep(entry.need("done")?, LONG, JOB_SLOTS)?;
    let failed = writer.keep(entry.need("failed")?, LONG, JOB_SLOTS)?;
    entry.finish()?;

    let key = key_of(name);
    Ok(vec![
        (line, format!(".word {key}")),
        (line, format!(".byte QUEST_{}, {from}, {once}, {tons}", kind.to_uppercase())),
        (line, format!(".word {pay}, {per_jump}")),
        (line, format!(".byte {}, {}", standing.join(", "), needs.join(", "))),
        (line, format!(".word {}, {}, {places}", after[0], after[1])),
        (target.hull.0, format!(".byte {}, {}, {foes}, {foe_side}", target.hull.1, target.side)),
        (line, format!(".word {title}, {cargo}, {}", target.name)),
        (line, format!(".word {offer}, {}, {}, {}, {}", asks[0], asks[1], asks[2], asks[3])),
        (line, format!(".word {yes}, {no}, {taken}, {done}, {failed}")),
    ])
}

fn radio_lines(writer: &mut Writer, node: Node) -> At<Lines> {
    let mut entry = Entry::new(node, "`radio`")?;
    let mut sections: Vec<(&str, Entry)> = Vec::new();
    let mut rows = Vec::new();
    for (section, name, most, slots) in RADIO_LINES {
        if sections.iter().all(|(other, _)| *other != section) {
            let node = entry.need(section)?;
            sections.push((section, Entry::new(node, format!("`{section}`"))?));
        }
        let (_, lines) = sections.iter_mut().find(|(other, _)| *other == section).expect("just added");
        let node = lines.need(name)?;
        let line = node.line;
        rows.push((line, format!(".word {}", writer.keep(node, most, slots)?)));
    }
    sections.into_iter().try_for_each(|(_, lines)| lines.finish())?;
    entry.finish()?;
    Ok(rows)
}
