//! Pictures, compared with what docs/SPEC.md says each pixel should be.

mod common;

use common::{machine, poke, word};
use slime_core::video::VideoError;
use slime_core::{Machine, Stop};

const VIDEO: u8 = 3;

/// A game that sets registers, fills video RAM, sprites and palette, then loops.
#[derive(Default)]
struct Scene {
    registers: Vec<(u16, u8)>,
    video: Vec<(u16, Vec<u8>)>,
    ram: Vec<(u16, Vec<u8>)>,
}

/// Fields of a layer, from its first register.
const MODE: u16 = 0;
const COLOR: u16 = 1;
const SCROLL_X: u16 = 2;
const SCROLL_Y: u16 = 4;
const ADDRESS: u16 = 6;
const WIDTH: u16 = 8;
const HEIGHT: u16 = 9;

impl Scene {
    fn layer(mut self, layer: u16, fields: &[(u16, u16)]) -> Self {
        for &(field, value) in fields {
            let address = 0xFC00 + layer * 16 + field;
            self.registers.push((address, value as u8));
            if (SCROLL_X..WIDTH).contains(&field) {
                self.registers.push((address + 1, (value >> 8) as u8));
            }
        }
        self
    }

    fn video(mut self, address: u16, bytes: &[u8]) -> Self {
        self.video.push((address, bytes.to_vec()));
        self
    }

    fn sprite(self, number: u16, x: i8, y: i8, image: u16, attr: u8, color: u8) -> Self {
        let [low, high] = word(image);
        self.ram(0xF000 + number * 8, &[x as u8, y as u8, low, high, attr, color, 0xAA, 0xBB])
    }

    fn ram(mut self, address: u16, bytes: &[u8]) -> Self {
        self.ram.push((address, bytes.to_vec()));
        self
    }

    fn start(self) -> Machine {
        let mut code = Vec::new();
        for (address, value) in self.registers {
            let [low, high] = word(address);
            code.extend([0x11, 0, value, 0x15, 0, low, high]); // mov r0, #value / st [address], r0
        }
        let mut from = 0x9000;
        let mut record = 0x8800;
        let mut copies = Vec::new();
        for (to, bytes) in self.video {
            let mut fields = vec![2, VIDEO, 0, 0, 0, 0];
            for field in [from, 0, bytes.len() as u16, to] {
                fields.extend(word(field));
            }
            copies.push((record, fields));
            let [low, high] = word(record);
            code.extend([0x21, 0, low, high, 0x25, 0, 0x82, 0xFC]); // movw w0, #record / stw [COPY], w0
            let size = bytes.len() as u16;
            copies.push((from, bytes));
            from += size;
            record += 20;
        }
        let here = word(common::START + code.len() as u16);
        code.extend([0xA0, here[0], here[1]]);
        let mut m = machine(&code);
        for (address, bytes) in copies.iter().chain(&self.ram) {
            poke(&mut m, *address, bytes);
        }
        m
    }

    /// Run long enough to finish a picture that starts after everything is set up.
    fn draw(self) -> Machine {
        let mut m = self.start();
        m.run_frames(3).unwrap_or_else(|report| panic!("{report}"));
        m
    }

    fn error(self) -> VideoError {
        match self.start().run_frames(3).map_err(|report| report.reason) {
            Err(Stop::Video(error)) => error,
            other => panic!("{other:?}"),
        }
    }
}

fn pixel(m: &Machine, x: usize, y: usize) -> [u8; 3] {
    let at = (y * 128 + x) * 4;
    assert_eq!(m.picture()[at + 3], 255);
    m.picture()[at..at + 3].try_into().unwrap()
}

/// The picture as text, from a corner. `.` is black, and digits are the colors 1 to 9.
fn text(m: &Machine, left: usize, top: usize, width: usize, height: usize) -> Vec<String> {
    let colors: Vec<[u8; 3]> = (0..10).map(slime_core::reset_color).collect();
    let letter = |color| match colors.iter().position(|known| *known == color) {
        Some(0) => '.',
        Some(index) => char::from_digit(index as u32, 10).unwrap(),
        None => '?',
    };
    (top..top + height).map(|y| (left..left + width).map(|x| letter(pixel(m, x, y))).collect()).collect()
}

