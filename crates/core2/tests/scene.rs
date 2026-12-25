//! The 3D unit, with results worked out by hand from docs/2/SPEC.md.

mod common;
use common::{Data, boot, colors, get, poke, rgb, rom, set, set_long, share_and_idle, try_set, try_set_long};
use slime_core2::{Machine, SceneError, Stop};
use std::f64::consts::TAU;

const NOP: u8 = 0x01;
const SCENE: u32 = 0xFF_0018;
const SCENE_BUSY: u32 = 0xFF_001C;
const SCENE_TIME: u32 = 0xFF_001E;
const RAM: u32 = 0x80_0000;
const LIST: u32 = 0x81_0000;
const VIDEO: u32 = 0x90_0000;
const PICTURE: u32 = 0x92_0000;
const PALETTES: u32 = 0xD0_4000;
/// The size of the pictures here, unless they say otherwise.
const SIDE: u16 = 32;
const WHITE: u16 = 0xFFFF;
const BACK: u16 = 0x8000;

const DIRECT: u16 = 3;
const INDEXED: u16 = 2;
const MIX: u16 = 32;
const ADD: u16 = 64;
const SUBTRACT: u16 = 96;
const SMOOTH: u16 = 0x100;
const CLAMP: u16 = 0x200;
const FLAT: u16 = 0x400;
const SHINY: u16 = 0x800;
const BOTH_SIDES: u16 = 0x1000;

fn words(words: &[u16]) -> Vec<u8> {
    words.iter().flat_map(|word| word.to_le_bytes()).collect()
}

fn floats(numbers: &[f32]) -> Vec<u8> {
    numbers.iter().flat_map(|number| number.to_le_bytes()).collect()
}

/// Commands and the records that they point to, which are put in memory one after the other.
struct List {
    m: Machine,
    commands: Vec<u8>,
    next: u32,
}

#[derive(Clone, Copy)]
struct Corner {
    at: [i16; 3],
    facing: [i8; 3],
    part: u8,
    place: [i16; 2],
    color: u16,
}

fn corner(x: i16, y: i16, z: i16) -> Corner {
    Corner { at: [x, y, z], facing: [0, 0, -127], part: 0, place: [0, 0], color: WHITE }
}

#[derive(Clone, Copy)]
struct Material {
    mode: u16,
    palette: u16,
    texture: u32,
    size: [u16; 2],
    levels: u16,
    alpha: u16,
    color: u16,
    glow: u16,
}

fn plain(color: u16) -> Material {
    Material { mode: 0, palette: 0, texture: 0, size: [0, 0], levels: 0, alpha: 0, color, glow: 0 }
}

#[derive(Clone, Copy)]
struct Place {
    parent: u16,
    angles: [u16; 3],
    at: [f32; 3],
    scale: [f32; 3],
}

fn place(x: f32, y: f32, z: f32) -> Place {
    Place { parent: 0, angles: [0; 3], at: [x, y, z], scale: [1.0; 3] }
}

#[derive(Clone, Copy)]
struct Camera {
    at: [f32; 3],
    angles: [u16; 3],
    zoom: f32,
    near: f32,
    center: [i16; 2],
}

/// At a distance of 16, a pixel is as large as 1.
const CAMERA: Camera = Camera { at: [0.0; 3], angles: [0; 3], zoom: 16.0, near: 1.0, center: [16, 16] };

impl List {
    fn new() -> List {
        List { m: boot(rom(&[])), commands: Vec::new(), next: RAM }
    }

    fn put(&mut self, bytes: &[u8]) -> u32 {
        let address = self.next;
        poke(&mut self.m, address, bytes);
        self.next += bytes.len() as u32;
        address
    }

    fn command(&mut self, code: u16, count: u16, first: u32, second: u32) -> &mut List {
        self.commands.extend(words(&[code, count]));
        self.commands.extend([first, second].map(u32::to_le_bytes).concat());
        self
    }

    fn picture_at(&mut self, address: u32, [width, height, stride]: [u16; 3], mode: u16, color: u16) -> &mut List {
        let record = [&address.to_le_bytes()[..], &words(&[width, height, stride, mode, color, 0])].concat();
        let record = self.put(&record);
        self.command(1, 1, record, 0)
    }

    fn picture(&mut self) -> &mut List {
        self.picture_at(PICTURE, [SIDE; 3], 0, BACK)
    }

    fn camera(&mut self, camera: Camera) -> &mut List {
        let mut record = [floats(&camera.at), words(&camera.angles), words(&[0])].concat();
        record.extend(floats(&[camera.zoom, camera.near]));
        record.extend(words(&camera.center.map(|x| x as u16)));
        let record = self.put(&record);
        self.command(2, 1, record, 0)
    }

    /// Kind, color, place and reach.
    fn lights(&mut self, lights: &[(u16, u16, [f32; 3], f32)]) -> &mut List {
        let records: Vec<u8> = lights
            .iter()
            .flat_map(|(kind, color, [x, y, z], reach)| {
                [words(&[*kind, *color]), floats(&[*x, *y, *z, *reach])].concat()
            })
            .collect();
        let records = self.put(&records);
        self.command(3, lights.len() as u16, records, 0)
    }

    fn fog(&mut self, start: f32, full: f32, color: u16) -> &mut List {
        let record = self.put(&[floats(&[start, full]), words(&[color, 0])].concat());
        self.command(4, 1, record, 0)
    }

    fn materials(&mut self, materials: &[Material]) -> &mut List {
        let mut records = Vec::new();
        for m in materials {
            records.extend(words(&[m.mode, m.palette]));
            records.extend(m.texture.to_le_bytes());
            records.extend(words(&[m.size[0], m.size[1], m.levels, m.alpha, m.color, m.glow]));
        }
        let records = self.put(&records);
        self.command(5, materials.len() as u16, records, 0)
    }

    fn mesh_with(&mut self, header: [f32; 2], parts: u16, corners: &[Corner], triangles: &[[u16; 4]]) -> u32 {
        let mut mesh = words(&[corners.len() as u16, triangles.len() as u16, parts, 0]);
        mesh.extend(floats(&header));
        for c in corners {
            mesh.extend(words(&c.at.map(|x| x as u16)));
            mesh.extend(c.facing.map(|x| x as u8));
            mesh.push(c.part);
            mesh.extend(words(&c.place.map(|x| x as u16)));
            mesh.extend(words(&[c.color]));
        }
        mesh.extend(triangles.iter().flat_map(|triangle| words(triangle)));
        self.put(&mesh)
    }

    fn places(&mut self, places: &[Place]) -> u32 {
        let mut records = Vec::new();
        for place in places {
            records.extend(words(&[place.parent]));
            records.extend(words(&place.angles));
            records.extend(floats(&place.at));
            records.extend(floats(&place.scale));
        }
        self.put(&records)
    }

    /// Draw one mesh, with a scale of 1.
    fn mesh(&mut self, place: Place, corners: &[Corner], triangles: &[[u16; 4]]) -> &mut List {
        let mesh = self.mesh_with([1.0, 0.0], 1, corners, triangles);
        let places = self.places(&[place]);
        self.command(6, 1, mesh, places)
    }

    /// Draw a rectangle, whose texture is upright on it.
    fn square(&mut self, place: Place, [left, top, right, bottom]: [i16; 4], material: u16) -> &mut List {
        self.mesh(place, &square([left, top, right, bottom]), &[[0, 1, 2, material], [0, 2, 3, material]])
    }

    fn start(&mut self) -> Result<(), Stop> {
        let list = [&self.commands[..], &[0, 0]].concat();
        poke(&mut self.m, LIST, &list);
        self.commands.clear();
        try_set_long(&mut self.m, SCENE, LIST).map_err(|report| report.reason)
    }

