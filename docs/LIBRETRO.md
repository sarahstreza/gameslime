# The libretro core

`slime_libretro` plays `.slime` cartridges in [RetroArch](https://www.retroarch.com) and other programs that load libretro cores. It runs the same console code as the web page, for both consoles. The cartridge decides which one starts. Programs for Slime Station 1 do not run in it yet.

## Get it

Every push to `main` publishes a release. Open the [latest release](https://github.com/sarahstreza/gameslime/releases/latest) and download the zip for your device. It holds the core and its info file.

| Zip | For |
|---|---|
| `libretro-windows-x86_64` | Windows |
| `libretro-linux-x86_64`, `libretro-linux-aarch64`, `libretro-linux-armv7` | Linux with glibc 2.17 or newer. The last is for 32-bit ARM with hardware floating point |
| `libretro-android-arm64` | Nearly every Android phone, with the 64-bit RetroArch |
| `libretro-android-armv7`, `libretro-android-x86_64` | Other Android devices |

The games are in `cartridges.zip` of the same release. It has a folder for each console, `gameslime` and `gameslime2`, to copy to where you keep your ROMs.

For the core of another branch, open its run of [Libretro core](https://github.com/sarahstreza/gameslime/actions/workflows/libretro.yml) and download the artifact of the same name. GitHub asks you to sign in, and keeps artifacts for 90 days.

To build it yourself, run `scripts/build-libretro.sh` with the platforms you want. The script says what each needs. For macOS this is the only way: on a Mac, `scripts/build-libretro.sh macos` makes one library for both Apple and Intel CPUs.

## Install it

On a computer, copy the library to RetroArch's `cores` folder and `slime_libretro.info` to its `info` folder. **Settings → Directory** shows where they are.

On Android:

1. Copy `slime_libretro_android.so` to the phone's downloads.
2. In RetroArch, open **Load Core → Install or Restore a Core** and choose it.
3. Then use **Load Content** to choose a cartridge.

Apps cannot reach RetroArch's `info` folder on most phones, and the core plays without its info file. But **RetroArch before 1.22 then says that the core does not support save states.** If you see that, turn on **Settings → Core → Bypass Core Info Save States Features**.

## Controls

The consoles' pads have the layout and the button names of a SNES pad, as RetroArch's do, so each button is the one of the same name. Up to 4 people can play. All 4 ports have a pad unless you set a port's device to **None** under **Controls**.

A Game Slime 2 game that uses sticks also gets both sticks, L2 and R2. In every other game, the left stick works as the cross.

## Save states

- **They go from any device to any other.** A state from an x86 PC loads on an ARM phone and goes on exactly as it would have on the PC, and the other way round. The files hold the same bytes on every platform. CI makes states on x86 and plays on from them on 64-bit and 32-bit ARM Linux and on Windows, comparing every picture and all the sound with x86.
- **A state that cannot be loaded changes nothing.** The core reads and checks all of it first. A state that is damaged, incomplete or for something else is refused with a message, and the game goes on.
- A state is only for the exact cartridge that it was made with. **When you sync states, sync the `.slime` file too.** Another build of a game is another cartridge, and its states are refused.
- They work with rewind, run-ahead and netplay. Their size stays the same for a whole game: about 300 KB for Game Slime and 5.6 MB for Game Slime 2. RetroArch can compress the files (**Settings → Saving → Save State Compression**), and needs a larger rewind buffer for Game Slime 2.
- If a game stops with a report, it cannot be saved, but you can load an earlier state or reset it.
- When the format changes, older states are refused. The save RAM below is not affected.

## Other features

| | |
|---|---|
| Save RAM | A normal `.srm` file, which RetroArch loads and saves |
| Netplay | Both sides need the same build of the core. RetroArch compares the versions, which have the commit in them |
| Achievements and cheats | The memory of each console is there at its own addresses. RetroArch's memory cheats work. There are no cheat codes for the core itself |
| Reports and the debug log | In RetroArch's log. When a game stops, a message on the screen says why |
| Picture | 128×128 or 320×240 with square pixels, XRGB8888, 60 frames per second |
| Sound | 48,000 Hz stereo |

The core has no options: the consoles have nothing to set.

## For developers

`crates/libretro` is only the C interface. `crates/consoles` puts the consoles behind one Rust interface, which the web page uses too. A new console, such as the planned PC, becomes another case of its `Console` type. Then both the page and the core can play it. If it has other controls than a pad, `crates/libretro/src/pad.rs` needs them as well.

`cargo test -p slime-libretro` loads the library and calls it as a frontend does. Two variables change what it tests:

| Variable | Effect |
|---|---|
| `SLIME_LIBRARY` | The full path of a library to test, instead of the one that Cargo builds |
| `SLIME_STATES` | The full path of a folder for save states. If it is empty, the test writes states there. If it has them, the test goes on from them and compares |
