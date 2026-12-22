//! Every instruction assembles to the bytes in the core's table.

mod common;
use common::{bytes, fragment_with};
use slime_core::isa::{self, Half, Tail};

#[test]
fn every_opcode_assembles_from_its_own_disassembly() {
    let mut count = 0;
    for op in isa::ops() {
        // The lowest, highest and a middle value for each operand.
        for (register, number) in [(0u8, [0u8, 0, 0]), (3, [0xFF, 0xFF, 0xFF]), (2, [0x12, 0x34, 0x56]), (7, [1, 2, 3])]
        {
            let mut encoded = vec![op.code];
            if let Some((hi, lo)) = op.form.regs {
                let pick = |half| match half {
                    Half::Zero => 0,
                    Half::R(_) => register,
                    Half::W(_) => register % 4,
                };
                encoded.push(pick(hi) << 4 | pick(lo));
            }
            let shift = ["shl", "shr", "sar", "rol", "ror"].iter().any(|name| op.name.starts_with(name));
            match op.form.tail {
                Tail::None => {}
                Tail::Byte if shift => encoded.push(number[0] % 8),
                Tail::Byte => encoded.push(number[0]),
                Tail::Word => encoded.extend(&number[..2]),
                Tail::BankWord => encoded.extend(number),
                Tail::Reg => encoded.push(register),
            }
            assert_eq!(encoded.len(), usize::from(op.size()));
            let mut padded = [0; 4];
            padded[..encoded.len()].copy_from_slice(&encoded);
            let text = isa::disassemble(padded).unwrap();
            // `ret` and `retf` belong in different kinds of routine.
            let actual = if op.name == "retf" {
                fragment_with(".bank 1\n.far routine: retf", &[]).unwrap().rom[0x4000..0x4001].to_vec()
            } else {
                bytes(&text, encoded.len())
            };
            assert_eq!(actual, encoded, "{text}");
            count += 1;
        }
    }
    assert_eq!(count, 95 * 4);
}

/// Assembled by hand from `games/hello.asm`, before there was an assembler.
#[test]
fn hello_world_matches_the_cartridge_made_by_hand() {
    let mut expected = vec![0; 0x4000];
    expected[..0x10].copy_from_slice(b"\x40\0\0\0\0\0\0\x80SLIM\x01\0\0\0");
    expected[0x18..0x1D].copy_from_slice(b"hello");
    expected[0x20..0x25].copy_from_slice(b"Hello");
    #[rustfmt::skip]
    let code = [
        0x21, 0x00, 0x5E, 0x00, // start:  movw w0, #message
        0xA2, 0x4B, 0x00,       //         call print
        0x06,                   // @loop:  vsync
        0xA0, 0x47, 0x00,       //         jmp  @loop
        0x13, 0x20,             // print:  ld   r2, [w0]
        0x38, 0x22,             //         test r2, r2
        0xB0, 0x5D, 0x00,       //         jeq  @done
        0x15, 0x02, 0x88, 0xFC, //         st   [LOG], r2
        0x80, 0x00, 0x01, 0x00, //         addw w0, #1
        0xA0, 0x4B, 0x00,       //         jmp  print
        0xA4,                   // @done:  ret
    ];
    expected[0x40..0x5E].copy_from_slice(&code);
    expected[0x5E..0x6B].copy_from_slice(b"Hello, world!");
    let source = include_str!("../../../games/hello.asm");
    assert!(common::build_with(source, &[]).unwrap().rom == expected);
}
