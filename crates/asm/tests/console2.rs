//! Programs for Game Slime 2: encoding, layout, errors, and running them.

mod common;
use common::{FRAGMENT2, PROLOGUE2, build_with};
use slime_core2::isa::{self, Half, Tail};
use slime_core2::memory::RAM;
use slime_core2::{Cart, Machine};

fn fragment(source: &str) -> Result<slime_asm::Output, Vec<String>> {
    build_with(&format!("{PROLOGUE2}{source}"), &[])
}

/// The bytes that a fragment puts in the cartridge, with the padding at the end.
fn bytes(source: &str) -> Vec<u8> {
    let output = fragment(source).unwrap_or_else(|errors| panic!("{source}\n{}", errors.join("\n")));
    output.rom[FRAGMENT2..].to_vec()
}

/// Run a fragment that starts at `start` and stops at `brk`.
fn run(source: &str) -> Machine {
    let source = format!(".console 2\n.title \"Test\"\n.id \"test\"\n.reset start\n{source}");
    let output = build_with(&source, &[]).unwrap_or_else(|errors| panic!("{}", errors.join("\n")));
    let mut machine = Machine::new(Cart::load(output.rom).unwrap());
    let report = machine.run_frames(3).expect_err("the program ends with `brk`");
    assert_eq!(report.reason, slime_core2::Stop::Break, "{report}");
    machine
}

/// Check the one error in each fragment, as `line: message / fix`.
fn check(cases: &[(&str, &str)]) {
    for (source, expected) in cases {
        let Err(errors) = fragment(source) else { panic!("no error in:\n{source}") };
        let short = |error: &String| {
            let (line, rest) = error.strip_prefix("game.asm:").unwrap().split_once(": error: ").unwrap();
            let line = line.parse::<usize>().unwrap() - PROLOGUE2.lines().count();
            format!("{line}: {}", rest.replacen("\n  fix: ", " / ", 1))
        };
        assert_eq!(errors.iter().map(short).collect::<Vec<_>>(), [*expected], "\n{source}");
    }
}

#[test]
fn every_opcode_assembles_from_its_own_disassembly() {
    let mut count = 0;
    for op in isa::ops() {
        // Registers and the four bytes after them: the lowest, the highest and some between.
        for (register, number) in [(0u8, 0u32), (15, 0x00FF_FFFE), (4, 0x0012_3456), (9, 0x0080_7F02)] {
            let pick = |half| match half {
                Half::Zero => 0,
                Half::R(_) => register,
                Half::P(_) => register / 2,
                Half::Count => number as u8 % 16,
            };
            let mut encoded = vec![op.code, pick(op.form.regs.0) << 4 | pick(op.form.regs.1)];
            match op.form.tail {
                Tail::None => {}
                Tail::Word | Tail::Offset => encoded.extend((number as u16).to_le_bytes()),
                Tail::Count => encoded.extend([number as u8 % 32, 0]),
                Tail::Reg(half) => encoded.extend([pick(half), 0]),
                // `$FFFFFE` would be a byte of a register for some.
                Tail::Address => encoded.extend((number % 0xFF_0000).to_le_bytes()),
                Tail::Long => encoded.extend(number.to_le_bytes()),
                Tail::Float => encoded.extend((number as f32 / 64.0).to_le_bytes()),
            }
            assert_eq!(encoded.len(), usize::from(op.size()));
            let mut padded = [0; 6];
            padded[..encoded.len()].copy_from_slice(&encoded);
            let text = isa::disassemble(padded).unwrap();
            assert_eq!(bytes(&text)[..encoded.len()], encoded, "{text}");
            count += 1;
        }
    }
    assert_eq!(count, 123 * 4);
}

/// A number too large for its place is an error for every instruction with one, never a cut.
#[test]
fn no_opcode_takes_a_number_that_does_not_fit() {
    let mut count = 0;
    for op in isa::ops().filter(|op| !matches!(op.form.tail, Tail::None | Tail::Reg(_)) || op.form.syntax.contains('#'))
    {
        let number = if op.form.tail == Tail::Float {
            "9".repeat(18) + " * 999999999999.0 * 999999999999.0"
        } else {
            "$1_0000_0000".into()
        };
        let parts = op.form.syntax.split(", ").map(|part| match part.as_bytes()[0] {
            b'#' => format!("#{number}"),
            b'[' if part.contains("+n") => format!("[p1+{number}]"),
            b'[' if part.contains("addr") => format!("[{number}]"),
            b'[' => "[p1]".into(),
            b'r' => "r1".into(),
            b'p' => "p1".into(),
            _ => number.clone(),
        });
        let text = format!("{} {}", op.name, parts.collect::<Vec<_>>().join(", "));
        assert!(fragment(&text).is_err(), "`{text}` assembles");
        count += 1;
    }
    assert!(count > 40, "only {count} were tried");
}

