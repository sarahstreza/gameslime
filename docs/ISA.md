# gameslime CPU reference

Status: **approved**. The CPU is being built. This page's tables will be generated from the same Rust instruction table that drives the CPU, the assembler and the tests.

This page covers every instruction: 95 opcodes. Memory, video, sound and controllers are in [SPEC.md](SPEC.md).

## Coming from another CPU

These are the differences most likely to cause a bug.

- **Loads and moves never change flags.** To check a value you just loaded, use `test r0, r0`.
- **Carry after `sub` or `cmp` means "borrowed"**, so C=1 means the first number was smaller. The 6502 and ARM do the opposite.
- **`w0` is `r0` and `r1`**, not a separate register. Writing either name changes the other. `w1` is `r2`/`r3`, `w2` is `r4`/`r5`, and `w3` is `r6`/`r7`.
- **`add` and `sub` ignore the carry.** Only `adc` and `sbc` use it, so it never needs clearing first.
- **A trailing `s` means signed, for branches and math**: `jlts`, `muls`, `divs`, `mods`, `exts`. Branches that compare unsigned numbers end in `u`.
- **There is no increment or decrement.** Use `add r0, #1` and `sub r0, #1`.
- **A bare number is only allowed as a jump target.** Elsewhere, `#5` is the number 5, and `[$8005]` is the memory at that address.

## Registers and flags

| Name | Size | Purpose |
|---|---|---|
| `r0`–`r7` | 8 bits | General use; all are interchangeable |
| `w0`–`w3` | 16 bits | The same registers in pairs, low byte first: `w0` = `r1:r0` |
| `PC` | 16 bits | Address of the next instruction |
| `SP` | 16 bits | Address of the last byte pushed; `$F000` when the stack is empty |

| Flag | Bit when pushed | Set when |
|---|---|---|
| Z, zero | 0 | The result is 0 |
| C, carry | 1 | An addition carried out, a subtraction borrowed, or a shift pushed out a 1 |
| N, negative | 2 | The top bit of the result is 1 |
| V, overflow | 3 | A signed addition or subtraction gave a result that does not fit |
| I, interrupts | 4 | Interrupts are allowed (`ei`) |

## Rules for every instruction

- **Length:** one opcode byte, then a fixed number of operand bytes for that opcode. The most is 4 bytes in total.
- **Cost:** 1 cycle per byte read or written, counting the instruction itself. Multiplying adds 4 cycles and dividing adds 8.
- **Order:** all operands are read before any result is written, so `ldw w0, [w0]` and `div w0, w0, r1` are fine.
- **Byte order:** little-endian. The low byte is at the lower address, on the stack too.
- **Wrapping:** arithmetic results wrap to the register's size, and the flags say so.
- **Interrupts** happen only between instructions.

**Reading the tables**

| Notation | Meaning |
|---|---|
| `rD` `rS` `rA` `rB` | Any 8-bit register |
| `wD` `wS` `wA` `wP` | Any 16-bit pair; `wP` holds an address |
| `n`, `nn` | An 8-bit or 16-bit number |
| `addr` | A 16-bit address, normally written as a label |
| `DS`, `0D`, and so on | One byte holding two register numbers, first letter in the high 4 bits. `0` means those bits are 0 |
| `lo` `hi` | The low and high bytes of a 16-bit value |
| ZCNV | These flags are set from the result |
| CV=0 | These flags are cleared |
| – | No operand bytes, or no flags changed |

## Opcode map

The row is the first hex digit and the column is the second. A dot is an illegal opcode, which stops the machine. `$00` and `$FF` are illegal on purpose, so running into empty memory is caught.

