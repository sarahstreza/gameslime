//! The `slime` command: builds cartridges, and plays them without a browser.

mod disk;
mod input;

use input::{Input, Script, Sockets};
use slime_asm::Map;

use slime_consoles::{Cable, Console, MACHINES};
use slime_core::sound::SAMPLE_RATE;
use slime_core::video::SCREEN;
use slime_core::{Cart, Machine, SAVE_SIZE};
use slime_core2::input::Pad;
use slime_core2::keyboard::KeyEvent;
use slime_core2::{Device, Machine as Machine2, Model, Station, Two};
use std::path::Path;
use std::process::ExitCode;

const USAGE: &str = "usage:
  slime asm <game.asm>                          write game.slime and game.map
  slime run <game.slime> [options]              play, then print the debug log and registers
  slime run --disk <file.disk> [options]        start Slime Station 1 without a cartridge
    --frames <count>    how long to play, at 60 frames per second (default 60)
    --input <file>      play with scripted buttons and keys: lines such as
                        `60 port1 +right` and `60 type \"hello\"`
    --png <file>        save the last finished picture
    --wav <file>        save the sound
    --save-in <file>    start with this save RAM instead of zeros
    --save-out <file>   write the final save RAM
    --station           play a cartridge of an older console on Slime Station 1, whose BIOS starts it
                        after about 200 frames. So do the next two
    --disk <file>       the disk of Slime Station 1, which keeps what the program writes on it
    --time <time>       the time on its clock, such as \"1995-12-25 09:30\" (default: 1995 begins)
  slime run <options> --and <options>           run up to 4 computers that are on one network, or linked
                                                consoles, each with its own cartridge, input and outputs
  slime disk new <file.disk> [name]             make an empty 40 MB disk for Slime Station 1
  slime disk list <file.disk> [folder]          show the files in it, or in a folder
  slime disk put <file.disk> <file> <path>      copy a file onto it, and make the folders of its path
  slime disk get <file.disk> <path> <file>      copy a file from it
  slime disk remove <file.disk> <path>          remove a file, or a folder with all that is in it
  slime disk cartridge <file.disk> <program.slime> <file.slime>
                                                make a cartridge that starts the program, with the files of a disk
    --time <time>       the date of what changes, such as \"1995-12-25 09:30\" (default: 1995 begins)";

/// Frames that a message is under way from one computer to another.
const MESSAGE_FRAMES: usize = 2;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    let result = match args[..] {
        ["asm", path] => asm(path),
        ["disk", ref rest @ ..] => disk::run(rest),
        ["run", ref rest @ ..] => rest
            .split(|arg| *arg == "--and")
            .map(Options::read)
            .collect::<Result<Vec<_>, _>>()
            .and_then(|all| if let [options] = &all[..] { run(options) } else { run_linked(all) }),
        _ => Err(USAGE.into()),
    };
    match result {
        Ok(()) => ExitCode::SUCCESS,
        Err(message) => {
            eprintln!("{message}");
            ExitCode::FAILURE
        }
    }
}

/// Assemble a program into a cartridge and its map, next to the source.
fn asm(path: &str) -> Result<(), String> {
    if !path.ends_with(".asm") {
        return Err(format!("{path}: the source file must end in `.asm`"));
    }
    let read = |path: &str| std::fs::read(path).map_err(|error| error.to_string());
    let output = slime_asm::assemble(path, &read)
        .map_err(|errors| errors.iter().map(ToString::to_string).collect::<Vec<_>>().join("\n"))?;
    let write = |extension: &str, contents: &[u8]| {
        let path = Path::new(path).with_extension(extension);
        std::fs::write(&path, contents).map_err(|error| format!("{}: {error}", path.display()))
    };
    write("slime", &output.rom)?;
    write("map", output.map.to_string().as_bytes())
}

/// What `slime run` was asked to do.
struct Options<'a> {
    /// The cartridge. Only Slime Station 1 starts without one.
    path: Option<&'a str>,
    frames: u64,
    input: Option<&'a str>,
    png: Option<&'a str>,
    wav: Option<&'a str>,
    save_in: Option<&'a str>,
    save_out: Option<&'a str>,
    /// Use Slime Station 1 even if the cartridge does not need it.
    station: bool,
    disk: Option<&'a str>,
    time: Option<u32>,
}

