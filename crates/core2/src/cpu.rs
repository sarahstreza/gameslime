//! Fetching and running instructions. Encodings and costs come from [`isa`].

use crate::alu::{self, Flags, Shift};
use crate::float::{self, Math};
use crate::isa::{self, Args};
use crate::machine::{Machine, Sleep};
use crate::model::Model;
use crate::stop::Stop;

/// Bits of the flags word that an interrupt pushes.
const Z: u16 = 1 << 0;
const C: u16 = 1 << 1;
const N: u16 = 1 << 2;
const V: u16 = 1 << 3;
const I: u16 = 1 << 4;
/// The interrupt arrived during a `vsync` sleep.
const IN_VSYNC: u16 = 1 << 5;
/// With `IN_VSYNC`: the lowest bit of the number of vertical blanks so far.
const VBLANK_PARITY: u16 = 1 << 6;

const SHIFTS: [Shift; 5] = [Shift::Shl, Shift::Shr, Shift::Sar, Shift::Rol, Shift::Ror];
const MATH: [Math; 4] = [Math::Add, Math::Sub, Math::Mul, Math::Div];

/// An address, if it is one.
#[inline]
fn address<M: Model>(value: u32) -> Result<u32, Stop> {
    if value < M::ADDRESSES { Ok(value) } else { Err(M::not_an_address(value.into())) }
}

impl<M: Model> Machine<M> {
    /// Run the instruction at `PC` and return its cost in cycles.
    #[inline]
    pub(crate) fn execute(&mut self) -> Result<u64, Stop> {
        let instruction = isa::decode(self.code(self.cpu.pc)?)?;
        self.cpu.pc += u32::from(instruction.size);
        self.run(instruction.op.code, instruction.args)?;
        Ok(instruction.cycles.into())
    }

    #[inline]
    fn r(&self, register: u8) -> u16 {
        self.cpu.r[usize::from(register & 15)]
    }

    #[inline]
    fn set_r(&mut self, register: u8, value: u16) {
        self.cpu.r[usize::from(register & 15)] = value;
    }

    #[inline]
    fn p(&self, pair: u8) -> u32 {
        let low = usize::from(pair & 7) * 2;
        u32::from(self.cpu.r[low]) | u32::from(self.cpu.r[low + 1]) << 16
    }

    #[inline]
    fn set_p(&mut self, pair: u8, value: u32) {
        let low = usize::from(pair & 7) * 2;
        self.cpu.r[low] = value as u16;
        self.cpu.r[low + 1] = (value >> 16) as u16;
    }

    /// The address `[pP+n]`. The offset is signed.
    #[inline]
    fn at(&self, pair: u8, offset: u32) -> Result<u32, Stop> {
        let sum = i64::from(self.p(pair)) + i64::from(offset as i32);
        if (0..i64::from(M::ADDRESSES)).contains(&sum) { Ok(sum as u32) } else { Err(M::not_an_address(sum)) }
    }

    /// Continue at another address. A bad one stops the machine here, where the mistake is.
    #[inline]
    fn go(&mut self, target: u32) -> Result<(), Stop> {
        self.check_code(target)?;
        self.cpu.pc = target;
        Ok(())
    }

    /// Check that code can start at an address.
    #[inline]
    pub(crate) fn check_code(&self, target: u32) -> Result<(), Stop> {
        let target = address::<M>(target)?;
        if target % 2 != 0 {
            return Err(Stop::OddAddress(target));
        }
        if !self.holds_code(target) {
            return Err(Stop::RanOutsideCode(target));
        }
        Ok(())
    }

    /// Move `SP` down, if the stack has room.
    #[inline]
    fn grow_stack(&mut self, bytes: u32) -> Result<u32, Stop> {
        if self.cpu.sp - self.stack.low < bytes {
            return Err(Stop::StackFull);
        }
        self.cpu.sp -= bytes;
        Ok(self.cpu.sp)
    }

    /// Move `SP` up, if that many bytes were pushed. Returns where they are.
    #[inline]
    fn shrink_stack(&mut self, bytes: u32) -> Result<u32, Stop> {
        if self.stack.high - self.cpu.sp < bytes {
            return Err(Stop::StackEmpty);
        }
        self.cpu.sp += bytes;
        Ok(self.cpu.sp - bytes)
    }

    fn call(&mut self, target: u32) -> Result<(), Stop> {
        let back = self.cpu.pc;
        self.go(target)?;
        let at = self.grow_stack(4)?;
        self.store32(at, back)
    }

