//! The 3D unit: reads a list of commands, and draws the pictures that it describes.
//!
//! All the work is done at the moment that the list starts, from memory as it is then. The pictures
//! appear in video RAM at the first vertical blank after the time that the unit would have needed.

use crate::float;
use crate::geometry::{self, Camera, Corner, Light, MOST_CORNERS, Matrix, Mover, RawCorner, Shade, Vector};
use crate::machine::Machine;
use crate::memory::{PALETTES, SPRITES};
use crate::model::{Model, Two};
use crate::raster::{self, Canvas, Fog, Paint, Point, Texture, area};
use crate::sharp::{SCALE, Sharp};
use crate::stop::Stop;
use crate::video::{BLEND, DIRECT, INDEXED, KIND, PALETTE_SIZE};
use alloc::vec::Vec;
use core::ops::{Range, RangeInclusive};
use slime_state::{Reader, StateError, Writer, check};

// Commands, each a record of 12 bytes.
const COMMAND_SIZE: usize = 12;
const END: u16 = 0;
const PICTURE: u16 = 1;
const CAMERA: u16 = 2;
const LIGHTS: u16 = 3;
const FOG: u16 = 4;
const MATERIALS: u16 = 5;
const MESH: u16 = 6;

const PICTURE_SIZE: usize = 16;
const CAMERA_SIZE: usize = 32;
const LIGHT_SIZE: usize = 20;
const FOG_SIZE: usize = 12;
const MATERIAL_SIZE: usize = 20;
const PLACE_SIZE: usize = 32;
const MESH_SIZE: usize = 16;
const CORNER_SIZE: usize = 16;
const TRIANGLE_SIZE: usize = 8;

/// The most pixels along the side of a picture.
const LARGEST_PICTURE: u16 = 1024;
/// Where the middle of what a camera sees can be, so that no side of a picture is far from it.
const CENTERS: RangeInclusive<i16> = -1024..=2048;
const MOST_LIGHTS: u16 = 5;
const MOST_PARTS: u16 = 16;

// Bits of a picture's `MODE`.
const DITHER: u16 = 1;
const KEEP: u16 = 2;

// Bits of a material's `MODE` that layers do not have.
const SMOOTH: u16 = 0x100;
const CLAMP: u16 = 0x200;
const FLAT: u16 = 0x400;
const SHINY: u16 = 0x800;
const BOTH_SIDES: u16 = 0x1000;
const ALL_MODES: u16 = KIND | BLEND | SMOOTH | CLAMP | FLAT | SHINY | BOTH_SIDES;

/// The unit has a clock of its own, which is the same whatever the speed of the CPU.
const CYCLES_PER_LINE: u64 = 1280;
// Cycles that things take.
const COMMAND_COST: u64 = 16;
const PLACE_COST: u64 = 64;
const CORNER_COST: u64 = 24;
const TRIANGLE_COST: u64 = 8;
/// On top of that, for a triangle that is not turned away or outside of the picture.
const DRAWN_COST: u64 = 44;
/// Pixels of a new picture that are cleared in a cycle.
const CLEARED: u64 = 16;
/// The most frames that a list can take.
const MOST_FRAMES: u64 = 8;
/// The same in cycles.
const fn most_cycles<M: Model>() -> u64 {
    MOST_FRAMES * M::LINES * CYCLES_PER_LINE
}

/// What is wrong with a list of commands.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum SceneError {
    /// Something that is not at an even address, wholly in ROM or work RAM.
    Range {
        what: &'static str,
        address: u32,
        size: u32,
    },
    Command(u16),
    /// A field that is too large, too small or has bits that must be 0.
    Field {
        what: &'static str,
        field: &'static str,
        value: u32,
    },
    /// A field that does not hold a number, or one that is out of its range.
    Number {
        what: &'static str,
        field: &'static str,
        bits: u32,
    },
    /// A sun without a direction.
    Dark,
    /// Something that has to come earlier in the list.
    Missing(&'static str),
    /// A part whose parent does not come before it.
    Parent {
        part: u16,
        parent: u16,
    },
    /// Pixels that are not at an even address or not all in video RAM.
    Pixels {
        what: &'static str,
        address: u32,
        size: u32,
    },
    /// A number in a triangle or a corner that is past the end of what it counts.
    Past {
        what: &'static str,
        value: u16,
        count: u16,
    },
    /// Something got too large for a floating-point number.
    TooLarge,
    TooLong,
}

