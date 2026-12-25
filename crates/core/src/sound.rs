//! Six synth channels, two PCM channels and the mixer, one sample at a time.

use crate::machine::Machine;
use crate::stop::Stop;
use crate::tables::{FINE_STEP, NOTE_STEP, SINE};
use alloc::vec;
use alloc::vec::Vec;
use slime_state::{Reader, StateError, Value, Writer, check};

pub const SAMPLE_RATE: u32 = 48_000;
pub const SAMPLES_PER_FRAME: usize = 800;

const SYNTHS: usize = 6;
const PCMS: usize = 2;
const AUDIO_SIZE: usize = 0x1_0000;
const NO_LOOP: u16 = 0xFFFF;
/// Bytes in a custom wave.
const WAVE_SIZE: usize = 32;

/// A sound that cannot be played.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum SoundError {
    /// A custom wave runs past the end of audio RAM.
    Wave {
        channel: u8,
        address: u16,
    },
    PcmRange {
        channel: u8,
        start: u16,
        length: u16,
    },
    PcmLoop {
        channel: u8,
        point: u16,
        length: u16,
    },
    PcmRate {
        channel: u8,
        rate: u16,
    },
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Stage {
    Silent,
    Attack,
    Decay,
    Sustain,
    /// Falling from this level.
    Release(u8),
}

/// Positions of a synth channel's registers.
mod synth {
    pub const GATE: usize = 0;
    pub const WAVE: usize = 1;
    pub const PITCH: usize = 2;
    pub const NOTE: usize = 3;
    pub const PULSE: usize = 4;
    pub const ATTACK: usize = 5;
    pub const DECAY: usize = 6;
    pub const SUSTAIN: usize = 7;
    pub const RELEASE: usize = 8;
    pub const LEFT: usize = 9;
    pub const RIGHT: usize = 10;
    pub const WAVE_ADDRESS: usize = 11;
    pub const LEVEL: usize = 13;
}

/// Positions of a PCM channel's registers.
mod pcm {
    pub const PLAY: usize = 0;
    pub const LEFT: usize = 1;
    pub const RIGHT: usize = 2;
    pub const START: usize = 3;
    pub const LENGTH: usize = 5;
    pub const LOOP: usize = 7;
    pub const RATE: usize = 9;
    pub const POSITION: usize = 11;
}

fn word(registers: &[u8], at: usize) -> u16 {
    u16::from_le_bytes([registers[at], registers[at + 1]])
}

#[derive(Clone, Debug)]
struct Synth {
    registers: [u8; synth::LEVEL],
    phase: u32,
    noise: u16,
    stage: Stage,
    /// Samples since the stage began, and how many it lasts. Sustain has no end.
    time: u32,
    length: u32,
}

impl Synth {
    const NEW: Synth =
        Synth { registers: [0; synth::LEVEL], phase: 0, noise: 0x7FFF, stage: Stage::Silent, time: 0, length: 0 };

    fn store(&mut self, at: usize, value: u8) {
        self.registers[at] = value;
        if at == synth::GATE {
            match (value, self.stage) {
                (1, _) => {
                    (self.phase, self.noise) = (0, 0x7FFF);
                    self.begin(Stage::Attack);
                }
                (_, Stage::Silent | Stage::Release(_)) => {}
                _ => self.begin(Stage::Release(self.level())),
            }
        }
    }

    /// Start a stage, or the first one after it that lasts longer than 0 frames.
    fn begin(&mut self, stage: Stage) {
        let (length, next) = match stage {
            Stage::Attack => (synth::ATTACK, Stage::Decay),
            Stage::Decay => (synth::DECAY, Stage::Sustain),
            Stage::Release(_) => (synth::RELEASE, Stage::Silent),
            Stage::Sustain | Stage::Silent => {
                self.stage = stage;
                return;
            }
        };
        (self.stage, self.time) = (stage, 0);
        self.length = u32::from(self.registers[length]) * SAMPLES_PER_FRAME as u32;
        if self.length == 0 {
            self.begin(next);
        }
    }

    fn level(&self) -> u8 {
        let sustain = self.registers[synth::SUSTAIN];
        let part = |full: u8| (u32::from(full) * self.time / self.length) as u8;
        match self.stage {
            Stage::Silent => 0,
            Stage::Attack => part(255),
            Stage::Decay => 255 - part(255 - sustain),
            Stage::Sustain => sustain,
            Stage::Release(from) => from - part(from),
        }
    }

