//! A network of consoles that one program runs, for tests and for `slime run`.
//!
//! It takes what each console sent in a frame, and gives it to the others some frames later. That is
//! always the same number, so the same input gives the same results.

use crate::Console;
use slime_core2::network::{MACHINES, Members, Message, TO_ALL};
use std::collections::VecDeque;

pub struct Cable {
    delay: usize,
    /// What arrives after each of the next frames: the number of a console, and a message for it.
    ahead: VecDeque<Vec<(usize, Message)>>,
}

impl Cable {
    /// A cable on which messages are under way for so many frames, at least 1. They arrive with the input
    /// of the one after.
    pub fn new(delay: usize) -> Cable {
        assert!(delay > 0, "a message takes time");
        Cable { delay, ahead: VecDeque::from(vec![Vec::new(); delay]) }
    }

    /// Pass messages on. Call it after every console has run a frame. Their numbers are their places here.
    /// One without a network adapter is not on the network.
    ///
    /// # Panics
    /// If there are more than 4 consoles.
    pub fn pass(&mut self, consoles: &mut [Console]) {
        assert!(consoles.len() <= MACHINES.into(), "only {MACHINES} machines can be on a network");
        let present = (consoles.iter_mut().enumerate())
            .filter_map(|(number, console)| console.network().map(|_| 1 << number))
            .sum();
        let mut sent = Vec::new();
        for (number, console) in consoles.iter_mut().enumerate() {
            let Some(network) = console.network() else { continue };
            network.join(Members { number: number as u16, present });
            while let Some(Message { machine: to, bytes }) = network.take_sent() {
                let is_for = |other: &u16| *other != number as u16 && (u32::from(to) == TO_ALL || *other == to);
                for other in (0..MACHINES).filter(is_for) {
                    sent.push((other.into(), Message { machine: number as u16, bytes: bytes.clone() }));
                }
            }
        }
        self.ahead.push_back(sent);
        while self.ahead.len() > self.delay {
            for (to, message) in self.ahead.pop_front().unwrap_or_default() {
                if let Some(network) = consoles.get_mut(to).and_then(Console::network) {
                    network.add(message);
                }
            }
        }
    }
}