/// Written out by hand from the tables in docs/2.
#[test]
fn hello_world_matches_the_cartridge_made_by_hand() {
    let code = |name: &str, syntax: &str| {
        isa::ops().find(|op| op.name == name && op.form.syntax == syntax).unwrap_or_else(|| panic!("{name}")).code
    };
    let mut expected = vec![0; 0x80];
    expected[..0x14].copy_from_slice(b"\x80\0\0\0\0\0\0\0SLIM\x02\xCC\0\0\0\0\0\0");
    expected[0x14..0x18].copy_from_slice(&[0, 0, 0x80, 0]);
    expected[0x18..0x1D].copy_from_slice(b"hello");
    expected[0x20..0x25].copy_from_slice(b"Hello");
    let instructions: [&[u8]; 11] = [
        &[code("movp", "pD, #nnnn"), 0x00, 0xB2, 0, 0, 0], // $80 start: movp p0, #message
        &[code("call", "addr"), 0x00, 0x94, 0, 0, 0],      // $86        call print
        &[code("vsync", ""), 0x00],                        // $8C @loop: vsync
        &[code("jmp", "addr"), 0x00, 0x8C, 0, 0, 0],       // $8E        jmp  @loop
        &[code("ldb", "rD, [pP]"), 0x20],                  // $94 print: ldb  r2, [p0]
        &[code("test", "rD, rS"), 0x22],                   // $96        test r2, r2
        &[code("jeq", "addr"), 0x00, 0xB0, 0, 0, 0],       // $98        jeq  @done
        &[code("stw", "[addr], rS"), 0x02, 0x0C, 0, 0xFF, 0], // $9E     stw  [LOG], r2
        &[code("addp", "pD, #nnnn"), 0x00, 1, 0, 0, 0],    // $A4        addp p0, #1
        &[code("jmp", "addr"), 0x00, 0x94, 0, 0, 0],       // $AA        jmp  print
        &[code("ret", ""), 0x00],                          // $B0 @done: ret
    ];
    expected.extend(instructions.concat());
    expected.extend(b"Hello from Game Slime 2!\0");
    let output = build_with(include_str!("../../../games/2/hello.asm"), &[]).unwrap();
    assert_eq!(output.rom[..expected.len()], expected);
}

#[test]
fn data() {
    for (source, expected) in [
        (".byte 1, -1, \"AB\"", &[1, 0xFF, b'A', b'B'][..]),
        (".word 1, -2, $FFFF", &[1, 0, 0xFE, 0xFF, 0xFF, 0xFF]),
        (".long 1, -2, $12345678", &[1, 0, 0, 0, 0xFE, 0xFF, 0xFF, 0xFF, 0x78, 0x56, 0x34, 0x12]),
        // 1.0 is $3F800000, -0.5 is $BF000000 and 0.1 rounds to $3DCCCCCD.
        (".float 1, -0.5, 0.1", &[0, 0, 0x80, 0x3F, 0, 0, 0, 0xBF, 0xCD, 0xCC, 0xCC, 0x3D]),
        ("X = 1 / 2.0\n.float X * 2, 1 / 2", &[0, 0, 0x80, 0x3F, 0, 0, 0, 0]),
        (".fill 3, 7", &[7, 7, 7]),
        ("here: .long here, here + 2", &[0x86, 0, 0, 0, 0x88, 0, 0, 0]),
        (".word lo($12345678), hi($12345678)", &[0x78, 0x56, 0x34, 0x12]),
        (".word lo(there), hi(there)\nthere:", &[0x8A, 0, 0, 0]),
    ] {
        assert_eq!(bytes(source)[..expected.len()], *expected, "{source}");
    }
}

#[test]
fn words_code_and_large_variables_are_aligned() {
    // The label is after the added byte.
    assert_eq!(
        bytes(".byte 1\nhere: .word 2\n.byte 3\nthere: .long here, there")[..14],
        [1, 0, 2, 0, 3, 0, 0x88, 0, 0, 0, 0x8C, 0, 0, 0]
    );
    assert_eq!(bytes(".byte 1\n.byte 2\n.byte 3\n.fill 1, 4\nnop")[..4], [1, 2, 3, 4]);
    let output = fragment(".var a, 1\n.var b, 1\n.var c, 1\n.var d, 2\n.var e, 3\n.byte 1").unwrap();
    let addresses: Vec<u32> = output.map.variables.iter().map(|variable| variable.0 - RAM).collect();
    assert_eq!(addresses, [0, 1, 2, 4, 6]);
    // The stack limit is even, and so is the size of a cartridge, in fours.
    assert_eq!(output.rom[0x14..0x18], (RAM + 10).to_le_bytes());
    assert_eq!(output.rom.len(), 0x88);
}

