//! At least one test for every opcode.
//!
//! A case gives an instruction as text, its bytes, its cost and what it must
//! change, all written by hand rather than taken from the instruction table.
//! Everything else about the machine must stay the same: all registers, all
//! flags and all memory.

mod common;

use common::{START, machine, poke, set_w};
use slime_core::alu::Flags;
use slime_core::machine::Sleep;
use slime_core::{Machine, isa};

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
        let mut bytes = [0; 4];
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
        m.cpu.r = [0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5, 0xA6, 0xA7];
        m.cpu.flags = given;
        (self.before)(&mut m);

        let mut expected = m.clone();
        expected.cpu.pc = START + self.bytes.len() as u16;
        expected.cpu.flags = self.flags_after.map_or(given, flags);
        (self.after)(&mut expected);

        m.step().unwrap_or_else(|report| panic!("{context}: {report}"));
        assert_eq!(m.cpu, expected.cpu, "{context}");
        assert_eq!(m.cycles(), self.cycles, "{context}: cycles");
        for address in 0x8000..0xFC00 {
            assert_eq!(m.peek(address), expected.peek(address), "{context}: memory at ${address:04X}");
        }
    }
}

fn flags(set: &str) -> Flags {
    Flags { z: set.contains('Z'), c: set.contains('C'), n: set.contains('N'), v: set.contains('V') }
}

fn check_all(cases: &[Case]) {
    cases.iter().for_each(Case::check);
}

fn system() -> Vec<Case> {
    vec![
        case("nop", &[0x01], 1),
        case("ei", &[0x03], 1).after(|m| m.cpu.interrupts = true),
        case("di", &[0x04], 1).before(|m| m.cpu.interrupts = true).after(|m| m.cpu.interrupts = false),
        case("vsync", &[0x06], 1).after(|m| m.cpu.sleep = Sleep::UntilVblank),
    ]
}

fn moves_8() -> Vec<Case> {
    vec![
        case("mov r2, r5", &[0x10, 0x25], 2).after(|m| m.cpu.r[2] = 0xA5),
        case("mov r7, #0", &[0x11, 0x07, 0x00], 3).after(|m| m.cpu.r[7] = 0),
        case("ld r3, [$8123]", &[0x12, 0x03, 0x23, 0x81], 5)
            .before(|m| poke(m, 0x8123, &[0x5A]))
            .after(|m| m.cpu.r[3] = 0x5A),
        case("ld r1, [w3]", &[0x13, 0x13], 3)
            .before(|m| {
                set_w(m, 3, 0x9000);
                poke(m, 0x9000, &[0x5A]);
            })
            .after(|m| m.cpu.r[1] = 0x5A),
        // The destination may be half of the pointer.
        case("ld r6, [w3+255]", &[0x14, 0x63, 0xFF], 4)
            .before(|m| {
                set_w(m, 3, 0x9001);
                poke(m, 0x9100, &[0x5A]);
            })
            .after(|m| m.cpu.r[6] = 0x5A),
        // ROM can be read: this loads the instruction's own opcode.
        case("ld r0, [$0040]", &[0x12, 0x00, 0x40, 0x00], 5).after(|m| m.cpu.r[0] = 0x12),
        case("st [$8123], r4", &[0x15, 0x04, 0x23, 0x81], 5).after(|m| poke(m, 0x8123, &[0xA4])),
        case("st [w1], r4", &[0x16, 0x14], 3).before(|m| set_w(m, 1, 0x9000)).after(|m| poke(m, 0x9000, &[0xA4])),
        case("st [w1+5], r4", &[0x17, 0x14, 0x05], 4)
            .before(|m| set_w(m, 1, 0x9000))
            .after(|m| poke(m, 0x9005, &[0xA4])),
        case("push r4", &[0x18, 0x04], 3).after(|m| {
            m.cpu.sp = 0xEFFF;
            poke(m, 0xEFFF, &[0xA4]);
        }),
        case("pop r4", &[0x19, 0x04], 3)
            .before(|m| {
                m.cpu.sp = 0xEFFF;
                poke(m, 0xEFFF, &[0x5A]);
            })
            .after(|m| {
                m.cpu.sp = 0xF000;
                m.cpu.r[4] = 0x5A;
            }),
        case("ext w1, r5", &[0x1A, 0x15], 2).after(|m| set_w(m, 1, 0x00A5)),
        case("exts w1, r5", &[0x1B, 0x15], 2).after(|m| set_w(m, 1, 0xFFA5)),
        case("exts w1, r5", &[0x1B, 0x15], 2).before(|m| m.cpu.r[5] = 0x7F).after(|m| set_w(m, 1, 0x007F)),
        // The source may be half of the destination.
        case("exts w2, r5", &[0x1B, 0x25], 2).after(|m| set_w(m, 2, 0xFFA5)),
    ]
}

