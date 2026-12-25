# Slime Station 1 hardware spec

Status: **draft for review**. Nothing here is built. Where a choice is still open, the text states the default and points to its [question](#open-questions).

Slime Station 1 is a personal computer from 1995, made from the parts of [Game Slime 2](../2/SPEC.md). It has the same CPU at twice the speed, a 640×480 screen, a keyboard, a mouse, a hard drive and four ports for anything else. It starts from a disk or a cartridge, and it also plays every Game Slime and Game Slime 2 cartridge.

It is for desktop computers and tablets. Phones are not a goal.

**The rules carry over:**

- One way to do each thing, uniform records, no hidden state.
- The same disks, cartridges and inputs give the same pictures and sound everywhere. The date and time are an input too.
- Anything the spec does not define is an error with a report. On this machine the report can go to the operating system, so that one bad program does not stop the computer.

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

What follows from it:

- **The browser is enough.** Neither WASM nor web storage is the limit, so there is no need for a separate application or for QEMU.
- **3D needs more than one thread.** On one, it takes more than a whole frame. The picture divides into strips that do not depend on each other, so the result is the same however many workers draw it.
- **3D can overlap with everything else.** A list is read when it starts and its picture appears at a later vertical blank, so workers draw while the CPU goes on.
- **2D and the CPU stay on one thread.** At their worst they take about 15 ms together on this server. That is the tightest part of the machine, and the reason for 49 MHz and not 98.
- **Web storage has rules, not limits.** Browsers can delete a page's data when space is short, and Safari does so after 7 days of use without a visit to the page. The page asks to keep it, and a disk can be saved as a file and loaded again.

Not measured: the cost of sharing one machine's memory between workers (each worker had a copy of the whole machine), a real tablet, Safari and Firefox. The two games were timed without the cost of showing the larger picture.

### Why not QEMU or a separate application

- **QEMU** speeds up CPUs that take many host instructions to imitate. Here the CPU is the cheap part, and the 3D and 2D units would have to be written for QEMU from nothing. It also does not normally run the same way twice, as these machines must.
- **A desktop application** can come later from the same core, as the libretro core did. The core will not depend on the browser, so nothing about this choice is final.

## CPU

[Game Slime 2's CPU](../2/ISA.md), with the same opcodes and costs, at 49.152 MHz. Three things that it lacks are needed to run several programs, and all are registers and not new instructions ([question 4](#open-questions)):

- **`STACK` and its limits.** Each program has its own stack. On the console `SP` always starts at the end of RAM, and nothing can move it elsewhere.
- **A fault handler.** When a program does something that would stop the machine, the CPU goes to this address with the reason, if there is one. The operating system ends that program and shows the report. Without a handler, or if the handler itself fails, the machine stops as before.
- **System calls** are a `call` through an address that the operating system leaves at a fixed place.

There is no memory protection, as on the Macintosh and the Amiga of the time. A program can overwrite another one.

Jumps hold whole addresses, so a program normally runs at only one place in memory. The assembler will list where the addresses in a program are, and the operating system adjusts them when it loads the program.

### Timing

60 frames per second, 640 lines of 1,280 cycles: 819,200 cycles a frame. Lines 0–479 are visible and 160 are blank, a quarter of the frame, as on the console.

## Memory

The same 24-bit map as the console's, with RAM where the cartridge was. Hardware that both have is at the same addresses, so a game's source can be built for either.

| Range | Size | Contents |
|---|---|---|
| `$000000–$0000FF` | 256 bytes | Nothing, so that using an address of 0 by mistake is caught |
| `$000100–$7FFFFF` | 8 MB | Work RAM |
| `$900000–$CFFFFF` | 4 MB | Video RAM |
| `$D00000–$D05FFF` | 24 KB | Sprite table and palettes |
| `$E00000–$E1FFFF` | 128 KB | BIOS ROM |
| `$FF0000–$FFFFFF` | 64 KB | Registers. The new ones start at `$FF0800` |

## Graphics

- **Layers and sprites** are the console's, on a larger screen. A sprite limit of 16,384 pixels to a line keeps the same share of it.
- **Text** needs no mode of its own. A layer of 8×8 tiles, two to a letter, gives 80×30 letters of 8×16 pixels, each with its own colors.
- **The 3D unit** is the console's, and draws 2 pixels in a cycle instead of 1. With 1,000 corners and 2,000 triangles, a frame has room for 4.4 screens of pixels.

## Ports

Four ports, all the same. Any device works in any of them, and any can be empty. As delivered, port 1 has a 40 MB hard drive, port 2 a cartridge reader and port 3 a network adapter. Port 4 is empty.

Each port has the same registers: what kind of device it is and its name, a command, a status, an address in RAM and a count. A device takes commands and moves blocks of bytes to or from RAM while the CPU goes on, and then causes an interrupt. A program that knows the commands of one kind of device can use any device of that kind.

| Kind | Commands |
|---|---|
| Disk | Read and write blocks of 512 bytes, and say how many there are |
| Cartridge reader | The same, but it only reads. The save RAM of a cartridge can be written |
| Network adapter | Send and receive [messages](../2/SPEC.md#link-port) |
| Printer and others | Kinds reserved for later |

- **Speed:** 4 MB per second after a delay of 10 ms, about that of a good drive in 1995. The delay is always the same, so results are too.
- **The keyboard, the mouse and the pads** have sockets of their own and take no port.

## BIOS

A program in ROM, written in the machine's own assembly. At power-on it counts the memory, lists what is in the ports and starts the first device in the boot order that has something to start. Pressing Delete opens the setup:

- Boot order, and a one-time choice of device
- Date and time
- What is in each port
- How to show the cartridges of the older consoles

The settings are kept in 256 bytes of their own, apart from the disk. The clock starts from the host's time and then counts cycles, and the setup changes how far apart the two are.

## Older cartridges

A Game Slime or Game Slime 2 cartridge in the reader starts like any other, with nothing to set. The computer hands over to a complete console of that kind until it is reset.

- **The game cannot tell.** The console inside is the real one, with its own speed, memory, timing and random numbers. Whatever a game reads back is what it would read there.
- **Game Slime 2's 3D is drawn anew at 640×480**, not enlarged: each 3D picture gets a second copy with twice the width and height, which only the screen uses. Where a game later writes over a picture, the game's own pixels show, each as 2×2.
- **Turned and scaled layers and sprites**, and floors in the distance, are worked out for each of the 640×480 pixels as well. Their art stays as hard pixels.
- **Game Slime's 128×128** is shown with every pixel as 3×3, in the middle of the screen.
- **Saves** belong to the cartridge, as before.

## Software

**The operating system** starts as text, with UNIX habits: a tree of files, a shell, `ls`, `cd`, `cp`, `mv`, `rm`, `mkdir`, `cat`, `more`, `ps`, `kill`, `date`, pipes, `>` and `<`, and `&` for the background. Several programs run at once, by turns. A graphical system in the way of the Macintosh and the Amiga comes later, on the same kernel.

**Its file system** has folders, long names, sizes, dates and a mark for programs. There is one user and there are no permissions.

**Tools on the host:** `slime asm` also builds programs for this machine, and a new `slime disk` makes a disk image and moves files in and out of it.

## Open questions

| # | Question | Default | Other choices |
|---|---|---|---|
| 1 | How fast is the CPU? | 49.152 MHz, about 25 million instructions per second, like a 486 | 98.304 MHz, like a fast 486, but slower tablets may drop frames |
| 2 | How much memory? | 8 MB of RAM and 4 MB for video, like a $3,000 PC of 1995 | 4 MB and 2 MB: programs have to be more careful |
| 3 | How much more can the 3D unit do? | The same features, at four times the pixels | Also textures up to 512×512, or more triangles |
| 4 | What happens when a program fails? | The operating system ends it and shows why. Nothing is protected from a program that overwrites others | The whole computer stops with a report, as the consoles do |
| 5 | Does the disk take time? | Yes: 4 MB per second and 10 ms | It is instant: less like 1995, simpler to use |
| 6 | Can programs for this computer come on cartridges? | Yes, the BIOS can start them, up to 8 MB | Cartridges are only for the older consoles |
| 7 | What is the network for at first? | Messages between up to 4 machines, as planned for Game Slime 2's link port | Something like a bulletin board or the web, which needs a server |
| 8 | How large is Game Slime's 128×128 picture? | 3 times, 384×384, with a border. Every pixel is the same size | Fill the height of 480, with pixels of 3 and 4 in turn |
| 9 | What is drawn finer in Game Slime 2's games? | 3D, and everything in 2D that is turned or scaled | Only 3D |
| 10 | How large is the text? | 80×30 letters of 8×16 | 80×60 letters of 8×8: more fits, harder to read |
| 11 | Do several programs run at once? | Yes, from the start, because the graphical system needs it | One at a time: quicker to build, hard to change later |
| 12 | What can you program with on the machine itself? | Nothing at first. An editor and a language come after the shell | BASIC in the BIOS, as on home computers |
| 13 | What is the operating system called? | Slix | Any name you like |
| 14 | Where does it run? | On the same site, as its own entry in the list, with the games as its cartridges | A page of its own |

## Plan

Each step is one pull request, ending in something that runs on the page.

1. **The machine**: CPU, memory, screen, sound and keyboard, sharing the console's code. It ends in letters on a 640×480 screen that answer to the keyboard.
2. **Ports, the hard drive and the BIOS**: devices, the setup, starting from a disk, and `slime disk`. The page keeps the disk, and saves it as a file.
3. **Older cartridges**: the reader, and all of the library in 640×480, 3D included. This is also where 3D moves to several workers.
4. **The kernel**: files, loading programs, running several, and system calls.
5. **The shell and its tools.**
6. **3D of its own**, with a demo of 2,000 triangles at 60 frames per second.
7. **The network adapter**, together with Game Slime 2's link port.
8. **The mouse and the graphical operating system**, with a design of its own first.
