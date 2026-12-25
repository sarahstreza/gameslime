//! What Slime Station 1 has and the console does not.

use slime_core2::device::{BLOCK, PIECE, Speed, Type};
use slime_core2::keyboard::{Action, KeyEvent};
use slime_core2::station::{HandOver, INT_DEVICES, INT_KEYS, INT_TIMER};
use slime_core2::{
    CartError, Device, DeviceError, Machine, Members, Message, Network, Report, Station, Stop, VideoError,
};

const ROM: u32 = 0xE0_0000;
const START: u32 = ROM + 0x80;
const VBLANK: u32 = ROM + 0x1000;
const LINE: u32 = ROM + 0x1100;
const RAM: u32 = 0x100_0000;
const RAM_END: u32 = 0x180_0000;
/// First address after the variables.
const VARIABLES_END: u32 = RAM + 0x1000;
const LINE_CYCLES: u64 = 1280;
const VBLANK_LINE: u64 = 480;
const FRAME_LINES: u64 = 640;

const INT_ENABLE: u32 = 0xFF_0006;
const RAM_SIZE: u32 = 0xFF_0800;
const VIDEO_SIZE: u32 = 0xFF_0804;
const CPU_SPEED: u32 = 0xFF_0808;
const SCENE_SPEED: u32 = 0xFF_080C;
const TIMER: u32 = 0xFF_080E;
const HANDLER_VBLANK: u32 = 0xFF_0810;
const HANDLER_LINE: u32 = 0xFF_0814;
const HANDLER_TIMER: u32 = 0xFF_0818;
const HANDLER_KEYS: u32 = 0xFF_081C;
const HANDLER_DEVICES: u32 = 0xFF_0820;
const HANDLER_FAULT: u32 = 0xFF_0830;
const FAULT_STACK: u32 = 0xFF_0834;
const FAULT_PC: u32 = 0xFF_0838;
const FAULT_SP: u32 = 0xFF_083C;
const FAULT_TEXT: u32 = 0xFF_0840;
const FAULT_DONE: u32 = 0xFF_0842;
const STACK: u32 = 0xFF_0844;
const STACK_POINTER: u32 = 0xFF_0848;
const CLOCK: u32 = 0xFF_084C;
const KEY_COUNT: u32 = 0xFF_0850;
const KEY_CODE: u32 = 0xFF_0852;
const KEY_CHAR: u32 = 0xFF_0854;
const KEY_MODIFIERS: u32 = 0xFF_0856;
const KEY_NEXT: u32 = 0xFF_0858;
const KEYS_DOWN: u32 = 0xFF_0860;
const HAND_OVER: u32 = 0xFF_0880;
const DEVICES: u32 = 0xFF_0900;
const PORT_2: u32 = DEVICES + 64;
const DEVICE_TYPE: u32 = 0;
const DEVICE_BUSY: u32 = 2;
const DEVICE_BLOCKS: u32 = 4;
const DEVICE_DELAY: u32 = 8;
const DEVICE_RATE: u32 = 10;
const DEVICE_BLOCK: u32 = 12;
const DEVICE_ADDRESS: u32 = 16;
const DEVICE_COUNT: u32 = 20;
const DEVICE_COMMAND: u32 = 22;
const NETWORK_NUMBER: u32 = 24;
const NETWORK_PRESENT: u32 = 26;
const NETWORK_WAITING: u32 = 28;
const NETWORK_FROM: u32 = 30;
const DEVICE_NAME: u32 = 32;
const SETTINGS: u32 = 0xC0_0000;

const NOP: [u8; 2] = [0x01, 0];
const BRK: [u8; 2] = [0x02, 0];
const EI: [u8; 2] = [0x03, 0];
const RETI: [u8; 2] = [0xC5, 0];

fn put(rom: &mut [u8], address: u32, bytes: &[u8]) {
    rom[(address - ROM) as usize..][..bytes.len()].copy_from_slice(bytes);
}

/// A ROM with `code` at `START` and the rest filled with `brk`.
fn rom(code: &[u8]) -> Vec<u8> {
    let mut rom = BRK.repeat(0x1000);
    rom[..0x80].fill(0);
    for (at, value) in [(0x00, START), (0x04, VBLANK), (0x10, LINE), (0x14, VARIABLES_END)] {
        put(&mut rom, ROM + at, &value.to_le_bytes());
    }
    put(&mut rom, ROM + 0x08, b"SLIM\x03\x00\x20\x00");
    put(&mut rom, ROM + 0x18, b"test");
    put(&mut rom, ROM + 0x20, b"Test");
    put(&mut rom, START, code);
    rom
}

fn machine(code: &[u8]) -> Machine<Station> {
    Machine::station(rom(code)).unwrap_or_else(|error| panic!("{error}"))
}

fn poke(m: &mut Machine<Station>, address: u32, bytes: &[u8]) {
    (address..).zip(bytes).for_each(|(address, &byte)| m.poke(address, byte));
}

fn long(m: &Machine<Station>, address: u32) -> u32 {
    u32::from_le_bytes([0, 1, 2, 3].map(|at| m.peek(address + at).unwrap()))
}

fn with_address(opcode: u8, registers: u8, address: u32) -> Vec<u8> {
    [&[opcode, registers][..], &address.to_le_bytes()].concat()
}

/// Where helpers put code that they run.
const SCRATCH: u32 = RAM + 0x800;

/// Run one instruction from work RAM.
fn run(m: &mut Machine<Station>, code: &[u8]) -> Result<(), Report> {
    poke(m, SCRATCH, code);
    m.cpu.pc = SCRATCH;
    m.step()
}

/// `ldw r0, [address]`
fn get(m: &mut Machine<Station>, address: u32) -> u16 {
    run(m, &with_address(0x12, 0x00, address)).unwrap_or_else(|report| panic!("{report}"));
    m.cpu.r[0]
}

/// `ldp p0, [address]`
fn get_long(m: &mut Machine<Station>, address: u32) -> u32 {
    run(m, &with_address(0x32, 0x00, address)).unwrap_or_else(|report| panic!("{report}"));
    u32::from(m.cpu.r[0]) | u32::from(m.cpu.r[1]) << 16
}

/// `stw [address], r0`
fn try_set(m: &mut Machine<Station>, address: u32, value: u16) -> Result<(), Report> {
    m.cpu.r[0] = value;
    run(m, &with_address(0x15, 0x00, address))
}

fn set(m: &mut Machine<Station>, address: u32, value: u16) {
    try_set(m, address, value).unwrap_or_else(|report| panic!("{report}"));
}

