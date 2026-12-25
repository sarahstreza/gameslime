//! Slime Station 1: the parts of Game Slime 2 as a computer.
//!
//! What it has besides them is here: the timer, stacks that can change, faults that go to the
//! operating system, a keyboard, a clock and ports for devices. `docs/station/SPEC.md` describes all of it.

use crate::cart::{Cart, CartError};
use crate::device::{self, Device, PORTS, Port};
use crate::keyboard::{self, KeyEvent, Keyboard};
use crate::machine::{Machine, Stack};
use crate::model::{Model, Specs};
use crate::stop::{Report, Stop};
use alloc::string::{String, ToString};
use alloc::vec::Vec;
use core::ops::Range;

pub const INT_TIMER: u16 = 4;
pub const INT_KEYS: u16 = 8;
pub const INT_DEVICES: u16 = 16;

const RAM_SIZE: u32 = 0xFF_0800;
const VIDEO_SIZE: u32 = 0xFF_0804;
const CPU_SPEED: u32 = 0xFF_0808;
const SCENE_SPEED: u32 = 0xFF_080C;
const TIMER: u32 = 0xFF_080E;
/// The handler of the first interrupt. Those of the others follow, 4 bytes each.
const HANDLERS: u32 = 0xFF_0810;
const HANDLERS_END: u32 = 0xFF_0824;
const HANDLER_FAULT: u32 = 0xFF_0830;
const FAULT_STACK: u32 = 0xFF_0834;
const FAULT_PC: u32 = 0xFF_0838;
const FAULT_SP: u32 = 0xFF_083C;
const FAULT_TEXT: u32 = 0xFF_0840;
const FAULT_DONE: u32 = 0xFF_0842;
const STACK: u32 = 0xFF_0844;
const STACK_POINTER: u32 = 0xFF_0848;
const CLOCK: u32 = 0xFF_084C;
const KEYS: u32 = 0xFF_0850;
const KEYS_END: u32 = KEYS + keyboard::WORDS * 2;
const KEY_NEXT: u32 = KEYS + keyboard::NEXT * 2;
const HAND_OVER: u32 = 0xFF_0880;

/// What is added to a port's number in `HAND_OVER`, to only enlarge the console's own picture.
const ENLARGED: u16 = 0x100;

/// Bytes in the record of a stack.
const STACK_RECORD_SIZE: usize = 12;

#[derive(Clone, Copy, Debug)]
pub struct Station;

impl Station {
    /// Where a program is loaded, with its header. Work RAM before it is the BIOS's until then.
    pub const PROGRAM: u32 = Station::RAM.start + 0x1_0000;
    /// The first model.
    pub const SPECS: Specs = Specs { cycles_per_line: 1280, ram: 0x80_0000, video: 0x40_0000, scene_pixels: 2 };
}

/// What only this machine has.
#[derive(Clone, Default, Debug)]
pub struct Devices {
    /// Lines between interrupts, and how many are left.
    timer: u16,
    timer_left: u16,
    fault: Fault,
    keyboard: Keyboard,
    /// What the host's clock said when the machine was switched on.
    started: u32,
    pub(crate) ports: [Port; PORTS],
    hand_over: Option<HandOver>,
}

/// What a program wants when it writes to `HAND_OVER`: this computer becomes the console that a cartridge
/// is for, until it is reset.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct HandOver {
    /// The port with the cartridge, from 0.
    pub port: usize,
    /// Show the console's own picture enlarged, and draw nothing with more pixels.
    pub enlarged: bool,
}

impl HandOver {
    /// `None` if the value has no meaning.
    fn read(value: u16) -> Option<HandOver> {
        let port = usize::from(value & !ENLARGED).wrapping_sub(1);
        (port < PORTS).then_some(HandOver { port, enlarged: value & ENLARGED != 0 })
    }
}

#[derive(Clone, Default, Debug)]
struct Fault {
    handler: u32,
    /// The address of the record of the handler's stack.
    stack: u32,
    /// Whether the handler is at work.
    active: bool,
    pc: u32,
    sp: u32,
    /// The rest of the report, last character first.
    text: Vec<u8>,
}

/// The name of a register whose two words only work together.
fn long_register(address: u32) -> Option<&'static str> {
    Some(match address & !3 {
        0xFF_0810 => "HANDLER_VBLANK",
        0xFF_0814 => "HANDLER_LINE",
        0xFF_0818 => "HANDLER_TIMER",
        0xFF_081C => "HANDLER_KEYS",
        0xFF_0820 => "HANDLER_DEVICES",
        HANDLER_FAULT => "HANDLER_FAULT",
        FAULT_STACK => "FAULT_STACK",
        STACK => "STACK",
        _ => return None,
    })
}

