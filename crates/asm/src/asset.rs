//! Asset types, and turning pictures and sounds into their bytes.

use crate::console::Console;
use crate::error::{Result, problem};
use crate::names;
use std::collections::HashSet;
use std::io::Cursor;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Type {
    Tiles = 1,
    Sprites,
    Palette,
    Tilemap,
    Pcm,
    Data,
    // Only on Game Slime 2.
    Indexed,
    Direct,
    Mesh,
}

impl Type {
    /// The types that a console has.
    pub fn all(console: Console) -> &'static [Type] {
        use Type::*;
        match console {
            Console::One => &[Tiles, Sprites, Palette, Tilemap, Pcm, Data],
            Console::Two | Console::Station => &[Tiles, Sprites, Indexed, Direct, Palette, Tilemap, Mesh, Pcm, Data],
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Type::Tiles => "tiles",
            Type::Sprites => "sprites",
            Type::Palette => "palette",
            Type::Tilemap => "tilemap",
            Type::Pcm => "pcm",
            Type::Data => "data",
            Type::Indexed => "indexed",
            Type::Direct => "direct",
            Type::Mesh => "mesh",
        }
    }

    pub fn options(self, console: Console) -> &'static [&'static str] {
        match self {
            Type::Sprites if console != Console::One => &["width", "height", "file", "palette", "base"],
            Type::Tiles => &["file", "palette", "base"],
            Type::Indexed => &["file", "palette", "base", "levels"],
            Type::Direct => &["file", "levels"],
            Type::Mesh => &["file", "parts", "radius"],
            Type::Sprites => &["size", "file", "palette", "base"],
            Type::Palette | Type::Data => &["file"],
            Type::Tilemap => &["width", "height"],
            Type::Pcm if console != Console::One => &["file", "rate", "loop", "format"],
            Type::Pcm => &["file", "rate", "loop"],
        }
    }

    /// Whether the contents are a picture made of palette indexes.
    pub fn is_picture(self) -> bool {
        matches!(self, Type::Tiles | Type::Sprites | Type::Indexed)
    }
}

/// What the directory says about an asset.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Info {
    pub kind: Type,
    /// Length in bytes.
    pub length: usize,
    /// Bytes in one element.
    pub element: usize,
    /// Pixels across and down a tile or sprite image.
    pub image: [usize; 2],
    pub rate: u16,
    pub loop_point: Option<u32>,
    /// Game Slime 2's `FORMAT`.
    pub format: u16,
    pub width: u16,
    pub height: u16,
    /// Smaller copies after a picture, for the 3D unit.
    pub levels: u16,
}

impl Info {
    pub fn count(&self) -> usize {
        self.length / self.element
    }

    /// The last four bytes of its directory entry.
    pub fn details(&self) -> [u8; 4] {
        let two = |a: u16, b: u16| [a.to_le_bytes(), b.to_le_bytes()].concat().try_into().expect("four bytes");
        match self.kind {
            Type::Sprites => [self.image[0].ilog2() as u8 - 2, 0, 0, 0],
            Type::Tilemap => two(self.width, self.height),
            Type::Pcm => two(self.rate, self.loop_point.map_or(names::LOOP_NONE as u16, |sample| sample as u16)),
            _ => [0; 4],
        }
    }
}

/// A picture: one value per pixel, row by row.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Picture<P> {
    pub width: usize,
    pub pixels: Vec<P>,
}

impl<P: Copy> Picture<P> {
    pub fn height(&self) -> usize {
        self.pixels.len() / self.width
    }

    /// Check that the picture can be cut into images of this width and height.
    pub fn check_size(&self, [across, down]: [usize; 2]) -> Result<()> {
        let (width, height) = (self.width, self.height());
        if width.is_multiple_of(across) && height.is_multiple_of(down) {
            return Ok(());
        }
        problem(
            format!("the picture is {width}x{height} pixels, which does not divide into {across}x{down} images"),
            if across == down {
                format!("make its width and height multiples of {across}")
            } else {
                format!("make its width a multiple of {across} and its height a multiple of {down}")
            },
        )
    }

