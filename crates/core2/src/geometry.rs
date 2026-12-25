//! Moves, lights and clips the corners of shapes, for the 3D unit.
//!
//! This uses floating point, and [`crate::float`] explains why that is safe. A number that gets too
//! large would end up as infinity or as something that is not a number, so whoever uses a result
//! checks that first. The square root is the CPU's.

#![allow(clippy::float_arithmetic)]

use crate::float;
use crate::raster::{FINE, Fog, Point, area};
use alloc::vec::Vec;
use core::array::from_fn;

pub type Vector = [f32; 3];

// The smallest and largest numbers that some fields can hold, as their bits.
pub const ZOOMS: [u32; 2] = [1.0f32.to_bits(), 65_536.0f32.to_bits()];
pub const NEARS: [u32; 2] = [0.001f32.to_bits(), 65_536.0f32.to_bits()];
pub const RADII: [u32; 2] = [0, f32::MAX.to_bits()];
pub const REACHES: [u32; 2] = [0.001f32.to_bits(), f32::MAX.to_bits()];

/// The numbers that some bits stand for.
pub fn numbers<const COUNT: usize>(bits: [u32; COUNT]) -> [f32; COUNT] {
    bits.map(f32::from_bits)
}

/// Moves points: a turn and a scale, and then a step.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Matrix {
    rows: [Vector; 3],
    step: Vector,
}

fn dot(a: Vector, b: Vector) -> f32 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

fn cross(a: Vector, b: Vector) -> Vector {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}

fn add(a: Vector, b: Vector) -> Vector {
    from_fn(|i| a[i] + b[i])
}

fn sub(a: Vector, b: Vector) -> Vector {
    from_fn(|i| a[i] - b[i])
}

fn scale(a: Vector, by: f32) -> Vector {
    a.map(|x| x * by)
}

fn is_finite(a: Vector) -> bool {
    a.into_iter().all(f32::is_finite)
}

/// The root of a number that is not below 0. That of infinity is infinity.
fn root(square: f32) -> f32 {
    float::sqrt(square.to_bits()).map_or(f32::INFINITY, f32::from_bits)
}

/// A direction with a length of 1, and the length it had. A length of 0 stays.
fn normal(a: Vector) -> (Vector, f32) {
    let length = root(dot(a, a));
    (if length > 0.0 { scale(a, 1.0 / length) } else { a }, length)
}

/// Roll, then pitch, then heading: the rows of the matrix.
fn turn([pitch, heading, roll]: [u16; 3]) -> [Vector; 3] {
    let both = |angle: u16| {
        let [sin, cos] = [angle, angle.wrapping_add(0x4000)].map(|angle| f32::from_bits(float::sin(angle)));
        (sin, cos)
    };
    let ((sp, cp), (sh, ch), (sr, cr)) = (both(pitch), both(heading), both(roll));
    [
        [ch * cr + sh * sp * sr, ch * sr - sh * sp * cr, sh * cp],
        [-cp * sr, cp * cr, sp],
        [ch * sp * sr - sh * cr, -(sh * sr) - ch * sp * cr, ch * cp],
    ]
}

impl Matrix {
    /// Scale, turn and then move.
    pub fn place(angles: [u16; 3], step: Vector, scale: Vector) -> Matrix {
        Matrix { rows: turn(angles).map(|row| from_fn(|i| row[i] * scale[i])), step }
    }

    /// First `inner`, then this.
    pub fn after(&self, inner: &Matrix) -> Matrix {
        let columns: [Vector; 3] = from_fn(|column| self.turn(from_fn(|row| inner.rows[row][column])));
        Matrix { rows: from_fn(|row| from_fn(|column| columns[column][row])), step: self.point(inner.step) }
    }

    fn turn(&self, a: Vector) -> Vector {
        self.rows.map(|row| dot(row, a))
    }

    fn point(&self, a: Vector) -> Vector {
        add(self.turn(a), self.step)
    }

    pub fn is_finite(&self) -> bool {
        self.rows.into_iter().chain([self.step]).all(is_finite)
    }