    /// The value of the next sample before volume, from -128 × 255 to 127 × 255.
    fn sample(&mut self, channel: u8, audio: &[u8]) -> Result<i32, Stop> {
        if self.stage == Stage::Silent {
            return Ok(0);
        }
        let phase = self.phase;
        let sign = |high: bool| if high { 127 } else { -127 };
        let wave = match self.registers[synth::WAVE] {
            0 => sign(phase >> 24 < self.registers[synth::PULSE].into()),
            1 => {
                let t = (phase >> 23) as i32;
                if t < 256 { t - 128 } else { 383 - t }
            }
            2 => (phase >> 24) as i32 - 128,
            3 => SINE[(phase >> 24) as usize].into(),
            4 => sign(self.noise & 1 == 1),
            _ => {
                let address = word(&self.registers, synth::WAVE_ADDRESS);
                match audio[address.into()..].get(..WAVE_SIZE) {
                    Some(wave) => (wave[(phase >> 27) as usize] as i8).into(),
                    None => return Err(Stop::Sound(SoundError::Wave { channel, address })),
                }
            }
        };
        let value = wave * i32::from(self.level());

        let (note, fine) = (self.registers[synth::NOTE], self.registers[synth::PITCH]);
        let step = (u64::from(NOTE_STEP[usize::from(note)]) * u64::from(FINE_STEP[usize::from(fine)])) >> 16;
        let end = u64::from(phase) + step;
        for _ in u64::from(phase) >> 28..end >> 28 {
            self.noise = self.noise >> 1 | ((self.noise ^ self.noise >> 1) & 1) << 14;
        }
        self.phase = end as u32;
        if self.stage != Stage::Sustain {
            self.time += 1;
            if self.time == self.length {
                self.begin(match self.stage {
                    Stage::Attack => Stage::Decay,
                    Stage::Decay => Stage::Sustain,
                    _ => Stage::Silent,
                });
            }
        }
        Ok(value)
    }
}

/// What a PCM channel is playing, as its registers were when it started.
#[derive(Clone, Copy, Debug)]
struct Playing {
    start: u16,
    length: u16,
    loop_point: u16,
    rate: u16,
    position: u16,
    counter: u32,
}

#[derive(Clone, Debug)]
struct Pcm {
    registers: [u8; pcm::POSITION],
    playing: Option<Playing>,
}

impl Pcm {
    const NEW: Pcm = Pcm { registers: [0; pcm::POSITION], playing: None };

    /// Check whether the channel could start now.
    fn check(&self, channel: u8) -> Result<Playing, Stop> {
        let [start, length, loop_point, rate] =
            [pcm::START, pcm::LENGTH, pcm::LOOP, pcm::RATE].map(|at| word(&self.registers, at));
        let bad = |error| Err(Stop::Sound(error));
        if usize::from(start) + usize::from(length) > AUDIO_SIZE {
            return bad(SoundError::PcmRange { channel, start, length });
        }
        if loop_point != NO_LOOP && loop_point >= length {
            return bad(SoundError::PcmLoop { channel, point: loop_point, length });
        }
        if !(1..=SAMPLE_RATE).contains(&rate.into()) {
            return bad(SoundError::PcmRate { channel, rate });
        }
        Ok(Playing { start, length, loop_point, rate, position: 0, counter: 0 })
    }

    fn store(&mut self, at: usize, value: u8) {
        self.registers[at] = value;
        if at == pcm::PLAY {
            self.playing = if value == 1 { self.check(0).ok().filter(|playing| playing.length > 0) } else { None };
        }
    }

    fn sample(&mut self, audio: &[u8]) -> i32 {
        let Some(playing) = &mut self.playing else { return 0 };
        let value = audio[usize::from(playing.start) + usize::from(playing.position)] as i8;
        playing.counter += u32::from(playing.rate);
        if playing.counter >= SAMPLE_RATE {
            playing.counter -= SAMPLE_RATE;
            playing.position += 1;
            if playing.position == playing.length {
                playing.position = playing.loop_point;
                if playing.loop_point == NO_LOOP {
                    self.playing = None;
                }
            }
        }
        i32::from(value) * 255
    }
}

