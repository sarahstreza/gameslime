# Game Slime 2 hardware spec

Status: **reviewed**. Everything up to the [3D unit](#3d-unit) is built, and so are the [controllers](#controllers). The rest is not; the [plan](#plan) has the order. Parts without exact field tables get them in the step that builds them.

Game Slime 2 is a second console, not a new version of the first. [Game Slime](../SPEC.md) stays as it is, and so do its games.

**The rules carry over:**

- One way to do each thing, uniform records, no hidden state.
- The same cartridge, inputs and save give the same pictures and sound everywhere. The core uses integer math, except in the CPU's [floating-point instructions](#floating-point).
- Anything the spec does not define stops the machine with a report.

## At a glance

| | Game Slime | Game Slime 2 |
|---|---|---|
| CPU | 8-bit, 9.8304 MHz | 16-bit with floating point, 24.576 MHz |
| Address space | 16-bit, with ROM banks | 24-bit, flat |
| Cartridge | 4 MB | 8 MB |
| Work RAM | 28 KB | 512 KB |
| Video RAM | 64 KB | 2 MB |
| Save RAM | 8 KB | 32 KB |
| Screen | 128×128, 256 colors | 320×240, 32,768 colors |
| Layers | 4 | 4, each can turn, scale and blend |
| Sprites | 256, up to 32×32 | 512, up to 256×256, each can turn, scale and blend |
| 3D | None | 2,000 textured triangles a frame |
| Synth channels | 6 | 12, each a wave or 4-operator FM |
| Sample channels | 2, 8-bit | 8, 16-bit and smoothed |
| Link | None | Up to 4 consoles |

## What was measured

A throwaway trial of the costly parts, in integer-only Rust compiled to WASM, run in Node on one core of a 2.1 GHz Xeon server. A frame lasts 16.7 ms. The server's timings varied by up to about 2× between runs, so each is a range. The phone is a OnePlus Open, in one run in Chrome's engine.

| Work in one frame | Server | Phone |
|---|---|---|
| CPU: 409,600 cycles, about 210,000 instructions | 1.7–2.0 ms | 1.3 ms |
| 2D: 4 turned full-screen layers and 512 turned, blended 32×32 sprites | 1.4–3.6 ms | 1.8 ms |
| Sound: 12 FM channels and 8 smoothed sample channels | about 0.1 ms | 0.1 ms |
| 3D: a scene of 1,992 triangles, transformed, lit and smoothed | 2.0–3.9 ms | – |
| 3D: 2,000 triangles covering 1.8 screens, smoothed | 4.5–6.0 ms | 2.7 ms |
| 3D: 2,000 triangles covering 3.3 screens, smoothed | 7.4–10.7 ms | 4.6 ms |
| 3D: 2,000 triangles covering 5.1 screens, smoothed | 10.3–16.1 ms | 6.6 ms |
| 3D: 2,000 triangles covering 10 screens, smoothed | 24–33 ms | – |

What follows from it:

- **2,000 triangles is affordable. Unlimited pixels are not.** Covering the screen many times over costs more than the triangles do, so the 3D unit needs a budget for pixels as well.
- **The CPU can be generous.** Its share of the frame is small.
- **The phone does everything at once in 7.9 ms**, with 3D over 3.3 screens: under half a frame. The rest is room for slower phones and for what the trial left out.
- **WASM's vector instructions did not clearly help** when the compiler was left to use them, so the design does not count on them.

WebGL would be faster, but its results differ between devices, which would break the rule that every platform draws the same picture.

## CPU: 16-bit, 24.576 MHz

The [CPU reference](ISA.md) documents all 123 opcodes. In short:

- Sixteen 16-bit registers `r0`–`r15`, which pair into eight 32-bit registers `p0`–`p7` (`p0` = `r1:r0`, low half in `r0`). Also `PC`, `SP` and flags `Z C N V`. Little-endian.
- **Pairs hold addresses.** An address is 24 bits, so the top byte of the pair must be 0, or the machine stops. Pairs also add, subtract, compare and shift as 32-bit numbers.
- **Instructions are made of 16-bit words:** one byte of opcode and two 4-bit register numbers, then up to two words of operands.
- **Memory instructions name their size:** `ldb`, `ldw` and `ldp` for a byte, a word and a pair. There is no plain `ld`. In Game Slime it means one byte, so an old habit gets an error with a fix instead of a load of the wrong size.
- **Cost:** 1 cycle for each word or byte read or written, instruction words included. Multiplying and dividing add a fixed number.
- **Words sit at even addresses.** The assembler aligns variables and data. An odd address stops the machine.
- **Math for games:** 16×16-bit multiply, 32÷16-bit divide, a multiply for 8.8 fixed point, and floating point.
- Interrupts, `vsync`, `wait`, the calling convention and the stack limit work as in Game Slime. There are no far calls, because there are no banks.

### Floating point

- A pair holds one IEEE 754 single-precision number. There are no separate registers for them.
- `addf`, `subf`, `mulf`, `divf`, `cmpf` and `sqrt`, rounded to the nearest number, ties to even. `itof`, `ftoi` and `floor` convert to and from 32-bit integers.
- **`sin`, `cos` and `atan2` use the console's own angles:** 16 bits, 65,536 to a full turn, the same as a sprite's. Angles wrap by themselves, so they need no π and no range checks. All three come from one table and are exactly defined.
- **There is no infinity and no NaN.** An instruction whose result would be either one stops the machine, as dividing by 0 does. This also keeps every platform the same: IEEE arithmetic gives identical results everywhere, except for the bits of a NaN.

### Timing

- 60 frames per second, 320 lines of 1,280 cycles. Lines 0–239 are visible and 80 are blank: a quarter of the frame.
- The two interrupts are vertical blank, at the start of line 240, and one chosen line. Each takes 5 cycles to start.
- A frame has 409,600 cycles and 800 sound samples, so a sample is exactly 512 cycles.

## Memory

One flat map. Loads, stores and the copier use the same addresses.

| Range | Size | Contents |
|---|---|---|
| `$000000–$7FFFFF` | 8 MB | Cartridge ROM |
| `$800000–$87FFFF` | 512 KB | Work RAM; variables grow up and the stack grows down |
| `$900000–$AFFFFF` | 2 MB | Video RAM |
| `$C00000–$C07FFF` | 32 KB | Save RAM |
| `$D00000–$D03FFF` | 16 KB | Sprite table |
| `$D04000–$D05FFF` | 8 KB | Palettes |
| `$FF0000–$FFFFFF` | 64 KB | Registers |

Everything else is unmapped and stops the machine, and so does writing to ROM. Bytes work in every kind of memory, but the registers only take whole words.

At reset all RAM and registers are 0, except that `PC` comes from the cartridge, `SP` is `$880000` and save RAM holds the saved data.

### Timing and other registers

| Address | Access | Name | Contents |
|---|---|---|---|
| `$FF0000` | Read | `LINE` | The current line, 0–319 |
| `$FF0002` | Both | `LINE_TARGET` | The line of the line interrupt, 0–319 |
| `$FF0004` | Read | `FRAME` | Frames since reset; wraps |
| `$FF0006` | Both | `INT_ENABLE` | Bit 0 vertical blank, bit 1 line. The other bits must be 0. Turning an interrupt off drops it if it is waiting |
| `$FF0008` | Read | `RANDOM` | The next random number, 16 bits |
| `$FF000A` | Write | `SEED` | Start the random numbers again from this |
| `$FF000C` | Write | `LOG` | One character for the debug log, 0–255 |
| `$FF000E` | Both | `BACKDROP` | The color behind everything. Its top bit does nothing |
| `$FF0010` | Write | `COPY` | The address of a [copy](#copier) to do, 4 bytes. Only `stp` works |
| `$FF0014` | Read | `SPRITES_LOST` | How many [sprites](#sprites) did not fit in the last picture |
| `$FF0100` | Both | `LAYER0` | [Layer](#layers) 0. The others follow at `$FF0140`, `$FF0180` and `$FF01C0` |
| `$FF0200` | Read | `PORT1` | [Controller port](#controllers) 1. The others follow at `$FF0220`, `$FF0240` and `$FF0260` |

`RANDOM` steps a 32-bit state with state × 1,664,525 + 1,013,904,223 and gives its high 16 bits. `SEED` sets the state to seed × 65,537, and it is 0 at reset. This is Game Slime's generator, which gives only the highest 8 bits.

### The rest of the map

- **An asset is a label** in ROM. Code can read it directly, and `count(name)`, `width(name)` and the rest still give its details.
- **There is no audio RAM.** Sample channels play from ROM or work RAM, so long sounds need no code to feed them.

## Copier

The copier moves blocks and rectangles about four times as fast as a simple loop. A record in ROM or work RAM describes a copy, and writing the record's address to `COPY` with `stp` does it. The copy is finished when the next instruction runs.

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 2 | `COPY_MODE` | 0, or one of the modes below |
| +2 | 2 | `COPY_ROWS` | Number of rows, at least 1. A plain copy is one row |
| +4 | 4 | `COPY_FROM` | First address to read, or the value of a fill |
| +8 | 4 | `COPY_TO` | First address to write |
| +12 | 4 | `COPY_COUNT` | Bytes in each row. 0 copies nothing |
| +16 | 2 | `COPY_FROM_STRIDE` | Bytes from one row to the next in the source. 0 repeats one row |
| +18 | 2 | `COPY_TO_STRIDE` | The same in the destination |

| Mode | Name | Effect |
|---|---|---|
| 0 | | Copy every byte |
| 1 | `COPY_SKIP_0` | Leave the destination alone where the source byte is 0: clear indexed pixels |
| 2 | `COPY_SKIP_CLEAR` | The same for 2-byte colors whose top bit is 0 |
| 3 | `COPY_FILL` | Repeat the 4 bytes in `COPY_FROM`, starting again on each row |

- **Any memory** can be read, and any but ROM can be written. The registers take no part. All the bytes that a copy reads must be in one kind of memory, and so must all that it writes. The sprite table and the palettes count as one.
- **Rows must not overlap** at the destination: with more than one row, `COPY_TO_STRIDE` is at least `COPY_COUNT`.
- **Overlap** of source and destination is safe: the result is as if everything were read before anything was written.
- **Cost:** the CPU halts for 10 cycles for the record. Each row then costs 1 cycle for every 2 bytes read and 1 for every 2 written, rounded up. Skipped pixels cost the same as others, and a fill reads nothing. A full screen of colors takes 153,600 cycles to copy, over a third of a frame, and half of that to fill.
- The picture goes on being drawn during a copy, from its finished result. Interrupts wait until it ends.
- Everything is checked before the first byte is written. `COPY_SKIP_CLEAR` needs an even count, addresses and strides.

## Color

A color is 16 bits: 5 each of red, green and blue, from the low bit up, and a top bit that is 1 for a solid color and 0 for clear. The assembler's `rgb(255, 80, 0)` makes a solid one.

Art is stored in one of two formats:

| Format | One pixel | Notes |
|---|---|---|
| Indexed | 1 byte | An index into one of 16 palettes of 256 colors. 0 is clear |
| Direct | 2 bytes | A color |

- **Palettes** are 512 bytes each, from `PALETTES`, `$D04000`. They are 0 at reset, so every color is clear until the game loads some.
- **A palette field** has the palette in bits 8–11 and an offset in bits 0–7. Every index but 0 gets the offset added, wrapping at 256, to reuse art in other colors. Bits 12–15 are 0.
- An index whose color is clear is clear too.
- On a display with 8 bits per channel, a value v is shown as v × 8 + v ÷ 4, rounded down: 31 is 255.

## Blending

Layers and sprites share one set of rules. `ALPHA` is 0–256: how much of the new color counts. Each channel is worked out alone, with N the new value, O the old one, and N′ = (N × `ALPHA` + 128) ÷ 256, rounded down:

| Name | Result |
|---|---|
| | N. `ALPHA` is ignored |
| `BLEND_MIX` | (N × `ALPHA` + O × (256 − `ALPHA`) + 128) ÷ 256, rounded down |
| `BLEND_ADD` | O + N′, at most 31 |
| `BLEND_SUBTRACT` | O − N′, at least 0 |

The backdrop is solid, so every result is too. Clear pixels change nothing.

## Layers

Four layers, `LAYER0` to `LAYER3`, back to front, over the backdrop. Each line is drawn on its first cycle, from the memory and registers of that moment. Changes made during a line, such as in its line interrupt, appear on the next one.

Each layer has these registers. `LAYER_X` is the offset of one, and `LAYER0_X` its address in layer 0. Fields of 4 bytes work with `stp` and `ldp`:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 2 | `MODE` | See below |
| +2 | 2 | `PALETTE` | A [palette field](#color). For tiles, it is added to each entry's own |
| +4 | 4 | `IMAGE` | Address in video RAM of the pixels, or of tile 0 |
| +8 | 4 | `MAP` | Address in video RAM of the map. Tiles only |
| +12 | 2 | `WIDTH` | Pixels across, 1–4,096. For tiles, tiles across the map: 64 or 128 |
| +14 | 2 | `HEIGHT` | The same, down |
| +16 | 2 | `X_FINE` | Fraction of `X`, in 65,536ths |
| +18 | 2 | `X` | The point of the layer that is shown at the center; signed |
| +20 | 2 | `Y_FINE` | Fraction of `Y` |
| +22 | 2 | `Y` | The same, down |
| +24 | 2 | `CENTER_X` | The point of the screen where that is; signed |
| +26 | 2 | `CENTER_Y` | The same, down |
| +28 | 2 | `ANGLE` | 65,536 is a full turn, clockwise |
| +30 | 2 | `SCALE_X` | 8.8 fixed point; 256 is actual size, 512 is double. Negative flips; 0 shows nothing |
| +32 | 2 | `SCALE_Y` | The same, down |
| +34 | 2 | `SHEAR` | 8.8 fixed point, signed: how far a row moves right for each pixel down |
| +36 | 4 | `LINES` | Address of the [line table](#line-tables) |
| +40 | 2 | `ALPHA` | For [blending](#blending), 0–256 |
| +42 | 2 | `CUT_LEFT` | Columns of the screen to leave out at the left edge |
| +44 | 2 | `CUT_TOP` | Lines to leave out at the top |
| +46 | 2 | `CUT_RIGHT` | Columns to leave out at the right edge |
| +48 | 2 | `CUT_BOTTOM` | Lines to leave out at the bottom |

**`MODE`** is a sum of these. Bits 7–15 are 0.

| Name | Value | Meaning |
|---|---|---|
| | 0 | Off |
| `MODE_TILES` | 1 | A map of indexed 8×8 tiles |
| `MODE_INDEXED` | 2 | Indexed pixels, row by row |
| `MODE_DIRECT` | 3 | Direct pixels, row by row |
| `MODE_WRAP` | 4 | Repeat the layer past its edges, instead of leaving it clear there |
| `MODE_TRANSFORM` | 8 | Use `ANGLE`, `SCALE_X`, `SCALE_Y` and `SHEAR`, which are ignored otherwise |
| `MODE_LINES` | 16 | Use the line table, and ignore position and transform. Not together with `MODE_TRANSFORM` |
| `BLEND_MIX` | 32 | [Blending](#blending) |
| `BLEND_ADD` | 64 | |
| `BLEND_SUBTRACT` | 96 | |

- **Scrolling:** with the center at 0, as at reset, `X` and `Y` are the point at the top left of the screen. To zoom or turn about the middle of the screen, set the center to it, and `X` and `Y` to the point to look at.
- **For smooth movement,** keep positions as 16.16 fixed point and write them with `stp` to `X_FINE`, which sets the fraction and the whole number together.
- **Cuts** make split screens and status bars. They count from the edges, so 0 leaves out nothing.

**A tile entry** is 4 bytes. A map holds them row by row, `WIDTH` to a row.

| Bits | Meaning |
|---|---|
| 0–15 | Tile number. Its 64 pixels are at `IMAGE` + number × 64 |
| 16–23 | Offset, added to every index but 0 |
| 24–27 | Palette |
| 28 | `FLIP_X` |
| 29 | `FLIP_Y` |
| 30–31 | 0 |

The layer's `PALETTE` is added to the entry's palette and offset, which wrap at 16 and at 256.

### The transform

A point of the layer that is (a, b) away from (`X`, `Y`) goes through these steps, and then appears that far from the center:

1. Scale: a × `SCALE_X`, b × `SCALE_Y`.
2. Shear: add b × `SHEAR` to a.
3. Turn clockwise by `ANGLE`.

To draw, the console goes backward. It works out this once per line, with 64-bit integers. S and C are the sine and cosine of `ANGLE` × 2³⁰ as in [`sin` and `cos`](ISA.md#floating-point-1), and each division rounds toward 0:

- *du* = (C × 256 + S × `SHEAR`) ÷ (`SCALE_X` × 2¹⁴)
- *ru* = (S × 256 − C × `SHEAR`) ÷ (`SCALE_X` × 2¹⁴)
- *dv* = −S × 256 ÷ (`SCALE_Y` × 2¹⁴)
- *rv* = C × 256 ÷ (`SCALE_Y` × 2¹⁴)

These are how far the layer's point moves, in 65,536ths of a pixel, for one screen pixel right (*du*, *dv*) and one down (*ru*, *rv*). Without `MODE_TRANSFORM`, *du* and *rv* are 65,536 and the others 0. Pixels are looked up at their middles. With h = 2 × (x − `CENTER_X`) + 1 and k the same for y, the screen's pixel (x, y) shows the layer's point

- u = `X` × 65,536 + `X_FINE` + (h × *du* + k × *ru*) ÷ 2, rounded down
- v = `Y` × 65,536 + `Y_FINE` + (h × *dv* + k × *rv*) ÷ 2, rounded down

and so the pixel in column u ÷ 65,536 and row v ÷ 65,536, rounded down. Nothing is smoothed.

### Line tables

A line table holds one 16-byte record for each line of the screen, from line 0, in any memory at an even address. It gives each line its own place in the layer. This makes floors that go into the distance, curved roads and waves, without an interrupt on every line.

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 4 | `LINE_U` | The column of the layer that the line's first pixel shows, in 16.16 fixed point |
| +4 | 4 | `LINE_V` | Its row |
| +8 | 4 | `LINE_DU` | How far the column moves for each pixel to the right |
| +12 | 4 | `LINE_DV` | How far the row moves |

All are signed. [`floor.asm`](../../games/2/shared/floor.asm) fills a table for a floor or a ceiling from a camera's position, height, heading and tilt.

### What stops the machine

A line that shows a layer checks it first. These stop the machine with a report, at the moment the line is drawn:

- A width or height of 0, or one other than 64 or 128 for tiles
- A map or pixels that are not wholly in video RAM, or direct pixels at an odd address
- A tile on the line that is not wholly in video RAM, or whose entry has bit 30 or 31 set
- A line table's record that is at an odd address or not in memory

A value that a register cannot hold stops the machine when it is written.

## Sprites

512 of them, each a 32-byte record in the sprite table. `SPRITE_X` is the offset of a field, and `SPRITE0_X` its address in sprite 0. The records are memory like any other: bytes work, and the copier can write many at once.

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 2 | `X` | The column of the screen where the image's left edge is, before turning and scaling; signed |
| +2 | 2 | `Y` | The line where its top is; signed |
| +4 | 4 | `IMAGE` | Address in video RAM of its pixels, row by row |
| +8 | 2 | `WIDTH` | Pixels across, 1–256 |
| +10 | 2 | `HEIGHT` | Pixels down, 1–256 |
| +12 | 2 | `MODE` | See below. 0 is off, and then nothing else in the record matters |
| +14 | 2 | `PALETTE` | A [palette field](#color), for indexed pixels |
| +16 | 2 | `ANGLE` | 65,536 is a full turn, clockwise |
| +18 | 2 | `SCALE_X` | 8.8 fixed point; 256 is actual size, 512 is double. Negative flips; 0 shows nothing |
| +20 | 2 | `SCALE_Y` | The same, down |
| +22 | 2 | `SHEAR` | 8.8 fixed point, signed: how far a row moves right for each pixel down |
| +24 | 2 | `ALPHA` | For [blending](#blending), 0–256 |
| +26 | 6 | `USER` | Free for the game to use |

**A sprite's `MODE`** is a sum of these. The first six mean the same as in a [layer's](#layers). Bits 2, 4, 7 and 13–15 are 0.

| Name | Value | Meaning |
|---|---|---|
| | 0 | Off |
| `MODE_INDEXED` | 2 | Indexed pixels |
| `MODE_DIRECT` | 3 | Direct pixels |
| `MODE_TRANSFORM` | 8 | Use `ANGLE`, `SCALE_X`, `SCALE_Y` and `SHEAR`, which are ignored otherwise |
| `BLEND_MIX` | 32 | [Blending](#blending) |
| `BLEND_ADD` | 64 | |
| `BLEND_SUBTRACT` | 96 | |
| `SPRITE_FLIP_X` | 256 | Mirror the image left to right, before the transform |
| `SPRITE_FLIP_Y` | 512 | Mirror it top to bottom |
| `SPRITE_LAYER0` | 0 | Just above layer 0 |
| `SPRITE_LAYER1` | 1024 | Just above layer 1 |
| `SPRITE_LAYER2` | 2048 | Just above layer 2 |
| `SPRITE_LAYER3` | 3072 | Just above layer 3 |
| `SPRITE_CUT` | 4096 | Leave out what the layer's `CUT_` registers leave out, for split screens |

- **Order:** a sprite draws just above its layer, even if that layer is off. Of two on the same layer, the higher number is in front.
- **The transform** is a [layer's](#the-transform), with the middle of the image staying where it is. With W and H for its width and height, h = 2 × (x − `X`) + 1 − W and k = 2 × (y − `Y`) + 1 − H, the screen's pixel (x, y) shows column (W × 65,536 + h × *du* + k × *ru*) ÷ 2 ÷ 65,536, rounded down, and the row in the same way. A sprite without a transform uses the same formula at actual size. Nothing is smoothed.
- **Limit:** sprites can cover 8,192 pixels of a line, enough for 256 that are 32 pixels wide. Every pixel of the screen inside a sprite's image counts, even where the image is clear. Those off the screen or cut away do not. The console counts from sprite 511 down. The first that does not fit is left out of that line, and so are all the lower numbers on it. The sprites in front are therefore the last to go.
- **`SPRITES_LOST`** is how many sprites were left out of at least one line of the last finished picture.
- **Changes** show from the next line on, as for layers.

These stop the machine at the start of any visible line, for every sprite that is on, wherever it is:

- A `MODE` that is not a sum of the values above, a palette field with one of its top bits set, or an `ALPHA` over 256
- A width or height that is not 1–256
- Pixels that are not wholly in video RAM, or direct pixels at an odd address

## 3D unit

The unit runs beside the CPU. It reads a list of commands and draws into a pixel buffer in video RAM, which a layer then shows. 2D layers and sprites can therefore go behind the 3D picture and in front of it.

- **It transforms and lights as well as draws.** 2,000 triangles share about 1,000 corners. A corner costs the CPU about 190 cycles, as `games/2/knot.asm` measures, and a triangle would cost about 40. The work would fill two thirds of every frame, before any lighting. A Voodoo card did leave it to the PC's processor.
- **Drawing features**, from the Voodoo: perspective-correct textures up to 256×256, nearest or smoothed; shading across each triangle; a 16-bit depth buffer; mixing and adding; clear texels; fog; and dithering to 16-bit color.
- **Meshes:** 16-byte corners (position, normal, texture position, color) and 8-byte triangles (three corner numbers and a material).
- **Commands:** clear, set the camera, set a light, set fog, set a material, draw a mesh with a matrix.

### Budget

- A triangle costs 64 cycles and a covered pixel costs 1, whether or not something hides it. A frame's 409,600 cycles therefore draw 2,000 triangles covering 281,600 pixels: 3.7 screens.
- A list that costs more takes longer and is ready in a later frame, as on real hardware. The game drops to 30 frames per second, and the console itself never slows down.
- A register says when the picture is ready.

## Sound

Stereo, 48 kHz. Every channel has its own left and right volume.

- **12 identical synth channels.** Each plays one of Game Slime's six waves, or 4-operator FM.
- **FM** follows the YM2612: the same eight ways to connect four operators, feedback on the first, and for each operator a frequency multiple, detune, level and envelope. The arithmetic is our own and will be exactly defined. Instruments made for a Mega Drive can be converted, but will not sound identical.
- **8 sample channels:** 16-bit or 8-bit, mono or stereo, any rate up to 48,000 Hz, smoothed between samples, with loop points.
- **One echo,** which any channel can feed.

## Link port

A general port for bytes in and out. The first thing to plug into it is a link to other consoles.

- **Up to 4 consoles.** Each has a number, 0–3, and registers show which are present.
- **Messages** of 1 to 256 bytes go to one console or to all the others. They arrive whole, in order and never lost.
- **They arrive once a frame**, with the controllers, at the start of vertical blank. To the core they are one more input, so a recorded session replays exactly.
- **Delay is real.** A message takes a few frames to arrive. Games must be written for that, for example by having each console run the whole game and send only its buttons a few frames early.
- **The headless runner links two or more consoles** in one process, with a set delay, so network games can be tested without a network.

### On the web page

The page carries messages over WebRTC, which joins two browsers directly. That leaves two things the page cannot do alone:

- **Meeting.** Browsers must first swap a short description of themselves some other way. GitHub Pages only serves files, so this needs either players to copy a code each way, or a small server that gives out room codes.
- **Difficult networks.** Some, often mobile ones, refuse direct connections. Those need a relay server, which costs money to run. Without one, some pairs of players cannot connect.

Players who connect directly can see each other's IP address. The page must say so before it joins them.

## Controllers

4 ports. `PORT1` to `PORT4` are the addresses of their registers, which can only be read:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 2 | `TYPE` | 0 = nothing is plugged in, 1 = a pad |
| +2 | 2 | `HELD` | Buttons down now, a sum of the values below |
| +4 | 2 | `PRESSED` | Buttons that went down at this update |
| +6 | 2 | `RELEASED` | Buttons that came up at this update |
| +8 | 2 | `LEFT_X` | The left stick, from −256 at the left to 256 at the right |
| +10 | 2 | `LEFT_Y` | The same, from −256 at the top to 256 at the bottom |
| +12 | 2 | `RIGHT_X` | The right stick |
| +14 | 2 | `RIGHT_Y` | |

| Button | Value | Button | Value |
|---|---|---|---|
| `PAD_UP` | 1 | `PAD_Y` | 128 |
| `PAD_DOWN` | 2 | `PAD_L` | 256 |
| `PAD_LEFT` | 4 | `PAD_R` | 512 |
| `PAD_RIGHT` | 8 | `PAD_START` | 1024 |
| `PAD_A` | 16 | `PAD_SELECT` | 2048 |
| `PAD_B` | 32 | `PAD_L2` | 4096 |
| `PAD_X` | 64 | `PAD_R2` | 8192 |

- **Input updates once a frame, at the start of vertical blank**, before any handler runs and before `vsync` returns. It then holds still. Until the first update, every register is 0.
- **Sticks are 8.8 fixed point**, so 256 is 1: `mulq` with a speed gives the speed for how far the stick is pushed. A stick pushed diagonally reaches about 181 both ways.
- **Most games only need the cross and the buttons.** Without [`.sticks`](ASM.md#a-complete-program) in its source, a game has a pad like Game Slime's: the sticks, L2 and R2 read as 0, and the page turns the left stick into the cross.
- **With `.sticks`**, a game sees all of the pad. The cross and the sticks are then apart, so the game decides what each does. Touch has the left stick in place of the cross, and the keyboard has the cross but no sticks. So let either of them do what the game needs most, such as steering.
- Touch, the keyboard and every gamepad are one pad in port 1.

## Cartridge and tools

- The same `slime` command and assembler build both consoles' games. `.console 2` at the top of a source file picks this one.
- The cartridge header gives the console. The page and the runner read it and start the right core, and one list shows the games for both.
- Game Slime 2 does not play Game Slime cartridges itself.
- Each console has its own core crate. What both can share, such as the assembler's language, stays in one place.

A cartridge is 128 bytes to 8 MB long, in multiples of 4. It starts with this header, and `$000080` is the first address after it:

| Offset | Size | Contents |
|---|---|---|
| `$00` | 4 | Address where the game starts |
| `$04` | 4 | Address of the vertical blank handler, or 0 |
| `$08` | 4 | `SLIM` |
| `$0C` | 1 | 2, the format and the console. Game Slime's is 1, at the same place |
| `$0D` | 3 | Length of the ROM in bytes |
| `$10` | 4 | Address of the line handler, or 0 |
| `$14` | 4 | The first address after the game's variables; the stack stays above it |
| `$18` | 8 | Game ID, padded with zeros |
| `$20` | 32 | Title in UTF-8, padded with zeros |
| `$40` | 1 | What the game uses: bit 0 is for the [sticks](#controllers). The others must be 0 |
| `$41` | 63 | 0; reserved |

## The PC, later

After this console comes a fantasy PC, made of the same parts: the same CPU, copier, layers, sprites, 3D unit and sound, with a 640×480 screen and more input and output. It is not designed yet, and none of it is built. What is built for the console must not stand in its way:

- **The parts stay apart from the console around them.** What differs on the PC, such as the size of the screen and the list of devices, belongs in one place, not in each part.
- **More I/O has room.** Registers for devices can go from `$FF0800` to `$FFFFFF`, and the console leaves those addresses alone.
- Every position and size already holds it, and `CUT` fields and line tables count from the screen's own edges.
- Only the core knows the size. The page and the runner ask for it, and games use `SCREEN_WIDTH` and `SCREEN_HEIGHT`.
- **It has four times the pixels**, so drawing costs four times as much. On the phone that is about 7 ms for the 2D trial and 18 ms for 3D over 3.3 screens. The first fits in a frame and the second does not, so the 3D unit will need a smaller picture that a layer enlarges, or fewer frames per second.
- **480 visible lines need another division of the frame,** such as 640 lines of 640 cycles.

## Decisions

Each was a question in the draft, reviewed on 2026-12-24.

| Question | Decision | Not chosen |
|---|---|---|
| Is 24.576 MHz the right speed? | Yes: 4 to 5 times the 16-bit work of Game Slime | Slower makes games feel more constrained; faster costs phones battery |
| What does a word at an odd address do? | Stops with a report | Allow it, at 1 more cycle: forgiving, but slow code goes unnoticed |
| Are `sin`, `cos`, `atan2` and `sqrt` instructions? | Yes, and so is floating-point arithmetic in general | Games include tables, as Game Slime's do |
| How is 16-bit color split? | 5-5-5 and a clear bit, one format everywhere | 5-6-5: smoother greens, but clear pixels need a reserved color |
| How are Mode 7 floors made? | A table with a record per line, and a routine to fill it | A layer mode that takes a camera: simpler, but only makes floors |
| How is a sprite's transform given? | Angle, scale and shear | A raw matrix |
| What happens past the sprite pixel limit? | Extra sprites are not drawn, and are counted | Stop with a report |
| Who moves and lights 3D corners? | The 3D unit | The CPU: more like a Voodoo, but two thirds of each frame goes to it at 2,000 triangles |
| What if a 3D picture is not ready in time? | It arrives in a later frame | Stop with a report |
| How close is FM to the YM2612? | Same structure, our own exact arithmetic | A faithful copy, quirks included, so its instruments sound the same |
| How many sample channels? | 8 | 4, twice Game Slime's |
| Is there an echo? | Yes, one | No |
| How many consoles can link? | 4 | 2: simpler games and connections |
| How do players meet? | Copied codes first, room codes later | Room codes from the start, which needs a server you own |
| What does the pad gain? | Two sticks, L2 and R2 | Nothing |
| Does it play Game Slime cartridges? | No; the page plays both consoles | Yes, by including the old hardware |

## Plan

Each step is one pull request, ending in something that runs. From step 2, when there is a picture, it runs on the page too.

1. **CPU, memory map and assembler**, with a CPU reference like Game Slime's. **Built**, with [programs that draw text](../../games/2/README.md).
2. **Copier, color and layers**, with transforms, blending and line tables. **Built**, with [a flight over islands](../../games/2/README.md#islandsasm) that also runs on the page.
3. **Sprites and controllers**, then a first small 2D game. **Built**, with [Slime Squadron](../../games/2/README.md#squadronasm).
4. **Sound.**
5. **3D unit**, then a small 3D game.
6. **Link port**: in the headless runner first, then on the page.

After these: the [PC](#the-pc-later), with a 640×480 screen and more I/O.

Games to make when the console can run them:

- **A flight sim**, grown from the flight over islands. It needs the 3D unit for its land and planes.
