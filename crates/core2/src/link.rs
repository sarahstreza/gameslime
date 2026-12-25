//! The link port of Game Slime 2: messages between the consoles that people play one game on.
//!
//! They are those of any [`Network`], so a game that runs in Slime Station 1 can use its adapter. Only
//! games that say so in their header have the port, and the others stop if they use it.

use crate::machine::Machine;
use crate::model::{Model, Two};
use crate::network::{MACHINES, MESSAGE, Members, Message, Network, TO_ALL};
use crate::stop::Stop;
use alloc::vec::Vec;
use core::fmt;
use slime_state::{Reader, StateError, Writer, check};

const REGISTERS: u32 = 0xFF_0700;
const ADDRESS: u32 = REGISTERS;
const ADDRESS_HIGH: u32 = REGISTERS + 2;
const TO: u32 = REGISTERS + 4;
const SEND: u32 = REGISTERS + 6;
const RECEIVE: u32 = REGISTERS + 8;
const NUMBER: u32 = REGISTERS + 10;
const PRESENT: u32 = REGISTERS + 12;
const WAITING: u32 = REGISTERS + 14;
const FROM: u32 = REGISTERS + 16;
const END: u32 = FROM + 2;

/// Cycles that the CPU halts for a message, besides 1 for every 2 bytes.
const COST: u64 = 10;

#[derive(Clone, Default, Debug)]
pub struct Link {
    /// Where messages are read from and written to.
    address: u32,
    /// Whom the next one is for.
    to: u16,
    pub(crate) network: Network,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum LinkError {
    /// The game's header does not say that it uses the port.
    NotDeclared,
    MessageSize(u16),
    NoMessage,
    /// A message does not fit in work RAM where it is to go, or is not all in ROM or work RAM.
    Memory {
        address: u32,
        size: u16,
        receives: bool,
    },
}

impl fmt::Display for LinkError {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match *self {
            LinkError::NotDeclared => write!(f, "this game does not say that it does; add `.link` to its source"),
            LinkError::MessageSize(size) => {
                write!(f, "a message has 1 to {MESSAGE} bytes, but {size} was written to LINK_SEND")
            }
            LinkError::NoMessage => write!(f, "no message has arrived; wait until LINK_WAITING is not 0"),
            LinkError::Memory { address, size, receives: true } => {
                write!(f, "a message of {size} bytes does not fit in work RAM at ${address:06X}, its LINK_ADDRESS")
            }
            LinkError::Memory { address, size, receives: false } => {
                write!(f, "the {size} bytes from ${address:06X}, its LINK_ADDRESS, are not all in ROM or work RAM")
            }
        }
    }
}

impl Link {
    pub(crate) fn load(&self, address: u32) -> u16 {
        let first = self.network.first();
        match address {
            ADDRESS => self.address as u16,
            ADDRESS_HIGH => (self.address >> 16) as u16,
            TO => self.to,
            NUMBER => self.network.members.number,
            PRESENT => self.network.members.present,
            WAITING => first.map_or(0, |message| message.bytes.len() as u16),
            _ => first.map_or(0, |message| message.machine),
        }
    }

    /// Go on from another time.
    pub(crate) fn go_back(&mut self, then: Link) {
        (self.address, self.to) = (then.address, then.to);
        self.network.go_back(then.network);
    }

    pub(crate) fn write(&self, to: &mut Writer) {
        let Link { address, to: whom, network } = self;
        to.value(address);
        to.value(whom);
        network.write(to);
    }

    pub(crate) fn read(from: &mut Reader) -> Result<Link, StateError> {
        let (address, to) = (from.value()?, from.value()?);
        check(is_someone(to), "the link port")?;
        Ok(Link { address, to, network: Network::read(from)? })
    }
}

fn is_someone(to: u16) -> bool {
    to < MACHINES || u32::from(to) == TO_ALL
}

impl Machine<Two> {
    /// Where messages for other consoles come and go. `None` if the game does not use the link port.
    pub fn link(&mut self) -> Option<&mut Network> {
        self.cart.link.then_some(&mut self.devices.network)
    }

    fn check_link(&self) -> Result<(), Stop> {
        if self.cart.link { Ok(()) } else { Err(Stop::Link(LinkError::NotDeclared)) }
    }

