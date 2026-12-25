//! Draws one line at a time from video RAM, the layer registers and the palettes.
//!
//! The screen's size is in the [`Model`], and nothing else here depends on what it is.

use crate::float;
use crate::machine::Machine;
use crate::memory::{BACKDROP, LAYERS, PALETTES, SPRITES};
use crate::model::{Model, Two};
use crate::sharp::{Row, SCALE};
use crate::sprite::SpriteError;
use crate::sprite::where_inside;
use crate::stop::Stop;
use alloc::vec::Vec;
use core::ops::Range;
use slime_state::{Reader, StateError, Writer, check};

/// Pixels across the screen of Game Slime 2.
pub const WIDTH: usize = Two::WIDTH;
/// Pixels down that screen.
pub const HEIGHT: usize = Two::HEIGHT;
/// Bytes in its picture: red, green, blue and 255 for each pixel, row by row.
pub const PICTURE_SIZE: usize = WIDTH * HEIGHT * 4;

/// The most pixels across the screen of any model.
pub(crate) const MOST_WIDTH: usize = 640;

const LAYER_COUNT: usize = 4;
/// Bytes from the registers of one layer to those of the next.
const LAYER_STRIDE: u32 = 0x40;
/// Words of registers that each layer has.
const LAYER_WORDS: usize = 25;
/// Pixels along the side of a tile.
const TILE: usize = 8;
/// The most pixels along the side of a layer.
const LARGEST: u16 = 4096;

/// The top bit of a color that is not clear.
pub(crate) const SOLID: u16 = 0x8000;
/// Bytes in one palette.
pub(crate) const PALETTE_SIZE: usize = 512;

// Bits of `MODE`. Those that sprites have too are public.
pub(crate) const KIND: u16 = 3;
const TILES: u16 = 1;
pub(crate) const INDEXED: u16 = 2;
pub(crate) const DIRECT: u16 = 3;
const WRAP: u16 = 4;
pub(crate) const TRANSFORM: u16 = 8;
const LINES: u16 = 16;
pub(crate) const BLEND: u16 = 96;
pub(crate) const MIX: u16 = 32;
pub(crate) const ADD: u16 = 64;
const ALL_MODES: u16 = 127;

/// Something that cannot be drawn.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum VideoError {
    /// Pixels or a map that are not all in video RAM.
    Range {
        layer: u8,
        what: &'static str,
        address: u32,
        size: u32,
    },
    /// Direct pixels at an odd address.
    Odd {
        layer: u8,
        address: u32,
    },
    Size {
        layer: u8,
        width: u16,
        height: u16,
    },
    /// A map that is not 64 or 128 tiles on each side.
    MapSize {
        layer: u8,
        width: u16,
        height: u16,
    },
    /// A tile whose pixels are not all in video RAM.
    Tile {
        layer: u8,
        tile: u16,
    },
    /// A tile entry with a bit that must be 0.
    Entry {
        layer: u8,
        entry: u32,
    },
    /// A record of a line table that is at an odd address or not in memory.
    LineTable {
        layer: u8,
        address: u32,
    },
    Sprite {
        number: u16,
        problem: SpriteError,
    },
}

/// The registers of all layers.
type Layers = [[u16; LAYER_WORDS]; LAYER_COUNT];

/// The registers and the picture.
#[derive(Clone, Debug)]
pub(crate) struct Video {
    pub backdrop: u16,
    pub layers: Layers,
    /// The picture being drawn, and the last one that was finished.
    pub drawing: Vec<u8>,
    pub finished: Vec<u8>,
}

/// The layer that a register belongs to, and which of its words it is.
fn layer_word(address: u32) -> Option<(usize, usize)> {
    let offset = address.checked_sub(LAYERS)?;
    let (layer, word) = ((offset / LAYER_STRIDE) as usize, (offset % LAYER_STRIDE / 2) as usize);
    (layer < LAYER_COUNT && word < LAYER_WORDS).then_some((layer, word))
}

impl Video {
    pub fn new<M: Model>() -> Video {
        const { assert!(M::WIDTH <= MOST_WIDTH) };
        let black = [0, 0, 0, 255].repeat(M::WIDTH * M::HEIGHT);
        Video { backdrop: 0, layers: [[0; LAYER_WORDS]; LAYER_COUNT], drawing: black.clone(), finished: black }
    }

