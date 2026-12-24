//! Reads models in the OBJ format, and turns them into meshes for the 3D unit.
//!
//! OBJ has x to the right, y up and z toward the viewer, and its triangles go counterclockwise. The
//! console has z away from the viewer and clockwise triangles, so z changes its sign and each triangle
//! turns around.

use crate::asset::color16;
use crate::error::{Result, problem};
use std::collections::HashMap;

/// The numbers of a corner in the file's lists.
#[derive(Clone, Copy, PartialEq, Eq, Hash, Debug)]
struct Corner {
    at: usize,
    texture: Option<usize>,
    normal: Option<usize>,
}

/// A model with the console's directions.
#[derive(Clone, Default, Debug)]
pub struct Model {
    /// Positions with their colors, and the part that each belongs to.
    positions: Vec<([f64; 3], u16, usize)>,
    textures: Vec<[f64; 2]>,
    normals: Vec<[f64; 3]>,
    /// Corners in the order that triangles use them first.
    corners: Vec<Corner>,
    /// Numbers of corners, and of the name of a material.
    triangles: Vec<([usize; 3], Option<usize>)>,
    /// The names of materials and of parts, in the file's order.
    pub materials: Vec<String>,
    pub parts: Vec<String>,
}

fn at_line<T>(line: usize, message: String, fix: impl Into<String>) -> Result<T> {
    problem(format!("line {line} of the model: {message}"), fix)
}

impl Model {
    pub fn read(bytes: &[u8]) -> Result<Model> {
        let Ok(text) = str::from_utf8(bytes) else {
            return problem(
                "this is not an OBJ file, because it is not text",
                "export the model as OBJ, without extras",
            );
        };
        let mut model = Model::default();
        let mut known: HashMap<Corner, usize> = HashMap::new();
        let mut material = None;
        for (line, text) in (1..).zip(text.lines()) {
            let mut words = text.split_whitespace();
            let (kind, words) = (words.next().unwrap_or_default(), words.collect::<Vec<_>>());
            // How many numbers there have to be. More can follow.
            let numbers = |least: usize| -> Result<Vec<f64>> {
                let numbers: Vec<f64> =
                    words.iter().map_while(|word| word.parse().ok()).filter(|x: &f64| x.is_finite()).collect();
                if numbers.len() == words.len() && numbers.len() >= least {
                    return Ok(numbers);
                }
                at_line(line, format!("`{text}` needs {least} numbers"), "export the model again")
            };
            match kind {
                "v" => {
                    let numbers = numbers(3)?;
                    // Some programs add a color, from 0 to 1.
                    let color = match numbers.get(3..6) {
                        Some(color) => [0, 1, 2].map(|i| (color[i].clamp(0.0, 1.0) * 255.0).round() as u8),
                        None => [255; 3],
                    };
                    let part = model.parts.len().saturating_sub(1);
                    model.positions.push(([numbers[0], numbers[1], -numbers[2]], color16(color), part));
                }
                "vt" => {
                    let numbers = numbers(1)?;
                    model.textures.push([numbers[0], 1.0 - numbers.get(1).copied().unwrap_or(0.0)]);
                }
                "vn" => numbers(3).map(|n| model.normals.push([n[0], n[1], -n[2]]))?,
                "usemtl" => {
                    let name = words.join(" ");
                    let found = model.materials.iter().position(|known| *known == name);
                    material = Some(found.unwrap_or_else(|| {
                        model.materials.push(name);
                        model.materials.len() - 1
                    }));
                }
                "o" | "g" => {
                    if model.parts.is_empty() && !model.positions.is_empty() {
                        model.parts.push(String::new());
                    }
                    // A name without corners is replaced by the next one.
                    let part = model.parts.len().saturating_sub(1);
                    if model.positions.last().is_none_or(|(_, _, last)| *last != part) {
                        model.parts.pop();
                    }
                    model.parts.push(words.join(" "));
                }
                "f" => {
                    let mut face = Vec::new();
                    for word in &words {
                        let corner = model.corner(word).or_else(|(message, fix)| at_line(line, message, fix))?;
                        let next = known.len();
                        let number = *known.entry(corner).or_insert(next);
                        if number == next {
                            model.corners.push(corner);
                        }
                        face.push(number);
                    }
                    if face.len() < 3 {
                        return at_line(line, "a face needs 3 corners".into(), "remove it, and export the model again");
                    }
                    let fan = (2..face.len()).map(|i| ([face[0], face[i], face[i - 1]], material));
                    model.triangles.extend(fan);
                }
                // Comments, smoothing groups, material files, lines and the rest show nothing here.
                _ => {}
            }
        }
        if model.triangles.is_empty() {
            return problem("the model has no faces", "export it as OBJ, with its faces");
        }
        if model.corners.len() > 0xFFFF || model.triangles.len() > 0xFFFF {
            return problem(
                format!("the model has {} corners and {} triangles", model.corners.len(), model.triangles.len()),
                "use at most 65,535 of each; the console draws about 2,000 triangles in a frame",
            );
        }
        Ok(model)
    }

