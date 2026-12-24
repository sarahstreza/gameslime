//! The sound unit once more, written from the text of docs/2/SPEC.md and not from the code. It
//! works everything out for each sample, which is slow but leaves little to go wrong.

#![allow(clippy::precedence)] // these are written as in the SPEC

use std::collections::VecDeque;

/// Work RAM from here on is what `Reference::memory` holds.
const BASE: u32 = 0x80_2000;

/// An operator's ten words, and where it is in its note.
#[derive(Clone)]
struct Operator {
    words: [u16; 10],
    phase: u32,
    noise: u16,
    /// Attack, decay, fade, stay, release or finished.
    stage: &'static str,
    t: i128,
    /// The fall when release began, and the rise.
    released: (i128, i128),
}

/// Offsets of the words, as in the SPEC's table, halved.
const WAVE: usize = 0;
const PULSE: usize = 1;
const MULTIPLE: usize = 2;
const DETUNE: usize = 3;
const LEVEL: usize = 4;
const ATTACK: usize = 5;
const DECAY: usize = 6;
const SUSTAIN: usize = 7;
const FADE: usize = 8;
const RELEASE: usize = 9;

impl Operator {
    fn new(words: [u16; 10]) -> Operator {
        let stage = if words[LEVEL] == 0 { "finished" } else { "attack" };
        let mut new = Operator { words, phase: 0, noise: 0x7FFF, stage, t: 0, released: (0, 0) };
        new.settle();
        new
    }

    fn length(&self) -> i128 {
        let word = match self.stage {
            "attack" => ATTACK,
            "decay" => DECAY,
            "fade" => FADE,
            "release" => RELEASE,
            _ => return i128::MAX,
        };
        i128::from(self.words[word]) * 48
    }

    fn s(&self) -> i128 {
        if self.words[SUSTAIN] == 0 { 1024 } else { (255 - i128::from(self.words[SUSTAIN])) * 4 }
    }

    /// Leave every stage that has reached its length.
    fn settle(&mut self) {
        while self.t >= self.length() {
            self.t = 0;
            self.stage = match self.stage {
                "attack" => "decay",
                "decay" if self.s() == 1024 => "finished",
                "decay" if self.words[FADE] == 0 => "stay",
                "decay" => "fade",
                _ => "finished",
            };
        }
    }

    fn rise_and_fall(&self) -> (i128, i128) {
        let (t, length, s) = (self.t, self.length(), self.s());
        match self.stage {
            "attack" => (65_536 * t / length, 0),
            "decay" => (65_536, s * t / length),
            "fade" => (65_536, s + (1024 - s) * t / length),
            "stay" => (65_536, s),
            "release" => (self.released.0, self.released.1 + (1024 - self.released.1) * t / length),
            _ => (0, 1024),
        }
    }

    fn release(&mut self) {
        if !["release", "finished"].contains(&self.stage) {
            self.released = self.rise_and_fall();
            (self.stage, self.t) = ("release", 0);
            self.settle();
        }
    }

    fn sample(&mut self, m: i128, pitch: u16, timbre: i16, heard: bool, wave: &[u8]) -> i128 {
        if self.stage == "finished" {
            return 0;
        }
        let p = (i128::from(self.phase) + m * (1 << 19)).rem_euclid(1 << 32);
        let (pulse, timbre) = (i128::from(self.words[PULSE]), i128::from(timbre));
        let value = match self.words[WAVE] {
            0 if p >> 24 < pulse + timbre => 32_767,
            0 => -32_767,
            1 if p >> 15 < 65_536 => (p >> 15) - 32_768,
            1 => 98_303 - (p >> 15),
            2 => (p >> 16) - 32_768,
            3 => {
                let angle = std::f64::consts::TAU * (p >> 20) as f64 / 4096.0;
                (32_767.0 * angle.sin()).round() as i128
            }
            4 if self.noise & 1 == 1 => 32_767,
            4 => -32_767,
            _ => 256 * i128::from(wave[(p >> 27) as usize] as i8),
        };

        let mut level = i128::from(self.words[LEVEL]);
        if !heard {
            level = (level + timbre).clamp(0, 255);
        }
        let (rise, fall) = self.rise_and_fall();
        let b = fall + (255 - level) * 4;
        let mut strength = 0;
        if level != 0 && b < 1024 {
            let table = (65_535.0 * 2f64.powf(-((b % 64) as f64) / 64.0)).round() as i128;
            strength = (table >> (b / 64)) * rise >> 16;
        }

        let pitch = (i32::from(pitch) + i32::from(self.words[DETUNE] as i16)).clamp(0, 0x7FFF);
        let (n, f) = (pitch / 256, pitch % 256);
        let octave = 440.0 * 2f64.powf(f64::from(120 + n % 12 - 69) / 12.0) / 48_000.0 * 2f64.powi(32);
        let fine = 65_536.0 * 2f64.powf(f64::from(f) / 3072.0);
        let step = (octave.round() as i128 * fine.round() as i128) >> (26 - n / 12);
        let step = step * i128::from(self.words[MULTIPLE]) >> 8;
        if self.words[WAVE] == 4 {
            let next = i128::from(self.phase) + step;
            for _ in 0..(next >> 28) - i128::from(self.phase >> 28) {
                let bit = (self.noise & 1) ^ (self.noise >> 1 & 1);
                self.noise = self.noise >> 1 | bit << 14;
            }
        }
        self.phase = (i128::from(self.phase) + step) as u32;
        self.t += 1;
        self.settle();
        value * strength >> 16
    }
}

