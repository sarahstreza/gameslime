//! Scripted input: lines such as `60 port1 +right`.

use slime_core::Machine;
use slime_core::input::{PAD_BUTTONS, PORTS};

/// What a port holds from one frame on.
#[derive(PartialEq, Eq, Debug)]
struct Change {
    frame: u64,
    port: usize,
    held: u16,
}

#[derive(PartialEq, Eq, Debug)]
pub struct Script {
    /// In frame order.
    changes: Vec<Change>,
}

impl Script {
    /// Read a script. The error lists every bad line.
    pub fn parse(name: &str, text: &str) -> Result<Script, String> {
        let (mut changes, mut errors) = (Vec::new(), Vec::new());
        let mut held = [0; PORTS];
        let mut last = 0;
        for (number, line) in (1..).zip(text.lines()) {
            let line = line.split(';').next().unwrap_or("").trim();
            if line.is_empty() {
                continue;
            }
            match read_line(line, last, &mut held) {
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

    /// Set the pads for a frame that is about to start.
    pub fn apply(&self, frame: u64, machine: &mut Machine) {
        for change in self.changes.iter().filter(|change| change.frame == frame) {
            machine.set_pad(change.port, Some(change.held));
        }
    }
}

fn read_line(line: &str, last: u64, held: &mut [u16; PORTS]) -> Result<Change, (String, String)> {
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
    let mut now = held[port];
    let mut count = 0;
    for word in words {
        let (down, button) = match word.split_at_checked(1) {
            Some(("+", button)) => (true, button),
            Some(("-", button)) => (false, button),
            _ => return problem(format!("`{word}` has no + or -"), "write `+a` to press A and `-a` to let go"),
        };
        let Some(bit) = PAD_BUTTONS.iter().position(|known| *known == button) else {
            return problem(format!("`{button}` is not a button"), &format!("use one of: {}", PAD_BUTTONS.join(", ")));
        };
        if (now >> bit & 1 != 0) == down {
            let state = if down { "already held" } else { "not held" };
            return problem(format!("`{button}` is {state} on {name}"), &format!("remove `{word}`"));
        }
        now ^= 1 << bit;
        count += 1;
    }
    if count == 0 {
        return problem("this line changes nothing".into(), "add a button, as in `60 port1 +right`");
    }
    held[port] = now;
    Ok(Change { frame, port, held: now })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn scripts() {
        let text = "; walk\n0 port1 +right\n\n5 port1 +a -right ; jump\n5 port4 +select\n9 port1 -a\n";
        let change = |frame, port, held| Change { frame, port, held };
        let changes = vec![change(0, 0, 8), change(5, 0, 16), change(5, 3, 0x800), change(9, 0, 0)];
        assert_eq!(Script::parse("a", text), Ok(Script { changes }));
        assert_eq!(Script::parse("a", "").unwrap().last_frame(), None);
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
            let errors = Script::parse("i", &format!("5 port1 +b\n{line}\nbad")).unwrap_err();
            let (first, second) = errors.split_once("\ni:3: error: ").expect("two errors");
            assert_eq!(first.replacen("\n  fix: ", " / ", 1), format!("i:2: error: {expected}"));
            assert!(second.starts_with("`bad` is not a frame number"));
        }
    }
}
