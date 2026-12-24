//! At least one test for every opcode.
//!
//! A case gives an instruction as text, its bytes, its cost and what it must
//! change, all written by hand rather than taken from the instruction table.
//! Everything else about the machine must stay the same: all registers, all
//! flags and memory.
//!
//! Registers start as `r0` = $A0A0, `r1` = $A1A1 and so on to `r15` = $AFAF.

mod common;

use common::{STACK, START, flags, machine, memory, poke, set_f, set_p};
use slime_core2::alu::Flags;
use slime_core2::machine::Sleep;
use slime_core2::{Machine, isa};

struct Case {
    text: &'static str,
    bytes: &'static [u8],
    cycles: u64,
    before: fn(&mut Machine),
    after: fn(&mut Machine),
    /// `None` runs the case twice, with all flags clear and all flags set.
    flags_before: Option<&'static str>,
    /// `None` means the flags must not change.
    flags_after: Option<&'static str>,
}

fn case(text: &'static str, bytes: &'static [u8], cycles: u64) -> Case {
    Case { text, bytes, cycles, before: |_| {}, after: |_| {}, flags_before: None, flags_after: None }
}

impl Case {
    fn before(self, before: fn(&mut Machine)) -> Case {
        Case { before, ..self }
    }
    fn after(self, after: fn(&mut Machine)) -> Case {
        Case { after, ..self }
    }
    fn given(self, flags: &'static str) -> Case {
        Case { flags_before: Some(flags), ..self }
    }
    fn flags(self, flags: &'static str) -> Case {
        Case { flags_after: Some(flags), ..self }
    }

    fn check(&self) {
        let mut bytes = [0; isa::LONGEST];
        bytes[..self.bytes.len()].copy_from_slice(self.bytes);
        assert_eq!(isa::disassemble(bytes).as_deref(), Ok(self.text));
        match self.flags_before {
            Some(given) => self.run(flags(given)),
            None => ["", "ZCNV"].map(flags).into_iter().for_each(|given| self.run(given)),
        }
    }

    fn run(&self, given: Flags) {
        let context = format!("{} with {given:?}", self.text);
        let mut m = machine(self.bytes);
        m.cpu.flags = given;
        (self.before)(&mut m);

        let mut expected = m.clone();
        expected.cpu.pc = START + self.bytes.len() as u32;
        expected.cpu.flags = self.flags_after.map_or(given, flags);
        (self.after)(&mut expected);

        m.step().unwrap_or_else(|report| panic!("{context}: {report}"));
        assert_eq!(m.cpu, expected.cpu, "{context}\ngot  {}\nwant {}", m.cpu, expected.cpu);
        assert_eq!(m.cycles(), self.cycles, "{context}: cycles");
        assert!(memory(&m) == memory(&expected), "{context}: memory");
    }
}

fn system() -> Vec<Case> {
    vec![
        case("nop", &[0x01, 0], 1),
        case("ei", &[0x03, 0], 1).after(|m| m.cpu.interrupts = true),
        case("di", &[0x04, 0], 1).before(|m| m.cpu.interrupts = true).after(|m| m.cpu.interrupts = false),
        case("vsync", &[0x06, 0], 1).after(|m| m.cpu.sleep = Sleep::UntilVblank),
    ]
}

