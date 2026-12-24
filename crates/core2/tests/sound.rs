//! Sound, compared with what docs/2/SPEC.md says each sample should be: first with values worked
//! out by hand, then with a second implementation of the whole unit in `common/sound.rs`.

mod common;
#[path = "common/sound.rs"]
mod reference;

use common::{boot, get, poke, rom, set, set_long, try_set, try_set_long};
use reference::Reference;
use slime_core2::{Machine, SoundError, Stop, tables};

const SYNTH0: u32 = 0xFF_0300;
const SAMPLE0: u32 = 0xFF_0500;
const MASTER_LEFT: u32 = 0xFF_0600;
const ECHO_DELAY: u32 = 0xFF_0604;
const ECHO_FEEDBACK: u32 = 0xFF_0606;
const ECHO_DAMP: u32 = 0xFF_0608;
const ECHO_LEFT: u32 = 0xFF_060A;
/// Offsets in a synth channel.
const GATE: u32 = 0;
const PITCH: u32 = 2;
const INSTRUMENT: u32 = 4;
const LEFT: u32 = 8;
const RIGHT: u32 = 10;
const ECHO: u32 = 12;
const TIMBRE: u32 = 14;
const PLAYING: u32 = 16;
/// Where tests keep an instrument, its custom wave and samples.
const RECORD: u32 = 0x80_2000;
const CUSTOM: u32 = 0x80_2100;
const SOUNDS: u32 = 0x80_3000;
const NO_LOOP: u32 = 0xFFFF_FFFF;

fn machine() -> Machine {
    let mut m = boot(rom(&[]));
    m.take_samples();
    m
}

fn bytes(words: &[u16]) -> Vec<u8> {
    words.iter().flat_map(|word| word.to_le_bytes()).collect()
}

/// Do nothing for some lines, and return what is heard.
fn listen(m: &mut Machine, lines: usize) -> Vec<[i16; 2]> {
    // `jmp` to itself.
    poke(m, 0x87_0100, &[0xC0, 0, 0x00, 0x01, 0x87, 0]);
    m.cpu.pc = 0x87_0100;
    m.take_samples();
    for _ in 0..lines {
        let line = m.line();
        while m.line() == line {
            m.step().unwrap();
        }
    }
    m.take_samples()
}

/// The left side of the next samples, starting with a line that makes three.
fn left(m: &mut Machine, count: usize) -> Vec<i16> {
    let samples = listen(m, count.div_ceil(5) * 2);
    samples.iter().take(count).map(|sample| sample[0]).collect()
}

/// Make the next line one with an even number.
fn align(m: &mut Machine) {
    if m.line().is_multiple_of(2) {
        listen(m, 1);
    }
}

/// An instrument from its operators' ten words, each. Missing ones are silent.
fn instrument(connection: u16, feedback: u16, operators: &[[u16; 10]]) -> Vec<u8> {
    let mut words = vec![connection, feedback, CUSTOM as u16, (CUSTOM >> 16) as u16];
    words.extend(operators.iter().flatten());
    words.resize(44, 0);
    bytes(&words)
}

/// An operator with this wave that is at full volume from its first sample until it is let go.
const fn steady(wave: u16) -> [u16; 10] {
    [wave, 128, 256, 0, 255, 0, 0, 255, 0, 0]
}

/// Start an instrument on channel 0, at full volume on the left, for the next even line.
fn play(m: &mut Machine, record: &[u8], pitch: u16) {
    poke(m, RECORD, record);
    align(m);
    set_long(m, SYNTH0 + INSTRUMENT, RECORD);
    set(m, SYNTH0 + PITCH, pitch);
    set(m, SYNTH0 + LEFT, 256);
    set(m, SYNTH0 + GATE, 1);
}

const A440: u16 = 69 * 256;

/// Full volume: ±32,767 × 65,535 >> 16 is 32,766 and -32,767. Then × 256 >> 10, × 256 >> 8.
const HIGH: i16 = 8191;
const LOW: i16 = -8192;

/// The lengths of runs of equal samples.
fn runs(samples: &[i16]) -> Vec<(i16, usize)> {
    samples.chunk_by(|a, b| a == b).map(|run| (run[0], run.len())).collect()
}

#[test]
fn tables_match_their_formulas() {
    for (note, step) in (120..).zip(tables::OCTAVE_STEP) {
        let exact = 2f64.powi(32) * 440.0 * 2f64.powf(f64::from(note - 69) / 12.0) / 48_000.0;
        assert_eq!(f64::from(step), (exact + 0.5).floor(), "note {note}");
    }
    for (i, step) in (0..).zip(tables::FINE_STEP) {
        assert_eq!(f64::from(step), (65_536.0 * 2f64.powf(f64::from(i) / 3072.0) + 0.5).floor(), "{i}");
    }
    for (i, strength) in (0..).zip(tables::STRENGTH) {
        assert_eq!(f64::from(strength), (65_535.0 * 2f64.powf(-f64::from(i) / 64.0) + 0.5).floor(), "{i}");
    }
    for (i, sine) in (0..).zip(tables::QUARTER_SINE) {
        let exact = 32_767.0 * (std::f64::consts::TAU * f64::from(i) / 4096.0).sin();
        assert_eq!(f64::from(sine), (exact + 0.5).floor(), "{i}");
    }
}

