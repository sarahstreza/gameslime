//! Each mistake is reported on its line, with a fix. Line numbers count from the start of the fragment.

mod common;
use common::{Files, PROLOGUE, build_with, fragment_with, png};

/// The errors of a fragment as `line: message / fix`.
fn errors_with(source: &str, files: Files) -> Vec<String> {
    let Err(errors) = fragment_with(source, files) else { panic!("no error in:\n{source}") };
    let skipped = PROLOGUE.lines().count();
    let short = |error: &String| {
        let rest = error.strip_prefix("game.asm:").unwrap_or_else(|| panic!("{error}"));
        let (line, rest) = rest.split_once(": error: ").unwrap();
        let line = line.parse::<usize>().unwrap() - skipped;
        format!("{line}: {}", rest.replacen("\n  fix: ", " / ", 1))
    };
    errors.iter().map(short).collect()
}

/// Check the one error in each source.
fn check(cases: &[(&str, &str)]) {
    for (source, expected) in cases {
        assert_eq!(errors_with(source, &[]), [*expected], "\n{source}");
    }
}

#[test]
fn operands() {
    check(&[
        ("x: mov r0, 5", "1: `5` in `mov r0, 5` needs a `#` / `mov r0, #5`"),
        ("x: movw w0, 5", "1: `5` in `movw w0, 5` needs a `#` / `movw w0, #5`"),
        ("x: st $8000, r0", "1: `st $8000, r0` needs brackets to write memory / `st [$8000], r0`"),
        (
            "x: mov r0, FRAME",
            "1: `FRAME` in `mov r0, FRAME` needs a `#` or brackets / `mov r0, #FRAME` for the value itself, or `ld r0, [FRAME]` for the memory there",
        ),
        ("x: mov r0, [FRAME]", "1: `mov` does not work as `mov r0, [FRAME]` / `ld r0, [FRAME]`"),
        ("x: mov [w0], r1", "1: `mov` does not work as `mov [w0], r1` / `st [w0], r1`"),
        ("x: st r0, [w1]", "1: `st` does not work as `st r0, [w1]` / `st [w1], r0`"),
        ("x: add w0, #1", "1: `add` does not work as `add w0, #1` / `addw w0, #1`"),
        ("x: push w0", "1: `push` does not work as `push w0` / `pushw w0`"),
        ("x: jmp #5", "1: `jmp` does not work as `jmp #5` / write `jmp addr` or `jmp wP`"),
        ("x: nop r0", "1: `nop` does not work as `nop r0` / write `nop`"),
        (
            "x: ld r0, [r2]",
            "1: `r2` in `ld r0, [r2]` is 8 bits, too small for an address / use a pair; r2 is half of `w1`",
        ),
        ("x: mov r8, #1", "1: unknown register `r8` in `mov r8, #1` / use r0-r7"),
        ("x: movw w4, #1", "1: unknown register `w4` in `movw w4, #1` / use w0-w3"),
        (
            "x: mov r0, #r1",
            "1: `r1` is a register, but a number is needed here / values that are only known while the game runs need instructions",
        ),
        (
            "x: ld r0, [w0-1]",
            "1: `ld r0, [w0 - 1]` subtracts from an address in brackets / only `[w0+x]` exists, with x from 0 to 255; use `subw` first",
        ),
        ("x: mov r0, #1 #2", "1: did not expect `#` here / remove it, or put it on its own line"),
        ("x: mov r0,, #1", "1: a value is missing next to a comma in `r0,, #1` / add the value or remove the comma"),
    ]);
}

