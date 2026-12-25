// Makes the crowd of Slime FC, in games/2/soccer/sounds. Usage: node scripts/make-soccer-sounds.mjs [folder]
//
// Nobody was recorded: each of the voices is a buzz, like that of vocal cords, through two filters that
// make a vowel of it. A test checks that the files match this script.
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const folder = process.argv[2] ?? fileURLToPath(new URL("../games/2/soccer/sounds", import.meta.url));
mkdirSync(folder, { recursive: true });

const RATE = 12_000;
const { sin, cos, exp, min, max, abs, sqrt, PI, round, floor } = Math;

/** Numbers from 0 to 1 that are the same in every run. */
const chance = (seed) => {
  let state = seed;
  return () => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return (state >>> 8) / 2 ** 24;
  };
};

/** Lets through what is near a frequency. */
const resonator = (frequency, width) => {
  const r = exp((-PI * width) / RATE);
  const [a, b] = [2 * r * cos((2 * PI * frequency) / RATE), -r * r];
  let [y1, y2] = [0, 0];
  return (x) => {
    const y = (1 - r) * x + a * y1 + b * y2;
    [y2, y1] = [y1, y];
    return y;
  };
};

const VOWELS = { ah: [760, 1220], oh: [480, 860], oo: [340, 760], eh: [570, 1750], ay: [430, 2050] };

/**
 * Add one voice to `out`. It starts at `start` seconds. `pitch(t)` is in hertz and `loud(t)` from 0 to 1, with
 * t from the start. What goes past the end comes in again at the start if the sound repeats.
 */
const sing = (out, random, { start, length, pitch, loud, vowel, breath = 0.25, repeats = false }) => {
  const [low, high] = VOWELS[vowel];
  const size = 0.9 + random() * 0.25; // of the throat
  const filters = [resonator(low * size, 110), resonator(high * size, 160)];
  const wobble = 4.5 + random() * 2;
  let phase = random();
  const first = floor(start * RATE);
  for (let i = 0; i < length * RATE; i++) {
    const t = i / RATE;
    phase += (pitch(t) * (1 + 0.012 * sin(2 * PI * wobble * t))) / RATE;
    phase -= floor(phase);
    const buzz = (phase < 0.35 ? 1 - phase / 0.35 : 0) - 0.17 + (random() - 0.5) * breath;
    const value = (filters[0](buzz) + 0.8 * filters[1](buzz)) * loud(t);
    const at = first + i;
    if (at < out.length) out[at] += value;
    else if (repeats) out[at - out.length] += value;
  }
};

/** Many people far away sound dull and soft: the wash behind the single voices. */
const wash = (out, random, loud, low, high, repeats = false) => {
  const filters = [resonator(low, 420), resonator(high, 700)];
  const lead = repeats ? RATE / 2 : 0;
  const noise = Array.from({ length: out.length + lead }, () => {
    const x = random() * 2 - 1;
    return filters[0](x) + 0.5 * filters[1](x);
  });
  for (let i = 0; i < out.length; i++) {
    // The end fades into what came before the start, so that nobody hears where it repeats.
    const share = repeats ? max(0, (i - out.length + lead) / lead) : 0;
    const value = noise[i + lead] * sqrt(1 - share) + (share > 0 ? noise[i + lead - out.length] * sqrt(share) : 0);
    out[i] += value * loud(i / RATE);
  }
};

const save = (name, out, level = 1, fade = true) => {
  const count = out.length;
  const loudest = out.reduce((most, value) => max(most, abs(value)), 0);
  const file = Buffer.alloc(44 + count * 2);
  file.write("RIFF", 0);
  file.writeUInt32LE(36 + count * 2, 4);
  file.write("WAVEfmt ", 8);
  file.writeUInt32LE(16, 16);
  file.writeUInt16LE(1, 20);
  file.writeUInt16LE(1, 22);
  file.writeUInt32LE(RATE, 24);
  file.writeUInt32LE(RATE * 2, 28);
  file.writeUInt16LE(2, 32);
  file.writeUInt16LE(16, 34);
  file.write("data", 36);
  file.writeUInt32LE(count * 2, 40);
  out.forEach((value, i) => {
    const ending = fade ? min(1, (count - i) / (RATE / 4)) : 1;
    // The loudest moments are rounded off, so that the rest can be louder.
    const x = (value / loudest) * 1.8 * ending;
    file.writeInt16LE(round((x / (1 + abs(x))) * 1.5 * 32_000 * level), 44 + i * 2);
  });
  writeFileSync(join(folder, `${name}.wav`), file);
};
const empty = (seconds) => new Float64Array(round(seconds * RATE));
/** Up in `up` seconds and down in the last `down` ones. */
const swell = (length, up, down) => (t) => min(1, t / up, max(0, (length - t) / down));