/// A finished picture that waits for its time, or what was in its place.
#[derive(Clone, Debug)]
struct Stored {
    /// Its place in video RAM.
    start: usize,
    /// Bytes from one row to the next.
    stride: usize,
    width: usize,
    colors: Vec<u16>,
}

/// Where a picture is drawn: at its own size, and again with more pixels if somebody wants that. What a
/// game can notice only depends on the first.
struct Easel<'a> {
    canvas: &'a mut Canvas,
    sharp: Option<&'a mut Sharp>,
}

impl Stored {
    /// Its place in words, as [`Sharp`] wants it: its start, stride, width and height.
    fn place(&self, height: usize) -> [usize; 4] {
        [self.start / 2, self.stride / 2, self.width, height]
    }

    /// Swap with what is in video RAM.
    fn swap(&mut self, video: &mut [u8]) {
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

#[derive(Clone, Debug, Default)]
pub(crate) struct Scene {
    /// The pictures that appear when the list is finished.
    pictures: Vec<Stored>,
    /// The cycle at which that is, or `None` if there is no list.
    ready: Option<u64>,
    /// Lines that the last list took.
    pub time: u16,
    /// Kept between lists, to use its memory again.
    canvas: Canvas,
}

impl Scene {
    pub fn is_busy(&self) -> bool {
        self.ready.is_some()
    }

    /// Write into a save state when the list is finished.
    pub fn write(&self, to: &mut Writer) {
        let Scene { pictures: _, ready, time, canvas: _ } = self;
        to.value(&ready.is_some());
        to.value(&ready.unwrap_or(0));
        to.value(time);
    }

    /// `cycles` is the time since reset. The pictures are still missing.
    pub fn read(from: &mut Reader, cycles: u64) -> core::result::Result<Scene, StateError> {
        let is_busy: bool = from.value()?;
        let ready: u64 = from.value()?;
        check(ready <= cycles + most_cycles::<Two>(), "the 3D unit")?;
        Ok(Scene { ready: is_busy.then_some(ready), time: from.value()?, ..Scene::default() })
    }

    /// Write the pictures that wait into a save state, as what they will change in video RAM: one
    /// bit for each of its words, and then the words. However many pictures there are, the size is
    /// the same. Where one covers another, only the last counts, as it will in video RAM.
    pub fn write_pictures(&self, to: &mut Writer, video_size: usize) {
        let rows = || {
            self.pictures.iter().flat_map(|picture| {
                let rows = picture.colors.chunks_exact(picture.width).enumerate();
                rows.map(|(row, colors)| (picture.start + row * picture.stride, colors))
            })
        };
        to.space(video_size / 16, |bits| {
            bits.fill(0);
            for (start, colors) in rows() {
                (start / 2..start / 2 + colors.len()).for_each(|word| bits[word / 8] |= 1 << (word % 8));
            }
        });
        to.space(video_size, |words| {
            words.fill(0);
            for (start, colors) in rows() {
                for (word, color) in words[start..].as_chunks_mut().0.iter_mut().zip(colors) {
                    *word = color.to_le_bytes();
                }
            }
        });
    }

    /// Take the pictures back out: one for each run of words that change.
    pub fn read_pictures(&mut self, bits: &[u8], words: &[u8]) {
        self.pictures.clear();
        if !self.is_busy() {
            return;
        }
        let mut add = |run: Range<usize>| {
            let colors: Vec<u16> =
                words[run.start * 2..run.end * 2].as_chunks().0.iter().map(|word| u16::from_le_bytes(*word)).collect();
            self.pictures.push(Stored { start: run.start * 2, stride: run.len() * 2, width: run.len(), colors });
        };
        let mut start = None;
        for (index, bits) in bits.iter().enumerate() {
            // Nearly all bytes go on as the last one ended.
            if *bits == if start.is_some() { 0xFF } else { 0 } {
                continue;
            }
            for bit in 0..8 {
                let word = index * 8 + bit;
                match start {
                    None if bits >> bit & 1 != 0 => start = Some(word),
                    Some(from) if bits >> bit & 1 == 0 => {
                        add(from..word);
                        start = None;
                    }
                    _ => {}
                }
            }
        }
        if let Some(from) = start {
            add(from..words.len() / 2);
        }
    }
}

/// A record of a list or something that it points to.
#[derive(Clone, Copy)]
struct Record<'a> {
    what: &'static str,
    bytes: &'a [u8],
}

type Result<T> = core::result::Result<T, SceneError>;

impl Record<'_> {
    fn word(&self, offset: usize) -> u16 {
        u16::from_le_bytes([self.bytes[offset], self.bytes[offset + 1]])
    }