    fn layer(&self, number: u8) -> Layer<'_> {
        Layer { number, words: &self.layers[usize::from(number)] }
    }

    pub fn has_register(address: u32) -> bool {
        address == BACKDROP || layer_word(address).is_some()
    }

    /// Whether a register can hold a value. `None` if there is no such register.
    pub fn accepts<M: Model>(address: u32, value: u16) -> Option<bool> {
        if address == BACKDROP {
            return Some(true);
        }
        let (_, word) = layer_word(address)?;
        Some(match word * 2 {
            0 => value <= ALL_MODES && value & (TRANSFORM | LINES) != TRANSFORM | LINES,
            2 => value <= 0x0FFF,
            // The high words of addresses.
            6 | 10 | 38 => value <= ((M::ADDRESSES - 1) >> 16) as u16,
            12 | 14 => value <= LARGEST,
            40 => value <= 256,
            42 | 46 => usize::from(value) <= M::WIDTH,
            44 | 48 => usize::from(value) <= M::HEIGHT,
            _ => true,
        })
    }

    pub fn load(&self, address: u32) -> u16 {
        match layer_word(address) {
            Some((layer, word)) => self.layers[layer][word],
            None => self.backdrop,
        }
    }

    pub fn store(&mut self, address: u32, value: u16) {
        match layer_word(address) {
            Some((layer, word)) => self.layers[layer][word] = value,
            None => self.backdrop = value,
        }
    }

    /// Write the registers into a save state.
    pub fn write(&self, to: &mut Writer) {
        let Video { backdrop, layers, drawing: _, finished: _ } = self;
        to.value(backdrop);
        to.value(layers);
    }

    /// The registers from a save state: the backdrop and the layers.
    pub fn read(from: &mut Reader) -> Result<(u16, Layers), StateError> {
        let backdrop = from.value()?;
        let layers: Layers = from.value()?;
        for (layer, words) in (0..).zip(&layers) {
            for (word, &value) in (0..).zip(words) {
                let address = LAYERS + layer * LAYER_STRIDE + word * 2;
                check(Video::accepts::<Two>(address, value) == Some(true), "the layers")?;
            }
        }
        Ok((backdrop, layers))
    }
}

/// Where the pixels of a line are in a layer: a point in 16.16 fixed point, and its step for each
/// pixel to the right.
#[derive(Clone, Copy)]
struct Walk {
    u: i64,
    v: i64,
    du: i64,
    dv: i64,
}

impl Walk {
    /// Whether this is a row of smaller pixels that shows the layer just enlarged, from the left half of a
    /// pixel on and without its edges.
    fn is_enlarged(&self, count: usize, width: usize, height: usize) -> bool {
        let size = (width as i64) << 16;
        (self.du, self.dv, self.u >> 15 & 1) == (0x1_0000 / SCALE as i64, 0, 0)
            && count.is_multiple_of(SCALE)
            && where_inside(self.u, self.du, size, 0..count as i64) == (0..count as i64)
            && (0..(height as i64) << 16).contains(&self.v)
    }

    /// Look up the pixel at each point, which `pixel` gets in 16.16 fixed point. Outside the layer, pixels
    /// are clear or the layer repeats.
    #[inline(always)]
    fn look_up(self, out: &mut [u16], width: usize, height: usize, wrap: bool, mut pixel: impl FnMut(i64, i64) -> u16) {
        let Walk { mut u, mut v, mut du, mut dv } = self;
        let (width, height) = ((width as i64) << 16, (height as i64) << 16);
        if wrap {
            // Everything is less than the layer's size from here, so one subtraction wraps it.
            (u, du) = (u.rem_euclid(width), du.rem_euclid(width));
            (v, dv) = (v.rem_euclid(height), dv.rem_euclid(height));
            for out in out {
                *out = pixel(u, v);
                u += du;
                v += dv;
                u -= if u >= width { width } else { 0 };
                v -= if v >= height { height } else { 0 };
            }
        } else {
            let columns = where_inside(v, dv, height, where_inside(u, du, width, 0..out.len() as i64));
            if columns.is_empty() {
                return out.fill(0);
            }
            let (first, end) = (columns.start as usize, columns.end as usize);
            out[..first].fill(0);
            out[end..].fill(0);
            (u, v) = (u + first as i64 * du, v + first as i64 * dv);
            for out in &mut out[first..end] {
                *out = pixel(u, v);
                u += du;
                v += dv;
            }
        }
    }
}

