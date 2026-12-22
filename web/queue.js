// Sound waiting to be played. It evens out the difference between when frames run and when
// the speaker needs samples.

/** Samples to keep waiting: two frames, or 33 milliseconds. */
export const TARGET = 1600;
const LIMIT = 3 * TARGET;

/** Stereo samples in arrival order. Runs in the audio thread. */
export class SampleQueue {
  #data = new Int16Array(LIMIT * 2);
  #start = 0;
  #size = 0;
  #filling = true;

  get size() {
    return this.#size;
  }

  /** Add left and right pairs. If too many wait, the oldest are dropped, so sound never lags. */
  push(pairs) {
    for (let i = 0; i < pairs.length; i += 2) {
      if (this.#size === LIMIT) this.#skip(LIMIT - TARGET);
      const at = ((this.#start + this.#size++) % LIMIT) * 2;
      this.#data[at] = pairs[i];
      this.#data[at + 1] = pairs[i + 1];
    }
    if (this.#size >= TARGET) this.#filling = false;
  }

  /** Fill two channels. If the queue runs dry they get silence until it holds enough again. */
  pull(left, right) {
    for (let i = 0; i < left.length; i++) {
      if (this.#size === 0) this.#filling = true;
      const at = this.#start * 2;
      left[i] = this.#filling ? 0 : this.#data[at] / 32768;
      right[i] = this.#filling ? 0 : this.#data[at + 1] / 32768;
      if (!this.#filling) this.#skip(1);
    }
  }

  #skip(count) {
    this.#start = (this.#start + count) % LIMIT;
    this.#size -= count;
  }
}
