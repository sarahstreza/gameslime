//! Fetching and running instructions. Encodings and costs come from [`isa`].

use crate::alu::{self, Flags, Shift};
use crate::isa::{self, Args};
use crate::machine::{Machine, Sleep};
use crate::memory::{RAM_START, SPRITES};
use crate::stop::Stop;

/// Bits of the flags byte that an interrupt pushes.
const Z: u8 = 1 << 0;
const C: u8 = 1 << 1;
const N: u8 = 1 << 2;
const V: u8 = 1 << 3;
const I: u8 = 1 << 4;
/// The interrupt arrived during a `vsync` sleep.
const IN_VSYNC: u8 = 1 << 5;
/// With `IN_VSYNC`: the lowest bit of the number of vertical blanks so far.
const VBLANK_PARITY: u8 = 1 << 6;

const SHIFTS: [Shift; 5] = [Shift::Shl, Shift::Shr, Shift::Sar, Shift::Rol, Shift::Ror];

impl Machine {
    /// The four bytes at `PC`. Those past an instruction's end may be anything.
    #[inline(always)]
    pub(crate) fn instruction_bytes(&self) -> Result<[u8; 4], Stop> {
        let pc = self.cpu.pc;
        let offset = usize::from(pc & 0x3FFF);
        let memory = match pc {
            0..0x4000 => &self.cart.bank(0)[offset..],
            0x4000..RAM_START => &self.cart.bank(self.cpu.bank)[offset..],
            RAM_START..SPRITES => &self.ram[usize::from(pc - RAM_START)..usize::from(SPRITES - RAM_START)],
            SPRITES.. => return Err(Stop::RanOutsideCode(pc)),
        };
        match memory.first_chunk() {
            Some(bytes) => Ok(*bytes),
            None => self.bytes_across_a_boundary(),
        }
    }

    /// The rare case where fewer than four bytes are left in the current part of memory.
    #[cold]
    fn bytes_across_a_boundary(&self) -> Result<[u8; 4], Stop> {
        let mut bytes = [0; 4];
        for (address, byte) in (self.cpu.pc..SPRITES).zip(&mut bytes) {
            *byte = self.peek(address).expect("below the registers");
        }
        // Only the bytes the instruction really has must be in code memory.
        let size = isa::lookup(bytes[0]).map_or(1, isa::Op::size);
        let last = self.cpu.pc + u16::from(size) - 1;
        if last < SPRITES { Ok(bytes) } else { Err(Stop::RanOutsideCode(last)) }
    }

    /// Run the instruction at `PC` and return its cost in cycles.
    #[inline]
    pub(crate) fn execute(&mut self) -> Result<u64, Stop> {
        let instruction = isa::decode(self.instruction_bytes()?)?;
        self.cpu.pc += u16::from(instruction.size);
        self.run(instruction.op.code, instruction.args)?;
        Ok(instruction.cycles.into())
    }

    fn w(&self, pair: u8) -> u16 {
        let low = usize::from(pair) * 2;
        u16::from_le_bytes([self.cpu.r[low], self.cpu.r[low + 1]])
    }

    fn set_w(&mut self, pair: u8, value: u16) {
        let low = usize::from(pair) * 2;
        self.cpu.r[low..low + 2].copy_from_slice(&value.to_le_bytes());
    }

    fn r(&self, register: u8) -> u8 {
        self.cpu.r[usize::from(register)]
    }

    fn set_r(&mut self, register: u8, value: u8) {
        self.cpu.r[usize::from(register)] = value;
    }

    /// The address `[wP+n]`.
    fn at(&self, pair: u8, offset: u16) -> Result<u16, Stop> {
        self.w(pair).checked_add(offset).ok_or(Stop::AddressTooLarge)
    }

    /// Push bytes in order, or none of them if they do not all fit.
    pub(crate) fn push(&mut self, bytes: &[u8]) -> Result<(), Stop> {
        if self.cpu.sp - self.cart.stack_limit < bytes.len() as u16 {
            return Err(Stop::StackFull);
        }
        for &byte in bytes {
            self.cpu.sp -= 1;
            self.poke(self.cpu.sp, byte);
        }
        Ok(())
    }

    /// Pop bytes in order, or none of them if there are too few.
    fn pop<const COUNT: usize>(&mut self) -> Result<[u8; COUNT], Stop> {
        if SPRITES - self.cpu.sp < COUNT as u16 {
            return Err(Stop::StackEmpty);
        }
        Ok([(); COUNT].map(|()| {
            self.cpu.sp += 1;
            self.peek(self.cpu.sp - 1).expect("the stack is in work RAM")
        }))
    }

    fn push16(&mut self, value: u16) -> Result<(), Stop> {
        let [low, high] = value.to_le_bytes();
        self.push(&[high, low])
    }

    fn call_far(&mut self, bank: u8, address: u16) -> Result<(), Stop> {
        if !self.cart.has_bank(bank) || !(0x4000..0x8000).contains(&address) {
            return Err(Stop::FarCall { bank, address });
        }
        let [low, high] = self.cpu.pc.to_le_bytes();
        self.push(&[high, low, self.cpu.bank])?;
        (self.cpu.bank, self.cpu.pc) = (bank, address);
        Ok(())
    }