    /// Read `position/texture/normal`. The last two can be missing. Numbers below 0 count from the end.
    fn corner(&self, text: &str) -> std::result::Result<Corner, (String, String)> {
        let mut fields = text.split('/');
        let mut next = |what: &str, count: usize| {
            let field = fields.next().unwrap_or_default();
            let number = match field.parse::<i64>() {
                _ if field.is_empty() => return Ok(None),
                Ok(number) if number < 0 => usize::try_from(number + count as i64).ok(),
                Ok(number) => usize::try_from(number - 1).ok(),
                Err(_) => None,
            };
            match number.filter(|number| *number < count) {
                Some(number) => Ok(Some(number)),
                None => Err((
                    format!("a face uses {what} `{field}`, but {count} of them come before it"),
                    "export the model again".to_string(),
                )),
            }
        };
        let at = next("position", self.positions.len())?;
        let (texture, normal) = (next("texture place", self.textures.len())?, next("normal", self.normals.len())?);
        match at {
            Some(at) => Ok(Corner { at, texture, normal }),
            None => Err((format!("`{text}` is not a corner"), "export the model again".into())),
        }
    }

    /// Bytes in the mesh.
    pub fn size(&self) -> usize {
        16 + self.corners.len() * 16 + self.triangles.len() * 8
    }

    fn position(&self, corner: usize) -> [f64; 3] {
        self.positions[self.corners[corner].at].0
    }

    /// The directions that the surface faces at each position: the mean of the triangles around it, in
    /// which larger ones count more.
    fn work_out_normals(&self) -> Vec<[f64; 3]> {
        let mut sums = vec![[0.0; 3]; self.positions.len()];
        for (triangle, _) in &self.triangles {
            let [a, b, c] = triangle.map(|corner| self.position(corner));
            let side = |p: [f64; 3]| [p[0] - a[0], p[1] - a[1], p[2] - a[2]];
            let (b, c) = (side(b), side(c));
            let normal = [b[1] * c[2] - b[2] * c[1], b[2] * c[0] - b[0] * c[2], b[0] * c[1] - b[1] * c[0]];
            for corner in triangle {
                let sum = &mut sums[self.corners[*corner].at];
                *sum = [sum[0] + normal[0], sum[1] + normal[1], sum[2] + normal[2]];
            }
        }
        sums
    }

    /// The mesh. `materials` has a number for each name, `parts` a part for each name or is empty, and
    /// `radius` is only needed if there are several parts.
    pub fn mesh(&self, materials: &[u16], parts: &[u8], radius: f32) -> Result<Vec<u8>> {
        let length = |[x, y, z]: [f64; 3]| (x * x + y * y + z * z).sqrt();
        let positions = || (0..self.corners.len()).map(|corner| self.position(corner));
        let largest = positions().flatten().map(f64::abs).fold(0.0, f64::max);
        if largest == 0.0 {
            return problem("every corner of the model is at the same place", "give the model a size");
        }
        let part = |corner: usize| parts.get(self.positions[self.corners[corner].at].2);
        let between = |[a, b, c]: [usize; 3]| part(a) != part(b) || part(b) != part(c);
        let bare = |corners: [usize; 3]| corners.iter().any(|corner| self.corners[*corner].normal.is_none());
        if self.triangles.iter().any(|(corners, _)| between(*corners) && bare(*corners)) {
            return problem(
                "a face between two parts of the model has no normals",
                "export the model with its normals; they cannot be worked out while the parts are apart",
            );
        }
        // The scale is rounded up, so that no position gets too large after dividing by it.
        let scale = ((largest / 32_767.0) as f32).next_up();
        let count = parts.iter().max().map_or(1, |most| u16::from(*most) + 1);
        // Rounding can move a corner out by less than the scale.
        let own_radius = positions().map(length).fold(0.0, f64::max) as f32 + scale;
        let radius = if count > 1 { radius } else { own_radius };

        let mut bytes = Vec::with_capacity(self.size());
        for word in [self.corners.len() as u16, self.triangles.len() as u16, count, 0] {
            bytes.extend(word.to_le_bytes());
        }
        bytes.extend([scale, radius].map(f32::to_le_bytes).concat());
        let own = self.work_out_normals();
        for corner in &self.corners {
            let (position, color, part) = self.positions[corner.at];
            for number in position {
                bytes.extend(((number / f64::from(scale)).round() as i16).to_le_bytes());
            }
            let normal = corner.normal.map_or(own[corner.at], |normal| self.normals[normal]);
            // The normals of flat triangles add up to 0 if they have no size, and then any will do.
            let size = length(normal).max(f64::MIN_POSITIVE);
            bytes.extend(normal.map(|number| (number / size * 127.0).round() as i8 as u8));
            bytes.push(parts.get(part).copied().unwrap_or(0));
            for place in corner.texture.map_or([0.0; 2], |texture| self.textures[texture]) {
                let place = (place * 4096.0).round();
                if !(-32_768.0..=32_767.0).contains(&place) {
                    return problem(
                        format!("the model repeats its texture up to place {}", place / 4096.0),
                        "keep places in the texture between -8 and 8, by moving them or cutting large faces",
                    );
                }
                bytes.extend((place as i16).to_le_bytes());
            }
            bytes.extend(color.to_le_bytes());
        }
        for (triangle, material) in &self.triangles {
            for corner in triangle {
                bytes.extend((*corner as u16).to_le_bytes());
            }
            bytes.extend(material.map_or(0, |material| materials[material]).to_le_bytes());
        }
        Ok(bytes)
    }
}
