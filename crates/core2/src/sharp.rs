//! The same screen with twice the pixels each way, for a screen that has them.
//!
//! Slime Station 1 shows the games of Game Slime 2 like this. Nothing here changes what the console
//! does, and a game cannot tell. Where the picture on the console has one pixel, this one has a block
//! of 2×2:
//!
//! - 3D pictures are drawn a second time, at this size, into blocks of their own beside video RAM. A
//!   word of video RAM that anything else writes loses its block, and shows as four equal pixels.
//! - Whatever is turned or scaled is looked up for each of the smaller pixels.
//! - Everything else is the same picture, enlarged.

use crate::copier::{Area, COPY, SKIP_0, SKIP_CLEAR};
use crate::machine::Machine;
use crate::model::Model;
use crate::raster::Canvas;
use crate::video::{MOST_WIDTH, SOLID, paint_line};
use alloc::boxed::Box;
use alloc::vec;
use alloc::vec::Vec;
use core::ops::Range;

/// How many of its pixels are across or down one of the console's.
pub(crate) const SCALE: usize = 2;

/// The pixels in the place of one, row by row.
pub(crate) type Block = [u16; SCALE * SCALE];

/// A row of pixels to work out: a line of the screen, or one of the rows of smaller pixels in it.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Row {
    /// Which row, counted in its own pixels.
    pub y: i64,
    /// 0 for a line of the screen, and 1 for a row of pixels of half the size.
    pub half: u32,
}

impl Row {
    pub fn line(y: usize) -> Row {
        Row { y: y as i64, half: 0 }
    }

    /// Whether its pixels are the small ones.
    pub fn is_sharp(self) -> bool {
        self.half != 0
    }
}

/// A 3D picture that waits for its time.
#[derive(Clone, Debug)]
struct Picture {
    /// Its place in video RAM, and from one row to the next, in words.
    start: usize,
    stride: usize,
    width: usize,
    /// Twice as many each way as the picture has on the console.
    colors: Vec<u16>,
}

impl Picture {
    /// The block for a word of video RAM, if that is in the picture.
    fn block(&self, word: usize) -> Option<Block> {
        let offset = word.checked_sub(self.start)?;
        let (row, column) = (offset / self.stride, offset % self.stride);
        if column >= self.width { None } else { block(&self.colors, self.width, row, column) }
    }

    fn rows(&self) -> usize {
        self.colors.len() / (self.width * SCALE * SCALE)
    }
}

/// The block at a place in a picture that has `width` of them in a row. `None` if it is below the last.
#[inline(always)]
fn block(colors: &[u16], width: usize, row: usize, column: usize) -> Option<Block> {
    let pixels = width * SCALE;
    let upper = row * SCALE * pixels + column * SCALE;
    let [a, b] = *colors.get(upper..)?.first_chunk()?;
    let [c, d] = *colors.get(upper + pixels..)?.first_chunk()?;
    Some([a, b, c, d])
}

#[derive(Clone, Debug)]
pub(crate) struct Sharp {
    /// The pixels in the place of each word of video RAM.
    blocks: Vec<Block>,
    /// Whether a word still is what a 3D picture put there. If not, its block means nothing.
    drawn: Vec<bool>,
    /// Whether there has been any since the last reset.
    any: bool,
    /// The pictures of the list that the 3D unit is busy with.
    pictures: Vec<Picture>,
    /// Kept between lists, to use its memory again.
    pub canvas: Canvas,
    /// The picture being drawn, and the last one that was finished.
    drawing: Vec<u8>,
    finished: Vec<u8>,
}

impl Sharp {
    pub fn boxed<M: Model>(video_size: usize) -> Box<Sharp> {
        let black = [0, 0, 0, 255].repeat(M::WIDTH * M::HEIGHT * SCALE * SCALE);
        Box::new(Sharp {
            blocks: vec![Block::default(); video_size / 2],
            drawn: vec![false; video_size / 2],
            any: false,
            pictures: Vec::new(),
            canvas: Canvas::default(),
            drawing: black.clone(),
            finished: black,
        })
    }

    /// The smaller pixel in a word of video RAM, by its column and row in the block, or `other` if the
    /// word is not from a 3D picture.
    #[inline(always)]
    pub fn pixel(&self, word: usize, [x, y]: [usize; 2], other: u16) -> u16 {
        if self.drawn[word] { self.blocks[word][y * SCALE + x] } else { other }
    }

