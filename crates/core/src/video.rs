//! Draws one line at a time from video RAM, the layer registers, the sprite table and the palette.

use crate::machine::Machine;
use crate::memory::{PALETTE, RAM_START, SPRITES};
use crate::stop::Stop;
use alloc::vec::Vec;

/// Width and height of the screen.
pub const SCREEN: usize = 128;
/// Bytes in a picture: red, green, blue and 255 for each pixel, row by row.
pub const PICTURE_SIZE: usize = SCREEN * SCREEN * 4;

const LAYERS: usize = 4;
const LAYER_SIZE: usize = 16;
const SPRITE_COUNT: usize = 256;
const SPRITE_SIZE: usize = 8;
const VIDEO_SIZE: usize = 0x1_0000;
/// Tiles along each side of a layer's map.
const MAP_SIDE: usize = 32;

/// Something that cannot be drawn.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum VideoError {
    /// A tile map or pixel buffer runs past the end of video RAM.
    LayerRange {
        layer: u8,
        address: u16,
        size: usize,
    },
    /// A pixel buffer without a width or height.
    LayerSize {
        layer: u8,
        width: u8,
        height: u8,
    },
    SpriteRange {
        sprite: u8,
        address: u16,
        size: usize,
    },
    /// Bit 7 of `ATTR` is set.
    SpriteAttr {
        sprite: u8,
        attr: u8,
    },
}

/// The layer registers and the picture.
#[derive(Clone, Debug)]
pub(crate) struct Video {
    /// $FC00-$FC3F.
    pub layers: [u8; LAYERS * LAYER_SIZE],
    /// The picture being drawn, and the last one that was finished.
    pub drawing: Vec<u8>,
    pub finished: Vec<u8>,
}

impl Video {
    pub fn new() -> Video {
        let black = [0, 0, 0, 255].repeat(PICTURE_SIZE / 4);
        Video { layers: [0; LAYERS * LAYER_SIZE], drawing: black.clone(), finished: black }
    }
}

impl Video {
    /// Whether the registers hold values that a game can give them, or those from reset.
    pub fn accepts(layers: &[u8; LAYERS * LAYER_SIZE]) -> bool {
        layers.chunks_exact(LAYER_SIZE).all(|layer| layer[0] <= 2 && layer[8] <= 128 && layer[9] <= 128)
    }
}

/// Palette indexes for one line. Transparent pixels never reach it, so 0 is always the color of entry 0.
type Line = [u8; SCREEN];

/// A row of pixels to draw: a stored 0 is transparent, and others get an offset that wraps.
fn draw_pixels(target: &mut [u8], pixels: impl Iterator<Item = u8>, offset: u8) {
    for (target, pixel) in target.iter_mut().zip(pixels) {
        if pixel != 0 {
            *target = pixel.wrapping_add(offset);
        }
    }
}

struct Layer<'a> {
    number: u8,
    registers: &'a [u8],
}

impl Layer<'_> {
    fn word(&self, at: usize) -> u16 {
        u16::from_le_bytes([self.registers[at], self.registers[at + 1]])
    }

    fn check_range(&self, size: usize) -> Result<usize, Stop> {
        let address = self.word(6);
        if usize::from(address) + size > VIDEO_SIZE {
            return Err(Stop::Video(VideoError::LayerRange { layer: self.number, address, size }));
        }
        Ok(address.into())
    }

    /// Draw a line of the layer, or check it and stop.
    fn draw(&self, video: &[u8], y: usize, line: &mut Line) -> Result<(), Stop> {
        let (mode, color) = (self.registers[0], self.registers[1]);
        // Scrolling is signed, but maps wrap at 256 pixels, so for them only the low byte matters.
        let (scroll_x, scroll_y) = (self.word(2), self.word(4));
        match mode {
            1 => {
                let map = self.check_range(MAP_SIDE * MAP_SIDE * 2)?;
                let (left, row) = (usize::from(scroll_x & 255), (usize::from(scroll_y & 255) + y) & 255);
                let entries = &video[map + row / 8 * MAP_SIDE * 2..][..MAP_SIDE * 2];
                let mut x = 0;
                while x < SCREEN {
                    let column = (left + x) & 255;
                    let entry = u16::from_le_bytes([entries[column / 8 * 2], entries[column / 8 * 2 + 1]]);
                    let (skipped, flip_x, flip_y) = (column % 8, entry & 0x0400 != 0, entry & 0x0800 != 0);
                    let tile_row = if flip_y { 7 - row % 8 } else { row % 8 };
                    let pixels = &video[usize::from(entry & 0x3FF) * 64 + tile_row * 8..][..8];
                    let offset = ((entry >> 12) as u8 * 16).wrapping_add(color);
                    let target = &mut line[x..SCREEN.min(x + 8 - skipped)];
                    if flip_x {
                        draw_pixels(target, pixels.iter().rev().skip(skipped).copied(), offset);
                    } else {
                        draw_pixels(target, pixels[skipped..].iter().copied(), offset);
                    }
                    x += 8 - skipped;
                }
            }
            2 => {
                let (width, height) = (self.registers[8], self.registers[9]);
                if width == 0 || height == 0 {
                    return Err(Stop::Video(VideoError::LayerSize { layer: self.number, width, height }));
                }
                let (width, height) = (i32::from(width), i32::from(height));
                let start = self.check_range((width * height) as usize)? as i32;
                let (left, row) = (i32::from(scroll_x as i16), i32::from(scroll_y as i16) + y as i32);
                // The part of the screen that the buffer covers.
                let (from, to) = ((-left).clamp(0, SCREEN as i32), (width - left).clamp(0, SCREEN as i32));
                if (0..height).contains(&row) && from < to {
                    let pixels = &video[(start + row * width + left + from) as usize..][..(to - from) as usize];
                    draw_pixels(&mut line[from as usize..to as usize], pixels.iter().copied(), color);
                }
            }
            _ => {}
        }
        Ok(())
    }
}