// ---- People talk, call and wait. It repeats.
{
  const [out, random] = [empty(6), chance(11)];
  wash(out, random, () => 2.2, 420, 900, true);
  for (let i = 0; i < 150; i++) {
    const length = 0.25 + random() * 0.8;
    const base = random() < 0.7 ? 110 + random() * 70 : 200 + random() * 90;
    const bend = (random() - 0.4) * 50;
    sing(out, random, {
      start: random() * 6,
      length,
      pitch: (t) => base + (bend * t) / length,
      loud: (t) => 0.5 * swell(length, 0.08, 0.15)(t),
      vowel: ["ah", "oh", "eh", "oo", "ay"][floor(random() * 5)],
      repeats: true,
    });
  }
  save("crowd", out, 0.8, false);
}

// ---- A goal
{
  const [out, random] = [empty(4.5), chance(23)];
  const shape = (t) => min(1, t / 0.18) * (t < 1.6 ? 1 : exp(-(t - 1.6) * 0.9));
  wash(out, random, (t) => 5 * shape(t), 620, 1300);
  for (let i = 0; i < 110; i++) {
    const start = random() * random() * 1.2;
    const length = 1.4 + random() * 2;
    const base = random() < 0.65 ? 190 + random() * 120 : 320 + random() * 160;
    sing(out, random, {
      start,
      length,
      pitch: (t) => base * (0.82 + 0.25 * min(1, t / 0.2) - 0.09 * t),
      loud: swell(length, 0.12, 0.9),
      vowel: random() < 0.7 ? "ah" : "eh",
      breath: 0.5,
    });
  }
  save("cheer", out);
}

// ---- So near: it rises and falls away
{
  const [out, random] = [empty(2.2), chance(37)];
  wash(out, random, (t) => 2.6 * swell(2.2, 0.25, 1.5)(t), 420, 850);
  for (let i = 0; i < 100; i++) {
    const length = 1.1 + random() * 0.8;
    const base = random() < 0.7 ? 150 + random() * 70 : 260 + random() * 100;
    sing(out, random, {
      start: random() * 0.18,
      length,
      pitch: (t) => base * (1.18 - 0.36 * (t / length)),
      loud: swell(length, 0.14, 0.9),
      vowel: random() < 0.75 ? "oh" : "oo",
      breath: 0.35,
    });
  }
  save("ooh", out);
}

// ---- A song from the stands, in E: everybody a little early or late, and a little out of tune. It repeats.
{
  const beat = 60 / 112.5;
  const out = empty(beat * 16);
  const random = chance(53);
  // When, in beats, how long, and how many halftones above E.
  const notes = [
    [0, 1, 0], [1, 1, 3], [2, 1.5, 5], [3.5, 0.5, 3], [4, 1, 5], [5, 1, 7], [6, 2, 3],
    [8, 1, 0], [9, 1, 3], [10, 1.5, 5], [11.5, 0.5, 7], [12, 1, 5], [13, 1, 3], [14, 2, 0],
  ];
  for (let person = 0; person < 34; person++) {
    const late = random() * 0.09;
    const octave = random() < 0.8 ? 164.8 : 329.6;
    const flat = 2 ** ((random() - 0.5) * 0.06);
    for (const [when, length, step] of notes) {
      const seconds = length * beat * 0.94;
      sing(out, random, {
        start: when * beat + late + random() * 0.02,
        length: seconds,
        pitch: (t) => octave * flat * 2 ** (step / 12) * (1 - 0.06 * exp(-t * 22)),
        loud: swell(seconds, 0.05, 0.1),
        vowel: "oh",
        breath: 0.3,
        repeats: true,
      });
    }
  }
  // Hands, on the second and the fourth beat.
  for (let when = 1; when < 16; when += 2) {
    for (let person = 0; person < 40; person++) {
      const filter = resonator(900 + random() * 1100, 500);
      const at = floor((when * beat + random() * 0.05) * RATE);
      for (let i = 0; i < RATE * 0.04; i++) {
        out[(at + i) % out.length] += 2.2 * filter((random() * 2 - 1) * exp((-i / RATE) * 130));
      }
    }
  }
  save("song", out, 0.8, false);
}
