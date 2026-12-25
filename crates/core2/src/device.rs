//! What can be plugged into the ports of Slime Station 1: disks, cartridges and a network adapter.
//!
//! A device moves blocks of [`BLOCK`] bytes to or from the machine's memory while the CPU goes on. How
//! many it has and how fast it is belong to the device, so that other ones can take its place. A network
//! adapter has no blocks, but moves [messages](crate::network) in the same way.

use crate::machine::Machine;
use crate::model::Model;
use crate::network::{MACHINES, MESSAGE, Message, Network, TO_ALL};
use crate::station::Station;
use crate::stop::Stop;
use alloc::vec;
use alloc::vec::Vec;
use core::fmt;

/// Bytes in a block.
pub const BLOCK: usize = 512;
/// How many devices there can be.
pub const PORTS: usize = 4;
/// What changes on a disk is known by pieces of this many bytes.
pub const PIECE: usize = 0x1_0000;

/// The registers of the first port. Those of the others follow.
const REGISTERS: u32 = 0xFF_0900;
const REGISTERS_SIZE: u32 = 64;
const END: u32 = REGISTERS + REGISTERS_SIZE * PORTS as u32;
const TYPE: u32 = 0;
const BUSY: u32 = 2;
const BLOCKS: u32 = 4;
const DELAY: u32 = 8;
const RATE: u32 = 10;
const FIRST: u32 = 12;
const ADDRESS: u32 = 16;
const COUNT: u32 = 20;
const COMMAND: u32 = 22;
const NUMBER: u32 = 24;
const PRESENT: u32 = 26;
const WAITING: u32 = 28;
const NAME: u32 = 32;
const NAME_SIZE: usize = 32;

const READ: u16 = 1;
const WRITE: u16 = 2;
const SEND: u16 = 3;
const RECEIVE: u16 = 4;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Type {
    /// It reads and writes.
    Disk = 1,
    /// It only reads.
    Cartridge = 2,
    /// It sends and receives messages.
    Network = 3,
}

/// How fast a device is.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Speed {
    /// Lines before the first byte of each command.
    pub delay: u16,
    /// Bytes moved on each line after that, at least 1.
    pub rate: u16,
}

#[derive(Clone, Debug)]
pub struct Device {
    kind: Type,
    speed: Speed,
    name: [u8; NAME_SIZE],
    data: Vec<u8>,
    /// How many bytes it was given, before the 0 that fill the last block.
    given: usize,
    /// Which pieces the machine has written to.
    changed: Vec<bool>,
    /// Only for a network adapter.
    network: Option<Network>,
}

impl Device {
    /// The hard drive of the first model: 10 ms, then 4 MB per second.
    pub const DISK: Speed = Speed { delay: 384, rate: 105 };
    /// The cartridge reader of the first model.
    pub const READER: Speed = Speed { delay: 1, rate: 512 };
    /// The network adapter of the first model: 10 megabits per second.
    pub const NETWORK: Speed = Speed { delay: 1, rate: 32 };
    /// Bytes on the hard drive of the first model.
    pub const DISK_SIZE: usize = 40 << 20;

    /// A device that holds `data`, made longer until it is whole blocks.
    ///
    /// # Panics
    /// If the name is over 31 bytes, or the device moves nothing.
    pub fn new(kind: Type, name: &str, speed: Speed, mut data: Vec<u8>) -> Device {
        assert!(speed.rate > 0, "a device has to move something");
        let mut padded = [0; NAME_SIZE];
        assert!(name.len() < NAME_SIZE, "`{name}` is too long");
        padded[..name.len()].copy_from_slice(name.as_bytes());
        let given = data.len();
        data.resize(data.len().next_multiple_of(BLOCK), 0);
        let changed = vec![false; data.len().div_ceil(PIECE)];
        let network = (kind == Type::Network).then(Network::default);
        Device { kind, speed, name: padded, data, given, changed, network }
    }

    /// The first model's hard drive, with these bytes on it and 0 after them.
    pub fn disk(mut data: Vec<u8>) -> Device {
        data.resize(data.len().max(Device::DISK_SIZE), 0);
        Device::new(Type::Disk, "Slimegate 40", Device::DISK, data)
    }

    /// The first model's cartridge reader, with a cartridge of any kind in it.
    pub fn cartridge(data: Vec<u8>) -> Device {
        Device::new(Type::Cartridge, "Cartridge reader", Device::READER, data)
    }