fn moves_16() -> Vec<Case> {
    vec![
        case("mov r2, r9", &[0x10, 0x29], 1).after(|m| m.cpu.r[2] = 0xA9A9),
        case("mov r15, #$1234", &[0x11, 0xF0, 0x34, 0x12], 2).after(|m| m.cpu.r[15] = 0x1234),
        case("ldw r3, [$800124]", &[0x12, 0x30, 0x24, 0x01, 0x80, 0], 4)
            .before(|m| poke(m, 0x80_0124, &[0x34, 0x12]))
            .after(|m| m.cpu.r[3] = 0x1234),
        // ROM can be read: this loads the instruction's own first word.
        case("ldw r0, [$000080]", &[0x12, 0, 0x80, 0, 0, 0], 4).after(|m| m.cpu.r[0] = 0x0012),
        // The destination may be half of the pointer.
        case("ldw r6, [p3]", &[0x13, 0x63], 2)
            .before(|m| {
                set_p(m, 3, 0x90_0100);
                poke(m, 0x90_0100, &[0x34, 0x12]);
            })
            .after(|m| m.cpu.r[6] = 0x1234),
        case("ldw r1, [p3+300]", &[0x14, 0x13, 0x2C, 0x01], 3)
            .before(|m| {
                set_p(m, 3, 0x80_0010);
                poke(m, 0x80_013C, &[0x34, 0x12]);
            })
            .after(|m| m.cpu.r[1] = 0x1234),
        case("ldw r1, [p3-2]", &[0x14, 0x13, 0xFE, 0xFF], 3)
            .before(|m| {
                set_p(m, 3, 0xD0_0010);
                poke(m, 0xD0_000E, &[0x34, 0x12]);
            })
            .after(|m| m.cpu.r[1] = 0x1234),
        case("stw [$800124], r4", &[0x15, 0x04, 0x24, 0x01, 0x80, 0], 4)
            .before(|m| m.cpu.r[4] = 0x1234)
            .after(|m| poke(m, 0x80_0124, &[0x34, 0x12])),
        case("stw [p1], r4", &[0x16, 0x14], 2)
            .before(|m| set_p(m, 1, 0xC0_0100))
            .after(|m| poke(m, 0xC0_0100, &[0xA4, 0xA4])),
        case("stw [p1+6], r4", &[0x17, 0x14, 0x06, 0], 3)
            .before(|m| set_p(m, 1, 0xD0_4000))
            .after(|m| poke(m, 0xD0_4006, &[0xA4, 0xA4])),
        case("push r12", &[0x18, 0x0C], 2).before(|m| m.cpu.r[12] = 0x1234).after(|m| {
            m.cpu.sp = STACK - 2;
            poke(m, STACK - 2, &[0x34, 0x12]);
        }),
        case("pop r12", &[0x19, 0xC0], 2)
            .before(|m| {
                m.cpu.sp = STACK - 2;
                poke(m, STACK - 2, &[0x34, 0x12]);
            })
            .after(|m| {
                m.cpu.sp = STACK;
                m.cpu.r[12] = 0x1234;
            }),
        case("ext p1, r5", &[0x1A, 0x15], 1).after(|m| set_p(m, 1, 0x0000_A5A5)),
        case("exts p1, r5", &[0x1B, 0x15], 1).after(|m| set_p(m, 1, 0xFFFF_A5A5)),
        case("exts p1, r5", &[0x1B, 0x15], 1).before(|m| m.cpu.r[5] = 0x7FFF).after(|m| set_p(m, 1, 0x7FFF)),
        // The source may be half of the destination.
        case("exts p2, r5", &[0x1B, 0x25], 1).after(|m| set_p(m, 2, 0xFFFF_A5A5)),
    ]
}

fn bytes() -> Vec<Case> {
    vec![
        // Odd addresses are fine for bytes.
        case("ldb r2, [$800123]", &[0x20, 0x20, 0x23, 0x01, 0x80, 0], 4)
            .before(|m| poke(m, 0x80_0123, &[0xF0]))
            .after(|m| m.cpu.r[2] = 0x00F0),
        case("ldb r2, [p4]", &[0x21, 0x24], 2)
            .before(|m| {
                set_p(m, 4, 0x80_0123);
                poke(m, 0x80_0123, &[0xF0]);
            })
            .after(|m| m.cpu.r[2] = 0x00F0),
        case("ldb r2, [p4-1]", &[0x22, 0x24, 0xFF, 0xFF], 3)
            .before(|m| {
                set_p(m, 4, 0x80_0124);
                poke(m, 0x80_0123, &[0xF0]);
            })
            .after(|m| m.cpu.r[2] = 0x00F0),
        case("ldbs r2, [$800123]", &[0x23, 0x20, 0x23, 0x01, 0x80, 0], 4)
            .before(|m| poke(m, 0x80_0123, &[0xF0]))
            .after(|m| m.cpu.r[2] = 0xFFF0),
        case("ldbs r2, [p4]", &[0x24, 0x24], 2)
            .before(|m| {
                set_p(m, 4, 0x80_0123);
                poke(m, 0x80_0123, &[0x7F]);
            })
            .after(|m| m.cpu.r[2] = 0x007F),
        case("ldbs r2, [p4+5]", &[0x25, 0x24, 5, 0], 3)
            .before(|m| {
                set_p(m, 4, 0x80_0123);
                poke(m, 0x80_0128, &[0x80]);
            })
            .after(|m| m.cpu.r[2] = 0xFF80),
        case("stb [$800123], r4", &[0x26, 0x04, 0x23, 0x01, 0x80, 0], 4)
            .before(|m| m.cpu.r[4] = 0x1234)
            .after(|m| poke(m, 0x80_0123, &[0x34])),
        case("stb [p1], r4", &[0x27, 0x14], 2)
            .before(|m| set_p(m, 1, 0x90_0123))
            .after(|m| poke(m, 0x90_0123, &[0xA4])),
        case("stb [p1+5], r4", &[0x28, 0x14, 5, 0], 3)
            .before(|m| set_p(m, 1, 0xC0_0000))
            .after(|m| poke(m, 0xC0_0005, &[0xA4])),
    ]
}

