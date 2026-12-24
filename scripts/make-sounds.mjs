// Makes the drums and blasts in games/2/shared/sounds. Usage: node scripts/make-sounds.mjs [folder]
//
// They are WAV files with 16 bits. A test checks that they match this script.
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const folder = process.argv[2] ?? fileURLToPath(new URL("../games/2/shared/sounds", import.meta.url));
mkdirSync(folder, { recursive: true });

const RATE = 24_000;
const { sin, exp, tanh, min, max, abs, PI } = Math;

/** Noise from -1 to 1 that is the same in every run. */
const noise = (seed) => {
  let state = seed;
  return () => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return state / 2 ** 31 - 1;
  };
};

/** Keeps what is below a frequency, which can change with every sample. */
const lowPass = () => {
  let [a, b] = [0, 0];
  return (value, frequency) => {
    const share = 1 - exp((-2 * PI * frequency) / RATE);
    a += (value - a) * share;
    b += (a - b) * share;
    return b;
  };
};
const highPass = () => {
  const low = lowPass();
  return (value, frequency) => value - low(value, frequency);
};
/** A sine whose frequency can change with every sample. */
const tone = () => {
  let phase = 0;
  return (frequency) => sin(2 * PI * (phase += frequency / RATE));
};

/** Write one side or two, each a function of the time in seconds, as loud as 16 bits allow. */
const save = (name, seconds, ...sides) => {
  const count = Math.round(seconds * RATE);
  // The last hundredth of a second fades out, so that nothing clicks.
  const ending = (i) => min(1, (count - i) / (RATE / 100));
  const samples = sides.map((side) => Array.from({ length: count }, (_, i) => side(i / RATE) * ending(i)));
  const loudest = samples.flat().reduce((most, value) => max(most, abs(value)), 0);
  const size = count * sides.length * 2;
  const file = Buffer.alloc(44 + size);
  file.write("RIFF", 0);
  file.writeUInt32LE(36 + size, 4);
  file.write("WAVEfmt ", 8);
  file.writeUInt32LE(16, 16);
  file.writeUInt16LE(1, 20);
  file.writeUInt16LE(sides.length, 22);
  file.writeUInt32LE(RATE, 24);
  file.writeUInt32LE(RATE * sides.length * 2, 28);
  file.writeUInt16LE(sides.length * 2, 32);
  file.writeUInt16LE(16, 34);
  file.write("data", 36);
  file.writeUInt32LE(size, 40);
  for (let i = 0; i < count; i++) {
    samples.forEach((side, at) => {
      file.writeInt16LE(Math.round((side[i] / loudest) * 32_000), 44 + (i * sides.length + at) * 2);
    });
  }
  writeFileSync(join(folder, `${name}.wav`), file);
};

// ---- Drums

{
  const [body, click, dull] = [tone(), noise(1), lowPass()];
  save("kick", 0.26, (t) => tanh(2.2 * body(48 + 190 * exp(-t * 38)) * exp(-t * 13)) + dull(click(), 3000) * exp(-t * 300));
}
{
  const [low, high, wires, bright] = [tone(), tone(), noise(2), highPass()];
  save("snare", 0.24, (t) => {
    const skin = low(185 + 60 * exp(-t * 60)) * 0.7 + high(331) * 0.4;
    return tanh(1.5 * (skin * exp(-t * 26) + bright(wires(), 1500) * 1.1 * exp(-t * 17)));
  });
}
/** Six square waves that do not fit together, as in the drum machines of the time, and some noise. */
const metal = (seed) => {
  const [hiss, sharp, sharper] = [noise(seed), highPass(), highPass()];
  const pitches = [2050, 3043, 3657, 5229, 5404, 7999];
  return (t) => {
    const ring = pitches.reduce((sum, pitch) => sum + ((t * pitch) % 1 < 0.5 ? 1 : -1), 0) / 6;
    return sharper(sharp(ring + hiss() * 0.7, 6500), 5000);
  };
};
{
  const [short, long] = [metal(3), metal(4)];
  save("hat", 0.06, (t) => short(t) * exp(-t * 75));
  save("open_hat", 0.3, (t) => long(t) * exp(-t * 11));
}
for (const [name, pitch, seed] of [["tom", 88, 5], ["high_tom", 140, 6]]) {
  const [body, skin, dull] = [tone(), noise(seed), lowPass()];
  save(name, 0.3, (t) => tanh(1.6 * body(pitch * (1 + 0.7 * exp(-t * 22))) * exp(-t * 9)) + dull(skin(), 2500) * exp(-t * 60) * 0.6);
}
{
  const side = (seed) => {
    const [ring, hiss, bright] = [metal(seed), noise(seed + 1), highPass()];
    return (t) => ring(t) * exp(-t * 5) * 0.8 + bright(hiss(), 3500) * exp(-t * 4.2) * 0.7;
  };
  save("crash", 1.0, side(7), side(9));
}

// ---- Blasts

/** Noise that gets duller as it fades, over a thump. */
const blast = (seed, length, start, depth) => {
  const [rough, dull, body, crackle] = [noise(seed), lowPass(), tone(), noise(seed + 1)];
  let bit = 0;
  return (t) => {
    // Now and then a crack.
    if (crackle() > 0.9985) bit = 1.4;
    bit *= 0.992;
    const fire = dull(rough() * (1 + bit), 420 + start * exp((-t * 4) / length));
    const thump = body(depth * (0.5 + exp(-t * 9))) * exp((-t * 6) / length);
    return tanh(4 * fire * exp((-t * 4.2) / length) * min(1, t * 400) + 0.55 * thump);
  };
};
save("blast", 0.65, blast(11, 0.65, 8000, 78));
save("big_blast", 1.8, blast(13, 1.8, 7000, 52), blast(15, 1.8, 7000, 52));
{
  // Glass: many small pieces, each with its own pitch.
  const next = noise(17);
  const pieces = Array.from({ length: 26 }, (_, i) => {
    const [start, pitch] = [(i / 26) ** 1.6 * 0.42 + abs(next()) * 0.02, 2200 + abs(next()) * 6200];
    return { start, pitch, volume: 0.25 + abs(next()) * 0.75, side: next() };
  });
  const [hiss, bright] = [noise(18), highPass()];
  const side = (which) => (t) => {
    const ring = pieces.reduce((sum, { start, pitch, volume, side }) => {
      const at = t - start;
      return at < 0 ? sum : sum + sin(2 * PI * pitch * at) * exp(-at * 42) * volume * (1 + which * side * 0.7);
    }, 0);
    return ring * exp(-t * 2) + (which < 0 ? 0.5 : 0.4) * bright(hiss(), 4000) * exp(-t * 30);
  };
  save("glass", 0.6, side(-1), side(1));
}