/// `stp [address], p0`
fn try_set_long(m: &mut Machine<Station>, address: u32, value: u32) -> Result<(), Report> {
    (m.cpu.r[0], m.cpu.r[1]) = (value as u16, (value >> 16) as u16);
    run(m, &with_address(0x35, 0x00, address))
}

fn set_long(m: &mut Machine<Station>, address: u32, value: u32) {
    try_set_long(m, address, value).unwrap_or_else(|report| panic!("{report}"));
}

/// Why something stops a machine that was running until then.
fn reason(result: Result<(), Report>) -> Stop {
    result.expect_err("should stop").reason
}

fn put_stack(m: &mut Machine<Station>, record: u32, now: u32, low: u32, high: u32) {
    poke(m, record, &[now, low, high].map(u32::to_le_bytes).concat());
}

/// Let time pass, one `nop` after another.
fn pass_lines(m: &mut Machine<Station>, lines: u64) {
    let end = (m.cycles() / LINE_CYCLES + lines) * LINE_CYCLES;
    poke(m, SCRATCH, &[&NOP.repeat(64)[..], &with_address(0xC0, 0, SCRATCH)].concat());
    m.cpu.pc = SCRATCH;
    while m.cycles() < end {
        m.step().unwrap_or_else(|report| panic!("{report}"));
    }
}

#[test]
fn a_machine_starts_with_its_rom() {
    let mut m = machine(&NOP);
    assert_eq!((m.cpu.pc, m.cpu.sp), (START, RAM_END));
    assert_eq!(m.picture().len(), 640 * 480 * 4);
    assert_eq!(get_long(&mut m, HANDLER_VBLANK), VBLANK);
    assert_eq!(get_long(&mut m, HANDLER_LINE), LINE);
    for address in [HANDLER_TIMER, HANDLER_KEYS, HANDLER_FAULT, FAULT_STACK, FAULT_PC, FAULT_SP] {
        assert_eq!(get_long(&mut m, address), 0, "${address:06X}");
    }
    for address in [TIMER, KEY_COUNT, KEY_CODE, KEY_CHAR, KEY_MODIFIERS, FAULT_TEXT] {
        assert_eq!(get(&mut m, address), 0, "${address:06X}");
    }
}

#[test]
fn a_program_can_ask_what_the_machine_has() {
    let mut m = machine(&[]);
    assert_eq!(get_long(&mut m, RAM_SIZE), 8 << 20);
    assert_eq!(get_long(&mut m, VIDEO_SIZE), 4 << 20);
    assert_eq!(get_long(&mut m, CPU_SPEED), 49_152_000);
    assert_eq!(get(&mut m, SCENE_SPEED), 2);
    // Half of 4 bytes works too, for reading.
    assert_eq!(get(&mut m, CPU_SPEED), 0x0000);
    assert_eq!(get(&mut m, CPU_SPEED + 2), 0x02EE);
}

#[test]
fn a_cartridge_for_another_machine_is_refused() {
    let mut other = rom(&[]);
    other[0x0C] = 2;
    let error = CartError::Version { actual: 2, expected: 3, name: "Slime Station 1" };
    assert_eq!(Machine::station(other).err(), Some(error));
    assert_eq!(error.to_string(), "cartridge format 2 is not for Slime Station 1; expected 3");
    let mut large = rom(&[]);
    large.resize(0x2_0004, 0);
    assert_eq!(Machine::station(large).err(), Some(CartError::Size { size: 0x2_0004, most: 0x2_0000 }));
    // The same offset without the start of the ROM.
    let mut low = rom(&[]);
    put(&mut low, ROM, &0x80u32.to_le_bytes());
    assert_eq!(Machine::station(low).err(), Some(CartError::Vector { name: "reset", address: 0x80 }));
}

#[test]
fn memory_is_where_the_map_says() {
    let mut m = machine(&[]);
    for address in [RAM, RAM_END - 2, 0x800_0000, 0x83F_FFFE, SETTINGS, SETTINGS + 254, 0xD0_0000, 0xD0_5FFE] {
        set(&mut m, address, 0x1234);
        assert_eq!(get(&mut m, address), 0x1234, "${address:06X}");
    }
    // Nothing is at 0, between the memories, after them or after the settings.
    for address in [0, 0x80_0000, SETTINGS + 256, 0xE0_2000, RAM_END, 0x840_0000, 0xFFF_FFFE] {
        assert_eq!(reason(m.clone().try_get(address)), Stop::Unmapped(address));
        assert_eq!(reason(try_set(&mut m.clone(), address, 0)), Stop::Unmapped(address));
    }
    assert_eq!(reason(try_set(&mut m.clone(), ROM, 0)), Stop::WriteToRom(ROM));
    // `ldw r0, [p1]`
    (m.cpu.r[2], m.cpu.r[3]) = (0, 0x1000);
    let past = Stop::NotAnAddress { address: 0x1000_0000, last: 0xFFF_FFFF };
    assert_eq!(reason(run(&mut m, &[0x13, 0x01])), past);
    assert_eq!(past.to_string(), "the address $10000000 is past $FFFFFFF");
}

trait TryGet {
    fn try_get(self, address: u32) -> Result<(), Report>;
}

impl TryGet for Machine<Station> {
    fn try_get(mut self, address: u32) -> Result<(), Report> {
        run(&mut self, &with_address(0x12, 0x00, address))
    }
}