/// Look an index up in a palette. The result is 0 if it is clear.
#[inline(always)]
pub(crate) fn look_up_color(palette: &[u8; PALETTE_SIZE], index: u8, offset: u8) -> u16 {
    let at = usize::from(index.wrapping_add(offset)) * 2;
    let color = u16::from_le_bytes([palette[at], palette[at + 1]]);
    if index == 0 { 0 } else { color }
}

/// How far a point in an image moves for a pixel of the screen right (`du`, `dv`) and down (`ru`, `rv`),
/// in the order `du`, `ru`, `dv`, `rv`. The formulas are from the spec. `None` if a scale is 0.
pub(crate) fn steps((sin, cos): (i64, i64), scale_x: i64, scale_y: i64, shear: i64) -> Option<[i64; 4]> {
    if scale_x == 0 || scale_y == 0 {
        return None;
    }
    let (scale_x, scale_y) = (scale_x << 14, scale_y << 14);
    Some([
        (cos * 256 + sin * shear) / scale_x,
        (sin * 256 - cos * shear) / scale_x,
        -sin * 256 / scale_y,
        cos * 256 / scale_y,
    ])
}

struct Layer<'a> {
    number: u8,
    words: &'a [u16; LAYER_WORDS],
}

impl Layer<'_> {
    fn word(&self, offset: usize) -> u16 {
        self.words[offset / 2]
    }

    fn signed(&self, offset: usize) -> i64 {
        i64::from(self.word(offset) as i16)
    }

    fn long(&self, offset: usize) -> u32 {
        u32::from(self.word(offset)) | u32::from(self.word(offset + 2)) << 16
    }

    /// Whether it can have something else for each of the smaller pixels. `any` says whether the 3D unit
    /// has drawn something.
    fn needs_sharp(&self, any: bool) -> bool {
        let mode = self.word(0);
        mode & KIND != 0 && (mode & (TRANSFORM | LINES) != 0 || any && mode & KIND == DIRECT)
    }

    /// The columns of the screen that the layer may use on a line.
    fn columns<M: Model>(&self, y: usize) -> Range<usize> {
        let cut = |offset| usize::from(self.word(offset));
        if (cut(44)..M::HEIGHT - cut(48)).contains(&y) { cut(42)..M::WIDTH - cut(46) } else { 0..0 }
    }

    /// The bytes of video RAM from the address in a register on.
    fn range<'a, M: Model>(
        &self,
        machine: &'a Machine<M>,
        what: &'static str,
        offset: usize,
        size: usize,
    ) -> Result<&'a [u8], Stop> {
        let address = self.long(offset);
        let video = &machine.video;
        let bytes = address.checked_sub(M::VIDEO.start).and_then(|start| video.get(start as usize..)?.get(..size));
        bytes.ok_or(Stop::Video(VideoError::Range { layer: self.number, what, address, size: size as u32 }))
    }

    /// The record of a line in the layer's line table.
    fn line_record<M: Model>(&self, machine: &Machine<M>, line: i64) -> Result<[i64; 4], Stop> {
        let address = self.long(36).wrapping_add((line * 16) as u32);
        let record = machine.bytes(address).and_then(|bytes| bytes.first_chunk::<16>());
        let Some(record) = record.filter(|_| address.is_multiple_of(2)) else {
            return Err(Stop::Video(VideoError::LineTable { layer: self.number, address }));
        };
        Ok([0, 1, 2, 3].map(|field| i64::from(i32::from_le_bytes(record.as_chunks::<4>().0[field]))))
    }

    /// The same for one of the two rows of smaller pixels in a line. They are a quarter of the way to the
    /// records before and after it, if the three go on evenly. A table can also have a cut in it, such as a
    /// horizon, and there both rows are as the line is.
    fn sharp_record<M: Model>(&self, machine: &Machine<M>, row: Row) -> Result<[i64; 4], Stop> {
        let line = row.y >> 1;
        let now = self.line_record(machine, line)?;
        let near =
            |line| if (0..M::HEIGHT as i64).contains(&line) { self.line_record(machine, line).ok() } else { None };
        let (Some(before), Some(after)) = (near(line - 1), near(line + 1)) else { return Ok(now) };
        let steps: [_; 4] = core::array::from_fn(|i| (now[i] - before[i], after[i] - now[i]));
        let even = steps.iter().all(|&(a, b)| {
            let small = |step: i64| step.abs() <= 0x1_0000;
            small(a) && small(b) || a.signum() == b.signum() && a.abs() <= b.abs() * 4 && b.abs() <= a.abs() * 4
        });
        if !even {
            return Ok(now);
        }
        let quarter = |(a, b): (i64, i64)| if row.y & 1 == 0 { -a >> 2 } else { b >> 2 };
        Ok(core::array::from_fn(|i| now[i] + quarter(steps[i])))
    }

    /// Where the pixels of a row are, from the column `x` on. `None` if the layer is scaled to nothing.
    fn walk<M: Model>(&self, machine: &Machine<M>, row: Row, x: usize) -> Result<Option<Walk>, Stop> {
        let (x, half) = (x as i64, row.half);
        let mode = self.word(0);
        if mode & LINES != 0 {
            if row.is_sharp() {
                // The middle of the first small pixel is a quarter to the left of the line's first pixel.
                let [u, v, du, dv] = self.sharp_record(machine, row)?;
                let place = |start: i64, step: i64| start + (((2 * x - 1) * step) >> 2);
                return Ok(Some(Walk { u: place(u, du), v: place(v, dv), du: du >> 1, dv: dv >> 1 }));
            }
            let [u, v, du, dv] = self.line_record(machine, row.y)?;
            return Ok(Some(Walk { u: u + x * du, v: v + x * dv, du, dv }));
        }
        let transform = || steps(float::sin_cos(self.word(28)), self.signed(30), self.signed(32), self.signed(34));
        let steps = if mode & TRANSFORM != 0 { transform() } else { Some([0x1_0000, 0, 0, 0x1_0000]) };
        let Some([du, ru, dv, rv]) = steps else { return Ok(None) };
        // Pixels are looked up at their middles, so count in halves of them.
        let (h, k) = (2 * (x - (self.signed(24) << half)) + 1, 2 * (row.y - (self.signed(26) << half)) + 1);
        let position = |offset| i64::from(self.long(offset) as i32);
        Ok(Some(Walk {
            u: position(16) + ((h * du + k * ru) >> (1 + half)),
            v: position(20) + ((h * dv + k * rv) >> (1 + half)),
            du: du >> half,
            dv: dv >> half,
        }))
    }

    /// Look up the layer's colors for some columns of a row. Clear ones become 0.
    fn colors<M: Model>(
        &self,
        machine: &Machine<M>,
        row: Row,
        columns: Range<usize>,
        out: &mut [u16],
    ) -> Result<(), Stop> {
        let (mode, video) = (self.word(0), &machine.video[..]);
        let (width, height) = (self.word(12), self.word(14));
        let wrap = mode & WRAP != 0;
        let palettes = machine.tables[(PALETTES - SPRITES) as usize..].as_chunks::<PALETTE_SIZE>().0;
        let (palette, offset) = (usize::from(self.word(2) >> 8), self.word(2) as u8);

        let tiles = mode & KIND == TILES;
        if tiles && !([64, 128].contains(&width) && [64, 128].contains(&height)) {
            return Err(Stop::Video(VideoError::MapSize { layer: self.number, width, height }));
        }
        if width == 0 || height == 0 {
            return Err(Stop::Video(VideoError::Size { layer: self.number, width, height }));
        }
        let (width, height) = (usize::from(width), usize::from(height));
        if tiles {
            let map = self.range(machine, "map", 8, width * height * 4)?.as_chunks::<4>().0;
            // Only the tiles that are shown have to be in video RAM.
            let images =
                self.long(4).checked_sub(M::VIDEO.start).and_then(|start| video.get(start as usize..)).unwrap_or(&[]);
            let Some(walk) = self.walk(machine, row, columns.start)? else { return Ok(()) };
            let clear = &[0; TILE * TILE];
            let mut error = None;
            // Neighboring pixels are usually in the same tile.
            let (mut last, mut entry, mut image) = (usize::MAX, 0, clear);
            walk.look_up(out, width * TILE, height * TILE, wrap, |u, v| {
                let (x, y) = ((u >> 16) as usize, (v >> 16) as usize);
                let place = y / TILE * width + x / TILE;
                if place != last {
                    last = place;
                    entry = u32::from_le_bytes(map[place]);
                    let number = entry as u16;
                    let found = images.get(usize::from(number) * TILE * TILE..).and_then(|image| image.first_chunk());
                    image = found.unwrap_or(clear);
                    if entry >> 30 != 0 {
                        error.get_or_insert(VideoError::Entry { layer: self.number, entry });
                    } else if found.is_none() {
                        error.get_or_insert(VideoError::Tile { layer: self.number, tile: number });
                    }
                }
                let x = if entry & 1 << 28 != 0 { !x } else { x } % TILE;
                let y = if entry & 1 << 29 != 0 { !y } else { y } % TILE;
                let palette = &palettes[(palette + (entry >> 24) as usize) % 16];
                look_up_color(palette, image[y * TILE + x], offset.wrapping_add((entry >> 16) as u8))
            });
            return error.map_or(Ok(()), |error| Err(Stop::Video(error)));
        }
        if mode & KIND == INDEXED {
            let pixels = self.range(machine, "pixels", 4, width * height)?;
            let Some(walk) = self.walk(machine, row, columns.start)? else { return Ok(()) };
            let palette = &palettes[palette];
            walk.look_up(out, width, height, wrap, |u, v| {
                look_up_color(palette, pixels[(v >> 16) as usize * width + (u >> 16) as usize], offset)
            });
        } else {
            let pixels = self.range(machine, "pixels", 4, width * height * 2)?.as_chunks::<2>().0;
            let address = self.long(4);
            if !address.is_multiple_of(2) {
                return Err(Stop::Video(VideoError::Odd { layer: self.number, address }));
            }
            let Some(walk) = self.walk(machine, row, columns.start)? else { return Ok(()) };
            let place = |u: i64, v: i64| (v >> 16) as usize * width + (u >> 16) as usize;
            if let Some(sharp) = machine.sharp.as_ref().filter(|_| row.is_sharp()) {
                let first = (address - M::VIDEO.start) as usize / 2;
                if walk.is_enlarged(out.len(), width, height) {
                    let start = place(walk.u, walk.v);
                    let words = start..start + out.len() / SCALE;
                    sharp.row(first + start, (walk.v >> 15 & 1) as usize, &pixels[words], out);
                    return Ok(());
                }
                walk.look_up(out, width, height, wrap, |u, v| {
                    let part = [u, v].map(|at| (at >> 15 & 1) as usize);
                    sharp.pixel(first + place(u, v), part, u16::from_le_bytes(pixels[place(u, v)]))
                });
            } else {
                walk.look_up(out, width, height, wrap, |u, v| u16::from_le_bytes(pixels[place(u, v)]));
            }
        }
        Ok(())
    }
}

