# gameslime hardware spec

Status: **draft for review**. Nothing here is built yet.

**Rule for every choice:** "optimized for AI" covers both the console and this codebase.

- *The console:* a model with only this page in context should write a correct game. So: one way to do each thing, uniform records, no hidden state.
- *The codebase:* small modules, one source of truth for each fact, and every result checkable from the command line.

## CPU: 8-bit, 9.8304 MHz

- Eight 8-bit registers `r0`–`r7`, which pair into four 16-bit pointers `w0`–`w3` (`w0` = `r1:r0`, low byte in `r0`). Also `PC`, `SP` and flags `Z C N V`. Little-endian.
- Any register works in any instruction. About 80 opcodes, each one byte plus fixed operands (1–4 bytes total). One opcode is one mnemonic and operand form.
- **8-bit:** `mov ld st push pop add adc sub sbc cmp and or xor test not neg shl shr sar rol ror mul`. **16-bit:** `movw ldw stw addw subw cmpw`. **Flow:** `jmp call ret reti`, branches, `wait` (sleep until interrupt), `ei di brk nop`.
- Addresses are `[label]`, `[w0]` or `[w0+5]`. Only arithmetic, logic and compare instructions change flags.
- Branches name their meaning (`jeq jne jltu jgeu jlts jges`) and reach any address. Carry after `sub`/`cmp` means "borrowed".
- Cost: 1 cycle per byte read or written, instruction bytes included; `mul` adds 4. An illegal opcode stops the machine with a report.

## Memory: 64 KB address space

| Range | Size | Contents |
|---|---|---|
| `$0000–$3FFF` | 16 KB | Cartridge ROM bank 0, always visible; interrupt vectors at `$0000` |
| `$4000–$7FFF` | 16 KB | Cartridge ROM window, any of 256 banks (4 MB maximum) |
| `$8000–$BFFF` | 16 KB | Video RAM window, any of 4 banks (64 KB total) |
| `$C000–$EFFF` | 12 KB | Work RAM; stack grows down from the top |
| `$F000–$F7FF` | 2 KB | Sprite table |
| `$F800–$FBFF` | 1 KB | Palette |
| `$FC00–$FFFF` | 1 KB | Registers: video, audio, ports, copier, random, debug log |

The **copier** moves or fills blocks between ROM, work RAM and video RAM without touching the bank windows.

## Video: 128×128, 60 frames per second

- **One byte is one pixel** everywhere: a palette index, with 0 transparent. The palette holds 256 RGB colors, 4 bytes each, and starts as the xterm 256-color set.
- **4 background layers**, each off, tiles or pixels, with its own scroll position. *Tiles:* a 32×32 wrapping map of 8×8 tiles; each 2-byte entry holds tile number, flip X/Y and a color offset. *Pixels:* a buffer of any size up to 128×128 at any video RAM address. A full-screen buffer takes 16 KB, exactly one bank.
- **256 sprites**, 8 bytes each: signed X, signed Y, image address (2), attributes (on, size 4/8/16/32, flip X/Y, layer), color offset, 2 spare. No per-line limit.
- **Order:** layers 0 to 3, back to front. A sprite draws just above its layer; higher-numbered sprites draw on top.
- 160 lines of 1,024 cycles (128 visible, 32 blank). Interrupts: vertical blank and one chosen line.

## Audio: stereo, 48 kHz, 8 channels

- **6 identical synth channels:** pulse (variable width), triangle, saw, sine, noise or a 32-step custom wave, with an attack/decay/sustain/release envelope. Pitch is a MIDI note plus a 1/256-semitone fraction, so `$4500` is A440.
- **2 PCM channels:** 8-bit samples played straight from cartridge ROM, with start, length, loop point and rate.
- **Mixer:** left and right volume per channel, plus master volume.

## Controllers: 4 ports

- Each port is the same 16-byte block, updated once per frame: type, connected, buttons held / pressed / released (16 each), 4 signed axes, touch X/Y.
- **Standard pad:** SNES layout (D-pad, A B X Y, L R, Start, Select).
- **Custom:** the cartridge lists its own buttons, sticks, sliders and touch areas with labels and positions. The phone page draws them and they fill the same block.
- Touch drives port 1. Bluetooth gamepads can take any port.

## Cartridge and tools

- **Cartridge:** one `.slime` file holds the header, title, control layout and ROM. One `.asm` source builds it; art can be drawn as text in the source.
- **Core:** a Rust library with no browser, clock, file or thread access. The same ROM, inputs and random seed give identical frames, sound and memory on every platform. The web page and the command line are thin shells around it.
- **Headless runner:** plays a ROM for N frames with scripted input, then writes a PNG screenshot, a WAV of the sound and a memory dump. `game.input` holds lines such as `60 port1 +right`.
  `slime run game.slime --frames 600 --input game.input --png out.png --wav out.wav --dump out.bin`
- **Assembler errors** give the line, the problem and a suggested fix, and one run reports every error:
  ```
  game.asm:12: error: unknown register `r9` in `add r9, #1`
    fix: use r0-r7
  ```
- **One instruction table** in Rust drives the CPU, assembler, reference page and tests, so they cannot disagree.

## What the assembly looks like

```asm
        ld   r0, [PORT1_HELD]     ; move sprite 0 right while Right is held
        test r0, #BTN_RIGHT
        jeq  done
        ld   r1, [SPRITE0_X]
        add  r1, #1
        st   [SPRITE0_X], r1
done:   wait                      ; sleep until the next interrupt
```
