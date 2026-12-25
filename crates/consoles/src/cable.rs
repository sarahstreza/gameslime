//! A network of machines that one program runs, for tests and for `slime run`.
//!
//! It takes what each machine sent in a frame, and gives it to the others some frames later. That is
//! always the same number, so the same input gives the same results.

use slime_core2::network::{MACHINES, Members, Message, Network, TO_ALL};
use std::collections::VecDeque;

pub struct Cable {
    delay: usize,
    /// What arrives after each of the next frames: the number of a machine, and a message for it.
    ahead: VecDeque<Vec<(usize, Message)>>,
}

impl Cable {
    /// A cable on which messages are under way for so many frames, at least 1. They arrive with the input
    /// of the one after.
    pub fn new(delay: usize) -> Cable {
        assert!(delay > 0, "a message takes time");
        Cable { delay, ahead: VecDeque::from(vec![Vec::new(); delay]) }
    }

    /// Pass messages on between the adapters of the machines. Call it after every machine has run a frame.
    /// Their numbers are their places here. `None` is a machine that is not on the network now.
    ///
    /// # Panics
    /// If there are more than 4.
    pub fn pass(&mut self, adapters: &mut [Option<&mut Network>]) {
        assert!(adapters.len() <= MACHINES.into(), "only {MACHINES} machines can be on a network");
        let present = adapters.iter().enumerate().map(|(number, adapter)| u16::from(adapter.is_some()) << number).sum();
        let mut sent = Vec::new();
        for (number, adapter) in adapters.iter_mut().enumerate() {
            let Some(network) = adapter else { continue };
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
                if let Some(Some(network)) = adapters.get_mut(to) {
                    network.add(message);
                }
            }
        }
    }
}
