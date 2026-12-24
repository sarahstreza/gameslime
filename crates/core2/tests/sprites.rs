//! Sprites, checked by hand and against a second, slower drawing of the spec's formulas.

mod common;
use common::{Data, boot, colors, draw, get, pixel, poke, rgb, rom, set, set_long, try_set};
use slime_core2::video::{HEIGHT, WIDTH};
use slime_core2::{Machine, SpriteError, Stop, VideoError};

const SPRITES: u32 = 0xD0_0000;
const PALETTES: u32 = 0xD0_4000;
const VIDEO: u32 = 0x90_0000;
const LAYERS: u32 = 0xFF_0100;
const SPRITES_LOST: u32 = 0xFF_0014;

// Offsets in a record.
const X: u32 = 0;
const Y: u32 = 2;
const IMAGE: u32 = 4;
const WIDTH_AT: u32 = 8;
const HEIGHT_AT: u32 = 10;
const MODE: u32 = 12;
const PALETTE: u32 = 14;
const ANGLE: u32 = 16;
const SCALE_X: u32 = 18;
const SCALE_Y: u32 = 20;
const SHEAR: u32 = 22;
const ALPHA: u32 = 24;
const USER: u32 = 26;

const INDEXED: u16 = 2;
const DIRECT: u16 = 3;
const TRANSFORM: u16 = 8;
const MIX: u16 = 32;
const ADD: u16 = 64;
const SUBTRACT: u16 = 96;
const FLIP_X: u16 = 0x100;
const FLIP_Y: u16 = 0x200;
const LAYER1: u16 = 0x400;
const LAYER2: u16 = 0x800;
const LAYER3: u16 = 0xC00;
const CUT: u16 = 0x1000;

fn at(number: u32, field: u32) -> u32 {
    SPRITES + number * 32 + field
}

fn put(m: &mut Machine, number: u32, fields: &[(u32, u16)]) {
    for (field, value) in fields {
        poke(m, at(number, *field), &value.to_le_bytes());
    }
}

/// Sprite `number` with the direct image of 4×3 pixels at the start of video RAM.
fn small(m: &mut Machine, number: u32, x: i16, y: i16, mode: u16) {
    let [low, high] = [VIDEO as u16, (VIDEO >> 16) as u16];
    put(m, number, &[(X, x as u16), (Y, y as u16), (IMAGE, low), (IMAGE + 2, high)]);
    put(m, number, &[(WIDTH_AT, 4), (HEIGHT_AT, 3), (MODE, mode)]);
}

/// A machine whose video RAM starts with 4×3 pixels: red = 1 + column, green = 1 + row.
fn with_image() -> Machine {
    let mut m = boot(rom(&[]));
    let pixels: Vec<u16> = (0..12).map(|i| rgb(1 + i % 4, 1 + i / 4, 0)).collect();
    colors(&mut m, VIDEO, &pixels);
    m
}

/// The columns and rows of the image that part of the screen shows, as `12` for column 1, row 2.
/// A dot is the backdrop.
fn shown(m: &mut Machine, left: usize, top: usize, width: usize, height: usize) -> Vec<String> {
    draw(m).unwrap_or_else(|report| panic!("{report}"));
    let name = |x, y| match pixel(m, x, y) {
        0x8000 => " .".to_string(),
        color => format!("{}{}", (color & 31) - 1, (color >> 5 & 31) - 1),
    };
    (top..top + height).map(|y| (left..left + width).map(|x| name(x, y)).collect::<Vec<_>>().join(" ")).collect()
}

#[test]
fn moves_flips_and_leaves_the_screen() {
    let mut m = with_image();
    small(&mut m, 7, 2, 1, DIRECT);
    let all = [
        " .  .  .  .  .  .  .",
        " .  . 00 10 20 30  .",
        " .  . 01 11 21 31  .",
        " .  . 02 12 22 32  .",
        " .  .  .  .  .  .  .",
    ];
    assert_eq!(shown(&mut m, 0, 0, 7, 5), all);
    put(&mut m, 7, &[(MODE, DIRECT | FLIP_X)]);
    assert_eq!(shown(&mut m, 2, 1, 4, 3), ["30 20 10 00", "31 21 11 01", "32 22 12 02"]);
    put(&mut m, 7, &[(MODE, DIRECT | FLIP_X | FLIP_Y)]);
    assert_eq!(shown(&mut m, 2, 1, 4, 3), ["32 22 12 02", "31 21 11 01", "30 20 10 00"]);
    // Over each corner of the screen.
    small(&mut m, 7, -3, -1, DIRECT);
    assert_eq!(shown(&mut m, 0, 0, 2, 3), ["31  .", "32  .", " .  ."]);
    small(&mut m, 7, 318, 238, DIRECT);
    assert_eq!(shown(&mut m, 317, 237, 3, 3), [" .  .  .", " . 00 10", " . 01 11"]);
    for (x, y) in [(-4, 0), (320, 0), (0, -3), (0, 240), (i16::MIN, 0), (i16::MAX, i16::MAX)] {
        small(&mut m, 7, x, y, DIRECT);
        draw(&mut m).unwrap();
        assert!(m.picture().as_chunks().0.iter().all(|color| *color == [0, 0, 0, 255]), "{x} {y}");
    }
}