#[test]
fn registers_keep_their_rules() {
    let m = machine(&[]);
    for address in [STACK, STACK + 2, FAULT_DONE, KEY_NEXT, HAND_OVER] {
        assert_eq!(reason(m.clone().try_get(address)), Stop::WriteOnly(address));
    }
    let read_only =
        [RAM_SIZE, VIDEO_SIZE + 2, CPU_SPEED, SCENE_SPEED, FAULT_PC, FAULT_SP, FAULT_TEXT, STACK_POINTER, KEY_COUNT];
    for address in read_only.into_iter().chain([KEY_CODE, KEY_CHAR, KEY_MODIFIERS, KEYS_DOWN, KEYS_DOWN + 30]) {
        assert_eq!(reason(try_set(&mut m.clone(), address, 0)), Stop::ReadOnly(address));
    }
    for (address, name) in [
        (HANDLER_VBLANK, "HANDLER_VBLANK"),
        (HANDLER_LINE + 2, "HANDLER_LINE"),
        (HANDLER_TIMER, "HANDLER_TIMER"),
        (HANDLER_KEYS, "HANDLER_KEYS"),
        (HANDLER_FAULT + 2, "HANDLER_FAULT"),
        (FAULT_STACK, "FAULT_STACK"),
        (STACK, "STACK"),
    ] {
        assert_eq!(reason(try_set(&mut m.clone(), address, 0)), Stop::HalfOf(name));
    }
    for address in [FAULT_DONE, KEY_NEXT] {
        assert_eq!(reason(try_set(&mut m.clone(), address, 0)), Stop::BadValue { address, value: 0 });
    }
    for address in [0xFF_0824, 0xFF_082E, 0xFF_085A, 0xFF_0882, 0xFF_0A00, 0xFF_FFFE] {
        assert_eq!(reason(m.clone().try_get(address)), Stop::Unmapped(address));
        assert_eq!(reason(try_set(&mut m.clone(), address, 0)), Stop::Unmapped(address));
    }
    // Handlers are code.
    for (value, expected) in [
        (RAM + 1, Stop::OddAddress(RAM + 1)),
        (0x800_0000, Stop::RanOutsideCode(0x800_0000)),
        (0x1000_0000, Stop::NotAnAddress { address: 0x1000_0000, last: 0xFFF_FFFF }),
    ] {
        assert_eq!(reason(try_set_long(&mut m.clone(), HANDLER_TIMER, value)), expected);
        assert_eq!(reason(try_set_long(&mut m.clone(), HANDLER_FAULT, value)), expected);
    }
    // 32 is not an interrupt.
    assert_eq!(reason(try_set(&mut m.clone(), INT_ENABLE, 32)), Stop::BadValue { address: INT_ENABLE, value: 32 });
    for (address, name) in [(PORT_2 + DEVICE_BLOCK, "DEVICE_BLOCK"), (PORT_2 + DEVICE_ADDRESS + 2, "DEVICE_ADDRESS")] {
        assert_eq!(reason(try_set(&mut m.clone(), address, 0)), Stop::HalfOf(name));
    }
    for offset in
        [DEVICE_TYPE, DEVICE_BUSY, DEVICE_BLOCKS + 2, DEVICE_DELAY, DEVICE_RATE, DEVICE_NAME, DEVICE_NAME + 30]
            .into_iter()
            .chain([NETWORK_NUMBER, NETWORK_PRESENT, NETWORK_WAITING, NETWORK_FROM])
    {
        assert_eq!(reason(try_set(&mut m.clone(), PORT_2 + offset, 0)), Stop::ReadOnly(PORT_2 + offset));
    }
    assert_eq!(reason(try_set(&mut m.clone(), CLOCK, 0)), Stop::ReadOnly(CLOCK));
    assert_eq!(reason(m.clone().try_get(PORT_2 + DEVICE_COMMAND)), Stop::WriteOnly(PORT_2 + DEVICE_COMMAND));
}

#[test]
fn a_frame_has_640_lines() {
    let mut m = machine(&[]);
    assert_eq!(m.line(), 0);
    pass_lines(&mut m, FRAME_LINES - 1);
    assert_eq!((m.line(), m.frame()), (639, 0));
    pass_lines(&mut m, 1);
    assert_eq!((m.line(), m.frame()), (0, 1));
    // 800 samples in a frame. The first line's were not made, because it began with the machine.
    let due = 800 - 2;
    let first = m.take_samples().len();
    assert!((due..=due + 2).contains(&first), "{first}");
    pass_lines(&mut m, FRAME_LINES);
    assert_eq!(m.take_samples().len(), 800);
}

#[test]
fn the_timer_counts_lines() {
    let mut m = machine(&[]);
    // `add r7, #1`, then `reti`.
    poke(&mut m, RAM, &[&[0x50, 0x70, 1, 0][..], &RETI].concat());
    set_long(&mut m, HANDLER_TIMER, RAM);
    set(&mut m, INT_ENABLE, INT_TIMER);
    run(&mut m, &EI).unwrap();
    assert_eq!(m.line(), 0);
    set(&mut m, TIMER, 3);
    assert_eq!(get(&mut m, TIMER), 3);
    // It comes at the start of lines 3, 6 and 9.
    for (line, expected) in [(2, 0), (4, 1), (5, 1), (7, 2), (10, 3)] {
        let lines = line - u64::from(m.line());
        pass_lines(&mut m, lines);
        assert_eq!(m.cpu.r[7], expected, "before line {line}");
    }
    // Writing it starts it again.
    set(&mut m, TIMER, 5);
    pass_lines(&mut m, 4);
    assert_eq!(m.cpu.r[7], 3);
    pass_lines(&mut m, 2);
    assert_eq!(m.cpu.r[7], 4);
    set(&mut m, TIMER, 0);
    pass_lines(&mut m, 100);
    assert_eq!(m.cpu.r[7], 4);
}