fn moves_16() -> Vec<Case> {
    vec![
        case("movw w2, w1", &[0x20, 0x21], 2).after(|m| set_w(m, 2, 0xA3A2)),
        case("movw w3, #$1234", &[0x21, 0x03, 0x34, 0x12], 4).after(|m| {
            m.cpu.r[6] = 0x34;
            m.cpu.r[7] = 0x12;
        }),
        case("ldw w2, [$8123]", &[0x22, 0x02, 0x23, 0x81], 6)
            .before(|m| poke(m, 0x8123, &[0x34, 0x12]))
            .after(|m| set_w(m, 2, 0x1234)),
        // The destination may be the pointer.
        case("ldw w0, [w0]", &[0x23, 0x00], 4)
            .before(|m| {
                set_w(m, 0, 0x9000);
                poke(m, 0x9000, &[0x34, 0x12]);
            })
            .after(|m| set_w(m, 0, 0x1234)),
        case("ldw w2, [w3+5]", &[0x24, 0x23, 0x05], 5)
            .before(|m| {
                set_w(m, 3, 0x9000);
                poke(m, 0x9005, &[0x34, 0x12]);
            })
            .after(|m| set_w(m, 2, 0x1234)),
        case("stw [$8123], w2", &[0x25, 0x02, 0x23, 0x81], 6).after(|m| poke(m, 0x8123, &[0xA4, 0xA5])),
        case("stw [w3], w2", &[0x26, 0x32], 4)
            .before(|m| set_w(m, 3, 0x9000))
            .after(|m| poke(m, 0x9000, &[0xA4, 0xA5])),
        case("stw [w3+5], w2", &[0x27, 0x32, 0x05], 5)
            .before(|m| set_w(m, 3, 0x9000))
            .after(|m| poke(m, 0x9005, &[0xA4, 0xA5])),
        case("pushw w2", &[0x28, 0x02], 4).after(|m| {
            m.cpu.sp = 0xEFFE;
            poke(m, 0xEFFE, &[0xA4, 0xA5]);
        }),
        case("popw w2", &[0x29, 0x02], 4)
            .before(|m| {
                m.cpu.sp = 0xEFFE;
                poke(m, 0xEFFE, &[0x34, 0x12]);
            })
            .after(|m| {
                m.cpu.sp = 0xF000;
                set_w(m, 2, 0x1234);
            }),
    ]
}