    /// Draw it. That checks as well that painters on other threads would draw the same.
    fn try_draw(&mut self) -> Result<(), SceneError> {
        let before = self.m.clone();
        match self.start() {
            Ok(()) => {
                self.check_painters(&before);
                common::draw(&mut self.m).unwrap();
                Ok(())
            }
            Err(Stop::Scene { problem, .. }) => Err(problem),
            Err(other) => panic!("{other}"),
        }
    }

    fn check_painters(&self, before: &Machine) {
        for (sharp, painters) in [(false, 1), (false, 3), (true, 2), (true, 5)] {
            let mut one = before.clone();
            one.set_sharp(sharp);
            // A layer that is turned shows the picture.
            for (offset, value) in
                [(4, PICTURE), (12, 32 | 32 << 16), (24, 160 | 120 << 16), (28, 0x1234 | 700 << 16), (32, 700)]
            {
                set_long(&mut one, 0xFF_0100 + offset, value);
            }
            set(&mut one, 0xFF_0100, 11);
            let mut other = one.clone();
            // The list is where `start` has put it.
            for at in LIST..LIST + 0x200 {
                let byte = self.m.peek(at).unwrap();
                one.poke(at, byte);
                other.poke(at, byte);
            }
            share_and_idle(&mut one, 0, SCENE, LIST, 4).unwrap();
            share_and_idle(&mut other, painters, SCENE, LIST, 4).unwrap();
            assert_eq!(one.cycles(), other.cycles());
            assert!(one.video_mut() == other.video_mut(), "{painters} painters, sharp: {sharp}");
            assert!(one.picture() == other.picture());
            assert!(one.sharp_picture() == other.sharp_picture(), "{painters} painters");
        }
    }

    fn draw(&mut self) -> Picture {
        self.try_draw().unwrap();
        self.read(PICTURE, SIDE.into(), SIDE.into())
    }

    fn read(&self, address: u32, width: usize, height: usize) -> Picture {
        let word = |at| u16::from_le_bytes([self.m.peek(at).unwrap(), self.m.peek(at + 1).unwrap()]);
        Picture { width, colors: (0..width * height).map(|at| word(address + at as u32 * 2)).collect() }
    }
}

fn square([left, top, right, bottom]: [i16; 4]) -> [Corner; 4] {
    let at = |x, y, u, v| Corner { place: [u, v], ..corner(x, y, 0) };
    [at(left, top, 0, 0), at(right, top, 4096, 0), at(right, bottom, 4096, 4096), at(left, bottom, 0, 4096)]
}

struct Picture {
    width: usize,
    colors: Vec<u16>,
}

impl Picture {
    fn at(&self, x: usize, y: usize) -> u16 {
        self.colors[y * self.width + x]
    }

    /// The first and last column and line that have a color.
    fn bounds(&self, color: u16) -> Option<[usize; 4]> {
        let found: Vec<_> = self.colors.iter().enumerate().filter(|(_, c)| **c == color).collect();
        let columns = || found.iter().map(|(at, _)| at % self.width);
        let lines = || found.iter().map(|(at, _)| at / self.width);
        Some([columns().min()?, lines().min()?, columns().max()?, lines().max()?])
    }

    fn count(&self, color: u16) -> usize {
        self.colors.iter().filter(|c| **c == color).count()
    }
}

const RED: u16 = 0x801F;
const GREEN: u16 = 0x83E0;
const BLUE: u16 = 0xFC00;

#[test]
fn a_square_covers_its_pixels() {
    let mut list = List::new();
    list.picture().camera(CAMERA).materials(&[plain(RED)]).square(place(0.0, 0.0, 16.0), [-8, 6, 4, -2], 0);
    let picture = list.draw();
    // x goes right and y up from the middle, which is between pixels 15 and 16.
    assert_eq!(picture.bounds(RED), Some([8, 10, 19, 17]));
    assert_eq!(picture.count(RED), 12 * 8);
    assert_eq!(picture.count(BACK), 32 * 32 - 12 * 8);
}

#[test]
fn things_get_smaller_with_distance() {
    for (distance, side) in [(8.0, 16), (16.0, 8), (32.0, 4), (64.0, 2)] {
        let mut list = List::new();
        list.picture().camera(CAMERA).materials(&[plain(RED)]).square(place(0.0, 0.0, distance), [-4, 4, 4, -4], 0);
        assert_eq!(list.draw().count(RED), side * side, "at {distance}");
    }
}

#[test]
fn triangles_that_share_a_side_leave_no_gaps_and_do_not_overlap() {
    // Everything is drawn by adding 1 to each channel, so each pixel says how often it was drawn.
    let mut data = Data(5);
    for _ in 0..50 {
        let mut list = List::new();
        let one = Material { mode: ADD | BOTH_SIDES, alpha: 256, ..plain(rgb(1, 1, 1)) };
        // A grid whose inner corners are moved, and that is larger than the picture.
        let mut corners = Vec::new();
        for line in 0..7 {
            for column in 0..7 {
                let mut wobble = |at: i16| {
                    let inside = (1..6).contains(&line) && (1..6).contains(&column);
                    (at - 3) * 200 + if inside { data.below(90) as i16 - 45 } else { 0 }
                };
                corners.push(corner(wobble(column), wobble(line), 0));
            }
        }
        let mut triangles = Vec::new();
        for line in 0..6 {
            for column in 0..6 {
                let at = line * 7 + column;
                triangles.extend([[at, at + 1, at + 8, 0], [at, at + 8, at + 7, 0]]);
            }
        }
        // 32 units are a pixel.
        let angles = [data.word() / 8, data.word() / 8, data.word()].map(|angle| angle & 0x1FFF);
        let place = Place { angles: [angles[0] / 2, 0, angles[2]], ..place(0.0, 0.0, 512.0) };
        list.picture_at(PICTURE, [SIDE; 3], 0, BACK).camera(CAMERA).materials(&[one]);
        list.mesh(place, &corners, &triangles);
        let picture = list.draw();
        assert!(picture.colors.iter().all(|color| color & 31 <= 1), "{angles:?}");
        // The grid's sides are not here.
        assert!((6..26).all(|x| (6..26).all(|y| picture.at(x, y) & 31 == 1)), "{angles:?}");
    }
}

#[test]
fn only_the_front_is_drawn_unless_a_material_has_both_sides() {
    let back = [[0, 2, 1, 0], [0, 3, 2, 0]];
    for (mode, count) in [(0, 0), (BOTH_SIDES, 64)] {
        let mut list = List::new();
        list.picture().camera(CAMERA).materials(&[Material { mode, ..plain(RED) }]);
        list.mesh(place(0.0, 0.0, 16.0), &square([-4, 4, 4, -4]), &back);
        assert_eq!(list.draw().count(RED), count);
    }
}

#[test]
fn a_mirror_scale_keeps_the_front() {
    for scale in [[-1.0, 1.0, 1.0], [1.0, -1.0, 1.0], [-1.0, -1.0, 1.0], [2.0, 0.5, -1.0]] {
        let mut list = List::new();
        list.picture().camera(CAMERA).materials(&[plain(RED)]);
        let sun = [(1, WHITE, [0.0, 0.0, -1.0], 0.0)];
        let place = Place { scale, ..place(0.0, 0.0, 16.0) };
        list.lights(&sun).square(place, [-4, 4, 4, -4], 0);
        // Scaling z by -1 turns the square around, so that its back shows.
        assert_eq!(list.draw().count(RED), if scale[2] < 0.0 { 0 } else { 64 }, "{scale:?}");
    }
}

