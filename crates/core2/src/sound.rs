//! Twelve synth channels, eight sample channels, the echo and the mixer.
//!
//! Sound is made at the start of each line: three samples in even lines and two in odd ones. So
//! what a game writes to a register is heard from the next line on.

use crate::machine::Machine;
use crate::memory::{RAM, RAM_END};
use crate::model::Model;
use crate::stop::Stop;
use crate::tables::{FINE_STEP, OCTAVE_STEP, QUARTER_SINE, STRENGTH};
use alloc::vec;
use alloc::vec::Vec;
use core::array;
use slime_state::{Reader, StateError, Value, Writer, check};

pub const SAMPLE_RATE: u32 = 48_000;
pub const SAMPLES_PER_FRAME: usize = 800;
/// The most samples in one line.
const MOST: usize = 3;
const PER_MILLISECOND: u32 = SAMPLE_RATE / 1000;

/// The registers of synth channel 0. The other channels follow.
pub(crate) const SYNTHS: u32 = 0xFF_0300;
const SYNTH_COUNT: usize = 12;
/// The registers of sample channel 0.
const PLAYERS: u32 = 0xFF_0500;
const PLAYER_COUNT: usize = 8;
/// Bytes from the registers of one channel to those of the next, of either kind.
const STRIDE: u32 = 0x20;
/// The registers that all channels share.
const MIXER: u32 = 0xFF_0600;

/// What a volume of 1 is.
const FULL: u16 = 256;
/// The longest delay of the echo, in milliseconds.
const LONGEST_DELAY: u16 = 500;
/// `LOOP` of a sound that plays once.
const NO_LOOP: u32 = 0xFFFF_FFFF;
/// Bits of `FORMAT`.
const WORDS: u16 = 1;
const STEREO: u16 = 2;

/// Positions of a synth channel's registers, in words.
mod synth {
    pub const GATE: usize = 0;
    pub const PITCH: usize = 1;
    pub const INSTRUMENT: usize = 2;
    pub const LEFT: usize = 4;
    pub const ECHO: usize = 6;
    pub const TIMBRE: usize = 7;
    pub const PLAYING: usize = 8;
}

/// Positions of a sample channel's registers, in words.
mod player {
    pub const PLAY: usize = 0;
    pub const FORMAT: usize = 1;
    pub const START: usize = 2;
    pub const LENGTH: usize = 4;
    pub const LOOP: usize = 6;
    pub const RATE: usize = 8;
    pub const LEFT: usize = 9;
    pub const ECHO: usize = 11;
    pub const RELEASE: usize = 12;
    pub const POSITION: usize = 14;
}

/// Positions of the shared registers, in words.
mod mixer {
    pub const MASTER: usize = 0;
    pub const DELAY: usize = 2;
    pub const FEEDBACK: usize = 3;
    pub const DAMP: usize = 4;
    pub const ECHO: usize = 5;
    pub const WORDS: usize = 7;
}

/// Words of an instrument: the connection, the feedback and the address of its custom wave, then
/// its four operators.
const INSTRUMENT_WORDS: usize = 4 + 4 * OPERATOR_WORDS;
const OPERATOR_WORDS: usize = 10;
/// The most that `MULTIPLE` can be: 16 times the channel's pitch.
const MOST_MULTIPLE: u16 = 16 * 256;
/// Bytes in a custom wave.
const WAVE_SIZE: usize = 32;

/// Something that cannot be played.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum SoundError {
    /// An instrument that is at an odd address, or not all in ROM or work RAM.
    Instrument {
        channel: u8,
        address: u32,
    },
    /// A field of an instrument with a value that it cannot have.
    Field {
        channel: u8,
        /// 1 to 4, or 0 for a field of the whole instrument.
        operator: u8,
        field: &'static str,
        value: u16,
        most: u16,
    },
    /// A custom wave that is not all in ROM or work RAM.
    Wave {
        channel: u8,
        address: u32,
    },
    Range {
        channel: u8,
        address: u32,
        size: u64,
    },
    /// 16-bit samples at an odd address.
    Odd {
        channel: u8,
        address: u32,
    },
    Loop {
        channel: u8,
        point: u32,
        length: u32,
    },
}

/// The memory that sound can come from.
#[derive(Clone, Copy)]
struct Source<'a> {
    rom: &'a [u8],
    ram: &'a [u8],
    /// The addresses of their first bytes.
    rom_start: u32,
    ram_start: u32,
}

