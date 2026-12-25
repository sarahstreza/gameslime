//! What a list for the 3D unit draws, once it has been read.
//!
//! [`crate::scene`] works out where all triangles are and how long the unit needs for them. That leaves
//! the pixels, and nothing about them changes what the machine does before they appear. So a host can
//! have [`Painter`]s on other threads draw them, while the machine goes on. Each has a [`Share`] of the
//! rows. They get what to draw as bytes, because threads in a browser have no memory in common, and send
//! their rows back in the same way.

use crate::memory::{PALETTES, SPRITES, TABLES_END};
use crate::raster::{Canvas, Fog, Paint, Point, Texture};
use crate::sharp::{SCALE, Sharp};
use crate::video::{INDEXED, KIND, PALETTE_SIZE};
use alloc::vec;
use alloc::vec::Vec;
use core::ops::Range;

/// Rows of a picture that belong together. The next so many are for the next painter.
const BAND: usize = 16;
/// Bytes of video RAM that a painter gets again if one of them has changed.
const PAGE: usize = 4096;

/// Bits of a material's `MODE` that say how its texture is looked up.
pub(crate) const SMOOTH: u16 = 0x100;
pub(crate) const CLAMP: u16 = 0x200;

/// Which rows one of several painters draws.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Share {
    /// From 0.
    pub index: usize,
    pub count: usize,
}

impl Share {
    pub const ALL: Share = Share { index: 0, count: 1 };

    #[inline]
    pub(crate) fn has(self, row: usize) -> bool {
        self.count == 1 || row / BAND % self.count == self.index
    }
}

/// How the pixels of a triangle are colored.
#[derive(Clone, Debug)]
pub(crate) struct Look {
    pub mode: u16,
    pub blend: u16,
    pub alpha: u16,
    /// The place of its texture in video RAM, in bytes. It is empty if there is none.
    pub pixels: Range<usize>,
    pub palette: u16,
    pub width: u16,
    pub height: u16,
    pub levels: u16,
}

impl Look {
    fn paint<'a>(&self, video: &'a [u8], palettes: &'a [u8]) -> Paint<'a> {
        let kind = self.mode & KIND;
        let palettes = palettes.as_chunks::<PALETTE_SIZE>().0;
        let palette = (&palettes[usize::from(self.palette >> 8)], self.palette as u8);
        let texture = (kind != 0).then(|| Texture {
            bytes: &video[self.pixels.clone()],
            width: self.width,
            height: self.height,
            levels: self.levels,
            palette: (kind == INDEXED).then_some(palette),
            smooth: self.mode & SMOOTH != 0,
            clamp: self.mode & CLAMP != 0,
        });
        Paint { texture, blend: self.blend, alpha: self.alpha }
    }
}

#[derive(Clone, Debug)]
pub(crate) struct Triangle {
    /// Clockwise.
    pub points: [Point; 3],
    /// Which of the looks it has.
    pub look: u16,
    /// Which fog, from 1, or 0 for none.
    pub fog: u16,
}

/// The picture at one size.
#[derive(Clone, Debug, Default)]
pub(crate) struct Drawing {
    pub width: usize,
    pub height: usize,
    pub triangles: Vec<Triangle>,
}

/// A picture, and what is in it.
#[derive(Clone, Debug)]
pub(crate) struct Painting {
    /// Its place in video RAM and the way from one row to the next, in bytes.
    pub start: usize,
    pub stride: usize,
    pub dither: bool,
    /// The color that it starts with, or `None` for what is in its place.
    pub clear: Option<u16>,
    pub normal: Drawing,
    /// The same with [`SCALE`] times the pixels each way, if somebody wants to see that.
    pub sharp: Option<Drawing>,
    /// Whether a later picture of the same list needs its pixels.
    is_read: bool,
}

impl Painting {
    pub fn new(start: usize, stride: usize, size: [usize; 2], dither: bool, clear: Option<u16>) -> Painting {
        let normal = Drawing { width: size[0], height: size[1], triangles: Vec::new() };
        Painting { start, stride, dither, clear, normal, sharp: None, is_read: false }
    }

    /// The part of video RAM from its first pixel to its last.
    fn place(&self) -> Range<usize> {
        self.start..self.start + self.stride * (self.normal.height - 1) + self.normal.width * 2
    }

