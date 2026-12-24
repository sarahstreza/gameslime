//! Broken source gives errors, never a crash.

mod common;
use common::{PROLOGUE2, build_with, png, wav};

const PROGRAMS: [&str; 3] = [
    include_str!("../../../docs/ASM.md"),
    include_str!("../../../docs/SPEC.md"),
    include_str!("../../../games/hello.asm"),
];

/// The same for Game Slime 2. Most examples there are fragments, which need its first line.
const PROGRAMS2: [&str; 2] = [include_str!("../../../docs/2/ASM.md"), include_str!("../../../docs/2/ISA.md")];

fn examples(text: &str) -> impl Iterator<Item = &str> {
    text.split("```asm\n").skip(1).map(|example| example.split("```").next().unwrap())
}

#[test]
fn deleting_or_replacing_any_character_never_crashes() {
    let files = [("cave.png", png(8, &[[255, 0, 0, 255]; 64])), ("jump.wav", wav(8000, &[128; 5]))];
    let mut examples: Vec<String> = PROGRAMS[..2].iter().flat_map(|text| examples(text)).map(String::from).collect();
    examples.push(PROGRAMS[2].into());
    for example in PROGRAMS2.iter().flat_map(|text| self::examples(text)) {
        let complete = example.contains(".console");
        examples.push(if complete { example.into() } else { format!("{PROLOGUE2}{example}") });
    }
    let (mut good, mut bad) = (0, 0);
    // Each thread takes every fourth example.
    let counts = std::thread::scope(|scope| {
        let work = |first: usize| {
            let (examples, files) = (&examples, &files);
            move || {
                let (mut good, mut bad) = (0, 0);
                for example in examples.iter().skip(first).step_by(4) {
                    for (i, (at, c)) in example.char_indices().enumerate() {
                        let replacement = ["", "(", ",", "0", "@", "\"", "\n", "-"][i % 8];
                        let damaged = format!("{}{replacement}{}", &example[..at], &example[at + c.len_utf8()..]);
                        match build_with(&damaged, files) {
                            Ok(_) => good += 1,
                            Err(errors) => {
                                assert!(
                                    errors
                                        .iter()
                                        .all(|error| error.contains(" error: ") && error.contains("\n  fix: ")),
                                    "{errors:?}"
                                );
                                bad += 1;
                            }
                        }
                    }
                }
                (good, bad)
            }
        };
        let threads: Vec<_> = (0..4).map(|first| scope.spawn(work(first))).collect();
        threads.into_iter().map(|thread| thread.join().unwrap()).collect::<Vec<_>>()
    });
    for (g, b) in counts {
        good += g;
        bad += b;
    }
    assert!(good > 100 && bad > 5000, "{good} good, {bad} bad");
}
