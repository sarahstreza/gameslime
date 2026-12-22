//! Sound, compared with what docs/SPEC.md says each sample should be.

mod common;

use common::{START, machine};
use slime_core::sound::SoundError;
use slime_core::{Machine, Stop, tables};

const GATE: u16 = 0xFE00;
const PLAY: u16 = 0xFE60;
/// One channel at full volume, from 127 and -127: ±127 × 255³ >> 18.
const HIGH: i16 = 8033;
const LOW: i16 = -8034;

/// A machine that does nothing, with `bytes` at the start of audio RAM.
fn quiet(bytes: &[u8]) -> Machine {
    let mut m = machine(&[0xA0, START as u8, 0]); // jmp to itself
    // Copy them from $9100 with the record at $9000.
    let [low, high] = (bytes.len() as u16).to_le_bytes();
    common::poke(&mut m, 0x9000, &[2, 4, 0, 0, 0, 0, 0x00, 0x91, 0, 0, low, high, 0, 0, 0, 0, 0, 0, 0, 0]);
    common::poke(&mut m, 0x9100, bytes);
    store(&mut m, 0x25, 0xFC82, 0x9000).unwrap();
    m
}

/// Run `st` ($15) or `stw` ($25) with an address, then go back to doing nothing.
fn store(m: &mut Machine, code: u8, address: u16, value: u16) -> Result<(), Stop> {
    let [low, high] = address.to_le_bytes();
    common::poke(m, 0x8000, &[code, 0, low, high]);
    common::set_w(m, 0, value);
    m.cpu.pc = 0x8000;
    let result = m.step().map_err(|report| report.reason);
    m.cpu.pc = START;
    result
}

fn set(m: &mut Machine, address: u16, bytes: &[u8]) {
    for (address, &value) in (address..).zip(bytes) {
        store(m, 0x15, address, value.into()).unwrap();
    }
}

fn load(m: &Machine, address: u16) -> u8 {
    let mut m = m.clone();
    let [low, high] = address.to_le_bytes();
    common::poke(&mut m, 0x8000, &[0x12, 0, low, high]);
    m.cpu.pc = 0x8000;
    m.step().unwrap();
    m.cpu.r[0]
}

/// Write 1 to GATE or PLAY and return the next samples of the left side.
fn start(m: &mut Machine, address: u16, count: usize) -> Vec<i16> {
    m.take_samples();
    store(m, 0x15, address, 1).unwrap();
    next(m, count)
}

fn next(m: &mut Machine, count: usize) -> Vec<i16> {
    let mut samples = Vec::new();
    while samples.len() < count {
        m.step().unwrap();
        samples.extend(m.take_samples().iter().map(|sample| sample[0]));
    }
    assert_eq!(samples.len(), count, "a `jmp` is shorter than a sample");
    samples
}

/// A synth channel from WAVE on: full sustain at once, on the left side only.
fn tone(m: &mut Machine, wave: u8, note: u8, pulse: u8) {
    set(m, GATE + 1, &[wave, 0, note, pulse, 0, 0, 255, 0, 255, 0]);
}

/// The lengths of runs of equal samples.
fn runs(samples: &[i16]) -> Vec<(i16, usize)> {
    samples.chunk_by(|a, b| a == b).map(|run| (run[0], run.len())).collect()
}

#[test]
fn tables_match_their_formulas() {
    for (note, step) in (0..).zip(tables::NOTE_STEP) {
        let exact = 2f64.powi(32) * 440.0 * 2f64.powf(f64::from(note - 69) / 12.0) / 48_000.0;
        assert_eq!(f64::from(step), (exact + 0.5).floor(), "note {note}");
    }
    for (fraction, step) in (0..).zip(tables::FINE_STEP) {
        assert_eq!(f64::from(step), (65_536.0 * 2f64.powf(f64::from(fraction) / 3072.0) + 0.5).floor());
    }
    for (i, sine) in (0..).zip(tables::SINE) {
        let exact = 127.0 * (std::f64::consts::TAU * f64::from(i) / 256.0).sin();
        assert_eq!(f64::from(sine), (exact + 0.5).floor(), "{i}");
    }
}