impl<'a> Options<'a> {
    fn read(args: &[&'a str]) -> Result<Options<'a>, String> {
        let (mut path, mut frames) = (None, 60);
        let (mut input, mut png, mut wav) = (None, None, None);
        let (mut save_in, mut save_out) = (None, None);
        let (mut station, mut disk, mut time) = (false, None, None);
        let mut args = args.iter();
        while let Some(&arg) = args.next() {
            let mut value = || args.next().copied().ok_or(format!("`{arg}` needs a value\n{USAGE}"));
            match arg {
                "--frames" => {
                    let count = value()?;
                    frames = count.parse().map_err(|_| format!("`{count}` is not a number of frames"))?;
                }
                "--input" => input = Some(value()?),
                "--png" => png = Some(value()?),
                "--wav" => wav = Some(value()?),
                "--save-in" => save_in = Some(value()?),
                "--save-out" => save_out = Some(value()?),
                "--station" => station = true,
                "--disk" => disk = Some(value()?),
                "--time" => time = Some(slime_disk::date::parse(value()?)?),
                _ if arg.starts_with('-') => return Err(format!("there is no option `{arg}`\n{USAGE}")),
                _ if path.is_some() => return Err(format!("`{arg}` is a second cartridge\n{USAGE}")),
                _ => path = Some(arg),
            }
        }
        if path.is_none() && disk.is_none() && !station {
            return Err(USAGE.into());
        }
        Ok(Options { path, frames, input, png, wav, save_in, save_out, station, disk, time })
    }
}

fn write_png(path: &str, picture: &[u8], [width, height]: [usize; 2]) -> Result<(), String> {
    let mut file = Vec::new();
    let mut encoder = png::Encoder::new(&mut file, width as u32, height as u32);
    encoder.set_color(png::ColorType::Rgba);
    encoder
        .write_header()
        .and_then(|mut writer| writer.write_image_data(picture))
        .map_err(|error| format!("{path}: {error}"))?;
    std::fs::write(path, file).map_err(|error| format!("{path}: {error}"))
}

/// Write 16-bit stereo sound at 48,000 Hz.
fn write_wav(path: &str, samples: &[[i16; 2]]) -> Result<(), String> {
    let size = samples.len() as u32 * 4;
    let mut file = Vec::with_capacity(44 + size as usize);
    file.extend(b"RIFF");
    file.extend((36 + size).to_le_bytes());
    file.extend(b"WAVEfmt \x10\0\0\0\x01\0\x02\0");
    file.extend(SAMPLE_RATE.to_le_bytes());
    file.extend((SAMPLE_RATE * 4).to_le_bytes());
    file.extend(b"\x04\0\x10\0data");
    file.extend(size.to_le_bytes());
    file.extend(samples.iter().flatten().flat_map(|sample| sample.to_le_bytes()));
    std::fs::write(path, file).map_err(|error| format!("{path}: {error}"))
}

fn read_script(options: &Options, sockets: Sockets) -> Result<Script, String> {
    let Some(path) = options.input else { return Script::parse("", "", sockets) };
    let text = std::fs::read_to_string(path).map_err(|error| format!("{path}: {error}"))?;
    let script = Script::parse(path, &text, sockets)?;
    match script.last_frame() {
        Some(last) if last >= options.frames => Err(format!(
            "{path}: error: input on frame {last} comes after the end, because only {} frames play\n  fix: use `--frames {}` or more",
            options.frames,
            last + 1
        )),
        _ => Ok(script),
    }
}

fn read_save(path: &str, size: usize) -> Result<Vec<u8>, String> {
    let save = std::fs::read(path).map_err(|error| format!("{path}: {error}"))?;
    if save.len() != size {
        return Err(format!(
            "{path}: error: a save is {size} bytes, and this file has {}\n  fix: use a file written by `--save-out`, or leave out `--save-in` to start with zeros",
            save.len()
        ));
    }
    Ok(save)
}

/// Play a cartridge, then print its debug log and the final registers. A machine that
/// stops still writes every output.
fn run(options: &Options) -> Result<(), String> {
    let Some(path) = options.path else { return run_station(options, slime_consoles::station(None)) };
    let rom = disk::read(path)?;
    let refused = |error: slime_core2::CartError| format!("{path}: {error}");
    if slime_core2::cart::is_program(&rom) {
        return run_station(options, slime_consoles::station(Some(rom)));
    }
    if slime_core2::cart::is_for::<Station>(&rom) {
        return run_station(options, Machine2::station(rom).map_err(refused)?);
    }
    if options.station || options.disk.is_some() || options.time.is_some() {
        return run_older(options, rom);
    }
    if slime_core2::cart::is_for::<Two>(&rom) {
        let cart = slime_core2::Cart::load(rom).map_err(refused)?;
        return run2(options, &mut Machine2::new(cart), false, |_, _| {});
    }
    let mut machine = Machine::new(Cart::load(rom).map_err(|error| format!("{path}: {error}"))?);
    if let Some(path) = options.save_in {
        machine.load_save(&read_save(path, SAVE_SIZE)?);
    }
    machine.set_pad(0, Some(0));
    let script = read_script(options, Sockets::default())?;
    let mut sound = Vec::new();
    let result = (0..options.frames).try_for_each(|frame| {
        for input in script.changes(frame) {
            if let Input::Pad(port, pad) = input {
                machine.set_pad(*port, Some(pad.held));
            }
        }
        let result = machine.run_frames(1);
        let new = machine.take_samples();
        if options.wav.is_some() {
            sound.extend(new);
        }
        result
    });
    println!("{}", String::from_utf8_lossy(machine.log()));
    if let Some(path) = options.png {
        write_png(path, machine.picture(), [SCREEN, SCREEN])?;
    }
    if let Some(path) = options.wav {
        write_wav(path, &sound)?;
    }
    if let Some(path) = options.save_out {
        std::fs::write(path, machine.save()).map_err(|error| format!("{path}: {error}"))?;
    }
    result.map_err(|report| with_source(path, &report, report.cpu.bank, report.cpu.pc.into()))?;
    println!("{}", machine.cpu);
    Ok(())
}

/// The same for Slime Station 1, with its disk and its clock. The file of the disk changes if the disk
/// does.
fn run_station(options: &Options, mut machine: Machine2<Station>) -> Result<(), String> {
    machine.set_clock(options.time.unwrap_or(0));
    if let Some(path) = options.disk {
        machine.plug(0, Some(Device::disk(disk::read(path)?)));
    }
    let result = run2(options, &mut machine, true, |machine, event| machine.add_key(event));
    if let (Some(path), Some(device)) = (options.disk, machine.device_mut(0))
        && device.take_change().is_some()
    {
        write_disk(path, device.data())?;
    }
    result
}

/// The same for a cartridge of an older console in Slime Station 1. The save is the cartridge's.
fn run_older(options: &Options, rom: Vec<u8>) -> Result<(), String> {
    let (mut computer, mut play) = Play::start(options, Some(rom))?;
    let result = (0..options.frames).try_for_each(|frame| play.run_frame(&mut computer, frame));
    play.finish(&mut computer)?;
    result
}

/// Several computers on one network, each with its own options, for as many frames as the first one says.
fn run_linked(mut all: Vec<Options>) -> Result<(), String> {
    let frames = all[0].frames;
    all.iter_mut().for_each(|options| options.frames = frames);
    if all.len() > MACHINES.into() {
        return Err(format!("there are {} computers, but a network has at most {MACHINES}", all.len()));
    }
    let (mut computers, mut plays) = (Vec::new(), Vec::new());
    for options in &all {
        let (computer, play) = Play::start(options, options.path.map(disk::read).transpose()?)?;
        computers.push(computer);
        plays.push(play);
    }
    let mut cable = Cable::new(MESSAGE_FRAMES);
    let result = (0..frames).try_for_each(|frame| {
        for (number, (computer, play)) in (1..).zip(computers.iter_mut().zip(&mut plays)) {
            play.run_frame(computer, frame).map_err(|report| format!("computer {number}: {report}"))?;
        }
        cable.pass(&mut computers.iter_mut().map(Console::network).collect::<Vec<_>>());
        Ok(())
    });
    for (number, (computer, play)) in (1..).zip(computers.iter_mut().zip(&plays)) {
        println!("computer {number}:");
        play.finish(computer)?;
    }
    result
}

/// What a computer is given and what is kept of it, while it plays with its options.
struct Play<'a> {
    options: &'a Options<'a>,
    script: Script,
    sound: Vec<[i16; 2]>,
    /// Whether the cartridge is for an older console, so that the save is the cartridge's.
    older: bool,
}

impl<'a> Play<'a> {
    fn start(options: &'a Options<'a>, cartridge: Option<Vec<u8>>) -> Result<(Console, Play<'a>), String> {
        let is_older = cartridge.as_ref().is_some_and(|rom| !slime_core2::cart::is_program(rom));
        let is_alone = !options.station && options.disk.is_none() && options.time.is_none();
        let (mut computer, older, sockets) = match cartridge {
            // A game for Game Slime 2 needs no computer to be on a network.
            Some(rom) if is_alone && slime_core2::cart::is_for::<Two>(&rom) => {
                let console = Console::start(rom)?;
                let sticks = console.uses_sticks();
                (console, false, Sockets { sticks, keyboard: false })
            }
            cartridge => (Console::computer(cartridge), is_older, Sockets { sticks: true, keyboard: true }),
        };
        computer.set_clock(options.time.unwrap_or(0));
        if let Some(path) = options.disk {
            computer.insert_disk(disk::read(path)?);
        }
        if let Some(path) = options.save_in {
            if older {
                computer.load_cartridge_save(disk::read(path)?);
            } else {
                computer.load_save(&read_save(path, computer.save().len())?);
            }
        }
        computer.set_pad(0, Some(Pad::default()));
        let script = read_script(options, sockets)?;
        Ok((computer, Play { options, script, sound: Vec::new(), older }))
    }