impl<'a> Source<'a> {
    fn new<M: Model>(rom: &'a [u8], ram: &'a [u8]) -> Source<'a> {
        Source { rom, ram, rom_start: M::ROM.start, ram_start: M::RAM.start }
    }

    /// Memory from an address to the end of its region.
    fn from(self, address: u32) -> &'a [u8] {
        let part = |start, memory: &'a [u8]| {
            memory.get(address.checked_sub(start)? as usize..).filter(|bytes| !bytes.is_empty())
        };
        part(self.rom_start, self.rom).or_else(|| part(self.ram_start, self.ram)).unwrap_or(&[])
    }
}

/// How far a loudness from 0 to 255 is below full, in steps of 1/64 of a halving. 0 is silence.
fn below_full(loudness: u16) -> u32 {
    if loudness == 0 { SILENT } else { u32::from(255 - loudness) * 4 }
}

/// Steps below full at which nothing is left.
const SILENT: u32 = 1024;
/// `rise` at the end of the attack.
const RISEN: u32 = 0x1_0000;

/// The settings of one operator, from its instrument.
#[derive(Clone, Copy, Default, Debug)]
struct Settings {
    wave: u16,
    pulse: u16,
    multiple: u16,
    detune: i16,
    level: u16,
    attack: u16,
    decay: u16,
    sustain: u16,
    fade: u16,
    release: u16,
}

#[derive(Clone, Copy, PartialEq, Eq, Default, Debug)]
enum Stage {
    #[default]
    Silent,
    Attack,
    Decay,
    Fade,
    /// Staying where the decay ended.
    Hold,
    /// Falling from this many steps below full.
    Release(u32),
}

#[derive(Clone, Copy, Default, Debug)]
struct Operator {
    settings: Settings,
    phase: u32,
    noise: u16,
    stage: Stage,
    /// Samples since the stage began, and how many it lasts.
    time: u32,
    length: u32,
    /// The envelope: how much of the attack is done, and how far it has fallen since.
    rise: u32,
    fall: u32,
}

impl Operator {
    fn start(settings: Settings) -> Operator {
        let mut operator = Operator { settings, noise: 0x7FFF, ..Operator::default() };
        if settings.level > 0 {
            operator.begin(Stage::Attack);
        }
        operator
    }

    /// Start a stage, or the first one after it that takes any time.
    fn begin(&mut self, stage: Stage) {
        let Settings { attack, decay, sustain, fade, release, .. } = self.settings;
        let (length, next) = match stage {
            Stage::Attack => (attack, Stage::Decay),
            Stage::Decay => {
                self.rise = RISEN;
                (decay, if fade == 0 { Stage::Hold } else { Stage::Fade })
            }
            Stage::Fade | Stage::Hold => {
                self.fall = below_full(sustain);
                if self.fall == SILENT {
                    self.stage = Stage::Silent;
                    return;
                }
                (fade, Stage::Hold)
            }
            Stage::Release(_) => (release, Stage::Silent),
            Stage::Silent => (0, Stage::Silent),
        };
        (self.stage, self.time) = (stage, 0);
        self.length = u32::from(length) * PER_MILLISECOND;
        if self.length == 0 && !matches!(stage, Stage::Hold | Stage::Silent) {
            self.begin(next);
        }
    }

    fn release(&mut self) {
        if !matches!(self.stage, Stage::Silent | Stage::Release(_)) {
            self.shape();
            self.begin(Stage::Release(self.fall));
        }
    }

    /// Move the envelope to where the next sample needs it.
    #[inline]
    fn shape(&mut self) {
        // 1024 × the longest stage is less than 2^32. A fall changes most samples, so this saves time.
        const _: () = assert!(SILENT as u64 * (0xFFFF * PER_MILLISECOND) as u64 <= u32::MAX as u64);
        let part = |full: u32| full * self.time / self.length;
        match self.stage {
            Stage::Attack => self.rise = (u64::from(RISEN) * u64::from(self.time) / u64::from(self.length)) as u32,
            Stage::Decay => self.fall = part(below_full(self.settings.sustain)),
            Stage::Fade => {
                let from = below_full(self.settings.sustain);
                self.fall = from + part(SILENT - from);
            }
            Stage::Release(from) => self.fall = from + part(SILENT - from),
            Stage::Hold | Stage::Silent => {}
        }
    }

    /// Count a sample, and go to the next stage if this one is over.
    #[inline]
    fn pass(&mut self) {
        if matches!(self.stage, Stage::Hold | Stage::Silent) {
            return;
        }
        self.time += 1;
        if self.time == self.length {
            match self.stage {
                Stage::Attack => self.begin(Stage::Decay),
                Stage::Decay if self.settings.fade > 0 => self.begin(Stage::Fade),
                Stage::Decay => self.begin(Stage::Hold),
                _ => self.stage = Stage::Silent,
            }
        }
    }

