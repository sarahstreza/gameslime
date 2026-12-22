//! Assets, their directory, and the records of the built-in copy macros.

mod common;
use common::{Files, PROLOGUE_SIZE, fragment_with, png, wav};

fn build(source: &str, files: Files) -> Vec<u8> {
    fragment_with(source, files).unwrap_or_else(|errors| panic!("{source}\n{}", errors.join("\n"))).rom
}

/// A directory entry and the asset's bytes.
fn asset(rom: &[u8], id: usize) -> (&[u8], &[u8]) {
    let number = |at: usize| u32::from_le_bytes(rom[at..at + 4].try_into().unwrap()) as usize;
    let entry = number(0x10) + (id - 1) * 16;
    (&rom[entry..entry + 16], &rom[number(entry + 4)..][..number(entry + 8)])
}

#[test]
fn the_directory_follows_the_code() {
    let source = ".asset a, data\n.byte 1, 2, 3\n.endasset\n.bank 1\n.byte 9\n.asset b, pcm, rate=8000, loop=1\n.byte -1, 5\n.endasset";
    let rom = build(source, &[]);
    assert_eq!(rom.len(), 3 * 0x4000);
    assert_eq!(rom[0x0D..0x18], [2, 2, 0, 0, 0x80, 0, 0, 0, 0, 0, 0]);
    assert_eq!(rom[0x8000..0x8010], [6, 0, 1, 0, 0x20, 0x80, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0]);
    assert_eq!(rom[0x8010..0x8020], [5, 0, 2, 0, 0x23, 0x80, 0, 0, 2, 0, 0, 0, 0x40, 0x1F, 1, 0]);
    assert_eq!(rom[0x8020..0x8026], [1, 2, 3, 255, 5, 0]);
}

#[test]
fn text_art_is_cut_like_a_picture() {
    let rom = build(
        ".asset a, sprites, size=4\n.art \".=0 y=226 w=231\"\n\".yy..yy.\"\n\"ywwyyyyy\"\n\"ywwyyyyy\"\n\".yy..yy.\"\n.endasset",
        &[],
    );
    let (y, w) = (226, 231);
    let (entry, bytes) = asset(&rom, 1);
    assert_eq!((entry[0], entry[12]), (2, 0));
    let left = [0, y, y, 0, y, w, w, y, y, w, w, y, 0, y, y, 0];
    let right = [0, y, y, 0, y, y, y, y, y, y, y, y, 0, y, y, 0];
    assert_eq!(bytes, [left, right].concat());
}

#[test]
fn png_colors_match_exactly() {
    // Clear, black (index 16, not 0), red (9), and #FF8700 (208).
    let mut pixels = vec![[0, 0, 0, 255]; 16];
    pixels[0] = [1, 2, 3, 0];
    pixels[2] = [255, 0, 0, 255];
    pixels[15] = [255, 135, 0, 255];
    let rom = build(".asset a, sprites, size=4, file=\"a.png\"", &[("a.png", png(4, &pixels))]);
    assert_eq!(asset(&rom, 1).1, [0, 16, 9, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 208]);
}

#[test]
fn png_colors_can_come_from_a_palette_asset() {
    let palette = ".asset p, palette\n.byte 10, 20, 30, 0, 40, 50, 60, 0\n.endasset\n";
    let files = [("a.png", png(4, &[[10, 20, 30, 255]; 16])), ("b.png", png(4, &[[40, 50, 60, 255]; 16]))];
    let rom = build(&format!("{palette}.asset a, sprites, size=4, palette=p, base=16, file=\"a.png\""), &files);
    assert_eq!(asset(&rom, 2).1, [16; 16]);
    let rom = build(&format!("{palette}.asset b, sprites, size=4, palette=p, file=\"b.png\""), &files);
    assert_eq!(asset(&rom, 2).1, [1; 16]);
    // The first color is index 0, which a visible pixel cannot use.
    assert!(fragment_with(&format!("{palette}.asset a, sprites, size=4, palette=p, file=\"a.png\""), &files).is_err());
}

#[test]
fn palettes_and_sounds_from_files() {
    let files = [("p.png", png(2, &[[1, 2, 3, 255], [4, 5, 6, 255]])), ("s.wav", wav(11_025, &[128, 255, 0]))];
    let rom = build(".asset p, palette, file=\"p.png\"\n.asset s, pcm, file=\"s.wav\", loop=none", &files);
    assert_eq!(asset(&rom, 1).1, [1, 2, 3, 0, 4, 5, 6, 0]);
    let (entry, samples) = asset(&rom, 2);
    assert_eq!(entry[12..], [0x11, 0x2B, 0xFF, 0xFF]);
    assert_eq!(samples, [0, 0x7F, 0x80]);
}

