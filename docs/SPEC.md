# gameslime hardware spec

Status: **second draft, for review**. Nothing here is built yet.

**Rule for every choice:** "optimized for AI" covers both the console and this codebase.

- *The console:* a model with only this document in context should write a correct game. So: one way to do each thing, uniform records, no hidden state.
- *The codebase:* small modules, one source of truth for each fact, and every result checkable from the command line.

## CPU: 8-bit, 9.8304 MHz

- Eight 8-bit registers `r0`–`r7`, which pair into four 16-bit pointers `w0`–`w3` (`w0` = `r1:r0`, low byte in `r0`). Also `PC`, `SP` and flags `Z C N V`. Little-endian.
- Any register works in any instruction. About 80 opcodes, each one byte plus fixed operands (1–4 bytes total). One opcode is one mnemonic and operand form.
- **8-bit:** `mov ld st push pop add adc sub sbc cmp and or xor test not neg shl shr sar rol ror mul`. **16-bit:** `movw ldw stw addw subw cmpw`. **Flow:** `jmp call ret callf retf reti`, branches, `wait` (sleep until interrupt), `ei di brk nop`.
- Addresses are `[label]`, `[w0]` or `[w0+5]`. Only arithmetic, logic and compare instructions change flags.
- Branches name their meaning (`jeq jne jltu jgeu jlts jges`) and reach any address. Carry after `sub`/`cmp` means "borrowed".
- Cost: 1 cycle per byte read or written, instruction bytes included; `mul` adds 4. An illegal opcode stops the machine with a report.

## Memory: 64 KB address space

| Range | Size | Contents |
|---|---|---|
| `$0000–$3FFF` | 16 KB | Cartridge ROM bank 0, always visible; interrupt vectors and cart header at `$0000` |
| `$4000–$7FFF` | 16 KB | Cartridge ROM window: any of 256 banks (4 MB maximum), chosen by `callf` |
| `$8000–$EFFF` | 28 KB | Work RAM; the stack grows down from the top |
| `$F000–$F7FF` | 2 KB | Sprite table |
| `$F800–$FBFF` | 1 KB | Palette |
| `$FC00–$FFFF` | 1 KB | Registers: video, audio, ports, copier, random, debug log |

Three more memories are **outside** this address space. Loads and stores cannot reach them; only the copier can.

| Memory | Size | Contents |
|---|---|---|
| Video RAM | 64 KB | Tiles, tilemaps, sprite images and pixel buffers |
| Audio RAM | 64 KB | PCM samples and custom waveforms |
| Save RAM | 8 KB | Data that outlives the session |

Each has its own addresses, starting at `$0000`, and no fixed layout: the game decides what goes where. The video unit (GPU) and the sound processing unit (SPU) wrap from `$FFFF` to `$0000` when reading.

## ROM banks

