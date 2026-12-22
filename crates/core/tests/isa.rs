//! The instruction table is consistent with itself.

use slime_core::isa::{self, DecodeError};

#[test]
fn there_are_95_opcodes_and_empty_memory_is_illegal() {
    assert_eq!(isa::ops().count(), 95);
    assert!(isa::lookup(0x00).is_none());
    assert!(isa::lookup(0xFF).is_none());
}

#[test]
fn every_example_has_its_own_opcode_and_length() {
    for op in isa::ops() {
        assert_eq!(op.example[0], op.code, "{}", op.name);
        assert_eq!(op.example.len(), op.size() as usize, "{}", op.name);
        assert!(op.size() <= 4);
    }
}

#[test]
fn registers_that_do_not_exist_are_rejected() {
    for (bytes, bad) in [
        ([0x10, 0x81, 0, 0], 0x81),    // mov: rD is 8
        ([0x10, 0x18, 0, 0], 0x18),    // mov: rS is 8
        ([0x11, 0x12, 0, 0], 0x12),    // mov rD, #n: the high half must be 0
        ([0x13, 0x04, 0, 0], 0x04),    // ld: wP is 4
        ([0x90, 0x02, 0x08, 0], 0x08), // mul: rB is 8
    ] {
        assert_eq!(isa::decode(bytes), Err(DecodeError::IllegalRegister(bad)));
    }
}
