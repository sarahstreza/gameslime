//! What each part of the language assembles to.

mod common;
use common::{PROLOGUE_SIZE, build_with, bytes, fragment_with};
use slime_core::{Cart, Machine};

const START: u16 = 0x40 + PROLOGUE_SIZE as u16;

fn word(rom: &[u8], at: usize) -> u16 {
    u16::from_le_bytes([rom[at], rom[at + 1]])
}

/// The debug log after running a complete program for a few frames.
fn log(source: &str) -> String {
    let output = build_with(source, &[]).unwrap_or_else(|errors| panic!("{}", errors.join("\n")));
    let mut machine = Machine::new(Cart::load(output.rom).unwrap());
    machine.run_frames(3).unwrap_or_else(|report| panic!("{report}"));
    String::from_utf8_lossy(machine.log()).into()
}

#[test]
fn data() {
    assert_eq!(
        bytes(".byte 1, -1, $7F, %101, 'A', \"Hi\\n\", \"é\"", 10),
        [1, 255, 127, 5, 65, 72, 105, 10, 0xC3, 0xA9]
    );
    assert_eq!(bytes(".word 1, -2, $1234", 6), [1, 0, 0xFE, 0xFF, 0x34, 0x12]);
    assert_eq!(bytes("N = 2\n.fill N + 1, 7\n.fill 2\n.byte 9", 6), [7, 7, 7, 0, 0, 9]);
}

#[test]
fn labels() {
    let here = START.to_le_bytes();
    assert_eq!(bytes("a: .word a, a + 1, b - a\nb:", 6), [here[0], 0, here[0] + 1, 0, 6, 0]);
    assert_eq!(bytes("a: .byte lo(a + $100), hi(a + $100)", 2), [here[0], 1]);
    // The distance between two labels is a plain number, so it fits in a byte.
    assert_eq!(bytes("a: mov r0, #(b - a) * 2\nb:", 3), [0x11, 0, 6]);
    // Each @x belongs to the label above it.
    assert_eq!(bytes("a: .byte 0\n@x: .word @x\nb:\n@x: .word @x", 5), [0, here[0] + 1, 0, here[0] + 3, 0]);
}

#[test]
fn constants_can_come_later_and_use_variables() {
    assert_eq!(
        bytes(".word END, SIZE\nEND = things + SIZE\nSIZE = sizeof(things)\n.var other, 3\n.var things, 5", 4),
        [8, 0x80, 5, 0]
    );
}

#[test]
fn variables_set_the_stack_limit() {
    assert_eq!(word(&fragment_with("", &[]).unwrap().rom, 6), 0x8000);
    assert_eq!(word(&fragment_with(".var a, 2\n.bank 1\n.var b, $100", &[]).unwrap().rom, 6), 0x8102);
    assert_eq!(word(&fragment_with(".var a, $7000", &[]).unwrap().rom, 6), 0xF000);
}

#[test]
fn banks_continue_where_they_left_off() {
    let source = ".byte 1\n.bank 2\nx: .byte 2\n.bank 0\n.byte 3\n.bank 2\n.byte 4\n.word x";
    let rom = fragment_with(source, &[]).unwrap().rom;
    assert_eq!(rom.len(), 3 * 0x4000);
    assert_eq!(rom[0x0D], 2);
    assert_eq!(rom[START as usize..][..3], [1, 3, 0]);
    assert_eq!(rom[2 * 0x4000..][..5], [2, 4, 0x00, 0x40, 0]);
}

#[test]
fn a_bank_can_be_exactly_full() {
    let rom = fragment_with(&format!(".fill {}, 7\n.bank 1\n.fill 16384, 8", 0x4000 - START), &[]).unwrap().rom;
    assert_eq!((rom[0x3FFF], rom[0x4000], rom[0x7FFF]), (7, 8, 8));
}