    /// The next sample, from -32,768 to 32,767. `modulation` moves the phase: 32,768 is 4 cycles.
    #[inline]
    fn sample(&mut self, modulation: i32, voice: &Voice, custom: &[u8]) -> i32 {
        if self.stage == Stage::Silent {
            return 0;
        }
        self.shape();
        let phase = self.phase.wrapping_add((modulation << 19) as u32);
        let sign = |high: bool| if high { 32_767 } else { -32_767 };
        let wave = match self.settings.wave {
            0 => sign(phase >> 24 < voice.pulse),
            1 => {
                let t = (phase >> 15) as i32;
                if t < 0x1_0000 { t - 0x8000 } else { 0x1_7FFF - t }
            }
            2 => (phase >> 16) as i32 - 0x8000,
            3 => sine(phase),
            4 => sign(self.noise & 1 == 1),
            // It was all there when the note began, and memory does not move.
            _ => custom.get((phase >> 27) as usize).map_or(0, |value| i32::from(*value as i8) * 256),
        };
        let below = voice.below + self.fall;
        let strength = if below < SILENT { STRENGTH[(below % 64) as usize] >> (below / 64) } else { 0 };
        let strength = ((u64::from(strength) * u64::from(self.rise)) >> 16) as i32;

        let end = u64::from(self.phase) + voice.step;
        if self.settings.wave == 4 {
            for _ in u64::from(self.phase) >> 28..end >> 28 {
                self.noise = self.noise >> 1 | ((self.noise ^ self.noise >> 1) & 1) << 14;
            }
        }
        self.phase = end as u32;
        self.pass();
        (wave * strength) >> 16
    }
}

fn sine(phase: u32) -> i32 {
    let (half, at) = (phase >> 31, (phase >> 20 & 0x7FF) as usize);
    let value = i32::from(QUARTER_SINE[if at > 1024 { 2048 - at } else { at }]);
    if half == 0 { value } else { -value }
}

/// What an operator needs for each sample, worked out from its settings and the channel's registers.
#[derive(Clone, Copy, Default, Debug)]
struct Voice {
    step: u64,
    /// How far its level is below full.
    below: u32,
    pulse: u32,
}

#[derive(Clone, Copy, Default, Debug)]
struct Synth {
    registers: [u16; synth::PLAYING],
    connection: u16,
    feedback: u16,
    custom: u32,
    operators: [Operator; 4],
    voices: [Voice; 4],
    /// The last two samples of the first operator.
    before: [i32; 2],
}

/// Whether each operator is heard, for each connection. The others only change how those sound.
const HEARD: [[bool; 4]; 8] = {
    const N: bool = false;
    const Y: bool = true;
    [[N, N, N, Y], [N, N, N, Y], [N, N, N, Y], [N, N, N, Y], [N, Y, N, Y], [N, Y, Y, Y], [N, Y, Y, Y], [Y, Y, Y, Y]]
};

impl Synth {
    /// The channel as it would be right after starting its instrument.
    fn start(&self, channel: u8, memory: Source) -> Result<Synth, Stop> {
        let address = pair(&self.registers, synth::INSTRUMENT);
        let record = memory.from(address).get(..INSTRUMENT_WORDS * 2).filter(|_| address.is_multiple_of(2));
        let Some(record) = record else { return Err(Stop::Sound(SoundError::Instrument { channel, address })) };
        let words: [u16; INSTRUMENT_WORDS] = array::from_fn(|i| u16::from_le_bytes([record[i * 2], record[i * 2 + 1]]));
        let check = |operator, field, value, most| {
            let error = SoundError::Field { channel, operator, field, value, most };
            if value <= most { Ok(value) } else { Err(Stop::Sound(error)) }
        };
        let custom = pair(&words, 2);
        let mut operators = [Operator::default(); 4];
        for (number, operator) in (1..).zip(&mut operators) {
            let words = &words[4 + (usize::from(number) - 1) * OPERATOR_WORDS..];
            let settings = Settings {
                wave: check(number, "WAVE", words[0], 5)?,
                pulse: check(number, "PULSE", words[1], 256)?,
                multiple: check(number, "MULTIPLE", words[2], MOST_MULTIPLE)?,
                detune: words[3] as i16,
                level: check(number, "LEVEL", words[4], 255)?,
                attack: words[5],
                decay: words[6],
                sustain: check(number, "SUSTAIN", words[7], 255)?,
                fade: words[8],
                release: words[9],
            };
            if settings.wave == 5 && settings.level > 0 && memory.from(custom).len() < WAVE_SIZE {
                return Err(Stop::Sound(SoundError::Wave { channel, address: custom }));
            }
            *operator = Operator::start(settings);
        }
        let mut synth = Synth {
            registers: self.registers,
            connection: check(0, "CONNECTION", words[0], 7)?,
            feedback: check(0, "FEEDBACK", words[1], 7)?,
            custom,
            operators,
            voices: Default::default(),
            before: [0; 2],
        };
        synth.tune();
        Ok(synth)
    }

