//! What scripts work out, with results written by hand or worked out here with wider numbers.

mod common;

use common::{Game, project, room, run};

/// The value of an expression.
fn value(expression: &str) -> f64 {
    run("  variable result = 0\n", &format!("result = {expression}")).shared("result")
}

/// The values of many expressions, from one game.
fn values(expressions: &[String]) -> Vec<i32> {
    // An object can have 64 variables and the game 200.
    expressions
        .chunks(150)
        .flat_map(|expressions| {
            let variables: String = (0..expressions.len()).map(|i| format!("  variable v{i} = 0\n")).collect();
            let lines: String =
                expressions.iter().enumerate().map(|(i, expression)| format!("v{i} = {expression}\n")).collect();
            let mut game = run(&variables, &lines);
            game.play(10, 0); // long scripts take more than a frame
            (0..expressions.len()).map(|i| game.parts(game.address(&format!("shared_v{i}")))).collect::<Vec<_>>()
        })
        .collect()
}

#[test]
fn works_out_expressions_in_the_usual_order() {
    for (expression, expected) in [
        ("1 + 2 * 3", 7.0),
        ("(1 + 2) * 3", 9.0),
        ("10 - 3 - 2", 5.0),
        ("-3 + 1", -2.0),
        ("7 / 2", 3.5),
        ("2 > 1 and 3 > 4 or 1 == 1", 1.0),
        ("not 1 == 2", 1.0),
        ("true", 1.0),
        ("0.5 + 0.25", 0.75),
    ] {
        assert_eq!(value(expression), expected, "{expression}");
    }
}

/// Numbers that are easy to get wrong, and some without a pattern.
fn samples() -> Vec<i32> {
    let mut samples = vec![0, 1, -1, 255, 256, -256, 257, 128, -128, 0x7F_FFFF, -0x80_0000, 0x1_0000, 65280, -65281];
    let mut random = 12_345_u32;
    for bits in [8, 10, 12, 16, 20, 23] {
        random = random.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        let size = (random >> (32 - bits)) as i32;
        samples.extend([size, -size]);
    }
    samples
}

/// A 24-bit number from a larger one, as the engine keeps it.
fn wrap(parts: i64) -> i32 {
    ((parts << 40) >> 40) as i32
}

/// Every pair of samples, set at run time so that nothing is worked out in advance.
fn check_pairs(operator: &str, skip_zero: bool, expected: impl Fn(i64, i64) -> i32) {
    let samples = samples();
    let count = samples.len();
    // `a` and `b` are written to memory before each call of the script.
    let script = format!("    on update\n      result = a {operator} b\n      ran += 1\n");
    let text = project(
        "  variable a = 0\n  variable b = 1\n  variable result = 0\n  variable ran = 0\n",
        &format!("object Thing\n  script\n{script}{}", room(&[], "  place Thing 8 8\n")),
    );
    let mut game = Game::new(&text);
    let addresses = ["a", "b", "result"].map(|name| game.address(&format!("shared_{name}")));
    for i in 0..count {
        for j in 0..count {
            let (a, b) = (samples[i], samples[j]);
            if skip_zero && b == 0 {
                continue;
            }
            for (address, parts) in [(addresses[0], a), (addresses[1], b)] {
                for (offset, byte) in (0..).zip(&parts.to_le_bytes()[..3]) {
                    game.machine.poke(address + offset, *byte);
                }
            }
            let ran = game.shared("ran");
            while game.shared("ran") == ran {
                game.play(1, 0);
            }
            assert_eq!(
                game.parts(addresses[2]),
                expected(i64::from(a), i64::from(b)),
                "{a} {operator} {b}, in 1/256ths"
            );
        }
    }
}

#[test]
fn adds() {
    check_pairs("+", false, |a, b| wrap(a + b));
}

#[test]
fn subtracts() {
    check_pairs("-", false, |a, b| wrap(a - b));
}

#[test]
fn multiplies() {
    check_pairs("*", false, |a, b| wrap(a * b / 256));
}

#[test]
fn divides() {
    check_pairs("/", true, |a, b| wrap(a * 256 / b));
}

#[test]
fn finds_remainders() {
    check_pairs("%", true, |a, b| wrap(a.rem_euclid(b)));
}

#[test]
fn compares() {
    for (operator, holds) in [
        ("<", (|a, b| a < b) as fn(i64, i64) -> bool),
        ("<=", |a, b| a <= b),
        (">", |a, b| a > b),
        (">=", |a, b| a >= b),
        ("==", |a, b| a == b),
        ("!=", |a, b| a != b),
    ] {
        // What does not fit in 24 bits is not defined for the machine's flags, but these all fit.
        check_pairs(operator, false, |a, b| i32::from(holds(a, b)) * 256);
    }
}

/// Constants take shorter paths, so check them against the same answers.
#[test]
fn constants_give_the_same_answers() {
    let numbers = ["0", "1", "-1", "2.5", "-0.25", "100", "-300.75", "32767.99", "-32768"];
    let read = |text: &str| (text.parse::<f64>().unwrap() * 256.0).round() as i64;
    let mut expressions = Vec::new();
    let mut expected = Vec::new();
    for a in numbers {
        for b in numbers {
            let (x, y) = (read(a), read(b));
            for (operator, result) in [
                ("+", x + y),
                ("-", x - y),
                ("<", i64::from(x < y) * 256),
                ("<=", i64::from(x <= y) * 256),
                (">", i64::from(x > y) * 256),
                (">=", i64::from(x >= y) * 256),
                ("==", i64::from(x == y) * 256),
                ("!=", i64::from(x != y) * 256),
            ] {
                // `random(1)` is always 0, and hides the value from the compiler.
                expressions.push(format!("(random(1) + {a}) {operator} {b}"));
                expected.push(wrap(result));
            }
        }
    }
    let found = values(&expressions);
    for ((expression, found), expected) in expressions.iter().zip(found).zip(expected) {
        assert_eq!(found, expected, "{expression}");
    }
}