#[test]
fn nearer_things_hide_farther_ones_in_any_order() {
    for order in [[0, 1], [1, 0]] {
        let mut list = List::new();
        list.picture().camera(CAMERA).materials(&[plain(RED), plain(GREEN)]);
        for material in order {
            let distance = if material == 0 { 16.0 } else { 16.5 };
            list.square(place(0.0, 0.0, distance), [-4, 4, 4, -4], material);
        }
        let picture = list.draw();
        assert_eq!((picture.count(RED), picture.count(GREEN)), (64, 0));
    }
    // What is at the same distance is drawn over what was there.
    let mut list = List::new();
    list.picture().camera(CAMERA).materials(&[plain(RED), plain(GREEN)]);
    list.square(place(0.0, 0.0, 16.0), [-4, 4, 4, -4], 0).square(place(0.0, 0.0, 16.0), [-4, 4, 0, -4], 1);
    let picture = list.draw();
    assert_eq!((picture.count(RED), picture.count(GREEN)), (32, 32));
}

#[test]
fn shapes_can_go_through_each_other() {
    // Both are turned around y, one an eighth each way, so they cross at the middle.
    let mut list = List::new();
    list.picture().camera(CAMERA).materials(&[plain(RED), plain(GREEN)]);
    for (heading, material) in [(0x2000, 0), (0xE000, 1)] {
        let place = Place { angles: [0, heading, 0], ..place(0.0, 0.0, 16.0) };
        list.square(place, [-8, 8, 8, -8], material);
    }
    let picture = list.draw();
    // Turning to the right moves what is on the right toward the camera.
    assert_eq!((picture.at(12, 16), picture.at(19, 16)), (GREEN, RED));
    assert_eq!((picture.at(15, 16), picture.at(16, 16)), (GREEN, RED));
}

/// Where a point ends up, worked out one turn at a time.
fn turn([x, y, z]: [f64; 3], [pitch, heading, roll]: [u16; 3]) -> [f64; 3] {
    let angle = |angle: u16| (f64::from(angle) / 65_536.0 * TAU).sin_cos();
    let (s, c) = angle(roll);
    let (x, y) = (x * c + y * s, y * c - x * s);
    let (s, c) = angle(pitch);
    let (y, z) = (y * c + z * s, z * c - y * s);
    let (s, c) = angle(heading);
    [x * c + z * s, y, z * c - x * s]
}

#[test]
fn angles_turn_as_the_spec_says() {
    // A quarter turn each: heading turns ahead to the right, pitch turns ahead up, and roll turns
    // right down.
    let quarter = 0x4000;
    let near = |a: [f64; 3], b: [f64; 3]| a.iter().zip(b).all(|(a, b)| (a - b).abs() < 1e-9);
    assert!(near(turn([0.0, 0.0, 1.0], [0, quarter, 0]), [1.0, 0.0, 0.0]));
    assert!(near(turn([0.0, 0.0, 1.0], [quarter, 0, 0]), [0.0, 1.0, 0.0]));
    assert!(near(turn([1.0, 0.0, 0.0], [0, 0, quarter]), [0.0, -1.0, 0.0]));

    // A small shape is where its point should be after turning.
    let mut data = Data(9);
    for _ in 0..60 {
        let angles = [data.word(), data.word(), data.word()];
        let point = [data.below(200) as i16 - 100, data.below(200) as i16 - 100, data.below(200) as i16 - 100];
        let [x, y, z] = turn(point.map(f64::from), angles);
        let z = z + 400.0;
        let (x, y) = (16.0 + x * 20.0 / z, 16.0 - y * 20.0 / z);
        let mut list = List::new();
        let material = Material { mode: BOTH_SIDES, ..plain(RED) };
        list.picture().camera(Camera { zoom: 20.0, ..CAMERA }).materials(&[material]);
        // Three squares through the point, one across each axis, so that some always show.
        let [a, b, c] = point;
        let corners = [
            corner(a, b, c),
            corner(a + 60, b, c),
            corner(a, b + 60, c),
            corner(a, b, c + 60),
            corner(a - 60, b, c),
            corner(a, b - 60, c),
            corner(a, b, c - 60),
        ];
        let triangles: Vec<_> = [[1, 2, 4, 5], [2, 3, 5, 6], [1, 3, 4, 6]]
            .iter()
            .flat_map(|around| (0..4).map(|i| [0, around[i], around[(i + 1) % 4], 0]))
            .collect();
        list.mesh(Place { angles, ..place(0.0, 0.0, 400.0) }, &corners, &triangles);
        let picture = list.draw();
        assert_eq!(picture.at(x as usize, y as usize), RED, "{angles:?} {point:?} at {x} {y}");
    }
}

#[test]
fn a_camera_sees_as_if_the_world_turned_the_other_way() {
    // Whatever is straight ahead of a turned camera is in the middle.
    let mut data = Data(3);
    for _ in 0..40 {
        let angles = [data.word(), data.word(), data.word()];
        let at = [3.0, -2.0, 5.0];
        let ahead = turn([0.0, 0.0, 100.0], angles);
        let up = turn([0.0, 40.0, 100.0], angles);
        let mut list = List::new();
        list.picture().camera(Camera { at, angles, ..CAMERA }).materials(&[plain(RED), plain(GREEN)]);
        for (material, spot) in [(0, ahead), (1, up)] {
            let [x, y, z] = [0, 1, 2].map(|i| at[i] + spot[i] as f32);
            // The same angles turn it toward the camera.
            list.square(Place { angles, ..place(x, y, z) }, [-6, 6, 6, -6], material);
        }
        let picture = list.draw();
        // 6 at a distance of 100 is 0.96 pixels, so one pixel each way has its middle inside.
        assert_eq!(picture.bounds(RED), Some([15, 15, 16, 16]), "{angles:?}");
        // 40 up at 100 is 6.4 pixels, and it goes from 7.36 to 5.44 above the middle.
        assert_eq!(picture.bounds(GREEN), Some([15, 9, 16, 10]), "{angles:?}");
    }
}

#[test]
fn parts_hang_on_their_parents() {
    let mut list = List::new();
    list.picture().camera(CAMERA).materials(&[plain(RED)]);
    // An arm: the second part starts 8 to the right of the first, and the third 4 above the second.
    let part = |part| square([-1, 1, 1, -1]).map(|corner| Corner { part, ..corner });
    let corners = [part(0), part(1), part(2)].concat();
    let triangles: Vec<_> =
        (0..3).flat_map(|i| [[i * 4, i * 4 + 1, i * 4 + 2, 0], [i * 4, i * 4 + 2, i * 4 + 3, 0]]).collect();
    let mesh = list.mesh_with([1.0, 0.0], 3, &corners, &triangles);
    // The first is rolled by a quarter turn, so what is to its right is below it.
    let places = list.places(&[
        Place { angles: [0, 0, 0x4000], ..place(0.0, 0.0, 16.0) },
        place(8.0, 0.0, 0.0),
        Place { parent: 1, ..place(0.0, 4.0, 0.0) },
    ]);
    let picture = list.command(6, 1, mesh, places).draw();
    assert_eq!(picture.count(RED), 12);
    for (x, y) in [(16, 16), (16, 24), (20, 24)] {
        // Each covers a pixel on both sides of its middle.
        assert_eq!([(x - 1, y - 1), (x, y)].map(|(x, y)| picture.at(x, y)), [RED; 2], "{x} {y}");
    }
}

