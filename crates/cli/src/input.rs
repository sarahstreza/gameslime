//! Scripted input for both consoles: lines such as `60 port1 +right`.

use slime_core::input::PORTS;
use slime_core2::input::{PAD_BUTTONS, Pad, STICK_EDGE};

/// The buttons of a pad without sticks, which come first in `PAD_BUTTONS`.
const BUTTONS: usize = slime_core::input::PAD_BUTTONS.len();

/// What happens in a port from one frame on.
#[derive(PartialEq, Eq, Debug)]
struct Change {
    frame: u64,
    port: usize,
    pad: Pad,
}

#[derive(PartialEq, Eq, Debug)]
pub struct Script {
    /// In frame order.
    changes: Vec<Change>,
}

impl Script {
    /// Read a script. The error lists every bad line. `sticks` is whether the pads have sticks,
    /// L2 and R2.
    pub fn parse(name: &str, text: &str, sticks: bool) -> Result<Script, String> {
        let (mut changes, mut errors) = (Vec::new(), Vec::new());
        let mut pads = [Pad::default(); PORTS];
        let mut last = 0;
        for (number, line) in (1..).zip(text.lines()) {
            let line = line.split(';').next().unwrap_or("").trim();
            if line.is_empty() {
                continue;
            }
            match read_line(line, last, sticks, &mut pads) {
                Ok(change) => {
                    last = change.frame;
                    changes.push(change);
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

    /// The ports that change in a frame, and their pads.
    pub fn changes(&self, frame: u64) -> impl Iterator<Item = (usize, Pad)> {
        self.changes.iter().filter(move |change| change.frame == frame).map(|change| (change.port, change.pad))
    }
}

fn read_line(line: &str, last: u64, sticks: bool, pads: &mut [Pad; PORTS]) -> Result<Change, (String, String)> {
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
    let Some(port) = (0..PORTS).find(|port| name == format!("port{}", port + 1)) else {
        return problem(format!("`{name}` is not a port"), "use port1 to port4, as in `60 port1 +right`");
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
    Ok(Change { frame, port, pad: now })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn scripts() {
        let text = "; walk\n0 port1 +right\n\n5 port1 +a -right ; jump\n5 port4 +select\n9 port1 -a\n";
        let change = |frame, port, held| Change { frame, port, pad: Pad { held, ..Pad::default() } };
        let changes = vec![change(0, 0, 8), change(5, 0, 16), change(5, 3, 0x800), change(9, 0, 0)];
        assert_eq!(Script::parse("a", text, false), Ok(Script { changes }));
        assert_eq!(Script::parse("a", "", false).unwrap().last_frame(), None);
    }

    #[test]
    fn sticks() {
        let script = Script::parse("a", "3 port2 left=-256,9 +l2\n7 port2 right=0,1\n7 port1 +r2", true).unwrap();
        let first = Pad { held: 0x1000, left: [-256, 9], right: [0, 0] };
        assert_eq!(script.changes(3).collect::<Vec<_>>(), [(1, first)]);
        let second = (1, Pad { right: [0, 1], ..first });
        assert_eq!(script.changes(7).collect::<Vec<_>>(), [second, (0, Pad { held: 0x2000, ..Pad::default() })]);
        for (word, expected) in [
            ("up=1,1", "`up` is not a stick"),
            ("left=1", "`left=1` does not place a stick"),
            ("left=1,2,3", "`left=1,2,3` does not place a stick"),
            ("left=257,0", "`left=257,0` is past the edge"),
        ] {
            let error = Script::parse("a", &format!("1 port1 {word}"), true).unwrap_err();
            assert!(error.contains(expected), "{error}");
        }
        for (word, expected) in [("left=1,1", "add `.sticks`"), ("+l2", "`l2` is not a button")] {
            let error = Script::parse("a", &format!("1 port1 {word}"), false).unwrap_err();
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
            let errors = Script::parse("i", &format!("5 port1 +b\n{line}\nbad"), false).unwrap_err();
            let (first, second) = errors.split_once("\ni:3: error: ").expect("two errors");
            assert_eq!(first.replacen("\n  fix: ", " / ", 1), format!("i:2: error: {expected}"));
            assert!(second.starts_with("`bad` is not a frame number"));
        }
    }
}