| | `0` | `1` | `2` | `3` | `4` | `5` | `6` | `7` | `8` | `9` | `A` | `B` | `C` | `D` | `E` | `F` |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **`$0_`** | · | nop | brk | ei | di | wait | vsync | · | · | · | · | · | · | · | · | · |
| **`$1_`** | mov | mov | ld | ld | ld | st | st | st | push | pop | ext | exts | · | · | · | · |
| **`$2_`** | movw | movw | ldw | ldw | ldw | stw | stw | stw | pushw | popw | · | · | · | · | · | · |
| **`$3_`** | add | adc | sub | sbc | cmp | and | or | xor | test | · | · | · | · | · | · | · |
| **`$4_`** | add | adc | sub | sbc | cmp | and | or | xor | test | · | · | · | · | · | · | · |
| **`$5_`** | shl | shr | sar | rol | ror | · | · | · | not | neg | · | · | · | · | · | · |
| **`$6_`** | shl | shr | sar | rol | ror | · | · | · | · | · | · | · | · | · | · | · |
| **`$7_`** | addw | subw | cmpw | shlw | shrw | sarw | · | · | · | · | · | · | · | · | · | · |
| **`$8_`** | addw | subw | cmpw | shlw | shrw | sarw | · | · | · | · | · | · | · | · | · | · |
| **`$9_`** | mul | muls | div | divs | mod | mods | · | · | · | · | · | · | · | · | · | · |
| **`$A_`** | jmp | jmp | call | call | ret | callf | callf | retf | reti | · | · | · | · | · | · | · |
| **`$B_`** | jeq | jne | jltu | jleu | jgtu | jgeu | jlts | jles | jgts | jges | · | · | · | · | · | · |

## Instructions

### System

| Opcode | Instruction | Bytes after the opcode | Cycles | Flags | Effect | Example | Encoded |
|---|---|---|---|---|---|---|---|
| `$01` | `nop` | – | 1 | – | Do nothing | `nop` | `01` |
| `$02` | `brk` | – | 1 | – | Stop the machine with a report, on purpose | `brk` | `02` |
| `$03` | `ei` | – | 1 | – | Allow interrupts | `ei` | `03` |
| `$04` | `di` | – | 1 | – | Hold off interrupts | `di` | `04` |
| `$05` | `wait` | – | 1 | – | Sleep until the next enabled interrupt has been handled | `wait` | `05` |
| `$06` | `vsync` | – | 1 | – | Sleep until the next start of vertical blank | `vsync` | `06` |

### 8-bit moves

| Opcode | Instruction | Bytes after the opcode | Cycles | Flags | Effect | Example | Encoded |
|---|---|---|---|---|---|---|---|
| `$10` | `mov rD, rS` | `DS` | 2 | – | rD = rS | `mov r2, r1` | `10 21` |
| `$11` | `mov rD, #n` | `0D` `n` | 3 | – | rD = n | `mov r2, #10` | `11 02 0A` |
| `$12` | `ld rD, [addr]` | `0D` `lo` `hi` | 5 | – | Load a byte from addr | `ld r2, [$8000]` | `12 02 00 80` |
| `$13` | `ld rD, [wP]` | `DP` | 3 | – | Load a byte from the address in wP | `ld r2, [w3]` | `13 23` |
| `$14` | `ld rD, [wP+n]` | `DP` `n` | 4 | – | Load a byte from wP + n, n = 0–255 | `ld r2, [w3+5]` | `14 23 05` |
| `$15` | `st [addr], rS` | `0S` `lo` `hi` | 5 | – | Store rS at addr | `st [$8000], r2` | `15 02 00 80` |
| `$16` | `st [wP], rS` | `PS` | 3 | – | Store rS at the address in wP | `st [w3], r2` | `16 32` |
| `$17` | `st [wP+n], rS` | `PS` `n` | 4 | – | Store rS at wP + n, n = 0–255 | `st [w3+5], r2` | `17 32 05` |
| `$18` | `push rS` | `0S` | 3 | – | Push rS | `push r2` | `18 02` |
| `$19` | `pop rD` | `0D` | 3 | – | Pop into rD | `pop r2` | `19 02` |
| `$1A` | `ext wD, rS` | `DS` | 2 | – | wD = rS, widened as an unsigned number | `ext w1, r5` | `1A 15` |
| `$1B` | `exts wD, rS` | `DS` | 2 | – | wD = rS, widened as a signed number | `exts w1, r5` | `1B 15` |