#[test]
fn copies_have_places_in_a_row() {
    let mut list = List::new();
    list.picture().camera(CAMERA).materials(&[plain(RED)]);
    let mesh = list.mesh_with([0.5, 0.0], 1, &square([-2, 2, 2, -2]), &[[0, 1, 2, 0], [0, 2, 3, 0]]);
    let places = list.places(&[place(-8.0, 0.0, 16.0), place(0.0, 0.0, 16.0), place(8.0, 0.0, 16.0)]);
    let picture = list.command(6, 3, mesh, places).draw();
    assert_eq!(picture.count(RED), 3 * 4);
    assert_eq!(picture.bounds(RED), Some([7, 15, 24, 16]));
}

#[test]
fn light_is_a_base_with_suns_and_lamps() {
    let base = (0, rgb(8, 0, 0), [0.0; 3], 0.0);
    // Each case is lights and the color of a white square that faces the camera.
    let cases = [
        (vec![base], rgb(8, 0, 0)),
        // A sun straight on, one from the side at 60°, and one from behind.
        (vec![(1, rgb(20, 10, 31), [0.0, 0.0, -5.0], 0.0)], rgb(20, 10, 31)),
        (vec![(1, rgb(20, 10, 31), [3.0f32.sqrt(), 0.0, -1.0], 0.0)], rgb(10, 5, 16)),
        (vec![base, (1, WHITE, [0.0, 0.0, 1.0], 0.0)], rgb(8, 0, 0)),
        // Together they are never more than full.
        (vec![base, (1, WHITE, [0.0, 0.0, -1.0], 0.0)], WHITE),
        (vec![base, (1, rgb(4, 4, 0), [0.0, 0.0, -1.0], 0.0)], rgb(12, 4, 0)),
    ];
    for (lights, color) in cases {
        let mut list = List::new();
        list.picture().camera(CAMERA).materials(&[plain(WHITE)]).lights(&lights);
        let picture = list.square(place(0.0, 0.0, 16.0), [-4, 4, 4, -4], 0).draw();
        assert_eq!(picture.count(color), 64, "{lights:?} gives {:04X}", picture.at(16, 16));
    }
}

#[test]
fn a_lamp_gets_weaker_with_distance() {
    // The lamp is 8 in front of a large square, and reaches 16. Straight below it half is left.
    let mut list = List::new();
    let lamp = (2, WHITE, [0.0, 0.0, 8.0], 16.0);
    let grid: Vec<Corner> = (0..33 * 33).map(|at| corner(at % 33 - 16, 16 - at / 33, 0)).collect();
    let triangles: Vec<_> = (0..32 * 33)
        .filter(|at| at % 33 != 32)
        .flat_map(|at| [[at, at + 1, at + 34, 0], [at, at + 34, at + 33, 0]])
        .collect();
    list.picture().camera(CAMERA).materials(&[plain(WHITE)]).lights(&[lamp]);
    let picture = list.mesh(place(0.0, 0.0, 16.0), &grid, &triangles).draw();
    for x in 0..32 {
        let across = x as f64 + 0.5 - 16.0;
        // Half a pixel below the middle.
        let distance = (across * across + 0.25 + 64.0).sqrt();
        let light = 31.0 * (8.0 / distance) * (1.0 - distance / 16.0).max(0.0);
        let red = picture.at(x, 16) & 31;
        assert!((f64::from(red) - light).abs() < 0.8, "{red} at {x}, not {light}");
    }
}

#[test]
fn flat_materials_have_one_light_for_each_triangle() {
    // The corners face away from the sun, but the triangle itself faces it.
    let corners = square([-4, 4, 4, -4]).map(|corner| Corner { facing: [0, 0, 127], ..corner });
    for (mode, color) in [(0, rgb(0, 0, 0)), (FLAT, rgb(16, 16, 16))] {
        let mut list = List::new();
        let material = Material { mode, ..plain(WHITE) };
        list.picture_at(PICTURE, [SIDE; 3], 0, RED).camera(CAMERA).materials(&[material]);
        list.lights(&[(1, rgb(16, 16, 16), [0.0, 0.0, -1.0], 0.0)]);
        let picture = list.mesh(place(0.0, 0.0, 16.0), &corners, &[[0, 1, 2, 0], [0, 2, 3, 0]]).draw();
        assert_eq!(picture.count(color), 64);
    }
}

#[test]
fn colors_multiply_and_glow_needs_no_light() {
    // Without light only the glow is left: half of it is half of the color.
    for (glow, color) in [(0, rgb(0, 0, 0)), (128, rgb(10, 5, 16)), (256, rgb(20, 10, 31))] {
        let mut list = List::new();
        list.picture_at(PICTURE, [SIDE; 3], 0, RED).camera(CAMERA);
        list.materials(&[Material { glow, ..plain(rgb(20, 10, 31)) }]).lights(&[(0, BACK, [0.0; 3], 0.0)]);
        assert_eq!(list.square(place(0.0, 0.0, 16.0), [-4, 4, 4, -4], 0).draw().count(color), 64, "{glow}");
    }
    // The color of the corner, the material and the light.
    let mut list = List::new();
    let corners = square([-4, 4, 4, -4]).map(|corner| Corner { color: rgb(31, 31, 0), ..corner });
    list.picture().camera(CAMERA).materials(&[plain(rgb(20, 0, 31))]);
    list.mesh(place(0.0, 0.0, 16.0), &corners, &[[0, 1, 2, 0], [0, 2, 3, 0]]);
    assert_eq!(list.draw().count(rgb(20, 0, 0)), 64);
}

/// An 8 × 8 texture with a different color in each pixel, and one clear pixel at (3, 0).
fn texture(m: &mut Machine) -> [u16; 64] {
    let pixels = core::array::from_fn(|at| if at == 3 { 0 } else { rgb(at as u16 % 8 * 4, at as u16 / 8 * 4, 9) });
    colors(m, VIDEO, &pixels);
    pixels
}

fn textured(mode: u16) -> Material {
    Material { mode, texture: VIDEO, size: [8, 8], ..plain(WHITE) }
}

#[test]
fn a_texture_at_its_own_size_is_exact() {
    let mut list = List::new();
    let pixels = texture(&mut list.m);
    list.picture_at(PICTURE, [SIDE; 3], 1, RED).camera(CAMERA).materials(&[textured(DIRECT)]);
    let picture = list.square(place(0.0, 0.0, 16.0), [-4, 4, 4, -4], 0).draw();
    // Dithering changes nothing about colors that a picture can hold.
    for (at, color) in pixels.into_iter().enumerate() {
        assert_eq!(picture.at(12 + at % 8, 12 + at / 8), if at == 3 { RED } else { color }, "pixel {at}");
    }
}

#[test]
fn textures_repeat_or_keep_their_last_pixels() {
    // Three copies side by side: the middle one is the texture itself.
    let corners = [(-12, 4, -4096, 0), (12, 4, 8192, 0), (12, -4, 8192, 4096), (-12, -4, -4096, 4096)]
        .map(|(x, y, u, v)| Corner { place: [u, v], ..corner(x, y, 0) });
    for mode in [DIRECT, DIRECT | CLAMP] {
        let mut list = List::new();
        let pixels = texture(&mut list.m);
        list.picture().camera(CAMERA).materials(&[textured(mode)]);
        let picture = list.mesh(place(0.0, 0.0, 16.0), &corners, &[[0, 1, 2, 0], [0, 2, 3, 0]]).draw();
        for x in 0..24usize {
            let column = if mode & CLAMP != 0 { x.clamp(8, 15) - 8 } else { x % 8 };
            assert_eq!(picture.at(4 + x, 13), pixels[8 + column], "{mode:X} at {x}");
        }
    }
}

