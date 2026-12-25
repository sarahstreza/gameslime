# Slime Station 1 assembler reference

Status: **built**. A test assembles every `asm` example in `docs/station`, and checks the names on this page.

The language is [Game Slime 2's](../2/ASM.md), with the same [instructions](../2/ISA.md), macros and assets. This page has only what differs. The hardware is in [SPEC.md](SPEC.md).

## A complete program

It waits for keys and makes the backdrop green while the space bar is down.

```asm
        .console 3
        .title  "Space bar"
        .id     "space"
        .reset  start

GREEN = rgb(40, 200, 80)
BLACK = rgb(0, 0, 0)

start:  movp p0, #on_keys
        stp  [HANDLER_KEYS], p0
        mov  r0, #INT_KEYS
        stw  [INT_ENABLE], r0
        ei
@wait:  wait
        jmp  @wait

on_keys:
        ldw  r0, [KEY_COUNT]
        test r0, r0
        jeq  @done
        ldw  r0, [KEY_CODE]
        mov  r1, #1
        stw  [KEY_NEXT], r1
        mov  r1, #GREEN
        cmp  r0, #KEY_SPACE
        jeq  @paint
        cmp  r0, #KEY_SPACE + KEY_RELEASED
        jne  on_keys
        mov  r1, #BLACK
@paint: stw  [BACKDROP], r1
        jmp  on_keys
@done:  reti
```

`.console 3` must be the first line, as `.console 2` is for Game Slime 2. A source that both can include has none.

## Differences

| Topic | Game Slime 2 | Slime Station 1 |
|---|---|---|
| Addresses | Up to `$FFFFFF` | Up to `$FFFFFFF` |
| Code and data | From `$000080`, 8 MB of ROM | From `$1010080`, in work RAM |
| `.var` | From `$800000`, 512 KB | After the program, in what is left of 8 MB |
| `SAVE` | Save RAM | Does not exist. `SETTINGS` is in its place |
| `VIDEO`, `SCREEN_WIDTH`, `SCREEN_HEIGHT` | `$900000`, 320, 240 | `$8000000`, 640, 480 |

- **A program is loaded into work RAM**, from a cartridge or a disk, by the [BIOS](SPEC.md#bios). So it can change its own data, and `.var` is for what starts at 0 and takes no space in the file.
- **`.rom`** makes the machine's ROM instead, for a BIOS: code and data from `$E00080`, up to 128 KB, and `.var` from `$1000000`.
- **`.system "ooze"`** makes a program for [Ooze](OOZE.md#writing-a-program), or for another operating system with a name of up to 8 small letters. Such a system can load it anywhere in memory, so the file ends with [a list of the addresses in it](SPEC.md#programs). The assembler counts from `$1010000` all the same, and the `.map` file has those addresses. Whatever depends on the real place in another way is an error, such as `lo( )` of a label. `.vblank` and `.line` are errors too.
- **`.vblank` and `.line`** set what `HANDLER_VBLANK` and `HANDLER_LINE` hold at first. Other handlers are only in registers.
- **The assembler counts on the first model's 8 MB** for `.var`. A program that wants more memory than that asks `RAM_SIZE`.

## Built-in names

All of [Game Slime 2's](../2/ASM.md#built-in-names) but `SAVE`, and:

- The registers in the [SPEC](SPEC.md#registers)
- `INT_TIMER`, `INT_KEYS` and `INT_DEVICES`, for `INT_ENABLE`
- `LINES_PER_SECOND`, which is 38,400, to work out a `TIMER`: 10 ms is `LINES_PER_SECOND / 100`
- The fields of a [stack's record](SPEC.md#stacks), and its size, `STACK_RECORD_SIZE`
- `DEVICE1` to `DEVICE4`, the addresses of the registers of each [port](SPEC.md#ports). `DEVICE1_TYPE` and the like are the address of one register, and `DEVICE_TYPE` and the like its offset in the port. `DEVICE_SIZE` is 64, from one port's registers to the next
- `TYPE_DISK`, `TYPE_CARTRIDGE` and `TYPE_NETWORK`, for `DEVICE_TYPE`, and `READ_BLOCKS`, `WRITE_BLOCKS`, `SEND_MESSAGE` and `RECEIVE_MESSAGE`, for `DEVICE_COMMAND`
- `NETWORK_TO`, `NETWORK_NUMBER`, `NETWORK_PRESENT`, `NETWORK_WAITING` and `NETWORK_FROM`, the offsets of registers that only a [network adapter](SPEC.md#network-adapter) has, and `TO_ALL`, for the first of them
- `HAND_OVER_ENLARGED`, for [`HAND_OVER`](SPEC.md#older-cartridges)
- `BLOCK_SIZE`, which is 512, and `SETTINGS` and `SETTINGS_SIZE`, for the [settings](SPEC.md#settings-and-clock)
- Parts of `KEY_CODE`: `KEY_NUMBER` has the bits of the key's number, and `KEY_REPEATED` and `KEY_RELEASED` say what happened
- `MODIFIER_SHIFT`, `MODIFIER_CONTROL`, `MODIFIER_ALT` and `MODIFIER_COMMAND`, for `KEY_MODIFIERS`

### Keys

Keys have the numbers of USB keyboards. A key's name is what is at its place on an American keyboard, whatever is printed on it.

| Numbers | Names |
|---|---|
| 4–29 | `KEY_A` to `KEY_Z` |
| 30–39 | `KEY_1` to `KEY_9`, then `KEY_0` |
| 40–49 | `KEY_ENTER` `KEY_ESCAPE` `KEY_BACKSPACE` `KEY_TAB` `KEY_SPACE` `KEY_MINUS` `KEY_EQUALS` `KEY_LEFT_BRACKET` `KEY_RIGHT_BRACKET` `KEY_BACKSLASH` |
| 51–57 | `KEY_SEMICOLON` `KEY_QUOTE` `KEY_GRAVE` `KEY_COMMA` `KEY_PERIOD` `KEY_SLASH` `KEY_CAPS_LOCK` |
| 58–69 | `KEY_F1` to `KEY_F12` |
| 70–78 | `KEY_PRINT` `KEY_SCROLL_LOCK` `KEY_PAUSE` `KEY_INSERT` `KEY_HOME` `KEY_PAGE_UP` `KEY_DELETE` `KEY_END` `KEY_PAGE_DOWN` |
| 79–82 | `KEY_RIGHT` `KEY_LEFT` `KEY_DOWN` `KEY_UP` |
| 83–88 | `KEY_NUM_LOCK` `KEY_PAD_DIVIDE` `KEY_PAD_MULTIPLY` `KEY_PAD_MINUS` `KEY_PAD_PLUS` `KEY_PAD_ENTER` |
| 89–99 | `KEY_PAD_1` to `KEY_PAD_9`, then `KEY_PAD_0` `KEY_PAD_PERIOD` |
| 100–101 | `KEY_EXTRA`, between the left Shift and Z on many keyboards, and `KEY_MENU` |
| 224–227 | `KEY_LEFT_CONTROL` `KEY_LEFT_SHIFT` `KEY_LEFT_ALT` `KEY_LEFT_COMMAND` |
| 228–231 | `KEY_RIGHT_CONTROL` `KEY_RIGHT_SHIFT` `KEY_RIGHT_ALT` `KEY_RIGHT_COMMAND` |

## Running it

```sh
slime asm station/hello.asm                                # writes hello.slime and hello.map
slime run station/hello.slime --frames 300 --png hello.png --input keys.txt
```

A program is in port 2, as a cartridge, and the [BIOS](SPEC.md#bios) starts it after 3 to 4 seconds, about 220 frames. A `.rom` runs from the first frame, in the BIOS's place. To start from a disk instead, make one and leave out the cartridge:

```sh
slime disk new my.disk "My disk"
slime disk put my.disk my-system.slime system/start
slime run --disk my.disk --time "1995-12-25 09:30" --frames 300 --png system.png
```

`scripts/build-disk.sh my.disk ooze.slime` makes the disk of a new computer, with [Ooze](OOZE.md), and the cartridge that installs it.

`--disk` also works with a cartridge. What programs write is in the file afterwards. `--time` is what the clock shows at first. Without it, that is the start of 1995, so that results are always the same.

`--station` plays a cartridge of an [older console](SPEC.md#older-cartridges) on this computer. So do `--disk` and `--time`. Its save RAM is what `--save-in` and `--save-out` mean then:

```sh
slime run 2/wing.slime --station --frames 600 --png wing.png
```

`--and` runs up to 4 computers together that are on one [network](SPEC.md#network-adapter), with a disk, cartridge, input and outputs of its own for each. The first one's `--frames` counts for all. A message takes 2 frames from one to another:

```sh
slime run --disk host.disk --frames 900 --input host.txt --and --disk guest.disk --input guest.txt --png guest.png
```

A [script](../ASM.md#running-it) for `--input` can also use the keyboard:

```
300 type "hello\n"         ; frame 300 presses and releases H, frame 301 E, and so on. \n is Enter
340 keys +enter
342 keys -enter
```

`type` finds the keys on an American keyboard. `keys` presses and releases keys by the names above, in lowercase and without `KEY_`.