/// Change the colors of a line where there is a new color that is not clear. `mix` gets the new and
/// the old value of one channel.
///
/// This works in 16 bits throughout and has no branches, so that the compiler can do many pixels at
/// a time.
#[inline(always)]
fn put_over(line: &mut [u16], colors: &[u16], mix: impl Fn(u16, u16) -> u16) {
    for (old, &new) in line.iter_mut().zip(colors) {
        let channel = |shift: u16| mix(new >> shift & 0x1F, *old >> shift & 0x1F) << shift;
        let mixed = channel(0) | channel(5) | channel(10);
        *old = if new & SOLID != 0 { mixed } else { *old };
    }
}

/// Put the colors of a layer or a sprite over a line. Clear ones have a top bit of 0 and change nothing.
pub(crate) fn blend(line: &mut [u16], colors: &[u16], mode: u16, alpha: u16) {
    let part = |new: u16| (new * alpha + 128) >> 8;
    match mode & BLEND {
        0 => put_over(line, colors, |new, _| new),
        MIX => put_over(line, colors, |new, old| (new * alpha + old * (256 - alpha) + 128) >> 8),
        ADD => put_over(line, colors, |new, old| (old + part(new)).min(31)),
        _ => put_over(line, colors, |new, old| old.saturating_sub(part(new))),
    }
}