#[test]
fn turns_scales_and_shears_about_its_middle() {
    let mut m = with_image();
    let transform = |m: &mut Machine, angle: u16, x: i16, y: i16, shear: i16| {
        small(m, 0, 10, 10, DIRECT | TRANSFORM);
        put(m, 0, &[(ANGLE, angle), (SCALE_X, x as u16), (SCALE_Y, y as u16), (SHEAR, shear as u16)]);
    };
    // Actual size is the same as no transform.
    transform(&mut m, 0, 256, 256, 0);
    assert_eq!(shown(&mut m, 9, 10, 6, 3), [" . 00 10 20 30  .", " . 01 11 21 31  .", " . 02 12 22 32  ."]);
    // Half a turn, in two ways. The second flips the flips back.
    transform(&mut m, 0x8000, 256, 256, 0);
    assert_eq!(shown(&mut m, 10, 10, 4, 3), ["32 22 12 02", "31 21 11 01", "30 20 10 00"]);
    transform(&mut m, 0x8000, -256, -256, 0);
    assert_eq!(shown(&mut m, 10, 10, 4, 3), ["00 10 20 30", "01 11 21 31", "02 12 22 32"]);
    // Double across: columns 8 to 15, about the middle, which is at 12.
    transform(&mut m, 0, 512, 256, 0);
    assert_eq!(shown(&mut m, 7, 11, 10, 1), [" . 01 01 11 11 21 21 31 31  ."]);
    // A row right for each one down, about the middle row.
    transform(&mut m, 0, 256, 256, 256);
    assert_eq!(shown(&mut m, 8, 10, 7, 3), [" . 00 10 20 30  .  .", " .  . 01 11 21 31  .", " .  .  . 02 12 22 32"]);
    // Scaled to nothing.
    transform(&mut m, 0, 0, 256, 0);
    assert_eq!(shown(&mut m, 12, 11, 1, 1), [" ."]);
}

#[test]
fn indexes_use_palettes_and_offsets() {
    let mut m = boot(rom(&[]));
    poke(&mut m, VIDEO + 1, &[0, 1, 255]); // indexed pixels can be at any address
    colors(&mut m, PALETTES + 5 * 512 + 2 * 2, &[rgb(9, 9, 9)]);
    colors(&mut m, PALETTES + 5 * 512 + 11 * 2, &[rgb(1, 2, 3)]);
    colors(&mut m, PALETTES + 5 * 512 + 9 * 2, &[rgb(4, 5, 6)]);
    small(&mut m, 0, 0, 0, INDEXED);
    put(&mut m, 0, &[(IMAGE, 1), (WIDTH_AT, 3), (HEIGHT_AT, 1), (PALETTE, 5 << 8 | 10)]);
    draw(&mut m).unwrap();
    // Index 0 is clear, 1 becomes 11, and 255 wraps to 9.
    assert_eq!([0, 1, 2].map(|x| pixel(&m, x, 0)), [0x8000, rgb(1, 2, 3), rgb(4, 5, 6)]);
}

