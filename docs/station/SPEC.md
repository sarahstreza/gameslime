# Slime Station 1 hardware spec

Status: **reviewed**. The [plan](#plan) has the order, and says what is built. Parts without exact tables get them in the step that builds them.

Slime Station 1 is a personal computer from 1995, made from the parts of [Game Slime 2](../2/SPEC.md). It has the same CPU at twice the speed, a 640×480 screen, a keyboard, a mouse, a hard drive and four ports for anything else. It starts from a disk or a cartridge, and it also plays every Game Slime and Game Slime 2 cartridge.

It is for desktop computers and tablets. Phones are not a goal.

**The rules carry over:**

- One way to do each thing, uniform records, no hidden state.
- The same disks, cartridges and inputs give the same pictures and sound everywhere. The date and time are an input too.
- Anything the spec does not define is an error with a report. On this machine the report can go to the operating system, so that one bad program does not stop the computer.

**Parts can be replaced.** A faster CPU, a faster 3D unit, more memory and larger or faster disks may come later. So the numbers on this page are those of the first model, and no program may depend on them: it asks the [machine](#registers) what it has, and measures time in lines and frames and never in instructions.

## At a glance

| | Game Slime 2 | Slime Station 1 |
|---|---|---|
| CPU | 16-bit with floating point, 24.576 MHz | The same, 49.152 MHz |
| Work RAM | 512 KB | 8 MB |
| Video RAM | 2 MB | 4 MB |
| Screen | 320×240, 32,768 colors | 640×480, 32,768 colors |
| Layers and sprites | 4 and 512 | The same |
| 3D | 2,000 triangles a frame, over 3.7 screens | 2,000 triangles a frame, over 4.4 screens of four times the pixels |
| Sound | 12 synth and 8 sample channels, echo | The same |
| Input | 4 pads | 4 pads, a keyboard and a mouse |
| Expansion | A cartridge and a link port | 4 [ports](#ports) for any device |
| Storage | 32 KB on the cartridge | A 40 MB hard drive |
| Starts from | The cartridge | Any port, chosen in the [BIOS](#bios) |

## What was measured

A throwaway prototype: Game Slime 2's own code, changed to this screen and clock and compiled to WASM. It ran in Chromium on a server with 4 virtual cores of a 2.1 GHz Xeon, which is slower than most desktop computers. A frame lasts 16.7 ms. The timings varied by up to about 2× between runs.

| Work in one frame, at 640×480 | One thread | 2 workers | 4 workers |
|---|---|---|---|
| CPU at 49.152 MHz, never asleep | 4.7 ms | | |
| CPU at 98.304 MHz, never asleep | 9.5 ms | | |
| 2D: 4 turned, blended full-screen layers and 512 sprites | 10.5 ms | | |
| 3D: 2,000 triangles covering 1 screen, smoothed | 10.8 ms | | |
| 3D: 2,000 triangles covering 3.3 screens, smoothed | 26.7 ms | 15.7 ms | 9.5 ms |
| 3D: 2,000 triangles covering 5 screens, smoothed | 38.0 ms | | 12.8 ms |
| Game Slime 2's chrome slime, with 3D also drawn at double size | 16.1 ms | | 6.2 ms |
| Slime Wing, the same way | 10.1 ms | | 7.7 ms |

| Storage in the browser | |
|---|---|
| Write or read a whole 40 MB disk | 0.06–0.17 s |
| Write one changed block of 64 KB for good | 0.8 ms |
| Space that the browser allows | 10 GB |

What is finished, in the computer at 640×480 on the page itself, on the same server, with somebody pressing buttons. The time is from the start of a frame's work to its end. Half of the frames take less than the first number, and 95 of 100 less than the second:

| All the work of a frame | One thread | With 3 workers |
|---|---|---|
| Islands | 4.1 and 5.0 ms | 4.1 and 7.5 ms |
| Miri the Slime Girl | 4.4 and 6.6 ms | 4.4 and 8.0 ms |
| Slime Squadron | 4.9 and 8.5 ms | 5.0 and 8.6 ms |
| Slime Airlines | 14.3 and 30.9 ms | 9.7 and 15.7 ms |
| Slime FC | 11.0 and 16.2 ms | 7.0 and 9.4 ms |
| Slime Wing | 16.7 and 25.1 ms | 7.9 and 9.5 ms |
| Chrome | 17.6 and 27.3 ms | 13.8 and 15.7 ms |
| Jelly, a demo of 2,000 triangles for the computer itself | 7.1 and 11.0 ms | 6.0 and 10.1 ms |

These frames ran one right after the other. At 60 a second it gets better still: most lists start in vertical blank, near the end of a frame, so the workers draw in the pause before the next one, and the computer rarely has to wait.

What follows from it:

- **The browser is enough.** Neither WASM nor web storage is the limit, so there is no need for a separate application or for QEMU.
- **3D needs more than one thread.** On one, it takes more than a whole frame. The picture divides into strips that do not depend on each other, so the result is the same however many workers draw it.
- **3D can overlap with everything else.** A list is read when it starts and its picture appears at a later vertical blank, so workers draw while the CPU goes on.
- **2D and the CPU stay on one thread.** At their worst they take about 15 ms together on this server. That is the tightest part of the machine, and the reason for 49 MHz and not 98.
- **Web storage has rules, not limits.** Browsers can delete a page's data when space is short, and Safari does so after 7 days of use without a visit to the page. The page asks to keep it, and a disk can be saved as a file and loaded again.

Not measured: a real tablet, Safari and Firefox. The two games among the prototype's numbers were timed without the cost of showing the larger picture.

## How workers draw

The main thread runs the computer, and workers draw what its 3D unit has to. Threads in a browser can only share memory if the server sends headers that GitHub Pages does not, so each worker has a copy of what it needs.

1. **A list is read when it starts**, on the main thread. That finds every triangle's place on the screen and light, and how long the unit takes. So the time does not depend on who draws.
2. **Each worker gets the same message**: the triangles, and the 4 KB pieces of textures and the palettes that have changed since the last one.
3. **A worker draws every third band of 16 rows**, if there are three, and sends those back. If a later picture of the list uses one as a texture, each worker draws all of that one.
4. **The computer goes on meanwhile**, and waits only at the vertical blank when the picture has to appear.

The page starts one worker less than the device can run threads, but at least 2 and at most 4. A device with one thread has none, and neither has a browser that cannot start them. Programs cannot notice, and tests compare every pixel. `slime run` and the libretro core draw on one thread.

### Why not QEMU or a separate application

- **QEMU** speeds up CPUs that take many host instructions to imitate. Here the CPU is the cheap part, and the 3D and 2D units would have to be written for QEMU from nothing. It also does not normally run the same way twice, as these machines must.
- **A desktop application** can come later from the same core, as the libretro core did. The core will not depend on the browser, so nothing about this choice is final.

## CPU

[Game Slime 2's CPU](../2/ISA.md), with the same opcodes and costs, at 49.152 MHz. The [assembler](ASM.md) is the same too. What an operating system needs on top of that is in [registers](#registers), and not in new instructions.

- **Addresses have 28 bits**, not 24, so that there is room for more memory. A pair always had room for them. The top 4 bits must be 0.
- **Interrupts** come from vertical blank, a chosen line, the [timer](#timer), the [keyboard](#keyboard) and the [ports](#ports). Of several, the one with the lowest bit in `INT_ENABLE` goes first. Their handlers are in registers, which start with what the ROM's header says.

### Timing

60 frames per second, 640 lines of 1,280 cycles: 819,200 cycles a frame. Lines 0–479 are visible and 160 are blank, a quarter of the frame, as on the console. A faster CPU has more cycles in a line, and everything else stays as it is.

### Timer

`TIMER` is a number of lines, each 1/38,400 of a second. The timer interrupt comes every time that many have started since it was written. 384 lines are 10 ms. With 0, as at reset, the timer is off.

It is for running several programs by turns: the handler puts one program aside and goes on with another, whatever the first was doing.

### Stacks

Each program has its own stack. Writing the address of a record to `STACK` with `stp` changes to another one. The record is in ROM or work RAM:

| Offset | Size | Name | Meaning |
|---|---|---|---|
| +0 | 4 | `STACK_NOW` | The new `SP` |
| +4 | 4 | `STACK_LOW` | The lowest address the stack may use |
| +8 | 4 | `STACK_HIGH` | Where `SP` is when it is empty |

All three are even, in this order from low to high: `STACK_LOW`, `STACK_NOW`, `STACK_HIGH`. The bytes between the outer two are all in work RAM. `STACK_POINTER` gives `SP`.

At reset the stack goes from the end of the ROM's variables to the end of work RAM, and is empty.

### Faults

When a program does something that would stop a console, it is a **fault**. If `HANDLER_FAULT` is 0, as at reset, the machine stops with a report as a console does. Otherwise:

1. The instruction has changed nothing. If a line could not be drawn, the program had finished its instruction, and the line stays as it was.
2. `FAULT_PC` and `FAULT_SP` hold where the program was. The registers `r0` to `r15` are untouched.
3. The CPU changes to the stack whose record is at `FAULT_STACK`, holds off interrupts and goes to the handler.
4. The handler reads the report from `FAULT_TEXT`, one character at a time, ending in 0.
5. It writes 1 to `FAULT_DONE` when it is ready for another fault.

A second fault before that stops the machine with its own report. So does the first, if the record of the handler's stack is no longer good. Until `FAULT_DONE`, lines that cannot be drawn stay as they were and are no fault.

**There is no memory protection**, as on the Macintosh and the Amiga of the time. A program can overwrite another one.

## Memory

| Range | Size | Contents |
|---|---|---|
| `$0C00000–$0C000FF` | 256 bytes | [Settings](#settings-and-clock) |
| `$0D00000–$0D05FFF` | 24 KB | Sprite table and palettes |
| `$0E00000–$0E1FFFF` | 128 KB | ROM |
| `$0FF0000–$0FFFFFF` | 64 KB | Registers |
| `$1000000–$7FFFFFF` | 8 MB of up to 112 MB | Work RAM |
| `$8000000–$FFFFFFF` | 4 MB of up to 128 MB | Video RAM |

- **More memory follows the first**, without a gap.
- **The tables and registers are where the console has them.** A program that uses names, such as `VIDEO`, can be built for either machine.
- Everything else is unmapped, so using an address of 0 by mistake is caught. There is no save RAM. Programs keep things on a disk, and the settings are for the computer itself.

At reset all RAM and registers are 0, except for `PC`, `SP`, the handlers, the settings, the clock, what the ports say about their devices, and both master volumes, which are 256.

### Registers

Up to `$FF07FF` they are the [console's](../2/SPEC.md#timing-and-other-registers), except that `LINE` goes to 639 and `INT_ENABLE` has more bits: `INT_VBLANK` 1, `INT_LINE` 2, `INT_TIMER` 4, `INT_KEYS` 8 and `INT_DEVICES` 16. Those of 4 bytes can only be written whole, with `stp`. A handler is the address of code, or 0 for none.

| Address | Access | Name | Contents |
|---|---|---|---|
| `$FF0800` | Read | `RAM_SIZE` | Bytes of work RAM, 4 bytes |
| `$FF0804` | Read | `VIDEO_SIZE` | Bytes of video RAM, 4 bytes |
| `$FF0808` | Read | `CPU_SPEED` | Cycles per second, 4 bytes |
| `$FF080C` | Read | `SCENE_SPEED` | Pixels that the 3D unit draws in one of its cycles |
| `$FF080E` | Both | `TIMER` | Lines between [timer](#timer) interrupts, or 0 |
| `$FF0810` | Both | `HANDLER_VBLANK` | Address of the handler for vertical blank, 4 bytes |
| `$FF0814` | Both | `HANDLER_LINE` | The same for the chosen line |
| `$FF0818` | Both | `HANDLER_TIMER` | The same for the timer |
| `$FF081C` | Both | `HANDLER_KEYS` | The same for the keyboard |
| `$FF0820` | Both | `HANDLER_DEVICES` | The same for the devices in the [ports](#ports) |
| `$FF0830` | Both | `HANDLER_FAULT` | The same for [faults](#faults) |
| `$FF0834` | Both | `FAULT_STACK` | Address of the record of the stack for faults, 4 bytes |
| `$FF0838` | Read | `FAULT_PC` | Address of the instruction that failed, 4 bytes |
| `$FF083C` | Read | `FAULT_SP` | The program's `SP`, 4 bytes |
| `$FF0840` | Read | `FAULT_TEXT` | The next character of the report, or 0 after the last |
| `$FF0842` | Write | `FAULT_DONE` | 1 to allow another fault |
| `$FF0844` | Write | `STACK` | Address of the record of a [stack](#stacks) to change to, 4 bytes |
| `$FF0848` | Read | `STACK_POINTER` | `SP`, 4 bytes |
| `$FF084C` | Read | `CLOCK` | The date and time, in seconds since 1995 began, 4 bytes. [Settings](#settings-and-clock) set it |
| `$FF0850` | Read | `KEY_COUNT` | How many [key events](#keyboard) wait |
| `$FF0852` | Read | `KEY_CODE` | The key of the oldest |
| `$FF0854` | Read | `KEY_CHAR` | Its character |
| `$FF0856` | Read | `KEY_MODIFIERS` | What was held with it |
| `$FF0858` | Write | `KEY_NEXT` | 1 to remove the oldest |
| `$FF0860` | Read | `KEYS_DOWN` | One bit for each key that is down, 32 bytes |
| `$FF0880` | Write | `HAND_OVER` | A port from 1 to 4, to become the older console that [its cartridge](#older-cartridges) is for. With `HAND_OVER_ENLARGED`, `$100`, added, the picture is only enlarged |
| `$FF0900` | Both | `DEVICE1` | The [device](#ports) in port 1. The others follow at `$FF0940`, `$FF0980` and `$FF09C0` |

## Keyboard

Every press and release is an event. Up to 64 of them wait in line, and later ones are lost, except that `KEYS_DOWN` still counts them. `KEY_CODE` and the others describe the oldest, and are 0 if there is none. Reading changes nothing, and `KEY_NEXT` goes on to the next.

- **Events arrive at the start of vertical blank**, with the pads. If there are any, so does the keyboard interrupt.
- **`KEY_CODE`** has the key's number in bits 0–7, as USB keyboards count them. It says where the key is and not what is printed on it. Bit 15, `KEY_RELEASED`, is a release, and bit 14, `KEY_REPEATED`, is a key that is still held.
- **`KEY_CHAR`** is the character that the press types in the user's own layout, as a Unicode number up to `$FFFF`, or 0 if it types none. Releases have 0. So programs need no keyboard layouts. Enter always types 10, Tab 9, Backspace 8, Escape 27 and Delete 127. Control and Command do not change the character of a key.
- **A character without a key** has a `KEY_CODE` of 0. Those come from the keyboards that tablets show on the screen. They lack some keys, so the page has buttons for Escape, Tab, Delete and the arrows there.
- **`KEY_MODIFIERS`** is a sum of `MODIFIER_SHIFT` 1, `MODIFIER_CONTROL` 2, `MODIFIER_ALT` 4 and `MODIFIER_COMMAND` 8.
- **`KEYS_DOWN`** is for games. The key with number n is bit n mod 16 of word n ÷ 16.

The names of the keys, such as `KEY_ENTER`, are in the [assembler's list](ASM.md#keys).

## Graphics

- **Layers and sprites** are the console's, on a larger screen. A sprite limit of 16,384 pixels to a line keeps the same share of it.
- **Text** needs no mode of its own. A layer of 8×8 tiles, two to a letter, gives 80×30 letters of 8×16 pixels, each with its own colors.
- **The 3D unit** is the console's, and draws 2 pixels in a cycle instead of 1. It has its own clock, 1,280 cycles to a line, so that the speed of the CPU does not matter to it. With 1,000 corners and 2,000 triangles, a frame has room for 4.4 screens of pixels.

## Ports

Four ports, all the same. Any device works in any of them, and any can be empty. As delivered, port 1 has a 40 MB hard drive, port 2 a cartridge reader and port 3 a network adapter. Port 4 is empty.

A device moves blocks of 512 bytes, `BLOCK_SIZE`, to or from memory while the CPU goes on. A network adapter moves [messages](#network-adapter) instead. `DEVICE1` to `DEVICE4` are the addresses of the ports' registers, `DEVICE_SIZE` or 64 bytes apart:

| Offset | Access | Name | Contents |
|---|---|---|---|
| +0 | Read | `DEVICE_TYPE` | What is in the port, from the next table |
| +2 | Read | `DEVICE_BUSY` | 1 while a command is carried out |
| +4 | Read | `DEVICE_BLOCKS` | How many blocks it has, 4 bytes |
| +8 | Read | `DEVICE_DELAY` | Lines before the first byte of each command |
| +10 | Read | `DEVICE_RATE` | Bytes moved on each line after that |
| +12 | Both | `DEVICE_BLOCK` | The command's first block, from 0, 4 bytes |
| +16 | Both | `DEVICE_ADDRESS` | Where in memory it reads to or writes from, 4 bytes |
| +20 | Both | `DEVICE_COUNT` | How many blocks |
| +22 | Write | `DEVICE_COMMAND` | `READ_BLOCKS` 1 or `WRITE_BLOCKS` 2, which starts it. A network adapter has [others](#network-adapter) |
| +32 | Read | `DEVICE_NAME` | Its name, 32 bytes that end in 0 |

The 8 bytes from +24 belong to [network adapters](#network-adapter), and are 0 for other devices. With nothing in the port, all that can only be read is 0.

| Type | | Commands |
|---|---|---|
| 0 | `TYPE_NONE` | None |
| 1 | `TYPE_DISK` | Read and write |
| 2 | `TYPE_CARTRIDGE` | Read. The cartridge's bytes are blocks from 0, with 0 after the last |
| 3 | `TYPE_NETWORK` | [Send and receive](#network-adapter) |

- **A command takes time.** After `DEVICE_DELAY` lines have started, each further one makes `DEVICE_RATE` bytes due. A block moves whole, at the start of the line when its last byte is due.
- **When the last block has moved**, `DEVICE_BUSY` is 0 and the devices' interrupt comes. All four share it, so the handler looks at each port that it had given something to do.
- **Different devices work at the same time.** One device has one command at a time.
- **What moves is what is there at that moment.** Changing the memory before the command has finished changes what is written.
- **Errors stop the program**, and it has changed nothing: a command for an empty port or a busy one, writing to what can only be read, blocks past the last, a count of 0, and memory at an odd address or not all in work RAM or in video RAM. So does writing `DEVICE_BLOCK`, `DEVICE_ADDRESS` or `DEVICE_COUNT` while it is busy.
- **What is in the ports** only changes while the computer is off.

| Device of the first model | Size | Delay | Rate |
|---|---|---|---|
| Hard drive | 40 MB, 81,920 blocks | 384 lines, 10 ms | 105 bytes a line, 4 MB per second |
| Cartridge reader | What the cartridge has | 1 line | 512 bytes a line, 20 MB per second |
| Network adapter | 0 | 1 line | 32 bytes a line, 10 megabits per second |

Another device can have other numbers, so a program asks for them. The delay is always the same, so results are too.

### Network adapter

Up to 4 machines share a network. They send each other messages of 1 to 256 bytes, which arrive whole and in the order they were sent. None is lost as long as both machines are there.

| Offset | Access | Name | Contents |
|---|---|---|---|
| +12 | Both | `NETWORK_TO` | Whom the next message is for: 0–3, or `TO_ALL`, $FFFF, for all the others. 4 bytes. It is `DEVICE_BLOCK` under another name |
| +24 | Read | `NETWORK_NUMBER` | Which machine this is, 0–3 |
| +26 | Read | `NETWORK_PRESENT` | Which machines are there: bit 0 for machine 0 and so on, this one too. 0 without a network |
| +28 | Read | `NETWORK_WAITING` | How many bytes the first message has that has arrived, or 0 if none has |
| +30 | Read | `NETWORK_FROM` | Which machine sent it |

- **`SEND_MESSAGE`**, command 3, sends `DEVICE_COUNT` bytes from `DEVICE_ADDRESS`. If that machine is not there, the message goes nowhere.
- **`RECEIVE_MESSAGE`**, command 4, writes the first message to `DEVICE_ADDRESS`. The next one is then the first. `DEVICE_COUNT` does not matter.
- **Both take time** like those of other devices, and the interrupt comes at the end. The address can be odd.
- **Messages arrive once a frame**, at the input update. So does what has changed in `NETWORK_NUMBER` and `NETWORK_PRESENT`. The devices' interrupt comes if anything is new.
- **The adapter holds 64 messages.** The rest wait in the network until there is room. A machine that lets very many wait can lose its connection.
- **Switched off**, it forgets every message, but stays on its network.
- **What stops the program**: a count of 0 or over 256, another `NETWORK_TO`, receiving when nothing has arrived, memory where the message does not fit, a command for blocks, and either of these commands for another device.

Later: a cartridge's own save RAM, and a printer. **The keyboard, the mouse and the pads** have sockets of their own and take no port.

## Settings and clock

**`SETTINGS`** is 256 bytes of memory, `SETTINGS_SIZE`, that stay when the computer is off and belong to no disk. New ones are all 0. The machine itself uses only the first 4 bytes. The rest is for the [BIOS](#bios).

**`CLOCK`** is seconds since 1995 began, in the person's own time. It starts from the host's clock when the computer is switched on, and then counts cycles. The host can put it right, as the page does after it was asleep. The first 4 bytes of the settings are added to it, so that it can be set: they are how many seconds it is ahead of the host's, or behind if they are negative.

## Programs

A program is one file, the same on a cartridge and on a disk. Its header is that of a [Game Slime 2 cartridge](../2/SPEC.md#cartridge-and-tools), with 3 as the console. It is loaded, with its header, at `$1010000` in work RAM, and its variables come after it. A file whose start is in ROM is a ROM for the machine itself.

A program can also be for an operating system, which loads several and puts each where there is room. Its header has more:

| Offset | Size | Contents |
|---|---|---|
| `$44` | 4 | Where in the file its list of addresses starts. The program's variables take the same place, once the system has read the list |
| `$48` | 4 | How many addresses the list has |
| `$4C` | 8 | Name of the system that it needs, such as `ooze`, padded with zeros |

Each entry of the list is 4 bytes and says where in the file an address is, counted from the start of the file. Those of the header are in it too. Every address there is right for a program at `$1010000`, so a system that loads it somewhere else adds the difference to each. The BIOS does not start such a program.

## BIOS

The machine's ROM, written in its own assembly: [`games/station/bios`](../../games/station/bios/bios.asm). At power-on it counts the memory and lists what is in the ports. For 2 seconds it waits for the Delete key, which opens the setup, or for Enter, which goes on at once. Then it starts the first port that has something to start:

- **A cartridge reader** whose cartridge is a [program](#programs) for this computer, or a game for one of the [older consoles](#older-cartridges)
- **A disk** with the program [`system/start`](DISK.md#starting-the-computer)

For a port with anything else, it says why it cannot start that, and tries the next. If there is nothing to start, it offers the setup, or to look again.

**The setup** has these lines. Up and down choose one, left and right change it, and Escape leaves:

- The order in which ports are tried, with what is in each. As long as nobody changes it, cartridges come first and then disks, so a cartridge in the reader starts.
- The date and time
- How the games of the older consoles look: drawn for this screen, or as on their console and enlarged
- A port to start from now, without changing the order

What it changes is in the [settings](#settings-and-clock) at once:

| Offset | Size | Contents |
|---|---|---|
| 0 | 4 | How far the clock is ahead of the host's |
| 4 | 4 | The ports in the order to try them, 1 to 4, a byte for each. 0 stands for the order that comes by itself |
| 8 | 1 | How [older games](#older-cartridges) look: 0 for this screen, or 1 enlarged |
| 9 | 247 | 0; reserved |

**A program starts** with the machine as it is after a reset:

- `r0` is the port that it came from, 1 to 4. The other registers hold nothing in particular.
- Its header sets the handlers of vertical blank and lines, and its stack, which is what its variables leave of work RAM.
- Interrupts are off, and all of `INT_ENABLE`.
- Work RAM has the program at `$1010000` and is 0 everywhere else. Video RAM, palettes and sprites are 0, layers are off, and it is silent.
- `CLOCK`, the settings and the ports are as they were.

Nothing of the BIOS stays in memory, and there is no way to call it.

## Older cartridges

A Game Slime or Game Slime 2 cartridge in the reader starts like any other, with nothing to set. The computer hands over to a complete console of that kind until it is reset.

- **The game cannot tell.** The console inside is the real one, with its own speed, memory, timing and random numbers. Whatever a game reads back is what it would read there.
- **Game Slime 2's 3D is drawn anew at 640×480**, not enlarged: each 3D picture gets a second copy with twice the width and height, which only the screen uses. The copier takes these finer pixels along when it copies a picture from one place in video RAM to another. Where anything else writes over a picture, the game's own pixels show, each as 2×2.
- **Turned and scaled layers and sprites**, and floors in the distance, are worked out for each of the 640×480 pixels as well. So a sprite at double size that turns has finer edges here than on the console. Their art stays as hard pixels. A line table has a record for each line of the console, so the two rows of a line are a quarter of the way to the records before and after it. Where the table jumps, such as at a horizon, both are as the line is.
- **Everything else in Game Slime 2's games** shows each pixel as 2×2.
- **Game Slime's 128×128** is shown with every pixel as 3×3, in the middle of the screen.
- **Saves** belong to the cartridge, as before. On the page, a game has the same save here and on its own console.
- **The keyboard** does nothing in these games. The page uses it as a pad, as it does for their own consoles.

**A setting shows the games as they were**, with every pixel enlarged. The page also does that when a device takes too long to draw a game finer, and says so.

**The handover** is one write to `HAND_OVER`, which only the BIOS needs. The console takes over at the end of the frame. If its cartridge is damaged, nothing happens, and the BIOS says so 2 frames later. A port without a cartridge is an error.

## Software

Programs for this computer come on a disk or on a cartridge. A cartridge can hold a program to run, an installer that puts one on a disk, or both.

**The operating system is called [Ooze](OOZE.md).** It starts as text, with UNIX habits: a tree of files, a shell, `ls`, `cd`, `cp`, `mv`, `rm`, `mkdir`, `cat`, `more`, `ps`, `kill`, `date`, pipes, `>` and `<`, and `&` for the background. Several programs run at once, by turns that the timer gives them. A graphical system in the way of the Macintosh and the Amiga comes later, on the same kernel.

**Programs ask the kernel for things** by [`call`](OOZE.md#calls) to addresses at a fixed place.

**A program can run anywhere in memory.** Jumps hold whole addresses, so the assembler lists where the addresses in a program are, and Ooze adjusts them when it loads the program.

**Its [file system](DISK.md)** has folders, long names, sizes, dates and a mark for programs. There is one user and there are no permissions.

**Installing and upgrading:**

- **A cartridge can start the computer** and install Ooze on a disk. It asks before it formats one.
- **A disk with other things on it** keeps them. Everything of the system is in one folder of its own, so installing adds that folder and changes nothing else.
- **An upgrade replaces that folder**, and only once the new one is complete. If it is interrupted, the old system still starts.
- **Settings and the user's own programs are not in it**, so an upgrade leaves them alone.
- The BIOS finds the system through the file system, and not at a fixed place on the disk. So it does not matter where on the disk an upgrade puts it.

**Tools on the host:** `slime asm` also builds programs for this machine, and `slime disk` makes disks and moves files in and out of them.

## Network

The first use is a [bulletin board](OOZE.md#the-bulletin-board) in the way of teletext: pages of text and colored blocks, from another machine that is the host, with messages to read and leave. It works over the [network adapter](#network-adapter), between up to 4 machines. A board is there as long as its machine runs. One that is always there would need a server.

**On the page**, the computers in up to 4 windows of the same browser share a network. That needs no server, and nothing leaves the device. A computer in a hidden window or tab stands still, so it is not on the network until it is shown again. Put the windows beside each other. One that plays an older game is on that game's own network, if it uses the [link port](../2/SPEC.md#link-port). Each window has a disk, but only the first one's is kept.

**In `slime run`**, `--and` puts [another computer](ASM.md) on the network.

Not built: networks between browsers and devices.

## Decisions

Each was a question in the draft, reviewed on 2026-12-25.

| Question | Decision | Not chosen |
|---|---|---|
| How fast is the CPU? | 49.152 MHz at first, about 25 million instructions per second, like a 486. Faster ones may come | 98.304 MHz, like a fast 486 |
| How much memory? | 8 MB and 4 MB for video at first, like a $3,000 PC of 1995 | 4 MB and 2 MB |
| How much more can the 3D unit do? | The same features at four times the pixels, at first | Larger textures or more triangles |
| What happens when a program fails? | Ooze ends it and shows why. Nothing is protected from a program that overwrites others | The whole computer stops |
| Does the disk take time? | Yes, by the drive | It is instant |
| Can programs for this computer come on cartridges? | Yes, to run or to install | Only those of the older consoles |
| What is the network for at first? | A bulletin board or teletext | Only games |
| How large is Game Slime's 128×128 picture? | 3 times, 384×384, with a border | The height of 480, with uneven pixels |
| What is drawn finer in Game Slime 2's games? | Everything that can be without the game knowing: 3D, and whatever is turned or scaled in 2D | Only 3D |
| How large is the text? | 80×30 letters of 8×16 | 80×60 letters of 8×8 |
| Do several programs run at once? | Yes, by a timer interrupt | One at a time |
| What can you program with on the machine itself? | Nothing at first | BASIC in the BIOS |
| How is the system installed and upgraded? | From a cartridge that starts, without losing what is on the disk | A finished disk image that replaces everything |
| Where does it run? | On the same site, with the games as its cartridges | A page of its own |

## Plan

Each step is one pull request, ending in something that runs on the page. The first six are built, and most of the seventh. [`games/station/hello.asm`](../../games/station/hello.asm) is a small cartridge, and [`games/station/jelly.asm`](../../games/station/jelly.asm) one with 3D.

1. **The machine** (built): CPU, memory, screen, sound and keyboard, sharing the console's code. It ends in letters on a 640×480 screen that answer to the keyboard.
2. **Ports, the hard drive and the BIOS** (built): devices, the setup, starting from a disk, and `slime disk`. The page keeps the disk, and saves it as a file.
3. **Older cartridges** (built): all of the library in 640×480, 3D included, and how to show them as a line of the setup. On a device that is too slow, a game falls back to an enlarged picture.
4. **The kernel of Ooze** (built): files, loading programs, running several, and system calls. A shell and a few programs show them.
5. **The rest of the shell and the tools** (built), and the cartridge that installs and upgrades Ooze.
6. **3D of its own** (built), drawn by several workers, with a demo of 2,000 triangles at 60 frames per second.
7. **The network adapter** (built), with a bulletin board (built), and Game Slime 2's link port.
8. **The mouse and the graphical operating system**, with a design of its own first.
