//! The second picture with twice the pixels each way, checked by hand.

mod common;
use common::{boot, colors, draw, poke, rgb, rom, set, set_long};
use slime_core2::Machine;
use slime_core2::video::{HEIGHT, WIDTH};

const COPY: u32 = 0xFF_0010;
const SCENE: u32 = 0xFF_0018;
const RAM: u32 = 0x80_0000;
const RECORD: u32 = 0x80_8000;
const VIDEO: u32 = 0x90_0000;
const PICTURE: u32 = 0x92_0000;
const ELSEWHERE: u32 = 0x94_0000;
const SPRITES: u32 = 0xD0_0000;

// Offsets of a layer's registers.
const MODE: u32 = 0;
const IMAGE: u32 = 4;
const SIZE: u32 = 12;
const X: u32 = 18;
const ANGLE: u32 = 28;
const SCALE_X: u32 = 30;
const SCALE_Y: u32 = 32;
const LINES: u32 = 36;
const CUT_LEFT: u32 = 42;

const DIRECT: u16 = 3;
const TRANSFORM: u16 = 8;
const USE_LINES: u16 = 16;

const RED: u16 = 0x801F;
const GREEN: u16 = 0x83E0;
const BACK: u16 = 0xC000;

fn layer(field: u32) -> u32 {
    0xFF_0100 + field
}

/// A machine that draws the second picture, with 4×3 pixels of its own colors at the start of video RAM:
/// red = 1 + column, green = 1 + row.
fn machine() -> Machine {
    let mut m = boot(rom(&[]));
    m.set_sharp(true);
    let pixels: Vec<u16> = (0..12).map(|i| rgb(1 + i % 4, 1 + i / 4, 0)).collect();
    colors(&mut m, VIDEO, &pixels);
    m
}

/// Show an image of a size on layer 0.
fn show(m: &mut Machine, address: u32, [width, height]: [u32; 2], mode: u16) {
    set_long(m, layer(IMAGE), address);
    set_long(m, layer(SIZE), width | height << 16);
    set(m, layer(MODE), mode);
}

fn pixel(m: &Machine, x: usize, y: usize) -> u16 {
    let picture = m.sharp_picture().expect("it was turned on");
    let [r, g, b, a] = picture.as_chunks::<4>().0[y * WIDTH * 2 + x];
    assert_eq!(a, 255);
    rgb(u16::from(r >> 3), u16::from(g >> 3), u16::from(b >> 3))
}

/// The columns and rows of the machine's image that part of the second picture shows, as `12` for column 1,
/// row 2. A dot is the backdrop.
fn shown(m: &mut Machine, left: usize, top: usize, width: usize, height: usize) -> Vec<String> {
    draw(m).unwrap_or_else(|report| panic!("{report}"));
    let name = |x, y| match pixel(m, x, y) {
        0x8000 => " .".to_string(),
        color => format!("{}{}", (color & 31) - 1, (color >> 5 & 31) - 1),
    };
    (top..top + height).map(|y| (left..left + width).map(|x| name(x, y)).collect::<Vec<_>>().join(" ")).collect()
}

fn is_enlarged(m: &Machine) -> bool {
    let (small, large) = (m.picture().as_chunks::<4>().0, m.sharp_picture().unwrap().as_chunks::<4>().0);
    (0..HEIGHT * 2).all(|y| (0..WIDTH * 2).all(|x| large[y * WIDTH * 2 + x] == small[y / 2 * WIDTH + x / 2]))
}

#[test]
fn there_is_none_unless_somebody_wants_one() {
    let mut m = boot(rom(&[]));
    assert!(m.sharp_picture().is_none());
    m.set_sharp(true);
    assert_eq!(m.sharp_picture().unwrap().len(), 640 * 480 * 4);
    assert!(m.switched_on().sharp_picture().is_some());
    m.set_sharp(false);
    assert!(m.sharp_picture().is_none());
}

