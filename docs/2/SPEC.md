# Game Slime 2 hardware spec

Status: **draft for review**. Nothing here is built. Where a choice is still open, the text states the default and points to its [question](#open-questions).

Game Slime 2 is a second console, not a new version of the first. [Game Slime](../SPEC.md) stays as it is, and so do its games.

**The rules carry over:**

- One way to do each thing, uniform records, no hidden state.
- The same cartridge, inputs and save give the same pictures and sound everywhere, using integer math only.
- Anything the spec does not define stops the machine with a report.

## At a glance

| | Game Slime | Game Slime 2 |
|---|---|---|
| CPU | 8-bit, 9.8304 MHz | 16-bit, 24.576 MHz |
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

A throwaway trial of the costly parts, in integer-only Rust compiled to WASM, run in Node on one core of a 2.1 GHz Xeon server. A frame lasts 16.7 ms. Timings varied by up to about 2× between runs, so each is a range.

| Work in one frame | Time |
|---|---|
| CPU: 409,600 cycles, about 210,000 instructions | 1.7–2.0 ms |
| 2D: 4 turned full-screen layers and 512 turned, blended 32×32 sprites | 1.4–3.6 ms |
| Sound: 12 FM channels and 8 smoothed sample channels | about 0.1 ms |
| 3D: a scene of 1,992 triangles, transformed, lit and smoothed | 2.0–3.9 ms |
| 3D: 2,000 triangles covering 3.3 screens, smoothed | 7.4–10.7 ms |
| 3D: 2,000 triangles covering 5.1 screens, smoothed | 10.3–16.1 ms |
| 3D: 2,000 triangles covering 10 screens, smoothed | 24–33 ms |

What follows from it:

- **2,000 triangles is affordable. Unlimited pixels are not.** Covering the screen many times over costs more than the triangles do, so the 3D unit needs a budget for pixels as well.
- **The CPU can be generous.** Its share of the frame is small.
- **A phone has not been measured.** The 3D budget is not final until one has.
- **WASM's vector instructions did not clearly help** when the compiler was left to use them, so the design does not count on them.

WebGL would be faster, but its results differ between devices, which would break the rule that every platform draws the same picture.

## CPU: 16-bit, 24.576 MHz

- Sixteen 16-bit registers `r0`–`r15`, which pair into eight 32-bit registers `p0`–`p7` (`p0` = `r1:r0`, low half in `r0`). Also `PC`, `SP` and flags `Z C N V`. Little-endian.
- **Pairs hold addresses.** An address is 24 bits, so the top byte of the pair must be 0, or the machine stops. Pairs also add, subtract, compare and shift as 32-bit numbers.
- **Instructions are made of 16-bit words:** one byte of opcode and two 4-bit register numbers, then up to two words of operands.
- **Memory instructions name their size:** `ldb`, `ldw` and `ldp` for a byte, a word and a pair. There is no plain `ld`. In Game Slime it means one byte, so an old habit gets an error with a fix instead of a load of the wrong size.
- **Cost:** 1 cycle for each word or byte read or written, instruction words included. Multiplying and dividing add a fixed number.
- **Words sit at even addresses.** The assembler aligns variables and data. An odd address stops the machine. ([Question 2](#open-questions))
- **Math for games:** 16×16-bit multiply, 32÷16-bit divide, a multiply for 8.8 fixed point, and `sin`, `cos`, `atan2` and `sqrt` from stored tables. ([Question 3](#open-questions))
- Interrupts, `vsync`, `wait`, the calling convention and the stack limit work as in Game Slime. There are no far calls, because there are no banks.

### Timing

- 60 frames per second, 320 lines of 1,280 cycles. Lines 0–239 are visible and 80 are blank: a quarter of the frame.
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

Everything else is unmapped and stops the machine.

- **An asset is a label** in ROM. Code can read it directly, and `count(name)`, `width(name)` and the rest still give its details.
- **The copier** moves blocks and rectangles faster than a loop can. It keeps Game Slime's rules, with 24-bit addresses in place of memory codes and asset IDs.
- **There is no audio RAM.** Sample channels play from ROM or work RAM, so long sounds need no code to feed them.

## Color

A color is 16 bits: 5 each of red, green and blue, from the low bit up, and a top bit that is 1 for a solid color and 0 for clear. ([Question 4](#open-questions))

Art is stored in one of two formats:

| Format | One pixel | Notes |
|---|---|---|
| Indexed | 1 byte | An index into one of 16 palettes of 256 colors. 0 is clear |
| Direct | 2 bytes | A color |

## Layers

Four layers, back to front, each off, tiles or pixels.

- **Tiles:** a map of 8×8 tiles, 64 or 128 on a side, that wraps or is clear outside its edges. An entry is 4 bytes: a 16-bit tile number, flips and a palette.
- **Pixels:** a buffer of any size, in either format.
- **Transform:** every layer has a position, angle, scale and shear.
- **Line table:** a layer can read its position and transform from a table in RAM with one record for each line. This is what the SNES did for Mode 7 floors, curved roads and waves, without an interrupt on every line. A shared routine fills the table for a floor from a camera's position, height, heading and tilt. ([Question 5](#open-questions))
- **Blending:** replace, mix by an amount, add or subtract.

## Sprites

512 records of 32 bytes. Everything about a sprite is in its own record.

| Field | Size | Meaning |
|---|---|---|
| `X`, `Y` | 2 each | Top left corner before turning and scaling; signed |
| `IMAGE` | 4 | Address in video RAM |
| `WIDTH`, `HEIGHT` | 2 each | 1–256 |
| `ATTR` | 2 | On, flips, layer, format, blending |
| `PALETTE` | 2 | Palette, and an offset added to indexed pixels |
| `ANGLE` | 2 | 65,536 is a full turn, about the center |
| `SCALE_X`, `SCALE_Y` | 2 each | 8.8 fixed point; 256 is actual size |
| `SHEAR` | 2 | 8.8 fixed point |
| `ALPHA` | 2 | Amount for mixing |
| `USER` | 6 | Free for the game to use |

- Angle, scale and shear together can express any affine transform. They replace the raw matrix of the SNES and the Game Boy Advance, whose entries map the screen back to the image and are easy to get backwards. ([Question 6](#open-questions))
- **Limit:** 8,192 sprite pixels on a line, enough for 256 sprites 32 pixels wide. Sprites past the limit are not drawn, and a register counts them. ([Question 7](#open-questions))

## 3D unit

The unit runs beside the CPU. It reads a list of commands and draws into a pixel buffer in video RAM, which a layer then shows. 2D layers and sprites can therefore go behind the 3D picture and in front of it.

- **It transforms and lights as well as draws.** 2,000 triangles share about 1,000 corners. By a rough count, a corner would cost the CPU 155 cycles and a triangle 40, so the work would fill over half of every frame. A Voodoo card did leave it to the PC's processor. ([Question 8](#open-questions))
- **Drawing features**, from the Voodoo: perspective-correct textures up to 256×256, nearest or smoothed; shading across each triangle; a 16-bit depth buffer; mixing and adding; clear texels; fog; and dithering to 16-bit color.
- **Meshes:** 16-byte corners (position, normal, texture position, color) and 8-byte triangles (three corner numbers and a material).
- **Commands:** clear, set the camera, set a light, set fog, set a material, draw a mesh with a matrix.

### Budget

- A triangle costs 64 cycles and a covered pixel costs 1, whether or not something hides it. A frame's 409,600 cycles therefore draw 2,000 triangles covering 281,600 pixels: 3.7 screens.
- A list that costs more takes longer and is ready in a later frame, as on real hardware. The game drops to 30 frames per second, and the console itself never slows down.
- A register says when the picture is ready. ([Question 9](#open-questions))

## Sound

Stereo, 48 kHz. Every channel has its own left and right volume.

- **12 identical synth channels.** Each plays one of Game Slime's six waves, or 4-operator FM.
- **FM** follows the YM2612: the same eight ways to connect four operators, feedback on the first, and for each operator a frequency multiple, detune, level and envelope. The arithmetic is our own and will be exactly defined. Instruments made for a Mega Drive can be converted, but will not sound identical. ([Question 10](#open-questions))
- **8 sample channels:** 16-bit or 8-bit, mono or stereo, any rate up to 48,000 Hz, smoothed between samples, with loop points. ([Question 11](#open-questions))
- **One echo,** which any channel can feed. ([Question 12](#open-questions))

## Link port

A general port for bytes in and out. The first thing to plug into it is a link to other consoles.

- **Up to 4 consoles.** Each has a number, 0–3, and registers show which are present. ([Question 13](#open-questions))
- **Messages** of 1 to 256 bytes go to one console or to all the others. They arrive whole, in order and never lost.
- **They arrive once a frame**, with the controllers, at the start of vertical blank. To the core they are one more input, so a recorded session replays exactly.
- **Delay is real.** A message takes a few frames to arrive. Games must be written for that, for example by having each console run the whole game and send only its buttons a few frames early.
- **The headless runner links two or more consoles** in one process, with a set delay, so network games can be tested without a network.

### On the web page

The page carries messages over WebRTC, which joins two browsers directly. That leaves two things the page cannot do alone:

- **Meeting.** Browsers must first swap a short description of themselves some other way. GitHub Pages only serves files, so this needs either players to copy a code each way, or a small server that gives out room codes. ([Question 14](#open-questions))
- **Difficult networks.** Some, often mobile ones, refuse direct connections. Those need a relay server, which costs money to run. Without one, some pairs of players cannot connect.

Players who connect directly can see each other's IP address. The page must say so before it joins them.

## Controllers

4 ports, updated once a frame as in Game Slime. The standard pad gains two analog sticks and the L2 and R2 buttons, which 3D games need. The touch pad gets one stick, shown when a game asks for it. ([Question 15](#open-questions))

## Cartridge and tools

- The same `slime` command and assembler build both consoles' games. `.console 2` at the top of a source file picks this one.
- The cartridge header gives the console. The page and the runner read it and start the right core, and one list shows the games for both.
- Game Slime 2 does not play Game Slime cartridges itself. ([Question 16](#open-questions))
- Each console has its own core crate. What both can share, such as the assembler's language, stays in one place.

## Open questions

Each default is what the text above says.

| | Question | Default | The other way |
|---|---|---|---|
| 1 | Is 24.576 MHz the right speed? | Yes: about 5 times the work of Game Slime | Slower makes games feel more constrained; faster costs phones battery |
| 2 | What does a word at an odd address do? | Stops with a report | Allow it, at 1 more cycle: forgiving, but slow code goes unnoticed |
| 3 | Are `sin`, `cos`, `atan2` and `sqrt` instructions? | Yes | Games include tables, as Game Slime's do |
| 4 | How is 16-bit color split? | 5-5-5 and a clear bit, one format everywhere | 5-6-5: smoother greens, but clear pixels need a reserved color |
| 5 | How are Mode 7 floors made? | A table with a record per line, and a routine to fill it | A layer mode that takes a camera: simpler, but only makes floors |
| 6 | How is a sprite's transform given? | Angle, scale and shear | A raw matrix |
| 7 | What happens past the sprite pixel limit? | Extra sprites are not drawn, and are counted | Stop with a report |
| 8 | Who moves and lights 3D corners? | The 3D unit | The CPU: more like a Voodoo, but over half of each frame goes to it at 2,000 triangles |
| 9 | What if a 3D picture is not ready in time? | It arrives in a later frame | Stop with a report |
| 10 | How close is FM to the YM2612? | Same structure, our own exact arithmetic | A faithful copy, quirks included, so its instruments sound the same |
| 11 | How many sample channels? | 8 | 4, twice Game Slime's |
| 12 | Is there an echo? | Yes, one | No |
| 13 | How many consoles can link? | 4 | 2: simpler games and connections |
| 14 | How do players meet? | Copied codes first, room codes later | Room codes from the start, which needs a server you own |
| 15 | What does the pad gain? | Two sticks, L2 and R2 | Nothing |
| 16 | Does it play Game Slime cartridges? | No; the page plays both consoles | Yes, by including the old hardware |

## Plan

Each step is one pull request, ending in something that runs in the browser and from the command line.

1. **CPU, memory map and assembler**, with a CPU reference page like Game Slime's.
2. **Copier, color and layers**, with transforms, blending and line tables.
3. **Sprites and controllers**, then a first small 2D game.
4. **Sound.**
5. **3D unit**, then a small 3D game.
6. **Link port**: in the headless runner first, then on the page.
