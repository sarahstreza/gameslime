//! Pictures, checked by hand and against a second, slower drawing of the spec's formulas.

mod common;
use common::{boot, draw, get, poke, rom, set, set_long, try_set};
use slime_core2::video::{HEIGHT, PICTURE_SIZE, WIDTH};
use slime_core2::{Machine, Stop, VideoError};

const BACKDROP: u32 = 0xFF_000E;
const VIDEO: u32 = 0x90_0000;
const PALETTES: u32 = 0xD0_4000;

// Offsets of a layer's registers.
const MODE: u32 = 0;
const PALETTE: u32 = 2;
const IMAGE: u32 = 4;
const MAP: u32 = 8;
const SIZE: u32 = 12;
const X_FINE: u32 = 16;
const X: u32 = 18;
const Y_FINE: u32 = 20;
const Y: u32 = 22;
const CENTER_X: u32 = 24;
const CENTER_Y: u32 = 26;
const ANGLE: u32 = 28;
const SCALE_X: u32 = 30;
const SCALE_Y: u32 = 32;
const SHEAR: u32 = 34;
const LINES: u32 = 36;
const ALPHA: u32 = 40;
const CUT_LEFT: u32 = 42;
const CUT_TOP: u32 = 44;
const CUT_RIGHT: u32 = 46;
const CUT_BOTTOM: u32 = 48;

const TILES: u16 = 1;
const INDEXED: u16 = 2;
const DIRECT: u16 = 3;
const WRAP: u16 = 4;
const TRANSFORM: u16 = 8;
const USE_LINES: u16 = 16;
const MIX: u16 = 32;
const ADD: u16 = 64;
const SUBTRACT: u16 = 96;

fn layer(number: u32, field: u32) -> u32 {
    0xFF_0100 + number * 0x40 + field
}

/// A solid color from 5-bit channels.
fn rgb(r: u16, g: u16, b: u16) -> u16 {
    0x8000 | b << 10 | g << 5 | r
}

fn colors(m: &mut Machine, address: u32, colors: &[u16]) {
    poke(m, address, &colors.iter().flat_map(|color| color.to_le_bytes()).collect::<Vec<_>>());
}

/// The 5-bit color of a pixel of the finished picture, with the top bit set.
fn pixel(m: &Machine, x: usize, y: usize) -> u16 {
    let [r, g, b, a] = m.picture().as_chunks::<4>().0[y * WIDTH + x];
    assert_eq!(a, 255);
    let five = |value: u8| {
        assert_eq!(value, value >> 3 << 3 | value >> 5, "a 5-bit value shown with 8 bits");
        u16::from(value >> 3)
    };
    rgb(five(r), five(g), five(b))
}

/// A machine with a direct layer 0 of 4×3 pixels, whose colors are red = 1 + column, green = 1 + row.
fn small() -> Machine {
    let mut m = boot(rom(&[]));
    let pixels: Vec<u16> = (0..12).map(|i| rgb(1 + i % 4, 1 + i / 4, 0)).collect();
    colors(&mut m, VIDEO, &pixels);
    set_long(&mut m, layer(0, IMAGE), VIDEO);
    set_long(&mut m, layer(0, SIZE), 4 | 3 << 16);
    set(&mut m, layer(0, MODE), DIRECT);
    m
}

/// The columns (and rows) of the small layer that part of the screen shows, as `12` for column 1, row 2.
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
fn starts_black_and_shows_the_backdrop() {
    let mut m = boot(rom(&[]));
    assert_eq!(m.picture().len(), PICTURE_SIZE);
    assert_eq!(m.picture()[..8], [0, 0, 0, 255, 0, 0, 0, 255]);
    // The top bit of the backdrop does nothing.
    set(&mut m, BACKDROP, 0x7C00 | 16 << 5 | 1);
    draw(&mut m).unwrap();
    assert_eq!(m.picture()[..4], [8, 132, 255, 255]);
    assert_eq!(pixel(&m, 319, 239), rgb(1, 16, 31));
}