#[test]
fn what_is_neither_turned_nor_scaled_is_enlarged() {
    let mut m = machine();
    show(&mut m, VIDEO, [4, 3], DIRECT);
    set(&mut m, layer(X), -1i16 as u16);
    set(&mut m, layer(CUT_LEFT), 2);
    draw(&mut m).unwrap();
    assert!(is_enlarged(&m));
    // Another layer that turns makes no difference to it.
    set(&mut m, 0xFF_0140 + MODE, DIRECT | TRANSFORM);
    set_long(&mut m, 0xFF_0140 + IMAGE, VIDEO + 0x100);
    set_long(&mut m, 0xFF_0140 + SIZE, 4 | 4 << 16);
    set(&mut m, 0xFF_0140 + SCALE_X, 256);
    set(&mut m, 0xFF_0140 + SCALE_Y, 256);
    assert_eq!(shown(&mut m, 2, 0, 8, 2), [" .  . 10 10 20 20 30 30"; 2]);
    assert!(is_enlarged(&m));
}

#[test]
fn a_smaller_layer_keeps_all_of_its_pixels() {
    let mut m = machine();
    show(&mut m, VIDEO, [4, 3], DIRECT | TRANSFORM);
    set(&mut m, layer(SCALE_X), 128);
    set(&mut m, layer(SCALE_Y), 128);
    // At half the size, the console shows every second one.
    assert_eq!(shown(&mut m, 0, 0, 5, 4), ["00 10 20 30  .", "01 11 21 31  .", "02 12 22 32  .", " .  .  .  .  ."]);
    // Turned by a quarter, right goes down: the image's left edge is above, and its rows go left.
    set(&mut m, layer(ANGLE), 0x4000);
    set(&mut m, layer(24), 2);
    assert_eq!(
        shown(&mut m, 0, 0, 5, 5),
        [" . 02 01 00  .", " . 12 11 10  .", " . 22 21 20  .", " . 32 31 30  .", " .  .  .  .  ."]
    );
}

#[test]
fn a_sprite_is_worked_out_for_each_pixel() {
    let mut m = machine();
    let sprite = |m: &mut Machine, x: u16, mode: u16, scale: u16| {
        let [low, high] = [VIDEO as u16, (VIDEO >> 16) as u16];
        let record = [x, 0, low, high, 4, 3, mode, 0, 0, scale, scale, 0, 256];
        poke(m, SPRITES, &record.map(u16::to_le_bytes).concat());
    };
    sprite(&mut m, 1, DIRECT, 0);
    assert_eq!(shown(&mut m, 0, 0, 10, 1), [" .  . 00 00 10 10 20 20 30 30"]);
    assert!(is_enlarged(&m));
    // Flipped both ways.
    sprite(&mut m, 1, DIRECT | 0x300, 0);
    assert_eq!(shown(&mut m, 0, 0, 10, 1), [" .  . 32 32 22 22 12 12 02 02"]);
    // Half the size, about the middle at 3 and 1.5. That is 6 and 3 here, so the top is at 1.5.
    sprite(&mut m, 1, DIRECT | TRANSFORM, 128);
    assert_eq!(
        shown(&mut m, 3, 1, 6, 5),
        [" . 00 10 20 30  .", " . 01 11 21 31  .", " . 02 12 22 32  .", " .  .  .  .  .  .", " .  .  .  .  .  .",]
    );
}