    /// No point ends up farther from the middle than this times its distance before.
    fn stretch(&self) -> f32 {
        root(self.rows.iter().map(|row| dot(*row, *row)).sum())
    }

    /// Whether shapes come out as in a mirror.
    fn mirrors(&self) -> bool {
        dot(self.rows[0], cross(self.rows[1], self.rows[2])) < 0.0
    }

    /// The matrix for the directions that surfaces face. It is another one, because a scale that
    /// squeezes a shape makes its slopes steeper.
    fn for_normals(&self) -> Matrix {
        let [a, b, c] = self.rows;
        let sign = if self.mirrors() { -1.0 } else { 1.0 };
        Matrix { rows: [cross(b, c), cross(c, a), cross(a, b)].map(|row| scale(row, sign)), step: [0.0; 3] }
    }
}

/// The direction that a triangle faces. It is seen from where its corners go clockwise.
fn facing([a, b, c]: [Vector; 3]) -> Vector {
    normal(cross(sub(b, a), sub(c, a))).0
}

fn middle([a, b, c]: [Vector; 3]) -> Vector {
    scale(add(add(a, b), c), 1.0 / 3.0)
}

#[derive(Clone, Copy, Debug)]
pub enum Light {
    /// Everywhere the same.
    Base { color: Vector },
    /// From one direction, which has a length of 1.
    Sun { color: Vector, from: Vector },
    /// From a point, down to nothing at a distance.
    Lamp { color: Vector, at: Vector, reach: f32 },
}

impl Light {
    /// `place` is the direction of the sun, of any length. `None` if it has none.
    pub fn sun(color: Vector, place: Vector) -> Option<Light> {
        let (from, length) = normal(place);
        (length > 0.0 && length.is_finite()).then_some(Light::Sun { color, from })
    }

    /// `reach` is the bits of a number.
    pub fn lamp(color: Vector, at: Vector, reach: u32) -> Light {
        Light::Lamp { color, at, reach: f32::from_bits(reach) }
    }
}

/// Fog between two distances, given as the bits of numbers. `None` if the second is not larger.
pub fn fog(start: u32, full: u32, color: u16) -> Option<Fog> {
    let [start, full] = numbers([start, full]).map(f64::from);
    (full > start).then(|| Fog { start, rate: 1.0 / (full - start), color })
}

/// The light on a surface at a point that faces a direction, for each channel. 1 is full, and what
/// everything has if there is no lighting.
fn shine(lights: Option<&[Light]>, at: Vector, facing: Vector) -> Vector {
    let Some(lights) = lights else { return [1.0; 3] };
    let mut sum = [0.0; 3];
    for light in lights {
        let (color, strength) = match *light {
            Light::Base { color } => (color, 1.0),
            Light::Sun { color, from } => (color, dot(facing, from)),
            Light::Lamp { color, at: lamp, reach } => {
                let (from, distance) = normal(sub(lamp, at));
                if distance < reach { (color, dot(facing, from) * (1.0 - distance / reach)) } else { (color, 0.0) }
            }
        };
        if strength > 0.0 {
            sum = add(sum, scale(color, strength));
        }
    }
    sum
}

/// 0 to 31 as 0 to 1.
pub fn channels(color: u16) -> Vector {
    [0, 5, 10].map(|shift| f32::from(color >> shift & 31) / 31.0)
}

/// How a material takes light.
#[derive(Clone, Copy, Debug)]
pub struct Shade {
    pub color: Vector,
    /// Light of its own, 0-256.
    pub glow: u16,
    /// Each triangle has one brightness.
    pub flat: bool,
    /// The texture is a picture of the surroundings, which it reflects.
    pub shiny: bool,
    pub both_sides: bool,
}

impl Shade {
    /// How bright each channel is drawn, 0-256.
    fn brightness(&self, light: Vector, color: Vector) -> [f64; 3] {
        let glow = f32::from(self.glow) / 256.0;
        from_fn(|i| {
            let light = light[i] + glow;
            f64::from(if light > 1.0 { 1.0 } else { light } * color[i] * self.color[i]) * 256.0
        })
    }
}