#[test]
fn numbers_that_do_not_fit() {
    check(&[
        (
            "x: mov r2, #256",
            "1: 256 does not fit in a byte in `mov r2, #256` / use -128 to 255, or a pair: `movw w1, #256`",
        ),
        (
            "x: mov r2, #-129",
            "1: -129 does not fit in a byte in `mov r2, #-129` / use -128 to 255, or a pair: `movw w1, #-129`",
        ),
        ("x: xor r0, #256", "1: 256 does not fit in a byte in `xor` / use -128 to 255"),
        (
            "x: mov r0, #x",
            "1: an address does not fit in a byte in `mov r0, #label` / use `#lo(label)` or `#hi(label)`, or a pair: `movw w0, #label`",
        ),
        ("x: movw w0, #65536", "1: the value is 65536, which does not fit in 16 bits / use -32768 to 65535"),
        ("x: ld r0, [w1+256]", "1: the offset is 256 / use 0 to 255"),
        ("x: shl r0, #8", "1: the shift count is 8 / use 0 to 7"),
        ("x: shrw w0, #16", "1: the shift count is 16 / use 0 to 15"),
        (".byte 1, 256", "1: 256 does not fit in a byte in `.byte` / use -128 to 255"),
        (".fill 2, 300", "1: 300 does not fit in a byte in `.fill` / use -128 to 255"),
        (".fill -1", "1: the count is -1 / use 0 to 16384"),
        (".byte 1 / 0", "1: this divides by 0 / check the value after the operator"),
        (".byte lo(70000)", "1: the value in `lo( )` is 70000, which does not fit in 16 bits / use -32768 to 65535"),
    ]);
}

#[test]
fn names() {
    check(
        &[
            ("x: mov r0, #LIVEZ\nLIVES = 3", "1: unknown name `LIVEZ` / did you mean `LIVES`?"),
            ("x: mov r0, #frame", "1: unknown name `frame` / did you mean `FRAME`?"),
            ("x: mov r0, #something_else", "1: unknown name `something_else` / define it, or check its spelling"),
            ("x: nop\nx: nop", "2: `x` is already defined at game.asm:5 / use another name, or remove one"),
            ("mov = 1", "1: `mov` is already an instruction / use another name"),
            ("r9 = 1", "1: `r9` is already a register / use another name"),
            ("copy_map: nop", "1: `copy_map` is already a built-in macro / use another name"),
            (".var FRAME, 1", "1: `FRAME` is already a built-in name / use another name"),
            ("x: inc r0", "1: there is no instruction or macro `inc` / use `add r0, #1`"),
            ("x: jhs x", "1: there is no instruction or macro `jhs` / use `jgeu`"),
            // Guessing between signed and unsigned could be a silent mistake.
            (
                "x: jge x",
                "1: there is no instruction or macro `jge` / use `jgeu` for unsigned numbers, or `jges` for signed ones",
            ),
            ("x: mvo r0, #1", "1: there is no instruction or macro `mvo` / did you mean `mov`?"),
            ("x: MOV r0, #1", "1: there is no instruction or macro `MOV` / did you mean `mov`?"),
            (".db 1", "1: there is no directive `.db` / use `.byte`"),
            (".wrod 1", "1: there is no directive `.wrod` / did you mean `.word`?"),
            ("x: mov r0, #sizeof(x)", "1: `sizeof( )` needs a variable, but `x` is a label / name a variable instead"),
            (
                "x: mov r0, #size(x)",
                "1: there is no function `size` / use one of: lo hi sizeof bank faraddr count rate loop width height",
            ),
        ][..17],
    );
    // The start routine is a global label, so a local label needs a new bank to stand alone.
    check(&[
        (".bank 1\n@x: nop", "2: the local label `@x` has no global label above it / put it under a label without `@`"),
        (
            "a: nop\n@one: nop\nb: jmp @one",
            "3: there is no label `@one` under `b` / local labels are only visible until the next global label",
        ),
        ("a: nop\n@loop: nop\n jmp @lop", "3: there is no label `@lop` under `a` / did you mean `@loop`?"),
    ]);
}

