# Game Slime assembler reference

Status: **built**. A test assembles every `asm` example in `docs/`, and checks the lists of names on this page.

This page covers the source language. Instructions are in [ISA.md](ISA.md), and the hardware is in [SPEC.md](SPEC.md).

An example with a `.reset` line is a complete program. The others are fragments: the test adds a title, an ID and an empty start routine around them.

## Running it

`slime asm game.asm` writes two files next to the source:

- `game.slime`, the cartridge.
- `game.map`, which links addresses to labels, variables and source lines. The runner uses it to name the line in a stop report.

If there is any error, neither file is written. There are no warnings: anything worth mentioning is an error.

The map is text. After its first line, `Game Slime map 1`, each line is one of these:

| Line | Meaning |
|---|---|
| `label <bank> <address> <name>` | Where a label is. A local label follows its global one, as in `print@loop` |
| `var 0 <address> <size> <name>` | Where a variable is, and its size in bytes |
| `line <bank> <address> <size> <file>:<line>` | Which source line wrote these bytes |

## Source text

- Files are UTF-8, with one statement per line. There is no way to continue a statement on the next line.
- `;` starts a comment, except inside quotes.
- Spaces and tabs only separate things. Indentation has no meaning.
- Instructions, registers, directives, macros and functions are written in lowercase. All names are case-sensitive.
- A name starts with a letter or `_` and continues with letters, digits and `_`.
- A name can be defined once. It cannot be the same as an instruction, a register, a macro or a [built-in name](#built-in-names).

## Numbers and text

| Written | Meaning |
|---|---|
| `123` | Decimal |
| `$7F` | Hexadecimal, in either case |
| `%1010_0001` | Binary |
| `'A'` | The ASCII code of one character |
| `"text"` | A string, in `.byte`, `.title`, `.id` and file names |

- `_` may appear between digits, as in `48_000`.
- `0x7F` and `7Fh` are errors. The suggested fix is `$7F`.
- Strings and characters accept `\"`, `\'`, `\\`, `\n` (10) and `\0` (0).

## Expressions

Any number in the source can be an expression. Operators run in this order, highest first, and left to right within a row:

| Operators | Meaning |
|---|---|
| `-x` `~x` | Negate, flip every bit |
| `*` `/` `%` | Multiply, divide rounding toward 0, remainder |
| `+` `-` | Add, subtract |
| `<<` `>>` | Shift; `>>` copies the sign |
| `&` | Bitwise and |
| `^` | Bitwise exclusive or |
| `\|` | Bitwise or |

- Parentheses group as usual.
- `%` means remainder after a value and binary anywhere else.
- Math uses 64-bit signed integers. Overflow and dividing by 0 are errors.
- **The result must fit where it is used.** A byte takes −128 to 255. A 16-bit value takes −32,768 to 65,535. Anything else is an error, never a silent cut.

**Functions**

| Function | Result |
|---|---|
| `lo(x)` `hi(x)` | Low or high byte of a 16-bit value |
| `sizeof(variable)` | The variable's size in bytes |
| `bank(label)` | Bank number of any label |
| `faraddr(label)` | Address of a `.far` routine in any bank |
| `count(asset)` | Number of elements |
| `rate(asset)` `loop(asset)` | Of a `pcm` asset |
| `width(asset)` `height(asset)` | Of a `tilemap` asset, in tiles |

**Labels in expressions.** Adding or subtracting a number gives another address in the same place. Subtracting two labels from the same bank gives a plain number, which is useful for sizes. Other math on a label is an error, apart from `lo` and `hi`.

## Constants

```asm
LIVES      = 3
BRICK_ROWS = 5
BRICKS     = BRICK_ROWS * BRICK_COLUMNS
BRICK_COLUMNS = 8

setup:  mov  r0, #LIVES
        mov  r1, #BRICKS - 1
        ret
```

A constant may be used before the line that defines it. Constants that depend on each other in a circle are an error. A constant cannot contain a label.

**Sizes come before addresses.** The size in `.var`, the count in `.fill` and the numbers in an `.asset` line cannot depend on a label or on a variable's address. They may use constants, `sizeof` and `count`.

## Labels

```asm
count_down:                           ; a global label
        mov  r0, #10
@again: sub  r0, #1                   ; a local label
        jne  @again
        ret

count_up:
        mov  r0, #0
@again: add  r0, #1                   ; a different @again
        cmp  r0, #10
        jne  @again
        ret
```

- A label ends with `:`. It can stand alone or before a statement.
- **Global labels** can be used anywhere, subject to the [bank rules](#banks-and-far-routines).
- **Local labels** start with `@` and belong to the global label above them. Use them for every jump target inside a routine.

## Operands

| Written | Meaning |
|---|---|
| `r0`–`r7`, `w0`–`w3` | A register or a pair |
| `#x` | The value of x |
| `[x]` | Memory at address x |
| `[w0]` | Memory at the address in a pair |
| `[w0+x]` | The same plus x, 0–255 |
| `x` | A jump, branch or call target. Nothing else may be written without `#` or `[ ]` |

```asm
operands:
        mov  r0, #SPRITE_ON | SPRITE_8X8
        st   [SPRITE0_ATTR], r0
        st   [SPRITE0_ATTR + 8], r0   ; the same field of sprite 1
        movw w0, #SPRITE0
        ld   r2, [w0+SPRITE_X]
        ret
```

`callf` may also take a raw bank and address, as in `callf 2:$4123`. Games should use labels.

Operands that could only stop the machine are errors: a shift count that is too large, and writing to the address of a label, which is in ROM.

## Data

| Directive | Effect |
|---|---|
| `.byte a, b, …` | One byte per value. A string gives one byte per character of its UTF-8 text |
| `.word a, b, …` | Two bytes per value, low byte first |
| `.fill count, value` | `count` copies of a byte. `value` is 0 if left out |

```asm
greeting: .byte "Hello", 0            ; strings have no automatic ending
speeds:   .byte 1, 2, 3, -1
corners:  .word greeting, speeds, $1234
blank:    .fill 16
```

Data goes in ROM where it is written, and cannot change while the game runs. Keep it out of the path of running code. Bulk data belongs in [assets](#assets).

## Work RAM variables

```asm
        .var score, 2
        .var lives, 1
        .var bricks, 5 * 8            ; an array

; Add 10 points.
add_score:
        ldw  w0, [score]
        addw w0, #10
        stw  [score], w0
        ret

; In: r0 = brick number. Out: r0 = that brick's byte.
get_brick:
        ext  w0, r0
        addw w0, #bricks
        ld   r0, [w0]
        ret
```

- `.var name, size` reserves `size` bytes. The name is the address of the first.
- Variables fill work RAM from `$8000` upward in source order. They can be declared in any bank and used from every bank.
- They are 0 when the game starts. They cannot be given another starting value; set it in code.
- The assembler stores the first address after the last variable in the cart header. The machine stops if the stack would go below it. Variables that reach past `$EFFF` are an error.
- Always declare the work RAM you use. An address written as a bare number is not protected from the stack.

## Cartridge and interrupt vectors

| Directive | Needed | Effect |
|---|---|---|
| `.title "text"` | Yes | Title, up to 32 bytes |
| `.id "text"` | Yes | Game ID, 1–8 lowercase letters, digits, `-` or `_`. Saves are filed under it, so never change it |
| `.reset label` | Yes | Where the game starts |
| `.vblank label` | No | Handler for the vertical blank interrupt |
| `.line label` | No | Handler for the line interrupt |

Each can appear once, anywhere. The three labels must be in bank 0. Handlers end with `reti` and preserve every register they use.

```asm
        .title  "Counter"
        .id     "counter"
        .reset  start
        .vblank count_frame

        .var frames, 2

start:  mov  r0, #INT_VBLANK
        st   [INT_ENABLE], r0
        ei
loop:   vsync
        jmp  loop

count_frame:
        pushw w0
        ldw  w0, [frames]
        addw w0, #1
        stw  [frames], w0
        popw w0
        reti
```

## Banks and far routines

- `.bank n` puts what follows in bank n, 0–255, written as a plain number. Before the first `.bank`, everything goes in bank 0. Returning to a bank continues where it left off.
- Bank 0 holds up to 16,320 bytes, after its 64-byte header. Other banks hold 16,384. Unused space is filled with 0, which is an illegal opcode.
- `.far name:` declares a routine that is called with `callf` and ends with `retf`. It must be in bank 1 or higher.
- `ret` and `retf` are checked against the global label above them. Inside a `.far` routine, use only local labels.
- `.bank` also ends the routine above it, so the next local label needs a new global label first.
- `call` to a `.far` routine is an error, even within its bank: use `callf`.

**What code may refer to**

| From | Bank 0 labels and variables | Same bank | Another bank |
|---|---|---|---|
| Any operand or data | Yes | Yes | Error |
| `callf label` | Error: use `call` | Yes, if `.far` | Yes, if `.far` |
| `bank(label)` | Yes | Yes | Yes |
| `faraddr(label)` | Error: use the label itself | Yes, if `.far` | Yes, if `.far` |

"Any operand or data" includes `#label`, `lo(label)` and `.word label`. Code in bank 0 follows the same rule: every other bank is "another bank".

**Pointers given to a far routine must point to bank 0 or work RAM.** The caller's bank is not visible while the routine runs. The assembler cannot detect this mistake.

```asm
        .var name_buffer, 8

show_names:
        movw w0, #hero_name           ; bank 0: visible to every bank
        callf draw_text
        movw w0, #name_buffer         ; work RAM: visible to every bank
        callf draw_text
        ret
hero_name: .byte "Slime", 0

        .bank 1
; In: w0 = text ending in 0, in bank 0 or work RAM.
.far draw_text:
        ld   r2, [w0]
        test r2, r2
        jeq  @done
        st   [LOG], r2
        addw w0, #1
        jmp  draw_text
@done:  retf
```

### Tables of far routines

`faraddr(label)` and `bank(label)` give the two parts that `callf rB, wP` needs.

```asm
; In: r0 = level, 0-1.
draw_level:
        pushw w2
        pushw w3
        ext  w1, r0
        movw w2, w1
        addw w2, w1
        addw w2, w1                   ; each entry is 3 bytes
        addw w2, #level_table
        ld   r6, [w2+2]               ; the bank
        ldw  w2, [w2]                 ; the address
        callf r6, w2
        popw w3
        popw w2
        ret

level_table:
        .word faraddr(draw_cave)
        .byte bank(draw_cave)
        .word faraddr(draw_forest)
        .byte bank(draw_forest)

        .bank 1
.far draw_cave:
        retf

        .bank 2
.far draw_forest:
        retf
```

## Assets

`.asset name, type, options` defines an asset. The name is a constant that holds its ID; IDs start at 1 and follow source order. An asset can be declared in any bank and used from every bank.

| Type | Options | Contents |
|---|---|---|
| `tiles` | None | PNG or `.art`, cut into 8×8 tiles |
| `sprites` | `size=` 4, 8, 16 or 32; required | PNG or `.art`, cut into images of that size |
| `palette` | None | PNG, one color per pixel, or data |
| `tilemap` | `width=`, `height=` in tiles; required | Data, one `.word` per entry, row by row |
| `pcm` | `rate=` in Hz, required for data; `loop=` a sample number or `none` | WAV or data |
| `data` | None | Any file, byte for byte, or data |

- With `file="name"`, the asset is a single line. The path is relative to the source file it appears in.
- Without `file=`, the lines that follow are its contents, up to `.endasset`. They can be `.art` or the [data directives](#data).
- The contents must be a whole number of elements, and at least one.
- The table is strict: data cannot fill a `tiles` or `sprites` asset, and `.art` works only in those two.

```asm
        .asset cave_tiles, tiles, file="cave.png"
        .asset jump_sound, pcm, file="jump.wav", loop=none

        .asset cave_map, tilemap, width=4, height=2
        .word 1, 2, 2, 1 | FLIP_X
        .word 3, 0, 0, 3 | FLIP_X | 2 * COLOR_BANK
        .endasset

        .asset lava_colors, palette
        .byte 255, 80, 0, 0           ; red, green, blue, ignored
        .byte 255, 160, 0, 0
        .endasset

load_cave:
        copy_tiles cave_tiles, to=tile(0)
        copy_palette lava_colors, to=color(16)
        copy_pcm jump_sound, to=audio(0)
        ret
```

### Text art

```asm
        .asset coins, sprites, size=4
        .art ".=0 y=226 w=231"
        ".yy..yy."
        "ywwyyyyy"
        "ywwyyyyy"
        ".yy..yy."
        .endasset
```

- `.art` lists each character and its palette index, separated by spaces. The quoted rows after it are the picture, one character per pixel.
- Rows must be equally long. The picture is cut up as a PNG would be, so this one holds two 4×4 images.
- A character missing from the list is an error.

### PNG files

**Cutting.** The picture is cut from left to right, then top to bottom. Its width and height must be multiples of the image size.

**Colors.** Every pixel becomes a palette index by an exact color match:

1. A fully transparent pixel becomes 0. A partly transparent pixel is an error.
2. Any other pixel becomes the lowest index from 1 to 255 whose color is exactly the same.
3. A color with no exact match is an error. The message gives the pixel's position and the nearest color as the suggested fix. Colors are never rounded silently.

Index 0 is never chosen for a visible pixel, so opaque black becomes 16. The PNG's own palette order is ignored; only its colors count.

The colors searched are the reset palette. To use others, add `palette=name` with a `palette` asset. Its first color is matched as index 0, or as index n with `base=n`; load it at that same index with `copy_palette`.

**The reset palette** is the xterm 256-color set:

| Index | Color |
|---|---|
| 0–7 | `#000000 #800000 #008000 #808000 #000080 #800080 #008080 #C0C0C0` |
| 8–15 | `#808080 #FF0000 #00FF00 #FFFF00 #0000FF #FF00FF #00FFFF #FFFFFF` |
| 16–231 | 16 + 36 × r + 6 × g + b, for r, g and b from 0 to 5. Levels 0–5 are 0, 95, 135, 175, 215, 255 |
| 232–255 | Grays: 8 + 10 × (index − 232) for red, green and blue |

For a `palette` asset, a PNG's pixels are the colors themselves, in reading order, up to 256.

### WAV files

- Mono, uncompressed, 8-bit or 16-bit, up to 48,000 Hz. Anything else is an error.
- Samples become signed 8-bit. A 16-bit sample keeps its high byte.
- The rate comes from the file. `loop=none` is the default.

## Macros

```asm
        .macro set_sprite number, image, x, y, attr=SPRITE_ON | SPRITE_8X8
        movw w0, #\image
        stw  [SPRITE0_IMAGE + \number * 8], w0
        mov  r0, #\x
        st   [SPRITE0_X + \number * 8], r0
        mov  r0, #\y
        st   [SPRITE0_Y + \number * 8], r0
        mov  r0, #\attr
        st   [SPRITE0_ATTR + \number * 8], r0
        .endm

place_sprites:
        set_sprite 0, 0, 60, 100
        set_sprite number=1, image=64, x=20, y=20
        ret
```

- `.macro name parameter, parameter=default` starts a definition and `.endm` ends it. `\parameter` stands for the argument.
- Use a macro like an instruction. Arguments go in order or by name; those in order come first.
- An argument can be a register, an expression, a string, or an operand such as `#5` or `[score]`. An expression counts as one value, as if in parentheses.
- Local labels inside a macro are private to each use. A macro cannot define global labels, variables, constants or assets.
- A macro may use other macros, but not itself, and must be defined before it is used.
- An error inside a macro reports both the line in the macro and the line that used it.

### Built-in macros

These start the [copier](SPEC.md#copier). Arguments go in order or by name, as for any macro, and must be known at assembly time. Each one adds 12 bytes of code where it is used and a 20-byte record after the bank's own code. It takes 18 cycles plus the copy. Registers and flags do not change.

| Macro | Defaults | Purpose |
|---|---|---|
| `copy_tiles name, first, count, to=tile(n)` | Whole asset | Tiles to video RAM |
| `copy_sprites name, first, count, to=video(a)` | Whole asset | Sprite images to video RAM |
| `copy_palette name, first, count, to=color(n)` | Whole asset | Colors to the palette |
| `copy_map name, x, y, width, height, to=video(a), col, row` | Whole map to column 0, row 0 | Part of a tilemap into a 32×32 layer map |
| `copy_pcm name, first, count, to=audio(a)` | Whole asset | Samples to audio RAM |
| `copy_data name, first, count, to=place` | Whole asset | Bytes from any asset type to any place |
| `draw_image name, first, to=video(a), stride` | First image, stride 128 | One sprite image into a pixel buffer, skipping color 0. `stride` is the width of the buffer |
| `save_write from=ram(a), count=n, to=save(a)` | None | Work RAM to save RAM |
| `save_read from=save(a), count=n, to=ram(a)` | None | Save RAM to work RAM |
| `fill_bytes value, count, to=place` | None | Fill with a byte |
| `fill_words value, count, to=place` | None | Fill with a 2-byte value; `count` is in values |

`first` is 0 and `count` is the rest of the asset if left out. One copy moves at most 65,535 elements. `copy_data` counts in elements of the asset's own type. A place is one of these:

| Place | Memory |
|---|---|
| `ram(address)` | Work RAM, sprite table or palette |
| `video(address)` | Video RAM |
| `audio(address)` | Audio RAM |
| `save(address)` | Save RAM |
| `tile(n)` | Video RAM address n × 64 |
| `color(n)` | Palette entry n |

**When a value is only known while the game runs**, build the record in work RAM:

```asm
        .var copy_record, COPY_RECORD_SIZE

; Copy 64 bytes of video RAM to address 0.
; In: w0 = address to copy from.
copy_block:
        stw  [copy_record + COPY_FIRST], w0
        movw w0, #0
        stw  [copy_record + COPY_FIRST + 2], w0
        stw  [copy_record + COPY_TO], w0
        mov  r0, #MEM_VIDEO
        st   [copy_record + COPY_SOURCE], r0
        st   [copy_record + COPY_DEST], r0
        movw w0, #64
        stw  [copy_record + COPY_COUNT], w0
        movw w0, #copy_record
        stw  [COPY], w0
        ret
```

## Includes

`.include "enemies.asm"` reads another file as if its text were written there. The path is relative to the file with the `.include`. The current bank carries into the file and back out. Including a file twice, or in a circle, is an error.

A file whose name ends in `.yaml` is a [quest file](QUESTS.md): people, jobs and conversations, which become tables and texts.

## Built-in names

**Registers of the hardware.** The [register tables](SPEC.md#registers) give the meaning of each field.

| Names | What they are |
|---|---|
| `LINE` `LINE_TARGET` `FRAME` `INT_ENABLE` `COPY` `RANDOM` `SEED` `LOG` `ROM_BANK` `MASTER_LEFT` `MASTER_RIGHT` | Addresses of single registers |
| `SPRITE0`–`SPRITE255`, `LAYER0`–`LAYER3`, `PORT1`–`PORT4`, `SYNTH0`–`SYNTH5`, `PCM0`–`PCM1` | Address of each block |
| A block name and a field, such as `SPRITE0_X` or `LAYER2_MODE` | Address of that field |
| The block name without its number, such as `SPRITE_X` or `LAYER_MODE` | Offset of the field within its block |
| `PALETTE` | `$F800`, the first palette entry |

| Block | Fields |
|---|---|
| `SPRITE` | `X Y IMAGE ATTR COLOR USER` |
| `LAYER` | `MODE COLOR SCROLL_X SCROLL_Y ADDRESS WIDTH HEIGHT` |
| `PORT` | `TYPE CONNECTED HELD HELD_HI PRESSED PRESSED_HI RELEASED RELEASED_HI AXIS0 AXIS1 AXIS2 AXIS3 TOUCH_X TOUCH_Y TOUCHING` |
| `SYNTH` | `GATE WAVE PITCH PULSE ATTACK DECAY SUSTAIN RELEASE LEFT RIGHT WAVE_ADDRESS LEVEL` |
| `PCM` | `PLAY LEFT RIGHT START LENGTH LOOP RATE POSITION` |

`SPRITE_USER` is the first of the two free bytes. A field ending in `_HI` is the high byte of the 16-bit field before it.

**Values**

| Names | Values |
|---|---|
| `INT_VBLANK` `INT_LINE` | 1, 2 |
| `SPRITE_ON` | 1 |
| `SPRITE_4X4` `SPRITE_8X8` `SPRITE_16X16` `SPRITE_32X32` | 0, 2, 4, 6 |
| `SPRITE_FLIP_X` `SPRITE_FLIP_Y` | 8, 16 |
| `SPRITE_LAYER0` to `SPRITE_LAYER3` | 0, 32, 64, 96 |
| `FLIP_X` `FLIP_Y` `COLOR_BANK` | `$0400`, `$0800`, `$1000`, for tile entries |
| `MODE_OFF` `MODE_TILES` `MODE_PIXELS` | 0, 1, 2 |
| `WAVE_PULSE` `WAVE_TRIANGLE` `WAVE_SAW` `WAVE_SINE` `WAVE_NOISE` `WAVE_CUSTOM` | 0 to 5 |
| `LOOP_NONE` | `$FFFF` |
| `NOTE_C0` to `NOTE_G9` | A pitch: note number × 256. Sharps add `S`, as in `NOTE_FS4`. `NOTE_C4` is `$3C00` and `NOTE_A4` is `$4500` |
| `TYPE_NONE` `TYPE_PAD` `TYPE_CUSTOM` | 0, 1, 2 |
| `PAD_UP` `PAD_DOWN` `PAD_LEFT` `PAD_RIGHT` `PAD_A` `PAD_B` `PAD_X` `PAD_Y` | 1, 2, 4, 8, 16, 32, 64, 128, for `HELD` |
| `PAD_HI_L` `PAD_HI_R` `PAD_HI_START` `PAD_HI_SELECT` | 1, 2, 4, 8, for `HELD_HI` |
| `COPY_SOURCE` `COPY_DEST` `COPY_MODE` `COPY_ID` `COPY_FIRST` `COPY_COUNT` `COPY_TO` `COPY_ROWS` `COPY_FROM_STRIDE` `COPY_TO_STRIDE` | Offsets in a copy record: 0, 1, 2, 4, 6, 10, 12, 14, 16, 18 |
| `COPY_RECORD_SIZE` | 20 |
| `MEM_ASSET` `MEM_RAM` `MEM_VIDEO` `MEM_AUDIO` `MEM_SAVE` `MEM_FILL_BYTE` `MEM_FILL_WORD` | 1 to 7, for `COPY_SOURCE` and `COPY_DEST` |
| `COPY_RECTANGLE` `COPY_SKIP_0` | 1, 2, for `COPY_MODE` |

**Directives:** `.art .asset .bank .byte .endasset .endm .far .fill .id .include .line .macro .reset .title .var .vblank .word`

**Functions:** `audio bank color count faraddr height hi lo loop ram rate save sizeof tile video width`. A word directly before `(` is always a function, so your own names may still be `loop` or `color`. Instructions, registers and built-in macros cannot be reused.

## Errors

Every error gives the file and line, the problem and a suggested fix. One run reports all of them, in source order.

```
game.asm:12: error: unknown register `r9` in `add r9, #1`
  fix: use r0-r7
game.asm:20: error: unknown name `SPRITE0_XX`
  fix: did you mean `SPRITE0_X`?
game.asm:31: error: 300 does not fit in a byte in `mov r0, #300`
  fix: use -128 to 255, or a pair: `movw w0, #300`
game.asm:44: error: `ld r0, score` needs brackets to read memory
  fix: `ld r0, [score]`
```

## What it does not have

There is no conditional assembly, no repeat directive, no linker, and no way to choose an exact address. Each `.asm` program is assembled as a whole.
