//! Sprites: 512 records in the sprite table, and how a line of the screen shows them.
//!
//! The records are read again only after something has written to the table. The result is the same
//! as reading them on every line, which would take most of the time.

use crate::float;
use crate::machine::Machine;
use crate::memory::{PALETTES, SPRITES};
use crate::model::Model;
use crate::sharp::{Row, SCALE};
use crate::stop::Stop;
use crate::video::{
    ADD, BLEND, DIRECT, INDEXED, KIND, MIX, MOST_WIDTH, PALETTE_SIZE, TRANSFORM, VideoError, blend, look_up_color,
    steps,
};
use alloc::vec::Vec;
use core::ops::Range;
use slime_state::{Reader, StateError, Writer};

pub const SPRITE_COUNT: usize = 512;
/// Bytes in one record.
pub const SPRITE_SIZE: usize = 32;
/// The most pixels along the side of a sprite's image.
const LARGEST: u16 = 256;

// Bits of `MODE` that layers do not have.
const FLIP_X: u16 = 0x100;
const FLIP_Y: u16 = 0x200;
const LAYER_SHIFT: u16 = 10;
/// Cut the sprite as its layer is.
const CUT: u16 = 0x1000;
const ALL_MODES: u16 = KIND | TRANSFORM | MIX | ADD | FLIP_X | FLIP_Y | 3 << LAYER_SHIFT | CUT;

/// What is wrong with a sprite's record.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum SpriteError {
    Mode(u16),
    Palette(u16),
    Alpha(u16),
    Size {
        width: u16,
        height: u16,
    },
    /// Direct pixels at an odd address.
    Odd(u32),
    /// Pixels that are not all in video RAM.
    Range {
        address: u32,
        size: u32,
    },
}

/// A sprite that is on, as worked out from its record.
#[derive(Clone, Debug)]
struct Sprite {
    number: u16,
    mode: u16,
    palette: u16,
    alpha: u16,
    /// The place of its first pixel in video RAM.
    pixels: usize,
    width: i64,
    height: i64,
    left: i64,
    top: i64,
    /// How far a point in the image moves for a pixel right and down, if it is transformed.
    steps: Option<[i64; 4]>,
    /// The lines of the screen that it may be on. No others.
    lines: Range<i64>,
}

/// Part of a line that a sprite covers.
#[derive(Clone, Debug)]
struct Span {
    /// Its place in the list of sprites.
    sprite: usize,
    columns: Range<usize>,
}

#[derive(Clone, Debug, Default)]
pub(crate) struct Sprites {
    /// Whether the table has been written since it was read.
    pub changed: bool,
    /// The sprites that are on, by number.
    list: Vec<Sprite>,
    /// The spans of the line being drawn, from the highest number down.
    spans: Vec<Span>,
    /// The places in the list of those that may be on that line and were not left out, also from the
    /// highest number down. Only for the smaller pixels of [`crate::sharp`], some of which a sprite can
    /// cover on a line where it has none of the console's.
    near: Vec<usize>,
    /// One bit for each sprite that was left out of a line of the picture being drawn.
    lost: [u64; SPRITE_COUNT / 64],
    /// How many were left out of the last finished picture.
    pub lost_count: u16,
}

impl Sprite {
    /// `None` if the sprite is off or scaled to nothing.
    fn read<M: Model>(
        number: u16,
        record: &[u8; SPRITE_SIZE],
        video_size: usize,
    ) -> Result<Option<Sprite>, SpriteError> {
        let word = |offset: usize| u16::from_le_bytes([record[offset], record[offset + 1]]);
        let signed = |offset: usize| i64::from(word(offset) as i16);
        let mode = word(12);
        if mode & KIND == 0 {
            return Ok(None);
        }
        if mode & !ALL_MODES != 0 || ![INDEXED, DIRECT].contains(&(mode & KIND)) {
            return Err(SpriteError::Mode(mode));
        }
        let (palette, alpha) = (word(14), word(24));
        if palette > 0x0FFF {
            return Err(SpriteError::Palette(palette));
        }
        if alpha > 256 {
            return Err(SpriteError::Alpha(alpha));
        }
        let (width, height) = (word(8), word(10));
        if !(1..=LARGEST).contains(&width) || !(1..=LARGEST).contains(&height) {
            return Err(SpriteError::Size { width, height });
        }
        let address = u32::from(word(4)) | u32::from(word(6)) << 16;
        let is_direct = mode & KIND == DIRECT;
        if is_direct && !address.is_multiple_of(2) {
            return Err(SpriteError::Odd(address));
        }
        let size = u32::from(width) * u32::from(height) * if is_direct { 2 } else { 1 };
        let start = address.checked_sub(M::VIDEO.start).map(|start| start as usize);
        let Some(pixels) = start.filter(|start| start + size as usize <= video_size) else {
            return Err(SpriteError::Range { address, size });
        };
        let (width, height, left, top) = (i64::from(width), i64::from(height), signed(0), signed(2));
        let mut sprite = Sprite {
            number,
            mode,
            palette,
            alpha,
            pixels,
            width,
            height,
            left,
            top,
            steps: None,
            lines: top..top + height,
        };
        if mode & TRANSFORM != 0 {
            let (scale_x, scale_y, shear) = (signed(18), signed(20), signed(22));
            let Some(steps) = steps(float::sin_cos(word(16)), scale_x, scale_y, shear) else { return Ok(None) };
            sprite.steps = Some(steps);
            // No corner is farther from the middle than this, whatever the angle.
            let far = (width * scale_x.abs() + height * scale_y.abs() * (256 + shear.abs()) / 256) / 512 + 2;
            let middle = top + height / 2;
            sprite.lines = middle - far..middle + far + 1;
        }
        Ok(Some(sprite))
    }

