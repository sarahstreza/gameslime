//! Game Slime 2's assets, and the records of its built-in copy macros.

mod common;
use common::{FRAGMENT2, Files, PROLOGUE2, build_with, png, wav};
use slime_asm::Output;

fn build(source: &str, files: Files) -> Output {
    build_with(&format!("{PROLOGUE2}{source}"), files)
        .unwrap_or_else(|errors| panic!("{source}\n{}", errors.join("\n")))
}

/// The bytes of the last asset, from its address in the map to the end. `count` leaves out what only
/// makes the cartridge's size a multiple of 4.
fn asset(source: &str, files: Files, name: &str, count: usize) -> Vec<u8> {
    let output = build(source, files);
    let (_, address, _) = output.map.labels.iter().find(|(_, _, label)| label == name).unwrap();
    let bytes = &output.rom[*address as usize..];
    assert!((count..count + 4).contains(&bytes.len()), "{} bytes", bytes.len());
    bytes[..count].to_vec()
}

/// Little-endian words.
fn words(values: &[u16]) -> Vec<u8> {
    values.iter().flat_map(|value| value.to_le_bytes()).collect()
}

/// The first error, without its file, and with lines counted from the fragment.
fn error(source: &str, files: Files) -> String {
    let error = build_with(&format!("{PROLOGUE2}{source}"), files).expect_err(source).remove(0);
    let (line, rest) = error.strip_prefix("game.asm:").unwrap().split_once(": error: ").unwrap();
    format!("{}: {}", line.parse::<i32>().unwrap() - 5, rest.replace("\n  fix: ", " / "))
}

#[test]
fn assets_are_labels_after_the_code() {
    let source = ".asset a, data\n.byte 1\n.word 2, a\n.endasset\nstart: ret\nmovp p0, #b\n.long a, b\n.byte 9\n\
                  .asset b, data\n.byte 5\n.endasset";
    // A word cannot hold the address of an asset.
    assert!(error(source, &[]).contains("does not fit in a word"));
    let rom = build(&source.replace("2, a", "2, 3"), &[]).rom;
    // `ret`, `movp`, two addresses and a byte are 17 bytes, so the assets start at 18.
    let (a, b) = (FRAGMENT2 as u8 + 18, FRAGMENT2 as u8 + 24);
    let expected = [&[0xC4, 0, 0x31, 0, b, 0, 0, 0, a, 0, 0, 0, b, 0, 0, 0, 9, 0][..], &[1, 0, 2, 0, 3, 0, 5]].concat();
    assert_eq!(rom[FRAGMENT2..][..expected.len()], expected);
    assert_eq!(rom.len() % 4, 0);
}

#[test]
fn colors_are_rounded_to_five_bits() {
    let source = "c: .word rgb(255, 0, 0), rgb(0, 255, 0), rgb(0, 0, 255), rgb(4, 5, 12), rgb(2 * 100, 1 + 1, 0)";
    let rom = build(source, &[]).rom;
    // 4 is 0.49 steps of 255/31 and 5 is 0.61. 12 is 1.46, and 200 is 24.3.
    assert_eq!(rom[FRAGMENT2..][..10], words(&[0x801F, 0x83E0, 0xFC00, 0x8000 | 1 << 10 | 1 << 5, 0x8000 | 24]));
    // Every color that the console shows comes back as itself.
    for value in 0..32u32 {
        let shown = value << 3 | value >> 2;
        let rom = build(&format!(".word rgb({shown}, 0, 0)"), &[]).rom;
        assert_eq!(rom[FRAGMENT2..][..2], words(&[0x8000 | value as u16]));
    }
}

const RED: [u8; 4] = [255, 0, 0, 255];
const BLUE: [u8; 4] = [0, 0, 255, 255];
const CLEAR: [u8; 4] = [9, 9, 9, 0];