/// The most that a corner can be from the camera's center, in pixels. Beyond it, triangles are cut. No
/// side of a picture is farther away.
const FAR_OUT: f32 = 2048.0;

/// Where the camera is and what it sees.
#[derive(Clone, Copy, Debug)]
pub struct Camera {
    /// The directions right, up and ahead.
    axes: [Vector; 3],
    at: Vector,
    /// How large something at a distance of 1 is, in pixels.
    zoom: f32,
    near: f32,
    center: [f32; 2],
    /// How far the picture's sides are from the center: left, right, top and bottom.
    sides: [f32; 4],
}

/// A corner that has been moved and lit.
#[derive(Clone, Copy, Debug)]
pub struct Corner {
    /// In the world.
    at: Vector,
    facing: Vector,
    /// From the camera: right, up and ahead.
    view: Vector,
    place: [f32; 2],
    light: Vector,
    color: Vector,
    /// Which sides of the picture it is outside of.
    outside: u8,
    mirrored: bool,
}

/// What a mesh says about a corner.
pub struct RawCorner {
    pub at: [i16; 3],
    pub facing: [i8; 3],
    pub part: usize,
    /// Its place in the texture, in 4,096ths.
    pub place: [i16; 2],
    pub color: u16,
}

/// Moves and lights the corners of a mesh.
pub struct Mover<'a> {
    parts: Vec<(Matrix, Matrix, bool)>,
    scale: f32,
    lights: Option<&'a [Light]>,
    camera: &'a Camera,
}

impl<'a> Mover<'a> {
    /// `scale` is the bits of a number.
    pub fn new(places: &[Matrix], scale: u32, lights: Option<&'a [Light]>, camera: &'a Camera) -> Mover<'a> {
        let parts = places.iter().map(|place| (*place, place.for_normals(), place.mirrors())).collect();
        Mover { parts, scale: f32::from_bits(scale), lights, camera }
    }

    /// `None` if a number gets too large.
    pub fn corner(&self, raw: &RawCorner) -> Option<Corner> {
        let (place, normals, mirrored) = &self.parts[raw.part];
        let at = place.point(raw.at.map(|x| f32::from(x) * self.scale));
        let view = self.camera.view(at);
        if !is_finite(at) || !is_finite(view) {
            return None;
        }
        let facing = normal(normals.turn(raw.facing.map(f32::from))).0;
        Some(Corner {
            at,
            facing,
            view,
            place: raw.place.map(|at| f32::from(at) / 4096.0),
            light: shine(self.lights, at, facing),
            color: channels(raw.color),
            outside: self.camera.outside(view),
            mirrored: *mirrored,
        })
    }
}

/// Bits of `outside`: nearer than the camera sees, the four sides, and too far to draw without cutting.
const NEARER: u8 = 1;
const SIDES: u8 = 0x1F;
const MUST_CUT: u8 = 0x20 | NEARER;

/// A corner of what is left of a triangle after cutting.
#[derive(Clone, Copy, Debug, Default)]
struct Cut {
    view: Vector,
    place: [f32; 2],
    light: [f64; 3],
}

/// A triangle has 3 corners, and each of the 5 cuts can add one.
pub const MOST_CORNERS: usize = 8;

/// What is left of a triangle after cutting, lit and ready to be drawn at any size.
#[derive(Clone, Copy, Debug)]
pub struct Shape {
    corners: [Cut; MOST_CORNERS],
    count: usize,
    both_sides: bool,
}

impl Shape {
    /// Where its corners are in the picture, or in one with `scale` times the width and height.
    /// Returns how many there are. They go around it, clockwise. 0 is for one that cannot be seen.
    pub fn points(&self, camera: &Camera, scale: i32, out: &mut [Point; MOST_CORNERS]) -> usize {
        let count = self.count;
        for (out, corner) in out.iter_mut().zip(&self.corners[..count]) {
            *out = camera.project(corner, scale);
        }
        let size: i64 = (2..count).map(|i| area([&out[0], &out[i - 1], &out[i]])).sum();
        if size < 0 && self.both_sides {
            out[..count].reverse();
        }
        if size == 0 || size < 0 && !self.both_sides { 0 } else { count }
    }
}

