// Makes the voices of the radio in Slime Airlines, in games/2/airlines/sounds.
// Usage: node scripts/make-airlines-sounds.mjs [folder]
//
// Nobody was recorded, and nobody says words: each file is one syllable, a buzz like that of vocal cords
// through filters that make a vowel of it, and then through a bad loudspeaker. The game plays one for each
// syllable of the text, at the pitch of whoever speaks. A test checks that the files match this script.
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const folder = process.argv[2] ?? fileURLToPath(new URL("../games/2/airlines/sounds", import.meta.url));
mkdirSync(folder, { recursive: true });

const RATE = 11_025;
const { sin, cos, exp, min, max, abs, PI, round, floor } = Math;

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

/** A loudspeaker of a headset: nothing low, nothing high, and too loud for it. */
const headset = () => {
  let [low, lower, dull, duller] = [0, 0, 0, 0];
  return (x) => {
    low += 0.21 * (x - low);
    lower += 0.21 * (x - low - lower);
    dull += 0.72 * (x - low - lower - dull);
    duller += 0.72 * (dull - duller);
    const y = duller * 2.4;
    return y / (1 + abs(y) * 0.8);
  };
};

const save = (name, out, level) => {
  const loudest = out.reduce((most, value) => max(most, abs(value)), 0);
  const file = Buffer.alloc(44 + out.length * 2);
  file.write("RIFF", 0);
  file.writeUInt32LE(36 + out.length * 2, 4);
  file.write("WAVEfmt ", 8);
  file.writeUInt32LE(16, 16);
  file.writeUInt16LE(1, 20);
  file.writeUInt16LE(1, 22);
  file.writeUInt32LE(RATE, 24);
  file.writeUInt32LE(RATE * 2, 28);
  file.writeUInt16LE(2, 32);
  file.writeUInt16LE(16, 34);
  file.write("data", 36);
  file.writeUInt32LE(out.length * 2, 40);
  out.forEach((value, i) => file.writeInt16LE(round((value / loudest) * 32_000 * level), 44 + i * 2));
  writeFileSync(join(folder, `${name}.wav`), file);
};

// Two or three strong frequencies make a vowel.
const VOWELS = { ah: [730, 1150, 2500], eh: [530, 1840, 2550], ee: [310, 2250, 2950], oh: [500, 880, 2450], oo: [340, 900, 2300] };
// What comes before it: a short bang, a hiss, or lips that open.
const BEGINS = { b: { hiss: 0.012, open: 0.012 }, s: { hiss: 0.045, open: 0.02 }, m: { hiss: 0, open: 0.05 } };
const LENGTH = 0.17;

let seed = 5;
for (const [vowel, strong] of Object.entries(VOWELS)) {
  for (const [begin, { hiss, open }] of Object.entries(BEGINS)) {
    const random = chance((seed += 6));
    const filters = strong.map((frequency, i) => resonator(frequency, 90 + 40 * i));
    const noise = resonator(begin === "s" ? 2700 : 1500, 900);
    const speaker = headset();
    let phase = 0;
    save(`${begin}_${vowel}`, Array.from({ length: round((LENGTH + hiss) * RATE) }, (_, i) => {
      const t = i / RATE - hiss;
      const loud = t < 0 ? 0 : min(1, t / open) * min(1, (LENGTH - t) / 0.05);
      phase += (128 * (1.05 - 0.6 * max(0, t))) / RATE;
      phase -= floor(phase);
      const buzz = (phase < 0.3 ? 1 - phase / 0.3 : 0) - 0.15 + (random() - 0.5) * 0.12;
      const voice = filters.reduce((sum, filter, i) => sum + filter(buzz) * [1, 0.9, 0.5][i], 0) * loud;
      const before = hiss && t < 0.01 ? noise(random() - 0.5) * (begin === "s" ? 0.9 : 1.6) * min(1, (t + hiss) / 0.004) * min(1, (0.01 - t) / 0.01) : 0;
      return speaker(voice * 5 + before * 2);
    }), 0.9);
  }
}

// What one hears while somebody holds the button, which repeats, and as they let go of it.
{
  const [random, speaker] = [chance(97), headset()];
  const length = floor(RATE * 0.4);
  const lead = floor(length / 4);
  const noise = Array.from({ length: length + lead }, () => speaker((random() - 0.5) * 1.2));
  // The end fades into what came before the start.
  save("hiss", Array.from({ length }, (_, i) => {
    const share = max(0, (i - length + lead) / lead);
    return noise[i + lead] * (1 - share) + (share ? noise[i + lead - length] * share : 0);
  }), 0.6);
  const click = headset();
  save("click", Array.from({ length: floor(RATE * 0.09) }, (_, i) => click((random() - 0.5) * 3 * exp((-i / RATE) * 45) + (i < 12 ? sin(i) : 0))), 0.8);
}
