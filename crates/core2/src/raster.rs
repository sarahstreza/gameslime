//! Draws triangles into a picture, for the 3D unit.
//!
//! Which pixels a triangle covers is worked out with whole numbers. What changes across it is a plane,
//! in floating point. [`crate::float`] explains why that is safe: everything here is adding,
//! subtracting, multiplying, dividing and converting. A corner that is no number would only end up
//! at 0, because that is what converting one gives.

#![allow(clippy::float_arithmetic)]

use crate::painting::Share;
use crate::video::{ADD, BLEND, MIX, PALETTE_SIZE, look_up_color};
use alloc::vec::Vec;

/// Parts of a pixel that corners are placed in.
pub const FINE: i32 = 16;
/// Pixels after which the place in the texture is worked out again, with a division.
const STRETCH: i32 = 16;

/// A corner of a triangle on the screen.
#[derive(Clone, Copy, Debug, Default)]
pub struct Point {
    /// In 16ths of a pixel, from the top left of the picture.
    pub x: i32,
    pub y: i32,
    /// 1 ÷ the distance.
    pub near: f64,
    /// The place in the texture, of which 1 is the whole width or height.
    pub u: f64,
    pub v: f64,
    /// How bright each channel is, 0-256.
    pub light: [f64; 3],
}

/// The picture being drawn.
#[derive(Clone, Debug, Default)]
pub struct Canvas {
    pub width: usize,
    pub height: usize,
    pub colors: Vec<u16>,
    /// 1 ÷ the distance of what is there, or 0.
    depths: Vec<f32>,
    pub dither: bool,
}

/// One size of a texture.
#[derive(Clone, Copy, Debug)]
struct Level<'a> {
    bytes: &'a [u8],
    width: i32,
    height: i32,
}

#[derive(Clone, Copy, Debug)]
pub struct Texture<'a> {
    /// The full size first, and then each half as large.
    pub bytes: &'a [u8],
    pub width: u16,
    pub height: u16,
    /// How many smaller sizes there are.
    pub levels: u16,
    /// For indexed pixels: the palette and the offset.
    pub palette: Option<(&'a [u8; PALETTE_SIZE], u8)>,
    pub smooth: bool,
    pub clamp: bool,
}

#[derive(Clone, Copy, Debug)]
pub struct Fog {
    pub start: f64,
    /// 1 ÷ the distance over which it gets complete.
    pub rate: f64,
    pub color: u16,
}

// How both are sent to another thread. The bits of the numbers stay the same.

impl Point {
    pub fn to_bytes(self) -> [u8; 56] {
        let Point { x, y, near, u, v, light: [r, g, b] } = self;
        let mut bytes = [0; 56];
        bytes[..4].copy_from_slice(&x.to_le_bytes());
        bytes[4..8].copy_from_slice(&y.to_le_bytes());
        for (to, value) in bytes[8..].as_chunks_mut().0.iter_mut().zip([near, u, v, r, g, b]) {
            *to = value.to_le_bytes();
        }
        bytes
    }

    pub fn from_bytes(bytes: &[u8; 56]) -> Point {
        let whole = |at| i32::from_le_bytes(bytes.as_chunks().0[at]);
        let number = |at: usize| f64::from_le_bytes(bytes.as_chunks().0[at + 1]);
        let light = [number(3), number(4), number(5)];
        Point { x: whole(0), y: whole(1), near: number(0), u: number(1), v: number(2), light }
    }
}

impl Fog {
    pub fn to_bytes(self) -> [u8; 24] {
        let mut bytes = [0; 24];
        bytes[..8].copy_from_slice(&self.start.to_le_bytes());
        bytes[8..16].copy_from_slice(&self.rate.to_le_bytes());
        bytes[16..18].copy_from_slice(&self.color.to_le_bytes());
        bytes
    }

    pub fn from_bytes(bytes: &[u8; 24]) -> Fog {
        let number = |at: usize| f64::from_le_bytes(bytes.as_chunks().0[at]);
        Fog { start: number(0), rate: number(1), color: u16::from_le_bytes([bytes[16], bytes[17]]) }
    }
}

/// What a triangle looks like.
#[derive(Clone, Copy, Debug)]
pub struct Paint<'a> {
    pub texture: Option<Texture<'a>>,
    /// A sum of the `BLEND_` modes.
    pub blend: u16,
    pub alpha: u16,
}