#[test]
fn a_program_runs() {
    let machine = run("
        .var  total, 4
        .var  letters, 3
start:  movp  p7, #numbers
        movp  p0, #0
        mov   r8, #0
@next:  ldp   p1, [p7]
        addp  p0, p1
        addp  p7, #4
        add   r8, #1
        cmp   r8, #(numbers_end - numbers) / 4
        jne   @next
        stp   [total], p0
        ldb   r0, [p7-4]
        stb   [letters + 1], r0
        movf  p2, #2.5
        mulf  p2, #HALF
        brk
HALF = 1 / 2.0
odd:    .byte 1
numbers: .long 100_000, -1, 70_000
numbers_end:
");
    assert_eq!(machine.cpu.r[4..6], [0, 0x3FA0], "2.5 / 2 is 1.25, $3FA00000");
    let bytes: Vec<u8> = (RAM..RAM + 7).map(|address| machine.peek(address).unwrap()).collect();
    assert_eq!(bytes, [0x0F, 0x98, 0x02, 0, 0, 0x70, 0]); // 169,999 and the low byte of 70,000
}

#[test]
fn what_a_game_uses() {
    let program = ".console 2\n.title \"T\"\n.id \"t\"\n.reset start\nstart: brk\n";
    let feature = |source: &str| build_with(source, &[]).unwrap().rom[0x40];
    assert_eq!(feature(program), 0);
    assert_eq!(feature(&format!("{program}.sticks")), 1);
    assert_eq!(feature(&format!("{program}.link")), 2);
    assert_eq!(feature(&format!("{program}.link\n.sticks")), 3);
    check(&[
        (".sticks\n.sticks", "2: `.sticks` is already given at game.asm:6 / remove one of them"),
        (".sticks 1", "1: did not expect `1` here / remove it, or put it on its own line"),
    ]);
}

#[test]
fn hello_world_runs() {
    let output = build_with(include_str!("../../../games/2/hello.asm"), &[]).unwrap();
    let mut machine = Machine::new(Cart::load(output.rom).unwrap());
    machine.run_frames(2).unwrap();
    assert_eq!(machine.log(), b"Hello from Game Slime 2!");
}

#[test]
fn a_stop_is_described_past_the_first_16_kilobytes() {
    let source =
        ".console 2\n.title \"T\"\n.id \"t\"\n.reset start\nstart: jmp far\n.fill 100_000\nfar: nop\n@bad: brk";
    let output = build_with(source, &[]).unwrap();
    let mut machine = Machine::new(Cart::load(output.rom).unwrap());
    let report = machine.run_frames(1).unwrap_err();
    let map = slime_asm::Map::parse(&output.map.to_string()).unwrap();
    assert_eq!(map.describe(0, report.cpu.pc).unwrap(), "far@bad, game.asm:8");
}

#[test]
fn words_from_the_first_console_are_translated() {
    check(&[
        (
            "ld r0, [LINE]",
            "1: there is no instruction or macro `ld` / use `ldw` for a word, `ldb` for a byte or `ldp` for a pair",
        ),
        ("movw p0, #1", "1: there is no instruction or macro `movw` / use `mov` for 16 bits, or `movp` for a pair"),
        ("movp w0, #1", "1: unknown register `w0` in `movp w0, #1` / pairs are p0-p7 on this console"),
        ("mov r16, #1", "1: unknown register `r16` in `mov r16, #1` / use r0-r15"),
        ("movp p8, #1", "1: unknown register `p8` in `movp p8, #1` / use p0-p7"),
        (
            ".bank 1",
            "1: there is no directive `.bank` / use one place for everything; there are no banks, and any code can use any label",
        ),
        (
            ".far x: nop",
            "1: there is no directive `.far` / use a plain label; there are no banks, and `call` reaches everything",
        ),
        ("x: .long bank(x)", "1: there are no banks on Game Slime 2 / use `x` itself"),
        ("copy_tiles x, to=tile(0)", "1: there is no instruction or macro `copy_tiles` / use `copy_asset`"),
    ]);
}

#[test]
fn operands() {
    check(&[
        ("add p0, #1", "1: `add` does not work as `add p0, #1` / `addp p0, #1`"),
        ("push p0", "1: `push` does not work as `push p0` / `pushp p0`"),
        ("ldw p0, [LINE]", "1: `ldw` does not work as `ldw p0, [LINE]` / `ldp p0, [LINE]`"),
        (
            "ldb r0, [r2]",
            "1: `r2` in `ldb r0, [r2]` is 16 bits, too small for an address / use a pair; r2 is half of `p1`",
        ),
        (
            "mov r0, #70_000",
            "1: 70000 does not fit in 16 bits in `mov r0, #70000` / use -32768 to 65535, or a pair: `movp p0, #70000`",
        ),
        ("x: mov r2, #x", "1: an address does not fit in 16 bits in `mov r2, #name` / use a pair: `movp p1, #name`"),
        (
            ".var x, 2\nadd r2, #x",
            "2: an address does not fit in 16 bits in `add r2, #name` / use a pair: `addp p1, #name`",
        ),
        ("x: .word x", "1: an address does not fit in a word / use `.long`"),
        (
            "movp p0, #$1_0000_0000",
            "1: the value is 4294967296, which does not fit in 32 bits / use -2147483648 to 4294967295",
        ),
        ("ldw r0, [p0+40_000]", "1: the offset is 40000 / use -32768 to 32767"),
        ("shl r0, #16", "1: the shift count is 16 / use 0 to 15"),
        ("shlp p0, #32", "1: the shift count is 32 / use 0 to 31"),
        ("ldw r0, [$1000000]", "1: the address is 16777216 / use $000000 to $FFFFFF"),
        ("ldw r0, [$800001]", "1: $800001 is odd, but `ldw` needs an even address / use `ldb` for each byte"),
        ("stp [$800001], p0", "1: $800001 is odd, but `stp` needs an even address / use `stb` for each byte"),
        ("x: jmp x + 1", "1: $000087 is odd, but code is at even addresses / use the label of some code"),
        ("ldb r0, [LINE]", "1: `ldb` uses one byte, but the hardware's registers are whole words / use `ldw`"),
        ("stb [LOG], r0", "1: `stb` uses one byte, but the hardware's registers are whole words / use `stw`"),
        (
            "x: stw [x], r0",
            "1: this writes to ROM, which cannot change / reserve work RAM with `.var`, and write there",
        ),
        (".var big, 524_289", "1: the size is 524289 / use 1 to 524288"),
        (
            ".var big, 524_288\n.var x, 1",
            "2: the variables need 1 bytes more than work RAM has / make them smaller; all of them together must fit in 524,288 bytes",
        ),
        (
            ".fill 8_000_000\n.fill 400_000",
            "2: the cartridge is full: this goes 11526 bytes past the end of 8 MB / make its data smaller",
        ),
    ]);
}

#[test]
fn floating_point() {
    let whole = "leave out the decimal point, or use a floating-point instruction such as `movf`, or `.float`";
    let cases = [
        ("movp p0, #1.5", format!("1: 1.5 has a decimal point, but a whole number is needed here / {whole}")),
        ("X = 2.0\n.word X", format!("2: 2.0 has a decimal point, but a whole number is needed here / {whole}")),
        (".float 1.5 % 2", "1: `%` only works on whole numbers / use `+`, `-`, `*` or `/`".into()),
        (".float ~1.5", "1: `~` only works on whole numbers / leave out the decimal point".into()),
        (".float 1.5 / 0", "1: this divides by 0 / check the value after the operator".into()),
        (
            "x: movf p0, #x",
            "1: a label has no place in a floating-point number / use the label where an address is needed".into(),
        ),
    ];
    for (source, expected) in &cases {
        check(&[(source, expected)]);
    }
}

#[test]
fn choosing_the_console() {
    let program = "\n.title \"T\"\n.id \"t\"\n.reset x\nx: nop\n";
    let first = |source: &str| match build_with(source, &[("other.asm", b".console 2".to_vec())]) {
        Ok(output) => format!("format {}", output.rom[0x0C]),
        Err(errors) => errors[0].clone(),
    };
    assert_eq!(first(&format!("; a comment\n\n .console 2 ; this one{program}")), "format 2");
    assert_eq!(first(&format!(".console 1{program}")), "format 1");
    assert_eq!(first(program), "format 1");
    let number = "`.console` needs the number of a console\n  fix: write `.console 1`, `.console 2` or `.console 3`";
    assert_eq!(first(&format!(".console 3{program}")), "format 3");
    assert_eq!(first(&format!(".console 4{program}")), format!("game.asm:1: error: {number}"));
    assert_eq!(first(&format!(".console{program}")), format!("game.asm:1: error: {number}"));
    let place = "`.console` is not the first line of the program\n  fix: move it to the top of the file that the assembler starts with";
    assert_eq!(first(&format!("{program}.console 2")), format!("game.asm:6: error: {place}"));
    assert_eq!(first(&format!(".console 2{program}.console 2")), format!("game.asm:6: error: {place}"));
    assert!(first(&format!(".console 2{program}.include \"other.asm\"")).contains(place));
}