fn moves_32() -> Vec<Case> {
    vec![
        case("movp p2, p1", &[0x30, 0x21], 1).after(|m| set_p(m, 2, 0xA3A3_A2A2)),
        case("movp p7, #$12345678", &[0x31, 0x70, 0x78, 0x56, 0x34, 0x12], 3)
            .after(|m| (m.cpu.r[14], m.cpu.r[15]) = (0x5678, 0x1234)),
        case("ldp p2, [$800122]", &[0x32, 0x20, 0x22, 0x01, 0x80, 0], 5)
            .before(|m| poke(m, 0x80_0122, &[0x78, 0x56, 0x34, 0x12]))
            .after(|m| set_p(m, 2, 0x1234_5678)),
        case("ldp p3, [p3]", &[0x33, 0x33], 3)
            .before(|m| {
                set_p(m, 3, 0x80_0122);
                poke(m, 0x80_0122, &[0x78, 0x56, 0x34, 0x12]);
            })
            .after(|m| set_p(m, 3, 0x1234_5678)),
        case("ldp p2, [p3+4]", &[0x34, 0x23, 4, 0], 4)
            .before(|m| {
                set_p(m, 3, 0x80_0122);
                poke(m, 0x80_0126, &[0x78, 0x56, 0x34, 0x12]);
            })
            .after(|m| set_p(m, 2, 0x1234_5678)),
        case("stp [$800122], p2", &[0x35, 0x02, 0x22, 0x01, 0x80, 0], 5)
            .before(|m| set_p(m, 2, 0x1234_5678))
            .after(|m| poke(m, 0x80_0122, &[0x78, 0x56, 0x34, 0x12])),
        case("stp [p3], p2", &[0x36, 0x32], 3)
            .before(|m| set_p(m, 3, 0x90_0000))
            .after(|m| poke(m, 0x90_0000, &[0xA4, 0xA4, 0xA5, 0xA5])),
        // The last pair of save RAM.
        case("stp [p3-4], p2", &[0x37, 0x32, 0xFC, 0xFF], 4)
            .before(|m| set_p(m, 3, 0xC0_8000))
            .after(|m| poke(m, 0xC0_7FFC, &[0xA4, 0xA4, 0xA5, 0xA5])),
        case("pushp p2", &[0x38, 0x02], 3).before(|m| set_p(m, 2, 0x1234_5678)).after(|m| {
            m.cpu.sp = STACK - 4;
            poke(m, STACK - 4, &[0x78, 0x56, 0x34, 0x12]);
        }),
        case("popp p2", &[0x39, 0x20], 3)
            .before(|m| {
                m.cpu.sp = STACK - 4;
                poke(m, STACK - 4, &[0x78, 0x56, 0x34, 0x12]);
            })
            .after(|m| {
                m.cpu.sp = STACK;
                set_p(m, 2, 0x1234_5678);
            }),
    ]
}

