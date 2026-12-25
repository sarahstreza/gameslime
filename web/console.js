// The console: loads the WASM core and plays one cartridge, for either console or for Slime Station 1,
// which also starts without one.

import { DISK_SIZE, PIECE } from "./disk.js";

const FRAMES_PER_SECOND = 60;
const LOG = 0;
const ERROR = 1;
/** What a stick gives at its edge. */
const STICK_EDGE = 256;

export class Console {
  #core;

  /**
   * `wasm` and `cartridge` are the files' bytes, and `save` is what `takeSave` gave last time, if
   * anything. Without a cartridge this is Slime Station 1. Throws if the cartridge is not valid.
   */
  static async start(wasm, cartridge, save) {
    const console = new Console();
    console.#core = (await WebAssembly.instantiate(wasm)).instance.exports;
    if (cartridge) {
      const bytes = new Uint8Array(cartridge);
      const at = console.#core.cartridge_buffer(bytes.length);
      new Uint8Array(console.#core.memory.buffer).set(bytes, at);
      if (!console.#core.start()) throw new Error(console.#text(ERROR));
    } else {
      console.#core.start_computer();
    }
    console.loadSave(save);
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

  /** Pixels across the screen. */
  get width() {
    return this.#core.screen_width();
  }

  /** Pixels down the screen. */
  get height() {
    return this.#core.screen_height();
  }

  /** Whether the game uses the pad's sticks, L2 and R2. */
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

  /** Whether this is a computer with a keyboard. */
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

  /** Run one frame. Throws the machine's report if it stops. */
  runFrame() {
    if (!this.#core.run_frame()) throw new Error(this.#text(ERROR));
  }

  /** A copy of save RAM if the game has written to it since the last call, or `undefined`. */
  takeSave() {
    if (!this.#core.take_save()) return undefined;
    return new Uint8Array(this.#core.memory.buffer, this.#core.save_buffer(), this.#core.save_size()).slice();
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

/** How far from a whole number of frames a tick can be and still count as one. */
const NEARLY = 0.1;
/** The most frames to run in one tick. */
const MOST_FRAMES = 4;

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
