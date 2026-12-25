//! The network adapter of Slime Station 1: messages from and to other machines.
//!
//! To the machine, what arrives is input, like a pad: the host adds it at any time, and it is there from
//! the next input update. How messages get from one machine to another is the host's business.

use alloc::collections::VecDeque;
use alloc::vec::Vec;

/// The most machines on one network.
pub const MACHINES: u16 = 4;
/// The most bytes in a message.
pub const MESSAGE: usize = 256;
/// Whom a message is for, if it is for all the others.
pub const TO_ALL: u32 = 0xFFFF;
/// How many messages the adapter itself holds until the program takes them. The others wait outside.
pub const HELD: usize = 64;

#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Message {
    /// The number of the machine that sent it, or the one that it is for. [`TO_ALL`] is all others.
    pub machine: u16,
    /// 1 to [`MESSAGE`] bytes.
    pub bytes: Vec<u8>,
}

/// Which machine this is on its network, and which ones are there.
#[derive(Clone, Copy, PartialEq, Eq, Default, Debug)]
pub struct Members {
    pub number: u16,
    /// A bit for each machine, this one too. 0 if there is no network.
    pub present: u16,
}

#[derive(Clone, Default, Debug)]
pub struct Network {
    /// What the program sees.
    pub(crate) members: Members,
    /// What it sees from the next input update.
    next: Members,
    /// What has arrived, with the messages that the program cannot see yet at the end.
    arrived: VecDeque<Message>,
    /// How many of these it can see.
    held: usize,
    /// What the host has to pass on.
    sent: VecDeque<Message>,
}

impl Network {
    /// Say which machine this is, and which ones are there.
    ///
    /// # Panics
    /// If a number is too large, or this machine is not among those of its own network.
    pub fn join(&mut self, members: Members) {
        let Members { number, present } = members;
        assert!(number < MACHINES && present < 1 << MACHINES, "there is no such machine");
        assert!(present == 0 || present & 1 << number != 0, "a machine is on its own network");
        self.next = members;
    }

    /// Give it a message from another machine.
    ///
    /// # Panics
    /// If the message is empty or too long, or no machine has that number.
    pub fn add(&mut self, message: Message) {
        assert!(message.machine < MACHINES, "there is no such machine");
        assert!((1..=MESSAGE).contains(&message.bytes.len()), "a message has 1 to {MESSAGE} bytes");
        self.arrived.push_back(message);
    }

    /// Take a message to pass on. The first one sent comes first.
    pub fn take_sent(&mut self) -> Option<Message> {
        self.sent.pop_front()
    }

    /// How many messages the program has not taken yet. If there are ever more, it does not listen, and
    /// the host can leave it out of the network.
    pub fn waiting(&self) -> usize {
        self.arrived.len()
    }

    /// The first message that the program has not taken.
    pub(crate) fn first(&self) -> Option<&Message> {
        self.arrived.front().filter(|_| self.held > 0)
    }

    pub(crate) fn take(&mut self) -> Option<Message> {
        self.held = self.held.checked_sub(1)?;
        self.arrived.pop_front()
    }

    pub(crate) fn send(&mut self, message: Message) {
        self.sent.push_back(message);
    }

    /// Show the program what is new. Returns whether anything is.
    pub(crate) fn update(&mut self) -> bool {
        let held = self.arrived.len().min(HELD);
        let is_new = held > self.held || self.members != self.next;
        (self.held, self.members) = (held, self.next);
        is_new
    }

    /// Forget all messages, as when the machine is switched off. The cable stays.
    pub(crate) fn switch_off(&mut self) {
        *self = Network { next: self.next, ..Network::default() };
    }
}
