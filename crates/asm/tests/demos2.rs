//! The programs in `games/2` work, and `games/2/README.md` shows what they really print.

use slime_asm::{Map, assemble};
use slime_core2::{Cart, Machine, machine::Sleep};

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

/// Fill a table with the shared routine, and compare it with the same camera worked out in `f64`.
#[test]
fn floors_are_where_the_camera_sees_them() {
    // Column, row, height, distance, heading and tilt.
    let cameras = [
        (100.0, 100.0, 60.0, 1800.0, 0x0000, 0x0680),
        (-900.0, 2500.0, 38.0, 1800.0, 0x4000, 0x0500),
        (0.0, 0.0, 82.0, 900.0, 0xB123, 0x0800),
        (300.0, -40.0, -100.0, 1800.0, 0x2345, 0x0680), // a ceiling
        (10.0, 20.0, 50.0, 1000.0, 0x7777, 0x3000),     // nearly straight down
        (10.0, 20.0, 50.0, 1000.0, 0x7777, 0xD000),     // nearly straight up
        (10.0, 20.0, 0.0, 1000.0, 0x7777, 0x0400),      // on the floor itself
    ];
    let folder = format!("{}/../../games/2", env!("CARGO_MANIFEST_DIR"));
    for camera @ (x, y, height, far, heading, tilt) in cameras {
        let program = format!(
            "        .console 2
        .title \"Floor\"
        .id    \"floor\"
        .reset start
        .include \"shared/floor.asm\"
        .var table, SCREEN_HEIGHT * LINE_RECORD_SIZE
        .var shown, 4
start:  movf p0, #{x:.1}
        stp  [floor_x], p0
        movf p0, #{y:.1}
        stp  [floor_y], p0
        movf p0, #{height:.1}
        stp  [floor_height], p0
        movf p0, #{far:.1}
        stp  [floor_far], p0
        mov  r0, #{heading}
        stw  [floor_heading], r0
        mov  r0, #{tilt}
        stw  [floor_tilt], r0
        movp p0, #table
        call fill_floor
        stp  [shown], p0
@loop:  vsync
        jmp  @loop
"
        );
        let output = assemble("games/2/test.asm", &|path: &str| match path.strip_prefix("games/2/") {
            Some("test.asm") => Ok(program.clone().into_bytes()),
            Some(shared) => std::fs::read(format!("{folder}/{shared}")).map_err(|error| error.to_string()),
            None => Err(format!("unexpected file {path}")),
        })
        .unwrap_or_else(|errors| panic!("{}", errors.iter().map(ToString::to_string).collect::<Vec<_>>().join("\n")));
        let mut machine = Machine::new(Cart::load(output.rom).unwrap());
        machine.run_frames(1).unwrap_or_else(|report| panic!("{camera:?}: {report}"));
        let long =
            |address: u32| i32::from_le_bytes(std::array::from_fn(|i| machine.peek(address + i as u32).unwrap()));
        let table = output.map.variable("table").unwrap();
        let shown = long(output.map.variable("shown").unwrap());

        let turn = std::f64::consts::TAU / 65536.0;
        let (sin, cos) = (f64::from(heading) * turn).sin_cos();
        let (sin_tilt, cos_tilt) = (f64::from(tilt) * turn).sin_cos();
        let mut visible = Vec::new();
        for line in 0..240 {
            let below = f64::from(line) - 119.5;
            let scale = height / (220.0 * sin_tilt + below * cos_tilt);
            if scale <= 0.0 || scale > far / 220.0 {
                continue;
            }
            visible.push(line);
            let ahead = scale * (220.0 * cos_tilt - below * sin_tilt);
            let expected = [
                x + ahead * sin - 159.5 * scale * cos,
                y - ahead * cos - 159.5 * scale * sin,
                scale * cos,
                scale * sin,
            ];
            for (field, expected) in expected.into_iter().enumerate() {
                let found = f64::from(long(table + line as u32 * 16 + field as u32 * 4)) / 65536.0;
                // Far lines are the least exact, because their scale grows quickly.
                let close = (expected.abs() + far) / 100_000.0;
                assert!(
                    (found - expected).abs() < close,
                    "{camera:?} line {line} field {field}: {found}, not {expected}"
                );
            }
        }
        let first = visible.first().copied().unwrap_or(0);
        let end = visible.last().map_or(0, |last| last + 1);
        assert_eq!((shown & 0xFFFF, shown >> 16), (first, end), "{camera:?}");
        assert_eq!(visible.len() as i32, end - first, "{camera:?}: no gaps");
    }
}

/// The land takes a while to make. After that, each frame must be ready before its picture starts.
#[test]
fn islands_is_ready_for_every_picture() {
    let (mut machine, map) = run("islands", 150);
    let time = map.variable("time").unwrap();
    let frames_flown =
        |machine: &Machine| u16::from_le_bytes([machine.peek(time).unwrap(), machine.peek(time + 1).unwrap()]);
    let before = frames_flown(&machine);
    assert!(before > 0, "it should be flying by now");
    for frame in 1..=1100 {
        // This runs up to the start of line 0.
        machine.run_frames(1).unwrap_or_else(|report| panic!("islands: {report}"));
        assert_eq!(machine.cpu.sleep, Sleep::UntilVblank, "frame {frame} is not ready in time");
        assert_eq!(frames_flown(&machine), before + frame);
    }
}

/// Once around the slime, with every picture in time.
#[test]
fn the_chrome_demo_never_drops_a_picture() {
    let (machine, map) = run("chrome", 1700);
    let word = |name: &str| {
        let address = map.variable(name).unwrap();
        u16::from_le_bytes([machine.peek(address).unwrap(), machine.peek(address + 1).unwrap()])
    };
    assert_eq!((word("scene_skipped"), word("time")), (0, 1700));
    let longest = word("scene_longest");
    assert!((200..=310).contains(&longest), "the longest list took {longest} lines of 320");
}

/// The triangle is 6 wide and 6 high, 10 away, and a zoom of 240 makes that 144 pixels.
#[test]
fn the_first_scene_in_the_spec_draws_a_red_triangle() {
    let spec = include_str!("../../../docs/2/SPEC.md");
    let example = spec.split("```").find(|block| block.contains("Draw a red triangle")).unwrap();
    let program = format!(
        "        .console 2
        .title \"Red\"
        .id    \"red\"
        .reset start
start:  call draw_red
@loop:  vsync
        jmp  @loop
{}",
        example.strip_prefix("asm\n").unwrap()
    );
    let output = assemble("red.asm", &|_: &str| Ok(program.clone().into_bytes())).unwrap();
    let mut machine = Machine::new(Cart::load(output.rom).unwrap());
    machine.run_frames(2).unwrap();
    let pixel = |x: u32, y: u32| {
        let address = 0x90_0000 + (y * 320 + x) * 2;
        u16::from_le_bytes([machine.peek(address).unwrap(), machine.peek(address + 1).unwrap()])
    };
    let red = |x: u32, y: u32| pixel(x, y) == 0x801F;
    let lines: Vec<usize> = (0..240).map(|y| (0..320).filter(|x| red(*x, y)).count()).collect();
    // Line 48 has the tip, which is too narrow to cover the middle of a pixel.
    assert_eq!(lines.iter().position(|line| *line > 0), Some(49));
    assert_eq!(lines.iter().rposition(|line| *line > 0), Some(191));
    assert_eq!((red(88, 191), red(231, 191), lines[191]), (true, true, 144));
    let area = lines.iter().sum::<usize>();
    assert!((10_296..=10_440).contains(&area), "half of 144 × 144 is 10,368, not {area}");
}
