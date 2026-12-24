//! The instruction table is consistent with itself.

use slime_core2::isa::{self, DecodeError};

#[test]
fn there_are_123_opcodes_and_empty_memory_is_illegal() {
    assert_eq!(isa::ops().count(), 123);
    assert!(isa::lookup(0x00).is_none());
    assert!(isa::lookup(0xFF).is_none());
}

#[test]
fn every_example_has_its_own_opcode_and_length() {
    for op in isa::ops() {
        assert_eq!(op.example[0], op.code, "{}", op.name);
        assert_eq!(op.example.len(), op.size() as usize, "{}", op.name);
        assert!(op.example.len() <= isa::LONGEST);
        let mut bytes = [0; isa::LONGEST];
        bytes[..op.example.len()].copy_from_slice(op.example);
        assert!(isa::disassemble(bytes).is_ok(), "{}", op.name);
    }
}

#[test]
fn registers_that_do_not_exist_are_rejected() {
    for (bytes, bad) in [
        ([0x01, 0x01, 0, 0, 0, 0], DecodeError::IllegalRegister(0x01)), // nop has no registers
        ([0x11, 0x21, 0, 0, 0, 0], DecodeError::IllegalRegister(0x21)), // mov rD, #nn: the low half must be 0
        ([0x13, 0x08, 0, 0, 0, 0], DecodeError::IllegalRegister(0x08)), // ldw: pP is 8
        ([0x30, 0x80, 0, 0, 0, 0], DecodeError::IllegalRegister(0x80)), // movp: pD is 8
        ([0x90, 0x0F, 16, 0, 0, 0], DecodeError::IllegalThird(16)),     // mul: rB is 16
        ([0x90, 0x0F, 0, 1, 0, 0], DecodeError::IllegalThird(256)),     // the high byte counts too
        ([0xAA, 0xF7, 8, 0, 0, 0], DecodeError::IllegalThird(8)),       // atan2: pB is 8
    ] {
        assert_eq!(isa::decode(bytes), Err(bad));
    }
}