    fn long(&self, offset: usize) -> u32 {
        u32::from(self.word(offset)) | u32::from(self.word(offset + 2)) << 16
    }

    fn words<const COUNT: usize>(&self, offset: usize) -> [u16; COUNT] {
        core::array::from_fn(|i| self.word(offset + i * 2))
    }

    /// A field that has to be in a range.
    fn check(&self, field: &'static str, value: u32, good: bool) -> Result<()> {
        if good { Ok(()) } else { Err(SceneError::Field { what: self.what, field, value }) }
    }

    fn check_word(&self, field: &'static str, offset: usize, good: impl Fn(u16) -> bool) -> Result<u16> {
        let value = self.word(offset);
        self.check(field, value.into(), good(value)).map(|()| value)
    }

    /// The bits of a floating-point number.
    fn number(&self, field: &'static str, offset: usize) -> Result<u32> {
        let bits = self.long(offset);
        float::check(bits).map_err(|_| SceneError::Number { what: self.what, field, bits })
    }

    /// Three numbers in a row.
    fn vector(&self, fields: [&'static str; 3], offset: usize) -> Result<Vector> {
        let [x, y, z] = fields;
        let numbers = [self.number(x, offset)?, self.number(y, offset + 4)?, self.number(z, offset + 8)?];
        Ok(geometry::numbers(numbers))
    }

    /// A number between two others.
    fn number_within(&self, field: &'static str, offset: usize, range: [u32; 2]) -> Result<u32> {
        let bits = self.number(field, offset)?;
        let above = |a, b| !float::compare(a, b).expect("both are numbers").c;
        if above(bits, range[0]) && above(range[1], bits) {
            return Ok(bits);
        }
        Err(SceneError::Number { what: self.what, field, bits })
    }
}

const POSITION: [&str; 3] = ["X", "Y", "Z"];

struct Material {
    mode: u16,
    alpha: u16,
    shade: Shade,
    /// The place of its texture in video RAM, and its size in bytes.
    pixels: Range<usize>,
    palette: u16,
    width: u16,
    height: u16,
    levels: u16,
}

impl Material {
    /// How to draw it, from what is in video RAM now.
    fn paint<'a, M: Model>(&self, machine: &'a Machine<M>) -> Paint<'a> {
        let kind = self.mode & KIND;
        let palettes = machine.tables[(PALETTES - SPRITES) as usize..].as_chunks::<PALETTE_SIZE>().0;
        let palette = (&palettes[usize::from(self.palette >> 8)], self.palette as u8);
        let texture = (kind != 0).then(|| Texture {
            bytes: &machine.video[self.pixels.clone()],
            width: self.width,
            height: self.height,
            levels: self.levels,
            palette: (kind == INDEXED).then_some(palette),
            smooth: self.mode & SMOOTH != 0,
            clamp: self.mode & CLAMP != 0,
        });
        Paint { texture, blend: self.mode & BLEND, alpha: self.alpha }
    }
}