impl Camera {
    pub fn new(at: Vector, angles: [u16; 3], [zoom, near]: [f32; 2], center: [i16; 2]) -> Camera {
        let rows = turn(angles);
        let axes = from_fn(|column| from_fn(|row| rows[row][column]));
        Camera { axes, at, zoom, near, center: center.map(f32::from), sides: [0.0; 4] }
    }

    /// Aim at a picture of a size in pixels.
    pub fn sees(&mut self, size: [usize; 2]) {
        let ([x, y], [width, height]) = (self.center, size.map(|side| f32::from(side as u16)));
        self.sides = [x, width - x, y, height - y];
    }

    fn view(&self, at: Vector) -> Vector {
        self.turn(sub(at, self.at))
    }

    fn turn(&self, a: Vector) -> Vector {
        self.axes.map(|axis| dot(axis, a))
    }

    /// Where a corner is outside of the picture.
    fn outside(&self, [x, y, ahead]: Vector) -> u8 {
        let (x, y) = (x * self.zoom, y * self.zoom);
        let [left, right, top, bottom] = self.sides;
        let far = ahead * FAR_OUT;
        let tests = [ahead < self.near, x < -left * ahead, x > right * ahead, y > top * ahead, y < -bottom * ahead, {
            x < -far || x > far || y < -far || y > far
        }];
        tests.into_iter().enumerate().fold(0, |bits, (bit, test)| bits | u8::from(test) << bit)
    }

    /// Whether a ball around the middle of a part is wholly outside of the picture. `radius` is the bits
    /// of its size before the part's scale. 0 means that it is not known.
    pub fn misses(&self, part: &Matrix, radius: u32) -> bool {
        if radius << 1 == 0 {
            return false;
        }
        let radius = f32::from_bits(radius) * part.stretch();
        let [x, y, ahead] = self.view(part.step);
        let [left, right, top, bottom] = self.sides;
        // How far the middle is past a side, times the length of that side's direction.
        let past = |across: f32, side: f32| {
            across * self.zoom - side * ahead > radius * root(self.zoom * self.zoom + side * side)
        };
        ahead + radius < self.near || past(-x, left) || past(x, right) || past(y, top) || past(-y, bottom)
    }

    /// The way that a look from the camera goes on when a surface reflects it.
    fn reflection(&self, at: Vector, facing: Vector) -> Vector {
        let ahead = normal(sub(at, self.at)).0;
        sub(ahead, scale(facing, 2.0 * dot(ahead, facing)))
    }

    fn project(&self, corner: &Cut, scale: i32) -> Point {
        let near = 1.0 / f64::from(corner.view[2]);
        // Rounded to the nearest 16th. Adding a large number first makes it round down.
        let place = |center: f32, across: f32| {
            let place = f64::from(center) + f64::from(across) * f64::from(self.zoom) * near;
            const LARGE: i32 = 1 << 20;
            (place * f64::from(FINE * scale) + 0.5 + f64::from(LARGE)) as i32 - LARGE
        };
        Point {
            x: place(self.center[0], corner.view[0]),
            y: place(self.center[1], -corner.view[1]),
            near,
            u: corner.place[0].into(),
            v: corner.place[1].into(),
            light: corner.light,
        }
    }