#[test]
fn indexed_textures_use_a_palette_and_an_offset() {
    let mut list = List::new();
    poke(&mut list.m, VIDEO, &(0..64).map(|at| at % 3).collect::<Vec<u8>>());
    // Palette 2, from color 16 on.
    colors(&mut list.m, PALETTES + 2 * 512 + 17 * 2, &[RED, BLUE]);
    let material = Material { palette: 0x210, ..textured(INDEXED) };
    list.picture().camera(CAMERA).materials(&[material]);
    let picture = list.square(place(0.0, 0.0, 16.0), [-4, 4, 4, -4], 0).draw();
    assert_eq!([12, 13, 14, 15].map(|x| picture.at(x, 12)), [BACK, RED, BLUE, BACK]);
}

#[test]
fn smoothing_mixes_four_pixels() {
    let mut list = List::new();
    let mut pixels = [rgb(0, 0, 0); 64];
    (pixels[1], pixels[2]) = (rgb(16, 0, 31), 0);
    colors(&mut list.m, VIDEO, &pixels);
    list.picture_at(PICTURE, [SIDE; 3], 0, GREEN).camera(CAMERA).materials(&[textured(DIRECT | SMOOTH | CLAMP)]);
    // 4 pixels for each pixel of the texture.
    let picture = list.square(place(0.0, 0.0, 16.0), [-16, 16, 16, -16], 0).draw();
    // Their middles are 1/8, 3/8, 5/8 and 7/8 of the way across. The pixel itself is at 1/2.
    // The top line has nothing above it, so only left and right matter.
    assert_eq!(picture.at(1, 0), rgb(0, 0, 0));
    assert_eq!(picture.at(2, 0), rgb(2, 0, 4)); // 1/8 of the way to the next
    assert_eq!(picture.at(3, 0), rgb(6, 0, 12)); // 3/8
    assert_eq!(picture.at(4, 0), rgb(10, 0, 19)); // 5/8
    assert_eq!(picture.at(5, 0), rgb(14, 0, 27)); // 7/8
    // The next one is clear, so it does not count, and has a sharp edge.
    assert_eq!([6, 7].map(|x| picture.at(x, 0)), [rgb(16, 0, 31); 2]);
    assert_eq!([8, 9, 10, 11].map(|x| picture.at(x, 0)), [GREEN; 4]);
}

#[test]
fn smaller_copies_are_for_distance() {
    let mut list = List::new();
    // A 32 × 32 texture with all its copies: each has a color of its own.
    let sizes = [32usize, 16, 8, 4, 2, 1];
    let shades = [RED, GREEN, BLUE, rgb(31, 31, 0), rgb(0, 31, 31), rgb(31, 0, 31)];
    let pixels: Vec<u16> = sizes.iter().zip(shades).flat_map(|(side, color)| vec![color; side * side]).collect();
    colors(&mut list.m, VIDEO, &pixels);
    let material = Material { size: [32, 32], levels: 5, ..textured(DIRECT) };
    // 1 pixel of the texture for each pixel, then 2, 4 and so on.
    for (distance, color) in [(8.0, RED), (16.0, RED), (22.0, RED), (32.0, GREEN), (64.0, BLUE), (128.0, shades[3])] {
        list.picture().camera(CAMERA).materials(&[material]);
        let picture = list.square(place(0.0, 0.0, distance), [-16, 16, 16, -16], 0).draw();
        assert_eq!(picture.at(16, 16), color, "at {distance}");
    }
}

#[test]
fn textures_do_not_bend() {
    // A floor that goes from near to far. Compared with the exact place of each pixel.
    let mut list = List::new();
    let pixels: Vec<u16> = (0..256 * 256u32).map(|at| rgb((at % 256 / 8) as u16, (at / 256 / 8) as u16, 0)).collect();
    colors(&mut list.m, VIDEO, &pixels);
    let material = Material { size: [256, 256], ..textured(DIRECT) };
    let corners = [(-32, 256, 0, 0), (32, 256, 4096, 0), (32, 0, 4096, 4096), (-32, 0, 0, 4096)]
        .map(|(x, z, u, v)| Corner { place: [u, v], ..corner(x, 0, z) });
    let at = place(0.0, -8.0, 4.0);
    let size = [256u16, 128, 256];
    list.picture_at(PICTURE, size, 0, BLUE).camera(Camera { zoom: 100.0, center: [128, 20], ..CAMERA });
    list.materials(&[material]).mesh(at, &corners, &[[0, 1, 2, 0], [0, 2, 3, 0]]);
    list.try_draw().unwrap();
    let picture = list.read(PICTURE, 256, 128);
    let mut wrong = 0;
    for y in 30..128 {
        for x in 0..256 {
            // The ray through the middle of the pixel meets the floor at y = -8.
            let z = 800.0 / (y as f64 + 0.5 - 20.0);
            let across = (x as f64 + 0.5 - 128.0) / 100.0 * z;
            let (u, v) = ((across + 32.0) / 64.0, 1.0 - (z - 4.0) / 256.0);
            let inside = (0.0..1.0).contains(&u) && (0.0..1.0).contains(&v);
            let color = if inside { rgb((u * 32.0) as u16, (v * 32.0) as u16, 0) } else { BLUE };
            wrong += u32::from(picture.at(x, y) != color);
        }
    }
    // Between places that are exact, a line is a little off, which only shows where the color changes.
    assert!(wrong < 98 * 256 / 50, "{wrong} pixels are wrong");
}

/// The two halves of the surroundings, each with a color for left and right, far and near.
const AROUND: [[u16; 4]; 2] = [[0x8001, 0x8002, 0x8003, 0x8004], [0x8005, 0x8006, 0x8007, 0x8008]];

/// What a mirror shows in its middle, 16 from a camera with a heading.
fn mirrored(heading: u16, angles: [u16; 3], mode: u16) -> u16 {
    let mut list = List::new();
    let pixels: Vec<u16> = (0..64).map(|at| AROUND[at / 32][at / 16 % 2 * 2 + at % 8 / 4]).collect();
    colors(&mut list.m, VIDEO, &pixels);
    // The mirror stays in one place, and the camera goes around it.
    let z = if heading == 0 { 0.0 } else { 32.0 };
    let camera = Camera { at: [0.0, 0.0, z], angles: [0, heading, 0], ..CAMERA };
    list.picture().camera(camera).materials(&[textured(DIRECT | SHINY | mode)]);
    list.square(Place { angles, ..place(0.0, 0.0, 16.0) }, [-4, 4, 4, -4], 0).draw().at(16, 16)
}

/// A look ahead turns by twice as much as the mirror is turned.
#[test]
fn reflections_show_the_surroundings() {
    let [[left_far, right_far, left_near, right_near], below] = AROUND;
    for mode in [0, FLAT] {
        // Faces 22.5° up and a little to the left: it shows what is 45° up, behind the camera on the left.
        assert_eq!(mirrored(0, [0xF000, 0x0800, 0], mode), left_near);
        assert_eq!(mirrored(0, [0xF000, 0xF800, 0], mode), right_near);
        // Faces 60° up: 120° up is 60° up on the far side.
        assert_eq!(mirrored(0, [0xD555, 0x0800, 0], mode), left_far);
        assert_eq!(mirrored(0, [0xD555, 0xF800, 0], mode), right_far);
        // The same, down.
        assert_eq!(mirrored(0, [0x1000, 0x0800, 0], mode), below[2]);
        assert_eq!(mirrored(0, [0x1000, 0xF800, 0], mode), below[3]);
        assert_eq!(mirrored(0, [0x2AAB, 0x0800, 0], mode), below[0]);
        assert_eq!(mirrored(0, [0x2AAB, 0xF800, 0], mode), below[1]);
    }
}