/// An image with a different color in each corner, so that flips show.
#[rustfmt::skip]
const CORNERS: [u8; 16] = [
    1, 0, 0, 2,
    0, 5, 5, 0,
    0, 5, 0, 0,
    3, 0, 0, 4,
];

/// An 8x8 tile holding `CORNERS` in its top left.
fn tile() -> Vec<u8> {
    let mut tile = vec![0; 64];
    for (row, pixels) in CORNERS.chunks(4).enumerate() {
        tile[row * 8..][..4].copy_from_slice(pixels);
    }
    tile
}

#[test]
fn an_empty_screen_shows_the_backdrop() {
    let m = Scene::default().draw();
    assert_eq!(m.picture().len(), 128 * 128 * 4);
    assert!(m.picture().as_chunks::<4>().0.iter().all(|pixel| *pixel == [0, 0, 0, 255]));
    let m = Scene::default().ram(0xF800, &[1, 2, 3, 99]).draw();
    assert!(m.picture().as_chunks::<4>().0.iter().all(|pixel| *pixel == [1, 2, 3, 255]));
}

#[test]
fn sprites_flip_both_ways() {
    let on = 1;
    let m = Scene::default()
        .video(0x100, &CORNERS)
        .sprite(0, 0, 0, 0x100, on, 0)
        .sprite(1, 5, 0, 0x100, on | 8, 0)
        .sprite(2, 10, 0, 0x100, on | 16, 0)
        .sprite(3, 15, 0, 0x100, on | 24, 0)
        .sprite(4, 20, 0, 0x100, 0, 0) // off
        .draw();
    assert_eq!(
        text(&m, 0, 0, 25, 5),
        [
            "1..2.2..1.3..4.4..3......",
            ".55...55...5.....5.......",
            ".5.....5...55...55.......",
            "3..4.4..3.1..2.2..1......",
            ".........................",
        ]
    );
}

#[test]
fn sprite_sizes() {
    let image: Vec<u8> = vec![1; 32 * 32];
    for (code, side) in [(0, 4), (1, 8), (2, 16), (3, 32)] {
        let m = Scene::default().video(0, &image).sprite(255, 10, 20, 0, 1 | code << 1, 0).draw();
        let shown = m.picture().as_chunks::<4>().0.iter().filter(|pixel| **pixel != [0, 0, 0, 255]).count();
        assert_eq!(shown, side * side);
        assert_ne!(pixel(&m, 10 + side - 1, 20 + side - 1), [0, 0, 0]);
        assert_ne!(pixel(&m, 10, 20), [0, 0, 0]);
    }
}

#[test]
fn sprites_hang_off_every_edge() {
    let m = Scene::default()
        .video(0, &CORNERS)
        .sprite(0, -1, -1, 0, 1, 0)
        .sprite(1, 126, -2, 0, 1, 0)
        .sprite(2, -3, 126, 0, 1 | 8, 0)
        .sprite(3, 127, 127, 0, 1, 0)
        .sprite(4, -128, -128, 0, 1, 0)
        .draw();
    assert_eq!(text(&m, 0, 0, 4, 4), ["55..", "5...", "..4.", "...."]);
    assert_eq!(text(&m, 124, 0, 4, 3), ["...5", "..3.", "...."]);
    assert_eq!(text(&m, 0, 125, 4, 3), ["....", "1...", "...."]);
    assert_eq!(text(&m, 125, 125, 3, 3), ["...", "...", "..1"]);
}

#[test]
fn higher_sprites_and_layers_are_in_front() {
    let solid = |color: u8| [color; 64];
    let m = Scene::default()
        .video(64, &[solid(1), solid(2), solid(3), solid(4)].concat())
        // Layer 1 is a buffer 2 pixels wide and 8 tall at x=0. The others are off.
        .layer(1, &[(ADDRESS, 128), (WIDTH, 2), (HEIGHT, 8), (MODE, 2)])
        .sprite(9, 0, 0, 64, 1, 0) // behind, in layer 0
        .sprite(3, 1, 0, 192, 1 | 1 << 5, 0) // just above layer 1
        .sprite(4, 3, 0, 256, 1 | 1 << 5, 0) // the higher number wins
        .sprite(0, 6, 0, 64, 1 | 3 << 5, 0) // the last layer, even with the lowest number
        .draw();
    assert_eq!(text(&m, 0, 0, 11, 1), ["23344".to_owned() + "41111."]);
}