/// What the commands so far have set.
#[derive(Default)]
struct State {
    camera: Option<Camera>,
    /// `None` if there is no lighting.
    lights: Option<Vec<Light>>,
    fog: Option<Fog>,
    materials: Vec<Material>,
    /// Cycles so far, and the most there can be.
    cycles: u64,
    limit: u64,
    corners: Vec<Corner>,
}

/// Bytes at an even address, wholly in ROM or work RAM.
fn read<'a, M: Model>(machine: &'a Machine<M>, what: &'static str, address: u32, size: usize) -> Result<Record<'a>> {
    let bytes = if address.is_multiple_of(2) { machine.program_memory(address) } else { None };
    let bytes = bytes.and_then(|bytes| bytes.get(..size));
    bytes.map(|bytes| Record { what, bytes }).ok_or(SceneError::Range { what, address, size: size as u32 })
}

/// The place of pixels in video RAM.
fn find_pixels<M: Model>(
    machine: &Machine<M>,
    what: &'static str,
    address: u32,
    size: u32,
    direct: bool,
) -> Result<usize> {
    let start = address.checked_sub(M::VIDEO.start).map(|start| start as usize);
    let fits = start.filter(|start| start + size as usize <= machine.video.len());
    fits.filter(|start| !direct || start % 2 == 0).ok_or(SceneError::Pixels { what, address, size })
}

fn read_material<M: Model>(machine: &Machine<M>, record: Record) -> Result<Material> {
    let mode = record.check_word("MODE", 0, |mode| mode & !ALL_MODES == 0 && mode & KIND != 1)?;
    let is_on = |bit| mode & bit != 0;
    let mut material = Material {
        mode,
        alpha: record.check_word("ALPHA", 14, |alpha| alpha <= 256)?,
        shade: Shade {
            color: geometry::channels(record.word(16)),
            glow: record.check_word("GLOW", 18, |glow| glow <= 256)?,
            flat: is_on(FLAT),
            shiny: is_on(SHINY),
            both_sides: is_on(BOTH_SIDES),
        },
        pixels: 0..0,
        palette: record.word(2),
        width: record.word(8),
        height: record.word(10),
        levels: record.word(12),
    };
    if mode & KIND != 0 {
        record.check_word("PALETTE", 2, |palette| palette <= 0x0FFF)?;
        let side = |size: u16| size.is_power_of_two() && (8..=256).contains(&size);
        let size = [record.check_word("WIDTH", 8, side)?, record.check_word("HEIGHT", 10, side)?];
        // The last copy has one pixel along its longer side.
        let most = size[0].max(size[1]).ilog2();
        let levels = record.check_word("LEVELS", 12, |levels| u32::from(levels) <= most)?;
        let direct = mode & KIND == DIRECT;
        let bytes = raster::texture_size(size[0], size[1], levels, direct);
        let start = find_pixels(machine, "texture", record.long(4), bytes, direct)?;
        material.pixels = start..start + bytes as usize;
    } else {
        // There is nothing to reflect without a texture, and nothing to smooth.
        record.check("MODE", mode.into(), !is_on(SHINY | SMOOTH | CLAMP))?;
    }
    Ok(material)
}

impl State {
    /// Take time.
    fn spend(&mut self, cycles: u64) -> Result<()> {
        self.cycles += cycles;
        if self.cycles <= self.limit { Ok(()) } else { Err(SceneError::TooLong) }
    }