#[test]
fn eight_hundred_samples_per_frame() {
    let mut m = machine();
    assert_eq!(m.line(), 0);
    for line in 1..=320 {
        let count = if line % 2 == 0 { 3 } else { 2 };
        assert_eq!(listen(&mut m, 1).len(), count, "line {line}");
    }
    assert_eq!(listen(&mut m, 320).len(), 800);
}

#[test]
fn a_square_wave_at_440_hz() {
    let mut m = machine();
    play(&mut m, &instrument(7, 0, &[steady(0)]), A440);
    // The step is 39,370,533, so half a cycle, 2^31, takes 54.5 samples.
    assert_eq!(runs(&left(&mut m, 220)), [(HIGH, 55), (LOW, 55), (HIGH, 54), (LOW, 55), (HIGH, 1)]);
    // Nothing on the right, whose volume is 0.
    assert!(listen(&mut m, 4).iter().all(|sample| sample[1] == 0));
    set(&mut m, SYNTH0 + RIGHT, 128);
    // Half of ±32,766: 32,766 × 128 >> 10.
    assert!(listen(&mut m, 4).iter().all(|sample| [4095, -4096].contains(&sample[1])));
}

#[test]
fn each_wave() {
    // Note 69 with a multiple of 16 makes a step of 39,370,533 × 16 = 629,928,528: 6.8 samples a cycle.
    let fast = |wave| [wave, 64, 4096, 0, 255, 0, 0, 255, 0, 0];
    let play = |wave| {
        let mut m = machine();
        poke(&mut m, CUSTOM, &(0..32).map(|i| i * 8).collect::<Vec<u8>>());
        play(&mut m, &instrument(7, 0, &[fast(wave)]), A440);
        left(&mut m, 5)
    };
    // The phases are 0, $258BF250, $4B17E4A0, $70A3D6F0 and $962FC940.
    // Pulse: a quarter is high, up to $3FFFFFFF.
    assert_eq!(play(0), [HIGH, HIGH, LOW, LOW, LOW]);
    // Triangle: t = p >> 15 is 0, 19,223, 38,447, 57,671 and 76,895, so -32,768, -13,545, 5,679,
    // 24,903 and 21,408. Times 65,535 >> 16, then >> 2.
    assert_eq!(play(1), [-8192, -3387, 1419, 6225, 5351]);
    // Saw: p >> 16 is 0, 9,611, 19,223, 28,835 and 38,447. Less 32,768 it is -32,768, -23,157,
    // -13,545, -3,933 and 5,679.
    assert_eq!(play(2), [-8192, -5790, -3387, -984, 1419]);
    // Sine: p >> 20 is 0, 600, 1,201, 1,802 and 2,402: 0, 26,077, 31,567, 12,074 and -16,932.
    assert_eq!(play(3), [0, 6519, 7891, 3018, -4233]);
    // Custom: p >> 27 is 0, 4, 9, 14 and 18: 0, 32, 72, 112 and 144, which is -112. Times 256.
    assert_eq!(play(5), [0, 2047, 4607, 7167, -7168]);
}

#[test]
fn noise_steps_with_the_phase() {
    let mut m = machine();
    // The step is 2.35 × 2^28, so the register steps 2 or 3 times for each sample.
    play(&mut m, &instrument(7, 0, &[[4, 0, 4096, 0, 255, 0, 0, 255, 0, 0]]), A440);
    let mut register = 0x7FFFu16;
    let mut phase = 0u64;
    for (i, &sample) in left(&mut m, 200).iter().enumerate() {
        assert_eq!(sample, if register & 1 == 1 { HIGH } else { LOW }, "{i}");
        let next = phase + 629_928_528;
        for _ in phase >> 28..next >> 28 {
            let bit = (register ^ (register >> 1)) & 1;
            register = register >> 1 | bit << 14;
        }
        phase = next;
    }
}