/// Bytes in a texture with its smaller copies.
pub fn texture_size(width: u16, height: u16, levels: u16, direct: bool) -> u32 {
    let side = |size: u16, level| u32::from(size >> level).max(1);
    let pixels: u32 = (0..=levels).map(|level| side(width, level) * side(height, level)).sum();
    pixels * if direct { 2 } else { 1 }
}

impl<'a> Texture<'a> {
    fn level(&self, number: u16) -> Level<'a> {
        let direct = self.palette.is_none();
        let start = if number == 0 { 0 } else { texture_size(self.width, self.height, number - 1, direct) };
        let side = |size: u16| i32::from(size >> number).max(1);
        Level { bytes: &self.bytes[start as usize..], width: side(self.width), height: side(self.height) }
    }
}

impl Canvas {
    pub fn start(&mut self, width: usize, height: usize, colors: Vec<u16>, dither: bool) {
        self.depths.clear();
        self.depths.resize(width * height, 0.0);
        (self.width, self.height, self.colors, self.dither) = (width, height, colors, dither);
    }
}

/// A value that changes evenly across a triangle.
#[derive(Clone, Copy)]
struct Plane {
    /// At the middle of the picture's first pixel.
    start: f64,
    right: f64,
    down: f64,
}

impl Plane {
    #[inline(always)]
    fn at(self, x: i32, y: i32) -> f64 {
        self.start + self.right * f64::from(x) + self.down * f64::from(y)
    }
}

/// One side of a triangle: the first pixel whose middle is on it or to the right of it, line by line.
struct Side {
    x: i64,
    rest: i64,
    step: i64,
    step_rest: i64,
    size: i64,
}

impl Side {
    /// From the line `y`. `top` is above `bottom`.
    fn new(top: &Point, bottom: &Point, y: i32) -> Side {
        let [x0, y0, x1, y1] = [top.x, top.y, bottom.x, bottom.y].map(i64::from);
        let (fine, half) = (i64::from(FINE), i64::from(FINE / 2));
        let (dx, dy) = (x1 - x0, y1 - y0);
        let size = fine * dy;
        // Rounding up is rounding down after adding all but 1.
        let place = (x0 - half) * dy + (i64::from(y) * fine + half - y0) * dx + size - 1;
        Side {
            x: place.div_euclid(size),
            rest: place.rem_euclid(size),
            step: (fine * dx).div_euclid(size),
            step_rest: (fine * dx).rem_euclid(size),
            size,
        }
    }

    #[inline(always)]
    fn next(&mut self) -> i64 {
        let x = self.x;
        self.x += self.step;
        self.rest += self.step_rest;
        if self.rest >= self.size {
            self.rest -= self.size;
            self.x += 1;
        }
        x
    }
}

/// Twice the size of a triangle in 256ths of a pixel. Above 0 if its corners go clockwise.
pub fn area([a, b, c]: [&Point; 3]) -> i64 {
    let side = |p: &Point| (i64::from(p.x - a.x), i64::from(p.y - a.y));
    let ((bx, by), (cx, cy)) = (side(b), side(c));
    bx * cy - cx * by
}

/// The first line whose middle is at or below a height in 16ths of a pixel.
fn first_line(y: i32) -> i32 {
    (y + FINE / 2 - 1).div_euclid(FINE)
}

/// A color's channels apart, each with 8 more bits.
#[inline(always)]
fn spread(color: u16) -> [i32; 3] {
    let color = i32::from(color);
    [(color & 0x1F) << 8, (color & 0x3E0) << 3, (color & 0x7C00) >> 2]
}

const SOLID: u16 = 0x8000;

/// Looks up a texture's color at a point in 65,536ths of its pixels. `None` if it is clear.
trait Look: Copy {
    fn look(self, u: i32, v: i32) -> Option<[i32; 3]>;
}

#[derive(Clone, Copy)]
struct Plain;

impl Look for Plain {
    #[inline(always)]
    fn look(self, _: i32, _: i32) -> Option<[i32; 3]> {
        Some([31 << 8; 3])
    }
}

/// `INDEXED` and `SMOOTH` are here so that each combination gets a loop of its own.
#[derive(Clone, Copy)]
struct Lookup<'a, const INDEXED: bool, const SMOOTH: bool> {
    level: Level<'a>,
    palette: &'a [u8; PALETTE_SIZE],
    offset: u8,
    clamp: bool,
}