#[test]
fn a_line_table_goes_on_between_its_lines_but_not_across_a_cut() {
    let mut m = machine();
    // 64 rows, each with its number.
    let pixels: Vec<u16> = (0..256).map(|i| rgb(1 + i % 4, 0, 0) | (i / 4 % 32) << 5 | (i / 128) << 10).collect();
    colors(&mut m, VIDEO, &pixels);
    // Each line shows a row 2 below the last, and line 4 jumps to row 40.
    for line in 0..HEIGHT as u32 {
        let v = match line {
            0..4 => line * 2,
            _ => 40 + (line - 4) * 2,
        };
        let record = [0x8000, v << 16 | 0x8000, 0x1_0000, 0u32];
        poke(&mut m, RAM + line * 16, &record.map(u32::to_le_bytes).concat());
    }
    set_long(&mut m, layer(LINES), RAM);
    show(&mut m, VIDEO, [4, 64], DIRECT | USE_LINES);
    draw(&mut m).unwrap();
    let row = |y| (pixel(&m, 0, y) >> 5 & 31) + (pixel(&m, 0, y) >> 10 & 1) * 32;
    // A quarter of 2 rows up and down from the middle of row 2, which is row 2.0 and 3.0.
    assert_eq!([2, 3, 4, 5].map(row), [2, 3, 4, 5]);
    // Neither the first line nor those beside the jump go on evenly.
    assert_eq!([0, 1].map(row), [0, 0]);
    assert_eq!([6, 7, 8, 9].map(row), [6, 6, 40, 40]);
    assert_eq!([10, 11, 12, 13].map(row), [42, 43, 44, 45]);
    // Across, it moves by half a pixel.
    assert_eq!([0, 1, 2, 3, 4].map(|x| pixel(&m, x, 2) & 31), [1, 1, 2, 2, 3]);
}

/// Draw a red triangle in a picture of 8×8 pixels. Its corners are at the top left, the top right and the
/// bottom left. `mode` is that of the picture.
fn start_triangle(m: &mut Machine, mode: u16, size: i16) {
    let words = |words: &[u16]| words.iter().flat_map(|word| word.to_le_bytes()).collect::<Vec<_>>();
    let floats = |numbers: &[f32]| numbers.iter().flat_map(|number| number.to_le_bytes()).collect::<Vec<_>>();
    let mut at = RECORD;
    let mut put = |bytes: Vec<u8>| {
        poke(m, at, &bytes);
        at += bytes.len() as u32;
        (at - bytes.len() as u32).to_le_bytes()
    };
    let picture = put([&PICTURE.to_le_bytes()[..], &words(&[8, 8, 8, mode, BACK, 0])].concat());
    // At a distance of 16, a pixel is as large as 1.
    let camera = put([floats(&[0.0; 3]), words(&[0; 4]), floats(&[16.0, 1.0]), words(&[0, 0])].concat());
    let material = put(words(&[0, 0, 0, 0, 0, 0, 0, 0, RED, 0]));
    let mut mesh = [words(&[3, 1, 1, 0]), floats(&[1.0, 0.0])].concat();
    for [x, y] in [[0, 0], [size, 0], [0, -size]] {
        mesh.extend(words(&[x as u16, y as u16, 0, 0, 0, 0, 0, 0xFFFF]));
    }
    mesh.extend(words(&[0, 1, 2, 0]));
    let mesh = put(mesh);
    let place = put([words(&[0; 4]), floats(&[0.0, 0.0, 16.0, 1.0, 1.0, 1.0])].concat());
    let mut list = Vec::new();
    for (code, record, second) in
        [(1, picture, [0; 4]), (2, camera, [0; 4]), (5, material, [0; 4]), (6, mesh, place), (0, [0; 4], [0; 4])]
    {
        list.extend([words(&[code, 1]), record.to_vec(), second.to_vec()].concat());
    }
    let list = put(list);
    set_long(m, SCENE, u32::from_le_bytes(list));
}

/// Part of the second picture: `#` for red, `o` for green and a dot for the picture's own background.
fn triangle(m: &mut Machine, size: usize) -> Vec<String> {
    draw(m).unwrap_or_else(|report| panic!("{report}"));
    let name = |color| match color {
        RED => '#',
        GREEN => 'o',
        BACK => '.',
        _ => '?',
    };
    (0..size).map(|y| (0..size).map(|x| name(pixel(m, x, y))).collect()).collect()
}

/// A side of 4 pixels is 8 here, and each row has one less. A pixel whose middle is on the long side is
/// outside, because that is its right side.
const SHARP: [&str; 8] =
    ["#######.", "######..", "#####...", "####....", "###.....", "##......", "#.......", "........"];