    /// The smaller pixels of some words of video RAM from `word` on, in one of the rows of their blocks.
    /// `others` holds the words themselves.
    pub fn row(&self, word: usize, row: usize, others: &[[u8; 2]], out: &mut [u16]) {
        let words = word..word + others.len();
        let blocks = self.blocks[words.clone()].iter().zip(&self.drawn[words]);
        for (out, ((block, &drawn), other)) in out.as_chunks_mut::<SCALE>().0.iter_mut().zip(blocks.zip(others)) {
            let two = if row == 0 { [block[0], block[1]] } else { [block[2], block[3]] };
            *out = if drawn { two } else { [u16::from_le_bytes(*other); SCALE] };
        }
    }

    /// Something else was written to some bytes of video RAM.
    #[inline]
    pub fn forget(&mut self, bytes: Range<usize>) {
        if self.any {
            self.drawn[bytes.start / 2..bytes.end.div_ceil(2)].fill(false);
        }
    }

    /// Nothing is left from the 3D unit, as after a reset.
    pub fn clear(&mut self) {
        self.pictures.clear();
        self.drawn.fill(false);
        self.any = false;
    }

    /// The block of a word of video RAM, if it is from a 3D picture.
    #[inline(always)]
    fn block(&self, word: usize) -> Option<Block> {
        self.drawn[word].then(|| self.blocks[word])
    }

    /// Start on a picture, either with one color or with what is in its place now.
    pub fn start_picture(&mut self, place: [usize; 4], dither: bool, clear: Option<u16>, video: &[u8]) {
        let [start, stride, width, height] = place;
        let mut colors = core::mem::take(&mut self.canvas.colors);
        colors.clear();
        colors.resize(width * height * SCALE * SCALE, clear.unwrap_or(0));
        if clear.is_none() {
            let across = width * SCALE;
            for row in 0..height {
                let two = &mut colors[row * SCALE * across..][..SCALE * across];
                let (upper, lower) = two.split_at_mut(across);
                let pairs = upper.as_chunks_mut::<SCALE>().0.iter_mut().zip(lower.as_chunks_mut::<SCALE>().0);
                for (word, (upper, lower)) in (start + row * stride..).zip(pairs) {
                    // The last picture of the list that has the word is what the console sees there.
                    let new = self.pictures.iter().rev().find_map(|picture| picture.block(word));
                    let color = u16::from_le_bytes([video[word * 2], video[word * 2 + 1]]);
                    let old = || self.block(word).unwrap_or([color; SCALE * SCALE]);
                    let [a, b, c, d] = new.unwrap_or_else(old);
                    (*upper, *lower) = ([a, b], [c, d]);
                }
            }
        }
        self.canvas.start(width * SCALE, height * SCALE, colors, dither);
    }

    /// The picture is drawn, and waits until its list is finished.
    pub fn end_picture(&mut self, [start, stride, width, _]: [usize; 4]) {
        self.pictures.push(Picture { start, stride, width, colors: self.canvas.colors.clone() });
    }

    /// The colors of a picture that others draw, counted from 0 in its list. They are still missing if it is
    /// new.
    pub fn colors_of(&mut self, number: usize, [start, stride, width, height]: [usize; 4]) -> &mut [u16] {
        if number == self.pictures.len() {
            let colors = vec![0; width * height * SCALE * SCALE];
            self.pictures.push(Picture { start, stride, width, colors });
        }
        &mut self.pictures[number].colors
    }

    /// The pictures of the list appear.
    pub fn show_pictures(&mut self) {
        for picture in core::mem::take(&mut self.pictures) {
            self.any = true;
            for row in 0..picture.rows() {
                let words = picture.start + row * picture.stride..;
                let words = words.start..words.start + picture.width;
                self.drawn[words.clone()].fill(true);
                let across = picture.width * SCALE;
                let (upper, lower) = picture.colors[row * SCALE * across..][..SCALE * across].split_at(across);
                let pairs = upper.as_chunks::<SCALE>().0.iter().zip(lower.as_chunks::<SCALE>().0);
                for (block, ([a, b], [c, d])) in self.blocks[words].iter_mut().zip(pairs) {
                    *block = [*a, *b, *c, *d];
                }
            }
        }
    }

    pub fn finish_picture(&mut self) {
        core::mem::swap(&mut self.drawing, &mut self.finished);
    }
}