    fn run_frame(&mut self, computer: &mut Console, frame: u64) -> Result<(), String> {
        for input in self.script.changes(frame) {
            match input {
                Input::Pad(port, pad) => computer.set_pad(*port, Some(*pad)),
                Input::Keys(events) => events.iter().for_each(|event| computer.add_key(*event)),
            }
        }
        let result = computer.run_frame();
        let new = computer.take_samples();
        if self.options.wav.is_some() {
            self.sound.extend(new);
        }
        result
    }

    /// Print and write what the options ask for.
    fn finish(&self, computer: &mut Console) -> Result<(), String> {
        println!("{}", String::from_utf8_lossy(computer.log()));
        if let Some(path) = self.options.png {
            write_png(path, computer.picture(), computer.screen())?;
        }
        if let Some(path) = self.options.wav {
            write_wav(path, &self.sound)?;
        }
        if let Some(path) = self.options.save_out {
            let save = if self.older { computer.cartridge_save() } else { computer.save() };
            std::fs::write(path, save).map_err(|error| format!("{path}: {error}"))?;
        }
        if let Some(path) = self.options.disk
            && computer.take_disk_change().is_some()
        {
            write_disk(path, computer.disk())?;
        }
        Ok(())
    }
}

/// Write a disk to its file, without the zeros at its end.
fn write_disk(path: &str, data: &[u8]) -> Result<(), String> {
    let end = data.iter().rposition(|byte| *byte != 0).map_or(0, |last| last + 1);
    disk::write(path, &data[..end])
}

/// The same for Game Slime 2 and for Slime Station 1. `add_key` gives a key to a machine that has a
/// keyboard.
fn run2<M: Model>(
    options: &Options,
    machine: &mut Machine2<M>,
    keyboard: bool,
    add_key: impl Fn(&mut Machine2<M>, KeyEvent),
) -> Result<(), String> {
    if let Some(path) = options.save_in {
        machine.load_save(&read_save(path, machine.save().len())?);
    }
    machine.set_pad(0, Some(Pad::default()));
    let script = read_script(options, Sockets { sticks: machine.cart.sticks, keyboard })?;
    let mut sound = Vec::new();
    let result = (0..options.frames).try_for_each(|frame| {
        for input in script.changes(frame) {
            match input {
                Input::Pad(port, pad) => machine.set_pad(*port, Some(*pad)),
                Input::Keys(events) => events.iter().for_each(|event| add_key(machine, *event)),
            }
        }
        let result = machine.run_frames(1);
        let new = machine.take_samples();
        if options.wav.is_some() {
            sound.extend(new);
        }
        result
    });
    println!("{}", String::from_utf8_lossy(machine.log()));
    if let Some(path) = options.png {
        write_png(path, machine.picture(), [M::WIDTH, M::HEIGHT])?;
    }
    if let Some(path) = options.wav {
        write_wav(path, &sound)?;
    }
    if let Some(path) = options.save_out {
        std::fs::write(path, machine.save()).map_err(|error| format!("{path}: {error}"))?;
    }
    result.map_err(|report| match options.path {
        Some(path) => with_source(path, &report, 0, report.cpu.pc),
        None => report.to_string(),
    })?;
    println!("{}", machine.cpu);
    Ok(())
}

/// A stop report, with the source line if the cartridge's map is next to it.
fn with_source(path: &str, report: &impl std::fmt::Display, bank: u8, address: u32) -> String {
    let map = std::fs::read_to_string(Path::new(path).with_extension("map")).ok();
    let source = map.and_then(|text| Map::parse(&text)?.describe(bank, address));
    format!("{report}{}", source.map_or(String::new(), |source| format!("\nsource: {source}")))
}
