# Game Slime 2 assembler reference

Status: **built**, apart from [what is missing](#what-is-missing). A test assembles every `asm` example in `docs/2`, and checks the list of names on this page.

The language is Game Slime's, and [its reference](../ASM.md) applies except where this page differs. Instructions are in [ISA.md](ISA.md), and the hardware is in [SPEC.md](SPEC.md).

## A complete program

```asm
        .console 2
        .title  "Counter"
        .id     "counter"
        .reset  start
        .vblank count_frame

        .var frames, 4

start:  mov  r0, #INT_VBLANK
        stw  [INT_ENABLE], r0
        ei
loop:   vsync
        jmp  loop

count_frame:
        pushp p0
        ldp  p0, [frames]
        addp p0, #1
        stp  [frames], p0
        popp p0
        reti
```

`.console 2` must be the first line of the file that is given to `slime asm`, after any comments. Without it, a program is for Game Slime. Included files do not repeat it.

The programs in [games/2](../../games/2) are larger examples.

## Differences

| Topic | Game Slime | Game Slime 2 |
|---|---|---|
| Registers | `r0`–`r7` of 8 bits, pairs `w0`–`w3` | `r0`–`r15` of 16 bits, pairs `p0`–`p7` |
| `[pair+x]` | x from 0 to 255 | x from −32,768 to 32,767, so `[p0-4]` works too |
| `lo(x)` `hi(x)` | The bytes of a 16-bit value | The words of a 32-bit value |
| `.word` | Can hold an address | Cannot: an address needs `.long` |
| `.var` | From `$8000`, 28,672 bytes | From `$800000`, 524,288 bytes |
| Code and data | In banks of 16,384 bytes | In one piece of up to 8 MB |
| `.bank`, `.far`, `bank( )`, `faraddr( )` | For banks | Do not exist |

- **There are no banks.** Any code can use any label.
- A number for a pair or an address may have up to 32 bits: −2,147,483,648 to 4,294,967,295. A number for a register may have 16. A shift count is 0–15 for a register and 0–31 for a pair.
- Addresses that could only stop the machine are errors: odd ones for words, pairs and code, and single bytes of hardware registers.

## Data

| Directive | Effect |
|---|---|
| `.byte a, b, …` | One byte per value, or per character of a string |
| `.word a, b, …` | Two bytes per value |
| `.long a, b, …` | Four bytes per value. A label gives its address |
| `.float a, b, …` | Four bytes per value: [floating-point numbers](#floating-point-numbers) |
| `.fill count, value` | `count` copies of a byte |

```asm
names:    .byte "Slime", 0
heights:  .word -20, 0, 1000
handlers: .long names, heights
gravity:  .float 0.25, -9.8, 3
```

**The assembler aligns everything.** Words, pairs and code must be at even addresses, so it adds a byte of 0 where one is needed. This has two effects:

- A label is always the address of what follows it, after the added byte. So the distance from a `.byte` table to the next label can be one more than the table's size. To measure a table exactly, put `.byte` after the closing label or count the entries.
- Variables of 1 byte are packed together. Larger ones start at an even address.

## Floating-point numbers

A number with a decimal point, such as `1.5`, `0.001` or `-3.0`, is a floating-point number. It works in `.float`, in constants and in the instructions that take `#x` for one: `movf`, `addf`, `subf`, `mulf`, `divf` and `cmpf`.

```asm
GRAVITY = 0.2
FRAMES_PER_SECOND = 60

        .var speed, 4

fall:   ldp  p0, [speed]
        addf p0, #GRAVITY
        cmpf p0, #8
        jlts @slow
        movf p0, #480 / 60.0          ; the fastest fall
@slow:  stp  [speed], p0
        ret

gravity_per_second: .float GRAVITY * FRAMES_PER_SECOND
```

- A whole number works anywhere a floating-point number does, so `cmpf p0, #8` compares with 8.0. The reverse is an error: `movp p0, #8.0` would load the wrong bits without anyone noticing.
- Math with a decimal point anywhere in it uses `+`, `-`, `*` and `/` on 64-bit floating-point numbers. The result is rounded once, to the nearest 32-bit number, where it is used.
- **`/` between two whole numbers still rounds toward 0.** `1 / 2` is 0, and `1 / 2.0` is 0.5.
- There are digits on both sides of the point, and no exponents: `0.0015`, not `.0015` or `1.5e-3`.

## Built-in names

| Names | Values |
|---|---|
| `LINE` `LINE_TARGET` `FRAME` `INT_ENABLE` `RANDOM` `SEED` `LOG` `BACKDROP` | Addresses of the [registers](SPEC.md#timing-and-other-registers). Use `ldw` and `stw` |
| `COPY` | The register that starts a [copy](SPEC.md#copier). Use `stp` |
| `COPY_MODE` `COPY_ROWS` `COPY_FROM` `COPY_TO` `COPY_COUNT` `COPY_FROM_STRIDE` `COPY_TO_STRIDE` `COPY_RECORD_SIZE` | Offsets in a copy's record, and its size, 20 |
| `COPY_SKIP_0` `COPY_SKIP_CLEAR` `COPY_FILL` | Values of `COPY_MODE` |
| `LAYER0` to `LAYER3` | Addresses of the registers of each [layer](SPEC.md#layers) |
| `LAYER0_MODE` and the like | The address of one register: `LAYER` and a number, then the name in the SPEC |
| `LAYER_MODE` and the like | The offset of a register in its layer, for code that works on any layer |
| `LAYER_SIZE` | 64, from one layer's registers to the next |
| `MODE_TILES` `MODE_INDEXED` `MODE_DIRECT` `MODE_WRAP` `MODE_TRANSFORM` `MODE_LINES` `BLEND_MIX` `BLEND_ADD` `BLEND_SUBTRACT` | The parts of `LAYER_MODE` |
| `FLIP_X` `FLIP_Y` `TILE_OFFSET` `TILE_PALETTE` | The parts of a tile entry. Multiply the last two by an offset or a palette |
| `LINE_U` `LINE_V` `LINE_DU` `LINE_DV` `LINE_RECORD_SIZE` | Offsets in a record of a [line table](SPEC.md#line-tables), and its size, 16 |
| `VIDEO` `SAVE` `PALETTES` | Where video RAM, save RAM and the palettes start |
| `PALETTE_SIZE` | 512, from one palette to the next |
| `COLOR_SOLID` | $8000, the bit of a color that is not clear |
| `SCREEN_WIDTH` `SCREEN_HEIGHT` | 320 and 240 |
| `INT_VBLANK` `INT_LINE` | 1 and 2, the bits of `INT_ENABLE` |

## Errors

Every error has a fix, as on Game Slime. Instructions, registers and directives that only the first console has get their translation:

```
game.asm:7: error: there is no instruction or macro `ld`
  fix: use `ldw` for a word, `ldb` for a byte or `ldp` for a pair
game.asm:8: error: unknown register `w0` in `movp w0, #message`
  fix: pairs are p0-p7 on this console
```

## Running it

`slime run game.slime` picks the console from the cartridge. It prints the debug log and the final registers. `--input`, `--png` and `--wav` are errors until the hardware they need is built.

The map file is the same as Game Slime's, with bank 0 on every line.

## What is missing

Assets and macros for copies are next. Quest files arrive with the first game that needs them. Until then `.asset`, `.art` and including a `.yaml` file are errors.
