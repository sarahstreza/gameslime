// Fits the console's sound to the speaker's own idea of 48,000 samples per second.
import { TARGET } from "./queue.js";

/** The most it stretches or squeezes the sound, as a fraction. */
const MOST = 0.01;

/** The curve through `b` and `c`, a fraction `t` of the way between them (Catmull-Rom). */
const between = (a, b, c, d, t) => b + (t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)))) / 2;

/**
 * Makes slightly more or fewer samples from each frame, so that the right amount of sound waits
 * without changing the game's speed. The curve carries on from one frame to the next, so the
 * joins cannot be heard. The sound comes out 2 samples late.
 */
export class Resampler {
  /** The last 4 samples of each side. */
  #left = [0, 0, 0, 0];
  #right = [0, 0, 0, 0];
  /** Where the next output falls between the middle two. */
  #at = 0;

  /**
   * Resample a frame of left and right pairs, given how many samples wait to be played.
   * Returns a new array.
   */
  resample(pairs, waiting) {
    const short = Math.max(-1, Math.min(1, (TARGET - waiting) / TARGET));
    const step = 1 / (1 + MOST * short);
    const out = new Int16Array((Math.ceil(pairs.length / 2 / step) + 1) * 2);
    let size = 0;
    for (let i = 0; i < pairs.length; i += 2) {
      this.#left.shift();
      this.#left.push(pairs[i]);
      this.#right.shift();
      this.#right.push(pairs[i + 1]);
      for (; this.#at < 1; this.#at += step) {
        out[size++] = this.#sample(this.#left);
        out[size++] = this.#sample(this.#right);
      }
      this.#at -= 1;
    }
    return out.slice(0, size);
  }

  /** The curve can rise a little above the samples it passes through, so keep it in range. */
  #sample([a, b, c, d]) {
    return Math.max(-32768, Math.min(32767, Math.round(between(a, b, c, d, this.#at))));
  }
}
