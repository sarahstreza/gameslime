//! Assembles the BIOS of Slime Station 1, which is part of the machine as its ROM.

use std::path::Path;
use std::{env, fs};

const BIOS: &str = "games/station/bios/bios.asm";

fn main() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../..");
    let read = |path: &str| {
        println!("cargo::rerun-if-changed={path}");
        fs::read(path).map_err(|error| error.to_string())
    };
    let source = root.join(BIOS);
    let output = slime_asm::assemble(source.to_str().expect("the path is UTF-8"), &read)
        .unwrap_or_else(|errors| panic!("{}", errors.iter().map(ToString::to_string).collect::<Vec<_>>().join("\n")));
    let to = Path::new(&env::var_os("OUT_DIR").expect("cargo sets it")).join("bios.slime");
    fs::write(&to, output.rom).unwrap_or_else(|error| panic!("{}: {error}", to.display()));
}