#[test]
fn constants_and_sizes() {
    check(&[
        ("A = B\nB = C + 1\nC = A", "3: this depends on `A`, which depends on this / give one of them a number"),
        (
            "A = x\nx: nop",
            "1: a constant cannot contain the label `x` / use the label itself where the constant is used",
        ),
        (".fill x\nx: nop", "1: a size cannot depend on the label `x` / use `count( )`, a constant or a number"),
        (
            ".var a, b\n.var b, 1",
            "1: a size cannot depend on the address of `b` / use `sizeof( )`, a constant or a number",
        ),
        (".var a, sizeof(a)", "1: this depends on `a`, which depends on this / give one of them a number"),
        (".var a, 0", "1: the size is 0 / use 1 to 28672"),
        (
            ".var a, 28000\n.var b, 672\n.var c, 5",
            "3: the variables need 5 bytes more than work RAM has / make them smaller; all of them together must fit in 28,672 bytes",
        ),
        (
            "x: nop\ny: mov r0, #x * 2",
            "2: `*` does not work on a label / only add or subtract a number, subtract another label, or use `lo( )` and `hi( )`",
        ),
        (
            "x: mov r0, #x + x",
            "1: `+` does not work on a label / only add or subtract a number, subtract another label, or use `lo( )` and `hi( )`",
        ),
    ]);
}

#[test]
fn banks() {
    let far = "\n.bank 1\n.far there: retf";
    let near = "\n.bank 1\nthere: ret";
    let table = "call it with `callf there`, or put `faraddr(there)` and `bank(there)` in a table";
    let hidden = "`there` is in bank 1, which bank 0 cannot see";
    for operand in [
        "x: jmp there",
        "x: movw w0, #there",
        "x: ld r0, [there]",
        "x: mov r0, #lo(there)",
        ".word there",
        "x: movw w0, #there - there",
    ] {
        assert_eq!(errors_with(&format!("{operand}{far}"), &[]), [format!("1: {hidden} / {table}")], "{operand}");
        let fix = "move `there` to bank 0, or reach it through a `.far` routine in bank 1";
        assert_eq!(errors_with(&format!("{operand}{near}"), &[]), [format!("1: {hidden} / {fix}")], "{operand}");
    }
    check(&[
        (
            ".bank 1\nx: nop\n.bank 2\ny: jmp x",
            "4: `x` is in bank 1, which bank 2 cannot see / move `x` to bank 0 or bank 2, or reach it through a `.far` routine in bank 1",
        ),
        ("x: callf y\ny: ret", "1: `y` is in bank 0, which is always visible / use `call y`"),
        (
            "x: callf y\n.bank 1\ny: ret",
            "1: `y` is not a `.far` routine / declare it with `.far y:` and end it with `retf`",
        ),
        (".bank 1\n.far y: retf\nx: call y", "3: `y` is a `.far` routine, which ends with `retf` / use `callf y`"),
        ("x: .word faraddr(x)", "1: `x` is in bank 0, which is always visible / use `x` itself"),
        (
            ".far x: retf",
            "1: `x` is in bank 0, which every bank can call directly / remove `.far` and use `call` and `ret`, or put `.bank 1` above it",
        ),
        (".bank 1\n.far x: ret", "2: `x` is a `.far` routine, so `ret` would return to the wrong place / use `retf`"),
        ("x: retf", "1: `retf` only ends a `.far` routine / use `ret`, or declare it with `.far x:`"),
        (".bank 256", "1: there is no bank 256 / use a number from 0 to 255"),
        (
            ".fill 16318",
            "1: bank 0 is full: this goes 1 bytes past its end / move code to another `.bank`, or bulk data to an `.asset`",
        ),
        (
            ".bank 1\n.fill 16384\nx: nop",
            "3: bank 1 is full: this goes 1 bytes past its end / move code to another `.bank`, or bulk data to an `.asset`",
        ),
        ("x: st [x], r0", "1: this writes to ROM, which cannot change / reserve work RAM with `.var`, and write there"),
        (".vblank x\n.bank 1\nx: reti", "1: `x` is in bank 1, but this must be in bank 0 / move it to bank 0"),
    ]);
}