#[test]
fn pictures_share_a_palette_with_their_png() {
    let files = [("a.png", png(3, &[CLEAR, BLUE, RED, RED, BLUE, [252, 3, 3, 255]]))];
    let palette = ".asset colors, palette, file=\"a.png\"\n";
    // The last pixel looks the same as red with 5 bits per channel.
    assert_eq!(asset(palette, &files, "colors", 6), words(&[0, 0xFC00, 0x801F]));
    let indexed = format!("{palette}.asset pic, indexed, file=\"a.png\", palette=colors");
    assert_eq!(asset(&indexed, &files, "pic", 6), [0, 1, 2, 2, 1, 2]);
    assert_eq!(asset(&format!("{indexed}, base=20"), &files, "pic", 6), [0, 21, 22, 22, 21, 22]);
    let direct = ".asset pic, direct, file=\"a.png\"";
    assert_eq!(asset(direct, &files, "pic", 12), words(&[0, 0xFC00, 0x801F, 0x801F, 0xFC00, 0x801F]));
    // The functions say what each holds.
    for (source, expected) in [(&indexed[..], [6, 3, 2]), (direct, [6, 3, 2])] {
        let rom = build(&format!("{source}\nx: .word count(pic), width(pic), height(pic)"), &files).rom;
        assert_eq!(rom[FRAGMENT2..][..6], words(&expected));
    }
}

#[test]
fn tiles_and_maps() {
    let art = |row: &str| format!(".art \".=0 a=7\"\n{}", format!("\"{row}\"\n").repeat(8));
    let tiles = asset(&format!(".asset t, tiles\n{}.endasset", art("a.......a.a.a.a.")), &[], "t", 128);
    assert_eq!(tiles, [[7, 0, 0, 0, 0, 0, 0, 0].repeat(8), [7, 0].repeat(32)].concat());
    let small = asset(".asset t, indexed\n.art \"a=7 b=8\"\n\"ab\"\n\"ba\"\n.endasset", &[], "t", 4);
    assert_eq!(small, [7, 8, 8, 7]);
    let map = asset(
        ".asset m, tilemap, width=1, height=2\n.long 5 | FLIP_X, 6 | 3 * TILE_PALETTE | 2 * TILE_OFFSET\n.endasset",
        &[],
        "m",
        8,
    );
    assert_eq!(map, [5, 0, 0, 0x10, 6, 0, 2, 3]);
}

#[test]
fn sprites() {
    // Two images of 2x3 pixels, side by side.
    let source =
        ".asset s, sprites, width=2, height=3\n.art \".=0 a=1 b=2\"\n\"a.b.\"\n\".a.b\"\n\"aabb\"\n.endasset\n";
    assert_eq!(asset(source, &[], "s", 12), [1, 0, 0, 1, 1, 1, 2, 0, 0, 2, 2, 2]);
    let rom = build(&format!("{source}x: .word count(s), width(s), height(s)"), &[]).rom;
    assert_eq!(rom[FRAGMENT2..][..6], words(&[2, 2, 3]));
    // From a sheet, with the palette at 16.
    let files = [("a.png", png(2, &[CLEAR, BLUE, RED, RED]))];
    let sheet = ".asset colors, palette, file=\"a.png\"\n\
                 .asset s, sprites, width=1, height=2, file=\"a.png\", palette=colors, base=16";
    assert_eq!(asset(sheet, &files, "s", 4), [0, 18, 17, 18]);
}

const ASSETS: &str = ".asset t, tiles\n.art \".=0\"\n\"........\"\n\"........\"\n\"........\"\n\"........\"\n\"........\"\n\
                      \"........\"\n\"........\"\n\"........\"\n.endasset\n\
                      .asset m, tilemap, width=3, height=2\n.long 1, 2, 3, 4, 5, 6\n.endasset\n";

/// The code and the record of one macro. The fragment is the macro alone, and its record is 16 bytes on.
fn record(line: &str) -> Vec<u32> {
    let rom = build(&format!("{line}\n{ASSETS}"), &[]).rom;
    let at = FRAGMENT2 + 16;
    let expected = [0x38, 0x00, 0x31, 0x00, at as u8, 0, 0, 0, 0x35, 0x00, 0x10, 0x00, 0xFF, 0, 0x39, 0x00];
    assert_eq!(rom[FRAGMENT2..at], expected, "pushp p0; movp p0, #record; stp [COPY], p0; popp p0");
    rom[at..at + 20].as_chunks::<4>().0.iter().map(|bytes| u32::from_le_bytes(*bytes)).collect()
}

