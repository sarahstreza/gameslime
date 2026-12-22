//! The `slime` command: builds cartridges, and plays them without a browser.

mod input;

use input::Script;
use slime_asm::Map;

use slime_core::sound::SAMPLE_RATE;
use slime_core::video::SCREEN;
use slime_core::{Cart, Machine, SAVE_SIZE};
use std::path::Path;
use std::process::ExitCode;

const USAGE: &str = "usage:
  slime asm <game.asm>                          write game.slime and game.map
  slime make <game.maker> [--asm]               build a Slime Maker project, as `slime asm` does
    --asm               write the assembly too, to game.asm
  slime run <game.slime> [options]              play, then print the debug log and registers
    --frames <count>    how long to play, at 60 frames per second (default 60)
    --input <file>      play with scripted buttons: lines such as `60 port1 +right`
    --png <file>        save the last finished picture
    --wav <file>        save the sound
    --save-in <file>    start with this save RAM instead of zeros
    --save-out <file>   write the final save RAM";

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    let result = match args[..] {
        ["asm", path] => asm(path),
        ["make", path] | ["make", path, "--asm"] | ["make", "--asm", path] => make(path, args.len() == 3),
        ["run", ref rest @ ..] => Options::read(rest).and_then(|options| run(&options)),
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

/// Write a file next to a source, with another extension.
fn write_beside(source: &str, extension: &str, contents: &[u8]) -> Result<(), String> {
    let path = Path::new(source).with_extension(extension);
    std::fs::write(&path, contents).map_err(|error| format!("{}: {error}", path.display()))
}

/// Errors as text, one after another.
fn explain(errors: Vec<slime_asm::Error>) -> String {
    errors.iter().map(ToString::to_string).collect::<Vec<_>>().join("\n")
}

/// Assemble a program into a cartridge and its map, next to the source.
fn asm(path: &str) -> Result<(), String> {
    if !path.ends_with(".asm") {
        return Err(format!("{path}: the source file must end in `.asm`"));
    }
    let read = |path: &str| std::fs::read(path).map_err(|error| error.to_string());
    let output = slime_asm::assemble(path, &read).map_err(explain)?;
    write_beside(path, "slime", &output.rom)?;
    write_beside(path, "map", output.map.to_string().as_bytes())
}

/// Build a Slime Maker project into a cartridge and its map, and its assembly if asked.
fn make(path: &str, assembly: bool) -> Result<(), String> {
    if !path.ends_with(".maker") {
        return Err(format!("{path}: the project file must end in `.maker`"));
    }
    let text = std::fs::read_to_string(path).map_err(|error| format!("{path}: {error}"))?;
    let output = slime_maker::build(path, &text).map_err(explain)?;
    if assembly {
        let file = Path::new(path).with_extension("asm");
        // It may be somebody's own work, not something this command made before.
        if std::fs::read_to_string(&file).is_ok_and(|old| !old.starts_with(slime_maker::ASSEMBLY_START)) {
            return Err(format!(
                "{}: this file was not made from a project, so it is left alone\n  fix: rename it, or leave out `--asm`",
                file.display()
            ));
        }
        write_beside(path, "asm", output.assembly.as_bytes())?;
    }
    write_beside(path, "slime", &output.rom)?;
    write_beside(path, "map", output.map.to_string().as_bytes())
}

/// What `slime run` was asked to do.
struct Options<'a> {
    path: &'a str,
    frames: u64,
    input: Option<&'a str>,
    png: Option<&'a str>,
    wav: Option<&'a str>,
    save_in: Option<&'a str>,
    save_out: Option<&'a str>,
}

impl<'a> Options<'a> {
    fn read(args: &[&'a str]) -> Result<Options<'a>, String> {
        let (mut path, mut frames) = (None, 60);
        let (mut input, mut png, mut wav) = (None, None, None);
        let (mut save_in, mut save_out) = (None, None);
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
                _ if arg.starts_with('-') => return Err(format!("there is no option `{arg}`\n{USAGE}")),
                _ if path.is_some() => return Err(format!("`{arg}` is a second cartridge\n{USAGE}")),
                _ => path = Some(arg),
            }
        }
        Ok(Options { path: path.ok_or(USAGE)?, frames, input, png, wav, save_in, save_out })
    }
}

fn write_png(path: &str, picture: &[u8]) -> Result<(), String> {
    let mut file = Vec::new();
    let mut encoder = png::Encoder::new(&mut file, SCREEN as u32, SCREEN as u32);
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

fn read_script(options: &Options) -> Result<Script, String> {
    let Some(path) = options.input else { return Script::parse("", "") };
    let text = std::fs::read_to_string(path).map_err(|error| format!("{path}: {error}"))?;
    let script = Script::parse(path, &text)?;
    match script.last_frame() {
        Some(last) if last >= options.frames => Err(format!(
            "{path}: error: input on frame {last} comes after the end, because only {} frames play\n  fix: use `--frames {}` or more",
            options.frames,
            last + 1
        )),
        _ => Ok(script),
    }
}

fn read_save(path: &str) -> Result<Vec<u8>, String> {
    let save = std::fs::read(path).map_err(|error| format!("{path}: {error}"))?;
    if save.len() != SAVE_SIZE {
        return Err(format!(
            "{path}: error: a save is {SAVE_SIZE} bytes, and this file has {}\n  fix: use a file written by `--save-out`, or leave out `--save-in` to start with zeros",
            save.len()
        ));
    }
    Ok(save)
}

/// Play a cartridge, then print its debug log and the final registers. A machine that
/// stops still writes every output.
fn run(options: &Options) -> Result<(), String> {
    let path = options.path;
    let rom = std::fs::read(path).map_err(|error| format!("{path}: {error}"))?;
    let mut machine = Machine::new(Cart::load(rom).map_err(|error| format!("{path}: {error}"))?);
    if let Some(path) = options.save_in {
        machine.load_save(&read_save(path)?);
    }
    machine.set_pad(0, Some(0));
    let script = read_script(options)?;
    let mut sound = Vec::new();
    let result = (0..options.frames).try_for_each(|frame| {
        script.apply(frame, &mut machine);
        let result = machine.run_frames(1);
        let new = machine.take_samples();
        if options.wav.is_some() {
            sound.extend(new);
        }
        result
    });
    println!("{}", String::from_utf8_lossy(machine.log()));
    if let Some(path) = options.png {
        write_png(path, machine.picture())?;
    }
    if let Some(path) = options.wav {
        write_wav(path, &sound)?;
    }
    if let Some(path) = options.save_out {
        std::fs::write(path, machine.save()).map_err(|error| format!("{path}: {error}"))?;
    }
    result.map_err(|report| {
        let map = std::fs::read_to_string(Path::new(path).with_extension("map")).ok();
        let source = map.and_then(|text| Map::parse(&text)?.describe(report.cpu.bank, report.cpu.pc));
        format!("{report}{}", source.map_or(String::new(), |source| format!("\nsource: {source}")))
    })?;
    println!("{}", machine.cpu);
    Ok(())
}