fn arithmetic_8() -> Vec<Case> {
    vec![
        // Register and register. r2 holds $A2 and r5 holds $A5 unless changed.
        case("add r2, r5", &[0x30, 0x25], 2).flags("CV").after(|m| m.cpu.r[2] = 0x47),
        case("adc r2, r5", &[0x31, 0x25], 2).given("C").flags("CV").after(|m| m.cpu.r[2] = 0x48),
        case("adc r2, r5", &[0x31, 0x25], 2).given("").flags("CV").after(|m| m.cpu.r[2] = 0x47),
        case("sub r2, r5", &[0x32, 0x25], 2).flags("CN").after(|m| m.cpu.r[2] = 0xFD),
        case("sub r5, r2", &[0x32, 0x52], 2).flags("").after(|m| m.cpu.r[5] = 0x03),
        case("sbc r5, r2", &[0x33, 0x52], 2).given("C").flags("").after(|m| m.cpu.r[5] = 0x02),
        case("sbc r5, r2", &[0x33, 0x52], 2).given("").flags("").after(|m| m.cpu.r[5] = 0x03),
        case("cmp r2, r5", &[0x34, 0x25], 2).flags("CN"),
        case("cmp r2, r2", &[0x34, 0x22], 2).flags("Z"),
        case("and r2, r5", &[0x35, 0x25], 2).flags("N").after(|m| m.cpu.r[2] = 0xA0),
        case("or r2, r5", &[0x36, 0x25], 2).flags("N").after(|m| m.cpu.r[2] = 0xA7),
        case("xor r2, r5", &[0x37, 0x25], 2).flags("").after(|m| m.cpu.r[2] = 0x07),
        case("xor r2, r2", &[0x37, 0x22], 2).flags("Z").after(|m| m.cpu.r[2] = 0),
        case("test r2, r5", &[0x38, 0x25], 2).flags("N"),
        // Register and number.
        case("add r2, #94", &[0x40, 0x02, 94], 3).flags("ZC").after(|m| m.cpu.r[2] = 0),
        case("adc r2, #1", &[0x41, 0x02, 1], 3).given("C").flags("N").after(|m| m.cpu.r[2] = 0xA4),
        case("sub r2, #162", &[0x42, 0x02, 162], 3).flags("Z").after(|m| m.cpu.r[2] = 0),
        case("sbc r2, #162", &[0x43, 0x02, 162], 3).given("C").flags("CN").after(|m| m.cpu.r[2] = 0xFF),
        // -94 - 100 does not fit in a signed byte.
        case("cmp r2, #100", &[0x44, 0x02, 100], 3).flags("V"),
        case("and r2, #15", &[0x45, 0x02, 15], 3).flags("").after(|m| m.cpu.r[2] = 0x02),
        case("or r2, #1", &[0x46, 0x02, 1], 3).flags("N").after(|m| m.cpu.r[2] = 0xA3),
        case("xor r2, #255", &[0x47, 0x02, 255], 3).flags("").after(|m| m.cpu.r[2] = 0x5D),
        case("test r2, #1", &[0x48, 0x02, 1], 3).flags("Z"),
    ]
}

fn shifts_8() -> Vec<Case> {
    vec![
        // r2 is $A2 = 1010_0010. r5 is set to the count.
        case("shl r2, r5", &[0x50, 0x25], 2).before(|m| m.cpu.r[5] = 1).flags("C").after(|m| m.cpu.r[2] = 0b0100_0100),
        case("shr r2, r5", &[0x51, 0x25], 2).before(|m| m.cpu.r[5] = 2).flags("C").after(|m| m.cpu.r[2] = 0b0010_1000),
        case("sar r2, r5", &[0x52, 0x25], 2).before(|m| m.cpu.r[5] = 2).flags("CN").after(|m| m.cpu.r[2] = 0b1110_1000),
        case("rol r2, r5", &[0x53, 0x25], 2).before(|m| m.cpu.r[5] = 3).flags("C").after(|m| m.cpu.r[2] = 0b0001_0101),
        case("ror r2, r5", &[0x54, 0x25], 2).before(|m| m.cpu.r[5] = 2).flags("CN").after(|m| m.cpu.r[2] = 0b1010_1000),
        case("not r2", &[0x58, 0x02], 2).flags("").after(|m| m.cpu.r[2] = 0x5D),
        case("neg r2", &[0x59, 0x02], 2).flags("C").after(|m| m.cpu.r[2] = 0x5E),
        case("neg r2", &[0x59, 0x02], 2).before(|m| m.cpu.r[2] = 0).flags("Z"),
        case("neg r2", &[0x59, 0x02], 2).before(|m| m.cpu.r[2] = 0x80).flags("CNV"),
        case("shl r2, #7", &[0x60, 0x02, 7], 3).flags("ZC").after(|m| m.cpu.r[2] = 0),
        case("shr r2, #7", &[0x61, 0x02, 7], 3).flags("").after(|m| m.cpu.r[2] = 1),
        case("sar r2, #7", &[0x62, 0x02, 7], 3).flags("N").after(|m| m.cpu.r[2] = 0xFF),
        case("rol r2, #0", &[0x63, 0x02, 0], 3).flags("N"),
        case("ror r2, #1", &[0x64, 0x02, 1], 3).flags("").after(|m| m.cpu.r[2] = 0b0101_0001),
    ]
}