#[test]
fn calls_give_values() {
    for (expression, expected) in [
        ("abs(-3.5)", 3.5),
        ("abs(2)", 2.0),
        ("sign(-9)", -1.0),
        ("sign(0)", 0.0),
        ("sign(0.25)", 1.0),
        ("whole(2.75)", 2.0),
        ("whole(-0.25)", -1.0),
        ("min(3, -2.5)", -2.5),
        ("min(-3, 2)", -3.0),
        ("max(3, -2.5)", 3.0),
        ("max(-300, 2.5)", 2.5),
        ("random(1)", 0.0),
        ("random(0)", 0.0),
        ("random(-5)", 0.0),
        ("count(Thing)", 1.0),
        ("held(A)", 0.0),
        ("-7 % 3", 2.0),
    ] {
        assert_eq!(value(expression), expected, "{expression}");
    }
}

#[test]
fn random_numbers_stay_below_their_limit() {
    for limit in [2.0, 6.0, 255.0, 256.0, 1000.0, 32767.0] {
        let game = run(
            "  variable least = 32767\n  variable most = 0\n",
            &format!("repeat 60\n  n = random({limit})\n  least = min(least, n)\n  most = max(most, n)"),
        );
        let (least, most) = (game.shared("least"), game.shared("most"));
        assert!(least >= 0.0 && least < most && most < limit, "{limit}: {least} to {most}");
        assert!(most > limit * 0.45, "{limit}: {most}");
    }
}

#[test]
fn chooses_and_repeats() {
    let game = run(
        "  variable path = 0\n  variable total = 0\n  variable left = 10\n  variable inner = 0\n",
        "n = 5
if n < 3
  path = 1
else if n < 6
  path = 2
else if n < 9
  path = 3
else
  path = 4
repeat 4
  total += 2
  repeat 3
    inner += 1
repeat 0
  total = 100
repeat -2
  total = 100
while left > 4
  left -= 1.5",
    );
    assert_eq!(game.shared("path"), 2.0);
    assert_eq!(game.shared("total"), 8.0);
    assert_eq!(game.shared("inner"), 12.0);
    assert_eq!(game.shared("left"), 4.0);
}

#[test]
fn one_side_of_and_or_can_decide() {
    // Dividing by 0 would stop the machine.
    let game = run(
        "  variable yes = 0\n",
        "n = random(1)\nif n != 0 and 5 / n > 1\n  yes = 1\nif n == 0 or 5 / n > 1\n  yes += 2\nif not (n == 0 and n == 1)\n  yes += 4",
    );
    assert_eq!(game.shared("yes"), 6.0);
}

#[test]
fn stop_leaves_from_inside_loops() {
    let object = "object Thing
  script
    on start
      find()
      after = 1
    to find
      repeat 5
        repeat 5
          rounds += 1
          if rounds == 7
            stop
      rounds = 100
";
    let text = project(
        "  variable rounds = 0\n  variable after = 0\n",
        &format!("{object}{}", room(&[], "  place Thing 8 8\n")),
    );
    let game = Game::new(&text);
    assert_eq!((game.shared("rounds"), game.shared("after")), (7.0, 1.0));
}

#[test]
fn dividing_by_zero_stops_on_the_scripts_line() {
    let text = project(
        "  variable n = 0\n",
        &format!(
            "object Thing\n  script\n    on update\n      n = 1\n      n = 5 / (n - 1)\n{}",
            room(&[], "  place Thing 8 8\n")
        ),
    );
    let line = text.lines().position(|line| line.contains("5 /")).unwrap() + 1;
    let output = common::try_build(&text).unwrap();
    let mut machine = slime_core::Machine::new(slime_core::Cart::load(output.rom).unwrap());
    let report = machine.run_frames(5).unwrap_err();
    assert_eq!(report.reason, slime_core::Stop::DivideByZero);
    let at = output.map.describe(report.cpu.bank, report.cpu.pc).unwrap();
    assert!(at.ends_with(&format!(", test.maker:{line}")), "{at}");
    assert!(at.starts_with("script_Thing__on_update"), "{at}");
}

#[test]
fn writes_text_and_numbers() {
    let game = run(
        "",
        "write(0, 0, \"Hi! \", -12.5, \"/\", 32767)
write(12, 1, \"CLIPPED\")
write(3, 15, -32768)
write(0, 2, 12345)
write(0, 2, 7)
write(16, 3, \"NO\")
write(0, 16, \"NO\")
write(-1, 3, \"NO\")
n = 2
write(n, n + 1, n * 1.5, \" LEFT\")",
    );
    assert_eq!(game.text(0), "HI! -13/32767");
    assert_eq!(game.text(1), "            CLIP");
    assert_eq!(game.text(2), "7");
    assert_eq!(game.text(3), "  3 LEFT");
    assert_eq!(game.text(15), "   -32768");
    assert_eq!(run("", "write(0, 0, \"A\")\nclear_text()").text(0), "");
}

/// The assembly for the player to read builds the same cartridge.
#[test]
fn the_assembly_stands_alone() {
    let output = common::try_build(include_str!("../../../games/meadow.maker")).unwrap();
    assert!(output.assembly.starts_with(slime_maker::ASSEMBLY_START));
    let again = slime_asm::assemble("a.asm", &|_| Ok(output.assembly.clone().into_bytes())).unwrap();
    assert_eq!(again.rom, output.rom);
}