    /// Work out the voices again, after a change to the pitch, the timbre or the instrument.
    fn tune(&mut self) {
        self.voices = array::from_fn(|number| self.voice(number));
    }

    fn is_playing(&self) -> bool {
        let heard = HEARD[usize::from(self.connection)];
        self.operators.iter().zip(heard).any(|(operator, heard)| heard && operator.stage != Stage::Silent)
    }

    fn voice(&self, number: usize) -> Voice {
        let Operator { settings, .. } = &self.operators[number];
        let timbre = i32::from(self.registers[synth::TIMBRE] as i16);
        let pitch = i32::from(self.registers[synth::PITCH]) + i32::from(settings.detune);
        let pitch = pitch.clamp(0, 0x7FFF) as usize;
        let (note, fine) = (pitch >> 8, pitch & 255);
        let step = (u64::from(OCTAVE_STEP[note % 12]) * u64::from(FINE_STEP[fine])) >> (26 - note / 12);
        let mut level = i32::from(settings.level);
        if !HEARD[usize::from(self.connection)][number] {
            level = (level + timbre).clamp(0, 255);
        }
        Voice {
            step: (step * u64::from(settings.multiple)) >> 8,
            below: below_full(level as u16),
            pulse: (i32::from(settings.pulse) + timbre).clamp(0, 256) as u32,
        }
    }

    /// Add the next samples to the mix.
    fn play(&mut self, mix: &mut [Mix], memory: Source) {
        if !self.is_playing() {
            return;
        }
        let voices = self.voices;
        let custom = memory.from(self.custom);
        for mix in mix {
            let [first, second, third, fourth] = &mut self.operators;
            let echo = if self.feedback == 0 { 0 } else { (self.before[0] + self.before[1]) >> (9 - self.feedback) };
            let a = first.sample(echo, &voices[0], custom);
            self.before = [a, self.before[0]];
            let mut b = |modulation| second.sample(modulation, &voices[1], custom);
            let mut c = |modulation| third.sample(modulation, &voices[2], custom);
            let mut d = |modulation| fourth.sample(modulation, &voices[3], custom);
            let value = match self.connection {
                0 => d(c(b(a))),
                1 => d(c(a + b(0))),
                2 => {
                    let b = b(0);
                    d(a + c(b))
                }
                3 => {
                    let b = b(a);
                    d(b + c(0))
                }
                4 => b(a) + d(c(0)),
                5 => b(a) + c(a) + d(a),
                6 => b(a) + c(0) + d(0),
                _ => a + b(0) + c(0) + d(0),
            };
            mix.add([value; 2], &self.registers[synth::LEFT..]);
        }
    }
}

/// What a sample channel plays, as its registers were when it started.
#[derive(Clone, Copy, Debug)]
struct Playing {
    format: u16,
    start: u32,
    length: u32,
    loop_point: u32,
    position: u32,
    /// How far it is on the way to the next sample, of `SAMPLE_RATE`.
    counter: u32,
    /// Samples since it was told to stop, and how many it takes to.
    stopping: Option<(u32, u32)>,
}

impl Playing {
    /// The left and right sample at a position, or silence after the last one.
    #[inline]
    fn at(&self, position: u32, memory: &[u8]) -> [i32; 2] {
        let sides = if self.format & STEREO == 0 { 1 } else { 2 };
        let sample = |side: usize| {
            let at = position as usize * sides + side;
            if self.format & WORDS == 0 {
                memory.get(at).map_or(0, |value| i32::from(*value as i8) * 256)
            } else {
                memory.get(at * 2..at * 2 + 2).map_or(0, |bytes| i16::from_le_bytes([bytes[0], bytes[1]]).into())
            }
        };
        if position >= self.length { [0; 2] } else { [sample(0), sample(sides - 1)] }
    }

    /// The position after this one. At the end of a sound that plays once, it is past the last sample.
    fn next(&self) -> u32 {
        let next = self.position + 1;
        if next == self.length && self.loop_point != NO_LOOP { self.loop_point } else { next }
    }
}

#[derive(Clone, Copy, Default, Debug)]
struct Player {
    registers: [u16; player::POSITION],
    playing: Option<Playing>,
}