    /// Start on a picture. Returns where it goes, with the colors that it has now.
    fn picture<M: Model>(&mut self, machine: &Machine<M>, address: u32, easel: &mut Easel) -> Result<Stored> {
        let record = read(machine, "picture", address, PICTURE_SIZE)?;
        let side = |size| (1..=LARGEST_PICTURE).contains(&size);
        let width = record.check_word("WIDTH", 4, side)?;
        let height = record.check_word("HEIGHT", 6, side)?;
        let stride = record.check_word("STRIDE", 8, |stride| stride >= width)?;
        let mode = record.check_word("MODE", 10, |mode| mode <= DITHER | KEEP)?;
        record.check_word("last word", 14, |word| word == 0)?;
        let size = (u32::from(stride) * u32::from(height - 1) + u32::from(width)) * 2;
        let start = find_pixels(machine, "picture", record.long(0), size, true)?;
        self.spend((u64::from(width) * u64::from(height)).div_ceil(CLEARED))?;

        let (width, height, stride) = (usize::from(width), usize::from(height), usize::from(stride) * 2);
        let mut stored = Stored { start, stride, width, colors: Vec::new() };
        // The colors that the canvas had are not needed any more, but their memory is.
        let mut colors = core::mem::take(&mut easel.canvas.colors);
        colors.clear();
        if mode & KEEP != 0 {
            for row in 0..height {
                let row = &machine.video[start + row * stride..][..width * 2];
                colors.extend(row.as_chunks().0.iter().map(|color| u16::from_le_bytes(*color)));
            }
        } else {
            colors.resize(width * height, record.word(12));
        }
        stored.colors.reserve_exact(width * height);
        easel.canvas.start(width, height, colors, mode & DITHER != 0);
        if let Some(sharp) = &mut easel.sharp {
            let clear = (mode & KEEP == 0).then(|| record.word(12));
            sharp.start_picture(stored.place(height), mode & DITHER != 0, clear, &machine.video);
        }
        Ok(stored)
    }

    fn read_camera<M: Model>(&mut self, machine: &Machine<M>, address: u32) -> Result<()> {
        let record = read(machine, "camera", address, CAMERA_SIZE)?;
        let at = record.vector(POSITION, 0)?;
        record.check_word("MODE", 18, |mode| mode == 0)?;
        let zoom = record.number_within("ZOOM", 20, geometry::ZOOMS)?;
        let near = record.number_within("NEAR", 24, geometry::NEARS)?;
        let within = |word| CENTERS.contains(&(word as i16));
        record.check_word("CENTER_X", 28, within)?;
        record.check_word("CENTER_Y", 30, within)?;
        let center = record.words(28).map(|word| word as i16);
        self.camera = Some(Camera::new(at, record.words(12), geometry::numbers([zoom, near]), center));
        Ok(())
    }

    fn read_lights<M: Model>(&mut self, machine: &Machine<M>, count: u16, address: u32) -> Result<()> {
        let records = read(machine, "lights", address, usize::from(count) * LIGHT_SIZE)?;
        let mut lights = Vec::new();
        for bytes in records.bytes.chunks_exact(LIGHT_SIZE) {
            let record = Record { what: "light", bytes };
            let kind = record.check_word("KIND", 0, |kind| kind <= 2)?;
            let color = geometry::channels(record.word(2));
            lights.push(match kind {
                0 => Light::Base { color },
                1 => {
                    let light = Light::sun(color, record.vector(POSITION, 4)?);
                    light.ok_or(SceneError::Dark)?
                }
                _ => {
                    let reach = record.number_within("REACH", 16, geometry::REACHES)?;
                    Light::lamp(color, record.vector(POSITION, 4)?, reach)
                }
            });
        }
        self.lights = (count > 0).then_some(lights);
        Ok(())
    }