#[test]
fn an_envelope_has_five_parts() {
    let mut m = machine();
    // A pulse that is always high, with 1 ms of attack, 1 of decay to 191, which is 256 steps or
    // 4 halvings below, 2 of fading, and 1 of release.
    let shape = [0, 256, 256, 0, 255, 1, 1, 191, 2, 1];
    play(&mut m, &instrument(7, 0, &[shape]), A440);
    let samples = left(&mut m, 200);
    // The attack is a straight line: 65,536 × 24 ÷ 48 is half.
    assert_eq!((samples[0], samples[24], samples[47]), (0, 4095, 8020));
    // The decay is in decibels: halfway it is 2 halvings down.
    assert_eq!((samples[48], samples[72], samples[96]), (HIGH, 2047, 511));
    // The fade goes from 256 to 1024 steps in 96 samples: 8 steps each, or an eighth of a halving.
    assert_eq!((samples[104], samples[112], samples[191], samples[192]), (255, 127, 0, 0));
    assert_eq!(get(&mut m, SYNTH0 + PLAYING), 0);

    // Held, and let go after 100 ms.
    let shape = [0, 256, 256, 0, 255, 0, 0, 191, 0, 1];
    play(&mut m, &instrument(7, 0, &[shape]), A440);
    assert_eq!(left(&mut m, 4800).iter().find(|sample| **sample != 511), None);
    set(&mut m, SYNTH0 + GATE, 0);
    assert_eq!(get(&mut m, SYNTH0 + PLAYING), 1);
    // From 256 to 1024 steps in 48 samples: 16 steps each, a quarter of a halving.
    let samples = left(&mut m, 50);
    assert_eq!((samples[0], samples[4], samples[8]), (511, 255, 127));
    assert_eq!(get(&mut m, SYNTH0 + PLAYING), 0);
    // Letting go in the attack keeps the height that it had reached.
    let shape = [0, 256, 256, 0, 255, 2, 0, 255, 0, 1];
    play(&mut m, &instrument(7, 0, &[shape]), A440);
    assert_eq!(left(&mut m, 50)[48], 4095);
    set(&mut m, SYNTH0 + GATE, 0);
    // 65,536 × 50 ÷ 96 = 34,133, and × 65,535 >> 16 = 34,132. 32,767 × 34,132 >> 16 = 17,065.
    assert_eq!(left(&mut m, 1), [4266]);
}

#[test]
fn stages_without_time_are_skipped() {
    let playing = |shape: [u16; 10], lines| {
        let mut m = machine();
        play(&mut m, &instrument(7, 0, &[shape]), A440);
        listen(&mut m, lines);
        get(&mut m, SYNTH0 + PLAYING)
    };
    // Decaying to silence ends the note, at once if it takes no time.
    assert_eq!(playing([0, 256, 256, 0, 255, 0, 0, 0, 0, 0], 0), 0);
    assert_eq!(playing([0, 256, 256, 0, 255, 0, 1, 0, 0, 0], 18), 1);
    assert_eq!(playing([0, 256, 256, 0, 255, 0, 1, 0, 0, 0], 20), 0);
    // A level of 0 never begins.
    assert_eq!(playing([0, 256, 256, 0, 0, 0, 0, 255, 0, 0], 0), 0);
    assert_eq!(playing([0, 256, 256, 0, 1, 0, 0, 255, 0, 0], 0), 1);
}

#[test]
fn levels_are_in_decibels() {
    let loudness = |level: u16| {
        let mut m = machine();
        play(&mut m, &instrument(7, 0, &[[0, 256, 256, 0, level, 0, 0, 255, 0, 0]]), A440);
        left(&mut m, 1)[0]
    };
    // 16 levels are 64 steps, which is half.
    assert_eq!([255, 239, 223, 207].map(loudness), [8191, 4095, 2047, 1023]);
    // 8 levels are half a halving: 65,535 ÷ √2 = 46,340, and 32,767 × 46,340 >> 16 = 23,169.
    assert_eq!(loudness(247), 5792);
    assert_eq!(loudness(0), 0);
}

#[test]
fn one_operator_moves_the_phase_of_another() {
    let mut m = machine();
    // Operator 1 is a pulse that is always high, a halving below full: 32,767 × 32,768 >> 16 = 16,383.
    // It moves operator 2 by 16,383 × 2^19, which is 2 cycles less 2^19.
    let constant = [0, 256, 256, 0, 239, 0, 0, 255, 0, 0];
    play(&mut m, &instrument(4, 0, &[constant, [3, 0, 0, 0, 255, 0, 0, 255, 0, 0]]), 0);
    // With a multiple of 0 it does not move by itself. sin(4095/4096 of a cycle) is -50, and × 65,535 >> 16 is still -50, then >> 2.
    assert_eq!(left(&mut m, 1), [-13]);
    // A timbre of -16 takes another halving: 8,191 × 2^19 is a cycle less 2^19.
    set(&mut m, SYNTH0 + TIMBRE, -16i16 as u16);
    assert_eq!(left(&mut m, 1), [-13]);
    // One of -8: 32,767 × 23,170 >> 16 = 11,584, and 11,584 × 2^19 is 1.41406 cycles.
    // sin(0.41406 of a cycle) = 0.5141, so 16,846, × 65,535 >> 16 = 16,845, and >> 2.
    set(&mut m, SYNTH0 + TIMBRE, -8i16 as u16);
    assert_eq!(left(&mut m, 1), [4211]);
}