impl Player {
    /// What the channel would play if it started now. Nothing if the sound has no samples.
    fn start(&self, channel: u8, memory: Source) -> Result<Option<Playing>, Stop> {
        let [start, length, loop_point] =
            [player::START, player::LENGTH, player::LOOP].map(|at| pair(&self.registers, at));
        let bad = |error| Err(Stop::Sound(error));
        if length == 0 {
            return Ok(None);
        }
        let format = self.registers[player::FORMAT];
        let size = u64::from(length) << (format & WORDS) << (format >> 1);
        if format & WORDS != 0 && !start.is_multiple_of(2) {
            return bad(SoundError::Odd { channel, address: start });
        }
        if size > memory.from(start).len() as u64 {
            return bad(SoundError::Range { channel, address: start, size });
        }
        if loop_point != NO_LOOP && loop_point >= length {
            return bad(SoundError::Loop { channel, point: loop_point, length });
        }
        Ok(Some(Playing { format, start, length, loop_point, position: 0, counter: 0, stopping: None }))
    }

    fn stop(&mut self) {
        let length = u32::from(self.registers[player::RELEASE]) * PER_MILLISECOND;
        match &mut self.playing {
            Some(playing) if length > 0 => {
                playing.stopping.get_or_insert((0, length));
            }
            _ => self.playing = None,
        }
    }

    fn play(&mut self, mix: &mut [Mix], memory: Source) {
        for mix in mix {
            let Some(playing) = &mut self.playing else { return };
            let memory = memory.from(playing.start);
            let (now, next) = (playing.at(playing.position, memory), playing.at(playing.next(), memory));
            let mut value = array::from_fn(|side| {
                let way = i64::from(next[side] - now[side]) * i64::from(playing.counter);
                now[side] + way.div_euclid(SAMPLE_RATE.into()) as i32
            });
            playing.counter += u32::from(self.registers[player::RATE]);
            if playing.counter >= SAMPLE_RATE {
                playing.counter -= SAMPLE_RATE;
                playing.position = playing.next();
            }
            let mut over = playing.position == playing.length;
            if let Some((time, length)) = &mut playing.stopping {
                let left = (u64::from(*length - *time) * 0x1_0000 / u64::from(*length)) as i64;
                value = value.map(|value| ((i64::from(value) * left) >> 16) as i32);
                *time += 1;
                over |= time == length;
            }
            if over {
                self.playing = None;
            }
            mix.add(value, &self.registers[player::LEFT..]);
        }
    }
}

/// One sample of everything together, left and right.
#[derive(Clone, Copy, Default)]
struct Mix {
    direct: [i64; 2],
    /// What goes into the echo.
    echo: [i64; 2],
}

impl Mix {
    /// Add a channel, given its registers from the left volume on: left, right and echo.
    #[inline]
    fn add(&mut self, value: [i32; 2], volumes: &[u16]) {
        for side in 0..2 {
            let value = i64::from(value[side]) * i64::from(volumes[side]);
            self.direct[side] += value;
            self.echo[side] += (value * i64::from(volumes[2])) >> 8;
        }
    }
}

/// The delay line. It is not in any memory that a game can see.
#[derive(Clone, Debug)]
struct Echo {
    line: Vec<[i16; 2]>,
    /// Where the next sample goes.
    at: usize,
    /// What came out of the line last, after `ECHO_DAMP`.
    damped: [i32; 2],
}

impl Echo {
    fn clear(&mut self) {
        self.line.fill([0; 2]);
        self.damped = [0; 2];
    }

    /// Put a sample in and get one from `delay` milliseconds ago.
    fn pass(&mut self, input: [i64; 2], registers: &[u16; mixer::WORDS]) -> [i32; 2] {
        let delay = usize::from(registers[mixer::DELAY]) * PER_MILLISECOND as usize;
        if delay == 0 {
            return [0; 2];
        }
        let old = self.line[(self.at + self.line.len() - delay) % self.line.len()];
        let damp = i32::from(registers[mixer::DAMP]);
        let feedback = i64::from(registers[mixer::FEEDBACK]);
        for side in 0..2 {
            // Both of these round toward where they are going, so the echo dies away completely.
            let old = i32::from(old[side]);
            self.damped[side] = old + (self.damped[side] - old) * damp / 256;
            let back = i64::from(self.damped[side]) * feedback / 256;
            self.line[self.at][side] = clamp((input[side] >> 10) + back);
        }
        self.at = (self.at + 1) % self.line.len();
        self.damped
    }
}

fn clamp(value: i64) -> i16 {
    value.clamp(i16::MIN.into(), i16::MAX.into()) as i16
}

/// Two words as one number.
fn pair(words: &[u16], at: usize) -> u32 {
    u32::from(words[at]) | u32::from(words[at + 1]) << 16
}

/// A register of the sound unit. Each has the number of its word, and a channel if it belongs to one.
#[derive(Clone, Copy)]
enum Register {
    Synth(usize, usize),
    Player(usize, usize),
    Mixer(usize),
}