impl Machine {
    /// Whether to draw a second picture with twice the pixels each way. It changes nothing else.
    pub fn set_sharp(&mut self, on: bool) {
        if on != self.sharp.is_some() {
            self.sharp = on.then(|| Sharp::boxed::<crate::Two>(self.video.len()));
        }
    }

    /// The last of those pictures that was finished, in the form of [`Machine::picture`], if they are drawn.
    pub fn sharp_picture(&self) -> Option<&[u8]> {
        self.sharp.as_ref().map(|sharp| &sharp.finished[..])
    }
}

impl<M: Model> Machine<M> {
    /// The copier is about to write what it has read. 3D pictures that it copies to other places in video
    /// RAM keep their smaller pixels.
    pub(crate) fn copy_sharp(&mut self, mode: u16, read: &[u8], from: &Area, to: &Area) {
        let Some(sharp) = self.sharp.as_mut().filter(|sharp| sharp.any) else { return };
        let Some(target) = to.first.checked_sub(M::VIDEO.start).filter(|_| M::VIDEO.contains(&to.first)) else {
            return;
        };
        let (target, row) = (target as usize, to.row as usize);
        let is_even = |area: &Area| (area.first | area.row | u32::from(area.stride)).is_multiple_of(2);
        let colors = mode == SKIP_CLEAR || mode == COPY && is_even(from) && is_even(to);
        if colors {
            let words = |area: &Area, first: usize| {
                area.offsets().map(move |offset| (first + offset) / 2).flat_map(|word| word..word + row / 2)
            };
            // Read everything before writing anything, as the copier does.
            let blocks: Option<Vec<_>> = M::VIDEO
                .contains(&from.first)
                .then(|| words(from, (from.first - M::VIDEO.start) as usize).map(|word| sharp.block(word)).collect());
            for (index, word) in words(to, target).enumerate() {
                let color = u16::from_le_bytes([read[index * 2], read[index * 2 + 1]]);
                let mut new = blocks.as_ref().and_then(|blocks| blocks[index]);
                if mode == SKIP_CLEAR {
                    if new.is_none() && color & SOLID == 0 {
                        continue;
                    }
                    let below = u16::from_le_bytes([self.video[word * 2], self.video[word * 2 + 1]]);
                    let old = sharp.block(word).unwrap_or([below; SCALE * SCALE]);
                    new = new.map(|new| core::array::from_fn(|i| if new[i] & SOLID == 0 { old[i] } else { new[i] }));
                }
                sharp.drawn[word] = new.is_some();
                sharp.blocks[word] = new.unwrap_or_default();
            }
            return;
        }
        for (index, offset) in to.offsets().enumerate() {
            let start = target + offset;
            if mode == SKIP_0 {
                for at in (0..row).filter(|at| read[index * row + at] != 0) {
                    sharp.drawn[(start + at) / 2] = false;
                }
            } else {
                sharp.forget(start..start + row);
            }
        }
    }

    /// Draw a line of the screen again with the smaller pixels, after it was drawn.
    pub(crate) fn draw_sharp_line(&mut self, y: usize, cuts: &[Range<usize>; 4]) {
        let Some(sharp) = &mut self.sharp else { return };
        let mut drawing = core::mem::take(&mut sharp.drawing);
        let any = sharp.any;
        let across = M::WIDTH * SCALE;
        let two = &mut drawing[y * SCALE * across * 4..][..SCALE * across * 4];
        let (upper, lower) = two.split_at_mut(across * 4);
        if self.layers_need_sharp(any) || self.sprites_need_sharp(any) {
            let mut lines = [[0; MOST_WIDTH]; SCALE];
            self.draw_sharp_rows(y, any, cuts, lines.each_mut().map(|line| &mut line[..across]));
            for (target, line) in [upper, lower].into_iter().zip(&lines) {
                paint_line(target, &line[..across]);
            }
        } else {
            let line = &self.video_unit.drawing[y * M::WIDTH * 4..][..M::WIDTH * 4];
            for (target, pixel) in upper.as_chunks_mut::<8>().0.iter_mut().zip(line.as_chunks::<4>().0) {
                let [r, g, b, a] = *pixel;
                *target = [r, g, b, a, r, g, b, a];
            }
            lower.copy_from_slice(upper);
        }
        self.sharp.as_mut().expect("it was there above").drawing = drawing;
    }
}
