//! The `slime` command: builds cartridges, and plays them without a browser.

use slime_asm::Map;
use slime_core::{Cart, Machine};
use std::path::Path;
use std::process::ExitCode;

const USAGE: &str = "usage:
  slime asm <game.asm>                          write game.slime and game.map
  slime run <game.slime> [--frames <count>]     play, then print the debug log and registers";

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    let result = match args[..] {
        ["asm", path] => asm(path),
        ["run", path] => run(path, "60"),
        ["run", path, "--frames", frames] | ["run", "--frames", frames, path] => run(path, frames),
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

/// Play a cartridge, then print its debug log and the final registers.
fn run(path: &str, frames: &str) -> Result<(), String> {
    let frames = frames.parse().map_err(|_| format!("`{frames}` is not a number of frames"))?;
    let rom = std::fs::read(path).map_err(|error| format!("{path}: {error}"))?;
    let mut machine = Machine::new(Cart::load(rom).map_err(|error| format!("{path}: {error}"))?);
    let result = machine.run_frames(frames);
    println!("{}", String::from_utf8_lossy(machine.log()));
    result.map_err(|report| {
        let map = std::fs::read_to_string(Path::new(path).with_extension("map")).ok();
        let source = map.and_then(|text| Map::parse(&text)?.describe(report.cpu.bank, report.cpu.pc));
        format!("{report}{}", source.map_or(String::new(), |source| format!("\nsource: {source}")))
    })?;
    println!("{}", machine.cpu);
    Ok(())
}