/// A sprite that touches the line being drawn.
#[derive(Clone, Copy, Default)]
struct Sprite {
    x: i8,
    color: u8,
    flip_x: bool,
    side: u8,
    /// Where its row of pixels is in video RAM.
    pixels: u16,
}

/// The sprites of each layer that touch a line, lowest number first.
struct Sprites {
    lists: [[Sprite; SPRITE_COUNT]; LAYERS],
    counts: [usize; LAYERS],
}

impl Sprites {
    /// Check every sprite that is on, and collect those that touch a line.
    fn find(table: &[u8], y: usize) -> Result<Sprites, Stop> {
        let mut found = Sprites { lists: [[Sprite::default(); SPRITE_COUNT]; LAYERS], counts: [0; LAYERS] };
        for (number, entry) in (0..=255).zip(table.as_chunks::<SPRITE_SIZE>().0) {
            let &[x, top, image_lo, image_hi, attr, color, _, _] = entry;
            if attr & 1 == 0 {
                continue;
            }
            if attr & 0x80 != 0 {
                return Err(Stop::Video(VideoError::SpriteAttr { sprite: number, attr }));
            }
            let side = 4usize << (attr >> 1 & 3);
            let address = u16::from_le_bytes([image_lo, image_hi]);
            let size = side * side;
            if usize::from(address) + size > VIDEO_SIZE {
                return Err(Stop::Video(VideoError::SpriteRange { sprite: number, address, size }));
            }
            let row = y as i32 - i32::from(top as i8);
            if !(0..side as i32).contains(&row) {
                continue;
            }
            let row = if attr & 0x10 != 0 { side - 1 - row as usize } else { row as usize };
            let layer = usize::from(attr >> 5 & 3);
            found.lists[layer][found.counts[layer]] = Sprite {
                x: x as i8,
                color,
                flip_x: attr & 8 != 0,
                side: side as u8,
                pixels: address + (row * side) as u16,
            };
            found.counts[layer] += 1;
        }
        Ok(found)
    }
}

impl Sprite {
    fn draw(self, video: &[u8], line: &mut Line) {
        let (x, side) = (i32::from(self.x), i32::from(self.side));
        let from = x.max(0);
        let to = (x + side).min(SCREEN as i32);
        if from >= to {
            return;
        }
        let skipped = (from - x) as usize;
        let pixels = &video[usize::from(self.pixels)..][..side as usize];
        let target = &mut line[from as usize..to as usize];
        if self.flip_x {
            draw_pixels(target, pixels.iter().rev().skip(skipped).copied(), self.color);
        } else {
            draw_pixels(target, pixels[skipped..].iter().copied(), self.color);
        }
    }
}

impl Machine {
    /// The last picture that was finished: red, green, blue and 255 for each of 128×128 pixels.
    pub fn picture(&self) -> &[u8] {
        &self.video_unit.finished
    }

    /// Draw a visible line from the state at this moment.
    pub(crate) fn draw_line(&mut self, y: usize) -> Result<(), Stop> {
        let ram = |address: u16, size: usize| &self.ram[usize::from(address - RAM_START)..][..size];
        let sprites = Sprites::find(ram(SPRITES, SPRITE_COUNT * SPRITE_SIZE), y)?;
        let mut line = [0; SCREEN];
        for (number, registers) in (0u8..).zip(self.video_unit.layers.chunks_exact(LAYER_SIZE)) {
            Layer { number, registers }.draw(&self.video, y, &mut line)?;
            let layer = usize::from(number);
            for sprite in &sprites.lists[layer][..sprites.counts[layer]] {
                sprite.draw(&self.video, &mut line);
            }
        }
        let palette = ram(PALETTE, 256 * 4).as_chunks::<4>().0;
        let target = self.video_unit.drawing[y * SCREEN * 4..].as_chunks_mut::<4>().0;
        for (target, index) in target.iter_mut().zip(line) {
            let [r, g, b, _] = palette[usize::from(index)];
            *target = [r, g, b, 255];
        }
        Ok(())
    }

    /// Every visible line is drawn, so show the picture and start on the next.
    pub(crate) fn finish_picture(&mut self) {
        core::mem::swap(&mut self.video_unit.drawing, &mut self.video_unit.finished);
    }
}