#[test]
fn a_line_is_drawn_at_its_start_and_a_picture_shown_at_line_240() {
    // Wait for line 3, then change the backdrop. Line 3 is already drawn.
    let mut m = boot(rom(&[]));
    while m.line() < 3 {
        get(&mut m, 0xFF_0000);
    }
    set(&mut m, BACKDROP, 31);
    while m.line() < 239 {
        get(&mut m, 0xFF_0000);
    }
    assert_eq!(m.picture()[4 * WIDTH * 4], 0, "not shown yet");
    while m.line() < 240 {
        get(&mut m, 0xFF_0000);
    }
    assert_eq!([3, 4].map(|line| m.picture()[line * WIDTH * 4]), [0, 255]);
}

#[test]
fn registers_keep_what_they_can_hold() {
    let mut m = boot(rom(&[]));
    // Offset, the largest value, and one that is too large.
    for (field, largest, bad) in [
        (MODE, 111, Some(24)),
        (MODE, 103, Some(128)),
        (PALETTE, 0x0FFF, Some(0x1000)),
        (IMAGE, 0xFFFF, None),
        (IMAGE + 2, 0xFF, Some(0x100)),
        (MAP + 2, 0xFF, Some(0x100)),
        (SIZE, 4096, Some(4097)),
        (SIZE + 2, 4096, Some(4097)),
        (X, 0xFFFF, None),
        (SCALE_X, 0xFFFF, None),
        (LINES + 2, 0xFF, Some(0x100)),
        (ALPHA, 256, Some(257)),
        (CUT_LEFT, 320, Some(321)),
        (CUT_TOP, 240, Some(241)),
        (CUT_RIGHT, 320, Some(321)),
        (CUT_BOTTOM, 240, Some(241)),
    ] {
        for number in 0..4 {
            let address = layer(number, field);
            set(&mut m, address, largest);
            assert_eq!(get(&mut m, address), largest);
            if let Some(value) = bad {
                assert_eq!(
                    try_set(&mut m.clone(), address, value).unwrap_err().reason,
                    Stop::BadValue { address, value }
                );
            }
            set(&mut m, address, 0);
        }
    }
    for address in [layer(0, 50), layer(0, 62), layer(4, 0), 0xFF_00FE, 0xFF_0014] {
        assert_eq!(try_set(&mut m.clone(), address, 0).unwrap_err().reason, Stop::Unmapped(address));
    }
}

#[test]
fn scrolls_wraps_and_cuts() {
    let mut m = small();
    assert_eq!(shown(&mut m, 0, 0, 5, 4), ["00 10 20 30  .", "01 11 21 31  .", "02 12 22 32  .", " .  .  .  .  ."]);
    set(&mut m, layer(0, X), 1);
    set(&mut m, layer(0, Y), -1i16 as u16);
    assert_eq!(shown(&mut m, 0, 0, 4, 2), [" .  .  .  .", "10 20 30  ."]);
    set(&mut m, layer(0, MODE), DIRECT | WRAP);
    assert_eq!(shown(&mut m, 0, 0, 6, 2), ["12 22 32 02 12 22", "10 20 30 00 10 20"]);
    // The center is where the point (X, Y) is.
    set(&mut m, layer(0, CENTER_X), 2);
    set(&mut m, layer(0, CENTER_Y), 1);
    assert_eq!(shown(&mut m, 2, 1, 2, 1), ["12 22"]);
    // Half a pixel is enough to show the next one, and less is not.
    set(&mut m, layer(0, X_FINE), 0x7FFF);
    set(&mut m, layer(0, Y_FINE), 0x8000);
    assert_eq!(shown(&mut m, 2, 1, 2, 1), ["10 20"]);
    for (field, value) in [(CUT_LEFT, 1), (CUT_TOP, 2), (CUT_RIGHT, 317), (CUT_BOTTOM, 236)] {
        set(&mut m, layer(0, field), value);
    }
    assert_eq!(shown(&mut m, 0, 1, 4, 4), [" .  .  .  .", " . 01 11  .", " . 02 12  .", " .  .  .  ."]);
    set(&mut m, layer(0, CUT_LEFT), 320); // nothing is left
    assert_eq!(shown(&mut m, 0, 2, 4, 1), [" .  .  .  ."]);
}