    fn read_fog<M: Model>(&mut self, machine: &Machine<M>, address: u32) -> Result<()> {
        let record = read(machine, "fog", address, FOG_SIZE)?;
        let (start, end) = (record.number("START", 0)?, record.number("FULL", 4)?);
        record.check_word("last word", 10, |word| word == 0)?;
        let fog = geometry::fog(start, end, record.word(8));
        self.fog = Some(fog.ok_or(SceneError::Number { what: "fog", field: "FULL", bits: end })?);
        Ok(())
    }

    fn read_materials<M: Model>(&mut self, machine: &Machine<M>, count: u16, address: u32) -> Result<()> {
        let records = read(machine, "materials", address, usize::from(count) * MATERIAL_SIZE)?;
        self.materials.clear();
        for bytes in records.bytes.chunks_exact(MATERIAL_SIZE) {
            self.materials.push(read_material(machine, Record { what: "material", bytes })?);
        }
        Ok(())
    }

    /// Where the parts of one copy of a mesh are.
    fn read_places<M: Model>(&mut self, machine: &Machine<M>, address: u32, parts: u16) -> Result<Vec<Matrix>> {
        self.spend(u64::from(parts) * PLACE_COST)?;
        let records = read(machine, "places", address, usize::from(parts) * PLACE_SIZE)?;
        let mut places: Vec<Matrix> = Vec::with_capacity(parts.into());
        for (part, bytes) in (0..).zip(records.bytes.chunks_exact(PLACE_SIZE)) {
            let record = Record { what: "place", bytes };
            let parent = record.word(0);
            if parent >= part && (part, parent) != (0, 0) {
                return Err(SceneError::Parent { part, parent });
            }
            let step = record.vector(POSITION, 8)?;
            let scale = record.vector(["SCALE_X", "SCALE_Y", "SCALE_Z"], 20)?;
            let mut matrix = Matrix::place(record.words(2), step, scale);
            if part > 0 {
                matrix = places[usize::from(parent)].after(&matrix);
            }
            if !matrix.is_finite() {
                return Err(SceneError::TooLarge);
            }
            places.push(matrix);
        }
        Ok(places)
    }

    /// Draw copies of a mesh.
    fn draw_mesh<M: Model>(
        &mut self,
        machine: &Machine<M>,
        count: u16,
        address: u32,
        places: u32,
        easel: &mut Easel,
    ) -> Result<()> {
        let header = read(machine, "mesh", address, MESH_SIZE)?;
        let [corners, triangles] = header.words(0);
        let parts = header.check_word("PARTS", 4, |parts| (1..=MOST_PARTS).contains(&parts))?;
        header.check_word("fourth word", 6, |word| word == 0)?;
        let scale = header.number("SCALE", 8)?;
        let radius = header.number_within("RADIUS", 12, geometry::RADII)?;
        let corner_bytes = usize::from(corners) * CORNER_SIZE;
        let size = MESH_SIZE + corner_bytes + usize::from(triangles) * TRIANGLE_SIZE;
        let (corners, triangles) = read(machine, "mesh", address, size)?.bytes[MESH_SIZE..].split_at(corner_bytes);

        let mut camera = self.camera.expect("checked before");
        camera.sees([easel.canvas.width, easel.canvas.height]);
        let paints: Vec<Paint> = self.materials.iter().map(|material| material.paint(machine)).collect();
        for copy in 0..u32::from(count) {
            let at = u64::from(places) + u64::from(copy) * u64::from(parts) * PLACE_SIZE as u64;
            // Past the last address there is nothing either way.
            let at = u32::try_from(at).unwrap_or(u32::MAX);
            let places = self.read_places(machine, at, parts)?;
            if !camera.misses(&places[0], radius) {
                self.move_corners(corners, scale, &places, &camera)?;
                self.draw_triangles(triangles, &camera, &paints, machine.specs.scene_pixels, easel)?;
            }
        }
        Ok(())
    }

