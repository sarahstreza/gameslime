//! The controller ports.
//!
//! Tools say what is held at any time. The game sees it from the next input update.

use crate::machine::Machine;

pub const PORTS: usize = 4;
/// `TYPE` of a standard pad.
const PAD: u8 = 1;

/// The bits of `HELD`, `PRESSED` and `RELEASED` on a standard pad, lowest first.
pub const PAD_BUTTONS: [&str; 12] = ["up", "down", "left", "right", "a", "b", "x", "y", "l", "r", "start", "select"];
const PAD_MASK: u16 = (1 << PAD_BUTTONS.len()) - 1;

#[derive(Clone, Copy, Default, Debug)]
pub(crate) struct Port {
    /// Buttons held on the pad now, or `None` if nothing is plugged in.
    next: Option<u16>,
    /// What the game sees: the first 15 bytes of the port's registers.
    pub registers: [u8; 15],
}

impl Port {
    fn update(&mut self) {
        let before = u16::from_le_bytes([self.registers[2], self.registers[3]]);
        let held = self.next.unwrap_or(0);
        self.registers = [0; 15];
        if self.next.is_some() {
            self.registers[..2].copy_from_slice(&[PAD, 1]);
        }
        for (at, buttons) in [(2, held), (4, held & !before), (6, before & !held)] {
            self.registers[at..at + 2].copy_from_slice(&buttons.to_le_bytes());
        }
    }
}

impl Machine {
    /// Plug a standard pad with these buttons held into a port (0-3), or with `None`,
    /// unplug it. Bits that are not buttons are ignored.
    ///
    /// # Panics
    /// If there is no such port.
    pub fn set_pad(&mut self, port: usize, held: Option<u16>) {
        self.ports[port].next = held.map(|held| held & PAD_MASK);
    }

    /// The input update at the start of vertical blank.
    pub(crate) fn update_input(&mut self) {
        self.ports.iter_mut().for_each(Port::update);
    }
}