    /// Cut into images of this width and height, left to right and then top to bottom.
    pub fn cut(&self, [across, down]: [usize; 2]) -> Vec<P> {
        let mut out = Vec::with_capacity(self.pixels.len());
        for top in (0..self.height()).step_by(down) {
            for left in (0..self.width).step_by(across) {
                for row in top..top + down {
                    out.extend_from_slice(&self.pixels[row * self.width + left..][..across]);
                }
            }
        }
        out
    }
}

/// A picture and copies of it, each half as large as the last. A pixel is the mean of the four that it
/// stands for. It is transparent if more than half of them are.
pub fn shrink(picture: &Picture<[u8; 4]>, levels: u16) -> Vec<Picture<[u8; 4]>> {
    let mut all = vec![picture.clone()];
    for _ in 0..levels {
        let last = all.last().expect("the first is there");
        // A side of one pixel stays.
        let (width, height) = ((last.width / 2).max(1), (last.height() / 2).max(1));
        let step = [last.width / width, last.height() / height];
        let pixels = (0..width * height).map(|at| {
            let (x, y) = (at % width * step[0], at / width * step[1]);
            let from = [(0, 0), (1, 0), (0, 1), (1, 1)];
            let from = from.map(|(a, b)| last.pixels[(y + b * (step[1] - 1)) * last.width + x + a * (step[0] - 1)]);
            let solid: Vec<_> = from.into_iter().filter(|pixel| pixel[3] == 255).collect();
            if solid.len() < 2 {
                return [0; 4];
            }
            let mean = |channel: usize| {
                let sum: usize = solid.iter().map(|pixel| usize::from(pixel[channel])).sum();
                ((sum + solid.len() / 2) / solid.len()) as u8
            };
            [mean(0), mean(1), mean(2), 255]
        });
        let pixels = pixels.collect();
        all.push(Picture { width, pixels });
    }
    all
}

/// Read a PNG as red, green, blue and alpha.
pub fn read_png(bytes: &[u8]) -> Result<Picture<[u8; 4]>> {
    let bad = |reason: String| {
        problem(format!("this is not a PNG the assembler can read: {reason}"), "save it again as a PNG")
    };
    let mut decoder = png::Decoder::new(Cursor::new(bytes));
    decoder.set_transformations(png::Transformations::EXPAND);
    let mut reader = match decoder.read_info() {
        Ok(reader) => reader,
        Err(error) => return bad(error.to_string()),
    };
    if reader.info().bit_depth == png::BitDepth::Sixteen {
        return problem("the PNG has 16 bits per color", "save it with 8 bits per color");
    }
    let Some(size) = reader.output_buffer_size() else { return bad("it is too large".into()) };
    let mut data = vec![0; size];
    let frame = match reader.next_frame(&mut data) {
        Ok(frame) => frame,
        Err(error) => return bad(error.to_string()),
    };
    data.truncate(frame.buffer_size());
    let pixels = match frame.color_type {
        png::ColorType::Rgba => data.as_chunks::<4>().0.to_vec(),
        png::ColorType::Rgb => data.as_chunks::<3>().0.iter().map(|[r, g, b]| [*r, *g, *b, 255]).collect(),
        png::ColorType::GrayscaleAlpha => data.as_chunks::<2>().0.iter().map(|[v, a]| [*v, *v, *v, *a]).collect(),
        png::ColorType::Grayscale => data.iter().map(|v| [*v, *v, *v, 255]).collect(),
        png::ColorType::Indexed => return bad("its palette is missing".into()),
    };
    Ok(Picture { width: frame.width as usize, pixels })
}

fn check_opaque(picture: &Picture<[u8; 4]>, at: usize) -> Result<()> {
    let alpha = picture.pixels[at][3];
    if alpha == 255 {
        return Ok(());
    }
    problem(
        format!(
            "the pixel at x={}, y={} is partly transparent (alpha {alpha})",
            at % picture.width,
            at / picture.width
        ),
        "make every pixel fully visible or fully transparent",
    )
}

/// Turn colors into the palette indexes with the nearest ones.
pub fn nearest_colors(picture: &Picture<[u8; 4]>, palette: &[(u8, [u8; 3])]) -> Vec<u8> {
    let nearest = |pixel: &[u8; 4]| palette.iter().min_by_key(|(_, color)| distance(pixel, color));
    let index = |pixel| nearest(pixel).filter(|_| pixel[3] != 0).map_or(0, |(index, _)| *index);
    picture.pixels.iter().map(index).collect()
}