fn arithmetic_16() -> Vec<Case> {
    vec![
        // $A2A2 + $A5A5 = $14847: carries, and two negatives give a positive.
        case("add r2, r5", &[0x40, 0x25], 1).flags("CV").after(|m| m.cpu.r[2] = 0x4847),
        case("adc r2, r5", &[0x41, 0x25], 1).given("C").flags("CV").after(|m| m.cpu.r[2] = 0x4848),
        case("adc r2, r5", &[0x41, 0x25], 1).given("ZNV").flags("CV").after(|m| m.cpu.r[2] = 0x4847),
        // $A2A2 - $A5A5 = -$303.
        case("sub r2, r5", &[0x42, 0x25], 1).flags("CN").after(|m| m.cpu.r[2] = 0xFCFD),
        case("sbc r2, r5", &[0x43, 0x25], 1).given("C").flags("CN").after(|m| m.cpu.r[2] = 0xFCFC),
        case("sbc r2, r5", &[0x43, 0x25], 1).given("").flags("CN").after(|m| m.cpu.r[2] = 0xFCFD),
        case("cmp r2, r5", &[0x44, 0x25], 1).flags("CN"),
        case("cmp r2, r2", &[0x44, 0x22], 1).flags("Z"),
        case("and r2, r5", &[0x45, 0x25], 1).flags("N").after(|m| m.cpu.r[2] = 0xA0A0),
        case("or r2, r5", &[0x46, 0x25], 1).flags("N").after(|m| m.cpu.r[2] = 0xA7A7),
        case("xor r2, r5", &[0x47, 0x25], 1).flags("").after(|m| m.cpu.r[2] = 0x0707),
        case("test r2, r5", &[0x48, 0x25], 1).flags("N"),
        // $A2A2 + $1234 = $B4D6.
        case("add r2, #$1234", &[0x50, 0x20, 0x34, 0x12], 2).flags("N").after(|m| m.cpu.r[2] = 0xB4D6),
        case("adc r2, #$1234", &[0x51, 0x20, 0x34, 0x12], 2).given("C").flags("N").after(|m| m.cpu.r[2] = 0xB4D7),
        // $A2A2 - $7000 = $32A2: a negative minus a positive gives a positive.
        case("sub r2, #$7000", &[0x52, 0x20, 0x00, 0x70], 2).flags("V").after(|m| m.cpu.r[2] = 0x32A2),
        case("sbc r2, #$7000", &[0x53, 0x20, 0x00, 0x70], 2).given("C").flags("V").after(|m| m.cpu.r[2] = 0x32A1),
        case("cmp r2, #$A2A2", &[0x54, 0x20, 0xA2, 0xA2], 2).flags("Z"),
        case("and r2, #$00FF", &[0x55, 0x20, 0xFF, 0x00], 2).flags("").after(|m| m.cpu.r[2] = 0x00A2),
        case("or r2, #$00FF", &[0x56, 0x20, 0xFF, 0x00], 2).flags("N").after(|m| m.cpu.r[2] = 0xA2FF),
        case("xor r2, #$FFFF", &[0x57, 0x20, 0xFF, 0xFF], 2).flags("").after(|m| m.cpu.r[2] = 0x5D5D),
        case("test r2, #$5D5D", &[0x58, 0x20, 0x5D, 0x5D], 2).flags("Z"),
    ]
}

fn shifts_16() -> Vec<Case> {
    // r2 = $A2A2 = 1010 0010 1010 0010.
    vec![
        case("shl r2, r5", &[0x60, 0x25], 1).before(|m| m.cpu.r[5] = 3).flags("C").after(|m| m.cpu.r[2] = 0x1510),
        case("shr r2, r5", &[0x61, 0x25], 1).before(|m| m.cpu.r[5] = 2).flags("C").after(|m| m.cpu.r[2] = 0x28A8),
        case("sar r2, r5", &[0x62, 0x25], 1).before(|m| m.cpu.r[5] = 2).flags("CN").after(|m| m.cpu.r[2] = 0xE8A8),
        case("rol r2, r5", &[0x63, 0x25], 1).before(|m| m.cpu.r[5] = 4).flags("").after(|m| m.cpu.r[2] = 0x2A2A),
        case("ror r2, r5", &[0x64, 0x25], 1).before(|m| m.cpu.r[5] = 2).flags("CN").after(|m| m.cpu.r[2] = 0xA8A8),
        // A shift by 0 clears the carry.
        case("shl r2, r5", &[0x60, 0x25], 1).before(|m| m.cpu.r[5] = 0).flags("N"),
        case("not r2", &[0x68, 0x20], 1).flags("").after(|m| m.cpu.r[2] = 0x5D5D),
        case("neg r2", &[0x69, 0x20], 1).flags("C").after(|m| m.cpu.r[2] = 0x5D5E),
        case("neg r2", &[0x69, 0x20], 1).before(|m| m.cpu.r[2] = 0x8000).flags("CNV"),
        case("shl r2, #15", &[0x70, 0x2F], 1).flags("CZ").after(|m| m.cpu.r[2] = 0),
        case("shr r2, #15", &[0x71, 0x2F], 1).flags("").after(|m| m.cpu.r[2] = 1),
        case("sar r2, #15", &[0x72, 0x2F], 1).flags("N").after(|m| m.cpu.r[2] = 0xFFFF),
        case("rol r2, #1", &[0x73, 0x21], 1).flags("C").after(|m| m.cpu.r[2] = 0x4545),
        case("ror r2, #1", &[0x74, 0x21], 1).flags("").after(|m| m.cpu.r[2] = 0x5151),
    ]
}