#[derive(Clone, Default)]
struct Synth {
    words: [u16; 8],
    connection: u16,
    feedback: u16,
    wave: usize,
    operators: Vec<Operator>,
    last: [i128; 2],
}

impl Synth {
    fn heard(&self) -> &'static [usize] {
        match self.connection {
            0..=3 => &[4],
            4 => &[2, 4],
            5 | 6 => &[2, 3, 4],
            _ => &[1, 2, 3, 4],
        }
    }

    fn playing(&self) -> bool {
        !self.operators.is_empty() && self.heard().iter().any(|i| self.operators[i - 1].stage != "finished")
    }

    fn sample(&mut self, memory: &[u8]) -> i128 {
        if !self.playing() {
            return 0;
        }
        let heard = self.heard();
        // Which operators lead to 2, 3 and 4.
        let leads: [&[usize]; 3] = match self.connection {
            0 => [&[1], &[2], &[3]],
            1 => [&[], &[1, 2], &[3]],
            2 => [&[], &[2], &[1, 3]],
            3 => [&[1], &[], &[2, 3]],
            4 => [&[1], &[], &[3]],
            5 => [&[1], &[1], &[1]],
            6 => [&[1], &[], &[]],
            _ => [&[], &[], &[]],
        };
        let mut out = [0; 5];
        for i in 1..=4 {
            let m = match (i, self.feedback) {
                (1, 0) => 0,
                (1, feedback) => (self.last[0] + self.last[1]) >> (9 - feedback),
                _ => leads[i - 2].iter().map(|from| out[*from]).sum(),
            };
            let wave = memory.get(self.wave..).unwrap_or(&[]);
            let (pitch, timbre) = (self.words[1], self.words[7] as i16);
            out[i] = self.operators[i - 1].sample(m, pitch, timbre, heard.contains(&i), wave);
        }
        self.last = [self.last[1], out[1]];
        heard.iter().map(|i| out[*i]).sum()
    }
}

/// What a sample channel plays, by the names in the SPEC.
#[derive(Clone)]
struct Playing {
    format: u16,
    start: usize,
    length: i128,
    again: Option<i128>,
    position: i128,
    c: i128,
    /// t and T of the fade.
    fade: Option<(i128, i128)>,
}

impl Playing {
    fn at(&self, position: i128, side: usize, memory: &[u8]) -> i128 {
        if position == self.length {
            return 0;
        }
        let at = if self.format & 2 == 0 { position as usize } else { position as usize * 2 + side };
        if self.format & 1 == 0 {
            i128::from(memory[self.start + at] as i8) * 256
        } else {
            i128::from(i16::from_le_bytes([memory[self.start + at * 2], memory[self.start + at * 2 + 1]]))
        }
    }

    fn after(&self) -> i128 {
        let next = self.position + 1;
        if next == self.length { self.again.unwrap_or(next) } else { next }
    }
}

#[derive(Clone, Default)]
struct Player {
    words: [u16; 13],
    playing: Option<Playing>,
}

impl Player {
    fn sample(&mut self, memory: &[u8]) -> [i128; 2] {
        let Some(playing) = &mut self.playing else { return [0; 2] };
        let mut value = [0, 1].map(|side| {
            let a = playing.at(playing.position, side, memory);
            let b = playing.at(playing.after(), side, memory);
            a + ((b - a) * playing.c).div_euclid(48_000)
        });
        playing.c += i128::from(self.words[8]);
        if playing.c >= 48_000 {
            playing.c -= 48_000;
            playing.position = playing.after();
        }
        let mut ended = playing.position == playing.length;
        if let Some((t, length)) = &mut playing.fade {
            value = value.map(|value| value * (65_536 * (*length - *t) / *length) >> 16);
            *t += 1;
            ended |= t == length;
        }
        if ended {
            self.playing = None;
        }
        value
    }
}

pub struct Reference {
    /// 4 KB of work RAM, with every record, wave and sound.
    pub memory: Vec<u8>,
    synths: Vec<Synth>,
    players: Vec<Player>,
    /// Master left and right, then the delay, feedback, damp, left and right of the echo.
    mixer: [i128; 7],
    /// What went into the echo, the latest last, for its longest delay.
    line: VecDeque<[i128; 2]>,
    d: [i128; 2],
}