#[test]
fn turns_scales_and_shears_about_the_center() {
    // The layer's middle column edge, 2, and top edge, 0, at the screen's 10, 10.
    let mut m = small();
    for (field, value) in
        [(X, 2), (CENTER_X, 10), (CENTER_Y, 10), (SCALE_X, 256), (SCALE_Y, 256), (MODE, DIRECT | TRANSFORM)]
    {
        set(&mut m, layer(0, field), value);
    }
    let upright = ["00 10 20 30", "01 11 21 31", "02 12 22 32"];
    assert_eq!(shown(&mut m, 8, 10, 4, 3), upright);
    // A quarter turn clockwise: what was up is right, and what was left is up.
    set(&mut m, layer(0, ANGLE), 0x4000);
    assert_eq!(shown(&mut m, 7, 8, 3, 4), ["02 01 00", "12 11 10", "22 21 20", "32 31 30"]);
    set(&mut m, layer(0, ANGLE), 0x8000);
    assert_eq!(shown(&mut m, 8, 7, 4, 3), ["32 22 12 02", "31 21 11 01", "30 20 10 00"]);
    set(&mut m, layer(0, ANGLE), 0);
    // Twice as wide and flipped, and one and a half times as tall.
    set(&mut m, layer(0, SCALE_X), -512i16 as u16);
    set(&mut m, layer(0, SCALE_Y), 384);
    let row = |y: u16| format!("3{y} 3{y} 2{y} 2{y} 1{y} 1{y} 0{y} 0{y}");
    // Rows 0.33, 1, 1.67, 2.33 of the layer, less a hair, as 1 ÷ 1.5 is rounded toward 0.
    assert_eq!(shown(&mut m, 6, 10, 8, 4), [row(0), row(0), row(1), row(2)]);
    // Each row moves one pixel to the right of the one above.
    set(&mut m, layer(0, SCALE_X), 256);
    set(&mut m, layer(0, SCALE_Y), 256);
    set(&mut m, layer(0, SHEAR), 256);
    set(&mut m, layer(0, CENTER_Y), 9);
    set(&mut m, layer(0, Y), 0);
    assert_eq!(shown(&mut m, 8, 9, 7, 3), ["00 10 20 30  .  .  .", " . 01 11 21 31  .  .", " .  . 02 12 22 32  ."]);
    // Scaled to nothing.
    set(&mut m, layer(0, SCALE_Y), 0);
    assert_eq!(shown(&mut m, 8, 9, 2, 1), [" .  ."]);
}

#[test]
fn line_tables_place_each_line() {
    let mut m = small();
    let table = 0x80_0000;
    for (line, [u, v, du, dv]) in [
        (0, [0x1_0000, 0, 0x1_0000, 0]),       // from column 1
        (1, [0, 0x2_0000, 0x8000, 0]),         // row 2, twice as wide
        (2, [0x3_FFFF, 0, -0x1_0000, 0x8000]), // backward and down
        (3, [-1, 0, 0x1_0000, 0]),             // just outside to begin with
    ] {
        let record: Vec<u8> = [u, v, du, dv].into_iter().flat_map(i32::to_le_bytes).collect();
        poke(&mut m, table + line * 16, &record);
    }
    set_long(&mut m, layer(0, LINES), table);
    set(&mut m, layer(0, MODE), DIRECT | USE_LINES);
    set(&mut m, layer(0, X), 100); // ignored
    let lines = ["10 20 30  .  .", "02 02 12 12 22", "30 20 11 01  .", " . 00 10 20 30"];
    assert_eq!(shown(&mut m, 0, 0, 5, 4), lines);
    // Cutting columns does not move the rest.
    set(&mut m, layer(0, CUT_LEFT), 2);
    assert_eq!(shown(&mut m, 0, 1, 5, 1), [" .  . 12 12 22"]);
}