fn arithmetic_32() -> Vec<Case> {
    // p1 = $A3A3A2A2, p3 = $A7A7A6A6.
    vec![
        case("addp p1, p3", &[0x80, 0x13], 1).flags("CV").after(|m| set_p(m, 1, 0x4B4B_4948)),
        case("subp p1, p3", &[0x81, 0x13], 1).flags("CN").after(|m| set_p(m, 1, 0xFBFB_FBFC)),
        case("cmpp p1, p3", &[0x82, 0x13], 1).flags("CN"),
        case("addp p1, #$00000001", &[0x88, 0x10, 1, 0, 0, 0], 3).flags("N").after(|m| set_p(m, 1, 0xA3A3_A2A3)),
        case("addp p1, #$FFFFFFFF", &[0x88, 0x10, 0xFF, 0xFF, 0xFF, 0xFF], 3)
            .before(|m| set_p(m, 1, 1))
            .flags("ZC")
            .after(|m| set_p(m, 1, 0)),
        case("subp p1, #$70000000", &[0x89, 0x10, 0, 0, 0, 0x70], 3).flags("V").after(|m| set_p(m, 1, 0x33A3_A2A2)),
        case("cmpp p1, #$A3A3A2A2", &[0x8A, 0x10, 0xA2, 0xA2, 0xA3, 0xA3], 3).flags("Z"),
        case("shlp p1, r5", &[0x83, 0x15], 1)
            .before(|m| m.cpu.r[5] = 16)
            .flags("CN")
            .after(|m| set_p(m, 1, 0xA2A2_0000)),
        case("shrp p1, r5", &[0x84, 0x15], 1).before(|m| m.cpu.r[5] = 8).flags("C").after(|m| set_p(m, 1, 0x00A3_A3A2)),
        case("sarp p1, r5", &[0x85, 0x15], 1)
            .before(|m| m.cpu.r[5] = 8)
            .flags("CN")
            .after(|m| set_p(m, 1, 0xFFA3_A3A2)),
        case("negp p1", &[0x86, 0x10], 1).flags("C").after(|m| set_p(m, 1, 0x5C5C_5D5E)),
        case("negp p1", &[0x86, 0x10], 1).before(|m| set_p(m, 1, 0)).flags("Z"),
        case("shlp p1, #31", &[0x8B, 0x10, 31, 0], 2).flags("ZC").after(|m| set_p(m, 1, 0)),
        case("shrp p1, #31", &[0x8C, 0x10, 31, 0], 2).flags("").after(|m| set_p(m, 1, 1)),
        case("sarp p1, #31", &[0x8D, 0x10, 31, 0], 2).flags("N").after(|m| set_p(m, 1, 0xFFFF_FFFF)),
    ]
}