impl Default for Reference {
    fn default() -> Reference {
        Reference {
            memory: Vec::new(),
            synths: vec![Synth::default(); 12],
            players: vec![Player::default(); 8],
            mixer: [256, 256, 0, 0, 0, 0, 0],
            line: vec![[0; 2]; 24_000].into(),
            d: [0; 2],
        }
    }
}

fn limit(value: i128) -> i128 {
    value.clamp(-32_768, 32_767)
}

impl Reference {
    fn word(&self, at: usize) -> u16 {
        u16::from_le_bytes([self.memory[at], self.memory[at + 1]])
    }

    /// Write to a register with a value that it can take.
    pub fn store(&mut self, address: u32, value: u16) {
        let (block, word) = (address >> 8 & 0xF, (address % 0x20 / 2) as usize);
        let channel = (address % 0x200 / 0x20) as usize;
        match (block, word) {
            (3 | 4, _) => {
                let channel = ((address - 0xFF_0300) / 0x20) as usize;
                self.synths[channel].words[word] = value;
                let [_, _, low, high, ..] = self.synths[channel].words;
                if word == 0 && value == 1 {
                    let at = ((u32::from(low) | u32::from(high) << 16) - BASE) as usize;
                    let words: [u16; 44] = std::array::from_fn(|i| self.word(at + i * 2));
                    let synth = &mut self.synths[channel];
                    (synth.connection, synth.feedback, synth.last) = (words[0], words[1], [0; 2]);
                    synth.wave = ((u32::from(words[2]) | u32::from(words[3]) << 16) - BASE) as usize;
                    synth.operators =
                        words[4..].chunks(10).map(|words| Operator::new(words.try_into().unwrap())).collect();
                } else if word == 0 {
                    self.synths[channel].operators.iter_mut().for_each(Operator::release);
                }
            }
            (5, _) => {
                let player = &mut self.players[channel % 8];
                player.words[word] = value;
                let words = player.words;
                let long = |at: usize| u32::from(words[at]) | u32::from(words[at + 1]) << 16;
                if word == 0 && value == 1 {
                    player.playing = (long(4) > 0).then(|| Playing {
                        format: words[1],
                        start: (long(2) - BASE) as usize,
                        length: long(4).into(),
                        again: (long(6) != 0xFFFF_FFFF).then(|| long(6).into()),
                        position: 0,
                        c: 0,
                        fade: None,
                    });
                } else if word == 0 && words[12] == 0 {
                    player.playing = None;
                } else if let (0, Some(playing)) = (word, &mut player.playing) {
                    playing.fade = playing.fade.or(Some((0, i128::from(words[12]) * 48)));
                }
            }
            _ => {
                self.mixer[word] = value.into();
                if word == 2 && value == 0 {
                    self.line = vec![[0; 2]; 24_000].into();
                    self.d = [0; 2];
                }
            }
        }
    }

    pub fn synth_playing(&self, channel: u32) -> u16 {
        self.synths[channel as usize].playing().into()
    }

    /// `PLAY` and the low half of `POSITION`.
    pub fn sample_playing(&self, channel: u32) -> (u16, u16) {
        self.players[channel as usize].playing.as_ref().map_or((0, 0), |playing| (1, playing.position as u16))
    }

    pub fn samples(&mut self, count: usize) -> Vec<[i16; 2]> {
        (0..count).map(|_| self.sample()).collect()
    }

    fn sample(&mut self) -> [i16; 2] {
        let (mut direct, mut echo) = ([0; 2], [0; 2]);
        let memory = &self.memory;
        let synths = self.synths.iter_mut().map(|synth| {
            let value = synth.sample(memory);
            ([value; 2], [synth.words[4], synth.words[5], synth.words[6]])
        });
        let players = self
            .players
            .iter_mut()
            .map(|player| (player.sample(memory), [player.words[9], player.words[10], player.words[11]]));
        for (value, volumes) in synths.chain(players) {
            for side in 0..2 {
                let v = value[side] * i128::from(volumes[side]);
                direct[side] += v;
                echo[side] += v * i128::from(volumes[2]) >> 8;
            }
        }
        let [_, _, delay, feedback, damp, ..] = self.mixer;
        if delay > 0 {
            let e = self.line[self.line.len() - delay as usize * 48];
            self.d = [0, 1].map(|side| e[side] + (self.d[side] - e[side]) * damp / 256);
            self.line.pop_front();
            self.line.push_back([0, 1].map(|side| limit((echo[side] >> 10) + self.d[side] * feedback / 256)));
        }
        [0, 1].map(|side| {
            let echo = self.d[side] * self.mixer[5 + side] >> 8;
            limit(((direct[side] >> 10) + echo) * self.mixer[side] >> 8) as i16
        })
    }
}