    pub(crate) fn check_link_load(&self, address: u32) -> Option<Result<(), Stop>> {
        let is_write_only = matches!(address, SEND | RECEIVE);
        (REGISTERS..END).contains(&address).then(|| {
            self.check_link()?;
            if is_write_only { Err(Stop::WriteOnly(address)) } else { Ok(()) }
        })
    }

    pub(crate) fn check_link_store(&self, address: u32, value: u16) -> Option<Result<(), Stop>> {
        if !(REGISTERS..END).contains(&address) {
            return None;
        }
        Some(self.check_link().and_then(|()| match address {
            ADDRESS | ADDRESS_HIGH => Err(Stop::HalfOf("LINK_ADDRESS")),
            TO if is_someone(value) => Ok(()),
            RECEIVE if value == 1 => self.check_receive().map_err(Stop::Link),
            TO | RECEIVE => Err(Stop::BadValue { address, value }),
            SEND => self.check_send(value).map_err(Stop::Link),
            _ => Err(Stop::ReadOnly(address)),
        }))
    }

    fn check_send(&self, size: u16) -> Result<(), LinkError> {
        if !(1..=MESSAGE as u16).contains(&size) {
            return Err(LinkError::MessageSize(size));
        }
        let address = self.devices.address;
        let space = self.program_memory(address).map_or(0, <[u8]>::len);
        if space < size.into() { Err(LinkError::Memory { address, size, receives: false }) } else { Ok(()) }
    }

    fn check_receive(&self) -> Result<(), LinkError> {
        let size = self.devices.network.first().ok_or(LinkError::NoMessage)?.bytes.len();
        let address = self.devices.address;
        let space = if Two::RAM.contains(&address) { self.bytes(address).map_or(0, <[u8]>::len) } else { 0 };
        if space < size { Err(LinkError::Memory { address, size: size as u16, receives: true }) } else { Ok(()) }
    }

    /// Write to a register after `check_link_store` has allowed it.
    pub(crate) fn store_link(&mut self, address: u32, value: u16) {
        let at = self.devices.address;
        let size = match address {
            TO => {
                self.devices.to = value;
                return;
            }
            SEND => {
                let bytes: Vec<u8> = self.program_memory(at).unwrap_or_default()[..value.into()].to_vec();
                let message = Message { machine: self.devices.to, bytes };
                self.devices.network.send(message);
                value
            }
            _ => {
                let Some(message) = self.devices.network.take() else { return };
                if let Some(memory) = self.bytes_mut(at) {
                    memory[..message.bytes.len()].copy_from_slice(&message.bytes);
                }
                message.bytes.len() as u16
            }
        };
        self.halt += COST + u64::from(size.div_ceil(2));
    }

    pub(crate) fn store_link_address(&mut self, address: u32, value: u32) -> Option<Result<(), Stop>> {
        (address == ADDRESS).then(|| {
            self.check_link()?;
            self.devices.address = value;
            Ok(())
        })
    }
}

impl Network {
    /// What the program sees of it. The rest is on its way, which is the host's.
    fn write(&self, to: &mut Writer) {
        let Members { number, present } = self.members;
        to.value(&[number, present, self.held() as u16]);
        // Room for the most there can be, so that all states have the same size.
        let mut messages = self.shown();
        for _ in 0..crate::network::HELD {
            let message = messages.next();
            to.value(&message.map_or([0, 0], |message| [message.machine, message.bytes.len() as u16]));
            to.space(MESSAGE, |space| {
                let bytes = message.map_or(&[][..], |message| &message.bytes);
                space[..bytes.len()].copy_from_slice(bytes);
                space[bytes.len()..].fill(0);
            });
        }
    }

    fn read(from: &mut Reader) -> Result<Network, StateError> {
        let [number, present, held]: [u16; 3] = from.value()?;
        let members = Members { number, present };
        check(members.are_possible() && usize::from(held) <= crate::network::HELD, "the link port")?;
        let mut shown = Vec::new();
        for at in 0..crate::network::HELD {
            let [machine, size]: [u16; 2] = from.value()?;
            let bytes = from.bytes(MESSAGE)?;
            if at < held.into() {
                check(machine < MACHINES && (1..=MESSAGE).contains(&size.into()), "a message")?;
                shown.push(Message { machine, bytes: bytes[..size.into()].to_vec() });
            }
        }
        Ok(Network::with(members, shown))
    }
}