#[test]
fn indexes_use_palettes_and_offsets() {
    let mut m = boot(rom(&[]));
    poke(&mut m, VIDEO, &[0, 1, 2, 255]);
    colors(&mut m, PALETTES, &[rgb(9, 9, 9), rgb(1, 0, 0), rgb(2, 0, 0)]);
    colors(&mut m, PALETTES + 510, &[rgb(3, 0, 0)]);
    colors(&mut m, PALETTES + 15 * 512 + 2, &[rgb(4, 0, 0), 0x1234, rgb(5, 0, 0)]);
    set_long(&mut m, layer(0, IMAGE), VIDEO);
    set_long(&mut m, layer(0, SIZE), 4 | 1 << 16);
    set(&mut m, layer(0, MODE), INDEXED);
    set(&mut m, BACKDROP, rgb(31, 0, 0));
    let red = |m: &mut Machine| {
        draw(m).unwrap();
        [0, 1, 2, 3].map(|x| pixel(m, x, 0) & 31)
    };
    assert_eq!(red(&mut m), [31, 1, 2, 3], "index 0 is clear, whatever its color");
    set(&mut m, layer(0, PALETTE), 1);
    assert_eq!(red(&mut m), [31, 2, 31, 9], "2 + 1 is clear, and 255 + 1 is entry 0");
    set(&mut m, layer(0, PALETTE), 0x0F00);
    assert_eq!(red(&mut m), [31, 4, 31, 31], "colors without the top bit are clear");
    set(&mut m, layer(0, PALETTE), 0x0F01);
    assert_eq!(red(&mut m), [31, 31, 5, 31]);
}

#[test]
fn tiles_flip_and_recolor() {
    let mut m = boot(rom(&[]));
    // Every color's red is its index, and its blue its palette.
    for palette in 0..16 {
        let all: Vec<u16> = (0..256).map(|i| rgb(i % 32, 0, palette)).collect();
        colors(&mut m, PALETTES + u32::from(palette) * 512, &all);
    }
    // Tile 2 has 1 at its top left, 2 at its top right and 3 at its bottom left.
    let (map, images) = (VIDEO + 1, VIDEO + 0x1_0001);
    for (at, index) in [(0, 1), (7, 2), (56, 3)] {
        poke(&mut m, images + 2 * 64 + at, &[index]);
    }
    let entries: [u32; 4] = [2, 2 | 1 << 28, 2 | 1 << 29, 2 | 3 << 28 | 14 << 24 | 9 << 16];
    poke(&mut m, map, &entries.map(u32::to_le_bytes).concat());
    // The last entry of the second row of a map 64 wide.
    poke(&mut m, map + (64 + 63) * 4, &2u32.to_le_bytes());
    set_long(&mut m, layer(2, IMAGE), images);
    set_long(&mut m, layer(2, MAP), map);
    set_long(&mut m, layer(2, SIZE), 64 | 128 << 16);
    set(&mut m, layer(2, MODE), TILES | WRAP);
    draw(&mut m).unwrap();
    let corners = |m: &Machine, left: usize, top: usize| {
        [(0, 0), (7, 0), (0, 7), (7, 7)].map(|(x, y)| pixel(m, left + x, top + y) & 0x7FFF)
    };
    assert_eq!(corners(&m, 0, 0), [1, 2, 3, 0]);
    assert_eq!(corners(&m, 8, 0), [2, 1, 0, 3]);
    assert_eq!(corners(&m, 16, 0), [3, 0, 1, 2]);
    assert_eq!(corners(&m, 24, 0), [0, 12, 11, 10].map(|index| if index == 0 { 0 } else { index | 14 << 10 }));
    // The layer's palette and offset are added: 14 + 3 wraps to 1.
    set(&mut m, layer(2, PALETTE), 0x0301);
    set(&mut m, layer(2, X), 504);
    draw(&mut m).unwrap();
    assert_eq!(corners(&m, 0, 8), [2, 3, 4, 0].map(|index| if index == 0 { 0 } else { index | 3 << 10 }));
    assert_eq!(corners(&m, 32, 0), [0, 13, 12, 11].map(|index| if index == 0 { 0 } else { index | 1 << 10 }));
}