fn multiply_and_divide() -> Vec<Case> {
    vec![
        // 1,000 × 2,000 = 2,000,000 = $1E8480, which needs more than 16 bits.
        case("mul p0, r2, r3", &[0x90, 0x02, 3, 0], 4)
            .before(|m| (m.cpu.r[2], m.cpu.r[3]) = (1000, 2000))
            .flags("C")
            .after(|m| set_p(m, 0, 0x001E_8480)),
        case("mul p0, r2, r3", &[0x90, 0x02, 3, 0], 4)
            .before(|m| (m.cpu.r[2], m.cpu.r[3]) = (0xFFFF, 0xFFFF))
            .flags("CN")
            .after(|m| set_p(m, 0, 0xFFFE_0001)),
        case("muls p0, r2, r3", &[0x91, 0x02, 3, 0], 4)
            .before(|m| (m.cpu.r[2], m.cpu.r[3]) = (-3i16 as u16, 5))
            .flags("N")
            .after(|m| set_p(m, 0, -15i32 as u32)),
        case("muls p0, r2, r3", &[0x91, 0x02, 3, 0], 4)
            .before(|m| (m.cpu.r[2], m.cpu.r[3]) = (0x8000, 0x8000))
            .flags("C")
            .after(|m| set_p(m, 0, 0x4000_0000)),
        // 1.5 × -2.25 = -3.375, which is -$0360.
        case("mulq r0, r2, r3", &[0x92, 0x02, 3, 0], 4)
            .before(|m| (m.cpu.r[2], m.cpu.r[3]) = (0x0180, 0xFDC0))
            .flags("N")
            .after(|m| m.cpu.r[0] = 0xFCA0),
        // -1/256 × 0.5 rounds down to -1/256.
        case("mulq r0, r2, r3", &[0x92, 0x02, 3, 0], 4)
            .before(|m| (m.cpu.r[2], m.cpu.r[3]) = (0xFFFF, 0x0080))
            .flags("N")
            .after(|m| m.cpu.r[0] = 0xFFFF),
        // 100 × 2 = 200, which is too large for 8.8 and wraps to -56.
        case("mulq r0, r2, r3", &[0x92, 0x02, 3, 0], 4)
            .before(|m| (m.cpu.r[2], m.cpu.r[3]) = (0x6400, 0x0200))
            .flags("CN")
            .after(|m| m.cpu.r[0] = 0xC800),
        case("div p0, p1, r5", &[0x93, 0x01, 5, 0], 14)
            .before(|m| {
                set_p(m, 1, 1_000_000);
                m.cpu.r[5] = 7;
            })
            .flags("")
            .after(|m| set_p(m, 0, 142_857)),
        case("divs p0, p1, r5", &[0x94, 0x01, 5, 0], 14)
            .before(|m| {
                set_p(m, 1, -1_000_000i32 as u32);
                m.cpu.r[5] = 7;
            })
            .flags("N")
            .after(|m| set_p(m, 0, -142_857i32 as u32)),
        case("mod r0, p1, r5", &[0x95, 0x01, 5, 0], 14)
            .before(|m| {
                set_p(m, 1, 1_000_000);
                m.cpu.r[5] = 0xFFFF;
            })
            .flags("")
            // 1,000,000 = 15 × 65,535 + 16,975.
            .after(|m| m.cpu.r[0] = 16_975),
        case("mods r0, p1, r5", &[0x96, 0x01, 5, 0], 14)
            .before(|m| {
                set_p(m, 1, -1_000_001i32 as u32);
                m.cpu.r[5] = 7;
            })
            .flags("N")
            // 1,000,001 = 7 × 142,857 + 2. The remainder has the sign of the first number.
            .after(|m| m.cpu.r[0] = -2i16 as u16),
        // The one signed division that does not fit has a remainder.
        case("mods r0, p1, r5", &[0x96, 0x01, 5, 0], 14)
            .before(|m| {
                set_p(m, 1, 0x8000_0000);
                m.cpu.r[5] = 0xFFFF;
            })
            .flags("Z")
            .after(|m| m.cpu.r[0] = 0),
    ]
}