/// Two programs that never give way, and a timer that gives each of them turns.
#[test]
fn the_timer_can_run_programs_by_turns() {
    const RECORDS: u32 = RAM + 0x100;
    const FIRST: u32 = RAM + 0x200;
    const SECOND: u32 = RAM + 0x300;
    const HANDLER: u32 = RAM + 0x400;
    let mut m = machine(&[]);
    // `add r0, #1`, `stw [counter], r0`, `jmp` back.
    for (at, counter) in [(FIRST, RAM), (SECOND, RAM + 4)] {
        let code = [&[0x50, 0x00, 1, 0][..], &with_address(0x15, 0x00, counter), &with_address(0xC0, 0, at)];
        poke(&mut m, at, &code.concat());
    }
    let handler = [
        &[0x38, 0x00][..],                        // pushp p0
        &[0x38, 0x01],                            // pushp p1
        &with_address(0x32, 0x00, RAM + 8),       // ldp p0, [current record]
        &with_address(0x32, 0x10, STACK_POINTER), // ldp p1, [STACK_POINTER]
        &[0x36, 0x01],                            // stp [p0], p1
        &with_address(0x32, 0x00, RAM + 8),       // ldp p0, [current record]
        &with_address(0x32, 0x10, RAM + 12),      // ldp p1, [other record]
        &with_address(0x35, 0x01, RAM + 8),       // stp [current record], p1
        &with_address(0x35, 0x00, RAM + 12),      // stp [other record], p0
        &with_address(0x35, 0x01, STACK),         // stp [STACK], p1
        &[0x39, 0x10],                            // popp p1
        &[0x39, 0x00],                            // popp p0
        &RETI,
    ];
    poke(&mut m, HANDLER, &handler.concat());
    // The second program's stack looks as if an interrupt had stopped it before its first
    // instruction: p1, p0, the flags with interrupts on, and where it was. The first one's is empty.
    let (a_end, b_end) = (RAM + 0x5000, RAM + 0x6000);
    put_stack(&mut m, RECORDS, a_end, a_end - 0x100, a_end);
    set_long(&mut m, STACK, RECORDS);
    set_long(&mut m, RAM + 8, RECORDS);
    set_long(&mut m, RAM + 12, RECORDS + 16);
    set_long(&mut m, HANDLER_TIMER, HANDLER);
    set(&mut m, INT_ENABLE, INT_TIMER);
    // See what an interrupt pushes, to make the second stack in the same way.
    let mut trial = m.clone();
    set(&mut trial, TIMER, 1);
    run(&mut trial, &EI).unwrap();
    trial.cpu.pc = SECOND;
    while trial.cpu.pc != HANDLER {
        trial.step().unwrap();
    }
    let frame = a_end - trial.cpu.sp;
    let flags_and_pc: Vec<u8> = (trial.cpu.sp..a_end).map(|at| trial.peek(at).unwrap()).collect();
    poke(&mut m, b_end - frame, &flags_and_pc);
    let now = b_end - frame - 8;
    put_stack(&mut m, RECORDS + 16, now, b_end - 0x100, b_end);

    set(&mut m, TIMER, 2);
    run(&mut m, &EI).unwrap();
    m.cpu.pc = FIRST;
    m.cpu.r[0] = 0;
    let start = m.cycles();
    while m.cycles() < start + 40 * LINE_CYCLES {
        m.step().unwrap_or_else(|report| panic!("{report}"));
    }
    let counts = [RAM, RAM + 4].map(|at| long(&m, at) as u16);
    // 10 turns of 2,560 cycles each. The change takes about 60 of them, and a round 9: 2 to add, 4 to
    // store and 3 to jump. So that is 25,000 / 9 rounds.
    for count in counts {
        assert!((2770..=2790).contains(&count), "{counts:?}");
    }
}

#[test]
fn stacks_change_in_one_step() {
    let mut m = machine(&[]);
    let record = RAM + 0x100;
    let (low, high) = (RAM + 0x2000, RAM + 0x2010);
    put_stack(&mut m, record, low + 4, low, high);
    set_long(&mut m, STACK, record);
    assert_eq!(m.cpu.sp, low + 4);
    assert_eq!(get_long(&mut m, STACK_POINTER), low + 4);
    // Two words fit, and then it is full.
    run(&mut m, &[0x38, 0x00]).unwrap(); // pushp p0
    assert_eq!(reason(run(&mut m.clone(), &[0x18, 0x00])), Stop::StackFull); // push r0
    for _ in 0..4 {
        run(&mut m, &[0x39, 0x00]).unwrap(); // popp p0
    }
    assert_eq!(m.cpu.sp, high);
    assert_eq!(reason(run(&mut m, &[0x19, 0x00])), Stop::StackEmpty); // pop r0
}

#[test]
fn bad_stacks_are_refused() {
    let record = RAM + 0x100;
    for (now, low, high) in [
        (RAM + 2, RAM + 4, RAM + 8),          // SP is too low
        (RAM + 10, RAM + 4, RAM + 8),         // or too high
        (RAM + 5, RAM + 4, RAM + 8),          // or odd
        (RAM + 4, RAM + 3, RAM + 8),          // so is an end
        (RAM + 4, RAM + 4, RAM + 9),          //
        (RAM, RAM - 2, RAM + 8),              // outside work RAM
        (RAM_END, RAM, RAM_END + 2),          //
        (0x800_0000, 0x800_0000, 0x800_0000), // in video RAM
    ] {
        let mut m = machine(&[]);
        put_stack(&mut m, record, now, low, high);
        for register in [STACK, FAULT_STACK] {
            let mut m = m.clone();
            assert_eq!(reason(try_set_long(&mut m, register, record)), Stop::BadStack { now, low, high });
            assert_eq!(m.cpu.sp, RAM_END);
        }
    }
    for address in [record + 1, RAM_END - 10, 0x800_0000, 0] {
        assert_eq!(reason(try_set_long(&mut machine(&[]), STACK, address)), Stop::StackRecord(address));
    }
}

/// A machine whose faults go to `HANDLER`, with a stack for it.
fn with_fault_handler() -> Machine<Station> {
    let mut m = machine(&[]);
    put_stack(&mut m, RAM + 0x100, FAULT_STACK_END, RAM + 0x3000, FAULT_STACK_END);
    poke(&mut m, HANDLER, &NOP.repeat(8));
    set_long(&mut m, FAULT_STACK, RAM + 0x100);
    set_long(&mut m, HANDLER_FAULT, HANDLER);
    m
}
const FAULT_STACK_END: u32 = RAM + 0x3100;
const HANDLER: u32 = RAM + 0x200;

/// What a handler reads.
fn read_report(m: &mut Machine<Station>) -> String {
    std::iter::from_fn(|| Some(get(m, FAULT_TEXT)).filter(|&c| c != 0)).map(|c| c as u8 as char).collect()
}

#[test]
fn a_fault_goes_to_its_handler() {
    let mut m = with_fault_handler();
    run(&mut m, &EI).unwrap();
    run(&mut m, &[0x38, 0x00]).unwrap(); // pushp p0
    let (sp, r) = (m.cpu.sp, m.cpu.r);
    let cycles = m.cycles();
    run(&mut m, &with_address(0x12, 0x50, 0x0)).expect("it goes on"); // ldw r5, [$000000]
    assert_eq!((m.cpu.pc, m.cpu.sp, m.cpu.interrupts), (HANDLER, FAULT_STACK_END, false));
    assert_eq!((m.cpu.r, m.cycles()), (r, cycles));
    assert_eq!(get_long(&mut m, FAULT_PC), SCRATCH);
    assert_eq!(get_long(&mut m, FAULT_SP), sp);
    let report = read_report(&mut m);
    let expected = "stopped: there is nothing at $000000\nat $1000800: ldw r5, [$000000]\nr0=";
    assert!(report.starts_with(expected), "{report}");
    assert!(report.ends_with("PC=$1000800 SP=$17FFFFC flags=----I"), "{report}");
    assert_eq!(get(&mut m, FAULT_TEXT), 0, "it stays at its end");

    // A second fault stops the machine, with its own report. After `FAULT_DONE` it is handled too.
    assert_eq!(reason(run(&mut m.clone(), &BRK)), Stop::Break);
    set(&mut m, FAULT_DONE, 1);
    run(&mut m, &BRK).expect("it goes on");
    assert_eq!(m.cpu.pc, HANDLER);
    assert!(read_report(&mut m).starts_with("stopped: `brk` was reached\n"));
}