    pub(crate) fn flags_to_push(&self) -> u8 {
        let Flags { z, c, n, v } = self.cpu.flags;
        let mut byte = 0;
        for (bit, set) in [
            (Z, z),
            (C, c),
            (N, n),
            (V, v),
            (I, self.cpu.interrupts),
            (IN_VSYNC, self.cpu.sleep == Sleep::UntilVblank),
            (VBLANK_PARITY, self.cpu.sleep == Sleep::UntilVblank && self.vblank_parity() == 1),
        ] {
            byte |= if set { bit } else { 0 };
        }
        byte
    }

    fn return_from_interrupt(&mut self) -> Result<(), Stop> {
        let [flags, low, high] = self.pop()?;
        let is = |bit| flags & bit != 0;
        if flags & 0x80 != 0 || is(VBLANK_PARITY) && !is(IN_VSYNC) {
            return Err(Stop::SavedFlags(flags));
        }
        self.cpu.flags = Flags { z: is(Z), c: is(C), n: is(N), v: is(V) };
        self.cpu.interrupts = is(I);
        self.cpu.pc = u16::from_le_bytes([low, high]);
        // Resume an interrupted `vsync`, unless its vertical blank began during the handler.
        if is(IN_VSYNC) && is(VBLANK_PARITY) == (self.vblank_parity() == 1) {
            self.cpu.sleep = Sleep::UntilVblank;
        }
        Ok(())
    }

    /// `add` to `test`, for either kind of second operand. `kind` is the opcode's low half.
    fn arithmetic8(&mut self, kind: u8, register: u8, b: u8) {
        let (a, b, carry) = (u32::from(self.r(register)), u32::from(b), self.cpu.flags.c);
        let logic = |result| (result, alu::logic(result, 8));
        let (result, flags) = match kind {
            0 => alu::add(a, b, false, 8),
            1 => alu::add(a, b, carry, 8),
            2 | 4 => alu::sub(a, b, false, 8),
            3 => alu::sub(a, b, carry, 8),
            5 | 8 => logic(a & b),
            6 => logic(a | b),
            7 => logic(a ^ b),
            _ => unreachable!("not in the instruction table"),
        };
        self.cpu.flags = flags;
        let only_flags = matches!(kind, 4 | 8); // cmp, test
        if !only_flags {
            self.set_r(register, result as u8);
        }
    }

    /// `addw`, `subw` and `cmpw`, for either kind of second operand.
    fn arithmetic16(&mut self, kind: u8, pair: u8, b: u16) {
        let (a, b) = (u32::from(self.w(pair)), u32::from(b));
        let (result, flags) = if kind == 0 { alu::add(a, b, false, 16) } else { alu::sub(a, b, false, 16) };
        self.cpu.flags = flags;
        if kind != 2 {
            self.set_w(pair, result as u16);
        }
    }

    fn shift8(&mut self, kind: u8, register: u8, count: u16) -> Result<(), Stop> {
        let (result, flags) = alu::shift(SHIFTS[usize::from(kind)], self.r(register).into(), count, 8)?;
        self.set_r(register, result as u8);
        self.cpu.flags = flags;
        Ok(())
    }

    fn shift16(&mut self, kind: u8, pair: u8, count: u16) -> Result<(), Stop> {
        let (result, flags) = alu::shift(SHIFTS[usize::from(kind)], self.w(pair).into(), count, 16)?;
        self.set_w(pair, result as u16);
        self.cpu.flags = flags;
        Ok(())
    }

    fn branch_taken(&self, code: u8) -> bool {
        let Flags { z, c, n, v } = self.cpu.flags;
        match code {
            0xB0 => z,            // jeq
            0xB1 => !z,           // jne
            0xB2 => c,            // jltu
            0xB3 => c || z,       // jleu
            0xB4 => !c && !z,     // jgtu
            0xB5 => !c,           // jgeu
            0xB6 => n != v,       // jlts
            0xB7 => z || n != v,  // jles
            0xB8 => !z && n == v, // jgts
            _ => n == v,          // jges
        }
    }