#[test]
fn macros_write_records() {
    // The record is at $96, and the assets follow it: `t` at $AA and `m` 64 bytes later.
    const { assert!(FRAGMENT2 + 16 + 20 == 0xAA) };
    let one_row = 1 << 16;
    for (line, expected) in [
        ("copy_asset t, VIDEO", [one_row, 0xAA, 0x90_0000, 64, 0]),
        ("copy_asset m, to=VIDEO + 1, first=2, count=3", [one_row, 0xEA + 8, 0x90_0001, 12, 0]),
        ("copy_bytes SAVE, $800000, 100", [one_row, 0xC0_0000, 0x80_0000, 100, 0]),
        ("copy_bytes t, PALETTES, 2, mode=COPY_SKIP_CLEAR", [one_row | 2, 0xAA, 0xD0_4000, 2, 0]),
        (
            "copy_rows from=t, to=VIDEO, width=4, rows=8, from_stride=8, to_stride=320, mode=COPY_SKIP_0",
            [8 << 16 | 1, 0xAA, 0x90_0000, 4, 320 << 16 | 8],
        ),
        // Two columns of both rows, from column 1, to column 60 and row 2 of a map of 64.
        ("copy_map m, VIDEO, x=1, col=60, row=2", [2 << 16, 0xEA + 4, 0x90_0000 + (128 + 60) * 4, 8, 256 << 16 | 12]),
        ("copy_map m, VIDEO, across=128, width=1, height=1", [one_row, 0xEA, 0x90_0000, 4, 512 << 16 | 12]),
        ("fill_bytes -1, VIDEO, 5", [one_row | 3, 0xFFFF_FFFF, 0x90_0000, 5, 0]),
        ("fill_words rgb(255, 0, 0), VIDEO, 320 * 240", [one_row | 3, 0x801F_801F, 0x90_0000, 153_600, 0]),
    ] {
        assert_eq!(record(line), expected, "{line}");
    }
}

#[test]
fn errors_say_what_to_do() {
    // 5 bits as 8, so that no two are the same color.
    let five = |value: u8| value << 3 | value >> 2;
    let files = [
        ("a.png", png(1, &[RED])),
        ("many.png", png(16, &(0..=255).map(|i| [five(i % 32), five(i / 32), 0, 255]).collect::<Vec<_>>())),
        ("half.png", png(1, &[[1, 2, 3, 128]])),
        ("wide.png", png(4097, &[RED; 4097])),
    ];
    for (source, expected) in [
        (
            ".asset a, music",
            "1: there is no asset type `music` / use one of: tiles sprites indexed direct palette tilemap pcm data",
        ),
        (
            ".asset a, indexed, file=\"a.png\"",
            "1: a PNG needs a palette to look its colors up in / add `palette=name`, the name of a `palette` asset; it can come from the same PNG",
        ),
        (
            ".asset a, sprites, size=8",
            "1: a `sprites` asset has no option `size` / its options are: width height file palette base",
        ),
        (".asset a, sprites, width=8", "1: this `sprites` asset needs `height=` / add `height=` and a number"),
        (
            ".asset a, sprites, width=3, height=2\n.art \"a=1\"\n\"aaa\"\n.endasset",
            "1: the picture is 3x1 pixels, which does not divide into 3x2 images / make its width a multiple of 3 and its height a multiple of 2",
        ),
        (".asset a, direct", "1: a `direct` asset needs a picture / add `file=` and the name of a PNG"),
        (
            ".asset c, palette\n.word 0, rgb(0, 0, 255)\n.endasset\n.asset a, indexed, file=\"a.png\", palette=c",
            "4: the pixel at x=0, y=0 is #FF0000, which is not in the palette / the nearest color is #0000FF, index 1",
        ),
        (
            ".asset a, palette, file=\"many.png\"",
            "1: the picture has 256 different colors / a palette holds 255 and a clear one; use fewer colors, or a `direct` asset",
        ),
        (
            ".asset a, direct, file=\"half.png\"",
            "1: the pixel at x=0, y=0 is partly transparent (alpha 128) / make every pixel fully visible or fully transparent",
        ),
        (
            ".asset a, direct, file=\"wide.png\"",
            "1: the picture is 4097x1 pixels / make it at most 4096 on each side, which is as large as a layer can be",
        ),
        (
            ".asset a, tilemap, width=2, height=1\n.long 1\n.endasset",
            "1: the map is 2x1, which is 2 entries, but it has 1 / write one `.long` entry per tile, or correct the size",
        ),
        ("x: .word rgb(256, 0, 0)", "1: red is 256 / use 0 to 255"),
        (
            "copy_asset t, tile(0)",
            "1: `tile( )` is not needed, because every memory has its own addresses / write the address, such as `to=VIDEO + 64`",
        ),
        (
            "copy_asset t, 0",
            "1: this copies to ROM, which cannot change / swap `from` and `to`, or copy to some kind of RAM",
        ),
        (
            "copy_asset t, VIDEO + $20_0000 - 63",
            "1: this would write $AFFFC1 to $B00000, but video RAM ends at $AFFFFF / copy less, or change the address",
        ),
        (
            "copy_asset t, $B00000",
            "1: this would write $B00000, where there is no memory for a copy / use an address in work RAM, `VIDEO`, `SAVE` or `PALETTES`",
        ),
        ("copy_asset t, VIDEO, first=2", "1: `first` is 2 / use 0 to 1"),
        ("copy_map t, VIDEO", "1: `copy_map` cannot copy a `tiles` asset / use `copy_asset`"),
        (
            "copy_map m, VIDEO, col=62",
            "1: 3x2 tiles at column 62, row 0 do not fit in a map 64 wide / copy a smaller part with `width=` and `height=`, or use `across=128` for a wider map",
        ),
        ("copy_map m, VIDEO, across=100", "1: `across` is 100 / use 64 or 128, the same as the layer's `WIDTH`"),
        ("copy_rows t, VIDEO, 8, 2, 8, 7", "1: `to_stride` is 7 / use 8 to 65535"),
        (
            "copy_bytes t, VIDEO, 3, COPY_SKIP_CLEAR",
            "1: colors are 2 bytes, so `COPY_SKIP_CLEAR` needs even addresses, sizes and strides / use `COPY_SKIP_0` for indexed pixels, or correct the odd number",
        ),
        ("copy_bytes t, VIDEO, 3, COPY_FILL", "1: `mode` is 3 / use 0 to 2"),
        (
            "N = t",
            "1: this cannot depend on the address of the asset `t` / use the asset's name itself where its address is needed",
        ),
        ("ldp p0, [rate(t)]", "1: `rate( )` needs a `pcm` asset, but `t` is an asset / name a `pcm` asset instead"),
        ("stw [t], r0", "1: this writes to ROM, which cannot change / reserve work RAM with `.var`, and write there"),
        ("copy_byte 1, 2, 3", "1: there is no instruction or macro `copy_byte` / did you mean `copy_bytes`?"),
        ("copy_map = 1", "1: `copy_map` is already a built-in macro / use another name"),
    ] {
        assert_eq!(error(&format!("{source}\n{ASSETS}"), &files), expected, "{source}");
    }
}