#[test]
fn a_fault_without_a_handler_stops_the_machine() {
    assert_eq!(reason(run(&mut machine(&[]), &BRK)), Stop::Break);
    let mut m = with_fault_handler();
    set_long(&mut m, HANDLER_FAULT, 0);
    assert_eq!(reason(run(&mut m, &BRK)), Stop::Break);
    let mut m = with_fault_handler();
    set_long(&mut m, FAULT_STACK, 0);
    assert_eq!(reason(run(&mut m, &BRK)), Stop::Break);
    // A program has written over the record since.
    let mut m = with_fault_handler();
    put_stack(&mut m, RAM + 0x100, 0, 0, 0);
    let report = run(&mut m, &BRK).expect_err("should stop");
    assert_eq!((report.reason, report.cpu.pc), (Stop::Break, SCRATCH));
    assert_eq!(m.step(), Err(report), "a stopped machine stays stopped");
}

#[test]
fn a_line_that_cannot_be_drawn_is_one_fault() {
    let mut m = with_fault_handler();
    // Layer 0 shows colors from an address with nothing at it.
    let layers = 0xFF_0100;
    set_long(&mut m, layers + 4, 0x800_0000 + (4 << 20));
    set(&mut m, layers + 12, 640);
    set(&mut m, layers + 14, 480);
    set(&mut m, layers, 3);
    pass_until_fault(&mut m);
    assert_eq!((m.line(), m.cpu.pc), (1, HANDLER));
    // While it is handled, the next lines are no fault, and time goes on.
    pass_lines(&mut m, 3);
    assert_eq!(m.line(), 4);
    set(&mut m, FAULT_DONE, 1);
    pass_until_fault(&mut m);
    assert_eq!((m.line(), m.cpu.pc), (5, HANDLER));
    // Without a handler it stops the machine, as on the console.
    set(&mut m, FAULT_DONE, 1);
    set_long(&mut m, HANDLER_FAULT, 0);
    let stopped = std::iter::repeat_with(|| run(&mut m, &NOP)).find_map(Result::err).unwrap();
    assert!(matches!(stopped.reason, Stop::Video(VideoError::Range { .. })), "{stopped}");
}

fn pass_until_fault(m: &mut Machine<Station>) {
    let mut left = 2 * LINE_CYCLES;
    while m.cpu.pc != HANDLER {
        run(m, &NOP).unwrap_or_else(|report| panic!("{report}"));
        left -= 1;
        assert!(left > 0, "no fault came");
    }
}

fn press(key: u8, character: char) -> KeyEvent {
    KeyEvent { key, character: character as u16, ..KeyEvent::default() }
}

#[test]
fn keys_arrive_at_vertical_blank_in_order() {
    let mut m = machine(&[]);
    m.add_key(KeyEvent { modifiers: 1, ..press(4, 'A') });
    m.add_key(KeyEvent { action: Action::Repeat, ..press(4, 'a') });
    m.add_key(KeyEvent { action: Action::Release, modifiers: 0xFF, ..press(4, 'a') });
    m.add_key(press(0, 'é'));
    m.add_key(press(0xE1, '\0'));
    pass_lines(&mut m, VBLANK_LINE - 1);
    assert_eq!(get(&mut m, KEY_COUNT), 0);
    pass_lines(&mut m, 1);
    assert_eq!(get(&mut m, KEY_COUNT), 5);
    // A release types nothing, and there are only 4 modifiers.
    for (left, event) in
        (1..=5).rev().zip([[4, 0x41, 1], [0x4004, 0x61, 0], [0x8004, 0, 0xF], [0, 0xE9, 0], [0xE1, 0, 0]])
    {
        for _ in 0..2 {
            let now = [KEY_COUNT, KEY_CODE, KEY_CHAR, KEY_MODIFIERS].map(|address| get(&mut m, address));
            assert_eq!((now[0], [now[1], now[2], now[3]]), (left, event), "reading changes nothing");
        }
        set(&mut m, KEY_NEXT, 1);
    }
    assert_eq!([KEY_COUNT, KEY_CODE, KEY_CHAR, KEY_MODIFIERS].map(|address| get(&mut m, address)), [0; 4]);
    set(&mut m, KEY_NEXT, 1); // nothing is left to remove
    // Key 4 was let go, key 0 is none, and key $E1 is bit 1 of word 14.
    for word in 0..16 {
        assert_eq!(get(&mut m, KEYS_DOWN + word * 2), if word == 14 { 2 } else { 0 }, "word {word}");
    }
}

#[test]
fn only_64_events_wait() {
    let mut m = machine(&[]);
    for key in 1..=100 {
        m.add_key(press(key, '\0'));
    }
    pass_lines(&mut m, VBLANK_LINE);
    assert_eq!(get(&mut m, KEY_COUNT), 64);
    for _ in 1..64 {
        set(&mut m, KEY_NEXT, 1);
    }
    assert_eq!(get(&mut m, KEY_CODE), 64);
    // The keys are down even so. 100 is bit 4 of word 6.
    assert_eq!(get(&mut m, KEYS_DOWN + 12), 0b1_1111);
}

#[test]
fn keys_cause_an_interrupt() {
    let mut m = machine(&[]);
    poke(&mut m, RAM, &[&[0x50, 0x70, 1, 0][..], &RETI].concat()); // add r7, #1
    set_long(&mut m, HANDLER_KEYS, RAM);
    set(&mut m, INT_ENABLE, INT_KEYS);
    run(&mut m, &EI).unwrap();
    pass_lines(&mut m, FRAME_LINES);
    assert_eq!(m.cpu.r[7], 0, "nothing happened");
    m.add_key(press(4, 'a'));
    m.add_key(press(5, 'b'));
    pass_lines(&mut m, FRAME_LINES);
    assert_eq!(m.cpu.r[7], 1, "one for the frame");
}

#[test]
fn control_keys_type_the_same_in_every_browser() {
    let mut m = machine(&[]);
    for key in [40, 88, 41, 42, 43, 76] {
        m.add_key(press(key, '?'));
    }
    pass_lines(&mut m, VBLANK_LINE);
    for character in [10, 10, 27, 8, 9, 127] {
        assert_eq!(get(&mut m, KEY_CHAR), character);
        set(&mut m, KEY_NEXT, 1);
    }
}