### 16-bit moves

| Opcode | Instruction | Bytes after the opcode | Cycles | Flags | Effect | Example | Encoded |
|---|---|---|---|---|---|---|---|
| `$20` | `movw wD, wS` | `DS` | 2 | – | wD = wS | `movw w2, w1` | `20 21` |
| `$21` | `movw wD, #nn` | `0D` `lo` `hi` | 4 | – | wD = nn | `movw w2, #$1234` | `21 02 34 12` |
| `$22` | `ldw wD, [addr]` | `0D` `lo` `hi` | 6 | – | Load two bytes from addr | `ldw w2, [$8000]` | `22 02 00 80` |
| `$23` | `ldw wD, [wP]` | `DP` | 4 | – | Load two bytes from the address in wP | `ldw w2, [w3]` | `23 23` |
| `$24` | `ldw wD, [wP+n]` | `DP` `n` | 5 | – | Load two bytes from wP + n, n = 0–255 | `ldw w2, [w3+5]` | `24 23 05` |
| `$25` | `stw [addr], wS` | `0S` `lo` `hi` | 6 | – | Store wS at addr | `stw [$8000], w2` | `25 02 00 80` |
| `$26` | `stw [wP], wS` | `PS` | 4 | – | Store wS at the address in wP | `stw [w3], w2` | `26 32` |
| `$27` | `stw [wP+n], wS` | `PS` `n` | 5 | – | Store wS at wP + n, n = 0–255 | `stw [w3+5], w2` | `27 32 05` |
| `$28` | `pushw wS` | `0S` | 4 | – | Push wS | `pushw w2` | `28 02` |
| `$29` | `popw wD` | `0D` | 4 | – | Pop into wD | `popw w2` | `29 02` |

### 8-bit arithmetic and logic

S is a register or a number.

| Opcode | Instruction | Bytes after the opcode | Cycles | Flags | Effect | Example | Encoded |
|---|---|---|---|---|---|---|---|
| `$30` | `add rD, rS` | `DS` | 2 | ZCNV | rD = rD + rS | `add r2, r5` | `30 25` |
| `$31` | `adc rD, rS` | `DS` | 2 | ZCNV | rD = rD + rS + C | `adc r2, r5` | `31 25` |
| `$32` | `sub rD, rS` | `DS` | 2 | ZCNV | rD = rD − rS | `sub r2, r5` | `32 25` |
| `$33` | `sbc rD, rS` | `DS` | 2 | ZCNV | rD = rD − rS − C | `sbc r2, r5` | `33 25` |
| `$34` | `cmp rD, rS` | `DS` | 2 | ZCNV | Set flags for rD − rS; rD is unchanged | `cmp r2, r5` | `34 25` |
| `$35` | `and rD, rS` | `DS` | 2 | ZN, CV=0 | rD = rD & rS | `and r2, r5` | `35 25` |
| `$36` | `or rD, rS` | `DS` | 2 | ZN, CV=0 | rD = rD \| rS | `or r2, r5` | `36 25` |
| `$37` | `xor rD, rS` | `DS` | 2 | ZN, CV=0 | rD = rD ^ rS | `xor r2, r5` | `37 25` |
| `$38` | `test rD, rS` | `DS` | 2 | ZN, CV=0 | Set flags for rD & rS; rD is unchanged | `test r2, r5` | `38 25` |
| `$40` | `add rD, #n` | `0D` `n` | 3 | ZCNV | rD = rD + n | `add r2, #10` | `40 02 0A` |
| `$41` | `adc rD, #n` | `0D` `n` | 3 | ZCNV | rD = rD + n + C | `adc r2, #10` | `41 02 0A` |
| `$42` | `sub rD, #n` | `0D` `n` | 3 | ZCNV | rD = rD − n | `sub r2, #10` | `42 02 0A` |
| `$43` | `sbc rD, #n` | `0D` `n` | 3 | ZCNV | rD = rD − n − C | `sbc r2, #10` | `43 02 0A` |
| `$44` | `cmp rD, #n` | `0D` `n` | 3 | ZCNV | Set flags for rD − n; rD is unchanged | `cmp r2, #10` | `44 02 0A` |
| `$45` | `and rD, #n` | `0D` `n` | 3 | ZN, CV=0 | rD = rD & n | `and r2, #10` | `45 02 0A` |
| `$46` | `or rD, #n` | `0D` `n` | 3 | ZN, CV=0 | rD = rD \| n | `or r2, #10` | `46 02 0A` |
| `$47` | `xor rD, #n` | `0D` `n` | 3 | ZN, CV=0 | rD = rD ^ n | `xor r2, #10` | `47 02 0A` |
| `$48` | `test rD, #n` | `0D` `n` | 3 | ZN, CV=0 | Set flags for rD & n; rD is unchanged | `test r2, #10` | `48 02 0A` |