fn floating_point() -> Vec<Case> {
    let two = |m: &mut Machine| {
        set_f(m, 1, 6.0);
        set_f(m, 3, -1.5);
    };
    vec![
        case("addf p1, p3", &[0xA0, 0x13], 4).before(two).flags("").after(|m| set_f(m, 1, 4.5)),
        case("subf p1, p3", &[0xA1, 0x13], 4).before(two).flags("").after(|m| set_f(m, 1, 7.5)),
        case("mulf p1, p3", &[0xA2, 0x13], 4).before(two).flags("N").after(|m| set_f(m, 1, -9.0)),
        case("divf p1, p3", &[0xA3, 0x13], 12).before(two).flags("N").after(|m| set_f(m, 1, -4.0)),
        case("cmpf p1, p3", &[0xA4, 0x13], 2).before(two).flags(""),
        case("cmpf p3, p1", &[0xA4, 0x31], 2).before(two).flags("CN"),
        // Both zeros are equal, and neither counts as negative.
        case("cmpf p1, p3", &[0xA4, 0x13], 2)
            .before(|m| {
                set_f(m, 1, 0.0);
                set_f(m, 3, -0.0);
            })
            .flags("Z"),
        case("negf p1", &[0xA5, 0x10], 1).before(two).flags("N").after(|m| set_f(m, 1, -6.0)),
        case("negf p1", &[0xA5, 0x10], 1).before(|m| set_f(m, 1, 0.0)).flags("Z").after(|m| set_f(m, 1, -0.0)),
        case("absf p3", &[0xA6, 0x30], 1).before(two).flags("").after(|m| set_f(m, 3, 1.5)),
        case("sqrt p1, p3", &[0xA7, 0x13], 12).before(|m| set_f(m, 3, 2.25)).flags("").after(|m| set_f(m, 1, 1.5)),
        // An eighth of a turn, then a quarter.
        case("sin p1, r5", &[0xA8, 0x15], 8)
            .before(|m| m.cpu.r[5] = 0x2000)
            .flags("")
            .after(|m| set_p(m, 1, 0x3F35_04F3)),
        case("sin p1, r5", &[0xA8, 0x15], 8).before(|m| m.cpu.r[5] = 0xC000).flags("N").after(|m| set_f(m, 1, -1.0)),
        case("cos p1, r5", &[0xA9, 0x15], 8).before(|m| m.cpu.r[5] = 0).flags("").after(|m| set_f(m, 1, 1.0)),
        case("cos p1, r5", &[0xA9, 0x15], 8).before(|m| m.cpu.r[5] = 0x4000).flags("Z").after(|m| set_f(m, 1, 0.0)),
        // y = 6, x = -6: up and to the left, three eighths of a turn.
        case("atan2 r2, p1, p2", &[0xAA, 0x21, 2, 0], 21)
            .before(|m| {
                set_f(m, 1, 6.0);
                set_f(m, 2, -6.0);
            })
            .flags("")
            .after(|m| m.cpu.r[2] = 0x6000),
        case("atan2 r2, p1, p2", &[0xAA, 0x21, 2, 0], 21)
            .before(|m| {
                set_f(m, 1, 0.0);
                set_f(m, 2, 0.0);
            })
            .flags("Z")
            .after(|m| m.cpu.r[2] = 0),
        case("itof p1, p3", &[0xAB, 0x13], 2)
            .before(|m| set_p(m, 3, -3i32 as u32))
            .flags("N")
            .after(|m| set_f(m, 1, -3.0)),
        // 16,777,217 needs 25 bits, so it rounds to the even neighbor.
        case("itof p1, p3", &[0xAB, 0x13], 2)
            .before(|m| set_p(m, 3, 16_777_217))
            .flags("")
            .after(|m| set_f(m, 1, 16_777_216.0)),
        case("ftoi p1, p3", &[0xAC, 0x13], 2).before(two).flags("N").after(|m| set_p(m, 1, -1i32 as u32)),
        case("floor p1, p3", &[0xAD, 0x13], 2).before(two).flags("N").after(|m| set_p(m, 1, -2i32 as u32)),
        case("addf p1, #1.5", &[0xB0, 0x10, 0, 0, 0xC0, 0x3F], 6).before(two).flags("").after(|m| set_f(m, 1, 7.5)),
        case("subf p1, #1.5", &[0xB1, 0x10, 0, 0, 0xC0, 0x3F], 6).before(two).flags("").after(|m| set_f(m, 1, 4.5)),
        case("mulf p1, #1.5", &[0xB2, 0x10, 0, 0, 0xC0, 0x3F], 6).before(two).flags("").after(|m| set_f(m, 1, 9.0)),
        case("divf p1, #1.5", &[0xB3, 0x10, 0, 0, 0xC0, 0x3F], 14).before(two).flags("").after(|m| set_f(m, 1, 4.0)),
        case("cmpf p1, #6.0", &[0xB4, 0x10, 0, 0, 0xC0, 0x40], 4).before(two).flags("Z"),
        case("movf p1, #-1.5", &[0xB5, 0x10, 0, 0, 0xC0, 0xBF], 3).after(|m| set_f(m, 1, -1.5)),
    ]
}

