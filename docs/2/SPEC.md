# Game Slime 2 hardware spec

Status: **reviewed**. Everything is built, except that the page does not carry [link](#link-port) messages between browsers yet. The [plan](#plan) has the order. Parts without exact field tables get them in the step that builds them.

Game Slime 2 is a second console, not a new version of the first. [Game Slime](../SPEC.md) stays as it is, and so do its games.

**It bridges the SNES, the PlayStation and the PCs of the mid-1990s.** Imagine a high-end console that came out in 1995 or 1996 for $500, when the others cost about $200. It feels premium, but it is not a $3,000 PC. That is the yardstick for what it can do.

**The rules carry over:**

- One way to do each thing, uniform records, no hidden state.
- The same cartridge, inputs and save give the same pictures and sound everywhere. The core uses integer math, except in the CPU's [floating-point instructions](#floating-point) and in the 3D unit, which only use the parts that are the same everywhere.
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
| 3D | None | 2,000 lit and textured triangles a frame |
| Synth channels | 6 | 12, each with 4 operators for waves and FM |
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
- **Sound became more than the trial**, with a volume, an echo and a full envelope for everything. With all 48 operators and 8 stereo samples playing, it takes about 0.6 ms on a server as a native build. That is still small.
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
- A frame has 409,600 cycles and 800 sound samples, so a sample is 512 cycles. They are made [at the start of each line](#sound).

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

At reset all RAM and registers are 0, except that `PC` comes from the cartridge, `SP` is `$880000`, save RAM holds the saved data and both master volumes are 256.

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
| `$FF0018` | Write | `SCENE` | The address of a [list](#3d-unit) for the 3D unit to start on, 4 bytes. Only `stp` works |
| `$FF001C` | Read | `SCENE_BUSY` | 1 while the 3D unit works on a list |
| `$FF001E` | Read | `SCENE_TIME` | How long its last list takes, in lines, rounded up. 320 is a frame |
| `$FF0100` | Both | `LAYER0` | [Layer](#layers) 0. The others follow at `$FF0140`, `$FF0180` and `$FF01C0` |
| `$FF0200` | Read | `PORT1` | [Controller port](#controllers) 1. The others follow at `$FF0220`, `$FF0240` and `$FF0260` |
| `$FF0300` | Both | `SYNTH0` | [Synth channel](#synth-channels) 0. The other 11 follow, 32 bytes apart |
| `$FF0500` | Both | `SAMPLE0` | [Sample channel](#sample-channels) 0. The other 7 follow, 32 bytes apart |
| `$FF0600` | Both | `MASTER_LEFT` | The first register of the [echo and mixer](#echo-and-mixer) |
| `$FF0700` | Both | `LINK_ADDRESS` | The first register of the [link port](#link-port) |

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

The unit runs beside the CPU. A game writes a list of commands to memory and its address to `SCENE`. The unit places, lights and draws what the list describes, and puts the finished picture in video RAM. A [layer](#layers) then shows it, so 2D layers and sprites can go behind it and in front of it.

```asm
; Draw a red triangle in a picture of 320 × 240, for a layer with MODE_DIRECT to show.
draw_red:
        movp p0, #scene
        stp  [SCENE], p0
        ret

scene:  .word SCENE_PICTURE, 1
        .long picture, 0
        .word SCENE_CAMERA, 1
        .long camera, 0
        .word SCENE_MATERIALS, 1
        .long red, 0
        .word SCENE_MESH, 1
        .long shape, place
        .word SCENE_END

picture:                              ; where, how large, and a dark blue sky
        .long VIDEO
        .word 320, 240, 320, PICTURE_DITHER, rgb(0, 0, 60), 0
camera: .float 0.0, 0.0, 0.0          ; position
        .word 0, 0, 0, 0              ; angles, which look ahead along z
        .float 240.0, 1.0             ; zoom, and the nearest distance to draw
        .word 160, 120                ; the middle of the picture
red:    .word 0, 0                    ; no texture
        .long 0
        .word 0, 0, 0, 0, rgb(255, 0, 0), 0
place:  .word 0, 0, 0, 0              ; no parent, not turned
        .float 0.0, 0.0, 10.0         ; 10 ahead of the camera
        .float 1.0, 1.0, 1.0
shape:  .word 3, 1, 1, 0              ; 3 corners, 1 triangle, 1 part
        .float 1.0, 0.0
        .word 0, 3, 0, 0, 0, 0, 0, $FFFF
        .word 3, -3, 0, 0, 0, 0, 0, $FFFF
        .word -3, -3, 0, 0, 0, 0, 0, $FFFF
        .word 0, 1, 2, 0
```

### Time

- **The whole list and everything it points to are read when it starts**, so the game can change all of it in the next instruction.
- **The pictures appear in video RAM all at once**, at the first vertical blank after the unit has finished, before its interrupt. They never tear, and a game needs only one buffer for each.
- **`SCENE_BUSY`** is 1 until then. Writing to `SCENE` meanwhile stops the machine. A game that checks it first, and goes on without drawing if the unit is busy, keeps its own 60 steps per second when a picture takes longer than a frame.
- **For 60 pictures per second**, a list must finish before the vertical blank after the one in which it starts. So the time that the CPU takes before it writes to `SCENE` counts too.
- **A list that starts in vertical blank is seen one frame later** than the layers and sprites that a game moves at the same time. To line them up, move those a frame later too.

| Work | Cycles |
|---|---|
| A command | 16 |
| Starting a picture | 1 for every 16 of its pixels, rounded up |
| Placing a part of a mesh | 64 |
| Placing and lighting a corner | 24 |
| A triangle | 8 |
| One that is not turned away or outside of the picture | 44 more |
| Each pixel that it covers, even if something hides it | 1 |

A frame has 409,600 cycles. 1,000 corners and 2,000 triangles take 128,000 if all are drawn, which leaves 281,600 for pixels: 3.7 screens. `SCENE_TIME` says how much a list takes. More than 8 frames stops the machine.

### Space

- **x goes right, y goes up and z goes into the distance.** Coordinates and distances are floating-point numbers, and a game chooses what 1 stands for.
- **Angles** are 65,536 to a full turn. A positive `ANGLE_X` turns the nose up, a positive `ANGLE_Y` turns it to the right, and a positive `ANGLE_Z` rolls to the right. The roll happens first, then x, then y. So `ANGLE_Y` is always the heading and `ANGLE_X` how far up or down something points.
- **The front of a triangle** is where its corners go clockwise.

With s and c for the sine and cosine of each angle, the steps from (x, y, z) are:

| Angle | x | y | z |
|---|---|---|---|
| `ANGLE_Z` | x × c + y × s | y × c − x × s | z |
| `ANGLE_X` | x | y × c + z × s | z × c − y × s |
| `ANGLE_Y` | x × c + z × s | y | z × c − x × s |

### Lists

Each command is a record of `COMMAND_SIZE` (12) bytes. All addresses here are even and in ROM or work RAM, unless it says otherwise:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 2 | `COMMAND_CODE` | One of the codes below |
| +2 | 2 | `COMMAND_COUNT` | How many records there are |
| +4 | 4 | `COMMAND_RECORD` | Address of the first |
| +8 | 4 | `COMMAND_PLACES` | For a mesh, the address of its [places](#places). 0 for the others |

| Code | Name | Count | Effect |
|---|---|---|---|
| 0 | `SCENE_END` | | The list ends. Nothing has to follow this word |
| 1 | `SCENE_PICTURE` | 1 | Finish the last picture and start a new [one](#pictures) |
| 2 | `SCENE_CAMERA` | 1 | Look from this [camera](#cameras) |
| 3 | `SCENE_LIGHTS` | 0–5 | Use these [lights](#lights) and no others. With 0 everything is fully lit, as at the start |
| 4 | `SCENE_FOG` | 0 or 1 | Use this [fog](#fog), or with 0 none, as at the start |
| 5 | `SCENE_MATERIALS` | Any | Use these [materials](#materials), counted from 0 |
| 6 | `SCENE_MESH` | Any | Draw this many copies of one [mesh](#meshes) |

Everything but the picture stays as it is until another command changes it. A list can have any number of pictures, so it can draw a split screen or a mirror. A picture can be a texture for the ones after it.

### Pictures

A record of `PICTURE_SIZE` (16) bytes:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 4 | `PICTURE_IMAGE` | Even address in video RAM of its pixels, which are [direct](#color) |
| +4 | 2 | `PICTURE_WIDTH` | Pixels across, 1–1,024 |
| +6 | 2 | `PICTURE_HEIGHT` | Pixels down, 1–1,024 |
| +8 | 2 | `PICTURE_STRIDE` | Pixels from one row to the next, at least the width |
| +10 | 2 | `PICTURE_MODE` | A sum of the values below |
| +12 | 2 | `PICTURE_COLOR` | The color to start with. 0 leaves it clear, so that the layers behind show |
| +14 | 2 | | 0 |

| Name | Value | Meaning |
|---|---|---|
| `PICTURE_DITHER` | 1 | Mix the 32 shades of a channel in a fine pattern, which hides steps in soft light. What needs no mixing stays exact |
| `PICTURE_KEEP` | 2 | Start with what is in video RAM, and ignore `PICTURE_COLOR` |

What is drawn is solid. A clear color still counts when something is [blended](#blending) with it, as if it were solid.

### Cameras

A record of `CAMERA_SIZE` (32) bytes:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 12 | `CAMERA_X`, `CAMERA_Y`, `CAMERA_Z` | Its position, three numbers |
| +12 | 6 | `CAMERA_ANGLE_X`, `CAMERA_ANGLE_Y`, `CAMERA_ANGLE_Z` | Its [angles](#space). At 0 it looks along z |
| +18 | 2 | | 0 |
| +20 | 4 | `CAMERA_ZOOM` | How many pixels something of size 1 takes at a distance of 1, 1–65,536 |
| +24 | 4 | `CAMERA_NEAR` | The nearest distance to draw, 0.001–65,536 |
| +28 | 2 | `CAMERA_CENTER_X` | The column that it looks at, −1,024 to 2,048 |
| +30 | 2 | `CAMERA_CENTER_Y` | The line |

- A zoom of half the picture's width sees 90° across, and one of its whole width 53°.
- A camera that is far away with a large zoom shows things without perspective, such as a board seen from above.
- There is no farthest distance.

### Lights

Each is a record of `LIGHT_SIZE` (20) bytes:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 2 | `LIGHT_KIND` | One of the kinds below |
| +2 | 2 | `LIGHT_COLOR` | Its color. The top bit does nothing |
| +4 | 12 | `LIGHT_X`, `LIGHT_Y`, `LIGHT_Z` | Three numbers, by kind |
| +16 | 4 | `LIGHT_REACH` | Only for a lamp |

| Name | Value | Meaning |
|---|---|---|
| `LIGHT_BASE` | 0 | The same everywhere. The position is not used |
| `LIGHT_SUN` | 1 | From far away. The position is the direction to it, of any length but 0 |
| `LIGHT_LAMP` | 2 | From a point. It gets weaker evenly, down to nothing at a distance of `LIGHT_REACH`, which is at least 0.001 |

A sun or a lamp counts with the cosine of the angle between the direction to it and the way that a surface faces, and not at all from behind. The light of all is added up for each channel, and is at most full.

### Fog

A record of `FOG_SIZE` (12) bytes. Fog begins at one distance and hides everything from another one on, evenly between them:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 4 | `FOG_START` | A distance straight ahead of the camera |
| +4 | 4 | `FOG_FULL` | A larger one |
| +8 | 2 | `FOG_COLOR` | Its color. The top bit does nothing |
| +10 | 2 | | 0 |

A material that adds or subtracts gets weaker instead, so that lights fade away.

### Materials

Each is a record of `MATERIAL_SIZE` (20) bytes:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 2 | `MATERIAL_MODE` | See below |
| +2 | 2 | `MATERIAL_PALETTE` | A [palette field](#color), for indexed pixels |
| +4 | 4 | `MATERIAL_IMAGE` | Address in video RAM of its texture |
| +8 | 2 | `MATERIAL_WIDTH` | Pixels across: 8, 16, 32, 64, 128 or 256 |
| +10 | 2 | `MATERIAL_HEIGHT` | The same, down |
| +12 | 2 | `MATERIAL_LEVELS` | How many [smaller copies](#textures) follow the texture |
| +14 | 2 | `MATERIAL_ALPHA` | For [blending](#blending), 0–256 |
| +16 | 2 | `MATERIAL_COLOR` | Everything is multiplied by this color. The top bit does nothing |
| +18 | 2 | `MATERIAL_GLOW` | Light of its own that is added to the others, 0–256 |

**`MATERIAL_MODE`** is a sum of these. The other bits are 0.

| Name | Value | Meaning |
|---|---|---|
| | 0 | No texture. Only `MATERIAL_ALPHA`, `MATERIAL_COLOR` and `MATERIAL_GLOW` matter |
| `MODE_INDEXED` | 2 | A texture of indexed pixels |
| `MODE_DIRECT` | 3 | A texture of direct pixels |
| `BLEND_MIX` | 32 | [Blending](#blending) |
| `BLEND_ADD` | 64 | |
| `BLEND_SUBTRACT` | 96 | |
| `MATERIAL_SMOOTH` | 256 | Smooth the texture, in place of hard pixels |
| `MATERIAL_CLAMP` | 512 | Past the texture's edges, go on with the pixels there, instead of repeating it |
| `MATERIAL_FLAT` | 1024 | Give each triangle one light, from the way that it faces, for shapes with hard edges |
| `MATERIAL_SHINY` | 2048 | Reflect the texture, which is a picture of the surroundings. See [below](#textures) |
| `MATERIAL_BOTH_SIDES` | 4096 | Also draw triangles from behind |

`MATERIAL_SMOOTH`, `MATERIAL_CLAMP` and `MATERIAL_SHINY` need a texture.

**What blends is see-through:** it does not hide what is drawn after it. So draw those meshes last, from far to near.

### Textures

- **Places in a texture** are 0 at its left and top edge and 4,096 at the others, whatever its size. They follow the perspective, so textures do not bend.
- **Clear pixels** leave what is behind them, at no lower cost.
- **Smaller copies** keep a texture from shimmering in the distance. Each has half the width and height of the last one, but at least 1, and they are one after the other in memory. For a texture of 256 × 64, up to 8 copies go down to 1 × 1. The unit picks one for every 16 pixels of a line: the full size while one pixel of the picture is at most 1.5 of the texture, the next until 3, and so on.
- **A shiny material** does not use the corners' own places. It shows the part of the texture that a mirror would reflect. The texture is a picture of the surroundings, which stand still while cameras and models move:
  - **The upper half shows what is above the horizon**, with straight up in its middle, and the lower half what is below, with straight down in its middle. In both, the right side is towards larger x and the upper side towards larger z.
  - **The horizon is a circle** around the middle, three quarters of the way to the sides. A direction with angle a to the middle's is tan(a ÷ 2) of the way from the middle to that circle. What is outside of the circle is past the horizon, and triangles that reach across it need it too.
  - **Things that move show up in it** if the game draws them there, as in any [picture](#pictures).

### Places

A place is a record of `PLACE_SIZE` (32) bytes. Each copy of a mesh has one for each of its parts, one after the other, and then those of the next copy follow:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 2 | `PLACE_PARENT` | The part that it hangs on, which must come before it. 0 for part 0 |
| +2 | 6 | `PLACE_ANGLE_X`, `PLACE_ANGLE_Y`, `PLACE_ANGLE_Z` | How it is [turned](#space) |
| +8 | 12 | `PLACE_X`, `PLACE_Y`, `PLACE_Z` | Where its own 0 point is, three numbers |
| +20 | 12 | `PLACE_SCALE_X`, `PLACE_SCALE_Y`, `PLACE_SCALE_Z` | Its size, three numbers. A negative one makes a mirror image |

It is scaled, then turned, then moved. Part 0 stands in the world. The others move with their parents, as a hand does with an arm. Placing the hand means giving its joint's position on the arm, and its angles there.

### Meshes

A mesh starts with a header of `MESH_SIZE` (16) bytes. Its corners follow, and then its triangles. The assembler [makes them from OBJ files](ASM.md#models), which 3D programs write.

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 2 | `MESH_CORNERS` | How many corners it has |
| +2 | 2 | `MESH_TRIANGLES` | How many triangles |
| +4 | 2 | `MESH_PARTS` | How many parts, 1–16 |
| +6 | 2 | | 0 |
| +8 | 4 | `MESH_SCALE` | A number that the positions of corners are multiplied by |
| +12 | 4 | `MESH_RADIUS` | How far the farthest corner is from part 0's own 0 point, after that. If the ball of this size is outside of the picture, the unit skips the mesh once it has placed its parts. 0 if it is not known, so that it is never skipped |

A corner has `CORNER_SIZE` (16) bytes:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 6 | `CORNER_X`, `CORNER_Y`, `CORNER_Z` | Its position in its part, signed |
| +6 | 3 | `CORNER_NORMAL` | The direction that the surface faces there: three signed bytes, of any length |
| +9 | 1 | `CORNER_PART` | The part that it moves with |
| +10 | 4 | `CORNER_U`, `CORNER_V` | Its place in the texture, across and down, signed. 4,096 is all of it |
| +14 | 2 | `CORNER_COLOR` | Its color, which multiplies the others. The top bit does nothing |

A triangle has `TRIANGLE_SIZE` (8) bytes: the numbers of its three corners and of its material, 2 bytes each.

### How it draws

Places, light and planes are worked out in floating point, rounded to the nearest after every step, and only by adding, subtracting, multiplying and dividing. The sines are the [CPU's](ISA.md#floating-point-1), and so is the square root. The core's code has the order of the steps.

- **Corners** are placed on the picture in 16ths of a pixel. What is nearer than `CAMERA_NEAR` is cut off, and so is what is more than 2,048 pixels from the camera's center.
- **A triangle covers a pixel** if the pixel's middle is inside of it. One exactly on a side belongs to the triangle on its right, or below it for a level side. So triangles that share a side never leave a gap or draw a pixel twice.
- **Depth** is 1 ÷ the distance ahead, in 32 bits of floating point. A pixel is drawn if it is as near as what is there or nearer.
- **Along a line**, the place in the texture and the fog are exact at the ends and at every 16th column. Between those they move evenly. Light moves evenly along the whole line.
- **A pixel's color** is the texture's, or white, times the light. The light is worked out at the corners: all lights and `MATERIAL_GLOW`, together at most 1, times the corner's color and the material's. Fog comes next, then dithering or rounding to 5 bits for each channel, and then blending.
- **Smoothing** mixes the four pixels whose middles are around the point, in 16ths. The nearest one decides whether the point is clear, and stands in for others that are clear, so edges stay sharp.

### What a list must not do

These stop the machine when the list starts, with the number of the command, counted from 0. Nothing is drawn then:

- A field with a value that its table does not allow
- A record or mesh that is not at an even address or not wholly in ROM or work RAM, or a picture or texture that is not wholly in video RAM
- A mesh before the first picture or the first camera
- A triangle whose corner or material does not exist, or a corner or place whose part does not
- A position that gets too large for a floating-point number
- More than 8 frames of work

## Sound

Stereo, 48,000 samples per second: 12 synth channels, 8 sample channels, and an echo that any of them can feed. A synth channel plays an [instrument](#instruments), which is a record in memory with four operators that work as on the YM2612. A sample channel plays recorded sound from ROM or work RAM.

A game that plays a note writes a pitch, two volumes, the address of an instrument and then 1 to `GATE`:

```asm
        movp p0, #organ
        stp  [SYNTH0_INSTRUMENT], p0
        mov  r0, #128                 ; half the full volume
        stw  [SYNTH0_LEFT], r0
        stw  [SYNTH0_RIGHT], r0
        mov  r0, #69 * 256            ; the A at 440 Hz
        stw  [SYNTH0_PITCH], r0
        mov  r0, #1
        stw  [SYNTH0_GATE], r0
        ret

organ:  .word 7, 0                    ; every operator is heard, no feedback
        .long 0                       ; no custom wave
        ; wave, pulse, multiple, detune, level, attack, decay, sustain, fade, release
        .word WAVE_SINE, 0, 256, 0, 240, 5, 0, 255, 0, 60
        .word WAVE_SINE, 0, 512, 0, 224, 5, 0, 255, 0, 60
        .word WAVE_SINE, 0, 768, 0, 208, 5, 0, 255, 0, 60
        .word WAVE_PULSE, 128, 256, 6, 176, 5, 400, 0, 0, 60
```

**The unit works at the start of each line.** It then makes three samples if the line's number is even and two if it is odd, which is 800 in a frame. So a change to a register is heard from the next line on, 52 microseconds later at most. All samples of a line use the same registers.

### Synth channels

`SYNTH0` to `SYNTH11` are the addresses of their registers:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 2 | `GATE` | Writing 1 starts the instrument, also if one is playing. Writing 0 lets go of it |
| +2 | 2 | `PITCH` | A MIDI note × 256, 0 to $7FFF. 69 × 256 is 440 Hz, and 1/256 is the smallest part of a semitone |
| +4 | 4 | `INSTRUMENT` | The address of an [instrument](#instruments) in ROM or work RAM |
| +8 | 2 | `LEFT` | Volume on the left, 0–256 |
| +10 | 2 | `RIGHT` | Volume on the right |
| +12 | 2 | `ECHO` | How much of that also goes into the [echo](#echo-and-mixer), 0–256 |
| +14 | 2 | `TIMBRE` | −255 to 255, 0 to play the instrument as it is. See below |
| +16 | 2 | `PLAYING` | Read only: 1 until every operator that is heard has finished |

- **The instrument is read when `GATE` becomes 1.** Changing the record or its address later does not affect a note that has begun. Only the bytes of a custom wave are read as it plays, like those of a sample. The other registers work at any time.
- **`TIMBRE` changes the sound of a note while it plays.** It is added to the `LEVEL` of every operator that is not heard itself, so more is brighter. It is also added to every `PULSE`. Both stay within what those fields can hold.

### Instruments

An instrument is a record of 88 bytes at an even address:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 2 | `INSTRUMENT_CONNECTION` | How the operators are connected, 0–7 |
| +2 | 2 | `INSTRUMENT_FEEDBACK` | How much operator 1 changes its own phase, 0–7. 0 is not at all |
| +4 | 4 | `INSTRUMENT_WAVE` | The address of a custom wave: 32 signed bytes in ROM or work RAM. Only read if an operator uses it |
| +8 | 80 | `INSTRUMENT_OPERATORS` | Operators 1 to 4, each `OPERATOR_SIZE` (20) bytes |

And each operator:

| Offset | Name | Meaning |
|---|---|---|
| +0 | `OPERATOR_WAVE` | `WAVE_PULSE`, `WAVE_TRIANGLE`, `WAVE_SAW`, `WAVE_SINE`, `WAVE_NOISE` or `WAVE_CUSTOM`, 0–5 |
| +2 | `OPERATOR_PULSE` | How much of a pulse wave is high, 0–256. 128 is a square wave |
| +4 | `OPERATOR_MULTIPLE` | Its frequency as a multiple of the channel's, in 8.8 fixed point, 0–4096. 256 is the same frequency |
| +6 | `OPERATOR_DETUNE` | Added to `PITCH` for this operator: 256 is a semitone, and it can be negative |
| +8 | `OPERATOR_LEVEL` | Its loudness, 0–255. 255 is full, each step below is 0.376 decibels less, and 0 is off |
| +10 | `OPERATOR_ATTACK` | Milliseconds from silence to `LEVEL` |
| +12 | `OPERATOR_DECAY` | Milliseconds from there down to `SUSTAIN` |
| +14 | `OPERATOR_SUSTAIN` | A loudness like `LEVEL`, compared with it: 255 does not decay at all |
| +16 | `OPERATOR_FADE` | Milliseconds from `SUSTAIN` down to silence, while the note is held. 0 stays at `SUSTAIN` |
| +18 | `OPERATOR_RELEASE` | Milliseconds down to silence, after `GATE` becomes 0 |

An operator is either heard, or it moves the phase of others and so changes how they sound. That is FM. `CONNECTION` says which does what:

| | Connection | Heard | Good for |
|---|---|---|---|
| 0 | 1 → 2 → 3 → 4 | 4 | Harsh leads, distortion |
| 1 | (1 + 2) → 3 → 4 | 4 | Rough basses |
| 2 | (1 + (2 → 3)) → 4 | 4 | Basses, strings |
| 3 | ((1 → 2) + 3) → 4 | 4 | Plucked strings |
| 4 | (1 → 2) + (3 → 4) | 2, 4 | Pianos, bells, two sounds in one |
| 5 | 1 → 2, 1 → 3, 1 → 4 | 2, 3, 4 | Brass |
| 6 | (1 → 2) + 3 + 4 | 2, 3, 4 | Organs with a click |
| 7 | 1 + 2 + 3 + 4 | All | Organs, chords, several waves at once |

- **A plain wave is an instrument with one operator.** Use connection 7 and leave the `LEVEL` of the others at 0. Two or three slightly detuned saws sound much fuller.
- **Loudness is in decibels**, so a decay sounds even. Falling to silence is 96 decibels, and most of that is too quiet to hear: a `FADE` of 3,000 sounds like about one second.
- **Any operator can use any wave.** On the YM2612 they are all sines.
- **To convert an instrument from a Mega Drive**, a `LEVEL` is 255 − 2 × its total level. The connections and the feedback are the same numbers. Envelopes need their rates turned into times, and it will not sound identical.
- **[`games/2/shared/sound.asm`](../../games/2/shared/sound.asm) has macros that write these records**, and [`instruments.asm`](../../games/2/shared/instruments.asm) next to it has seven to start from.

### Sample channels

`SAMPLE0` to `SAMPLE7` are the addresses of their registers:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 2 | `PLAY` | Writing 1 starts from the first sample, writing 0 stops. Reads as 1 while it plays |
| +2 | 2 | `FORMAT` | A sum of `FORMAT_16` (1) for 16-bit samples and `FORMAT_STEREO` (2). 0 is 8-bit and mono |
| +4 | 4 | `START` | The address of the samples in ROM or work RAM, even for 16-bit ones |
| +8 | 4 | `LENGTH` | How many samples. In stereo, a left and a right one count as one |
| +12 | 4 | `LOOP` | The sample to go on from after the last one, or `LOOP_NONE` |
| +16 | 2 | `RATE` | Samples per second, 0–48,000. 0 holds still |
| +18 | 2 | `LEFT` | Volume on the left, 0–256 |
| +20 | 2 | `RIGHT` | Volume on the right |
| +22 | 2 | `ECHO` | How much of that also goes into the echo, 0–256 |
| +24 | 2 | `RELEASE` | Milliseconds to fade out after `PLAY` becomes 0. 0 stops at once |
| +28 | 4 | `POSITION` | Read only: the sample it is at |

- Samples are signed, and 16-bit ones have their low byte first. In stereo, left comes before right.
- **`FORMAT`, `START`, `LENGTH` and `LOOP` are read when `PLAY` becomes 1.** The others work at any time, so a channel can bend its pitch as it plays.
- When the sound ends, or if `LENGTH` is 0, `PLAY` reads 0. `POSITION` is 0 while nothing plays.
- Between two samples, the sound moves along a straight line from one to the next. After the last sample of a sound without a loop it moves to 0.

### Echo and mixer

| Address | Name | Meaning |
|---|---|---|
| `$FF0600` | `MASTER_LEFT` | Volume of everything on the left, 0–256. It is 256 at reset |
| `$FF0602` | `MASTER_RIGHT` | The same on the right |
| `$FF0604` | `ECHO_DELAY` | Milliseconds until the echo is heard, 0–500. 0 turns it off and empties it |
| `$FF0606` | `ECHO_FEEDBACK` | How much of the echo echoes again, 0–255 |
| `$FF0608` | `ECHO_DAMP` | How much duller each echo is than the last, 0–255 |
| `$FF060A` | `ECHO_LEFT` | Volume of the echo on the left, 0–256 |
| `$FF060C` | `ECHO_RIGHT` | The same on the right |

One channel at full volume reaches a quarter of the full range, so four can play at full volume without distortion. An instrument whose connection has several heard operators is louder: each of them can reach that quarter.

### Exact arithmetic

Two correct implementations must make the same samples, so every step is defined. All values are integers. ÷ drops the part after the point, and >> shifts right, copying the sign. The tables are in `crates/core2/src/tables.rs`.

**Pitch.** Each operator has a 32-bit phase. In each line, P is `PITCH` + `DETUNE`, no less than 0 and no more than $7FFF, and n and f are its high and low bytes. The step is `OCTAVE_STEP[n mod 12]` × `FINE_STEP[f]` >> (26 − n ÷ 12), and then × `MULTIPLE` >> 8.
- `OCTAVE_STEP`, 12 entries: 2³² × frequency ÷ 48,000 of the notes 120–131, rounded to nearest. Note 69 is 440 Hz.
- `FINE_STEP`, 256 entries: 65,536 × 2^(f ÷ 3072), rounded to nearest.

**Waves.** An operator's modulation m is the sum of the samples of the operators that lead to it, or 0. Its wave comes from p = phase + m × 2¹⁹, which wraps, so a full modulator moves it by 4 cycles. Then the step is added to the phase, which wraps too.

| Wave | Value |
|---|---|
| Pulse | 32,767 if p >> 24 is less than `PULSE` + `TIMBRE`, otherwise −32,767 |
| Triangle | With t = p >> 15 (0–131,071): t − 32,768 if t is less than 65,536, otherwise 98,303 − t |
| Saw | (p >> 16) − 32,768 |
| Sine | 32,767 × sin(2π × (p >> 20) ÷ 4096), rounded to nearest. `QUARTER_SINE` holds the first quarter |
| Noise | 32,767 if bit 0 of the noise register is 1, otherwise −32,767. It ignores m |
| Custom | 256 × the signed byte p >> 27 of the wave |

**Noise** works [as on Game Slime](../SPEC.md#exact-arithmetic): the register is 15 bits, starts at $7FFF, and steps once each time adding the step to the phase carries into bit 28. The frequency already contains `MULTIPLE`.

**Feedback.** For operator 1, m is the sum of its own last two samples >> (9 − `FEEDBACK`), or 0 if `FEEDBACK` is 0. Both are 0 when the instrument starts.

**Envelope.** Starting an instrument sets each phase to 0 and begins the attack of every operator whose `LEVEL` is not 0. The others are finished. Two numbers follow from the stage, with t as the number of samples since it began and T as its length, which is its milliseconds × 48:

| Stage | Rise, 65,536 at most | Fall, in steps of 1/64 of a halving | Next |
|---|---|---|---|
| Attack | 65,536 × t ÷ T | 0 | Decay |
| Decay | 65,536 | S × t ÷ T | Fade, or if `FADE` is 0, stay |
| Fade | 65,536 | S + (1024 − S) × t ÷ T | Finished |
| Release | As it was | F + (1024 − F) × t ÷ T, where F is the fall when release began | Finished |

S is what `SUSTAIN` is below full: 1024 if it is 0, otherwise (255 − `SUSTAIN`) × 4. An operator that stays has a fall of S, and one that reaches 1024 by its decay is finished. A stage of 0 milliseconds is skipped. Release begins from the rise and fall that the operator's next sample would have had. It does nothing if the operator is already releasing or finished. After each sample t goes up by 1, and a stage that has reached T gives way to the next.

**Strength.** The steps below full are b = the fall + (255 − level) × 4, where the level is `LEVEL`, and for an operator that is not heard `LEVEL` + `TIMBRE`, 0–255. A level of 0 is silent, and so is a b of 1024 or more. Otherwise the strength is `STRENGTH[b mod 64]` >> (b ÷ 64), then × rise >> 16. `STRENGTH` has 64 entries: 65,535 × 2^(−i ÷ 64), rounded to nearest. The operator's sample is wave × strength >> 16, and the channel's is the sum of the operators that are heard. A channel stops completely when all of those have finished.

**Sample channels.** With a as the sample at the position, b as the next one, and c as a counter that starts at 0, the value is a + (b − a) × c ÷ 48,000, rounded down. 8-bit samples count × 256. Then c goes up by `RATE`, and if it is at least 48,000, it drops by 48,000 and the position moves on by one. While a channel fades out, its value is also × (65,536 × (T − t) ÷ T) >> 16.

**Mixing.** For each side:
1. A channel gives v = its value × volume to the direct sum, and v × `ECHO` >> 8 to the echo's.
2. e is what went into the echo `ECHO_DELAY` × 48 samples ago. d is what the last sample left in it, and becomes e + (d − e) × `ECHO_DAMP` ÷ 256.
3. (echo's sum >> 10) + d × `ECHO_FEEDBACK` ÷ 256 goes into the echo, limited to −32,768 to 32,767.
4. The output is ((direct sum >> 10) + (d × echo volume >> 8)) × master volume >> 8, with the same limits.

While `ECHO_DELAY` is 0, nothing goes into the echo and d is 0.

### What stops the machine

- Starting an instrument that is at an odd address, not all in ROM or work RAM, or has a field with too large a value. The same goes for a custom wave that is not all there, if an operator with a `LEVEL` above 0 uses it.
- Starting samples that are not all in ROM or all in work RAM, 16-bit samples at an odd address, or a `LOOP` that is not less than `LENGTH` and not `LOOP_NONE`.
- Writing to a register that can only be read, or a value that a register does not take.

Each is found by the instruction that writes the register.

## Link port

A port for bytes in and out. What plugs into it is a link to other consoles. A game that uses it says so with [`.link`](ASM.md#a-complete-program) in its source. Any other stops with a report if it does.

- **Up to 4 consoles.** Each has a number, 0–3, and registers show which are present.
- **Messages** of 1 to 256 bytes go to one console or to all the others. They arrive whole and in the order they were sent, and none is lost as long as both consoles are there.
- **They arrive once a frame**, with the controllers, at the start of vertical blank. To the core they are one more input, so a recorded session replays exactly.
- **Delay is real.** A message takes a few frames to arrive. Games must be written for that, for example by having each console run the whole game and send only its buttons a few frames early.
- **The headless runner links two or more consoles** in one process, with a set delay, so network games can be tested [without a network](ASM.md#running-it).

| Address | Access | Name | Contents |
|---|---|---|---|
| `$FF0700` | Both | `LINK_ADDRESS` | Where the next message is read from or written to, 4 bytes. Only `stp` writes it. It can be odd |
| `$FF0704` | Both | `LINK_TO` | Whom the next one is for: 0–3, or `TO_ALL`, $FFFF, for all the others |
| `$FF0706` | Write | `LINK_SEND` | Send so many bytes, 1–256, from ROM or work RAM |
| `$FF0708` | Write | `LINK_RECEIVE` | 1 writes the first message to work RAM. The next one is then the first |
| `$FF070A` | Read | `LINK_NUMBER` | Which console this is, 0–3 |
| `$FF070C` | Read | `LINK_PRESENT` | Which consoles are there: bit 0 for console 0 and so on, this one too. 0 without a link |
| `$FF070E` | Read | `LINK_WAITING` | How many bytes the first message has that has arrived, or 0 if none has |
| `$FF0710` | Read | `LINK_FROM` | Which console sent it |

- **What can be read changes once a frame**, at the start of vertical blank, except that receiving a message shows the next one at once.
- **Cost:** the CPU halts for 10 cycles for each message, and 1 for every 2 bytes, rounded up.
- **64 messages are held.** The rest wait in the link until there is room. A console that lets very many wait can lose its connection.
- **A message to a console that is not there** goes nowhere, and so does one to itself.
- **What stops the program**: using these registers without `.link`, sending 0 bytes or over 256, receiving when no message has arrived, and memory where the message does not fit.
- **On Slime Station 1**, a game uses the computer's [network adapter](../station/SPEC.md#network-adapter) without knowing it.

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
| `$40` | 1 | What the game uses: bit 0 is for the [sticks](#controllers), and bit 1 for the [link port](#link-port). The others must be 0 |
| `$41` | 63 | 0; reserved |

## The PC, later

After this console comes a fantasy PC, made of the same parts: the same CPU, copier, layers, sprites, 3D unit and sound, with a 640×480 screen and more input and output. It is [Slime Station 1](../station/SPEC.md). What is built for the console must not stand in its way:

- **The parts stay apart from the console around them.** What differs on the PC, such as the size of the screen and the list of devices, belongs in one place, not in each part.
- **More I/O has room.** Registers for devices can go from `$FF0800` to `$FFFFFF`, and the console leaves those addresses alone.
- Every position and size already holds it, and `CUT` fields and line tables count from the screen's own edges.
- Only the core knows the size. The page and the runner ask for it, and games use `SCREEN_WIDTH` and `SCREEN_HEIGHT`.
- **It has four times the pixels**, so drawing costs four times as much. On the phone that is about 7 ms for the 2D trial and 18 ms for 3D over 3.3 screens. The first fits in a frame and the second does not. The PC is therefore for desktop computers and tablets, and [divides 3D between several threads](../station/SPEC.md#what-was-measured).
- **480 visible lines need another division of the frame,** which is 640 lines.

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
| Is 3D as wobbly as on the PlayStation? | No: corners are steady and textures do not bend | A switch for it |
| Are textures smoothed? | Each material decides, and hard pixels are the default. Nothing in 2D is smoothed | Always, as on the Nintendo 64, or never |
| What do shiny materials reflect? | A picture of the world around them, so reflections pass by as the camera and models move | One that moves with the camera, as on most machines of the time: simpler to paint, but it stands still when the camera circles something round |
| How is a model posed? | The unit places up to 16 parts, each hanging on another. Every corner belongs to one, so joints stay closed | The CPU works out a matrix for each part, which would take most of its time for two soccer teams |
| How large is a pixel's depth? | 32 bits of floating point, which holds for a cockpit and for the horizon | 16 bits, as on a Voodoo, which flickers when a view is that deep |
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
4. **Sound.** **Built**, with music and effects for [Slime Squadron](../../games/2/README.md#squadronasm), and a [player and instruments](../../games/2/README.md#sound-for-any-game) for any game.
5. **3D unit**, then a small 3D game. The unit is built, with [a chrome slime](../../games/2/README.md#chromeasm) to show it, and so is the game, [Slime Wing](../../games/2/README.md#wingasm).
6. **Link port**: in the headless runner first, which is built, then on the page. Consoles in windows of the same browser are connected. Those on other devices are not yet.

After these: the [PC](#the-pc-later), with a 640×480 screen and more I/O.

Games that the console should be able to run. The ones with a name are complete or being built, and the others come later:

- **A space shooter in the way of Star Fox**, fully in 3D and at a steady 60 frames per second. It joins levels on rails with open missions like those of TIE Fighter, and a flight through a trench. This is [Slime Wing](../../games/2/wing/DESIGN.md).
- **A flight sim** that is a light version of Microsoft Flight Simulator, grown from the flight over islands. This is [Slime Airlines](../../games/2/airlines/DESIGN.md).
- **A turn-based strategy game with mechs**, like Front Mission.
- **A soccer game** with the pace of FIFA from 2015 to 2022. This is [Slime FC](../../games/2/soccer/DESIGN.md). It has single matches, seasons and the job of a manager.
- **A racing game** like Need for Speed.