#[test]
fn eight_hundred_samples_per_frame() {
    let mut m = machine(&[0xA0, START as u8, 0]);
    assert_eq!(m.take_samples(), [[0, 0]], "the sample at cycle 0");
    m.run_frames(1).unwrap();
    // 799 more, and the first of the next frame, which is on the cycle where it starts.
    assert_eq!(m.take_samples().len(), 800);
    // Within a line they are at cycles 0, 204, 409, 614 and 819.
    let mut cycles = Vec::new();
    while cycles.len() < 5 {
        m.step().unwrap();
        if !m.take_samples().is_empty() {
            cycles.push(m.cycles() - 160 * 1024);
        }
    }
    // A `jmp` takes 3 cycles, so a sample shows up at most 2 cycles late.
    for (seen, exact) in cycles.iter().zip([204, 409, 614, 819, 1024]) {
        assert!((exact..exact + 3).contains(seen), "{cycles:?}");
    }
}

#[test]
fn a_square_wave_at_440_hz() {
    let mut m = quiet(&[]);
    tone(&mut m, 0, 69, 128);
    // The step is 39,370,534, so half a turn, 2^31, takes 54.5 samples.
    assert_eq!(runs(&start(&mut m, GATE, 220)), [(HIGH, 55), (LOW, 55), (HIGH, 54), (LOW, 55), (HIGH, 1)]);
}

#[test]
fn a_pulse_can_be_narrow_or_nothing() {
    let mut m = quiet(&[]);
    tone(&mut m, 0, 69, 64);
    assert_eq!(runs(&start(&mut m, GATE, 109)), [(HIGH, 28), (LOW, 81)]);
    tone(&mut m, 0, 69, 0);
    assert_eq!(runs(&start(&mut m, GATE, 200)), [(LOW, 200)]);
}

/// A note whose step makes the shapes easy to follow: 127 is 1,122,360,371, just over a quarter turn.
#[test]
fn the_other_waves() {
    let volume = |wave: i64| ((wave * 255 * 255 * 255) >> 18) as i16;
    let mut m = quiet(&[]);
    for (wave, expected) in [
        // p >> 23 is 0, 133, 267, 401, 23.
        (1, [-128, 5, 383 - 267, 383 - 401, 23 - 128]),
        // p >> 24 is 0, 66, 133, 200, 11.
        (2, [-128, 66 - 128, 133 - 128, 200 - 128, 11 - 128]),
        // 127 × sin of those over 256 turns: 0, 126.86, -15.56, -124.6, 33.8.
        (3, [0, 127, -16, -125, 34]),
    ] {
        tone(&mut m, wave, 127, 0);
        assert_eq!(start(&mut m, GATE, 5), expected.map(volume), "wave {wave}");
    }
}

/// Note 0 turns once in 5,871 samples, so every step of the wave shows.
#[test]
fn a_triangle_reaches_both_ends() {
    let mut m = quiet(&[]);
    tone(&mut m, 1, 0, 0);
    let samples = start(&mut m, GATE, 5_880);
    assert_eq!(samples.iter().max(), Some(&HIGH));
    assert_eq!(samples.iter().min(), Some(&(((-128i64 * 255 * 255 * 255) >> 18) as i16)));
}

#[test]
fn custom_waves_play_32_signed_bytes() {
    let mut wave = [0u8; 40];
    wave[8] = 127; // before the first full turn, p >> 27 is 0, 8, 16, 25
    wave[8 + 8] = 0x80;
    wave[8 + 25] = 1;
    let volume = |wave: i64| ((wave * 255 * 255 * 255) >> 18) as i16;
    let mut m = quiet(&wave);
    tone(&mut m, 5, 127, 0);
    store(&mut m, 0x25, GATE + 11, 8).unwrap();
    assert_eq!(start(&mut m, GATE, 4), [127, -128, 0, 1].map(volume));
}

#[test]
fn a_custom_wave_past_the_end_stops_while_it_sounds() {
    let mut m = quiet(&[]);
    tone(&mut m, 5, 60, 0);
    store(&mut m, 0x25, GATE + 11, 0xFFE0).unwrap();
    start(&mut m, GATE, 10);
    store(&mut m, 0x15, GATE, 0).unwrap();
    // Silent, so its address does not matter.
    store(&mut m, 0x25, GATE + 11, 0xFFE1).unwrap();
    next(&mut m, 5);
    store(&mut m, 0x15, GATE, 1).unwrap();
    let report = m.run_frames(1).unwrap_err();
    assert_eq!(report.reason, Stop::Sound(SoundError::Wave { channel: 0, address: 0xFFE1 }));
}

