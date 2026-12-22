# Game Slime hardware spec

Status: **reviewed**. The CPU, the assembler, the copier, video, sound and standard pads are built. Custom controls are not.

**Rule for every choice:** "optimized for AI" covers both the console and this codebase.

- *The console:* a model with only this document, the [CPU reference](ISA.md) and the [assembler reference](ASM.md) in context should write a correct game. So: one way to do each thing, uniform records, no hidden state.
- *The codebase:* small modules, one source of truth for each fact, and every result checkable from the command line.

## CPU: 8-bit, 9.8304 MHz

The [CPU reference](ISA.md) documents all 95 opcodes. In short:

- Eight 8-bit registers `r0`–`r7`, which pair into four 16-bit pointers `w0`–`w3` (`w0` = `r1:r0`, low byte in `r0`). Also `PC`, `SP` and flags `Z C N V`. Little-endian.
- Any register works in any instruction. One opcode is one mnemonic and operand form, 1–4 bytes long.
- Addresses are `[label]`, `[w0]` or `[w0+5]`. Loads and moves never change flags.
- Branches name their meaning, such as `jltu` for "jump if less, unsigned", and reach any address.
- Multiply, divide and remainder are built in, signed and unsigned.
- Routines take arguments and return results in `w0` and `w1`, and preserve `w2` and `w3`: the [calling convention](ISA.md#calling-convention).
- **Cost:** 1 cycle per byte read or written, instruction bytes included. Multiplying adds 4 and dividing adds 8.

### Interrupts and sleeping


- There are two interrupts: vertical blank (the start of line 128) and one chosen line. `INT_ENABLE` picks which can happen; `ei` and `di` allow or hold off both. An interrupt held off by `di` or a copy runs as soon as it can, once. Turning it off in `INT_ENABLE` drops it if it is waiting. Vertical blank goes first if both are due.
- An interrupt pushes `PC` and the flags, turns interrupts off and jumps through its vector (5 cycles). `reti` undoes all three. Handlers must push and pop any registers they use.
- **`vsync`** sleeps until the next start of vertical blank, and nothing else ends it. It works whether or not interrupts are on. If a line interrupt happens meanwhile, its handler runs and the sleep continues. If the vertical blank interrupt is on, its handler runs before the code after `vsync`.
- **`wait`** sleeps until any enabled interrupt, runs its handler, then continues.
- Both always sleep until the *next* event, never one that has already passed. A game loop that overruns its frame therefore drops to the next one.

### Reset

The machine starts at line 0 of frame 0. All RAM and registers are 0, except: `PC` comes from the reset vector, `SP` is `$F000`, the palette holds the xterm colors, both master volumes are 255, and save RAM holds the saved data. Interrupts are off.

## Memory: 64 KB address space

| Range | Size | Contents |
|---|---|---|
| `$0000–$3FFF` | 16 KB | Cartridge ROM bank 0, always visible; interrupt vectors and cart header at `$0000` |
| `$4000–$7FFF` | 16 KB | Cartridge ROM window: any of 256 banks (4 MB maximum), chosen by `callf` |
| `$8000–$EFFF` | 28 KB | Work RAM; variables grow up from the bottom and the stack grows down from the top |
| `$F000–$F7FF` | 2 KB | Sprite table |
| `$F800–$FBFF` | 1 KB | Palette |
| `$FC00–$FFFF` | 1 KB | [Registers](#registers) |

**Variables and the stack share work RAM.** The assembler places variables from `$8000` upward in source order and stores the first address after them in the cart header. A push that would go below that address stops the machine, so the stack can never overwrite a variable. RAM used without declaring it has no such protection.

Three more memories are **outside** this address space. Loads and stores cannot reach them; only the copier can.

| Memory | Size | Contents |
|---|---|---|
| Video RAM | 64 KB | Tiles, tilemaps, sprite images and pixel buffers |
| Audio RAM | 64 KB | PCM samples and custom waveforms |
| Save RAM | 8 KB | Data that outlives the session |

Each has its own addresses, starting at `$0000`, and no fixed layout: the game decides what goes where. The video unit is the GPU, and the sound processing unit is the SPU.

## ROM banks

- The cartridge ROM is one linear block of up to 4 MB. Bank N is the 16 KB at ROM offset N × `$4000`.
- Bank 0 is always at `$0000–$3FFF`. The window at `$4000–$7FFF` shows any bank, and shows bank 0 at reset.
- Banks hold code and the small tables that code reads. Bulk data goes in [assets](#cartridge-assets).

**Far calls are the only way to change the bank.** There is no bank register to write; `ROM_BANK` is read-only.

| Instruction | Effect | Cycles |
|---|---|---|
| `callf label` | Push the return address (2 bytes), then the current bank (1 byte). Show the label's bank and jump to it. | 7 |
| `callf r6, w2` | The same, with the bank in any register and the address in any pair. For tables of routines. | 5 |
| `retf` | Pop the bank and show it, then pop the return address and jump to it. | 4 |

- A `callf` address must be in `$4000–$7FFF` and its bank must exist, or the machine stops with a report.
- `.bank 2` puts the code that follows it in bank 2. Code before the first `.bank` goes in bank 0.
- A routine called with `callf` is marked `.far`, as in `.far draw_map:`, and ends with `retf`. All others use `call` and `ret`. The [assembler](ASM.md) reports a `call` to a `.far` routine, a `callf` to any other, and the wrong return instruction.
- **Bank 0 is always visible**, so any bank may `call`, `jmp` to or read a label in bank 0.
- **Every other use of a label in another switchable bank is an assembler error** with a suggested fix. That covers jumps, branches, loads, stores, `#label` and data such as `.word label`. It applies in bank 0 too, because code there cannot know which bank is showing.
  ```
  game.asm:48: error: `call draw_map` goes from bank 2 to bank 5
    fix: use `callf draw_map`, declare it as `.far draw_map:` and end it with `retf`
  game.asm:61: error: `ld r0, [enemy_table]` reads bank 5 from bank 2
    fix: move enemy_table to bank 2 or bank 0, or make it an asset
  game.asm:70: error: `movw w0, #draw_map` takes an address in bank 5 from bank 2
    fix: use `faraddr(draw_map)` with `bank(draw_map)` and `callf`
  ```
- **For tables of far routines**, `faraddr(label)` gives the address of a `.far` routine in any bank and `bank(label)` gives its bank. These two are the only way to name another bank's label outside a direct `callf`. The assembler reference has a [worked example](ASM.md#tables-of-far-routines).
- **Pointers passed to a far routine must point to bank 0 or work RAM.** While the routine runs, the window shows the routine's bank, so a pointer into the caller's bank would read the wrong data. The assembler cannot see this mistake, so copy the data to work RAM or keep it in bank 0.
- Interrupt handlers must be in bank 0. They may use `callf`; its `retf` puts the interrupted code's bank back.

## Cartridge header

The first 64 bytes of bank 0. The assembler writes them. Multi-byte values are little-endian, and "ROM offset" means a position in the linear 4 MB.

| Address | Size | Field |
|---|---|---|
| `$0000` | 2 | Reset vector |
| `$0002` | 2 | Vertical blank vector, 0 if unused |
| `$0004` | 2 | Line vector, 0 if unused |
| `$0006` | 2 | Stack limit: the first address after the variables, `$8000`–`$F000` |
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
| 3 | `palette` | One color, 4 bytes: red, green, blue, ignored | None |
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
        .var saved_palette, 1024

save_palette:
        movw w0, #palette_record
        stw  [COPY], w0               ; the copy is finished when the next instruction runs
        ret

palette_record:                       ; 1,024 bytes from the palette to work RAM
        .byte MEM_RAM, MEM_RAM, 0, 0
        .word 0, PALETTE, 0, 1024, saved_palette, 0, 0, 0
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
- **Rows must not overlap** at the destination: with more than one row, `COPY_TO_STRIDE` is at least the row length. `COPY_FROM_STRIDE` can be anything, and 0 repeats one row.
- **Skip color 0** leaves the destination alone wherever the source byte is 0. It cannot be combined with a fill.
- **Overlap** is safe: the result is as if the whole source were read before anything was written.
- **Cost:** the CPU halts for 1 cycle per byte read or written. That includes the 20-byte record, the 16-byte directory entry for an asset, and nothing for the write of a skipped pixel.
- Video and sound keep running. The whole result is in place from the moment the copy starts; the halt is its price. Interrupts wait until the copy ends, then run as usual.
- **Range:** every source and destination byte is checked before anything is written. The machine stops with a report if any byte is outside its asset or memory, the asset ID does not exist, a code or mode is invalid, or a rectangle has 0 rows or rows that overlap. A count of 0 is allowed and copies nothing.

### Macros

The assembler has a macro for each common copy. It builds the record at assembly time and starts it, and leaves registers and flags unchanged. The [macro table](ASM.md#built-in-macros) lists them all, and shows how to build a record while the game runs.

**Example.** 25 tiles, starting at tile 8 of `cave_tiles` (asset 1), to tile slot 0:

```asm
        .asset cave_tiles, tiles, file="cave.png"

load_tiles:
        copy_tiles cave_tiles, first=8, count=25, to=tile(0)
        ret
; record: 01 03 00 00  01 00  08 00 00 00  19 00  00 00  00 00  00 00  00 00
```

It costs 20 + 16 + 1,600 read + 1,600 written = 3,236 cycles, a little over 3 of the frame's 160 lines. Copying a full 16 KB screen costs about 32,800 cycles, 20% of a frame.

## Save data

- Every cartridge has 8 KB of save RAM, reached only through the copier.
- A game that has never saved finds all zeros. Games should store a marker value of their own, and check it before trusting the rest.
- **Web page:** loads save RAM before the game starts, and stores it at the end of any frame in which a copy wrote to it. Saves are filed under the header's game ID, so an updated game keeps its saves.
- **Headless runner:** starts with zeros, or with `--save-in game.sav`, and writes the final contents with `--save-out game.sav`. The file is the raw 8,192 bytes.

## Video: 128×128, 60 frames per second

- **One byte is one pixel** everywhere: a palette index. A stored 0 is transparent. The palette holds 256 RGB colors, 4 bytes each (red, green, blue, and one that is ignored), and starts as the xterm 256-color set.
- **Backdrop:** palette entry 0 is the color shown wherever no layer or sprite draws. It is black at reset.
- **Color offset:** layers, tile entries and sprites can add an offset to every nonzero pixel, wrapping at 256, to reuse art in other colors. Transparency is decided before the offset.
- **4 background layers**, each off, tiles or pixels, with its own scroll position. *Tiles:* a 32×32 map of 8×8 tiles that wraps at its edges, 2 KB in size. *Pixels:* a buffer of any size up to 128×128, stored row by row at any video RAM address and transparent outside its edges. A full-screen buffer takes 16 KB, a quarter of video RAM.
- **Order:** layers 0 to 3, back to front. A sprite draws just above its layer; higher-numbered sprites draw on top.
- 160 lines of 1,024 cycles: 128 visible, then 32 blank. Each visible line is drawn from the state of memory and registers at its first cycle, so [changes made during a line appear on the next one](#timing-within-a-frame).

**Tile entry**, 2 bytes:

| Bits | Meaning |
|---|---|
| 0–9 | Tile number, 0–1023. Its pixels are at video RAM address number × 64 |
| 10 | Flip X |
| 11 | Flip Y |
| 12–15 | Color bank: adds bank × 16 to nonzero pixels |

**Sprite**, 8 bytes, 256 of them from `$F000`. There is no per-line limit.

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 1 | `X` | Left edge, −128 to 127 |
| +1 | 1 | `Y` | Top edge, −128 to 127 |
| +2 | 2 | `IMAGE` | Video RAM address of the image, stored row by row |
| +4 | 1 | `ATTR` | Bit 0: on. Bits 1–2: size (0 = 4×4, 1 = 8×8, 2 = 16×16, 3 = 32×32). Bit 3: flip X. Bit 4: flip Y. Bits 5–6: layer. Bit 7: 0 |
| +5 | 1 | `COLOR` | Color offset |
| +6 | 2 | `USER` | Free for the game to use |

### Timing within a frame

When several things fall on the same cycle, they happen in this order: an audio sample is taken, the line is drawn, input updates (line 128 only), interrupts become due, and then the next instruction starts. An instruction's reads and writes happen on its first cycle, and its remaining cycles follow.

**A line interrupt's changes appear on the next line.** The line in `LINE_TARGET` is drawn before its interrupt runs. To change the picture from line N on, set `LINE_TARGET` to N − 1. To change it from line 0, use the vertical blank interrupt. The handler has 1,024 cycles before the next line is drawn, and a copy in progress delays it.

This program draws sky on lines 0–63 and ground from line 64:

```asm
        .title  "Horizon"
        .id     "horizon"
        .reset  start
        .vblank show_sky
        .line   show_ground

GROUND_LINE = 64

start:  mov  r0, #GROUND_LINE - 1     ; one line early
        st   [LINE_TARGET], r0
        mov  r0, #INT_VBLANK | INT_LINE
        st   [INT_ENABLE], r0
        ei
loop:   vsync
        jmp  loop

; Runs in vertical blank, so line 0 is already sky.
show_sky:
        pushw w0
        movw w0, #$A050               ; green $A0, red $50
        stw  [PALETTE], w0
        mov  r0, #$F0                 ; blue
        st   [PALETTE + 2], r0
        popw w0
        reti

; Runs on line 63, so line 64 is the first ground line.
show_ground:
        pushw w0
        movw w0, #$8030               ; green $80, red $30
        stw  [PALETTE], w0
        mov  r0, #$20                 ; blue
        st   [PALETTE + 2], r0
        popw w0
        reti
```

## Audio: stereo, 48 kHz, 8 channels

- **6 identical synth channels:** pulse (variable width), triangle, saw, sine, noise or a custom wave (32 signed bytes in audio RAM), with an attack/decay/sustain/release envelope. Pitch is a MIDI note plus a 1/256-semitone fraction, so `$4500` is A440.
- **2 PCM channels:** signed 8-bit samples played only from audio RAM, never from ROM, with start, length, loop point and rate. All of audio RAM holds about 6 seconds at 11 kHz; a longer sound can be fed in pieces to a looping buffer.
- **Mixer:** left and right volume per channel, plus master volume.

### When samples are taken

A frame has 163,840 cycles and 800 samples, so a sample lasts 204.8 cycles. Sample k of a frame (0–799) is taken on cycle k × 1024 ÷ 5, rounded down, counting from the start of line 0. Every line therefore has exactly five samples, at its cycles 0, 204, 409, 614 and 819.

### Exact arithmetic

Two correct implementations must produce the same samples, so every step is defined. All values are integers. ÷ rounds down, and >> shifts right, copying the sign.

**Pitch.** Each synth channel has a 32-bit phase. Its step per sample is `NOTE_STEP[note] × FINE_STEP[fraction] >> 16`, from two tables stored in the repository:
- `NOTE_STEP`, 128 entries: 2³² × frequency ÷ 48,000, rounded to nearest. Note 69 is 440 Hz.
- `FINE_STEP`, 256 entries: 65,536 × 2^(fraction ÷ 3072), rounded to nearest.

**Waves.** A sample is made from the phase `p`, then the step is added to `p`, which wraps.

| Wave | Value |
|---|---|
| Pulse | 127 if `p >> 24` is less than `PULSE`, otherwise −127 |
| Triangle | With t = `p >> 23` (0–511): t − 128 if t is less than 256, otherwise 383 − t |
| Saw | (`p >> 24`) − 128 |
| Sine | `SINE[p >> 24]`, a stored table of 127 × sin(2π × i ÷ 256), rounded to nearest |
| Noise | 127 if bit 0 of the noise register is 1, otherwise −127 |
| Custom | The signed byte at `WAVE_ADDRESS` + (`p >> 27`) |

**Noise.** Each synth channel has a 15-bit noise register. One step computes bit 0 XOR bit 1, shifts the register right by 1, and puts the result in bit 14. The sequence repeats after 32,767 steps. The register steps 16 times per cycle of the channel's pitch: once each time adding the step to the phase carries into bit 28, so a high note can step it several times in one sample.

**Envelope.** Writing 1 to `GATE` sets the phase to 0, the noise register to `$7FFF` and the level to 0, then starts the attack. With t as the number of samples since the stage began:

| Stage | Level | Next stage when |
|---|---|---|
| Attack | 255 × t ÷ (`ATTACK` × 800) | t reaches `ATTACK` × 800 |
| Decay | 255 − (255 − `SUSTAIN`) × t ÷ (`DECAY` × 800) | t reaches `DECAY` × 800 |
| Sustain | `SUSTAIN` | `GATE` is written with 0 |
| Release | L − L × t ÷ (`RELEASE` × 800), where L is the level when release began | t reaches `RELEASE` × 800, then silent |

A stage of 0 frames is skipped. A stage's length is read when the stage starts; `SUSTAIN` is always read live. Each sample uses the current level. Then t goes up by 1, and a stage that has finished gives way to the next, all on that sample's cycle. `LEVEL` reads the level the next sample will use. Writing 0 to `GATE` starts the release from any earlier stage, and does nothing if the channel is already releasing or silent.

**PCM.** For each output sample the channel plays its current sample, then adds `RATE` to a counter that starts at 0. While the counter is at least 48,000, it drops by 48,000 and the position moves on by one. There is no smoothing between samples. `START`, `LENGTH`, `LOOP` and `RATE` are read when `PLAY` is written, so changing them does not affect a sound already playing. `LEFT` and `RIGHT` are read live. When the sound ends, or if `LENGTH` is 0, `PLAY` reads 0. `POSITION` reads 0 while nothing plays.

**Mixing.** A synth channel gives wave × level × volume. A PCM channel gives sample × 255 × volume. For each side, the output is (sum of the 8 channels × master volume) >> 18, limited to −32,768 to 32,767. One channel at full volume reaches about a quarter of the full range, so four can play at full volume without distortion.

## Controllers: 4 ports

- Each port is the same 16-byte block of registers.
- **Input updates once per frame, at the start of vertical blank**, before any interrupt handler runs and before `vsync` returns. It then holds still until the next update. Until the first update, every port register is 0.
- `PRESSED` and `RELEASED` show what changed since the previous update, so each press shows for exactly one frame.
- **Standard pad:** SNES layout. `HELD`, `PRESSED` and `RELEASED` share these bits:

| Byte | Bit 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|---|
| Low, as in `PORT1_HELD` | Up | Down | Left | Right | A | B | X | Y |
| High, as in `PORT1_HELD_HI` | L | R | Start | Select | 0 | 0 | 0 | 0 |

- The low byte is tested with `PAD_UP` to `PAD_Y`, and the high byte with `PAD_HI_L`, `PAD_HI_R`, `PAD_HI_START` and `PAD_HI_SELECT`.
- **Custom:** the cartridge lists its own buttons, sticks, sliders and touch areas with labels and positions. The phone page draws them and they fill the same block. The layout's exact format will be settled after the first game.
- Touch drives port 1. Bluetooth gamepads can take any port.

## Random numbers

- Reading `RANDOM` first updates a 32-bit state, then returns its top byte (bits 24–31):
  state = (state × 1,664,525 + 1,013,904,223) mod 2³²
- Writing a 16-bit seed to `SEED` puts it in both halves of the state: seed × 65,537. `SEED` must be written with one `stw`.
- **The seed at reset is 0.** Every run therefore gets the same numbers, which keeps tests repeatable. The first four bytes are `$3C $47 $D1 $AA`.
- For a different game each time, write `FRAME` to `SEED` when the player first presses a button.

## Phone page

- **The page opens on a list of games**, each with a picture, a line about it and its controls. [`games/directory.json`](../games/directory.json) decides which games it has. The title comes from the cartridge's header, and the picture from playing the game while the page is built.
- **Each game has its own address**, such as `#slimefall`. The Games button and the browser's Back button return to the list. Leaving a game ends it, but its save is kept.
- Portrait: the screen on top, as large as fits, with the touch controls below it. A landscape layout can come later.
- A game starts as soon as it is picked. One opened by its address waits for a Play button first, because phone browsers only allow sound after a tap.
- The console runs at 60 frames per second, whatever the phone's own refresh rate. If the time since the last refresh is within a tenth of a frame of 1, 2, 3 or 4 frames, the page runs exactly that many, so motion is even. A display that is not quite 60 Hz then sets the exact speed.
- The page resamples the sound by up to 1% to match the speaker's clock, and never changes the game's speed for it. The core's samples and the headless runner's WAV are exact.

## Registers

Every address in `$FC00–$FFFF` that is not listed here is unmapped. Two-byte registers should be written with `stw`, so both halves change together.

| Address | Size | Name | Access | Meaning |
|---|---|---|---|---|
| `$FC00` + 16 × layer | 16 | `LAYER0`–`LAYER3` | Read/write | Background layers, below |
| `$FC40` | 1 | `LINE` | Read | Line being drawn, 0–159 |
| `$FC41` | 1 | `LINE_TARGET` | Read/write | Line that raises the line interrupt, at its first cycle |
| `$FC42` | 2 | `FRAME` | Read | Frames since reset; wraps |
| `$FC80` | 1 | `INT_ENABLE` | Read/write | Bit 0: vertical blank. Bit 1: line |
| `$FC82` | 2 | `COPY` | Write | Record address; starts the copier |
| `$FC84` | 1 | `RANDOM` | Read | A new [random byte](#random-numbers) on every read |
| `$FC86` | 2 | `SEED` | Write | Restarts the [random sequence](#random-numbers); needs one `stw` |
| `$FC88` | 1 | `LOG` | Write | Adds one character to the debug log |
| `$FC89` | 1 | `ROM_BANK` | Read | Bank shown in the ROM window |
| `$FD00` + 16 × (port − 1) | 16 | `PORT1`–`PORT4` | Read | Controllers, below |
| `$FE00` + 16 × channel | 16 | `SYNTH0`–`SYNTH5` | Read/write | Synth channels, below |
| `$FE60` + 16 × channel | 16 | `PCM0`–`PCM1` | Read/write | PCM channels, below |
| `$FE80` | 1 | `MASTER_LEFT` | Read/write | Master volume |
| `$FE81` | 1 | `MASTER_RIGHT` | Read/write | Master volume |

Names join the block and the field: `LAYER0_MODE`, `PORT1_HELD`, `SYNTH0_PITCH`, and `SPRITE0_X` for the sprite table. Bytes missing from the blocks below are unmapped.

**Layer**

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 1 | `MODE` | 0 = off, 1 = tiles, 2 = pixels |
| +1 | 1 | `COLOR` | Color offset, added on top of a tile's color bank |
| +2 | 2 | `SCROLL_X` | Signed: which column of the layer is at the left of the screen |
| +4 | 2 | `SCROLL_Y` | Signed: which row of the layer is at the top of the screen |
| +6 | 2 | `ADDRESS` | Video RAM address of the map or buffer |
| +8 | 1 | `WIDTH` | Pixel buffers only: 1–128 |
| +9 | 1 | `HEIGHT` | Pixel buffers only: 1–128 |

**Controller port**

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 1 | `TYPE` | 0 = none, 1 = standard pad, 2 = custom |
| +1 | 1 | `CONNECTED` | 1 if something is plugged in |
| +2 | 2 | `HELD` | Buttons down now |
| +4 | 2 | `PRESSED` | Buttons that went down at this update |
| +6 | 2 | `RELEASED` | Buttons that came up at this update |
| +8 | 4 | `AXIS0`–`AXIS3` | Signed, 1 byte each |
| +12 | 1 | `TOUCH_X` | 0–255 across the touch area |
| +13 | 1 | `TOUCH_Y` | 0–255 down the touch area |
| +14 | 1 | `TOUCHING` | 1 while touched |

**Synth channel**

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 1 | `GATE` | Writing 1 starts the note from its attack; writing 0 starts its release |
| +1 | 1 | `WAVE` | 0 = pulse, 1 = triangle, 2 = saw, 3 = sine, 4 = noise, 5 = custom |
| +2 | 2 | `PITCH` | High byte: MIDI note, 0–127. Low byte: 1/256 semitones |
| +4 | 1 | `PULSE` | Pulse width in 1/256ths; 128 is a square wave |
| +5 | 1 | `ATTACK` | Frames to rise to full level; 0 is instant |
| +6 | 1 | `DECAY` | Frames to fall to the sustain level |
| +7 | 1 | `SUSTAIN` | Level held until release, 0–255 |
| +8 | 1 | `RELEASE` | Frames to fall to silence |
| +9 | 1 | `LEFT` | Left volume |
| +10 | 1 | `RIGHT` | Right volume |
| +11 | 2 | `WAVE_ADDRESS` | Audio RAM address of a custom wave |
| +13 | 1 | `LEVEL` | Read-only: current envelope level, 0 when silent |

**PCM channel**

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 1 | `PLAY` | Writing 1 plays from `START` using the fields below; writing 0 stops. Reads 1 while playing |
| +1 | 1 | `LEFT` | Left volume |
| +2 | 1 | `RIGHT` | Right volume |
| +3 | 2 | `START` | Audio RAM address |
| +5 | 2 | `LENGTH` | Samples to play |
| +7 | 2 | `LOOP` | Sample to return to after the last one; `$FFFF` for no loop |
| +9 | 2 | `RATE` | Samples per second, 1–48,000 |
| +11 | 2 | `POSITION` | Read-only: sample being played |

## When the machine stops

**Anything this specification does not define stops the machine at once**, instead of guessing or corrupting the game. No program can come to depend on an accident.

**CPU**
- An illegal opcode, register number or shift count
- Dividing by 0, or a signed quotient that does not fit
- Running code at `$F000` or above, or an address that passes `$FFFF`
- A `callf` or `retf` to a missing bank, or a `callf` to an address outside `$4000–$7FFF`
- A push that would go below the stack limit in the cart header, or a pop from an empty stack
- `wait` with no interrupt able to happen, or an interrupt whose vector is 0
- `brk`, on purpose

**Memory and registers**
- A write to ROM, an unmapped register or a read-only register
- A read from an unmapped or write-only register
- A one-byte write to `COPY` or `SEED`
- Writing a value the register's table does not list, such as `MODE` 3 or `LINE_TARGET` 200

**Copier**
- An out-of-range copy or an invalid record

**Video**, checked at the start of each visible line for every layer and sprite that is on
- A map, buffer or image that runs past the end of video RAM
- A pixel buffer whose width or height is not 1–128
- A sprite with `ATTR` bit 7 set

**Sound**
- Starting a PCM channel whose samples run past the end of audio RAM, whose loop point is past its last sample (and not `$FFFF`), or whose rate is out of range
- Checked at each sample: a custom wave that runs past the end of audio RAM while its channel is sounding

These are defined, so they do **not** stop it: arithmetic that wraps, reading RAM never written (it is 0), sprites partly or fully off screen, tile maps scrolled past their edge, and color offsets that wrap.

A cartridge with an invalid header, asset directory or control layout does not start, and the report says why.

The report gives the reason, the address and bank, the instruction, the source line, the registers and the last few calls. The web page shows it on screen. The headless runner prints it, still writes every output it was asked for, and exits with an error code.

## Cartridge and tools

- **Cartridge:** one `.slime` file is the ROM image, header included. One `.asm` source builds it.
- **Core:** a Rust library with no browser, clock, file or thread access. The same ROM, inputs and starting save RAM give identical frames, sound and memory on every platform. It uses only integer math, plus lookup tables stored in the repository. Floating point is not allowed, because its results can differ between platforms. The web page and the command line are thin shells around it.
- **Headless runner:** plays a ROM for N frames with scripted input, then writes a PNG of the last frame, a WAV of the sound and a memory dump. It prints the final CPU registers and the debug log. `game.input` holds lines such as `60 port1 +right`, which takes effect at frame 60's input update.
  Several changes can share a line, as in `60 port1 +right +a`. Port 1 always has a pad. Another port gets one at the first line that names it.
  `slime run game.slime --frames 600 --input game.input --png out.png --wav out.wav --dump out.bin`
- **Memory dump:** one 200 KB file with every memory at a fixed place.

  | File offset | Size | Contents |
  |---|---|---|
  | `$00000` | 64 KB | CPU address space, with the ROM bank then showing; write-only and unmapped registers are 0 |
  | `$10000` | 64 KB | Video RAM |
  | `$20000` | 64 KB | Audio RAM |
  | `$30000` | 8 KB | Save RAM |
- **Assembler:** `slime asm game.asm` builds the cartridge. The [reference](ASM.md) covers the whole source language. A test assembles every example in `docs/`.
- **Assembler errors** give the line, the problem and a suggested fix, and one run reports every error:
  ```
  game.asm:12: error: unknown register `r9` in `add r9, #1`
    fix: use r0-r7
  ```
- **Native and WASM builds must agree.** On every push, a test runs the same cartridges in both and compares hashes of every frame and all sound. It also compares registers, memory and timing.
- **One instruction table** in Rust drives the CPU, assembler, reference page and tests, so they cannot disagree.

## A complete program

A slime that walks left and right and stops at the edges of the screen.

```asm
        .title "Slime Walk"
        .id    "slimewlk"
        .reset start

        .asset slime_image, sprites, size=8
        .art   ".=0 g=46 k=16"        ; clear, green, black
        "..gggg.."
        ".gggggg."
        "gggggggg"
        "ggkggkgg"
        "ggkggkgg"
        "gggggggg"
        "gggkkggg"
        "gggggggg"
        .endasset

start:  copy_sprites slime_image, to=video(0)
        movw w0, #0                   ; the image is at video RAM address 0
        stw  [SPRITE0_IMAGE], w0
        mov  r0, #60                  ; middle of the screen
        st   [SPRITE0_X], r0
        st   [SPRITE0_Y], r0
        mov  r0, #SPRITE_ON | SPRITE_8X8
        st   [SPRITE0_ATTR], r0

loop:   vsync                         ; once per frame, with fresh input
        ld   r0, [PORT1_HELD]
        ld   r1, [SPRITE0_X]

        test r0, #PAD_RIGHT
        jeq  try_left                 ; Right is not held
        cmp  r1, #120                 ; 128 minus the sprite's width
        jeq  try_left                 ; already at the right edge
        add  r1, #1

try_left:
        test r0, #PAD_LEFT
        jeq  move                     ; Left is not held
        cmp  r1, #0
        jeq  move                     ; already at the left edge
        sub  r1, #1

move:   st   [SPRITE0_X], r1
        jmp  loop
```

## Plan

1. **First game: built.** Slime Breakout, played with the standard pad, is in [`games/breakout.asm`](../games/breakout.asm).
2. **Second game: built.** Slimefall, a falling-block game in which every cell is a sprite, is in [`games/slimefall.asm`](../games/slimefall.asm).
3. **Third game: in progress.** Galaxy of Slime, a space game made in four stages, is in [`games/galaxy.asm`](../games/galaxy.asm). Its [design](../games/galaxy/DESIGN.md) says which stages are built.
4. **Fourth game: built.** Deep Slime, an exploration game with scrolling rooms, upgrades and bosses, is in [`games/deepslime.asm`](../games/deepslime.asm).
5. **Fifth game: in progress.** Slime Survivors, in which one slime holds off a crowd of 150, is in [`games/survivors.asm`](../games/survivors.asm). Its [design](../games/survivors/DESIGN.md) says what is built.
6. **Custom controls:** settle the layout format next. A later rhythm game, in the style of Guitar Hero, is the case to design for. It needs several lanes held at once and close timing between touch, picture and sound.