fn arithmetic_16() -> Vec<Case> {
    vec![
        // w1 is $A3A2 and w2 is $A5A4 unless changed.
        case("addw w1, w2", &[0x70, 0x12], 2).flags("CV").after(|m| set_w(m, 1, 0x4946)),
        case("subw w1, w2", &[0x71, 0x12], 2).flags("CN").after(|m| set_w(m, 1, 0xFDFE)),
        case("cmpw w1, w2", &[0x72, 0x12], 2).flags("CN"),
        case("shlw w1, r5", &[0x73, 0x15], 2).before(|m| m.cpu.r[5] = 1).flags("C").after(|m| set_w(m, 1, 0x4744)),
        case("shrw w1, r5", &[0x74, 0x15], 2).before(|m| m.cpu.r[5] = 8).flags("C").after(|m| set_w(m, 1, 0x00A3)),
        case("sarw w1, r5", &[0x75, 0x15], 2).before(|m| m.cpu.r[5] = 8).flags("CN").after(|m| set_w(m, 1, 0xFFA3)),
        case("addw w1, #$5C5E", &[0x80, 0x01, 0x5E, 0x5C], 4).flags("ZC").after(|m| set_w(m, 1, 0)),
        case("subw w1, #$A302", &[0x81, 0x01, 0x02, 0xA3], 4).flags("").after(|m| set_w(m, 1, 0x00A0)),
        case("cmpw w1, #$A3A2", &[0x82, 0x01, 0xA2, 0xA3], 4).flags("Z"),
        case("shlw w1, #15", &[0x83, 0x01, 15], 3).flags("ZC").after(|m| set_w(m, 1, 0)),
        case("shrw w1, #1", &[0x84, 0x01, 1], 3).flags("").after(|m| set_w(m, 1, 0x51D1)),
        case("sarw w1, #0", &[0x85, 0x01, 0], 3).flags("N"),
    ]
}

fn multiply_divide() -> Vec<Case> {
    vec![
        case("mul w0, r2, r3", &[0x90, 0x02, 0x03], 7)
            .before(|m| (m.cpu.r[2], m.cpu.r[3]) = (200, 201))
            .flags("CN")
            .after(|m| set_w(m, 0, 40_200)),
        case("mul w0, r2, r3", &[0x90, 0x02, 0x03], 7)
            .before(|m| (m.cpu.r[2], m.cpu.r[3]) = (15, 17))
            .flags("")
            .after(|m| set_w(m, 0, 255)),
        // The sources may be the destination.
        case("mul w0, r0, r1", &[0x90, 0x00, 0x01], 7)
            .before(|m| (m.cpu.r[0], m.cpu.r[1]) = (0, 9))
            .flags("Z")
            .after(|m| set_w(m, 0, 0)),
        case("muls w0, r2, r3", &[0x91, 0x02, 0x03], 7)
            .before(|m| (m.cpu.r[2], m.cpu.r[3]) = (-128i8 as u8, -128i8 as u8))
            .flags("C")
            .after(|m| set_w(m, 0, 16_384)),
        case("muls w0, r2, r3", &[0x91, 0x02, 0x03], 7)
            .before(|m| (m.cpu.r[2], m.cpu.r[3]) = (-8i8 as u8, 16))
            .flags("N")
            .after(|m| set_w(m, 0, -128i16 as u16)),
        case("div w0, w1, r5", &[0x92, 0x01, 0x05], 11)
            .before(|m| {
                set_w(m, 1, 50_000);
                m.cpu.r[5] = 7;
            })
            .flags("")
            .after(|m| set_w(m, 0, 7_142)),
        case("div w0, w0, r1", &[0x92, 0x00, 0x01], 11)
            .before(|m| set_w(m, 0, 0x0200))
            .flags("")
            .after(|m| set_w(m, 0, 0x0100)),
        case("divs w0, w1, r5", &[0x93, 0x01, 0x05], 11)
            .before(|m| {
                set_w(m, 1, -7i16 as u16);
                m.cpu.r[5] = 2;
            })
            .flags("N")
            .after(|m| set_w(m, 0, -3i16 as u16)),
        case("mod r0, w1, r5", &[0x94, 0x01, 0x05], 11)
            .before(|m| {
                set_w(m, 1, 50_000);
                m.cpu.r[5] = 7;
            })
            .flags("")
            .after(|m| m.cpu.r[0] = 6),
        case("mods r0, w1, r5", &[0x95, 0x01, 0x05], 11)
            .before(|m| {
                set_w(m, 1, -7i16 as u16);
                m.cpu.r[5] = 2;
            })
            .flags("N")
            .after(|m| m.cpu.r[0] = -1i8 as u8),
        // The one quotient that does not fit still has a remainder.
        case("mods r0, w1, r5", &[0x95, 0x01, 0x05], 11)
            .before(|m| {
                set_w(m, 1, 0x8000);
                m.cpu.r[5] = -1i8 as u8;
            })
            .flags("Z")
            .after(|m| m.cpu.r[0] = 0),
    ]
}