    /// The place in words, as [`Sharp`] wants it: its start, stride, width and height.
    fn words(&self) -> [usize; 4] {
        [self.start / 2, self.stride / 2, self.normal.width, self.normal.height]
    }

    /// The rows that a painter sends. If all of them had to draw it as a whole, the first one does.
    fn sent(&self, share: Share) -> impl Fn(usize) -> bool + use<> {
        let is_read = self.is_read;
        move |row| if is_read { share.index == 0 } else { share.has(row) }
    }
}

/// A finished picture that waits for its time, or what was in its place.
#[derive(Clone, Debug)]
pub(crate) struct Stored {
    /// Its place in video RAM.
    pub start: usize,
    /// Bytes from one row to the next.
    pub stride: usize,
    pub width: usize,
    pub colors: Vec<u16>,
}

impl Stored {
    /// Swap with what is in video RAM.
    pub fn swap(&mut self, video: &mut [u8]) {
        for (row, colors) in self.colors.chunks_exact_mut(self.width).enumerate() {
            let target = &mut video[self.start + row * self.stride..][..self.width * 2];
            for (target, color) in target.as_chunks_mut().0.iter_mut().zip(colors) {
                let old = u16::from_le_bytes(*target);
                *target = color.to_le_bytes();
                *color = old;
            }
        }
    }
}

/// All that a list draws.
#[derive(Clone, Debug, Default)]
pub(crate) struct Work {
    pub looks: Vec<Look>,
    pub fogs: Vec<Fog>,
    pub paintings: Vec<Painting>,
}

/// The palettes in the memory for sprites and palettes.
pub(crate) fn palettes(tables: &[u8]) -> &[u8] {
    &tables[(PALETTES - SPRITES) as usize..]
}

fn overlap(a: &Range<usize>, b: &Range<usize>) -> bool {
    a.start < b.end && b.start < a.end
}

impl Work {
    /// The textures of a picture, and what it starts with.
    fn reads(&self, painting: &Painting) -> Vec<Range<usize>> {
        let mut used = vec![false; self.looks.len()];
        let sharp = painting.sharp.iter().flat_map(|drawing| &drawing.triangles);
        painting.normal.triangles.iter().chain(sharp).for_each(|triangle| used[usize::from(triangle.look)] = true);
        let looks = self.looks.iter().zip(used).filter(|(look, used)| *used && !look.pixels.is_empty());
        let mut places: Vec<_> = looks.map(|(look, _)| look.pixels.clone()).collect();
        places.extend(painting.clear.is_none().then(|| painting.place()));
        places
    }

    /// The list has ended: find out which pictures later ones need.
    pub fn finish(&mut self) {
        for later in 1..self.paintings.len() {
            let reads = self.reads(&self.paintings[later]);
            for painting in &mut self.paintings[..later] {
                let place = painting.place();
                painting.is_read |= reads.iter().any(|read| overlap(read, &place));
            }
        }
    }

    /// Keep only what says where the pictures are.
    pub fn forget_triangles(&mut self) {
        for painting in &mut self.paintings {
            painting.normal.triangles = Vec::new();
            painting.sharp.iter_mut().for_each(|drawing| drawing.triangles = Vec::new());
        }
    }

    /// Whether painters can do it. They do not know the smaller pixels that were in video RAM before.
    pub fn can_be_shared(&self) -> bool {
        self.paintings.iter().all(|painting| painting.clear.is_some() || painting.sharp.is_none())
    }

    fn draw(&self, drawing: &Drawing, video: &[u8], palettes: &[u8], canvas: &mut Canvas, share: Share) {
        let paints: Vec<Paint> = self.looks.iter().map(|look| look.paint(video, palettes)).collect();
        for Triangle { points, look, fog } in &drawing.triangles {
            let fog = fog.checked_sub(1).map(|fog| self.fogs[usize::from(fog)]);
            canvas.triangle(points.each_ref(), &paints[usize::from(*look)], fog, share);
        }
    }