/// A register of the sound unit.
#[derive(Clone, Copy)]
pub(crate) enum Register {
    Synth(usize, usize),
    Pcm(usize, usize),
    /// Left is 0 and right is 1.
    Master(usize),
}

impl Register {
    /// The register at an address, if there is one.
    pub fn at(address: u16) -> Option<Register> {
        let (channel, at) = (usize::from(address >> 4 & 15), usize::from(address & 15));
        match address {
            0xFE00..=0xFE5F if at <= synth::LEVEL => Some(Register::Synth(channel, at)),
            0xFE60..=0xFE7F if at <= pcm::POSITION + 1 => Some(Register::Pcm(channel - SYNTHS, at)),
            0xFE80 | 0xFE81 => Some(Register::Master(at)),
            _ => None,
        }
    }
}

#[derive(Clone, Debug)]
pub(crate) struct Sound {
    synths: [Synth; SYNTHS],
    pcms: [Pcm; PCMS],
    master: [u8; 2],
    /// Samples since reset.
    taken: u64,
    /// Left and right, waiting for a tool to take them.
    output: Vec<[i16; 2]>,
}

impl Sound {
    /// At reset, with the silent sample of cycle 0 already taken.
    pub fn new() -> Sound {
        Sound { synths: [Synth::NEW; SYNTHS], pcms: [Pcm::NEW; PCMS], master: [255; 2], taken: 1, output: vec![[0; 2]] }
    }

    /// The cycle on which the next sample is taken.
    pub fn next_sample(&self) -> u64 {
        self.taken * 1024 / 5
    }

    pub fn load(&self, register: Register) -> u8 {
        match register {
            Register::Synth(channel, synth::LEVEL) => self.synths[channel].level(),
            Register::Synth(channel, at) => self.synths[channel].registers[at],
            Register::Pcm(channel, at) => {
                let channel = &self.pcms[channel];
                let position = channel.playing.map_or(0, |playing| playing.position).to_le_bytes();
                match at {
                    pcm::PLAY => channel.playing.is_some().into(),
                    pcm::POSITION.. => position[at - pcm::POSITION],
                    _ => channel.registers[at],
                }
            }
            Register::Master(side) => self.master[side],
        }
    }

    pub fn check_store(&self, register: Register, address: u16, value: u8) -> Result<(), Stop> {
        let limit = match register {
            Register::Synth(_, synth::LEVEL) | Register::Pcm(_, pcm::POSITION..) => {
                return Err(Stop::ReadOnly(address));
            }
            Register::Synth(_, synth::GATE) | Register::Pcm(_, pcm::PLAY) => 1,
            Register::Synth(_, synth::WAVE) => 5,
            Register::Synth(_, synth::NOTE) => 127,
            _ => 255,
        };
        if value > limit {
            return Err(Stop::BadValue { address, value });
        }
        match register {
            Register::Pcm(channel, pcm::PLAY) if value == 1 => self.pcms[channel].check(channel as u8).map(|_| ()),
            _ => Ok(()),
        }
    }

    /// Write a register after `check_store` has allowed it.
    pub fn store(&mut self, register: Register, value: u8) {
        match register {
            Register::Synth(channel, at) => self.synths[channel].store(at, value),
            Register::Pcm(channel, at) => self.pcms[channel].store(at, value),
            Register::Master(side) => self.master[side] = value,
        }
    }

    /// Take the next sample.
    pub fn take_sample(&mut self, audio: &[u8]) -> Result<(), Stop> {
        let mut sides = [0i64; 2];
        let mut mix = |value: i32, left: u8, right: u8| {
            sides[0] += i64::from(value) * i64::from(left);
            sides[1] += i64::from(value) * i64::from(right);
        };
        for (channel, synth) in (0..).zip(&mut self.synths) {
            let value = synth.sample(channel, audio)?;
            mix(value, synth.registers[synth::LEFT], synth.registers[synth::RIGHT]);
        }
        for pcm in &mut self.pcms {
            mix(pcm.sample(audio), pcm.registers[pcm::LEFT], pcm.registers[pcm::RIGHT]);
        }
        let output = |side: usize| {
            let value = (sides[side] * i64::from(self.master[side])) >> 18;
            value.clamp(i16::MIN.into(), i16::MAX.into()) as i16
        };
        self.output.push([output(0), output(1)]);
        self.taken += 1;
        Ok(())
    }
}