#[test]
fn blending_is_exact_for_every_pair_of_values() {
    let mut m = boot(rom(&[]));
    // Layer 0 has each red value in a column, and layer 1 each in a row. Blue is the opposite of red,
    // and green is full, so that a channel that leaks into another shows.
    let old: Vec<u16> = (0..32).map(|value| rgb(value, 31, 31 - value)).collect();
    let new: Vec<u16> = (0..32).map(|value| rgb(value, 31 - value, 31)).collect();
    colors(&mut m, VIDEO, &old);
    colors(&mut m, VIDEO + 0x100, &new);
    for (number, address, width, height) in [(0, VIDEO, 32, 1), (1, VIDEO + 0x100, 1, 32)] {
        set_long(&mut m, layer(number, IMAGE), address);
        set_long(&mut m, layer(number, SIZE), width | height << 16);
    }
    set(&mut m, layer(0, MODE), DIRECT | WRAP);
    for alpha in [0, 1, 77, 128, 255, 256] {
        set(&mut m, layer(1, ALPHA), alpha);
        for mode in [0, MIX, ADD, SUBTRACT] {
            set(&mut m, layer(1, MODE), DIRECT | WRAP | mode);
            draw(&mut m).unwrap();
            let one = |new: u16, old: u16| {
                let part = (new * alpha + 128) / 256;
                match mode {
                    0 => new,
                    MIX => (new * alpha + old * (256 - alpha) + 128) / 256,
                    ADD => (old + part).min(31),
                    _ => old.saturating_sub(part),
                }
            };
            for (x, y) in (0..32).flat_map(|y| (0..32).map(move |x| (x, y))) {
                let expected = rgb(one(y, x), one(31 - y, 31), one(31, 31 - x));
                assert_eq!(pixel(&m, x.into(), y.into()), expected, "mode {mode}, alpha {alpha}, {y} over {x}");
            }
        }
    }
}

#[test]
fn layers_are_drawn_back_to_front() {
    let mut m = small();
    for number in 1..4 {
        colors(&mut m, VIDEO + number * 16, &[rgb(0, 0, number as u16)]);
        set_long(&mut m, layer(number, IMAGE), VIDEO + number * 16);
        set_long(&mut m, layer(number, SIZE), 1 | 1 << 16);
        set(&mut m, layer(number, MODE), DIRECT);
        draw(&mut m).unwrap();
        assert_eq!(pixel(&m, 0, 0), rgb(0, 0, number as u16));
    }
    assert_eq!(pixel(&m, 1, 0), rgb(2, 1, 0), "clear outside its edges");
}

#[test]
fn layers_that_cannot_be_drawn_stop_the_machine() {
    type Setup = fn(&mut Machine);
    let cases: [(Setup, VideoError); 12] = [
        (|m| set(m, layer(0, SIZE), 0), VideoError::Size { layer: 0, width: 0, height: 3 }),
        (|m| set(m, layer(0, SIZE + 2), 0), VideoError::Size { layer: 0, width: 4, height: 0 }),
        (
            |m| set_long(m, layer(0, IMAGE), 0xAF_FFEA),
            VideoError::Range { layer: 0, what: "pixels", address: 0xAF_FFEA, size: 24 },
        ),
        (
            |m| set_long(m, layer(0, IMAGE), 0x8F_FFFE),
            VideoError::Range { layer: 0, what: "pixels", address: 0x8F_FFFE, size: 24 },
        ),
        (|m| set_long(m, layer(0, IMAGE), VIDEO + 1), VideoError::Odd { layer: 0, address: VIDEO + 1 }),
        (|m| set(m, layer(0, MODE), TILES), VideoError::MapSize { layer: 0, width: 4, height: 3 }),
        (
            |m| {
                set_long(m, layer(0, SIZE), 64 | 64 << 16);
                set(m, layer(0, MODE), TILES);
            },
            VideoError::Range { layer: 0, what: "map", address: 0, size: 0x4000 },
        ),
        (
            |m| {
                set_long(m, layer(0, SIZE), 64 | 64 << 16);
                set_long(m, layer(0, MAP), VIDEO);
                set_long(m, layer(0, IMAGE), 0xAF_FFC1);
                poke(m, VIDEO, &[0; 24]);
                set(m, layer(0, MODE), TILES);
            },
            VideoError::Tile { layer: 0, tile: 0 },
        ),
        (
            |m| {
                set_long(m, layer(0, SIZE), 64 | 64 << 16);
                set_long(m, layer(0, MAP), VIDEO);
                poke(m, VIDEO, &[0, 0, 0, 0x40]);
                set(m, layer(0, MODE), TILES);
            },
            VideoError::Entry { layer: 0, entry: 0x4000_0000 },
        ),
        (
            |m| {
                set_long(m, layer(0, LINES), 0x80_0001);
                set(m, layer(0, MODE), DIRECT | USE_LINES);
            },
            VideoError::LineTable { layer: 0, address: 0x80_0011 }, // line 0 is already drawn
        ),
        (
            |m| {
                set_long(m, layer(0, LINES), 0x88_0000 - 40);
                set(m, layer(0, MODE), DIRECT | USE_LINES);
            },
            VideoError::LineTable { layer: 0, address: 0x88_0000 - 8 }, // line 2
        ),
        (
            |m| {
                set_long(m, layer(3, SIZE), 1 | 1 << 16);
                set(m, layer(3, MODE), INDEXED);
            },
            VideoError::Range { layer: 3, what: "pixels", address: 0, size: 1 },
        ),
    ];
    for (setup, expected) in cases {
        let mut m = small();
        setup(&mut m);
        assert_eq!(draw(&mut m).unwrap_err().reason, Stop::Video(expected));
        // A layer that is off, or cut away, is not checked.
        let mut m = small();
        setup(&mut m);
        for number in [0, 3] {
            set(&mut m, layer(number, CUT_TOP), 240);
        }
        draw(&mut m).unwrap();
    }
}