/// Which operators are heard, and which reach them, seen by leaving one out at a time.
#[test]
fn each_connection() {
    // What leads to operators 2, 3 and 4, and which are heard. From the table in the SPEC.
    let connections: [([&[usize]; 3], &[usize]); 8] = [
        ([&[1], &[2], &[3]], &[4]),
        ([&[], &[1, 2], &[3]], &[4]),
        ([&[], &[2], &[1, 3]], &[4]),
        ([&[1], &[], &[2, 3]], &[4]),
        ([&[1], &[], &[3]], &[2, 4]),
        ([&[1], &[1], &[1]], &[2, 3, 4]),
        ([&[1], &[], &[]], &[2, 3, 4]),
        ([&[], &[], &[]], &[1, 2, 3, 4]),
    ];
    // Saws, because a pulse only shows whether the phase has crossed an edge. Different multiples
    // and levels, so no two can stand for each other.
    let operators = [(256, 200), (512, 210), (768, 220), (1280, 230)];
    let wave = |phase: u32, m: i64, level: u16| {
        let p = phase.wrapping_add((m << 19) as u32);
        let below = u32::from(255 - level) * 4;
        let strength = tables::STRENGTH[(below % 64) as usize] >> (below / 64);
        ((i64::from(p >> 16) - 32_768) * i64::from(strength)) >> 16
    };
    for (number, (leads, heard)) in connections.iter().enumerate() {
        let mut m = machine();
        let record = operators.map(|(multiple, level)| [2, 0, multiple, 0, level, 0, 0, 255, 0, 0]);
        play(&mut m, &instrument(number as u16, 0, &record), A440);
        for (at, sample) in left(&mut m, 60).into_iter().enumerate() {
            let mut out = [0; 5];
            for operator in 1..=4 {
                let modulation = if operator == 1 { &[][..] } else { leads[operator - 2] };
                let modulation = modulation.iter().map(|from| out[*from]).sum();
                let (multiple, level) = operators[operator - 1];
                let step = ((39_370_533u64 * u64::from(multiple)) >> 8) as u32;
                out[operator] = wave(step.wrapping_mul(at as u32), modulation, level);
            }
            let sum: i64 = heard.iter().map(|operator| out[*operator]).sum();
            assert_eq!(i64::from(sample), sum >> 2, "connection {number}, sample {at}");
        }
    }
}

#[test]
fn a_sample_channel_plays_every_format() {
    let mut m = machine();
    let words = [1000i16, -2000, 3000, -4000, 5000, -6000].map(|value| value as u16);
    poke(&mut m, SOUNDS, &bytes(&words));
    poke(&mut m, SOUNDS + 0x100, &[10, 0xEC, 30, 0xD8]);
    let mut play = |format, start, length, count| {
        align(&mut m);
        set(&mut m, SAMPLE0 + 2, format);
        set_long(&mut m, SAMPLE0 + 4, start);
        set_long(&mut m, SAMPLE0 + 8, length);
        set_long(&mut m, SAMPLE0 + 12, NO_LOOP);
        set(&mut m, SAMPLE0 + 16, 48_000);
        set(&mut m, SAMPLE0 + 18, 256);
        set(&mut m, SAMPLE0 + 20, 256);
        set(&mut m, SAMPLE0, 1);
        let mut samples = listen(&mut m, 4);
        samples.truncate(count);
        assert_eq!(get(&mut m, SAMPLE0), 0);
        samples
    };
    // At full volume, a quarter of each value.
    assert_eq!(play(0, SOUNDS + 0x100, 4, 5), [[640; 2], [-1280; 2], [1920; 2], [-2560; 2], [0; 2]]);
    assert_eq!(play(1, SOUNDS, 3, 4), [[250; 2], [-500; 2], [750; 2], [0; 2]]);
    assert_eq!(play(2, SOUNDS + 0x100, 2, 3), [[640, -1280], [1920, -2560], [0, 0]]);
    assert_eq!(play(3, SOUNDS, 3, 4), [[250, -500], [750, -1000], [1250, -1500], [0, 0]]);
}

/// Four 16-bit samples: 0, 4,000, 8,000 and -4,000.
fn ramp(m: &mut Machine, rate: u16, loop_point: u32) {
    poke(m, SOUNDS, &bytes(&[0, 4000, 8000, -4000i16 as u16]));
    align(m);
    set(m, SAMPLE0 + 2, 1);
    set_long(m, SAMPLE0 + 4, SOUNDS);
    set_long(m, SAMPLE0 + 8, 4);
    set_long(m, SAMPLE0 + 12, loop_point);
    set(m, SAMPLE0 + 16, rate);
    set(m, SAMPLE0 + 18, 256);
    set(m, SAMPLE0, 1);
}

#[test]
fn a_sample_channel_moves_between_samples() {
    let mut m = machine();
    // Four samples of output for each of the sound, and the last one goes to 0.
    ramp(&mut m, 12_000, NO_LOOP);
    let expected = [0, 250, 500, 750, 1000, 1250, 1500, 1750, 2000, 1250, 500, -250, -1000, -750, -500, -250, 0, 0];
    assert_eq!(left(&mut m, 18), expected);
    // From the last sample to where the loop goes on.
    ramp(&mut m, 24_000, 1);
    assert_eq!(left(&mut m, 14), [0, 500, 1000, 1500, 2000, 500, -1000, 0, 1000, 1500, 2000, 500, -1000, 0]);
    assert_eq!(get(&mut m, SAMPLE0), 1);
    // 15 samples have been made, which is 7 steps: 0, 1, 2, 3, 1, 2, 3, 1.
    assert_eq!((get(&mut m, SAMPLE0 + 28), get(&mut m, SAMPLE0 + 30)), (1, 0));
    // A rate of 0 holds still.
    set(&mut m, SAMPLE0 + 16, 0);
    let held = left(&mut m, 40);
    assert!(held.iter().all(|sample| *sample == held[0]) && held[0] != 0);
}