impl<const INDEXED: bool, const SMOOTH: bool> Lookup<'_, INDEXED, SMOOTH> {
    #[inline(always)]
    fn pixel(&self, x: i32, y: i32) -> u16 {
        let place = |at: i32, size: i32| if self.clamp { at.clamp(0, size - 1) } else { at & (size - 1) };
        let at = (place(y, self.level.height) * self.level.width + place(x, self.level.width)) as usize;
        if INDEXED {
            look_up_color(self.palette, self.level.bytes[at], self.offset)
        } else {
            let bytes = &self.level.bytes[at * 2..][..2];
            u16::from_le_bytes([bytes[0], bytes[1]])
        }
    }
}

impl<const INDEXED: bool, const SMOOTH: bool> Look for Lookup<'_, INDEXED, SMOOTH> {
    #[inline(always)]
    fn look(self, u: i32, v: i32) -> Option<[i32; 3]> {
        let nearest = self.pixel(u >> 16, v >> 16);
        if nearest & SOLID == 0 {
            return None;
        }
        if !SMOOTH {
            return Some(spread(nearest));
        }
        // The four pixels whose middles are around the point, in 16ths of the way between them.
        let (u, v) = (u - 0x8000, v - 0x8000);
        let (x, y, a, b) = (u >> 16, v >> 16, u >> 12 & 15, v >> 12 & 15);
        let mut sum = [0; 3];
        for (x, y, part) in
            [(x, y, (16 - a) * (16 - b)), (x + 1, y, a * (16 - b)), (x, y + 1, (16 - a) * b), (x + 1, y + 1, a * b)]
        {
            let color = self.pixel(x, y);
            let color = i32::from(if color & SOLID == 0 { nearest } else { color });
            sum[0] += (color & 31) * part;
            sum[1] += (color >> 5 & 31) * part;
            sum[2] += (color >> 10 & 31) * part;
        }
        Some(sum)
    }
}

/// What to add to a channel before its 8 extra bits are cut off, by line and column.
const DITHER: [[i32; 4]; 4] = [[8, 136, 40, 168], [200, 72, 232, 104], [56, 184, 24, 152], [248, 120, 216, 88]];
const NO_DITHER: [i32; 4] = [128; 4];

/// A value in 65,536ths that moves evenly from one pixel to another.
#[derive(Clone, Copy)]
struct Walk {
    now: i32,
    step: i32,
}

impl Walk {
    #[inline(always)]
    fn new(from: i32, to: i32, pixels: i32) -> Walk {
        Walk { now: from, step: if pixels == 0 { 0 } else { to.wrapping_sub(from) / pixels } }
    }

    #[inline(always)]
    fn next(&mut self) -> i32 {
        let now = self.now;
        self.now = now.wrapping_add(self.step);
        now
    }
}

/// Part of a line, and what its pixels need.
struct Run<'a> {
    colors: &'a mut [u16],
    depths: &'a mut [f32],
    column: usize,
    dither: &'a [i32; 4],
    near: f64,
    near_step: f64,
    u: Walk,
    v: Walk,
    fog: Walk,
    fog_color: [i32; 3],
    light: &'a mut [Walk; 3],
    blend: u16,
    alpha: i32,
}

#[inline(always)]
fn draw_run<L: Look, const FOG: bool, const BLENDS: bool>(run: Run, look: L) {
    let Run { colors, depths, column, dither, mut near, near_step, mut u, mut v, mut fog, .. } = run;
    let light = run.light;
    for (at, (old, depth)) in colors.iter_mut().zip(depths).enumerate() {
        let (this, place) = (near as f32, (u.next(), v.next()));
        let (fog, light) = (fog.next() >> 16, [light[0].next(), light[1].next(), light[2].next()]);
        near += near_step;
        if this < *depth {
            continue;
        }
        let Some(color) = look.look(place.0, place.1) else { continue };
        if !BLENDS {
            *depth = this;
        }
        let round = dither[(column + at) & 3];
        let mut new = 0;
        for channel in 0..3 {
            let mut value = (color[channel] * (light[channel] >> 16)) >> 8;
            if FOG {
                value += ((run.fog_color[channel] - value) * fog) >> 8;
            }
            value = (value + round) >> 8;
            if BLENDS {
                let old = i32::from(*old >> (channel * 5) & 31);
                let part = (value * run.alpha + 128) >> 8;
                value = match run.blend {
                    MIX => (value * run.alpha + old * (256 - run.alpha) + 128) >> 8,
                    ADD => (old + part).min(31),
                    _ => (old - part).max(0),
                };
            }
            new |= (value as u16) << (channel * 5);
        }
        *old = new | SOLID;
    }
}