#[test]
fn reflections_stay_where_they_are_when_the_camera_moves() {
    // The camera and the mirror go half a turn around, so the mirror shows the other side of the world.
    let [[left_far, right_far, left_near, right_near], _] = AROUND;
    assert_eq!(mirrored(0x8000, [0xF000, 0x8800, 0], 0), right_far);
    assert_eq!(mirrored(0x8000, [0xF000, 0x7800, 0], 0), left_far);
    assert_eq!(mirrored(0x8000, [0xD555, 0x8800, 0], 0), right_near);
    assert_eq!(mirrored(0x8000, [0xD555, 0x7800, 0], 0), left_near);
}

#[test]
fn see_through_materials_blend() {
    let old = rgb(10, 20, 30);
    let cases = [
        (MIX, 128, rgb(15, 15, 15)), // (20 × 128 + 10 × 128) / 256 and so on: 15, 15, 15
        (MIX, 256, rgb(20, 10, 0)),
        (MIX, 0, old),
        (ADD, 256, rgb(30, 30, 30)),
        (ADD, 128, rgb(20, 25, 30)),
        (SUBTRACT, 256, rgb(0, 10, 30)),
    ];
    for (mode, alpha, color) in cases {
        let mut list = List::new();
        list.picture_at(PICTURE, [SIDE; 3], 0, old).camera(CAMERA);
        list.materials(&[Material { mode, alpha, ..plain(rgb(20, 10, 0)) }]);
        let picture = list.square(place(0.0, 0.0, 16.0), [-4, 4, 4, -4], 0).draw();
        assert_eq!(picture.at(16, 16), color, "{mode} with {alpha}");
    }
    // They are hidden by what is nearer, and hide nothing themselves.
    let mut list = List::new();
    let glass = Material { mode: MIX, alpha: 0, ..plain(WHITE) };
    list.picture().camera(CAMERA).materials(&[glass, plain(RED)]);
    list.square(place(0.0, 0.0, 16.0), [-4, 4, 4, -4], 0).square(place(0.0, 0.0, 20.0), [-5, 5, 5, -5], 1);
    assert_eq!(list.draw().count(RED), 64);
}

#[test]
fn fog_hides_what_is_far() {
    for (distance, color) in
        [(10.0, WHITE), (20.0, WHITE), (30.0, rgb(16, 16, 23)), (40.0, rgb(0, 0, 15)), (90.0, rgb(0, 0, 15))]
    {
        let mut list = List::new();
        list.picture().camera(CAMERA).materials(&[plain(WHITE)]).fog(20.0, 40.0, rgb(0, 0, 15));
        let picture = list.square(place(0.0, 0.0, distance), [-16, 16, 16, -16], 0).draw();
        assert_eq!(picture.at(16, 16), color, "at {distance}");
    }
    // What adds light only gets weaker, and fog can end.
    let mut list = List::new();
    let light = Material { mode: ADD, alpha: 256, ..plain(rgb(20, 20, 20)) };
    list.picture().camera(CAMERA).materials(&[light, plain(RED)]).fog(20.0, 40.0, BLUE);
    list.square(place(-16.0, 0.0, 30.0), [-8, 8, 8, -8], 0).command(4, 0, 0, 0);
    let picture = list.square(place(16.0, 0.0, 30.0), [-8, 8, 8, -8], 1).draw();
    assert_eq!((picture.at(8, 16), picture.at(24, 16)), (rgb(10, 10, 10), RED));
}

#[test]
fn dithering_mixes_two_shades() {
    // Light of 1/4 on white is 7.75, so 3 of 4 pixels are 8 and the others 7.
    let quarter = |mode| {
        let mut list = List::new();
        list.picture_at(PICTURE, [SIDE; 3], mode, RED).camera(CAMERA);
        list.materials(&[Material { glow: 64, ..plain(WHITE) }]).lights(&[(0, BACK, [0.0; 3], 0.0)]);
        let picture = list.square(place(0.0, 0.0, 16.0), [-16, 16, 16, -16], 0).draw();
        (picture.count(rgb(7, 7, 7)), picture.count(rgb(8, 8, 8)))
    };
    assert_eq!(quarter(1), (256, 768));
    assert_eq!(quarter(0), (0, 1024));
}

#[test]
fn what_is_partly_outside_is_cut() {
    // A floor from behind the camera to far away fills the lower half.
    let corners = [corner(-1000, 0, 1000), corner(1000, 0, 1000), corner(1000, 0, -1000), corner(-1000, 0, -1000)];
    let mut list = List::new();
    list.picture().camera(CAMERA).materials(&[plain(RED)]);
    let picture = list.mesh(place(0.0, -1.0, 0.0), &corners, &[[0, 1, 2, 0], [0, 2, 3, 0]]).draw();
    assert_eq!((picture.count(RED), picture.bounds(RED)), (512, Some([0, 16, 31, 31])));

    // A square that is far larger than the picture, and much closer.
    let mut list = List::new();
    list.picture().camera(CAMERA).materials(&[plain(RED)]);
    list.square(place(0.0, 0.0, 1.5), [-30_000, 30_000, 30_000, -30_000], 0);
    assert_eq!(list.draw().count(RED), 1024);

    // Nearer than the camera sees.
    let mut list = List::new();
    list.picture().camera(CAMERA).materials(&[plain(RED)]).square(place(0.0, 0.0, 0.9), [-30, 30, 30, -30], 0);
    assert_eq!(list.draw().count(RED), 0);
}

#[test]
fn a_mesh_outside_of_the_picture_takes_little_time() {
    let time = |radius, x| {
        let mut list = List::new();
        list.picture().camera(CAMERA).materials(&[plain(RED)]);
        let mesh = list.mesh_with([1.0, radius], 1, &square([-4, 4, 4, -4]), &[[0, 1, 2, 0], [0, 2, 3, 0]]);
        let places = list.places(&[Place { scale: [2.0, 1.0, 1.0], ..place(x, 0.0, 16.0) }; 128]);
        list.command(6, 128, mesh, places).start().unwrap();
        get(&mut list.m, SCENE_TIME)
    };
    // 4 commands, a picture of 1,024 pixels and 128 places are 64 + 64 + 8,192 cycles, or 6.5 lines.
    assert_eq!(time(5.7, 40.0), 7);
    // 4 corners and 2 triangles for each make that 22,656, or 17.7 lines. No radius means that the unit
    // does not know.
    assert_eq!(time(0.0, 40.0), 18);
    // The radius of the square is the root of 32, and it is stretched by 2. This one touches the side.
    assert!(time(5.7, 23.0) >= 18);
}

#[test]
fn everything_takes_time() {
    // A picture of 1,024 pixels, 4 commands, a place, 4 corners, and two triangles that cover 64 pixels:
    // 64 + 64 + 64 + 96 + 16 + 88 + 64 = 456. For 100 copies all but the first two are 100 times that.
    let mut list = List::new();
    list.picture().camera(CAMERA).materials(&[plain(RED)]);
    let mesh = list.mesh_with([1.0, 0.0], 1, &square([-4, 4, 4, -4]), &[[0, 1, 2, 0], [0, 2, 3, 0]]);
    let places = list.places(&[place(0.0, 0.0, 16.0); 100]);
    list.command(6, 100, mesh, places).start().unwrap();
    // 32,928 cycles are 25.7 lines.
    assert_eq!(get(&mut list.m, SCENE_TIME), 26);
}

#[test]
fn pictures_appear_at_the_next_blank() {
    let mut list = List::new();
    let show = |list: &List| list.read(PICTURE, SIDE.into(), SIDE.into()).at(0, 0);
    list.picture_at(PICTURE, [SIDE; 3], 0, RED).start().unwrap();
    assert_eq!((get(&mut list.m, SCENE_BUSY), get(&mut list.m, SCENE_TIME)), (1, 1));
    assert_eq!(show(&list), 0);
    // The first blank is at line 240.
    let before = |list: &mut List, line| {
        while u32::from(list.m.line()) < line {
            common::run(&mut list.m, &[NOP, 0x00]).unwrap();
        }
    };
    before(&mut list, 239);
    assert_eq!((show(&list), get(&mut list.m, SCENE_BUSY)), (0, 1));
    before(&mut list, 240);
    assert_eq!((show(&list), get(&mut list.m, SCENE_BUSY)), (RED, 0));
}