### 8-bit shifts and single-register operations

The shift count is 0–7. A larger count stops the machine.

| Opcode | Instruction | Bytes after the opcode | Cycles | Flags | Effect | Example | Encoded |
|---|---|---|---|---|---|---|---|
| `$50` | `shl rD, rS` | `DS` | 2 | ZCN, V=0 | Shift rD left by rS bits, filling with 0 | `shl r2, r5` | `50 25` |
| `$51` | `shr rD, rS` | `DS` | 2 | ZCN, V=0 | Shift rD right by rS bits, filling with 0 | `shr r2, r5` | `51 25` |
| `$52` | `sar rD, rS` | `DS` | 2 | ZCN, V=0 | Shift rD right by rS bits, copying the sign bit | `sar r2, r5` | `52 25` |
| `$53` | `rol rD, rS` | `DS` | 2 | ZCN, V=0 | Rotate rD left by rS bits | `rol r2, r5` | `53 25` |
| `$54` | `ror rD, rS` | `DS` | 2 | ZCN, V=0 | Rotate rD right by rS bits | `ror r2, r5` | `54 25` |
| `$58` | `not rD` | `0D` | 2 | ZN, CV=0 | Flip every bit of rD | `not r2` | `58 02` |
| `$59` | `neg rD` | `0D` | 2 | ZCNV | rD = 0 − rD, with flags as for sub | `neg r2` | `59 02` |
| `$60` | `shl rD, #n` | `0D` `n` | 3 | ZCN, V=0 | Shift rD left by n bits, filling with 0 | `shl r2, #3` | `60 02 03` |
| `$61` | `shr rD, #n` | `0D` `n` | 3 | ZCN, V=0 | Shift rD right by n bits, filling with 0 | `shr r2, #3` | `61 02 03` |
| `$62` | `sar rD, #n` | `0D` `n` | 3 | ZCN, V=0 | Shift rD right by n bits, copying the sign bit | `sar r2, #3` | `62 02 03` |
| `$63` | `rol rD, #n` | `0D` `n` | 3 | ZCN, V=0 | Rotate rD left by n bits | `rol r2, #3` | `63 02 03` |
| `$64` | `ror rD, #n` | `0D` `n` | 3 | ZCN, V=0 | Rotate rD right by n bits | `ror r2, #3` | `64 02 03` |

### 16-bit arithmetic and shifts

Flags describe the 16-bit result. The shift count is 0–15. A larger count stops the machine.