    /// Draw a picture at its normal size, wholly if a later one needs it. In the canvas it stays until the
    /// next.
    fn draw_normal(&self, painting: &Painting, video: &[u8], palettes: &[u8], canvas: &mut Canvas, share: Share) {
        let Drawing { width, height, .. } = painting.normal;
        // The colors that the canvas had are not needed any more, but their memory is.
        let mut colors = core::mem::take(&mut canvas.colors);
        colors.clear();
        if let Some(color) = painting.clear {
            colors.resize(width * height, color);
        } else {
            for row in 0..height {
                let row = &video[painting.start + row * painting.stride..][..width * 2];
                colors.extend(row.as_chunks().0.iter().map(|color| u16::from_le_bytes(*color)));
            }
        }
        canvas.start(width, height, colors, painting.dither);
        self.draw(&painting.normal, video, palettes, canvas, if painting.is_read { Share::ALL } else { share });
    }

    /// Draw everything, from what is in video RAM now. The pictures stay out of it.
    pub fn draw_all(
        &self,
        video: &mut [u8],
        palettes: &[u8],
        canvas: &mut Canvas,
        mut sharp: Option<&mut Sharp>,
    ) -> Vec<Stored> {
        let mut pictures = Vec::with_capacity(self.paintings.len());
        for painting in &self.paintings {
            self.draw_normal(painting, video, palettes, canvas, Share::ALL);
            if let (Some(sharp), Some(drawing)) = (&mut sharp, &painting.sharp) {
                sharp.start_picture(painting.words(), painting.dither, painting.clear, video);
                self.draw(drawing, video, palettes, &mut sharp.canvas, Share::ALL);
                sharp.end_picture(painting.words());
            }
            let mut picture = painting.empty();
            picture.colors.clone_from(&canvas.colors);
            if painting.is_read {
                picture.swap(video);
            }
            pictures.push(picture);
        }
        self.restore(&mut pictures, video);
        pictures
    }

    /// Take the pictures that later ones needed out of video RAM again.
    fn restore(&self, pictures: &mut [Stored], video: &mut [u8]) {
        let both = pictures.iter_mut().zip(&self.paintings).rev();
        both.filter(|(_, painting)| painting.is_read).for_each(|(picture, _)| picture.swap(video));
    }
}

impl Painting {
    /// Its place, still without colors.
    pub fn empty(&self) -> Stored {
        Stored { start: self.start, stride: self.stride, width: self.normal.width, colors: Vec::new() }
    }

    /// The same, but there is room for them.
    fn blank(&self) -> Stored {
        Stored { colors: vec![0; self.normal.width * self.normal.height], ..self.empty() }
    }
}

// ---- Sharing

/// What the painters know of a machine's memory, and how many there are.
#[derive(Clone, Debug)]
pub(crate) struct Sharing {
    pub painters: usize,
    /// The number of the last message. The upper half says which machine it is from.
    number: u32,
    is_first: bool,
    video: Vec<u8>,
    palettes: Vec<u8>,
    /// Whose rows are still missing.
    pub missing: Vec<bool>,
}

/// Writes numbers into a message.
fn put(to: &mut Vec<u8>, values: &[usize]) {
    values.iter().for_each(|value| to.extend_from_slice(&(*value as u32).to_le_bytes()));
}

/// Reads them again.
struct Message<'a>(&'a [u8]);

impl<'a> Message<'a> {
    fn bytes(&mut self, count: usize) -> &'a [u8] {
        let (bytes, rest) = self.0.split_at(count);
        self.0 = rest;
        bytes
    }

    fn number(&mut self) -> usize {
        u32::from_le_bytes(*self.block()) as usize
    }

    fn numbers<const COUNT: usize>(&mut self) -> [usize; COUNT] {
        core::array::from_fn(|_| self.number())
    }

    fn block<const SIZE: usize>(&mut self) -> &'a [u8; SIZE] {
        self.bytes(SIZE).first_chunk().expect("it has as many bytes")
    }
}

/// Put the pages in some places that a painter does not know into a message, and note that it knows them.
fn put_changes(to: &mut Vec<u8>, places: &[Range<usize>], page: usize, known: &mut [u8], now: &[u8]) {
    let count_at = to.len();
    put(to, &[0]);
    let mut count: u32 = 0;
    for number in places.iter().flat_map(|place| place.start / page..place.end.div_ceil(page)) {
        let bytes = number * page..(number + 1) * page;
        if known[bytes.clone()] != now[bytes.clone()] {
            put(to, &[number]);
            to.extend_from_slice(&now[bytes.clone()]);
            known[bytes.clone()].copy_from_slice(&now[bytes]);
            count += 1;
        }
    }
    to[count_at..count_at + 4].copy_from_slice(&count.to_le_bytes());
}