    fn flags_to_push(&self) -> u16 {
        let Flags { z, c, n, v } = self.cpu.flags;
        let mut word = 0;
        for (bit, set) in [
            (Z, z),
            (C, c),
            (N, n),
            (V, v),
            (I, self.cpu.interrupts),
            (IN_VSYNC, self.cpu.sleep == Sleep::UntilVblank),
            (VBLANK_PARITY, self.cpu.sleep == Sleep::UntilVblank && self.vblank_parity() == 1),
        ] {
            word |= if set { bit } else { 0 };
        }
        word
    }

    /// Push what `reti` restores.
    pub(crate) fn push_for_interrupt(&mut self) -> Result<(), Stop> {
        let (flags, back) = (self.flags_to_push(), self.cpu.pc);
        let at = self.grow_stack(6)?;
        self.store16(at, flags)?;
        self.store32(at + 2, back)
    }

    fn return_from_interrupt(&mut self) -> Result<(), Stop> {
        let at = self.shrink_stack(6)?;
        let (flags, back) = (self.load16(at)?, self.load32(at + 2)?);
        let is = |bit| flags & bit != 0;
        if flags >= VBLANK_PARITY << 1 || is(VBLANK_PARITY) && !is(IN_VSYNC) {
            return Err(Stop::SavedFlags(flags));
        }
        self.go(back)?;
        self.cpu.flags = Flags { z: is(Z), c: is(C), n: is(N), v: is(V) };
        self.cpu.interrupts = is(I);
        // Resume an interrupted `vsync`, unless its vertical blank began during the handler.
        if is(IN_VSYNC) && is(VBLANK_PARITY) == (self.vblank_parity() == 1) {
            self.cpu.sleep = Sleep::UntilVblank;
        }
        Ok(())
    }

    /// `add` to `test`, for either kind of second operand. `kind` is the opcode's low half.
    fn arithmetic(&mut self, kind: u8, register: u8, b: u16) {
        let (a, b, carry) = (u32::from(self.r(register)), u32::from(b), self.cpu.flags.c);
        let logic = |result| (result, alu::logic(result, 16));
        let (result, flags) = match kind {
            0 => alu::add(a, b, false, 16),
            1 => alu::add(a, b, carry, 16),
            2 | 4 => alu::sub(a, b, false, 16),
            3 => alu::sub(a, b, carry, 16),
            5 | 8 => logic(a & b),
            6 => logic(a | b),
            7 => logic(a ^ b),
            _ => unreachable!("not in the instruction table"),
        };
        self.cpu.flags = flags;
        let only_flags = matches!(kind, 4 | 8); // cmp, test
        if !only_flags {
            self.set_r(register, result as u16);
        }
    }

    /// `addp`, `subp` and `cmpp`, for either kind of second operand.
    fn arithmetic_pair(&mut self, kind: u8, pair: u8, b: u32) {
        let a = self.p(pair);
        let (result, flags) = if kind == 0 { alu::add(a, b, false, 32) } else { alu::sub(a, b, false, 32) };
        self.cpu.flags = flags;
        if kind != 2 {
            self.set_p(pair, result);
        }
    }

    fn shift(&mut self, kind: u8, register: u8, count: u16) -> Result<(), Stop> {
        let (result, flags) = alu::shift(SHIFTS[usize::from(kind)], self.r(register).into(), count.into(), 16)?;
        self.set_r(register, result as u16);
        self.cpu.flags = flags;
        Ok(())
    }

    fn shift_pair(&mut self, kind: u8, pair: u8, count: u32) -> Result<(), Stop> {
        let (result, flags) = alu::shift(SHIFTS[usize::from(kind)], self.p(pair), count, 32)?;
        self.set_p(pair, result);
        self.cpu.flags = flags;
        Ok(())
    }

    /// Put a floating-point result in a pair.
    fn set_float(&mut self, pair: u8, bits: u32) {
        self.set_p(pair, bits);
        self.cpu.flags = float::flags(bits);
    }

    /// Put a whole number in a pair, with flags to match.
    fn set_integer(&mut self, pair: u8, value: u32) {
        self.set_p(pair, value);
        self.cpu.flags = alu::logic(value, 32);
    }

    /// `addf` to `divf`, then `cmpf`, for either kind of second operand.
    fn arithmetic_float(&mut self, kind: u8, pair: u8, b: u32) -> Result<(), Stop> {
        let a = self.p(pair);
        match MATH.get(usize::from(kind)) {
            Some(math) => self.set_float(pair, float::math(*math, a, b)?),
            None => self.cpu.flags = float::compare(a, b)?,
        }
        Ok(())
    }

