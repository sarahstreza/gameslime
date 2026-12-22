// Sends the console's sound to the browser.
import { TARGET } from "./queue.js";
import { Resampler } from "./resampler.js";

export class Speaker {
  #context;
  #node;
  #resampler = new Resampler();
  /** Samples waiting in the audio thread when it last said. */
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
    addEventListener("pointerdown", () => speaker.wake());
    return speaker;
  }

  /** Start the sound again if it is paused, as far as the browser allows. */
  wake() {
    if (this.#context.state !== "running" && !document.hidden) this.#context.resume();
  }

  /**
   * Play a frame's left and right pairs of 16-bit samples after those already waiting. The display
   * and the speaker keep slightly different time, so the sound is resampled to fit. The game's
   * speed never changes to suit the speaker.
   */
  play(pairs) {
    if (this.#context.state !== "running") return;
    const fitted = this.#resampler.resample(pairs, this.#waiting);
    this.#node.port.postMessage(fitted, [fitted.buffer]);
  }
}
