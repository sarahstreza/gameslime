//! The link port: messages between consoles.

mod common;
use common::{boot, draw, get, poke, put, rom, run, try_set, try_set_long};
use slime_core2::link::LinkError;
use slime_core2::network::TO_ALL;
use slime_core2::{Machine, Members, Message, StateError, Stop};

const ADDRESS: u32 = 0xFF_0700;
const TO: u32 = ADDRESS + 4;
const SEND: u32 = ADDRESS + 6;
const RECEIVE: u32 = ADDRESS + 8;
const NUMBER: u32 = ADDRESS + 10;
const PRESENT: u32 = ADDRESS + 12;
const WAITING: u32 = ADDRESS + 14;
const FROM: u32 = ADDRESS + 16;
const RAM: u32 = 0x80_0000;
const RAM_END: u32 = 0x88_0000;

/// A machine whose cartridge uses the link port.
fn linked() -> Machine {
    let mut rom = rom(&[]);
    put(&mut rom, 0x40, &[2]);
    boot(rom)
}

fn message(machine: u16, bytes: &[u8]) -> Message {
    Message { machine, bytes: bytes.to_vec() }
}

/// What a program sees of the others: number, present, waiting and from.
fn seen(m: &mut Machine) -> [u16; 4] {
    [NUMBER, PRESENT, WAITING, FROM].map(|address| get(m, address))
}

fn state_of(m: &Machine) -> Vec<u8> {
    let mut state = vec![0; m.state_size()];
    m.save_state(&mut state).unwrap();
    state
}

#[test]
fn messages_go_out_and_come_in() {
    let mut m = linked();
    assert_eq!(seen(&mut m), [0; 4]);
    // Out of work RAM, at an odd address, and out of ROM.
    poke(&mut m, RAM + 0x11, b"hello");
    try_set_long(&mut m, ADDRESS, RAM + 0x11).unwrap();
    try_set(&mut m, TO, 2).unwrap();
    try_set(&mut m, SEND, 5).unwrap();
    try_set_long(&mut m, ADDRESS, 8).unwrap();
    try_set(&mut m, TO, 0xFFFF).unwrap();
    try_set(&mut m, SEND, 4).unwrap();
    assert_eq!([get(&mut m, ADDRESS), get(&mut m, ADDRESS + 2), get(&mut m, TO)], [8, 0, 0xFFFF]);
    let link = m.link().unwrap();
    assert_eq!(link.take_sent(), Some(message(2, b"hello")));
    assert_eq!(link.take_sent(), Some(message(TO_ALL as u16, b"SLIM")));
    assert_eq!(link.take_sent(), None);
    // What arrives is there from the next vertical blank.
    link.join(Members { number: 1, present: 0b111 });
    link.add(message(2, b"abc"));
    link.add(message(0, &[7; 256]));
    assert_eq!(seen(&mut m), [0; 4]);
    draw(&mut m).unwrap();
    assert_eq!(seen(&mut m), [1, 0b111, 3, 2]);
    try_set_long(&mut m, ADDRESS, RAM + 0x101).unwrap();
    try_set(&mut m, RECEIVE, 1).unwrap();
    assert_eq!([0x100, 0x101, 0x102, 0x103, 0x104].map(|at| m.peek(RAM + at).unwrap()), *b"\0abc\0");
    assert_eq!(seen(&mut m), [1, 0b111, 256, 0]);
    // The very end of work RAM is enough.
    try_set_long(&mut m, ADDRESS, RAM_END - 256).unwrap();
    try_set(&mut m, RECEIVE, 1).unwrap();
    assert_eq!(m.peek(RAM_END - 1), Some(7));
    assert_eq!(seen(&mut m), [1, 0b111, 0, 0]);
}

#[test]
fn a_message_takes_time() {
    let mut m = linked();
    try_set_long(&mut m, ADDRESS, RAM).unwrap();
    let mut cost = |address: u32, value: u16| {
        let before = m.cycles();
        try_set(&mut m, address, value).unwrap();
        m.cycles() - before
    };
    let other = cost(TO, 0);
    assert_eq!(cost(SEND, 1) - other, 10 + 1);
    assert_eq!(cost(SEND, 256) - other, 10 + 128);
    m.link().unwrap().add(message(1, &[0; 7]));
    draw(&mut m).unwrap();
    let before = m.cycles();
    try_set(&mut m, RECEIVE, 1).unwrap();
    assert_eq!(m.cycles() - before - other, 10 + 4);
}

#[test]
fn only_64_messages_are_held() {
    let mut m = linked();
    try_set_long(&mut m, ADDRESS, RAM).unwrap();
    for number in 0..66 {
        m.link().unwrap().add(message(3, &[number]));
    }
    let take = |m: &mut Machine, numbers: std::ops::Range<u8>| {
        draw(m).unwrap();
        for number in numbers {
            assert_eq!(seen(m)[2..], [1, 3]);
            try_set(m, RECEIVE, 1).unwrap();
            assert_eq!(m.peek(RAM), Some(number));
        }
        assert_eq!(seen(m)[2..], [0, 0]);
    };
    take(&mut m, 0..64);
    take(&mut m, 64..66);
}