#[test]
fn characters_have_their_keys_on_an_american_keyboard() {
    let keys = |text: &str| -> Vec<(u8, u8)> {
        text.chars()
            .map(|character| {
                let [down, up] = KeyEvent::typing(character);
                assert_eq!((down.action, up.action, down.key), (Action::Press, Action::Release, up.key));
                assert_eq!(down.character, character as u16);
                (down.key, down.modifiers)
            })
            .collect()
    };
    assert_eq!(keys("azAZ"), [(4, 0), (29, 0), (4, 1), (29, 1)]);
    assert_eq!(keys("190!()"), [(30, 0), (38, 0), (39, 0), (30, 1), (38, 1), (39, 1)]);
    assert_eq!(keys("\n\u{1B}\u{8}\t "), [(40, 0), (41, 0), (42, 0), (43, 0), (44, 0)]);
    assert_eq!(keys("-=[]\\;'`,./"), [45, 46, 47, 48, 49, 51, 52, 53, 54, 55, 56].map(|key| (key, 0)));
    assert_eq!(keys("_+{}|:\"~<>?"), [45, 46, 47, 48, 49, 51, 52, 53, 54, 55, 56].map(|key| (key, 1)));
    assert_eq!(keys("é"), [(0, 0)]);
}

/// Blocks that are all different.
fn blocks(count: usize) -> Vec<u8> {
    (0..count * BLOCK).map(|at| (at / BLOCK * 7 + at) as u8).collect()
}

const FAST: Speed = Speed { delay: 2, rate: 256 };

/// A machine with a disk of 4 blocks in port 2, that moves half a block on a line after 2 lines.
fn with_disk() -> Machine<Station> {
    let mut m = machine(&NOP);
    m.plug(1, Some(Device::new(Type::Disk, "Test", FAST, blocks(4))));
    m
}

/// Tell the device in port 2 what to do with memory at an address.
fn try_command(m: &mut Machine<Station>, command: u16, first: u32, address: u32, count: u16) -> Result<(), Report> {
    set_long(m, PORT_2 + DEVICE_BLOCK, first);
    set_long(m, PORT_2 + DEVICE_ADDRESS, address);
    set(m, PORT_2 + DEVICE_COUNT, count);
    try_set(m, PORT_2 + DEVICE_COMMAND, command)
}

#[test]
fn ports_say_what_is_in_them() {
    let mut m = with_disk();
    for offset in (0..22).step_by(2).chain((24..64).step_by(2)) {
        assert_eq!(get(&mut m, DEVICES + offset), 0, "port 1 is empty, at {offset}");
    }
    assert_eq!(get(&mut m, PORT_2 + DEVICE_TYPE), 1);
    assert_eq!(get(&mut m, PORT_2 + DEVICE_BUSY), 0);
    assert_eq!(get_long(&mut m, PORT_2 + DEVICE_BLOCKS), 4);
    assert_eq!(get(&mut m, PORT_2 + DEVICE_DELAY), 2);
    assert_eq!(get(&mut m, PORT_2 + DEVICE_RATE), 256);
    assert_eq!(get_long(&mut m, PORT_2 + DEVICE_NAME), u32::from_le_bytes(*b"Test"));
    assert_eq!(get(&mut m, PORT_2 + DEVICE_NAME + 4), 0);
    m.plug(1, None);
    assert_eq!(get(&mut m, PORT_2 + DEVICE_TYPE), 0);
    m.plug(3, Some(Device::cartridge(vec![1; 513])));
    assert_eq!(get(&mut m, PORT_2 + 2 * 64), 2);
    assert_eq!(get_long(&mut m, PORT_2 + 2 * 64 + DEVICE_BLOCKS), 2, "it is made longer to whole blocks");
}

#[test]
fn the_first_disk_has_40_megabytes() {
    let disk = Device::disk(vec![7]);
    assert_eq!((disk.data().len(), disk.data()[0], disk.data()[1]), (40 * 1024 * 1024, 7, 0));
}

#[test]
fn a_disk_reads_while_the_cpu_goes_on() {
    let mut m = with_disk();
    let to = RAM + 0x2000;
    let all = blocks(4);
    let read = |m: &Machine<Station>| (0..1024).map(|at| m.peek(to + at).unwrap()).collect::<Vec<_>>();
    try_command(&mut m, 1, 2, to, 2).unwrap();
    assert_eq!(get(&mut m, PORT_2 + DEVICE_BUSY), 1);
    // 2 lines of delay, then 2 lines for each block.
    pass_lines(&mut m, 3);
    assert_eq!(read(&m), [0; 1024]);
    pass_lines(&mut m, 1);
    assert_eq!(read(&m), [&all[1024..1536], &[0; 512]].concat());
    pass_lines(&mut m, 1);
    assert_eq!(get(&mut m, PORT_2 + DEVICE_BUSY), 1);
    pass_lines(&mut m, 1);
    assert_eq!(read(&m), all[1024..]);
    assert_eq!(get(&mut m, PORT_2 + DEVICE_BUSY), 0);
    assert_eq!(m.device_mut(1).unwrap().take_change(), None);
}

#[test]
fn a_disk_writes_and_says_what_changed() {
    let mut m = machine(&NOP);
    m.plug(1, Some(Device::new(Type::Disk, "Test", FAST, vec![0; 3 * PIECE])));
    poke(&mut m, RAM + 0x2000, &blocks(2));
    // One block at the end of the second piece and one at the start of the third.
    try_command(&mut m, 2, 255, RAM + 0x2000, 2).unwrap();
    pass_lines(&mut m, 6);
    let disk = m.device_mut(1).unwrap();
    assert_eq!(disk.data()[2 * PIECE - 512..][..1024], blocks(2));
    assert!(disk.data()[..2 * PIECE - 512].iter().all(|&byte| byte == 0));
    assert_eq!([disk.take_change(), disk.take_change(), disk.take_change()], [Some(1), Some(2), None]);
}

#[test]
fn a_device_interrupts_when_it_has_finished() {
    let mut m = with_disk();
    set_long(&mut m, HANDLER_DEVICES, START + 0x40);
    set(&mut m, INT_ENABLE, INT_DEVICES);
    try_command(&mut m, 1, 0, RAM + 0x2000, 1).unwrap();
    m.cpu.interrupts = true;
    pass_lines(&mut m, 3);
    assert_ne!(m.cpu.pc, START + 0x40);
    // `pass_lines` ends at the line that brings the interrupt.
    pass_lines(&mut m, 1);
    m.step().unwrap();
    assert_eq!(m.cpu.pc, START + 0x40);
}