#[test]
fn a_sample_channel_can_fade_out() {
    let mut m = machine();
    poke(&mut m, SOUNDS, &bytes(&[8000]));
    align(&mut m);
    for (offset, value) in [(2, 1), (16, 0), (18, 256), (24, 1)] {
        set(&mut m, SAMPLE0 + offset, value);
    }
    set_long(&mut m, SAMPLE0 + 4, SOUNDS);
    set_long(&mut m, SAMPLE0 + 8, 1);
    set_long(&mut m, SAMPLE0 + 12, 0);
    set(&mut m, SAMPLE0, 1);
    assert_eq!(left(&mut m, 3), [2000; 3]);
    set(&mut m, SAMPLE0, 0);
    // In 48 samples: after 12 of them a quarter is gone.
    let samples = left(&mut m, 50);
    assert_eq!((samples[0], samples[12], samples[24], samples[48], samples[49]), (2000, 1500, 1000, 0, 0));
    assert_eq!(get(&mut m, SAMPLE0), 0);
    // Without a release it stops at once, also if it was fading out.
    set(&mut m, SAMPLE0, 1);
    set(&mut m, SAMPLE0, 0);
    assert_eq!(get(&mut m, SAMPLE0), 1);
    set(&mut m, SAMPLE0 + 24, 0);
    set(&mut m, SAMPLE0, 0);
    assert_eq!(get(&mut m, SAMPLE0), 0);
    // Nothing to play is no error.
    set_long(&mut m, SAMPLE0 + 8, 0);
    set(&mut m, SAMPLE0, 1);
    assert_eq!(get(&mut m, SAMPLE0), 0);
}

/// Play one sample of 16,000 on the left, with an echo after 1 ms.
fn click(m: &mut Machine, feedback: u16, damp: u16, echo: u16) -> Vec<i16> {
    poke(m, SOUNDS, &bytes(&[16_000]));
    for (address, value) in [(ECHO_DELAY, 1), (ECHO_FEEDBACK, feedback), (ECHO_DAMP, damp), (ECHO_LEFT, 256)] {
        set(m, address, value);
    }
    for (offset, value) in [(2, 1), (16, 48_000), (18, 256), (22, echo)] {
        set(m, SAMPLE0 + offset, value);
    }
    set_long(m, SAMPLE0 + 4, SOUNDS);
    set_long(m, SAMPLE0 + 8, 1);
    set_long(m, SAMPLE0 + 12, NO_LOOP);
    align(m);
    set(m, SAMPLE0, 1);
    left(m, 200)
}

#[test]
fn the_echo_comes_back() {
    let heard = |samples: Vec<i16>| -> Vec<(usize, i16)> {
        samples.into_iter().enumerate().filter(|(_, sample)| *sample != 0).collect()
    };
    // A quarter of 16,000, then half of that, and again.
    let mut m = machine();
    assert_eq!(heard(click(&mut m, 128, 0, 256)), [(0, 4000), (48, 4000), (96, 2000), (144, 1000), (192, 500)]);
    // With half the volume going in, and no feedback.
    let mut m = machine();
    assert_eq!(heard(click(&mut m, 0, 0, 128)), [(0, 4000), (48, 2000)]);
    // Damping by half spreads it over the samples after: 2,000, 1,000, 500…
    let mut m = machine();
    let samples = click(&mut m, 0, 128, 256);
    assert_eq!(samples[47..52], [0, 2000, 1000, 500, 250]);
    // It dies away completely, though every step rounds.
    let mut m = machine();
    click(&mut m, 200, 100, 256);
    listen(&mut m, 3200);
    assert_eq!(heard(left(&mut m, 200)), []);
    // Turning it off empties it.
    let mut m = machine();
    click(&mut m, 255, 0, 256);
    set(&mut m, ECHO_DELAY, 0);
    set(&mut m, ECHO_DELAY, 1);
    assert_eq!(heard(left(&mut m, 200)), []);
}

#[test]
fn everything_together_stays_in_range() {
    let mut m = machine();
    poke(&mut m, RECORD, &instrument(7, 0, &[[0, 256, 256, 0, 255, 0, 0, 255, 0, 0]]));
    align(&mut m);
    for channel in 0..12 {
        let at = SYNTH0 + channel * 0x20;
        set_long(&mut m, at + INSTRUMENT, RECORD);
        set(&mut m, at + LEFT, 256);
        set(&mut m, at + GATE, 1);
        // Four are just below the limit, 32,766 × 256 × 4 >> 10. More stay at it.
        let expected = [8191, 16_383, 24_574, 32_766, 32_767];
        listen(&mut m, 1);
        assert_eq!(left(&mut m, 1), [expected[(channel as usize).min(4)]], "{channel}");
    }
    set(&mut m, MASTER_LEFT, 0);
    assert_eq!(left(&mut m, 1), [0]);
    // The master volume comes before the limit: 98,298 ÷ 4.
    set(&mut m, MASTER_LEFT, 64);
    assert_eq!(left(&mut m, 1), [24_574]);
}