#[inline(never)]
fn draw<L: Look>(run: Run, look: L, fog: bool) {
    match (fog, run.blend != 0) {
        (false, false) => draw_run::<L, false, false>(run, look),
        (false, true) => draw_run::<L, false, true>(run, look),
        (true, false) => draw_run::<L, true, false>(run, look),
        (true, true) => draw_run::<L, true, true>(run, look),
    }
}

/// What changes across a triangle. The texture's place is only even over the distance, so `u` and `v`
/// are planes of that.
struct Surface {
    near: Plane,
    u: Plane,
    v: Plane,
    light: [Plane; 3],
    fog: Option<Fog>,
}

/// What a pixel of a triangle needs from a division.
#[derive(Clone, Copy)]
struct Spot {
    u: f64,
    v: f64,
    /// How much fog there is, of 256 × 65,536.
    fog: i32,
}

impl Surface {
    fn new([a, b, c]: [&Point; 3], fog: Option<Fog>) -> Surface {
        let size = area([a, b, c]) as f64;
        let [ab, ac] = [b, c].map(|p| [f64::from(p.x - a.x), f64::from(p.y - a.y)]);
        // How far the middle of the first pixel is from the first corner.
        let from = [FINE / 2 - a.x, FINE / 2 - a.y].map(f64::from);
        let plane = |[a, b, c]: [f64; 3]| {
            let (b, c) = (b - a, c - a);
            let right = (b * ac[1] - c * ab[1]) / size;
            let down = (c * ab[0] - b * ac[0]) / size;
            let fine = f64::from(FINE);
            Plane { start: a + right * from[0] + down * from[1], right: right * fine, down: down * fine }
        };
        Surface {
            near: plane([a.near, b.near, c.near]),
            u: plane([a, b, c].map(|p| p.u * p.near)),
            v: plane([a, b, c].map(|p| p.v * p.near)),
            light: [0, 1, 2].map(|channel| plane([a, b, c].map(|p| p.light[channel]))),
            fog,
        }
    }

    #[inline(always)]
    fn spot(&self, x: i32, y: i32) -> Spot {
        let distance = 1.0 / self.near.at(x, y);
        let fog = self.fog.map_or(0, |fog| fixed((distance - fog.start) * fog.rate, 256));
        Spot { u: self.u.at(x, y) * distance, v: self.v.at(x, y) * distance, fog: fog.clamp(0, 256 << 16) }
    }

    /// The size of a texture to use: smaller by half for as long as a pixel would skip half of it.
    fn level(&self, texture: &Texture, spot: Spot, x: i32, y: i32) -> u16 {
        if texture.levels == 0 {
            return 0;
        }
        // How far the place moves in the full texture for one pixel right or down, whichever is most.
        let near = self.near.at(x, y);
        let mut most = 0.0;
        for (plane, place, size) in [(self.u, spot.u, texture.width), (self.v, spot.v, texture.height)] {
            for (step, near_step) in [(plane.right, self.near.right), (plane.down, self.near.down)] {
                let moved = (step - place * near_step) / near * f64::from(size);
                let moved = if moved < 0.0 { -moved } else { moved };
                most = if moved > most { moved } else { most };
            }
        }
        let mut number = 0;
        while most > 1.5 && number < texture.levels {
            most /= 2.0;
            number += 1;
        }
        number
    }
}

/// `value` × `size` in 65,536ths, rounded toward 0.
#[inline(always)]
fn fixed(value: f64, size: i32) -> i32 {
    (value * f64::from(size) * 65_536.0) as i32
}