#[test]
fn noise_steps_a_shift_register() {
    let mut m = quiet(&[]);
    // Note 127 carries into bit 28 four times in most samples: at 1,122,360,371 per sample,
    // p >> 28 is 0, 4, 8, 12 and then 16.
    tone(&mut m, 4, 127, 0);
    let samples = start(&mut m, GATE, 60);
    let step = |register: u16| register >> 1 | ((register ^ register >> 1) & 1) << 14;
    let (mut register, mut phase, mut expected) = (0x7FFFu16, 0u64, Vec::new());
    for _ in 0..60 {
        expected.push(if register & 1 == 1 { HIGH } else { LOW });
        let before = phase >> 28;
        phase += 1_122_360_371;
        for _ in before..phase >> 28 {
            register = step(register);
        }
    }
    assert_eq!(samples, expected);
    // The first zeros reach bit 0 after 14 steps, so in the fifth sample at the latest.
    assert_eq!(samples[..5], [HIGH, HIGH, HIGH, HIGH, LOW]);
    // A new note starts the sequence again.
    assert_eq!(start(&mut m, GATE, 60), expected);
}

/// Hold a pulse of width 0 at -127, so that samples show the envelope.
fn envelope(m: &mut Machine, attack: u8, decay: u8, sustain: u8, release: u8) {
    set(m, GATE + 1, &[0, 0, 69, 0, attack, decay, sustain, release, 255, 0]);
}

fn at_level(level: i64) -> i16 {
    ((-127 * level * 255 * 255) >> 18) as i16
}

#[test]
fn an_envelope_through_every_stage() {
    let mut m = quiet(&[]);
    envelope(&mut m, 2, 1, 55, 1);
    let samples = start(&mut m, GATE, 2_500);
    // Attack: 255 × t ÷ 1,600.
    for (t, level) in [(0, 0), (6, 0), (7, 1), (800, 127), (1_599, 254)] {
        assert_eq!(samples[t], at_level(level), "attack {t}");
    }
    // Decay: 255 − 200 × t ÷ 800.
    for (t, level) in [(0, 255), (3, 255), (4, 254), (400, 155), (799, 56)] {
        assert_eq!(samples[1_600 + t], at_level(level), "decay {t}");
    }
    assert!(samples[2_400..].iter().all(|sample| *sample == at_level(55)));
    assert_eq!(load(&m, GATE + 13), 55);
    // SUSTAIN is live.
    set(&mut m, GATE + 7, &[80]);
    assert_eq!(next(&mut m, 2), [at_level(80); 2]);
    // Release: 80 − 80 × t ÷ 800. Writing 0 again changes nothing.
    store(&mut m, 0x15, GATE, 0).unwrap();
    let mut samples: Vec<i16> = m.take_samples().iter().map(|sample| sample[0]).collect();
    let already = samples.len();
    samples.extend(next(&mut m, 400 - already));
    store(&mut m, 0x15, GATE, 0).unwrap();
    samples.extend(m.take_samples().iter().map(|sample| sample[0]));
    let already = samples.len();
    samples.extend(next(&mut m, 801 - already));
    for (t, level) in [(0, 80), (9, 80), (10, 79), (400, 40), (799, 1), (800, 0)] {
        assert_eq!(samples[t], at_level(level), "release {t}");
    }
    assert_eq!(load(&m, GATE + 13), 0);
}

#[test]
fn stages_of_no_length_are_skipped() {
    let mut m = quiet(&[]);
    envelope(&mut m, 0, 0, 99, 0);
    store(&mut m, 0x15, GATE, 1).unwrap();
    assert_eq!(load(&m, GATE + 13), 99);
    store(&mut m, 0x15, GATE, 0).unwrap();
    assert_eq!(load(&m, GATE + 13), 0);
    envelope(&mut m, 0, 1, 99, 0);
    store(&mut m, 0x15, GATE, 1).unwrap();
    assert_eq!(load(&m, GATE + 13), 255);
}

#[test]
fn release_can_start_during_the_attack() {
    let mut m = quiet(&[]);
    envelope(&mut m, 1, 0, 255, 1);
    start(&mut m, GATE, 401);
    let level = load(&m, GATE + 13);
    assert_eq!(level, (255 * 401 / 800) as u8);
    store(&mut m, 0x15, GATE, 0).unwrap();
    assert_eq!(load(&m, GATE + 13), level);
    m.run_frames(2).unwrap();
    assert_eq!(load(&m, GATE + 13), 0);
}

#[test]
fn a_new_gate_starts_the_wave_again() {
    let mut m = quiet(&[]);
    tone(&mut m, 0, 69, 128);
    start(&mut m, GATE, 100);
    assert_eq!(runs(&start(&mut m, GATE, 60)), [(HIGH, 55), (LOW, 5)]);
}