/// Everything about sound that a program can see.
fn registers(m: &mut Machine) -> Vec<u16> {
    let mut m = m.clone();
    // From a copy, because reading takes time.
    let blocks = (0..12).map(|i| (SYNTH0 + i * 0x20, 9)).chain((0..8).map(|i| (SAMPLE0 + i * 0x20, 13)));
    let blocks = blocks.chain((0..8).map(|i| (SAMPLE0 + i * 0x20 + 28, 2))).chain([(MASTER_LEFT, 7)]);
    blocks.flat_map(|(at, words)| (0..words).map(move |i| at + i * 2)).map(|address| get(&mut m, address)).collect()
}

#[test]
fn registers_take_only_values_that_mean_something() {
    let mut m = machine();
    assert_eq!((get(&mut m, MASTER_LEFT), get(&mut m, MASTER_LEFT + 2)), (256, 256));
    let limits: &[(u32, u16)] = &[
        (SYNTH0 + GATE, 1),
        (SYNTH0 + PITCH, 0x7FFF),
        (SYNTH0 + LEFT, 256),
        (SYNTH0 + RIGHT, 256),
        (SYNTH0 + ECHO, 256),
        (SAMPLE0, 1),
        (SAMPLE0 + 2, 3),
        (SAMPLE0 + 16, 48_000),
        (SAMPLE0 + 18, 256),
        (SAMPLE0 + 20, 256),
        (SAMPLE0 + 22, 256),
        (MASTER_LEFT, 256),
        (MASTER_LEFT + 2, 256),
        (ECHO_DELAY, 500),
        (ECHO_FEEDBACK, 255),
        (ECHO_DAMP, 255),
        (ECHO_LEFT, 256),
        (ECHO_LEFT + 2, 256),
    ];
    poke(&mut m, RECORD, &instrument(7, 0, &[]));
    for channel in 0..12 {
        set_long(&mut m, SYNTH0 + channel * 0x20 + INSTRUMENT, RECORD);
    }
    for &(address, most) in limits {
        // The same register of the last channel, which is not the first one's.
        let last = match address {
            0xFF_0300..0xFF_0500 => address + 11 * 0x20,
            0xFF_0500..0xFF_0600 => address + 7 * 0x20,
            _ => address,
        };
        for address in [address, last] {
            set(&mut m, address, most);
            let bad = Stop::BadValue { address, value: most + 1 };
            assert_eq!(try_set(&mut m.clone(), address, most + 1).unwrap_err().reason, bad);
            if address % 0x20 != 0 || address >= MASTER_LEFT {
                assert_eq!(get(&mut m, address), most, "${address:06X}");
            }
        }
    }
    for value in [-255i16, 255] {
        set(&mut m, SYNTH0 + TIMBRE, value as u16);
        assert_eq!(get(&mut m, SYNTH0 + TIMBRE), value as u16);
    }
    for value in [-256i16, 256] {
        let bad = Stop::BadValue { address: SYNTH0 + TIMBRE, value: value as u16 };
        assert_eq!(try_set(&mut m.clone(), SYNTH0 + TIMBRE, value as u16).unwrap_err().reason, bad);
    }
    for address in [SYNTH0 + PLAYING, SAMPLE0 + 28, SAMPLE0 + 30] {
        assert_eq!(try_set(&mut m.clone(), address, 0).unwrap_err().reason, Stop::ReadOnly(address));
    }
    // After the last register of a block, after the last channel, and the gap in a sample channel.
    for address in [SYNTH0 + 18, SYNTH0 + 12 * 0x20, SAMPLE0 - 2, SAMPLE0 + 26, MASTER_LEFT + 14, 0xFF_0800] {
        assert_eq!(try_set(&mut m.clone(), address, 0).unwrap_err().reason, Stop::Unmapped(address));
    }
}

