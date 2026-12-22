// Plays the queue in the browser's audio thread.
import { SampleQueue } from "./queue.js";

registerProcessor("speaker", class extends AudioWorkletProcessor {
  #queue = new SampleQueue();

  constructor() {
    super();
    this.port.onmessage = ({ data }) => {
      this.#queue.push(data);
      this.port.postMessage(this.#queue.size);
    };
  }

  process(_, [[left, right]]) {
    this.#queue.pull(left, right);
    return true;
  }
});