#[test]
fn commands_that_make_no_sense_are_faults() {
    let device = |error| Stop::Device { port: 2, error };
    let (ram, m) = (RAM + 0x2000, with_disk());
    let fails = |m: &Machine<Station>, command, first, address, count| {
        let mut m = m.clone();
        let reason = reason(try_command(&mut m, command, first, address, count));
        assert_eq!(m.devices_busy(), [false; 4]);
        reason
    };
    let past = |first, end| device(DeviceError::PastEnd { first, end, blocks: 4 });
    assert_eq!(fails(&m, 1, 3, ram, 2), past(3, 5));
    assert_eq!(fails(&m, 1, u32::MAX, ram, 1), past(u32::MAX, 0x1_0000_0000));
    assert_eq!(fails(&m, 1, 0, ram, 0), device(DeviceError::NoBlocks));
    for address in [ram + 1, RAM_END - 512, 0, START, 0xD0_0000] {
        assert_eq!(fails(&m, 1, 0, address, 2), device(DeviceError::Memory(address)), "{address:X}");
    }
    let address = PORT_2 + DEVICE_COMMAND;
    for value in [0, 5] {
        assert_eq!(fails(&m, value, 0, ram, 1), Stop::BadValue { address, value });
    }
    let mut other = m.clone();
    other.plug(1, None);
    assert_eq!(fails(&other, 1, 0, ram, 1), device(DeviceError::Empty));
    other.plug(1, Some(Device::cartridge(blocks(4))));
    assert_eq!(fails(&other, 2, 0, ram, 1), device(DeviceError::OnlyReads));
    // Until it has finished, nothing about the command can change.
    let mut busy = m;
    try_command(&mut busy, 1, 0, ram, 1).unwrap();
    for offset in [DEVICE_COUNT, DEVICE_COMMAND] {
        assert_eq!(reason(try_set(&mut busy.clone(), PORT_2 + offset, 1)), device(DeviceError::Busy));
    }
    for offset in [DEVICE_BLOCK, DEVICE_ADDRESS] {
        assert_eq!(reason(try_set_long(&mut busy.clone(), PORT_2 + offset, 1)), device(DeviceError::Busy));
    }
}

/// A machine whose port 2 has the first model's network adapter, as number 1 of machines 0, 1 and 3.
fn with_network() -> Machine<Station> {
    let mut m = machine(&NOP);
    m.plug(1, Some(Device::network_adapter()));
    network(&mut m).join(Members { number: 1, present: 0b1011 });
    m
}

fn network(m: &mut Machine<Station>) -> &mut Network {
    m.device_mut(1).unwrap().network().unwrap()
}

fn message(machine: u16, bytes: &[u8]) -> Message {
    Message { machine, bytes: bytes.to_vec() }
}

/// What a program sees of the network: its number, who is there, bytes waiting, and from whom.
fn seen(m: &mut Machine<Station>) -> [u16; 4] {
    [NETWORK_NUMBER, NETWORK_PRESENT, NETWORK_WAITING, NETWORK_FROM].map(|offset| get(m, PORT_2 + offset))
}

/// Pass the input update at the start of vertical blank.
fn pass_update(m: &mut Machine<Station>) {
    let line = m.cycles() / LINE_CYCLES % FRAME_LINES;
    pass_lines(m, (VBLANK_LINE + FRAME_LINES - line - 1) % FRAME_LINES + 1);
}

#[test]
fn a_network_adapter_sends_messages() {
    let mut m = with_network();
    assert_eq!([DEVICE_TYPE, DEVICE_DELAY, DEVICE_RATE].map(|offset| get(&mut m, PORT_2 + offset)), [3, 1, 32]);
    assert_eq!(get_long(&mut m, PORT_2 + DEVICE_BLOCKS), 0);
    // An odd address is fine here.
    poke(&mut m, RAM + 0x2001, &[7; 33]);
    try_command(&mut m, 3, 0xFFFF, RAM + 0x2001, 33).unwrap();
    // 1 line of delay, then 32 bytes a line.
    pass_lines(&mut m, 2);
    assert_eq!((get(&mut m, PORT_2 + DEVICE_BUSY), network(&mut m).take_sent()), (1, None));
    pass_lines(&mut m, 1);
    assert_eq!(get(&mut m, PORT_2 + DEVICE_BUSY), 0);
    try_command(&mut m, 3, 3, RAM + 0x2001, 1).unwrap();
    pass_lines(&mut m, 2);
    assert_eq!(network(&mut m).take_sent(), Some(message(0xFFFF, &[7; 33])));
    assert_eq!(network(&mut m).take_sent(), Some(message(3, &[7])));
    assert_eq!(network(&mut m).take_sent(), None);
}

#[test]
fn a_network_adapter_receives_messages_with_the_input() {
    let mut m = with_network();
    network(&mut m).add(message(3, &[5; 40]));
    network(&mut m).add(message(0, &[6]));
    assert_eq!(seen(&mut m), [0; 4]);
    pass_update(&mut m);
    assert_eq!(seen(&mut m), [1, 0b1011, 40, 3]);
    // How many bytes come is up to the message, and not to `DEVICE_COUNT`.
    try_command(&mut m, 4, 0, RAM + 0x2001, 0).unwrap();
    pass_lines(&mut m, 2);
    assert_eq!((m.peek(RAM + 0x2001), seen(&mut m)), (Some(0), [1, 0b1011, 40, 3]));
    pass_lines(&mut m, 1);
    assert_eq!([0x2000, 0x2001, 0x2028, 0x2029].map(|at| m.peek(RAM + at).unwrap()), [0, 5, 5, 0]);
    assert_eq!(seen(&mut m), [1, 0b1011, 1, 0]);
    try_command(&mut m, 4, 0, RAM + 0x2000, 0).unwrap();
    pass_lines(&mut m, 2);
    assert_eq!((m.peek(RAM + 0x2000), seen(&mut m)), (Some(6), [1, 0b1011, 0, 0]));
}

