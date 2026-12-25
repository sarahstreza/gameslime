// Workers that draw a computer's 3D, each some rows of every picture. The result is the same however many
// there are, and what the computer does never depends on them. It only waits for them.

/** One loses more time with messages than it saves. The computer mostly waits meanwhile, so two suit two threads. */
const FEWEST_PAINTERS = 2;
const MOST_PAINTERS = 4;

/** How many painters suit a device that can run so many threads at once, if the browser says. */
export const paintersFor = (threads = 2) =>
  threads < 2 ? 0 : Math.min(Math.max(threads - 1, FEWEST_PAINTERS), MOST_PAINTERS);

const startWorker = (module, index, count) =>
  new Promise((resolve, reject) => {
    const worker = new Worker(new URL("painter-worker.js", import.meta.url));
    worker.onmessage = () => resolve(worker);
    worker.onerror = (event) => {
      worker.terminate();
      reject(new Error(event.message ?? "a worker did not start"));
    };
    worker.postMessage({ module, index, count });
  });

export class Painters {
  /** Called with the bytes that a painter has drawn, for `addRows` of the console. */
  onrows = () => {};
  /** Called with an error if a painter fails. */
  onerror = () => {};
  #workers;

  constructor(workers) {
    this.#workers = workers;
    for (const worker of workers) {
      worker.onmessage = ({ data }) => this.onrows(data);
      worker.onerror = (event) => this.onerror(new Error(`A painter stopped: ${event.message}`));
    }
  }

  /** Start some, given the core's bytes, or return undefined if there should be none or this browser cannot. */
  static async start(wasm, count) {
    if (count === 0) return undefined;
    const starting = [];
    try {
      const module = await WebAssembly.compile(wasm);
      for (let index = 0; index < count; index++) starting.push(startWorker(module, index, count));
      return new Painters(await Promise.all(starting));
    } catch (error) {
      console.warn("The 3D is drawn without workers:", error);
      for (const worker of starting) worker.then((worker) => worker.terminate(), () => {});
      return undefined;
    }
  }

  get count() {
    return this.#workers.length;
  }

  /** Give all of them something to draw. None may miss a message, because each says only what is new. */
  draw(message) {
    for (const worker of this.#workers) worker.postMessage(message);
  }

  close() {
    for (const worker of this.#workers) worker.terminate();
  }
}
