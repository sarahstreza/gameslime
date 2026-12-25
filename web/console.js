// The console: loads the WASM core and plays one cartridge, for either console or for Slime Station 1.
// That is a computer, which takes the cartridges of all three, and also starts without one.

import { DISK_SIZE, PIECE } from "./disk.js";

const FRAMES_PER_SECOND = 60;
const LOG = 0;
const ERROR = 1;
const NETWORK = 2;
/** What `run_frame` returns if it could go on at once, and if it has to wait. 0 is for a stop, 1 for the end. */
const DRAW = 2;
const WAIT = 3;
/** What a stick gives at its edge. */
const STICK_EDGE = 256;

export class Console {
  #core;
  #painters;

  /**
   * `wasm` and `cartridge` are the files' bytes, and `save` is what `takeSave` gave last time, if
   * anything. Throws if the cartridge is not valid.
   */
  static async start(wasm, cartridge, save) {
    const console = await Console.#load(wasm, cartridge);
    if (!console.#core.start()) throw new Error(console.#text(ERROR));
    console.loadSave(save);
    return console;
  }

  /** Slime Station 1, with a cartridge for any of the three in its reader, or `undefined`. */
  static async computer(wasm, cartridge) {
    const console = await Console.#load(wasm, cartridge ?? []);
    console.#core.start_computer();
    return console;
  }

  static async #load(wasm, cartridge) {
    const console = new Console();
    console.#core = (await WebAssembly.instantiate(wasm)).instance.exports;
    const bytes = new Uint8Array(cartridge);
    const at = console.#core.cartridge_buffer(bytes.length);
    new Uint8Array(console.#core.memory.buffer).set(bytes, at);
    return console;
  }

  /** Put save RAM back, before the first frame. */
  loadSave(save) {
    // A save of another size is from another console.
    if (save?.length !== this.#core.save_size()) return;
    const at = this.#core.save_buffer();
    new Uint8Array(this.#core.memory.buffer).set(save, at);
    this.#core.load_save();
  }

  /** Put back the save RAM of the older console's cartridge in a computer, before the first frame. */
  loadCartridgeSave(save) {
    if (!save) return;
    const at = this.#core.cartridge_save_buffer(save.length);
    new Uint8Array(this.#core.memory.buffer).set(save, at);
    this.#core.load_cartridge_save();
  }

  /** Put a disk in a computer, before the first frame: its pieces, as `piecesOf` in disk.js gives them. */
  insertDisk(pieces) {
    const at = this.#core.disk_buffer(DISK_SIZE);
    const memory = new Uint8Array(this.#core.memory.buffer);
    for (const [number, bytes] of pieces) memory.set(bytes, at + number * PIECE);
    this.#core.insert_disk();
  }

  /** The whole disk. It is only valid until the next frame. */
  get disk() {
    return new Uint8Array(this.#core.memory.buffer, this.#core.disk_start(), this.#core.disk_size());
  }

  /** The pieces of the disk that have changed since the last call. */
  takeDiskChanges() {
    const pieces = [];
    for (let number; (number = this.#core.take_disk_change()) >= 0;) {
      pieces.push([number, this.disk.slice(number * PIECE, (number + 1) * PIECE)]);
    }
    return pieces;
  }

  /** Set a computer's clock to the time of a `Date`, as it is where this browser is. */
  setClock(date) {
    const here = date.getTime() - date.getTimezoneOffset() * 60_000;
    this.#core.set_clock(Math.floor((here - Date.UTC(1995, 0, 1)) / 1000));
  }

  /**
   * The network that this can be on now, or `undefined`. A computer has one, and so has a game that uses the
   * link port. A computer's changes when it starts such a game.
   */
  get networkName() {
    return this.#text(NETWORK) || undefined;
  }

  /** Say which console or computer this is, from 0, and which are there, as a sum of bits: 0 without a network. */
  join(number, present) {
    this.#core.join_network(number, present);
  }

  /** Give it a message from another one: 1 to 256 bytes. */
  addMessage(from, bytes) {
    const at = this.#core.network_buffer(bytes.length);
    new Uint8Array(this.#core.memory.buffer).set(bytes, at);
    this.#core.add_message(from);
  }

  /** How many messages the program has not taken yet. */
  get waitingMessages() {
    return this.#core.waiting_messages();
  }

  /** What it has sent since the last call: the bytes, and which one they are for. */
  takeMessages() {
    const messages = [];
    for (let to; (to = this.#core.take_message()) >= 0;) {
      messages.push({ to, bytes: new Uint8Array(this.#core.memory.buffer, this.#core.message_start(), this.#core.message_size()).slice() });
    }
    return messages;
  }

  /** Pixels across the screen. */
  get width() {
    return this.#core.screen_width();
  }

  /** Pixels down the screen. */
  get height() {
    return this.#core.screen_height();
  }

  /** Whether what runs now uses the pad's sticks, L2 and R2. */
  get sticks() {
    return this.#core.uses_sticks() !== 0;
  }

  /**
   * Say what is done with the pad in port 1: the buttons held, as a sum of `BUTTONS` from pad.js,
   * and where the sticks are, each number from -1 to 1.
   */
  setPad({ held, left = [0, 0], right = [0, 0] }) {
    this.#core.set_pad(held, ...[...left, ...right].map((value) => Math.round(value * STICK_EDGE)));
  }

  /** Whether this is a computer that listens to its keyboard now. It does not while an older game runs. */
  get keyboard() {
    return this.#core.has_keyboard() !== 0;
  }

  /**
   * Say what happened on the keyboard: the key's number, one of `ACTIONS` from keyboard.js, the
   * character it types or 0, and which of Shift, Control, Alt and Command are held.
   */
  addKey({ key, action, character, modifiers }) {
    this.#core.add_key(key, action, character, modifiers);
  }

  /** Let `Painters` from painters.js draw a computer's 3D. Call it before the first frame. */
  share(painters) {
    this.#painters = painters;
    this.#core.share_scenes(painters.count);
  }

  /** Take what a painter has drawn. After it, `runFrame` may be able to go on. */
  addRows(rows) {
    const at = this.#core.rows_buffer(rows.length);
    new Uint8Array(this.#core.memory.buffer).set(rows, at);
    this.#core.add_rows();
  }

  /**
   * Run one frame. Throws the machine's report if it stops. Returns whether the frame is done. It always is
   * without painters. If not, call this again after `addRows` to go on.
   */
  runFrame() {
    let result;
    while ((result = this.#core.run_frame()) === DRAW) {
      const [start, size] = [this.#core.drawing_start(), this.#core.drawing_size()];
      this.#painters.draw(new Uint8Array(this.#core.memory.buffer, start, size).slice());
    }
    if (!result) throw new Error(this.#text(ERROR));
    return result !== WAIT;
  }

  /**
   * Only enlarge the picture of an older game in a computer from now on, for a device that is too slow
   * to draw it finer. Returns whether that is new.
   */
  drawEnlarged() {
    return this.#core.draw_enlarged() !== 0;
  }

  /** A copy of save RAM if the game has written to it since the last call, or `undefined`. */
  takeSave() {
    if (!this.#core.take_save()) return undefined;
    return new Uint8Array(this.#core.memory.buffer, this.#core.save_buffer(), this.#core.save_size()).slice();
  }

  /** The same for save RAM of the older console's cartridge in a computer. */
  takeCartridgeSave() {
    const size = this.#core.take_cartridge_save();
    if (size === 0) return undefined;
    return new Uint8Array(this.#core.memory.buffer, this.#core.cartridge_save_buffer(size), size).slice();
  }

  /** The last finished picture: red, green, blue and alpha for each pixel. Read it again after each frame. */
  get picture() {
    return new Uint8ClampedArray(this.#core.memory.buffer, this.#core.picture_start(), this.width * this.height * 4);
  }

  /** The last frame's sound: left and right samples in turn, 48,000 pairs per second. Read it after each frame. */
  get samples() {
    return new Int16Array(this.#core.memory.buffer, this.#core.samples_start(), this.#core.samples_size() * 2);
  }

  /** Text the game wrote to the debug log. */
  get log() {
    return this.#text(LOG);
  }

  #text(which) {
    const [start, size] = [this.#core.text_start(which), this.#core.text_size(which)];
    return new TextDecoder().decode(new Uint8Array(this.#core.memory.buffer, start, size));
  }
}

/** Milliseconds of the page's own work in a frame that leave too little time for the rest of the page. */
const TOO_MUCH = 14;
/** Milliseconds until a frame is done, with waiting for painters, that are almost all there are. */
const TOO_LATE = 16;
/** Frames that the average is over. */
const AVERAGED = 60;
/** One long pause says nothing about the others, so no frame counts for more than this. */
const MOST_WORK = 2 * TOO_MUCH;

/** Finds out whether this device is too slow, from how long each frame takes to work out. */
export class Effort {
  #average = 0;

  /**
   * Whether frames take too long, after one that took this many milliseconds of the page's own work, and
   * `total` with the time that it waited.
   */
  add(work, total = work) {
    const time = Math.max(work, (total * TOO_MUCH) / TOO_LATE);
    this.#average += (Math.min(time, MOST_WORK) - this.#average) / AVERAGED;
    return this.#average > TOO_MUCH;
  }
}

/** How far from a whole number of frames a tick can be and still count as one. */
const NEARLY = 0.1;
/** The most frames to run in one tick, or to be behind. */
export const MOST_FRAMES = 4;

/**
 * Where the count of time starts, in frames. A 90 Hz display adds thirds of a frame and a 120 Hz
 * one adds halves. From here both stay a sixth of a frame or more from a whole one, so rounded
 * times cannot tip a frame into the wrong tick. Starting at 0 or 1/2 would fail at 120 Hz.
 */
const START = 5 / 6;

/** Counts how many frames are due, whatever the display's own refresh rate. */
export class FrameClock {
  /** Time not yet played, in frames. */
  #due = START;
  #last;

  /**
   * Frames to run now, given the time in milliseconds.
   *
   * If a whole number of frames has passed, give or take a little, it runs exactly that many, so
   * a 60 Hz display shows one frame per tick even if its clock is slightly off or its times are
   * rounded. Otherwise it adds up the time. After a long pause it skips ahead.
   */
  tick(now) {
    const passed = ((now - (this.#last ?? now)) * FRAMES_PER_SECOND) / 1000;
    this.#last = now;
    const whole = Math.round(passed);
    if (whole >= 1 && whole <= MOST_FRAMES && Math.abs(passed - whole) <= NEARLY) return whole;
    this.#due += passed;
    if (this.#due > MOST_FRAMES) this.#due = 1 + START;
    const frames = Math.floor(this.#due);
    this.#due -= frames;
    return frames;
  }
}