/// Random numbers for the test below.
struct Data(u64);

impl Data {
    fn below(&mut self, limit: u64) -> u64 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        (self.0 >> 8) % limit
    }

    fn word(&mut self) -> u16 {
        self.below(0x1_0000) as u16
    }
}

/// What the spec says a layer shows at a pixel of the screen, worked out from nothing but its formulas.
/// Its words are as the registers hold them.
fn by_the_spec(m: &Machine, words: &[u16; 25], (x, y): (i128, i128)) -> u16 {
    let word = |offset: u32| words[offset as usize / 2];
    let signed = |offset: u32| i128::from(word(offset) as i16);
    let byte = |address: i128| u32::from(m.peek(address as u32).unwrap());
    let long = |address: i128| (0..4).fold(0, |value, i| value | byte(address + i) << (8 * i));
    let color = |address: i128| (byte(address) | byte(address + 1) << 8) as u16;
    let mode = word(MODE);
    let (left, top) = (i128::from(word(CUT_LEFT)), i128::from(word(CUT_TOP)));
    let (right, bottom) = (320 - i128::from(word(CUT_RIGHT)), 240 - i128::from(word(CUT_BOTTOM)));
    if x < left || x >= right || y < top || y >= bottom {
        return 0;
    }
    let (u, v) = if mode & USE_LINES != 0 {
        let record = i128::from(word(LINES)) + i128::from(word(LINES + 2)) * 65_536 + y * 16;
        let field = |offset| i128::from(long(record + offset) as i32);
        (field(0) + x * field(8), field(4) + x * field(12))
    } else {
        let (h, k) = (2 * (x - signed(CENTER_X)) + 1, 2 * (y - signed(CENTER_Y)) + 1);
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
        (
            signed(X) * 65_536 + i128::from(word(X_FINE)) + (h * du + k * ru).div_euclid(2),
            signed(Y) * 65_536 + i128::from(word(Y_FINE)) + (h * dv + k * rv).div_euclid(2),
        )
    };
    let tile = if mode & 3 == TILES { 8 } else { 1 };
    let (across, down) = (i128::from(word(SIZE)), i128::from(word(SIZE + 2)));
    let (width, height) = (across * tile, down * tile);
    let (mut column, mut row) = (u.div_euclid(65_536), v.div_euclid(65_536));
    if mode & WRAP != 0 {
        (column, row) = (column.rem_euclid(width), row.rem_euclid(height));
    } else if column < 0 || column >= width || row < 0 || row >= height {
        return 0;
    }
    let image = i128::from(word(IMAGE)) + i128::from(word(IMAGE + 2)) * 65_536;
    let (mut palette, mut offset) = (i128::from(word(PALETTE) >> 8), i128::from(word(PALETTE) & 0xFF));
    let index = match mode & 3 {
        TILES => {
            let map = i128::from(word(MAP)) + i128::from(word(MAP + 2)) * 65_536;
            let entry = long(map + (row / 8 * across + column / 8) * 4);
            palette += i128::from(entry >> 24 & 15);
            offset += i128::from(entry >> 16 & 255);
            let flip = |at: i128, bit: u32| if entry >> bit & 1 != 0 { 7 - at % 8 } else { at % 8 };
            byte(image + i128::from(entry & 0xFFFF) * 64 + flip(row, 29) * 8 + flip(column, 28))
        }
        INDEXED => byte(image + row * width + column),
        _ => return color(image + (row * width + column) * 2),
    };
    if index == 0 { 0 } else { color(0xD0_4000 + palette % 16 * 512 + (i128::from(index) + offset) % 256 * 2) }
}

