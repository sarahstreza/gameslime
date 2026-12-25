# Ooze, the operating system of Slime Station 1

Status: **built**. A graphical system on the same kernel comes last in the [plan](SPEC.md#plan).

Ooze has UNIX habits: a tree of files, a shell, small programs that work together, and several of them at once. It is made of ordinary files on a [disk](DISK.md):

| Path | Contents |
|---|---|
| `/system/start` | The kernel, which the [BIOS](SPEC.md#bios) starts. Source: [`games/station/ooze/kernel`](../../games/station/ooze/kernel/kernel.asm) |
| `/system/shell` | The program that starts next. When it ends, it starts again |
| `/system/programs` | The programs that belong to Ooze |
| `/system/board` | The first pages of a [bulletin board](#the-bulletin-board) |
| `/programs` | Yours. The shell looks here first |
| `/first` | A program that runs once before the shell, if there is one |

## Installing it

A new computer has Ooze on its disk. The cartridge **Ooze** puts it on any disk, or a newer one in place of the one that is there. Put it in the reader, and it lists the disks and asks for one:

- **A disk that is not ready for files** is emptied first, but only once you have typed `yes`.
- **On any other disk, only the folder `/system` changes**, and `/welcome` if it is not there yet. Do not keep files of your own in `/system`: an upgrade replaces all of it. If a disk has a folder of that name without `start` in it, the cartridge leaves it alone and says so.
- **The new system is copied as `/system.new`.** Once it is complete, it trades places with the old one [in one step](#files-and-streams), and the old one is removed. A power cut before that leaves the old system, and after it the new one.

Enter instead of a number starts the shell from the cartridge. That also helps with a disk that does not start any more: it is in `/disks`, with all tools at hand.

## The shell

It shows the folder that it is in, and waits for a command: the name of a program and its arguments. A name with `/` in it is a path. Any other is looked for in `/programs`, then in `/system/programs`, and then in `/system`.

| Typed | Does |
|---|---|
| `'one word'` or `"one word"` | Spaces and signs between quotes are part of the word |
| `a \| b` | `b` reads what `a` writes. Up to 7 programs can follow each other |
| `a > file` | Writes to a file, which loses what it had |
| `a >> file` | Writes at the end of a file |
| `a < file` | Reads from a file |
| `a & b` | Does not wait for `a`. The shell shows the number of its job, and says when it has ended |
| `a ; b` | `b` comes after `a` |
| `# text` | A comment, up to the end of the line |
| `cd [folder]` | Goes to a folder, or to the outermost one. The shell does this itself |
| `exit` | Ends the shell |

While a line is typed, the arrows, Home, End, Delete and Backspace change it, and up and down bring back one of the last 16. Control-U empties it. A line has up to 240 characters. **Control-C** ends the programs in front, and **Control-D** at the start of a line ends their input.

Letters that stand for others, outside quotes, work in the last name of a path. `*` is any text, or none, and `?` is one letter: `cp letters/*.txt old` copies all names that end in `.txt`, in their order. If no name fits, the word stays as it is.

**A file of commands** runs with `shell file`, one command to a line. All that it starts is one job, so Control-C ends the rest of it too. What ends in `&` goes on after the file has ended, without a word about it.

| Program | Does |
|---|---|
| `board [folder]` | Opens a [bulletin board](#the-bulletin-board) |
| `cat [files]` | Writes files, or its input |
| `clear` | Empties the screen |
| `count [number]` | Counts to it, or for ever, a number each second |
| `cp [-r] file new`, `cp [-r] files folder` | Copies a file, or several into a folder. `-r` copies folders with all that is in them. Files with the same names are replaced |
| `date` | Writes the date and time |
| `df` | Lists the disks: port, size and room in KB, whether they can be changed, and name |
| `echo words` | Writes the words |
| `edit file` | Changes a text on the [whole screen](#the-editor) |
| `format port name` | Empties the disk in a port and gives it a name, once you have typed `yes` |
| `grep [-i] text [files]` | Writes the lines that have the text. With `-i`, capitals are like small letters |
| `head [-number] [files]` | Writes the first lines, 10 without a number |
| `help` | Lists what can be typed |
| `kill numbers` | Ends processes |
| `ls [-l] [paths]` | Shows files, and lists folders in order of their names. `-l` adds sizes and dates |
| `mkdir folders` | Makes folders |
| `more [files]` | Shows a page at a time: Space goes on, Enter shows one more row, and Q ends it |
| `mv path new`, `mv paths folder` | Gives a file or folder a new name, or moves several into a folder, also to another disk |
| `ps` | Lists the processes: number, who started it, CPU time in seconds, memory, state and name |
| `rm [-r] paths` | Removes files and empty folders. `-r` removes folders with all that is in them |
| `sleep seconds` | Does nothing for so long |
| `sort [-r] [files]` | Writes lines in order, by the numbers of their characters, or the other way around |
| `visit [computer]` | Reads a [bulletin board](#the-bulletin-board), here or on another computer |
| `wc [files]` | Counts lines, words and bytes |

### The editor

`edit file` shows a text, or starts a new one.

| Key | Does |
|---|---|
| Arrows, Home, End, Page Up, Page Down | Move the cursor |
| Backspace, Delete | Remove the letter before the cursor, or the one at it |
| Control-S | Saves |
| Control-X | Takes the line away and keeps it |
| Control-V | Puts it before the cursor |
| Escape | Ends. It asks about changes that are not saved |

A line that is longer than the screen moves it sideways.

### The bulletin board

`board` opens a board that every computer on the network can read, until Control-C ends it. It shows who reads what. `board > log &` opens it in the background. A computer has one board at a time. On the page, the other computers are in [other windows](SPEC.md#network).

`visit` reads one. It takes the first that answers: of the others, or else the one on its own computer. `visit 2` reads that of computer 2, and no other.

| Key | Does |
|---|---|
| Three digits | Go to a page |
| Left, right | Go to the page before or after this one |
| Up, down, Page Up, Page Down, Space | Go to another part of this page |
| W | Writes on the page, if visitors can. It asks for a name the first time |
| Q, Escape | Ends |

**Pages are texts** in the folder `/board`, or the one that `board` was given. Their names are numbers from 100 to 999, and visitors see a change as soon as it is saved. If the folder is not there, `board` makes it, with a copy of the pages in `/system/board`. Visitors begin at the first page. A page shows 24 rows of 80 letters, and longer ones have several parts. A part has up to 7,552 bytes, colors included, and a page 64 KB. What is beyond that is not shown.

**Colors** are names between `{` and `}`: `{red}` is for the letters after it and `{on red}` for the paper behind them. There are `black`, `red`, `green`, `yellow`, `blue`, `purple`, `cyan` and `white`. They last to the end of the row, or to `{plain}`. The last paper in a row goes on to the edge of the screen. Any other `{` is a letter, and what a page has besides the letters of the font shows as `?`.

**Visitors can write** on a page whose first row is `{guests}`, which is not shown. The board adds the date, the name and the words at its end. They cannot have colors. Once the page has 63 KB, it is full.

The names say nothing about who somebody is: anyone on the network can write any name.

What the two programs send each other is in [`board.asm`](../../games/station/shared/board.asm).

## Files

Paths have `/` between names, and those that start with it begin at the outermost folder. `.` is the folder itself and `..` the one around it. Small and capital letters are different.

**Other disks** are folders in `/disks`, which only its own path leads to, under the numbers of their [ports](SPEC.md#ports): `/disks/3` is the disk in port 3. The one that Ooze started from is `/`, and in there too. A [cartridge](DISK.md#a-disk-on-a-cartridge) can also have a disk, which can only be read.

**A file changes when it is closed.** Until then, a program that replaces it writes next to what it had, and after a [power cut](DISK.md#changing-a-disk-safely) the old file is still there. A file that is opened to be changed in place has no such protection.

**One program writes, or several read.** Opening a file is an error while another program writes it, and so is writing one that is open.

## Writing a program

[`.system "ooze"`](ASM.md#differences) makes one. It starts with the number of its arguments in r0 and the address of a table in p1, which has the address of each. Each argument ends in 0. `ret` ends the program, with a result in r0: 0 if all went well.

```asm
        .console 3
        .title  "greet"
        .id     "greet"
        .system "ooze"
        .reset  start

ooze_write = $1000060
OUTPUT     = 1

start:  mov  r0, #OUTPUT
        movp p1, #greeting
        movp p2, #greeting_end - greeting
        call ooze_write
        mov  r0, #0
        ret

greeting:
        .byte "Hello from a program!\n"
greeting_end:
```

[`shared/ooze.asm`](../../games/station/shared/ooze.asm) has the names on this page. [`shared/tool.asm`](../../games/station/shared/tool.asm) includes it, and has routines for arguments, text, numbers and mistakes. [`shared/lines.asm`](../../games/station/shared/lines.asm) reads lines from the files that are a program's arguments, or from its input, and [`shared/trees.asm`](../../games/station/shared/trees.asm) copies and removes folders. [`echo`](../../games/station/ooze/programs/echo.asm) shows how little a program is then.

- **Memory:** the kernel puts a program where there is room, with its variables and a stack of 8 KB after it. More comes from `ooze_allocate`. All of it is given back when the program ends.
- **Turns:** a hundred times a second, the next program that has something to do gets the CPU. A program that waits, for a key or a disk, takes no time.
- **Nothing is protected.** A program can write over others and over the kernel, or use the hardware next to it. If it does what the CPU [does not allow](SPEC.md#faults), Ooze ends it, shows why and where, and goes on. The address is the one in the program's `.map` file.
- **At most** 31 processes run at once, with 64 open streams in all and 16 each.

## Calls

A program calls an address at the start of work RAM. r0 to r7 change, and r8 to r15 stay. **The result is in p0, and one below 0 is an [error](#errors).** The other half of the pair is there too: a check of r0 alone is not enough. An address that this Ooze has no call for, up to `$10003F8`, gives `UNKNOWN_CALL`.

### Processes

| Address | Name | In | Result |
|---|---|---|---|
| `$1000000` | `ooze_exit` | r0 result, 0–255 | Does not return |
| `$1000008` | `ooze_run` | p0 address of a [`RUN` record](#records) | Number of the new process |
| `$1000010` | `ooze_wait` | r0 number of a process that this one started, or 0 for any. r1 1 to only look | Its number once it has ended, with its own result in r2, or 0 if it still runs |
| `$1000018` | `ooze_kill` | r0 number | 0. The process ends with result 255 |
| `$1000020` | `ooze_sleep` | p0 hundredths of a second. 0 lets others go first | 0 |
| `$1000028` | `ooze_time` | | Hundredths of a second since Ooze started. The date is in [`CLOCK`](SPEC.md#settings-and-clock) |
| `$1000030` | `ooze_processes` | r0 which one, from 0. p1 room for a [`PROCESS` record](#records) | 1, or 0 after the last |

A new process has the folder of the one that started it. If that one ends first, nobody asks for its result any more.

### Memory

| Address | Name | In | Result |
|---|---|---|---|
| `$1000038` | `ooze_allocate` | p0 bytes | Address, a multiple of 16. The memory holds zeros |
| `$1000040` | `ooze_free` | p0 address | 0 |

### Files and streams

A stream is a file, a folder, an end of a pipe, a [channel](#network), or the terminal. A program starts with `INPUT` 0, `OUTPUT` 1 and `ERRORS` 2.

| Address | Name | In | Result |
|---|---|---|---|
| `$1000048` | `ooze_open` | p0 path, r2 `OPEN_READ` 0, `OPEN_REPLACE` 1, `OPEN_APPEND` 2 or `OPEN_CHANGE` 3 | Number of a stream. `OPEN_REPLACE` and `OPEN_APPEND` make a file that is not there |
| `$1000050` | `ooze_close` | r0 stream | 0 |
| `$1000058` | `ooze_read` | r0 stream, p1 where to, p2 bytes | How many it was, and 0 only at the end. A pipe or the terminal gives what is there, and waits if that is nothing |
| `$1000060` | `ooze_write` | r0 stream, p1 from where, p2 bytes | How many it was. Fewer only if the disk is full |
| `$1000068` | `ooze_seek` | r0 stream of a file, p1 position, up to the end of the file | The position |
| `$1000070` | `ooze_next` | r0 stream of a folder, p1 room for an [entry](DISK.md#folders) of 128 bytes | 1, or 0 after the last |
| `$1000078` | `ooze_status` | p0 path, p1 room for its entry | The port of the disk that it is on, 1–4, or 0 for `/disks` itself |
| `$1000080` | `ooze_make_folder` | p0 path | 0 |
| `$1000088` | `ooze_remove` | p0 path of a file, or of an empty folder | 0 |
| `$1000090` | `ooze_rename` | p0 path, p1 new path, perhaps in another folder. A file that has that name goes, in the same moment | 0 |
| `$1000098` | `ooze_mark` | p0 path, r2 1 if the file is a program, or 0 | 0 |
| `$10000A0` | `ooze_set_folder` | p0 path of the folder where paths without `/` at the start begin | 0 |
| `$10000A8` | `ooze_get_folder` | p0 room for `PATH_SIZE` 256 bytes | 0 |
| `$10000B0` | `ooze_disk` | r0 port, 1–4. p1 room for a [`DISK` record](#records) | 0 |
| `$10000B8` | `ooze_pipe` | | Two streams: what is written to r1 is read from r0. It holds 4 KB |
| `$10000D8` | `ooze_exchange` | p0 and p1 paths of two files or folders on the same disk, neither in the other | 0. Each has what the other had, and its own name. A power cut leaves both as they were, or both changed |
| `$10000E0` | `ooze_format` | r0 port, p1 name of up to 31 bytes | 0. The disk is empty now. The one that Ooze started from, and one with open files, give `IN_USE` |

Reading a pipe that nobody can write to any more is the end of it. **Writing to a pipe that nobody reads ends the program**, so that `count | echo` stops.

### Terminal

| Address | Name | In | Result |
|---|---|---|---|
| `$10000C0` | `ooze_terminal` | r0 `TERMINAL_LINES` 0 or `TERMINAL_KEYS` 1 | What it was |
| `$10000C8` | `ooze_foreground` | r0 job, or 0 for its own | 0. Only that job reads the terminal from now on, and Control-C ends it, except for the caller |
| `$10000D0` | `ooze_error_text` | p0 error | Address of what it means, as text ending in 0 |

As long as it gives lines, a person can change one until Enter. With `TERMINAL_KEYS`, each key is there at once as the bytes that terminals send, `ESC [ A` for the up arrow, and Control-C is only byte 3. That ends with the program that asked for it.

What is written to the terminal is text in UTF-8, though its font has only the characters 32–126 so far. These have a meaning:

| Bytes | Do |
|---|---|
| 7 | Ring |
| 8, 9, 10, 13 | One back, to the next column that 8 divides, to the start of the next row, to the start of this one |
| 11 | To the start of the next row, unless the cursor is at the start of one already |
| `ESC [ n m` | Colors: 30–37 and 90–97 for the letters, 40–47 for the paper, 39 and 49 for the usual ones, 1 brighter, 7 and 27 swapped or not, 0 as at the start. Several with `;` between them |
| `ESC [ y ; x H` | Go to a row and a column, from 1 |
| `ESC [ n A`, `B`, `C`, `D` | Go up, down, right, left |
| `ESC [ J`, `ESC [ 2 J` | Erase from the cursor on, or everything |
| `ESC [ K` | Erase the rest of the row |
| `ESC [ ? 25 l`, `h` | Hide the cursor, or show it |

The screen has 29 rows of 80 letters under the bar.

### Network

A program gets a **channel** to send messages to programs on other computers, or to others on its own. They say which computer and which channel a message is for. The program that answers has a channel with a number that is agreed on, and the one that asks can take any.

| Address | Name | In | Result |
|---|---|---|---|
| `$10000E8` | `ooze_channel` | r0 number, or 0 for one that is free, from `$8000` up | A stream. `ooze_close` gives the channel back |
| `$10000F0` | `ooze_send` | r0 stream, r1 computer 0–3, or `TO_ALL` for all others. p1 from where, p2 bytes, 1–252. r6 the channel that it is for | How many it was |
| `$10000F8` | `ooze_receive` | r0 stream, r1 1 to only look. p1 room for 252 bytes | Bytes of the first message that has come. r2 is the computer that sent it and r3 the channel to answer to. Without a message it waits, or with r1 1 gives 0 |
| `$1000100` | `ooze_network` | | Which computers are there: bit 0 for computer 0 and so on, or 0 without a [network](SPEC.md#network-adapter). r2 is the number of this one |

- **Messages arrive whole and in order, or not at all.** Nobody says so if the other computer is not there, if no program has the channel, or if 64 messages wait in it already. So a program that needs an answer asks again after a while, and does not ask for more at once than the other can take.
- **A computer can send to itself**, under its own number, which is 0 without a network. `TO_ALL` leaves it out.

### Records

| `RUN` | Bytes | |
|---|---|---|
| +0 | 4 | Address of the program's path |
| +4 | 4 | Address of its arguments, one after another, each ending in 0 |
| +8 | 2 | How many there are |
| +10 | 2 | The job it belongs to, 0 for the caller's, or `NEW_JOB` `$FFFF` |
| +12 | 6 | The caller's streams that are its input, output and errors, or `NO_STREAM` `$FFFF` |

| `PROCESS` | Bytes | |
|---|---|---|
| +0 | 2 | Number |
| +2 | 2 | Number of the one that started it, or 0 |
| +4 | 2 | Job: the number of its first process |
| +6 | 2 | 1 ready, 2 waiting, 3 ended, as long as nobody has asked for its result |
| +8 | 4 | Hundredths of a second that it had the CPU |
| +12 | 4 | Bytes of memory |
| +16 | 32 | Name, ending in 0 |

| `DISK` | Bytes | |
|---|---|---|
| +0 | 4 | Clusters of 4,096 bytes |
| +4 | 4 | Free ones |
| +8 | 2 | 1 if it can be changed |
| +10 | 32 | Name, ending in 0 |

### Errors

| Number | Name | |
|---|---|---|
| −1 | `NOT_FOUND` | There is no such file or folder |
| −2 | `IS_A_FOLDER` | |
| −3 | `NOT_A_FOLDER` | |
| −4 | `EXISTS` | That name is taken |
| −5 | `NOT_EMPTY` | Only an empty folder can be removed |
| −6 | `DISK_FULL` | |
| −7 | `READ_ONLY` | The disk cannot be changed |
| −8 | `IN_USE` | |
| −9 | `NOT_A_PROGRAM` | Or one that is not for Ooze |
| −10 | `NO_MEMORY` | |
| −11 | `TOO_MANY` | Streams or processes |
| −12 | `NO_SUCH_STREAM` | Or one that only goes the other way |
| −13 | `NO_SUCH_PROCESS` | |
| −14 | `BAD_NAME` | Or a path that is too long |
| −15 | `BAD_ARGUMENT` | |
| −16 | `OTHER_DISK` | A file cannot get a name on another disk. Copy it |
| −17 | `UNKNOWN_CALL` | This Ooze is older than the program |