/// How different two colors are.
fn distance(a: &[u8; 4], b: &[u8; 3]) -> u32 {
    a.iter().zip(b).map(|(a, b)| u32::from(a.abs_diff(*b)).pow(2)).sum()
}

/// Turn colors into palette indexes. `palette` pairs each usable index with its color, lowest first.
pub fn match_colors(picture: &Picture<[u8; 4]>, palette: &[(u8, [u8; 3])]) -> Result<Picture<u8>> {
    let mut pixels = Vec::with_capacity(picture.pixels.len());
    for (at, &[r, g, b, alpha]) in picture.pixels.iter().enumerate() {
        if alpha == 0 {
            pixels.push(0);
            continue;
        }
        check_opaque(picture, at)?;
        if let Some((index, _)) = palette.iter().find(|(_, color)| *color == [r, g, b]) {
            pixels.push(*index);
            continue;
        }
        let place = format!("the pixel at x={}, y={}", at % picture.width, at / picture.width);
        let message = format!("{place} is #{r:02X}{g:02X}{b:02X}, which is not in the palette");
        let fix = match palette.iter().min_by_key(|(_, color)| distance(&[r, g, b, alpha], color)) {
            Some((index, [r, g, b])) => format!("the nearest color is #{r:02X}{g:02X}{b:02X}, index {index}"),
            None => "the palette has no color that a visible pixel can use".into(),
        };
        return problem(message, fix);
    }
    Ok(Picture { width: picture.width, pixels })
}

/// A picture's pixels as palette colors.
pub fn colors(picture: &Picture<[u8; 4]>) -> Result<Vec<u8>> {
    if picture.pixels.len() > 256 {
        return problem(
            format!("the picture has {} pixels", picture.pixels.len()),
            "a palette holds at most 256 colors, one per pixel",
        );
    }
    (0..picture.pixels.len()).try_for_each(|at| check_opaque(picture, at))?;
    Ok(picture.pixels.iter().flat_map(|[r, g, b, _]| [*r, *g, *b, 0]).collect())
}

/// A solid 16-bit color, whose channels are the nearest that it can hold.
pub fn color16(channels: [u8; 3]) -> u16 {
    let [r, g, b] = channels.map(|channel| (u16::from(channel) * 31 + 127) / 255);
    COLOR_SOLID | b << 10 | g << 5 | r
}

/// How a 16-bit color looks with 8 bits per channel. `None` if it is clear.
pub fn shown(color: u16) -> Option<[u8; 3]> {
    let channel = |shift: u16| {
        let value = (color >> shift & 31) as u8;
        value << 3 | value >> 2
    };
    (color & COLOR_SOLID != 0).then(|| [channel(0), channel(5), channel(10)])
}

/// A picture with the colors that Game Slime 2 shows for its own.
pub fn round(picture: &Picture<[u8; 4]>) -> Picture<[u8; 4]> {
    let pixels = picture.pixels.iter().map(|&[r, g, b, alpha]| {
        let [r, g, b] = shown(color16([r, g, b])).expect("it is solid");
        [r, g, b, alpha]
    });
    Picture { width: picture.width, pixels: pixels.collect() }
}

/// A picture's pixels as 16-bit colors. Transparent ones are 0.
pub fn direct(picture: &Picture<[u8; 4]>) -> Result<Vec<u8>> {
    let mut bytes = Vec::with_capacity(picture.pixels.len() * 2);
    for (at, &[r, g, b, alpha]) in picture.pixels.iter().enumerate() {
        if alpha != 0 {
            check_opaque(picture, at)?;
        }
        bytes.extend(if alpha == 0 { [0; 2] } else { color16([r, g, b]).to_le_bytes() });
    }
    Ok(bytes)
}