impl Register {
    /// The register at an even address, if there is one.
    fn at(address: u32) -> Option<Register> {
        let place = |first: u32| {
            let offset = address.checked_sub(first)?;
            Some(((offset / STRIDE) as usize, (offset % STRIDE / 2) as usize))
        };
        if let Some((0, word)) = place(MIXER) {
            return (word < mixer::WORDS).then_some(Register::Mixer(word));
        }
        if let Some((channel, word)) = place(PLAYERS).filter(|(channel, _)| *channel < PLAYER_COUNT) {
            // There is nothing between RELEASE and POSITION.
            return (word != player::RELEASE + 1).then_some(Register::Player(channel, word));
        }
        let (channel, word) = place(SYNTHS)?;
        (channel < SYNTH_COUNT && word <= synth::PLAYING).then_some(Register::Synth(channel, word))
    }

    /// Whether a register that can be written can hold a value.
    fn accepts(self, value: u16) -> bool {
        let limit = match self {
            Register::Synth(_, synth::GATE) | Register::Player(_, player::PLAY) => 1,
            Register::Synth(_, synth::TIMBRE) => return (-255..=255).contains(&(value as i16)),
            Register::Synth(_, synth::PITCH) => 0x7FFF,
            Register::Synth(_, synth::LEFT..=synth::ECHO) => FULL,
            Register::Player(_, player::LEFT..=player::ECHO) => FULL,
            Register::Player(_, player::FORMAT) => WORDS | STEREO,
            Register::Player(_, player::RATE) => SAMPLE_RATE as u16,
            Register::Mixer(mixer::DELAY) => LONGEST_DELAY,
            // With 256, the echo would never end.
            Register::Mixer(mixer::FEEDBACK | mixer::DAMP) => FULL - 1,
            Register::Mixer(_) => FULL,
            _ => 0xFFFF,
        };
        value <= limit
    }
}

#[derive(Clone, Debug)]
pub(crate) struct Sound {
    synths: [Synth; SYNTH_COUNT],
    players: [Player; PLAYER_COUNT],
    mixer: [u16; mixer::WORDS],
    echo: Echo,
    /// Left and right, waiting for a tool to take them.
    output: Vec<[i16; 2]>,
}

impl Sound {
    pub fn new() -> Sound {
        // Both master volumes are full at reset.
        let mut mixer = [0; mixer::WORDS];
        mixer[mixer::MASTER..][..2].fill(FULL);
        let line = vec![[0; 2]; usize::from(LONGEST_DELAY) * PER_MILLISECOND as usize];
        Sound {
            synths: Default::default(),
            players: Default::default(),
            mixer,
            echo: Echo { line, at: 0, damped: [0; 2] },
            output: Vec::new(),
        }
    }

    pub fn has_register(address: u32) -> bool {
        Register::at(address).is_some()
    }

    pub fn load(&self, address: u32) -> u16 {
        match Register::at(address) {
            Some(Register::Synth(channel, synth::PLAYING)) => self.synths[channel].is_playing().into(),
            Some(Register::Synth(channel, word)) => self.synths[channel].registers[word],
            Some(Register::Player(channel, word)) => {
                let Player { registers, playing } = &self.players[channel];
                let position = playing.map_or(0, |playing| playing.position);
                match word {
                    player::PLAY => playing.is_some().into(),
                    player::POSITION => position as u16,
                    _ if word > player::POSITION => (position >> 16) as u16,
                    _ => registers[word],
                }
            }
            Some(Register::Mixer(word)) => self.mixer[word],
            None => 0,
        }
    }

    /// Add a line's samples to the output.
    fn make(&mut self, count: usize, memory: Source) {
        let mut mix = [Mix::default(); MOST];
        let mix = &mut mix[..count];
        self.synths.iter_mut().for_each(|synth| synth.play(mix, memory));
        self.players.iter_mut().for_each(|player| player.play(mix, memory));
        for Mix { direct, echo } in mix {
            let back = self.echo.pass(*echo, &self.mixer);
            self.output.push(array::from_fn(|side| {
                let echo = (i64::from(back[side]) * i64::from(self.mixer[mixer::ECHO + side])) >> 8;
                clamp((((direct[side] >> 10) + echo) * i64::from(self.mixer[mixer::MASTER + side])) >> 8)
            }));
        }
    }
}

/// For save states.
impl Sound {
    pub fn write(&self, to: &mut Writer) {
        // The sound that waits for a tool is not part of the console.
        let Sound { synths, players, mixer, echo, output: _ } = self;
        synths.iter().for_each(|synth| synth.write(to));
        players.iter().for_each(|player| player.write(to));
        to.value(mixer);
        let Echo { line, at, damped } = echo;
        to.value(&(*at as u32));
        // These are 16-bit samples, or between two of them.
        to.value(&damped.map(|value| value as i16));
        to.space(line.len() * 4, |space| {
            for (bytes, sample) in space.as_chunks_mut::<2>().0.iter_mut().zip(line.iter().flatten()) {
                *bytes = sample.to_le_bytes();
            }
        });
    }