#[test]
fn channels_add_up_and_are_limited() {
    let mut m = quiet(&[]);
    // Channel n sounds on the left at full volume and on the right at n × 10.
    for channel in 0..6u16 {
        let base = GATE + channel * 16;
        set(&mut m, base + 1, &[0, 0, 69, 0, 0, 0, 255, 0, 255, channel as u8 * 10]);
        store(&mut m, 0x15, base, 1).unwrap();
        next(&mut m, 1);
        let count = i64::from(channel) + 1;
        let sum = (-127 * count * 255 * 255 * 255) >> 18;
        let right = (-127 * 255 * (0..count).map(|n| n * 10).sum::<i64>() * 255) >> 18;
        let sample = loop {
            m.step().unwrap();
            if let Some(sample) = m.take_samples().first() {
                break *sample;
            }
        };
        assert_eq!(sample, [sum.max(-32_768) as i16, right as i16], "{count} channels");
    }
    // The master volume comes after the sum: 6 × 127 × 255 × 255 × 100 >> 18.
    set(&mut m, 0xFE80, &[100, 0]);
    assert_eq!(next(&mut m, 1), [((-127i64 * 6 * 255 * 255 * 100) >> 18) as i16]);
}

fn pcm(m: &mut Machine, start: u16, length: u16, loop_point: u16, rate: u16) {
    set(m, PLAY + 1, &[255, 0]);
    for (at, value) in [(3, start), (5, length), (7, loop_point), (9, rate)] {
        store(m, 0x25, PLAY + at, value).unwrap();
    }
}

#[test]
fn pcm_plays_and_stops() {
    let volume = |sample: i64| ((sample * 255 * 255 * 255) >> 18) as i16;
    let mut m = quiet(&[9, 10, 20, 0x80, 9]);
    pcm(&mut m, 1, 3, 0xFFFF, 48_000);
    assert_eq!(start(&mut m, PLAY, 5), [volume(10), volume(20), volume(-128), 0, 0]);
    assert_eq!(load(&m, PLAY), 0);
    // At 20,000 Hz the counter passes 48,000 after samples 3, 5, 8, 10 and 12.
    pcm(&mut m, 1, 3, 0xFFFF, 20_000);
    let expected = [10, 10, 10, 20, 20, -128, -128, -128, 0].map(volume);
    assert_eq!(start(&mut m, PLAY, 9), expected);
}

#[test]
fn pcm_loops_until_it_is_stopped() {
    let volume = |sample: i64| ((sample * 255 * 255 * 255) >> 18) as i16;
    let mut m = quiet(&[10, 20, 30]);
    pcm(&mut m, 0, 3, 1, 48_000);
    assert_eq!(start(&mut m, PLAY, 6), [10, 20, 30, 20, 30, 20].map(volume));
    assert_eq!((load(&m, PLAY), load(&m, PLAY + 11)), (1, 2));
    // New settings wait for the next PLAY.
    pcm(&mut m, 0, 1, 0xFFFF, 1);
    assert!(next(&mut m, 4).iter().all(|sample| *sample != volume(10)));
    store(&mut m, 0x15, PLAY, 0).unwrap();
    m.take_samples();
    assert_eq!(next(&mut m, 2), [0, 0]);
    assert_eq!((load(&m, PLAY), load(&m, PLAY + 11)), (0, 0));
}

#[test]
fn pcm_checks_before_it_starts() {
    let error = |start, length, point, rate| {
        let mut m = quiet(&[]);
        pcm(&mut m, start, length, point, rate);
        store(&mut m, 0x15, PLAY, 1).err()
    };
    let stop = |error| Some(Stop::Sound(error));
    assert_eq!(error(0xFFFE, 2, 0xFFFF, 1), None);
    assert_eq!(error(0xFFFE, 3, 0xFFFF, 1), stop(SoundError::PcmRange { channel: 0, start: 0xFFFE, length: 3 }));
    assert_eq!(error(0, 5, 4, 48_000), None);
    assert_eq!(error(0, 5, 5, 48_000), stop(SoundError::PcmLoop { channel: 0, point: 5, length: 5 }));
    assert_eq!(error(0, 5, 0xFFFF, 0), stop(SoundError::PcmRate { channel: 0, rate: 0 }));
    assert_eq!(error(0, 5, 0xFFFF, 48_001), stop(SoundError::PcmRate { channel: 0, rate: 48_001 }));
    // No samples: allowed, and over at once.
    let mut m = quiet(&[]);
    pcm(&mut m, 0, 0, 0xFFFF, 1);
    store(&mut m, 0x15, PLAY, 1).unwrap();
    assert_eq!(load(&m, PLAY), 0);
}