fn jumps() -> Vec<Case> {
    fn pushed(m: &mut Machine, back: u8) {
        m.cpu.sp = STACK - 4;
        poke(m, STACK - 4, &[back, 0, 0, 0]);
    }
    vec![
        case("jmp $001234", &[0xC0, 0, 0x34, 0x12, 0, 0], 3).after(|m| m.cpu.pc = 0x1234),
        // Code can run from work RAM.
        case("jmp p4", &[0xC1, 0x04], 1).before(|m| set_p(m, 4, 0x80_0100)).after(|m| m.cpu.pc = 0x80_0100),
        case("call $001234", &[0xC2, 0, 0x34, 0x12, 0, 0], 5).after(|m| {
            m.cpu.pc = 0x1234;
            pushed(m, 0x86);
        }),
        case("call p4", &[0xC3, 0x04], 3).before(|m| set_p(m, 4, 0x1234)).after(|m| {
            m.cpu.pc = 0x1234;
            pushed(m, 0x82);
        }),
        case("ret", &[0xC4, 0], 3)
            .before(|m| {
                m.cpu.sp = STACK - 4;
                poke(m, STACK - 4, &[0x34, 0x12, 0, 0]);
            })
            .after(|m| {
                m.cpu.sp = STACK;
                m.cpu.pc = 0x1234;
            }),
        // Flags with N, V and I, then the address.
        case("reti", &[0xC5, 0], 4)
            .before(|m| {
                m.cpu.sp = STACK - 6;
                poke(m, STACK - 6, &[0x1C, 0, 0x34, 0x12, 0, 0]);
            })
            .flags("NV")
            .after(|m| {
                m.cpu.sp = STACK;
                m.cpu.pc = 0x1234;
                m.cpu.interrupts = true;
            }),
    ]
}

#[test]
fn every_instruction_does_only_what_it_should() {
    let cases = [
        system(),
        moves_16(),
        bytes(),
        moves_32(),
        arithmetic_16(),
        shifts_16(),
        arithmetic_32(),
        multiply_and_divide(),
        floating_point(),
        jumps(),
    ]
    .into_iter()
    .flatten()
    .collect::<Vec<_>>();
    cases.iter().for_each(Case::check);
    // `brk` is in tests/stops.rs, `wait` is in tests/time.rs, and the branches are below.
    let elsewhere = |op: &isa::Op| ["brk", "wait"].contains(&op.name) || (0xD0..=0xD9).contains(&op.code);
    for op in isa::ops().filter(|op| !elsewhere(op)) {
        assert!(cases.iter().any(|case| case.bytes[0] == op.code), "${:02X} {} has no test", op.code, op.name);
    }
}

#[test]
fn branches_follow_their_conditions() {
    // The flags left by comparing a with b, and which branches are then taken.
    let compared = [
        (5u16, 5u16, "jeq jleu jgeu jles jges"),
        (3, 5, "jne jltu jleu jlts jles"),
        (5, 3, "jne jgtu jgeu jgts jges"),
        (0xFFFF, 1, "jne jgtu jgeu jlts jles"), // -1 and 1
        (1, 0xFFFF, "jne jltu jleu jgts jges"),
        (0x8000, 0x7FFF, "jne jgtu jgeu jlts jles"), // overflows
        (0x7FFF, 0x8000, "jne jltu jleu jgts jges"),
    ];
    let names = ["jeq", "jne", "jltu", "jleu", "jgtu", "jgeu", "jlts", "jles", "jgts", "jges"];
    for (a, b, taken) in compared {
        for (code, name) in (0xD0..).zip(names) {
            let mut m = machine(&[0x44, 0x01, code, 0, 0x34, 0x12, 0, 0]);
            (m.cpu.r[0], m.cpu.r[1]) = (a, b);
            m.step().unwrap();
            let before = m.clone();
            assert_eq!(isa::lookup(code).unwrap().name, name);
            m.step().unwrap();
            let target = if taken.contains(name) { 0x1234 } else { START + 8 };
            assert_eq!(m.cpu.pc, target, "{name} after comparing {a:04X} with {b:04X}");
            assert_eq!(m.cycles(), before.cycles() + 3);
            assert_eq!((m.cpu.r, m.cpu.flags, m.cpu.sp), (before.cpu.r, before.cpu.flags, before.cpu.sp));
        }
    }
}

#[test]
fn both_kinds_of_branch_work_after_comparing_floating_point_numbers() {
    for (a, b, taken) in [
        (1.5, 1.5, "jeq jleu jgeu jles jges"),
        (-2.0, 1.0, "jne jltu jleu jlts jles"),
        (1.0, -2.0, "jne jgtu jgeu jgts jges"),
        (-f32::MAX, f32::MAX, "jne jltu jleu jlts jles"),
    ] {
        for code in 0xD0..=0xD9 {
            let mut m = machine(&[0xA4, 0x01, code, 0, 0x34, 0x12, 0, 0]);
            set_f(&mut m, 0, a);
            set_f(&mut m, 1, b);
            m.step().unwrap();
            m.step().unwrap();
            let name = isa::lookup(code).unwrap().name;
            assert_eq!(m.cpu.pc == 0x1234, taken.contains(name), "{name} after comparing {a} with {b}");
        }
    }
}
