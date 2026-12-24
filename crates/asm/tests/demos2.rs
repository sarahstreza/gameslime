//! The programs in `games/2` work, and `games/2/README.md` shows what they really print.

use slime_asm::{Map, assemble};
use slime_core2::{Cart, Machine};

/// Assemble a program and run it for some frames.
fn run(name: &str, frames: u64) -> (Machine, Map) {
    let path = format!("{}/../../games/2/{name}.asm", env!("CARGO_MANIFEST_DIR"));
    let output = assemble(&path, &|path: &str| std::fs::read(path).map_err(|error| error.to_string()))
        .unwrap_or_else(|errors| panic!("{}", errors.iter().map(ToString::to_string).collect::<Vec<_>>().join("\n")));
    let mut machine = Machine::new(Cart::load(output.rom).unwrap());
    machine.run_frames(frames).unwrap_or_else(|report| panic!("{name}: {report}"));
    (machine, output.map)
}

/// The log without spaces at the ends of lines.
fn log(machine: &Machine) -> String {
    let text = std::str::from_utf8(machine.log()).unwrap();
    text.lines().map(|line| line.trim_end().to_string() + "\n").collect()
}

#[test]
fn the_readme_shows_what_the_programs_print() {
    let readme = include_str!("../../../games/2/README.md");
    let mut pictures = 0;
    for (name, frames, last_line) in [
        ("balls", 500, " bumps between balls"),
        ("donut", 200, "8 pictures in 47 frames at 60 per second"),
        ("knot", 120, "1000 points turned and placed in 147 lines, of the 320 in a frame"),
        ("mandelbrot", 60, "13 frames at 60 per second"),
    ] {
        let log = log(&run(name, frames).0);
        assert!(log.trim_end().ends_with(last_line), "{name}: {log}");
        let section = readme.split("\n## `").find(|section| section.starts_with(name)).unwrap();
        for picture in section.split("```text\n").skip(1) {
            let picture = picture.split("```").next().unwrap();
            assert!(log.contains(picture), "{name} does not print this picture:\n{picture}\nbut:\n{log}");
            pictures += 1;
        }
    }
    assert_eq!(pictures, 5);
}

/// Check the physics itself once a second for 20 seconds.
#[test]
fn balls_stay_in_the_room_and_come_to_rest() {
    const BALLS: u32 = 20;
    let (mut machine, map) = run("balls", 0);
    let balls = map.variable("balls").unwrap();
    let mut energies = Vec::new();
    for _ in 0..20 {
        machine.run_frames(60).unwrap();
        let number = |ball: u32, field: u32| {
            let address = balls + ball * 32 + field * 4;
            f32::from_le_bytes(std::array::from_fn(|i| machine.peek(address + i as u32).unwrap()))
        };
        let mut energy = 0.0;
        for ball in 0..BALLS {
            let [x, y, z, across, up, away, radius, lightness] =
                std::array::from_fn(|field| number(ball, field as u32));
            assert!([0.7, 0.5, 0.35].contains(&radius));
            let height = y + 2.0;
            energy += ((across * across + up * up + away * away) / 2.0 + height * 5.0 / 3600.0) / lightness;
            for place in [x, y, z] {
                // Balls push each other after the walls had their turn, so one may be a little way in.
                assert!(place.abs() + radius < 2.2, "ball {ball} is at {x} {y} {z}");
            }
        }
        energies.push(energy);
    }
    assert!(energies[19] < energies[0] / 1.5, "the balls should slow down: {energies:?}");
    assert!(energies[19] > energies[10] * 0.8, "and then stay where they are: {energies:?}");
}