#[test]
fn macros() {
    check(&[
        (".macro twice\n.nop\n.endm", "2: a macro cannot contain `.nop` / write it outside the macro"),
        (".macro m a\nmov r0, #\\b\n.endm", "2: `\\b` is not a parameter of this macro / did you mean `\\a`?"),
        (
            ".macro m\nx: nop\n.endm",
            "2: a macro cannot define the global label `x` / use a local label, such as `@loop`",
        ),
        (
            ".macro m\nX = 1\n.endm",
            "2: a macro cannot define the constant `X` / define it outside the macro, and pass its name as an argument",
        ),
        (".macro m\nnop", "1: this macro has no end / add `.endm` after it"),
        (".endm", "1: there is no macro to end / remove `.endm`"),
        (".macro m a, b=1\nnop\n.endm\nx: m", "4: `m` needs a value for `a` / its parameters are: a, b"),
        (".macro m a\nnop\n.endm\nx: m 1, 2", "4: too many arguments for `m` / it takes: a"),
        (
            ".macro m a, b\nnop\n.endm\nx: m a=1, 2",
            "4: `2` comes after an argument given by name / put arguments without a name first, or name this one too",
        ),
        (".macro m a\nnop\n.endm\nx: m 1, a=2", "4: `a` is given twice / remove one of them"),
        (".macro m size\nnop\n.endm\nx: m siz=1", "4: `m` has no parameter `siz` / did you mean `size=`?"),
        (
            "x: m\n.macro m\nnop\n.endm",
            "1: there is no instruction or macro `m` / move the macro `m` above the line that uses it",
        ),
        (
            ".macro m a\nnop\nmov r0, #\\a\n.endm\nx: m 300",
            "3: 300 does not fit in a byte in `mov r0, #300` / use -128 to 255, or a pair: `movw w0, #300`\n  in the macro used at game.asm:9",
        ),
        (
            ".macro m\nm\n.endm\nx: m",
            "2: the macro `m` uses itself / write a routine with a loop instead\n  in the macro used at game.asm:8",
        ),
    ]);
}

#[test]
fn text_that_makes_no_sense() {
    check(&[
        ("x: mov r0, #0x7F", "1: `0x7F` is not a number / write `$7F`"),
        (".byte \"abc", "1: the quoted text has no end / add a closing \""),
        ("x: mov r0, #\"A\"", "1: \"A\" is text where a number is needed / for one character, use 'A'"),
        ("x: mov r0, #!", "1: `!` has no meaning here / remove it, or put it in quotes"),
        (
            "5",
            "1: a line cannot start with `5` / start with a label, an instruction, a directive, a macro or `NAME = value`",
        ),
        ("\"text\"", "1: this text is not part of an `.art` picture / for data, write `.byte \"text\"`"),
        (".byte (1 + 2", "1: expected `)` at the end of the line / add `)`"),
        (".byte", "1: `.byte` has no values / write `.byte 1`"),
    ]);
}

#[test]
fn settings_and_includes() {
    let missing = build_with("x: jmp x", &[]).unwrap_err();
    assert_eq!(missing.len(), 3);
    assert_eq!(missing[2], "game.asm:1: error: the game has no `.reset`\n  fix: add a line such as `.reset start`");
    check(&[
        (".title \"Again\"", "1: `.title` is already given at game.asm:1 / remove one of them"),
        (".vblank nowhere", "1: unknown name `nowhere` / define it, or check its spelling"),
        (
            ".include \"no.asm\"",
            "1: cannot read `no.asm`: no such file / check the path; it is relative to the file it is written in",
        ),
        (".include \"game.asm\"", "1: `game.asm` is already included / include each file once, from one place"),
    ]);
    let bad_id = build_with(&PROLOGUE.replace("\"test\"", "\"Test\""), &[]).unwrap_err();
    assert!(bad_id[0].starts_with("game.asm:2: error: \"Test\" is not a valid game ID"), "{bad_id:?}");
    let in_other_file =
        fragment_with(".include \"sub/a.asm\"", &[("sub/a.asm", b"\nx: nop\ny: mov r0, #Z".to_vec())]).unwrap_err();
    assert!(in_other_file[0].starts_with("sub/a.asm:3: error: unknown name `Z`"), "{in_other_file:?}");
}