/// Write a line of colors as red, green, blue and 255.
pub(crate) fn paint_line(target: &mut [u8], line: &[u16]) {
    for (target, &color) in target.as_chunks_mut::<4>().0.iter_mut().zip(line) {
        let channel = |shift: u32| {
            let value = (color >> shift & 0x1F) as u8;
            value << 3 | value >> 2
        };
        *target = [channel(0), channel(5), channel(10), 255];
    }
}

impl<M: Model> Machine<M> {
    /// The last picture that was finished: red, green, blue and 255 for each pixel, row by row.
    pub fn picture(&self) -> &[u8] {
        &self.video_unit.finished
    }

    /// Draw a visible line from the state at this moment.
    pub(crate) fn draw_line(&mut self, y: usize) -> Result<(), Stop> {
        let cuts = [0, 1, 2, 3].map(|number| self.video_unit.layer(number).columns::<M>(y));
        self.place_sprites(y, &cuts)?;
        let mut line = [self.video_unit.backdrop; MOST_WIDTH];
        let line = &mut line[..M::WIDTH];
        for (number, columns) in (0..).zip(cuts.clone()) {
            let layer = self.video_unit.layer(number);
            let mode = layer.word(0);
            if mode & KIND != 0 && !columns.is_empty() {
                let mut colors = [0; MOST_WIDTH];
                let colors = &mut colors[columns.clone()];
                layer.colors(self, Row::line(y), columns.clone(), colors)?;
                blend(&mut line[columns], colors, mode, layer.word(40));
            }
            self.draw_sprites(y, number.into(), line);
        }
        paint_line(&mut self.video_unit.drawing[y * M::WIDTH * 4..][..M::WIDTH * 4], line);
        if self.sharp.is_some() {
            self.draw_sharp_line(y, &cuts);
        }
        Ok(())
    }