#[test]
fn draws_above_its_layer_and_higher_numbers_in_front() {
    let mut m = boot(rom(&[]));
    // One image of one pixel for each of three colors, and one for a layer.
    let [red, green, blue, white] = [rgb(31, 0, 0), rgb(0, 31, 0), rgb(0, 0, 31), rgb(31, 31, 31)];
    colors(&mut m, VIDEO, &[red, green, blue, white]);
    let dot = |m: &mut Machine, number: u32, image: u16, mode: u16| {
        small(m, number, 0, 0, DIRECT | mode);
        put(m, number, &[(IMAGE, image * 2), (WIDTH_AT, 1), (HEIGHT_AT, 1)]);
    };
    let top = |m: &mut Machine| {
        draw(m).unwrap();
        pixel(m, 0, 0)
    };
    dot(&mut m, 3, 0, 0);
    dot(&mut m, 4, 1, 0);
    assert_eq!(top(&mut m), green, "4 is in front of 3");
    dot(&mut m, 3, 0, LAYER1);
    assert_eq!(top(&mut m), red, "a higher layer comes first, even one that is off");
    // Layer 2 is one white pixel.
    set_long(&mut m, LAYERS + 0x80 + 4, VIDEO + 6);
    set_long(&mut m, LAYERS + 0x80 + 12, 0x1_0001);
    set(&mut m, LAYERS + 0x80, DIRECT);
    assert_eq!(top(&mut m), white);
    dot(&mut m, 5, 2, LAYER2);
    assert_eq!(top(&mut m), blue, "just above its layer");
    dot(&mut m, 511, 1, LAYER3);
    assert_eq!(top(&mut m), green, "the last sprite");
    // Blended with what is there, which is blue.
    dot(&mut m, 511, 1, LAYER3 | ADD);
    put(&mut m, 511, &[(ALPHA, 256)]);
    assert_eq!(top(&mut m), rgb(0, 31, 31));
    dot(&mut m, 511, 2, LAYER3 | SUBTRACT);
    put(&mut m, 511, &[(ALPHA, 128)]);
    assert_eq!(top(&mut m), rgb(0, 0, 15));
    dot(&mut m, 511, 1, LAYER3 | MIX);
    assert_eq!(top(&mut m), rgb(0, 16, 16));
}

#[test]
fn can_be_cut_as_its_layer_is() {
    let mut m = with_image();
    small(&mut m, 0, 2, 1, DIRECT | LAYER1);
    small(&mut m, 1, 2, 5, DIRECT | LAYER1 | CUT);
    // Layer 1 is off, but its cuts count.
    set(&mut m, LAYERS + 0x40 + 42, 3);
    set(&mut m, LAYERS + 0x40 + 46, 320 - 5);
    set(&mut m, LAYERS + 0x40 + 48, 240 - 7);
    let expected =
        ["00 10 20 30", "01 11 21 31", "02 12 22 32", " .  .  .  .", " . 10 20  .", " . 11 21  .", " .  .  .  ."];
    assert_eq!(shown(&mut m, 2, 1, 4, 7), expected);
}

#[test]
fn changes_show_on_the_next_line() {
    // Move the sprite 10 to the right during line 1.
    let mut m = with_image();
    small(&mut m, 0, 0, 0, DIRECT);
    draw(&mut m).unwrap();
    while m.line() != 1 {
        get(&mut m, 0xFF_0000);
    }
    set(&mut m, at(0, X), 10);
    while m.line() != 240 {
        get(&mut m, 0xFF_0000);
    }
    assert_eq!([pixel(&m, 0, 1), pixel(&m, 10, 1)], [rgb(1, 2, 0), 0x8000]);
    assert_eq!([pixel(&m, 0, 2), pixel(&m, 10, 2)], [0x8000, rgb(1, 3, 0)]);
}

#[test]
fn a_full_line_keeps_the_sprites_in_front() {
    let mut m = boot(rom(&[]));
    colors(&mut m, VIDEO, &[rgb(1, 1, 1); 256]);
    // 256 pixels each on line 9, so 32 of them fill it. Number 100 has one more line.
    let wide = |m: &mut Machine, number: u32, y: i16, height: u16| {
        small(m, number, 0, y, DIRECT);
        put(m, number, &[(WIDTH_AT, 256), (HEIGHT_AT, height)]);
    };
    for number in 100..132 {
        wide(&mut m, number, 9, 1);
    }
    let lost = |m: &mut Machine| {
        draw(m).unwrap();
        get(m, SPRITES_LOST)
    };
    assert_eq!(lost(&mut m), 0);
    // Two more: a single pixel is too much, and the one behind it goes too.
    let dot = |m: &mut Machine, number: u32, x: i16| {
        small(m, number, x, 9, DIRECT);
        put(m, number, &[(WIDTH_AT, 1), (HEIGHT_AT, 1)]);
    };
    colors(&mut m, VIDEO + 512, &[rgb(31, 0, 0)]);
    dot(&mut m, 5, 300);
    dot(&mut m, 6, 301);
    assert_eq!(lost(&mut m), 2);
    assert_eq!([300, 301].map(|x| pixel(&m, x, 9)), [0x8000; 2]);
    // Off the screen, they cover nothing.
    dot(&mut m, 5, 320);
    assert_eq!(lost(&mut m), 1);
    // In front, the dot is kept, and two wide ones do not fit.
    dot(&mut m, 6, 320);
    dot(&mut m, 200, 300);
    assert_eq!(lost(&mut m), 1, "only the one that is farthest back, number 100");
    assert_eq!(pixel(&m, 300, 9), rgb(1, 1, 1));
    // Pixels off the screen are free, and so are cut ones.
    for number in 100..132 {
        put(&mut m, number, &[(X, 300)]);
    }
    assert_eq!(lost(&mut m), 0);
    // Each sprite counts once, however many lines it misses.
    for number in 100..132 {
        wide(&mut m, number, 9, 1);
    }
    colors(&mut m, VIDEO, &vec![rgb(1, 1, 1); 256 * 5]);
    for number in 100..133 {
        wide(&mut m, number, 9, 5);
    }
    assert_eq!(lost(&mut m), 2, "numbers 100 and 101 on line 9, and 100 on the others");
    let error = try_set(&mut m, SPRITES_LOST, 0).unwrap_err();
    assert_eq!(error.reason, Stop::ReadOnly(SPRITES_LOST));
}

