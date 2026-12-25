//! Scripted input: lines such as `60 port1 +right`, and for a computer, `60 type "hello"`.

use slime_core::input::PORTS;
use slime_core2::input::{PAD_BUTTONS, Pad, STICK_EDGE};
use slime_core2::keyboard::{Action, KEYS, KeyEvent};

/// The buttons of a pad without sticks, which come first in `PAD_BUTTONS`.
const BUTTONS: usize = slime_core::input::PAD_BUTTONS.len();

/// What a line of a script does.
#[derive(PartialEq, Eq, Debug)]
pub enum Input {
    /// What happens in a port from this frame on.
    Pad(usize, Pad),
    /// What happens on the keyboard.
    Keys(Vec<KeyEvent>),
}

#[derive(PartialEq, Eq, Debug)]
struct Change {
    frame: u64,
    input: Input,
}

/// What the machine has that a script can use.
#[derive(Clone, Copy, Default, Debug)]
pub struct Sockets {
    /// Whether the pads have sticks, L2 and R2.
    pub sticks: bool,
    pub keyboard: bool,
}

#[derive(PartialEq, Eq, Debug)]
pub struct Script {
    /// In frame order.
    changes: Vec<Change>,
}

impl Script {
    /// Read a script. The error lists every bad line.
    pub fn parse(name: &str, text: &str, sockets: Sockets) -> Result<Script, String> {
        let (mut changes, mut errors) = (Vec::new(), Vec::new());
        let mut pads = [Pad::default(); PORTS];
        let mut last = 0;
        for (number, line) in (1..).zip(text.lines()) {
            let line = without_comment(line);
            if line.is_empty() {
                continue;
            }
            match read_line(line, last, sockets, &mut pads) {
                Ok(line) => {
                    last = line.last().expect("a line changes something").frame;
                    changes.extend(line);
                }
                Err((problem, fix)) => errors.push(format!("{name}:{number}: error: {problem}\n  fix: {fix}")),
            }
        }
        if errors.is_empty() { Ok(Script { changes }) } else { Err(errors.join("\n")) }
    }

    /// The last frame with a change.
    pub fn last_frame(&self) -> Option<u64> {
        self.changes.last().map(|change| change.frame)
    }

    /// What happens in a frame.
    pub fn changes(&self, frame: u64) -> impl Iterator<Item = &Input> {
        self.changes.iter().filter(move |change| change.frame == frame).map(|change| &change.input)
    }
}

/// A line up to its comment, which starts with a `;` outside quotes.
fn without_comment(line: &str) -> &str {
    let mut quoted = false;
    let mut escaped = false;
    let end = line.find(|c| {
        quoted ^= c == '"' && !escaped;
        escaped = c == '\\' && !escaped;
        c == ';' && !quoted
    });
    line[..end.unwrap_or(line.len())].trim()
}

/// The keys that type what is between quotes, a press and a release for each character.
fn read_text(text: &str) -> Result<Vec<[KeyEvent; 2]>, (String, String)> {
    let bad = || (format!("`{text}` is not text in quotes"), "write it as in `60 type \"hello\\n\"`".to_string());
    let inside = text.strip_prefix('"').and_then(|text| text.strip_suffix('"')).ok_or_else(bad)?;
    let mut events = Vec::new();
    let mut characters = inside.chars();
    while let Some(character) = characters.next() {
        let character = match character {
            '"' => return Err(bad()),
            '\\' => match characters.next() {
                Some('n') => '\n',
                Some(same @ ('"' | '\\')) => same,
                _ => {
                    return Err((
                        "a `\\` in the text is not part of `\\n`, `\\\"` or `\\\\`".into(),
                        "write it twice".into(),
                    ));
                }
            },
            other => other,
        };
        events.push(KeyEvent::typing(character));
    }
    if events.is_empty() { Err(bad()) } else { Ok(events) }
}

/// Keys that go down or up, by their names.
fn read_keys<'a>(words: impl Iterator<Item = &'a str>) -> Result<Vec<KeyEvent>, (String, String)> {
    let mut events = Vec::new();
    for word in words {
        let (action, name) = match word.split_at_checked(1) {
            Some(("+", name)) => (Action::Press, name),
            Some(("-", name)) => (Action::Release, name),
            _ => {
                let fix = "write `+enter` to press Enter and `-enter` to let go";
                return Err((format!("`{word}` has no + or -"), fix.into()));
            }
        };
        let Some((key, _)) = KEYS.iter().find(|(_, known)| *known == name) else {
            let fix = "use a name from docs/station/ASM.md in lowercase, without `KEY_`";
            return Err((format!("`{name}` is not a key"), fix.into()));
        };
        events.push(KeyEvent { key: *key, action, ..KeyEvent::default() });
    }
    if events.is_empty() {
        return Err(("this line changes nothing".into(), "add a key, as in `60 keys +enter`".into()));
    }
    Ok(events)
}