#[test]
fn sounds_keep_their_format() {
    let hum = ".asset hum, pcm, rate=8000, format=FORMAT_16 | FORMAT_STEREO, loop=1\n.word 1, -2, 3, -4\n.endasset";
    assert_eq!(asset(hum, &[], "hum", 8), words(&[1, 0xFFFE, 3, 0xFFFC]));
    let about = |source: &str, name: &str, files| {
        let rom = build(
            &format!("{source}\nx: .word rate({name}), format({name})\n.long count({name}), loop({name})"),
            files,
        );
        rom.rom[FRAGMENT2..][..12].to_vec()
    };
    assert_eq!(about(hum, "hum", &[]), words(&[8000, 3, 2, 0, 1, 0]));
    let files = [("a.wav", wav(48_000, &[128, 129, 127]))];
    let file = ".asset a, pcm, file=\"a.wav\"";
    assert_eq!(asset(file, &files, "a", 3), [0, 1, 255]);
    assert_eq!(about(file, "a", &files), words(&[48_000, 0, 3, 0, 0xFFFF, 0xFFFF]));
    assert_eq!(about(&format!("{file}, loop=2"), "a", &files)[8..], words(&[2, 0]));

    for (source, expected) in [
        (".asset a, pcm\n.byte 1\n.endasset", "1: this `pcm` asset needs `rate=` / add `rate=` and a number"),
        (&format!("{file}, format=1"), "1: the format comes from the WAV file / remove `format=`"),
        (
            ".asset a, pcm, rate=1, format=1\n.byte 1, 2, 3\n.endasset",
            "1: the asset is 3 bytes, but one element of a `pcm` asset is 2 / complete the last element",
        ),
        (
            ".asset a, data\n.byte 1\n.endasset\n.word format(a)",
            "4: `format( )` needs a `pcm` asset, but `a` is an asset / name a `pcm` asset instead",
        ),
    ] {
        assert!(error(source, &files).starts_with(expected), "{}", error(source, &files));
    }
    assert!(
        error(&format!("{file}, loop=3"), &files).contains("0 to 2"),
        "{}",
        error(&format!("{file}, loop=3"), &files)
    );
}