#[test]
fn functions_describe_assets() {
    let source = ".word count(t), width(t), height(t), count(s), rate(s), loop(s), t, s\n.asset t, tilemap, width=3, height=2\n.fill count(s) * 3\n.endasset\n.asset s, pcm, rate=8000\n.byte 1, 2, 3, 4\n.endasset";
    let rom = build(source, &[]);
    let words: Vec<u16> =
        rom[0x40 + PROLOGUE_SIZE..][..16].as_chunks::<2>().0.iter().map(|word| u16::from_le_bytes(*word)).collect();
    assert_eq!(words, [6, 3, 2, 4, 8000, 0xFFFF, 1, 2]);
}

/// The fields of a record: source, destination, mode, ID, first, count, to, rows and the two strides.
fn record(line: &str) -> [u32; 10] {
    let assets = "\
        .asset t, tiles, file=\"t.png\"\n.asset s, sprites, size=16, file=\"t.png\"\n.asset p, palette\n.fill 40\n.endasset\n\
        .asset m, tilemap, width=40, height=30\n.fill 2400\n.endasset\n.asset w, pcm, rate=8000\n.fill 100\n.endasset\n.var buffer, 64\nx: ";
    let rom = build(&format!("{assets}{line}\n nop"), &[("t.png", png(32, &[[0; 4]; 32 * 32]))]);
    let code = &rom[0x40 + PROLOGUE_SIZE..];
    // pushw w0 / movw w0, #record / stw [COPY], w0 / popw w0, then `nop`, then the record.
    let at = (0x40 + PROLOGUE_SIZE + 13) as u8;
    assert_eq!(code[..13], [0x28, 0, 0x21, 0, at, 0, 0x25, 0, 0x82, 0xFC, 0x29, 0, 1]);
    let r = &code[13..33];
    assert_eq!(r[3], 0);
    let two = |at: usize| u32::from(u16::from_le_bytes([r[at], r[at + 1]]));
    [
        r[0].into(),
        r[1].into(),
        r[2].into(),
        two(4),
        two(6) + (two(8) << 16),
        two(10),
        two(12),
        two(14),
        two(16),
        two(18),
    ]
}

#[test]
fn copy_records() {
    // Memories: 1 asset, 2 work RAM, 3 video, 4 audio, 5 save, 6 and 7 fills. Modes: 1 rectangle, 2 skip 0.
    for (line, expected) in [
        ("copy_tiles t, to=tile(2)", [1, 3, 0, 1, 0, 16, 128, 0, 0, 0]),
        ("copy_tiles t, 4, 3, video($1000)", [1, 3, 0, 1, 4, 3, 0x1000, 0, 0, 0]),
        ("copy_tiles t, first=10, to=tile(0)", [1, 3, 0, 1, 10, 6, 0, 0, 0, 0]),
        ("copy_sprites s, to=video($FC00)", [1, 3, 0, 2, 0, 4, 0xFC00, 0, 0, 0]),
        ("copy_palette p, to=color(16)", [1, 2, 0, 3, 0, 10, 0xF840, 0, 0, 0]),
        ("copy_map m, x=2, y=1, width=32, height=20, to=video($800)", [1, 3, 1, 4, 42, 64, 0x800, 20, 80, 64]),
        ("copy_map m, 0, 0, 4, 3, video(0), col=28, row=29", [1, 3, 1, 4, 0, 8, (29 * 32 + 28) * 2, 3, 80, 64]),
        ("copy_pcm w, first=50, to=audio(256)", [1, 4, 0, 5, 50, 50, 256, 0, 0, 0]),
        ("copy_data m, first=1, count=2, to=ram(buffer)", [1, 2, 0, 4, 1, 2, 0x8000, 0, 0, 0]),
        ("draw_image s, 3, to=video(100)", [1, 3, 3, 2, 3, 16, 100, 16, 16, 128]),
        ("draw_image s, to=video(100), stride=64", [1, 3, 3, 2, 0, 16, 100, 16, 16, 64]),
        ("save_write from=ram(buffer), count=sizeof(buffer), to=save(8)", [2, 5, 0, 0, 0x8000, 64, 8, 0, 0, 0]),
        ("save_read from=save(8), count=64, to=ram(buffer)", [5, 2, 0, 0, 8, 64, 0x8000, 0, 0, 0]),
        ("fill_bytes -1, 100, to=video(5)", [6, 3, 0, 255, 0, 100, 5, 0, 0, 0]),
        ("fill_words 1 | FLIP_X, 1024, to=video($800)", [7, 3, 0, 0x401, 0, 1024, 0x800, 0, 0, 0]),
    ] {
        assert_eq!(record(line), expected, "{line}");
    }
}