fn read_line(
    line: &str,
    last: u64,
    Sockets { sticks, keyboard }: Sockets,
    pads: &mut [Pad; PORTS],
) -> Result<Vec<Change>, (String, String)> {
    let problem = |problem: String, fix: &str| Err((problem, fix.to_string()));
    let mut words = line.split_whitespace();
    let frame = words.next().unwrap_or("");
    let Ok(frame) = frame.parse::<u64>() else {
        return problem(format!("`{frame}` is not a frame number"), "start with the frame, as in `60 port1 +right`");
    };
    if frame < last {
        return problem(format!("frame {frame} comes after frame {last}"), "put the lines in frame order");
    }
    let name = words.next().unwrap_or("");
    if keyboard && name == "keys" {
        return Ok(vec![Change { frame, input: Input::Keys(read_keys(words)?) }]);
    }
    if keyboard && name == "type" {
        let text = line.split_once("type").expect("the word is there").1.trim();
        let keys = (frame..).zip(read_text(text)?);
        return Ok(keys.map(|(frame, keys)| Change { frame, input: Input::Keys(keys.into()) }).collect());
    }
    let Some(port) = (0..PORTS).find(|port| name == format!("port{}", port + 1)) else {
        let what = if keyboard { "a port, `keys` or `type`" } else { "a port" };
        return problem(format!("`{name}` is not {what}"), "use port1 to port4, as in `60 port1 +right`");
    };
    let buttons = if sticks { &PAD_BUTTONS[..] } else { &PAD_BUTTONS[..BUTTONS] };
    let mut now = pads[port];
    let mut count = 0;
    for word in words {
        count += 1;
        if let Some((stick, place)) = word.split_once('=') {
            let stick = match stick {
                "left" if sticks => &mut now.left,
                "right" if sticks => &mut now.right,
                _ if sticks => return problem(format!("`{stick}` is not a stick"), "use `left=x,y` or `right=x,y`"),
                _ => return problem("this game does not use sticks".into(), "add `.sticks` to its source"),
            };
            let place: Vec<i16> = place.split(',').filter_map(|value| value.parse().ok()).collect();
            let edge = -STICK_EDGE..=STICK_EDGE;
            let [x, y] = place[..] else {
                return problem(format!("`{word}` does not place a stick"), "write it as in `left=256,0`");
            };
            if !edge.contains(&x) || !edge.contains(&y) {
                return problem(format!("`{word}` is past the edge"), "use -256 to 256");
            }
            *stick = [x, y];
            continue;
        }
        let (down, button) = match word.split_at_checked(1) {
            Some(("+", button)) => (true, button),
            Some(("-", button)) => (false, button),
            _ => return problem(format!("`{word}` has no + or -"), "write `+a` to press A and `-a` to let go"),
        };
        let Some(bit) = buttons.iter().position(|known| *known == button) else {
            return problem(format!("`{button}` is not a button"), &format!("use one of: {}", buttons.join(", ")));
        };
        if (now.held >> bit & 1 != 0) == down {
            let state = if down { "already held" } else { "not held" };
            return problem(format!("`{button}` is {state} on {name}"), &format!("remove `{word}`"));
        }
        now.held ^= 1 << bit;
    }
    if count == 0 {
        return problem("this line changes nothing".into(), "add a button, as in `60 port1 +right`");
    }
    pads[port] = now;
    Ok(vec![Change { frame, input: Input::Pad(port, now) }])
}

#[cfg(test)]
mod tests {
    use super::*;

    const NOTHING: Sockets = Sockets { sticks: false, keyboard: false };
    const STICKS: Sockets = Sockets { sticks: true, keyboard: false };
    const KEYBOARD: Sockets = Sockets { sticks: false, keyboard: true };