    /// The point of the image at the first column of a row, in 16.16 fixed point, and its step for
    /// each column.
    fn walk(&self, [du, ru, dv, rv]: [i64; 4], Row { y, half }: Row) -> [i64; 4] {
        // Pixels are looked up at their middles, so count in halves of them.
        let (h, k) = (2 * self.left + self.width, 2 * self.top + self.height);
        let (h, k) = (1 - (h << half), 2 * y + 1 - (k << half));
        let start = |size: i64, right: i64, down: i64| ((size << 16 << half) + h * right + k * down) >> (1 + half);
        [start(self.width, du, ru), start(self.height, dv, rv), du >> half, dv >> half]
    }

    /// The columns of a row where the sprite is, from those it may use.
    fn columns(&self, row: Row, allowed: Range<usize>) -> Range<usize> {
        let allowed = allowed.start as i64..allowed.end as i64;
        let columns = match self.steps {
            None => overlap(allowed, self.left << row.half..(self.left + self.width) << row.half),
            Some(steps) => {
                let [u, v, du, dv] = self.walk(steps, row);
                let across = where_inside(u, du, self.width << 16, allowed);
                where_inside(v, dv, self.height << 16, across)
            }
        };
        if columns.is_empty() { 0..0 } else { columns.start as usize..columns.end as usize }
    }

    /// Look up the colors for some columns of a row, all of which are in the image. Clear ones are 0.
    fn colors<M: Model>(&self, machine: &Machine<M>, row: Row, start: usize, out: &mut [u16]) {
        let palette = &machine.tables[(PALETTES - SPRITES) as usize + usize::from(self.palette >> 8) * PALETTE_SIZE..];
        let palette = palette.first_chunk().expect("there are 16 palettes");
        let offset = self.palette as u8;
        let (width, height) = (self.width as usize, self.height as usize);
        let image = &machine.video[self.pixels..];
        let flip = |at: usize, size: usize, flag: u16| if self.mode & flag != 0 { size - 1 - at } else { at };
        if self.mode & KIND == INDEXED {
            let image = &image[..width * height];
            self.look_up(row, start, out, |u, v| {
                let (x, y) = (flip(u >> 16, width, FLIP_X), flip(v >> 16, height, FLIP_Y));
                look_up_color(palette, image[y * width + x], offset)
            });
            return;
        }
        let image = image[..width * height * 2].as_chunks::<2>().0;
        if let Some(sharp) = machine.sharp.as_ref().filter(|_| row.is_sharp()) {
            self.look_up(row, start, out, |u, v| {
                let (x, y) = (flip(u >> 15, width * SCALE, FLIP_X), flip(v >> 15, height * SCALE, FLIP_Y));
                let place = y / SCALE * width + x / SCALE;
                sharp.pixel(self.pixels / 2 + place, [x % SCALE, y % SCALE], u16::from_le_bytes(image[place]))
            });
        } else {
            self.look_up(row, start, out, |u, v| {
                let (x, y) = (flip(u >> 16, width, FLIP_X), flip(v >> 16, height, FLIP_Y));
                u16::from_le_bytes(image[y * width + x])
            });
        }
    }

    /// `pixel` gets each point of the image in 16.16 fixed point.
    #[inline(always)]
    fn look_up(&self, row: Row, start: usize, out: &mut [u16], pixel: impl Fn(usize, usize) -> u16) {
        let x = start as i64;
        match self.steps {
            None => {
                let step = 0x1_0000 >> row.half;
                let (left, top) = (self.left << row.half, self.top << row.half);
                let (column, v) = ((x - left) as usize, (row.y - top) as usize * step);
                for (column, out) in (column..).zip(out) {
                    *out = pixel(column * step, v);
                }
            }
            Some(steps) => {
                let [mut u, mut v, du, dv] = self.walk(steps, row);
                (u, v) = (u + x * du, v + x * dv);
                for out in out {
                    *out = pixel(u as usize, v as usize);
                    u += du;
                    v += dv;
                }
            }
        }
    }
}

fn overlap(a: Range<i64>, b: Range<i64>) -> Range<i64> {
    a.start.max(b.start)..a.end.min(b.end)
}