#[test]
fn what_cannot_be_played_stops_the_machine() {
    let mut m = machine();
    let rom_end = common::ROM_SIZE as u32;
    poke(&mut m, RECORD, &instrument(7, 0, &[steady(2)]));
    let stops = |m: &Machine, prepare: &dyn Fn(&mut Machine), address: u32, error: SoundError| {
        let mut m = m.clone();
        prepare(&mut m);
        assert_eq!(try_set(&mut m, address, 1).unwrap_err().reason, Stop::Sound(error));
    };
    let at = SYNTH0 + 3 * 0x20;
    for address in [RECORD + 1, rom_end - 86, rom_end, 0x88_0000 - 86, 0x90_0000, 0xC0_0000, 0xFF_0000, NO_LOOP] {
        let error = SoundError::Instrument { channel: 3, address };
        stops(&m, &|m| set_long(m, at + INSTRUMENT, address), at, error);
    }
    for (word, operator, field, most) in [
        (0, 0, "CONNECTION", 7),
        (1, 0, "FEEDBACK", 7),
        (4, 1, "WAVE", 5),
        (15, 2, "PULSE", 256),
        (26, 3, "MULTIPLE", 4096),
        (38, 4, "LEVEL", 255),
        (41, 4, "SUSTAIN", 255),
    ] {
        let value = most + 1;
        let prepare = |m: &mut Machine| {
            poke(m, RECORD + word * 2, &bytes(&[value]));
            set_long(m, at + INSTRUMENT, RECORD);
        };
        stops(&m, &prepare, at, SoundError::Field { channel: 3, operator, field, value, most });
    }
    // The wave must be there if an operator that sounds uses it.
    for (level, fails) in [(1, true), (0, false)] {
        let mut record = instrument(7, 0, &[[5, 0, 256, 0, level, 0, 0, 255, 0, 0]]);
        record[4..8].copy_from_slice(&(rom_end - 31).to_le_bytes());
        let prepare = |m: &mut Machine| {
            poke(m, RECORD, &record);
            set_long(m, at + INSTRUMENT, RECORD);
        };
        if fails {
            stops(&m, &prepare, at, SoundError::Wave { channel: 3, address: rom_end - 31 });
        } else {
            let mut m = m.clone();
            prepare(&mut m);
            set(&mut m, at, 1);
        }
    }
    let at = SAMPLE0 + 7 * 0x20;
    let sample = |format, start, length, loop_point, error| {
        let prepare = |m: &mut Machine| {
            set(m, at + 2, format);
            for (offset, value) in [(4, start), (8, length), (12, loop_point)] {
                set_long(m, at + offset, value);
            }
        };
        stops(&m, &prepare, at, error);
    };
    let range = |address, size| SoundError::Range { channel: 7, address, size };
    sample(0, rom_end - 3, 4, NO_LOOP, range(rom_end - 3, 4));
    sample(1, rom_end - 6, 4, NO_LOOP, range(rom_end - 6, 8));
    sample(3, 0x87_FFF2, 4, NO_LOOP, range(0x87_FFF2, 16));
    sample(3, SOUNDS, NO_LOOP, NO_LOOP, range(SOUNDS, 0x3_FFFF_FFFC));
    sample(0, 0x90_0000, 1, NO_LOOP, range(0x90_0000, 1));
    sample(1, SOUNDS + 1, 4, NO_LOOP, SoundError::Odd { channel: 7, address: SOUNDS + 1 });
    sample(0, SOUNDS, 4, 4, SoundError::Loop { channel: 7, point: 4, length: 4 });
}

#[test]
fn messages_say_what_is_wrong() {
    let message = |error| Stop::Sound(error).to_string();
    assert_eq!(
        message(SoundError::Field { channel: 3, operator: 2, field: "LEVEL", value: 300, most: 255 }),
        "cannot play synth channel 3: LEVEL of operator 2 is 300, but the most is 255"
    );
    assert_eq!(
        message(SoundError::Loop { channel: 7, point: 4, length: 4 }),
        "cannot play sample channel 7: it loops to sample 4, but has only 4"
    );
}

/// Two registers in one instruction, of which the second can be wrong too.
#[test]
fn a_pair_can_start_a_note_with_its_pitch() {
    let mut m = machine();
    poke(&mut m, RECORD, &instrument(7, 0, &[steady(0)]));
    set_long(&mut m, SYNTH0 + INSTRUMENT, RECORD);
    // GATE is 1, and PITCH is too large.
    let error = try_set_long(&mut m.clone(), SYNTH0, 0x8000_0001).unwrap_err().reason;
    assert_eq!(error, Stop::BadValue { address: SYNTH0 + PITCH, value: 0x8000 });
    set_long(&mut m, SYNTH0, 0x4500_0001);
    assert_eq!((get(&mut m, SYNTH0 + PLAYING), get(&mut m, SYNTH0 + PITCH)), (1, 0x4500));
}

/// Random numbers, the same in every run.
struct Dice(u64);

impl Dice {
    fn below(&mut self, limit: u32) -> u32 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        (((self.0 >> 32) * u64::from(limit)) >> 32) as u32
    }

    /// One of a few interesting values, or any that is allowed.
    fn value(&mut self, most: u32) -> u16 {
        (match self.below(6) {
            0 => 0,
            1 => most,
            _ => self.below(most + 1),
        }) as u16
    }

    /// Usually short, so that all stages of a note happen.
    fn time(&mut self) -> u16 {
        match self.below(8) {
            0 => 0,
            1 => self.below(0x1_0000) as u16,
            _ => self.below(12) as u16,
        }
    }

    fn instrument(&mut self) -> Vec<u8> {
        let mut words = vec![self.value(7), self.value(7), CUSTOM as u16, (CUSTOM >> 16) as u16];
        for _ in 0..4 {
            let detune = self.below(2048) as u16;
            words.extend([self.value(5), self.value(256), self.value(4096), detune.wrapping_sub(1024)]);
            words.extend([self.value(255), self.time(), self.time(), self.value(255), self.time(), self.time()]);
        }
        bytes(&words)
    }
}

