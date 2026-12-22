//! Assembled programs, running on the machine.

mod common;
use common::{build_with, png};
use slime_core::{Cart, Machine};

fn run(source: &str, files: common::Files) -> Machine {
    let output = build_with(source, files).unwrap_or_else(|errors| panic!("{}", errors.join("\n")));
    let mut machine = Machine::new(Cart::load(output.rom).unwrap());
    machine.run_frames(3).unwrap_or_else(|report| panic!("{report}"));
    machine
}

/// Each built-in macro does what docs/ASM.md says, from bank 0 and from another bank.
#[test]
fn copy_macros() {
    let source = r#"
        .title "Copies"
        .id    "copies"
        .reset start
        .var   buffer, 8
        .var   flags, 1
        .asset art, sprites, size=4
        .art   ".=0 a=10 b=11"
        "a..a"
        ".aa."
        ".aa."
        "a..b"
        .endasset
        .asset picture, tiles, file="tiles.png"
        .asset colors, palette
        .byte 1, 2, 3, 0, 4, 5, 6, 0
        .endasset
        .asset map, tilemap, width=3, height=2
        .word 1, 2, 3, 4, 5, 6 | FLIP_X
        .endasset
        .asset beep, pcm, rate=8000
        .byte 1, -1, 2, -2
        .endasset

start:  movw w0, #$1234
        cmp  r0, #$34                 ; Z=1
        copy_tiles picture, first=1, to=tile(3)
        jne  @wrong                   ; the flags are unchanged
        cmpw w0, #$1234
        jne  @wrong                   ; so is w0
        copy_sprites art, to=video(0)
        copy_palette colors, first=1, to=color(255)
        copy_map map, x=1, width=2, to=video($800), col=30, row=1
        fill_bytes 9, 256, to=video($1000)
        draw_image art, to=video($1001), stride=16
        fill_words $0201, 2, to=ram(buffer)
        save_write from=ram(buffer), count=4, to=save(10)
        save_read from=save(11), count=2, to=ram(buffer + 5)
        callf far_copy
        mov  r0, #1
        st   [flags], r0
@wrong: vsync
        jmp  @wrong

        .bank 1
.far far_copy:
        copy_pcm beep, first=1, to=audio(100)
        copy_data beep, count=1, to=save(0)
        retf
"#;
    let pixels: Vec<[u8; 4]> = (0..128).map(|i| if i < 64 { [255, 0, 0, 255] } else { [0, 0, 255, 255] }).collect();
    let m = run(source, &[("tiles.png", png(8, &pixels))]);
    assert_eq!(m.peek(0x8008), Some(1), "registers or flags changed");
    let video = m.video();
    assert_eq!(video[3 * 64 - 1..3 * 64 + 1], [0, 12]); // blue is index 12
    assert_eq!(video[4 * 64 - 1..4 * 64 + 1], [12, 0]);
    assert_eq!(video[..16], [10, 0, 0, 10, 0, 10, 10, 0, 0, 10, 10, 0, 10, 0, 0, 11]);
    assert_eq!([0xFBFB, 0xFBFC, 0xFBFD, 0xFBFE].map(|address| m.peek(address).unwrap()), [0, 4, 5, 6]);
    let row = |row: usize| &video[0x800 + (row * 32 + 30) * 2..][..4];
    assert_eq!((row(1), row(2)), (&[2, 0, 3, 0][..], &[5, 0, 6, 4][..]));
    assert_eq!(video[0x1000..0x1006], [9, 10, 9, 9, 10, 9]);
    assert_eq!(video[0x1010..0x1016], [9, 9, 10, 10, 9, 9]);
    assert_eq!((video[0x1034], video[0x10FF], video[0x1100]), (11, 9, 0));
    assert_eq!((0x8000..0x8008).map(|address| m.peek(address).unwrap()).collect::<Vec<_>>(), [1, 2, 1, 2, 0, 2, 1, 0]);
    assert_eq!(m.save()[..16], [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 1, 2, 0, 0]);
    assert_eq!(m.audio()[99..104], [0, 255, 2, 254, 0]);
}