fn take_changes(from: &mut Message, page: usize, known: &mut [u8]) {
    for _ in 0..from.number() {
        let number = from.number();
        known[number * page..][..page].copy_from_slice(from.bytes(page));
    }
}

const PALETTES_SIZE: usize = (TABLES_END - PALETTES) as usize;

impl Sharing {
    /// `machine` is different for each machine that the same painters work for.
    pub fn new(painters: usize, machine: u16, video_size: usize) -> Sharing {
        Sharing {
            painters,
            number: u32::from(machine) << 16,
            is_first: true,
            video: vec![0; video_size],
            palettes: vec![0; PALETTES_SIZE],
            missing: vec![false; painters],
        }
    }

    pub fn is_waiting(&self) -> bool {
        self.missing.contains(&true)
    }

    /// Everything that the painters need for some work, and nothing that they know already.
    pub fn message(&mut self, work: &Work, video: &[u8], palettes: &[u8]) -> Vec<u8> {
        let machine = self.number & 0xFFFF_0000;
        self.number = machine | u32::from((self.number as u16).wrapping_add(1));
        self.missing.fill(true);
        let corners: usize = work.paintings.iter().map(|painting| painting.normal.triangles.len()).sum();
        let mut to = Vec::with_capacity(0x1_0000 + corners * 256);
        put(&mut to, &[self.number as usize, self.is_first.into(), video.len()]);
        self.is_first = false;
        let places: Vec<_> = work.paintings.iter().flat_map(|painting| work.reads(painting)).collect();
        put_changes(&mut to, &places, PAGE, &mut self.video, video);
        put_changes(&mut to, core::slice::from_ref(&(0..PALETTES_SIZE)), PALETTE_SIZE, &mut self.palettes, palettes);

        put(&mut to, &[work.looks.len()]);
        for look in &work.looks {
            let Look { mode, blend, alpha, pixels, palette, width, height, levels } = look;
            put(&mut to, &[*mode, *blend, *alpha, *palette, *width, *height, *levels].map(usize::from));
            put(&mut to, &[pixels.start, pixels.end]);
        }
        put(&mut to, &[work.fogs.len()]);
        for fog in &work.fogs {
            to.extend_from_slice(&fog.to_bytes());
        }
        put(&mut to, &[work.paintings.len()]);
        for painting in &work.paintings {
            let Painting { start, stride, dither, clear, normal, sharp, is_read } = painting;
            let clear = clear.map_or(usize::MAX, usize::from);
            put(&mut to, &[*start, *stride, (*dither).into(), clear, (*is_read).into(), sharp.is_some().into()]);
            for Drawing { width, height, triangles } in [normal].into_iter().chain(sharp) {
                put(&mut to, &[*width, *height, triangles.len()]);
                for Triangle { points, look, fog } in triangles {
                    put(&mut to, &[usize::from(*look) | usize::from(*fog) << 16]);
                    points.iter().for_each(|point| to.extend_from_slice(&point.to_bytes()));
                }
            }
        }
        to
    }

    /// Whether the rows that a painter has sent belong to the last message.
    fn is_due(&self, number: usize, share: Share) -> bool {
        number == self.number as usize && share.count == self.painters && self.missing[share.index]
    }
}

/// The pictures that some work will have, to put the painters' rows in.
pub(crate) fn blanks(work: &Work) -> Vec<Stored> {
    work.paintings.iter().map(Painting::blank).collect()
}

/// Put the rows that a painter has sent in their places. `work` has no triangles any more.
pub(crate) fn add_rows(
    rows: &[u8],
    work: &Work,
    sharing: &mut Sharing,
    pictures: &mut [Stored],
    mut sharp: Option<&mut Sharp>,
) {
    let mut from = Message(rows);
    let [number, index, count] = from.numbers();
    let share = Share { index, count };
    if !sharing.is_due(number, share) {
        return;
    }
    sharing.missing[index] = false;
    let mut fill = |colors: &mut [u16], width: usize, sent: &dyn Fn(usize) -> bool| {
        for (_, row) in colors.chunks_exact_mut(width).enumerate().filter(|(row, _)| sent(*row)) {
            let bytes = from.bytes(width * 2).as_chunks().0;
            row.iter_mut().zip(bytes).for_each(|(color, bytes)| *color = u16::from_le_bytes(*bytes));
        }
    };
    for (at, (painting, picture)) in work.paintings.iter().zip(pictures).enumerate() {
        fill(&mut picture.colors, picture.width, &painting.sent(share));
        let Some(drawing) = &painting.sharp else { continue };
        if let Some(sharp) = &mut sharp {
            fill(sharp.colors_of(at, painting.words()), drawing.width, &|row| share.has(row));
        } else {
            // Nobody wants to see it any more.
            fill(&mut vec![0; drawing.width * drawing.height], drawing.width, &|row| share.has(row));
        }
    }
}

