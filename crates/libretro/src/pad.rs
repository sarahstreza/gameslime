//! From libretro's pad to the console's.
//!
//! In netplay, every player's computer works this out from the same numbers, and all have to get the
//! same result. So this uses integers only, as the consoles do.

use slime_consoles::{Pad, STICK_EDGE};

/// A button: the console's bit, libretro's number, and its name.
pub struct Button {
    pub bit: u16,
    pub id: u16,
    pub name: &'static std::ffi::CStr,
}

const fn button(bit: u16, id: u16, name: &'static std::ffi::CStr) -> Button {
    Button { bit, id, name }
}

/// In the console's order. Both pads have the layout and the names of a SNES pad.
pub const BUTTONS: [Button; 14] = [
    button(0, 4, c"Up"),
    button(1, 5, c"Down"),
    button(2, 6, c"Left"),
    button(3, 7, c"Right"),
    button(4, 8, c"A"),
    button(5, 0, c"B"),
    button(6, 9, c"X"),
    button(7, 1, c"Y"),
    button(8, 10, c"L"),
    button(9, 11, c"R"),
    button(10, 3, c"Start"),
    button(11, 2, c"Select"),
    button(12, 12, c"L2"),
    button(13, 13, c"R2"),
];
/// How many of them there are on a pad without sticks.
pub const PLAIN_BUTTONS: usize = 12;

/// Where libretro has a stick's edge.
const EDGE: i64 = 0x7FFF;
/// A stick this near its center is at rest, since few come back to it exactly. As on the web page.
const REST: i64 = EDGE * 15 / 100;
/// How far a stick must go to count as an arm of the cross.
const ARM: i16 = 0x4000;

/// What the console sees. `held` has a bit for each of libretro's buttons. For a game that does not
/// use sticks, the left one is the cross.
pub fn pad(held: u16, left: [i16; 2], right: [i16; 2], sticks: bool) -> Pad {
    let mut buttons = BUTTONS.iter().filter(|button| held >> button.id & 1 != 0).map(|button| 1 << button.bit).sum();
    if sticks {
        return Pad { held: buttons, left: stick(left), right: stick(right) };
    }
    let [x, y] = left;
    for (bit, pushed) in (0..).zip([y < -ARM, y > ARM, x < -ARM, x > ARM]) {
        buttons |= u16::from(pushed) << bit;
    }
    Pad { held: buttons, ..Pad::default() }
}

/// Where a stick is: still at rest near its center, and at its edge no further than that.
fn stick(place: [i16; 2]) -> [i16; 2] {
    let [x, y] = place.map(i64::from);
    let pushed = (x * x + y * y).isqrt();
    if pushed <= REST {
        return [0, 0];
    }
    let far = ((pushed - REST) * EDGE / (EDGE - REST)).min(EDGE);
    [x, y].map(|value| (value * far * i64::from(STICK_EDGE) / (pushed * EDGE)) as i16)
}

#[cfg(test)]
mod tests {
    use super::*;
    use slime_consoles::PAD_BUTTONS;

    #[test]
    fn buttons_have_the_consoles_names_and_order() {
        for (at, (button, name)) in BUTTONS.iter().zip(PAD_BUTTONS).enumerate() {
            assert_eq!(usize::from(button.bit), at);
            assert_eq!(button.name.to_str().unwrap().to_lowercase(), name);
            assert_eq!(pad(1 << button.id, [0; 2], [0; 2], true).held, 1 << at);
        }
        // L3 and R3 are not on this pad.
        assert_eq!(pad(0xC000, [0; 2], [0; 2], true), Pad::default());
        assert_eq!(pad(0x3FFF, [0; 2], [0; 2], true).held, 0x3FFF);
    }

    #[test]
    fn sticks_rest_and_reach_their_edges() {
        for (place, expected) in [
            ([0, 0], [0, 0]),
            ([4900, 0], [0, 0]),
            ([3000, -3000], [0, 0]),
            ([0x7FFF, 0], [256, 0]),
            ([0, i16::MIN], [0, -256]),
            // 0x4000 is half of the way, or 35/85 of what is left after the rest.
            ([0, 0x4000], [0, 105]),
            // A corner is further out than the edge.
            ([0x7FFF, 0x7FFF], [181, 181]),
            ([i16::MIN, i16::MIN], [-181, -181]),
        ] {
            assert_eq!(pad(0, place, [0; 2], true), Pad { left: expected, ..Pad::default() }, "{place:?}");
            assert_eq!(pad(0, [0; 2], place, true).right, expected, "{place:?}");
        }
    }

    #[test]
    fn the_left_stick_is_the_cross_for_other_games() {
        assert_eq!(pad(0, [-0x7000, 0x5000], [0x7FFF, 0], false), Pad { held: 0b0110, ..Pad::default() });
        assert_eq!(pad(1 << 4, [0x7000, 0x3000], [0; 2], false).held, 0b1001);
    }
}