#[test]
fn assets() {
    let red = |width: u32, count: usize| png(width, &vec![[255, 0, 0, 255]; count]);
    let mut odd = vec![[255, 0, 0, 255]; 64];
    odd[8 * 2 + 5] = [255, 1, 0, 255];
    let mut faint = odd.clone();
    faint[8 * 2 + 5] = [255, 0, 0, 128];
    let files = [
        ("red.png", red(8, 64)),
        ("wide.png", red(12, 96)),
        ("odd.png", png(8, &odd)),
        ("faint.png", png(8, &faint)),
        ("not.png", b"hello".to_vec()),
    ];
    for (source, expected) in [
        (
            ".asset a, tiles, file=\"wide.png\"",
            "1: the picture is 12x8 pixels, which does not divide into 8x8 images / make its width and height multiples of 8",
        ),
        (
            ".asset a, tiles, file=\"odd.png\"",
            "1: the pixel at x=5, y=2 is #FF0100, which is not in the palette / the nearest color is #FF0000, index 9",
        ),
        (
            ".asset a, tiles, file=\"faint.png\"",
            "1: the pixel at x=5, y=2 is partly transparent (alpha 128) / make every pixel fully visible or fully transparent",
        ),
        (
            ".asset a, tile, file=\"red.png\"",
            "1: there is no asset type `tile` / use one of: tiles sprites palette tilemap pcm data",
        ),
        (".asset a, sprites, file=\"red.png\"", "1: this `sprites` asset needs `size=` / add `size=` and a number"),
        (".asset a, sprites, size=5, file=\"red.png\"", "1: `size` is 5 / use 4, 8, 16 or 32"),
        (
            ".asset a, tiles, size=8, file=\"red.png\"",
            "1: a `tiles` asset has no option `size` / its options are: file palette base",
        ),
        (
            ".asset a, tiles, file=\"no.png\"",
            "1: cannot read `no.png`: no such file / check the path; it is relative to the file it is written in",
        ),
        (".asset a, tiles\n.endasset", "1: the asset `a` is empty / add its contents, then `.endasset`"),
        (".asset a, data\n.byte 1\nx: nop", "3: the asset `a` has no end / add `.endasset` after its contents"),
        (
            ".asset a, tilemap, width=2, height=2\n.word 1, 2, 3\n.endasset",
            "1: the map is 2x2, which is 4 entries, but it has 3 / write one `.word` entry per tile, or correct the size",
        ),
        (
            ".asset a, palette\n.byte 1, 2, 3\n.endasset",
            "1: the asset is 3 bytes, but one element of a `palette` asset is 4 / complete the last element",
        ),
        (
            ".asset a, sprites, size=4\n.art \".=0\"\n\"....\"\n\"...\"\n.endasset",
            "4: this row has 3 pixels, but the first has 4 / make every row equally long",
        ),
        (
            ".asset a, sprites, size=4\n.art \".=0\"\n\"..x.\"\n\"....\"\n\"....\"\n\"....\"\n\"....\"\n.endasset",
            "3: `x` is not in the `.art` line / add it there, as in `x=46`",
        ),
        (
            ".asset a, tiles\n.byte 1\n.art \".=0\"\n.endasset",
            "2: a `tiles` asset holds a picture, not `.byte` / use `.art`, or `file=` with a PNG",
        ),
    ] {
        let errors = errors_with(source, &files);
        assert!(errors.contains(&expected.to_string()), "\n{source}\n{errors:#?}");
    }
    let errors = errors_with(".asset a, tiles, file=\"not.png\"", &files);
    assert!(errors[0].starts_with("1: this is not a PNG the assembler can read: "), "{errors:?}");
}