/// Go through the rows of a triangle, from the top: the row, and the first pixel in it and the one after the
/// last. Rows without pixels are left out. `size` is the width and height of the picture.
#[inline(always)]
fn each_row(points: [&Point; 3], [width, height]: [usize; 2], mut row: impl FnMut(i32, i32, i32)) {
    let mut order = points;
    order.sort_by_key(|p| p.y);
    let [top, middle, bottom] = order;
    let (first, turn) = (first_line(top.y).max(0), first_line(middle.y));
    let last = first_line(bottom.y).min(height as i32);
    if first >= last {
        return;
    }
    // One side goes from top to bottom, and the other turns at the middle corner.
    let turns_right = area([top, middle, bottom]) > 0;
    let mut long = Side::new(top, bottom, first);
    let mut short = if turn > first { Side::new(top, middle, first) } else { Side::new(middle, bottom, first) };
    for y in first..last {
        if y == turn {
            short = Side::new(middle, bottom, y);
        }
        let (long, short) = (long.next(), short.next());
        let (left, right) = if turns_right { (long, short) } else { (short, long) };
        let (left, right) = (left.max(0) as i32, right.min(width as i64) as i32);
        if left < right {
            row(y, left, right);
        }
    }
}

/// How many pixels a triangle covers in a picture of some size. Its corners go clockwise.
pub fn covered(points: [&Point; 3], size: [usize; 2]) -> u64 {
    let mut pixels = 0;
    each_row(points, size, |_, left, right| pixels += (right - left) as u64);
    pixels
}

impl Canvas {
    /// Draw the rows of a triangle that are in a share. Its corners go clockwise.
    pub fn triangle(&mut self, points: [&Point; 3], paint: &Paint, fog: Option<Fog>, share: Share) {
        let surface = Surface::new(points, fog);
        each_row(points, [self.width, self.height], |y, left, right| {
            if share.has(y as usize) {
                self.line(y, left, right, &surface, paint);
            }
        });
    }

    fn line(&mut self, y: i32, left: i32, right: i32, surface: &Surface, paint: &Paint) {
        let row = y as usize * self.width;
        let near = surface.near;
        let blend = paint.blend & BLEND;
        // What adds light or takes it away gets weaker in fog, and not the color of the fog.
        let fog_color = surface.fog.filter(|_| blend == 0 || blend == MIX).map_or([0; 3], |fog| spread(fog.color));
        let bright = |plane: Plane, x| fixed(plane.at(x, y), 1).clamp(0, 256 << 16);
        let last = right - 1;
        let mut light = surface.light.map(|plane| Walk::new(bright(plane, left), bright(plane, last), last - left));
        let divides = paint.texture.is_some() || surface.fog.is_some();
        let spot = |x| if divides { surface.spot(x, y) } else { Spot { u: 0.0, v: 0.0, fog: 0 } };

        let (mut x, mut here) = (left, spot(left));
        while x < right {
            let end = (x / STRETCH * STRETCH + STRETCH).min(right);
            // Each stretch goes to where the next one starts. The last stays inside the triangle.
            let goal = end.min(last);
            let (next, pixels) = (if goal > x { spot(goal) } else { here }, goal - x);
            let range = row + x as usize..row + end as usize;
            let mut run = Run {
                colors: &mut self.colors[range.clone()],
                depths: &mut self.depths[range],
                column: x as usize,
                dither: if self.dither { &DITHER[y as usize & 3] } else { &NO_DITHER },
                near: near.at(x, y),
                near_step: near.right,
                u: Walk::new(0, 0, 0),
                v: Walk::new(0, 0, 0),
                fog: Walk::new(here.fog, next.fog, pixels),
                fog_color,
                light: &mut light,
                blend,
                alpha: paint.alpha.into(),
            };
            let foggy = surface.fog.is_some();
            if let Some(texture) = &paint.texture {
                let level = texture.level(surface.level(texture, here, x, y));
                run.u = Walk::new(fixed(here.u, level.width), fixed(next.u, level.width), pixels);
                run.v = Walk::new(fixed(here.v, level.height), fixed(next.v, level.height), pixels);
                let (palette, offset) = texture.palette.unwrap_or((&[0; PALETTE_SIZE], 0));
                let clamp = texture.clamp;
                match (texture.palette.is_some(), texture.smooth) {
                    (false, false) => draw(run, Lookup::<false, false> { level, palette, offset, clamp }, foggy),
                    (false, true) => draw(run, Lookup::<false, true> { level, palette, offset, clamp }, foggy),
                    (true, false) => draw(run, Lookup::<true, false> { level, palette, offset, clamp }, foggy),
                    (true, true) => draw(run, Lookup::<true, true> { level, palette, offset, clamp }, foggy),
                }
            } else {
                draw(run, Plain, foggy);
            }
            (x, here) = (end, next);
        }
    }
}
