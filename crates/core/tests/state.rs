//! Save states of a machine that has stopped, or that is told to go on elsewhere. The games in
//! `crates/consoles/tests` test the rest.

mod common;

use common::{START, machine};
use slime_core::{Machine, StateError};

fn state(m: &Machine) -> Vec<u8> {
    let mut state = vec![0xEE; m.state_size()];
    m.save_state(&mut state).unwrap();
    state
}

#[test]
fn a_stopped_machine_goes_on_from_an_earlier_state() {
    let mut m = machine(&[0x01, 0x02]); // nop, brk
    m.step().unwrap();
    let before = state(&m);
    let report = m.step().unwrap_err();
    assert_eq!(m.save_state(&mut [0; 0x4_0000]), Err(StateError::Stopped));
    m.load_state(&before).unwrap();
    assert_eq!(state(&m), before);
    assert_eq!(m.step().unwrap_err(), report);
}

#[test]
fn what_tools_have_is_not_in_a_state() {
    // ld r0, [$FD02]; st [$FC88], r0; vsync; jmp back
    let mut m = machine(&[0x12, 0, 0x02, 0xFD, 0x15, 0, 0x88, 0xFC, 0x06, 0xA0, START as u8, 0]);
    let first = state(&m);
    m.set_pad(0, Some(5));
    m.run_frames(3).unwrap();
    assert_eq!(m.log(), [0, 5, 5, 5]);
    m.load_state(&first).unwrap();
    // The log goes on, the pad is still held, and there is no sound from before.
    assert!(m.take_samples().is_empty());
    m.run_frames(2).unwrap();
    assert_eq!(m.log(), [0, 5, 5, 5, 0, 5, 5]);
    assert_eq!(m.take_samples().len(), 1600);
}

#[test]
fn a_changed_save_counts_as_written() {
    let mut m = machine(&[0xA0, START as u8, 0]); // jmp to itself
    let zeros = state(&m);
    m.load_state(&zeros).unwrap();
    assert!(!m.take_save_changed());
    m.save_mut()[9] = 1;
    m.load_state(&zeros).unwrap();
    assert!(m.take_save_changed());
    assert_eq!(m.save()[9], 0);
}

#[test]
fn bytes_after_a_state_do_not_matter() {
    let m = machine(&[0x01]);
    let mut larger = vec![0xEE; m.state_size() + 9];
    m.save_state(&mut larger).unwrap();
    assert_eq!(larger[m.state_size()..], [0; 9]);
    larger[m.state_size()] = 1;
    m.clone().load_state(&larger).unwrap();
}