    fn move_corners(&mut self, records: &[u8], scale: u32, places: &[Matrix], camera: &Camera) -> Result<()> {
        self.spend((records.len() / CORNER_SIZE) as u64 * CORNER_COST)?;
        self.corners.clear();
        let mover = Mover::new(places, scale, self.lights.as_deref(), camera);
        for bytes in records.chunks_exact(CORNER_SIZE) {
            let record = Record { what: "corner", bytes };
            let signed = |words: [u16; 2]| words.map(|word| word as i16);
            let part = bytes[9];
            if usize::from(part) >= places.len() {
                return Err(SceneError::Past { what: "part", value: part.into(), count: places.len() as u16 });
            }
            let corner = mover.corner(&RawCorner {
                at: record.words(0).map(|word: u16| word as i16),
                facing: [bytes[6], bytes[7], bytes[8]].map(|byte| byte as i8),
                part: part.into(),
                place: signed(record.words(10)),
                color: record.word(14),
            });
            self.corners.push(corner.ok_or(SceneError::TooLarge)?);
        }
        Ok(())
    }

    /// `speed` is how many pixels the unit draws in a cycle.
    fn draw_triangles(
        &mut self,
        records: &[u8],
        camera: &Camera,
        paints: &[Paint],
        speed: u32,
        easel: &mut Easel,
    ) -> Result<()> {
        self.spend((records.len() / TRIANGLE_SIZE) as u64 * TRIANGLE_COST)?;
        let mut points = [Point::default(); MOST_CORNERS];
        for bytes in records.chunks_exact(TRIANGLE_SIZE) {
            let record = Record { what: "triangle", bytes };
            let [a, b, c, number]: [u16; 4] = record.words(0);
            let corner = |value: u16| {
                let past = SceneError::Past { what: "corner", value, count: self.corners.len() as u16 };
                self.corners.get(usize::from(value)).ok_or(past)
            };
            let corners = [corner(a)?, corner(b)?, corner(c)?];
            let past = SceneError::Past { what: "material", value: number, count: self.materials.len() as u16 };
            let material = self.materials.get(usize::from(number)).ok_or(past)?;
            let scale = if easel.sharp.is_some() { SCALE as i32 } else { 1 };
            let Some(shape) = camera.triangle(corners, &material.shade, self.lights.as_deref(), scale) else {
                continue;
            };
            let paint = &paints[usize::from(number)];
            let draw = |canvas: &mut Canvas, count: usize, points: &[Point]| -> u64 {
                let fan = (2..count).map(|i| [&points[0], &points[i - 1], &points[i]]);
                fan.filter(|corners| area(*corners) > 0).map(|corners| canvas.triangle(corners, paint, self.fog)).sum()
            };
            if let Some(sharp) = &mut easel.sharp {
                let count = shape.points(camera, scale, &mut points);
                draw(&mut sharp.canvas, count, &points);
            }
            let count = shape.points(camera, 1, &mut points);
            if count == 0 {
                continue;
            }
            let pixels = draw(easel.canvas, count, &points);
            self.spend(DRAWN_COST + pixels.div_ceil(speed.into()))?;
        }
        Ok(())
    }
}

impl<M: Model> Machine<M> {
    /// Draw all the pictures of a list, and put each in video RAM after exchanging it with what was there.
    /// Returns the cycles that it takes, or the number of the command that has a problem.
    fn run_list(
        &mut self,
        list: u32,
        easel: &mut Easel,
        pictures: &mut Vec<Stored>,
    ) -> core::result::Result<u64, (u16, SceneError)> {
        let mut state = State { limit: most_cycles::<M>(), ..State::default() };
        let mut picture = None;
        for number in 0.. {
            // The time limit ends a list long before its number is too large.
            let done = self.run_command(list, number, &mut state, easel, pictures, &mut picture);
            if done.map_err(|problem| (number as u16, problem))? {
                break;
            }
        }
        Ok(state.cycles)
    }