    /// Whether any layer has to be worked out for the smaller pixels. `any` says whether the 3D unit has
    /// drawn something.
    pub(crate) fn layers_need_sharp(&self, any: bool) -> bool {
        (0..4).any(|number| self.video_unit.layer(number).needs_sharp(any))
    }

    /// Draw both rows of the smaller pixels of the line `y`, which could be drawn. `cuts` are the columns
    /// that each layer may use, in the console's pixels.
    pub(crate) fn draw_sharp_rows(&self, y: usize, any: bool, cuts: &[Range<usize>; 4], lines: [&mut [u16]; SCALE]) {
        let rows = [0, 1].map(|part| Row { y: (y * SCALE + part) as i64, half: 1 });
        let mut rows: [_; SCALE] = core::array::from_fn(|part| (rows[part], &mut [][..]));
        for ((_, line), all) in rows.iter_mut().zip(lines) {
            all.fill(self.video_unit.backdrop);
            *line = all;
        }
        for (number, cut) in (0..).zip(cuts) {
            let layer = self.video_unit.layer(number);
            let (mode, alpha) = (layer.word(0), layer.word(40));
            let columns = cut.start * SCALE..cut.end * SCALE;
            if mode & KIND != 0 && !cut.is_empty() {
                let mut colors = [0; MOST_WIDTH];
                let colors = &mut colors[columns.clone()];
                if layer.needs_sharp(any) {
                    for (row, line) in &mut rows {
                        colors.fill(0);
                        // What only these pixels would show, such as a bad tile, is no fault of the game's.
                        let _ = layer.colors(self, *row, columns.clone(), colors);
                        blend(&mut line[columns.clone()], colors, mode, alpha);
                    }
                } else {
                    let mut single = [0; MOST_WIDTH];
                    let single = &mut single[cut.clone()];
                    let _ = layer.colors(self, Row::line(y), cut.clone(), single);
                    for (two, color) in colors.as_chunks_mut::<SCALE>().0.iter_mut().zip(single) {
                        *two = [*color; SCALE];
                    }
                    for (_, line) in &mut rows {
                        blend(&mut line[columns.clone()], colors, mode, alpha);
                    }
                }
            }
            for (row, line) in &mut rows {
                self.draw_sharp_sprites(*row, number.into(), &columns, line);
            }
        }
    }

    /// Every visible line is drawn, so show the picture and start on the next.
    pub(crate) fn finish_picture(&mut self) {
        core::mem::swap(&mut self.video_unit.drawing, &mut self.video_unit.finished);
        self.sprites.finish_picture();
        if let Some(sharp) = &mut self.sharp {
            sharp.finish_picture();
        }
    }
}