/// The palette of a picture: a clear color, then each different one in reading order.
pub fn colors16(picture: &Picture<[u8; 4]>) -> Result<Vec<u8>> {
    let mut colors = vec![[0; 2]];
    let mut known = HashSet::from([[0; 2]]);
    colors.extend(direct(picture)?.as_chunks::<2>().0.iter().filter(|color| known.insert(**color)));
    if colors.len() > 256 {
        return problem(
            format!("the picture has {} different colors", colors.len() - 1),
            "a palette holds 255 and a clear one; use fewer colors, or a `direct` asset",
        );
    }
    Ok(colors.concat())
}

const COLOR_SOLID: u16 = 0x8000;

/// The characters of text art and their palette indexes, from a line such as `.=0 g=46`.
pub fn read_legend(text: &str) -> Result<Vec<(char, u8)>> {
    let mut legend: Vec<(char, u8)> = Vec::new();
    for entry in text.split_whitespace() {
        let mut rest = entry.chars();
        let (character, equals, number) = (rest.next(), rest.next(), rest.as_str());
        let (Some(character), Some('=')) = (character, equals) else {
            return problem(
                format!("`{entry}` is not a character and its color"),
                "write each as `g=46`, separated by spaces",
            );
        };
        let Ok(index) = number.parse() else {
            return problem(
                format!("`{number}` in `{entry}` is not a palette index"),
                "use a decimal number from 0 to 255",
            );
        };
        if legend.iter().any(|(other, _)| *other == character) {
            return problem(format!("`{character}` is listed twice"), "give each character one color");
        }
        legend.push((character, index));
    }
    if legend.is_empty() {
        return problem("`.art` lists no characters", "write `.art \".=0 g=46\"`, then the rows");
    }
    Ok(legend)
}

/// One row of text art as palette indexes.
pub fn read_row(row: &str, legend: &[(char, u8)]) -> Result<Vec<u8>> {
    let index = |character| match legend.iter().find(|(known, _)| *known == character) {
        Some((_, index)) => Ok(*index),
        None => {
            problem(format!("`{character}` is not in the `.art` line"), format!("add it there, as in `{character}=46`"))
        }
    };
    row.chars().map(index).collect()
}

/// Recorded sound, as the console plays it.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Sound {
    pub rate: u16,
    /// A sum of `FORMAT_16` and `FORMAT_STEREO`.
    pub format: u16,
    pub samples: Vec<u8>,
}

pub const FORMAT_16: u16 = 1;
pub const FORMAT_STEREO: u16 = 2;

/// Bytes in one sample, with both sides of a stereo one.
pub fn sample_size(format: u16) -> usize {
    1 << (format & FORMAT_16) << ((format & FORMAT_STEREO) / FORMAT_STEREO)
}

