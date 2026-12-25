//! `slime disk`: makes disks for Slime Station 1, and moves files on and off them.

use crate::USAGE;
use slime_core2::Device;
use slime_disk::{Disk, Kind, date};
use std::fs;

pub fn run(args: &[&str]) -> Result<(), String> {
    let (args, time) = match args.iter().position(|arg| *arg == "--time") {
        Some(at) => {
            let time = args.get(at + 1).ok_or(format!("`--time` needs a value\n{USAGE}"))?;
            ([&args[..at], &args[at + 2..]].concat(), date::parse(time)?)
        }
        None => (args.to_vec(), 0),
    };
    if let Some(option) = args.iter().find(|arg| arg.starts_with("--")) {
        return Err(format!("there is no option `{option}`\n{USAGE}"));
    }
    match args[..] {
        ["new", file] => new(file, ""),
        ["new", file, name] => new(file, name),
        ["list", file] => list(&open(file)?, ""),
        ["list", file, folder] => list(&open(file)?, folder),
        ["put", file, from, to] => {
            let mut disk = open(file)?;
            let bytes = read(from)?;
            let program = slime_core2::cart::is_program(&bytes);
            disk.write(to, &bytes, program, time)?;
            write(file, disk.image())
        }
        ["get", file, from, to] => write(to, &open(file)?.read(from)?),
        ["remove", file, path] => {
            let mut disk = open(file)?;
            disk.remove(path)?;
            write(file, disk.image())
        }
        ["cartridge", file, program, to] => {
            let start = read(program)?;
            if !slime_core2::cart::is_program(&start) {
                return Err(format!(
                    "{program}: that is no program for Slime Station 1\n  fix: use a `.slime` with `.console 3`"
                ));
            }
            write(to, &open(file)?.onto_cartridge(&start))
        }
        _ => Err(USAGE.into()),
    }
}

pub fn read(path: &str) -> Result<Vec<u8>, String> {
    fs::read(path).map_err(|error| format!("{path}: {error}"))
}

pub fn write(path: &str, bytes: &[u8]) -> Result<(), String> {
    fs::write(path, bytes).map_err(|error| format!("{path}: {error}"))
}

fn open(path: &str) -> Result<Disk, String> {
    Disk::open(read(path)?).map_err(|error| format!("{path}: {error}"))
}

fn new(path: &str, name: &str) -> Result<(), String> {
    if fs::exists(path).is_ok_and(|exists| exists) {
        return Err(format!("{path}: there is a file already\n  fix: remove it first, or use another name"));
    }
    write(path, Disk::new(Device::DISK_SIZE, name)?.image())
}

/// One line for each file and folder, with the folders' contents after them.
fn list(disk: &Disk, folder: &str) -> Result<(), String> {
    for entry in disk.list(folder)? {
        let path = if folder.is_empty() { entry.name } else { format!("{folder}/{}", entry.name) };
        let (size, end) = match entry.kind {
            Kind::File => (entry.size.to_string(), if entry.program { "*" } else { "" }),
            Kind::Folder => (String::new(), "/"),
        };
        println!("{} {size:>10}  {path}{end}", date::to_text(entry.date));
        if entry.kind == Kind::Folder {
            list(disk, &path)?;
        }
    }
    Ok(())
}