#[test]
fn what_cannot_be_sent_or_received_stops() {
    let stop = |prepare: &dyn Fn(&mut Machine), address: u32, value: u16| {
        let mut m = linked();
        try_set_long(&mut m, ADDRESS, RAM).unwrap();
        prepare(&mut m);
        let reason = try_set(&mut m, address, value).unwrap_err().reason;
        assert_eq!(m.link().unwrap().take_sent(), None);
        reason
    };
    let at = |address: u32| move |m: &mut Machine| try_set_long(m, ADDRESS, address).unwrap();
    let arrived = |address: u32| {
        move |m: &mut Machine| {
            m.link().unwrap().add(message(1, b"four"));
            draw(m).unwrap();
            try_set_long(m, ADDRESS, address).unwrap();
        }
    };
    let bad = |address, value| Stop::BadValue { address, value };
    let memory = |address, size, receives| Stop::Link(LinkError::Memory { address, size, receives });
    assert_eq!(stop(&|_| (), SEND, 0), Stop::Link(LinkError::MessageSize(0)));
    assert_eq!(stop(&|_| (), SEND, 257), Stop::Link(LinkError::MessageSize(257)));
    assert_eq!(stop(&at(RAM_END - 4), SEND, 5), memory(RAM_END - 4, 5, false));
    assert_eq!(stop(&at(0x90_0000), SEND, 1), memory(0x90_0000, 1, false));
    assert_eq!(stop(&|_| (), RECEIVE, 1), Stop::Link(LinkError::NoMessage));
    assert_eq!(stop(&arrived(RAM), RECEIVE, 2), bad(RECEIVE, 2));
    for address in [0x100, RAM_END - 3, 0x90_0000, 0xC0_0000, u32::MAX] {
        assert_eq!(stop(&arrived(address), RECEIVE, 1), memory(address, 4, true));
    }
    assert_eq!(stop(&|_| (), TO, 4), bad(TO, 4));
    assert_eq!(stop(&|_| (), ADDRESS, 4), Stop::HalfOf("LINK_ADDRESS"));
    for address in [NUMBER, PRESENT, WAITING, FROM] {
        assert_eq!(stop(&|_| (), address, 0), Stop::ReadOnly(address));
    }
    assert_eq!(stop(&|_| (), FROM + 2, 0), Stop::Unmapped(FROM + 2));
    let text = memory(0x90_0000, 5, true).to_string();
    assert_eq!(
        text,
        "cannot use the link port: a message of 5 bytes does not fit in work RAM at $900000, its LINK_ADDRESS"
    );
}

#[test]
fn only_a_game_that_says_so_has_the_port() {
    let mut m = boot(rom(&[]));
    assert!(m.link().is_none());
    let undeclared = Stop::Link(LinkError::NotDeclared);
    assert_eq!(try_set(&mut m, TO, 0).unwrap_err().reason, undeclared);
    let mut m = boot(rom(&[]));
    assert_eq!(try_set_long(&mut m, ADDRESS, RAM).unwrap_err().reason, undeclared);
    let mut m = boot(rom(&[]));
    assert_eq!(run(&mut m, &[0x12, 0x00, 0x0C, 0x07, 0xFF, 0x00]).unwrap_err().reason, undeclared);
    assert!(undeclared.to_string().ends_with("add `.link` to its source"));
}

#[test]
fn a_state_has_what_the_game_sees_of_the_link() {
    let mut m = linked();
    try_set_long(&mut m, ADDRESS, RAM + 9).unwrap();
    try_set(&mut m, TO, 3).unwrap();
    let link = m.link().unwrap();
    link.join(Members { number: 1, present: 0b11 });
    link.add(message(0, b"first"));
    link.add(message(0, b"second"));
    draw(&mut m).unwrap();
    m.link().unwrap().add(message(0, b"later"));
    let state = state_of(&m);
    try_set(&mut m, RECEIVE, 1).unwrap();
    try_set(&mut m, RECEIVE, 1).unwrap();
    try_set(&mut m, TO, 0).unwrap();
    try_set(&mut m, SEND, 1).unwrap();
    m.load_state(&state).unwrap();
    assert!(state_of(&m) == state);
    assert_eq!([get(&mut m, ADDRESS), get(&mut m, TO)], [9, 3]);
    assert_eq!(m.link().unwrap().take_sent(), None);
    // What had not been seen is still on its way.
    for text in [&b"first"[..], b"second", b"later"] {
        assert_eq!(seen(&mut m), [1, 0b11, text.len() as u16, 0]);
        try_set(&mut m, RECEIVE, 1).unwrap();
        assert_eq!(m.peek(RAM + 9), Some(text[0]));
        draw(&mut m).unwrap();
    }
}

#[test]
fn a_state_with_a_link_that_cannot_be_is_refused() {
    let mut m = linked();
    try_set_long(&mut m, ADDRESS, 0x1234_5678).unwrap();
    m.link().unwrap().join(Members { number: 1, present: 0b11 });
    m.link().unwrap().add(message(2, b"abc"));
    draw(&mut m).unwrap();
    let good = state_of(&m);
    // The address, `LINK_TO`, the number, who is there, how many messages, then who sent the first and its size.
    let start = [0x78, 0x56, 0x34, 0x12, 0, 0, 1, 0, 3, 0, 1, 0, 2, 0, 3, 0, b'a', b'b', b'c', 0];
    let at = good.windows(start.len()).position(|bytes| bytes == start).unwrap();
    let load = |m: &mut Machine, offset: usize, value: u16| {
        let mut state = good.clone();
        state[at + offset..][..2].copy_from_slice(&value.to_le_bytes());
        m.load_state(&state)
    };
    for (offset, value) in
        [(4, 4), (4, 0xFFFE), (6, 4), (6, 2), (8, 0b1), (8, 0x13), (10, 65), (10, 2), (12, 4), (14, 0), (14, 257)]
    {
        assert!(matches!(load(&mut m, offset, value), Err(StateError::Damaged(_))), "{offset}: {value}");
        assert!(state_of(&m) == good, "a bad state changed something");
    }
    for (offset, value) in [(4, 0xFFFF), (6, 0), (8, 0b1010), (10, 0), (12, 3), (14, 256)] {
        load(&mut m, offset, value).unwrap();
    }
}