#[test]
fn macro_arguments() {
    let define = ".macro m a, b=2\n.byte \\a * 10, \\b\n.endm\n";
    assert_eq!(bytes(&format!("{define}m 1 + 1\nm b=5, a=3\nm 4, 6"), 6), [20, 2, 30, 5, 40, 6]);
    // Operands and strings can be arguments too.
    let define = ".macro m to, from, text\nld \\to, \\from\n.byte \\text\n.endm\n";
    assert_eq!(bytes(&format!("{define}m r2, [w3], \"ab\""), 4), [0x13, 0x23, b'a', b'b']);
}

#[test]
fn macros_keep_their_local_labels_apart() {
    let source = ".macro skip to\njmp @here\n@here: jmp \\to\n.endm\n.macro two to\nskip \\to\nskip @here\n@here:\n.endm\na: two @here\n@here: nop";
    let at = |offset: u16| (START + offset).to_le_bytes();
    let jumps = [3, 12, 9, 12].map(|offset| [0xA0, at(offset)[0], at(offset)[1]]).concat();
    assert_eq!(bytes(source, 13), [jumps, vec![0x01]].concat());
}

#[test]
fn includes_carry_the_bank_in_and_out() {
    let files =
        [("a.asm", b".byte 1\n.include \"dir/b.asm\"\n.byte 3".to_vec()), ("dir/b.asm", b".byte 2\n.bank 1".to_vec())];
    let rom = fragment_with(".include \"a.asm\"\n.byte 4", &files).unwrap().rom;
    assert_eq!(rom[START as usize..][..3], [1, 2, 0]);
    assert_eq!(rom[0x4000..0x4003], [3, 4, 0]);
}

#[test]
fn the_map_names_labels_variables_and_lines() {
    let source = "a: nop\n@x: movw w0, #1\n.bank 1\n.far f: retf\n.var pair, 2\n.var lives, 1";
    let map = fragment_with(source, &[]).unwrap().map;
    assert_eq!(map.describe(0, START.into()).unwrap(), "a, game.asm:5");
    assert_eq!(map.describe(1, u32::from(START) + 2).unwrap(), "a@x+1, game.asm:6");
    assert_eq!(map.describe(1, 0x4000).unwrap(), "f, game.asm:8");
    assert_eq!(map.variables, [(0x8000, 2, "pair".into()), (0x8002, 1, "lives".into())]);
}

#[test]
fn far_routines_and_tables_run() {
    let source = r#"
        .title "Far"
        .id    "far"
        .reset start
start:  movw w0, #greeting
        callf print
        mov  r4, #0
@next:  mov  r0, r4
        call pick
        add  r4, #1
        cmp  r4, #2
        jne  @next
        brk_free
loop:   vsync
        jmp  loop
greeting: .byte "Hi ", 0

        .macro brk_free
        nop
        .endm

; In: r0 = which routine to call.
pick:   pushw w2
        pushw w3
        ext  w1, r0
        movw w2, w1
        addw w2, w1
        addw w2, w1
        addw w2, #table
        ld   r6, [w2+2]
        ldw  w2, [w2]
        callf r6, w2
        popw w3
        popw w2
        ret
table:  .word faraddr(one)
        .byte bank(one)
        .word faraddr(two)
        .byte bank(two)

        .bank 1
        .fill 5
.far print:
@loop:  ld   r2, [w0]
        test r2, r2
        jeq  @done
        st   [LOG], r2
        addw w0, #1
        jmp  @loop
@done:  retf
.far one:
        mov  r0, #'1'
        st   [LOG], r0
        retf
        .bank 3
.far two:
        mov  r0, #'2'
        st   [LOG], r0
        ld   r0, [ROM_BANK]
        add  r0, #'0'
        st   [LOG], r0
        retf
"#;
    // A macro must be defined before it is used, so move the use after it.
    let source = source.replace("        brk_free\nloop:", "loop:");
    assert_eq!(log(&source), "Hi 123");
}
