//! The controller ports.
//!
//! Tools say what is held at any time. The game sees it from the next input update.

use crate::machine::Machine;
use crate::model::Model;

pub const PORTS: usize = 4;
/// The registers of port 1. The other ports follow.
pub(crate) const PORT1: u32 = 0xFF_0200;
/// Bytes from the registers of one port to those of the next.
const PORT_STRIDE: u32 = 0x20;
/// Words of registers that each port has.
pub(crate) const PORT_WORDS: usize = 8;
/// `TYPE` of a pad.
const PAD: u16 = 1;

/// The bits of `HELD`, `PRESSED` and `RELEASED`, lowest first.
pub const PAD_BUTTONS: [&str; 14] =
    ["up", "down", "left", "right", "a", "b", "x", "y", "l", "r", "start", "select", "l2", "r2"];
const PAD_MASK: u16 = (1 << PAD_BUTTONS.len()) - 1;
/// L2 and R2, which only games that use the sticks have.
const EXTRA_BUTTONS: u16 = 3 << 12;
/// What a stick gives at its edge.
pub const STICK_EDGE: i16 = 256;

/// What someone is doing with a pad.
#[derive(Clone, Copy, PartialEq, Eq, Default, Debug)]
pub struct Pad {
    /// A sum of button bits.
    pub held: u16,
    /// Right and down, from -256 to 256.
    pub left: [i16; 2],
    pub right: [i16; 2],
}

#[derive(Clone, Copy, Default, Debug)]
pub(crate) struct Port {
    /// The pad now, or `None` if nothing is plugged in.
    next: Option<Pad>,
    /// What the game sees.
    pub registers: [u16; PORT_WORDS],
}

impl Port {
    fn update(&mut self) {
        let before = self.registers[1];
        let Pad { held, left, right } = self.next.unwrap_or_default();
        let kind = if self.next.is_some() { PAD } else { 0 };
        let [left_x, left_y, right_x, right_y] = [left[0], left[1], right[0], right[1]].map(|value| value as u16);
        self.registers = [kind, held, held & !before, before & !held, left_x, left_y, right_x, right_y];
    }
}

/// The port that a register belongs to, and which of its words it is.
fn port_word(address: u32) -> Option<(usize, usize)> {
    let offset = address.checked_sub(PORT1)?;
    let (port, word) = ((offset / PORT_STRIDE) as usize, (offset % PORT_STRIDE / 2) as usize);
    (port < PORTS && word < PORT_WORDS).then_some((port, word))
}

pub(crate) fn has_register(address: u32) -> bool {
    port_word(address).is_some()
}

impl<M: Model> Machine<M> {
    /// Plug a pad into a port (0-3), or with `None`, unplug it. Bits that are not buttons are
    /// ignored, and sticks go no further than their edges. If the cartridge does not use the
    /// sticks, it sees neither them nor L2 and R2.
    ///
    /// # Panics
    /// If there is no such port.
    pub fn set_pad(&mut self, port: usize, pad: Option<Pad>) {
        let limit = |stick: [i16; 2]| stick.map(|value| value.clamp(-STICK_EDGE, STICK_EDGE));
        let sticks = self.cart.sticks;
        self.ports[port].next = pad.map(|pad| {
            let held = pad.held & PAD_MASK;
            if sticks {
                Pad { held, left: limit(pad.left), right: limit(pad.right) }
            } else {
                Pad { held: held & !EXTRA_BUTTONS, ..Pad::default() }
            }
        });
    }

    /// The input update at the start of vertical blank.
    pub(crate) fn update_input(&mut self) {
        self.ports.iter_mut().for_each(Port::update);
    }

    pub(crate) fn load_port(&self, address: u32) -> u16 {
        port_word(address).map_or(0, |(port, word)| self.ports[port].registers[word])
    }
}
