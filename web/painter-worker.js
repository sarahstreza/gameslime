// One of the painters of painters.js: it draws its share of a computer's 3D, on a thread of its own. It has
// its own instance of the WASM core, because threads can only share memory if a server sends headers that
// GitHub Pages does not.

let core;

const start = async ({ module, index, count }) => {
  core = (await WebAssembly.instantiate(module)).exports;
  core.become_painter(index, count);
  postMessage("ready");
};

const paint = (message) => {
  const at = core.message_buffer(message.length);
  new Uint8Array(core.memory.buffer).set(message, at);
  const size = core.paint();
  const rows = new Uint8Array(core.memory.buffer, core.painted_start(), size).slice();
  // Hand them over instead of copying them again.
  postMessage(rows, [rows.buffer]);
};

onmessage = ({ data }) => {
  if (!core) return start(data);
  paint(data);
};