fn jumps() -> Vec<Case> {
    vec![
        case("jmp $1234", &[0xA0, 0x34, 0x12], 3).after(|m| m.cpu.pc = 0x1234),
        case("jmp w1", &[0xA1, 0x01], 2).before(|m| set_w(m, 1, 0x1234)).after(|m| m.cpu.pc = 0x1234),
        case("call $1234", &[0xA2, 0x34, 0x12], 5).after(|m| {
            m.cpu.pc = 0x1234;
            m.cpu.sp = 0xEFFE;
            poke(m, 0xEFFE, &[0x43, 0x00]);
        }),
        case("call w2", &[0xA3, 0x02], 4).before(|m| set_w(m, 2, 0x1234)).after(|m| {
            m.cpu.pc = 0x1234;
            m.cpu.sp = 0xEFFE;
            poke(m, 0xEFFE, &[0x42, 0x00]);
        }),
        case("ret", &[0xA4], 3)
            .before(|m| {
                m.cpu.sp = 0xEFFE;
                poke(m, 0xEFFE, &[0x34, 0x12]);
            })
            .after(|m| {
                m.cpu.pc = 0x1234;
                m.cpu.sp = 0xF000;
            }),
        case("callf 2:$4123", &[0xA5, 0x02, 0x23, 0x41], 7).before(|m| m.cpu.bank = 1).after(|m| {
            m.cpu.pc = 0x4123;
            m.cpu.bank = 2;
            m.cpu.sp = 0xEFFD;
            poke(m, 0xEFFD, &[0x01, 0x44, 0x00]);
        }),
        case("callf r6, w2", &[0xA6, 0x62], 5)
            .before(|m| {
                m.cpu.r[6] = 3;
                set_w(m, 2, 0x7FFF);
            })
            .after(|m| {
                m.cpu.pc = 0x7FFF;
                m.cpu.bank = 3;
                m.cpu.sp = 0xEFFD;
                poke(m, 0xEFFD, &[0x00, 0x42, 0x00]);
            }),
        case("retf", &[0xA7], 4)
            .before(|m| {
                m.cpu.bank = 2;
                m.cpu.sp = 0xEFFD;
                poke(m, 0xEFFD, &[0x01, 0x34, 0x52]);
            })
            .after(|m| {
                m.cpu.pc = 0x5234;
                m.cpu.bank = 1;
                m.cpu.sp = 0xF000;
            }),
        // The popped flags are Z, N and I.
        case("reti", &[0xA8], 4)
            .before(|m| {
                m.cpu.sp = 0xEFFD;
                poke(m, 0xEFFD, &[0b1_0101, 0x34, 0x12]);
            })
            .flags("ZN")
            .after(|m| {
                m.cpu.pc = 0x1234;
                m.cpu.sp = 0xF000;
                m.cpu.interrupts = true;
            }),
        // The popped flags are C and V, so interrupts go off.
        case("reti", &[0xA8], 4)
            .before(|m| {
                m.cpu.interrupts = true;
                m.cpu.sp = 0xEFFD;
                poke(m, 0xEFFD, &[0b0_1010, 0x34, 0x12]);
            })
            .flags("CV")
            .after(|m| {
                m.cpu.pc = 0x1234;
                m.cpu.sp = 0xF000;
                m.cpu.interrupts = false;
            }),
    ]
}