/// Random notes, sounds and settings on every channel, line by line.
#[test]
fn a_second_implementation_agrees() {
    for seed in 1..=24 {
        let (mut dice, mut m) = (Dice(0x9E37_79B9_7F4A_7C15 ^ seed), machine());
        let mut reference = Reference::default();
        let memory: Vec<u8> = (0..0x1000).map(|_| dice.below(256) as u8).collect();
        poke(&mut m, CUSTOM & !0xFFF, &memory);
        reference.memory = memory;
        let mut heard = 0;
        // A line can end after any instruction, and then the sound is made with what is there.
        let follow = |m: &mut Machine, reference: &mut Reference| {
            let samples = m.take_samples();
            assert_eq!(samples, reference.samples(samples.len()));
        };
        let both = |m: &mut Machine, reference: &mut Reference, address: u32, value: u16| {
            set(m, address, value);
            reference.store(address, value);
            follow(m, reference);
        };
        // Quiet enough that most samples are not at the limit.
        both(&mut m, &mut reference, MASTER_LEFT, 64 + dice.value(192));
        both(&mut m, &mut reference, MASTER_LEFT + 2, 64 + dice.value(192));
        for (address, most) in
            [(ECHO_DELAY, 20), (ECHO_FEEDBACK, 255), (ECHO_DAMP, 255), (ECHO_LEFT, 256), (ECHO_LEFT + 2, 256)]
        {
            both(&mut m, &mut reference, address, dice.value(most));
        }
        for turn in 0..400 {
            for _ in 0..dice.below(4) {
                match dice.below(10) {
                    0..4 => {
                        let at = SYNTH0 + dice.below(12) * 0x20;
                        let record = dice.instrument();
                        let place = 0x100 + dice.below(8) * 0x60 + 0x40;
                        poke(&mut m, (CUSTOM & !0xFFF) + place, &record);
                        reference.memory[place as usize..][..88].copy_from_slice(&record);
                        let address = (CUSTOM & !0xFFF) + place;
                        for (offset, value) in [
                            (INSTRUMENT, address as u16),
                            (INSTRUMENT + 2, (address >> 16) as u16),
                            (PITCH, dice.value(0x7FFF)),
                            (LEFT, dice.value(160)),
                            (RIGHT, dice.value(160)),
                            (ECHO, dice.value(256)),
                            (GATE, 1),
                        ] {
                            both(&mut m, &mut reference, at + offset, value);
                        }
                    }
                    4 | 5 => {
                        let at = SYNTH0 + dice.below(12) * 0x20;
                        let timbre = dice.below(511) as u16;
                        for (offset, value) in
                            [(GATE, 0), (PITCH, dice.value(0x7FFF)), (TIMBRE, timbre.wrapping_sub(255))]
                        {
                            if dice.below(2) == 0 {
                                both(&mut m, &mut reference, at + offset, value);
                            }
                        }
                    }
                    6 | 7 => {
                        let at = SAMPLE0 + dice.below(8) * 0x20;
                        let length = dice.below(300);
                        let again = if dice.below(2) == 0 || length == 0 { NO_LOOP } else { dice.below(length) };
                        let format = dice.value(3);
                        let start = (CUSTOM & !0xFFF) + (dice.below(0x800) & !u32::from(format & 1));
                        for (offset, value) in [
                            (2, format),
                            (4, start as u16),
                            (6, (start >> 16) as u16),
                            (8, length as u16),
                            (12, again as u16),
                            (14, (again >> 16) as u16),
                            (16, dice.value(48_000)),
                            (18, dice.value(160)),
                            (20, dice.value(160)),
                            (22, dice.value(256)),
                            (24, dice.time()),
                            (0, 1),
                        ] {
                            both(&mut m, &mut reference, at + offset, value);
                        }
                    }
                    8 => both(&mut m, &mut reference, SAMPLE0 + dice.below(8) * 0x20, 0),
                    _ => both(&mut m, &mut reference, ECHO_DELAY, dice.value(20)),
                }
            }
            let seen = registers(&mut m);
            for channel in 0..12 {
                assert_eq!(seen[channel * 9 + 8], reference.synth_playing(channel as u32), "{turn}");
            }
            for channel in 0..8 {
                let seen = (seen[12 * 9 + channel * 13], seen[12 * 9 + 8 * 13 + channel * 2]);
                assert_eq!(seen, reference.sample_playing(channel as u32), "{turn}");
            }
            let samples = listen(&mut m, 1 + dice.below(12) as usize);
            assert_eq!(samples, reference.samples(samples.len()), "seed {seed}, turn {turn}");
            heard += samples.iter().filter(|sample| **sample != [0, 0]).count();
        }
        assert!(heard > 0, "seed {seed} is silent");
    }
}