    /// Work out how to draw a triangle: cut it down to what can be drawn, and light it. `None` if it cannot
    /// be seen at any size up to `scale` times the picture's.
    pub fn triangle(
        &self,
        mut corners: [&Corner; 3],
        shade: &Shade,
        lights: Option<&[Light]>,
        scale: i32,
    ) -> Option<Shape> {
        let [a, b, c] = corners.map(|corner| corner.outside);
        if a & b & c & SIDES != 0 {
            return None;
        }
        if corners[0].mirrored {
            corners.swap(1, 2);
        }
        let mut list = [Cut::default(); MOST_CORNERS];
        for (cut, corner) in list.iter_mut().zip(corners) {
            (cut.view, cut.place) = (corner.view, corner.place);
        }
        let whole = (a | b | c) & MUST_CUT == 0;
        // Most triangles that are turned away need no light.
        let away = |scale| area([0, 1, 2].map(|i| self.project(&list[i], scale)).each_ref()) <= 0;
        if whole && !shade.both_sides && (1..=scale).all(away) {
            return None;
        }
        let one = shade.flat.then(|| {
            let at = corners.map(|corner| corner.at);
            let facing = facing(at);
            (facing, shine(lights, middle(at), facing))
        });
        for (cut, corner) in list.iter_mut().zip(corners) {
            let light = one.map_or(corner.light, |(_, light)| light);
            cut.light = shade.brightness(light, corner.color);
        }
        if shade.shiny {
            let ways =
                corners.map(|corner| self.reflection(corner.at, one.map_or(corner.facing, |(facing, _)| facing)));
            for (cut, place) in list.iter_mut().zip(surroundings(ways)) {
                cut.place = place;
            }
        }
        let mut count = 3;
        if !whole {
            let far = FAR_OUT / self.zoom;
            // How far inside a point is.
            let insides: [&dyn Fn(Vector) -> f32; 5] = [
                &|[_, _, ahead]| ahead - self.near,
                &|[x, _, ahead]| ahead * far + x,
                &|[x, _, ahead]| ahead * far - x,
                &|[_, y, ahead]| ahead * far + y,
                &|[_, y, ahead]| ahead * far - y,
            ];
            for inside in insides {
                (list, count) = cut_side(&list[..count], inside);
            }
        }
        Some(Shape { corners: list, count, both_sides: shade.both_sides })
    }
}

/// The places in a picture of the surroundings for three ways to look. Its upper half shows what is above
/// the horizon and its lower half what is below. A triangle uses one half, the one that its middle needs,
/// so each half shows a little past the horizon.
fn surroundings(ways: [Vector; 3]) -> [[f32; 2]; 3] {
    let (side, half) = if ways[0][1] + ways[1][1] + ways[2][1] < 0.0 { (-1.0, 0.75) } else { (1.0, 0.25) };
    ways.map(|[x, y, z]| {
        // 1 at the horizon, and less towards the middle. Looking far past the horizon stops at the edge.
        let depth = 1.0 + y * side;
        let reach = |along: f32| {
            let most = depth * EDGE;
            let along = if along < -most { -most } else { along };
            if along > most { most } else { along }
        };
        let place = if depth > 0.0 { [reach(x) / depth, reach(z) / depth] } else { [0.0, EDGE] };
        [0.5 + place[0] * 0.5 / EDGE, half - place[1] * 0.25 / EDGE]
    })
}

/// How far the edges of a half of the surroundings are from its middle. The horizon is at 1.
const EDGE: f32 = 4.0 / 3.0;

/// Cut off what is on the wrong side of a plane.
fn cut_side(corners: &[Cut], inside: &dyn Fn(Vector) -> f32) -> ([Cut; MOST_CORNERS], usize) {
    let (mut out, mut count) = ([Cut::default(); MOST_CORNERS], 0);
    let mut push = |corner| {
        // Rounding can make a sliver cross a plane more often than it should. What does not fit is tiny.
        if count < MOST_CORNERS {
            out[count] = corner;
            count += 1;
        }
    };
    for (i, corner) in corners.iter().enumerate() {
        let next = &corners[(i + 1) % corners.len()];
        let (here, there) = (inside(corner.view), inside(next.view));
        if here >= 0.0 {
            push(*corner);
        }
        if (here >= 0.0) != (there >= 0.0) {
            // Always from the inside out, so that two triangles that share a side cut it at one point.
            let (from, to, part) = if here >= 0.0 {
                (corner, next, here / (here - there))
            } else {
                (next, corner, there / (there - here))
            };
            let part64 = f64::from(part);
            push(Cut {
                view: from_fn(|i| from.view[i] + (to.view[i] - from.view[i]) * part),
                place: from_fn(|i| from.place[i] + (to.place[i] - from.place[i]) * part),
                light: from_fn(|i| from.light[i] + (to.light[i] - from.light[i]) * part64),
            });
        }
    }
    (out, count)
}