    fn branch_taken(&self, code: u8) -> bool {
        let Flags { z, c, n, v } = self.cpu.flags;
        match code {
            0xD0 => z,            // jeq
            0xD1 => !z,           // jne
            0xD2 => c,            // jltu
            0xD3 => c || z,       // jleu
            0xD4 => !c && !z,     // jgtu
            0xD5 => !c,           // jgeu
            0xD6 => n != v,       // jlts
            0xD7 => z || n != v,  // jles
            0xD8 => !z && n == v, // jgts
            _ => n == v,          // jges
        }
    }

    /// Everything an instruction does apart from moving `PC` past itself.
    #[rustfmt::skip]
    fn run(&mut self, code: u8, Args { hi, lo, n }: Args) -> Result<(), Stop> {
        match code {
            // System
            0x01 => {}                                                          // nop
            0x02 => return Err(Stop::Break),                                    // brk
            0x03 => self.cpu.interrupts = true,                                 // ei
            0x04 => self.cpu.interrupts = false,                                // di
            0x05 if !self.cpu.interrupts || self.int_enable == 0 => return Err(Stop::WaitForever),
            0x05 => self.cpu.sleep = Sleep::UntilInterrupt,                     // wait
            0x06 => self.cpu.sleep = Sleep::UntilVblank,                        // vsync

            // 16-bit moves
            0x10 => self.set_r(hi, self.r(lo)),                                 // mov rD, rS
            0x11 => self.set_r(hi, n as u16),                                   // mov rD, #nn
            0x12 => { let value = self.load16(address::<M>(n)?)?; self.set_r(hi, value) } // ldw rD, [addr]
            0x13 | 0x14 => {                                                    // ldw rD, [pP] / [pP+n]
                let value = self.load16(self.at(lo, n)?)?;
                self.set_r(hi, value);
            }
            0x15 => self.store16(address::<M>(n)?, self.r(lo))?,                     // stw [addr], rS
            0x16 | 0x17 => self.store16(self.at(hi, n)?, self.r(lo))?,          // stw [pP] / [pP+n], rS
            0x18 => {                                                           // push rS
                let at = self.grow_stack(2)?;
                self.store16(at, self.r(lo))?;
            }
            0x19 => {                                                           // pop rD
                let at = self.shrink_stack(2)?;
                let value = self.load16(at)?;
                self.set_r(hi, value);
            }
            0x1A => self.set_p(hi, self.r(lo).into()),                          // ext pD, rS
            0x1B => self.set_p(hi, self.r(lo) as i16 as u32),                   // exts pD, rS

            // Byte loads and stores
            0x20 => self.set_r(hi, self.load8(address::<M>(n)?)?.into()),            // ldb rD, [addr]
            0x21 | 0x22 => self.set_r(hi, self.load8(self.at(lo, n)?)?.into()), // ldb rD, [pP] / [pP+n]
            0x23 => self.set_r(hi, self.load8(address::<M>(n)?)? as i8 as u16),      // ldbs rD, [addr]
            0x24 | 0x25 => self.set_r(hi, self.load8(self.at(lo, n)?)? as i8 as u16), // ldbs rD, [pP] / [pP+n]
            0x26 => self.store8(address::<M>(n)?, self.r(lo) as u8)?,                // stb [addr], rS
            0x27 | 0x28 => self.store8(self.at(hi, n)?, self.r(lo) as u8)?,     // stb [pP] / [pP+n], rS

            // 32-bit moves
            0x30 => self.set_p(hi, self.p(lo)),                                 // movp pD, pS
            0x31 => self.set_p(hi, n),                                          // movp pD, #nnnn
            0x32 => { let value = self.load32(address::<M>(n)?)?; self.set_p(hi, value) } // ldp pD, [addr]
            0x33 | 0x34 => {                                                    // ldp pD, [pP] / [pP+n]
                let value = self.load32(self.at(lo, n)?)?;
                self.set_p(hi, value);
            }
            0x35 => self.store32(address::<M>(n)?, self.p(lo))?,                     // stp [addr], pS
            0x36 | 0x37 => self.store32(self.at(hi, n)?, self.p(lo))?,          // stp [pP] / [pP+n], pS
            0x38 => {                                                           // pushp pS
                let at = self.grow_stack(4)?;
                self.store32(at, self.p(lo))?;
            }
            0x39 => {                                                           // popp pD
                let at = self.shrink_stack(4)?;
                let value = self.load32(at)?;
                self.set_p(hi, value);
            }

            // 16-bit arithmetic, logic and shifts
            0x40..=0x48 => self.arithmetic(code & 15, hi, self.r(lo)),
            0x50..=0x58 => self.arithmetic(code & 15, hi, n as u16),
            0x60..=0x64 => self.shift(code & 15, hi, self.r(lo))?,
            0x70..=0x74 => self.shift(code & 15, hi, lo.into())?,
            0x68 => {                                                           // not rD
                let result = !self.r(hi);
                self.set_r(hi, result);
                self.cpu.flags = alu::logic(result.into(), 16);
            }
            0x69 => {                                                           // neg rD
                let (result, flags) = alu::sub(0, self.r(hi).into(), false, 16);
                self.set_r(hi, result as u16);
                self.cpu.flags = flags;
            }

            // 32-bit arithmetic and shifts
            0x80..=0x82 => self.arithmetic_pair(code & 7, hi, self.p(lo)),
            0x88..=0x8A => self.arithmetic_pair(code & 7, hi, n),
            0x83..=0x85 => self.shift_pair((code & 7) - 3, hi, self.r(lo).into())?,
            0x8B..=0x8D => self.shift_pair((code & 7) - 3, hi, n)?,
            0x86 => {                                                           // negp pD
                let (result, flags) = alu::sub(0, self.p(hi), false, 32);
                self.set_p(hi, result);
                self.cpu.flags = flags;
            }

            // Multiply and divide. The third register is in `n`.
            0x90 | 0x91 => {                                                    // mul, muls
                let (result, flags) = alu::mul(self.r(lo), self.r(n as u8), code == 0x91);
                self.set_p(hi, result);
                self.cpu.flags = flags;
            }
            0x92 => {                                                           // mulq
                let (result, flags) = alu::mul_fixed(self.r(lo), self.r(n as u8));
                self.set_r(hi, result);
                self.cpu.flags = flags;
            }
            0x93 | 0x94 => {                                                    // div, divs
                let (result, flags) = alu::div(self.p(lo), self.r(n as u8), code == 0x94)?;
                self.set_p(hi, result);
                self.cpu.flags = flags;
            }
            0x95 | 0x96 => {                                                    // mod, mods
                let (result, flags) = alu::remainder(self.p(lo), self.r(n as u8), code == 0x96)?;
                self.set_r(hi, result);
                self.cpu.flags = flags;
            }

            // Floating point
            0xA0..=0xA4 => self.arithmetic_float(code & 15, hi, self.p(lo))?,
            0xB0..=0xB4 => self.arithmetic_float(code & 15, hi, n)?,
            0xA5 | 0xA6 => self.set_float(hi, float::sign(self.p(hi), code == 0xA5)?), // negf, absf
            0xA7 => self.set_float(hi, float::sqrt(self.p(lo))?),               // sqrt pD, pS
            0xA8 => self.set_float(hi, float::sin(self.r(lo))),                 // sin pD, rS
            0xA9 => self.set_float(hi, float::sin(self.r(lo).wrapping_add(0x4000))), // cos pD, rS
            0xAA => {                                                           // atan2 rD, pA, pB
                let angle = float::atan2(self.p(lo), self.p(n as u8))?;
                self.set_r(hi, angle);
                self.cpu.flags = alu::logic(angle.into(), 16);
            }
            0xAB => self.set_float(hi, float::from_integer(self.p(lo))),        // itof pD, pS
            0xAC | 0xAD => self.set_integer(hi, float::to_integer(self.p(lo), code == 0xAD)?), // ftoi, floor
            0xB5 => self.set_p(hi, float::check(n)?),                           // movf pD, #x

            // Jumps and calls
            0xC0 => self.go(n)?,                                                // jmp addr
            0xC1 => self.go(self.p(lo))?,                                       // jmp pP
            0xC2 => self.call(n)?,                                              // call addr
            0xC3 => self.call(self.p(lo))?,                                     // call pP
            0xC4 => {                                                           // ret
                let at = self.shrink_stack(4)?;
                let back = self.load32(at)?;
                self.go(back)?;
            }
            0xC5 => self.return_from_interrupt()?,                              // reti

            // Branches
            0xD0..=0xD9 => if self.branch_taken(code) { self.go(n)? },

            _ => unreachable!("${code:02X} is in the instruction table but not built"),
        }
        Ok(())
    }
}
