// The standard pad: touch, keyboard and gamepads, all as one set of held buttons.

/** The bit of each button in PORT1_HELD. */
export const BUTTONS = {
  up: 1, down: 2, left: 4, right: 8, a: 16, b: 32, x: 64, y: 128,
  l: 256, r: 512, start: 1024, select: 2048,
};
const { up, down, left, right, a, b, x, y, l, r, start, select } = BUTTONS;

/**
 * The buttons for a touch on a cross-shaped control. `dx` and `dy` run from -1 to 1 across it.
 * Each arm covers a bit more than a quarter turn, so between two arms a touch holds both.
 */
export function crossButtons(dx, dy) {
  if (Math.hypot(dx, dy) < 0.2) return 0;
  const [across, along] = [Math.abs(dx), Math.abs(dy)];
  const OVERLAP = 0.5; // the smaller direction counts from half of the larger one
  let held = 0;
  if (across >= along * OVERLAP) held |= dx < 0 ? left : right;
  if (along >= across * OVERLAP) held |= dy < 0 ? up : down;
  return held;
}

const DIAMOND = [[x, 0, -1], [y, -1, 0], [a, 1, 0], [b, 0, 1]];

/** The button for a touch on the A, B, X, Y diamond: the nearest one, or two between neighbors. */
export function diamondButtons(dx, dy) {
  const near = DIAMOND.map(([bit, bx, by]) => [bit, Math.hypot(dx - bx * 0.62, dy - by * 0.62)]).sort((p, q) => p[1] - q[1]);
  const [[first, distance], [second, next]] = near;
  return next - distance < 0.12 && Math.hypot(dx, dy) > 0.3 ? first | second : first;
}

const KEYS = {
  ArrowUp: up, ArrowDown: down, ArrowLeft: left, ArrowRight: right,
  KeyX: a, KeyZ: b, KeyS: x, KeyA: y, KeyQ: l, KeyW: r, Enter: start, ShiftRight: select, ShiftLeft: select,
};

// Button numbers in the browsers' standard gamepad layout, which goes by position.
const GAMEPAD = [b, a, y, x, l, r, 0, 0, select, start, 0, 0, up, down, left, right];
const STICK = 0.5;

/** Trade A with B and X with Y, which are neighbors in `BUTTONS`. */
const swap = (held) => (held & ~(a | b | x | y)) | ((held & (a | x)) << 1) | ((held & (b | y)) >> 1);

/**
 * The buttons held on one of the browser's gamepads. Some gamepads are labeled the other way round
 * from what the browser takes them for, so `swapped` trades A with B and X with Y.
 */
export function gamepadButtons(gamepad, swapped = false) {
  let held = 0;
  gamepad.buttons.forEach((button, index) => {
    if (button.pressed) held |= GAMEPAD[index] ?? 0;
  });
  const [stickX = 0, stickY = 0] = gamepad.axes;
  if (stickX < -STICK) held |= left;
  if (stickX > STICK) held |= right;
  if (stickY < -STICK) held |= up;
  if (stickY > STICK) held |= down;
  return swapped ? swap(held) : held;
}

/**
 * Follows the pad drawn in `element`, whose controls have `data-control` attributes, until
 * `signal` aborts, along with the keyboard and `gamepads`. Until then it takes the keys it uses, so the page cannot scroll with them.
 */
export class Pad {
  #touches = new Map();
  #keys = new Map();
  #controls;
  #gamepads;
  /** Buttons gamepads have held since before this began, such as the one that chose the game. */
  #stale;

  constructor(element, gamepads, signal) {
    this.#gamepads = gamepads;
    this.#stale = gamepads.held;
    const listen = (target, name, listener) => target.addEventListener(name, listener, { signal });
    this.#controls = [...element.querySelectorAll("[data-control]")];
    const move = (event) => {
      event.preventDefault();
      this.#touches.set(event.pointerId, this.#buttonsAt(event.clientX, event.clientY));
      this.#show();
    };
    const end = (event) => {
      this.#touches.delete(event.pointerId);
      this.#show();
    };
    listen(element, "pointerdown", (event) => {
      // Keep following the finger wherever it goes, so it can slide between buttons.
      element.setPointerCapture(event.pointerId);
      move(event);
    });
    listen(element, "pointermove", (event) => {
      if (this.#touches.has(event.pointerId)) move(event);
    });
    for (const name of ["pointerup", "pointercancel", "lostpointercapture"]) listen(element, name, end);
    listen(element, "contextmenu", (event) => event.preventDefault());
    listen(window, "keydown", (event) => {
      if (!(event.code in KEYS) || event.ctrlKey || event.metaKey || event.altKey) return;
      event.preventDefault();
      this.#keys.set(event.code, KEYS[event.code]);
      this.#show();
    });
    listen(window, "keyup", (event) => {
      this.#keys.delete(event.code);
      this.#show();
    });
    const release = () => {
      this.#keys.clear();
      this.#touches.clear();
      this.#show();
    };
    // Nothing says when a key or finger lifts while the page is in the background.
    listen(window, "blur", release);
    signal.addEventListener("abort", release);
  }

  /** Every button held now, as a sum of `BUTTONS`. */
  get held() {
    const { held } = this.#gamepads;
    this.#stale &= held;
    return this.#touchedOrTyped() | (held & ~this.#stale);
  }

  #touchedOrTyped() {
    return [...this.#touches.values(), ...this.#keys.values()].reduce((held, buttons) => held | buttons, 0);
  }

  /** The control nearest to a point decides, so a near miss still counts. */
  #buttonsAt(clientX, clientY) {
    let [best, nearest] = [0, 28]; // farther than this many pixels from every control is a miss
    for (const control of this.#controls) {
      const box = control.getBoundingClientRect();
      const outside = Math.hypot(
        Math.max(box.left - clientX, 0, clientX - box.right),
        Math.max(box.top - clientY, 0, clientY - box.bottom),
      );
      if (outside >= nearest) continue;
      nearest = outside;
      const dx = ((clientX - box.left) / box.width) * 2 - 1;
      const dy = ((clientY - box.top) / box.height) * 2 - 1;
      const name = control.dataset.control;
      best = name === "cross" ? crossButtons(dx, dy) : name === "diamond" ? diamondButtons(dx, dy) : BUTTONS[name];
    }
    return best;
  }

  /** Light up what is held. */
  #show() {
    const held = this.#touchedOrTyped();
    for (const control of this.#controls) {
      for (const part of [control, ...control.querySelectorAll("[data-button]")]) {
        const bit = BUTTONS[part.dataset.button ?? part.dataset.control];
        if (bit) part.classList.toggle("held", (held & bit) !== 0);
      }
    }
  }
}