- The cartridge ROM is one linear block of up to 4 MB. Bank N is the 16 KB at ROM offset N × `$4000`.
- Bank 0 is always at `$0000–$3FFF`. The window at `$4000–$7FFF` shows any bank, and shows bank 0 at reset.
- Banks hold code and the small tables that code reads. Bulk data goes in [assets](#cartridge-assets).

**Far calls are the only way to change the bank.** There is no bank register to write; `ROM_BANK` is read-only.

| Instruction | Effect | Cycles |
|---|---|---|
| `callf label` | Push the return address (2 bytes), then the current bank (1 byte). Show the label's bank and jump to it. | 7 |
| `callf r2, w0` | The same, with the bank in any register and the address in any pair. For tables of routines. | 5 |
| `retf` | Pop the bank and show it, then pop the return address and jump to it. | 4 |

- A `callf` address must be in `$4000–$7FFF` and its bank must exist, or the machine stops with a report.
- `bank(label)` gives a label's bank number, for filling such tables.
- `.bank 2` puts the code that follows it in bank 2. Code before the first `.bank` goes in bank 0.
- A routine called with `callf` is marked `.far`, as in `.far draw_map:`, and ends with `retf`. All others use `call` and `ret`. The assembler reports a `call` to a `.far` routine, a `callf` to any other, and the wrong return instruction.
- **Bank 0 is always visible**, so any bank may `call`, `jmp` to or read a label in bank 0.
- A plain `call`, `jmp`, branch, load or store that names a label in any other bank is an assembler error with a suggested fix:
  ```
  game.asm:48: error: `call draw_map` goes from bank 2 to bank 5
    fix: use `callf draw_map`, declare it as `.far draw_map:` and end it with `retf`
  game.asm:61: error: `ld r0, [enemy_table]` reads bank 5 from bank 2
    fix: move enemy_table to bank 2 or bank 0, or make it an asset
  ```
- Interrupt handlers must be in bank 0. They may use `callf`; its `retf` puts the interrupted code's bank back.

## Cartridge header

The first 64 bytes of bank 0. The assembler writes them. Multi-byte values are little-endian, and "ROM offset" means a position in the linear 4 MB.

| Address | Size | Field |
|---|---|---|
| `$0000` | 2 | Reset vector |
| `$0002` | 2 | Vertical blank vector, 0 if unused |
| `$0004` | 2 | Line vector, 0 if unused |
| `$0006` | 2 | Reserved, 0 |
| `$0008` | 4 | `SLIM` in ASCII |
| `$000C` | 1 | Format version, 1 |
| `$000D` | 1 | Number of the last bank, 0–255 |
| `$000E` | 2 | Number of assets |
| `$0010` | 4 | ROM offset of the asset directory |
| `$0014` | 4 | ROM offset of the control layout, 0 for the standard pad |
| `$0018` | 8 | Game ID in ASCII, zero-padded |
| `$0020` | 32 | Title in UTF-8, zero-padded |

## Cartridge assets

Bulk data lives in typed assets. They share the ROM with code, sit after the last code bank and may cross bank boundaries. Code never reads them directly; the copier does.

**Directory.** One 16-byte entry per asset, in ID order. IDs run from 1 with no gaps, so the entry for an ID is at directory + (ID − 1) × 16. ID 0 is never valid.

| Offset | Size | Field |
|---|---|---|
| +0 | 1 | Type |
| +1 | 1 | Reserved, 0 |
| +2 | 2 | ID |
| +4 | 4 | ROM offset |
| +8 | 4 | Length in bytes |
| +12 | 4 | Type-specific information; unused bytes are 0 |

**Types.** Copies count in elements, not bytes. An asset's length is always a whole number of elements.

| Type | Name | One element | Information at +12 |
|---|---|---|---|
| 1 | `tiles` | One 8×8 tile, 64 bytes | None |
| 2 | `sprites` | One image: 16, 64, 256 or 1,024 bytes | Size (1 byte): 0 = 4×4, 1 = 8×8, 2 = 16×16, 3 = 32×32 |
| 3 | `palette` | One color, 4 bytes: red, green, blue, 0 | None |
| 4 | `tilemap` | One tile entry, 2 bytes | Width (2), height (2), in tiles |
| 5 | `pcm` | One signed 8-bit sample | Rate in Hz (2), loop point in samples (2), `$FFFF` for no loop |
| 6 | `data` | One byte | None |

**In the assembler.** An asset gets a name, and the name stands for its ID. IDs follow source order. Contents come from text art, data directives or a file (PNG for art, WAV for sound, anything for `data`). An asset with `file=` is one line; any other runs to `.endasset`.

```asm
        .asset cave_tiles, tiles, file="cave.png"
        .asset jump_sound, pcm, file="jump.wav", loop=none
        .asset slime_image, sprites, size=8
        .art   ".=0 g=46 k=16"        ; character = palette index
        "..gggg.."
        ".gggggg."
        "gggggggg"
        "ggkggkgg"
        "ggkggkgg"
        "gggggggg"
        "gggkkggg"
        "gggggggg"
        .endasset
```

- `count(name)`, `rate(name)`, `loop(name)`, `width(name)` and `height(name)` give directory values as constants, so code never has to search the directory.
- Built-in macros cover the common copies. Games can define their own with `.macro` and `.endm`.
- Using an asset of the wrong type in a macro, or more elements than it has, is an assembler error with a suggested fix.

## Copier

The copier is the only path to assets, video RAM, audio RAM and save RAM. A copy is described by a 20-byte record in ROM or work RAM. Writing the record's address to the `COPY` register starts it.

```asm
        movw w0, #my_record
        stw  [COPY], w0               ; the copy is finished when the next instruction runs
```

`COPY` must be written with one `stw`. An interrupt can never land in the middle of an instruction, so it can never see or disturb a half-started copy. A one-byte write to `COPY` stops the machine.

### Record

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 1 | `COPY_SOURCE` | Source memory, from the table below |
| +1 | 1 | `COPY_DEST` | Destination memory, from the table below |
| +2 | 1 | `COPY_MODE` | Bit 0: rectangle. Bit 1: skip color 0. Other bits 0 |
| +3 | 1 | | Reserved, 0 |
| +4 | 2 | `COPY_ID` | Asset ID, or the fill value. Ignored for other sources |
| +6 | 4 | `COPY_FIRST` | First element for an asset, first address for other memories. Ignored for fills |
| +10 | 2 | `COPY_COUNT` | Linear: number of elements. Rectangle: bytes per row |
| +12 | 2 | `COPY_TO` | First destination address |
| +14 | 2 | `COPY_ROWS` | Rectangle: number of rows |
| +16 | 2 | `COPY_FROM_STRIDE` | Rectangle: bytes from one source row to the next. Ignored for fills |
| +18 | 2 | `COPY_TO_STRIDE` | Rectangle: bytes from one destination row to the next |

| Code | Memory | Source | Destination | Addresses | One element |
|---|---|---|---|---|---|
| 1 | Asset | Yes | No | By element | By asset type |
| 2 | Work RAM, sprite table, palette | Yes | Yes | `$8000–$FBFF` | 1 byte |
| 3 | Video RAM | Yes | Yes | `$0000–$FFFF` | 1 byte |
| 4 | Audio RAM | Yes | Yes | `$0000–$FFFF` | 1 byte |
| 5 | Save RAM | Yes | Yes | `$0000–$1FFF` | 1 byte |
| 6 | Fill with a byte | Yes | No | None | 1 byte: the low byte of `COPY_ID` |
| 7 | Fill with a 2-byte value | Yes | No | None | 2 bytes: all of `COPY_ID`, for tile entries |

Code 0 is invalid, so an empty record is caught.

### Rules

- **Linear** copies ignore the row and stride fields.
- **Rectangle** copies count bytes, so they work on any asset. The source still starts at element `COPY_FIRST`. A 2-byte fill needs an even row length and restarts its pattern on each row.
- **Skip color 0** leaves the destination alone wherever the source byte is 0. It cannot be combined with a fill.
- **Overlap** is safe: the result is as if the whole source were read before anything was written.
- **Cost:** the CPU halts for 1 cycle per byte read or written. That includes the 20-byte record, the 16-byte directory entry for an asset, and nothing for the write of a skipped pixel.
- Video and sound keep running. The whole result is in place from the moment the copy starts; the halt is its price. Interrupts wait until the copy ends, then run as usual.
- **Range:** every source and destination byte is checked before anything is written. The machine stops with a report if any byte is outside its asset or memory, the asset ID does not exist, a code or mode is invalid, or a rectangle has 0 rows. A count of 0 is allowed and copies nothing.

### Macros

Each macro builds a record in the current bank at assembly time and starts it. Registers and flags are unchanged. Leaving out `first` and `count` copies the whole asset.

| Macro | Purpose |
|---|---|
| `copy_tiles name, first=, count=, to=tile(n)` | Tiles to video RAM |
| `copy_sprites name, first=, count=, to=video(a)` | Sprite images to video RAM |
| `copy_palette name, first=, count=, to=color(n)` | Colors to the palette |
| `copy_map name, x=, y=, width=, height=, to=video(a), col=, row=` | Part of a tilemap into a 32×32 layer map |
| `copy_pcm name, first=, count=, to=audio(a)` | Samples to audio RAM |
| `copy_data name, first=, count=, to=` | Raw bytes to any destination |
| `draw_image name, first=, to=video(a), stride=` | One sprite image into a pixel buffer, skipping color 0 |
| `save_write from=ram(a), count=, to=save(a)` | Work RAM to save RAM |
| `save_read from=save(a), count=, to=ram(a)` | Save RAM to work RAM |
| `fill_bytes value, count=, to=` / `fill_words value, count=, to=` | Fills |

`to=` names both the memory and the place: `ram(address)`, `video(address)`, `audio(address)`, `save(address)`, `tile(n)` for video RAM address n × 64, or `color(n)` for palette entry n. For values known only while the game runs, build the record in work RAM using the field names above.

**Example.** 25 tiles, starting at tile 8 of `cave_tiles` (asset 1), to tile slot 0:

```asm
        copy_tiles cave_tiles, first=8, count=25, to=tile(0)
; record: 01 03 00 00  01 00  08 00 00 00  19 00  00 00  00 00  00 00  00 00
```

It costs 20 + 16 + 1,600 read + 1,600 written = 3,236 cycles, a little over 3 of the frame's 160 lines. Copying a full 16 KB screen costs about 32,800 cycles, 20% of a frame.

## Save data

- Every cartridge has 8 KB of save RAM, reached only through the copier.
- A game that has never saved finds all zeros. Games should store a marker value of their own, and check it before trusting the rest.
- **Web page:** loads save RAM before the game starts, and stores it at the end of any frame in which a copy wrote to it. Saves are filed under the header's game ID, so an updated game keeps its saves.
- **Headless runner:** starts with zeros, or with `--save-in game.sav`, and writes the final contents with `--save-out game.sav`. The file is the raw 8,192 bytes.

## Video: 128×128, 60 frames per second

- **One byte is one pixel** everywhere: a palette index, with 0 transparent. The palette holds 256 RGB colors, 4 bytes each, and starts as the xterm 256-color set.
- **4 background layers**, each off, tiles or pixels, with its own scroll position. *Tiles:* a 32×32 wrapping map of 8×8 tiles; each 2-byte entry holds tile number, flip X/Y and a color offset. *Pixels:* a buffer of any size up to 128×128 at any video RAM address. A full-screen buffer takes 16 KB, a quarter of video RAM.
- **256 sprites**, 8 bytes each: signed X, signed Y, video RAM address of the image (2), attributes (on, size 4/8/16/32, flip X/Y, layer), color offset, 2 spare. No per-line limit.
- **Order:** layers 0 to 3, back to front. A sprite draws just above its layer; higher-numbered sprites draw on top.
- 160 lines of 1,024 cycles (128 visible, 32 blank). Interrupts: vertical blank and one chosen line.

## Audio: stereo, 48 kHz, 8 channels

- **6 identical synth channels:** pulse (variable width), triangle, saw, sine, noise or a custom wave (32 signed bytes in audio RAM), with an attack/decay/sustain/release envelope. Pitch is a MIDI note plus a 1/256-semitone fraction, so `$4500` is A440.
- **2 PCM channels:** signed 8-bit samples played only from audio RAM, never from ROM, with start, length, loop point and rate. All of audio RAM holds about 6 seconds at 11 kHz; a longer sound can be fed in pieces to a looping buffer.
- **Mixer:** left and right volume per channel, plus master volume.

## Controllers: 4 ports

- Each port is the same 16-byte block, updated once per frame: type, connected, buttons held / pressed / released (16 each), 4 signed axes, touch X/Y.
- **Standard pad:** SNES layout (D-pad, A B X Y, L R, Start, Select).
- **Custom:** the cartridge lists its own buttons, sticks, sliders and touch areas with labels and positions. The phone page draws them and they fill the same block.
- Touch drives port 1. Bluetooth gamepads can take any port.

## Cartridge and tools

- **Cartridge:** one `.slime` file is the ROM image, header included. One `.asm` source builds it.
- **Core:** a Rust library with no browser, clock, file or thread access. The same ROM, inputs, random seed and starting save RAM give identical frames, sound and memory on every platform. The web page and the command line are thin shells around it.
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