#[test]
fn records_that_make_no_sense_stop_the_machine() {
    let high = |address: u32| (address >> 16) as u16;
    for (fields, problem) in [
        (vec![(MODE, 1)], SpriteError::Mode(1)),
        (vec![(MODE, DIRECT | 4)], SpriteError::Mode(7)),
        (vec![(MODE, DIRECT | 16)], SpriteError::Mode(19)),
        (vec![(MODE, DIRECT | 0x80)], SpriteError::Mode(0x83)),
        (vec![(MODE, DIRECT | 0x2000)], SpriteError::Mode(0x2003)),
        (vec![(PALETTE, 0x1000)], SpriteError::Palette(0x1000)),
        (vec![(ALPHA, 257)], SpriteError::Alpha(257)),
        (vec![(WIDTH_AT, 0)], SpriteError::Size { width: 0, height: 3 }),
        (vec![(WIDTH_AT, 257)], SpriteError::Size { width: 257, height: 3 }),
        (vec![(HEIGHT_AT, 0)], SpriteError::Size { width: 4, height: 0 }),
        (vec![(HEIGHT_AT, 257)], SpriteError::Size { width: 4, height: 257 }),
        (vec![(IMAGE, 1)], SpriteError::Odd(VIDEO + 1)),
        (vec![(IMAGE + 2, high(0x80_0000))], SpriteError::Range { address: 0x80_0000, size: 24 }),
        (vec![(IMAGE, 0xFFEA), (IMAGE + 2, high(0xAF_0000))], SpriteError::Range { address: 0xAF_FFEA, size: 24 }),
        (
            vec![(MODE, INDEXED), (IMAGE, 0xFFF5), (IMAGE + 2, high(0xAF_0000))],
            SpriteError::Range { address: 0xAF_FFF5, size: 12 },
        ),
        (vec![(IMAGE + 2, 0xFFFF)], SpriteError::Range { address: 0xFFFF_0000, size: 24 }),
    ] {
        let mut m = with_image();
        // Far from the screen, because a mistake there is one too.
        small(&mut m, 300, 5000, 5000, DIRECT);
        draw(&mut m).unwrap();
        put(&mut m, 300, &fields);
        let expected = Stop::Video(VideoError::Sprite { number: 300, problem });
        assert_eq!(draw(&mut m).unwrap_err().reason, expected);
    }
    // The last bytes of video RAM are fine, and nothing is checked in a sprite that is off.
    let mut m = with_image();
    small(&mut m, 0, 0, 0, INDEXED);
    put(&mut m, 0, &[(IMAGE, 0xFFF4), (IMAGE + 2, high(0xAF_0000))]);
    put(&mut m, 1, &[(MODE, 0xFFFC), (PALETTE, 0xFFFF), (ALPHA, 999)]);
    draw(&mut m).unwrap();
}