| Opcode | Instruction | Bytes after the opcode | Cycles | Flags | Effect | Example | Encoded |
|---|---|---|---|---|---|---|---|
| `$70` | `addw wD, wS` | `DS` | 2 | ZCNV | wD = wD + wS | `addw w1, w3` | `70 13` |
| `$71` | `subw wD, wS` | `DS` | 2 | ZCNV | wD = wD − wS | `subw w1, w3` | `71 13` |
| `$72` | `cmpw wD, wS` | `DS` | 2 | ZCNV | Set flags for wD − wS; wD is unchanged | `cmpw w1, w3` | `72 13` |
| `$73` | `shlw wD, rS` | `DS` | 2 | ZCN, V=0 | Shift wD left by rS bits, filling with 0 | `shlw w1, r5` | `73 15` |
| `$74` | `shrw wD, rS` | `DS` | 2 | ZCN, V=0 | Shift wD right by rS bits, filling with 0 | `shrw w1, r5` | `74 15` |
| `$75` | `sarw wD, rS` | `DS` | 2 | ZCN, V=0 | Shift wD right by rS bits, copying the sign bit | `sarw w1, r5` | `75 15` |
| `$80` | `addw wD, #nn` | `0D` `lo` `hi` | 4 | ZCNV | wD = wD + nn | `addw w1, #$1234` | `80 01 34 12` |
| `$81` | `subw wD, #nn` | `0D` `lo` `hi` | 4 | ZCNV | wD = wD − nn | `subw w1, #$1234` | `81 01 34 12` |
| `$82` | `cmpw wD, #nn` | `0D` `lo` `hi` | 4 | ZCNV | Set flags for wD − nn; wD is unchanged | `cmpw w1, #$1234` | `82 01 34 12` |
| `$83` | `shlw wD, #n` | `0D` `n` | 3 | ZCN, V=0 | Shift wD left by n bits, filling with 0 | `shlw w1, #3` | `83 01 03` |
| `$84` | `shrw wD, #n` | `0D` `n` | 3 | ZCN, V=0 | Shift wD right by n bits, filling with 0 | `shrw w1, #3` | `84 01 03` |
| `$85` | `sarw wD, #n` | `0D` `n` | 3 | ZCN, V=0 | Shift wD right by n bits, copying the sign bit | `sarw w1, #3` | `85 01 03` |

### Multiply and divide

| Opcode | Instruction | Bytes after the opcode | Cycles | Flags | Effect | Example | Encoded |
|---|---|---|---|---|---|---|---|
| `$90` | `mul wD, rA, rB` | `DA` `0B` | 7 | ZCN, V=0 | wD = rA × rB, unsigned | `mul w0, r2, r3` | `90 02 03` |
| `$91` | `muls wD, rA, rB` | `DA` `0B` | 7 | ZCN, V=0 | wD = rA × rB, signed | `muls w0, r2, r3` | `91 02 03` |
| `$92` | `div wD, wA, rB` | `DA` `0B` | 11 | ZN, CV=0 | wD = wA ÷ rB, unsigned | `div w0, w1, r5` | `92 01 05` |
| `$93` | `divs wD, wA, rB` | `DA` `0B` | 11 | ZN, CV=0 | wD = wA ÷ rB, signed | `divs w0, w1, r5` | `93 01 05` |
| `$94` | `mod rD, wA, rB` | `DA` `0B` | 11 | ZN, CV=0 | rD = remainder of wA ÷ rB, unsigned | `mod r0, w1, r5` | `94 01 05` |
| `$95` | `mods rD, wA, rB` | `DA` `0B` | 11 | ZN, CV=0 | rD = remainder of wA ÷ rB, signed | `mods r0, w1, r5` | `95 01 05` |

### Jumps and calls

| Opcode | Instruction | Bytes after the opcode | Cycles | Flags | Effect | Example | Encoded |
|---|---|---|---|---|---|---|---|
| `$A0` | `jmp addr` | `lo` `hi` | 3 | – | Go to addr | `jmp $0123` | `A0 23 01` |
| `$A1` | `jmp wP` | `0P` | 2 | – | Go to the address in wP | `jmp w1` | `A1 01` |
| `$A2` | `call addr` | `lo` `hi` | 5 | – | Push the return address, go to addr | `call $0123` | `A2 23 01` |
| `$A3` | `call wP` | `0P` | 4 | – | Push the return address, go to the address in wP | `call w2` | `A3 02` |
| `$A4` | `ret` | – | 3 | – | Pop the return address and go there | `ret` | `A4` |
| `$A5` | `callf addr` | `bank` `lo` `hi` | 7 | – | Push the return address, push the bank, show the new bank, go to addr | `callf 2:$4123` | `A5 02 23 41` |
| `$A6` | `callf rB, wP` | `BP` | 5 | – | The same, with the bank in rB and the address in wP | `callf r6, w2` | `A6 62` |
| `$A7` | `retf` | – | 4 | – | Pop the bank and show it, pop the return address and go there | `retf` | `A7` |
| `$A8` | `reti` | – | 4 | All restored | Pop the flags, pop the return address and go there | `reti` | `A8` |