    /// Returns whether it was the last.
    fn run_command(
        &mut self,
        list: u32,
        number: u32,
        state: &mut State,
        easel: &mut Easel,
        pictures: &mut Vec<Stored>,
        picture: &mut Option<Stored>,
    ) -> Result<bool> {
        let address = list.saturating_add(number * COMMAND_SIZE as u32);
        // Nothing has to follow the word that ends the list.
        let code = read(self, "command", address, 2)?.word(0);
        if code == END || code == PICTURE {
            if let Some(mut picture) = picture.take() {
                picture.colors.extend_from_slice(&easel.canvas.colors);
                if let Some(sharp) = &mut easel.sharp {
                    sharp.end_picture(picture.place(easel.canvas.height));
                }
                picture.swap(&mut self.video);
                pictures.push(picture);
            }
            if code == END {
                return Ok(true);
            }
        }
        let record = read(self, "command", address, COMMAND_SIZE)?;
        let (count, address, places) = (record.word(2), record.long(4), record.long(8));
        let one = |good| record.check("COUNT", count.into(), good);
        record.check("PLACES", places, code == MESH || places == 0)?;
        state.spend(COMMAND_COST)?;
        match code {
            PICTURE => {
                one(count == 1)?;
                let new = state.picture(self, address, easel)?;
                *picture = Some(new);
            }
            CAMERA => {
                one(count == 1)?;
                state.read_camera(self, address)?;
            }
            LIGHTS => {
                one(count <= MOST_LIGHTS)?;
                state.read_lights(self, count, address)?;
            }
            FOG => {
                one(count <= 1)?;
                state.fog = None;
                if count == 1 {
                    state.read_fog(self, address)?;
                }
            }
            MATERIALS => state.read_materials(self, count, address)?,
            MESH => {
                if picture.is_none() {
                    return Err(SceneError::Missing("picture"));
                }
                if state.camera.is_none() {
                    return Err(SceneError::Missing("camera"));
                }
                state.draw_mesh(self, count, address, places, easel)?;
            }
            _ => return Err(SceneError::Command(code)),
        }
        Ok(false)
    }

    /// The pictures of a list appear, if it is finished.
    pub(crate) fn finish_scene(&mut self) {
        if self.scene.ready.is_some_and(|ready| ready <= self.cycles) {
            for picture in &mut self.scene.pictures {
                picture.swap(&mut self.video);
            }
            self.scene.pictures.clear();
            self.scene.ready = None;
            if let Some(sharp) = &mut self.sharp {
                sharp.show_pictures();
            }
        }
    }

    /// Do the list of commands at an address.
    pub(crate) fn start_scene(&mut self, address: u32) -> core::result::Result<(), Stop> {
        if self.scene.is_busy() {
            return Err(Stop::SceneBusy);
        }
        // Everything is drawn in the canvas, and goes to video RAM when the picture is finished, so that
        // the pictures after it can use it as a texture. In the end what was there comes back.
        let mut canvas = core::mem::take(&mut self.scene.canvas);
        let mut pictures = Vec::new();
        let mut sharp = self.sharp.take();
        let mut easel = Easel { canvas: &mut canvas, sharp: sharp.as_deref_mut() };
        let result = self.run_list(address, &mut easel, &mut pictures);
        if let Some(sharp) = &mut sharp
            && result.is_err()
        {
            sharp.drop_pictures();
        }
        self.sharp = sharp;
        for picture in pictures.iter_mut().rev() {
            picture.swap(&mut self.video);
        }
        self.scene.canvas = canvas;
        let cycles = result.map_err(|(command, problem)| Stop::Scene { command, problem })?;
        self.scene.pictures = pictures;
        let cpu_cycles = (cycles * u64::from(self.specs.cycles_per_line)).div_ceil(CYCLES_PER_LINE);
        self.scene.ready = Some(self.cycles + cpu_cycles);
        self.scene.time = cycles.div_ceil(CYCLES_PER_LINE) as u16;
        Ok(())
    }
}