#[test]
fn random_layers_match_the_formulas_in_the_spec() {
    let mut data = Data(2);
    let mut m = boot(rom(&[]));
    // Noise everywhere. Tile numbers stay low enough for video RAM, and the top bits of entries 0.
    let noise = |data: &mut Data, count: usize| (0..count).map(|_| data.word() as u8).collect::<Vec<_>>();
    let pixels = noise(&mut data, 0x4_0000);
    poke(&mut m, VIDEO, &pixels);
    let entries: Vec<u8> = (0..128 * 128)
        .flat_map(|_| (data.word() as u32 & 0xFFF | (data.word() as u32 & 0x3FFF) << 16).to_le_bytes())
        .collect();
    poke(&mut m, VIDEO + 0x4_0000, &entries);
    let palettes = noise(&mut data, 0x2000);
    poke(&mut m, PALETTES, &palettes);
    let mut covered = 0;
    for case in 0..150 {
        let kind = 1 + case % 3;
        let mut words = [0; 25];
        let mut put = |offset: u32, value: u16| words[offset as usize / 2] = value;
        let movement = [0, TRANSFORM, TRANSFORM, USE_LINES][data.below(4) as usize];
        put(MODE, kind | movement | [0, WRAP][data.below(2) as usize]);
        put(PALETTE, data.word() & 0x0FFF);
        let image = VIDEO + data.below(0x1000) as u32 * 2;
        let map = VIDEO + 0x4_0000;
        for (field, address) in [(IMAGE, image), (MAP, map), (LINES, 0x80_0000)] {
            put(field, address as u16);
            put(field + 2, (address >> 16) as u16);
        }
        for field in [SIZE, SIZE + 2] {
            put(field, if kind == TILES { 64 << data.below(2) } else { 1 + data.below(300) as u16 });
        }
        for field in [X, Y] {
            put(field, (data.below(600) as i16 - 200) as u16);
        }
        for field in [X_FINE, Y_FINE, ANGLE] {
            put(field, data.word());
        }
        for field in [CENTER_X, CENTER_Y] {
            put(field, (data.below(400) as i16 - 50) as u16);
        }
        for field in [SCALE_X, SCALE_Y] {
            // Mostly near actual size, and at times anything.
            put(field, if data.below(4) == 0 { data.word() } else { (data.below(1024) as i16 - 200) as u16 });
        }
        put(SHEAR, (data.below(600) as i16 - 300) as u16);
        for field in [CUT_LEFT, CUT_TOP, CUT_RIGHT, CUT_BOTTOM] {
            put(field, if data.below(3) == 0 { data.below(200) as u16 } else { 0 });
        }
        let table: Vec<u8> = (0..HEIGHT * 4)
            .flat_map(|i| match i % 4 {
                0 | 1 => (data.below(0x300_0000) as i32 - 0x100_0000).to_le_bytes(),
                _ => (data.below(0x4_0000) as i32 - 0x2_0000).to_le_bytes(),
            })
            .collect();
        poke(&mut m, 0x80_0000, &table);
        for (word, value) in (0..).zip(words) {
            // The low half of a mode is never invalid on the way, because it is written in one go.
            set(&mut m, layer(1, word * 2), value);
        }
        draw(&mut m).unwrap_or_else(|report| panic!("{report}"));
        // Every pixel would take minutes. These are different ones in each case.
        for _ in 0..1500 {
            let (x, y) = (data.below(WIDTH as u64) as usize, data.below(HEIGHT as u64) as usize);
            let color = by_the_spec(&m, &words, (x as i128, y as i128));
            let expected = if color >= 0x8000 { color } else { 0x8000 };
            covered += usize::from(color >= 0x8000);
            assert_eq!(pixel(&m, x, y), expected, "case {case}, x {x}, y {y}: {words:04X?}");
        }
    }
    assert!(covered > 20_000, "only {covered} pixels were in a layer");
}