### Branches

Each goes to `addr` if its condition holds, and otherwise continues. The cost is the same either way.

| Opcode | Instruction | Bytes after the opcode | Cycles | Flags | Effect | Example | Encoded |
|---|---|---|---|---|---|---|---|
| `$B0` | `jeq addr` | `lo` `hi` | 3 | – | Go if equal, or result was 0 (Z=1) | `jeq $0123` | `B0 23 01` |
| `$B1` | `jne addr` | `lo` `hi` | 3 | – | Go if not equal, or result was not 0 (Z=0) | `jne $0123` | `B1 23 01` |
| `$B2` | `jltu addr` | `lo` `hi` | 3 | – | Go if less, unsigned (C=1) | `jltu $0123` | `B2 23 01` |
| `$B3` | `jleu addr` | `lo` `hi` | 3 | – | Go if less or equal, unsigned (C=1 or Z=1) | `jleu $0123` | `B3 23 01` |
| `$B4` | `jgtu addr` | `lo` `hi` | 3 | – | Go if greater, unsigned (C=0 and Z=0) | `jgtu $0123` | `B4 23 01` |
| `$B5` | `jgeu addr` | `lo` `hi` | 3 | – | Go if greater or equal, unsigned (C=0) | `jgeu $0123` | `B5 23 01` |
| `$B6` | `jlts addr` | `lo` `hi` | 3 | – | Go if less, signed (N≠V) | `jlts $0123` | `B6 23 01` |
| `$B7` | `jles addr` | `lo` `hi` | 3 | – | Go if less or equal, signed (Z=1 or N≠V) | `jles $0123` | `B7 23 01` |
| `$B8` | `jgts addr` | `lo` `hi` | 3 | – | Go if greater, signed (Z=0 and N=V) | `jgts $0123` | `B8 23 01` |
| `$B9` | `jges addr` | `lo` `hi` | 3 | – | Go if greater or equal, signed (N=V) | `jges $0123` | `B9 23 01` |

## Details

### Flags

- `adc` and `sbc` set Z from their own byte only, not from the whole multi-byte number.
- `neg` sets C unless the register was 0. `neg` of −128 gives −128 and sets V.
- Shifts and rotates set C to the last bit moved out, or to 0 if the count is 0. Rotates do not pass through C.
- After `and`, `or`, `xor`, `test` or `not`, V is 0, so signed branches compare the result with 0: `test r0, r0` then `jlts` goes if r0 is negative.

### Multiplying

- Both forms take two 8-bit numbers and give the full 16-bit product, so the result always fits.
- Z and N describe the 16-bit product.
- C is set if the product does not fit in one byte: over 255 for `mul`, or outside −128 to 127 for `muls`.

### Dividing

- The number divided is 16 bits and the divisor is 8 bits. The quotient is 16 bits and the remainder is 8 bits.
- To divide an 8-bit number, widen it first: `ext` for unsigned, `exts` for signed.
- Signed division rounds toward zero, and the remainder takes the sign of the number divided, as in C and Rust: −7 ÷ 2 is −3, remainder −1.
- Dividing by 0 stops the machine. So does `divs` of −32,768 by −1, whose answer does not fit. `mods` of the same numbers is 0.

### Stack

- `push` lowers `SP` by 1 and then stores. `pop` loads and then raises it.
- `callf` pushes the return address and then the bank. An interrupt pushes `PC` and then the flags.
- If an interrupt arrives during a `vsync` sleep, the pushed flags also carry bit 5, set to show the sleep, and bit 6, the lowest bit of the number of vertical blanks so far. `reti` uses them to resume the sleep, or to end it if a vertical blank began during the handler. They are 0 at all other times.