type Branch = (&'static str, u8, fn(Flags) -> bool);

/// Each branch, and the flags that make it jump.
const BRANCHES: [Branch; 10] = [
    ("jeq", 0xB0, |f| f.z),
    ("jne", 0xB1, |f| !f.z),
    ("jltu", 0xB2, |f| f.c),
    ("jleu", 0xB3, |f| f.c || f.z),
    ("jgtu", 0xB4, |f| !(f.c || f.z)),
    ("jgeu", 0xB5, |f| !f.c),
    ("jlts", 0xB6, |f| f.n ^ f.v),
    ("jles", 0xB7, |f| f.z || (f.n ^ f.v)),
    ("jgts", 0xB8, |f| !(f.z || (f.n ^ f.v))),
    ("jges", 0xB9, |f| !(f.n ^ f.v)),
];

#[test]
fn system_instructions() {
    check_all(&system());
}

#[test]
fn moves_8_bit() {
    check_all(&moves_8());
}

#[test]
fn moves_16_bit() {
    check_all(&moves_16());
}

#[test]
fn arithmetic_8_bit() {
    check_all(&arithmetic_8());
}

#[test]
fn shifts_8_bit() {
    check_all(&shifts_8());
}

#[test]
fn arithmetic_16_bit() {
    check_all(&arithmetic_16());
}

#[test]
fn multiply_and_divide() {
    check_all(&multiply_divide());
}

#[test]
fn jumps_and_calls() {
    check_all(&jumps());
}

#[test]
fn branches_under_every_combination_of_flags() {
    for (name, code, jumps) in BRANCHES {
        assert_eq!(isa::disassemble([code, 0x34, 0x12, 0]), Ok(format!("{name} $1234")));
        for bits in 0..16 {
            let given = Flags { z: bits & 1 != 0, c: bits & 2 != 0, n: bits & 4 != 0, v: bits & 8 != 0 };
            let mut m = machine(&[code, 0x34, 0x12]);
            m.cpu.flags = given;
            let mut expected = m.cpu;
            expected.pc = if jumps(given) { 0x1234 } else { START + 3 };
            m.step().unwrap();
            assert_eq!(m.cpu, expected, "{name} with {given:?}");
            assert_eq!(m.cycles(), 3, "{name}");
        }
    }
}

/// Branches after a comparison do what their names say, for every pair of bytes.
#[test]
fn branches_compare_correctly() {
    for a in 0..=255u8 {
        for b in 0..=255u8 {
            let mut m = machine(&[0x34, 0x01]); // cmp r0, r1
            (m.cpu.r[0], m.cpu.r[1]) = (a, b);
            m.step().unwrap();
            let (sa, sb) = (a as i8, b as i8);
            let expected = [a == b, a != b, a < b, a <= b, a > b, a >= b, sa < sb, sa <= sb, sa > sb, sa >= sb];
            for ((name, _, jumps), expected) in BRANCHES.into_iter().zip(expected) {
                assert_eq!(jumps(m.cpu.flags), expected, "cmp {a}, {b} then {name}");
            }
        }
    }
}

/// `brk` and `wait` are tested in stops.rs and interrupts.rs, because they need more than one step.
const TESTED_ELSEWHERE: [u8; 2] = [0x02, 0x05];

#[test]
fn every_opcode_has_a_test() {
    let sections =
        [system(), moves_8(), moves_16(), arithmetic_8(), shifts_8(), arithmetic_16(), multiply_divide(), jumps()];
    let mut tested: Vec<u8> = sections.iter().flatten().map(|case| case.bytes[0]).collect();
    tested.extend(BRANCHES.map(|(_, code, _)| code));
    tested.extend(TESTED_ELSEWHERE);
    for op in isa::ops() {
        assert!(tested.contains(&op.code), "no test for ${:02X} {} {}", op.code, op.name, op.form.syntax);
    }
}