/// For save states.
impl Sound {
    pub fn write(&self, to: &mut Writer) {
        // The number of samples follows from the time. Those that wait for a tool are not part of the console.
        let Sound { synths, pcms, master, taken: _, output: _ } = self;
        for Synth { registers, phase, noise, stage, time, length } in synths {
            to.value(registers);
            to.value(phase);
            to.value(noise);
            let (code, level) = match *stage {
                Stage::Silent => (0u8, 0),
                Stage::Attack => (1, 0),
                Stage::Decay => (2, 0),
                Stage::Sustain => (3, 0),
                Stage::Release(from) => (4, from),
            };
            to.value(&[code, level]);
            to.value(time);
            to.value(length);
        }
        for Pcm { registers, playing } in pcms {
            to.value(registers);
            to.value(&playing.is_some());
            let nothing = Playing { start: 0, length: 0, loop_point: 0, rate: 0, position: 0, counter: 0 };
            let Playing { start, length, loop_point, rate, position, counter } = playing.unwrap_or(nothing);
            to.value(&[start, length, loop_point, rate, position]);
            to.value(&counter);
        }
        to.value(master);
    }

    /// `cycles` is the time since reset.
    pub fn read(from: &mut Reader, cycles: u64) -> Result<Sound, StateError> {
        let mut sound = Sound::new();
        for synth in &mut sound.synths {
            *synth = Synth::read(from)?;
        }
        for pcm in &mut sound.pcms {
            *pcm = Pcm::read(from)?;
        }
        sound.master = from.value()?;
        // The next sample is the first one after this cycle.
        sound.taken = (5 * (cycles + 1)).div_ceil(1024);
        sound.output.clear();
        Ok(sound)
    }
}

impl Synth {
    fn read(from: &mut Reader) -> Result<Synth, StateError> {
        let registers: [u8; synth::LEVEL] = from.value()?;
        let good = registers[synth::GATE] <= 1 && registers[synth::WAVE] <= 5 && registers[synth::NOTE] <= 127;
        check(good, "a synth channel's registers")?;
        let (phase, noise) = (from.value()?, from.value()?);
        let stage = match from.value::<[u8; 2]>()? {
            [0, 0] => Stage::Silent,
            [1, 0] => Stage::Attack,
            [2, 0] => Stage::Decay,
            [3, 0] => Stage::Sustain,
            [4, level] => Stage::Release(level),
            _ => return Err(StateError::Damaged("a synth channel's envelope")),
        };
        let (time, length) = (from.value()?, from.value()?);
        let longest = u32::from(u8::MAX) * SAMPLES_PER_FRAME as u32;
        // The other stages have no end.
        let good = matches!(stage, Stage::Silent | Stage::Sustain) || (time < length && length <= longest);
        check(good, "a synth channel's envelope")?;
        Ok(Synth { registers, phase, noise, stage, time, length })
    }
}

impl Pcm {
    fn read(from: &mut Reader) -> Result<Pcm, StateError> {
        let registers: [u8; pcm::POSITION] = from.value()?;
        check(registers[pcm::PLAY] <= 1, "a PCM channel's registers")?;
        let is_playing = bool::read(from)?;
        let [start, length, loop_point, rate, position]: [u16; 5] = from.value()?;
        let counter = from.value()?;
        if !is_playing {
            return Ok(Pcm { registers, playing: None });
        }
        let good = usize::from(start) + usize::from(length) <= AUDIO_SIZE
            && (loop_point == NO_LOOP || loop_point < length)
            && (1..=SAMPLE_RATE).contains(&rate.into())
            && position < length
            && counter < SAMPLE_RATE;
        check(good, "what a PCM channel plays")?;
        Ok(Pcm { registers, playing: Some(Playing { start, length, loop_point, rate, position, counter }) })
    }
}

impl Machine {
    /// Take the sound made since this was last called: left and right for each sample,
    /// 48,000 per second. Until then it waits in memory.
    pub fn take_samples(&mut self) -> Vec<[i16; 2]> {
        core::mem::take(&mut self.sound.output)
    }
}