### What stops the machine

In the CPU itself, on top of the [full list](SPEC.md#when-the-machine-stops):

- An illegal opcode, or a register number that does not exist, such as 8 for `rD` or 4 for `wP`
- A nonzero digit where the tables show `0`
- A shift count that is too large
- Dividing by 0, or a signed quotient that does not fit
- An address that passes `$FFFF`, such as `[w0+5]` when `w0` is `$FFFE`
- `popw`, `pop` or a return with too little on the stack, or a push that would reach the game's variables
- `reti` when the pushed flags have bit 7 set, or bit 6 without bit 5

## Calling convention

Every routine follows these rules, so any routine can be called without reading its code.

- **Arguments** go in `w0`, then `w1`. Byte arguments go in `r0`, `r1`, `r2`, `r3`, in that order.
- **Results** come back the same way.
- **A routine may change `w0`, `w1` and the flags.** Assume they are lost after any `call` or `callf`, apart from results.
- **A routine preserves `w2` and `w3`.** If it uses them, it pushes them first and pops them before returning.
- For more arguments, pass a pointer to them in work RAM.
- For `call wP` and `callf rB, wP`, put the target in `w2` or `w3` and the bank in the other pair, leaving `w0` and `w1` for arguments.
- **Interrupt handlers preserve every register they use**, `w0` and `w1` included. The built-in copy macros change nothing.
- Start each routine with a comment that names its arguments and results.

```asm
; Distance between two positions.
; In: r0 = first, r1 = second. Out: r0 = distance.
distance:
        sub  r0, r1
        jgeu @positive
        neg  r0
@positive:
        ret

; Total distance from one position to two others.
; In: r0 = position, r2 = first target, r3 = second target. Out: r0 = total.
total_distance:
        pushw w2                      ; preserved, so save them before use
        pushw w3
        mov  r4, r0                   ; keep the position across the call
        mov  r5, r3                   ; and the second target
        mov  r1, r2
        call distance
        mov  r6, r0
        mov  r0, r4
        mov  r1, r5
        call distance
        add  r0, r6
        popw w3
        popw w2
        ret
```

## Common patterns

The tables, routines and variables that an example uses are part of it, so each one assembles on its own.

**Read a table entry**

```asm
; In: r0 = level. Out: r0 = its speed.
level_speed:
        ext  w0, r0
        addw w0, #speeds
        ld   r0, [w0]
        ret
speeds: .byte 1, 2, 3, 5
```

**Repeat 10 times:** count in `w2` or `w3`, which calls leave alone

```asm
draw_row:
        pushw w2
        mov  r4, #0
@next:  mov  r0, r4                   ; column to draw
        call draw_brick
        add  r4, #1
        cmp  r4, #10
        jne  @next
        popw w2
        ret

; In: r0 = column.
draw_brick:
        ret
```

**Move by a fraction of a pixel:** keep the position in 1/256ths of a pixel

```asm
        .var ball_x, 2
        .var ball_speed_x, 2          ; may be negative

move_ball:
        ldw  w0, [ball_x]
        ldw  w1, [ball_speed_x]
        addw w0, w1
        stw  [ball_x], w0
        st   [SPRITE0_X], r1          ; r1 is the whole-pixel part
        ret
```

**Go to one of several routines**

```asm
; In: r0 = state, 0-2.
run_state:
        ext  w0, r0
        shlw w0, #1                   ; addresses are 2 bytes each
        addw w0, #states
        ldw  w0, [w0]
        jmp  w0                       ; the chosen routine returns to our caller
states: .word title_screen, playing, game_over

title_screen:
        ret
playing:
        ret
game_over:
        ret
```

**Divide a signed byte**

```asm
; In: r0 = number, r1 = divisor. Out: r0 = quotient.
divide_signed:
        mov  r2, r1                   ; exts is about to overwrite r1
        exts w0, r0
        divs w0, w0, r2
        ret
```