    #[test]
    fn keyboards() {
        let text = "1 type \"a;B\\n\" ; a comment\n5 keys +left_shift -enter\n6 port1 +a";
        let script = Script::parse("a", text, KEYBOARD).unwrap();
        let key =
            |key, action, character: char, modifiers| KeyEvent { key, action, character: character as u16, modifiers };
        let expected = [(4, 'a', 0), (51, ';', 0), (5, 'B', 1), (40, '\n', 0)];
        for (frame, (code, character, shift)) in (1..).zip(expected) {
            let keys = [Action::Press, Action::Release].map(|action| key(code, action, character, shift));
            assert_eq!(script.changes(frame).collect::<Vec<_>>(), [&Input::Keys(keys.into())]);
        }
        // Typing goes on for as many frames as there are characters.
        assert!(Script::parse("a", "1 type \"abc\"\n2 keys +a", KEYBOARD).unwrap_err().contains("frame 3"));
        let expected = vec![key(225, Action::Press, '\0', 0), key(40, Action::Release, '\0', 0)];
        assert_eq!(script.changes(5).collect::<Vec<_>>(), [&Input::Keys(expected)]);
        assert_eq!(script.changes(6).count(), 1);
        for (line, expected) in [
            ("type hello", "`hello` is not text in quotes\n  fix: write it as in `60 type \"hello\\n\"`"),
            ("type \"\"", "`\"\"` is not text in quotes"),
            ("type \"a\" b\"", "is not text in quotes"),
            ("type \"a\\t\"", "is not part of `\\n`"),
            ("keys", "this line changes nothing\n  fix: add a key, as in `60 keys +enter`"),
            ("keys enter", "`enter` has no + or -"),
            ("keys +return", "`return` is not a key"),
            ("mouse", "`mouse` is not a port, `keys` or `type`"),
        ] {
            let error = Script::parse("a", &format!("1 {line}"), KEYBOARD).unwrap_err();
            assert!(error.contains(expected), "{line}: {error}");
        }
        assert!(Script::parse("a", "1 keys +a", NOTHING).unwrap_err().contains("`keys` is not a port"));
    }

    #[test]
    fn scripts() {
        let text = "; walk\n0 port1 +right\n\n5 port1 +a -right ; jump\n5 port4 +select\n9 port1 -a\n";
        let change = |frame, port, held| Change { frame, input: Input::Pad(port, Pad { held, ..Pad::default() }) };
        let changes = vec![change(0, 0, 8), change(5, 0, 16), change(5, 3, 0x800), change(9, 0, 0)];
        assert_eq!(Script::parse("a", text, NOTHING), Ok(Script { changes }));
        assert_eq!(Script::parse("a", "", NOTHING).unwrap().last_frame(), None);
    }

    #[test]
    fn sticks() {
        let script = Script::parse("a", "3 port2 left=-256,9 +l2\n7 port2 right=0,1\n7 port1 +r2", STICKS).unwrap();
        let first = Pad { held: 0x1000, left: [-256, 9], right: [0, 0] };
        assert_eq!(script.changes(3).collect::<Vec<_>>(), [&Input::Pad(1, first)]);
        let second = Input::Pad(1, Pad { right: [0, 1], ..first });
        let third = Input::Pad(0, Pad { held: 0x2000, ..Pad::default() });
        assert_eq!(script.changes(7).collect::<Vec<_>>(), [&second, &third]);
        for (word, expected) in [
            ("up=1,1", "`up` is not a stick"),
            ("left=1", "`left=1` does not place a stick"),
            ("left=1,2,3", "`left=1,2,3` does not place a stick"),
            ("left=257,0", "`left=257,0` is past the edge"),
        ] {
            let error = Script::parse("a", &format!("1 port1 {word}"), STICKS).unwrap_err();
            assert!(error.contains(expected), "{error}");
        }
        for (word, expected) in [("left=1,1", "add `.sticks`"), ("+l2", "`l2` is not a button")] {
            let error = Script::parse("a", &format!("1 port1 {word}"), NOTHING).unwrap_err();
            assert!(error.contains(expected), "{error}");
        }
    }

    #[test]
    fn every_bad_line_is_reported() {
        for (line, expected) in [
            ("x port1 +a", "`x` is not a frame number / start with the frame, as in `60 port1 +right`"),
            ("4 port1 +a", "frame 4 comes after frame 5 / put the lines in frame order"),
            ("6", "`` is not a port / use port1 to port4, as in `60 port1 +right`"),
            ("6 port5 +a", "`port5` is not a port / use port1 to port4, as in `60 port1 +right`"),
            ("6 port1", "this line changes nothing / add a button, as in `60 port1 +right`"),
            ("6 port1 a", "`a` has no + or - / write `+a` to press A and `-a` to let go"),
            ("6 port1 é", "`é` has no + or - / write `+a` to press A and `-a` to let go"),
            ("6 port1 +z", "`z` is not a button / use one of: up, down, left, right, a, b, x, y, l, r, start, select"),
            ("6 port1 +b", "`b` is already held on port1 / remove `+b`"),
            ("6 port1 -a", "`a` is not held on port1 / remove `-a`"),
        ] {
            let errors = Script::parse("i", &format!("5 port1 +b\n{line}\nbad"), NOTHING).unwrap_err();
            let (first, second) = errors.split_once("\ni:3: error: ").expect("two errors");
            assert_eq!(first.replacen("\n  fix: ", " / ", 1), format!("i:2: error: {expected}"));
            assert!(second.starts_with("`bad` is not a frame number"));
        }
    }
}
