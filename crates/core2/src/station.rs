//! Slime Station 1: the parts of Game Slime 2 as a computer.
//!
//! What it has besides them is here: the timer, stacks that can change, faults that go to the
//! operating system, and a keyboard. `docs/station/SPEC.md` describes all of it.

use crate::cart::{Cart, CartError};
use crate::keyboard::{self, KeyEvent, Keyboard};
use crate::machine::{Machine, Stack};
use crate::model::{Model, Specs};
use crate::stop::{Report, Stop};
use alloc::string::{String, ToString};
use alloc::vec::Vec;
use core::ops::Range;

pub const INT_TIMER: u16 = 4;
pub const INT_KEYS: u16 = 8;

const RAM_SIZE: u32 = 0xFF_0800;
const VIDEO_SIZE: u32 = 0xFF_0804;
const CPU_SPEED: u32 = 0xFF_0808;
const SCENE_SPEED: u32 = 0xFF_080C;
const TIMER: u32 = 0xFF_080E;
/// The handler of the first interrupt. Those of the others follow, 4 bytes each.
const HANDLERS: u32 = 0xFF_0810;
const HANDLER_FAULT: u32 = 0xFF_0820;
const FAULT_STACK: u32 = 0xFF_0824;
const FAULT_PC: u32 = 0xFF_0828;
const FAULT_SP: u32 = 0xFF_082C;
const FAULT_TEXT: u32 = 0xFF_0830;
const FAULT_DONE: u32 = 0xFF_0832;
const STACK: u32 = 0xFF_0834;
const STACK_POINTER: u32 = 0xFF_0838;
const KEYS: u32 = 0xFF_0840;
const KEYS_END: u32 = KEYS + keyboard::WORDS * 2;
const KEY_NEXT: u32 = KEYS + keyboard::NEXT * 2;

/// Bytes in the record of a stack.
const STACK_RECORD_SIZE: usize = 12;

#[derive(Clone, Copy, Debug)]
pub struct Station;

impl Station {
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
    const SAVE_SIZE: usize = 0;
    const INTERRUPTS: u16 = 15;
    type Devices = Devices;

    fn check_load(address: u32) -> Option<Result<(), Stop>> {
        match address & !1 {
            FAULT_DONE | STACK | KEY_NEXT => Some(Err(Stop::WriteOnly(address))),
            0xFF_0836 => Some(Err(Stop::WriteOnly(address))),
            RAM_SIZE..0xFF_083C | KEYS..KEY_NEXT => Some(Ok(())),
            _ if (KEYS + keyboard::DOWN * 2..KEYS_END).contains(&address) => Some(Ok(())),
            _ => None,
        }
    }

    fn load(m: &mut Machine<Station>, address: u32) -> u16 {
        if (KEYS..KEYS_END).contains(&address) {
            return m.devices.keyboard.load((address - KEYS) / 2);
        }
        let fault = &mut m.devices.fault;
        let long = match address & !3 {
            RAM_SIZE => m.specs.ram,
            VIDEO_SIZE => m.specs.video,
            CPU_SPEED => m.specs.cycles_per_line * Station::LINES as u32 * 60,
            SCENE_SPEED => m.specs.scene_pixels | u32::from(m.devices.timer) << 16,
            HANDLERS..HANDLER_FAULT => m.handlers[((address - HANDLERS) / 4) as usize],
            HANDLER_FAULT => fault.handler,
            FAULT_STACK => fault.stack,
            FAULT_PC => fault.pc,
            FAULT_SP => fault.sp,
            FAULT_TEXT => fault.text.pop().unwrap_or(0).into(),
            STACK_POINTER => m.cpu.sp,
            _ => 0,
        };
        (long >> (address % 4 * 8)) as u16
    }

    fn check_store(_: &Machine<Station>, address: u32, value: u16) -> Option<Result<(), Stop>> {
        if let Some(name) = long_register(address) {
            return Some(Err(Stop::HalfOf(name)));
        }
        match address {
            TIMER => Some(Ok(())),
            FAULT_DONE | KEY_NEXT if value == 1 => Some(Ok(())),
            FAULT_DONE | KEY_NEXT => Some(Err(Stop::BadValue { address, value })),
            _ => Station::check_load(address).map(|_| Err(Stop::ReadOnly(address))),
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
            _ => {}
        }
    }

    fn store_long(m: &mut Machine<Station>, address: u32, value: u32) -> Option<Result<(), Stop>> {
        long_register(address).filter(|_| address.is_multiple_of(4))?;
        Some(m.store_long_register(address, value))
    }

    fn start_line(m: &mut Machine<Station>, line: u16) {
        let devices = &mut m.devices;
        if usize::from(line) == Station::HEIGHT && devices.keyboard.update() {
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