    /// `rom_size` is that of the cartridge.
    pub fn read(from: &mut Reader, rom_size: usize) -> Result<Sound, StateError> {
        let mut sound = Sound::new();
        for (channel, synth) in sound.synths.iter_mut().enumerate() {
            *synth = Synth::read(from, channel)?;
        }
        for (channel, player) in sound.players.iter_mut().enumerate() {
            *player = Player::read(from, channel, rom_size)?;
        }
        sound.mixer = read_registers(from, Register::Mixer)?;
        let at: u32 = from.value()?;
        sound.echo.at = at as usize;
        check(sound.echo.at < sound.echo.line.len(), "the echo")?;
        sound.echo.damped = from.value::<[i16; 2]>()?.map(i32::from);
        let line = from.bytes(sound.echo.line.len() * 4)?;
        for (sample, bytes) in sound.echo.line.iter_mut().flatten().zip(line.as_chunks().0) {
            *sample = i16::from_le_bytes(*bytes);
        }
        Ok(sound)
    }
}

/// Registers from a save state. `register` gives the one for each word.
fn read_registers<const COUNT: usize>(
    from: &mut Reader,
    register: impl Fn(usize) -> Register,
) -> Result<[u16; COUNT], StateError> {
    let registers: [u16; COUNT] = from.value()?;
    let good = registers.iter().enumerate().all(|(word, value)| register(word).accepts(*value));
    check(good, "the sound registers")?;
    Ok(registers)
}

impl Synth {
    fn write(&self, to: &mut Writer) {
        // The voices follow from the rest.
        let Synth { registers, connection, feedback, custom, operators, voices: _, before } = self;
        to.value(registers);
        to.value(&[*connection, *feedback]);
        to.value(custom);
        operators.iter().for_each(|operator| operator.write(to));
        to.value(&before.map(|value| value as i16));
    }

    fn read(from: &mut Reader, channel: usize) -> Result<Synth, StateError> {
        let registers = read_registers(from, |word| Register::Synth(channel, word))?;
        let [connection, feedback]: [u16; 2] = from.value()?;
        check(connection <= 7 && feedback <= 7, "an instrument")?;
        let mut synth = Synth { registers, connection, feedback, custom: from.value()?, ..Synth::default() };
        for operator in &mut synth.operators {
            *operator = Operator::read(from)?;
        }
        synth.before = from.value::<[i16; 2]>()?.map(i32::from);
        synth.tune();
        Ok(synth)
    }
}

impl Operator {
    fn write(&self, to: &mut Writer) {
        let Operator { settings, phase, noise, stage, time, length, rise, fall } = self;
        let Settings { wave, pulse, multiple, detune, level, attack, decay, sustain, fade, release } = *settings;
        to.value(&[wave, pulse, multiple, detune as u16, level, attack, decay, sustain, fade, release]);
        to.value(phase);
        to.value(noise);
        let (code, start) = match *stage {
            Stage::Silent => (0u16, 0),
            Stage::Attack => (1, 0),
            Stage::Decay => (2, 0),
            Stage::Fade => (3, 0),
            Stage::Hold => (4, 0),
            Stage::Release(start) => (5, start),
        };
        to.value(&code);
        to.value(&[start, *time, *length, *rise, *fall]);
    }

    fn read(from: &mut Reader) -> Result<Operator, StateError> {
        let [wave, pulse, multiple, detune, level, attack, decay, sustain, fade, release]: [u16; 10] = from.value()?;
        let good = wave <= 5 && pulse <= 256 && multiple <= MOST_MULTIPLE && level <= 255 && sustain <= 255;
        check(good, "an instrument")?;
        let detune = detune as i16;
        let settings = Settings { wave, pulse, multiple, detune, level, attack, decay, sustain, fade, release };
        let (phase, noise) = (from.value()?, from.value()?);
        let code: u16 = from.value()?;
        let [start, time, length, rise, fall]: [u32; 5] = from.value()?;
        let stage = match code {
            0 => Stage::Silent,
            1 => Stage::Attack,
            2 => Stage::Decay,
            3 => Stage::Fade,
            4 => Stage::Hold,
            5 => Stage::Release(start),
            _ => return Err(StateError::Damaged("an envelope")),
        };
        let has_end = !matches!(stage, Stage::Silent | Stage::Hold);
        let good = start <= SILENT
            && rise <= RISEN
            && fall <= SILENT
            && (!has_end || time < length && length <= u32::from(u16::MAX) * PER_MILLISECOND);
        check(good, "an envelope")?;
        Ok(Operator { settings, phase, noise, stage, time, length, rise, fall })
    }
}

