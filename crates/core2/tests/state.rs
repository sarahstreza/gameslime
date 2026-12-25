//! Save states of a machine that has stopped, or that is told to go on elsewhere. The games in
//! `crates/consoles/tests` test the rest.

mod common;

use common::{get, idle, machine, set};
use slime_core2::input::Pad;
use slime_core2::{Machine, StateError};

fn state(m: &Machine) -> Vec<u8> {
    let mut state = vec![0xEE; m.state_size()];
    m.save_state(&mut state).unwrap();
    state
}

#[test]
fn a_stopped_machine_goes_on_from_an_earlier_state() {
    let mut m = machine(&[0x01, 0, 0x02, 0]); // nop, brk
    m.step().unwrap();
    let before = state(&m);
    let report = m.step().unwrap_err();
    assert_eq!(m.save_state(&mut before.clone()), Err(StateError::Stopped));
    m.load_state(&before).unwrap();
    assert!(state(&m) == before);
    assert_eq!(m.step().unwrap_err(), report);
}

#[test]
fn what_tools_have_is_not_in_a_state() {
    let mut m = machine(&[]);
    set(&mut m, 0xFF_000C, 65);
    let first = state(&m);
    m.set_pad(0, Some(Pad { held: 5, ..Pad::default() }));
    idle(&mut m, 1).unwrap();
    m.load_state(&first).unwrap();
    // The log is still there and the pad is still held, but there is no sound from before.
    assert_eq!(m.log(), [65]);
    assert!(m.take_samples().is_empty());
    assert_eq!(get(&mut m, 0xFF_0202), 0);
    idle(&mut m, 1).unwrap();
    assert_eq!(get(&mut m, 0xFF_0202), 5);
}

#[test]
fn a_changed_save_counts_as_written() {
    let mut m = machine(&[]);
    let zeros = state(&m);
    m.load_state(&zeros).unwrap();
    assert!(!m.take_save_changed());
    m.save_mut()[9] = 1;
    m.load_state(&zeros).unwrap();
    assert!(m.take_save_changed());
    assert_eq!(m.save()[9], 0);
}