#[test]
fn color_offsets_wrap_and_keep_transparency() {
    let image = [0, 1, 254, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    let m = Scene::default().video(0, &image).ram(0xF800, &[9, 9, 9, 0]).sprite(0, 0, 0, 0, 1, 3).draw();
    let color = slime_core::reset_color;
    // 254 + 3 is 1, 255 + 3 is 2.
    assert_eq!([0, 1, 2, 3].map(|x| pixel(&m, x, 0)), [[9, 9, 9], color(4), color(1), color(2)]);
    // A pixel that wraps to exactly 0 is drawn, in the color of entry 0.
    let m = Scene::default()
        .video(0, &[1; 16])
        .video(16, &[255; 16])
        .sprite(0, 0, 0, 0, 1, 0)
        .sprite(1, 2, 0, 16, 1, 1)
        .draw();
    assert_eq!(text(&m, 0, 0, 7, 1), ["11....."]);
}

#[test]
fn tile_layers() {
    let entry = |value: u16| word(value);
    let map = [entry(1), entry(1 | 0x400), entry(1 | 0x800), entry(1 | 0xC00)].concat();
    let m = Scene::default().video(64, &tile()).video(0x800, &map).layer(2, &[(ADDRESS, 0x800), (MODE, 1)]).draw();
    assert_eq!(
        text(&m, 0, 0, 32, 8),
        [
            "1..2........2..1................",
            ".55..........55.................",
            ".5............5.................",
            "3..4........4..3................",
            "................3..4........4..3",
            ".................5............5.",
            ".................55..........55.",
            "................1..2........2..1",
        ]
    );
}

#[test]
fn tile_color_banks_add_to_the_layer_color() {
    let m = Scene::default()
        .video(64, &tile())
        .video(0x800, &[word(1 | 2 << 12), word(1 | 15 << 12)].concat())
        .layer(0, &[(ADDRESS, 0x800), (COLOR, 20), (MODE, 1)])
        .draw();
    let color = slime_core::reset_color;
    assert_eq!(pixel(&m, 0, 0), color(1 + 32 + 20));
    assert_eq!(pixel(&m, 8, 0), color(1 + 4)); // 1 + 240 + 20 wraps to 5
    assert_eq!(pixel(&m, 1, 0), [0, 0, 0]);
}

#[test]
fn tile_layers_wrap_when_scrolled() {
    // Only the last tile of the map is set: column 31, row 31.
    let scene = |x: u16, y: u16| {
        Scene::default()
            .video(64, &tile())
            .video(0x800 + 2046, &word(1))
            .layer(0, &[(ADDRESS, 0x800), (SCROLL_X, x), (SCROLL_Y, y), (MODE, 1)])
            .draw()
    };
    let corner = ["1..2", ".55.", ".5..", "3..4"];
    assert_eq!(text(&scene(248, 248), 0, 0, 4, 4), corner);
    assert_eq!(text(&scene(0xFFF8, 0xFFF8), 0, 0, 4, 4), corner); // -8
    assert_eq!(text(&scene(248 + 256, 248 + 512), 0, 0, 4, 4), corner);
    assert_eq!(text(&scene(0xFFF5, 0xFFF6), 3, 2, 4, 4), corner); // -11, -10
    assert_eq!(text(&scene(250, 249), 0, 0, 4, 3), ["5...", "....", ".4.."].map(String::from));
}

#[test]
fn pixel_layers_scroll_and_end_at_their_edges() {
    let scene = |x: i16, y: i16| {
        Scene::default()
            .video(1000, &CORNERS)
            .layer(
                3,
                &[(ADDRESS, 1000), (WIDTH, 4), (HEIGHT, 4), (SCROLL_X, x as u16), (SCROLL_Y, y as u16), (MODE, 2)],
            )
            .draw()
    };
    assert_eq!(text(&scene(0, 0), 0, 0, 6, 5), ["1..2..", ".55...", ".5....", "3..4..", "......"]);
    assert_eq!(text(&scene(1, 1), 0, 0, 4, 4), ["55..", "5...", "..4.", "...."]);
    assert_eq!(text(&scene(-2, -1), 0, 0, 7, 5), [".......", "..1..2.", "...55..", "...5...", "..3..4."]);
    assert_eq!(text(&scene(-126, -126), 125, 125, 3, 3), ["...", ".1.", "..5"]);
    // Far away in every direction, where a wrapping map would show again.
    for (x, y) in [(256, 0), (-256, 0), (0, 256), (0, -256), (i16::MIN, i16::MIN), (i16::MAX, i16::MAX)] {
        assert_eq!(text(&scene(x, y), 0, 0, 5, 2), [".....", "....."], "{x}, {y}");
    }
}

#[test]
fn a_full_screen_buffer_may_end_with_video_ram() {
    let m = Scene::default()
        .video(0xFFFF, &[7])
        .layer(0, &[(ADDRESS, 0xC000), (WIDTH, 128), (HEIGHT, 128), (MODE, 2)])
        .draw();
    assert_eq!(text(&m, 126, 126, 2, 2), ["..", ".7"]);
}

#[test]
fn what_cannot_be_drawn_stops() {
    let layer = |layer, address, size| VideoError::LayerRange { layer, address, size };
    let tiles = |address| Scene::default().layer(1, &[(ADDRESS, address), (MODE, 1)]);
    tiles(0xF800).draw();
    assert_eq!(tiles(0xF801).error(), layer(1, 0xF801, 2048));
    let pixels = |address| Scene::default().layer(2, &[(ADDRESS, address), (WIDTH, 128), (HEIGHT, 128), (MODE, 2)]);
    assert_eq!(pixels(0xC001).error(), layer(2, 0xC001, 16384));
    let no_height = Scene::default().layer(3, &[(WIDTH, 5), (MODE, 2)]);
    assert_eq!(no_height.error(), VideoError::LayerSize { layer: 3, width: 5, height: 0 });
    // Sprites are checked even where they do not show.
    let sprite = |image, attr| Scene::default().sprite(200, -128, -128, image, attr, 0);
    sprite(0xFC00, 7).draw();
    assert_eq!(sprite(0xFC01, 7).error(), VideoError::SpriteRange { sprite: 200, address: 0xFC01, size: 1024 });
    assert_eq!(sprite(0xFFF1, 1).error(), VideoError::SpriteRange { sprite: 200, address: 0xFFF1, size: 16 });
    assert_eq!(sprite(0, 0x81).error(), VideoError::SpriteAttr { sprite: 200, attr: 0x81 });
    // Nothing is checked while it is off.
    sprite(0xFFFF, 0xFE).draw();
    Scene::default().layer(0, &[(ADDRESS, 0xFFFF)]).draw();
}

#[test]
fn a_video_stop_happens_at_the_start_of_a_line() {
    // Vertical blank draws nothing, so a bad sprite only matters from line 0 of the next frame.
    let mut m = Scene::default().start();
    while m.line() != 130 {
        m.step().unwrap();
    }
    m.poke(0xF004, 0x81);
    let report = m.run_frames(1).unwrap_err();
    assert_eq!(m.cycles(), 160 * 1024);
    assert_eq!(
        report.to_string().lines().next(),
        Some("stopped: cannot draw: sprite 0 has $81 in ATTR, where bit 7 must be 0")
    );
    assert_eq!(m.step(), Err(report));
}

/// A line shows the state on its first cycle, so a change during line 9 shows from line 10.
#[test]
fn changes_show_from_the_next_line() {
    let mut m = Scene::default().start();
    m.run_frames(1).unwrap();
    let red_from = |m: &mut Machine, line| {
        while m.line() != line {
            m.step().unwrap();
        }
        poke(m, 0xF800, &[255, 0, 0]);
    };
    red_from(&mut m, 9);
    // The picture shown is still the one before, until line 128.
    while m.line() != 127 {
        m.step().unwrap();
        assert_eq!(pixel(&m, 0, 50), [0, 0, 0]);
    }
    while m.line() != 128 {
        m.step().unwrap();
    }
    assert_eq!((pixel(&m, 0, 9), pixel(&m, 0, 10), pixel(&m, 127, 127)), ([0, 0, 0], [255, 0, 0], [255, 0, 0]));
}