#[test]
fn a_long_list_skips_a_blank() {
    // Two full pictures that cover 307,200 pixels in all, and a third that is only cleared.
    let mut list = List::new();
    list.camera(CAMERA).materials(&[plain(RED)]);
    for _ in 0..2 {
        list.picture_at(PICTURE, [640, 480, 640], 0, BLUE);
        list.square(place(0.0, 0.0, 1.0), [-300, 300, 300, -300], 0);
    }
    list.start().unwrap();
    let time = get(&mut list.m, SCENE_TIME);
    // 614,400 pixels and a few hundred more cycles are more than a frame of 409,600.
    assert!((480 + 30..480 + 40).contains(&time), "{time}");
    let mut frames = 0;
    while get(&mut list.m, SCENE_BUSY) == 1 {
        assert_eq!(list.read(PICTURE, 1, 1).at(0, 0), 0);
        common::idle(&mut list.m, 1).unwrap();
        frames += 1;
    }
    assert_eq!((frames, list.read(PICTURE, 1, 1).at(0, 0)), (2, RED));
}

#[test]
fn late_painters_change_nothing_that_a_program_sees() {
    // Two lists, one after the other. The painters know the texture from the first, unless it changes.
    let lists = |painters: usize, changes: bool| {
        let mut list = List::new();
        for heading in [100, 200] {
            texture(&mut list.m);
            if changes && heading == 200 {
                poke(&mut list.m, VIDEO + 9, &[0xFF]);
            }
            let turned = Place { angles: [0, heading, 0], ..place(0.0, 0.0, 16.0) };
            list.picture().camera(CAMERA).materials(&[textured(DIRECT | SMOOTH)]).square(turned, [-16, 16, 16, -16], 0);
            let commands = [&list.commands[..], &[0, 0]].concat();
            poke(&mut list.m, LIST, &commands);
            list.commands.clear();
            share_and_idle(&mut list.m, painters, SCENE, LIST, 3).unwrap();
        }
        (list.m.cycles(), list.read(PICTURE, SIDE.into(), SIDE.into()).colors)
    };
    assert_eq!(lists(0, false), lists(2, false));
    assert_eq!(lists(0, true), lists(2, true));
    assert_ne!(lists(0, false), lists(0, true));
}

#[test]
fn an_empty_list_can_end_with_the_instruction_that_starts_it() {
    // Every other list takes longer than one. Find an instruction that goes on into the blank.
    let mut m = List::new().m;
    while m.line() < 239 || m.cycles() % 1280 < 1279 {
        common::run(&mut m, &[NOP, 0x00]).unwrap();
    }
    poke(&mut m, LIST, &[0, 0]);
    let mut shared = m.clone();
    set_long(&mut m, SCENE, LIST);
    assert_eq!((m.line(), get(&mut m, SCENE_BUSY)), (240, 0));
    set_long(&mut m, SCENE, LIST);
    share_and_idle(&mut shared, 2, SCENE, LIST, 1).unwrap();
    assert_eq!(get(&mut shared, SCENE_BUSY), 0);
}

#[test]
fn a_new_list_has_to_wait() {
    let mut list = List::new();
    list.picture().start().unwrap();
    let mut patient = list.m.clone();
    assert_eq!(list.start(), Err(Stop::SceneBusy));
    common::draw(&mut patient).unwrap();
    set_long(&mut patient, SCENE, LIST);
}

#[test]
fn a_picture_can_be_a_texture_in_the_same_list() {
    let mut list = List::new();
    let screen = Material { size: [32, 32], texture: VIDEO, ..textured(DIRECT) };
    list.camera(CAMERA).materials(&[plain(RED), screen]);
    // Red on the left half of a blue picture, and then that picture at half its size.
    list.picture_at(VIDEO, [SIDE; 3], 0, BLUE).square(place(0.0, 0.0, 16.0), [-16, 16, 0, -16], 0);
    let picture = list.picture().square(place(0.0, 0.0, 16.0), [-8, 8, 8, -8], 1).draw();
    assert_eq!((picture.count(RED), picture.count(BLUE)), (128, 128));
    assert_eq!((picture.at(8, 8), picture.at(16, 8)), (RED, BLUE));
}

#[test]
fn a_picture_can_keep_what_is_there_and_leave_room_between_rows() {
    let mut list = List::new();
    colors(&mut list.m, PICTURE, &[GREEN; 40 * 3]);
    list.camera(CAMERA).materials(&[plain(RED)]);
    // 8 × 2 pixels in rows of 40, whose middle is at the camera's.
    list.picture_at(PICTURE + 4, [8, 2, 40], 2, BLUE).camera(Camera { center: [4, 1], ..CAMERA });
    list.square(place(0.0, 0.0, 16.0), [-1, 1, 1, 0], 0).try_draw().unwrap();
    let picture = list.read(PICTURE, 40, 3);
    assert_eq!((picture.count(RED), picture.count(GREEN), picture.count(BLUE)), (2, 118, 0));
    assert_eq!((picture.at(5, 0), picture.at(6, 0)), (RED, RED));
    // Without the bit it is cleared first, but not between the rows.
    list.picture_at(PICTURE + 4, [8, 2, 40], 0, BLUE).try_draw().unwrap();
    let picture = list.read(PICTURE, 40, 3);
    assert_eq!((picture.count(BLUE), picture.count(GREEN)), (16, 104));
    assert_eq!((picture.at(1, 1), picture.at(2, 1), picture.at(9, 1), picture.at(10, 1)), (GREEN, BLUE, BLUE, GREEN));
}

/// A list that is fine, for changing one thing.
fn good() -> List {
    let mut list = List::new();
    list.picture().camera(CAMERA).materials(&[plain(RED)]);
    list
}