impl Model for Station {
    const VERSION: u8 = 3;
    const NAME: &'static str = "Slime Station 1";
    const WIDTH: usize = 640;
    const HEIGHT: usize = 480;
    const LINES: u64 = 640;
    const SPRITE_PIXELS: usize = 16_384;
    const ADDRESSES: u32 = 0x1000_0000;
    const ROM: Range<u32> = 0xE0_0000..0xE2_0000;
    const RAM: Range<u32> = 0x100_0000..0x800_0000;
    const VIDEO: Range<u32> = 0x800_0000..0x1000_0000;
    /// The settings, which stay when the machine is off.
    const SAVE_SIZE: usize = 256;
    const INTERRUPTS: u16 = 31;
    type Devices = Devices;

    fn check_load(_: &Machine<Station>, address: u32) -> Option<Result<(), Stop>> {
        match address & !1 {
            FAULT_DONE | STACK | KEY_NEXT | HAND_OVER => Some(Err(Stop::WriteOnly(address))),
            0xFF_0846 => Some(Err(Stop::WriteOnly(address))),
            RAM_SIZE..HANDLERS_END | HANDLER_FAULT..KEY_NEXT => Some(Ok(())),
            _ if (KEYS + keyboard::DOWN * 2..KEYS_END).contains(&address) => Some(Ok(())),
            _ => device::check_load(address),
        }
    }

    fn load(m: &mut Machine<Station>, address: u32) -> u16 {
        if (KEYS..KEYS_END).contains(&address) {
            return m.devices.keyboard.load((address - KEYS) / 2);
        }
        if let Some(value) = device::load(m, address) {
            return value;
        }
        let fault = &mut m.devices.fault;
        let long = match address & !3 {
            RAM_SIZE => m.specs.ram,
            VIDEO_SIZE => m.specs.video,
            CPU_SPEED => m.specs.cycles_per_line * Station::LINES as u32 * 60,
            SCENE_SPEED => m.specs.scene_pixels | u32::from(m.devices.timer) << 16,
            HANDLERS..HANDLERS_END => m.handlers[((address - HANDLERS) / 4) as usize],
            HANDLER_FAULT => fault.handler,
            FAULT_STACK => fault.stack,
            FAULT_PC => fault.pc,
            FAULT_SP => fault.sp,
            FAULT_TEXT => fault.text.pop().unwrap_or(0).into(),
            STACK_POINTER => m.cpu.sp,
            CLOCK => m.clock(),
            _ => 0,
        };
        (long >> (address % 4 * 8)) as u16
    }

    fn check_store(m: &Machine<Station>, address: u32, value: u16) -> Option<Result<(), Stop>> {
        if let Some(name) = long_register(address) {
            return Some(Err(Stop::HalfOf(name)));
        }
        match address {
            TIMER => Some(Ok(())),
            FAULT_DONE | KEY_NEXT if value == 1 => Some(Ok(())),
            FAULT_DONE | KEY_NEXT => Some(Err(Stop::BadValue { address, value })),
            HAND_OVER => Some(match HandOver::read(value) {
                Some(HandOver { port, .. }) => device::check_cartridge(m, port),
                None => Err(Stop::BadValue { address, value }),
            }),
            _ => device::check_store(m, address, value)
                .or_else(|| Station::check_load(m, address).map(|_| Err(Stop::ReadOnly(address)))),
        }
    }

    fn store(m: &mut Machine<Station>, address: u32, value: u16) {
        match address {
            TIMER => (m.devices.timer, m.devices.timer_left) = (value, value),
            FAULT_DONE => {
                m.devices.fault.active = false;
                m.devices.fault.text.clear();
            }
            KEY_NEXT => m.devices.keyboard.next(),
            HAND_OVER => m.devices.hand_over = HandOver::read(value),
            _ => {
                device::store(m, address, value);
            }
        }
    }

    fn store_long(m: &mut Machine<Station>, address: u32, value: u32) -> Option<Result<(), Stop>> {
        if long_register(address).is_some() && address.is_multiple_of(4) {
            return Some(m.store_long_register(address, value));
        }
        device::store_long(m, address, value)
    }

    fn start_line(m: &mut Machine<Station>, line: u16) {
        if m.run_devices() {
            m.pending |= m.int_enable & INT_DEVICES;
        }
        let is_input = usize::from(line) == Station::HEIGHT;
        if is_input && m.update_networks() {
            m.pending |= m.int_enable & INT_DEVICES;
        }
        let devices = &mut m.devices;
        if is_input && devices.keyboard.update() {
            m.pending |= m.int_enable & INT_KEYS;
        }
        if devices.timer > 0 {
            devices.timer_left -= 1;
            if devices.timer_left == 0 {
                devices.timer_left = devices.timer;
                m.pending |= m.int_enable & INT_TIMER;
            }
        }
    }

    fn recover(m: &mut Machine<Station>, reason: Stop) -> Result<(), Stop> {
        let Devices { fault, .. } = &m.devices;
        if fault.active && matches!(reason, Stop::Video(_)) {
            // The program is already being dealt with. The line stays as it is.
            return Ok(());
        }
        // If the fault cannot be handled, the machine stops with the fault itself.
        let Ok(stack) = m.read_stack(fault.stack) else { return Err(reason) };
        if fault.handler == 0 || fault.active {
            return Err(reason);
        }
        let report = Report { reason, cpu: m.cpu, instruction: m.code(m.cpu.pc).ok() };
        let mut text = String::into_bytes(report.to_string());
        text.reverse();
        let fault = &mut m.devices.fault;
        (fault.active, fault.pc, fault.sp, fault.text) = (true, m.cpu.pc, m.cpu.sp, text);
        m.cpu.pc = fault.handler;
        m.change_stack(stack);
        m.cpu.interrupts = false;
        m.cpu.sleep = crate::machine::Sleep::Awake;
        Ok(())
    }
}

