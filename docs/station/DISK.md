# How Slime Station 1 keeps files on a disk

Status: **built**. The [BIOS](SPEC.md#bios) reads it, and `slime disk` reads and writes it. `crates/disk` is the reference, and `games/station/shared/files.asm` is the same in assembly.

A disk has a header, a table and clusters. All numbers have their lowest byte first, and a disk can have any size from 1 cluster more than its table to 2 TB.

| Blocks | Contents |
|---|---|
| 0 | [Header](#header) |
| From 1 | [Table](#table), 4 bytes for each cluster |
| From 8 × n | Cluster n: 8 blocks, 4,096 bytes |

The clusters that the header and the table lie in are taken from the start. Blocks after the last whole cluster are not used.

## Header

| Offset | Size | Contents |
|---|---|---|
| 0 | 8 | `SLIMDISK` |
| 8 | 4 | 1, the version of this format |
| 12 | 4 | How many clusters the disk has, with those of the header and the table |
| 16 | 4 | First cluster of the outermost folder |
| 20 | 32 | Name of the disk in UTF-8, ending in 0 |
| 52 | 4 | How many [changes](#changing-a-disk-safely) follow, 0–3 |
| 56 | 408 | The changes, 136 bytes each |
| 464 | 48 | 0 |

## Table

A file or folder is a chain of clusters. The number at place n of the table says what comes after cluster n:

| Value | Meaning |
|---|---|
| 0 | The cluster is free |
| `$FFFFFFFF` | It is the last of its chain. Those of the header and the table have this too |
| Any other | The next cluster of the chain |

## Folders

A folder is a chain of at least one cluster, full of entries of 128 bytes, 32 to a cluster. Their order means nothing, and there can be unused ones between them.

| Offset | Size | Contents |
|---|---|---|
| 0 | 2 | 0 for an unused entry, 1 for a file, 2 for a folder |
| 2 | 2 | 1 for a file that is a program, otherwise 0 |
| 4 | 4 | First cluster, or 0 for an empty file, which has none |
| 8 | 4 | Bytes in the file. 0 for a folder |
| 12 | 4 | When it last changed, in seconds since 1995 began, as in [`CLOCK`](SPEC.md#settings-and-clock) |
| 16 | 112 | Name in UTF-8, ending in 0 |

A name has 1 to 111 bytes, without `/` and characters below 32. `.` and `..` are not names. Capitals are not the same as small letters, and no two entries of a folder have the same name.

A path is names with `/` between them, from the outermost folder on: `system/start`.

## Starting the computer

The BIOS starts the program `system/start`. Everything of a system is in the folder `system`, so that it can be there next to anything else.

## A disk on a cartridge

A cartridge can hold a disk with files after its program: its header is in the next whole block. All numbers in it count from there. It has as many clusters as it needs, and nothing can be written to it. [Ooze](OOZE.md#files) shows it like any other disk. With Ooze's kernel as the program, a cartridge brings its own system, and what is `/first` on it starts by itself.

```sh
slime disk cartridge my.disk system.slime my-cartridge.slime
```

## Changing a disk safely

The computer can be switched off at any moment. A block is written whole or not at all, so a change goes in this order, and whatever comes first still leaves a disk that works:

1. Write what is new into free clusters.
2. Write the table, with the new chains.
3. Write the block with the entry. It now leads to the new chain and no longer to the old one.
4. Write the table again, with the old chain free.

A file that only grows keeps its chain. Its new clusters are a chain of their own until step 3, when the last old cluster leads to them, just before the entry has the new size. So a file can have more clusters than its bytes need, and never fewer. What the last ones hold does not matter, and they are used when it grows again.

The worst that is left behind is clusters that no entry leads to.

**Several entries change together** when something gets another name in another folder, or takes the place of a file. Then the header has the changes first, each with these numbers:

| Offset | Size | Contents |
|---|---|---|
| 0 | 4 | Cluster of the entry |
| 4 | 4 | Where in it, in bytes |
| 8 | 128 | What the entry becomes |

The block of the header is written with them, then the entries, and then the header with 0 changes. What finds a disk with changes in its header makes them, again or for the first time, before it uses the disk.