impl Player {
    fn write(&self, to: &mut Writer) {
        let Player { registers, playing } = self;
        to.value(registers);
        to.value(&playing.is_some());
        let nothing =
            Playing { format: 0, start: 0, length: 0, loop_point: 0, position: 0, counter: 0, stopping: None };
        let Playing { format, start, length, loop_point, position, counter, stopping } = playing.unwrap_or(nothing);
        to.value(&format);
        to.value(&[start, length, loop_point, position, counter]);
        to.value(&stopping.is_some());
        let (time, most) = stopping.unwrap_or((0, 0));
        to.value(&[time, most]);
    }

    fn read(from: &mut Reader, channel: usize, rom_size: usize) -> Result<Player, StateError> {
        let registers = read_registers(from, |word| Register::Player(channel, word))?;
        let is_playing = bool::read(from)?;
        let format: u16 = from.value()?;
        let [start, length, loop_point, position, counter]: [u32; 5] = from.value()?;
        let is_stopping = bool::read(from)?;
        let [time, most]: [u32; 2] = from.value()?;
        if !is_playing {
            return Ok(Player { registers, playing: None });
        }
        let region_end = if start < RAM { rom_size as u64 } else { RAM_END.into() };
        let good = format <= WORDS | STEREO
            && length > 0
            && u64::from(start) + (u64::from(length) << (format & WORDS) << (format >> 1)) <= region_end
            && (loop_point == NO_LOOP || loop_point < length)
            && position < length
            && counter < SAMPLE_RATE
            && (!is_stopping || time < most);
        check(good, "what a sample channel plays")?;
        let stopping = is_stopping.then_some((time, most));
        Ok(Player {
            registers,
            playing: Some(Playing { format, start, length, loop_point, position, counter, stopping }),
        })
    }
}

impl<M: Model> Machine<M> {
    /// Make the sound that is due at the start of a line.
    pub(crate) fn make_sound(&mut self, line: u16) {
        let due = |line: u64| (line * SAMPLES_PER_FRAME as u64).div_ceil(M::LINES);
        let count = due(u64::from(line) + 1) - due(line.into());
        let memory = Source::new::<M>(&self.cart.rom, &self.ram);
        self.sound.make(count as usize, memory);
    }

    /// Whether a register of the sound unit can take a value now.
    pub(crate) fn check_sound(&self, address: u32, value: u16) -> Result<(), Stop> {
        let memory = Source::new::<M>(&self.cart.rom, &self.ram);
        let register = match Register::at(address) {
            Some(Register::Synth(_, synth::PLAYING..) | Register::Player(_, player::POSITION..)) | None => {
                return Err(Stop::ReadOnly(address));
            }
            Some(register) => register,
        };
        match register {
            Register::Synth(channel, synth::GATE) if value == 1 => {
                self.sound.synths[channel].start(channel as u8, memory).map(|_| ())
            }
            Register::Player(channel, player::PLAY) if value == 1 => {
                self.sound.players[channel].start(channel as u8, memory).map(|_| ())
            }
            _ if register.accepts(value) => Ok(()),
            _ => Err(Stop::BadValue { address, value }),
        }
    }

    /// Write to a register of the sound unit after `check_sound` has allowed it.
    pub(crate) fn store_sound(&mut self, address: u32, value: u16) {
        let memory = Source::new::<M>(&self.cart.rom, &self.ram);
        match Register::at(address) {
            Some(Register::Synth(channel, word)) => {
                let synth = &mut self.sound.synths[channel];
                synth.registers[word] = value;
                if word == synth::GATE && value == 1 {
                    *synth = synth.start(channel as u8, memory).unwrap_or(*synth);
                } else if word == synth::PITCH || word == synth::TIMBRE {
                    synth.tune();
                } else if word == synth::GATE {
                    synth.operators.iter_mut().for_each(Operator::release);
                }
            }
            Some(Register::Player(channel, word)) => {
                let player = &mut self.sound.players[channel];
                player.registers[word] = value;
                if word == player::PLAY && value == 1 {
                    player.playing = player.start(channel as u8, memory).unwrap_or(None);
                } else if word == player::PLAY {
                    player.stop();
                }
            }
            Some(Register::Mixer(word)) => {
                self.sound.mixer[word] = value;
                if word == mixer::DELAY && value == 0 {
                    self.sound.echo.clear();
                }
            }
            None => {}
        }
    }

    /// Take the sound made since this was last called: left and right for each sample, 48,000 per
    /// second. Until then it waits in memory.
    pub fn take_samples(&mut self) -> Vec<[i16; 2]> {
        core::mem::take(&mut self.sound.output)
    }
}