impl Machine<Station> {
    /// The first model, with a ROM.
    pub fn station(rom: Vec<u8>) -> Result<Machine<Station>, CartError> {
        Ok(Machine::with_specs(Cart::load_for::<Station>(rom, Station::SPECS.ram)?, Station::SPECS))
    }

    /// Tell the machine that something happened on the keyboard. The program sees it from the next
    /// input update.
    pub fn add_key(&mut self, event: KeyEvent) {
        self.devices.keyboard.add(event);
    }

    /// Put a device in a port, from 0, or take out what is there. Do it before the machine starts.
    pub fn plug(&mut self, port: usize, device: Option<Device>) {
        self.devices.ports[port] = Port::new(device);
    }

    /// The device in a port, from 0.
    pub fn device(&self, port: usize) -> Option<&Device> {
        self.devices.ports[port].device.as_ref()
    }

    pub fn device_mut(&mut self, port: usize) -> Option<&mut Device> {
        self.devices.ports[port].device.as_mut()
    }

    /// Which ports have a device that has not finished its command.
    pub fn devices_busy(&self) -> [bool; PORTS] {
        self.devices.ports.each_ref().map(Port::is_busy)
    }

    /// Say what the host's clock shows now: seconds since the start of 1995, in the person's own time.
    pub fn set_clock(&mut self, seconds: u32) {
        self.devices.started = seconds.wrapping_sub(self.seconds());
    }

    /// How long the machine has been on.
    fn seconds(&self) -> u32 {
        (self.cycles() / (self.cycles_per_frame() * 60)) as u32
    }

    /// The host's clock, which goes on by counting cycles.
    fn host_clock(&self) -> u32 {
        self.devices.started.wrapping_add(self.seconds())
    }

    /// The machine's own clock. The first 4 bytes of the settings are how far it is ahead of the host's.
    fn clock(&self) -> u32 {
        let ahead = self.save().first_chunk().map_or(0, |bytes| u32::from_le_bytes(*bytes));
        self.host_clock().wrapping_add(ahead)
    }

    /// What the program wants to hand over to, if it has asked since the last call. Whoever runs this
    /// machine makes the console, and runs that in its place. If they cannot, the program goes on.
    pub fn take_hand_over(&mut self) -> Option<HandOver> {
        self.devices.hand_over.take()
    }

    /// Switch the machine off and on. What is in the ports, the settings and the time stay.
    pub fn restart(&mut self) {
        let mut next: Machine<Station> = Machine::with_specs(self.cart.clone(), self.specs);
        next.devices.started = self.host_clock();
        next.load_save(self.save());
        next.save_changed = self.save_changed;
        for (new, old) in next.devices.ports.iter_mut().zip(&mut self.devices.ports) {
            new.device = old.device.take();
            if let Some(network) = new.device.as_mut().and_then(Device::network) {
                network.switch_off();
            }
        }
        *self = next;
    }

    #[cold]
    fn store_long_register(&mut self, address: u32, value: u32) -> Result<(), Stop> {
        match address {
            STACK => {
                let stack = self.read_stack(value)?;
                self.change_stack(stack);
            }
            FAULT_STACK => {
                if value != 0 {
                    self.read_stack(value)?;
                }
                self.devices.fault.stack = value;
            }
            _ => {
                if value != 0 {
                    self.check_code(value)?;
                }
                if address == HANDLER_FAULT {
                    self.devices.fault.handler = value;
                } else {
                    self.handlers[((address - HANDLERS) / 4) as usize] = value;
                }
            }
        }
        Ok(())
    }

    fn change_stack(&mut self, (now, stack): (u32, Stack)) {
        (self.cpu.sp, self.stack) = (now, stack);
    }

    /// The `SP` and the limits in the record at an address.
    fn read_stack(&self, address: u32) -> Result<(u32, Stack), Stop> {
        let record = if address.is_multiple_of(2) { self.program_memory(address) } else { None };
        let Some(record) = record.and_then(|bytes| bytes.first_chunk::<STACK_RECORD_SIZE>()) else {
            return Err(Stop::StackRecord(address));
        };
        let long = |at: usize| u32::from_le_bytes([record[at], record[at + 1], record[at + 2], record[at + 3]]);
        let (now, low, high) = (long(0), long(4), long(8));
        let ram = Station::RAM.start..=Station::RAM.start + self.specs.ram;
        let good =
            low <= now && now <= high && ram.contains(&low) && ram.contains(&high) && (now | low | high) % 2 == 0;
        if good { Ok((now, Stack { low, high })) } else { Err(Stop::BadStack { now, low, high }) }
    }
}