#[test]
fn a_3d_picture_has_finer_edges_until_something_is_written_over_it() {
    let mut m = machine();
    show(&mut m, PICTURE, [8, 8], DIRECT);
    start_triangle(&mut m, 0, 4);
    assert_eq!(triangle(&mut m, 8), SHARP);
    // The console's own picture is as ever.
    let small: Vec<bool> = (0..4).map(|x| common::pixel(&m, x, 0) == RED).collect();
    assert_eq!(small, [true, true, true, false]);

    // One pixel by the CPU, and a row by the copier.
    set(&mut m, PICTURE + 2, GREEN);
    let fill = [3, 1, GREEN, GREEN, 0, (PICTURE >> 16) as u16, 4, 0, 0, 0];
    let fill = fill.map(u16::to_le_bytes).concat();
    poke(&mut m, RECORD, &fill);
    poke(&mut m, RECORD + 8, &(PICTURE + 32).to_le_bytes());
    set_long(&mut m, COPY, RECORD);
    assert_eq!(
        triangle(&mut m, 8),
        ["##oo###.", "##oo##..", "#####...", "####....", "oooo....", "oooo....", "#.......", "........"]
    );

    // Drawn again, it is whole.
    start_triangle(&mut m, 0, 4);
    assert_eq!(triangle(&mut m, 8), SHARP);
}

#[test]
fn a_3d_picture_can_go_on_with_what_was_there() {
    let mut m = machine();
    show(&mut m, PICTURE, [8, 8], DIRECT);
    colors(&mut m, PICTURE, &[GREEN; 64]);
    start_triangle(&mut m, 2, 4);
    assert_eq!(triangle(&mut m, 4), ["####", "####", "####", "####"]);
    assert_eq!(pixel(&m, 7, 0), GREEN);
    assert_eq!(pixel(&m, 6, 0), RED);
    // The smaller triangle is inside the first one, which stays as it was.
    start_triangle(&mut m, 2, 2);
    draw(&mut m).unwrap();
    assert_eq!([(6, 0), (7, 0), (3, 3), (4, 4)].map(|(x, y)| pixel(&m, x, y)), [RED, GREEN, RED, GREEN]);
}

#[test]
fn a_copy_of_a_3d_picture_keeps_its_edges() {
    let mut m = machine();
    start_triangle(&mut m, 0, 4);
    draw(&mut m).unwrap();
    let copy = |m: &mut Machine, mode: u16| {
        let [from, to] = [PICTURE, ELSEWHERE].map(|address| [address as u16, (address >> 16) as u16]);
        let record = [mode, 8, from[0], from[1], to[0], to[1], 16, 0, 16, 16];
        poke(m, RECORD, &record.map(u16::to_le_bytes).concat());
        set_long(m, COPY, RECORD);
    };
    for mode in [0, 2] {
        copy(&mut m, mode);
        show(&mut m, ELSEWHERE, [8, 8], DIRECT);
        assert_eq!(triangle(&mut m, 8), SHARP);
        set(&mut m, ELSEWHERE, GREEN);
        assert_eq!(triangle(&mut m, 1), ["o"]);
    }
    // A direct sprite shows them too, also if it is flipped.
    show(&mut m, ELSEWHERE, [8, 8], 0);
    let [low, high] = [PICTURE as u16, (PICTURE >> 16) as u16];
    let record = [0, 0, low, high, 8, 8, DIRECT | 0x100, 0, 0, 0, 0, 0, 256];
    poke(&mut m, SPRITES, &record.map(u16::to_le_bytes).concat());
    draw(&mut m).unwrap();
    let row: String = (8..16).map(|x| if pixel(&m, x, 0) == RED { '#' } else { '.' }).collect();
    assert_eq!(row, ".#######");
}

#[test]
fn a_save_state_brings_back_the_consoles_own_pixels() {
    let mut m = machine();
    show(&mut m, PICTURE, [8, 8], DIRECT);
    start_triangle(&mut m, 0, 4);
    draw(&mut m).unwrap();
    let mut state = vec![0; m.state_size()];
    m.save_state(&mut state).unwrap();
    let mut other = m.switched_on();
    other.load_state(&state).unwrap();
    m.load_state(&state).unwrap();
    for m in [&mut m, &mut other] {
        draw(m).unwrap();
        assert!(is_enlarged(m));
    }
}