    /// The first model's network adapter, without a cable in it.
    pub fn network_adapter() -> Device {
        Device::new(Type::Network, "Slimelink 10", Device::NETWORK, Vec::new())
    }

    /// Where a network adapter's messages come and go. `None` for other devices.
    pub fn network(&mut self) -> Option<&mut Network> {
        self.network.as_mut()
    }

    pub fn data(&self) -> &[u8] {
        &self.data
    }

    /// The cartridge or disk as it was given, without what fills the last block.
    pub fn given(&self) -> &[u8] {
        &self.data[..self.given]
    }

    /// What the device holds, for the host to fill before the machine starts.
    pub fn data_mut(&mut self) -> &mut [u8] {
        &mut self.data
    }

    /// A piece that the machine has written to since the last call that gave it: its number, for the
    /// bytes from there times [`PIECE`].
    pub fn take_change(&mut self) -> Option<usize> {
        let piece = self.changed.iter().position(|&changed| changed)?;
        self.changed[piece] = false;
        Some(piece)
    }

    fn blocks(&self) -> u32 {
        (self.data.len() / BLOCK) as u32
    }
}

/// A port, and what the device in it is doing.
#[derive(Clone, Default, Debug)]
pub(crate) struct Port {
    pub device: Option<Device>,
    /// What the next command is about.
    first: u32,
    address: u32,
    count: u16,
    work: Option<Work>,
}

/// A command that has begun. Its blocks move one by one, as soon as their last byte would have.
#[derive(Clone, Copy, Debug)]
struct Work {
    command: u16,
    /// Lines before the first byte.
    delay: u16,
    /// Bytes that could have moved so far, but for which no whole block has.
    bytes: u32,
    /// Blocks that have moved.
    done: u16,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum DeviceError {
    Empty,
    Busy,
    NoBlocks,
    /// The blocks from the first to the one after the last, and how many there are.
    PastEnd {
        first: u32,
        end: u64,
        blocks: u32,
    },
    Memory(u32),
    OnlyReads,
    /// There is no cartridge in it.
    NoCartridge,
    /// The command is for the other kind of device: one that has blocks, or a network adapter.
    WrongCommand {
        network: bool,
    },
    /// A message has to have a length that is possible.
    MessageSize(u16),
    NoSuchMachine(u32),
    NoMessage,
}

impl fmt::Display for DeviceError {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            DeviceError::Empty => write!(f, "it is empty; look at its DEVICE_TYPE first"),
            DeviceError::Busy => write!(f, "it is busy; wait until its DEVICE_BUSY is 0"),
            DeviceError::NoBlocks => write!(f, "its DEVICE_COUNT is 0"),
            DeviceError::PastEnd { first, end, blocks } => {
                write!(f, "blocks {first} to {} are not all there; it has {blocks}", end - 1)
            }
            DeviceError::Memory(address) => {
                write!(f, "its memory from ${address:06X} is odd or not all in work RAM or in video RAM")
            }
            DeviceError::OnlyReads => write!(f, "what is in it cannot be written"),
            DeviceError::WrongCommand { network: true } => {
                write!(f, "a network adapter has no blocks; use SEND_MESSAGE and RECEIVE_MESSAGE")
            }
            DeviceError::WrongCommand { network: false } => {
                write!(f, "what is in it has no messages; look for a port whose DEVICE_TYPE is TYPE_NETWORK")
            }
            DeviceError::MessageSize(size) => {
                write!(f, "a message has 1 to {MESSAGE} bytes, but its DEVICE_COUNT is {size}")
            }
            DeviceError::NoSuchMachine(number) => {
                write!(f, "its NETWORK_TO is {number}, but a message is for machine 0 to 3 or TO_ALL")
            }
            DeviceError::NoMessage => write!(f, "no message has arrived; wait until its NETWORK_WAITING is not 0"),
            DeviceError::NoCartridge => write!(f, "it has no cartridge; its DEVICE_TYPE is not TYPE_CARTRIDGE"),
        }
    }
}

/// The port that a register belongs to, and its place there.
fn split(address: u32) -> Option<(usize, u32)> {
    let at = address.checked_sub(REGISTERS).filter(|_| address < END)?;
    let (port, offset) = ((at / REGISTERS_SIZE) as usize, at % REGISTERS_SIZE);
    Some((port, offset))
}

pub(crate) fn check_load(address: u32) -> Option<Result<(), Stop>> {
    split(address).map(|(_, offset)| if offset == COMMAND { Err(Stop::WriteOnly(address)) } else { Ok(()) })
}