#[test]
fn copies() {
    let files = [("red.png", png(8, &[[255, 0, 0, 255]; 128]))];
    let asset = ".asset a, tiles, file=\"red.png\"\n.asset m, tilemap, width=40, height=2\n.fill 160\n.endasset\n.asset s, sprites, size=4, file=\"red.png\"\nx: ";
    for (line, expected) in [
        ("copy_tiles a", "`copy_tiles` needs `to` / its parameters are: name, first, count, to"),
        (
            "copy_tiles a, to=5",
            "`to=5` does not say which memory / use one of `ram( )` `video( )` `audio( )` `save( )` `tile( )` `color( )`",
        ),
        ("copy_tiles a, count=3, to=tile(0)", "`count` is 3 / use 0 to 2"),
        ("copy_tiles a, first=1, count=2, to=tile(0)", "`count` is 2 / use 0 to 1"),
        (
            "copy_tiles a, to=tile(1023)",
            "this would write $FFC0 to $1003F, but video RAM is $0000 to $FFFF / copy less, or change the address",
        ),
        ("copy_sprites a, to=video(0)", "`copy_sprites` cannot copy `a`, a `tiles` asset / use `copy_tiles`"),
        (
            "copy_tiles a, to=audio(0)",
            "`copy_tiles` needs `to=` in video RAM, not audio RAM / change the place, or use `copy_data`, which copies anything anywhere",
        ),
        ("copy_tiles x, to=tile(0)", "`x` is a label, not an asset / use the name of an `.asset`"),
        (
            "copy_map m, to=video(0)",
            "40x2 tiles at column 0, row 0 do not fit in a 32x32 layer map / copy a smaller part with `width=` and `height=`",
        ),
        ("copy_map m, x=20, width=21, to=video(0)", "`width` is 21 / use 1 to 20"),
        (
            "copy_data a, to=save(8191)",
            "this would write $1FFF to $207E, but save RAM is $0000 to $1FFF / copy less, or change the address",
        ),
        (
            "fill_bytes 0, 2, to=ram($FBFF)",
            "this would write $FBFF to $FC00, but work RAM, the sprite table and the palette is $8000 to $FBFF / copy less, or change the address",
        ),
        ("draw_image s, to=video(0), stride=3", "`stride` is 3 / use 4 to 65535"),
        ("mov r0, #tile(1)", "`tile( )` names a place for a copy, not a number / use it only after `to=` or `from=`"),
    ] {
        assert_eq!(errors_with(&format!("{asset}{line}"), &files), [format!("6: {expected}")], "{line}");
    }
}

#[test]
fn every_error_is_reported_in_order_and_only_once() {
    let source = "x: mov r0, 5\n.var bad, 0\nWRONG = 1 / 0\n mov r1, #WRONG\n mov r2, #WRONG\n ld r0, [bad]\n mov r3, #999\n foo\n.var worse 1\n ld r0, [worse]";
    let lines: Vec<String> =
        errors_with(source, &[]).iter().map(|error| error.split(':').next().unwrap().into()).collect();
    assert_eq!(lines, ["1", "2", "3", "7", "8", "9"]);
}

/// A bad row still counts as a row, so the picture's height does not seem wrong as well.
#[test]
fn a_bad_row_of_art_is_one_error() {
    let art = |rows: &str| format!("x: mov r0, #count(a)\n.asset a, sprites, size=4\n.art \".=0\"\n{rows}\n.endasset");
    let wide = "5: this row has 5 pixels, but the first has 4 / make every row equally long";
    assert_eq!(errors_with(&art("\"....\"\n\".....\"\n\"....\"\n\"....\""), &[]), [wide]);
    let unknown = "4: `x` is not in the `.art` line / add it there, as in `x=46`";
    assert_eq!(errors_with(&art("\"..x.\"\n\"....\"\n\"....\"\n\"....\""), &[]), [unknown]);
}