/// The part of `range` where `start + x * step` is at least 0 and less than `limit`.
pub(crate) fn where_inside(start: i64, step: i64, limit: i64, range: Range<i64>) -> Range<i64> {
    let inside = match step {
        0 if (0..limit).contains(&start) => return range,
        0 => 0..0,
        1.. => -start.div_euclid(step)..-(start - limit).div_euclid(step),
        _ => (start - limit).div_euclid(-step) + 1..start.div_euclid(-step) + 1,
    };
    overlap(range, inside)
}

impl<M: Model> Machine<M> {
    /// Read the sprite table again if it has changed.
    fn read_sprites(&mut self) -> Result<(), Stop> {
        if !self.sprites.changed {
            return Ok(());
        }
        self.sprites.list.clear();
        let records = self.tables[..SPRITE_COUNT * SPRITE_SIZE].as_chunks().0;
        for (number, record) in (0..).zip(records) {
            let sprite = Sprite::read::<M>(number, record, self.video.len());
            let sprite = sprite.map_err(|problem| Stop::Video(VideoError::Sprite { number, problem }))?;
            self.sprites.list.extend(sprite);
        }
        self.sprites.changed = false;
        Ok(())
    }

    /// Find what each sprite covers on a line, and leave out those past the limit.
    /// `cuts` gives the columns that each layer may use on this line.
    pub(crate) fn place_sprites(&mut self, y: usize, cuts: &[Range<usize>; 4]) -> Result<(), Stop> {
        self.read_sprites()?;
        let Sprites { list, spans, near, lost, .. } = &mut self.sprites;
        spans.clear();
        near.clear();
        let mut room = M::SPRITE_PIXELS;
        // The highest numbers are in front, so they come first.
        for (place, sprite) in list.iter().enumerate().rev() {
            if !sprite.lines.contains(&(y as i64)) {
                continue;
            }
            let layer = usize::from(sprite.mode >> LAYER_SHIFT & 3);
            let allowed = if sprite.mode & CUT != 0 { cuts[layer].clone() } else { 0..M::WIDTH };
            let columns = sprite.columns(Row::line(y), allowed);
            if self.sharp.is_some() && columns.len() <= room {
                near.push(place);
            }
            if columns.is_empty() {
                continue;
            }
            if columns.len() > room {
                room = 0; // those behind it are left out too
                lost[usize::from(sprite.number / 64)] |= 1 << (sprite.number % 64);
                continue;
            }
            room -= columns.len();
            spans.push(Span { sprite: place, columns });
        }
        Ok(())
    }

    /// Draw the sprites of one layer over a line, from the lowest number up.
    pub(crate) fn draw_sprites(&self, y: usize, layer: u16, line: &mut [u16]) {
        let mut colors = [0; MOST_WIDTH]; // each span replaces its part
        for span in self.sprites.spans.iter().rev() {
            let sprite = &self.sprites.list[span.sprite];
            if sprite.mode >> LAYER_SHIFT & 3 != layer {
                continue;
            }
            let colors = &mut colors[span.columns.clone()];
            sprite.colors(self, Row::line(y), span.columns.start, colors);
            blend(&mut line[span.columns.clone()], colors, sprite.mode & BLEND, sprite.alpha);
        }
    }

    /// Whether any sprite of the line has to be worked out for the smaller pixels. `any` says whether the
    /// 3D unit has drawn something.
    pub(crate) fn sprites_need_sharp(&self, any: bool) -> bool {
        self.sprites.near.iter().any(|&place| {
            let sprite = &self.sprites.list[place];
            sprite.steps.is_some() || any && sprite.mode & KIND == DIRECT
        })
    }

    /// Draw the sprites of one layer over a row of the smaller pixels of the line that was placed last.
    /// `cut` is what the layer may use, in those pixels.
    pub(crate) fn draw_sharp_sprites(&self, row: Row, layer: u16, cut: &Range<usize>, line: &mut [u16]) {
        let mut colors = [0; MOST_WIDTH];
        for &place in self.sprites.near.iter().rev() {
            let sprite = &self.sprites.list[place];
            if sprite.mode >> LAYER_SHIFT & 3 != layer {
                continue;
            }
            let allowed = if sprite.mode & CUT != 0 { cut.clone() } else { 0..line.len() };
            let columns = sprite.columns(row, allowed);
            let colors = &mut colors[columns.clone()];
            sprite.colors(self, row, columns.start, colors);
            blend(&mut line[columns], colors, sprite.mode & BLEND, sprite.alpha);
        }
    }
}

impl Sprites {
    /// The picture is finished, so count what it left out and start again.
    pub fn finish_picture(&mut self) {
        self.lost_count = self.lost.iter().map(|bits| bits.count_ones() as u16).sum();
        self.lost = Default::default();
    }

    /// Write what a save state needs, which is all but what follows from the sprite table.
    pub fn write(&self, to: &mut Writer) {
        let Sprites { changed: _, list: _, spans: _, near: _, lost, lost_count } = self;
        to.value(lost);
        to.value(lost_count);
    }

    pub fn read(from: &mut Reader) -> Result<Sprites, StateError> {
        // The table is read again before the next line.
        Ok(Sprites { changed: true, lost: from.value()?, lost_count: from.value()?, ..Sprites::default() })
    }
}