/// Read a WAV file. The first console only has mono sound, and keeps the high byte of 16-bit samples.
pub fn read_wav(bytes: &[u8], console: Console) -> Result<Sound> {
    let fix = match console {
        Console::One => "save it as mono, uncompressed, 8-bit or 16-bit, up to 48,000 Hz",
        Console::Two | Console::Station => "save it as mono or stereo, uncompressed, 8-bit or 16-bit, up to 48,000 Hz",
    };
    if bytes.len() < 12 || &bytes[..4] != b"RIFF" || &bytes[8..12] != b"WAVE" {
        return problem("this is not a WAV file", fix);
    }
    let (mut format, mut data) = (None, None);
    let mut rest = &bytes[12..];
    while let Some((header, after)) = rest.split_first_chunk::<8>() {
        let size = u32::from_le_bytes([header[4], header[5], header[6], header[7]]) as usize;
        let Some(chunk) = after.get(..size) else { return problem("the WAV file is cut short", "save it again") };
        match &header[..4] {
            b"fmt " => format = Some(chunk),
            b"data" => data = Some(chunk),
            _ => {}
        }
        rest = after.get(size + size % 2..).unwrap_or(&[]);
    }
    let (Some(format), Some(data)) = (format.filter(|format| format.len() >= 16), data) else {
        return problem("the WAV file has no format or no samples", fix);
    };
    let word = |at: usize| u16::from_le_bytes([format[at], format[at + 1]]);
    // $FFFE is an extended header, which holds the real encoding further on.
    let encoding = if word(0) == 0xFFFE && format.len() >= 26 { word(24) } else { word(0) };
    let rate = u32::from_le_bytes([format[4], format[5], format[6], format[7]]);
    if encoding != 1 {
        return problem("the WAV file is compressed or uses floating point", fix);
    }
    let stereo = match (word(2), console) {
        (1, _) => 0,
        (2, Console::Two | Console::Station) => FORMAT_STEREO,
        (channels, _) => return problem(format!("the WAV file has {channels} channels"), fix),
    };
    let Some(rate) = u16::try_from(rate).ok().filter(|rate| (1..=48_000).contains(rate)) else {
        return problem(format!("the WAV file's rate is {rate} Hz"), fix);
    };
    let (format, mut samples) = match (word(14), console) {
        (8, _) => (stereo, data.iter().map(|sample| sample ^ 0x80).collect()),
        (16, Console::One) => (0, data.as_chunks::<2>().0.iter().map(|[_, high]| *high).collect()),
        (16, Console::Two | Console::Station) => (stereo | FORMAT_16, data.to_vec()),
        (bits, _) => return problem(format!("the WAV file has {bits}-bit samples"), fix),
    };
    // Part of a sample at the end is nothing to play.
    samples.truncate(samples.len() / sample_size(format) * sample_size(format));
    Ok(Sound { rate, format, samples })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pictures_are_cut_in_reading_order() {
        let picture = Picture { width: 4, pixels: (0..16).collect::<Vec<u8>>() };
        assert_eq!(picture.cut([2, 2]), [0, 1, 4, 5, 2, 3, 6, 7, 8, 9, 12, 13, 10, 11, 14, 15]);
        assert!(picture.check_size([4, 4]).is_ok());
        assert!(picture.check_size([8, 8]).is_err());
    }

    fn wav(channels: u16, rate: u32, bits: u16, samples: &[u8]) -> Vec<u8> {
        let mut out = b"RIFF\0\0\0\0WAVEfmt \x10\0\0\0\x01\0".to_vec();
        out.extend(channels.to_le_bytes());
        out.extend(rate.to_le_bytes());
        out.extend([0; 6]);
        out.extend(bits.to_le_bytes());
        // An odd-sized chunk to skip, with its padding byte.
        out.extend(b"note\x03\0\0\0abc\0data");
        out.extend((samples.len() as u32).to_le_bytes());
        out.extend(samples);
        out
    }

    #[test]
    fn wav_samples_become_signed_bytes() {
        let read = |file: Vec<u8>, console| {
            let Sound { rate, format, samples } = read_wav(&file, console).unwrap();
            (rate, format, samples)
        };
        for console in [Console::One, Console::Two] {
            assert_eq!(read(wav(1, 8000, 8, &[0, 128, 255]), console), (8000, 0, vec![0x80, 0, 0x7F]));
        }
        let words = [0xFF, 0x7F, 0x00, 0x80];
        assert_eq!(read(wav(1, 48_000, 16, &words), Console::One), (48_000, 0, vec![0x7F, 0x80]));
        // The second console keeps everything, except half a sample.
        assert_eq!(read(wav(1, 48_000, 16, &words), Console::Two), (48_000, 1, words.to_vec()));
        assert_eq!(read(wav(2, 48_000, 16, &[1, 2, 3, 4, 5, 6]), Console::Two), (48_000, 3, vec![1, 2, 3, 4]));
        assert_eq!(read(wav(2, 9, 8, &[128, 129, 130]), Console::Two), (9, 2, vec![0, 1]));
    }

    #[test]
    fn other_wav_files_are_errors() {
        for (file, part) in [
            (wav(2, 8000, 8, &[]), "2 channels"),
            (wav(1, 48_001, 8, &[]), "48001 Hz"),
            (wav(1, 0, 8, &[]), "0 Hz"),
            (wav(1, 8000, 24, &[]), "24-bit"),
            (wav(1, 8000, 8, &[1, 2, 3])[..50].to_vec(), "no format or no samples"),
            (wav(1, 8000, 8, &[1, 2, 3])[..57].to_vec(), "cut short"),
            (b"RIFF".to_vec(), "not a WAV"),
        ] {
            let error = read_wav(&file, Console::One).unwrap_err();
            assert!(error.message.contains(part), "{} / {part}", error.message);
        }
    }
}