#[test]
fn lists_with_mistakes_stop_and_change_nothing() {
    let field = |what, field, value| SceneError::Field { what, field, value };
    let number = |what, field, bits: f32| SceneError::Number { what, field, bits: bits.to_bits() };
    type Change = Box<dyn Fn(&mut List)>;
    let material = |change: fn(&mut Material)| -> Change {
        Box::new(move |list| {
            let mut material = textured(DIRECT);
            change(&mut material);
            list.materials(&[material]);
        })
    };
    let camera = |change: fn(&mut Camera)| -> Change {
        Box::new(move |list| {
            let mut camera = CAMERA;
            change(&mut camera);
            list.camera(camera);
        })
    };
    let at = place(0.0, 0.0, 16.0);
    let cases: Vec<(Change, SceneError)> = vec![
        (Box::new(|l| _ = l.command(7, 1, 0, 0)), SceneError::Command(7)),
        (Box::new(|l| _ = l.command(2, 2, RAM, 0)), field("command", "COUNT", 2)),
        (Box::new(|l| _ = l.command(3, 6, RAM, 0)), field("command", "COUNT", 6)),
        (Box::new(|l| _ = l.command(5, 1, RAM, 2)), field("command", "PLACES", 2)),
        (
            Box::new(|l| _ = l.command(2, 1, RAM + 1, 0)),
            SceneError::Range { what: "camera", address: RAM + 1, size: 32 },
        ),
        (Box::new(|l| _ = l.command(2, 1, VIDEO, 0)), SceneError::Range { what: "camera", address: VIDEO, size: 32 }),
        (
            Box::new(|l| _ = l.command(5, 2, 0x87_FFF0, 0)),
            SceneError::Range { what: "materials", address: 0x87_FFF0, size: 40 },
        ),
        (Box::new(|l| _ = l.picture_at(PICTURE, [0, 8, 8], 0, 0)), field("picture", "WIDTH", 0)),
        (Box::new(|l| _ = l.picture_at(PICTURE, [8, 1025, 8], 0, 0)), field("picture", "HEIGHT", 1025)),
        (Box::new(|l| _ = l.picture_at(PICTURE, [8, 8, 7], 0, 0)), field("picture", "STRIDE", 7)),
        (Box::new(|l| _ = l.picture_at(PICTURE, [8, 8, 8], 4, 0)), field("picture", "MODE", 4)),
        (
            Box::new(|l| _ = l.picture_at(PICTURE + 1, [8, 8, 8], 0, 0)),
            SceneError::Pixels { what: "picture", address: PICTURE + 1, size: 128 },
        ),
        (
            Box::new(|l| _ = l.picture_at(0xAF_FFF0, [8, 2, 9], 0, 0)),
            SceneError::Pixels { what: "picture", address: 0xAF_FFF0, size: 34 },
        ),
        (camera(|c| c.zoom = 0.5), number("camera", "ZOOM", 0.5)),
        (camera(|c| c.near = 0.0), number("camera", "NEAR", 0.0)),
        (camera(|c| c.at[1] = f32::INFINITY), number("camera", "Y", f32::INFINITY)),
        (camera(|c| c.center[0] = -1025), field("camera", "CENTER_X", 0xFBFF)),
        (camera(|c| c.center[1] = 2049), field("camera", "CENTER_Y", 2049)),
        (Box::new(|l| _ = l.lights(&[(3, 0, [0.0; 3], 0.0)])), field("light", "KIND", 3)),
        (Box::new(|l| _ = l.lights(&[(1, 0, [0.0; 3], 0.0)])), SceneError::Dark),
        (Box::new(|l| _ = l.lights(&[(2, 0, [0.0; 3], 0.0)])), number("light", "REACH", 0.0)),
        (Box::new(|l| _ = l.fog(5.0, 5.0, 0)), number("fog", "FULL", 5.0)),
        (material(|m| m.mode = 1), field("material", "MODE", 1)),
        (material(|m| m.mode = SMOOTH), field("material", "MODE", SMOOTH.into())),
        (material(|m| m.mode |= 0x2000), field("material", "MODE", 0x2003)),
        (material(|m| m.palette = 0x1000), field("material", "PALETTE", 0x1000)),
        (material(|m| m.size[0] = 4), field("material", "WIDTH", 4)),
        (material(|m| m.size[1] = 24), field("material", "HEIGHT", 24)),
        (material(|m| m.levels = 4), field("material", "LEVELS", 4)),
        (material(|m| m.alpha = 257), field("material", "ALPHA", 257)),
        (material(|m| m.glow = 257), field("material", "GLOW", 257)),
        (
            material(|m| m.texture = 0xB0_0000 - 126),
            SceneError::Pixels { what: "texture", address: 0xB0_0000 - 126, size: 128 },
        ),
        (
            Box::new(move |l| _ = l.mesh(at, &square([0, 1, 1, 0]), &[[0, 1, 4, 0]])),
            SceneError::Past { what: "corner", value: 4, count: 4 },
        ),
        (
            Box::new(move |l| _ = l.mesh(at, &square([0, 1, 1, 0]), &[[0, 1, 2, 1]])),
            SceneError::Past { what: "material", value: 1, count: 1 },
        ),
        (
            Box::new(move |l| _ = l.mesh(at, &[Corner { part: 1, ..corner(0, 0, 0) }], &[])),
            SceneError::Past { what: "part", value: 1, count: 1 },
        ),
        (Box::new(move |l| _ = l.mesh(Place { parent: 1, ..at }, &[], &[])), SceneError::Parent { part: 0, parent: 1 }),
        (
            Box::new(move |l| {
                let mesh = l.mesh_with([1.0, 0.0], 2, &[], &[]);
                let places = l.places(&[at, Place { parent: 1, ..at }]);
                l.command(6, 1, mesh, places);
            }),
            SceneError::Parent { part: 1, parent: 1 },
        ),
        (
            Box::new(|l| {
                let mesh = l.mesh_with([1.0, 0.0], 17, &[], &[]);
                l.command(6, 1, mesh, 0);
            }),
            field("mesh", "PARTS", 17),
        ),
        (
            Box::new(|l| {
                let mesh = l.mesh_with([1.0, -1.0], 1, &[], &[]);
                l.command(6, 1, mesh, 0);
            }),
            number("mesh", "RADIUS", -1.0),
        ),
        (
            Box::new(|l| _ = l.mesh(Place { scale: [1e38; 3], ..place(1e38, 0.0, 0.0) }, &[corner(100, 0, 0)], &[])),
            SceneError::TooLarge,
        ),
        (
            Box::new(|l| {
                // Four times over a picture of 1,048,576 pixels, which would be more than 10 frames.
                l.picture_at(VIDEO, [1024; 3], 0, 0);
                let mesh =
                    l.mesh_with([1.0, 0.0], 1, &square([-1024, 1024, 1024, -1024]), &[[0, 1, 2, 0], [0, 2, 3, 0]]);
                let places = l.places(&[place(0.0, 0.0, 16.0); 4]);
                l.command(6, 4, mesh, places);
            }),
            SceneError::TooLong,
        ),
    ];
    for (change, problem) in cases {
        let mut list = good();
        // Something that has been drawn already must not show.
        list.square(at, [-4, 4, 4, -4], 0);
        list.picture_at(PICTURE + 0x1000, [8; 3], 0, WHITE);
        let before = list.commands.len() / 12;
        change(&mut list);
        let mut commands = list.commands.clone();
        commands.extend([0, 0]);
        poke(&mut list.m, LIST, &commands);
        let video = |list: &List| list.read(PICTURE, 128, 64).colors;
        let earlier = video(&list);
        let report = try_set_long(&mut list.m, SCENE, LIST).unwrap_err();
        let command = before as u16 + u16::from(problem == SceneError::TooLong);
        assert_eq!(report.reason, Stop::Scene { command, problem }, "{report}");
        assert!(earlier == video(&list), "{report}");
    }
}

#[test]
fn meshes_need_a_picture_and_a_camera() {
    for (first, missing) in [(1, "picture"), (2, "camera")] {
        let mut list = List::new();
        if first == 1 {
            list.camera(CAMERA);
        } else {
            list.picture();
        }
        list.square(place(0.0, 0.0, 16.0), [0, 1, 1, 0], 0);
        assert_eq!(list.try_draw(), Err(SceneError::Missing(missing)));
    }
}

#[test]
fn registers_do_what_they_are_for() {
    let mut list = List::new();
    for address in [SCENE, SCENE + 2] {
        assert_eq!(try_set(&mut list.m.clone(), address, 0).unwrap_err().reason, Stop::HalfOf("SCENE"));
    }
    for address in [SCENE_BUSY, SCENE_TIME] {
        assert_eq!(try_set(&mut list.m.clone(), address, 0).unwrap_err().reason, Stop::ReadOnly(address));
    }
    let report = try_set_long(&mut list.m.clone(), SCENE, VIDEO).unwrap_err().to_string();
    assert!(
        report.contains("3D command 0: its command at $900000 ($2 bytes) is not all in ROM or work RAM"),
        "{report}"
    );
    // A list that does nothing is finished at the next blank.
    set_long(&mut list.m, SCENE, LIST);
    assert_eq!(get(&mut list.m, SCENE_TIME), 0);
}
