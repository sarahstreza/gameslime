//! The `slime` command: plays cartridges without a browser.

use slime_core::{Cart, Machine};
use std::process::ExitCode;

const USAGE: &str = "usage: slime run <game.slime> [--frames <count>]";

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    let result = match args[..] {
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

/// Play a cartridge, then print its debug log and the final registers.
fn run(path: &str, frames: &str) -> Result<(), String> {
    let frames = frames.parse().map_err(|_| format!("`{frames}` is not a number of frames"))?;
    let rom = std::fs::read(path).map_err(|error| format!("{path}: {error}"))?;
    let mut machine = Machine::new(Cart::load(rom).map_err(|error| format!("{path}: {error}"))?);
    let result = machine.run_frames(frames);
    println!("{}", String::from_utf8_lossy(machine.log()));
    result.map_err(|report| report.to_string())?;
    println!("{}", machine.cpu);
    Ok(())
}