/// The name of a register whose two words only work together.
fn long_register(offset: u32) -> Option<&'static str> {
    match offset & !3 {
        FIRST => Some("DEVICE_BLOCK"),
        ADDRESS => Some("DEVICE_ADDRESS"),
        _ => None,
    }
}

impl Port {
    pub fn new(device: Option<Device>) -> Port {
        Port { device, ..Port::default() }
    }

    pub fn is_busy(&self) -> bool {
        self.work.is_some()
    }

    fn load(&self, offset: u32) -> u16 {
        if offset >= NAME {
            let at = (offset - NAME) as usize;
            return self.device.as_ref().map_or(0, |device| u16::from_le_bytes([device.name[at], device.name[at + 1]]));
        }
        if offset >= NUMBER {
            let Some(network) = self.device.as_ref().and_then(|device| device.network.as_ref()) else { return 0 };
            let first = network.first();
            return match offset {
                NUMBER => network.members.number,
                PRESENT => network.members.present,
                WAITING => first.map_or(0, |message| message.bytes.len() as u16),
                // From whom that is.
                _ => first.map_or(0, |message| message.machine),
            };
        }
        let device = |get: fn(&Device) -> u32| self.device.as_ref().map_or(0, get);
        let long = match offset & !3 {
            TYPE => device(|device| device.kind as u32) | u32::from(self.work.is_some()) << (8 * BUSY),
            BLOCKS => device(Device::blocks),
            DELAY => {
                device(|device| u32::from(device.speed.delay) | u32::from(device.speed.rate) << (8 * (RATE - DELAY)))
            }
            FIRST => self.first,
            ADDRESS => self.address,
            _ => self.count.into(),
        };
        (long >> (offset % 4 * 8)) as u16
    }
}

pub(crate) fn load(m: &Machine<Station>, address: u32) -> Option<u16> {
    split(address).map(|(port, offset)| m.devices.ports[port].load(offset))
}

pub(crate) fn check_store(m: &Machine<Station>, address: u32, value: u16) -> Option<Result<(), Stop>> {
    let (number, offset) = split(address)?;
    if let Some(name) = long_register(offset) {
        return Some(Err(Stop::HalfOf(name)));
    }
    if !matches!(offset, COUNT | COMMAND) {
        return Some(Err(Stop::ReadOnly(address)));
    }
    let wrong = |error| Err(Stop::Device { port: number as u8 + 1, error });
    let port = &m.devices.ports[number];
    if port.work.is_some() {
        return Some(wrong(DeviceError::Busy));
    }
    if offset == COUNT {
        return Some(Ok(()));
    }
    if !matches!(value, READ..=RECEIVE) {
        return Some(Err(Stop::BadValue { address, value }));
    }
    Some(m.check_command(port, value).or_else(wrong))
}

/// Write to a register after `check_store` has allowed it. Returns whether it is one of these.
pub(crate) fn store(m: &mut Machine<Station>, address: u32, value: u16) -> bool {
    let Some((port, offset)) = split(address) else { return false };
    let port = &mut m.devices.ports[port];
    if offset == COUNT {
        port.count = value;
    } else if let Some(device) = &port.device {
        port.work = Some(Work { command: value, delay: device.speed.delay, bytes: 0, done: 0 });
    }
    true
}

pub(crate) fn store_long(m: &mut Machine<Station>, address: u32, value: u32) -> Option<Result<(), Stop>> {
    let (number, offset) = split(address)?;
    long_register(offset).filter(|_| offset.is_multiple_of(4))?;
    let port = &mut m.devices.ports[number];
    if port.work.is_some() {
        return Some(Err(Stop::Device { port: number as u8 + 1, error: DeviceError::Busy }));
    }
    if offset == FIRST {
        port.first = value;
    } else {
        port.address = value;
    }
    Some(Ok(()))
}

/// Whether there is a cartridge in a port, from 0.
pub(crate) fn check_cartridge(m: &Machine<Station>, number: usize) -> Result<(), Stop> {
    let is_cartridge = m.device(number).is_some_and(|device| device.kind == Type::Cartridge);
    if is_cartridge { Ok(()) } else { Err(Stop::Device { port: number as u8 + 1, error: DeviceError::NoCartridge }) }
}

