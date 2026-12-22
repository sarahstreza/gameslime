// Sends the console's sound to the browser.
import { TARGET } from "./queue.js";

export class Speaker {
  #context;
  #node;
  #waiting = TARGET;

  /** Call this from a tap or key press, because phones allow sound only then. */
  static async start() {
    const speaker = new Speaker();
    // Create it before anything is awaited, while the tap still counts.
    const context = (speaker.#context = new AudioContext({ sampleRate: 48_000, latencyHint: "interactive" }));
    context.resume();
    await context.audioWorklet.addModule(new URL("speaker-worklet.js", import.meta.url));
    const node = (speaker.#node = new AudioWorkletNode(context, "speaker", { numberOfInputs: 0, outputChannelCount: [2] }));
    node.port.onmessage = ({ data }) => (speaker.#waiting = data);
    node.connect(context.destination);
    document.addEventListener("visibilitychange", () => (document.hidden ? context.suspend() : context.resume()));
    // A phone call or another app can pause the sound. The next touch brings it back.
    addEventListener("pointerdown", () => context.state !== "running" && context.resume());
    return speaker;
  }

  /** Play left and right pairs of 16-bit samples after those already waiting. */
  play(pairs) {
    if (this.#context.state !== "running") return;
    const copy = pairs.slice();
    this.#node.port.postMessage(copy, [copy.buffer]);
  }

  /**
   * How fast to run the console, close to 1. The display and the speaker keep slightly different
   * time, so a speed up to 1% off keeps the right amount of sound waiting.
   */
  get speed() {
    if (this.#context.state !== "running") return 1;
    return 1 + 0.01 * Math.max(-1, Math.min(1, (TARGET - this.#waiting) / TARGET));
  }
}