/// Draws its share of the pictures of a machine that is somewhere else.
#[derive(Debug)]
pub struct Painter {
    share: Share,
    video: Vec<u8>,
    palettes: Vec<u8>,
    canvas: Canvas,
}

impl Painter {
    pub fn new(share: Share) -> Painter {
        Painter { share, video: Vec::new(), palettes: vec![0; PALETTES_SIZE], canvas: Canvas::default() }
    }

    /// Draw what a message says. The messages have to come one after another, and none can be left out,
    /// because each only has what is new. Returns the rows for the machine.
    ///
    /// # Panics
    /// If the bytes are not from a machine.
    pub fn paint(&mut self, message: &[u8]) -> Vec<u8> {
        let mut from = Message(message);
        let [number, is_first, video_size] = from.numbers();
        if is_first != 0 {
            self.video.clear();
            self.video.resize(video_size, 0);
            self.palettes.fill(0);
        }
        take_changes(&mut from, PAGE, &mut self.video);
        take_changes(&mut from, PALETTE_SIZE, &mut self.palettes);
        let work = Work::read(&mut from);

        let Painter { share, video, palettes, canvas } = self;
        let mut rows = Vec::new();
        put(&mut rows, &[number, share.index, share.count]);
        let mut send = |canvas: &Canvas, sent: &dyn Fn(usize) -> bool| {
            for (_, row) in canvas.colors.chunks_exact(canvas.width).enumerate().filter(|(row, _)| sent(*row)) {
                rows.extend(row.iter().flat_map(|color| color.to_le_bytes()));
            }
        };
        let mut pictures = Vec::new();
        for painting in &work.paintings {
            work.draw_normal(painting, video, palettes, canvas, *share);
            send(canvas, &painting.sent(*share));
            let mut picture = painting.empty();
            if painting.is_read {
                picture.colors.clone_from(&canvas.colors);
            }
            if let Some(drawing) = &painting.sharp {
                let mut colors = core::mem::take(&mut canvas.colors);
                colors.clear();
                colors.resize(drawing.width * drawing.height, painting.clear.expect("others are not shared"));
                canvas.start(drawing.width, drawing.height, colors, painting.dither);
                work.draw(drawing, video, palettes, canvas, *share);
                send(canvas, &|row| share.has(row));
            }
            if painting.is_read {
                picture.swap(video);
            }
            pictures.push(picture);
        }
        work.restore(&mut pictures, video);
        rows
    }
}

impl Work {
    fn read(from: &mut Message) -> Work {
        let mut work = Work::default();
        for _ in 0..from.number() {
            let [mode, blend, alpha, palette, width, height, levels] = from.numbers().map(|value| value as u16);
            let [start, end] = from.numbers();
            work.looks.push(Look { mode, blend, alpha, pixels: start..end, palette, width, height, levels });
        }
        for _ in 0..from.number() {
            work.fogs.push(Fog::from_bytes(from.block()));
        }
        for _ in 0..from.number() {
            let [start, stride, dither, clear, is_read, sharp] = from.numbers();
            let mut drawing = || {
                let [width, height, count] = from.numbers();
                let triangles = (0..count).map(|_| {
                    let looks = from.number();
                    let points = core::array::from_fn(|_| Point::from_bytes(from.block()));
                    Triangle { points, look: looks as u16, fog: (looks >> 16) as u16 }
                });
                Drawing { width, height, triangles: triangles.collect() }
            };
            let normal = drawing();
            let sharp = (sharp != 0).then(drawing);
            let clear = u16::try_from(clear).ok();
            work.paintings.push(Painting {
                start,
                stride,
                dither: dither != 0,
                clear,
                normal,
                sharp,
                is_read: is_read != 0,
            });
        }
        work
    }
}

const _: () = assert!(SCALE == 2, "a sharp picture has whole rows of its own");
