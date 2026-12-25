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

`.sticks` anywhere in the source says that the game uses the pads' [sticks, L2 and R2](SPEC.md#controllers). `.link` says that it uses the [link port](SPEC.md#link-port).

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
| An asset's name | Its ID | Its address, like a label |
| Colors | 4 bytes | 2 bytes, written `rgb(255, 80, 0)` |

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

## Colors

`rgb(red, green, blue)` is a solid 16-bit color. Each value is 0–255, as in a paint program, and becomes the nearest of the 32 levels that a color can hold. A clear color is 0.

## Assets

`.asset name, type, options` defines an asset. The name is the asset's address in ROM, so code can read it as it reads any table. The assembler puts all assets after the code, so an `.asset` can stand anywhere.

| Type | Options | Contents | One element |
|---|---|---|---|
| `tiles` | None | PNG or `.art`, cut into 8×8 tiles | A tile, 64 bytes |
| `sprites` | `width=`, `height=` in pixels, 1–256; required | PNG or `.art`, cut into images of that size | An image, a byte for each pixel |
| `indexed` | `levels=`, 0–8, for a PNG | PNG or `.art`, for `MODE_INDEXED` | A pixel, 1 byte |
| `direct` | `levels=`, 0–8 | PNG, for `MODE_DIRECT` | A pixel, 2 bytes |
| `palette` | None | PNG, or data with one `.word` per color | A color, 2 bytes |
| `tilemap` | `width=`, `height=` in tiles; required | Data, one `.long` per [entry](SPEC.md#layers) | An entry, 4 bytes |
| `mesh` | `parts=1`, `radius=` | [OBJ file](#models) | A byte |
| `pcm` | `rate=` in Hz, required for data; `format=` for data, a sum of `FORMAT_16` and `FORMAT_STEREO`; `loop=` a sample number or `none` | WAV or data | A sample, with both sides of a stereo one |
| `data` | None | Any file, byte for byte, or data | A byte |

- `file="name"`, `.art` and `.endasset` work as [on Game Slime](../ASM.md#assets).
- `count(name)` is the number of elements. `width(name)` and `height(name)` give the size of an `indexed` or `direct` picture or of one `sprites` image in pixels, and of a `tilemap` in tiles.
- **A `sprites` asset is a sheet of images**, taken from left to right and then from top to bottom. Image n starts at `n * width(name) * height(name)`, in the asset and in its copy in video RAM. For a sprite with direct pixels, use a `direct` asset that is one image wide, with its images one below the other.

```asm
        .asset sky_colors, palette
        .word 0, rgb(20, 40, 90), rgb(255, 255, 255)
        .endasset

        .asset stars, tiles
        .art "#=1 *=2"
        "########"
        "##*#####"
        "########"
        "########"
        "#####*##"
        "########"
        "########"
        "########"
        .endasset

        .asset sky, tilemap, width=2, height=1
        .long 0, 0 | FLIP_X
        .endasset

load_sky:
        copy_asset sky_colors, to=PALETTES
        copy_asset stars, to=VIDEO
        copy_map sky, to=VIDEO + $1000, col=4, row=2
        ret
```

**The colors of a PNG** are rounded as by `rgb( )`, and a fully transparent pixel is clear. A partly transparent one is an error. One PNG can give both a picture and its palette:

```asm
        .asset cave_colors, palette, file="cave.png"
        .asset cave, tiles, file="cave.png", palette=cave_colors
```

- **A `palette` from a PNG** is a clear color and then each different color in the picture, in reading order, up to 255.
- **`palette=name`** is required for `tiles`, `sprites` and `indexed` from a PNG. Every pixel becomes the first index whose color is the same after rounding. One that is not there is an error, which names the nearest color.
- `base=n` counts the palette's colors from index n in place of 0. Load it there too.

### Textures

`levels=n` puts n smaller copies after an `indexed` or `direct` picture, as a [texture](SPEC.md#textures) of the 3D unit can have. Each pixel of a copy is the mean of the four that it stands for, or clear if most of them are. In an `indexed` picture it is the nearest color of the palette.

- Both sides of the picture must be powers of 2. A picture of 64 × 64 has up to 6 copies.
- `levels(name)` is the number of copies, for `MATERIAL_LEVELS`. `count(name)` includes their pixels, so `copy_asset` copies all.

### Models

A `mesh` asset is a [mesh](SPEC.md#meshes) for the 3D unit. It comes from an OBJ file, which Blender and most other 3D programs can write:

```asm
SHIP_HULL = 0                         ; the materials that the model names
SHIP_GLASS = 1

        .asset ship, mesh, file="ship.obj"
        .asset ship_paint, direct, file="paint.png", levels=6

        .var materials, 2 * MATERIAL_SIZE

copy_paint:
        copy_asset ship_paint, to=VIDEO
        mov  r0, #levels(ship_paint)
        stw  [materials + MATERIAL_LEVELS], r0
        ret
```

- **Materials:** each name after `usemtl` must be a constant in the program: the number of that [material](SPEC.md#materials) in the list. Faces before the first one have material 0. The OBJ file's own `.mtl` file is not used.
- **Directions:** in the file, x goes right, y up and z toward the viewer. The console's z goes away from the viewer, so the sign of z changes. A ship that flies along −z in the file, as Blender writes it by default, flies ahead at an angle of 0.
- **Faces** with more than 3 corners are cut into triangles, which only works if they bulge outward everywhere. They go counterclockwise in the file, and the assembler turns them around.
- **Normals** that are missing are the mean of the faces around a corner.
- **Colors** of corners, which some programs add to `v` lines as three more numbers from 0 to 1, are kept.
- **`MESH_SCALE`** is chosen so that corners are as exact as possible. The model keeps its size.
- **With `parts=1`**, each name after `o` or `g` must be a constant too: the number of the [part](SPEC.md#places) that the corners below it belong to. Each part's corners are counted from its own joint, so model each part with its joint at 0. Faces between two parts need normals in the file. `radius=` is then how far any corner can get from part 0's joint in any pose. Without it, the unit never skips the mesh.

### Sounds

A `pcm` asset is a sound for a [sample channel](SPEC.md#sample-channels). The WAV can have 8 or 16 bits, be mono or stereo, and have any rate up to 48,000 Hz. It is stored as it is. Samples play from ROM, so there is nothing to copy:

```asm
        .asset jump, pcm, file="jump.wav"

        .asset hum, pcm, rate=8000, format=FORMAT_16, loop=0
        .word 0, 12000, 0, -12000
        .endasset

play_hum:
        mov  r0, #format(hum)
        stw  [SAMPLE0_FORMAT], r0
        movp p0, #hum
        stp  [SAMPLE0_START], p0
        movp p0, #count(hum)
        stp  [SAMPLE0_LENGTH], p0
        movp p0, #loop(hum)
        stp  [SAMPLE0_LOOP], p0
        mov  r0, #rate(hum)
        stw  [SAMPLE0_RATE], r0
        mov  r0, #160
        stw  [SAMPLE0_LEFT], r0
        stw  [SAMPLE0_RIGHT], r0
        mov  r0, #1
        stw  [SAMPLE0_PLAY], r0
        ret
```

- `rate(name)`, `format(name)` and `loop(name)` are what the registers of those names need. `loop(name)` is `LOOP_NONE` for a sound that plays once.
- Without `format=`, data is 8-bit and mono, one `.byte` for each sample.

## Macros for copies

These start a [copy](SPEC.md#copier) whose numbers are all known when the game is built. The assembler makes the record and checks it. No register or flag changes.

| Macro | Copies |
|---|---|
| `copy_asset name, to, first=0, count=all` | Elements of an asset |
| `copy_bytes from, to, count, mode=0` | Bytes from one address to another |
| `copy_rows from, to, width, rows, from_stride, to_stride, mode=0` | A rectangle. `width` and the strides are in bytes |
| `copy_map name, to, x=0, y=0, width=all, height=all, col=0, row=0, across=64` | Part of a `tilemap` from column `x` and row `y`, into a layer's map at `to`, which is `across` tiles wide |
| `fill_bytes value, to, count` | One byte, `count` times |
| `fill_words value, to, count` | One word, such as a color, `count` times |

`mode` is 0, `COPY_SKIP_0` or `COPY_SKIP_CLEAR`. For a copy whose numbers change while the game runs, keep the record in work RAM:

```asm
        .var copy, COPY_RECORD_SIZE

; In: p0 = the first of 16 rows of 16 pixels in ROM, p1 = where they go in a screen of indexed pixels.
draw_block:
        stp  [copy + COPY_FROM], p0
        stp  [copy + COPY_TO], p1
        mov  r0, #COPY_SKIP_0
        stw  [copy + COPY_MODE], r0
        mov  r0, #16
        stw  [copy + COPY_ROWS], r0
        stw  [copy + COPY_FROM_STRIDE], r0
        movp p1, #16
        stp  [copy + COPY_COUNT], p1
        mov  r0, #SCREEN_WIDTH
        stw  [copy + COPY_TO_STRIDE], r0
        movp p0, #copy
        stp  [COPY], p0
        ret
```

## Built-in names

| Names | Values |
|---|---|
| `LINE` `LINE_TARGET` `FRAME` `INT_ENABLE` `RANDOM` `SEED` `LOG` `BACKDROP` | Addresses of the [registers](SPEC.md#timing-and-other-registers). Use `ldw` and `stw` |
| `COPY` | The register that starts a [copy](SPEC.md#copier). Use `stp` |
| `SPRITES_LOST` | How many [sprites](SPEC.md#sprites) did not fit in the last picture. Use `ldw` |
| `COPY_MODE` `COPY_ROWS` `COPY_FROM` `COPY_TO` `COPY_COUNT` `COPY_FROM_STRIDE` `COPY_TO_STRIDE` `COPY_RECORD_SIZE` | Offsets in a copy's record, and its size, 20 |
| `COPY_SKIP_0` `COPY_SKIP_CLEAR` `COPY_FILL` | Values of `COPY_MODE` |
| `LAYER0` to `LAYER3` | Addresses of the registers of each [layer](SPEC.md#layers) |
| `LAYER0_MODE` and the like | The address of one register: `LAYER` and a number, then the name in the SPEC |
| `LAYER_MODE` and the like | The offset of a register in its layer, for code that works on any layer |
| `LAYER_SIZE` | 64, from one layer's registers to the next |
| `MODE_TILES` `MODE_INDEXED` `MODE_DIRECT` `MODE_WRAP` `MODE_TRANSFORM` `MODE_LINES` `BLEND_MIX` `BLEND_ADD` `BLEND_SUBTRACT` | The parts of `LAYER_MODE` |
| `SPRITES` `SPRITE_COUNT` `SPRITE_SIZE` | Where the [sprite table](SPEC.md#sprites) starts, its 512 sprites, and the 32 bytes from one to the next |
| `SPRITE0` to `SPRITE511` | Addresses of the sprites |
| `SPRITE0_X` and the like | The address of one field: `SPRITE` and a number, then the name in the SPEC |
| `SPRITE_X` and the like | The offset of a field in a sprite's record, for code that works on any sprite |
| `SPRITE_FLIP_X` `SPRITE_FLIP_Y` `SPRITE_LAYER0` `SPRITE_LAYER1` `SPRITE_LAYER2` `SPRITE_LAYER3` `SPRITE_CUT` | The parts of `SPRITE_MODE` that layers do not have |
| `LINK_ADDRESS` `LINK_TO` `LINK_SEND` `LINK_RECEIVE` | Registers of the [link port](SPEC.md#link-port), to send and receive messages. `LINK_ADDRESS` takes `stp`, and the others `stw` |
| `LINK_NUMBER` `LINK_PRESENT` `LINK_WAITING` `LINK_FROM` | Which console this is, which are there, and what has arrived |
| `TO_ALL` | $FFFF, the value of `LINK_TO` for all other consoles |
| `PORT1` to `PORT4` | Addresses of the registers of each [controller port](SPEC.md#controllers) |
| `PORT1_HELD` and the like | The address of one register: `PORT` and a number, then the name in the SPEC |
| `PORT_HELD` and the like | The offset of a register in its port |
| `PORT_SIZE` | 32, from one port's registers to the next |
| `TYPE_NONE` `TYPE_PAD` | 0 and 1, the values of `PORT_TYPE` |
| `PAD_UP` `PAD_DOWN` `PAD_LEFT` `PAD_RIGHT` `PAD_A` `PAD_B` `PAD_X` `PAD_Y` `PAD_L` `PAD_R` `PAD_START` `PAD_SELECT` `PAD_L2` `PAD_R2` | The buttons in `PORT_HELD`, `PORT_PRESSED` and `PORT_RELEASED` |
| `SYNTH0` to `SYNTH11` | Addresses of the registers of each [synth channel](SPEC.md#synth-channels) |
| `SYNTH0_GATE` and the like | The address of one register: `SYNTH` and a number, then the name in the SPEC |
| `SYNTH_GATE` and the like | The offset of a register in its channel |
| `SAMPLE0` to `SAMPLE7` | Addresses of the registers of each [sample channel](SPEC.md#sample-channels) |
| `SAMPLE0_PLAY` and the like | The address of one register |
| `SAMPLE_PLAY` and the like | The offset of a register in its channel |
| `SYNTH_COUNT` `SAMPLE_COUNT` `SYNTH_SIZE` `SAMPLE_SIZE` | 12 and 8 channels, and the 32 bytes from one channel's registers to the next |
| `INSTRUMENT_CONNECTION` `INSTRUMENT_FEEDBACK` `INSTRUMENT_WAVE` `INSTRUMENT_OPERATORS` `INSTRUMENT_SIZE` | Offsets in an [instrument](SPEC.md#instruments), and its size, 88 |
| `OPERATOR_WAVE` `OPERATOR_PULSE` `OPERATOR_MULTIPLE` `OPERATOR_DETUNE` `OPERATOR_LEVEL` `OPERATOR_ATTACK` `OPERATOR_DECAY` `OPERATOR_SUSTAIN` `OPERATOR_FADE` `OPERATOR_RELEASE` `OPERATOR_SIZE` | Offsets in one of its operators, and its size, 20 |
| `WAVE_PULSE` `WAVE_TRIANGLE` `WAVE_SAW` `WAVE_SINE` `WAVE_NOISE` `WAVE_CUSTOM` | 0 to 5, the values of `OPERATOR_WAVE` |
| `FORMAT_16` `FORMAT_STEREO` | 1 and 2, the parts of `SAMPLE_FORMAT` |
| `LOOP_NONE` | $FFFFFFFF, the `SAMPLE_LOOP` of a sound that plays once |
| `MASTER_LEFT` `MASTER_RIGHT` `ECHO_DELAY` `ECHO_FEEDBACK` `ECHO_DAMP` `ECHO_LEFT` `ECHO_RIGHT` | Addresses of the registers of the [echo and mixer](SPEC.md#echo-and-mixer) |
| `FLIP_X` `FLIP_Y` `TILE_OFFSET` `TILE_PALETTE` | The parts of a tile entry. Multiply the last two by an offset or a palette |
| `LINE_U` `LINE_V` `LINE_DU` `LINE_DV` `LINE_RECORD_SIZE` | Offsets in a record of a [line table](SPEC.md#line-tables), and its size, 16 |
| `SCENE` | The register that starts the [3D unit](SPEC.md#3d-unit) on a list. Use `stp` |
| `SCENE_BUSY` `SCENE_TIME` | Whether it works, and how many lines its last list takes. Use `ldw` |
| `SCENE_END` `SCENE_PICTURE` `SCENE_CAMERA` `SCENE_LIGHTS` `SCENE_FOG` `SCENE_MATERIALS` `SCENE_MESH` | 0 to 6, the values of `COMMAND_CODE` in a [list](SPEC.md#lists) |
| `COMMAND_CODE` `COMMAND_COUNT` `COMMAND_RECORD` `COMMAND_PLACES` `COMMAND_SIZE` | Offsets in [a command](SPEC.md#lists), and its size, 12 |
| `PICTURE_IMAGE` `PICTURE_WIDTH` `PICTURE_HEIGHT` `PICTURE_STRIDE` `PICTURE_MODE` `PICTURE_COLOR` `PICTURE_SIZE` | Offsets in [a picture](SPEC.md#pictures), and its size, 16 |
| `PICTURE_DITHER` `PICTURE_KEEP` | The parts of `PICTURE_MODE` |
| `CAMERA_X` `CAMERA_Y` `CAMERA_Z` `CAMERA_ANGLE_X` `CAMERA_ANGLE_Y` `CAMERA_ANGLE_Z` `CAMERA_ZOOM` `CAMERA_NEAR` `CAMERA_CENTER_X` `CAMERA_CENTER_Y` `CAMERA_SIZE` | Offsets in [a camera](SPEC.md#cameras), and its size, 32 |
| `LIGHT_KIND` `LIGHT_COLOR` `LIGHT_X` `LIGHT_Y` `LIGHT_Z` `LIGHT_REACH` `LIGHT_SIZE` | Offsets in [a light](SPEC.md#lights), and its size, 20 |
| `LIGHT_BASE` `LIGHT_SUN` `LIGHT_LAMP` | 0 to 2, the values of `LIGHT_KIND` |
| `FOG_START` `FOG_FULL` `FOG_COLOR` `FOG_SIZE` | Offsets in [fog](SPEC.md#fog), and its size, 12 |
| `MATERIAL_MODE` `MATERIAL_PALETTE` `MATERIAL_IMAGE` `MATERIAL_WIDTH` `MATERIAL_HEIGHT` `MATERIAL_LEVELS` `MATERIAL_ALPHA` `MATERIAL_COLOR` `MATERIAL_GLOW` `MATERIAL_SIZE` | Offsets in [a material](SPEC.md#materials), and its size, 20 |
| `MATERIAL_SMOOTH` `MATERIAL_CLAMP` `MATERIAL_FLAT` `MATERIAL_SHINY` `MATERIAL_BOTH_SIDES` | The parts of `MATERIAL_MODE` that layers do not have |
| `PLACE_PARENT` `PLACE_ANGLE_X` `PLACE_ANGLE_Y` `PLACE_ANGLE_Z` `PLACE_X` `PLACE_Y` `PLACE_Z` `PLACE_SCALE_X` `PLACE_SCALE_Y` `PLACE_SCALE_Z` `PLACE_SIZE` | Offsets in [a place](SPEC.md#places), and its size, 32 |
| `MESH_CORNERS` `MESH_TRIANGLES` `MESH_PARTS` `MESH_SCALE` `MESH_RADIUS` `MESH_SIZE` | Offsets in [the header of a mesh](SPEC.md#meshes), and its size, 16 |
| `CORNER_X` `CORNER_Y` `CORNER_Z` `CORNER_NORMAL` `CORNER_PART` `CORNER_U` `CORNER_V` `CORNER_COLOR` `CORNER_SIZE` | Offsets in [a corner](SPEC.md#meshes), and its size, 16 |
| `TRIANGLE_SIZE` | 8, from one triangle to the next |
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

`slime run game.slime` picks the console from the cartridge. It prints the debug log and the final registers, `--png` saves the last picture and `--wav` saves the sound.

`--input` plays with a script of buttons, as on Game Slime. For a game with `.sticks` it also knows `+l2`, `+r2` and the sticks: `60 port1 left=256,0 +a` pushes the left stick to the right from frame 60, and `left=0,0` lets go.

`--and` links up to 4 consoles, for games that use the [link port](SPEC.md#link-port). Each has its own cartridge, input and outputs, and the first one's `--frames` counts for all. A message takes 2 frames:

```sh
slime run game.slime --frames 600 --input first.txt --and game.slime --input second.txt --png second.png
```

The map file is the same as Game Slime's, with bank 0 on every line.

## What is missing

- Quest files arrive with the first game that needs them. Until then including a `.yaml` file is an error.