impl Machine<Station> {
    fn check_command(&self, port: &Port, command: u16) -> Result<(), DeviceError> {
        let device = port.device.as_ref().ok_or(DeviceError::Empty)?;
        if device.network.is_some() != matches!(command, SEND | RECEIVE) {
            return Err(DeviceError::WrongCommand { network: device.network.is_some() });
        }
        if let Some(network) = &device.network {
            let size = if command == RECEIVE {
                network.first().ok_or(DeviceError::NoMessage)?.bytes.len()
            } else if !(1..=MESSAGE as u16).contains(&port.count) {
                return Err(DeviceError::MessageSize(port.count));
            } else if port.first >= MACHINES.into() && port.first != TO_ALL {
                return Err(DeviceError::NoSuchMachine(port.first));
            } else {
                port.count.into()
            };
            return self.check_memory(port.address, size);
        }
        if command == WRITE && device.kind != Type::Disk {
            return Err(DeviceError::OnlyReads);
        }
        if port.count == 0 {
            return Err(DeviceError::NoBlocks);
        }
        let (first, blocks) = (port.first, device.blocks());
        let end = u64::from(first) + u64::from(port.count);
        if end > blocks.into() {
            return Err(DeviceError::PastEnd { first, end, blocks });
        }
        self.check_memory(port.address, usize::from(port.count) * BLOCK)
    }

    /// Whether a device can use so many bytes of memory.
    fn check_memory(&self, address: u32, size: usize) -> Result<(), DeviceError> {
        let known = Station::RAM.contains(&address) || Station::VIDEO.contains(&address);
        let space = if known { self.bytes(address).map_or(0, <[u8]>::len) } else { 0 };
        // Only blocks need an even address.
        if size >= BLOCK && !address.is_multiple_of(2) || space < size {
            return Err(DeviceError::Memory(address));
        }
        Ok(())
    }

    /// Send or receive a message if its last byte is due. Returns whether it has moved. The command was
    /// checked when it began.
    fn move_message(&mut self, network: &mut Network, work: Work, to: u32, address: u32, count: u16) -> bool {
        let is_due = |size: usize| work.bytes as usize >= size;
        if work.command == SEND {
            if !is_due(count.into()) {
                return false;
            }
            let memory = self.bytes(address).unwrap_or_default();
            network.send(Message { machine: to as u16, bytes: memory[..count.into()].to_vec() });
            return true;
        }
        if !network.first().is_some_and(|message| is_due(message.bytes.len())) {
            return false;
        }
        if let (Some(message), Some(memory)) = (network.take(), self.bytes_mut(address)) {
            memory[..message.bytes.len()].copy_from_slice(&message.bytes);
        }
        true
    }

    /// Show the program what came over the network since the last input update. Returns whether anything
    /// did.
    pub(crate) fn update_networks(&mut self) -> bool {
        let devices = self.devices.ports.iter_mut().filter_map(|port| port.device.as_mut());
        devices.filter_map(Device::network).fold(false, |any, network| network.update() | any)
    }

    /// Let the devices work for one line. Returns whether one has finished.
    pub(crate) fn run_devices(&mut self) -> bool {
        let mut finished = false;
        for number in 0..PORTS {
            // Most of the time there is nothing to do.
            if let Some(work) = self.devices.ports[number].work {
                finished |= self.run_device(number, work);
            }
        }
        finished
    }

    fn run_device(&mut self, number: usize, mut work: Work) -> bool {
        // It goes back at the end. Meanwhile the rest of the machine can be used.
        let mut port = core::mem::take(&mut self.devices.ports[number]);
        let mut finished = false;
        if work.delay > 0 {
            work.delay -= 1;
        } else if let Some(Device { network: Some(network), speed, .. }) = &mut port.device {
            work.bytes += u32::from(speed.rate);
            finished = self.move_message(network, work, port.first, port.address, port.count);
        } else if let Some(device) = &mut port.device {
            work.bytes += u32::from(device.speed.rate);
            while work.bytes >= BLOCK as u32 && work.done < port.count {
                work.bytes -= BLOCK as u32;
                let at = (port.first as usize + usize::from(work.done)) * BLOCK;
                let block = &mut device.data[at..at + BLOCK];
                let address = port.address + u32::from(work.done) * BLOCK as u32;
                // The command was checked when it began.
                if work.command == WRITE {
                    if let Some(memory) = self.bytes(address) {
                        block.copy_from_slice(&memory[..BLOCK]);
                    }
                    device.changed[at / PIECE] = true;
                } else if let Some(memory) = self.bytes_mut(address) {
                    memory[..BLOCK].copy_from_slice(block);
                }
                work.done += 1;
            }
            finished = work.done == port.count;
        }
        port.work = (!finished).then_some(work);
        self.devices.ports[number] = port;
        finished
    }
}