    /// Everything an instruction does apart from moving `PC` past itself.
    #[rustfmt::skip]
    fn run(&mut self, code: u8, Args { hi, lo, n, bank }: Args) -> Result<(), Stop> {
        match code {
            // System
            0x01 => {}                                                          // nop
            0x02 => return Err(Stop::Break),                                    // brk
            0x03 => self.cpu.interrupts = true,                                 // ei
            0x04 => self.cpu.interrupts = false,                                // di
            0x05 if !self.cpu.interrupts || self.int_enable == 0 => return Err(Stop::WaitForever),
            0x05 => self.cpu.sleep = Sleep::UntilInterrupt,                     // wait
            0x06 => self.cpu.sleep = Sleep::UntilVblank,                        // vsync

            // 8-bit moves
            0x10 => self.set_r(hi, self.r(lo)),                                 // mov rD, rS
            0x11 => self.set_r(lo, n as u8),                                    // mov rD, #n
            0x12 => { let value = self.load8(n)?; self.set_r(lo, value) }       // ld rD, [addr]
            0x13 | 0x14 => {                                                    // ld rD, [wP] / [wP+n]
                let value = self.load8(self.at(lo, n)?)?;
                self.set_r(hi, value);
            }
            0x15 => self.store8(n, self.r(lo))?,                                // st [addr], rS
            0x16 | 0x17 => self.store8(self.at(hi, n)?, self.r(lo))?,           // st [wP] / [wP+n], rS
            0x18 => self.push(&[self.r(lo)])?,                                  // push rS
            0x19 => { let [value] = self.pop()?; self.set_r(lo, value) }        // pop rD
            0x1A => self.set_w(hi, self.r(lo).into()),                          // ext wD, rS
            0x1B => self.set_w(hi, i16::from(self.r(lo) as i8) as u16),         // exts wD, rS

            // 16-bit moves
            0x20 => self.set_w(hi, self.w(lo)),                                 // movw wD, wS
            0x21 => self.set_w(lo, n),                                          // movw wD, #nn
            0x22 => { let value = self.load16(n)?; self.set_w(lo, value) }      // ldw wD, [addr]
            0x23 | 0x24 => {                                                    // ldw wD, [wP] / [wP+n]
                let value = self.load16(self.at(lo, n)?)?;
                self.set_w(hi, value);
            }
            0x25 => self.store16(n, self.w(lo))?,                               // stw [addr], wS
            0x26 | 0x27 => self.store16(self.at(hi, n)?, self.w(lo))?,          // stw [wP] / [wP+n], wS
            0x28 => self.push16(self.w(lo))?,                                   // pushw wS
            0x29 => { let value = self.pop()?; self.set_w(lo, u16::from_le_bytes(value)) } // popw wD

            // 8-bit arithmetic and logic
            0x30..=0x38 => self.arithmetic8(code & 15, hi, self.r(lo)),
            0x40..=0x48 => self.arithmetic8(code & 15, lo, n as u8),

            // 8-bit shifts and single-register operations
            0x50..=0x54 => self.shift8(code & 15, hi, self.r(lo).into())?,
            0x60..=0x64 => self.shift8(code & 15, lo, n)?,
            0x58 => {                                                           // not rD
                let result = !self.r(lo);
                self.set_r(lo, result);
                self.cpu.flags = alu::logic(result.into(), 8);
            }
            0x59 => {                                                           // neg rD
                let (result, flags) = alu::sub(0, self.r(lo).into(), false, 8);
                self.set_r(lo, result as u8);
                self.cpu.flags = flags;
            }

            // 16-bit arithmetic and shifts
            0x70..=0x72 => self.arithmetic16(code & 15, hi, self.w(lo)),
            0x80..=0x82 => self.arithmetic16(code & 15, lo, n),
            0x73..=0x75 => self.shift16((code & 15) - 3, hi, self.r(lo).into())?,
            0x83..=0x85 => self.shift16((code & 15) - 3, lo, n)?,

            // Multiply and divide. The second register byte is in `n`; odd opcodes are signed.
            0x90 | 0x91 => {
                let (result, flags) = alu::mul(self.r(lo), self.r(n as u8), code & 1 != 0);
                self.set_w(hi, result);
                self.cpu.flags = flags;
            }
            0x92 | 0x93 => {
                let (result, flags) = alu::div(self.w(lo), self.r(n as u8), code & 1 != 0)?;
                self.set_w(hi, result);
                self.cpu.flags = flags;
            }
            0x94 | 0x95 => {
                let (result, flags) = alu::remainder(self.w(lo), self.r(n as u8), code & 1 != 0)?;
                self.set_r(hi, result);
                self.cpu.flags = flags;
            }

            // Jumps and calls
            0xA0 => self.cpu.pc = n,                                            // jmp addr
            0xA1 => self.cpu.pc = self.w(lo),                                   // jmp wP
            0xA2 => { self.push16(self.cpu.pc)?; self.cpu.pc = n }              // call addr
            0xA3 => { self.push16(self.cpu.pc)?; self.cpu.pc = self.w(lo) }     // call wP
            0xA4 => { let address = self.pop()?; self.cpu.pc = u16::from_le_bytes(address) } // ret
            0xA5 => self.call_far(bank, n)?,                                    // callf addr
            0xA6 => self.call_far(self.r(hi), self.w(lo))?,                     // callf rB, wP
            0xA7 => {                                                           // retf
                let [bank, low, high] = self.pop()?;
                if !self.cart.has_bank(bank) {
                    return Err(Stop::FarCall { bank, address: u16::from_le_bytes([low, high]) });
                }
                self.cpu.bank = bank;
                self.cpu.pc = u16::from_le_bytes([low, high]);
            }
            0xA8 => self.return_from_interrupt()?,                              // reti

            // Branches
            0xB0..=0xB9 => if self.branch_taken(code) { self.cpu.pc = n },

            _ => unreachable!("${code:02X} is in the instruction table but not built"),
        }
        Ok(())
    }
}