#[test]
fn a_network_adapter_interrupts_when_something_is_new() {
    let mut m = with_network();
    set_long(&mut m, HANDLER_DEVICES, START + 0x40);
    set(&mut m, INT_ENABLE, INT_DEVICES);
    let mut interrupts = |change: &dyn Fn(&mut Network)| {
        change(network(&mut m));
        m.cpu.interrupts = false;
        pass_update(&mut m);
        m.cpu.interrupts = true;
        m.step().unwrap();
        m.cpu.pc == START + 0x40
    };
    assert!(interrupts(&|_| ()), "it has just joined");
    assert!(!interrupts(&|_| ()));
    assert!(interrupts(&|network| network.add(message(0, &[1]))));
    assert!(!interrupts(&|_| ()), "the message still waits, but is not new");
    assert!(interrupts(&|network| network.join(Members { number: 1, present: 0b11 })));
    assert!(interrupts(&|network| network.join(Members::default())), "the cable is out");
}

#[test]
fn an_adapter_holds_64_messages_and_the_others_wait() {
    let mut m = with_network();
    (0..70).for_each(|number| network(&mut m).add(message(0, &[number])));
    pass_update(&mut m);
    let mut receive = |count: usize| {
        for _ in 0..count {
            try_command(&mut m, 4, 0, RAM + 0x2000, 0).unwrap();
            pass_lines(&mut m, 2);
        }
        (m.peek(RAM + 0x2000).unwrap(), seen(&mut m)[2], network(&mut m).waiting())
    };
    assert_eq!(receive(63), (62, 1, 7));
    assert_eq!(receive(1), (63, 0, 6));
    pass_update(&mut m);
    assert_eq!(seen(&mut m)[2], 1);
}

#[test]
fn network_commands_that_make_no_sense_are_faults() {
    let (ram, mut m) = (RAM + 0x2000, with_network());
    let fails = |m: &Machine<Station>, command, to, address, count| match reason(try_command(
        &mut m.clone(),
        command,
        to,
        address,
        count,
    )) {
        Stop::Device { port: 2, error } => error,
        other => panic!("{other}"),
    };
    assert_eq!(fails(&m, 1, 0, ram, 1), DeviceError::WrongCommand { network: true });
    assert_eq!(fails(&m, 3, 0, ram, 0), DeviceError::MessageSize(0));
    assert_eq!(fails(&m, 3, 0, ram, 257), DeviceError::MessageSize(257));
    assert_eq!(fails(&m, 3, 4, ram, 1), DeviceError::NoSuchMachine(4));
    assert_eq!(fails(&m, 3, 0, RAM_END - 1, 2), DeviceError::Memory(RAM_END - 1));
    assert_eq!(fails(&m, 4, 0, ram, 0), DeviceError::NoMessage);
    network(&mut m).add(message(0, &[1, 2]));
    assert_eq!(fails(&m, 4, 0, ram, 0), DeviceError::NoMessage, "it is not there before the input update");
    pass_update(&mut m);
    assert_eq!(fails(&m, 4, 0, RAM_END - 1, 0), DeviceError::Memory(RAM_END - 1));
    let address = PORT_2 + NETWORK_WAITING;
    assert_eq!(reason(try_set(&mut m, address, 0)), Stop::ReadOnly(address));
    // Neither do disks know its commands.
    for command in [3, 4] {
        assert_eq!(fails(&with_disk(), command, 0, ram, 1), DeviceError::WrongCommand { network: false });
    }
}

#[test]
fn switched_off_a_network_adapter_forgets_its_messages_but_not_the_cable() {
    let mut m = with_network();
    network(&mut m).add(message(0, &[1]));
    pass_update(&mut m);
    try_command(&mut m, 3, 0, RAM, 1).unwrap();
    pass_lines(&mut m, 2);
    m.restart();
    assert_eq!((seen(&mut m), network(&mut m).take_sent()), ([0; 4], None));
    pass_update(&mut m);
    assert_eq!(seen(&mut m), [1, 0b1011, 0, 0]);
}

#[test]
fn a_program_can_hand_over_to_a_cartridge() {
    let mut m = with_disk();
    m.plug(1, Some(Device::cartridge(vec![1; 1000])));
    assert_eq!(m.take_hand_over(), None);
    for (value, enlarged) in [(2, false), (0x102, true)] {
        set(&mut m, HAND_OVER, value);
        assert_eq!(m.take_hand_over(), Some(HandOver { port: 1, enlarged }));
        assert_eq!(m.take_hand_over(), None);
    }
    for value in [0, 5, 0x100, 0x202, 0x8002] {
        let expected = Stop::BadValue { address: HAND_OVER, value };
        assert_eq!(reason(try_set(&mut m.clone(), HAND_OVER, value)), expected);
    }
    // A disk is in port 1, and nothing in port 3.
    for port in [1, 3] {
        let expected = Stop::Device { port, error: DeviceError::NoCartridge };
        assert_eq!(reason(try_set(&mut m.clone(), HAND_OVER, port.into())), expected);
    }
    // Switched off, it forgets.
    set(&mut m, HAND_OVER, 2);
    m.restart();
    assert_eq!(m.take_hand_over(), None);
}

#[test]
fn the_clock_starts_from_the_hosts_and_the_settings_move_it() {
    let mut m = machine(&NOP);
    m.set_clock(1000);
    assert_eq!(get_long(&mut m, CLOCK), 1000);
    m.run_frames(59).unwrap_err(); // the ROM is one `nop`, then `brk`
    let mut m = machine(&with_address(0xC0, 0, START)); // jmp START
    m.set_clock(1000);
    m.run_frames(59).unwrap();
    assert_eq!(get_long(&mut m, CLOCK), 1000);
    m.cpu.pc = START;
    m.run_frames(1).unwrap();
    assert_eq!(get_long(&mut m, CLOCK), 1001);
    set_long(&mut m, SETTINGS, (-10_i32) as u32);
    assert_eq!(get_long(&mut m, CLOCK), 991);
}

#[test]
fn settings_are_kept_and_the_ports_stay_full_when_it_restarts() {
    let mut m = with_disk();
    m.set_clock(1000);
    set(&mut m, SETTINGS + 254, 0x1234);
    assert!(m.take_save_changed());
    assert_eq!(m.save()[254..], [0x34, 0x12]);
    assert_eq!(reason(try_set(&mut m.clone(), SETTINGS + 256, 1)), Stop::Unmapped(SETTINGS + 256));
    try_command(&mut m, 1, 0, RAM + 0x2000, 1).unwrap();
    m.restart();
    assert_eq!((m.cycles(), m.cpu.pc, m.save()[254]), (0, START, 0x34));
    assert_eq!(m.device(1).unwrap().data(), blocks(4));
    assert_eq!(m.devices_busy(), [false; 4]);
    assert_eq!(get_long(&mut m, CLOCK), 1000);
}
