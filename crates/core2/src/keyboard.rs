//! The keyboard of Slime Station 1: a line of events, and which keys are down.
//!
//! Tools say what happens at any time. The program sees it from the next input update.

use alloc::collections::VecDeque;

/// The most events that wait for the program.
const MOST_EVENTS: usize = 64;
/// Keys have the numbers of USB keyboards, which are less than this.
const NUMBERS: usize = 256;
/// Bits of `KEY_CODE` above the key's number.
const REPEATED: u16 = 1 << 14;
const RELEASED: u16 = 1 << 15;

/// The keys that have names. A name is that of the key's place on an American keyboard.
#[rustfmt::skip]
pub const KEYS: [(u8, &str); 105] = [
    (4, "a"), (5, "b"), (6, "c"), (7, "d"), (8, "e"), (9, "f"), (10, "g"), (11, "h"), (12, "i"), (13, "j"),
    (14, "k"), (15, "l"), (16, "m"), (17, "n"), (18, "o"), (19, "p"), (20, "q"), (21, "r"), (22, "s"),
    (23, "t"), (24, "u"), (25, "v"), (26, "w"), (27, "x"), (28, "y"), (29, "z"), (30, "1"), (31, "2"),
    (32, "3"), (33, "4"), (34, "5"), (35, "6"), (36, "7"), (37, "8"), (38, "9"), (39, "0"), (40, "enter"),
    (41, "escape"), (42, "backspace"), (43, "tab"), (44, "space"), (45, "minus"), (46, "equals"),
    (47, "left_bracket"), (48, "right_bracket"), (49, "backslash"), (51, "semicolon"), (52, "quote"),
    (53, "grave"), (54, "comma"), (55, "period"), (56, "slash"), (57, "caps_lock"), (58, "f1"), (59, "f2"),
    (60, "f3"), (61, "f4"), (62, "f5"), (63, "f6"), (64, "f7"), (65, "f8"), (66, "f9"), (67, "f10"),
    (68, "f11"), (69, "f12"), (70, "print"), (71, "scroll_lock"), (72, "pause"), (73, "insert"), (74, "home"),
    (75, "page_up"), (76, "delete"), (77, "end"), (78, "page_down"), (79, "right"), (80, "left"),
    (81, "down"), (82, "up"), (83, "num_lock"), (84, "pad_divide"), (85, "pad_multiply"), (86, "pad_minus"),
    (87, "pad_plus"), (88, "pad_enter"), (89, "pad_1"), (90, "pad_2"), (91, "pad_3"), (92, "pad_4"),
    (93, "pad_5"), (94, "pad_6"), (95, "pad_7"), (96, "pad_8"), (97, "pad_9"), (98, "pad_0"),
    (99, "pad_period"), (100, "extra"), (101, "menu"), (224, "left_control"), (225, "left_shift"),
    (226, "left_alt"), (227, "left_command"), (228, "right_control"), (229, "right_shift"),
    (230, "right_alt"), (231, "right_command"),
];

/// Bits of `KEY_MODIFIERS`.
pub const MODIFIERS: [&str; 4] = ["shift", "control", "alt", "command"];

/// What happened to a key.
#[derive(Clone, Copy, PartialEq, Eq, Default, Debug)]
pub enum Action {
    #[default]
    Press,
    /// It has been held for so long that it counts again.
    Repeat,
    Release,
}

/// Something that happened on the keyboard.
#[derive(Clone, Copy, PartialEq, Eq, Default, Debug)]
pub struct KeyEvent {
    /// The key's number on a USB keyboard, or 0 for a character that no key made.
    pub key: u8,
    pub action: Action,
    /// The character that it types, or 0.
    pub character: u16,
    /// A sum of modifier bits.
    pub modifiers: u8,
}

/// The characters of the keys that need no layout.
fn fixed_character(key: u8) -> Option<u16> {
    match key {
        40 | 88 => Some(10), // Enter, and the one on the number pad
        41 => Some(27),      // Escape
        42 => Some(8),       // Backspace
        43 => Some(9),       // Tab
        76 => Some(127),     // Delete
        _ => None,
    }
}

/// What the keys from 30 to 56 type on an American keyboard, without Shift and with it. Those that are
/// not for this have a space.
const PLAIN: &[u8] = b"1234567890     -=[]\\ ;'`,./";
const SHIFTED: &[u8] = b"!@#$%^&*()     _+{}| :\"~<>?";

impl KeyEvent {
    /// The press and the release that type a character on an American keyboard. If it has no such key,
    /// the events have the character alone.
    pub fn typing(character: char) -> [KeyEvent; 2] {
        let find = |row: &[u8]| row.iter().position(|&key| char::from(key) == character).map(|at| 30 + at as u8);
        let (key, shift) = match character {
            'a'..='z' => (character as u8 - b'a' + 4, false),
            'A'..='Z' => (character as u8 - b'A' + 4, true),
            '\n' => (40, false),
            '\t' => (43, false),
            '\u{8}' => (42, false),
            '\u{1B}' => (41, false),
            ' ' => (44, false),
            _ => match (find(PLAIN), find(SHIFTED)) {
                (Some(key), _) => (key, false),
                (_, Some(key)) => (key, true),
                _ => (0, false),
            },
        };
        let character = u16::try_from(u32::from(character)).unwrap_or(0);
        let press = KeyEvent { key, action: Action::Press, character, modifiers: shift.into() };
        [press, KeyEvent { action: Action::Release, ..press }]
    }
}

/// The words of the oldest event, in the order of their registers.
pub(crate) const COUNT: u32 = 0;
pub(crate) const NEXT: u32 = 4;
/// The words after them say which keys are down.
pub(crate) const DOWN: u32 = 8;
pub(crate) const WORDS: u32 = DOWN + NUMBERS as u32 / 16;

#[derive(Clone, Default, Debug)]
pub(crate) struct Keyboard {
    /// What the program has not seen yet.
    coming: VecDeque<KeyEvent>,
    events: VecDeque<KeyEvent>,
    down: [u16; NUMBERS / 16],
}

impl Keyboard {
    pub fn add(&mut self, event: KeyEvent) {
        let modifiers = event.modifiers & ((1 << MODIFIERS.len()) - 1);
        let character = match event.action {
            Action::Release => 0,
            _ => fixed_character(event.key).unwrap_or(event.character),
        };
        self.coming.push_back(KeyEvent { modifiers, character, ..event });
    }

    /// The input update. Returns whether anything has happened.
    pub fn update(&mut self) -> bool {
        let any = !self.coming.is_empty();
        for event in self.coming.drain(..) {
            let (word, bit) = (usize::from(event.key / 16), 1 << (event.key % 16));
            match event.action {
                _ if event.key == 0 => {}
                Action::Release => self.down[word] &= !bit,
                _ => self.down[word] |= bit,
            }
            if self.events.len() < MOST_EVENTS {
                self.events.push_back(event);
            }
        }
        any
    }

    /// A word of the registers. The one that is only for writing gives 0.
    pub fn load(&self, word: u32) -> u16 {
        if word >= DOWN {
            return self.down[(word - DOWN) as usize];
        }
        let Some(event) = self.events.front() else { return 0 };
        match word {
            COUNT => self.events.len() as u16,
            1 => {
                let action = match event.action {
                    Action::Press => 0,
                    Action::Repeat => REPEATED,
                    Action::Release => RELEASED,
                };
                u16::from(event.key) | action
            }
            2 => event.character,
            3 => event.modifiers.into(),
            _ => 0,
        }
    }

    /// Go on to the next event.
    pub fn next(&mut self) {
        self.events.pop_front();
    }
}