/// What the spec says a sprite shows at a pixel of the screen, worked out from its formulas.
fn by_the_spec(m: &Machine, words: &[u16; 16], (x, y): (i128, i128)) -> u16 {
    let word = |offset: u32| words[offset as usize / 2];
    let signed = |offset: u32| i128::from(word(offset) as i16);
    let byte = |address: i128| u16::from(m.peek(address as u32).unwrap());
    let color = |address: i128| byte(address) | byte(address + 1) << 8;
    let mode = word(MODE);
    let (width, height) = (i128::from(word(WIDTH_AT)), i128::from(word(HEIGHT_AT)));
    let (du, ru, dv, rv) = if mode & TRANSFORM != 0 {
        let turn = f64::from(word(ANGLE)) / 65_536.0 * std::f64::consts::TAU;
        let whole = |value: f64| (value * f64::from(1 << 30)).round() as i128;
        let (s, c) = (whole(turn.sin()), whole(turn.cos()));
        let (scale_x, scale_y, shear) = (signed(SCALE_X) * 16_384, signed(SCALE_Y) * 16_384, signed(SHEAR));
        if scale_x == 0 || scale_y == 0 {
            return 0;
        }
        ((c * 256 + s * shear) / scale_x, (s * 256 - c * shear) / scale_x, -s * 256 / scale_y, c * 256 / scale_y)
    } else {
        (65_536, 0, 0, 65_536)
    };
    let (h, k) = (2 * (x - signed(X)) + 1 - width, 2 * (y - signed(Y)) + 1 - height);
    let u = (width * 65_536 + h * du + k * ru).div_euclid(2);
    let v = (height * 65_536 + h * dv + k * rv).div_euclid(2);
    let (mut column, mut row) = (u.div_euclid(65_536), v.div_euclid(65_536));
    if column < 0 || column >= width || row < 0 || row >= height {
        return 0;
    }
    if mode & FLIP_X != 0 {
        column = width - 1 - column;
    }
    if mode & FLIP_Y != 0 {
        row = height - 1 - row;
    }
    let place = row * width + column;
    let image = i128::from(word(IMAGE)) + i128::from(word(IMAGE + 2)) * 65_536;
    if mode & 3 == DIRECT {
        return color(image + place * 2);
    }
    let index = byte(image + place);
    let (palette, offset) = (i128::from(word(PALETTE) >> 8), word(PALETTE) & 0xFF);
    if index == 0 { 0 } else { color(0xD0_4000 + palette * 512 + i128::from((index + offset) % 256) * 2) }
}

#[test]
fn random_sprites_match_the_formulas_in_the_spec() {
    let mut data = Data(5);
    let mut m = boot(rom(&[]));
    for (address, size) in [(VIDEO, 0x4_0000), (PALETTES, 0x2000)] {
        let noise: Vec<u8> = (0..size).map(|_| data.word() as u8).collect();
        poke(&mut m, address, &noise);
    }
    let mut covered = 0;
    for case in 0..100 {
        // Several at once, each with a part of the screen's middle.
        let sprites: Vec<[u16; 16]> = (0..12)
            .map(|_| {
                let mut words = [0; 16];
                let mut put = |offset: u32, value: u16| words[offset as usize / 2] = value;
                put(X, (data.below(500) as i16 - 100) as u16);
                put(Y, (data.below(400) as i16 - 100) as u16);
                let image = VIDEO + data.below(0x1000) as u32 * 2;
                put(IMAGE, image as u16);
                put(IMAGE + 2, (image >> 16) as u16);
                put(WIDTH_AT, 1 + data.below(256) as u16);
                put(HEIGHT_AT, 1 + data.below(256) as u16);
                let flags = data.word() & (TRANSFORM | FLIP_X | FLIP_Y | LAYER3);
                put(MODE, (INDEXED + data.below(2) as u16) | flags);
                put(PALETTE, data.word() & 0x0FFF);
                put(ANGLE, if data.below(4) == 0 { data.word() & 0xC000 } else { data.word() });
                for field in [SCALE_X, SCALE_Y] {
                    // Mostly near actual size, and at times anything.
                    let near = (data.below(1024) as i16 - 200) as u16;
                    put(field, if data.below(4) == 0 { data.word() } else { near });
                }
                put(SHEAR, if data.below(4) == 0 { data.word() } else { (data.below(600) as i16 - 300) as u16 });
                put(USER, data.word());
                words
            })
            .collect();
        for (number, words) in (0..).zip(&sprites) {
            for (word, value) in (0..).zip(words) {
                set(&mut m, at(number * 40, word * 2), *value);
            }
        }
        draw(&mut m).unwrap_or_else(|report| panic!("{report}"));
        for _ in 0..1500 {
            let (x, y) = (data.below(WIDTH as u64) as usize, data.below(HEIGHT as u64) as usize);
            // From the front: by layer, and then by number.
            let mut order: Vec<_> = sprites.iter().enumerate().collect();
            order.sort_by_key(|(number, words)| (words[MODE as usize / 2] & LAYER3, *number));
            let color = order.iter().rev().map(|(_, words)| by_the_spec(&m, words, (x as i128, y as i128)));
            let color = color.into_iter().find(|color| *color >= 0x8000);
            covered += usize::from(color.is_some());
            assert_eq!(pixel(&m, x, y), color.unwrap_or(0x8000), "case {case}, x {x}, y {y}: {sprites:04X?}");
        }
    }
    assert!(covered > 50_000, "only {covered} pixels were in a sprite");
}
